#!/bin/zsh
# Builds, signs, tests and packs a release of this fork (macOS app):
#   zsh Tools/release.sh 7.6.5-hao20167.2                       build, test, zip
#   zsh Tools/release.sh 7.6.5-hao20167.2 --install             and replace /Applications/FSNotes.app
#   zsh Tools/release.sh 7.6.5-hao20167.2 --publish notes.md    and push, tag and create the GitHub release
#   zsh Tools/release.sh 7.6.5-hao20167.2 --zip                 use the zip made before (with the two above)
# The number before "-" is the version shown in About.
#
# The app is signed with a self-signed certificate made on the first run: macOS then sees every
# release as the same app and keeps the permissions given to it (an ad-hoc signature is new each
# time). The key stays in $FSNOTES_DEV/signing, in a keychain of its own. Keep that folder: a new
# key makes macOS ask again once.
set -e -o pipefail
REPO=${0:a:h:h}; DEV=${FSNOTES_DEV:-$HOME/FSNotesDev}
VERSION=$1; [[ $VERSION == [0-9]*.*-* ]] && shift || { sed -n '2,8p' $0; exit 1 }
INSTALL= PUBLISH= REUSE=
while (( $# )); do case $1 in
  --install) INSTALL=1 ;;
  --publish) PUBLISH=${2:a}; [[ -s $PUBLISH ]] || { echo "release notes not found: $2"; exit 1 }; shift ;;
  --zip) REUSE=1 ;;
  *) echo "unknown option $1"; exit 1 ;;
esac; shift; done
TAG=v$VERSION; ZIP=$DEV/release/FSNotes_$TAG.zip; ID=co.fluder.FSNotes
WORK=$(mktemp -d ${TMPDIR:-/tmp}/fsnotes-release.XXXXXX); APP=$WORK/app/FSNotes.app
trap 'rm -rf $WORK' EXIT   # no copy of the app may stay around: Spotlight would list it
cd $REPO; mkdir -p $DEV/release $WORK/app
step() { print -P "%B== $*%b" }
fail() { echo "FAILED: $*"; exit 1 }

signing_identity() {   # prints the identity; creates it when there is none
  local D=$DEV/signing K=$DEV/signing/fsnotes.keychain-db
  if [[ ! -f $K ]]; then
    # Made aside and moved when complete. macOS' own openssl: Keychain cannot read newer .p12 files
    local N=$WORK/signing C=$WORK/cert P; mkdir -m 700 $N $C
    P=$(/usr/bin/openssl rand -hex 24); (umask 077; echo $P > $N/password)
    printf '[req]\ndistinguished_name=dn\nx509_extensions=ext\nprompt=no\n[dn]\nCN=FSNotes fork (self-signed)\n[ext]\nbasicConstraints=critical,CA:false\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n' > $C/conf
    /usr/bin/openssl req -x509 -newkey rsa:2048 -sha256 -days 7300 -nodes -config $C/conf -keyout $C/key.pem -out $C/cert.pem 2>/dev/null || return 1
    /usr/bin/openssl pkcs12 -export -inkey $C/key.pem -in $C/cert.pem -name fsnotes -passout pass:$P -out $C/id.p12 || return 1
    security create-keychain -p $P $N/fsnotes.keychain-db || return 1
    security import $C/id.p12 -k $N/fsnotes.keychain-db -P $P -T /usr/bin/codesign >/dev/null || return 1
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k $P $N/fsnotes.keychain-db >/dev/null || return 1
    rm -rf $C; mkdir -p $DEV; mv $N $D
  fi
  security find-certificate -Z -c "FSNotes fork (self-signed)" $K | awk '/SHA-1/ { print $NF; exit }'
}

sign() {   # sign <bundle> [codesign options]
  # codesign only looks in the user's list of keychains: give it a home with its own list
  local H=$WORK/home K=$DEV/signing/fsnotes.keychain-db
  mkdir -p $H/Library/Preferences
  HOME=$H security list-keychains -d user -s $K
  HOME=$H security unlock-keychain -p "$(<$DEV/signing/password)" $K
  HOME=$H codesign --force --timestamp=none --sign $IDENTITY ${@:2} $1 2>/dev/null || fail "signing $1"
}

check_signature() {   # signed by our certificate, complete, without debugging rights
  codesign --verify --deep --strict $1 || fail "signature of $1"
  codesign --verify -R="identifier \"$ID\" and certificate leaf = H\"$IDENTITY\"" $1 || fail "$1 is not signed with our certificate"
  local SHARE="$1/Contents/PlugIns/FSNotes Share.appex" part
  for part in $1 $SHARE; do ! codesign -d --entitlements - $part 2>/dev/null | grep -q get-task-allow || fail "$part can be debugged"; done
  codesign -d --entitlements - $SHARE 2>/dev/null | grep -q com.apple.security.app-sandbox || fail "the Share extension is not sandboxed"
}

step "Signing certificate"
IDENTITY=$(signing_identity); (( ${#IDENTITY} == 40 )) || fail "no signing certificate"
echo $IDENTITY

if [[ -n $REUSE ]]; then
  ditto -x -k $ZIP $WORK/app; check_signature $APP
else
  git diff --quiet HEAD || fail "there are changes not committed"
  step "Building $TAG and running the Vim tests"
  # Packages resolved by Xcode before: resolving them again can take very long
  PACKAGES=(~/Library/Developer/Xcode/DerivedData/FSNotes-*/SourcePackages(N/om[1]))
  FLAGS=(); [[ -n $PACKAGES ]] && cp -cR $PACKAGES $WORK/SourcePackages && FLAGS=(-clonedSourcePackagesDirPath $WORK/SourcePackages -disableAutomaticPackageResolution)
  zsh Tools/VimTests/run.sh > $WORK/vim.txt 2>&1 & VIM=$!
  xcodebuild -workspace FSNotes.xcworkspace -scheme FSNotes -configuration Release -derivedDataPath $WORK/build $FLAGS \
    ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO COMPILER_INDEX_STORE_ENABLE=NO MARKETING_VERSION=${VERSION%%-*} \
    CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= CODE_SIGN_ENTITLEMENTS= PROVISIONING_PROFILE_SPECIFIER= \
    build > $WORK/build.txt 2>&1 || { grep -E "error:" $WORK/build.txt | sort -u; fail "build" }
  wait $VIM || true; tail -1 $WORK/vim.txt; [[ $(tail -1 $WORK/vim.txt) == "ALL PASSED" ]] || { grep -v "^OK" $WORK/vim.txt; fail "Vim tests" }

  step "Signing"
  ditto $WORK/build/Build/Products/Release/FSNotes.app $APP; xattr -cr $APP
  # macOS only runs extensions that have an id below the app's and are sandboxed. This one leaves
  # what is shared in a folder that both may open.
  SHARE="$APP/Contents/PlugIns/FSNotes Share.appex"
  [[ $(plutil -extract CFBundleIdentifier raw $APP/Contents/Info.plist) == $ID ]] || fail "id of the app"
  [[ $(plutil -extract CFBundleIdentifier raw $SHARE/Contents/Info.plist) == $ID.Share ]] || fail "id of the Share extension"
  GROUP=$(plutil -extract FSNotesShareGroup raw $SHARE/Contents/Info.plist)
  sed "s/\$(FSNOTES_SHARE_GROUP)/$GROUP/" "FSNotes Share/FSNotes Share.entitlements" > $WORK/share.entitlements
  sign $SHARE --entitlements $WORK/share.entitlements
  sign $APP
  check_signature $APP
  [[ $(lipo -archs $APP/Contents/MacOS/FSNotes) == *x86_64*arm64* || $(lipo -archs $APP/Contents/MacOS/FSNotes) == *arm64*x86_64* ]] || fail "not universal"

  # macOS accepts to run it: a library loaded with it ends the process before the app itself starts
  echo '#include <unistd.h>\n__attribute__((constructor)) static void end(void) { _exit(42); }' > $WORK/end.c
  clang -dynamiclib -o $WORK/end.dylib $WORK/end.c
  code=0; DYLD_INSERT_LIBRARIES=$WORK/end.dylib $APP/Contents/MacOS/FSNotes || code=$?
  (( code == 42 )) || fail "macOS does not start the signed app ($code)"

  step "Tests in the app that will be released"
  zsh Tools/AppTests/run.sh $APP || fail "tests in the app"
  ditto -c -k --keepParent $APP $ZIP
fi
echo "$ZIP ($(du -h $ZIP | cut -f1 | tr -d ' '), md5 $(md5 -q $ZIP))"

if [[ -n $PUBLISH ]]; then
  step "Publishing $TAG"
  SLUG=$(git remote get-url origin | sed -E 's#(\.git)?$##; s#.*[:/]([^/]+/[^/]+)$#\1#'); BRANCH=$(git branch --show-current)
  git rev-parse -q --verify refs/tags/$TAG >/dev/null || git tag $TAG
  [[ $(git rev-parse $TAG) == $(git rev-parse HEAD) ]] || fail "$TAG is not the current commit"
  git push origin $BRANCH $TAG
  gh release create $TAG $ZIP --repo $SLUG --title "FSNotes $VERSION" --notes-file $PUBLISH --verify-tag --latest
  mkdir $WORK/check; gh release download $TAG --repo $SLUG --dir $WORK/check
  cmp $WORK/check/*.zip $ZIP || fail "the zip on GitHub differs"
  cp $PUBLISH $DEV/release/release-notes-$TAG.md 2>/dev/null || true
fi

if [[ -n $INSTALL ]]; then
  step "Installing"
  TARGET=/Applications/FSNotes.app; RUNNING=
  # A normal quit, so that the app saves everything; it is never killed
  if pgrep -xq FSNotes; then
    RUNNING=1
    osascript -l JavaScript -e "ObjC.import('AppKit'); const a = $.NSRunningApplication.runningApplicationsWithBundleIdentifier('$ID'); for (let i = 0; i < a.count; i++) a.objectAtIndex(i).terminate" >/dev/null
    for i in {1..60}; do pgrep -xq FSNotes || break; sleep 0.5; done
    pgrep -xq FSNotes && fail "FSNotes is still open (a dialog?): quit it and run again with --zip --install"
  fi
  # The copy is checked before the old app goes away
  rm -rf /Applications/.FSNotes-new.app; ditto $APP /Applications/.FSNotes-new.app
  (check_signature /Applications/.FSNotes-new.app) || { rm -rf /Applications/.FSNotes-new.app; fail "copying the app; the old one is still installed" }
  [[ ! -d $TARGET ]] || mv $TARGET $WORK/old.app
  mv /Applications/.FSNotes-new.app $TARGET || { [[ ! -d $WORK/old.app ]] || mv $WORK/old.app $TARGET; fail "replacing the app; the old one is still installed" }
  echo "$TARGET $(defaults read $TARGET/Contents/Info CFBundleShortVersionString)"
  [[ -z $RUNNING ]] || open $TARGET
fi
step "Done"

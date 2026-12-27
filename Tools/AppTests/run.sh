#!/bin/zsh
# Tests in the real app: zsh Tools/AppTests/run.sh <FSNotes.app> [group…]
# Every group runs in its own copy of the app, at the same time, with its own bundle id, home,
# temporary folder, clipboard and lorem ipsum notes, and without the Keychain: the user's notes,
# settings and running FSNotes are never touched.
T=${0:a:h}; APP=${1:a}; shift
[[ -x $APP/Contents/MacOS/FSNotes ]] || { echo "usage: $0 <FSNotes.app> [group…]"; exit 1 }
NAMES=($@); (( $# )) || NAMES=(editing saving random quit encryption preview windows display dragging speed)
OUT=$(mktemp -d ${TMPDIR:-/tmp}/fsnotes-apptests.XXXXXX); OUT=${OUT:A}
clang -dynamiclib -fobjc-arc -framework Cocoa -framework Security -arch $(uname -m) -o $OUT/driver.dylib $T/*.m || exit 1

run() {
  local D=$OUT/$1 ID=co.fluder.FSNotes.apptest.$1.$$ PREFS
  PREFS=~/Library/Preferences/$ID.plist
  mkdir -p $D/home $D/tmp; cp -R $T/notes $D/notes; cp -cR $APP $D/App.app
  rm -rf $D/App.app/Contents/PlugIns   # macOS could take this copy's Share extension for the installed one
  plutil -replace CFBundleIdentifier -string $ID $D/App.app/Contents/Info.plist
  plutil -replace LSUIElement -bool true $D/App.app/Contents/Info.plist
  codesign --force --sign - $D/App.app 2>/dev/null
  plutil -create binary1 $PREFS
  plutil -insert storageType -integer 3 $PREFS
  plutil -insert storageUrl -string $D/notes $PREFS
  plutil -insert forkMigrationDone -bool true $PREFS
  plutil -insert vimMode -bool true $PREFS
  plutil -insert mathJaxPreview -bool true $PREFS
  plutil -insert allowTouchID -bool false $PREFS
  TMPDIR=$D/tmp APPTEST_DIR=$D APPTEST_GROUP=$1 CFFIXED_USER_HOME=$D/home DYLD_INSERT_LIBRARIES=$OUT/driver.dylib $D/App.app/Contents/MacOS/FSNotes > $D/log.txt 2>&1
  if [[ -f $D/expected.txt ]]; then
    cmp -s $D/expected.txt $D/notes/Lorem/Alpha.md && echo "OK   everything typed before quitting is saved" >> $D/result.txt \
      || echo "FAIL typed right before quitting — on disk: $(head -1 $D/notes/Lorem/Alpha.md), expected: $(head -1 $D/expected.txt)" >> $D/result.txt
  fi
  grep -q "^DONE" $D/result.txt 2>/dev/null || echo "FAIL $1 did not finish: $(tail -3 $D/log.txt | cut -c1-200)" >> $D/result.txt
  defaults delete $ID >/dev/null 2>&1; rm -f $PREFS
}

for g in $NAMES; do run $g & done; wait
bad=0
for g in $NAMES; do
  grep -q "^OK" $OUT/$g/result.txt || echo "FAIL nothing was tested" >> $OUT/$g/result.txt
  n=$(grep -c "^FAIL" $OUT/$g/result.txt); (( bad += n ))
  echo "$g: $(grep -c '^OK' $OUT/$g/result.txt) passed, $n failed"
  grep -v "^OK\|^DONE" $OUT/$g/result.txt | sed 's/^/  /'
done
if (( bad )); then echo "$bad FAILED — logs and notes in $OUT"; exit 1; fi
rm -rf $OUT; echo "ALL PASSED"

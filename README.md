## Changes in this fork

This fork is based on FSNotes 7.6.5. Notes stay plain files on disk: only the interface changes, folders and notes work exactly as before.

- **Tree explorer.** An Obsidian-style folder/note tree replaces the two-column sidebar and notes list (Notes, Inbox, Todo, Untagged and tags are no longer shown).
  - Two levels only: top-level folders and their notes. New folders are always created at the top level; subfolders that already exist on disk are left untouched but not shown.
  - Click a folder to expand it, click a note to open it; search filters the tree.
  - Drag notes between folders, drag folders to reorder them, right-click for the usual note and folder actions.
  - **Trash** sits at the bottom: browse deleted notes, restore them (Move or drag out) or delete them forever (always confirmed).
  - `Cmd+Shift+B` shows/hides the explorer, `Esc` hides it, `Cmd+Return` jumps from the editor to the tree.
- **Private mode** (`Cmd+Shift+H`, View → Private Mode).
  - The explorer shows titles only, note previews become "...".
  - The editor shows only the line being edited; everything else (text, images, formulas) is hidden while you keep typing normally.
  - View → Private Mode Lines sets how many lines around the current one stay visible (current line only, ±1, ±2, ±3, ±5, ±10). Preview mode is not affected.
  - The History shortcut moves to `Ctrl+Cmd+H`.
- **Basic Vim mode** (View → Vim Mode).
  - Normal, Insert, Visual and Visual Line modes with a block caret and a mode indicator.
  - `j` / `k` move by display line, so a long wrapped line is walked line by line like the arrow keys in insert mode; `gj` / `gk` move by real line.
  - Motions (`h j k l w b e 0 ^ $ gg G { } f t ; ,`), operators (`d c y > <` with counts and text objects such as `iw`, `i"`, `i(`), `x s r ~ J p P o O`, `.` repeat.
  - Search with `/` and `?` (regex, case-insensitive unless the pattern has capitals), then `n` / `N`; `*` / `#` search the word under the caret.
  - `y` briefly highlights what was copied and also copies it to the system clipboard; `p` / `P` paste text copied in other apps.
  - `u` / `Ctrl-R` undo and redo one whole command (an insert session counts as one step); `Cmd+Z` undoes and `Cmd+Y` or `Cmd+Shift+Z` redoes in every mode (in Vim mode `Cmd+Y` is redo, not Strikethrough).
  - `g-` / `g+` step back and forward through every earlier version of the note, including what an undo followed by new typing would otherwise lose.
  - Text selected with the mouse, `Shift`+arrows or `Cmd+A` is a Visual selection: `y`, `d`, `c`, `p`, `r`, `~`, `u`, `U`… act on it (triple click selects whole lines) and the arrow keys extend it. In Insert mode selections work as usual on macOS.
  - In Visual mode `Y`, `D`, `C` take the whole lines; `gv` selects the last selection again, even after the text around it changed.
  - Files with Windows line breaks work too, and keep them.
  - With Vim mode on, `Esc` belongs to Vim; use `Cmd+Shift+B` to hide the explorer.
- **Inline preview of LaTeX math and Markdown tables** (when "Hide Markdown syntax" is on).
  - `$…$`, `\(…\)` and `$$…$$` render with [SwiftMath](https://github.com/mgriebling/SwiftMath); tables render as a grid.
  - The line under the caret switches back to the raw Markdown for editing. Math inside code is left alone.
  - Markdown links `[text](url)` show only their text, as a clickable link.
- **Preview (`Cmd+/`) renders LaTeX reliably** (with Preview MathJax on).
  - Works in every note, not only notes with images; `$…$`, `$$…$$`, `\(…\)` and `\[…\]` reach MathJax untouched (matrices with `\\`, subscripts with `_`).
  - `$$…$$` inside a sentence stays in the sentence like in the editor; alone on its line it is centered.
  - Extensions such as `\color`, `\cancel`, `\boldsymbol` and `\ce` are bundled; a formula that still fails is shown in red while all others render.
  - Focus stays in the preview (typing no longer jumps to the hidden search field); list numbers and wide formulas no longer get cut off.
- **Resizable images** (pasted, dropped or linked).
  - Drag an image's left or right edge in the editor (the cursor turns into ↔), or right-click it → Image Size (25–100% of the text width, Custom Width…, Default Size). The width is shown while dragging, `Cmd+Z` undoes a resize.
  - The width is saved Obsidian-style as `![title|300](image.png)` and is used by the preview (`Cmd+/`) too; images without it keep the width from Settings.
- **Nothing typed gets lost.** Fixes for cases where FSNotes dropped or damaged text:
  - quitting, locking, encrypting, renaming or deleting a note within a second after typing;
  - typing in another note, or coming back to the first one, within that second;
  - editing or pinning several notes in a row mixed up the list of notes: a click opened nothing, and Delete took another note than the open one;
  - undo in a note that was changed meanwhile by iCloud, git or another app: it cut the new text up and saved it.
- **Long notes stay fast.** In a note of 270,000 characters a key took 70–140 ms, now about 15 ms (`j`/`k` 4 ms): hidden syntax, tags and formulas are only updated where the text changed.
- Fixes crashes when a `#tag` was inside a formula and when editing right before or between the backticks of a code fence, and the caret jumping to the end of an open note that iCloud changed.
- In a code block right below another one, the opening fence stays visible while you type in the block.
- The Share extension works in this fork too: turn on FSNotes once in System Settings → General → Login Items & Extensions → Sharing.
- Builds with Xcode 16.2 (newer macOS 26 APIs are compiled only with Xcode 26). `Tools/VimTests/run.sh` tests the Vim engine, `Tools/AppTests/run.sh <FSNotes.app>` drives a copy of the real app with its own notes and settings, `Tools/release.sh` does everything a release needs.

### Install (replaces FSNotes)

1. Download the zip from [Releases](../../releases), quit FSNotes and drag the new `FSNotes.app` into `/Applications`, replacing the old one.
2. The app is not signed with an Apple Developer ID: on first launch right-click it and choose **Open**, or run `xattr -cr "/Applications/FSNotes.app"`. Since 7.6.5-hao20167.2 every release is signed with the same self-signed certificate, so macOS should keep the permissions you gave to the previous one.
3. On first launch the settings of the original FSNotes are imported once (macOS may ask to let FSNotes access data from other apps: allow it):
   - preferences (fonts, theme, window layout, git intervals…) and the notes folder (iCloud Drive, a custom folder or the local one);
   - git backup repositories and SSH keys, and each folder's git remote.
   - The SSH key passphrase cannot be imported (the original app keeps it in iCloud key-value storage, readable only by its own signed build): enter it again in Settings → Git if your key has one.
   - The original app's data is only read, never changed: reinstalling the official FSNotes brings everything back as it was.
4. This build has no iCloud entitlement: notes in iCloud Drive are read and written as plain files (macOS keeps syncing them), per-folder options stored in iCloud key-value storage start from defaults.

---

# FSNotes

[简体中文](README_zh_CN.md) · [繁體中文](README_zh_TW.md)

**Own your notes. Find them instantly.**

FSNotes is a fast, native notes app for macOS and iOS. It gives you a focused writing experience while keeping every note in portable Markdown or plain-text files—not a proprietary database.

<img src="docs/screenshot-macos.png" alt="FSNotes (this fork) on macOS: tree explorer, inline math and table preview" style="max-width:100%;">

## Why choose FSNotes

- **No lock-in.** Open and edit your notes with any compatible app, now or years from now.
- **Fast at any scale.** Search and navigate smoothly across collections of 10,000+ notes.
- **Built around your workflow.** Use multiple folders, external editors, iCloud Drive, Dropbox, and optional Git backups.
- **More than basic Markdown.** Connect ideas with tags and `[[links]]`, protect private notes with AES-256 encryption, and render code, Mermaid diagrams, and MathJax.

**Buy FSNotes and get regular updates through the App Store.**

<a href="https://itunes.apple.com/app/fsnotes/id1277179284">
	<img src="https://fsnot.es/img/badge-download-on-the-mac-app-store.svg" alt="Buy FSNotes on the Mac App Store">
</a>
<a href="https://itunes.apple.com/app/fsnotes-manager/id1346501102">
	<img src="https://fsnot.es/img/badge-download-on-the-app-store.svg" alt="Buy FSNotes on the App Store">
</a>

## FSNotes for iOS

<img width="300" alt="FSNotes for iOS" src="https://fsnot.es/img/fsnotes7/FSNotes7_iOS.webp?v=2"> <img width="300" alt="FSNotes for iOS in Dark Mode" src="https://fsnot.es/img/fsnotes7/FSNotes7_iOS_Dark.webp?v=2">

## Open source

FSNotes is written in **Swift 5** and released under the MIT license. App Store purchases support its continued development.

// ---- j / k move by display line (a wrapped line counts as several), gj / gk by real line ----
let longLine = String(repeating: "lorem ipsum dolor ", count: 20)   // wraps in the 500pt test view
func fragments(of line: Int) -> [NSRange] {
  let lm = tv.layoutManager!; lm.ensureLayout(for: tv.textContainer!)
  let s = tv.string as NSString
  var start = 0; for _ in 0..<line { start = NSMaxRange(s.lineRange(for: NSRange(location: start, length: 0))) }
  let lr = s.lineRange(for: NSRange(location: start, length: 0))
  var out = [NSRange](); var g = lm.glyphIndexForCharacter(at: lr.location)
  while g < lm.numberOfGlyphs, lm.characterIndexForGlyph(at: g) < NSMaxRange(lr) {
    var r = NSRange(); _ = lm.lineFragmentRect(forGlyphAt: g, effectiveRange: &r)
    out.append(lm.characterRange(forGlyphRange: r, actualGlyphRange: nil)); g = NSMaxRange(r)
  }
  return out
}
do { load(longLine + "\nshort", 0); let f = fragments(of: 0)
     expect("test line wraps", f.count >= 3, "\(f)")
     keys("j"); let c = tv.selectedRange().location
     expect("j goes to the 2nd display line of a wrapped line", f.count >= 2 && NSLocationInRange(c, f[1]) && c == f[1].location, "cur \(c) frags \(f)")
     keys("j"); let c2 = tv.selectedRange().location
     expect("j again: 3rd display line", f.count >= 3 && NSLocationInRange(c2, f[2]), "cur \(c2)")
     keys("kk"); expect("k k back to start", tv.selectedRange().location == 0, "\(tv.selectedRange())") }
do { load(longLine + "\nshort", 3); let f = fragments(of: 0)
     keys("2j"); let c = tv.selectedRange().location
     expect("2j skips two display lines, keeps x", f.count >= 3 && NSLocationInRange(c, f[2]) && c - f[2].location <= 4, "cur \(c) frags \(f)") }
do { load(longLine + "\nshort", 0); keys("gj")
     expect("gj goes to the next real line", tv.selectedRange().location == (longLine as NSString).length + 1, "\(tv.selectedRange())")
     keys("gk"); expect("gk back", tv.selectedRange().location == 0, "\(tv.selectedRange())") }
do { load(longLine + "\nshort", (longLine as NSString).length + 2); keys("k"); let f = fragments(of: 0)
     expect("k from the next line lands on the last display line", NSLocationInRange(tv.selectedRange().location, f.last!), "\(tv.selectedRange()) \(f)") }
check("dj still deletes two real lines", longLine + "\nshort\nend", 0, "dj", "end")
check("j on short lines unchanged", "abc\ndef\nghi", 1, "jj", "abc\ndef\nghi", 9)
check("k keeps column across short lines", "abcdef\nx\nabcdef", 12, "kk", "abcdef\nx\nabcdef", 3)
check("j to the empty last line", "abc\n", 0, "j", "abc\n", 4)
do { load(longLine + "\nshort", 0); keys("vjd")
     expect("v j d deletes up to the next display line only", tv.string.hasPrefix(String(longLine.dropFirst(1).prefix(0))) && tv.string.contains("\nshort") && (tv.string as NSString).length < (longLine as NSString).length + 6, tv.string) }
do { load("a\nb\nc", 0); keys("Vjd"); expect("V j d: visual line mode still by real line", tv.string == "c", tv.string) }
// ---- g- / g+ : versions dropped from redo by typing after an undo are not lost ----
do { load("abc", 0); keys("AX<esc>"); keys("u"); keys("AY<esc>")
     expect("typing after u drops redo", tv.string == "abcY", tv.string)
     keys("<C-r>"); expect("Ctrl-R has nothing to redo", tv.string == "abcY", tv.string)
     keys("g-"); expect("g- goes back to before the new typing", tv.string == "abc", tv.string)
     keys("g-"); expect("g- again brings back the undone version", tv.string == "abcX", tv.string)
     keys("g+g+"); expect("g+ g+ forward to the latest", tv.string == "abcY", tv.string)
     keys("u"); expect("u after g+ undoes the g+ step", tv.string == "abc", tv.string) }
do { load("abc", 0); keys("iK"); _ = menuKey("z"); tv.undoMgr.undo(); keys("Q<esc>")
     expect("Cmd+Z then typing in insert", tv.string == "Qabc", tv.string)
     keys("2g-"); expect("2g- recovers text undone by Cmd+Z", tv.string == "Kabc", tv.string) }
do { load("abc", 0); keys("iK"); _ = menuKey("z"); tv.undoMgr.undo(); _ = menuKey("y"); tv.undoMgr.redo()
     expect("Cmd+Y path redoes in insert mode", tv.string == "Kabc", tv.string)
     keys("Z<esc>"); expect("typing after redo still works", tv.string == "KZabc" && tv.undoMgr.groupingLevel == 0, "\(tv.string) \(tv.undoMgr.groupingLevel)") }
do { load("abc", 0); keys("g-"); expect("g- with no history does nothing", tv.string == "abc", tv.string)
     keys("xg+"); expect("g+ at the newest version does nothing", tv.string == "bc", tv.string) }

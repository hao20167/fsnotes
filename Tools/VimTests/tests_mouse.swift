// ---- text selected with the mouse (or Shift+arrows, Cmd+A) is a visual selection ----
/// Drag from `loc` over `len` characters; `up`: where the button is released (default: the end)
func mouse(_ loc: Int, _ len: Int = 0, up: Int? = nil, clicks: Int = 1) {
  tv.setSelectedRange(NSRange(location: loc, length: len)); engine.mouseDidSelect(at: up ?? loc + len, clicks: clicks)
}
func clipboard() -> String { testPasteboard.string(forType: .string) ?? "nil" }
do { load("abc def", 0); mouse(4, 3)
     expect("mouse selection shows visual mode", engine.mode == .visual, "\(engine.mode)")
     keys("y"); expect("mouse y copies the selection", clipboard() == "def", clipboard())
     expect("y goes back to normal mode at the start", engine.mode == .normal && tv.selectedRange() == NSRange(location: 4, length: 0), "\(engine.mode) \(tv.selectedRange())")
     keys("0P"); expect("p pastes the mouse yank", tv.string == "defabc def", tv.string) }
do { load("abc def", 0); tv.setSelectedRange(NSRange(location: 4, length: 3)); keys("y")
     expect("selection without a mouse event (Shift+arrows, Cmd+A)", clipboard() == "def" && engine.mode == .normal, clipboard()) }
do { load("ab\ncd\nef", 0); mouse(1, 4); keys("y"); expect("mouse y across lines", clipboard() == "b\ncd", clipboard().debugDescription) }
do { load("abc def", 0); mouse(0, 4); keys("d"); expect("mouse d", tv.string == "def", tv.string); keys("u"); expect("mouse d, u", tv.string == "abc def", tv.string) }
do { load("abc def", 0); mouse(0, 3); keys("cX<esc>"); expect("mouse c", tv.string == "X def" && engine.mode == .normal, tv.string) }
do { load("abc def", 0); mouse(0, 3); keys("y"); mouse(4, 3); keys("p"); expect("mouse p replaces the selection", tv.string == "abc abc", tv.string) }
do { load("abc def", 0); mouse(0, 3); keys("<esc>"); expect("esc clears the mouse selection", engine.mode == .normal && tv.selectedRange().length == 0, "\(tv.selectedRange())") }
do { load("abcdef", 0); mouse(1, 2); keys("ly"); expect("motion extends the mouse selection", clipboard() == "bcd", clipboard()) }
do { load("ab\ncd\nef", 0); mouse(3, 3, clicks: 3)
     expect("triple click: linewise", engine.mode == .visualLine, "\(engine.mode)")
     keys("yjp"); expect("triple click y p pastes a line", tv.string == "ab\ncd\nef\ncd", tv.string.debugDescription) }
do { load("ab\ncd", 0); mouse(3, 2, clicks: 3); expect("triple click on the last line: linewise", engine.mode == .visualLine, "\(engine.mode)")
     keys("ykp"); expect("and pastes as a line", tv.string == "ab\ncd\ncd", tv.string.debugDescription) }
do { load("ab cd", 0); mouse(0, 2, clicks: 2); expect("double click: characters", engine.mode == .visual, "\(engine.mode)") }
do { load("👍🏽x", 0); mouse(0, 4); keys("y"); expect("mouse y on an emoji", clipboard() == "👍🏽", clipboard()) }
do { load("abcdef", 0); mouse(1, 2); mouse(4); expect("click leaves visual mode", engine.mode == .normal, "\(engine.mode)")
     keys("x"); expect("x after the click deletes one character", tv.string == "abcdf", tv.string) }
do { load("abcdef", 0); keys("vl"); mouse(3); keys("x"); expect("click ends v", tv.string == "abcef" && engine.mode == .normal, tv.string) }
do { load("ab cd ef", 0); keys("d"); mouse(3); keys("w"); expect("click cancels a pending operator", tv.string == "ab cd ef" && tv.selectedRange().location == 6, "\(tv.string) \(tv.selectedRange())") }
do { load("abc def", 0); keys("i"); mouse(4, 3); expect("mouse selection in insert mode stays insert", engine.mode == .insert, "\(engine.mode)")
     keys("X<esc>"); expect("typing replaces it", tv.string == "abc X", tv.string) }
do { load("ab", 0); mouse(0, 2); tv.setSelectedRange(NSRange(location: 0, length: 0)); keys("l"); expect("selection cleared outside vim", engine.mode == .normal && tv.selectedRange() == NSRange(location: 1, length: 0), "\(engine.mode) \(tv.selectedRange())") }
// direction: the caret is where the mouse was released
do { load("ab cd ef", 0); mouse(3, 2, up: 3); keys("hy"); expect("backwards drag, h extends to the left", clipboard() == " cd", clipboard()) }
do { load("abc\nabc\nabc", 0); mouse(9, 1, up: 9); keys("ky"); expect("backwards drag, k extends up", clipboard() == "bc\nab", clipboard().debugDescription) }
do { load("abcdef", 3); tv.setSelectedRange(NSRange(location: 2, length: 1)); tv.setSelectedRange(NSRange(location: 1, length: 2)); keys("hy")
     expect("shift+left twice, h", clipboard() == "abc", clipboard()) }
do { load("abcdef", 1); tv.setSelectedRange(NSRange(location: 1, length: 1)); tv.setSelectedRange(NSRange(location: 1, length: 2)); expect("shift+arrow shows visual at once", engine.mode == .visual); keys("ly")
     expect("shift+right twice, l", clipboard() == "bcd", clipboard()) }
// undo from the menu selects the text it brings back
do { load("hello world", 0); keys("dw"); tv.undoMgr.undo()
     expect("Cmd+Z: caret only", tv.string == "hello world" && engine.mode == .normal && tv.selectedRange().length == 0, "\(engine.mode) \(tv.selectedRange())")
     keys("x"); expect("x after Cmd+Z deletes one character", tv.string == "ello world", tv.string) }
do { load("hello world", 0); mouse(0, 5); keys("d"); tv.undoMgr.undo(); tv.undoMgr.redo(); expect("Cmd+Shift+Z: caret only", tv.string == " world" && engine.mode == .normal && tv.selectedRange().length == 0, "\(tv.string) \(engine.mode) \(tv.selectedRange())") }
do { load("hello", 0); mouse(0, 5); engine.noteDidChange(); tv.string = "other"; tv.setSelectedRange(NSRange(location: 0, length: 0)); keys("x"); expect("another note starts in normal mode", engine.mode == .normal && tv.string.count == 4, "\(engine.mode) \(tv.string)") }
// put on a selection
func copyElsewhere(_ s: String) { testPasteboard.clearContents(); testPasteboard.setString(s, forType: .string) }
do { load("ab\ncd\nef", 0); mouse(3, 3, clicks: 3); copyElsewhere("X"); keys("p"); expect("p on a whole line keeps the lines apart", tv.string == "ab\nX\nef", tv.string.debugDescription) }
do { load("ab\ncd", 0); mouse(3, 2, clicks: 3); copyElsewhere("X\n"); keys("p"); expect("p on the last line adds no empty line", tv.string == "ab\nX", tv.string.debugDescription) }
do { load("aXb\nL", 4); keys("yy"); mouse(1, 1); keys("p"); expect("copied line over characters", tv.string == "a\nL\nb\nL", tv.string.debugDescription) }
do { load("abc", 0); copyElsewhere("Z"); mouse(0, 1); keys("pl."); expect("p on a selection, .", tv.string == "ZZc", tv.string) }
// r ~ u U on a selection
do { load("a👍🏽b\ncd", 0); mouse(0, 8); keys("rx"); expect("visual r", tv.string == "xxx\nxd" && engine.mode == .normal && tv.selectedRange().location == 0, "\(tv.string.debugDescription) \(engine.mode)")
     keys("u"); expect("visual r is one undo step", tv.string == "a👍🏽b\ncd", tv.string) }
do { load("a\u{FFFC}b", 0); mouse(0, 3); keys("rx"); expect("visual r keeps images", tv.string == "x\u{FFFC}x", tv.string.debugDescription) }
check("visual ~", "aBc def", 0, "vll~", "AbC def", 0)
check("visual U", "abc đường", 0, "VU", "ABC ĐƯỜNG", 0)
check("visual u", "ABC DEF", 0, "vllu", "abc DEF", 0)
check("visual ~ .", "abcd", 0, "vl~ll.", "ABCD")
check("visual r .", "abcd", 0, "vlrxll.", "xxxx")
check("visual u without capitals: no change", "abc", 0, "vllu", "abc", 0)
do { load("abc", 0); keys("x"); mouse(0, 2); keys("u"); expect("u on a selection is lowercase, not undo", tv.string == "bc", tv.string); keys("u"); expect("then u undoes", tv.string == "abc", tv.string) }
do { load(String(repeating: "lorem ipsum ", count: 20000), 0); mouse(0, 240000); let t = Date(); keys("U"); let d = Date().timeIntervalSince(t); expect("U on 240 000 characters is quick", d < 2 && tv.string.hasPrefix("LOREM"), "\(d)s") }
// arrows in visual mode
@discardableResult func press(_ code: Int, _ flags: NSEvent.ModifierFlags = []) -> Bool {
  engine.handle(event: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags.union([.function, .numericPad]), timestamp: 0, windowNumber: 0, context: nil, characters: "\u{F703}", charactersIgnoringModifiers: "\u{F703}", isARepeat: false, keyCode: UInt16(code))!)
}
do { load("abcdef", 0); mouse(1, 2); let used = press(kVK_RightArrow); keys("y"); expect("right arrow extends a visual selection", used && clipboard() == "bcd", clipboard())
     mouse(1, 2); expect("shift+arrow stays native", !press(kVK_RightArrow, .shift))
     mouse(1); expect("arrow in normal mode stays native", !press(kVK_RightArrow))
     mouse(1, 2); expect("page and home keys stay native", !press(kVK_PageDown) && !press(kVK_Home) && engine.mode == .visual) }
do { load("abcdef", 0); keys("d"); press(kVK_RightArrow); expect("d right arrow", tv.string == "bcdef", tv.string) }
do { load("abcdef", 0); keys("3"); press(kVK_RightArrow); expect("3 right arrow", tv.selectedRange().location == 3, "\(tv.selectedRange())") }
do { load("abcdef", 0); keys("f"); expect("f then an arrow is cancelled", press(kVK_RightArrow)); keys("x"); expect("nothing pending after it", tv.string == "bcdef", tv.string) }
do { load("abcdef", 0); keys("d"); tv.setSelectedRange(NSRange(location: 3, length: 0)); keys("w"); expect("caret moved outside vim cancels d", tv.string == "abcdef", tv.string) }
do { load("a foo b", 0); tv.searchInputs = ["foo"]; keys("d/"); expect("d/foo still works", tv.string == "foo b", tv.string) }
do { load("abc def", 0); UserDefaultsManagement.vimMode = false; tv.setSelectedRange(NSRange(location: 0, length: 3)); expect("vim off: selections are ignored", engine.mode == .normal); UserDefaultsManagement.vimMode = true }
// ---- `.` after a visual command: same amount of text, nothing left pending ----
do { load("abcdefgh\nx\ny\nz", 0); keys("vld."); expect("v l d .", tv.string == "efgh\nx\ny\nz", tv.string.debugDescription)
     keys("j"); expect("no operator left pending after .", tv.string == "efgh\nx\ny\nz", tv.string.debugDescription) }
do { load("a\nb\nc\nd\ne", 0); keys("Vjd."); expect("V j d .", tv.string == "e", tv.string.debugDescription) }
do { load("abcdef", 0); mouse(0, 2); keys("d."); expect("mouse d .", tv.string == "ef", tv.string) }
do { load("abcdef", 0); mouse(0, 2); keys("cX<esc>l."); expect("mouse c .", tv.string == "XXef", tv.string) }
do { load("abc", 0); mouse(0, 2); keys("d."); expect(". near the end of the note", tv.string == "", tv.string) }
do { load("abcd", 0); keys("x"); mouse(0, 2); keys("y"); keys("."); expect("y keeps the last change for .", tv.string == "cd", tv.string) }

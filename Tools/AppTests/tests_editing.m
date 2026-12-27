// Vim with the mouse, the arrow keys and the menu, on real layout and events
#import "driver.h"

void testEditing(void) {
  NSEventModifierFlags shift = NSEventModifierFlagShift;
  openNote(@"Alpha"); NSString *original = noteText();
  dragText(@"dolor"); ok(@"drag: VISUAL", [mode() isEqual:@"VISUAL"], mode());
  keys(@"y"); ok(@"drag, y", [clip() isEqual:@"dolor"] && [mode() isEqual:@"NORMAL"], clip());
  NSUInteger d = at(@"dolor");
  setClip(@"-"); drag(pt(d + 4, YES), pt(d, NO)); keys(@"hy"); ok(@"drag backwards, h, y", [clip() isEqual:@" dolor"], clip());
  setClip(@"-"); drag(pt(d, NO), pt(d + 4, YES)); keys(@"ly"); ok(@"drag, l, y", [clip() isEqual:@"dolor "], clip());
  setClip(@"-"); click(pt(d + 1, NO), 2); keys(@"y"); ok(@"double click, y", [clip() isEqual:@"dolor"], clip());
  setClip(@"-"); click(pt(at(@"tempor"), NO), 3); ok(@"triple click: V-LINE", [mode() isEqual:@"V-LINE"], mode());
  keys(@"y"); ok(@"triple click, y", [clip() isEqual:@"Sed do eiusmod tempor.\n"], clip());
  click(pt(at(@"Last"), NO), 3); ok(@"triple click on the last line: V-LINE", [mode() isEqual:@"V-LINE"], mode()); keys(@"<esc>");
  click(pt(d, NO), 1); arrow(NSRightArrowFunctionKey, 124, shift); arrow(NSRightArrowFunctionKey, 124, shift);
  ok(@"Shift+arrows: VISUAL at once", [mode() isEqual:@"VISUAL"], mode()); keys(@"y"); ok(@"Shift+arrows, y", [clip() isEqual:@"do"], clip());
  keys(@"d"); click(pt(at(@"Ut enim"), NO), 1); keys(@"w"); ok(@"a click cancels d", [noteText() isEqual:original], noteText());

  dragText(@"dolor "); keys(@"d"); ok(@"d removes the selection", at(@"dolor") == NSNotFound, noteText());
  menuUndo(NO); ok(@"Cmd+Z: text back, caret only", [noteText() isEqual:original] && !E.selectedRange.length && [mode() isEqual:@"NORMAL"], noteText());
  menuUndo(YES); ok(@"Cmd+Shift+Z", at(@"dolor") == NSNotFound && !E.selectedRange.length, noteText());
  keys(@"u"); ok(@"u after it", [noteText() isEqual:original], noteText());
  setClip(@"New line"); click(pt(at(@"tempor"), NO), 3); keys(@"p"); ok(@"p on a line keeps lines apart", [noteText() containsString:@"\n\nNew line\nUt enim"], noteText());
  keys(@"u"); ok(@"u", [noteText() isEqual:original], noteText());

  // gv, Y D C
  dragText(@"dolor"); keys(@"<esc>gggvy"); ok(@"gv selects the dragged text again", [clip() isEqual:@"dolor"], clip());
  dragText(@"dolor"); keys(@"Y"); ok(@"Y copies the whole line", [clip() isEqual:@"Lorem ipsum dolor sit amet, consectetur.\n"], clip());
  dragText(@"dolor"); keys(@"D"); ok(@"D deletes the whole line", at(@"Lorem") == NSNotFound && at(@"Sed do") != NSNotFound, noteText());
  keys(@"ugvy"); ok(@"u, then gv: the part that was selected", [noteText() isEqual:original] && [clip() isEqual:@"dolor"], clip());
  dragText(@"dolor"); keys(@"Cnew<esc>"); ok(@"C replaces the whole line", [noteText() containsString:@"\n\nnew\n\nSed"], noteText());
  keys(@"u"); ok(@"u", [noteText() isEqual:original], noteText());

  dragText(@"dolor sit"); keys(@"U"); ok(@"U", [noteText() containsString:@"ipsum DOLOR SIT amet"], noteText());
  spin(1.3); ok(@"saved", [disk(@"Alpha") containsString:@"DOLOR SIT"], disk(@"Alpha"));
  keys(@"u"); spin(1.3); ok(@"undo saved: the file is what it was", [disk(@"Alpha") isEqual:original], disk(@"Alpha"));

  dragText(@"dolor"); openNote(@"Beta"); ok(@"another note: NORMAL", [mode() isEqual:@"NORMAL"], mode());
  keys(@"gvy"); ok(@"another note: gv has nothing", E.selectedRange.length == 0, nil);
  openNote(@"Alpha"); ok(@"back: NORMAL, nothing selected", [mode() isEqual:@"NORMAL"] && !E.selectedRange.length, mode());
  keys(@"i"); dragText(@"dolor"); ok(@"drag in insert mode stays INSERT", [mode() isEqual:@"INSERT"], mode()); keys(@"<esc>");

  // A file from Windows: \r\n is kept and is one line break
  openNote(@"Windows"); NSString *windows = noteText(); ok(@"CRLF file loaded as it is", [windows containsString:@"\r\n"], windows);
  keys(@"3gg$xj$x"); ok(@"x at line ends keeps the lines", [noteText() isEqual:@"# Windows\r\n\r\nLorem ipsu\r\nDolor si\r\nAmet"], noteText());
  keys(@"3ggyyjp"); ok(@"yy p", [noteText() isEqual:@"# Windows\r\n\r\nLorem ipsu\r\nDolor si\r\nLorem ipsu\r\nAmet"], noteText());
  keys(@"uuu"); spin(1.3); ok(@"undone: the file is what it was", [disk(@"Windows") isEqual:windows], disk(@"Windows"));
  [E setSelectedRange:NSMakeRange(at(@"Dolor"), 0)]; [(id)E performSelector:@selector(moveSelectedLinesDown:) withObject:nil];
  ok(@"move a line down past the last one", [noteText() isEqual:@"# Windows\r\n\r\nLorem ipsum\r\nAmet\nDolor sit"], noteText()); menuUndo(NO);

  // Vim off and on
  perform(@"toggleVimMode:"); ok(@"vim off: no mode shown", [mode() isEqual:@"?"], mode()); perform(@"toggleVimMode:"); ok(@"vim on", [mode() isEqual:@"NORMAL"], mode());
}

// Formulas, tables and images in the editor and in the preview
#import "driver.h"

static NSString *badge(void) { NSView *b = find(E, @"FSNotes.ImageWidthBadge"); return b ? ((NSTextField *)b.subviews.firstObject).stringValue : nil; }
static double imageWidth(void) {
  NSUInteger i = at(@"\uFFFC"); NSTextAttachment *a = [E.textStorage attribute:NSAttachmentAttributeName atIndex:i effectiveRange:nil];
  return ((NSTextAttachmentCell *)a.attachmentCell).image.size.width;
}
static NSPoint imageEdge(void) {
  NSRect r = [E.layoutManager boundingRectForGlyphRange:[E.layoutManager glyphRangeForCharacterRange:NSMakeRange(at(@"\uFFFC"), 1) actualCharacterRange:nil] inTextContainer:E.textContainer];
  return [E convertPoint:NSMakePoint(NSMidX(r) + E.textContainerOrigin.x + imageWidth() / 2 - 1, NSMidY(r) + E.textContainerOrigin.y) toView:nil];
}

void testPreview(void) {
  openNote(@"Rich"); for (int i = 0; i < 30 && at(@"\uFFFC") == NSNotFound; i++) spin(0.1); spin(0.8);
  NSString *file = disk(@"Rich"), *text = noteText(); NSUInteger image = at(@"\uFFFC");
  ok(@"image loaded", image != NSNotFound, text); ok(@"image width from the note", imageWidth() == 300, @(imageWidth()).stringValue);
  shot(W.contentView, @"rich.png");
  keys(@"ggVGU"); ok(@"U on everything keeps the image", at(@"\uFFFC") == image && ![noteText() isEqual:text], noteText());
  keys(@"u"); ok(@"u", [noteText() isEqual:text], noteText()); spin(1.3); ok(@"the file is what it was", [disk(@"Rich") isEqual:file], disk(@"Rich"));

  // Resizing: the width follows the mouse, is shown, saved and undone
  NSPoint edge = imageEdge(); __block NSString *during = nil; __block BOOL inside = NO;
  // The drag runs its own event loop: look at the badge from inside it
  NSTimer *look = [NSTimer timerWithTimeInterval:0.02 repeats:NO block:^(NSTimer *t) {
    during = badge(); NSView *b = find(E, @"FSNotes.ImageWidthBadge"); inside = b && NSContainsRect(E.visibleRect, b.frame); shot(E, @"badge.png");
    [NSApp postEvent:mouse(NSEventTypeLeftMouseUp, NSMakePoint(edge.x - 50, edge.y), 1) atStart:NO]; }];
  [NSRunLoop.mainRunLoop addTimer:look forMode:NSEventTrackingRunLoopMode];
  [NSApp postEvent:mouse(NSEventTypeLeftMouseDragged, NSMakePoint(edge.x - 20, edge.y), 1) atStart:NO];
  [NSApp postEvent:mouse(NSEventTypeLeftMouseDragged, NSMakePoint(edge.x - 50, edge.y), 1) atStart:NO];
  [E mouseDown:mouse(NSEventTypeLeftMouseDown, edge, 1)]; spin(0.2);
  double width = imageWidth(); ok(@"dragging the edge resizes the image", width > 190 && width < 210, @(width).stringValue);
  ok(@"the width is shown while dragging", [during isEqual:[NSString stringWithFormat:@"%.0f pt", width]] && inside, during);
  ok(@"and gone afterwards", !badge(), badge());
  spin(1.2); ok(@"width saved", [disk(@"Rich") containsString:[NSString stringWithFormat:@"![pic|%.0f](i/pic.png)", width]], disk(@"Rich"));
  menuUndo(NO); spin(1.2); ok(@"Cmd+Z: width back in the file", [disk(@"Rich") isEqual:file] && imageWidth() == 300, disk(@"Rich"));
  // A width set right after typing: neither is lost
  keys(@"3ggIabc <esc>"); [E mouseDown:({ NSPoint p = imageEdge(); [NSApp postEvent:mouse(NSEventTypeLeftMouseDragged, NSMakePoint(p.x - 25, p.y), 1) atStart:NO]; [NSApp postEvent:mouse(NSEventTypeLeftMouseUp, p, 1) atStart:NO]; mouse(NSEventTypeLeftMouseDown, p, 1); })];
  width = imageWidth(); spin(2.3); ok(@"typing, then resizing at once: both saved", width != 300 && [disk(@"Rich") containsString:@"\n\nabc "] && [disk(@"Rich") containsString:[NSString stringWithFormat:@"pic|%.0f]", width]], disk(@"Rich"));

  perform(@"togglePreview:");
  NSString *state = nil;
  for (int i = 0; i < 40; i++) { spin(0.2); state = js(@"[document.querySelectorAll('mjx-container').length, document.querySelectorAll('.fsn-math-error').length, document.querySelectorAll('table').length, document.querySelectorAll('pre').length, Array.from(document.images).map(i => i.clientWidth)].join()"); if ([state hasPrefix:@"2,"]) break; }
  ok(@"preview: 2 formulas, no errors, table, code, image width", [state isEqual:[NSString stringWithFormat:@"2,0,1,1,%.0f", width]], state);
  perform(@"togglePreview:"); spin(0.3); ok(@"back to the editor", [noteText() containsString:@"abc "], noteText());

  perform(@"togglePrivateMode:"); spin(0.2); shot(W.contentView, @"private.png"); perform(@"togglePrivateMode:");
  ok(@"private mode does not change the text", [noteText() containsString:@"abc "], noteText());
}

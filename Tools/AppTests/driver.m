#import "driver.h"
#import <mach-o/dyld.h>
#import <mach-o/getsect.h>
#import <Security/Security.h>

NSString *DIR; NSWindow *W; NSTextView *E; NSOutlineView *O; NSPasteboard *clipboard;
static int failures = 0;
static NSMutableString *popup;

void out(NSString *format, ...) {
  va_list a; va_start(a, format); NSString *s = [[NSString alloc] initWithFormat:format arguments:a]; va_end(a);
  FILE *h = fopen([DIR stringByAppendingPathComponent:@"result.txt"].UTF8String, "a"); fprintf(h, "%s\n", s.UTF8String); fclose(h);
}
void ok(NSString *name, BOOL passed, NSString *detail) {
  if (!passed) failures++;
  out(@"%@ %@%@", passed ? @"OK  " : @"FAIL", name, passed ? @"" : [@" — " stringByAppendingString:detail.debugDescription ?: @"nil"]);
}
void spin(double seconds) {
  NSDate *end = [NSDate dateWithTimeIntervalSinceNow:seconds];
  do {
    NSEvent *e = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate dateWithTimeIntervalSinceNow:MIN(seconds, 0.02)] inMode:NSDefaultRunLoopMode dequeue:YES];
    if (e) [NSApp sendEvent:e];
  } while (end.timeIntervalSinceNow > 0);
}
NSView *find(NSView *view, NSString *className) {
  if ([NSStringFromClass(view.class) isEqual:className]) return view;
  for (NSView *v in view.subviews) { NSView *r = find(v, className); if (r) return r; }
  return nil;
}

// MARK: Notes

static NSString *path(NSString *title) { return [DIR stringByAppendingFormat:@"/notes/Lorem/%@.md", title]; }
NSString *disk(NSString *title) { return [NSString stringWithContentsOfFile:path(title) encoding:NSUTF8StringEncoding error:nil]; }
void writeDisk(NSString *title, NSString *text) { [text writeToFile:path(title) atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
NSString *noteText(void) { return E.string.copy; }
NSInteger rowOf(NSString *title) {
  for (NSInteger r = 0; r < O.numberOfRows; r++) {
    NSTableCellView *c = [O viewAtColumn:0 row:r makeIfNecessary:YES];
    if ([c isKindOfClass:NSTableCellView.class] && [c.textField.stringValue isEqual:title]) return r;
  }
  return -1;
}
void openNote(NSString *title) {
  NSInteger row = rowOf(title);
  if (row < 0) { ok([@"note in the tree: " stringByAppendingString:title], NO, nil); return; }
  [O selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
  [W makeFirstResponder:E]; spin(0.05);
}

// MARK: Keys and mouse

void key(NSString *c, int code, NSEventModifierFlags flags) {
  [W sendEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:flags timestamp:NSProcessInfo.processInfo.systemUptime
    windowNumber:W.windowNumber context:nil characters:c charactersIgnoringModifiers:c isARepeat:NO keyCode:code]];
}
void keys(NSString *s) {
  for (NSUInteger i = 0; i < s.length;) {
    NSRange r = [s rangeOfComposedCharacterSequenceAtIndex:i]; NSString *c = [s substringWithRange:r]; i = NSMaxRange(r);
    if ([[s substringFromIndex:r.location] hasPrefix:@"<esc>"]) { i = r.location + 5; key(@"\e", 53, 0); }
    else if ([c isEqual:@"\n"]) key(@"\r", 36, 0);
    else if ([mode() isEqual:@"INSERT"]) {
      // The engine sees the key first; the text skips the user's input method
      NSEvent *e = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:W.windowNumber context:nil characters:c charactersIgnoringModifiers:c isARepeat:NO keyCode:0];
      ((void (*)(id, SEL, id))objc_msgSend)(E, @selector(keyDown:), e);
    } else key(c, 0, [c isEqual:c.lowercaseString] ? 0 : NSEventModifierFlagShift);
  }
  spin(0);
}
void arrow(unichar c, int code, NSEventModifierFlags flags) {
  key([NSString stringWithFormat:@"%C", c], code, flags | NSEventModifierFlagFunction | NSEventModifierFlagNumericPad); spin(0.05);
}
void menuUndo(BOOL redo) {
  NSEvent *e = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:NSEventModifierFlagCommand | (redo ? NSEventModifierFlagShift : 0) timestamp:0
    windowNumber:W.windowNumber context:nil characters:@"z" charactersIgnoringModifiers:@"z" isARepeat:NO keyCode:6];
  [E performKeyEquivalent:e];
  if (redo) [E.undoManager redo]; else [E.undoManager undo];
  spin(0.05);
}
NSUInteger at(NSString *text) { return [E.string rangeOfString:text].location; }
NSPoint pt(NSUInteger ch, BOOL right) {
  NSLayoutManager *l = E.layoutManager;
  NSRect r = [l boundingRectForGlyphRange:NSMakeRange([l glyphIndexForCharacterAtIndex:ch], 1) inTextContainer:E.textContainer];
  NSPoint o = E.textContainerOrigin;
  return [E convertPoint:NSMakePoint((right ? NSMaxX(r) - 0.5 : NSMinX(r) + 0.5) + o.x, NSMidY(r) + o.y) toView:nil];
}
NSEvent *mouse(NSEventType type, NSPoint p, int clicks) {
  return [NSEvent mouseEventWithType:type location:p modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:W.windowNumber context:nil eventNumber:0 clickCount:clicks pressure:1];
}
void drag(NSPoint a, NSPoint b) {
  for (int i = 1; i <= 4; i++) [NSApp postEvent:mouse(NSEventTypeLeftMouseDragged, NSMakePoint(a.x + (b.x - a.x) * i / 4, a.y + (b.y - a.y) * i / 4), 1) atStart:NO];
  [NSApp postEvent:mouse(NSEventTypeLeftMouseUp, b, 1) atStart:NO];
  [E mouseDown:mouse(NSEventTypeLeftMouseDown, a, 1)]; spin(0.1);   // a background window drops a sent mouseDown
}
void dragText(NSString *t) { NSRange r = [E.string rangeOfString:t]; drag(pt(r.location, NO), pt(NSMaxRange(r) - 1, YES)); }
void click(NSPoint a, int clicks) {
  for (int i = 1; i <= clicks; i++) { [NSApp postEvent:mouse(NSEventTypeLeftMouseUp, a, i) atStart:NO]; [E mouseDown:mouse(NSEventTypeLeftMouseDown, a, i)]; }
  spin(0.1);
}
static void fakePopup(id s, SEL c, NSMenu *m, NSEvent *e, NSView *v) {
  [v willOpenMenu:m withEvent:e]; popup = [NSMutableString new];
  for (NSMenuItem *i in m.itemArray) if (!i.hidden) [popup appendFormat:@"%@%@ · ", i.isSeparatorItem ? @"--" : i.title, (i.isEnabled || i.isSeparatorItem) ? @"" : @"(off)"];
}
NSString *contextMenu(NSString *title) {
  NSRect r = [O rectOfRow:rowOf(title)]; popup = nil;
  [O rightMouseDown:mouse(NSEventTypeRightMouseDown, [O convertPoint:NSMakePoint(NSMidX(r), NSMidY(r)) toView:nil], 1)]; spin(0.1);
  return popup;
}

// MARK: State

static NSString *label(NSView *v) {
  if ([v isKindOfClass:NSTextField.class]) for (NSString *p in @[@"NORMAL", @"INSERT", @"VISUAL", @"V-LINE"]) if ([((NSTextField *)v).stringValue hasPrefix:p]) return p;
  for (NSView *x in v.subviews) { NSString *r = label(x); if (r) return r; }
  return nil;
}
NSString *mode(void) { return label(W.contentView) ?: @"?"; }
NSString *clip(void) { return [clipboard stringForType:NSPasteboardTypeString]; }
void setClip(NSString *text) { [clipboard clearContents]; [clipboard setString:text forType:NSPasteboardTypeString]; }
void perform(NSString *selector) {
  if (![W.contentViewController tryToPerform:NSSelectorFromString(selector) with:nil]) ((void (*)(id, SEL, id))objc_msgSend)(NSApp.delegate, NSSelectorFromString(selector), nil);
}
NSString *js(NSString *code) {
  NSView *web = nil; NSMutableArray *queue = [NSMutableArray arrayWithObject:W.contentView];
  while (queue.count && !web) { NSView *v = queue[0]; [queue removeObjectAtIndex:0]; if ([v isKindOfClass:NSClassFromString(@"WKWebView")]) web = v; [queue addObjectsFromArray:v.subviews]; }
  if (!web) return @"no preview";
  __block NSString *result = nil;
  ((void (*)(id, SEL, id, id))objc_msgSend)(web, NSSelectorFromString(@"evaluateJavaScript:completionHandler:"), code, ^(id x, NSError *e) { result = [NSString stringWithFormat:@"%@", x ?: e]; });
  for (int i = 0; i < 50 && !result; i++) spin(0.1);
  return result;
}
void shot(NSView *v, NSString *name) {
  [v display]; NSBitmapImageRep *b = [v bitmapImageRepForCachingDisplayInRect:v.bounds]; [v cacheDisplayInRect:v.bounds toBitmapImageRep:b];
  [[b representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[DIR stringByAppendingPathComponent:name] atomically:YES];
}

// MARK: Isolation

// The app empties folders of the temporary directory when it quits, among them the unlocked
// encrypted notes: another FSNotes that is running must not share it. The Keychain is off limits.
#define INTERPOSE(new, old) __attribute__((used)) static struct { const void *a, *b; } _i_##old __attribute__((section("__DATA,__interpose"))) = { (const void *)(uintptr_t)&new, (const void *)(uintptr_t)&old };
static NSString *temporaryDirectory(void) { return [@(getenv("APPTEST_DIR")) stringByAppendingString:@"/tmp/"]; }
static OSStatus noCopy(CFDictionaryRef q, CFTypeRef *r) { return errSecItemNotFound; }
static OSStatus noAdd(CFDictionaryRef q, CFTypeRef *r) { return errSecNotAvailable; }
static OSStatus noUpdate(CFDictionaryRef q, CFDictionaryRef c) { return errSecNotAvailable; }
static OSStatus noDelete(CFDictionaryRef q) { return errSecNotAvailable; }
INTERPOSE(temporaryDirectory, NSTemporaryDirectory)
INTERPOSE(noCopy, SecItemCopyMatching)
INTERPOSE(noAdd, SecItemAdd)
INTERPOSE(noUpdate, SecItemUpdate)
INTERPOSE(noDelete, SecItemDelete)

/// Whether the app itself calls the replacement: looks for it among the functions it links to
static BOOL appCalls(const void *replacement) {
  const struct mach_header_64 *app = NULL;   // inserted libraries come before it
  for (uint32_t i = 0; i < _dyld_image_count(); i++) if (_dyld_get_image_header(i)->filetype == MH_EXECUTE) app = (const struct mach_header_64 *)_dyld_get_image_header(i);
  if (!app) return NO;
  for (NSString *segment in @[@"__DATA_CONST", @"__DATA"]) for (NSString *section in @[@"__got", @"__la_symbol_ptr"]) {
    unsigned long size = 0; const void **pointers = (const void **)getsectiondata(app, segment.UTF8String, section.UTF8String, &size);
    for (unsigned long i = 0; pointers && i < size / sizeof(void *); i++) if (pointers[i] == replacement) return YES;
  }
  return NO;
}
static BOOL isIsolated(void) {
  char home[PATH_MAX], dir[PATH_MAX];   // /var is /private/var
  if (!realpath(NSHomeDirectory().UTF8String, home) || !realpath(DIR.UTF8String, dir)) return NO;
  return [NSBundle.mainBundle.bundleIdentifier hasPrefix:@"co.fluder.FSNotes.apptest"] && !strncmp(home, dir, strlen(dir))
    && appCalls(temporaryDirectory) && appCalls(noCopy) && appCalls(noAdd);
}

// MARK: Start

static id fakeGeneral(id s, SEL c) { return clipboard; }
static id fakeKeyWindow(id s, SEL c) { return W.attachedSheet ?: W; }
static void stayInBackground(id s, SEL c, BOOL f) {}
static NSURL *sharedContainer(id s, SEL c, NSString *group) { return [NSURL fileURLWithPath:[DIR stringByAppendingString:@"/group"] isDirectory:YES]; }
static void crashed(id s, SEL c, NSException *e) {
  out(@"FAIL the app crashed: %@ — %@\n%@", e.name, e.reason, [e.callStackSymbols componentsJoinedByString:@"\n"]); _exit(4);
}

static void run(void) {
  for (NSWindow *w in NSApp.windows) { NSView *e = find(w.contentView, @"FSNotes.EditTextView"); if (e) { W = w; E = (id)e; O = (id)find(w.contentView, @"FSNotes.SidebarOutlineView"); break; } }
  if (!E || !O) { out(@"FAIL no editor window"); _exit(2); }
  method_setImplementation(class_getInstanceMethod(NSApplication.class, @selector(keyWindow)), (IMP)fakeKeyWindow);
  method_setImplementation(class_getClassMethod(NSMenu.class, @selector(popUpContextMenu:withEvent:forView:)), (IMP)fakePopup);
  [O expandItem:nil expandChildren:YES]; spin(0.3);
  // The app must be showing the notes of this run, not the user's
  if (rowOf(@"Alpha") < 0 || rowOf(@"Beta") < 0) { out(@"FAIL the test notes are not open"); _exit(2); }

  NSString *group = NSProcessInfo.processInfo.environment[@"APPTEST_GROUP"];
  if ([group isEqual:@"editing"]) testEditing();
  if ([group isEqual:@"saving"]) testSaving();
  if ([group isEqual:@"random"]) testRandom();
  if ([group isEqual:@"quit"]) testQuit();
  if ([group isEqual:@"encryption"]) testEncryption();
  if ([group isEqual:@"preview"]) testPreview();
  if ([group isEqual:@"windows"]) testWindows();
  if ([group isEqual:@"speed"]) testSpeed();
  if ([group isEqual:@"display"]) testDisplay();
  if ([group isEqual:@"dragging"]) testDragging();
  out(@"DONE %d", failures); _exit(failures ? 1 : 0);
}

__attribute__((constructor)) static void start(void) {
  const char *dir = getenv("APPTEST_DIR"); if (!dir) return;
  DIR = @(dir);
  if (!isIsolated()) { out(@"FAIL not isolated from the user's FSNotes: %@ %@ %@", NSBundle.mainBundle.bundleIdentifier, NSHomeDirectory(), NSTemporaryDirectory()); _exit(3); }
  clipboard = [NSPasteboard pasteboardWithUniqueName];
  method_setImplementation(class_getClassMethod(NSPasteboard.class, @selector(generalPasteboard)), (IMP)fakeGeneral);
  method_setImplementation(class_getInstanceMethod(NSApplication.class, @selector(activateIgnoringOtherApps:)), (IMP)stayInBackground);
  // What the Share extension left for the user's app is not for this one
  method_setImplementation(class_getInstanceMethod(NSFileManager.class, @selector(containerURLForSecurityApplicationGroupIdentifier:)), (IMP)sharedContainer);
  Method crash = class_getInstanceMethod(NSApplication.class, NSSelectorFromString(@"_crashOnException:"));
  if (crash) method_setImplementation(crash, (IMP)crashed);
  method_setImplementation(class_getInstanceMethod(NSApplication.class, @selector(reportException:)), (IMP)crashed);
  [NSTimer scheduledTimerWithTimeInterval:0.03 repeats:YES block:^(NSTimer *t) { for (NSWindow *w in NSApp.windows) if (w.alphaValue > 0) w.alphaValue = 0; }];
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 55 * NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{ out(@"FAIL timeout"); _exit(2); });
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopDefaultMode, ^{ run(); }); });
}

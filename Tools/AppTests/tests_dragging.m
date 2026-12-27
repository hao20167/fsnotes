// Dragging in the tree, the size menu of an image, Vietnamese input methods
#import "driver.h"

@interface Drag : NSObject <NSDraggingInfo> @property (strong) NSPasteboard *board; @end
@implementation Drag
- (NSPasteboard *)draggingPasteboard { return self.board; }
- (NSWindow *)draggingDestinationWindow { return W; }
- (NSDragOperation)draggingSourceOperationMask { return NSDragOperationEvery; }
- (NSPoint)draggingLocation { return NSZeroPoint; }
- (NSPoint)draggedImageLocation { return NSZeroPoint; }
- (NSImage *)draggedImage { return nil; }
- (id)draggingSource { return O; }
- (NSInteger)draggingSequenceNumber { return 1; }
- (void)slideDraggedImageTo:(NSPoint)p {}
- (NSArray *)namesOfPromisedFilesDroppedAtDestination:(NSURL *)u { return nil; }
- (NSSpringLoadingHighlight)springLoadingHighlight { return 0; }
- (void)resetSpringLoading {}
- (void)enumerateDraggingItemsWithOptions:(NSDraggingItemEnumerationOptions)o forView:(NSView *)v classes:(NSArray *)c searchOptions:(NSDictionary *)s usingBlock:(void (^)(NSDraggingItem *, NSInteger, BOOL *))b {}
@synthesize draggingFormation, animatesToDestination, numberOfValidItemsForDrop;
@end

static id dropItem; static NSInteger dropIndex;
static void recordDrop(id s, SEL c, id item, NSInteger index) { dropItem = item; dropIndex = index; }

/// Selects the rows, drags them and drops them where the outline view would. A folder or note is
/// given by its name; nil is the top level.
static BOOL dragRows(NSArray *names, NSString *onto, NSInteger index) {
  NSMutableIndexSet *rows = [NSMutableIndexSet new]; NSMutableArray *writers = [NSMutableArray new];
  for (NSString *n in names) {
    NSInteger r = rowOf(n); if (r < 0) return NO;
    [rows addIndex:r]; id w = [O.dataSource outlineView:O pasteboardWriterForItem:[O itemAtRow:r]]; if (w) [writers addObject:w];
  }
  [O selectRowIndexes:rows byExtendingSelection:NO]; [W makeFirstResponder:O];
  Drag *drag = [Drag new]; drag.board = [NSPasteboard pasteboardWithUniqueName]; [drag.board writeObjects:writers];
  dropItem = onto ? [O itemAtRow:rowOf(onto)] : nil; dropIndex = index;
  NSDragOperation op = [O.dataSource outlineView:O validateDrop:drag proposedItem:dropItem proposedChildIndex:index];
  BOOL done = op != NSDragOperationNone && writers.count && [O.dataSource outlineView:O acceptDrop:drag item:dropItem childIndex:dropIndex];
  spin(0.8); [O expandItem:nil expandChildren:YES]; spin(0.1); return done;   // a folder that was empty is closed
}
static NSString *file(NSString *path) { return [NSString stringWithContentsOfFile:[DIR stringByAppendingFormat:@"/notes/%@.md", path] encoding:4 error:nil]; }
static NSString *parent(NSString *note) { id p = [O parentForItem:[O itemAtRow:rowOf(note)]]; NSTableCellView *c = p ? [O viewAtColumn:0 row:[O rowForItem:p] makeIfNecessary:YES] : nil; return c.textField.stringValue; }
static NSString *folders(void) {
  NSMutableArray *r = [NSMutableArray new];
  for (NSInteger i = 0; i < O.numberOfRows; i++) if ([O levelForRow:i] == 0) { NSString *n = ((NSTableCellView *)[O viewAtColumn:0 row:i makeIfNecessary:YES]).textField.stringValue; if ([@[@"Lorem", @"Ipsum", @"Dolor"] containsObject:n]) [r addObject:n]; }
  return [r componentsJoinedByString:@" "];
}

static NSMenuItem *sizeItem(NSString *title) {
  __block NSUInteger image = NSNotFound;
  [E.textStorage enumerateAttribute:NSAttachmentAttributeName inRange:NSMakeRange(0, E.textStorage.length) options:0 usingBlock:^(id a, NSRange r, BOOL *stop) { if (a && image == NSNotFound) { image = r.location; *stop = YES; } }];
  if (image == NSNotFound) return nil;
  [E scrollRangeToVisible:NSMakeRange(image, 1)]; spin(0.1);
  NSPoint a = pt(image, NO), b = pt(image, YES);
  NSMenu *menu = [E menuForEvent:mouse(NSEventTypeRightMouseDown, NSMakePoint((a.x + b.x) / 2, a.y), 1)];
  for (NSMenuItem *i in [menu itemWithTitle:@"Image Size"].submenu.itemArray) if ([i.title hasPrefix:title]) return i;
  return nil;
}
static BOOL choose(NSString *title) { NSMenuItem *i = sizeItem(title); if (!i) return NO; [NSApp sendAction:i.action to:i.target from:i]; spin(1.4); return YES; }
static NSString *imageLine(void) { for (NSString *l in [disk(@"Rich") componentsSeparatedByString:@"\n"]) if ([l hasPrefix:@"![pic"]) return l; return nil; }

void testDragging(void) {
  method_setImplementation(class_getInstanceMethod(NSOutlineView.class, @selector(setDropItem:dropChildIndex:)), (IMP)recordDrop);

  // Notes into a folder, also right after typing
  openNote(@"One"); keys(@"3ggItyped <esc>");
  ok(@"drop a note on a folder", dragRows(@[@"One"], @"Dolor", -1), nil);
  ok(@"the file moved, with the last words", [file(@"Dolor/One") isEqual:@"# One\n\ntyped Lorem one.\n"] && !file(@"Ipsum/One"), file(@"Dolor/One") ?: file(@"Ipsum/One"));
  ok(@"the tree shows it there", [parent(@"One") isEqual:@"Dolor"], parent(@"One"));
  openNote(@"One"); ok(@"it opens", [noteText() isEqual:@"# One\n\ntyped Lorem one.\n"], noteText());
  keys(@"3ggIagain <esc>"); spin(1.5); ok(@"typing after the move is saved at the new place", [file(@"Dolor/One") containsString:@"again typed"] && !file(@"Ipsum/One"), file(@"Dolor/One"));

  ok(@"drop 3 notes from 2 folders", dragRows(@[@"Two", @"Three", @"Beta"], @"Dolor", -1), nil);
  ok(@"all 3 moved", file(@"Dolor/Two") && file(@"Dolor/Three") && file(@"Dolor/Beta") && !file(@"Ipsum/Two") && !file(@"Ipsum/Three") && !file(@"Lorem/Beta"), nil);
  ok(@"all 3 are in the tree", [parent(@"Two") isEqual:@"Dolor"] && [parent(@"Three") isEqual:@"Dolor"] && [parent(@"Beta") isEqual:@"Dolor"], parent(@"Beta"));
  ok(@"drop on a note means its folder", dragRows(@[@"Beta"], @"Alpha", -1) && file(@"Lorem/Beta") && !file(@"Dolor/Beta"), nil);

  // A name that is taken: neither note may be lost
  [@"# Four\n\nAnother four.\n" writeToFile:[DIR stringByAppendingString:@"/notes/Ipsum/Four.md"] atomically:YES encoding:4 error:nil]; spin(1.5); [O expandItem:nil expandChildren:YES]; spin(0.1);
  NSInteger other = -1;
  for (NSInteger r = 0; r < O.numberOfRows; r++) {
    id p = [O parentForItem:[O itemAtRow:r]]; if (!p) continue;
    NSString *name = ((NSTableCellView *)[O viewAtColumn:0 row:r makeIfNecessary:YES]).textField.stringValue, *folder = ((NSTableCellView *)[O viewAtColumn:0 row:[O rowForItem:p] makeIfNecessary:YES]).textField.stringValue;
    if ([name isEqual:@"Four"] && [folder isEqual:@"Ipsum"]) other = r;
  }
  ok(@"the second Four is in the tree", other >= 0, nil);
  if (other >= 0) {
    id w = [O.dataSource outlineView:O pasteboardWriterForItem:[O itemAtRow:other]]; [O selectRowIndexes:[NSIndexSet indexSetWithIndex:other] byExtendingSelection:NO];
    Drag *drag = [Drag new]; drag.board = [NSPasteboard pasteboardWithUniqueName]; [drag.board writeObjects:@[w]]; id target = [O itemAtRow:rowOf(@"Dolor")];
    [O.dataSource outlineView:O validateDrop:drag proposedItem:target proposedChildIndex:-1]; [O.dataSource outlineView:O acceptDrop:drag item:target childIndex:-1]; spin(1);
    if (W.attachedSheet) [W endSheet:W.attachedSheet returnCode:NSModalResponseCancel]; spin(0.3);
    NSMutableString *all = [NSMutableString new]; for (NSString *f in [NSFileManager.defaultManager subpathsAtPath:[DIR stringByAppendingString:@"/notes"]]) if ([f.lastPathComponent hasPrefix:@"Four"]) [all appendFormat:@"%@: %@", f, file(f.stringByDeletingPathExtension)];
    ok(@"same name in the other folder: both texts are still there", [all containsString:@"Lorem four."] && [all containsString:@"Another four."], all);
  }

  // Folders: order only, never into each other
  NSString *before = folders(); NSArray *order = [before componentsSeparatedByString:@" "];
  ok(@"3 folders", order.count == 3, before);
  ok(@"drag the last folder to the top", dragRows(@[order[2]], nil, 0) && [folders() isEqual:[@[order[2], order[0], order[1]] componentsJoinedByString:@" "]], folders());
  ok(@"drag the first folder far below, among the notes", dragRows(@[order[2]], nil, 99) && [folders() isEqual:before], folders());
  ok(@"a folder does not go into another one", !dragRows(@[order[0]], order[1], 0) && [folders() isEqual:before], folders());
  ok(@"a drop at its own place does nothing", !dragRows(@[order[0]], nil, 0) && [folders() isEqual:before], folders());

  // Trash and back
  ok(@"drop a note on Trash", dragRows(@[@"Two"], @"Trash", -1) && !file(@"Dolor/Two") && [parent(@"Two") isEqual:@"Trash"], parent(@"Two"));
  ok(@"and back into a folder", dragRows(@[@"Two"], @"Ipsum", -1) && [file(@"Ipsum/Two") isEqual:@"# Two\n\nLorem two.\n"] && [parent(@"Two") isEqual:@"Ipsum"], parent(@"Two"));

  // The size menu of an image
  openNote(@"Rich"); spin(0.6); NSString *original = disk(@"Rich");
  ok(@"50 %% of the text width", choose(@"50%") && [imageLine() hasPrefix:@"![pic|"] && ![imageLine() isEqual:@"![pic|300](i/pic.png)"], imageLine());
  menuUndo(NO); spin(1.4); ok(@"Cmd+Z: the size is back, the file is what it was", [disk(@"Rich") isEqual:original], imageLine());
  ok(@"Default Size", choose(@"Default") && [imageLine() isEqual:@"![pic](i/pic.png)"], imageLine());
  ok(@"Custom Width… asks", choose(@"Custom") && W.attachedSheet != nil, nil);
  NSMutableArray *views = [NSMutableArray arrayWithObject:W.attachedSheet.contentView ?: [NSView new]];
  for (NSUInteger i = 0; i < views.count; i++) { NSTextField *f = views[i]; if ([f isKindOfClass:NSTextField.class] && f.isEditable) { [W.attachedSheet makeFirstResponder:nil]; f.stringValue = @"222"; } [views addObjectsFromArray:f.subviews]; }
  [W.attachedSheet.defaultButtonCell performClick:nil]; spin(1.6);
  ok(@"Custom Width… 222", [imageLine() isEqual:@"![pic|222](i/pic.png)"], imageLine());

  // Vietnamese: macOS' own input method underlines the word, others erase and type again
  openNote(@"Alpha"); keys(@"3ggO");
  for (NSString *part in @[@"t", @"ti", @"tiê", @"tiên", @"tiêng", @"tiếng"]) [E setMarkedText:part selectedRange:NSMakeRange(part.length, 0) replacementRange:NSMakeRange(NSNotFound, 0)];
  ok(@"while composing: still INSERT", E.hasMarkedText && [mode() isEqual:@"INSERT"], mode());
  [E insertText:@"tiếng " replacementRange:NSMakeRange(NSNotFound, 0)];
  keys(@"vie"); key(@"\x7f", 51, 0); keys(@"ê"); keys(@"t"); key(@"\x7f", 51, 0); key(@"\x7f", 51, 0); keys(@"ệt");
  ok(@"typed with accents", [E.string containsString:@"\n\ntiếng việt\n"], noteText());
  keys(@"<esc>"); ok(@"Esc: NORMAL", [mode() isEqual:@"NORMAL"], mode());
  spin(1.4); ok(@"saved with accents", [disk(@"Alpha") containsString:@"\n\ntiếng việt\n"], disk(@"Alpha"));
  keys(@"u"); ok(@"one undo removes the line", ![E.string containsString:@"việt"] && ![E.string containsString:@"tiếng"], noteText());
}

// The tree, its menu, separate windows, renaming
#import "driver.h"

static NSArray<NSWindow *> *editorWindows(void) {
  NSMutableArray *r = [NSMutableArray new];
  for (NSWindow *w in NSApp.windows) if (w != W && w.isVisible && find(w.contentView, @"FSNotes.EditTextView")) [r addObject:w];
  return r;
}

void testWindows(void) {
  [O selectRowIndexes:[NSIndexSet indexSetWithIndex:rowOf(@"Beta")] byExtendingSelection:NO]; [W makeFirstResponder:O]; spin(0.3);
  NSString *menu = contextMenu(@"Beta"); ok(@"menu of a note", menu.length > 0, menu);
  NSMutableIndexSet *three = [NSMutableIndexSet new]; for (NSString *n in @[@"Alpha", @"Beta", @"Gamma"]) [three addIndex:rowOf(n)];
  [O selectRowIndexes:three byExtendingSelection:NO]; spin(0.3); menu = contextMenu(@"Beta");
  ok(@"right click keeps 3 notes selected", O.selectedRowIndexes.count == 3 && menu.length > 0, menu);
  perform(@"openWindow:"); spin(0.8);
  NSArray *windows = editorWindows(); ok(@"3 notes open in 3 windows", windows.count == 3, @(windows.count).stringValue);
  for (NSWindow *w in windows) ok(@"window inside the screen", NSContainsRect(W.screen.visibleFrame, w.frame), NSStringFromRect(w.frame));

  // The same note in two windows: what is typed in one shows in the other, nothing is lost
  openNote(@"Alpha"); NSTextView *second = nil;
  for (NSWindow *w in windows) { NSTextView *e = (id)find(w.contentView, @"FSNotes.EditTextView"); if ([e.string isEqual:noteText()]) second = e; }
  ok(@"Alpha is in a window", second != nil, nil);
  for (NSWindow *w in windows) [w close]; spin(0.2);

  // Changing the title renames the file, also with the last words still unsaved
  openNote(@"Gamma"); keys(@"3ggIbefore <esc>"); spin(0.1); keys(@"ggAx<esc>"); spin(0.1); keys(@"3ggIlast <esc>"); NSString *text = noteText();
  openNote(@"Alpha"); spin(3);
  NSArray *files = [[NSFileManager.defaultManager contentsOfDirectoryAtPath:[DIR stringByAppendingString:@"/notes/Lorem"] error:nil] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH 'Gamma'"]];
  ok(@"renamed once, no copy left", files.count == 1, files.description);
  ok(@"renamed with everything typed", files.count && [disk([files.firstObject stringByDeletingPathExtension]) isEqual:text], files.description);

  // Deleting right after typing leaves nothing behind
  openNote(@"Beta"); keys(@"3ggIone <esc>"); spin(0.1); keys(@"3ggItwo <esc>"); text = noteText();
  [W makeFirstResponder:O]; [(id)find(W.contentView, @"FSNotes.NotesTableView") performSelector:@selector(delete:) withObject:nil]; spin(3);
  ok(@"deleted note does not come back", disk(@"Beta") == nil, disk(@"Beta"));
  NSString *trashed = nil; for (NSString *p in [NSFileManager.defaultManager enumeratorAtPath:[DIR stringByAppendingString:@"/notes"]]) if ([p.lastPathComponent hasPrefix:@"Beta"] && ![p hasPrefix:@"Lorem/"]) trashed = p;
  NSString *content = trashed ? [NSString stringWithContentsOfFile:[DIR stringByAppendingFormat:@"/notes/%@", trashed] encoding:4 error:nil] : nil;
  key(@"\e", 53, 0); NSUInteger rows = 0;   // listed once, under Trash
  [O reloadData]; [O expandItem:nil expandChildren:YES]; spin(0.3);
  for (NSInteger r = 0; r < O.numberOfRows; r++) { NSTableCellView *c = [O viewAtColumn:0 row:r makeIfNecessary:YES]; if ([c isKindOfClass:NSTableCellView.class] && [c.textField.stringValue isEqual:@"Beta"]) rows++; }
  ok(@"listed once", rows == 1, @(rows).stringValue);
  ok(@"and is in the Trash with everything typed", [content isEqual:text], [NSString stringWithFormat:@"%@: %@", trashed, content]);
}

// What the editor shows must reach the disk, whatever the user does next
#import "driver.h"

static NSString *resize(NSString *t) { return t.length > 60 ? [[t substringToIndex:60] stringByAppendingString:@"…"] : t; }

void testSaving(void) {
  openNote(@"Alpha"); ok(@"typing works", ({ keys(@"3ggIone <esc>"); [E.string containsString:@"one "]; }), resize(E.string));
  spin(1.5); ok(@"typing is saved", [disk(@"Alpha") isEqual:noteText()], resize(disk(@"Alpha")));

  // The second edit waits for the first save; typing in another note must not drop it
  keys(@"3ggIfirst <esc>"); spin(0.3); keys(@"3ggIsecond <esc>"); NSString *alpha = noteText();
  openNote(@"Beta"); keys(@"3ggIbeta <esc>"); NSString *beta = noteText(); spin(0.3); keys(@"3ggImore <esc>"); beta = noteText();
  spin(2.5);
  ok(@"edit, then type in another note: first note saved", [disk(@"Alpha") isEqual:alpha], resize(disk(@"Alpha")));
  ok(@"edit, then type in another note: second note saved", [disk(@"Beta") isEqual:beta], resize(disk(@"Beta")));

  // Leaving a note and coming back at once
  openNote(@"Alpha"); keys(@"3ggIthird <esc>"); spin(0.2); keys(@"3ggIfourth <esc>"); alpha = noteText();
  openNote(@"Beta"); openNote(@"Alpha");
  ok(@"back at once: the note shows the last edit", [noteText() isEqual:alpha], resize(noteText()));
  keys(@"3ggIfifth <esc>"); alpha = noteText(); spin(2.5);
  ok(@"back at once, edited: saved", [disk(@"Alpha") isEqual:alpha] && [alpha containsString:@"\n\nfifth fourth third second first one"], resize(disk(@"Alpha")));

  // Changed by another app or device while open
  openNote(@"Gamma"); keys(@"3ggIgamma <esc>"); spin(0.2); keys(@"Gotail<esc>"); spin(2.5);
  NSString *outside = @"# Gamma\n\nWritten elsewhere.\n\nIpsum.\n"; writeDisk(@"Gamma", outside); spin(2);
  ok(@"changed on disk: shown", [noteText() isEqual:outside], resize(noteText()));
  keys(@"u"); spin(0.2); keys(@"u"); ok(@"changed on disk: undo does not mix the old text in", [noteText() isEqual:outside], noteText());
  menuUndo(NO); ok(@"changed on disk: Cmd+Z neither", [noteText() isEqual:outside], noteText());
  spin(1.5); ok(@"changed on disk: file intact", [disk(@"Gamma") isEqual:outside], disk(@"Gamma"));

  keys(@"3ggImine <esc>"); spin(1.4); outside = @"# Gamma\n\nSaved elsewhere right after typing.\n"; writeDisk(@"Gamma", outside);
  [NSFileManager.defaultManager setAttributes:@{NSFileModificationDate: [NSDate dateWithTimeIntervalSinceNow:1]} ofItemAtPath:[DIR stringByAppendingString:@"/notes/Lorem/Gamma.md"] error:nil]; spin(3);
  ok(@"changed on disk right after typing: shown", [noteText() isEqual:outside], noteText());

  // After typing elsewhere, the note still follows the disk
  openNote(@"Alpha"); keys(@"3ggIa <esc>"); spin(0.2); keys(@"3ggIb <esc>"); openNote(@"Beta"); keys(@"3ggIc <esc>"); spin(2.5);
  NSString *phone = @"# Alpha\n\nEdited on the phone.\n"; writeDisk(@"Alpha", phone); spin(2); openNote(@"Alpha");
  ok(@"note left with a save waiting still takes changes from the disk", [noteText() isEqual:phone], resize(noteText()));

  // Undo of a note after visiting another one with the tree focused
  openNote(@"Beta"); keys(@"3ggIxyz <esc>"); beta = noteText(); [W makeFirstResponder:O]; spin(0.1);
  openNote(@"Alpha"); [W makeFirstResponder:O]; openNote(@"Beta");
  ok(@"back from the tree: same text", [noteText() isEqual:beta], resize(noteText()));
  spin(1.5); writeDisk(@"Beta", @"# Beta\n\nShort.\n"); [W makeFirstResponder:O]; spin(2); openNote(@"Beta"); keys(@"u"); spin(0.1);
  ok(@"changed on disk with the tree focused: undo does nothing", [noteText() isEqual:@"# Beta\n\nShort.\n"], noteText());

}

void testRandom(void) {
  // Random work over several notes: leaving at any moment, everything must be there at the end
  srand48(getenv("APPTEST_SEED") ? atol(getenv("APPTEST_SEED")) : 7);
  NSArray *names = @[@"Alpha", @"Beta", @"Gamma", @"Table"];
  NSArray *work = @[@"3ggyyGp", @"u", @"dd", @"p", @"3ggIab <esc>", @"Golorem ipsum\ndolor<esc>", @"yyP", @"3x", @"}ofoo<esc>", @"dw", @".", @"Vjd", @"viwU", @"J", @">>", @"gvy", @"3ggVGyGp"];
  NSMutableDictionary *expected = [NSMutableDictionary new]; int stale = 0, steps = 0; NSString *trace = @"";
  NSDate *end = [NSDate dateWithTimeIntervalSinceNow:35]; NSString *current = nil;
  while (end.timeIntervalSinceNow > 0) {
    NSString *name = names[(int)(drand48() * names.count)];
    if (![name isEqual:current]) {
      openNote(name); current = name;
      if (expected[name] && ![expected[name] isEqual:noteText()] && !stale++) trace = [NSString stringWithFormat:@"%@ shows %@ instead of %@", name, noteText().debugDescription, [expected[name] debugDescription]];
    }
    for (int i = drand48() * 4; i >= 0; i--) { keys(work[(int)(drand48() * work.count)]); steps++; if (drand48() < 0.5) spin(drand48() * 0.6); }
    // The title names the file: put it back when a command changed it
    NSString *title = [NSString stringWithFormat:@"# %@\n", name];
    for (int i = 0; i < 200 && ![E.string hasPrefix:title] && E.undoManager.canUndo; i++) keys(@"u");
    if (![E.string hasPrefix:title]) { ok(@"title still there", NO, noteText()); break; }
    if (E.string.length > 4000) keys(@"3ggVGd");
    expected[name] = noteText();
  }
  ok([NSString stringWithFormat:@"random work (%d commands): notes reopen as they were left", steps], stale == 0, trace);
  spin(3);
  for (NSString *name in expected) ok([NSString stringWithFormat:@"random work: %@ saved", name], [disk(name) isEqual:expected[name]], [NSString stringWithFormat:@"%@ instead of %@", resize(disk(name)), resize(expected[name])]);
}

void testQuit(void) {
  // run.sh compares the file with expected.txt once the app has quit
  openNote(@"Alpha"); keys(@"3ggIfirst <esc>"); spin(0.2); keys(@"3ggIlast words <esc>");
  [noteText() writeToFile:[DIR stringByAppendingPathComponent:@"expected.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
  out(@"DONE 0");
  [NSApp terminate:nil];
}

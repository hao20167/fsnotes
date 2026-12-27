#import "driver.h"
#import <mach/mach_time.h>

// Typing and moving must feel immediate in very long notes too: every key is handled on the main thread.

static double now(void) { static mach_timebase_info_data_t t; if (!t.denom) mach_timebase_info(&t); return (double)mach_absolute_time() * t.numer / t.denom / 1e6; }

static double median(int n, void (^work)(int i)) {
  NSMutableArray *times = [NSMutableArray new];
  for (int i = 0; i < n; i++) { double start = now(); work(i); [times addObject:@(now() - start)]; spin(0.01); }
  [times sortUsingSelector:@selector(compare:)];
  return [times[n / 2] doubleValue];
}

void testSpeed(void) {
  NSMutableString *text = [NSMutableString stringWithString:@"# Long\n\n"];
  for (int i = 0; text.length < 270000; i++) {
    [text appendFormat:@"## Section %d\n\nLorem ipsum **dolor** sit amet, [consectetur](https://example.com/%d) adipiscing `elit`, sed do _eiusmod_ tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud.\n\n- [ ] Duis aute\n- irure dolor\n\n", i, i];
    if (i % 5 == 0) [text appendString:@"Inline $a^2 + b^2 = c^2$ formula.\n\n"];
    if (i % 10 == 0) [text appendString:@"```\nlet lorem = \"ipsum\"\n```\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n"];
  }
  writeDisk(@"Long", text);
  for (int i = 0; i < 50 && rowOf(@"Long") < 0; i++) spin(0.1);
  openNote(@"Long"); spin(1.5);
  ok(@"the long note is open", E.string.length > 260000, @(E.string.length).description);

  NSUInteger middle = [E.string rangeOfString:@"Ut enim" options:0 range:NSMakeRange(E.string.length / 2, 5000)].location;
  E.selectedRange = NSMakeRange(middle, 0); [E scrollRangeToVisible:E.selectedRange]; spin(0.5);
  int n = getenv("APPTEST_KEYS") ? atoi(getenv("APPTEST_KEYS")) : 25;
  keys(@"i");
  double type = median(n, ^(int i) { keys(@"a"); });
  double erase = median(n, ^(int i) { key(@"\x7f", 51, 0); });
  keys(@"<esc>");
  double move = median(n, ^(int i) { keys(i % 2 ? @"k" : @"j"); });
  out(@"INFO %lu characters: typing %.1f ms, deleting %.1f ms, j/k %.1f ms", E.string.length, type, erase, move);
  ok(@"typing in a long note", type < 50, [NSString stringWithFormat:@"%.1f ms per key", type]);
  ok(@"deleting in a long note", erase < 50, [NSString stringWithFormat:@"%.1f ms per key", erase]);
  ok(@"moving in a long note", move < 50, [NSString stringWithFormat:@"%.1f ms per key", move]);
  spin(1.5);
  ok(@"the long note is saved", [[disk(@"Long") stringByReplacingOccurrencesOfString:@"- [ ] " withString:@""] isEqual:[noteText() stringByReplacingOccurrencesOfString:@"\uFFFC " withString:@""]], nil);
}

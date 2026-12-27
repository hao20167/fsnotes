#import "driver.h"

// Hidden Markdown syntax, formulas and tables are only updated where the text changed. After any
// edit the editor must look as if it had gone through the whole note.
// APPTEST_DUMP=<file> also writes what is shown after every step, to compare two versions of the app.

static NSString *shown(void) {
  NSTextStorage *t = E.textStorage; NSMutableString *s = [NSMutableString new];
  [t enumerateAttributesInRange:NSMakeRange(0, t.length) options:0 usingBlock:^(NSDictionary *a, NSRange r, BOOL *stop) {
    NSColor *c = [a[NSForegroundColorAttributeName] colorUsingColorSpace:NSColorSpace.sRGBColorSpace]; NSFont *f = a[NSFontAttributeName];
    NSString *look = [NSString stringWithFormat:@"%@%@%@ %.2f/%.2f/%.2f/%.2f %@ %.0f", a[@"concealedSyntaxHidden"] ? ([a[@"concealedSyntaxHidden"] boolValue] ? @"hidden" : @"revealed") : @"text",
      a[@"collapsedCodeFence"] ? ([a[@"collapsedCodeFence"] boolValue] ? @" fence" : @" open fence") : @"", a[@"fsMathPreview"] ? @" preview" : @"",
      c.redComponent, c.greenComponent, c.blueComponent, c.alphaComponent, f.fontName, f.pointSize];
    NSRange last = [s rangeOfString:@"\n" options:NSBackwardsSearch range:NSMakeRange(0, s.length ? s.length - 1 : 0)];
    NSString *line = [s substringFromIndex:last.location == NSNotFound ? 0 : last.location + 1];
    if ([line hasSuffix:[look stringByAppendingString:@"\n"]]) return;   // same look: one run
    [s appendFormat:@"%lu %@\n", r.location, look];
  }];
  return s;
}
static NSString *previews(void) {
  NSTextStorage *t = E.textStorage; NSMutableString *s = [NSMutableString new];
  [t enumerateAttribute:@"fsMathPreview" inRange:NSMakeRange(0, t.length) options:0 usingBlock:^(id render, NSRange r, BOOL *stop) {
    if (render) [s appendFormat:@"%lu %@\n", r.location, [[E.string substringWithRange:r] stringByReplacingOccurrencesOfString:@"\n" withString:@"⏎"]];
  }];
  return s;
}
static void setHiding(BOOL hide) {
  [NSUserDefaults.standardUserDefaults setBool:hide forKey:@"hideMarkdownSyntax"];
  [NSNotificationCenter.defaultCenter postNotificationName:NSTextViewDidChangeSelectionNotification object:E];
}
static NSString *firstDifference(NSString *a, NSString *b) {
  NSArray *x = [a componentsSeparatedByString:@"\n"], *y = [b componentsSeparatedByString:@"\n"];
  for (NSUInteger i = 0; i < MIN(x.count, y.count); i++) if (![x[i] isEqual:y[i]]) return [NSString stringWithFormat:@"%@ | whole note: %@", x[i], y[i]];
  return @"one has more";
}

static void noCompletion(id s, SEL c, id sender) {}   // its list waits for the user

void testDisplay(void) {
  method_setImplementation(class_getInstanceMethod(NSTextView.class, @selector(complete:)), (IMP)noCompletion);
  const char *seed = getenv("APPTEST_SEED"), *dump = getenv("APPTEST_DUMP");
  if (!dump) {
  openNote(@"Beta"); keys(@"Go$a #lorem b$<esc>k"); [E display]; spin(0.3);
  ok(@"a tag inside a formula", [shown() containsString:@"preview"], shown());

  keys(@"Go```\nlorem\n```\nipsum<esc>");   // editing right before and between the backticks
  for (NSUInteger i = 0; i <= 3; i++) { E.selectedRange = NSMakeRange(at(@"```\nlorem") + i, 0); keys(@"i"); [E insertText:@"`" replacementRange:E.selectedRange]; keys(@"<esc>u"); }
  ok(@"typing between the backticks of a code block", [E.string containsString:@"\n```\nlorem\n```\n"], E.string);

  // A code block right below another one: its fence stays visible while typing in it
  writeDisk(@"Blocks", @"# Blocks\n\n```\nlorem\n```\n```\nipsum\n```\n\ndolor\n"); for (int i = 0; i < 50 && rowOf(@"Blocks") < 0; i++) spin(0.1);
  openNote(@"Blocks"); E.selectedRange = NSMakeRange(at(@"ipsum") + 2, 0); keys(@"iab"); [E insertText:@"c" replacementRange:E.selectedRange];
  id hidden = [E.textStorage attribute:@"concealedSyntaxHidden" atIndex:at(@"```\nip") effectiveRange:nil];
  ok(@"typing in the second of two code blocks: its fence is shown", hidden && ![hidden boolValue], shown());
  keys(@"<esc>gg"); ok(@"outside of them: all fences are hidden", ![shown() containsString:@"open fence"], shown());

  // The caret survives when the text is loaded again under it
  openNote(@"Rich"); E.selectedRange = NSMakeRange(at(@"\n") + 9, 0); spin(0.1); NSUInteger place = E.selectedRange.location;
  openNote(@"Beta"); openNote(@"Rich"); ok(@"back in a note: the caret is where it was", E.selectedRange.location == place, @(E.selectedRange.location).description);
  writeDisk(@"Rich", [disk(@"Rich") stringByAppendingString:@"\nAdded elsewhere.\n"]); spin(2);
  ok(@"changed on disk while open: the caret stays", [E.string containsString:@"Added elsewhere"] && E.selectedRange.location == place, @(E.selectedRange.location).description);
  }

  srandom(seed ? atoi(seed) : 11);
  writeDisk(@"Display", @"# Display\n\nLorem **ipsum** dolor `sit` amet, [link](https://example.com) and $a^2$.\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\nSed _do_ eiusmod.\n\n$$\nx + y\n$$\n\n```\nlet a = 1\n```\n\nUt **enim** $b_1$ ad \\(c\\) minim.\n\n## Veniam\n\n- quis **nostrud**\n- `code` $d$\n\n```swift\nlet b = 2\n```\n\n| C |\n|---|\n| $e$ |\n\nDuis ~~aute~~ irure.\n");
  for (int i = 0; i < 50 && rowOf(@"Display") < 0; i++) spin(0.1);
  openNote(@"Display"); spin(0.5);
  NSMutableString *all = [NSMutableString new]; NSMutableArray *wrong = [NSMutableArray new]; int checked = 0, revealed = 0;
  NSArray *snippets = @[@"$", @"$$", @"$z$", @"\n", @"\n\n", @"|", @"| x | y |\n|---|---|\n", @"---", @"```\n", @"`", @"**", @"_", @"[a](b)", @"\\(", @"\\)", @"lorem ", @"# ", @"- ", @"5", @" "];
  NSArray *commands = @[@"x", @"dd", @"p", @"P", @"yy", @"J", @"u", @"u", @"o<esc>", @"dw", @"Vjd", @"3x", @"D", @"j", @"k", @"}", @"{", @"w", @"g-"];
  int steps = getenv("APPTEST_STEPS") ? atoi(getenv("APPTEST_STEPS")) : 260;
  for (int i = 0; i < steps; i++) {
    NSString *did;
    if (random() % 3 == 0) E.selectedRange = NSMakeRange(E.string.length > 12 ? 12 + random() % (E.string.length - 11) : 0, 0);
    if (random() % 2) {
      did = snippets[random() % snippets.count];
      keys(@"i"); [E insertText:did replacementRange:E.selectedRange]; keys(@"<esc>");
    } else { did = commands[random() % commands.count]; keys(did); }
    if (E.string.length < 150) keys(@"uuuu");
    NSString *now = shown();
    [all appendFormat:@"== %d %@ at %lu, %lu characters\n%@text: %@\n", i, did.debugDescription, E.selectedRange.location, E.string.length, now, [E.string stringByReplacingOccurrencesOfString:@"\n" withString:@"⏎"]];
    if (dump) { FILE *h = fopen(dump, i ? "a" : "w"); fputs(all.UTF8String, h); fclose(h); [all setString:@""]; continue; }
    if (i % 5 == 4) {   // another setting makes the app go through the whole note
      setHiding(NO); NSString *open = shown();
      if (![open containsString:@"hidden"]) revealed++;
      else {
        NSString *line = nil; for (NSString *l in [open componentsSeparatedByString:@"\n"]) if ([l containsString:@"hidden"]) { line = l; break; }
        NSUInteger where = line.integerValue; NSRange near = NSIntersectionRange(NSMakeRange(where > 25 ? where - 25 : 0, 60), NSMakeRange(0, E.string.length));
        [wrong addObject:[NSString stringWithFormat:@"step %d (%@), still hidden when nothing should be: %@ in %@, caret %lu", i, did, line, [E.string substringWithRange:near].debugDescription, E.selectedRange.location]];
      }
      setHiding(YES); NSString *whole = shown();
      if (![whole isEqual:now]) [wrong addObject:[NSString stringWithFormat:@"step %d (%@), syntax: %@", i, did, firstDifference(now, whole)]];
      checked++;
    }
    if (i % 5 == 0) {   // another note makes it read all formulas again
      NSUInteger caret = E.selectedRange.location; NSString *text = noteText(), *formulas = previews();
      openNote(@"Beta"); openNote(@"Display"); spin(0.05);
      if (![E.string isEqual:text]) [wrong addObject:[NSString stringWithFormat:@"step %d: other text", i]];
      else if (E.selectedRange.location != caret) [wrong addObject:[NSString stringWithFormat:@"step %d: the caret was at %lu, now %lu", i, caret, E.selectedRange.location]];
      else if (![previews() isEqual:formulas]) [wrong addObject:[NSString stringWithFormat:@"step %d (%@), formulas: %@", i, did, firstDifference(formulas, previews())]];
    }
  }
  if (dump) { ok(@"written", YES, nil); return; }
  [all writeToFile:[DIR stringByAppendingString:@"/steps.txt"] atomically:YES encoding:4 error:nil];   // kept when a test fails
  ok([NSString stringWithFormat:@"%d random edits: hidden syntax and formulas are right", steps], checked > 40 && revealed == checked && !wrong.count, wrong.description);
}

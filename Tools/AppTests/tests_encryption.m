// Encrypted notes: what is typed must be in the encrypted file, also when several are open
#import "driver.h"

static void fill(NSView *v, NSString *password) {
  if ([v isKindOfClass:NSSecureTextField.class]) ((NSSecureTextField *)v).stringValue = password;
  for (NSView *x in v.subviews) fill(x, password);
}
static void answer(NSString *password) {
  for (int i = 0; i < 40 && !W.attachedSheet; i++) spin(0.05);
  NSWindow *sheet = W.attachedSheet; if (!sheet) { ok(@"password asked", NO, nil); return; }
  spin(0.1); fill(sheet.contentView, password);
  NSMutableArray *queue = [NSMutableArray arrayWithObject:sheet.contentView];
  while (queue.count) { NSView *v = queue[0]; [queue removeObjectAtIndex:0]; if ([v isKindOfClass:NSButton.class] && [((NSButton *)v).title isEqual:@"OK"]) { [(NSButton *)v performClick:nil]; break; } [queue addObjectsFromArray:v.subviews]; }
  for (int i = 0; i < 60 && W.attachedSheet; i++) spin(0.05);
  spin(0.8);
}
static BOOL isEncrypted(NSString *title) { return [NSFileManager.defaultManager fileExistsAtPath:[DIR stringByAppendingFormat:@"/notes/Lorem/%@.etp", title]]; }

void testEncryption(void) {
  for (NSString *name in @[@"Alpha", @"Beta"]) {
    openNote(name); keys(@"3ggIsecret <esc>"); NSString *text = noteText();
    perform(@"toggleNotesLock:"); answer(@"lorem"); spin(0.5);
    ok([name stringByAppendingString:@": encrypted, the plain file is gone"], isEncrypted(name) && !disk(name), disk(name));
    openNote(name); perform(@"toggleNotesLock:"); answer(@"lorem"); openNote(name);
    ok([name stringByAppendingString:@": unlocked with everything typed right before"], [noteText() isEqual:text], noteText());
  }
  // Typing in both, quickly one after the other: each one's file must get its last text
  openNote(@"Alpha"); keys(@"3ggIone <esc>"); spin(0.1); keys(@"3ggItwo <esc>"); NSString *alpha = noteText();
  openNote(@"Beta"); keys(@"3ggIthree <esc>"); spin(0.1); keys(@"3ggIfour <esc>"); NSString *beta = noteText();
  spin(0.2); perform(@"toggleNotesLock:"); spin(0.3); ok(@"Beta locked", noteText().length == 0, noteText());
  openNote(@"Alpha"); keys(@"3ggIfive <esc>"); alpha = noteText(); perform(@"toggleNotesLock:"); spin(0.3); ok(@"Alpha locked", noteText().length == 0, noteText());
  spin(2);
  ok(@"no plain text left behind", !disk(@"Alpha") && !disk(@"Beta"), nil);
  openNote(@"Alpha"); perform(@"toggleNotesLock:"); answer(@"lorem"); openNote(@"Alpha"); ok(@"Alpha: last text encrypted", [noteText() isEqual:alpha], noteText());
  openNote(@"Beta"); perform(@"toggleNotesLock:"); answer(@"lorem"); openNote(@"Beta"); ok(@"Beta: last text encrypted", [noteText() isEqual:beta], noteText());
  NSString *shared = [DIR stringByAppendingString:@"/tmp/Encryption"];
  ok(@"unlocked copies are in the folder of this run", [NSFileManager.defaultManager fileExistsAtPath:shared], shared);
}

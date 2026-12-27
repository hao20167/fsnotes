// Drives the real app from inside its process: loaded with DYLD_INSERT_LIBRARIES by run.sh
// into a copy of the app that has its own bundle id, home, notes and clipboard.
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#import <objc/message.h>

extern NSString *DIR;           // folder of this run: notes/, home/, result.txt
extern NSWindow *W;
extern NSTextView *E;           // the editor
extern NSOutlineView *O;        // the tree
extern NSPasteboard *clipboard; // private: the user's clipboard is never touched

void out(NSString *format, ...);
void ok(NSString *name, BOOL passed, NSString *detail);
void spin(double seconds);      // lets the app run

// Notes (by title or file name in notes/Lorem)
NSInteger rowOf(NSString *title);
void openNote(NSString *title);
NSString *disk(NSString *title);
void writeDisk(NSString *title, NSString *text);
NSString *noteText(void);       // the text of the editor as it must be on disk (no images or tasks)
NSInteger rowOf(NSString *title);

// Keys and mouse
void key(NSString *character, int code, NSEventModifierFlags flags);
void keys(NSString *characters);   // "ihello<esc>dd", quick
void arrow(unichar character, int code, NSEventModifierFlags flags);
void menuUndo(BOOL redo);
NSUInteger at(NSString *text);
NSPoint pt(NSUInteger character, BOOL rightEdge);
NSEvent *mouse(NSEventType type, NSPoint point, int clicks);
void drag(NSPoint from, NSPoint to);
void dragText(NSString *text);
void click(NSPoint point, int clicks);
NSString *contextMenu(NSString *title);

// State
NSString *mode(void);           // NORMAL, INSERT, VISUAL, V-LINE
NSString *clip(void);
void setClip(NSString *text);
NSView *find(NSView *view, NSString *className);
void perform(NSString *selector);  // a menu action, sent like the menu does
NSString *js(NSString *code);   // in the preview
void shot(NSView *view, NSString *name);

@interface NSObject (FSNotes)
- (void)moveSelectedLinesDown:(id)sender;
@end

void testEditing(void);
void testSaving(void);
void testRandom(void);
void testQuit(void);
void testEncryption(void);
void testPreview(void);
void testWindows(void);
void testSpeed(void);
void testDisplay(void);
void testDragging(void);

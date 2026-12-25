#import <AppKit/AppKit.h>

// Track only the selection gesture while the system picker owns the pointer.
@interface ShotLocation : NSObject
- (void)record:(NSEvent *)event;
- (void)start;
- (void)stop;
- (NSRect)sourceForImage:(NSImage *)image;
@end

NSScreen *shotScreen(NSRect source);
NSRect editorFrame(NSSize size, NSRect source, NSRect visible);

#import "Bridge.h"

typedef bloodshot_ShotEffects ShotEffects;
@interface ShotArrival : NSAnimation
- (void)present;
- (void)cancel;
@end
ShotArrival *newArrival(NSWindow *window, NSScreen *screen, CGImageRef image, NSRect source, NSRect target, ShotEffects effects);
void smokeArrival(NSWindow *window, CGImageRef image);

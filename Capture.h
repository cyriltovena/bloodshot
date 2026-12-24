#import <AppKit/AppKit.h>

// Track only the selection gesture while the system picker owns the pointer.
@interface ShotLocation : NSObject
- (void)start;
- (void)stop;
- (NSRect)sourceForImage:(NSImage *)image;
@end

NSScreen *shotScreen(NSRect source);
NSRect editorFrame(NSSize size, NSRect source, NSRect visible);

typedef struct {
    BOOL flight, screen;
    CGFloat durationScale;
} ShotEffects;

@interface ShotArrival : NSAnimation
- (instancetype)initWithWindow:(NSWindow *)window
                        screen:(NSScreen *)screen
                         image:(CGImageRef)image
                        source:(NSRect)source
                        target:(NSRect)target
                       effects:(ShotEffects)effects;
- (void)present;
- (void)cancel;
+ (void)smokeWithWindow:(NSWindow *)window image:(CGImageRef)image;
@end

#import <MetalKit/MetalKit.h>

// Transparent, non-interactive layer between the editor background and its controls.
@interface BloodFlow : MTKView
+ (instancetype)underControlsOf:(NSView *)view;
@property CGFloat durationScale;
- (void)moveTo:(NSPoint)point avoiding:(NSRect)image;
- (void)lift;
- (void)stop;
- (void)preview;
+ (void)smoke;
@end

#import "Capture.h"
#import "Bridge.h"
#import <QuartzCore/QuartzCore.h>

NSScreen *shotScreen(NSRect source) {
    bloodshot_Bounds bounds = bloodRect(source);
    return (__bridge NSScreen *)bs_display(&bounds);
}

NSRect editorFrame(NSSize size, NSRect source, NSRect visible) {
    bloodshot_Bounds shot = bloodRect(source), screen = bloodRect(visible);
    return nativeRect(bs_window(size.width, size.height, &shot, &screen));
}

#import <objc/runtime.h>
ShotArrival *newArrival(NSWindow *window, NSScreen *screen, CGImageRef image, NSRect source, NSRect target, ShotEffects effects) {
    bloodshot_Bounds from = bloodRect(source), to = bloodRect(target);
    return (__bridge ShotArrival *)bs_new_flight((__bridge bloodshot_NativeWindow *)window,
        (__bridge bloodshot_Display *)screen, (bloodshot_Raster *)image, &from, &to, &effects);
}

static id attachment(id obj, const char *name) {
    return objc_getAssociatedObject(obj, sel_registerName(name));
}

void smokeArrival(NSWindow *window, CGImageRef image) {
    NSSize size = NSMakeSize(1020, 640);
    for (NSScreen *screen in NSScreen.screens) {
        NSRect area = NSMakeRect(NSMaxX(screen.frame) - 330, NSMaxY(screen.frame) - 160, 300, 100);
        NSCAssert(shotScreen(area) == screen, @"wrong capture display");
        ShotLocation *gesture = [NSClassFromString(@"BSShotLocation") new];
        for (int i = 0; i < 2; i++) {
            NSPoint p = i ? area.origin : NSMakePoint(NSMaxX(area), NSMaxY(area));
            [gesture record:[NSEvent mouseEventWithType:i ? NSEventTypeLeftMouseUp : NSEventTypeLeftMouseDown
                                               location:p
                                          modifierFlags:0
                                              timestamp:0
                                           windowNumber:0
                                                context:nil
                                            eventNumber:i
                                             clickCount:1
                                               pressure:1]];
        }
        NSImage *photo = [[NSImage alloc] initWithCGImage:image size:NSZeroSize];
        NSRect source = [gesture sourceForImage:photo];
        NSCAssert(NSEqualPoints(source.origin, area.origin) &&
                      NSWidth(source) * screen.backingScaleFactor == CGImageGetWidth(image),
                  @"use the release corner and the capture display's scale");
        NSRect placed = editorFrame(size, area, screen.visibleFrame);
        NSCAssert(NSContainsRect(screen.visibleFrame, placed), @"editor crosses the Dock or menu bar");
        ShotArrival *run = newArrival(window, screen, image, area, NSInsetRect(placed, 40, 40), (ShotEffects){YES, YES, 1});
        NSPanel *overlay = attachment(run, "bsOverlay");
        CALayer *tile = attachment(run, "bsTile");
        CAGradientLayer *wash = attachment(run, "bsWash");
        run.currentProgress = .5;
        NSCAssert(NSEqualRects(overlay.frame, screen.frame) && overlay.ignoresMouseEvents &&
                      window.alphaValue > 0 && window.alphaValue < 1,
                  @"display transition");
        CAShapeLayer *rim = (CAShapeLayer *)attachment(run, "bsEdge");
        CAShapeLayer *gloss = (CAShapeLayer *)rim.sublayers.firstObject;
        NSCAssert(wash.colors.count == 3 && wash.locations.count == 3 &&
                      rim.path && gloss.path && rim.position.y == NSHeight(screen.frame) &&
                      CGRectGetWidth(CGPathGetBoundingBox(rim.path)) == NSWidth(screen.frame) &&
                      tile.borderWidth > 0 && tile.shadowRadius == 18,
                  @"missing edge, gradient, or tile");
        [run cancel];
        NSCAssert(!attachment(run, "bsOverlay") && !tile.contents && window.alphaValue == 1, @"interrupted transition");
        for (int i = 0; i < 3; i++) {
            ShotEffects options = {i == 1, i == 2, .7};
            ShotArrival *single = newArrival(window, screen, image, area, placed, options);
            if (!i) {
                NSCAssert(!single, @"disabled effects must not create an overlay");
                continue;
            }
            single.currentProgress = .5;
            NSCAssert((attachment(single, "bsTile") != nil) == options.flight && (attachment(single, "bsEdge") != nil) == options.screen &&
                          (window.alphaValue < 1) == options.flight &&
                          fabs(single.duration - .52 * .7) < .001,
                      @"independent capture effects");
            single.currentProgress = 1;
            NSCAssert(!attachment(single, "bsOverlay") && window.alphaValue == 1, @"completed transition");
        }
    }
}

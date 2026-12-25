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

static bloodshot_Selection selection(NSPoint down, NSPoint up, BOOL started) {
    bloodshot_Point a = bloodPoint(down), b = bloodPoint(up);
    return bs_selection(&a, &b, started);
}

static NSRect shotRect(bloodshot_Selection s, NSSize size, NSRect window) {
    bloodshot_Bounds bounds = bloodRect(window);
    return nativeRect(bs_shot(&s, size.width, size.height, &bounds));
}

static NSRect windowAtPoint(NSPoint p) {
    NSInteger number = [NSWindow windowNumberAtPoint:p belowWindowWithWindowNumber:0];
    if (number <= 0)
        return NSZeroRect;
    NSArray *info =
        CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionIncludingWindow, (CGWindowID)number));
    NSDictionary *bounds = info.firstObject[(__bridge NSString *)kCGWindowBounds];
    CGRect rect;
    if (!bounds || !CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)bounds, &rect))
        return NSZeroRect;
    bloodshot_Bounds window = bloodRect(rect);
    return nativeRect(bs_screen_rect(&window));
}

@implementation ShotLocation {
    id monitor;
    NSTimer *timer;
    bloodshot_Picker picker;
}
// Keep sampling until capture ends. The system can consume either button event.
- (void)sample {
    BOOL held = (NSEvent.pressedMouseButtons & 1) != 0;
    bloodshot_Point point = bloodPoint(NSEvent.mouseLocation);
    bs_pointer(&picker, held ? bloodshot_PointerEvent_Held : bloodshot_PointerEvent_Free, &point);
}
- (void)record:(NSEvent *)event {
    NSPoint point = event.locationInWindow;
    if (event.window)
        point = [event.window convertPointToScreen:point];
    bloodshot_Point location = bloodPoint(point);
    bs_pointer(&picker, event.type == NSEventTypeLeftMouseDown ? bloodshot_PointerEvent_Down
                                                              : bloodshot_PointerEvent_Up, &location);
}
- (void)start {
    [self sample];
    __weak ShotLocation *weakSelf = self;
    monitor = [NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown | NSEventMaskLeftMouseUp
                                                     handler:^(NSEvent *event) {
                                                         [weakSelf record:event];
                                                     }];
    timer = [NSTimer scheduledTimerWithTimeInterval:1. / 60
                                            repeats:YES
                                              block:^(__unused NSTimer *t) {
                                                  [weakSelf sample];
                                              }];
}
- (void)stop {
    if (monitor) {
        [NSEvent removeMonitor:monitor];
        monitor = nil;
    }
    if (timer) {
        if (!picker.finished)
            [self sample];
        [timer invalidate];
        timer = nil;
    }
}
- (NSRect)sourceForImage:(NSImage *)image {
    bloodshot_Selection s = bs_selection(&picker.down, &picker.up, picker.started);
    NSScreen *screen = shotScreen(NSMakeRect(s.focus.x, s.focus.y, 1, 1));
    CGImageRef ref = [image CGImageForProposedRect:NULL context:nil hints:nil];
    if (!ref)
        return NSZeroRect;
    NSSize size = NSMakeSize(CGImageGetWidth(ref) / screen.backingScaleFactor,
                             CGImageGetHeight(ref) / screen.backingScaleFactor);
    return shotRect(s, size, s.drag ? NSZeroRect : windowAtPoint(nativePoint(s.up)));
}
@end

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
    NSSize pixels = NSMakeSize(400, 180);
    NSRect shot = NSMakeRect(-1300, 130, 400, 180);
    bloodshot_Selection backwards = selection(NSMakePoint(-901, 308), NSMakePoint(-1300, 130), YES);
    bloodshot_Selection forwards = selection(NSMakePoint(-1297, 134), NSMakePoint(-900, 310), YES);
    NSCAssert(NSEqualRects(shotRect(backwards, pixels, NSZeroRect), shot), @"backwards drag on the left display");
    NSCAssert(NSEqualRects(shotRect(forwards, pixels, NSZeroRect), shot), @"forward drag on the left display");
    NSRect visible = NSMakeRect(-1440, 35, 1440, 860);
    NSSize size = NSMakeSize(1020, 640);
    NSRect frame = editorFrame(size, shot, visible);
    NSCAssert(NSContainsRect(visible, frame) && NSMinX(frame) == NSMinX(visible) + 12 &&
                  NSMinY(frame) == NSMinY(visible) + 12,
              @"visible screen bounds");
    NSCAssert(NSEqualRects(editorFrame(NSMakeSize(2500, 1200), shot, visible), visible),
              @"oversized window must fit the smaller display");
    NSRect target = NSMakeRect(-750, 280, 600, 270);
    bloodshot_Bounds a = bloodRect(shot), b = bloodRect(target);
    NSCAssert(NSEqualRects(nativeRect(bs_arrival(&a, &b, 0).tile), shot) &&
                  NSEqualRects(nativeRect(bs_arrival(&a, &b, 1).tile), target),
              @"shot must land on the canvas");
    for (NSScreen *screen in NSScreen.screens) {
        NSRect area = NSMakeRect(NSMaxX(screen.frame) - 330, NSMaxY(screen.frame) - 160, 300, 100);
        NSCAssert(shotScreen(area) == screen, @"wrong capture display");
        ShotLocation *gesture = [ShotLocation new];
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

#import "Capture.h"
#import <QuartzCore/QuartzCore.h>

NSScreen *shotScreen(NSRect source) {
    NSScreen *screen = NSScreen.mainScreen;
    CGFloat best = 0;
    for (NSScreen *candidate in NSScreen.screens) {
        NSRect overlap = NSIntersectionRect(source, candidate.frame);
        CGFloat area = NSWidth(overlap) * NSHeight(overlap);
        if (area > best) {
            screen = candidate;
            best = area;
        }
    }
    return screen;
}

static NSRect centered(NSSize size, NSPoint point) {
    return NSMakeRect(point.x - size.width / 2, point.y - size.height / 2, size.width, size.height);
}

NSRect editorFrame(NSSize size, NSRect source, NSRect visible) {
    size.width = MIN(size.width, NSWidth(visible));
    size.height = MIN(size.height, NSHeight(visible));
    visible = NSInsetRect(visible, NSWidth(visible) >= size.width + 24 ? 12 : 0,
                          NSHeight(visible) >= size.height + 24 ? 12 : 0);
    NSRect frame = centered(size, NSMakePoint(NSMidX(source), NSMidY(source)));
    frame.origin.x = MAX(NSMinX(visible), MIN(round(NSMinX(frame)), NSMaxX(visible) - size.width));
    frame.origin.y = MAX(NSMinY(visible), MIN(round(NSMinY(frame)), NSMaxY(visible) - size.height));
    return frame;
}

static NSRect selectionRect(NSPoint down, NSPoint up, NSSize size) {
    // Use the captured size and release corner so the first cursor sample can be a little late.
    return NSMakeRect(up.x < down.x ? up.x : up.x - size.width, up.y < down.y ? up.y : up.y - size.height,
                      size.width, size.height);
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
    // Quartz counts down from the top of the primary display. AppKit counts up.
    rect.origin.y = NSMaxY(NSScreen.screens.firstObject.frame) - NSMaxY(rect);
    return rect;
}

@implementation ShotLocation {
    id monitor;
    NSTimer *timer;
    NSPoint down, up;
    BOOL pressed, started;
}
// The picker may consume mouse events. Sample the pointer only until we get a precise release.
- (void)sample {
    BOOL held = (NSEvent.pressedMouseButtons & 1) != 0;
    if (held && !pressed) {
        down = NSEvent.mouseLocation;
        started = YES;
    }
    if (held || pressed || !started)
        up = NSEvent.mouseLocation;
    pressed = held;
}
- (void)record:(NSEvent *)event {
    NSPoint point = event.locationInWindow;
    if (event.window)
        point = [event.window convertPointToScreen:point];
    if (event.type == NSEventTypeLeftMouseDown) {
        down = point;
        started = pressed = YES;
    } else {
        up = point;
        [timer invalidate];
        timer = nil;
    }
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
        [self sample];
        [timer invalidate];
        timer = nil;
    }
}
- (NSRect)sourceForImage:(NSImage *)image {
    // Space can switch between area and window selection after the picker starts.
    BOOL drag = started && hypot(up.x - down.x, up.y - down.y) > 3;
    NSPoint middle = drag ? NSMakePoint((up.x + down.x) / 2, (up.y + down.y) / 2) : up;
    NSScreen *screen = shotScreen(NSMakeRect(middle.x, middle.y, 1, 1));
    CGImageRef ref = [image CGImageForProposedRect:NULL context:nil hints:nil];
    if (!ref)
        return NSZeroRect;
    NSSize size = NSMakeSize(CGImageGetWidth(ref) / screen.backingScaleFactor,
                             CGImageGetHeight(ref) / screen.backingScaleFactor);
    if (drag)
        return selectionRect(down, up, size);
    NSRect window = windowAtPoint(up);
    // A window capture can include a transparent shadow around the window.
    if (!NSIsEmptyRect(window) && fabs(size.width - NSWidth(window)) < 128 &&
        fabs(size.height - NSHeight(window)) < 128)
        return centered(size, NSMakePoint(NSMidX(window), NSMidY(window)));
    return centered(size, up);
}
@end

static CGFloat ease(CGFloat phase, CGFloat start, CGFloat end) {
    CGFloat t = MIN(1, MAX(0, (phase - start) / (end - start)));
    return t * t * (3 - 2 * t);
}

static NSRect flightRect(NSRect source, NSRect target, CGFloat phase) {
    CGFloat t = ease(phase, 0, .65);
    NSPoint center = NSMakePoint(NSMidX(source) + (NSMidX(target) - NSMidX(source)) * t,
                                 NSMidY(source) + (NSMidY(target) - NSMidY(source)) * t);
    return centered(NSMakeSize(NSWidth(source) + (NSWidth(target) - NSWidth(source)) * t,
                               NSHeight(source) + (NSHeight(target) - NSHeight(source)) * t),
                    center);
}

// The curves hang from the top of the display. Keep the middle of the shot clear.
static CAShapeLayer *drips(CGFloat width) {
    NSBezierPath *path = [NSBezierPath bezierPath];
    NSBezierPath *highlights = [NSBezierPath bezierPath];
    [path moveToPoint:NSZeroPoint];
    const CGFloat beads[][3] = {{.022, 7, 44}, {.052, 10, 84}, {.081, 4, 28},  {.145, 6, 49},
                                {.82, 5, 32},  {.891, 6, 38},  {.926, 10, 73}, {.969, 7, 52}};
    for (NSUInteger i = 0; i < sizeof beads / sizeof beads[0]; i++) {
        CGFloat x = width * beads[i][0], r = beads[i][1], y = -beads[i][2];
        [path lineToPoint:NSMakePoint(x - 2 * r, 0)];
        [path curveToPoint:NSMakePoint(x - r, y + r)
             controlPoint1:NSMakePoint(x + r, -5)
             controlPoint2:NSMakePoint(x - r, y + 3 * r)];
        [path curveToPoint:NSMakePoint(x + r, y + r)
             controlPoint1:NSMakePoint(x - r, y - .34 * r)
             controlPoint2:NSMakePoint(x + r, y - .34 * r)];
        [path curveToPoint:NSMakePoint(x + 2 * r, 0)
             controlPoint1:NSMakePoint(x + r, y + 3 * r)
             controlPoint2:NSMakePoint(x - r, -5)];
        [highlights appendBezierPathWithOvalInRect:NSMakeRect(x - .72 * r, y + .69 * r, .29 * r, .65 * r)];
    }
    [path lineToPoint:NSMakePoint(width, 0)];
    [path closePath];
    CAShapeLayer *edge = [CAShapeLayer layer];
    edge.path = path.CGPath;
    edge.fillColor = [NSColor colorWithSRGBRed:.83 green:.012 blue:.11 alpha:.98].CGColor;
    edge.strokeColor = [NSColor colorWithSRGBRed:1 green:.23 blue:.33 alpha:.92].CGColor;
    CAShapeLayer *gloss = [CAShapeLayer layer];
    gloss.path = highlights.CGPath;
    gloss.fillColor = [NSColor colorWithSRGBRed:1 green:.74 blue:.69 alpha:.94].CGColor;
    [edge addSublayer:gloss];
    return edge;
}

@implementation ShotArrival {
    __weak NSWindow *editor;
    NSPanel *overlay;
    CALayer *tile, *edge;
    CAGradientLayer *wash;
    NSRect from, to;
}
- (instancetype)initWithWindow:(NSWindow *)window
                        screen:(NSScreen *)screen
                         image:(CGImageRef)image
                        source:(NSRect)source
                        target:(NSRect)target
                       effects:(ShotEffects)effects {
    if (!effects.screen && !effects.flight)
        return nil;
    if (!(self = [super initWithDuration:.52 * effects.durationScale animationCurve:NSAnimationLinear]))
        return nil;
    self.animationBlockingMode = NSAnimationNonblocking;
    self.frameRate = 60;
    editor = effects.flight ? window : nil;
    NSRect frame = screen.frame;
    from = NSOffsetRect(source, -NSMinX(frame), -NSMinY(frame));
    to = NSOffsetRect(target, -NSMinX(frame), -NSMinY(frame));
    overlay =
        [[NSPanel alloc] initWithContentRect:frame
                                   styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                     backing:NSBackingStoreBuffered
                                       defer:NO];
    overlay.opaque = NO;
    overlay.backgroundColor = NSColor.clearColor;
    overlay.hasShadow = NO;
    overlay.ignoresMouseEvents = YES;
    overlay.hidesOnDeactivate = NO;
    overlay.releasedWhenClosed = NO;
    overlay.level = NSStatusWindowLevel;
    overlay.animationBehavior = NSWindowAnimationBehaviorNone;
    overlay.collectionBehavior =
        NSWindowCollectionBehaviorTransient | NSWindowCollectionBehaviorIgnoresCycle |
        NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorFullScreenAuxiliary;
    overlay.contentView.wantsLayer = YES;
    CALayer *root = overlay.contentView.layer;
    NSColor *blood = [NSColor colorWithSRGBRed:1 green:.025 blue:.16 alpha:1];
    if (effects.screen) {
        wash = [CAGradientLayer layer];
        wash.frame = root.bounds;
        wash.type = kCAGradientLayerRadial;
        wash.startPoint = CGPointMake(.5, .5);
        wash.endPoint = CGPointMake(1.13, 1.13);
        wash.colors = @[
            (id)[blood colorWithAlphaComponent:0].CGColor, (id)[blood colorWithAlphaComponent:.12].CGColor,
            (id)[blood colorWithAlphaComponent:.75].CGColor
        ];
        wash.locations = @[ @0, @.58, @1 ];
        edge = drips(NSWidth(root.bounds));
        [root addSublayer:wash];
        [root addSublayer:edge];
    }
    if (effects.flight) {
        tile = [CALayer layer];
        tile.contents = (__bridge id)image;
        tile.borderColor = blood.CGColor;
        tile.shadowColor = blood.CGColor;
        tile.shadowOffset = CGSizeZero;
        tile.shadowRadius = 18;
        [root insertSublayer:tile atIndex:effects.screen ? 1 : 0];
    }
    return self;
}
- (void)setCurrentProgress:(NSAnimationProgress)phase {
    [super setCurrentProgress:phase];
    if (!overlay)
        return;
    if (phase >= 1) {
        [self clear];
        return;
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CGFloat beat = ease(phase, 0, .16) * (1 - ease(phase, .18, .92));
    wash.opacity = beat;
    edge.position = CGPointMake(0, NSHeight(wash.bounds) + 85 * (1 - ease(phase, 0, .34)));
    edge.opacity = 1 - ease(phase, .32, .82);
    tile.frame = flightRect(from, to, phase);
    tile.borderWidth = 3 * beat;
    tile.shadowOpacity = beat;
    tile.opacity = 1 - ease(phase, .74, .96);
    editor.alphaValue = ease(phase, .39, .74);
    [CATransaction commit];
}
- (void)present {
    self.currentProgress = 0;
    [overlay orderFrontRegardless];
    [self startAnimation];
}
- (void)clear {
    editor.alphaValue = 1;
    [overlay orderOut:nil];
    overlay = nil;
    tile.contents = nil;
}
- (void)cancel {
    if (self.animating)
        [self stopAnimation];
    [self clear];
}
+ (void)smokeWithWindow:(NSWindow *)window image:(CGImageRef)image {
    NSSize pixels = NSMakeSize(400, 180);
    NSRect shot = NSMakeRect(-1300, 130, 400, 180);
    NSCAssert(NSEqualRects(selectionRect(NSMakePoint(-901, 308), NSMakePoint(-1300, 130), pixels), shot),
              @"backwards drag on the left display");
    NSCAssert(NSEqualRects(selectionRect(NSMakePoint(-1297, 134), NSMakePoint(-900, 310), pixels), shot),
              @"forward drag on the left display");
    NSRect visible = NSMakeRect(-1440, 35, 1440, 860);
    NSSize size = NSMakeSize(1020, 640);
    NSRect frame = editorFrame(size, shot, visible);
    NSCAssert(NSContainsRect(visible, frame) && NSMinX(frame) == NSMinX(visible) + 12 &&
                  NSMinY(frame) == NSMinY(visible) + 12,
              @"visible screen bounds");
    NSCAssert(NSEqualRects(editorFrame(NSMakeSize(2500, 1200), shot, visible), visible),
              @"oversized window must fit the smaller display");
    NSRect target = NSMakeRect(-750, 280, 600, 270);
    NSCAssert(NSEqualRects(flightRect(shot, target, 0), shot) &&
                  NSEqualRects(flightRect(shot, target, 1), target),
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
        ShotArrival *run = [[ShotArrival alloc] initWithWindow:window
                                                        screen:screen
                                                         image:image
                                                        source:area
                                                        target:NSInsetRect(placed, 40, 40)
                                                       effects:(ShotEffects){YES, YES, 1}];
        run.currentProgress = .5;
        NSCAssert(NSEqualRects(run->overlay.frame, screen.frame) && run->overlay.ignoresMouseEvents &&
                      window.alphaValue > 0 && window.alphaValue < 1,
                  @"display transition");
        [run cancel];
        NSCAssert(!run->overlay && !run->tile.contents && window.alphaValue == 1, @"interrupted transition");
        for (int i = 0; i < 3; i++) {
            ShotEffects options = {i == 1, i == 2, .7};
            ShotArrival *single = [[ShotArrival alloc] initWithWindow:window
                                                               screen:screen
                                                                image:image
                                                               source:area
                                                               target:placed
                                                              effects:options];
            if (!i) {
                NSCAssert(!single, @"disabled effects must not create an overlay");
                continue;
            }
            single.currentProgress = .5;
            NSCAssert((single->tile != nil) == options.flight && (single->edge != nil) == options.screen &&
                          (window.alphaValue < 1) == options.flight &&
                          fabs(single.duration - .52 * .7) < .001,
                      @"independent capture effects");
            single.currentProgress = 1;
            NSCAssert(!single->overlay && window.alphaValue == 1, @"completed transition");
        }
    }
}
@end

#import "Icon.h"
#define P NSMakePoint
#define R NSMakeRect

static NSColor *color(int hex) {
    return [NSColor colorWithSRGBRed:(hex >> 16) / 255.
                               green:((hex >> 8) & 255) / 255.
                                blue:(hex & 255) / 255.
                               alpha:1];
}
static void shade(NSBezierPath *path, int top, int base) {
    [[[NSGradient alloc] initWithStartingColor:color(top) endingColor:color(base)] drawInBezierPath:path
                                                                                              angle:90];
}
static NSBezierPath *circle(CGFloat radius) {
    return [NSBezierPath bezierPathWithOvalInRect:R(-radius, -radius, 2 * radius, 2 * radius)];
}
static NSPoint polar(CGFloat r, CGFloat a) { return P(r * cos(a), r * sin(a)); }

static CGFloat ease(CGFloat phase, CGFloat start, CGFloat end) {
    CGFloat t = MIN(1, MAX(0, (phase - start) / (end - start)));
    return t * t * (3 - 2 * t);
}

// Keep the bulb round when the thin line of blood stretches.
static void bead(CGFloat tip, CGFloat center, CGFloat scale) {
    if (scale <= 0)
        return;
    CGFloat x = 196, r = 62 * scale, neck = tip + (center - tip) * 67 / 146;
    NSBezierPath *path = [NSBezierPath bezierPath];
    [path moveToPoint:P(x, tip)];
    [path curveToPoint:P(x + r, center)
         controlPoint1:P(x + 10 * scale, neck)
         controlPoint2:P(x + r, center - 53 * scale)];
    [path curveToPoint:P(x - r, center)
         controlPoint1:P(x + r, center + 87 * scale)
         controlPoint2:P(x - r, center + 87 * scale)];
    [path curveToPoint:P(x, tip)
         controlPoint1:P(x - r, center - 52 * scale)
         controlPoint2:P(x - 8 * scale, neck)];
    [path closePath];
    [[[NSGradient alloc] initWithColors:@[ color(0x9e001e), color(0xff3141), color(0xc60023) ]]
        drawInBezierPath:path
                   angle:90];
    [color(0xffb3a5) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:R(x - 40 * scale, center - 23 * scale, 15 * scale, 29 * scale)]
        fill];
}

static void tear(CGFloat phase) {
    if (phase < .36) {
        bead(128, 274 + 67 * ease(phase, 0, .36), 1 + .1 * ease(phase, 0, .28));
        return;
    }
    CGFloat refill = ease(phase, .38, .92);
    bead(128, 128 + 146 * refill, refill);
    if (phase < .53) {
        CGFloat t = (phase - .36) / .17;
        CGFloat center = 341 + 99 * t * t;
        bead(center - 213 + 128 * ease(t, 0, .55), center, 1.1 - .1 * t);
    } else if (phase < .76) {
        CGFloat t = (phase - .53) / .23;
        CGFloat rx = 62 + 135 * (1 - (1 - t) * (1 - t));
        CGFloat ry = 65 - 49 * ease(t, 0, .32);
        CGFloat y = 505 - ry;
        CGFloat alpha = 1 - ease(t, .14, 1);
        NSBezierPath *pool = [NSBezierPath bezierPathWithOvalInRect:R(196 - rx, y - ry, 2 * rx, 2 * ry)];
        [[[NSGradient alloc] initWithStartingColor:[color(0xff3645) colorWithAlphaComponent:alpha]
                                       endingColor:[color(0xb80024) colorWithAlphaComponent:alpha]]
            drawInBezierPath:pool
                       angle:90];
        [[color(0xffb3a5) colorWithAlphaComponent:alpha] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:R(196 - .64 * rx, y - .36 * ry, .24 * rx, .43 * ry)] fill];
        [[color(0xff2e47) colorWithAlphaComponent:alpha] setFill];
        for (int side = -1; side <= 1; side += 2) {
            CGFloat x = 196 + side * (52 + 180 * t), h = (side < 0 ? 380 : 250) * t * (1 - t);
            CGFloat r = 20 * (1 - t) * ease(t, 0, .14);
            [[NSBezierPath bezierPathWithOvalInRect:R(x - r, 494 - h - r, 2 * r, 2 * r)] fill];
        }
    }
}

static void eye(BOOL small, CGFloat phase) {
    NSBezierPath *lid = [NSBezierPath bezierPath];
    [lid moveToPoint:P(-356, 0)];
    [lid curveToPoint:P(356, 0) controlPoint1:P(-145, -299) controlPoint2:P(145, -299)];
    [lid curveToPoint:P(-356, 0) controlPoint1:P(145, 299) controlPoint2:P(-145, 299)];
    [lid closePath];
    if (small) {
        [NSColor.blackColor setFill];
        [lid fill];
        [NSGraphicsContext.currentContext setCompositingOperation:NSCompositingOperationClear];
        [circle(159) fill];
        [NSGraphicsContext.currentContext setCompositingOperation:NSCompositingOperationSourceOver];
        [circle(94) fill];
        return;
    }
    NSBezierPath *tile = [NSBezierPath bezierPathWithRoundedRect:R(-412, -412, 824, 824)
                                                         xRadius:187
                                                         yRadius:187];
    shade(tile, 0xff696e, 0x550015);
    [NSGraphicsContext saveGraphicsState];
    [tile addClip];
    shade([NSBezierPath bezierPathWithRoundedRect:R(-408, -406, 816, 816) xRadius:184 yRadius:184], 0x9f0926,
          0x19020d);
    NSAffineTransform *lift = NSAffineTransform.transform;
    [lift translateXBy:0 yBy:-42];
    [lift concat];
    NSShadow *shadow = [NSShadow new];
    shadow.shadowOffset = NSMakeSize(0, -12);
    shadow.shadowBlurRadius = 24;
    shadow.shadowColor = color(0x03020b);
    [NSGraphicsContext saveGraphicsState];
    [shadow set];
    [color(0xffffff) setFill];
    [lid fill];
    [NSGraphicsContext restoreGraphicsState];
    [NSGraphicsContext saveGraphicsState];
    shade(lid, 0xffc7bd, 0xfffaf4);
    [lid addClip];
    for (int i = 0; i < 2; i++) {
        NSBezierPath *vein = [NSBezierPath bezierPath];
        [vein moveToPoint:P(362, -53)];
        [vein lineToPoint:P(297, -22)];
        [vein lineToPoint:P(279, 10)];
        [vein lineToPoint:P(224, 29)];
        [vein lineToPoint:P(269, -4)];
        [vein lineToPoint:P(271, -20)];
        [vein lineToPoint:P(222, -46)];
        [vein lineToPoint:P(283, -37)];
        [vein lineToPoint:P(310, -104)];
        [color(0xf35054) setFill];
        [vein fill];
        NSAffineTransform *turn = NSAffineTransform.transform;
        [turn rotateByDegrees:180];
        [turn concat];
    }
    shade(circle(210), 0x6a071b, 0x330420);
    [circle(197) addClip];
    shade(circle(198), 0xfd3545, 0xa80631);
    CGFloat shutter = ease(phase, .04, .20) - ease(phase, .20, .43);
    CGFloat aperture = 1 - .57 * shutter;
    // Each blade ends against the next side of the hexagonal pupil.
    for (int i = 0; i < 6; i++) {
        CGFloat a = (i + .18) * M_PI / 3 + .42 * shutter;
        NSBezierPath *blade = [NSBezierPath bezierPath];
        [blade moveToPoint:polar(96 * aperture, a)];
        [blade lineToPoint:polar(202, a - .625)];
        [blade appendBezierPathWithArcWithCenter:NSZeroPoint
                                          radius:202
                                      startAngle:(a - .625) * 180 / M_PI
                                        endAngle:(a + .37) * 180 / M_PI];
        [blade lineToPoint:polar(96 * aperture, a + M_PI / 3)];
        [blade closePath];
        [[[NSGradient alloc] initWithStartingColor:color(0xff7960)
                                       endingColor:color(0xc40028)] drawInBezierPath:blade
                                                                               angle:a * 180 / M_PI + 90];
    }
    NSAffineTransform *pupil = NSAffineTransform.transform;
    [pupil scaleBy:aperture];
    [pupil concat];
    [color(0x1b020c) setFill];
    [circle(88) fill];
    [NSColor.whiteColor setFill];
    [[NSBezierPath bezierPathWithOvalInRect:R(-80, -86, 55, 55)] fill];
    [NSGraphicsContext restoreGraphicsState];
    [NSGraphicsContext restoreGraphicsState];
    [lift concat];
    tear(phase);
}

void drawBloodshotIcon(NSRect bounds, BOOL menuBar, CGFloat phase) {
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *t = NSAffineTransform.transform;
    [t translateXBy:NSMidX(bounds) yBy:NSMidY(bounds)];
    CGFloat scale = MIN(NSWidth(bounds), NSHeight(bounds)) / (menuBar ? 760. : 1024.);
    [t scaleXBy:scale yBy:-scale];
    [t concat];
    eye(menuBar, phase);
    [NSGraphicsContext restoreGraphicsState];
}

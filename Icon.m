#import "Icon.h"
#import "Bridge.h"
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
// Keep the bulb round when the thin line of blood stretches.
static void bead(bloodshot_Bead state) {
    CGFloat tip = state.tip, center = state.center_y, scale = state.scale;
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

static void tear(const bloodshot_Eye *pose) {
    bead(pose->tear);
    bead(pose->falling);
    CGFloat alpha = pose->opacity;
    if (!alpha)
        return;
    NSBezierPath *pool = [NSBezierPath bezierPathWithOvalInRect:nativeRect(pose->pool)];
    [[[NSGradient alloc] initWithStartingColor:[color(0xff3645) colorWithAlphaComponent:alpha]
                                   endingColor:[color(0xb80024) colorWithAlphaComponent:alpha]]
        drawInBezierPath:pool
                   angle:90];
    [[color(0xffb3a5) colorWithAlphaComponent:alpha] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:nativeRect(pose->glint)] fill];
    [[color(0xff2e47) colorWithAlphaComponent:alpha] setFill];
    for (int i = 0; i < 2; i++)
        [[NSBezierPath bezierPathWithOvalInRect:nativeRect(pose->splash[i])] fill];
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
    bloodshot_Eye pose = bs_eye(phase);
    for (int i = 0; i < 6; i++) {
        const bloodshot_Blade *part = &pose.blades[i];
        NSBezierPath *blade = [NSBezierPath bezierPath];
        [blade moveToPoint:nativePoint(part->start)];
        [blade lineToPoint:nativePoint(part->edge)];
        [blade appendBezierPathWithArcWithCenter:NSZeroPoint
                                          radius:202
                                      startAngle:part->first_angle
                                        endAngle:part->last_angle];
        // Each blade ends at the next blade's starting point.
        [blade lineToPoint:nativePoint(pose.blades[(i + 1) % 6].start)];
        [blade closePath];
        [[[NSGradient alloc] initWithStartingColor:color(0xff7960)
                                       endingColor:color(0xc40028)] drawInBezierPath:blade
                                                                               angle:part->light];
    }
    NSAffineTransform *pupil = NSAffineTransform.transform;
    [pupil scaleBy:pose.aperture];
    [pupil concat];
    [color(0x1b020c) setFill];
    [circle(88) fill];
    [NSColor.whiteColor setFill];
    [[NSBezierPath bezierPathWithOvalInRect:R(-80, -86, 55, 55)] fill];
    [NSGraphicsContext restoreGraphicsState];
    [NSGraphicsContext restoreGraphicsState];
    [lift concat];
    tear(&pose);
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

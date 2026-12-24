#import "Access.h"
#import "Capture.h"
#import "Flow.h"
#import "Icon.h"
#import "bs.h"
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <QuartzCore/QuartzCore.h>
#import <ServiceManagement/ServiceManagement.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <Vision/Vision.h>

#define R NSMakeRect
#define P NSMakePoint
static NSColor *rgb(int c) {
    return [NSColor colorWithSRGBRed:(c >> 16) / 255.
                               green:((c >> 8) & 255) / 255.
                                blue:(c & 255) / 255.
                               alpha:1];
}
static NSFont *font(CGFloat n) { return [NSFont systemFontOfSize:n weight:NSFontWeightMedium]; }
static NSFont *mono(CGFloat n) { return [NSFont monospacedSystemFontOfSize:n weight:NSFontWeightMedium]; }
static void label(NSString *s, CGFloat x, CGFloat y, NSFont *f, int c) {
    [s drawAtPoint:P(x, y)
        withAttributes:@{NSFontAttributeName : f, NSForegroundColorAttributeName : rgb(c)}];
}
static void centeredLabel(NSString *text, NSPoint center, NSFont *type, int color) {
    NSSize size = [text sizeWithAttributes:@{NSFontAttributeName : type}];
    label(text, round(center.x - size.width / 2), round(center.y - size.height / 2), type, color);
}
static void fill(NSRect r, CGFloat radius, int c) {
    [rgb(c) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius] fill];
}
static void stroke(NSRect r, CGFloat w, int c) {
    [rgb(c) setStroke];
    NSBezierPath *path = [NSBezierPath bezierPathWithRect:r];
    path.lineWidth = w;
    [path stroke];
}
static void drop(CGFloat x, CGFloat y, CGFloat size) {
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *t = [NSAffineTransform transform];
    [t translateXBy:x yBy:y];
    [t scaleBy:size / 40];
    [t concat];
    NSBezierPath *p = [NSBezierPath bezierPath];
    [p moveToPoint:P(20, 0)];
    [p curveToPoint:P(2, 31) controlPoint1:P(18, 12) controlPoint2:P(2, 19)];
    [p curveToPoint:P(38, 31) controlPoint1:P(2, 55) controlPoint2:P(38, 55)];
    [p curveToPoint:P(20, 0) controlPoint1:P(38, 19) controlPoint2:P(22, 12)];
    [[[NSGradient alloc] initWithColors:@[ rgb(0xff9576), rgb(0xff2541), rgb(0x950017) ]]
        drawInBezierPath:p
                   angle:90];
    [NSGraphicsContext restoreGraphicsState];
}

// Use a top-left origin for the canvas, sample and exported PNG alike.
static NSBitmapImageRep *bitmap(int w, int h, void (^paint)(void)) {
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                    pixelsWide:w
                                                                    pixelsHigh:h
                                                                 bitsPerSample:8
                                                               samplesPerPixel:4
                                                                      hasAlpha:YES
                                                                      isPlanar:NO
                                                                colorSpaceName:NSDeviceRGBColorSpace
                                                                   bytesPerRow:0
                                                                  bitsPerPixel:0];
    if (!rep)
        return nil;
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext *g = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:g.CGContext
                                                                               flipped:YES];
    NSAffineTransform *t = [NSAffineTransform transform];
    [t translateXBy:0 yBy:h];
    [t scaleXBy:1 yBy:-1];
    [t concat];
    paint();
    [NSGraphicsContext restoreGraphicsState];
    return rep;
}
static void saveSnapshot(NSWindow *window, NSString *path) {
    NSView *frame =
        [window.contentView ancestorSharedWithView:[window standardWindowButton:NSWindowCloseButton]];
    [frame layoutSubtreeIfNeeded];
    NSBitmapImageRep *view = [frame bitmapImageRepForCachingDisplayInRect:frame.bounds];
    [frame cacheDisplayInRect:frame.bounds toBitmapImageRep:view];
    // Keep the host display's color profile out of the documentation screenshots.
    view = [view bitmapImageRepByConvertingToColorSpace:NSColorSpace.sRGBColorSpace
                                        renderingIntent:NSColorRenderingIntentDefault];
    NSData *png = [view representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    NSCAssert([png writeToFile:path atomically:YES], @"Failed to save %@", path);
}

static NSImage *sample(void) {
    NSBitmapImageRep *rep = bitmap(1100, 300, ^{
        fill(R(0, 0, 1100, 300), 0, 0x100b0d);
        int colors[] = {0xff6558, 0xffbd30, 0x2ccc4b};
        for (int i = 0; i < 3; i++)
            fill(R(34 + i * 30, 56, 18, 18), 9, colors[i]);
        drop(131, 38, 41);
        label(@"Leech", 181, 31, [NSFont fontWithName:@"Georgia-Bold" size:53], 0xfff0ec);
        label(@"This Mac    ›    Users    ›    Home    ›    Library", 532, 49, font(24), 0xe0cece);
        fill(R(0, 130, 1100, 1), 0, 0x523037);
        fill(R(16, 147, 509, 137), 12, 0x8c1021);
        label(@"go-build", 38, 163, font(21), 0xffedeb);
        label(@"166.9 GB", 38, 201, [NSFont boldSystemFontOfSize:38], 0xffefeb);
        fill(R(532, 147, 327, 76), 10, 0x2e1f23);
        fill(R(866, 147, 218, 76), 10, 0x2e1f23);
        fill(R(532, 230, 552, 54), 10, 0x23181b);
        label(@"Developer", 550, 166, font(21), 0xffefeb);
        label(@"Caches", 888, 166, font(21), 0xffefeb);
        label(@"Application Support", 550, 242, font(21), 0xe6ced2);
    });
    return [[NSImage alloc] initWithCGImage:rep.CGImage size:NSZeroSize];
}

static NSImage *symbol(NSString *name, NSString *title) {
    return [NSImage imageWithSystemSymbolName:name accessibilityDescription:title];
}
static NSImage *toolSymbol(NSString *name, NSString *title) {
    // SF Symbols have different optical widths. Give every label the same starting position.
    NSImage *glyph = symbol(name, title);
    NSImage *icon = [NSImage imageWithSize:NSMakeSize(24, 18)
                                   flipped:NO
                            drawingHandler:^BOOL(NSRect rect) {
                                NSSize size = glyph.size;
                                CGFloat factor = 16 / MAX(size.width, size.height);
                                CGFloat w = round(size.width * factor), h = round(size.height * factor);
                                [glyph drawInRect:R(round(9 - w / 2), round(NSMidY(rect) - h / 2), w, h)];
                                return YES;
                            }];
    icon.template = YES;
    return icon;
}

static const NSWindowStyleMask baseWindowStyle =
    NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskFullSizeContentView;

static void styleWindow(NSWindow *window, NSString *title) {
    window.title = title;
    window.titlebarAppearsTransparent = YES;
    window.titlebarSeparatorStyle = NSTitlebarSeparatorStyleNone;
    window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    window.backgroundColor = rgb(0x210910);
}

static NSString *const animationsKey = @"AnimationsEnabled";
static NSString *const speedKey = @"AnimationSpeed";
static NSString *const flyKey = @"AnimateShot";
static NSString *const dripsKey = @"AnimateScreen";
static NSString *const pulseKey = @"AnimateImageBorder";
static NSString *const eyeKey = @"AnimateEye";
static NSString *const flowKey = @"AnimateBloodFlow";

static BOOL playEffect(NSString *key) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    return [defaults boolForKey:animationsKey] && [defaults boolForKey:key] &&
           !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
}
static CGFloat timeScale(void) {
    NSInteger speed = [NSUserDefaults.standardUserDefaults integerForKey:speedKey];
    return speed == 0 ? 1.5 : speed == 2 ? .65 : 1;
}
static ShotEffects shotEffects(void) {
    return (ShotEffects){playEffect(flyKey), playEffect(dripsKey), timeScale()};
}

@interface EyeMotion : NSAnimation
@property(weak) NSView *eye;
@end
@implementation EyeMotion
- (void)setCurrentProgress:(NSAnimationProgress)progress {
    [super setCurrentProgress:progress];
    self.eye.needsDisplay = YES;
}
@end

@interface EyeView : NSView {
    EyeMotion *motion;
}
- (void)play;
- (void)stop;
@end
@implementation EyeView
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame]))
        return nil;
    self.wantsLayer = YES;
    [self addTrackingArea:[[NSTrackingArea alloc]
                              initWithRect:NSZeroRect
                                   options:NSTrackingActiveInKeyWindow | NSTrackingMouseEnteredAndExited |
                                           NSTrackingInVisibleRect
                                     owner:self
                                  userInfo:nil]];
    return self;
}
- (void)play {
    if (motion.isAnimating || !playEffect(eyeKey))
        return;
    motion = [[EyeMotion alloc] initWithDuration:1.55 * timeScale() animationCurve:NSAnimationLinear];
    motion.animationBlockingMode = NSAnimationNonblocking;
    motion.frameRate = 60;
    motion.eye = self;
    [motion startAnimation];
}
- (void)stop {
    [motion stopAnimation];
    motion = nil;
    self.needsDisplay = YES;
}
- (void)mouseEntered:(NSEvent *)event {
    [self play];
}
- (void)drawRect:(NSRect)dirty {
    drawBloodshotIcon(self.bounds, NO, motion.isAnimating ? motion.currentProgress : 1);
}
@end

static CALayer *playPulse(NSView *view, NSRect rect, CALayer *pulse) {
    if (!playEffect(pulseKey))
        return pulse;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!pulse) {
        pulse = [CALayer layer];
        pulse.borderColor = rgb(0xff2542).CGColor;
        pulse.borderWidth = 2;
        pulse.cornerRadius = 5;
        pulse.shadowColor = pulse.borderColor;
        pulse.shadowOffset = CGSizeZero;
        pulse.shadowRadius = 8;
        pulse.shadowOpacity = .85;
        pulse.opacity = 0;
        [view.layer addSublayer:pulse];
    }
    pulse.frame = NSInsetRect(rect, -4, -4);
    [CATransaction commit];
    CAKeyframeAnimation *beat = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
    beat.values = @[ @0, @1, @.24, @.65, @0 ];
    beat.keyTimes = @[ @0, @.13, @.38, @.5, @1 ];
    beat.duration = .65 * timeScale();
    [pulse addAnimation:beat forKey:@"capture"];
    return pulse;
}

static NSStackView *appTitle(EyeView *eye, BOOL compact) {
    CGFloat size = compact ? 36 : 116;
    [eye.widthAnchor constraintEqualToConstant:size].active = YES;
    [eye.heightAnchor constraintEqualToConstant:size].active = YES;
    [eye setAccessibilityElement:NO];
    NSMutableAttributedString *title = [[NSMutableAttributedString alloc]
        initWithString:@"Bloodshot"
            attributes:@{
                NSFontAttributeName : [NSFont systemFontOfSize:compact ? 16 : 34 weight:NSFontWeightBold],
                NSForegroundColorAttributeName : rgb(0xfff3ef),
                NSKernAttributeName : compact ? @(-.45) : @(-1)
            }];
    [title addAttribute:NSForegroundColorAttributeName
                  value:rgb(0xff5869)
                  range:[title.string rangeOfString:@"Blood"]];
    NSStackView *stack =
        [NSStackView stackViewWithViews:@[ eye, [NSTextField labelWithAttributedString:title] ]];
    stack.orientation =
        compact ? NSUserInterfaceLayoutOrientationHorizontal : NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = compact ? NSLayoutAttributeCenterY : NSLayoutAttributeCenterX;
    stack.spacing = compact ? 4 : 0;
    return stack;
}

typedef NS_ENUM(NSInteger, Shortcut) { FullScreen, Area, WindowCapture, Prompt, ShortcutCount };
static NSArray *shortcutNames(void) {
    return @[ @"Capture Full Screen", @"Capture Area", @"Capture Window", @"Copy Prompt" ];
}
static NSImage *captureSymbol(Shortcut mode) {
    return symbol(@[ @"display", @"viewfinder", @"macwindow" ][mode], shortcutNames()[mode]);
}
static void activateEditor(void) {
    if (NSApp.activationPolicy != NSApplicationActivationPolicyRegular)
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [NSApp activateIgnoringOtherApps:YES];
}
static BOOL loginLaunch(NSAppleEventDescriptor *event) {
    return event.eventID == kAEOpenApplication &&
           [event paramDescriptorForKeyword:keyAEPropData].enumCodeValue == keyAELaunchedAsLogInItem;
}

@interface App : NSObject <NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate>
- (void)prepareEditor;
- (void)showSettings;
- (BOOL)prepareCapture;
- (void)enableLogin;
- (void)dismissLoginOffer;
@end
static NSArray *keys(void) { return @[ @"m", @"s", @"p", @"a", @"b", @"t", @"h", @"r", @"c", @"o", @"i" ]; }

typedef NS_ENUM(NSInteger, Tool) {
    Move,
    Spacing,
    Pin,
    Arrow,
    Frame,
    Text,
    Highlight,
    Redact,
    Crop,
    OCR,
    Color
};
static NSArray *names(void) {
    return @[
        @"Move", @"Spacing", @"AI pin", @"Arrow", @"Box", @"Text", @"Highlight", @"Redact", @"Crop", @"OCR",
        @"Color"
    ];
}
static NSArray *tips(void) {
    return @[
        @"Draw a box, then drag inside it. Shift locks the axis. Arrow keys nudge.",
        @"Hover a gap. Click to pin or double-click to set a target. Drag manually. ← or ↑ locks the axis.",
        @"Click a detail and describe what should change. Each pin adds a task to the prompt.",
        @"Drag from the tail to the arrowhead.", @"Drag around a detail to outline it.",
        @"Click to add or edit text. Shift-Return adds a line. Return applies. Escape cancels.",
        @"Drag to highlight a region.",
        @"Drag to cover pixels permanently in both exports. Undo restores them in the editor.",
        @"Drag to crop. Drops AI pins, rulers and the move. Other marks become pixels.",
        @"Drag across text to copy it with on-device text recognition.",
        @"Click a pixel to copy its hex color."
    ];
}
static NSRect between(NSPoint a, NSPoint b) {
    return R(MIN(a.x, b.x), MIN(a.y, b.y), fabs(a.x - b.x), fabs(a.y - b.y));
}
static void line(NSPoint a, NSPoint b, CGFloat w, int color) {
    NSBezierPath *path = [NSBezierPath bezierPath];
    path.lineWidth = w;
    path.lineCapStyle = NSLineCapStyleRound;
    [path moveToPoint:a];
    [path lineToPoint:b];
    [rgb(color) setStroke];
    [path stroke];
}
@interface Mark : NSObject
@property Tool tool;
@property NSPoint a, b;
@property(copy) NSString *text;
@property NSInteger number;
@property CGFloat target, textSize;
@property NSTextAlignment alignment;
- (NSRect)card:(NSRect)image scale:(CGFloat)z;
- (void)draw:(NSRect)bounds scale:(CGFloat)z units:(int)units;
@end
@implementation Mark
- (BOOL)vertical {
    return _a.x == _b.x;
}
- (CGFloat)length {
    return hypot(_a.x - _b.x, _a.y - _b.y);
}
- (NSString *)dimension:(int)units {
    NSString *measure = [NSString stringWithFormat:@"%g", self.length / units];
    if (_target > 0)
        measure = [measure stringByAppendingFormat:@" → %g", _target / units];
    return [measure stringByAppendingString:units == 1 ? @" px" : @" pt"];
}
- (NSString *)task:(int)units {
    if (_tool == Pin)
        return [NSString stringWithFormat:@"#%ld at (%g, %g) px — %@", (long)_number, _a.x, _a.y, _text];
    if (_tool != Spacing)
        return nil;
    NSString *change = _target > 0 ? @"Change" : @"Check";
    return [NSString stringWithFormat:@"%@ the %@ gap (%g, %g) to (%g, %g) px — %@.", change,
                                      self.vertical ? @"vertical" : @"horizontal", _a.x, _a.y, _b.x, _b.y,
                                      [self dimension:units]];
}
- (NSRect)card:(NSRect)image scale:(CGFloat)z {
    CGFloat size = self.textSize * z;
    CGFloat inset = size / 2;
    CGFloat width = MIN(NSWidth(image), 23 * size);
    NSString *content = _text.length ? _text : @"Type here";
    if ([content hasSuffix:@"\n"])
        content = [content stringByAppendingString:@" "];
    NSSize text =
        [content boundingRectWithSize:NSMakeSize(MAX(1, width - 2 * inset), CGFLOAT_MAX)
                              options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                           attributes:@{NSFontAttributeName : font(size)}]
            .size;
    CGFloat w = MIN(width, MAX(size * 5, ceil(text.width) + 2 * inset));
    CGFloat h = MIN(NSHeight(image), ceil(text.height) + inset);
    return R(MIN(NSMaxX(image) - w, NSMinX(image) + _a.x * z),
             MIN(NSMaxY(image) - h, NSMinY(image) + _a.y * z), w, h);
}
- (void)draw:(NSRect)r scale:(CGFloat)z units:(int)units {
    NSPoint a = P(r.origin.x + z * _a.x, r.origin.y + z * _a.y),
            b = P(r.origin.x + z * _b.x, r.origin.y + z * _b.y);
    int red = 0xff412e;
    if (_tool == Spacing) {
        BOOL v = self.vertical;
        NSPoint d = v ? P(8, 0) : P(0, 8);
        for (int pass = 0; pass < 2; pass++) {
            int c = pass ? 0xff5945 : 0x28090d;
            CGFloat w = pass ? 2 : 4;
            line(a, b, w, c);
            for (int i = 0; i < 2; i++) {
                NSPoint p = i ? a : b;
                line(P(p.x - d.x, p.y - d.y), P(p.x + d.x, p.y + d.y), w, c);
            }
        }
        NSString *s = [self dimension:units];
        CGFloat w = [s sizeWithAttributes:@{NSFontAttributeName : mono(14)}].width + 16;
        CGFloat x = v ? a.x + 14 : (a.x + b.x - w) / 2, y = v ? (a.y + b.y) / 2 - 13 : a.y - 38;
        if (!v && y < r.origin.y)
            y = a.y + 12;
        if (v && x + w > NSMaxX(r))
            x = a.x - w - 14;
        x = MAX(r.origin.x, MIN(NSMaxX(r) - w, x));
        y = MAX(r.origin.y, MIN(NSMaxY(r) - 26, y));
        fill(R(x, y, w, 26), 6, 0xff715d);
        centeredLabel(s, P(x + w / 2, y + 13), mono(14), 0x210606);
    } else if (_tool == Pin) {
        fill(R(a.x - 15, a.y - 15, 30, 30), 15, 0xfff0df);
        fill(R(a.x - 13, a.y - 13, 26, 26), 13, 0xcc1020);
        centeredLabel(@(_number).stringValue, a, mono(_number < 100 ? 15 : 11), 0xffffff);
    } else if (_tool == Arrow) {
        double dir = atan2(b.y - a.y, b.x - a.x);
        line(a, b, 4, red);
        for (int i = -1; i <= 1; i += 2)
            line(b, P(b.x - 17 * cos(dir + i * .52), b.y - 17 * sin(dir + i * .52)), 4, red);
    } else if (_tool == Text) {
        NSRect card = [self card:r scale:z];
        CGFloat size = self.textSize * z;
        fill(card, size * .36, 0xb5082b);
        NSMutableParagraphStyle *paragraph = [NSMutableParagraphStyle new];
        paragraph.alignment = _alignment;
        [_text drawWithRect:NSInsetRect(card, size / 2, size / 4)
                    options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                 attributes:@{
                     NSFontAttributeName : font(size),
                     NSParagraphStyleAttributeName : paragraph,
                     NSForegroundColorAttributeName : NSColor.whiteColor
                 }];
    } else if (_tool == Highlight) {
        [[rgb(0xffcf18) colorWithAlphaComponent:.43] setFill];
        NSRectFillUsingOperation(between(a, b), NSCompositingOperationSourceOver);
    } else if (_tool == Redact)
        fill(between(a, b), 0, 0x000000);
    else
        stroke(between(a, b), 3, red);
}
@end

static NSArray *captureArguments(Shortcut mode, NSString *path) {
    if (mode == FullScreen)
        return @[ @"-m", @"-x", path ];
    if (mode == WindowCapture)
        return @[ @"-i", @"-W", @"-x", path ];
    return @[ @"-i", @"-x", path ];
}

// Keep AppKit's button actions, keyboard focus and accessibility, but give
// the symbol, name and current shortcut a common baseline across all modes.
@interface CaptureChoice : NSButton
@property(copy) NSString *shortcut;
@end

@implementation CaptureChoice {
    BOOL hovered;
}
- (NSEdgeInsets)alignmentRectInsets {
    return NSEdgeInsetsZero;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame]))
        return nil;
    self.bordered = NO;
    [self addTrackingArea:[[NSTrackingArea alloc]
                              initWithRect:NSZeroRect
                                   options:NSTrackingActiveInKeyWindow | NSTrackingMouseEnteredAndExited |
                                           NSTrackingInVisibleRect
                                     owner:self
                                  userInfo:nil]];
    return self;
}
- (BOOL)isFlipped {
    return YES;
}
- (void)mouseEntered:(NSEvent *)event {
    hovered = YES;
    self.needsDisplay = YES;
}
- (void)mouseExited:(NSEvent *)event {
    hovered = NO;
    self.needsDisplay = YES;
}
- (NSBezierPath *)outline {
    return [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, .5, .5) xRadius:17 yRadius:17];
}
- (void)drawFocusRingMask {
    [self.outline fill];
}
- (void)drawRect:(NSRect)rect {
    BOOL primary = self.tag == Area;
    NSBezierPath *path = self.outline;
    NSColor *white = NSColor.whiteColor;
    NSColor *top = primary ? rgb(0xf42143) : [white colorWithAlphaComponent:.115];
    NSColor *bottom = primary ? rgb(0xb70829) : [white colorWithAlphaComponent:.045];
    [[[NSGradient alloc] initWithStartingColor:top endingColor:bottom] drawInBezierPath:path angle:90];
    if (self.highlighted || !self.enabled) {
        [[NSColor.blackColor colorWithAlphaComponent:.25] setFill];
        [path fill];
    } else if (hovered) {
        [[white colorWithAlphaComponent:.10] setFill];
        [path fill];
    }
    [[white colorWithAlphaComponent:hovered ? .48 : .19] setStroke];
    [path stroke];
    CGFloat x = NSMidX(self.bounds);
    NSSize size = self.image.size;
    [self.image drawInRect:R(round(x - size.width / 2), round(26 - size.height / 2), size.width, size.height)
                  fromRect:NSZeroRect
                 operation:NSCompositingOperationSourceOver
                  fraction:1
            respectFlipped:YES
                     hints:nil];
    centeredLabel(self.title, P(x, 54), [NSFont systemFontOfSize:14 weight:NSFontWeightSemibold], 0xfff7f5);
    if (_shortcut.length) {
        CGFloat width = ceil([_shortcut sizeWithAttributes:@{NSFontAttributeName : font(12)}].width) + 16;
        [[NSColor.blackColor colorWithAlphaComponent:.18] setFill];
        [[NSBezierPath bezierPathWithRoundedRect:R(round(x - width / 2), 70, width, 20) xRadius:6
                                         yRadius:6] fill];
        centeredLabel(_shortcut, P(x, 80), font(12), 0xffdddf);
    }
}
@end

@interface Controls : NSView
@end
@implementation Controls
- (BOOL)isFlipped {
    return YES;
}
- (NSView *)hitTest:(NSPoint)p {
    NSView *hit = [super hitTest:p];
    return hit == self ? nil : hit;
}
@end

@interface Editor
    : NSView <NSDraggingDestination, NSTextViewDelegate, NSUserInterfaceValidations, NSWindowDelegate> {
    int64_t box[8];
    NSImage *photo;
    NSTextField *note;
    NSString *promptShortcut, *copiedNote;
    BOOL showingPin;
    NSPoint start, offset;
    BOOL moving, capturing;
    NSButton *units, *resetButton, *captureButton, *undoButton;
    CaptureChoice *launchButtons[Prompt];
    NSStackView *loginOffer;
    NSButton *settingsButton;
    NSArray<NSButton *> *inputButtons;
    NSTextField *hint, *dimensions;
    NSSegmentedControl *textAlignment;
    NSMutableArray<NSButton *> *tools;
    NSView *controls;
    NSStackView *welcome, *sidebarTitle;
    EyeView *welcomeEye, *sidebarEye;
    BloodFlow *flow;
    BOOL flowEnabled;
    CALayer *pulse;
    ShotArrival *arrival;
    NSTextView *writer;
    Mark *draft, *original;
    NSBox *card;
    NSMutableArray<Mark *> *marks;
    NSTextField *target;
    Mark *pending;
    NSPoint hover;
    BOOL dragging;
    Tool tool;
    int axis, unit;
    NSTrackingArea *tracker;
    NSBitmapImageRep *pixels;
    NSPanel *previewPanel;
    NSUInteger recognitionID;
}
- (void)capture:(id)sender;
- (void)captureMode:(Shortcut)mode;
- (void)buildControls;
- (void)suspend;
- (void)show;
- (void)setShortcutHint:(NSString *)shortcut forMode:(Shortcut)mode;
- (void)showLoginOffer:(BOOL)show;
@property(readonly) NSMenu *captureMenu;
- (void)finishCard:(BOOL)apply;
- (void)copyPrompt;
- (void)setPromptShortcut:(NSString *)shortcut;
- (BOOL)hasUnsavedChanges;
- (void)loadImage:(NSImage *)image;
- (void)smoke;
- (void)stopAnimations;
- (void)configureFlow;
@end
@implementation Editor
- (BOOL)isFlipped {
    return YES;
}
- (BOOL)acceptsFirstResponder {
    return YES;
}
- (NSButton *)button:(NSString *)title action:(SEL)action frame:(NSRect)frame {
    NSButton *button = [NSButton buttonWithTitle:title target:self action:action];
    button.frame = frame;
    button.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin;
    [controls addSubview:button];
    return button;
}
- (NSButton *)iconButton:(NSString *)image help:(NSString *)help action:(SEL)action x:(CGFloat)x {
    NSButton *button = [self button:@"" action:action frame:R(x, 10, 32, 30)];
    button.image = symbol(image, help);
    button.imagePosition = NSImageOnly;
    button.toolTip = help;
    button.accessibilityLabel = help;
    button.bezelStyle = NSBezelStyleAccessoryBar;
    button.showsBorderOnlyWhileMouseInside = YES;
    button.contentTintColor = rgb(0xffece9);
    button.autoresizingMask =
        (x < NSMidX(controls.bounds) ? NSViewMaxXMargin : NSViewMinXMargin) | NSViewMaxYMargin;
    return button;
}
- (NSTextField *)caption:(NSString *)title frame:(NSRect)frame {
    NSTextField *field = [NSTextField labelWithString:title];
    field.frame = frame;
    field.textColor = rgb(0xe4c3c6);
    field.font = [NSFont systemFontOfSize:12];
    field.lineBreakMode = NSLineBreakByTruncatingTail;
    return field;
}
- (instancetype)initWithFrame:(NSRect)r {
    if (!(self = [super initWithFrame:r]))
        return nil;
    // The menu and hotkeys work before the first window at login.
    _captureMenu = [NSMenu new];
    return self;
}
- (void)buildControls {
    CGFloat w = NSWidth(self.bounds), h = NSHeight(self.bounds);
    marks = [NSMutableArray array];
    tools = [NSMutableArray array];
    unit = 1;
    controls = [[Controls alloc] initWithFrame:self.bounds];
    controls.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    // The canvas receives pointer events outside the controls.
    controls.hidden = YES;
    [self addSubview:controls];
    NSArray *symbols = @[
        @"arrow.up.and.down.and.arrow.left.and.right", @"ruler", @"pin", @"arrow.up.right", @"rectangle",
        @"textformat", @"highlighter", @"rectangle.fill", @"crop", @"text.viewfinder", @"eyedropper"
    ];
    sidebarEye = [EyeView new];
    sidebarTitle = appTitle(sidebarEye, YES);
    [sidebarTitle setFrameSize:sidebarTitle.fittingSize];
    [sidebarTitle setFrameOrigin:P(round((140 - NSWidth(sidebarTitle.frame)) / 2), 34)];
    sidebarTitle.autoresizingMask = NSViewMaxXMargin | NSViewMaxYMargin;
    [controls addSubview:sidebarTitle];
    CGFloat top = NSMaxY(sidebarTitle.frame) + 10;
    for (NSString *name in names()) {
        NSInteger i = tools.count;
        if (i == Arrow || i == Crop)
            top += 12;
        NSButton *b = [self button:name action:@selector(choose:) frame:R(15, top, 110, 31)];
        b.bordered = NO;
        b.alignment = NSTextAlignmentLeft;
        b.image = toolSymbol(symbols[i], name);
        b.imagePosition = NSImageLeading;
        b.tag = i;
        b.toolTip = [NSString stringWithFormat:@"%@  (%@)", tips()[i], [keys()[i] uppercaseString]];
        b.autoresizingMask = NSViewMaxXMargin | NSViewMaxYMargin;
        [tools addObject:b];
        top += 32;
    }
    captureButton = [self iconButton:@"viewfinder" help:@"Capture Area" action:@selector(capture:) x:154];
    captureButton.tag = Area;
    captureButton.bezelStyle = NSBezelStylePush;
    captureButton.showsBorderOnlyWhileMouseInside = NO;
    captureButton.bezelColor = rgb(0xd81735);
    captureButton.image = [captureButton.image
        imageWithSymbolConfiguration:[NSImageSymbolConfiguration
                                         configurationWithPaletteColors:@[ NSColor.whiteColor ]]];
    NSButton *more = [self iconButton:@"chevron.down"
                                 help:@"More Capture Options"
                               action:@selector(showCaptureMenu:)
                                    x:187];
    more.frame = R(187, 10, 21, 30);
    more.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:10
                                                                               weight:NSFontWeightSemibold];
    NSButton *open = [self iconButton:@"folder" help:@"Open Image (⌘O)" action:@selector(openFile) x:212];
    NSButton *paste = [self iconButton:@"doc.on.clipboard"
                                  help:@"Paste Image (⌘V)"
                                action:@selector(pasteImage)
                                     x:246];
    undoButton = [self iconButton:@"arrow.uturn.backward"
                             help:@"Undo (⌘Z)"
                           action:@selector(undoEdit)
                                x:w - 114];
    [self iconButton:@"eye" help:@"Preview Image and Prompt (⌘P)" action:@selector(preview) x:w - 80];
    [self iconButton:@"square.and.arrow.down" help:@"Save PNG (⌘S)" action:@selector(save) x:w - 46];
    resetButton = [self button:@"Reset Move" action:@selector(resetMove) frame:R(w - 242, 11, 116, 28)];
    resetButton.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin;
    units = [self button:@"1×  px" action:@selector(toggleUnits) frame:R(w - 200, 11, 74, 28)];
    units.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin;
    target = [NSTextField textFieldWithString:@""];
    target.frame = R(w - 326, 13, 120, 24);
    target.bezelStyle = NSTextFieldRoundedBezel;
    target.placeholderString = @"Target gap";
    target.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin;
    [controls addSubview:target];
    textAlignment = [NSSegmentedControl segmentedControlWithImages:@[
        symbol(@"text.alignleft", @"Align Left"), symbol(@"text.aligncenter", @"Center"),
        symbol(@"text.alignright", @"Align Right")
    ]
                                                      trackingMode:NSSegmentSwitchTrackingSelectOne
                                                            target:self
                                                            action:@selector(alignText:)];
    textAlignment.frame = resetButton.frame;
    textAlignment.autoresizingMask = resetButton.autoresizingMask;
    textAlignment.refusesFirstResponder = YES;
    textAlignment.selectedSegment = 0;
    textAlignment.selectedSegmentBezelColor = rgb(0xd81735);
    const NSTextAlignment alignments[] = {NSTextAlignmentLeft, NSTextAlignmentCenter, NSTextAlignmentRight};
    for (NSInteger i = 0; i < textAlignment.segmentCount; i++) {
        [textAlignment setTag:alignments[i] forSegment:i];
        [textAlignment setToolTip:[textAlignment imageForSegment:i].accessibilityDescription forSegment:i];
    }
    [controls addSubview:textAlignment];
    CGFloat infoX = NSMaxX(paste.frame) + 12;
    dimensions = [self caption:@"" frame:R(infoX, 17, NSMinX(target.frame) - infoX - 10, 20)];
    dimensions.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin;
    [controls addSubview:dimensions];
    note = [NSTextField textFieldWithString:@""];
    note.placeholderString = @"Add context to the prompt…";
    note.bezelStyle = NSTextFieldRoundedBezel;
    note.frame = R(16, h - 43, w - 456, 26);
    note.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [controls addSubview:note];
    [self button:@"Copy Image" action:@selector(copyPlain) frame:R(w - 434, h - 47, 116, 34)].toolTip =
        @"Image only (⌘C)";
    [self button:@"Copy Prompt" action:@selector(copyPrompt) frame:R(w - 316, h - 47, 123, 34)].toolTip =
        @"Text only (⇧⌘C)";
    NSButton *copy = [self button:@"Copy Both   ⌘↩"
                           action:@selector(copyImage)
                            frame:R(w - 186, h - 47, 170, 34)];
    copy.bezelColor = rgb(0xd81735);
    copy.image = symbol(@"doc.on.doc", @"Copy both");
    copy.imagePosition = NSImageLeading;
    copy.toolTip = @"Copy the image and prompt. Some apps accept only one.";
    hint = [self caption:@"" frame:R(162, h - 92, w - 186, 30)];
    hint.maximumNumberOfLines = 2;
    hint.lineBreakMode = NSLineBreakByWordWrapping;
    hint.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [self addSubview:hint];
    NSStackView *modes = [NSStackView stackViewWithViews:@[]];
    modes.spacing = 12;
    for (Shortcut i = FullScreen; i <= WindowCapture; i++) {
        CaptureChoice *b = [CaptureChoice new];
        launchButtons[i] = b;
        b.tag = i;
        b.target = self;
        b.action = @selector(capture:);
        b.title = @[ @"Full Screen", @"Area", @"Window" ][i];
        b.accessibilityLabel = shortcutNames()[i];
        NSImageSymbolConfiguration *size =
            [NSImageSymbolConfiguration configurationWithPointSize:22 weight:NSFontWeightMedium];
        NSImageSymbolConfiguration *ink =
            [NSImageSymbolConfiguration configurationWithPaletteColors:@[ NSColor.whiteColor ]];
        b.image =
            [captureSymbol(i) imageWithSymbolConfiguration:[size configurationByApplyingConfiguration:ink]];
        [b.widthAnchor constraintEqualToConstant:138].active = YES;
        [b.heightAnchor constraintEqualToConstant:102].active = YES;
        [modes addArrangedSubview:b];
        [self setShortcutHint:@"" forMode:i];
    }
    NSButton *openFile = [NSButton buttonWithTitle:@"Open   ⌘O" target:self action:@selector(openFile)];
    NSButton *pasteImage = [NSButton buttonWithTitle:@"Paste   ⌘V" target:self action:@selector(pasteImage)];
    openFile.image = open.image;
    pasteImage.image = paste.image;
    openFile.imagePosition = pasteImage.imagePosition = NSImageLeading;
    NSStackView *sources = [NSStackView stackViewWithViews:@[ openFile, pasteImage ]];
    sources.distribution = NSStackViewDistributionFillEqually;
    inputButtons = @[
        launchButtons[FullScreen], launchButtons[Area], launchButtons[WindowCapture], openFile, pasteImage,
        captureButton, more, open, paste
    ];
    NSTextField *instructions = [self caption:@"Or drop an image here" frame:NSZeroRect];
    welcomeEye = [EyeView new];
    NSStackView *title = appTitle(welcomeEye, NO);
    welcome = [NSStackView stackViewWithViews:@[ title, modes, sources, instructions ]];
    [sources.widthAnchor constraintEqualToConstant:246].active = YES;
    welcome.orientation = NSUserInterfaceLayoutOrientationVertical;
    welcome.alignment = NSLayoutAttributeCenterX;
    welcome.spacing = 12;
    [welcome setCustomSpacing:24 afterView:title];
    [welcome setCustomSpacing:20 afterView:modes];
    welcome.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:welcome];
    [welcome.centerXAnchor constraintEqualToAnchor:self.centerXAnchor].active = YES;
    [welcome.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-16].active = YES;
    settingsButton = [NSButton buttonWithImage:symbol(@"gearshape", @"Settings")
                                        target:NSApp.delegate
                                        action:@selector(showSettings)];
    settingsButton.frame = R(w - 46, 6, 34, 30);
    settingsButton.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin;
    settingsButton.bezelStyle = NSBezelStyleAccessoryBar;
    settingsButton.showsBorderOnlyWhileMouseInside = YES;
    settingsButton.toolTip = @"Settings (⌘,)";
    [self addSubview:settingsButton];
    NSTextField *offer = [self caption:@"Keep shortcuts ready after a restart." frame:NSZeroRect];
    NSButton *enable = [NSButton buttonWithTitle:@"Open at Login"
                                          target:NSApp.delegate
                                          action:@selector(enableLogin)];
    NSButton *dismiss = [NSButton buttonWithImage:symbol(@"xmark", @"Dismiss Login Suggestion")
                                           target:NSApp.delegate
                                           action:@selector(dismissLoginOffer)];
    dismiss.bordered = NO;
    dismiss.controlSize = NSControlSizeSmall;
    dismiss.toolTip = @"Dismiss this suggestion";
    NSImageView *bar = [NSImageView imageViewWithImage:symbol(@"menubar.rectangle", @"Menu Bar")];
    bar.contentTintColor = rgb(0xff99a3);
    loginOffer = [NSStackView stackViewWithViews:@[ bar, offer, enable, dismiss ]];
    loginOffer.edgeInsets = NSEdgeInsetsMake(8, 15, 8, 13);
    loginOffer.wantsLayer = YES;
    loginOffer.layer.backgroundColor = [rgb(0x250711) colorWithAlphaComponent:.85].CGColor;
    loginOffer.layer.borderWidth = 1;
    loginOffer.layer.borderColor = [NSColor.whiteColor colorWithAlphaComponent:.12].CGColor;
    loginOffer.layer.cornerRadius = 16;
    loginOffer.spacing = 12;
    loginOffer.translatesAutoresizingMaskIntoConstraints = NO;
    [loginOffer.heightAnchor constraintEqualToConstant:44].active = YES;
    [self addSubview:loginOffer];
    [loginOffer.centerXAnchor constraintEqualToAnchor:self.centerXAnchor].active = YES;
    [loginOffer.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-14].active = YES;
    loginOffer.hidden = YES;
    [self registerForDraggedTypes:@[ NSPasteboardTypeFileURL, NSPasteboardTypePNG, NSPasteboardTypeTIFF ]];
}
- (void)showLoginOffer:(BOOL)show {
    loginOffer.hidden = !show || photo != nil;
}
- (void)showCaptureMenu:(NSButton *)button {
    [self.captureMenu popUpMenuPositioningItem:nil
                                    atLocation:P(NSMinX(captureButton.frame), NSMaxY(button.frame) + 2)
                                        inView:controls];
}
- (void)setShortcutHint:(NSString *)shortcut forMode:(Shortcut)mode {
    CaptureChoice *button = launchButtons[mode];
    button.shortcut = shortcut;
    button.needsDisplay = YES;
    NSString *action =
        @[ @"Capture the main display", @"Drag to select an area", @"Click a window to capture it" ][mode];
    button.toolTip = shortcut.length ? [action stringByAppendingFormat:@"  %@", shortcut] : action;
    if (mode == Area)
        captureButton.toolTip = [button.toolTip stringByAppendingString:@"  (Space selects a window)"];
}
- (void)setPromptShortcut:(NSString *)shortcut {
    promptShortcut = shortcut;
}
- (BOOL)hasUnsavedChanges {
    return photo && ![copiedNote isEqual:note.stringValue] &&
           (self.window.undoManager.canUndo || note.stringValue.length);
}
- (void)show {
    [(App *)NSApp.delegate prepareEditor];
    activateEditor();
    [self.window makeKeyAndOrderFront:nil];
    if (!photo)
        [welcomeEye play];
}
- (void)configureFlow {
    flowEnabled = playEffect(flowKey);
    [flow removeFromSuperview];
    flow = nil;
}
- (void)suspend {
    [self stopAnimations];
    [flow removeFromSuperview];
    flow = nil;
    [previewPanel close];
    // The ruler can reconstruct its full-resolution pixel buffer from the photo.
    pixels = nil;
}
- (void)windowWillClose:(NSNotification *)notification {
    if (notification.object == previewPanel)
        previewPanel = nil;
}
- (void)stopAnimations {
    [flow stop];
    [arrival cancel];
    arrival = nil;
    [welcomeEye stop];
    [sidebarEye stop];
    [pulse removeAnimationForKey:@"capture"];
}
- (void)message:(NSString *)s {
    dimensions.stringValue =
        [NSString stringWithFormat:@"%@    ·    %lld × %lld px%@", names()[tool], box[0], box[1],
                                   tool != Move && (box[6] || box[7]) ? @"    ·    Original" : @""];
    showingPin = NO;
    hint.stringValue = s ?: (photo ? tips()[tool] : @"");
    self.needsDisplay = YES;
}
- (void)resetMove {
    [self finishCard:YES];
    [self checkpoint];
    [self reset];
    [self choose:tools.firstObject];
}
- (void)reset {
    bs_select(box, 8, 0, 0, 0, 0);
    [self message:nil];
}
- (void)loadImage:(NSImage *)image {
    [self loadImage:image fromScreenRect:NSZeroRect];
}
- (void)loadImage:(NSImage *)image fromScreenRect:(NSRect)shot {
    CGImageRef ref = [image CGImageForProposedRect:NULL context:nil hints:nil];
    if (!ref || !CGImageGetWidth(ref) || !CGImageGetHeight(ref)) {
        [self message:@"Choose a valid image."];
        return;
    }
    [(App *)NSApp.delegate prepareEditor];
    [self finishCard:YES];
    if (self.hasUnsavedChanges) {
        [self show];
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Replace the current edits?";
        alert.informativeText = @"The new image will replace this image and its prompt.";
        [alert addButtonWithTitle:@"Keep Editing"];
        [alert addButtonWithTitle:@"Replace"];
        if (alert.runModal != NSAlertSecondButtonReturn)
            return;
    }
    [arrival cancel];
    arrival = nil;
    [flow stop];
    copiedNote = nil;
    controls.hidden = NO;
    welcome.hidden = YES;
    settingsButton.hidden = loginOffer.hidden = YES;
    dragging = NO;
    box[0] = CGImageGetWidth(ref);
    box[1] = CGImageGetHeight(ref);
    photo = [[NSImage alloc] initWithCGImage:ref size:NSMakeSize(box[0], box[1])];
    recognitionID++;
    [previewPanel close];
    [self.window.undoManager removeAllActions];
    undoButton.enabled = NO;
    pixels = nil;
    [marks removeAllObjects];
    pending = nil;
    target.stringValue = @"";
    [self choose:tools.firstObject];
    note.stringValue = @"";
    [self reset];
    if (!NSIsEmptyRect(shot)) {
        NSWindow *window = self.window;
        NSScreen *screen = shotScreen(shot);
        if (!(window.styleMask & NSWindowStyleMaskFullScreen)) {
            [window setFrame:editorFrame(window.frame.size, shot, screen.visibleFrame) display:NO];
            [self layoutSubtreeIfNeeded];
            NSRect targetRect = [window convertRectToScreen:[self convertRect:self.imageRect toView:nil]];
            arrival = [[ShotArrival alloc] initWithWindow:window
                                                   screen:screen
                                                    image:ref
                                                   source:shot
                                                   target:targetRect
                                                  effects:shotEffects()];
            [arrival present];
        }
        [self show];
    }
    [self.window makeFirstResponder:self];
    if (self.window.isVisible) {
        [sidebarEye play];
        pulse = playPulse(self, self.imageRect, pulse);
    }
}
- (NSRect)source {
    return R(box[2], box[3], box[4], box[5]);
}
- (NSRect)imageRect {
    NSSize s = self.bounds.size;
    if (!photo)
        return NSZeroRect;
    CGFloat z = MIN((s.width - 188) / box[0], (s.height - 166) / box[1]);
    return R(140 + (s.width - 140 - box[0] * z) / 2, 50 + (s.height - 150 - box[1] * z) / 2, box[0] * z,
             box[1] * z);
}
- (NSString *)descriptionForAgent:(BOOL)full {
    uint8_t bytes[512];
    NSUInteger len = bs_describe(box, 8, full, bytes, sizeof bytes);
    return [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
}
- (NSString *)prompt {
    NSString *s = (NSIsEmptyRect(self.source) || (tool != Move && !box[6] && !box[7]))
                      ? @"Review this screenshot."
                      : [self descriptionForAgent:YES];
    NSMutableArray *lines = [NSMutableArray array];
    for (Mark *m in marks) {
        NSString *task = [m task:unit];
        if (task)
            [lines addObject:task];
    }
    if (lines.count) {
        NSString *context = [NSString stringWithFormat:@"Image %lld × %lld px. Coordinates start at the top "
                                                       @"left. Verify the changes with a new capture.",
                                                       box[0], box[1]];
        s = [NSString stringWithFormat:@"%@\n%@", [lines componentsJoinedByString:@"\n"],
                                       box[6] || box[7] ? s : context];
    }
    return note.stringValue.length ? [NSString stringWithFormat:@"%@\n%@", note.stringValue, s] : s;
}
- (void)drawCapture:(NSRect)r moved:(BOOL)moved handles:(BOOL)handles {
    [photo drawInRect:r
              fromRect:NSZeroRect
             operation:NSCompositingOperationSourceOver
              fraction:1
        respectFlipped:YES
                 hints:nil];

    if (NSIsEmptyRect(self.source) || (tool != Move && !box[6] && !box[7])) {
        [self drawMarks:r interactive:handles];
        return;
    }
    CGFloat z = r.size.width / box[0];
    NSRect src = R(r.origin.x + box[2] * z, r.origin.y + box[3] * z, box[4] * z, box[5] * z);
    NSRect dst = src;
    if (moved && (box[6] || box[7])) {
        dst = NSOffsetRect(src, box[6] * z, box[7] * z);
        // Keep the old site hatched. Never invent the pixels under a moved control.
        [NSGraphicsContext saveGraphicsState];
        NSRectClip(src);
        fill(src, 0, 0x382023);
        [rgb(0x66323a) setStroke];
        for (CGFloat x = NSMinX(src) - src.size.height; x < NSMaxX(src); x += 9)
            [NSBezierPath strokeLineFromPoint:P(x, NSMaxY(src)) toPoint:P(x + src.size.height, NSMinY(src))];
        [NSGraphicsContext restoreGraphicsState];
        [NSGraphicsContext saveGraphicsState];
        NSRectClip(dst);
        [photo drawInRect:NSOffsetRect(r, box[6] * z, box[7] * z)
                  fromRect:NSZeroRect
                 operation:NSCompositingOperationCopy
                  fraction:1
            respectFlipped:YES
                     hints:nil];
        [NSGraphicsContext restoreGraphicsState];
    }
    stroke(dst, 2, 0xff6d55);
    [self drawMarks:r interactive:handles];
    if (!handles || tool != Move)
        return;
    for (int i = 0; i < 4; i++)
        fill(R((i & 1 ? NSMaxX(dst) : NSMinX(dst)) - 3, (i & 2 ? NSMaxY(dst) : NSMinY(dst)) - 3, 6, 6), 0,
             0xffc7ad);
    NSString *tag = box[6] || box[7] ? [self descriptionForAgent:NO] : @"Drag to move";
    CGFloat tw = [tag sizeWithAttributes:@{NSFontAttributeName : mono(13)}].width + 20;
    CGFloat x = MIN(NSMinX(dst), NSMaxX(self.bounds) - tw - 10);
    CGFloat y = NSMinY(dst) - 30;
    if (y < NSMaxY(captureButton.frame) + 4)
        y = NSMaxY(dst) + 30 < NSMinY(hint.frame) ? NSMaxY(dst) + 4 : NSMinY(dst) + 4;
    fill(R(x, y, tw, 26), 5, 0xff8069);
    centeredLabel(tag, P(x + tw / 2, y + 13), mono(13), 0x31090d);
}
- (void)drawRect:(NSRect)dirty {
    CGFloat w = NSWidth(self.bounds), h = NSHeight(self.bounds);
    fill(self.bounds, 0, 0x210910);
    NSRect field = photo ? R(140, 0, w - 140, h - 58) : self.bounds;
    [[[NSGradient alloc] initWithColors:@[ rgb(0xa70c28), rgb(0x530619), rgb(0x1c050f) ]]
                    drawInRect:field
        relativeCenterPosition:P(-.45, -.65)];
    [[NSColor.whiteColor colorWithAlphaComponent:.10] setFill];
    NSBezierPath *grid = [NSBezierPath bezierPath];
    for (CGFloat x = NSMinX(field) + 14; x < w; x += 20)
        for (CGFloat y = 50; y < NSMaxY(field) - 40; y += 20)
            [grid appendBezierPathWithRect:R(x, y, 1, 1)];
    [grid fill];
    if (!photo)
        return;
    [rgb(0x702033) setFill];
    NSRectFill(R(139, 0, 1, h - 58));
    NSRectFill(R(0, h - 59, w, 1));
    NSRectFill(R(14, NSMinY(tools[Arrow].frame) - 8, 110, 1));
    NSRectFill(R(14, NSMinY(tools[Crop].frame) - 8, 110, 1));
    NSRect selected = tools[tool].frame;
    NSBezierPath *pill = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(selected, -7, 0)
                                                         xRadius:8
                                                         yRadius:8];
    [[[NSGradient alloc] initWithStartingColor:rgb(0xff2342) endingColor:rgb(0xb00022)] drawInBezierPath:pill
                                                                                                   angle:90];
    for (NSButton *b in tools)
        centeredLabel([keys()[b.tag] uppercaseString], P(117, NSMidY(b.frame)), mono(10),
                      b.tag == tool ? 0xffe6e9 : 0xb38892);
    NSRect r = self.imageRect;
    [NSGraphicsContext saveGraphicsState];
    NSShadow *shadow = [NSShadow new];
    shadow.shadowColor = [NSColor.blackColor colorWithAlphaComponent:.45];
    shadow.shadowBlurRadius = 14;
    shadow.shadowOffset = NSMakeSize(0, -4);
    [shadow set];
    stroke(NSInsetRect(r, -.5, -.5), 1, 0x783543);
    [NSGraphicsContext restoreGraphicsState];
    [self drawCapture:r moved:tool == Move handles:YES];
}
- (NSPoint)pixel:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    NSRect r = self.imageRect;
    CGFloat z = r.size.width / box[0];
    return P(round((p.x - r.origin.x) / z), round((p.y - r.origin.y) / z));
}
- (void)choose:(id)sender {
    [self finishCard:YES];
    tool = [sender tag];
    if (tool != Spacing && tool != Color)
        pixels = nil;
    axis = 0;
    pending = nil;
    dragging = NO;
    for (NSButton *b in tools) {
        b.contentTintColor = b.tag == tool ? NSColor.whiteColor : rgb(0xffe9e9);
        b.font = b.tag == tool ? font(13) : [NSFont systemFontOfSize:13];
    }
    resetButton.hidden = tool != Move;
    textAlignment.hidden = tool != Text;
    target.hidden = units.hidden = tool != Spacing;
    [self.window makeFirstResponder:self];
    [self message:nil];
}
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (tracker)
        [self removeTrackingArea:tracker];
    tracker = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                           options:NSTrackingActiveInKeyWindow | NSTrackingMouseMoved |
                                                   NSTrackingMouseEnteredAndExited | NSTrackingInVisibleRect
                                             owner:self
                                          userInfo:nil];
    [self addTrackingArea:tracker];
}
- (void)mouseExited:(NSEvent *)e {
    [flow lift];
    if (!dragging) {
        pending = nil;
        self.needsDisplay = YES;
    }
}
- (void)toggleUnits {
    copiedNote = nil;
    unit = unit == 1 ? 2 : 1;
    units.title = unit == 1 ? @"1×  px" : @"2×  pt";
    target.stringValue = @"";
    pending = nil;
    [self message:nil];
}
- (void)restore:(NSImage *)image marks:(NSArray *)saved geometry:(NSData *)geo {
    [flow stop];
    [self checkpoint];
    photo = image;
    pixels = nil;
    marks = saved.mutableCopy;
    pending = nil;
    [geo getBytes:box length:sizeof box];
    recognitionID++;
    [previewPanel close];
    [self message:nil];
}
- (void)checkpoint {
    copiedNote = nil;
    [[self.window.undoManager prepareWithInvocationTarget:self] restore:photo
                                                                  marks:marks.copy
                                                               geometry:[NSData dataWithBytes:box
                                                                                       length:sizeof box]];
    undoButton.enabled = YES;
}
- (void)undoEdit {
    [self finishCard:YES];
    [self.window makeFirstResponder:self];
    [self.window.undoManager undo];
    undoButton.enabled = self.window.undoManager.canUndo;
}
- (void)drawMarks:(NSRect)r interactive:(BOOL)interactive {
    [NSGraphicsContext saveGraphicsState];
    NSRectClip(r);
    for (Mark *m in marks)
        if (!interactive || m != original)
            [m draw:r scale:r.size.width / box[0] units:unit];
    if (interactive && draft.tool == Pin)
        [draft draw:r scale:r.size.width / box[0] units:unit];
    if (interactive && pending.tool != Text)
        [pending draw:r scale:r.size.width / box[0] units:unit];
    [NSGraphicsContext restoreGraphicsState];
}
- (NSBitmapImageRep *)pixelData {
    if (!pixels) {
        pixels = bitmap(box[0], box[1], ^{
            [self->photo drawInRect:R(0, 0, self->box[0], self->box[1])
                           fromRect:NSZeroRect
                          operation:NSCompositingOperationCopy
                           fraction:1
                     respectFlipped:YES
                              hints:nil];
        });
    }
    return pixels;
}
- (void)probe:(NSPoint)p {
    pending = nil;
    if (!NSPointInRect(p, R(0, 0, box[0], box[1]))) {
        self.needsDisplay = YES;
        return;
    }
    NSBitmapImageRep *src = self.pixelData;
    int64_t edges[4] = {0};
    bs_gap(src.bitmapData, src.bytesPerRow * src.pixelsHigh, src.bytesPerRow, box[0], box[1], p.x, p.y, edges,
           4);
    BOOL vertical = axis ? axis == 2 : bs_axis(edges, 4, box[0], box[1]);
    pending = [Mark new];
    pending.tool = Spacing;
    pending.a = vertical ? P(p.x, edges[2]) : P(edges[0], p.y);
    pending.b = vertical ? P(p.x, edges[3]) : P(edges[1], p.y);
    pending.target = target.doubleValue * unit;
    self.needsDisplay = YES;
}
- (void)mouseMoved:(NSEvent *)e {
    if (flowEnabled && !writer && !capturing && !dragging) {
        NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
        NSRect image = self.imageRect;
        if (!flow && !NSPointInRect(p, image)) {
            flow = [BloodFlow underControlsOf:self];
            flow.durationScale = timeScale();
            flowEnabled = flow != nil;
        }
        [flow moveTo:p avoiding:image];
    }
    if (!photo || writer)
        return;
    if (tool == Pin) {
        NSPoint p = [self pixel:e];
        CGFloat radius = 16 * box[0] / self.imageRect.size.width;
        for (Mark *m in marks)
            if (m.tool == Pin && hypot(m.a.x - p.x, m.a.y - p.y) < radius) {
                NSString *msg = [m task:unit];
                [self
                    message:msg.length > 90 ? [[msg substringToIndex:90] stringByAppendingString:@"…"] : msg];
                showingPin = YES;
                return;
            }
        if (showingPin)
            [self message:nil];
    }
    if (tool != Spacing || dragging)
        return;
    hover = [self pixel:e];
    [self probe:hover];
}
- (void)layoutCard {
    if (!writer)
        return;
    NSRect image = self.imageRect;
    CGFloat z = NSWidth(image) / box[0];
    draft.text = writer.string;
    CGFloat size = draft.textSize * z;
    NSRect r;
    if (draft.tool == Pin) {
        size = 14;
        CGFloat w = 300;
        CGFloat x = NSMinX(image) + draft.a.x * z;
        CGFloat y = NSMinY(image) + draft.a.y * z;
        r = R(MIN(NSWidth(self.bounds) - w - 12, x + 20), MIN(NSHeight(self.bounds) - 160, y + 16), w, 84);
    } else {
        r = [draft card:image scale:z];
    }
    card.frame = r;
    if (writer.font.pointSize != size)
        writer.font = font(size);
    NSRect inner = NSInsetRect(card.contentView.bounds, size / 2, size / 4);
    writer.frame = R(inner.origin.x, inner.origin.y, MAX(1, NSWidth(inner)), MAX(1, NSHeight(inner)));
    writer.textContainer.containerSize = writer.bounds.size;
    [self setNeedsDisplay:YES];
}
- (void)layout {
    [super layout];
    if (pulse && !NSEqualRects(pulse.frame, NSInsetRect(self.imageRect, -4, -4)))
        [pulse removeAnimationForKey:@"capture"];
    [self layoutCard];
}
- (void)alignText:(NSSegmentedControl *)sender {
    if (!writer || draft.tool != Text)
        return;
    draft.alignment = [sender tagForSegment:sender.selectedSegment];
    writer.alignment = draft.alignment;
    [self.window makeFirstResponder:writer];
}
- (void)editCard:(Mark *)mark {
    original = [marks containsObject:mark] ? mark : nil;
    draft = [Mark new];
    draft.tool = mark.tool;
    draft.a = mark.a;
    draft.number = mark.number;
    draft.textSize = mark.textSize ?: 16 * box[0] / NSWidth(self.imageRect);
    if (draft.tool == Text) {
        if (original)
            [textAlignment selectSegmentWithTag:original.alignment];
        draft.alignment = [textAlignment tagForSegment:textAlignment.selectedSegment];
    }
    if (!draft.number && draft.tool == Pin) {
        draft.number = 1;
        for (Mark *other in marks)
            if (other.tool == Pin)
                draft.number++;
    }
    card = [NSBox new];
    card.boxType = NSBoxCustom;
    card.borderWidth = 0;
    card.contentViewMargins = NSZeroSize;
    card.cornerRadius = 6;
    card.fillColor = draft.tool == Pin ? NSColor.textBackgroundColor : rgb(0xb5082b);
    [self addSubview:card];
    writer = [[NSTextView alloc] initWithFrame:R(0, 0, 100, 24)];
    writer.richText = NO;
    writer.drawsBackground = NO;
    writer.textContainer.lineFragmentPadding = 0;
    writer.textColor = draft.tool == Pin ? NSColor.textColor : NSColor.whiteColor;
    writer.insertionPointColor = writer.textColor;
    writer.string = mark.text ?: @"";
    writer.alignment = draft.alignment;
    writer.delegate = self;
    [card.contentView addSubview:writer];
    [self layoutCard];
    [self.window makeFirstResponder:writer];
    [writer setSelectedRange:NSMakeRange(writer.string.length, 0)];
    [self message:draft.tool == Pin ? @"Describe the change. Only the pin number appears on the image. "
                                      @"Return applies. Escape cancels."
                                    : @"Shift-Return adds a line. Return applies. Escape cancels."];
}
- (void)textDidChange:(NSNotification *)n {
    [self layoutCard];
}
- (void)textDidEndEditing:(NSNotification *)n {
    [self finishCard:YES];
}
- (BOOL)textView:(NSTextView *)view doCommandBySelector:(SEL)action {
    if (action == @selector(insertNewline:) &&
        (NSApp.currentEvent.modifierFlags & NSEventModifierFlagShift)) {
        [view insertText:@"\n" replacementRange:view.selectedRange];
        return YES;
    }
    if (action != @selector(insertNewline:) && action != @selector(cancelOperation:))
        return NO;
    [self finishCard:action == @selector(insertNewline:)];
    return YES;
}
- (void)finishCard:(BOOL)apply {
    if (!writer)
        return;
    draft.text = writer.string;
    writer.delegate = nil;
    if (self.window.firstResponder == writer)
        [self.window makeFirstResponder:self];
    [card removeFromSuperview];
    card = nil;
    writer = nil;
    if (apply && (![draft.text isEqual:original.text] || draft.alignment != original.alignment) &&
        [draft.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) {
        [self checkpoint];
        if (original)
            marks[[marks indexOfObjectIdenticalTo:original]] = draft;
        else
            [marks addObject:draft];
    }
    draft = original = nil;
    [self message:nil];
}
- (void)mouseDown:(NSEvent *)e {
    [flow stop];
    [self finishCard:YES];
    [self.window makeFirstResponder:self];
    pending = nil;
    NSPoint location = [self convertPoint:e.locationInWindow fromView:nil];
    if (!NSPointInRect(location, self.imageRect)) {
        [self.window performWindowDragWithEvent:e];
        return;
    }
    start = [self pixel:e];
    dragging = NSPointInRect(start, R(0, 0, box[0], box[1]));
    if (!dragging)
        return;
    if (tool == Text || tool == Pin) {
        NSRect image = self.imageRect;
        CGFloat z = NSWidth(image) / box[0];
        for (Mark *m in marks.reverseObjectEnumerator)
            if (m.tool == tool && (tool == Text ? NSPointInRect(location, [m card:image scale:z])
                                                : hypot(start.x - m.a.x, start.y - m.a.y) * z <= 15)) {
                dragging = NO;
                [self editCard:m];
                return;
            }
    }
    if (tool == Spacing && e.clickCount == 2 && marks.lastObject.tool == Spacing) {
        dragging = NO;
        Mark *last = marks.lastObject;
        NSAlert *ask = [NSAlert new];
        ask.messageText = @"Set the target gap";
        ask.informativeText = [NSString stringWithFormat:@"Measured %g %@. Leave blank for measurement only.",
                                                         last.length / unit, unit == 1 ? @"px" : @"pt"];
        NSTextField *f =
            [NSTextField textFieldWithString:last.target > 0 ? @(last.target / unit).stringValue : @""];
        f.frame = R(0, 0, 210, 26);
        ask.accessoryView = f;
        ask.window.initialFirstResponder = f;
        [ask addButtonWithTitle:@"Apply"];
        [ask addButtonWithTitle:@"Cancel"];
        if (ask.runModal == NSAlertFirstButtonReturn) {
            [self checkpoint];
            Mark *replacement = [Mark new];
            replacement.a = last.a;
            replacement.b = last.b;
            replacement.tool = Spacing;
            replacement.target = f.doubleValue * unit;
            marks[marks.count - 1] = replacement;
            [self message:[@"Pinned  " stringByAppendingString:[replacement dimension:unit]]];
        }
        return;
    }
    if (tool == Move) {
        [self checkpoint];
        offset = P(box[6], box[7]);
        moving = NSPointInRect(start, NSOffsetRect(self.source, offset.x, offset.y));
    } else if (tool == Spacing)
        [self probe:start];
    else if (tool == Color) {
        NSColor *c = [[self.pixelData colorAtX:start.x
                                             y:start.y] colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
        NSString *hex =
            [NSString stringWithFormat:@"#%02lX%02lX%02lX", lround(c.redComponent * 255),
                                       lround(c.greenComponent * 255), lround(c.blueComponent * 255)];
        [self copyText:hex];
        [self message:[@"Copied " stringByAppendingString:hex]];
        dragging = NO;
    } else {
        pending = [Mark new];
        pending.a = pending.b = start;
        pending.tool = tool;
    }
}
- (void)mouseDragged:(NSEvent *)e {
    if (!dragging)
        return;
    NSPoint p = [self pixel:e];
    p.x = MAX(0, MIN(p.x, box[0]));
    p.y = MAX(0, MIN(p.y, box[1]));
    if (tool == Move) {
        if (moving)
            bs_move(box, 8, offset.x + p.x - start.x, offset.y + p.y - start.y,
                    e.modifierFlags & NSEventModifierFlagShift);
        else
            bs_select(box, 8, start.x, start.y, p.x, p.y);
    } else if (tool == Spacing) {
        CGFloat dx = p.x - start.x, dy = p.y - start.y;
        if (hypot(dx, dy) < 3)
            return;
        pending.a = start;
        pending.b = fabs(dx) > fabs(dy) ? P(p.x, start.y) : P(start.x, p.y);
    } else
        pending.b = p;
    [self message:nil];
}
- (NSImage *)renderRegion:(NSRect)area mask:(NSRect)mask flatten:(BOOL)flatten {
    NSBitmapImageRep *rep = bitmap(area.size.width, area.size.height, ^{
        NSRect dest = R(-area.origin.x, -area.origin.y, self->box[0], self->box[1]);
        [self->photo drawInRect:dest
                       fromRect:NSZeroRect
                      operation:NSCompositingOperationCopy
                       fraction:1
                 respectFlipped:YES
                          hints:nil];
        if (flatten) {
            for (Mark *m in self->marks)
                if (m.tool != Pin && m.tool != Spacing)
                    [m draw:dest scale:1 units:self->unit];
        }
        if (!NSIsEmptyRect(mask))
            fill(mask, 0, 0x000000);
    });
    return rep ? [[NSImage alloc] initWithCGImage:rep.CGImage size:area.size] : nil;
}
- (NSString *)recognizedText:(CGImageRef)ref {
    VNRecognizeTextRequest *request = [VNRecognizeTextRequest new];
    request.recognitionLevel = VNRequestTextRecognitionLevelFast;
    VNImageRequestHandler *handler = [[VNImageRequestHandler alloc] initWithCGImage:ref options:@{}];
    if (![handler performRequests:@[ request ] error:NULL])
        return nil;
    NSMutableArray *lines = [NSMutableArray array];
    for (VNRecognizedTextObservation *o in request.results) {
        NSString *s = [o topCandidates:1].firstObject.string;
        if (s)
            [lines addObject:s];
    }
    return [lines componentsJoinedByString:@"\n"];
}
- (void)recognize:(NSImage *)image {
    CGImageRef ref = CGImageRetain([image CGImageForProposedRect:NULL context:nil hints:nil]);
    NSUInteger token = ++recognitionID;
    NSInteger change = NSPasteboard.generalPasteboard.changeCount;
    [self message:@"Reading text locally…"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *text = [self recognizedText:ref];
        CGImageRelease(ref);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (token != self->recognitionID)
                return;
            if (change != NSPasteboard.generalPasteboard.changeCount) {
                [self message:@"Clipboard changed. Select the text again."];
                return;
            }
            if (text.length) {
                [self copyText:text];
                [self message:@"Copied recognized text."];
            } else
                [self message:@"No text found."];
        });
    });
}
- (void)mouseUp:(NSEvent *)e {
    if (!dragging)
        return;
    dragging = NO;
    self.needsDisplay = YES;
    Mark *m = pending;
    pending = nil;
    if (!m)
        return;
    NSRect area = between(m.a, m.b);
    if (tool == Pin || tool == Text) {
        [self editCard:m];
        return;
    } else if (tool == Arrow || tool == Spacing) {
        if (!m.length)
            return;
    } else if (NSIsEmptyRect(area))
        return;
    if (tool == OCR || tool == Redact || tool == Crop) {
        NSImage *img = [self renderRegion:tool == Redact ? R(0, 0, box[0], box[1]) : area
                                     mask:tool == Redact ? area : NSZeroRect
                                  flatten:tool == Crop];
        if (!img) {
            [self message:@"Cannot render this area."];
            return;
        }
        if (tool == OCR) {
            [self recognize:img];
            return;
        }
        recognitionID++;
        [previewPanel close];
        [self checkpoint];
        photo = img;
        pixels = nil;
        if (tool == Crop) {
            box[0] = img.size.width;
            box[1] = img.size.height;
            [marks removeAllObjects];
            [self reset];
        } else
            [self message:@"Covered in the source and all exports. Review your notes before sharing."];
        return;
    }
    [self checkpoint];
    [marks addObject:m];
    if (tool == Spacing) {
        target.stringValue = @"";
        [self message:[@"Pinned  " stringByAppendingString:[m dimension:unit]]];
    } else
        [self message:nil];
}
- (void)keyDown:(NSEvent *)e {
    if (photo && !(e.modifierFlags &
                   (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption))) {
        NSUInteger index = [keys() indexOfObject:e.charactersIgnoringModifiers.lowercaseString];
        if (index != NSNotFound) {
            [self choose:tools[index]];
            return;
        }
    }
    if (!photo || !e.charactersIgnoringModifiers.length)
        return;
    unichar k = [e.charactersIgnoringModifiers characterAtIndex:0];
    int step = (e.modifierFlags & NSEventModifierFlagShift) ? 10 : 1;
    if (k == 27) {
        [self choose:tools.firstObject];
        return;
    }
    if (tool == Spacing && k >= NSUpArrowFunctionKey && k <= NSRightArrowFunctionKey) {
        int choice = (k == NSUpArrowFunctionKey || k == NSDownArrowFunctionKey) ? 2 : 1;
        axis = axis == choice ? 0 : choice;
        [self probe:hover];
        [self message:@[
            @"Auto axis", @"Horizontal · press again for auto", @"Vertical · press again for auto"
        ][axis]];
        return;
    }
    if (tool == Move && k >= NSUpArrowFunctionKey && k <= NSRightArrowFunctionKey &&
        !NSIsEmptyRect(self.source)) {
        [self checkpoint];
        bs_move(box, 8, box[6] + step * ((k == NSRightArrowFunctionKey) - (k == NSLeftArrowFunctionKey)),
                box[7] + step * ((k == NSDownArrowFunctionKey) - (k == NSUpArrowFunctionKey)), false);
        [self message:nil];
        return;
    }
    [super keyDown:e];
}
- (void)copy:(id)sender {
    [self copyPlain];
}
- (void)paste:(id)sender {
    [self pasteImage];
}
- (void)undo:(id)sender {
    [self undoEdit];
}
- (void)redo:(id)sender {
    [self.window.undoManager redo];
}
- (BOOL)validateUserInterfaceItem:(id<NSValidatedUserInterfaceItem>)item {
    SEL action = item.action;
    if (action == @selector(capture:) || action == @selector(openFile) || action == @selector(pasteImage) ||
        action == @selector(paste:))
        return !capturing;
    if (action == @selector(undo:))
        return self.window.undoManager.canUndo;
    if (action == @selector(redo:))
        return self.window.undoManager.canRedo;
    return action == @selector(show) || photo != nil;
}
- (void)openFile {
    [self show];
    NSOpenPanel *p = NSOpenPanel.openPanel;
    p.allowedContentTypes = @[ UTTypeImage ];
    if ([p runModal] == NSModalResponseOK)
        [self loadImage:[[NSImage alloc] initWithContentsOfURL:p.URL]];
}
- (void)pasteImage {
    [self show];
    NSPasteboard *pb = NSPasteboard.generalPasteboard;
    NSData *png = [pb dataForType:NSPasteboardTypePNG];
    [self loadImage:png ? [[NSImage alloc] initWithData:png] : [[NSImage alloc] initWithPasteboard:pb]];
}
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender {
    return NSDragOperationCopy;
}
- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender {
    NSPasteboard *p = sender.draggingPasteboard;
    NSURL *url = [p readObjectsForClasses:@[ NSURL.class ]
                                  options:@{NSPasteboardURLReadingFileURLsOnlyKey : @YES}]
                     .firstObject;
    NSImage *img = url ? [[NSImage alloc] initWithContentsOfURL:url] : [[NSImage alloc] initWithPasteboard:p];
    [self loadImage:img];
    return img != nil;
}
- (void)capture:(id)sender {
    Shortcut mode = [sender tag];
    if ([sender isKindOfClass:NSMenuItem.class]) {
        // Let AppKit dismiss the menu before the picker or access hint appears.
        dispatch_async(dispatch_get_main_queue(), ^{
            [self captureMode:mode];
        });
    } else {
        [self captureMode:mode];
    }
}
- (void)setCapturing:(BOOL)active {
    if (active)
        [flow stop];
    capturing = active;
    for (NSButton *button in inputButtons)
        button.enabled = !active;
}
- (void)captureMode:(Shortcut)mode {
    if (capturing || self.window.attachedSheet || NSApp.modalWindow)
        return;
    if (![(App *)NSApp.delegate prepareCapture])
        return;
    [arrival cancel];
    arrival = nil;
    [previewPanel close];
    NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    NSFileManager *fm = NSFileManager.defaultManager;
    if (![fm createDirectoryAtPath:dir
            withIntermediateDirectories:NO
                             attributes:@{NSFilePosixPermissions : @0700}
                                  error:NULL]) {
        [self message:@"Could not create a temporary folder."];
        return;
    }
    NSString *path = [dir stringByAppendingPathComponent:@"capture.png"];
    [self finishCard:YES];
    [self setCapturing:YES];
    BOOL wasVisible = self.window.isVisible;
    BOOL wasActive = NSApp.active;
    [self.window orderOut:nil];
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:@"/usr/sbin/screencapture"];
    task.arguments = captureArguments(mode, path);
    ShotLocation *location = mode == FullScreen ? nil : [ShotLocation new];
    [location start];
    void (^finish)(void) = ^{
        [location stop];
        NSImage *img = [[NSImage alloc] initWithData:[NSData dataWithContentsOfFile:path]];
        [fm removeItemAtPath:dir error:NULL];
        [self setCapturing:NO];
        if (img) {
            NSRect source = location ? [location sourceForImage:img] : NSScreen.screens.firstObject.frame;
            [self loadImage:img fromScreenRect:source];
        } else {
            if (wasVisible && wasActive)
                [self show];
            else if (wasVisible)
                [self.window orderBack:nil];
            else if (mode == FullScreen)
                [self show];
            if (mode == FullScreen || wasVisible)
                [self message:mode == FullScreen ? @"Could not capture the main display." : nil];
        }
    };
    task.terminationHandler = ^(NSTask *t) {
        (void)t;
        dispatch_async(dispatch_get_main_queue(), finish);
    };
    if (![task launchAndReturnError:NULL]) {
        finish();
        [self message:@"Could not start the macOS screenshot tool."];
    }
}
- (NSBitmapImageRep *)sheet {
    if (!photo)
        return nil;
    int w = box[0], h = box[1];
    if (!box[6] && !box[7])
        return [self annotated];
    // Keep both panels at source resolution so ruler values remain valid.
    return bitmap(w, 2 * h + 76, ^{
        fill(R(0, 0, w, 2 * h + 76), 0, 0x202024);
        for (int i = 0; i < 2; i++) {
            int y = i * (h + 38);
            label(i ? @"Proposed" : @"Original", 12, y + 9, font(15), 0xffffff);
            [self drawCapture:R(0, y + 38, w, h) moved:i == 1 handles:NO];
        }
    });
}
- (NSBitmapImageRep *)annotated {
    if (!photo)
        return nil;
    return bitmap(box[0], box[1], ^{
        [self drawCapture:R(0, 0, self->box[0], self->box[1]) moved:YES handles:NO];
    });
}
- (NSData *)png {
    return [self.sheet representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}
- (NSData *)plain {
    return [self.annotated representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}
- (BOOL)write:(NSPasteboard *)pb image:(NSData *)image text:(NSString *)text {
    NSPasteboardItem *item = [NSPasteboardItem new];
    if ((!image.length && !text.length) || (image && ![item setData:image forType:NSPasteboardTypePNG]) ||
        (text && ![item setString:text forType:NSPasteboardTypeString]))
        return NO;
    [pb prepareForNewContentsWithOptions:NSPasteboardContentsCurrentHostOnly];
    return [pb writeObjects:@[ item ]];
}
- (void)copyPlain {
    [self finishCard:YES];
    [self message:[self write:NSPasteboard.generalPasteboard image:self.png text:nil]
                      ? @"Copied the image."
                      : @"Could not copy the image."];
}
- (void)copyImage {
    [self finishCard:YES];
    NSData *image = self.png;
    BOOL copied = image && [self write:NSPasteboard.generalPasteboard image:image text:self.prompt];
    if (copied) {
        copiedNote = note.stringValue.copy;
        [sidebarEye play];
    }
    NSString *fallback =
        promptShortcut.length
            ? [NSString stringWithFormat:@"press %@ in your chat to copy the prompt, then paste again.",
                                         promptShortcut]
            : @"use Copy Prompt in the menu bar, then paste again.";
    [self message:copied ? [@"Copied both. If you see only the image, " stringByAppendingString:fallback]
                         : @"Could not copy both."];
}
- (void)copyPrompt {
    if (!photo || NSApp.modalWindow) {
        NSBeep();
        return;
    }
    [self finishCard:YES];
    [self copyText:self.prompt];
}
- (void)copyText:(NSString *)text {
    BOOL ok = [self write:NSPasteboard.generalPasteboard image:nil text:text];
    if (!ok)
        NSBeep();
    [self message:ok ? @"Copied text." : @"Could not copy text."];
}
- (void)preview {
    [self finishCard:YES];
    NSBitmapImageRep *rep = self.sheet;
    if (!rep) {
        [self message:@"Cannot preview this image."];
        return;
    }
    [previewPanel close];
    previewPanel = [self previewForImage:rep];
    previewPanel.delegate = self;
    [previewPanel center];
    [previewPanel makeKeyAndOrderFront:nil];
}
- (NSPanel *)previewForImage:(NSBitmapImageRep *)rep {
    CGFloat zoom = MIN(1, 830. / rep.pixelsWide);
    CGFloat topInset = 36, promptHeight = 120, bottomInset = promptHeight + 10;
    CGFloat height = MAX(240, MIN(700, ceil(zoom * rep.pixelsHigh) + topInset + bottomInset));
    NSPanel *p = [[NSPanel alloc] initWithContentRect:R(0, 0, 850, height)
                                            styleMask:baseWindowStyle | NSWindowStyleMaskResizable
                                              backing:NSBackingStoreBuffered
                                                defer:NO];
    styleWindow(p, @"Image & Prompt");
    p.releasedWhenClosed = NO;
    p.contentMinSize = NSMakeSize(400, 240);
    NSScrollView *scroll =
        [[NSScrollView alloc] initWithFrame:R(10, bottomInset, 830, height - topInset - bottomInset)];
    scroll.drawsBackground = NO;
    NSScrollView *prompt = [[NSScrollView alloc] initWithFrame:R(0, 0, 850, promptHeight)];
    prompt.autoresizingMask = NSViewWidthSizable;
    prompt.hasVerticalScroller = YES;
    prompt.autohidesScrollers = YES;
    prompt.drawsBackground = NO;
    NSTextView *text = [[NSTextView alloc] initWithFrame:prompt.bounds];
    text.autoresizingMask = NSViewWidthSizable;
    text.textContainerInset = NSMakeSize(10, 8);
    text.textContainer.lineFragmentPadding = 0;
    text.font = font(13);
    text.drawsBackground = NO;
    text.string = self.prompt;
    text.editable = NO;
    prompt.documentView = text;
    [p.contentView addSubview:prompt];
    scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    scroll.autohidesScrollers = YES;
    scroll.hasVerticalScroller = YES;
    scroll.hasHorizontalScroller = YES;
    NSImageView *image = [[NSImageView alloc] initWithFrame:R(0, 0, rep.pixelsWide, rep.pixelsHigh)];
    image.image = [[NSImage alloc] initWithCGImage:rep.CGImage size:NSZeroSize];
    scroll.documentView = image;
    [p.contentView addSubview:scroll];
    scroll.allowsMagnification = YES;
    scroll.minMagnification = MIN(.1, zoom * .9);
    scroll.maxMagnification = 3;
    // Fit before measuring the space taken by a non-overlay vertical scroller.
    scroll.magnification = zoom;
    [scroll tile];
    if (zoom * rep.pixelsHigh > NSHeight(scroll.frame))
        scroll.magnification = MIN(zoom, scroll.contentSize.width / rep.pixelsWide);
    [image scrollPoint:P(0, rep.pixelsHigh)];
    return p;
}
- (void)save {
    [self finishCard:YES];
    NSSavePanel *panel = NSSavePanel.savePanel;
    panel.allowedContentTypes = @[ UTTypePNG ];
    panel.nameFieldStringValue = @"Bloodshot.png";
    NSButton *ai = [NSButton checkboxWithTitle:@"Include original and proposed images" target:nil action:nil];
    ai.state = NSControlStateValueOn;
    if (box[6] || box[7])
        panel.accessoryView = ai;
    if ([panel runModal] == NSModalResponseOK)
        [self message:[(ai.state == NSControlStateValueOn ? self.png : self.plain) writeToURL:panel.URL
                                                                                   atomically:YES]
                          ? @"Saved PNG."
                          : @"Could not save PNG."];
}
- (void)dragFrom:(NSPoint)a to:(NSPoint)b {
    NSRect rect = self.imageRect;
    CGFloat z = rect.size.width / box[0];
    for (int i = 0; i < 3; i++) {
        NSPoint p = i ? b : a;
        NSPoint loc = [self convertPoint:P(rect.origin.x + p.x * z, rect.origin.y + p.y * z) toView:nil];
        NSEventType kind = i == 0   ? NSEventTypeLeftMouseDown
                           : i == 1 ? NSEventTypeLeftMouseDragged
                                    : NSEventTypeLeftMouseUp;
        NSEvent *event = [NSEvent mouseEventWithType:kind
                                            location:loc
                                       modifierFlags:0
                                           timestamp:0
                                        windowNumber:self.window.windowNumber
                                             context:nil
                                         eventNumber:i
                                          clickCount:1
                                            pressure:1];
        if (!i)
            [self mouseDown:event];
        else if (i == 1)
            [self mouseDragged:event];
        else
            [self mouseUp:event];
    }
}
- (void)smoke {
    NSCAssert([captureArguments(FullScreen, @"x") containsObject:@"-m"] &&
                  [captureArguments(WindowCapture, @"x") containsObject:@"-W"] &&
                  [captureArguments(Area, @"x") containsObject:@"-i"] &&
                  ![captureArguments(Area, @"x") containsObject:@"-W"],
              @"capture modes");
    NSCAssert([NSImage imageNamed:@"Status"] && [NSBundle.mainBundle imageForResource:@"Bloodshot.icns"],
              @"missing icon resources");
    NSCAssert(!photo && controls.hidden && !welcome.hidden, @"normal launch must not load a sample");
    [self showLoginOffer:YES];
    for (Shortcut i = FullScreen; i <= WindowCapture; i++)
        [self setShortcutHint:[NSString stringWithFormat:@"⇧⌘%ld", (long)i + 1] forMode:i];
    saveSnapshot(self.window, @"build/welcome.png");
    NSSize initialSize = self.bounds.size;
    [self.window setContentSize:self.window.contentMinSize];
    [self layoutSubtreeIfNeeded];
    NSCAssert(NSContainsRect(self.bounds, welcome.frame) &&
                  NSMaxY(welcome.frame) < NSMinY(loginOffer.frame) &&
                  fabs(NSMidX(welcome.frame) - NSMidX(self.bounds)) < 1,
              @"start screen clipped or off center");
    for (Shortcut i = FullScreen; i <= WindowCapture; i++) {
        CaptureChoice *button = launchButtons[i];
        NSRect rect = [self convertRect:button.bounds fromView:button];
        NSCAssert(NSContainsRect(welcome.frame, rect), @"%@ outside welcome %@: %@", shortcutNames()[i],
                  NSStringFromRect(welcome.frame), NSStringFromRect(rect));
        NSCAssert(button.tag == i && button.action == @selector(capture:) && button.target == self &&
                      button.image && [button.shortcut containsString:@(i + 1).stringValue],
                  @"missing capture action for %@", shortcutNames()[i]);
        NSCAssert([self.captureMenu itemAtIndex:i].tag == i, @"editor menu action mismatch");
    }
    [self setShortcutHint:@"" forMode:FullScreen];
    NSCAssert(!launchButtons[FullScreen].shortcut.length, @"disabled shortcut still visible");
    NSCAssert(NSEqualSizes(self.bounds.size, self.window.frame.size) &&
                  self.window.titlebarAppearsTransparent && !self.window.toolbar,
              @"the canvas must reach the top edge of the window");
    NSMenuItem *captureItem = [[NSApp.mainMenu itemWithTitle:@"File"].submenu itemAtIndex:Area];
    [self setCapturing:YES];
    NSCAssert(!launchButtons[FullScreen].enabled && !launchButtons[Area].enabled &&
                  !launchButtons[WindowCapture].enabled && !captureButton.enabled &&
                  ![self validateUserInterfaceItem:captureItem],
              @"capture reentry");
    [self setCapturing:NO];
    NSCAssert(launchButtons[FullScreen].enabled && launchButtons[Area].enabled &&
                  launchButtons[WindowCapture].enabled && captureButton.enabled &&
                  [self validateUserInterfaceItem:captureItem],
              @"capture recovery");
    [self loadImage:sample()];
    [ShotArrival smokeWithWindow:self.window image:[photo CGImageForProposedRect:NULL context:nil hints:nil]];
    [self layoutSubtreeIfNeeded];
    [self choose:tools[Spacing]];
    NSButton *zoom = [self.window standardWindowButton:NSWindowZoomButton];
    NSRect zoomFrame = [self convertRect:zoom.bounds fromView:zoom];
    NSCAssert(zoom && NSMaxY(zoomFrame) < NSMinY(sidebarTitle.frame) &&
                  NSMaxX(dimensions.frame) < NSMinX(target.frame) &&
                  NSMaxX(units.frame) < NSMinX(undoButton.frame),
              @"window buttons or image controls overlap");
    NSCAssert(welcome.hidden && loginOffer.hidden && settingsButton.hidden && !controls.hidden &&
                  NSMinX(sidebarTitle.frame) >= 0 && NSMaxX(sidebarTitle.frame) < 140 &&
                  NSMaxY(sidebarTitle.frame) < NSMinY(tools.firstObject.frame) &&
                  NSMaxY(tools.lastObject.frame) < NSHeight(self.bounds) - 59,
              @"sidebar overlaps other controls at minimum size");
    [self dragFrom:P(300, 50) to:P(385, 50)];
    NSCAssert(undoButton.enabled && marks.count == 1, @"image drag did not create an edit");
    [self undoEdit];
    NSCAssert(!undoButton.enabled && !marks.count, @"undo stayed active after the last edit");
    [self redo:nil];
    NSCAssert(undoButton.enabled && marks.count == 1, @"redo failed to restore the edit");
    [self undoEdit];
    [self.window setContentSize:initialSize];
    [self layoutSubtreeIfNeeded];
    bs_select(box, 8, 124, 22, 360, 108);
    NSImage *crop = [self renderRegion:R(500, 0, 600, 130) mask:NSZeroRect flatten:NO];
    NSString *recognized = [self recognizedText:[crop CGImageForProposedRect:NULL context:nil hints:nil]];
    if (![recognized localizedCaseInsensitiveContainsString:@"Library"]) {
        NSLog(@"OCR failed: %@", recognized);
        exit(1);
    }
    [self choose:tools[Move]];
    [self dragFrom:P(150, 55) to:P(194, 55)];
    NSCAssert([self.prompt containsString:@"44 px right"], @"wrong offset");
    note.stringValue = @"Give the logo more room.";
    NSBitmapImageRep *result = self.sheet;
    NSCAssert(result.pixelsHigh > 600, @"missing comparison");
    NSCAssert([self.png writeToFile:@"build/sheet.png" atomically:YES], @"PNG write failed");
    note.stringValue = @"Increase the gap before the logo to 44 px. Keep the title in place.";
    NSCAssert([self.png isEqualToData:[NSData dataWithContentsOfFile:@"build/sheet.png"]],
              @"prompt leaked into comparison");
    [self reset];
    [self choose:tools[Spacing]];
    target.stringValue = @"44";
    [self dragFrom:P(120, 65) to:P(120, 65)];
    Mark *gap = marks.lastObject;

    NSCAssert(gap && !gap.vertical && gap.a.x == 112 && gap.b.x > 130 && gap.b.x < 150, @"bad measured gap");
    NSCAssert([self.prompt containsString:@"→ 44 px"], @"missing target");
    [self dragFrom:P(457, 95) to:P(457, 145)];
    NSCAssert(marks.lastObject.vertical && marks.lastObject.length == 50, @"wrong vertical ruler");
    [self toggleUnits];
    NSCAssert([self.prompt containsString:@"25 pt"], @"Retina conversion");
    [self toggleUnits];
    Mark *pin = [Mark new];
    pin.tool = Pin;
    pin.number = 1;
    pin.a = P(492, 62);
    pin.text = @"Keep the breadcrumb aligned.";
    [marks addObject:pin];
    NSCAssert([self.prompt containsString:@"#1 at (492, 62)"], @"missing pin");
    NSCAssert([self.png writeToFile:@"build/spacing.png" atomically:YES], @"spacing write failed");
    NSData *export = self.png;
    pin.text = @"Changed request";
    NSCAssert([self.png isEqual:export] && self.sheet.pixelsHigh == 300, @"prompt in image");
    NSPasteboard *pb = [NSPasteboard pasteboardWithUniqueName];
    NSCAssert([self write:pb image:export text:self.prompt] && pb.pasteboardItems.count == 1 &&
                  [[pb dataForType:NSPasteboardTypePNG] isEqual:export] &&
                  [[pb stringForType:NSPasteboardTypeString] isEqual:self.prompt],
              @"combined copy");
    NSCAssert([self write:pb image:nil text:self.prompt] && ![pb dataForType:NSPasteboardTypePNG],
              @"prompt only");
    NSCAssert([self write:pb image:export text:nil] && ![pb stringForType:NSPasteboardTypeString],
              @"image only");
    [pb releaseGlobally];
    saveSnapshot(self.window, @"build/editor.png");
    NSPanel *preview = [self previewForImage:self.sheet];
    [preview.contentView layoutSubtreeIfNeeded];
    NSScrollView *imageScroll = preview.contentView.subviews.lastObject;
    NSCAssert(
        NSContainsRect(NSInsetRect(imageScroll.documentVisibleRect, -1, -1), imageScroll.documentView.bounds),
        @"preview clips the sample image");
    NSCAssert(fabs(imageScroll.magnification * box[0] - NSWidth(imageScroll.frame)) < 1,
              @"preview left a gap beside a short, wide image");
    [preview close];
    [self choose:tools[Redact]];
    [self dragFrom:P(20, 150) to:P(320, 270)];
    [self choose:tools[Move]];
    [self dragFrom:P(20, 150) to:P(320, 270)];
    [self dragFrom:P(60, 200) to:P(420, 200)];
    NSBitmapImageRep *plain = [NSBitmapImageRep imageRepWithData:self.plain];
    NSCAssert([plain colorAtX:450 y:210].redComponent < .01, @"moved redaction leaked");
    NSBitmapImageRep *both = self.sheet;
    NSCAssert([both colorAtX:125 y:248].redComponent < .01 && [both colorAtX:462 y:620].redComponent < .01,
              @"comparison leaked");
    [self choose:tools[Crop]];
    [self dragFrom:P(40, 40) to:P(220, 120)];
    NSCAssert(box[0] == 180 && box[1] == 80 && marks.count == 0, @"bad crop");
    [self undoEdit];
    NSCAssert(box[0] == 1100, @"undo failed");
    [self.window.undoManager removeAllActions];
    note.stringValue = @"";
    [self loadImage:[[NSImage alloc] initWithContentsOfFile:@"build/spacing.png"]];
    NSCAssert(box[0] == 1100 && marks.count == 0 && NSIsEmptyRect(self.source), @"import failed");
    NSCAssert(!self.window.undoManager.canUndo, @"undo crossed captures");
    [self choose:tools[Arrow]];
    [self dragFrom:P(454, 65) to:P(357, 65)];
    [self choose:tools[Frame]];
    [self dragFrom:P(26, 158) to:P(211, 261)];
    NSCAssert(marks.count == 2 && self.plain.length > 0, @"annotation export failed");
    [self choose:tools[Text]];
    [self dragFrom:P(245, 180) to:P(245, 180)];
    [writer insertText:@"Align the folder name\nand size" replacementRange:NSMakeRange(NSNotFound, 0)];
    textAlignment.selectedSegment = 1;
    [self alignText:textAlignment];
    NSCAssert(writer.alignment == NSTextAlignmentCenter && NSContainsRect(self.imageRect, card.frame),
              @"centered multiline editor");
    saveSnapshot(self.window, @"build/text.png");
    [self finishCard:YES];
    NSData *centered = self.png;
    [self dragFrom:P(255, 190) to:P(255, 190)];
    NSCAssert(textAlignment.selectedSegment == 1 && writer.alignment == NSTextAlignmentCenter,
              @"lost alignment when reopening the label");
    textAlignment.selectedSegment = 2;
    [self alignText:textAlignment];
    [self finishCard:YES];
    NSCAssert(marks.lastObject.alignment == NSTextAlignmentRight && ![self.png isEqual:centered],
              @"alignment-only edit did not change the export");
    [textAlignment selectSegmentWithTag:NSTextAlignmentLeft];
    [self dragFrom:P(1090, 285) to:P(1090, 285)];
    [writer insertText:@"Native label" replacementRange:NSMakeRange(NSNotFound, 0)];
    NSCAssert(NSContainsRect(self.imageRect, card.frame) && [draft.text isEqual:@"Native label"],
              @"live text at edge");
    [self finishCard:YES];
    NSCAssert([marks.lastObject.text isEqual:@"Native label"], @"text did not apply");
    [self editCard:marks.lastObject];
    writer.string = @"Cancel";
    [self finishCard:NO];
    NSCAssert([marks.lastObject.text isEqual:@"Native label"], @"cancel modified text");
    [self choose:tools[Pin]];
    [self dragFrom:P(800, 60) to:P(800, 60)];
    writer.string = @"First request";
    [self finishCard:YES];
    NSData *withPin = self.png;
    [self dragFrom:P(800, 60) to:P(800, 60)];
    writer.string = @"Second request";
    [self finishCard:YES];
    NSCAssert([self.prompt containsString:@"Second request"] &&
                  ![self.prompt containsString:@"First request"] && [self.png isEqual:withPin],
              @"inline pin text changed the image");
    NSString *beforeClose = self.prompt;
    NSCAssert(self.pixelData && self.hasUnsavedChanges, @"missing ruler cache or edits");
    [self suspend];
    NSCAssert(!pixels && !flow && [self.png isEqual:withPin] && [self.prompt isEqual:beforeClose] &&
                  self.hasUnsavedChanges && self.window.undoManager.canUndo,
              @"closing the editor must release caches but retain pending edits and undo");
}
@end

static NSArray *keyChoices(void) {
    return @[
        @"Off", @"1", @"2", @"3", @"4", @"5", @"6", @"7", @"8", @"9", @"0", @"S", @"B", @"A", @"W", @"F",
        @"X", @"P"
    ];
}
static const UInt32 codes[] = {0,          kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
                               kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9, kVK_ANSI_0, kVK_ANSI_S,
                               kVK_ANSI_B, kVK_ANSI_A, kVK_ANSI_W, kVK_ANSI_F, kVK_ANSI_X, kVK_ANSI_P};
static NSArray *modChoices(void) { return @[ @"⇧⌘", @"⌥⌘", @"⌃⌘", @"⌃⌥⌘", @"⌃⇧⌘", @"⌥⇧⌘" ]; }
static const UInt32 modifiers[] = {shiftKey | cmdKey,
                                   optionKey | cmdKey,
                                   controlKey | cmdKey,
                                   controlKey | optionKey | cmdKey,
                                   controlKey | shiftKey | cmdKey,
                                   optionKey | shiftKey | cmdKey};

static NSString *const dismissedLoginKey = @"DismissedLoginOffer";

@interface App () {
    NSWindow *window;
    Editor *editor;
    NSStatusItem *statusItem;
    NSMenu *fileMenu, *tray;
    NSMenuItem *trayPrompt, *trayAnimations, *trayLogin;
    NSSwitch *loginSwitch;
    NSTextField *loginHint, *screenHint;
    NSButton *reviewLogin, *reviewScreen, *revealApp;
    AccessPanel *captureHelp;
    NSTimer *accessTimer;
    NSTask *accessProbe;
    BOOL requestingAccess, requestedAccess;
    NSSwitch *animationSwitch;
    NSMutableArray<NSButton *> *effects;
    NSSegmentedControl *speed;
    NSButton *previewEffects;
    EyeView *previewEye;
    BloodFlow *previewFlow;
    CALayer *previewPulse;
    ShotArrival *previewArrival;
    NSTextField *motionHint;
    NSPanel *settings;
    NSTextField *warning;
    NSPopUpButton *mods[ShortcutCount], *letters[ShortcutCount];
    EventHotKeyRef hotKeys[ShortcutCount];
    NSInteger keyIndex[ShortcutCount], modIndex[ShortcutCount];
    BOOL handlerReady;
}
@end

static OSStatus shortcut(EventHandlerCallRef handler, EventRef event, void *data) {
    (void)handler;
    EventHotKeyID key;
    if (GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof key, NULL, &key) ||
        key.signature != 'BShT' || key.id >= ShortcutCount)
        return eventNotHandledErr;
    Editor *editor = (__bridge Editor *)data;
    if (key.id == Prompt)
        [editor copyPrompt];
    else
        [editor captureMode:key.id];
    return noErr;
}

static NSMenuItem *add(NSMenu *menu, NSString *name, id target, SEL action, NSString *key) {
    NSMenuItem *item = [menu addItemWithTitle:name action:action keyEquivalent:key];
    item.target = target;
    return item;
}
static NSMenu *submenu(NSMenu *parent, NSString *name) {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:name];
    add(parent, name, nil, nil, @"").submenu = menu;
    return menu;
}
static NSEventModifierFlags menuModifiers(UInt32 flags) {
    NSEventModifierFlags mask = NSEventModifierFlagCommand;
    if (flags & shiftKey)
        mask |= NSEventModifierFlagShift;
    if (flags & controlKey)
        mask |= NSEventModifierFlagControl;
    if (flags & optionKey)
        mask |= NSEventModifierFlagOption;
    return mask;
}
static void settingsHeading(NSView *body, NSString *title, CGFloat y) {
    NSTextField *header = [NSTextField labelWithString:title];
    header.font = [NSFont boldSystemFontOfSize:15];
    header.frame = R(24, y, 220, 22);
    if (@available(macOS 26.0, *))
        header.accessibilityRole = NSAccessibilityHeadingRole;
    [body addSubview:header];
}
@implementation App
- (void)displayLoginStatus:(SMAppServiceStatus)status {
    BOOL approval = status == SMAppServiceStatusRequiresApproval;
    BOOL enabled = status == SMAppServiceStatusEnabled;
    trayLogin.state = loginSwitch.state = enabled ? NSControlStateValueOn : NSControlStateValueOff;
    trayLogin.title = approval ? @"Review Login Items…" : @"Open at Login";
    loginSwitch.hidden = approval;
    reviewLogin.hidden = !approval;
    loginHint.stringValue = approval ? @"Allow Bloodshot in System Settings → Login Items."
                                     : @"Start in the menu bar without opening the editor.";
    // macOS can return NotFound before the main app has a login item record.
    [editor showLoginOffer:!enabled && !approval &&
                           ![NSUserDefaults.standardUserDefaults boolForKey:dismissedLoginKey]];
}
- (void)refreshLogin {
    [self displayLoginStatus:SMAppService.mainAppService.status];
}
- (void)dismissLoginOffer {
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:dismissedLoginKey];
    [editor showLoginOffer:NO];
}
- (void)reviewLoginItems {
    [SMAppService openSystemSettingsLoginItems];
}
- (void)setOpenAtLogin:(BOOL)enabled {
    SMAppService *service = SMAppService.mainAppService;
    SMAppServiceStatus status = service.status;
    if (status == SMAppServiceStatusRequiresApproval) {
        [self refreshLogin];
        [self reviewLoginItems];
        return;
    }
    NSError *error = nil;
    if ((status == SMAppServiceStatusEnabled) != enabled) {
        if (enabled)
            [service registerAndReturnError:&error];
        else
            [service unregisterAndReturnError:&error];
    }
    status = service.status;
    if (status == SMAppServiceStatusRequiresApproval || enabled == (status == SMAppServiceStatusEnabled))
        [self dismissLoginOffer];
    [self displayLoginStatus:status];
    if (status == SMAppServiceStatusRequiresApproval) {
        [self showSettings];
    } else if (enabled != (status == SMAppServiceStatusEnabled)) {
        [self showSettings];
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Could not change Open at Login";
        alert.informativeText =
            error.localizedDescription ?: @"Check Bloodshot in System Settings → Login Items.";
        [alert beginSheetModalForWindow:settings completionHandler:nil];
    }
}
- (void)enableLogin {
    [self setOpenAtLogin:YES];
}
- (void)toggleLogin:(id)sender {
    [self setOpenAtLogin:sender == loginSwitch ? loginSwitch.state == NSControlStateValueOn
                                               : trayLogin.state == NSControlStateValueOff];
}
- (void)menuNeedsUpdate:(NSMenu *)menu {
    [self refreshLogin];
}
- (void)showAccessGuide {
    if (!captureHelp) {
        captureHelp = [AccessPanel new];
        captureHelp.delegate = self;
    }
    if (statusItem) {
        [captureHelp makeKeyAndOrderFront:nil];
        [self refreshScreenAccess];
    }
}
- (BOOL)prepareCaptureWithAccess:(BOOL)allowed request:(BOOL (^)(void))request {
    // macOS can run a nested event loop while the permission dialog is open.
    if (requestingAccess)
        return NO;
    if (!allowed && !requestedAccess) {
        requestingAccess = YES;
        allowed = request();
        requestingAccess = NO;
        requestedAccess = YES;
    }
    if (!allowed) {
        [self showAccessGuide];
        return NO;
    }
    [captureHelp close];
    if (settings.visible)
        [settings close];
    return YES;
}
- (BOOL)prepareCapture {
    // Only a user-initiated capture can ask. A subsequent attempt always rechecks
    // the grant, including when the user has replaced a stale entry in Settings.
    return
        [self prepareCaptureWithAccess:CGPreflightScreenCaptureAccess()
                               request:^BOOL {
                                   return CGRequestScreenCaptureAccess() || CGPreflightScreenCaptureAccess();
                               }];
}
- (void)stopCheckingAccess {
    [accessTimer invalidate];
    accessTimer = nil;
    accessProbe = nil;
}
- (void)displayScreenAccess:(ScreenAccess)access {
    BOOL granted = access != AccessWaiting;
    reviewScreen.title = granted ? @"View Access…" : @"Set Up Access…";
    revealApp.hidden = granted;
    screenHint.textColor = granted ? NSColor.systemGreenColor : NSColor.secondaryLabelColor;
    screenHint.stringValue = access == AccessReady ? @"✓  Allowed for this copy of Bloodshot."
                             : access == AccessRestart
                                 ? @"✓  Allowed. Save your edits, then quit and reopen Bloodshot."
                                 : @"Open the guide to drag this copy into System Settings. Bloodshot checks "
                                   @"for access automatically.";
    [captureHelp displayAccess:access];
    if (granted)
        [self stopCheckingAccess];
}
- (void)refreshScreenAccess {
    if (!settings.visible && !captureHelp.visible)
        return;
    if (CGPreflightScreenCaptureAccess()) {
        [self displayScreenAccess:AccessReady];
        return;
    }
    [self displayScreenAccess:AccessWaiting];
    if (!accessTimer) {
        accessTimer = [NSTimer scheduledTimerWithTimeInterval:2
                                                       target:self
                                                     selector:@selector(checkForGrant:)
                                                     userInfo:nil
                                                      repeats:YES];
        accessTimer.tolerance = .2;
    }
}
- (void)checkForGrant:(NSTimer *)timer {
    [self refreshScreenAccess];
    if (!accessTimer || !captureHelp.visible || accessProbe)
        return;
    // A grant can apply to the next launch before it applies to this process.
    // Ask this same signed executable for a fresh, read-only preflight.
    NSTask *probe = [NSTask new];
    probe.executableURL = NSBundle.mainBundle.executableURL;
    probe.arguments = @[ @"--check-screen-access" ];
    probe.terminationHandler = ^(NSTask *task) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self->accessProbe != task)
                return;
            self->accessProbe = nil;
            if (task.terminationReason == NSTaskTerminationReasonExit && task.terminationStatus == 0)
                [self displayScreenAccess:CGPreflightScreenCaptureAccess() ? AccessReady : AccessRestart];
        });
    };
    if ([probe launchAndReturnError:NULL])
        accessProbe = probe;
}
- (void)showAppInFinder {
    [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ NSBundle.mainBundle.bundleURL ]];
}
- (void)applicationDidBecomeActive:(NSNotification *)note {
    if (trayLogin)
        [self refreshLogin];
    [self refreshScreenAccess];
}
- (void)refreshShortcuts {
    NSMutableArray *unavailable = [NSMutableArray array];
    for (int i = 0; i < ShortcutCount; i++) {
        NSString *combo =
            keyIndex[i] ? [modChoices()[modIndex[i]] stringByAppendingString:keyChoices()[keyIndex[i]]] : @"";
        if (!hotKeys[i] && keyIndex[i]) {
            [unavailable addObject:combo];
            combo = @"(unavailable)";
        }
        NSArray *items =
            i == Prompt
                ? @[ trayPrompt ]
                : @[ [tray itemAtIndex:i], [fileMenu itemAtIndex:i], [editor.captureMenu itemAtIndex:i] ];
        for (NSMenuItem *item in items) {
            item.title = !hotKeys[i] && keyIndex[i]
                             ? [shortcutNames()[i] stringByAppendingString:@" (unavailable)"]
                             : shortcutNames()[i];
            item.keyEquivalent = hotKeys[i] ? [keyChoices()[keyIndex[i]] lowercaseString] : @"";
            item.keyEquivalentModifierMask = menuModifiers(modifiers[modIndex[i]]);
        }
        if (i == Prompt)
            [editor setPromptShortcut:hotKeys[i] ? combo : @""];
        else
            [editor setShortcutHint:hotKeys[i] ? combo : @"" forMode:i];
        [letters[i] selectItemAtIndex:keyIndex[i]];
        [mods[i] selectItemAtIndex:modIndex[i]];
    }
    warning.stringValue = unavailable.count
                              ? [NSString stringWithFormat:@"Unavailable: %@. Choose another shortcut.",
                                                           [unavailable componentsJoinedByString:@", "]]
                              : @"Choose Off to disable a shortcut. Changes apply immediately.";
}
- (BOOL)registerMode:(int)i key:(NSInteger)k modifier:(NSInteger)m {
    if (hotKeys[i] && keyIndex[i] == k && modIndex[i] == m)
        return YES;
    for (int j = 0; j < ShortcutCount; j++)
        if (j != i && hotKeys[j] && keyIndex[j] == k && modIndex[j] == m)
            return NO;
    EventHotKeyRef next = NULL;
    if (k && (!handlerReady || RegisterEventHotKey(codes[k], modifiers[m], (EventHotKeyID){'BShT', i},
                                                   GetApplicationEventTarget(), 0, &next)))
        return NO;
    if (hotKeys[i])
        UnregisterEventHotKey(hotKeys[i]);
    hotKeys[i] = next;
    keyIndex[i] = k;
    modIndex[i] = m;
    return YES;
}
- (void)changeShortcut:(NSPopUpButton *)sender {
    int i = (int)sender.tag;
    NSInteger k = letters[i].indexOfSelectedItem, m = mods[i].indexOfSelectedItem;
    if (![self registerMode:i key:k modifier:m]) {
        [self refreshShortcuts];
        warning.stringValue = @"Shortcut in use. Choose another combination.";
        NSBeep();
        return;
    }
    [NSUserDefaults.standardUserDefaults setObject:@[ keyChoices()[k], modChoices()[m] ]
                                            forKey:shortcutNames()[i]];
    [self refreshShortcuts];
}
- (void)refreshMotion {
    [editor configureFlow];
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    BOOL on = [defaults boolForKey:animationsKey];
    BOOL reduced = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    trayAnimations.state = animationSwitch.state = on ? NSControlStateValueOn : NSControlStateValueOff;
    BOOL any = NO;
    for (NSButton *box in effects) {
        box.state = [defaults boolForKey:box.identifier] ? NSControlStateValueOn : NSControlStateValueOff;
        box.enabled = on;
        any |= box.state == NSControlStateValueOn;
    }
    NSInteger index = [defaults integerForKey:speedKey];
    speed.selectedSegment = index >= 0 && index < 3 ? index : 1;
    speed.enabled = on && any;
    previewEffects.enabled = on && any && !reduced;
    if (reduced)
        motionHint.stringValue = @"Reduce Motion is on in macOS.";
    else if (!on)
        motionHint.stringValue = @"Animations are off.";
    else if (!any)
        motionHint.stringValue = @"Select an effect to preview it.";
    else if ([defaults boolForKey:flowKey])
        motionHint.stringValue = @"Move the pointer to see the blood trail.";
    else
        motionHint.stringValue = @"Preview uses the app icon.";
}
- (void)stopPreview {
    [previewFlow stop];
    [previewArrival cancel];
    previewArrival = nil;
    [previewEye stop];
    [previewPulse removeAnimationForKey:@"capture"];
}
- (void)motionDidChange:(NSNotification *)notification {
    [editor stopAnimations];
    [self stopPreview];
    [self refreshMotion];
}
- (void)changeMotion:(id)sender {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (sender == trayAnimations)
        [defaults setBool:![defaults boolForKey:animationsKey] forKey:animationsKey];
    else if (sender == animationSwitch)
        [defaults setBool:animationSwitch.state == NSControlStateValueOn forKey:animationsKey];
    else if (sender == speed)
        [defaults setInteger:speed.selectedSegment forKey:speedKey];
    else {
        NSButton *box = sender;
        [defaults setBool:box.state == NSControlStateValueOn forKey:box.identifier];
    }
    [self motionDidChange:nil];
}
- (void)previewMotion {
    [self stopPreview];
    if (playEffect(flowKey)) {
        if (!previewFlow) {
            previewFlow = [BloodFlow underControlsOf:settings.contentView];
            previewFlow.frame = R(0, 0, NSWidth(settings.contentView.bounds), 70);
        }
        previewFlow.durationScale = timeScale();
        [previewFlow preview];
    }
    NSRect target = [settings convertRectToScreen:[previewEye convertRect:previewEye.bounds toView:nil]];
    NSRect source = R(NSMidX(settings.frame) - 92, NSMidY(settings.frame) - 92, 184, 184);
    CGImageRef icon = [NSApp.applicationIconImage CGImageForProposedRect:NULL context:nil hints:nil];
    previewArrival = [[ShotArrival alloc] initWithWindow:nil
                                                  screen:settings.screen
                                                   image:icon
                                                  source:source
                                                  target:target
                                                 effects:shotEffects()];
    [previewArrival present];
    [previewEye play];
    previewPulse = playPulse(settings.contentView, previewEye.frame, previewPulse);
}
- (void)buildSettings {
    settings = [[NSPanel alloc] initWithContentRect:R(0, 0, 460, 676)
                                          styleMask:baseWindowStyle
                                            backing:NSBackingStoreBuffered
                                              defer:NO];
    styleWindow(settings, @"Bloodshot Settings");
    settings.delegate = self;
    settings.releasedWhenClosed = NO;
    NSView *body = settings.contentView;
    body.wantsLayer = YES;
    settingsHeading(body, @"Open at Login", 612);
    loginSwitch = [[NSSwitch alloc] initWithFrame:R(390, 610, 46, 26)];
    loginSwitch.accessibilityLabel = @"Open at Login";
    loginSwitch.target = self;
    loginSwitch.action = @selector(toggleLogin:);
    [body addSubview:loginSwitch];
    reviewLogin = [NSButton buttonWithTitle:@"Login Items…" target:self action:@selector(reviewLoginItems)];
    reviewLogin.frame = R(312, 608, 124, 28);
    [body addSubview:reviewLogin];
    loginHint = [NSTextField labelWithString:@""];
    loginHint.frame = R(24, 589, 412, 18);
    settingsHeading(body, @"Screen Recording", 551);
    reviewScreen = [NSButton buttonWithTitle:@"Set Up Access…" target:self action:@selector(showAccessGuide)];
    reviewScreen.frame = R(298, 548, 138, 28);
    [body addSubview:reviewScreen];
    revealApp = [NSButton buttonWithTitle:@"Show App" target:self action:@selector(showAppInFinder)];
    revealApp.frame = R(195, 548, 94, 28);
    revealApp.toolTip = @"Reveal this copy of Bloodshot in Finder";
    [body addSubview:revealApp];
    screenHint = [NSTextField wrappingLabelWithString:@""];
    screenHint.frame = R(24, 514, 412, 34);
    for (NSTextField *field in @[ loginHint, screenHint ]) {
        field.font = [NSFont systemFontOfSize:12];
        field.textColor = NSColor.secondaryLabelColor;
        [body addSubview:field];
    }
    NSBox *rule = [NSBox new];
    rule.boxType = NSBoxSeparator;
    rule.frame = R(24, 510, 412, 1);
    [body addSubview:rule];
    settingsHeading(body, @"Global Shortcuts", 480);
    for (int i = 0; i < ShortcutCount; i++) {
        CGFloat y = 436 - i * 39;
        NSTextField *name = [NSTextField labelWithString:shortcutNames()[i]];
        CGFloat labelHeight = name.intrinsicContentSize.height;
        name.frame = R(24, y + round((30 - labelHeight) / 2), 172, labelHeight);
        [body addSubview:name];
        mods[i] = [[NSPopUpButton alloc] initWithFrame:R(200, y, 122, 30) pullsDown:NO];
        letters[i] = [[NSPopUpButton alloc] initWithFrame:R(328, y, 108, 30) pullsDown:NO];
        [mods[i] addItemsWithTitles:modChoices()];
        [letters[i] addItemsWithTitles:keyChoices()];
        for (NSPopUpButton *popup in @[ mods[i], letters[i] ]) {
            popup.tag = i;
            popup.target = self;
            popup.action = @selector(changeShortcut:);
            [body addSubview:popup];
        }
    }
    warning = [NSTextField wrappingLabelWithString:@""];
    warning.frame = R(24, 271, 412, 34);
    warning.font = [NSFont systemFontOfSize:12];
    warning.textColor = NSColor.secondaryLabelColor;
    [body addSubview:warning];
    NSBox *divider = [NSBox new];
    divider.boxType = NSBoxSeparator;
    divider.frame = R(24, 262, 412, 1);
    [body addSubview:divider];
    settingsHeading(body, @"Animations", 225);
    animationSwitch = [[NSSwitch alloc] initWithFrame:R(390, 223, 46, 26)];
    animationSwitch.accessibilityLabel = @"Animations";
    animationSwitch.target = self;
    animationSwitch.action = @selector(changeMotion:);
    [body addSubview:animationSwitch];
    effects = [NSMutableArray array];
    NSArray *keys = @[ flyKey, dripsKey, pulseKey, eyeKey, flowKey ];
    NSArray *titles = @[
        @"Move shot into editor", @"Screen glow and drips", @"Image border pulse", @"Eye and blood tear",
        @"Blood flow on hover"
    ];
    for (NSUInteger i = 0; i < keys.count; i++) {
        NSButton *box = [NSButton checkboxWithTitle:titles[i] target:self action:@selector(changeMotion:)];
        box.identifier = keys[i];
        box.frame = R(24 + (i % 2) * 208, 186 - (i / 2) * 31, 204, 24);
        [effects addObject:box];
        [body addSubview:box];
    }
    NSTextField *label = [NSTextField labelWithString:@"Speed"];
    label.frame = R(24, 84, 150, 18);
    [body addSubview:label];
    speed = [NSSegmentedControl segmentedControlWithLabels:@[ @"Slow", @"Normal", @"Fast" ]
                                              trackingMode:NSSegmentSwitchTrackingSelectOne
                                                    target:self
                                                    action:@selector(changeMotion:)];
    speed.frame = R(200, 79, 236, 28);
    speed.selectedSegmentBezelColor = rgb(0xd81735);
    speed.accessibilityLabel = @"Animation speed";
    [body addSubview:speed];
    previewEye = [[EyeView alloc] initWithFrame:R(21, 12, 46, 46)];
    [body addSubview:previewEye];
    motionHint = [NSTextField labelWithString:@""];
    motionHint.frame = R(76, 25, 238, 18);
    motionHint.font = [NSFont systemFontOfSize:12];
    motionHint.textColor = NSColor.secondaryLabelColor;
    [body addSubview:motionHint];
    previewEffects = [NSButton buttonWithTitle:@"Preview" target:self action:@selector(previewMotion)];
    previewEffects.frame = R(322, 20, 114, 30);
    previewEffects.image = symbol(@"play.fill", @"Preview animations");
    previewEffects.imagePosition = NSImageLeading;
    previewEffects.bezelColor = rgb(0xd81735);
    [body addSubview:previewEffects];
    [settings center];
}
- (void)showSettings {
    [captureHelp close];
    if (!settings)
        [self buildSettings];
    [self refreshLogin];
    [self refreshShortcuts];
    [self refreshMotion];
    activateEditor();
    [settings makeKeyAndOrderFront:nil];
    [self refreshScreenAccess];
}
- (void)buildMenus {
    NSMenu *menu = [NSMenu new];
    NSMenu *app = submenu(menu, @"Bloodshot");
    add(app, @"About Bloodshot", NSApp, @selector(orderFrontStandardAboutPanel:), @"");
    add(app, @"Settings…", self, @selector(showSettings), @",");
    [app addItem:NSMenuItem.separatorItem];
    add(app, @"Hide Bloodshot", NSApp, @selector(hide:), @"h");
    add(app, @"Quit Bloodshot", NSApp, @selector(terminate:), @"q");
    fileMenu = submenu(menu, @"File");
    tray = [NSMenu new];
    tray.delegate = self;
    for (NSMenu *m in @[ tray, fileMenu, editor.captureMenu ]) {
        for (int i = FullScreen; i <= WindowCapture; i++) {
            NSMenuItem *item = add(m, shortcutNames()[i], editor, @selector(capture:), @"");
            item.tag = i;
            item.image = captureSymbol(i);
        }
        if (m != editor.captureMenu)
            [m addItem:NSMenuItem.separatorItem];
    }
    add(fileMenu, @"Open…", editor, @selector(openFile), @"o");
    add(fileMenu, @"Save PNG…", editor, @selector(save), @"s");
    add(fileMenu, @"Preview Image and Prompt", editor, @selector(preview), @"p");
    add(fileMenu, @"Close", nil, @selector(performClose:), @"w");
    NSMenu *edit = submenu(menu, @"Edit");
    add(edit, @"Undo", nil, @selector(undo:), @"z");
    add(edit, @"Redo", nil, @selector(redo:), @"Z");
    [edit addItem:NSMenuItem.separatorItem];
    add(edit, @"Cut", nil, @selector(cut:), @"x");
    add(edit, @"Copy", nil, @selector(copy:), @"c");
    add(edit, @"Paste", nil, @selector(paste:), @"v");
    add(edit, @"Select All", nil, @selector(selectAll:), @"a");
    [edit addItem:NSMenuItem.separatorItem];
    add(edit, @"Copy Image and Prompt", editor, @selector(copyImage), @"\r");
    add(edit, @"Copy Image", editor, @selector(copyPlain), @"c").keyEquivalentModifierMask =
        NSEventModifierFlagOption | NSEventModifierFlagCommand;
    add(edit, @"Copy Prompt", editor, @selector(copyPrompt), @"C");
    NSMenu *tools = submenu(menu, @"Tools");
    for (NSUInteger i = 0; i < names().count; i++) {
        NSMenuItem *item = add(tools, names()[i], editor, @selector(choose:), keys()[i]);
        item.keyEquivalentModifierMask = 0;
        item.tag = i;
    }
    [tools addItem:NSMenuItem.separatorItem];
    add(tools, @"Reset Move", editor, @selector(resetMove), @"r");
    NSMenu *windows = submenu(menu, @"Window");
    add(windows, @"Minimize", nil, @selector(performMiniaturize:), @"m");
    add(windows, @"Show Editor", editor, @selector(show), @"1");
    NSApp.windowsMenu = windows;
    NSApp.mainMenu = menu;
    add(tray, @"Show Editor", editor, @selector(show), @"");
    add(tray, @"Open Image…", editor, @selector(openFile), @"");
    add(tray, @"Paste Image", editor, @selector(pasteImage), @"");
    [tray addItem:NSMenuItem.separatorItem];
    trayPrompt = add(tray, @"Copy Prompt", editor, @selector(copyPrompt), @"");
    add(tray, @"Copy Image", editor, @selector(copyPlain), @"");
    [tray addItem:NSMenuItem.separatorItem];
    trayLogin = add(tray, @"Open at Login", self, @selector(toggleLogin:), @"");
    trayAnimations = add(tray, @"Animations", self, @selector(changeMotion:), @"");
    add(tray, @"Settings…", self, @selector(showSettings), @"");
    add(tray, @"Quit Bloodshot", NSApp, @selector(terminate:), @"");
}
- (void)smokeMenus {
    __block int requests = 0;
    BOOL (^deny)(void) = ^BOOL {
        requests++;
        return NO;
    };
    NSCAssert([self prepareCaptureWithAccess:YES request:deny] && requests == 0 && !captureHelp,
              @"existing access must not prompt");
    NSCAssert(![self prepareCaptureWithAccess:NO request:deny] && captureHelp && !settings && requests == 1,
              @"blocked capture opened Settings or started a capture");
    AccessPanel *hint = captureHelp;
    [hint displayAccess:AccessWaiting];
    saveSnapshot(hint, @"build/access.png");
    [hint smoke];
    saveSnapshot(hint, @"build/allowed.png");
    NSCAssert(![self prepareCaptureWithAccess:NO request:deny] && captureHelp == hint && !settings &&
                  requests == 1,
              @"repeated capture asked again or created a second access hint");
    NSCAssert([self prepareCaptureWithAccess:YES request:deny] && !captureHelp.visible && requests == 1,
              @"allowed capture left access UI visible");
    requestedAccess = NO;
    BOOL (^allow)(void) = ^BOOL {
        requests++;
        NSCAssert(![self prepareCaptureWithAccess:NO request:deny],
                  @"capture reentered the permission prompt");
        return YES;
    };
    NSCAssert([self prepareCaptureWithAccess:NO request:allow] && requests == 2 && !settings,
              @"newly granted access should continue the capture");
    NSAppleEventDescriptor *event = [NSAppleEventDescriptor appleEventWithEventClass:kCoreEventClass
                                                                             eventID:kAEOpenApplication
                                                                    targetDescriptor:nil
                                                                            returnID:kAutoGenerateReturnID
                                                                       transactionID:kAnyTransactionID];
    NSCAssert(!loginLaunch(nil) && !loginLaunch(event), @"manual launch must open the editor");
    [event setParamDescriptor:[NSAppleEventDescriptor descriptorWithEnumCode:keyAELaunchedAsLogInItem]
                   forKeyword:keyAEPropData];
    NSCAssert(loginLaunch(event) && ![self applicationShouldTerminateAfterLastWindowClosed:NSApp],
              @"login must leave the app in the menu bar");
    for (NSMenu *menu in @[ tray, fileMenu, editor.captureMenu ]) {
        for (Shortcut i = FullScreen; i <= WindowCapture; i++) {
            NSMenuItem *item = [menu itemAtIndex:i];
            NSCAssert(item.target == editor && item.action == @selector(capture:) && item.tag == i &&
                          [item.title isEqual:shortcutNames()[i]],
                      @"capture menu mismatch");
        }
    }
    [self buildSettings];
    [self displayLoginStatus:SMAppServiceStatusEnabled];
    NSCAssert(trayLogin.state && loginSwitch.state && reviewLogin.hidden, @"login on");
    [self displayLoginStatus:SMAppServiceStatusRequiresApproval];
    NSCAssert(!trayLogin.state && loginSwitch.hidden && !reviewLogin.hidden, @"login needs approval");
    for (NSNumber *inactive in @[ @(SMAppServiceStatusNotRegistered), @(SMAppServiceStatusNotFound) ]) {
        [self displayLoginStatus:inactive.integerValue];
        NSCAssert(!trayLogin.state && !loginSwitch.state && !loginSwitch.hidden && reviewLogin.hidden,
                  @"login off");
    }
    [self displayScreenAccess:AccessReady];
    NSCAssert(revealApp.hidden && !accessTimer && [screenHint.stringValue containsString:@"Allowed"],
              @"granted access must stop permission checks");
    [self displayScreenAccess:AccessWaiting];
    NSCAssert(!revealApp.hidden && reviewScreen.action == @selector(showAccessGuide),
              @"missing screen access recovery actions");
}
- (void)prepareEditor {
    if (window)
        return;
    // macOS may cache the old Dock icon when a local build replaces the bundle in place.
    NSApp.applicationIconImage = [NSBundle.mainBundle imageForResource:@"Bloodshot.icns"];
    window = [[NSWindow alloc]
        initWithContentRect:editor.frame
                  styleMask:baseWindowStyle | NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable
                    backing:NSBackingStoreBuffered
                      defer:NO];
    window.undoManager.levelsOfUndo = 12;
    styleWindow(window, @"Bloodshot");
    window.delegate = self;
    window.titleVisibility = NSWindowTitleHidden;
    window.acceptsMouseMovedEvents = YES;
    window.releasedWhenClosed = NO;
    window.contentMinSize = NSMakeSize(780, 520);
    [editor buildControls];
    window.contentView = editor;
    [window center];
    [window makeFirstResponder:editor];
    [self refreshShortcuts];
    [self refreshLogin];
}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    BOOL atLogin = loginLaunch(NSAppleEventManager.sharedAppleEventManager.currentAppleEvent);
    [NSUserDefaults.standardUserDefaults registerDefaults:@{
        animationsKey : @YES,
        flyKey : @YES,
        dripsKey : @YES,
        pulseKey : @YES,
        eyeKey : @YES,
        flowKey : @YES,
        speedKey : @1
    }];
    editor = [[Editor alloc] initWithFrame:R(0, 0, 1020, 640)];
    [self buildMenus];
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--smoke"]) {
        @try {
            [self smokeMenus];
            NSCAssert(!window && !editor.window, @"menu bar launch must defer the editor");
            [self prepareEditor];
            [BloodFlow smoke];
            [editor smoke];
        } @catch (NSException *exception) {
            fprintf(stderr, "%s\n", exception.reason.UTF8String);
            exit(1);
        }
        puts("Native export OK");
        exit(0);
    }
    statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    statusItem.autosaveName = @"Bloodshot";
    NSImage *eye = [NSImage imageNamed:@"Status"];
    eye.template = YES;
    statusItem.button.image = eye;
    statusItem.button.toolTip = @"Bloodshot";
    statusItem.button.accessibilityLabel = @"Bloodshot";
    statusItem.menu = tray;
    EventTypeSpec spec = {kEventClassKeyboard, kEventHotKeyPressed};
    handlerReady = InstallApplicationEventHandler(shortcut, 1, &spec, (__bridge void *)editor, NULL) == noErr;
    for (int i = 0; i < ShortcutCount; i++) {
        NSArray *saved = [NSUserDefaults.standardUserDefaults arrayForKey:shortcutNames()[i]];
        NSString *defaultKey = i == Prompt ? @"P" : @(i + 1).stringValue;
        NSString *defaultMods = i == Prompt ? @"⌃⌥⌘" : @"⇧⌘";
        BOOL valid = saved.count == 2 && [keyChoices() containsObject:saved[0]] &&
                     [modChoices() containsObject:saved[1]];
        keyIndex[i] = [keyChoices() indexOfObject:valid ? saved[0] : defaultKey];
        modIndex[i] = [modChoices() indexOfObject:valid ? saved[1] : defaultMods];
        [self registerMode:i key:keyIndex[i] modifier:modIndex[i]];
    }
    [NSWorkspace.sharedWorkspace.notificationCenter
        addObserver:self
           selector:@selector(motionDidChange:)
               name:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification
             object:nil];
    [self refreshShortcuts];
    [self refreshMotion];
    if (!atLogin)
        [editor show];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app {
    return NO;
}
- (void)windowWillClose:(NSNotification *)note {
    if (note.object == settings) {
        [self stopPreview];
        [previewFlow removeFromSuperview];
        previewFlow = nil;
    }
    if (note.object == window)
        [editor suspend];
    BOOL guideClosed = note.object == captureHelp || !captureHelp.visible;
    if (guideClosed && (note.object == settings || !settings.visible)) {
        [self stopCheckingAccess];
        if (note.object == window || !window.visible)
            [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    }
}
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)app {
    [editor finishCard:YES];
    if (!editor.hasUnsavedChanges)
        return NSTerminateNow;
    [editor show];
    NSAlert *alert = [NSAlert new];
    alert.messageText = @"Quit and discard the current edits?";
    [alert addButtonWithTitle:@"Keep Editing"];
    [alert addButtonWithTitle:@"Discard and Quit"];
    return alert.runModal == NSAlertSecondButtonReturn ? NSTerminateNow : NSTerminateCancel;
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    [editor show];
    return YES;
}
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc == 2 && !strcmp(argv[1], "--check-screen-access"))
            return CGPreflightScreenCaptureAccess() ? 0 : 1;
        if (argc == 2 && !strcmp(argv[1], "--version")) {
            NSString *version =
                [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
            printf("Bloodshot %s\n", version.UTF8String);
            return 0;
        }
        [NSApplication sharedApplication];
        App *delegate = [App new];
        NSApp.delegate = delegate;
        [NSApp run];
    }
    return 0;
}

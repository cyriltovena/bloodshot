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

static NSString *const closeOnCopyKey = @"CloseEditorAfterCopy";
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

typedef NS_ENUM(NSInteger, Shortcut) { FullScreen, Area, WindowCapture, ShortcutCount };
static NSArray *shortcutNames(void) {
    return @[ @"Capture Full Screen", @"Capture Area", @"Capture Window" ];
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
typedef bloodshot_Tool Tool;
enum {
    Move = bloodshot_Tool_Move,
    Spacing = bloodshot_Tool_Spacing,
    Pin = bloodshot_Tool_Pin,
    Arrow = bloodshot_Tool_Arrow,
    Frame = bloodshot_Tool_Frame,
    Text = bloodshot_Tool_Text,
    Highlight = bloodshot_Tool_Highlight,
    Redact = bloodshot_Tool_Redact,
    Crop = bloodshot_Tool_Crop,
    OCR = bloodshot_Tool_OCR,
    Color = bloodshot_Tool_Color,
    ToolCount = Color + 1
};

static NSString *uiText(const uint8_t *bytes) { return [NSString stringWithUTF8String:(const char *)bytes]; }
static const bloodshot_ToolInfo *toolInfo(Tool tool) {
    static bloodshot_ToolInfo list[ToolCount];
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        uint64_t count = bs_tools(list, ToolCount);
        NSCAssert(count == ToolCount, @"Blood tool table: %s", blood_last_trap_msg());
        for (int i = 0; i < ToolCount; i++)
            NSCAssert(list[i].tool == (Tool)i, @"Unexpected tool order");
    });
    return &list[tool];
}
static NSString *toolKey(Tool tool) { return [NSString stringWithFormat:@"%c", toolInfo(tool)->key]; }
static NSString *toolLetter(NSEvent *event) {
    if (event.modifierFlags &
        (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption))
        return nil;
    return event.charactersIgnoringModifiers.lowercaseString;
}

// The target accepts a distance. Only this field gives S back to the ruler.
@interface GapFieldEditor : NSTextView
@end
@implementation GapFieldEditor
- (void)keyDown:(NSEvent *)event {
    if (!self.hasMarkedText && [toolLetter(event) isEqual:toolKey(Spacing)])
        [self.window.contentView keyDown:event];
    else
        [super keyDown:event];
}
@end

typedef bloodshot_Element Element;
enum { MaxElements = 64 };
static NSUInteger presentScene(bloodshot_Model model, Element *elements) {
    // The Blood ABI validates enum and bool fields even in output slices.
    memset(elements, 0, MaxElements * sizeof(Element));
    uint64_t n = bs_frame(&model, elements, MaxElements);
    NSCAssert(n && n <= MaxElements, @"Blood UI frame: %llu nodes, %s", n, blood_last_trap_msg());
    return n <= MaxElements ? n : 0;
}
static NSRect nativeRect(bloodshot_Bounds r) { return R(r.x, r.y, r.w, r.h); }
static bloodshot_Bounds bloodRect(NSRect r) {
    return (bloodshot_Bounds){NSMinX(r), NSMinY(r), NSWidth(r), NSHeight(r)};
}

@interface SceneButton : NSButton
@property uint64_t sceneID;
@end
@implementation SceneButton
@end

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
static void drawMeasurement(NSString *text, NSRect image, NSRect region, BOOL vertical) {
    CGFloat width = [text sizeWithAttributes:@{NSFontAttributeName : mono(14)}].width;
    bloodshot_Bounds bounds = bloodRect(image), mark = bloodRect(region);
    NSRect badge = nativeRect(bs_measurement(&bounds, &mark, width, vertical));
    CGFloat scale = NSHeight(badge) / 26;
    fill(badge, 6 * scale, 0xff715d);
    centeredLabel(text, P(NSMidX(badge), NSMidY(badge)), mono(14 * scale), 0x210606);
}

static NSString *const pinPlaceholder = @"Add a note…";

@interface PinNoteView : NSTextView
@end
@implementation PinNoteView
- (void)drawRect:(NSRect)dirty {
    [super drawRect:dirty];
    if (!self.string.length)
        label(pinPlaceholder, 2, 0, self.font, 0xffc9d0);
}
// A freshly placed pin has keyboard focus. Keep the image copy shortcut
// available unless the user has selected text to copy.
- (BOOL)validateMenuItem:(NSMenuItem *)item {
    return item.action == @selector(copy:) || [super validateMenuItem:item];
}
- (void)copy:(id)sender {
    if (self.selectedRange.length)
        [super copy:sender];
    else
        [self.nextResponder tryToPerform:_cmd with:sender];
}
@end

@interface Mark : NSObject <NSCopying>
@property Tool tool;
@property NSPoint a, b;
// A manual label offset is relative to the pin in source pixels. Zero uses automatic placement.
@property NSPoint labelOffset;
@property(copy) NSString *text;
@property NSInteger number; // Zero denotes an unnumbered dot.
@property CGFloat target, textSize;
@property NSTextAlignment alignment;
- (NSRect)card:(NSRect)image scale:(CGFloat)z;
- (void)draw:(NSRect)bounds scale:(CGFloat)z units:(int)units;
@end
@implementation Mark
- (id)copyWithZone:(NSZone *)zone {
    Mark *mark = [Mark new];
    mark.tool = _tool;
    mark.a = _a;
    mark.b = _b;
    mark.labelOffset = _labelOffset;
    mark.number = _number;
    mark.text = _text;
    mark.target = _target;
    mark.textSize = _textSize;
    mark.alignment = _alignment;
    return mark;
}
- (NSRect)pinBounds:(NSRect)image scale:(CGFloat)z {
    bloodshot_Bounds bounds = bloodRect(image);
    return nativeRect(bs_pin(&bounds, _a.x * z, _a.y * z, _number == 0));
}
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
- (NSRect)card:(NSRect)image scale:(CGFloat)z {
    return [self card:image scale:z editing:NO];
}
- (NSRect)card:(NSRect)image scale:(CGFloat)z editing:(BOOL)editing {
    CGFloat size = self.textSize * z;
    CGFloat inset = size / 2;
    CGFloat width = MIN(NSWidth(image), 23 * size);
    NSString *content = _text.length ? _text : (_tool == Pin ? pinPlaceholder : @"Type here");
    if ([content hasSuffix:@"\n"])
        content = [content stringByAppendingString:@" "];
    NSSize text =
        [content boundingRectWithSize:NSMakeSize(MAX(1, width - 2 * inset), CGFLOAT_MAX)
                              options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                           attributes:@{NSFontAttributeName : font(size)}]
            .size;
    bloodshot_Bounds bounds = bloodRect(image);
    bloodshot_Label label = {.x = _a.x * z,
                             .y = _a.y * z,
                             .dx = _labelOffset.x * z,
                             .dy = _labelOffset.y * z,
                             .text_w = text.width,
                             .text_h = text.height,
                             .size = size,
                             .limit = width,
                             .pin = _tool == Pin,
                             .editing = editing,
                             .dot = _number == 0};
    return nativeRect(bs_label(&bounds, &label));
}
- (void)drawPin:(NSRect)image scale:(CGFloat)z note:(NSRect)note {
    NSRect pin = [self pinBounds:image scale:z];
    NSPoint center = P(NSMidX(pin), NSMidY(pin));
    CGFloat radius = NSWidth(pin) / 2;
    if (!NSIsEmptyRect(note)) {
        NSPoint end = P(NSMidX(note), NSMidY(note));
        CGFloat scale = self.textSize * z / 14;
        line(center, end, 3.5 * scale, 0xfff0df);
        line(center, end, 2 * scale, 0xd81735);
    }
    fill(pin, radius, 0xfff0df);
    CGFloat inset = _number ? radius * 2 / 15 : radius / 4;
    fill(NSInsetRect(pin, inset, inset), radius, 0xcc1020);
    if (_number)
        centeredLabel(@(_number).stringValue, center, mono(_number < 100 ? radius : radius * .73), 0xffffff);
}
- (void)draw:(NSRect)r scale:(CGFloat)z units:(int)units {
    NSPoint a = P(r.origin.x + z * _a.x, r.origin.y + z * _a.y),
            b = P(r.origin.x + z * _b.x, r.origin.y + z * _b.y);
    int red = 0xff412e;
    if (_tool == Spacing) {
        BOOL v = self.vertical;
        CGFloat scale = bs_mark_scale(NSWidth(r));
        NSPoint d = v ? P(8 * scale, 0) : P(0, 8 * scale);
        for (int pass = 0; pass < 2; pass++) {
            int c = pass ? 0xff5945 : 0x28090d;
            CGFloat w = (pass ? 2 : 4) * scale;
            line(a, b, w, c);
            for (int i = 0; i < 2; i++) {
                NSPoint p = i ? a : b;
                line(P(p.x - d.x, p.y - d.y), P(p.x + d.x, p.y + d.y), w, c);
            }
        }
        drawMeasurement([self dimension:units], r, between(a, b), v);
    } else if (_tool == Arrow) {
        double dir = atan2(b.y - a.y, b.x - a.x);
        line(a, b, 4, red);
        for (int i = -1; i <= 1; i += 2)
            line(b, P(b.x - 17 * cos(dir + i * .52), b.y - 17 * sin(dir + i * .52)), 4, red);
    } else if (_tool == Text || _tool == Pin) {
        NSRect card = _text.length ? [self card:r scale:z] : NSZeroRect;
        if (_tool == Pin)
            [self drawPin:r scale:z note:card];
        if (!_text.length)
            return;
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
@interface CaptureChoice : SceneButton
@property CGFloat radius;
@property int accent;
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
    return [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, .5, .5)
                                           xRadius:_radius
                                           yRadius:_radius];
}
- (void)drawFocusRingMask {
    [self.outline fill];
}
- (void)drawRect:(NSRect)rect {
    BOOL primary = _accent != 0;
    NSBezierPath *path = self.outline;
    NSColor *white = NSColor.whiteColor;
    NSColor *top = primary ? rgb(_accent) : [white colorWithAlphaComponent:.115];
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

@interface Editor : NSView <NSDraggingDestination, NSTextViewDelegate, NSTextFieldDelegate,
                            NSUserInterfaceValidations, NSWindowDelegate> {
    int64_t box[8];
    NSImage *photo;
    NSPasteboard *clipboard;
    BOOL exported;
    NSPoint start, offset;
    BOOL moving, capturing, draggingLabel, dotPins;
    NSButton *units, *pinStyle, *captureButton, *undoButton, *copyButton;
    CaptureChoice *launchButtons[ShortcutCount];
    NSView *loginOffer;
    NSButton *settingsButton;
    NSMutableDictionary<NSNumber *, NSView *> *peers;
    bloodshot_Model lastModel;
    Element elements[MaxElements];
    NSUInteger elementCount;
    BOOL offerLogin;
    NSRect canvas, backdrop;
    NSTextField *hint, *dimensions;
    NSSegmentedControl *textAlignment;
    NSMutableArray<SceneButton *> *tools;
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
    GapFieldEditor *gapEditor;
    Mark *pending;
    NSPoint hover;
    BOOL hasHover;
    BOOL dragging;
    Tool tool;
    bloodshot_Axis axis;
    int unit;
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
- (instancetype)initWithFrame:(NSRect)r {
    if (!(self = [super initWithFrame:r]))
        return nil;
    // The menu and hotkeys work before the first window at login.
    _captureMenu = [NSMenu new];
    return self;
}
- (bloodshot_Model)sceneModel {
    return (bloodshot_Model){.width = NSWidth(self.bounds),
                             .height = NSHeight(self.bounds),
                             .image_w = box[0],
                             .image_h = box[1],
                             .tool = tool,
                             .axis = axis,
                             .displaced = box[6] || box[7],
                             .points = unit == 2,
                             .writing = writer != nil,
                             .dot_pins = dotPins,
                             .offer_login = offerLogin,
                             .capturing = capturing,
                             .can_undo = self.window.undoManager.canUndo};
}
- (void)performControl:(SceneButton *)button {
    bloodshot_Model state = self.sceneModel;
    bloodshot_Action action = bs_route(&state, button.sceneID, 0);
    switch (action.part) {
    case bloodshot_Part_CaptureChoice:
        [self captureMode:action.index];
        break;
    case bloodshot_Part_Capture:
        [self captureMode:Area];
        break;
    case bloodshot_Part_CaptureMenu:
        [self showCaptureMenu:button];
        break;
    case bloodshot_Part_Open:
    case bloodshot_Part_OpenIcon:
        [self openFile];
        break;
    case bloodshot_Part_Paste:
    case bloodshot_Part_PasteIcon:
        [self pasteImage];
        break;
    case bloodshot_Part_Settings:
        [(App *)NSApp.delegate showSettings];
        break;
    case bloodshot_Part_EnableLogin:
        [(App *)NSApp.delegate enableLogin];
        break;
    case bloodshot_Part_Dismiss:
        [(App *)NSApp.delegate dismissLoginOffer];
        break;
    case bloodshot_Part_SelectTool:
        [self selectTool:state.tool];
        break;
    case bloodshot_Part_Units:
        [self changeUnits:state.points ? 2 : 1];
        break;
    case bloodshot_Part_TogglePinStyle:
        [self useDotPins:state.dot_pins];
        break;
    case bloodshot_Part_ResetMove:
        [self resetMove];
        break;
    case bloodshot_Part_Undo:
        [self undoEdit];
        break;
    case bloodshot_Part_Preview:
        [self preview];
        break;
    case bloodshot_Part_Save:
        [self save];
        break;
    case bloodshot_Part_Copy:
        [self copyImage];
        break;
    default:
        break; // The scene can change while a native button tracks a click.
    }
}
- (SceneButton *)buttonForElement:(const Element *)e {
    bloodshot_Part part = e->action.part;
    NSString *text = uiText(e->text), *help = uiText(e->help);
    SceneButton *b = part == bloodshot_Part_CaptureChoice ? [CaptureChoice new] : [SceneButton new];
    b.target = self;
    b.action = @selector(performControl:);
    b.sceneID = e->id;
    b.title = text;
    b.toolTip = help.length ? help : nil;
    switch (part) {
    case bloodshot_Part_CaptureChoice: {
        Shortcut i = e->action.index;
        CaptureChoice *choice = (CaptureChoice *)b;
        launchButtons[i] = choice;
        choice.tag = i;
        choice.accent = e->background;
        choice.radius = e->radius;
        choice.accessibilityLabel = shortcutNames()[i];
        NSImageSymbolConfiguration *size =
            [NSImageSymbolConfiguration configurationWithPointSize:22 weight:NSFontWeightMedium];
        NSImageSymbolConfiguration *ink =
            [NSImageSymbolConfiguration configurationWithPaletteColors:@[ NSColor.whiteColor ]];
        b.image =
            [captureSymbol(i) imageWithSymbolConfiguration:[size configurationByApplyingConfiguration:ink]];
        [self setShortcutHint:@"" forMode:i];
        break;
    }
    case bloodshot_Part_Open:
    case bloodshot_Part_Paste:
        b.image = part == bloodshot_Part_Open ? symbol(@"folder", @"Open Image (⌘O)")
                                              : symbol(@"doc.on.clipboard", @"Paste Image (⌘V)");
        b.imagePosition = NSImageLeading;
        break;
    case bloodshot_Part_EnableLogin:
        break;
    case bloodshot_Part_SelectTool:
        b.bordered = NO;
        b.alignment = NSTextAlignmentLeft;
        b.tag = e->action.tool;
        b.image = toolSymbol(uiText(toolInfo(b.tag)->icon), text);
        b.imagePosition = NSImageLeading;
        b.toolTip = [NSString stringWithFormat:@"%@  (%@)", help, toolKey(b.tag).uppercaseString];
        [tools addObject:b];
        break;
    case bloodshot_Part_Copy:
        copyButton = b;
        b.bordered = NO;
        b.wantsLayer = YES;
        b.layer.cornerRadius = e->radius;
        b.layer.backgroundColor = rgb(e->background).CGColor;
        b.contentTintColor = rgb(e->ink);
        b.font = [NSFont systemFontOfSize:e->size weight:NSFontWeightSemibold];
        b.image = symbol(@"doc.on.doc", @"Copy");
        b.imagePosition = NSImageLeading;
        b.imageHugsTitle = YES;
        b.accessibilityLabel = @"Copy";
        break;
    case bloodshot_Part_Units:
        units = b;
        break;
    case bloodshot_Part_TogglePinStyle:
        pinStyle = b;
        [b setButtonType:NSButtonTypeSwitch];
        b.refusesFirstResponder = YES;
        break;
    case bloodshot_Part_ResetMove:
        break;
    default:
        b.title = @"";
        b.image = symbol(text, help);
        b.imagePosition = NSImageOnly;
        b.accessibilityLabel = help;
        b.bezelStyle = NSBezelStyleAccessoryBar;
        b.showsBorderOnlyWhileMouseInside = YES;
        b.contentTintColor = rgb(e->ink);
        if (part == bloodshot_Part_Capture) {
            captureButton = b;
            b.bezelStyle = NSBezelStylePush;
            b.showsBorderOnlyWhileMouseInside = NO;
            b.bezelColor = rgb(e->background);
            b.image = [b.image
                imageWithSymbolConfiguration:[NSImageSymbolConfiguration
                                                 configurationWithPaletteColors:@[ NSColor.whiteColor ]]];
            [self setShortcutHint:launchButtons[Area].shortcut forMode:Area];
        } else if (part == bloodshot_Part_CaptureMenu) {
            b.symbolConfiguration =
                [NSImageSymbolConfiguration configurationWithPointSize:10 weight:NSFontWeightSemibold];
        } else if (part == bloodshot_Part_Undo) {
            undoButton = b;
        } else if (part == bloodshot_Part_Settings) {
            settingsButton = b;
            b.contentTintColor = nil;
            b.accessibilityLabel = @"Settings";
        } else if (part == bloodshot_Part_Dismiss) {
            b.bordered = NO;
            b.controlSize = NSControlSizeSmall;
            b.contentTintColor = nil;
            b.accessibilityLabel = @"Dismiss Login Suggestion";
        }
    }
    return b;
}
- (NSView *)viewForElement:(const Element *)e {
    switch (e->action.part) {
    case bloodshot_Part_WelcomeTitle:
        welcomeEye = [EyeView new];
        return welcome = appTitle(welcomeEye, NO);
    case bloodshot_Part_SidebarTitle:
        sidebarEye = [EyeView new];
        return sidebarTitle = appTitle(sidebarEye, YES);
    case bloodshot_Part_LoginOffer:
        loginOffer = [NSView new];
        loginOffer.wantsLayer = YES;
        loginOffer.layer.backgroundColor = [rgb(0x250711) colorWithAlphaComponent:.85].CGColor;
        loginOffer.layer.borderWidth = 1;
        loginOffer.layer.borderColor = [NSColor.whiteColor colorWithAlphaComponent:.12].CGColor;
        loginOffer.layer.cornerRadius = 16;
        return loginOffer;
    case bloodshot_Part_LoginIcon: {
        NSImageView *bar = [NSImageView imageViewWithImage:symbol(uiText(e->text), @"Menu Bar")];
        bar.contentTintColor = rgb(e->ink);
        return bar;
    }
    case bloodshot_Part_Hint:
    case bloodshot_Part_Caption: {
        NSTextField *field = [NSTextField labelWithString:uiText(e->text)];
        field.textColor = rgb(e->ink ?: 0xe4c3c6);
        field.font = [NSFont systemFontOfSize:e->size ?: 12];
        field.lineBreakMode = NSLineBreakByTruncatingTail;
        if (e->action.part == bloodshot_Part_Hint)
            hint = field;
        else if (photo)
            dimensions = field;
        if (!photo)
            field.alignment = NSTextAlignmentCenter;
        return field;
    }
    case bloodshot_Part_Target:
        target = [NSTextField textFieldWithString:@""];
        target.bezelStyle = NSTextFieldRoundedBezel;
        target.placeholderString = @"Target gap";
        target.delegate = self;
        return target;
    case bloodshot_Part_Alignment:
        return textAlignment;
    default:
        return [self buttonForElement:e];
    }
}
- (void)updateScene {
    if (!controls)
        return;
    bloodshot_Model model = self.sceneModel;
    if (elementCount && !memcmp(&lastModel, &model, sizeof(model)))
        return;
    lastModel = model;
    elementCount = presentScene(model, elements);
    NSMutableSet *unused = [NSMutableSet setWithArray:peers.allKeys];
    for (NSUInteger i = 0; i < elementCount; i++) {
        const Element *e = &elements[i];
        NSRect rect = nativeRect(e->bounds);
        if (e->action.part == bloodshot_Part_Canvas) {
            canvas = rect;
            continue;
        }
        if (e->action.part == bloodshot_Part_Backdrop) {
            backdrop = rect;
            continue;
        }
        if (e->action.part == bloodshot_Part_Rule)
            continue;
        NSNumber *key = @(e->id);
        NSView *view = peers[key];
        if (!view) {
            view = [self viewForElement:e];
            peers[key] = view;
            [controls addSubview:view];
        }
        [unused removeObject:key];
        view.hidden = NO;
        if (view == sidebarTitle || view == welcome) {
            NSSize fit = view.fittingSize;
            rect = R(round(NSMidX(rect) - fit.width / 2), round(NSMidY(rect) - fit.height / 2), fit.width,
                     fit.height);
        }
        if (!NSEqualRects(view.frame, rect))
            view.frame = rect;
        if ([view isKindOfClass:SceneButton.class]) {
            SceneButton *b = (SceneButton *)view;
            b.enabled = !e->disabled;
            if (e->action.part == bloodshot_Part_SelectTool) {
                b.contentTintColor = rgb(e->ink);
                b.font = e->selected ? font(e->size) : [NSFont systemFontOfSize:e->size];
                b.accessibilitySelected = e->selected;
            } else if (b == units) {
                b.title = uiText(e->text);
            } else if (b == pinStyle) {
                b.state = e->selected ? NSControlStateValueOn : NSControlStateValueOff;
            }
        } else if (view == dimensions) {
            dimensions.stringValue = uiText(e->text);
        }
    }
    for (NSNumber *key in unused)
        peers[key].hidden = YES;
    self.needsDisplay = YES;
}
- (void)buildControls {
    clipboard = NSPasteboard.generalPasteboard;
    marks = [NSMutableArray array];
    tools = [NSMutableArray array];
    peers = [NSMutableDictionary dictionary];
    unit = 1;
    controls = [[Controls alloc] initWithFrame:self.bounds];
    controls.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [self addSubview:controls];
    textAlignment = [NSSegmentedControl segmentedControlWithImages:@[
        symbol(@"text.alignleft", @"Align Left"), symbol(@"text.aligncenter", @"Center"),
        symbol(@"text.alignright", @"Align Right")
    ]
                                                      trackingMode:NSSegmentSwitchTrackingSelectOne
                                                            target:self
                                                            action:@selector(alignText:)];
    textAlignment.refusesFirstResponder = YES;
    textAlignment.selectedSegment = 0;
    textAlignment.selectedSegmentBezelColor = rgb(0xd81735);
    const NSTextAlignment alignments[] = {NSTextAlignmentLeft, NSTextAlignmentCenter, NSTextAlignmentRight};
    for (NSInteger i = 0; i < textAlignment.segmentCount; i++) {
        [textAlignment setTag:alignments[i] forSegment:i];
        [textAlignment setToolTip:[textAlignment imageForSegment:i].accessibilityDescription forSegment:i];
    }
    [self updateScene];
    [self registerForDraggedTypes:@[ NSPasteboardTypeFileURL, NSPasteboardTypePNG, NSPasteboardTypeTIFF ]];
}
- (void)showLoginOffer:(BOOL)show {
    offerLogin = show;
    [self updateScene];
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
- (BOOL)hasUnsavedChanges {
    return photo && !exported && self.window.undoManager.canUndo;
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
    hasHover = NO;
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
- (BOOL)showsOriginal {
    return bs_original(tool, box[6] || box[7]);
}
- (void)message:(NSString *)s {
    [self updateScene];
    hint.stringValue = s ?: (photo ? uiText(toolInfo(tool)->hint) : @"");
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
        alert.informativeText = @"Copy or save the current image first if you want to keep your edits.";
        [alert addButtonWithTitle:@"Keep Editing"];
        [alert addButtonWithTitle:@"Replace"];
        if (alert.runModal != NSAlertSecondButtonReturn)
            return;
    }
    [arrival cancel];
    arrival = nil;
    [flow stop];
    exported = NO;

    dragging = NO;
    hasHover = NO;
    box[0] = CGImageGetWidth(ref);
    box[1] = CGImageGetHeight(ref);
    photo = [[NSImage alloc] initWithCGImage:ref size:NSMakeSize(box[0], box[1])];
    recognitionID++;
    [previewPanel close];
    [self.window.undoManager removeAllActions];
    pixels = nil;
    [marks removeAllObjects];
    pending = nil;
    target.stringValue = @"";
    [self selectTool:Move];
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
    return canvas;
}
- (NSString *)offsetLabel {
    NSMutableArray *parts = [NSMutableArray array];
    if (box[6])
        [parts addObject:[NSString stringWithFormat:@"%lld px %@", llabs(box[6]), box[6] < 0 ? @"←" : @"→"]];
    if (box[7])
        [parts addObject:[NSString stringWithFormat:@"%lld px %@", llabs(box[7]), box[7] < 0 ? @"↑" : @"↓"]];
    return [parts componentsJoinedByString:@"  "];
}
- (void)drawCapture:(NSRect)r moved:(BOOL)moved handles:(BOOL)handles {
    [photo drawInRect:r
              fromRect:NSZeroRect
             operation:NSCompositingOperationSourceOver
              fraction:1
        respectFlipped:YES
                 hints:nil];

    BOOL displaced = box[6] || box[7];
    if (NSIsEmptyRect(self.source) || (!displaced && (!handles || tool != Move))) {
        [self drawMarks:r interactive:handles];
        return;
    }
    CGFloat z = r.size.width / box[0];
    NSRect src = R(r.origin.x + box[2] * z, r.origin.y + box[3] * z, box[4] * z, box[5] * z);
    NSRect dst = src;
    CGFloat scale = bs_mark_scale(NSWidth(r));
    if (moved && displaced) {
        dst = NSOffsetRect(src, box[6] * z, box[7] * z);
        // Keep the old site hatched. Never invent the pixels under a moved control.
        [NSGraphicsContext saveGraphicsState];
        NSRectClip(src);
        fill(src, 0, 0x382023);
        [rgb(0x66323a) setStroke];
        for (CGFloat x = NSMinX(src) - src.size.height; x < NSMaxX(src); x += 9)
            [NSBezierPath strokeLineFromPoint:P(x, NSMaxY(src)) toPoint:P(x + src.size.height, NSMinY(src))];
        [NSGraphicsContext restoreGraphicsState];
        NSBezierPath *outline = [NSBezierPath bezierPathWithRect:src];
        [outline setLineDash:(CGFloat[]){4 * scale, 4 * scale} count:2 phase:0];
        outline.lineWidth = 1.5 * scale;
        [rgb(0xffb3a5) setStroke];
        [outline stroke];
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
    stroke(dst, 2 * scale, 0xff6d55);
    if (moved && displaced)
        drawMeasurement(self.offsetLabel, r, dst, NO);
    [self drawMarks:r interactive:handles];
    if (!handles || tool != Move)
        return;
    for (int i = 0; i < 4; i++)
        fill(R((i & 1 ? NSMaxX(dst) : NSMinX(dst)) - 3, (i & 2 ? NSMaxY(dst) : NSMinY(dst)) - 3, 6, 6), 0,
             0xffc7ad);
    if (!displaced)
        drawMeasurement(@"Drag to move", r, dst, NO);
}
- (void)drawRect:(NSRect)dirty {
    fill(self.bounds, 0, 0x210910);
    NSRect field = photo ? backdrop : self.bounds;
    [[[NSGradient alloc] initWithColors:@[ rgb(0xa70c28), rgb(0x530619), rgb(0x1c050f) ]]
                    drawInRect:field
        relativeCenterPosition:P(-.45, -.65)];
    [[NSColor.whiteColor colorWithAlphaComponent:.10] setFill];
    NSBezierPath *grid = [NSBezierPath bezierPath];
    for (CGFloat x = NSMinX(field) + 14; x < NSMaxX(field); x += 20)
        for (CGFloat y = 50; y < NSMaxY(field) - (photo ? 0 : 40); y += 20)
            [grid appendBezierPathWithRect:R(x, y, 1, 1)];
    [grid fill];
    if (!photo)
        return;
    for (NSUInteger i = 0; i < elementCount; i++) {
        const Element *e = &elements[i];
        NSRect rect = nativeRect(e->bounds);
        if (e->action.part == bloodshot_Part_Rule) {
            [rgb(e->background) setFill];
            NSRectFill(rect);
        } else if (e->action.part == bloodshot_Part_SelectTool) {
            if (e->selected) {
                NSBezierPath *pill = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(rect, -7, 0)
                                                                     xRadius:e->radius
                                                                     yRadius:e->radius];
                [[[NSGradient alloc] initWithStartingColor:rgb(e->background)
                                               endingColor:rgb(0xb00022)] drawInBezierPath:pill angle:90];
            }
            centeredLabel(toolKey(e->action.tool).uppercaseString, P(NSMaxX(rect) - 8, NSMidY(rect)),
                          mono(10), e->selected ? 0xffe6e9 : 0xb38892);
        }
    }
    NSRect r = self.imageRect;
    [NSGraphicsContext saveGraphicsState];
    NSShadow *shadow = [NSShadow new];
    shadow.shadowColor = [NSColor.blackColor colorWithAlphaComponent:.45];
    shadow.shadowBlurRadius = 14;
    shadow.shadowOffset = NSMakeSize(0, -4);
    [shadow set];
    stroke(NSInsetRect(r, -.5, -.5), 1, 0x783543);
    [NSGraphicsContext restoreGraphicsState];
    [self drawCapture:r moved:!self.showsOriginal handles:YES];
}
- (NSPoint)pixelAt:(NSPoint)location {
    NSPoint p = [self convertPoint:location fromView:nil];
    NSRect r = self.imageRect;
    CGFloat z = r.size.width / box[0];
    return P(round((p.x - r.origin.x) / z), round((p.y - r.origin.y) / z));
}
- (NSPoint)rulerPixel {
    // Flip the ruler where the last pointer event placed it, even if a newer
    // mouse event is still in the queue.
    return [self pixelAt:hasHover ? hover : self.window.mouseLocationOutsideOfEventStream];
}
- (void)choose:(id)sender {
    // AppKit can deliver a bare tool key through the Tools menu before keyDown:.
    NSEvent *event = NSApp.currentEvent;
    if ([sender isKindOfClass:NSMenuItem.class] && event.type == NSEventTypeKeyDown &&
        [event.charactersIgnoringModifiers.lowercaseString isEqual:[sender keyEquivalent]]) {
        [self keyDown:event];
        return;
    }
    [self performControl:tools[[sender tag]]];
}
- (void)selectTool:(Tool)selection {
    [self finishCard:YES];
    original = nil;
    tool = selection;
    dotPins = NO;
    if (tool != Spacing && tool != Color)
        pixels = nil;
    axis = bloodshot_Axis_Auto;
    pending = nil;
    dragging = NO;

    [self.window makeFirstResponder:self];
    [self message:nil];
}
- (void)useDotPins:(BOOL)dots {
    dotPins = dots;
    [self message:dots ? @"New pins use dots. Press P to number new pins."
                       : @"New pins use numbers. Press P for dots."];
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
    hasHover = NO;
    if (!dragging) {
        pending = nil;
        self.needsDisplay = YES;
    }
}
- (void)changeUnits:(int)value {
    for (Mark *m in marks)
        if (m.tool == Spacing)
            exported = NO;
    unit = value;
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
    pending = original = nil;
    dragging = NO;
    [geo getBytes:box length:sizeof box];
    recognitionID++;
    [previewPanel close];
    [self message:nil];
}
- (void)checkpoint {
    exported = NO;
    [[self.window.undoManager prepareWithInvocationTarget:self] restore:photo
                                                                  marks:marks.copy
                                                               geometry:[NSData dataWithBytes:box
                                                                                       length:sizeof box]];
    [self updateScene];
}
- (void)undoEdit {
    [self finishCard:YES];
    [self.window makeFirstResponder:self];
    [self.window.undoManager undo];
    [self updateScene];
}
- (void)drawMarks:(NSRect)r interactive:(BOOL)interactive {
    [NSGraphicsContext saveGraphicsState];
    NSRectClip(r);
    for (Mark *m in marks)
        if (!interactive || m != original)
            [m draw:r scale:r.size.width / box[0] units:unit];
    if (interactive && draft.tool == Pin)
        [draft drawPin:r scale:r.size.width / box[0] note:card.frame];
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
- (void)probe:(NSPoint)p flip:(BOOL)flip {
    self.needsDisplay = YES;
    NSPoint origin = dragging ? start : p;
    if (!NSPointInRect(origin, R(0, 0, box[0], box[1]))) {
        pending = nil;
        if (flip)
            axis = axis == bloodshot_Axis_Horizontal ? bloodshot_Axis_Vertical : bloodshot_Axis_Horizontal;
        return;
    }
    BOOL manual = dragging && hypot(p.x - start.x, p.y - start.y) >= 3;
    int64_t edges[4] = {origin.x, MIN(box[0], MAX(0, p.x)), origin.y, MIN(box[1], MAX(0, p.y))};
    if (!manual) {
        NSBitmapImageRep *src = self.pixelData;
        bs_gap(src.bitmapData, src.bytesPerRow * src.pixelsHigh, src.bytesPerRow, box[0], box[1], origin.x,
               origin.y, edges, 4);
    }
    bloodshot_Ruler ruler = {.width = box[0], .height = box[1], .lock = axis, .manual = manual, .flip = flip};
    bloodshot_Axis direction = bs_axis(edges, 4, &ruler);
    if (flip)
        axis = direction;
    BOOL vertical = direction == bloodshot_Axis_Vertical;
    if (!pending)
        pending = [Mark new];
    pending.tool = Spacing;
    pending.a = vertical ? P(origin.x, edges[2]) : P(edges[0], origin.y);
    pending.b = vertical ? P(origin.x, edges[3]) : P(edges[1], origin.y);
    pending.target = target.doubleValue * unit;
}
- (void)mouseMoved:(NSEvent *)e {
    hover = e.locationInWindow;
    hasHover = YES;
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
    if (!photo || writer || tool != Spacing || dragging)
        return;
    [self probe:self.rulerPixel flip:NO];
}
- (void)layoutCard {
    if (!writer)
        return;
    NSRect image = self.imageRect;
    CGFloat z = NSWidth(image) / box[0];
    draft.text = writer.string;
    CGFloat size = draft.textSize * z;
    BOOL emptyPin = draft.tool == Pin && !draft.text.length;
    card.fillColor = rgb(emptyPin ? 0x3e101f : 0xb5082b);
    card.borderWidth = emptyPin ? 1 : 0;
    card.frame = [draft card:image scale:z editing:YES];
    if (writer.font.pointSize != size)
        writer.font = font(size);
    NSRect inner = NSInsetRect(card.contentView.bounds, size / 2, size / 4);
    writer.frame = R(inner.origin.x, inner.origin.y, MAX(1, NSWidth(inner)), MAX(1, NSHeight(inner)));
    writer.textContainer.containerSize = writer.bounds.size;
    [self setNeedsDisplay:YES];
}
- (void)layout {
    [super layout];
    [self updateScene];
    if (pulse && !NSEqualRects(pulse.frame, NSInsetRect(self.imageRect, -4, -4)))
        [pulse removeAnimationForKey:@"capture"];
    [self layoutCard];
}
- (void)alignText:(NSSegmentedControl *)sender {
    if (!writer)
        return;
    draft.alignment = [sender tagForSegment:sender.selectedSegment];
    writer.alignment = draft.alignment;
    [self.window makeFirstResponder:writer];
}
- (void)editCard:(Mark *)mark {
    original = [marks containsObject:mark] ? mark : nil;
    draft = mark.copy;
    BOOL pin = mark.tool == Pin;
    draft.textSize = mark.textSize ?: (pin ? 14 : 16) * box[0] / NSWidth(self.imageRect);
    if (original)
        [textAlignment selectSegmentWithTag:original.alignment];
    draft.alignment = [textAlignment tagForSegment:textAlignment.selectedSegment];
    card = [NSBox new];
    card.boxType = NSBoxCustom;
    card.borderWidth = 0;
    card.contentViewMargins = NSZeroSize;
    card.cornerRadius = 6;
    card.borderColor = rgb(0xff7185);
    [self addSubview:card];
    writer = [(pin ? [PinNoteView alloc] : [NSTextView alloc]) initWithFrame:R(0, 0, 100, 24)];
    writer.accessibilityLabel = pin ? @"Optional pin note" : @"Text";
    if (mark.number)
        writer.accessibilityLabel = [NSString stringWithFormat:@"Optional note for pin %ld", (long)mark.number];
    writer.richText = NO;
    writer.drawsBackground = NO;
    writer.textContainer.lineFragmentPadding = 0;
    writer.textColor = NSColor.whiteColor;
    writer.insertionPointColor = writer.textColor;
    writer.string = mark.text ?: @"";
    writer.alignment = draft.alignment;
    writer.delegate = self;
    [card.contentView addSubview:writer];
    [self layoutCard];
    [self.window makeFirstResponder:writer];
    [writer
        setSelectedRange:pin ? NSMakeRange(0, writer.string.length) : NSMakeRange(writer.string.length, 0)];
    if (pin)
        [self message:mark.text.length
                          ? @"Return saves the note. Clear the text to remove the note. Escape cancels."
                          : @"Type a note and press Return. Escape keeps just the pin."];
    else
        [self message:@"Shift-Return adds a line. Return applies. Escape cancels."];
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
    BOOL pin = draft.tool == Pin;
    NSString *trimmed =
        [draft.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (pin && !trimmed.length) {
        draft.text = nil;
        draft.labelOffset = NSZeroPoint;
    }
    BOOL changed = ![(draft.text ?: @"") isEqual:(original.text ?: @"")] ||
                   (draft.text.length && draft.alignment != original.alignment);
    if (apply && changed && (pin || trimmed.length)) {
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
    hover = e.locationInWindow;
    hasHover = YES;
    [self finishCard:YES];
    [self.window makeFirstResponder:self];
    pending = original = nil;
    NSPoint location = [self convertPoint:e.locationInWindow fromView:nil];
    if (!NSPointInRect(location, self.imageRect)) {
        [self.window performWindowDragWithEvent:e];
        return;
    }
    start = [self pixelAt:hover];
    dragging = NSPointInRect(start, R(0, 0, box[0], box[1]));
    if (!dragging)
        return;
    if (tool == Text) {
        CGFloat z = NSWidth(self.imageRect) / box[0];
        for (Mark *m in marks.reverseObjectEnumerator)
            if (m.tool == Text && NSPointInRect(location, [m card:self.imageRect scale:z])) {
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
            Mark *replacement = last.copy;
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
        [self probe:start flip:NO];
    else if (tool == Color) {
        NSColor *c = [[self.pixelData colorAtX:start.x
                                             y:start.y] colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
        NSString *hex =
            [NSString stringWithFormat:@"#%02lX%02lX%02lX", lround(c.redComponent * 255),
                                       lround(c.greenComponent * 255), lround(c.blueComponent * 255)];
        [self copyText:hex success:[@"Copied " stringByAppendingString:hex]];
        dragging = NO;
    } else {
        pending = [Mark new];
        pending.a = pending.b = start;
        pending.tool = tool;
        if (tool == Pin) {
            NSRect image = self.imageRect;
            CGFloat z = NSWidth(image) / box[0];
            pending.number = dotPins ? 0 : 1;
            for (Mark *m in marks.reverseObjectEnumerator) {
                if (m.tool != Pin)
                    continue;
                NSRect pin = [m pinBounds:image scale:z];
                NSRect label = m.text.length ? [m card:image scale:z] : NSZeroRect;
                draggingLabel = NSPointInRect(location, label);
                NSRect hit = m.number ? pin : NSInsetRect(pin, -4, -4);
                if (draggingLabel || NSPointInRect(location, hit)) {
                    original = m;
                    pending = m.copy;
                    if (draggingLabel)
                        offset = P((NSMidX(label) - NSMidX(pin)) / z, (NSMidY(label) - NSMidY(pin)) / z);
                    break;
                }
                if (!dotPins && m.number)
                    pending.number++;
            }
            self.needsDisplay = YES;
        }
    }
}
- (void)mouseDragged:(NSEvent *)e {
    if (!dragging)
        return;
    hover = e.locationInWindow;
    hasHover = YES;
    NSPoint p = [self pixelAt:hover];
    if (tool == Spacing) {
        [self probe:p flip:NO];
        return;
    }
    p.x = MAX(0, MIN(p.x, box[0]));
    p.y = MAX(0, MIN(p.y, box[1]));
    if (tool == Move) {
        if (moving)
            bs_move(box, 8, offset.x + p.x - start.x, offset.y + p.y - start.y,
                    e.modifierFlags & NSEventModifierFlagShift);
        else
            bs_select(box, 8, start.x, start.y, p.x, p.y);
    } else if (tool == Pin && original) {
        CGFloat dx = p.x - start.x, dy = p.y - start.y;
        if (hypot(dx, dy) * NSWidth(self.imageRect) / box[0] < 2)
            return;
        if (draggingLabel)
            pending.labelOffset = P(offset.x + dx, offset.y + dy);
        else
            pending.a =
                P(MAX(0, MIN(box[0] - 1, original.a.x + dx)), MAX(0, MIN(box[1] - 1, original.a.y + dy)));
    } else if (tool == Pin)
        pending.a = p;
    else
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
    NSInteger change = clipboard.changeCount;
    [self message:@"Reading text locally…"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *text = [self recognizedText:ref];
        CGImageRelease(ref);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (token != self->recognitionID)
                return;
            if (change != self->clipboard.changeCount) {
                [self message:@"Clipboard changed. Select the text again."];
                return;
            }
            if (text.length) {
                [self copyText:text success:@"Copied recognized text."];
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
    if (tool == Pin && original) {
        if (NSEqualPoints(m.a, original.a) && NSEqualPoints(m.labelOffset, original.labelOffset)) {
            [self editCard:original];
        } else {
            [self checkpoint];
            marks[[marks indexOfObjectIdenticalTo:original]] = m;
            original = nil;
        }
        return;
    }
    if (tool == Text) {
        [self editCard:m];
        return;
    } else if (tool == Arrow || tool == Spacing) {
        if (!m.length)
            return;
    } else if (tool != Pin && NSIsEmptyRect(area))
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
            [self message:@"Covered in the source and all exports. Check your labels before you share."];
        return;
    }
    [self checkpoint];
    [marks addObject:m];
    if (tool == Pin) {
        [self editCard:m];
    } else if (tool == Spacing) {
        target.stringValue = @"";
        [self message:[@"Pinned  " stringByAppendingString:[m dimension:unit]]];
    } else
        [self message:nil];
}
- (NSTextView *)fieldEditorFor:(id)client {
    if (!target || client != target)
        return nil;
    if (!gapEditor) {
        gapEditor = [GapFieldEditor new];
        gapEditor.fieldEditor = YES;
    }
    return gapEditor;
}
- (BOOL)control:(NSControl *)control textView:(NSTextView *)view doCommandBySelector:(SEL)action {
    if (control != target || (action != @selector(insertNewline:) && action != @selector(cancelOperation:)))
        return NO;
    if (action == @selector(cancelOperation:))
        [target abortEditing];
    [self.window makeFirstResponder:self];
    [self probe:self.rulerPixel flip:NO];
    [self showRulerAxis];
    return YES;
}
- (void)showRulerAxis {
    [self message:@[
        @"Automatic axis · S flips the ruler", @"Horizontal · S flips the ruler · ← returns to auto",
        @"Vertical · S flips the ruler · ↑ returns to auto"
    ][axis]];
}
- (BOOL)toolShortcut:(unichar)key {
    bloodshot_Model state = self.sceneModel;
    bloodshot_Action action = bs_route(&state, 0, key);
    if (action.part == bloodshot_Part_TogglePinStyle) {
        if (!dragging)
            [self useDotPins:state.dot_pins];
        return YES;
    }
    if (action.part == bloodshot_Part_FlipRuler) {
        if (target.currentEditor)
            [self.window makeFirstResponder:self];
        [self probe:self.rulerPixel flip:YES];
        [self showRulerAxis];
        return YES;
    }
    if (action.part != bloodshot_Part_SelectTool)
        return NO;
    [self selectTool:state.tool];
    if (tool == Spacing)
        [self probe:self.rulerPixel flip:NO];
    return YES;
}
- (void)keyDown:(NSEvent *)e {
    if (photo) {
        NSString *key = toolLetter(e);
        if (e.isARepeat && (tool == Spacing || tool == Pin) && [key isEqual:toolKey(tool)])
            return;
        if (key.length == 1 && [self toolShortcut:[key characterAtIndex:0]])
            return;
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
        if (e.isARepeat)
            return;
        bloodshot_Axis choice = (k == NSUpArrowFunctionKey || k == NSDownArrowFunctionKey)
                                    ? bloodshot_Axis_Vertical
                                    : bloodshot_Axis_Horizontal;
        axis = axis == choice ? bloodshot_Axis_Auto : choice;
        [self probe:self.rulerPixel flip:NO];
        [self showRulerAxis];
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
    [self copyImage];
}
- (void)paste:(id)sender {
    [self pasteImage];
}
- (void)undo:(id)sender {
    [self undoEdit];
}
- (void)redo:(id)sender {
    [self.window.undoManager redo];
    [self updateScene];
}
- (BOOL)validateUserInterfaceItem:(id<NSValidatedUserInterfaceItem>)item {
    SEL action = item.action;
    if (action == @selector(choose:))
        return photo && self.window.isKeyWindow &&
               ![self.window.firstResponder isKindOfClass:NSTextView.class];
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
    NSData *png = [clipboard dataForType:NSPasteboardTypePNG];
    [self
        loadImage:png ? [[NSImage alloc] initWithData:png] : [[NSImage alloc] initWithPasteboard:clipboard]];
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
    [self updateScene];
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
    return [self.annotated representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}
- (BOOL)writeImage {
    [self finishCard:YES];
    NSData *image = self.png;
    if (!image.length)
        return NO;
    [clipboard prepareForNewContentsWithOptions:NSPasteboardContentsCurrentHostOnly];
    if (![clipboard setData:image forType:NSPasteboardTypePNG])
        return NO;
    exported = YES;
    return YES;
}
- (void)copyImage {
    BOOL copied = [self writeImage];
    [self message:copied ? @"Copied the image." : @"Could not copy the image."];
    if (!copied)
        return;
    if ([NSUserDefaults.standardUserDefaults boolForKey:closeOnCopyKey])
        [self.window close];
    else
        [sidebarEye play];
}
- (void)copyText:(NSString *)text success:(NSString *)message {
    [clipboard prepareForNewContentsWithOptions:NSPasteboardContentsCurrentHostOnly];
    BOOL copied = [clipboard setString:text forType:NSPasteboardTypeString];
    [self message:copied ? message : @"Could not copy text."];
}
- (void)preview {
    [self finishCard:YES];
    NSBitmapImageRep *rep = self.annotated;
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
    CGFloat topInset = 36, bottomInset = 10;
    CGFloat height = MAX(240, MIN(700, ceil(zoom * rep.pixelsHigh) + topInset + bottomInset));
    NSPanel *p = [[NSPanel alloc] initWithContentRect:R(0, 0, 850, height)
                                            styleMask:baseWindowStyle | NSWindowStyleMaskResizable
                                              backing:NSBackingStoreBuffered
                                                defer:NO];
    styleWindow(p, @"Preview");
    p.releasedWhenClosed = NO;
    p.contentMinSize = NSMakeSize(400, 240);
    NSScrollView *scroll =
        [[NSScrollView alloc] initWithFrame:R(10, bottomInset, 830, height - topInset - bottomInset)];
    scroll.drawsBackground = NO;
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
    NSButton *comparison = [NSButton checkboxWithTitle:@"Include original and proposed images"
                                                target:nil
                                                action:nil];
    if (box[6] || box[7])
        panel.accessoryView = comparison;
    if ([panel runModal] != NSModalResponseOK)
        return;
    NSData *png = comparison.state == NSControlStateValueOn
                      ? [self.sheet representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
                      : self.png;
    BOOL saved = [png writeToURL:panel.URL atomically:YES];
    if (saved)
        exported = YES;
    [self message:saved ? @"Saved PNG." : @"Could not save PNG."];
}
- (NSEvent *)mouseEvent:(NSEventType)kind atPixel:(NSPoint)p {
    NSRect rect = self.imageRect;
    CGFloat z = rect.size.width / box[0];
    NSPoint loc = [self convertPoint:P(rect.origin.x + p.x * z, rect.origin.y + p.y * z) toView:nil];
    return [NSEvent mouseEventWithType:kind
                              location:loc
                         modifierFlags:0
                             timestamp:0
                          windowNumber:self.window.windowNumber
                               context:nil
                           eventNumber:0
                            clickCount:1
                              pressure:1];
}
- (void)dragFrom:(NSPoint)a to:(NSPoint)b {
    [self mouseDown:[self mouseEvent:NSEventTypeLeftMouseDown atPixel:a]];
    [self mouseDragged:[self mouseEvent:NSEventTypeLeftMouseDragged atPixel:b]];
    [self mouseUp:[self mouseEvent:NSEventTypeLeftMouseUp atPixel:b]];
}
- (void)smokePinLabel {
    NSPoint anchor = P(850, 150);
    [self dragFrom:anchor to:anchor];
    NSData *numbered = self.png;
    NSCAssert(writer && !writer.string.length && self.window.firstResponder == writer &&
                  marks.lastObject.number == 2,
              @"a new pin must be ready for an optional note");
    [writer insertText:@"Round this" replacementRange:writer.selectedRange];
    [self textView:writer doCommandBySelector:@selector(insertNewline:)];
    NSData *noted = self.png;
    NSCAssert(!writer && !card && marks.count == 4 && [marks.lastObject.text isEqual:@"Round this"] &&
                  ![noted isEqual:numbered],
              @"pin label did not reach the image");
    // Compare the numeral inside the ring, away from the line to the note.
    NSBitmapImageRep *before = [NSBitmapImageRep imageRepWithData:numbered];
    NSBitmapImageRep *after = [NSBitmapImageRep imageRepWithData:noted];
    for (NSInteger y = anchor.y - 8; y < anchor.y + 8; y++)
        for (NSInteger x = anchor.x - 8; x < anchor.x + 8; x++)
            NSCAssert([[before colorAtX:x y:y] isEqual:[after colorAtX:x y:y]],
                      @"adding a note must keep the original number visible");

    NSRect image = self.imageRect;
    CGFloat z = NSWidth(image) / box[0];
    NSRect label = [marks.lastObject card:image scale:z];
    NSPoint center =
        P(round((NSMidX(label) - NSMinX(image)) / z), round((NSMidY(label) - NSMinY(image)) / z));
    NSPoint destination = P(955, 108);
    [self dragFrom:center to:destination];
    Mark *pin = marks.lastObject;
    NSCAssert(marks.count == 4 && NSEqualPoints(pin.a, anchor) &&
                  !NSEqualPoints(pin.labelOffset, NSZeroPoint),
              @"dragging a label must leave its anchor in place");
    [self dragFrom:destination to:destination];
    NSCAssert(writer && writer.selectedRange.length == writer.string.length, @"click label to replace");
    [writer insertText:@"Match this radius" replacementRange:writer.selectedRange];
    NSCAssert(NSContainsRect(image, card.frame) && [draft.text isEqual:@"Match this radius"],
              @"live pin editor must follow the label");
    [self finishCard:YES];
    pin = marks.lastObject;
    NSCAssert([pin.text isEqual:@"Match this radius"] && NSEqualPoints(pin.a, anchor) && pin.number == 2,
              @"replacement changed the pin identity");
    [self dragFrom:anchor to:P(1098, 2)];
    label = [marks.lastObject card:image scale:z];
    NSCAssert(NSContainsRect(image, label) && NSMaxX(label) < NSMinX([marks.lastObject pinBounds:image scale:z]) &&
                  [marks.lastObject.text isEqual:pin.text],
              @"edge pin must keep the label on the image");
    [self dragFrom:P(1098, 2) to:anchor];
    [self dragFrom:destination to:destination];
    [writer insertText:@"Discard" replacementRange:writer.selectedRange];
    [self finishCard:NO];
    NSCAssert([marks.lastObject.text isEqual:pin.text] && NSEqualPoints(marks.lastObject.a, anchor),
              @"cancel changed the pin");
}
- (void)smokePinStyle {
    NSEvent *(^pressP)(BOOL) = ^(BOOL repeat) {
        return [NSEvent keyEventWithType:NSEventTypeKeyDown
                                location:NSZeroPoint
                           modifierFlags:0
                               timestamp:0
                            windowNumber:self.window.windowNumber
                                 context:nil
                              characters:@"p"
             charactersIgnoringModifiers:@"p"
                               isARepeat:repeat
                                 keyCode:kVK_ANSI_P];
    };
    [self choose:tools[Move]];
    [self keyDown:pressP(NO)];
    [self keyDown:pressP(YES)];
    NSCAssert(tool == Pin && !dotPins && !pinStyle.hidden && pinStyle.state == NSControlStateValueOn,
              @"P must start with numbers and ignore key repeat");
    NSData *numbered = self.png;
    [self keyDown:pressP(NO)];
    NSCAssert(dotPins && pinStyle.state == NSControlStateValueOff && [self.png isEqual:numbered],
              @"a second P must switch only future pins to dots");
    [self dragFrom:P(310, 65) to:P(310, 65)];
    [writer keyDown:pressP(NO)];
    NSCAssert(dotPins && [writer.string isEqual:@"p"] && pinStyle.hidden, @"P in a note must type text");
    [self textView:writer doCommandBySelector:@selector(insertNewline:)];
    NSCAssert(marks.lastObject.number == 0 && [marks.lastObject.text isEqual:@"p"],
              @"a note must not turn a dot into a numbered pin");
    saveSnapshot(self.window, @"build/pin-styles.png");
    NSData *withDot = self.png;
    [pinStyle performClick:nil];
    NSCAssert(!dotPins && pinStyle.state == NSControlStateValueOn && [self.png isEqual:withDot],
              @"the toolbar must switch back to numbers without changing the image");
    [self dragFrom:P(630, 210) to:P(630, 210)];
    [self finishCard:YES];
    NSCAssert(marks.lastObject.number == 3, @"a dot must not consume a number");
}
- (void)smoke {
    NSCAssert([captureArguments(FullScreen, @"x") containsObject:@"-m"] &&
                  [captureArguments(WindowCapture, @"x") containsObject:@"-W"] &&
                  [captureArguments(Area, @"x") containsObject:@"-i"] &&
                  ![captureArguments(Area, @"x") containsObject:@"-W"],
              @"capture modes");
    NSCAssert([NSImage imageNamed:@"Status"] && [NSBundle.mainBundle imageForResource:@"Bloodshot.icns"],
              @"missing icon resources");
    NSCAssert(!photo && !welcome.hidden && !tools.count, @"normal launch must not load a sample");
    NSPasteboard *pb = [NSPasteboard pasteboardWithUniqueName];
    clipboard = pb;
    [pb setString:@"Previous clipboard item" forType:NSPasteboardTypeString];
    NSCAssert(![self writeImage] &&
                  [[pb stringForType:NSPasteboardTypeString] isEqual:@"Previous clipboard item"],
              @"an empty editor must leave the clipboard alone");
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
        NSCAssert(NSContainsRect(self.bounds, rect) && NSMinY(rect) > NSMaxY(welcome.frame) &&
                      NSMaxY(rect) < NSMinY(loginOffer.frame),
                  @"%@ outside welcome %@: %@", shortcutNames()[i], NSStringFromRect(welcome.frame),
                  NSStringFromRect(rect));
        NSCAssert(button.tag == i && button.action == @selector(performControl:) && button.target == self &&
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
                  !launchButtons[WindowCapture].enabled && ![self validateUserInterfaceItem:captureItem],
              @"capture reentry");
    [self setCapturing:NO];
    NSCAssert(launchButtons[FullScreen].enabled && launchButtons[Area].enabled &&
                  launchButtons[WindowCapture].enabled && [self validateUserInterfaceItem:captureItem],
              @"capture recovery");
    [self loadImage:sample()];
    [ShotArrival smokeWithWindow:self.window image:[photo CGImageForProposedRect:NULL context:nil hints:nil]];
    [self layoutSubtreeIfNeeded];
    [self setCapturing:YES];
    NSCAssert(!captureButton.enabled, @"disabled toolbar capture");
    [self setCapturing:NO];
    NSCAssert(captureButton.enabled, @"toolbar capture recovery");
    [tools[Spacing] performClick:nil];
    NSCAssert(tool == Spacing && !target.hidden, @"Blood tool action did not update the toolbar");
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
    NSMenuItem *copy = [[NSApp.mainMenu itemWithTitle:@"Edit"].submenu itemWithTitle:@"Copy"];
    NSCAssert(copy.action == @selector(copy:) && [copy.keyEquivalent isEqual:@"c"] && !copy.target &&
                  copyButton.action == @selector(performControl:) && copyButton.target == self &&
                  NSMinX(copyButton.frame) > NSMaxX(hint.frame) &&
                  NSMaxY(self.imageRect) < NSMinY(hint.frame) &&
                  NSContainsRect(self.bounds, copyButton.frame),
              @"copy action or footer layout");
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
    NSCAssert([self.offsetLabel isEqual:@"44 px →"], @"wrong offset");
    NSBitmapImageRep *proposal = [NSBitmapImageRep imageRepWithData:self.png];
    NSCAssert(proposal.pixelsWide == box[0] && proposal.pixelsHigh == box[1] &&
                  [proposal colorAtX:250 y:123].redComponent > .95,
              @"the move must include its distance on one source-size image");
    NSCAssert([self.png writeToFile:@"build/move.png" atomically:YES], @"move write failed");
    [self choose:tools[Pin]];
    NSCAssert(!self.showsOriginal, @"pins must appear on the proposed image");
    [self choose:tools[Redact]];
    NSCAssert(self.showsOriginal, @"redaction must target original pixels");
    [self choose:tools[Move]];
    NSBitmapImageRep *result = self.sheet;
    NSCAssert(result.pixelsHigh == 676, @"missing comparison");
    NSCAssert([[result representationUsingType:NSBitmapImageFileTypePNG
                                    properties:@{}] writeToFile:@"build/sheet.png" atomically:YES],
              @"comparison write failed");
    bs_move(box, 8, -23, -10, false);
    NSCAssert([self.offsetLabel isEqual:@"23 px ←  10 px ↑"], @"diagonal offset");
    [self reset];
    NSPoint gapPoint = P(120, 65);
    [self mouseMoved:[self mouseEvent:NSEventTypeMouseMoved atPixel:gapPoint]];
    NSCAssert([self toolShortcut:'s'] && tool == Spacing && pending && !pending.vertical &&
                  pending.length == 21,
              @"S must show the automatic ruler without a mouse move");
    [self.window makeFirstResponder:target];
    NSTextView *input = (NSTextView *)target.currentEditor;
    [input insertText:@"44" replacementRange:input.selectedRange];
    [input doCommandBySelector:@selector(insertNewline:)];
    NSCAssert(target.doubleValue == 44 && self.window.firstResponder == self && pending.target == 44,
              @"Return must apply the gap and give S back to the ruler");
    [self.window makeFirstResponder:target];
    input = (NSTextView *)target.currentEditor;
    [input insertText:@"88" replacementRange:input.selectedRange];
    [input doCommandBySelector:@selector(cancelOperation:)];
    NSCAssert(target.doubleValue == 44 && self.window.firstResponder == self && pending.target == 44,
              @"Escape must cancel the gap edit and return focus to the ruler");
    [self.window makeFirstResponder:target];
    NSCAssert(target.currentEditor == gapEditor && gapEditor,
              @"only the target needs a ruler-aware field editor");
    [gapEditor keyDown:[NSEvent keyEventWithType:NSEventTypeKeyDown
                                              location:NSZeroPoint
                                         modifierFlags:0
                                             timestamp:0
                                          windowNumber:self.window.windowNumber
                                               context:nil
                                            characters:@"s"
                           charactersIgnoringModifiers:@"s"
                                             isARepeat:NO
                                               keyCode:kVK_ANSI_S]];
    NSCAssert(self.window.firstResponder == self && pending.vertical && pending.a.x == gapPoint.x &&
                  pending.target == 44,
              @"S must flip the live ruler at the same pixel");
    NSCAssert([self toolShortcut:'s'] && !pending.vertical && pending.length == 21 && pending.target == 44 &&
                  !marks.count,
              @"the next S must flip back without a new mark");
    [self dragFrom:gapPoint to:gapPoint];
    Mark *gap = marks.lastObject;

    NSCAssert(gap && !gap.vertical && gap.a.x == 112 && gap.b.x > 130 && gap.b.x < 150, @"bad measured gap");
    NSCAssert([[gap dimension:unit] isEqual:@"21 → 44 px"], @"missing target");
    NSCAssert([self toolShortcut:'s'] && pending.vertical && marks.count == 1 && marks.lastObject == gap &&
                  !gap.vertical,
              @"flipping must preserve a pinned ruler");
    [self mouseDown:[self mouseEvent:NSEventTypeLeftMouseDown atPixel:P(457, 95)]];
    [self mouseDragged:[self mouseEvent:NSEventTypeLeftMouseDragged atPixel:P(537, 145)]];
    NSCAssert(pending.vertical && pending.length == 50 && [dimensions.stringValue containsString:@"↕"],
              @"a wider drag must still use the locked vertical axis");
    NSCAssert([self toolShortcut:'s'] && !pending.vertical && pending.length == 80 &&
                  [dimensions.stringValue containsString:@"↔"],
              @"S must flip a drag without a mouse move");
    [self mouseDragged:[self mouseEvent:NSEventTypeLeftMouseDragged atPixel:P(468, 145)]];
    NSCAssert(!pending.vertical && pending.length == 11, @"drag must keep the new horizontal axis");
    NSCAssert([self toolShortcut:'s'] && pending.vertical && pending.length == 50,
              @"flip back while dragging");
    [self mouseUp:[self mouseEvent:NSEventTypeLeftMouseUp atPixel:P(468, 145)]];
    NSCAssert(marks.count == 2 && marks.lastObject.vertical && marks.lastObject.length == 50,
              @"a drag must pin only the last direction");
    [self choose:tools[Spacing]];
    NSCAssert(axis == bloodshot_Axis_Auto && !pending && ![dimensions.stringValue containsString:@"↕"],
              @"the Spacing button must restore auto detection");
    [units performClick:nil];
    NSCAssert([[marks.lastObject dimension:unit] isEqual:@"25 pt"], @"Retina conversion");
    [units performClick:nil];
    [self choose:tools[Pin]];
    [self dragFrom:P(492, 62) to:P(492, 62)];
    NSCAssert(marks.count == 3 && marks.lastObject.number == 1 && !marks.lastObject.text && writer &&
                  !writer.string.length && self.window.firstResponder == writer &&
                  NSContainsRect(self.imageRect, card.frame),
              @"one click must open a blank note beside the pin");
    saveSnapshot(self.window, @"build/pin.png");
    NSData *pinOnly = self.png;
    NSRect emptyNote = card.frame;
    [writer insertText:@"S" replacementRange:writer.selectedRange];
    NSCAssert([draft.text isEqual:@"S"] && NSEqualRects(emptyNote, card.frame),
              @"the first letter must not move the note");
    [self textView:writer doCommandBySelector:@selector(cancelOperation:)];
    NSCAssert(!writer && !card && self.window.firstResponder == self && [pinOnly isEqual:self.png],
              @"Escape must leave only the numbered pin");
    [self dragFrom:P(492, 62) to:P(492, 62)];
    NSCAssert(writer && !writer.string.length, @"an existing numbered pin should reopen with an empty note");
    [writer insertText:@"  \n " replacementRange:writer.selectedRange];
    [self textView:writer doCommandBySelector:@selector(insertNewline:)];
    NSCAssert(!writer && marks.count == 3 && [pinOnly isEqual:self.png],
              @"blank notes must not enter the PNG");
    [self smokePinLabel];
    [self choose:tools[Spacing]];
    NSData *image = self.png;
    NSCAssert([image writeToFile:@"build/spacing.png" atomically:YES], @"spacing write failed");
    NSCAssert(self.hasUnsavedChanges && [self writeImage] && !self.hasUnsavedChanges,
              @"copy did not acknowledge edits");
    NSCAssert(pb.pasteboardItems.count == 1 &&
                  [pb.pasteboardItems.firstObject.types isEqual:@[ NSPasteboardTypePNG ]] &&
                  [[pb dataForType:NSPasteboardTypePNG] isEqual:image] &&
                  ![pb stringForType:NSPasteboardTypeString] && [[NSImage alloc] initWithPasteboard:pb],
              @"copy must write a single readable PNG");
    saveSnapshot(self.window, @"build/editor.png");
    NSPanel *preview = [self previewForImage:self.annotated];
    [preview.contentView layoutSubtreeIfNeeded];
    NSScrollView *imageScroll = preview.contentView.subviews.lastObject;
    NSCAssert(preview.contentView.subviews.count == 1 &&
                  [imageScroll.documentView isKindOfClass:NSImageView.class] &&
                  NSContainsRect(NSInsetRect(imageScroll.documentVisibleRect, -1, -1),
                                 imageScroll.documentView.bounds),
              @"preview clips the sample image");
    NSCAssert(fabs(imageScroll.magnification * box[0] - NSWidth(imageScroll.frame)) < 1,
              @"preview left a gap beside a short, wide image");
    [preview close];
    [self choose:tools[Pin]];
    [self dragFrom:P(850, 150) to:P(850, 150)];
    writer.string = @"";
    [self finishCard:YES];
    NSCAssert(marks.lastObject.number == 2 && !marks.lastObject.text && self.hasUnsavedChanges,
              @"clearing the note must leave the number");
    [self smokePinStyle];
    [self choose:tools[Redact]];
    [self dragFrom:P(20, 150) to:P(320, 270)];
    NSCAssert(self.hasUnsavedChanges, @"the first edit after copy must be protected");
    [self choose:tools[Move]];
    [self dragFrom:P(20, 150) to:P(320, 270)];
    [self dragFrom:P(60, 200) to:P(420, 200)];
    NSBitmapImageRep *plain = [NSBitmapImageRep imageRepWithData:self.png];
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
    [self loadImage:[[NSImage alloc] initWithContentsOfFile:@"build/spacing.png"]];
    NSCAssert(box[0] == 1100 && marks.count == 0 && NSIsEmptyRect(self.source), @"import failed");
    NSCAssert(!self.window.undoManager.canUndo, @"undo crossed captures");
    [self choose:tools[Arrow]];
    [self dragFrom:P(454, 65) to:P(357, 65)];
    [self choose:tools[Frame]];
    [self dragFrom:P(26, 158) to:P(211, 261)];
    NSCAssert(marks.count == 2 && self.png.length > 0, @"annotation export failed");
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
    [self dragFrom:P(920, 60) to:P(920, 60)];
    NSCAssert(marks.lastObject.number == 2 && writer && !marks[marks.count - 2].text,
              @"the next click must dismiss an empty note and add the next number");
    NSUInteger count = marks.count;
    [self dragFrom:P(800, 60) to:P(750, 105)];
    NSCAssert(!writer && marks.count == count && marks[count - 2].number == 1 &&
                  NSEqualPoints(marks[count - 2].a, P(750, 105)),
              @"drag must move the same pin");
    NSData *withPin = self.png;
    // The smoke test runs in one event. Give the next click its own undo group.
    if (self.window.undoManager.groupingLevel)
        [self.window.undoManager endUndoGrouping];
    [self.window.undoManager beginUndoGrouping];
    [self dragFrom:P(1, 1) to:P(1, 1)];
    [self.window.undoManager endUndoGrouping];
    NSRect edgePin = [draft pinBounds:self.imageRect scale:NSWidth(self.imageRect) / box[0]];
    NSCAssert(marks.lastObject.number == 3 && [self.annotated colorAtX:10 y:16].redComponent > .6 &&
                  NSContainsRect(self.imageRect, card.frame) && !NSIntersectsRect(card.frame, edgePin),
              @"edge pin must stay inside the image");
    NSRect edgeNote = card.frame;
    [writer insertText:@"A" replacementRange:writer.selectedRange];
    NSCAssert(NSEqualRects(edgeNote, card.frame), @"the first letter must not move an edge note");
    [self finishCard:NO];
    [self undoEdit];
    NSCAssert([self.png isEqual:withPin], @"undo must remove only the last pin");
    [self.window.undoManager beginUndoGrouping];
    [self dragFrom:P(920, 60) to:P(920, 60)];
    [writer insertText:@"Align here" replacementRange:writer.selectedRange];
    [self textView:writer doCommandBySelector:@selector(insertNewline:)];
    [self.window.undoManager endUndoGrouping];
    NSCAssert(!writer && [marks.lastObject.text isEqual:@"Align here"], @"Return must apply the label");
    [self undoEdit];
    NSCAssert([self.png isEqual:withPin], @"undo must restore the numbered pin");
    [self redo:nil];
    NSCAssert([marks.lastObject.text isEqual:@"Align here"], @"redo must restore the pin label");
    [self undoEdit];
    NSCAssert(self.pixelData && self.hasUnsavedChanges, @"missing ruler cache or edits");
    [self suspend];
    NSCAssert(!pixels && !flow && [self.png isEqual:withPin] && self.hasUnsavedChanges &&
                  self.window.undoManager.canUndo,
              @"closing the editor must release caches but retain pending edits and undo");

    // Observe the actual window close, without ordering a test window on screen.
    __block NSUInteger closes = 0;
    id observer = [NSNotificationCenter.defaultCenter addObserverForName:NSWindowWillCloseNotification
                                                                  object:self.window
                                                                   queue:nil
                                                              usingBlock:^(__unused NSNotification *note) {
                                                                  closes++;
                                                              }];
    // Override only this test process. Never write the user's preference.
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSDictionary *arguments = [defaults volatileDomainForName:NSArgumentDomain];
    [defaults removeVolatileDomainForName:NSArgumentDomain];
    [defaults setVolatileDomain:@{closeOnCopyKey : @NO} forName:NSArgumentDomain];
    [self dragFrom:P(920, 60) to:P(920, 60)];
    NSCAssert(writer && [writer validateMenuItem:copy] && !writer.string.length,
              @"pin copy must be available");
    [writer copy:copy];
    NSCAssert(!writer && closes == 0 && [[pb dataForType:NSPasteboardTypePNG] isEqual:withPin],
              @"copying from a blank note must copy the numbered image");
    [defaults removeVolatileDomainForName:NSArgumentDomain];
    [defaults setVolatileDomain:@{closeOnCopyKey : @YES} forName:NSArgumentDomain];
    [self copyText:@"#F00000" success:@"Copied a color"];
    NSCAssert(closes == 0 && [[pb stringForType:NSPasteboardTypeString] isEqual:@"#F00000"],
              @"text copy closed the editor");
    clipboard = nil;
    [copyButton performClick:nil];
    NSCAssert(closes == 0 && [hint.stringValue containsString:@"Could not copy"],
              @"failed copy closed the editor");
    clipboard = pb;
    [copyButton performClick:nil];
    NSCAssert(closes == 1 && [[pb dataForType:NSPasteboardTypePNG] isEqual:withPin] &&
                  self.window.undoManager.canUndo && [self.png isEqual:withPin],
              @"successful copy must close only the editor and preserve the session");
    [defaults removeVolatileDomainForName:NSArgumentDomain];
    [defaults setVolatileDomain:arguments forName:NSArgumentDomain];
    [NSNotificationCenter.defaultCenter removeObserver:observer];
    [pb releaseGlobally];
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
    NSMenuItem *trayAnimations, *trayLogin;
    NSSwitch *loginSwitch, *closeOnCopySwitch;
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
            @[ [tray itemAtIndex:i], [fileMenu itemAtIndex:i], [editor.captureMenu itemAtIndex:i] ];
        for (NSMenuItem *item in items) {
            item.title = !hotKeys[i] && keyIndex[i]
                             ? [shortcutNames()[i] stringByAppendingString:@" (unavailable)"]
                             : shortcutNames()[i];
            item.keyEquivalent = hotKeys[i] ? [keyChoices()[keyIndex[i]] lowercaseString] : @"";
            item.keyEquivalentModifierMask = menuModifiers(modifiers[modIndex[i]]);
        }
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
- (void)toggleCloseOnCopy:(NSSwitch *)sender {
    [NSUserDefaults.standardUserDefaults setBool:sender.state == NSControlStateValueOn forKey:closeOnCopyKey];
}

- (NSView *)preferenceView:(const Element *)e {
    NSString *label = uiText(e->text);
    bloodshot_Part part = e->action.part;
    switch (part) {
    case bloodshot_Part_Caption: {
        NSTextField *field = [NSTextField labelWithString:label];
        if (e->size == 15) {
            field.font = [NSFont boldSystemFontOfSize:e->size];
            if (@available(macOS 26.0, *))
                field.accessibilityRole = NSAccessibilityHeadingRole;
        } else if (e->size == 12) {
            field.font = [NSFont systemFontOfSize:e->size];
            field.textColor = NSColor.secondaryLabelColor;
        }
        return field;
    }
    case bloodshot_Part_Login:
    case bloodshot_Part_CloseOnCopy:
    case bloodshot_Part_Animations: {
        NSSwitch *toggle = [NSSwitch new];
        toggle.accessibilityLabel = label;
        toggle.target = self;
        if (part == bloodshot_Part_Login) {
            loginSwitch = toggle;
            toggle.action = @selector(toggleLogin:);
        } else if (part == bloodshot_Part_CloseOnCopy) {
            closeOnCopySwitch = toggle;
            toggle.action = @selector(toggleCloseOnCopy:);
            toggle.state = [NSUserDefaults.standardUserDefaults boolForKey:closeOnCopyKey]
                               ? NSControlStateValueOn
                               : NSControlStateValueOff;
        } else {
            animationSwitch = toggle;
            toggle.action = @selector(changeMotion:);
        }
        return toggle;
    }
    case bloodshot_Part_LoginItems:
        return reviewLogin = [NSButton buttonWithTitle:label target:self action:@selector(reviewLoginItems)];
    case bloodshot_Part_Access:
        return reviewScreen = [NSButton buttonWithTitle:label target:self action:@selector(showAccessGuide)];
    case bloodshot_Part_Reveal:
        revealApp = [NSButton buttonWithTitle:label target:self action:@selector(showAppInFinder)];
        revealApp.toolTip = @"Reveal this copy of Bloodshot in Finder";
        return revealApp;
    case bloodshot_Part_LoginHint:
    case bloodshot_Part_ScreenHint:
    case bloodshot_Part_Warning:
    case bloodshot_Part_MotionHint: {
        NSTextField *field = (part == bloodshot_Part_Warning || part == bloodshot_Part_ScreenHint)
                                 ? [NSTextField wrappingLabelWithString:@""]
                                 : [NSTextField labelWithString:@""];
        field.font = [NSFont systemFontOfSize:12];
        field.textColor = NSColor.secondaryLabelColor;
        if (part == bloodshot_Part_LoginHint)
            loginHint = field;
        else if (part == bloodshot_Part_ScreenHint)
            screenHint = field;
        else if (part == bloodshot_Part_Warning)
            warning = field;
        else
            motionHint = field;
        return field;
    }
    case bloodshot_Part_Rule: {
        NSBox *divider = [NSBox new];
        divider.boxType = NSBoxSeparator;
        return divider;
    }
    case bloodshot_Part_Modifiers:
    case bloodshot_Part_Letter: {
        NSUInteger i = e->action.index;
        NSCAssert(i < ShortcutCount, @"Unknown shortcut");
        NSPopUpButton *popup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
        BOOL modifier = part == bloodshot_Part_Modifiers;
        if (modifier)
            mods[i] = popup;
        else
            letters[i] = popup;
        [popup addItemsWithTitles:modifier ? modChoices() : keyChoices()];
        popup.tag = i;
        popup.accessibilityLabel =
            [shortcutNames()[i] stringByAppendingString:modifier ? @" modifiers" : @" key"];
        popup.target = self;
        popup.action = @selector(changeShortcut:);
        return popup;
    }
    case bloodshot_Part_Effect: {
        NSButton *box = [NSButton checkboxWithTitle:label target:self action:@selector(changeMotion:)];
        box.identifier = @[ flyKey, dripsKey, pulseKey, eyeKey, flowKey ][e->action.index];
        [effects addObject:box];
        return box;
    }
    case bloodshot_Part_Speed:
        speed = [NSSegmentedControl segmentedControlWithLabels:@[ @"Slow", @"Normal", @"Fast" ]
                                                  trackingMode:NSSegmentSwitchTrackingSelectOne
                                                        target:self
                                                        action:@selector(changeMotion:)];
        speed.selectedSegmentBezelColor = rgb(0xd81735);
        speed.accessibilityLabel = @"Animation speed";
        return speed;
    case bloodshot_Part_PreviewEye:
        return previewEye = [EyeView new];
    case bloodshot_Part_PreviewMotion:
        previewEffects = [NSButton buttonWithTitle:label target:self action:@selector(previewMotion)];
        previewEffects.image = symbol(@"play.fill", @"Preview animations");
        previewEffects.imagePosition = NSImageLeading;
        previewEffects.bezelColor = rgb(e->background);
        return previewEffects;
    default:
        return nil;
    }
}
- (void)buildSettings {
    bloodshot_Model state = {.width = 460, .height = 637, .settings = true};
    settings = [[NSPanel alloc] initWithContentRect:R(0, 0, state.width, state.height)
                                          styleMask:baseWindowStyle
                                            backing:NSBackingStoreBuffered
                                              defer:NO];
    styleWindow(settings, @"Bloodshot Settings");
    settings.delegate = self;
    settings.releasedWhenClosed = NO;
    settings.contentView.wantsLayer = YES;
    effects = [NSMutableArray array];
    Element nodes[MaxElements];
    NSUInteger count = presentScene(state, nodes);
    for (NSUInteger i = 0; i < count; i++) {
        NSView *view = [self preferenceView:&nodes[i]];
        NSCAssert(view, @"Missing native settings control");
        NSRect rect = nativeRect(nodes[i].bounds);
        rect.origin.y = state.height - NSMaxY(rect);
        view.frame = rect;
        [settings.contentView addSubview:view];
    }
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
    add(fileMenu, @"Preview Image", editor, @selector(preview), @"p");
    add(fileMenu, @"Close", nil, @selector(performClose:), @"w");
    NSMenu *edit = submenu(menu, @"Edit");
    add(edit, @"Undo", nil, @selector(undo:), @"z");
    add(edit, @"Redo", nil, @selector(redo:), @"Z");
    [edit addItem:NSMenuItem.separatorItem];
    add(edit, @"Cut", nil, @selector(cut:), @"x");
    add(edit, @"Copy", nil, @selector(copy:), @"c");
    add(edit, @"Paste", nil, @selector(paste:), @"v");
    add(edit, @"Select All", nil, @selector(selectAll:), @"a");
    NSMenu *tools = submenu(menu, @"Tools");
    for (Tool i = 0; i < ToolCount; i++) {
        NSMenuItem *item = add(tools, uiText(toolInfo(i)->name), editor, @selector(choose:), toolKey(i));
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
    add(tray, @"Copy Image", editor, @selector(copyImage), @"");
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
    NSCAssert(ShortcutCount == 3 && shortcutNames().count == ShortcutCount &&
                  [tray itemWithTitle:@"Copy Image"].action == @selector(copyImage) &&
                  NSMinY(letters[WindowCapture].frame) > NSMaxY(warning.frame),
              @"capture shortcuts and copy");
    NSCAssert(closeOnCopySwitch.target == self && closeOnCopySwitch.action == @selector(toggleCloseOnCopy:) &&
                  closeOnCopySwitch.state ==
                      [NSUserDefaults.standardUserDefaults boolForKey:closeOnCopyKey] &&
                  [[[NSUserDefaults.standardUserDefaults volatileDomainForName:NSRegistrationDomain]
                      objectForKey:closeOnCopyKey] boolValue],
              @"Close Editor After Copy must default on and show the saved setting");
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
    [self refreshShortcuts];
    [self refreshMotion];
    saveSnapshot(settings, @"build/settings.png");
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
        closeOnCopyKey : @YES,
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
            NSCAssert(NSApp.activationPolicy == NSApplicationActivationPolicyAccessory && !statusItem,
                      @"tests must stay out of the Dock and menu bar");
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
        NSString *defaultKey = @(i + 1).stringValue;
        NSString *defaultMods = @"⇧⌘";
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
- (id)windowWillReturnFieldEditor:(NSWindow *)sender toObject:(id)client {
    return sender == window ? [editor fieldEditorFor:client] : nil;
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

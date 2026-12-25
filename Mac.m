#import "Access.h"
#import "Capture.h"
#import "Flow.h"
#import "Icon.h"
#import "Bridge.h"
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
static void label(NSString *s, CGFloat x, CGFloat y, NSFont *f, int c) {
    [s drawAtPoint:P(x, y)
        withAttributes:@{NSFontAttributeName : f, NSForegroundColorAttributeName : rgb(c)}];
}
static void fill(NSRect r, CGFloat radius, int c) {
    [rgb(c) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius] fill];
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

// Synthetic fixtures use the same surface as the real export.
static NSBitmapImageRep *bitmap(int w, int h, void (^paint)(void)) {
    [NSGraphicsContext saveGraphicsState];
    NSBitmapImageRep *rep = (__bridge NSBitmapImageRep *)bs_surface(w, h);
    if (rep)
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

static const NSWindowStyleMask baseWindowStyle =
    NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskFullSizeContentView;

static NSString *const closeOnCopyKey = @"CloseEditorAfterCopy";
static bloodshot_Motion playback(void) {
    return bs_playback();
}
static ShotEffects shotEffects(void) {
    bloodshot_Motion effect = playback();
    return (ShotEffects){effect.fly, effect.drips, effect.scale};
}

@interface EyeView : NSView
- (void)play;
- (void)stop;
@end

static CALayer *playPulse(NSView *view, NSRect rect, CALayer *pulse) {
    bloodshot_Bounds area = bloodRect(rect);
    return (__bridge CALayer *)bs_play_pulse((__bridge bloodshot_NativeView *)view, &area,
                                              (__bridge bloodshot_Layer *)pulse);
}

typedef bloodshot_CaptureMode Shortcut;
enum {
    FullScreen = bloodshot_CaptureMode_FullScreen,
    Area = bloodshot_CaptureMode_Area,
    WindowCapture = bloodshot_CaptureMode_Window,
    ShortcutCount
};
static NSString *shortcutName(Shortcut mode) {
    return (__bridge NSString *)bs_mode_text(mode, NO);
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

static NSString *toolKey(Tool tool) { return (__bridge NSString *)bs_tool_key(tool); }
typedef NSButton SceneButton;

@interface Mark : NSObject <NSCopying>
@property(nonatomic) bloodshot_Shape shape;
@property(copy) NSString *text;
@property NSTextAlignment alignment;
@property(readonly) BOOL vertical;
@property(readonly) CGFloat length;
- (NSString *)dimension:(BOOL)points;
- (NSRect)pinBounds:(NSRect)image scale:(CGFloat)z;
- (NSRect)card:(NSRect)image scale:(CGFloat)z;
- (bloodshot_Annotation)annotation;
@end

#import <objc/runtime.h>

// Read native controls and document state in place. The tests drive the
// actual AppKit responders and Blood handlers, including the undo manager.
static inline bloodshot_NativeView *peer(NSView *view) { return (__bridge bloodshot_NativeView *)view; }
static inline id held(NSView *view, const char *name) { return objc_getAssociatedObject(view, sel_registerName(name)); }
static inline void *valueSlot(NSView *view, const char *name) {
    Ivar ivar = class_getInstanceVariable(view.class, name);
    NSCAssert(ivar, @"missing %s", name);
    return (char *)(__bridge void *)view + ivar_getOffset(ivar);
}
static bloodshot_Session *editorSession(NSView *view) { return valueSlot(view, "_session"); }
static NSView *makeEditor(void) {
    bs_register_views();
    NSCAssert(!blood_last_trap_code(), @"Blood classes: %s", blood_last_trap_msg());
    bloodshot_Bounds frame = {0, 0, 1020, 640};
    NSView *view = (__bridge NSView *)bs_new_editor(&frame);
    NSCAssert(view, @"Blood editor: %s", blood_last_trap_msg());
    return view;
}
static NSArray *captureArguments(bloodshot_CapturePlan plan, NSString *path) {
    return (__bridge NSArray *)bs_capture_arguments(&plan, (__bridge bloodshot_NativeString *)path);
}

@interface CaptureChoice : SceneButton
@property(readonly) NSString *shortcut;
@end

@interface NSView (BloodshotActions) <NSTextViewDelegate, NSTextFieldDelegate, NSUserInterfaceValidations>
- (void)show;
- (void)performControl:(SceneButton *)button;
- (void)choose:(id)sender;
- (void)alignText:(NSSegmentedControl *)sender;
- (void)redo:(id)sender;
- (void)capture:(id)sender;
@end

@implementation NSView (BloodshotTests)
- (void)setBsClipboard:(NSPasteboard *)board {
    objc_setAssociatedObject(self, sel_registerName("bsClipboard"), board, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (CaptureChoice *)launchButton:(Shortcut)mode {
    const char *keys[] = {"bsFullScreen", "bsArea", "bsWindow"};
    return held(self, keys[mode]);
}
- (NSMenu *)captureMenu { return held(self, "bsCaptureMenu"); }
- (NSRect)imageRect { return nativeRect(((bloodshot_Layout *)valueSlot(self, "_layout"))->canvas); }
- (NSRect)source { return nativeRect(editorSession(self)->doc.source); }
- (NSString *)offsetLabel { return (__bridge NSString *)bs_offset(&editorSession(self)->doc); }
- (BOOL)showsOriginal { return bs_original(editorSession(self)); }
- (BOOL)hasUnsavedChanges { return bs_has_changes(peer(self)); }
- (void)buildControls {
    bs_build_controls(peer(self), (__bridge bloodshot_Pasteboard *)NSPasteboard.generalPasteboard);
}
- (void)captureMode:(Shortcut)mode { bs_capture_mode(peer(self), mode); }
- (void)setShortcutHint:(NSString *)shortcut forMode:(Shortcut)mode {
    bs_shortcut_hint(peer(self), (__bridge bloodshot_NativeString *)shortcut, mode);
}
- (void)showLoginOffer:(BOOL)show { bs_show_login_offer(peer(self), show); }
- (void)setCapturing:(BOOL)active { bs_set_capturing(peer(self), active); }
- (void)loadImage:(NSImage *)image {
    bloodshot_Bounds empty = {0};
    bs_editor_load(peer(self), (__bridge bloodshot_Image *)image, &empty);
}
- (void)configureFlow:(BOOL)enabled { bs_configure_flow(peer(self), enabled); }
- (void)stopAnimations { bs_stop_animations(peer(self)); }
- (void)suspend { bs_suspend(peer(self)); }
- (void)editCard:(Mark *)mark { bs_edit_card(peer(self), (__bridge bloodshot_NativeMark *)mark); }
- (void)finishCard:(BOOL)apply { bs_finish_card(peer(self), apply); }
- (NSTextView *)fieldEditorFor:(id)client {
    return (__bridge NSTextView *)bs_field_editor(peer(self), (uintptr_t)(__bridge void *)client);
}
- (BOOL)toolShortcut:(unichar)key { return bs_dispatch_button(peer(self), NULL, key, NO); }
- (void)undoEdit { bs_history(peer(self), NO); }
- (id)pixelData { return (__bridge id)bs_pixel_data(peer(self)); }
- (NSImage *)renderRegion:(bloodshot_Commit)change { return (__bridge NSImage *)bs_editor_region(peer(self), &change); }
- (NSString *)recognizedText:(CGImageRef)ref { return (__bridge NSString *)bs_recognized_text((bloodshot_Raster *)ref); }
- (NSBitmapImageRep *)sheet { return (__bridge NSBitmapImageRep *)bs_editor_sheet(peer(self), YES); }
- (NSBitmapImageRep *)annotated { return (__bridge NSBitmapImageRep *)bs_editor_sheet(peer(self), NO); }
- (NSData *)png { return (__bridge NSData *)bs_png((__bridge bloodshot_Bitmap *)self.annotated); }
- (BOOL)writeImage { return bs_write_image(peer(self)); }
- (void)copyText:(NSString *)text success:(NSString *)message {
    bs_transfer_text(peer(self), (__bridge bloodshot_NativeString *)text, (__bridge bloodshot_NativeString *)message);
}
- (NSPanel *)previewForImage:(NSBitmapImageRep *)rep {
    return (__bridge NSPanel *)bs_preview_panel((__bridge bloodshot_Bitmap *)rep);
}

- (NSImage *)bsPhoto { return held(self, "bsPhoto"); }
- (NSPasteboard *)bsClipboard { return held(self, "bsClipboard"); }
- (NSButton *)bsUnits { return held(self, "bsUnits"); }
- (NSButton *)bsPinStyle { return held(self, "bsPinStyle"); }
- (NSButton *)bsCaptureButton { return held(self, "bsCaptureButton"); }
- (NSButton *)bsUndoButton { return held(self, "bsUndoButton"); }
- (NSButton *)bsCopyButton { return held(self, "bsCopyButton"); }
- (NSButton *)bsSettingsButton { return held(self, "bsSettingsButton"); }
- (NSView *)bsLoginOffer { return held(self, "bsLoginOffer"); }
- (NSView *)bsControls { return held(self, "bsControls"); }
- (NSDictionary<NSNumber *, NSView *> *)bsPeers { return held(self, "bsPeers"); }
- (NSTextField *)bsHint { return held(self, "bsHint"); }
- (NSTextField *)bsDimensions { return held(self, "bsDimensions"); }
- (NSTextField *)bsTarget { return held(self, "bsTarget"); }
- (NSSegmentedControl *)bsTextAlignment { return held(self, "bsTextAlignment"); }
- (NSArray<SceneButton *> *)bsTools { return held(self, "bsTools"); }
- (NSStackView *)bsWelcome { return held(self, "bsWelcome"); }
- (NSStackView *)bsSidebarTitle { return held(self, "bsSidebarTitle"); }
- (BloodFlow *)bsFlow { return held(self, "bsFlow"); }
- (NSTextView *)bsWriter { return held(self, "bsWriter"); }
- (NSTextView *)bsGapEditor { return held(self, "bsGapEditor"); }
- (Mark *)bsDraft { return held(self, "bsDraft"); }
- (Mark *)bsOriginal { return held(self, "bsOriginal"); }
- (Mark *)bsPending { return held(self, "bsPending"); }
- (NSBox *)bsCard { return held(self, "bsCard"); }
- (NSMutableArray<Mark *> *)bsMarks { return held(self, "bsMarks"); }
- (NSObject *)bsPixels { return held(self, "bsPixels"); }

- (NSEvent *)mouseEvent:(NSEventType)kind atPixel:(NSPoint)p {
    NSRect rect = self.imageRect;
    CGFloat z = rect.size.width / (*editorSession(self)).doc.width;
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
- (void)smokePixelLines {
    // Compare both scan directions with the full bitmap previously used for
    // Color and Spacing. Include edge pixels, row padding and transparency.
    NSBitmapImageRep *source = bitmap(73, 41, ^{
        for (int y = 0; y < 41; ++y)
            for (int x = 0; x < 73; ++x) {
                [[NSColor colorWithSRGBRed:x / 72. green:y / 40. blue:.5 alpha:((x + y) % 7) / 6.] setFill];
                NSRectFill(R(x, y, 1, 1));
            }
    });
    for (NSColorSpace *space in @[ NSColorSpace.sRGBColorSpace, NSColorSpace.displayP3ColorSpace ]) {
        NSBitmapImageRep *rep = [source bitmapImageRepByRetaggingWithColorSpace:space];
        NSData *bytes = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        NSImage *img = [[NSImage alloc] initWithData:bytes];
        NSBitmapImageRep *reference = bitmap(73, 41, ^{
            [img drawInRect:R(0, 0, 73, 41) fromRect:NSZeroRect operation:NSCompositingOperationCopy
                   fraction:1 respectFlipped:YES hints:nil];
        });
        bloodshot_PixelCache *lines = bs_pixel_cache((__bridge bloodshot_Image *)img);
        NSCAssert(lines && reference, @"missing color samples");
        NSCAssert(!bs_sample_row(lines, -1) && !bs_sample_row(lines, 41) && !bs_sample_column(lines, 73, 0, 41).bytes &&
                      !bs_color(NULL, 0), @"invalid pixel sample");
        NSBitmapImageRep *sample = (__bridge NSBitmapImageRep *)bs_sample_row(lines, 26);
        NSColor *color = [[reference colorAtX:51 y:26] colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
        NSString *expected = [NSString stringWithFormat:@"#%02lX%02lX%02lX", lround(color.redComponent * 255),
                              lround(color.greenComponent * 255), lround(color.blueComponent * 255)];
        NSString *hex = (__bridge NSString *)bs_color((__bridge bloodshot_Bitmap *)sample, 51);
        NSCAssert([hex isEqual:expected], @"sample %@ differs from %@ in %@", hex, expected, space);
        for (int y = 0; y < 41; ++y) {
            NSBitmapImageRep *row = (__bridge NSBitmapImageRep *)bs_sample_row(lines, y);
            NSCAssert(!memcmp(row.bitmapData, reference.bitmapData + y * reference.bytesPerRow, 73 * 4),
                      @"row %d differs in %@", y, space);
        }
        for (int x = 0; x < 73; ++x) {
            // Sample both clipped edges and then expand the same stripe to its full height.
            for (int center = 0; center <= 40; center += 20) {
                bloodshot_PixelColumn band = bs_sample_column(lines, x, center, 4);
                for (int y = MAX(0, center - 3); y < MIN(41, center + 4); y++)
                    NSCAssert(!memcmp(band.bytes + y * band.stride,
                                      reference.bitmapData + y * reference.bytesPerRow + x * 4, 4),
                              @"clipped column %d row %d differs in %@", x, y, space);
            }
            bloodshot_PixelColumn column = bs_sample_column(lines, x, 0, 41);
            for (int y = 0; y < 41; ++y)
                NSCAssert(!memcmp(column.bytes + y * column.stride,
                                  reference.bitmapData + y * reference.bytesPerRow + x * 4, 4),
                          @"column %d row %d differs in %@", x, y, space);
        }
    }
}
- (void)smokePinLabel {
    NSPoint anchor = P(850, 150);
    [self dragFrom:anchor to:anchor];
    NSData *numbered = self.png;
    NSCAssert(self.bsWriter && !self.bsWriter.string.length && self.window.firstResponder == self.bsWriter &&
                  self.bsMarks.lastObject.shape.number == 2,
              @"a new pin must be ready for an optional note");
    [self.bsWriter insertText:@"Round this" replacementRange:self.bsWriter.selectedRange];
    NSSize initialSize = self.bounds.size;
    NSTextView *active = self.bsWriter;
    NSDictionary *mounted = self.bsPeers.copy;
    NSRange selection = NSMakeRange(1, 4);
    self.bsWriter.selectedRange = selection;
    for (NSValue *size in @[ [NSValue valueWithSize:self.window.contentMinSize], [NSValue valueWithSize:initialSize] ]) {
        [self.window setContentSize:size.sizeValue];
        [self layoutSubtreeIfNeeded];
        NSCAssert(self.bsWriter == active && self.window.firstResponder == self.bsWriter &&
                      NSEqualRanges(selection, self.bsWriter.selectedRange) && [self.bsWriter.string isEqual:@"Round this"] &&
                      [self.bsPeers isEqual:mounted] && NSContainsRect(self.imageRect, self.bsCard.frame),
                  @"resizing the editor must preserve the pin draft, selection and native controls");
    }
    [self textView:self.bsWriter doCommandBySelector:@selector(insertNewline:)];
    NSData *noted = self.png;
    NSCAssert(!self.bsWriter && !self.bsCard && self.bsMarks.count == 4 && [self.bsMarks.lastObject.text isEqual:@"Round this"] &&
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
    CGFloat z = NSWidth(image) / (*editorSession(self)).doc.width;
    NSRect label = [self.bsMarks.lastObject card:image scale:z];
    NSPoint center =
        P(round((NSMidX(label) - NSMinX(image)) / z), round((NSMidY(label) - NSMinY(image)) / z));
    NSPoint destination = P(955, 108);
    [self dragFrom:center to:destination];
    Mark *pin = self.bsMarks.lastObject;
    NSCAssert(self.bsMarks.count == 4 && NSEqualPoints(nativePoint(pin.shape.a), anchor) &&
                  !NSEqualPoints(nativePoint(pin.shape.label), NSZeroPoint),
              @"dragging a label must leave its anchor in place");
    [self dragFrom:destination to:destination];
    NSCAssert(self.bsWriter && self.bsWriter.selectedRange.length == self.bsWriter.string.length, @"click label to replace");
    [self.bsWriter insertText:@"Match this radius" replacementRange:self.bsWriter.selectedRange];
    NSCAssert(NSContainsRect(image, self.bsCard.frame) && [self.bsDraft.text isEqual:@"Match this radius"],
              @"live pin editor must follow the label");
    [self finishCard:YES];
    pin = self.bsMarks.lastObject;
    NSCAssert([pin.text isEqual:@"Match this radius"] && NSEqualPoints(nativePoint(pin.shape.a), anchor) && pin.shape.number == 2,
              @"replacement changed the pin identity");
    [self dragFrom:anchor to:P(1098, 2)];
    label = [self.bsMarks.lastObject card:image scale:z];
    NSCAssert(NSContainsRect(image, label) && NSMaxX(label) < NSMinX([self.bsMarks.lastObject pinBounds:image scale:z]) &&
                  [self.bsMarks.lastObject.text isEqual:pin.text],
              @"edge pin must keep the label on the image");
    [self dragFrom:P(1098, 2) to:anchor];
    [self dragFrom:destination to:destination];
    [self.bsWriter insertText:@"Discard" replacementRange:self.bsWriter.selectedRange];
    [self finishCard:NO];
    NSCAssert([self.bsMarks.lastObject.text isEqual:pin.text] && NSEqualPoints(nativePoint(self.bsMarks.lastObject.shape.a), anchor),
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
    [self choose:self.bsTools[Move]];
    [self keyDown:pressP(NO)];
    [self keyDown:pressP(YES)];
    NSCAssert((*editorSession(self)).tool == Pin && !(*editorSession(self)).dot_pins && !self.bsPinStyle.hidden && self.bsPinStyle.state == NSControlStateValueOn,
              @"P must start with numbers and ignore key repeat");
    NSData *numbered = self.png;
    [self keyDown:pressP(NO)];
    NSCAssert((*editorSession(self)).dot_pins && self.bsPinStyle.state == NSControlStateValueOff && [self.png isEqual:numbered],
              @"a second P must switch only future pins to dots");
    [self dragFrom:P(310, 65) to:P(310, 65)];
    [self.bsWriter keyDown:pressP(NO)];
    NSCAssert((*editorSession(self)).dot_pins && [self.bsWriter.string isEqual:@"p"] && self.bsPinStyle.hidden, @"P in a note must type text");
    [self textView:self.bsWriter doCommandBySelector:@selector(insertNewline:)];
    NSCAssert(self.bsMarks.lastObject.shape.number == 0 && [self.bsMarks.lastObject.text isEqual:@"p"],
              @"a note must not turn a dot into a numbered pin");
    saveSnapshot(self.window, @"build/pin-styles.png");
    NSData *withDot = self.png;
    [self.bsPinStyle performClick:nil];
    NSCAssert(!(*editorSession(self)).dot_pins && self.bsPinStyle.state == NSControlStateValueOn && [self.png isEqual:withDot],
              @"the toolbar must switch back to numbers without changing the image");
    [self dragFrom:P(630, 210) to:P(630, 210)];
    [self finishCard:YES];
    NSCAssert(self.bsMarks.lastObject.shape.number == 3, @"a dot must not consume a number");
}
- (void)smoke {
    bloodshot_Visibility hidden = {0};
    NSString *path = @"temporary folder/capture.png";
    NSArray *full = captureArguments(bs_capture(FullScreen, &hidden), path);
    NSArray *area = captureArguments(bs_capture(Area, &hidden), path);
    NSArray *window = captureArguments(bs_capture(WindowCapture, &hidden), path);
    NSCAssert(([full isEqual:@[ @"-m", @"-x", path ]] && [area isEqual:@[ @"-i", @"-x", path ]] &&
                  [window isEqual:@[ @"-i", @"-W", @"-x", path ]]),
              @"capture modes");
    NSCAssert([NSImage imageNamed:@"Status"] && [NSBundle.mainBundle imageForResource:@"Bloodshot.icns"],
              @"missing icon resources");
    NSButton *status = [NSButton new];
    bs_status_button((__bridge bloodshot_NativeView *)status);
    NSCAssert(status.image.template && [status.accessibilityLabel isEqual:@"Bloodshot"] &&
                  [status.toolTip isEqual:@"Bloodshot"] && self.window.titleVisibility == NSWindowTitleHidden,
              @"status button or window title");
    NSCAssert(!self.bsPhoto && !self.bsWelcome.hidden && !self.bsTools.count, @"normal launch must not load a sample");
    NSPasteboard *pb = [NSPasteboard pasteboardWithUniqueName];
    self.bsClipboard = pb;
    [pb setString:@"Previous clipboard item" forType:NSPasteboardTypeString];
    NSInteger initialChange = pb.changeCount;
    NSCAssert(![self writeImage] && !bs_copy_text((__bridge bloodshot_Pasteboard *)pb,
                  (__bridge bloodshot_NativeString *)@"") && pb.changeCount == initialChange &&
                  [[pb stringForType:NSPasteboardTypeString] isEqual:@"Previous clipboard item"],
              @"an empty editor must leave the clipboard alone");
    [self showLoginOffer:YES];
    for (Shortcut i = FullScreen; i <= WindowCapture; i++)
        [self setShortcutHint:[NSString stringWithFormat:@"⇧⌘%ld", (long)i + 1] forMode:i];
    saveSnapshot(self.window, @"build/welcome.png");
    NSSize initialSize = self.bounds.size;
    [self.window setContentSize:self.window.contentMinSize];
    [self layoutSubtreeIfNeeded];
    NSCAssert(NSContainsRect(self.bounds, self.bsWelcome.frame) &&
                  NSMaxY(self.bsWelcome.frame) < NSMinY(self.bsLoginOffer.frame) &&
                  fabs(NSMidX(self.bsWelcome.frame) - NSMidX(self.bounds)) < 1,
              @"start screen clipped or off center");
    for (Shortcut i = FullScreen; i <= WindowCapture; i++) {
        CaptureChoice *button = [self launchButton:i];
        NSRect rect = [self convertRect:button.bounds fromView:button];
        NSCAssert(NSContainsRect(self.bounds, rect) && NSMinY(rect) > NSMaxY(self.bsWelcome.frame) &&
                      NSMaxY(rect) < NSMinY(self.bsLoginOffer.frame),
                  @"%@ outside welcome %@: %@", shortcutName(i), NSStringFromRect(self.bsWelcome.frame),
                  NSStringFromRect(rect));
        NSCAssert(button.tag == i && button.action == @selector(performControl:) && button.target == self &&
                      button.image && [button.shortcut containsString:@(i + 1).stringValue],
                  @"missing capture action for %@", shortcutName(i));
        NSCAssert([self.captureMenu itemAtIndex:i].tag == i, @"editor menu action mismatch");
    }
    [self setShortcutHint:@"" forMode:FullScreen];
    NSCAssert(![self launchButton:FullScreen].shortcut.length, @"disabled shortcut still visible");
    NSCAssert(NSEqualSizes(self.bounds.size, self.window.frame.size) &&
                  self.window.titlebarAppearsTransparent && !self.window.toolbar,
              @"the canvas must reach the top edge of the window");
    NSMenuItem *captureItem = [[NSApp.mainMenu itemWithTitle:@"File"].submenu itemAtIndex:Area];
    [self setCapturing:YES];
    NSCAssert(![self launchButton:FullScreen].enabled && ![self launchButton:Area].enabled &&
                  ![self launchButton:WindowCapture].enabled && ![self validateUserInterfaceItem:captureItem],
              @"capture reentry");
    [self setCapturing:NO];
    NSCAssert([self launchButton:FullScreen].enabled && [self launchButton:Area].enabled &&
                  [self launchButton:WindowCapture].enabled && [self validateUserInterfaceItem:captureItem],
              @"capture recovery");
    [self smokePixelLines];
    [self loadImage:sample()];
    smokeArrival(self.window, [self.bsPhoto CGImageForProposedRect:NULL context:nil hints:nil]);
    CALayer *border = [CALayer layer];
    bloodshot_Bounds borderFrame = bloodRect(self.imageRect);
    bs_pulse((__bridge bloodshot_Layer *)border, &borderFrame, .7);
    CAKeyframeAnimation *beat = (CAKeyframeAnimation *)[border animationForKey:@"capture"];
    NSCAssert(NSEqualRects(border.frame, NSInsetRect(self.imageRect, -4, -4)) &&
                  border.opacity == 0 && border.borderWidth == 2 && [beat.keyPath isEqual:@"opacity"] &&
                  beat.values.count == 5 && beat.keyTimes.count == 5 && fabs(beat.duration - .455) < .001,
              @"capture pulse must fit the image and use the selected speed");
    [self layoutSubtreeIfNeeded];
    [self setCapturing:YES];
    NSCAssert(!self.bsCaptureButton.enabled, @"disabled toolbar capture");
    [self setCapturing:NO];
    NSCAssert(self.bsCaptureButton.enabled, @"toolbar capture recovery");
    [self.bsTools[Spacing] performClick:nil];
    NSCAssert((*editorSession(self)).tool == Spacing && !self.bsTarget.hidden, @"Blood tool action did not update the toolbar");
    NSCAssert(self.bsTarget.delegate == self && [self.bsTarget.placeholderString isEqual:@"Target gap"] &&
                  self.bsTarget.bezelStyle == NSTextFieldRoundedBezel && [self.bsTools[Spacing].toolTip hasSuffix:@"(S)"] &&
                  self.bsTools[Spacing].image.template && [self.bsCopyButton.accessibilityLabel isEqual:@"Copy"] &&
                  self.bsCopyButton.layer.cornerRadius > 0, @"native editor controls lost the scene style");
    const NSTextAlignment alignments[] = {NSTextAlignmentLeft, NSTextAlignmentCenter, NSTextAlignmentRight};
    NSCAssert(self.bsTextAlignment.segmentCount == 3 && self.bsTextAlignment.target == self &&
                  self.bsTextAlignment.action == @selector(alignText:), @"text alignment action");
    for (NSInteger i = 0; i < self.bsTextAlignment.segmentCount; i++)
        NSCAssert([self.bsTextAlignment tagForSegment:i] == alignments[i] &&
                      [self.bsTextAlignment toolTipForSegment:i].length && [self.bsTextAlignment imageForSegment:i],
                  @"text alignment choice %ld", (long)i);
    NSButton *zoom = [self.window standardWindowButton:NSWindowZoomButton];
    NSRect zoomFrame = [self convertRect:zoom.bounds fromView:zoom];
    NSCAssert(zoom && NSMaxY(zoomFrame) < NSMinY(self.bsSidebarTitle.frame) &&
                  NSMaxX(self.bsDimensions.frame) < NSMinX(self.bsTarget.frame) &&
                  NSMaxX(self.bsUnits.frame) < NSMinX(self.bsUndoButton.frame),
              @"window buttons or image controls overlap");
    NSCAssert(self.bsWelcome.hidden && self.bsLoginOffer.hidden && self.bsSettingsButton.hidden && !self.bsControls.hidden &&
                  NSMinX(self.bsSidebarTitle.frame) >= 0 && NSMaxX(self.bsSidebarTitle.frame) < 140 &&
                  NSMaxY(self.bsSidebarTitle.frame) < NSMinY(self.bsTools.firstObject.frame) &&
                  NSMaxY(self.bsTools.lastObject.frame) < NSHeight(self.bounds) - 59,
              @"sidebar overlaps other controls at minimum size");
    NSMenuItem *copy = [[NSApp.mainMenu itemWithTitle:@"Edit"].submenu itemWithTitle:@"Copy"];
    NSCAssert(copy.action == @selector(copy:) && [copy.keyEquivalent isEqual:@"c"] && !copy.target &&
                  self.bsCopyButton.action == @selector(performControl:) && self.bsCopyButton.target == self &&
                  NSMinX(self.bsCopyButton.frame) > NSMaxX(self.bsHint.frame) &&
                  NSMaxY(self.imageRect) < NSMinY(self.bsHint.frame) &&
                  NSContainsRect(self.bounds, self.bsCopyButton.frame),
              @"copy action or footer layout");
    [self dragFrom:P(300, 50) to:P(385, 50)];
    NSCAssert(self.bsUndoButton.enabled && self.bsMarks.count == 1, @"image drag did not create an edit");
    [self undoEdit];
    NSCAssert(!self.bsUndoButton.enabled && !self.bsMarks.count, @"undo stayed active after the last edit");
    [self redo:nil];
    NSCAssert(self.bsUndoButton.enabled && self.bsMarks.count == 1, @"redo failed to restore the edit");
    [self undoEdit];
    [self.window setContentSize:initialSize];
    [self layoutSubtreeIfNeeded];
    [self choose:self.bsTools[Move]];
    [self dragFrom:P(124, 22) to:P(124, 22)];
    NSCAssert(!self.bsUndoButton.enabled && !self.hasUnsavedChanges && self.window.undoManager.canRedo,
              @"a click with Move must preserve the undo and redo stacks");
    [self dragFrom:P(124, 22) to:P(360, 108)];
    NSCAssert(NSEqualRects(self.source, R(124, 22, 236, 86)), @"move selection missed the source");
    bloodshot_Commit read = {.edit = bloodshot_Edit_Recognize, .area = {500, 0, 600, 130}};
    NSImage *crop = [self renderRegion:read];
    NSString *recognized = [self recognizedText:[crop CGImageForProposedRect:NULL context:nil hints:nil]];
    if (![recognized localizedCaseInsensitiveContainsString:@"Library"]) {
        NSLog(@"OCR failed: %@", recognized);
        exit(1);
    }
    [self dragFrom:P(150, 55) to:P(194, 55)];
    NSCAssert([self.offsetLabel isEqual:@"44 px →"], @"wrong offset");
    NSBitmapImageRep *proposal = [NSBitmapImageRep imageRepWithData:self.png];
    NSCAssert(proposal.pixelsWide == (*editorSession(self)).doc.width && proposal.pixelsHigh == (*editorSession(self)).doc.height &&
                  [proposal colorAtX:250 y:123].redComponent > .95,
              @"the move must include its distance on one source-size image");
    NSCAssert([self.png writeToFile:@"build/move.png" atomically:YES], @"move write failed");
    [self choose:self.bsTools[Pin]];
    NSCAssert(!self.showsOriginal, @"pins must appear on the proposed image");
    [self choose:self.bsTools[Redact]];
    NSCAssert(self.showsOriginal, @"redaction must target original pixels");
    [self choose:self.bsTools[Move]];
    __block NSBitmapImageRep *result;
    bitmap(16, 16, ^{
        NSGraphicsContext *outside = NSGraphicsContext.currentContext;
        result = self.sheet;
        NSCAssert(outside && outside == NSGraphicsContext.currentContext,
                  @"an export must restore the previous drawing context");
    });
    NSCAssert(result.pixelsHigh == 676, @"missing comparison");
    NSCAssert([[result representationUsingType:NSBitmapImageFileTypePNG
                                    properties:@{}] writeToFile:@"build/sheet.png" atomically:YES],
              @"comparison write failed");
    (*editorSession(self)).doc.offset = (bloodshot_Point){-23, -10};
    NSCAssert([self.offsetLabel isEqual:@"23 px ←  10 px ↑"], @"diagonal offset");
    (*editorSession(self)).doc = (bloodshot_Document){.width = (*editorSession(self)).doc.width, .height = (*editorSession(self)).doc.height};
    NSPoint gapPoint = P(120, 65);
    [self mouseMoved:[self mouseEvent:NSEventTypeMouseMoved atPixel:gapPoint]];
    NSCAssert([self toolShortcut:'s'] && (*editorSession(self)).tool == Spacing && self.bsPending && !self.bsPending.vertical &&
                  self.bsPending.length == 21,
              @"S must show the automatic ruler without a mouse move");
    [self.window makeFirstResponder:self.bsTarget];
    NSTextView *input = (NSTextView *)self.bsTarget.currentEditor;
    [input insertText:@"44" replacementRange:input.selectedRange];
    [input doCommandBySelector:@selector(insertNewline:)];
    NSCAssert(self.bsTarget.doubleValue == 44 && self.window.firstResponder == self && self.bsPending.shape.target == 44,
              @"Return must apply the gap and give S back to the ruler");
    [self.window makeFirstResponder:self.bsTarget];
    input = (NSTextView *)self.bsTarget.currentEditor;
    [input insertText:@"88" replacementRange:input.selectedRange];
    [input doCommandBySelector:@selector(cancelOperation:)];
    NSCAssert(self.bsTarget.doubleValue == 44 && self.window.firstResponder == self && self.bsPending.shape.target == 44,
              @"Escape must cancel the gap edit and return focus to the ruler");
    [self mouseMoved:[self mouseEvent:NSEventTypeMouseMoved atPixel:P(120, -40)]];
    NSCAssert(!self.bsPending && (*editorSession(self)).axis == bloodshot_Axis_Auto, @"leaving the image must hide the live gap");
    [self.window makeFirstResponder:self.bsTarget];
    NSCAssert(self.bsTarget.currentEditor == self.bsGapEditor && self.bsGapEditor,
              @"only the target needs a ruler-aware field editor");
    [self.bsGapEditor keyDown:[NSEvent keyEventWithType:NSEventTypeKeyDown
                                              location:NSZeroPoint
                                         modifierFlags:0
                                             timestamp:0
                                          windowNumber:self.window.windowNumber
                                               context:nil
                                            characters:@"s"
                           charactersIgnoringModifiers:@"s"
                                             isARepeat:NO
                                               keyCode:kVK_ANSI_S]];
    NSCAssert(self.window.firstResponder == self && self.bsPending.vertical && self.bsPending.shape.a.x == gapPoint.x &&
                  self.bsPending.shape.target == 44,
              @"S must flip the live ruler at the same pixel");
    [self mouseMoved:[self mouseEvent:NSEventTypeMouseMoved atPixel:gapPoint]];
    NSCAssert(self.bsPending.vertical, @"returning from Target gap must preserve the new axis");
    NSCAssert([self toolShortcut:'s'] && !self.bsPending.vertical && self.bsPending.length == 21 && self.bsPending.shape.target == 44 &&
                  !self.bsMarks.count,
              @"the next S must flip back without a new mark");
    [self dragFrom:gapPoint to:gapPoint];
    Mark *gap = self.bsMarks.lastObject;

    NSCAssert(gap && !gap.vertical && gap.shape.a.x == 112 && gap.shape.b.x > 130 && gap.shape.b.x < 150, @"bad measured gap");
    NSCAssert([[gap dimension:(*editorSession(self)).points] isEqual:@"21 → 44 px"], @"missing target");
    bloodshot_Shape measured = gap.shape;
    NSAlert *prompt = [NSAlert new];
    NSTextField *inputGap = (__bridge NSTextField *)bs_gap_alert((__bridge bloodshot_Alert *)prompt, &measured, true);
    NSCAssert(inputGap && inputGap == prompt.accessoryView && inputGap == prompt.window.initialFirstResponder &&
                  [inputGap.stringValue isEqual:@"22"] && [prompt.buttons.firstObject.title isEqual:@"Apply"] &&
                  [prompt.informativeText isEqual:@"Measured 10.5 pt. Leave blank for measurement only."],
              @"gap editing must use the current units and show only the measured distance");
    for (int quitting = 0; quitting < 2; ++quitting) {
        NSAlert *confirm = [NSAlert new];
        bs_discard_alert((__bridge bloodshot_Alert *)confirm, quitting);
        NSCAssert(confirm.buttons.count == 2 && [confirm.buttons.firstObject.title isEqual:@"Keep Editing"] &&
                      [confirm.buttons.lastObject.title isEqual:quitting ? @"Discard and Quit" : @"Replace"],
                  @"the default button must keep unsaved work");
    }
    NSCAssert([self toolShortcut:'s'] && self.bsPending.vertical && self.bsMarks.count == 1 && self.bsMarks.lastObject == gap &&
                  !gap.vertical,
              @"flipping must preserve a pinned ruler");
    [self mouseDown:[self mouseEvent:NSEventTypeLeftMouseDown atPixel:P(457, 95)]];
    [self mouseDragged:[self mouseEvent:NSEventTypeLeftMouseDragged atPixel:P(537, 145)]];
    NSCAssert(self.bsPending.vertical && self.bsPending.length == 50 && [self.bsDimensions.stringValue containsString:@"↕"],
              @"a wider drag must still use the locked vertical axis");
    NSCAssert([self toolShortcut:'s'] && !self.bsPending.vertical && self.bsPending.length == 80 &&
                  [self.bsDimensions.stringValue containsString:@"↔"],
              @"S must flip a drag without a mouse move");
    [self mouseDragged:[self mouseEvent:NSEventTypeLeftMouseDragged atPixel:P(468, 145)]];
    NSCAssert(!self.bsPending.vertical && self.bsPending.length == 11, @"drag must keep the new horizontal axis");
    NSCAssert([self toolShortcut:'s'] && self.bsPending.vertical && self.bsPending.length == 50,
              @"flip back while dragging");
    [self mouseUp:[self mouseEvent:NSEventTypeLeftMouseUp atPixel:P(468, 145)]];
    NSCAssert(self.bsMarks.count == 2 && self.bsMarks.lastObject.vertical && self.bsMarks.lastObject.length == 50,
              @"a drag must pin only the last direction");
    [self choose:self.bsTools[Spacing]];
    NSCAssert((*editorSession(self)).axis == bloodshot_Axis_Auto && !self.bsPending && ![self.bsDimensions.stringValue containsString:@"↕"],
              @"the Spacing button must restore auto detection");
    NSCAssert([self writeImage] && !self.hasUnsavedChanges, @"copy must acknowledge the measured gaps");
    [self.bsUnits performClick:nil];
    NSCAssert(self.hasUnsavedChanges && [[self.bsMarks.lastObject dimension:(*editorSession(self)).points] isEqual:@"25 pt"],
              @"switching units changes the exported gap labels");
    [self.bsUnits performClick:nil];
    [self choose:self.bsTools[Pin]];
    [self dragFrom:P(492, 62) to:P(492, 62)];
    NSCAssert(self.bsMarks.count == 3 && self.bsMarks.lastObject.shape.number == 1 && !self.bsMarks.lastObject.text && self.bsWriter &&
                  !self.bsWriter.string.length && self.window.firstResponder == self.bsWriter &&
                  NSContainsRect(self.imageRect, self.bsCard.frame),
              @"one click must open a blank note beside the pin");
    saveSnapshot(self.window, @"build/pin.png");
    NSData *pinOnly = self.png;
    NSRect emptyNote = self.bsCard.frame;
    [self.bsWriter insertText:@"S" replacementRange:self.bsWriter.selectedRange];
    NSCAssert([self.bsDraft.text isEqual:@"S"] && NSEqualRects(emptyNote, self.bsCard.frame) && [pinOnly isEqual:self.png],
              @"the first letter must not move the note or change the committed image");
    [self textView:self.bsWriter doCommandBySelector:@selector(cancelOperation:)];
    NSCAssert(!self.bsWriter && !self.bsCard && self.window.firstResponder == self && [pinOnly isEqual:self.png],
              @"Escape must leave only the numbered pin");
    [self dragFrom:P(492, 62) to:P(492, 62)];
    NSCAssert(self.bsWriter && !self.bsWriter.string.length, @"an existing numbered pin should reopen with an empty note");
    [self.bsWriter insertText:@"  \n " replacementRange:self.bsWriter.selectedRange];
    [self textView:self.bsWriter doCommandBySelector:@selector(insertNewline:)];
    NSCAssert(!self.bsWriter && self.bsMarks.count == 3 && [pinOnly isEqual:self.png],
              @"blank notes must not enter the PNG");
    [self smokePinLabel];
    [self choose:self.bsTools[Spacing]];
    NSData *image = self.png;
    NSURL *file = [NSURL fileURLWithPath:@"build/spacing.png"];
    bloodshot_Session testSave = (*editorSession(self));
    NSCAssert(!bs_save_image(&testSave, (__bridge bloodshot_Encoded *)image, NULL) && !testSave.exported,
              @"a cancelled save must keep the document dirty");
    NSCAssert(bs_save_image(&testSave, (__bridge bloodshot_Encoded *)image, (__bridge bloodshot_Destination *)file) &&
                  testSave.exported && [[NSData dataWithContentsOfURL:file] isEqual:image], @"spacing write failed");
    NSCAssert(self.hasUnsavedChanges && [self writeImage] && !self.hasUnsavedChanges,
              @"copy did not acknowledge edits");
    bloodshot_Session noGap = (*editorSession(self));
    bs_units_changed(&noGap, (__bridge bloodshot_MarkList *)@[ self.bsMarks.lastObject ]);
    NSCAssert(noGap.exported, @"a pin without any gaps has no units to change");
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
    NSCAssert(fabs(imageScroll.magnification * (*editorSession(self)).doc.width - NSWidth(imageScroll.frame)) < 1,
              @"preview left a gap beside a short, wide image");
    [preview close];
    [self choose:self.bsTools[Pin]];
    [self dragFrom:P(850, 150) to:P(850, 150)];
    self.bsWriter.string = @"";
    [self finishCard:YES];
    NSCAssert(self.bsMarks.lastObject.shape.number == 2 && !self.bsMarks.lastObject.text && self.hasUnsavedChanges,
              @"clearing the note must leave the number");
    [self smokePinStyle];
    bloodshot_Commit invalidCover = {.edit = bloodshot_Edit_Cover, .area = {0, 0, 100, 100}};
    NSCAssert(![self renderRegion:invalidCover], @"a failed cover must discard the unredacted bitmap");
    invalidCover.area = (bloodshot_Bounds){0, 0, (*editorSession(self)).doc.width, (*editorSession(self)).doc.height};
    invalidCover.mask = (bloodshot_Bounds){(*editorSession(self)).doc.width, 0, 20, 20};
    NSCAssert(![self renderRegion:invalidCover], @"a cover outside the photo must fail");
    [self choose:self.bsTools[Redact]];
    NSInteger beforeCover = pb.changeCount;
    [self mouseDown:[self mouseEvent:NSEventTypeLeftMouseDown atPixel:P(20, 150)]];
    [self mouseDragged:[self mouseEvent:NSEventTypeLeftMouseDragged atPixel:P(320, 270)]];
    NSCAssert(!self.bsCopyButton.enabled && ![self validateUserInterfaceItem:copy] &&
                  !self.annotated && !self.sheet && ![self writeImage] && pb.changeCount == beforeCover,
              @"a redaction preview must never expose the original on the clipboard or in an export");
    [self mouseUp:[self mouseEvent:NSEventTypeLeftMouseUp atPixel:P(320, 270)]];
    NSCAssert(self.hasUnsavedChanges, @"the first edit after copy must be protected");
    NSCAssert(self.bsCopyButton.enabled && [self validateUserInterfaceItem:copy] && [self writeImage],
              @"copy must resume after applying a redaction");
    NSBitmapImageRep *covered = [NSBitmapImageRep imageRepWithData:[pb dataForType:NSPasteboardTypePNG]];
    NSCAssert(covered && [covered colorAtX:125 y:210].redComponent < .01, @"the copied cover leaked");
    [self dragFrom:P(150, 100) to:P(150, 100)];
    NSCAssert(self.bsCopyButton.enabled && !self.hasUnsavedChanges, @"an empty cover must restore Copy without an edit");
    [self choose:self.bsTools[Move]];
    [self dragFrom:P(20, 150) to:P(320, 270)];
    [self dragFrom:P(60, 200) to:P(420, 200)];
    NSBitmapImageRep *plain = [NSBitmapImageRep imageRepWithData:self.png];
    NSCAssert([plain colorAtX:450 y:210].redComponent < .01, @"moved redaction leaked");
    NSBitmapImageRep *both = self.sheet;
    NSCAssert([both colorAtX:125 y:248].redComponent < .01 && [both colorAtX:462 y:620].redComponent < .01,
              @"comparison leaked");
    [self choose:self.bsTools[Crop]];
    [self dragFrom:P(40, 40) to:P(220, 120)];
    NSCAssert((*editorSession(self)).doc.width == 180 && (*editorSession(self)).doc.height == 80 && self.bsMarks.count == 0, @"bad crop");
    [self undoEdit];
    NSCAssert((*editorSession(self)).doc.width == 1100, @"undo failed");
    [self.window.undoManager removeAllActions];
    [self loadImage:[[NSImage alloc] initWithContentsOfFile:@"build/spacing.png"]];
    NSCAssert((*editorSession(self)).doc.width == 1100 && self.bsMarks.count == 0 && NSIsEmptyRect(self.source), @"import failed");
    NSCAssert(!self.window.undoManager.canUndo, @"undo crossed captures");
    [self choose:self.bsTools[Highlight]];
    NSColor *beforeHighlight = [self.annotated colorAtX:300 y:100];
    [self dragFrom:P(250, 50) to:P(350, 125)];
    NSColor *afterHighlight = [self.annotated colorAtX:300 y:100];
    NSCAssert(afterHighlight.redComponent > beforeHighlight.redComponent &&
                  afterHighlight.redComponent < .95, @"highlight did not blend over the source");
    [self undoEdit];
    [self choose:self.bsTools[Arrow]];
    [self dragFrom:P(454, 65) to:P(357, 65)];
    [self choose:self.bsTools[Frame]];
    [self dragFrom:P(26, 158) to:P(211, 261)];
    NSCAssert(self.bsMarks.count == 2 && self.png.length > 0, @"annotation export failed");
    [self choose:self.bsTools[Text]];
    [self dragFrom:P(245, 180) to:P(245, 180)];
    [self.bsWriter insertText:@"Align the folder name\nand size" replacementRange:NSMakeRange(NSNotFound, 0)];
    self.bsTextAlignment.selectedSegment = 1;
    [self alignText:self.bsTextAlignment];
    NSCAssert(self.bsWriter.alignment == NSTextAlignmentCenter && NSContainsRect(self.imageRect, self.bsCard.frame),
              @"centered multiline editor");
    saveSnapshot(self.window, @"build/text.png");
    [self finishCard:YES];
    NSData *centered = self.png;
    [self dragFrom:P(255, 190) to:P(255, 190)];
    NSCAssert(self.bsTextAlignment.selectedSegment == 1 && self.bsWriter.alignment == NSTextAlignmentCenter,
              @"lost alignment when reopening the label");
    self.bsTextAlignment.selectedSegment = 2;
    [self alignText:self.bsTextAlignment];
    [self finishCard:YES];
    NSCAssert(self.bsMarks.lastObject.alignment == NSTextAlignmentRight && ![self.png isEqual:centered],
              @"alignment-only edit did not change the export");
    [self.bsTextAlignment selectSegmentWithTag:NSTextAlignmentLeft];
    [self dragFrom:P(1090, 285) to:P(1090, 285)];
    [self.bsWriter insertText:@"Native label" replacementRange:NSMakeRange(NSNotFound, 0)];
    NSCAssert(NSContainsRect(self.imageRect, self.bsCard.frame) && [self.bsDraft.text isEqual:@"Native label"],
              @"live text at edge");
    [self finishCard:YES];
    NSCAssert([self.bsMarks.lastObject.text isEqual:@"Native label"], @"text did not apply");
    [self editCard:self.bsMarks.lastObject];
    self.bsWriter.string = @"Cancel";
    [self finishCard:NO];
    NSCAssert([self.bsMarks.lastObject.text isEqual:@"Native label"], @"cancel modified text");
    [self choose:self.bsTools[Pin]];
    [self dragFrom:P(800, 60) to:P(800, 60)];
    [self dragFrom:P(920, 60) to:P(920, 60)];
    NSCAssert(self.bsMarks.lastObject.shape.number == 2 && self.bsWriter && !self.bsMarks[self.bsMarks.count - 2].text,
              @"the next click must dismiss an empty note and add the next number");
    NSUInteger count = self.bsMarks.count;
    [self dragFrom:P(800, 60) to:P(750, 105)];
    NSCAssert(!self.bsWriter && self.bsMarks.count == count && self.bsMarks[count - 2].shape.number == 1 &&
                  NSEqualPoints(nativePoint(self.bsMarks[count - 2].shape.a), P(750, 105)),
              @"drag must move the same pin");
    NSData *withPin = self.png;
    // The smoke test runs in one event. Give the next click its own undo group.
    if (self.window.undoManager.groupingLevel)
        [self.window.undoManager endUndoGrouping];
    [self.window.undoManager beginUndoGrouping];
    [self dragFrom:P(1, 1) to:P(1, 1)];
    [self.window.undoManager endUndoGrouping];
    NSRect edgePin = [self.bsDraft pinBounds:self.imageRect scale:NSWidth(self.imageRect) / (*editorSession(self)).doc.width];
    NSCAssert(self.bsMarks.lastObject.shape.number == 3 && [self.annotated colorAtX:10 y:16].redComponent > .6 &&
                  NSContainsRect(self.imageRect, self.bsCard.frame) && !NSIntersectsRect(self.bsCard.frame, edgePin),
              @"edge pin must stay inside the image");
    NSRect edgeNote = self.bsCard.frame;
    [self.bsWriter insertText:@"A" replacementRange:self.bsWriter.selectedRange];
    NSCAssert(NSEqualRects(edgeNote, self.bsCard.frame), @"the first letter must not move an edge note");
    [self finishCard:NO];
    [self undoEdit];
    NSCAssert([self.png isEqual:withPin], @"undo must remove only the last pin");
    [self.window.undoManager beginUndoGrouping];
    [self dragFrom:P(920, 60) to:P(920, 60)];
    [self.bsWriter insertText:@"Align here" replacementRange:self.bsWriter.selectedRange];
    [self textView:self.bsWriter doCommandBySelector:@selector(insertNewline:)];
    [self.window.undoManager endUndoGrouping];
    NSCAssert(!self.bsWriter && [self.bsMarks.lastObject.text isEqual:@"Align here"], @"Return must apply the label");
    [self undoEdit];
    NSCAssert([self.png isEqual:withPin], @"undo must restore the numbered pin");
    [self dragFrom:P(750, 105) to:P(750, 105)];
    [self.bsWriter insertText:@"Draft" replacementRange:self.bsWriter.selectedRange];
    NSMenuItem *redo = [[NSApp.mainMenu itemWithTitle:@"Edit"].submenu itemWithTitle:@"Redo"];
    NSCAssert(redo && ![self validateUserInterfaceItem:redo], @"Redo must pause while editing a pin");
    [self redo:nil];
    NSCAssert(self.bsWriter && self.bsOriginal == self.bsMarks[count - 2] && self.bsMarks.count == count && self.window.undoManager.canRedo,
              @"Redo must not detach the draft or consume history");
    [self finishCard:NO];
    [self redo:nil];
    NSCAssert([self.bsMarks.lastObject.text isEqual:@"Align here"], @"redo must restore the pin label");
    [self undoEdit];
    NSCAssert(self.pixelData && self.hasUnsavedChanges, @"missing ruler cache or edits");
    [self suspend];
    NSCAssert(!self.bsPixels && !self.bsFlow && [self.png isEqual:withPin] && self.hasUnsavedChanges &&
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
    [defaults setVolatileDomain:@{closeOnCopyKey : @NO, @"AnimationsEnabled" : @YES, @"AnimationSpeed" : @2,
                                 @"AnimateShot" : @NO, @"AnimateScreen" : @YES, @"AnimateEye" : @YES,
                                 @"AnimateImageBorder" : @NO, @"AnimateBloodFlow" : @NO}
                       forName:NSArgumentDomain];
    bloodshot_Motion enabled = bs_motion(NO), reduced = bs_motion(YES);
    NSCAssert(!enabled.fly && enabled.drips && enabled.eye && !enabled.pulse && !enabled.flow &&
                  enabled.speed == 2 && enabled.scale == .65 && !reduced.preview && !reduced.eye &&
                  reduced.selected[3] && !reduced.selected[4], @"motion settings changed under Reduce Motion");
    [self dragFrom:P(920, 60) to:P(920, 60)];
    NSCAssert(self.bsWriter && [self.bsWriter validateMenuItem:copy] && !self.bsWriter.string.length,
              @"pin copy must be available");
    [self.bsWriter copy:copy];
    NSCAssert(!self.bsWriter && closes == 0 && [[pb dataForType:NSPasteboardTypePNG] isEqual:withPin],
              @"copying from a blank note must copy the numbered image");
    [defaults removeVolatileDomainForName:NSArgumentDomain];
    [defaults setVolatileDomain:@{closeOnCopyKey : @YES} forName:NSArgumentDomain];
    [self copyText:@"#F00000" success:@"Copied a color"];
    NSCAssert(closes == 0 && [[pb stringForType:NSPasteboardTypeString] isEqual:@"#F00000"],
              @"text copy closed the editor");
    self.bsClipboard = nil;
    [self.bsCopyButton performClick:nil];
    NSCAssert(closes == 0 && [self.bsHint.stringValue containsString:@"Could not copy"],
              @"failed copy closed the editor");
    self.bsClipboard = pb;
    [self.bsCopyButton performClick:nil];
    NSCAssert(closes == 1 && [[pb dataForType:NSPasteboardTypePNG] isEqual:withPin] &&
                  self.window.undoManager.canUndo && [self.png isEqual:withPin],
              @"successful copy must close only the editor and preserve the session");
    [defaults removeVolatileDomainForName:NSArgumentDomain];
    [defaults setVolatileDomain:arguments forName:NSArgumentDomain];
    [NSNotificationCenter.defaultCenter removeObserver:observer];
    [pb releaseGlobally];
}
@end

static const UInt32 codes[] = {0,          kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
                               kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9, kVK_ANSI_0, kVK_ANSI_S,
                               kVK_ANSI_B, kVK_ANSI_A, kVK_ANSI_W, kVK_ANSI_F, kVK_ANSI_X, kVK_ANSI_P};
static const UInt32 modifiers[] = {shiftKey | cmdKey,
                                   optionKey | cmdKey,
                                   controlKey | cmdKey,
                                   controlKey | optionKey | cmdKey,
                                   controlKey | shiftKey | cmdKey,
                                   optionKey | shiftKey | cmdKey};

#define CountOf(a) (sizeof(a) / sizeof((a)[0]))
_Static_assert(CountOf(((bloodshot_ShortcutLabels *)0)->modes) == ShortcutCount, "missing capture mode");

@interface App () {
    NSWindow *window;
    NSView *editor;
    NSStatusItem *statusItem;
    NSMenu *fileMenu, *tray;
    NSMenuItem *trayAnimations, *trayLogin;
    bloodshot_PanelControls preferences;
    AccessPanel *captureHelp;
    NSTimer *accessTimer;
    NSTask *accessProbe;
    bloodshot_Consent consent;
    EyeView *previewEye;
    BloodFlow *previewFlow;
    CALayer *previewPulse;
    ShotArrival *previewArrival;
    NSPanel *settings;
    EventHotKeyRef hotKeys[ShortcutCount];
    bloodshot_Combo shortcuts[ShortcutCount];
    BOOL handlerReady;
}
@end

static OSStatus shortcut(EventHandlerCallRef handler, EventRef event, void *data) {
    (void)handler;
    EventHotKeyID key;
    if (GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof key, NULL, &key) ||
        key.signature != 'BShT' || key.id >= ShortcutCount)
        return eventNotHandledErr;
    NSView *editor = (__bridge NSView *)data;
    [editor captureMode:key.id];
    return noErr;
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
static bloodshot_Login loginState(SMAppServiceStatus status) {
    switch (status) {
    case SMAppServiceStatusEnabled: return bloodshot_Login_Enabled;
    case SMAppServiceStatusRequiresApproval: return bloodshot_Login_Review;
    default: return bloodshot_Login_Off;
    }
}

@implementation App
- (void)displayLoginStatus:(SMAppServiceStatus)status {
    bloodshot_Login state = loginState(status);
    bloodshot_LoginView view = bs_login(state, (__bridge bloodshot_MenuItem *)trayLogin);
    if (settings)
        bs_panel_login(&preferences, state, &view);
    [editor showLoginOffer:view.offer];
}
- (void)refreshLogin {
    [self displayLoginStatus:SMAppService.mainAppService.status];
}
- (void)dismissLoginOffer {
    bs_setting(bloodshot_Part_Dismiss, 0, YES);
    [editor showLoginOffer:NO];
}
- (void)reviewLoginItems {
    [SMAppService openSystemSettingsLoginItems];
}
- (void)setOpenAtLogin:(BOOL)enabled {
    SMAppService *service = SMAppService.mainAppService;
    NSError *error = nil;
    switch (bs_login_change(loginState(service.status), enabled, bloodshot_LoginPhase_Request)) {
    case bloodshot_LoginChange_Review:
        [self refreshLogin];
        [self reviewLoginItems];
        return;
    case bloodshot_LoginChange_Register: [service registerAndReturnError:&error]; break;
    case bloodshot_LoginChange_Unregister: [service unregisterAndReturnError:&error]; break;
    default: break;
    }
    SMAppServiceStatus status = service.status;
    bloodshot_LoginChange result = bs_login_change(loginState(status), enabled, bloodshot_LoginPhase_Result);
    if (result != bloodshot_LoginChange_Failed)
        [self dismissLoginOffer];
    [self displayLoginStatus:status];
    if (result != bloodshot_LoginChange_Done)
        [self showSettings];
    if (result == bloodshot_LoginChange_Failed) {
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
    [self setOpenAtLogin:sender == trayLogin ? trayLogin.state == NSControlStateValueOff
                                              : [sender state] == NSControlStateValueOn];
}
- (void)menuNeedsUpdate:(NSMenu *)menu {
    [self refreshLogin];
}
- (void)showAccessGuide {
    if (!captureHelp) {
        captureHelp = (__bridge AccessPanel *)bs_new_guide();
        captureHelp.delegate = self;
    }
    if (statusItem) {
        [captureHelp makeKeyAndOrderFront:nil];
        [self refreshScreenAccess];
    }
}
- (BOOL)prepareCaptureWithAccess:(BOOL)allowed request:(BOOL (^)(void))request {
    bloodshot_CaptureDecision decision = bs_authorize(&consent, allowed, bloodshot_AccessEvent_Check);
    if (decision == bloodshot_CaptureDecision_Request)
        decision = bs_authorize(&consent, request(), bloodshot_AccessEvent_Response);
    if (decision == bloodshot_CaptureDecision_Guide)
        [self showAccessGuide];
    if (decision != bloodshot_CaptureDecision_Capture)
        return NO;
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
    bloodshot_AccessInfo info = bs_access(access);
    if (settings)
        bs_panel_access(&preferences, &info);
    if (captureHelp)
        bs_display_access((__bridge bloodshot_NativeWindow *)captureHelp, &info);
    if (info.allowed)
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
- (void)readRegisteredModes:(bool *)active {
    for (int i = 0; i < ShortcutCount; i++)
        active[i] = hotKeys[i] != NULL;
}
- (bloodshot_CaptureMenus)captureMenus {
    return (bloodshot_CaptureMenus){.tray = (__bridge bloodshot_Menu *)tray,
                                      .file = (__bridge bloodshot_Menu *)fileMenu,
                                      .editor = (__bridge bloodshot_Menu *)editor.captureMenu};
}
- (void)refreshShortcuts {
    bool active[ShortcutCount];
    [self readRegisteredModes:active];
    bloodshot_CaptureMenus menus = self.captureMenus;
    uint64_t masks[CountOf(modifiers)];
    for (size_t i = 0; i < CountOf(masks); i++)
        masks[i] = menuModifiers(modifiers[i]);
    bloodshot_ShortcutLabels labels = bs_shortcuts(&menus, shortcuts, ShortcutCount, active, ShortcutCount,
                                                    masks, CountOf(masks));
    NSCAssert(!blood_last_trap_code(), @"Blood shortcut menus: %s", blood_last_trap_msg());
    for (int i = 0; i < ShortcutCount; i++)
        [editor setShortcutHint:uiText(labels.modes[i].hint) forMode:i];
    if (settings)
        bs_panel_shortcuts(&preferences, shortcuts, ShortcutCount, &labels);
}
- (BOOL)registerMode:(int)i key:(NSInteger)k modifier:(NSInteger)m {
    bool active[ShortcutCount];
    [self readRegisteredModes:active];
    bloodshot_Combo combo = {.key = k, .modifiers = m};
    bloodshot_Binding change = bs_binding(i, &combo, shortcuts, ShortcutCount, active, ShortcutCount);
    if (change != bloodshot_Binding_Replace)
        return change == bloodshot_Binding_Keep;
    EventHotKeyRef next = NULL;
    if ((NSUInteger)k >= CountOf(codes) || (NSUInteger)m >= CountOf(modifiers))
        return NO;
    if (k && (!handlerReady || RegisterEventHotKey(codes[k], modifiers[m], (EventHotKeyID){'BShT', i},
                                                   GetApplicationEventTarget(), 0, &next)))
        return NO;
    if (hotKeys[i])
        UnregisterEventHotKey(hotKeys[i]);
    hotKeys[i] = next;
    shortcuts[i] = combo;
    return YES;
}
- (void)changeShortcut:(NSPopUpButton *)sender {
    int i = (int)sender.tag;
    bloodshot_Combo combo = bs_selected_combo(&preferences, i);
    if (![self registerMode:i key:combo.key modifier:combo.modifiers]) {
        [self refreshShortcuts];
        NSTextField *warning = panelControl(&preferences, bloodshot_Part_Warning, 0);
        warning.stringValue = @"Shortcut in use. Choose another combination.";
        NSBeep();
        return;
    }
    bs_save_combo(i, &shortcuts[i]);
    [self refreshShortcuts];
}
- (void)refreshMotion {
    bloodshot_Motion effect = playback();
    [editor configureFlow:effect.flow];
    trayAnimations.state = effect.enabled ? NSControlStateValueOn : NSControlStateValueOff;
    if (settings)
        bs_panel_motion(&preferences, &effect);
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
    if (sender == trayAnimations)
        bs_setting(bloodshot_Part_Animations, 0, trayAnimations.state == NSControlStateValueOff);
    else if (settings)
        bs_change_motion(&preferences, (__bridge bloodshot_NativeView *)sender);
    [self motionDidChange:nil];
}
- (void)previewMotion {
    [self stopPreview];
    bloodshot_Motion effect = playback();
    if (effect.flow) {
        if (!previewFlow) {
            previewFlow = (__bridge BloodFlow *)bs_hover_view((__bridge bloodshot_NativeView *)settings.contentView);
            previewFlow.frame = R(0, 0, NSWidth(settings.contentView.bounds), 70);
        }
        previewFlow.durationScale = effect.scale;
        [previewFlow preview];
    }
    NSRect target = [settings convertRectToScreen:[previewEye convertRect:previewEye.bounds toView:nil]];
    NSRect source = R(NSMidX(settings.frame) - 92, NSMidY(settings.frame) - 92, 184, 184);
    CGImageRef icon = [NSApp.applicationIconImage CGImageForProposedRect:NULL context:nil hints:nil];
    previewArrival = newArrival(nil, settings.screen, icon, source, target, shotEffects());
    [previewArrival present];
    [previewEye play];
    previewPulse = playPulse(settings.contentView, previewEye.frame, previewPulse);
}
- (void)toggleCloseOnCopy:(NSSwitch *)sender {
    bs_setting(bloodshot_Part_CloseOnCopy, 0, sender.state);
}

- (void)buildSettings {
    bloodshot_Model state = {.width = 460, .height = 637, .screen = bloodshot_Screen_Settings};
    settings = [[NSPanel alloc] initWithContentRect:R(0, 0, state.width, state.height)
                                          styleMask:baseWindowStyle
                                            backing:NSBackingStoreBuffered
                                              defer:NO];
    bs_window_style((__bridge bloodshot_NativeWindow *)settings, bloodshot_WindowKind_Settings);
    settings.delegate = self;
    settings.contentView.wantsLayer = YES;
    previewEye = (__bridge EyeView *)bs_eye();
    preferences = bs_panel(&state, (__bridge bloodshot_Receiver *)self,
                           (__bridge bloodshot_NativeView *)settings.contentView,
                           (__bridge bloodshot_NativeView *)previewEye);
    NSCAssert(preferences.count, @"Blood settings: %s", blood_last_trap_msg());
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
    tray = [NSMenu new];
    tray.delegate = self;
    bloodshot_MenuRoots roots = {.main = (__bridge bloodshot_Menu *)menu,
                                 .tray = (__bridge bloodshot_Menu *)tray,
                                 .capture = (__bridge bloodshot_Menu *)editor.captureMenu,
                                 .app = (__bridge bloodshot_Receiver *)NSApp,
                                 .owner = (__bridge bloodshot_Receiver *)self,
                                 .editor = (__bridge bloodshot_Receiver *)editor};
    bloodshot_MenuLinks links = bs_menus(&roots);
    NSCAssert(links.file && links.windows && links.login && links.animations,
              @"Blood menus: %s", blood_last_trap_msg());
    fileMenu = (__bridge NSMenu *)links.file;
    trayLogin = (__bridge NSMenuItem *)links.login;
    trayAnimations = (__bridge NSMenuItem *)links.animations;
    NSApp.windowsMenu = (__bridge NSMenu *)links.windows;
    NSApp.mainMenu = menu;
}
- (void)smokeMenus {
    for (NSMenu *menu in @[ NSApp.mainMenu, tray, editor.captureMenu ]) {
        for (NSMenuItem *section in menu.itemArray) {
            NSArray *items = section.submenu ? section.submenu.itemArray : @[ section ];
            // AppKit inserts its own submenus (for example AutoFill).
            for (NSMenuItem *item in items)
                if (item.target == editor || item.target == self || item.target == NSApp)
                    NSCAssert(item.action && [item.target respondsToSelector:item.action],
                              @"unknown menu action %@", item);
        }
    }
    NSMenu *edit = [NSApp.mainMenu itemWithTitle:@"Edit"].submenu;
    NSMenuItem *copy = [edit itemWithTitle:@"Copy"];
    NSCAssert(!copy.target && copy.action == @selector(copy:) && [copy.keyEquivalent isEqual:@"c"],
              @"copy must follow the first responder");
    NSMenu *toolMenu = [NSApp.mainMenu itemWithTitle:@"Tools"].submenu;
    for (Tool i = 0; i < ToolCount; i++) {
        NSMenuItem *item = [toolMenu itemAtIndex:i];
        NSCAssert(item.tag == i && item.target == editor && item.action == @selector(choose:) &&
                      [item.keyEquivalent isEqual:toolKey(i)] && !item.keyEquivalentModifierMask,
                  @"tool shortcuts must match the sidebar");
    }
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
    [self displayScreenAccess:AccessWaiting];
    saveSnapshot(hint, @"build/access.png");
    smokeGuide(hint);
    saveSnapshot(hint, @"build/allowed.png");
    NSCAssert(![self prepareCaptureWithAccess:NO request:deny] && captureHelp == hint && !settings &&
                  requests == 1,
              @"repeated capture asked again or created a second access hint");
    NSCAssert([self prepareCaptureWithAccess:YES request:deny] && !captureHelp.visible && requests == 1,
              @"allowed capture left access UI visible");
    consent = bloodshot_Consent_Fresh;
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
                          [item.title isEqual:shortcutName(i)],
                      @"capture menu mismatch");
        }
    }
    [self buildSettings];
    for (NSView *view in settings.contentView.subviews) {
        if (![view isKindOfClass:NSControl.class])
            continue;
        NSControl *control = (NSControl *)view;
        NSCAssert(!control.target || [control.target respondsToSelector:control.action],
                  @"unknown settings action %@", control);
    }
    NSSwitch *loginSwitch = panelControl(&preferences, bloodshot_Part_Login, 0);
    NSSwitch *closeOnCopySwitch = panelControl(&preferences, bloodshot_Part_CloseOnCopy, 0);
    NSButton *reviewLogin = panelControl(&preferences, bloodshot_Part_LoginItems, 0);
    NSButton *reviewScreen = panelControl(&preferences, bloodshot_Part_Access, 0);
    NSButton *revealApp = panelControl(&preferences, bloodshot_Part_Reveal, 0);
    NSTextField *screenHint = panelControl(&preferences, bloodshot_Part_ScreenHint, 0);
    NSTextField *warning = panelControl(&preferences, bloodshot_Part_Warning, 0);
    NSSegmentedControl *speed = panelControl(&preferences, bloodshot_Part_Speed, 0);
    NSPopUpButton *windowKey = panelControl(&preferences, bloodshot_Part_Letter, WindowCapture);
    NSArray *keyChoices = [panelControl(&preferences, bloodshot_Part_Letter, Area) itemTitles];
    NSArray *modChoices = [panelControl(&preferences, bloodshot_Part_Modifiers, Area) itemTitles];
    for (uint32_t i = 0; i < 5; i++)
        NSCAssert(panelControl(&preferences, bloodshot_Part_Effect, i), @"missing motion control %d", i);
    NSCAssert(speed.segmentCount == 3 && [[speed labelForSegment:1] isEqual:@"Normal"] &&
                  keyChoices.count == CountOf(codes) && modChoices.count == CountOf(modifiers) &&
                  [keyChoices.firstObject isEqual:@"Off"] && [keyChoices.lastObject isEqual:@"P"],
              @"settings controls must match their Blood catalogs");
    NSCAssert(ShortcutCount == 3 && [shortcutName(Area) isEqual:@"Capture Area"] &&
                  [tray itemWithTitle:@"Copy Image"].action == @selector(copyImage) &&
                  NSMinY(windowKey.frame) > NSMaxY(warning.frame),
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
    NSCAssert(!trayLogin.state && [trayLogin.title isEqual:@"Review Login Items…"] &&
                  loginSwitch.hidden && !reviewLogin.hidden, @"login needs approval");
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
    for (Shortcut i = FullScreen; i < ShortcutCount; ++i) {
        bloodshot_Combo choice = bs_preferred(i, NSNotFound, NSNotFound);
        NSCAssert([keyChoices[choice.key] isEqual:@(i + 1).stringValue] &&
                      [modChoices[choice.modifiers] isEqual:@"⇧⌘"], @"wrong default for %@", shortcutName(i));
        NSCAssert(![self registerMode:i key:choice.key modifier:choice.modifiers] && !shortcuts[i].key,
                  @"a failed registration must preserve the previous binding");
    }
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSDictionary *arguments = [defaults volatileDomainForName:NSArgumentDomain];
    [defaults removeVolatileDomainForName:NSArgumentDomain];
    [defaults setVolatileDomain:@{@"Capture Full Screen": @[@"Off", @"⌥⇧⌘"],
                                 @"Capture Area": @[@"S", @"⌃⌥⌘"],
                                 @"Capture Window": @[@1, @"⌥⌘"]}
                       forName:NSArgumentDomain];
    bloodshot_Combo off = bs_load_combo(FullScreen), area = bs_load_combo(Area), bad = bs_load_combo(WindowCapture);
    [defaults removeVolatileDomainForName:NSArgumentDomain];
    [defaults setVolatileDomain:arguments forName:NSArgumentDomain];
    NSCAssert(off.key == 0 && off.modifiers == 5 && area.key == 11 && area.modifiers == 3 &&
                  bad.key == 3 && bad.modifiers == 0, @"shortcut preference compatibility");
    bloodshot_CaptureMenus menus = self.captureMenus;
    bloodshot_Combo choices[] = {off, area, bad};
    bool active[] = {false, true, false};
    uint64_t masks[CountOf(modifiers)] = {[3] = NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption};
    bs_shortcuts(&menus, choices, ShortcutCount, active, ShortcutCount, masks, CountOf(masks));
    for (NSMenu *menu in @[ tray, fileMenu, editor.captureMenu ]) {
        NSMenuItem *item = [menu itemAtIndex:Area];
        NSCAssert([item.keyEquivalent isEqual:@"s"] && item.keyEquivalentModifierMask == masks[area.modifiers] &&
                      ![menu itemAtIndex:FullScreen].keyEquivalent.length &&
                      [[menu itemAtIndex:WindowCapture].title hasSuffix:@"(unavailable)"],
                  @"capture menu key equivalents");
    }
    choices[Area] = (bloodshot_Combo){.key = 1, .modifiers = -1};
    bs_shortcuts(&menus, choices, ShortcutCount, active, ShortcutCount, masks, CountOf(masks));
    NSMenuItem *invalid = [tray itemAtIndex:Area];
    NSCAssert(!blood_last_trap_code() && !invalid.keyEquivalent.length && !invalid.keyEquivalentModifierMask,
              @"an invalid modifier must clear the old menu binding");
    [self refreshShortcuts];
    bloodshot_Motion disabled = playback();
    disabled.enabled = disabled.adjustable = disabled.preview = false;
    bs_panel_motion(&preferences, &disabled);
    NSButton *effect = panelControl(&preferences, bloodshot_Part_Effect, 0);
    NSButton *preview = panelControl(&preferences, bloodshot_Part_PreviewMotion, 0);
    NSCAssert(!effect.enabled && effect.state == disabled.selected[0] && !speed.enabled && !preview.enabled,
              @"disabling animations must preserve each selection");
    [self refreshMotion];
    bloodshot_Combo current = bs_selected_combo(&preferences, Area);
    NSCAssert(!current.key && !current.modifiers && speed.selectedSegment == playback().speed,
              @"shortcut or speed control has a stale value");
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
    bs_window_style((__bridge bloodshot_NativeWindow *)window, bloodshot_WindowKind_Editor);
    window.delegate = self;
    [editor buildControls];
    window.contentView = editor;
    [window center];
    [window makeFirstResponder:editor];
    [self refreshShortcuts];
    [self refreshLogin];
}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    BOOL atLogin = loginLaunch(NSAppleEventManager.sharedAppleEventManager.currentAppleEvent);
    bs_defaults();
    editor = makeEditor();
    [self buildMenus];
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--smoke"]) {
        @try {
            [self smokeMenus];
            NSCAssert(!window && !editor.window, @"menu bar launch must defer the editor");
            [self prepareEditor];
            [FlowChecks smoke];
            [editor smoke];
            [FlowChecks checkView];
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
    bs_status_button((__bridge bloodshot_NativeView *)statusItem.button);
    statusItem.menu = tray;
    EventTypeSpec spec = {kEventClassKeyboard, kEventHotKeyPressed};
    handlerReady = InstallApplicationEventHandler(shortcut, 1, &spec, (__bridge void *)editor, NULL) == noErr;
    for (int i = 0; i < ShortcutCount; i++) {
        shortcuts[i] = bs_load_combo(i);
        [self registerMode:i key:shortcuts[i].key modifier:shortcuts[i].modifiers];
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
    bs_discard_alert((__bridge bloodshot_Alert *)alert, true);
    if (blood_last_trap_code())
        return NSTerminateCancel;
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

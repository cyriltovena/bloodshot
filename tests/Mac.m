#import "Access.h"
#import "Capture.h"
#import "Flow.h"
#import "Bridge.h"
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <QuartzCore/QuartzCore.h>
#import <ServiceManagement/ServiceManagement.h>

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

static NSString *const closeOnCopyKey = @"CloseEditorAfterCopy";
static bloodshot_Motion playback(void) {
    return bs_playback();
}
typedef bloodshot_CaptureMode Shortcut;
enum {
    FullScreen = bloodshot_CaptureMode_FullScreen,
    Area = bloodshot_CaptureMode_Area,
    WindowCapture = bloodshot_CaptureMode_Window,
    ShortcutCount
};
static NSString *const captureNames[ShortcutCount] = { @"Capture Full Screen", @"Capture Area", @"Capture Window" };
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

// On a white sheet only the strokes at the intersection should share pixels.
// Compare the ink with each ruler alone so the test is independent of font metrics.
static NSInteger rulerPixels(NSBitmapImageRep *rep) {
    NSCAssert(rep.bitsPerPixel == 32, @"missing ruler bitmap");
    NSInteger count = 0, stride = rep.bytesPerRow, width = rep.pixelsWide, height = rep.pixelsHigh;
    const unsigned char *data = rep.bitmapData;
    for (NSInteger y = 0; y < height; ++y) {
        const uint32_t *row = (const uint32_t *)(data + y * stride);
        for (NSInteger x = 0; x < width; ++x)
            count += row[x] != UINT32_MAX;
    }
    return count;
}

static void smokeCrossedRulers(void) {
    bloodshot_Session session = {.doc = {.width = 1924, .height = 1148}, .tool = Spacing};
    NSBitmapImageRep *white = bitmap(1924, 1148, ^{ fill(R(0, 0, 1924, 1148), 0, 0xffffff); });
    NSImage *photo = [[NSImage alloc] initWithCGImage:white.CGImage size:NSZeroSize];
    Mark *v = [NSClassFromString(@"BSMark") new], *h = [NSClassFromString(@"BSMark") new];
    v.shape = (bloodshot_Shape){.tool = Spacing, .a = {607, 403}, .b = {607, 592}};
    h.shape = (bloodshot_Shape){.tool = Spacing, .a = {182, 523}, .b = {1040, 523}};
    NSInteger (^exportPixels)(NSArray *) = ^(NSArray *marks) {
        return rulerPixels((__bridge id)bs_render_sheet(&session, (__bridge void *)photo, false, (__bridge void *)marks));
    };
    NSBitmapImageRep *(^preview)(Mark *, Mark *) = ^(Mark *saved, Mark *pending) {
        return bitmap(1924, 1148, ^{
            bloodshot_Bounds image = {.w = 1924, .h = 1148}, card = {0};
            NSCAssert(bs_canvas(&session, (__bridge void *)photo, &image, (__bridge void *)@[saved],
                                NULL, NULL, (__bridge void *)pending, &card), @"missing live preview");
        });
    };
    NSInteger horizontal = exportPixels(@[h]), separate = horizontal + exportPixels(@[v]);
    NSCAssert(horizontal > 0 && separate > horizontal, @"missing ruler ink");
    for (NSArray *pair in @[@[v, h], @[h, v]]) {
        NSCAssert(exportPixels(pair) > separate * .98, @"the exported ruler labels overlap");
        NSCAssert(rulerPixels(preview(pair.firstObject, pair.lastObject)) > separate * .98, @"the live ruler labels overlap");
    }
    Mark *reverse = [NSClassFromString(@"BSMark") new];
    reverse.shape = (bloodshot_Shape){.tool = Spacing, .a = h.shape.b, .b = h.shape.a};
    NSCAssert(rulerPixels(preview(h, reverse)) < horizontal * 1.02, @"duplicate label on the same ruler");
    reverse.shape = (bloodshot_Shape){.tool = Spacing, .a = h.shape.b, .b = h.shape.a, .target = 920};
    NSCAssert(rulerPixels(preview(h, reverse)) > horizontal * 1.2, @"lost a distinct target value");

    Mark *cover = [NSClassFromString(@"BSMark") new];
    cover.shape = (bloodshot_Shape){.tool = Redact, .a = {535, 440}, .b = {695, 510}};
    NSCAssert([preview(h, cover) colorAtX:565 y:480].redComponent < .01, @"ruler label painted over a live redaction");
}

#import <objc/runtime.h>

// Read native controls and document state in place. The tests drive the
// actual AppKit responders and Blood handlers, including the undo manager.
static inline bloodshot_NativeView *peer(NSView *view) { return (__bridge bloodshot_NativeView *)view; }
static inline id held(id view, const char *name) { return objc_getAssociatedObject(view, sel_registerName(name)); }
static inline void *valueSlot(id view, const char *name) {
    Ivar ivar = class_getInstanceVariable([view class], name);
    NSCAssert(ivar, @"missing %s", name);
    return (char *)(__bridge void *)view + ivar_getOffset(ivar);
}
static bloodshot_Session *editorSession(NSView *view) { return valueSlot(view, "_session"); }
// Exercise NSTask completion and private-folder cleanup without a live capture.
@interface CaptureStub : NSObject
@property(copy) NSURL *executableURL;
@property(copy) NSArray<NSString *> *arguments;
@property(copy) void (^terminationHandler)(id);
@property BOOL failLaunch;
@end

@implementation CaptureStub
- (BOOL)launchAndReturnError:(NSError **)error {
    NSCAssert([self.executableURL.path isEqual:@"/usr/sbin/screencapture"], @"wrong capture tool");
    NSString *dir = self.arguments.lastObject.stringByDeletingLastPathComponent;
    NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:dir error:nil];
    NSCAssert(attrs.filePosixPermissions == 0700, @"capture folder must be private");
    if (self.failLaunch) return NO;
    self.terminationHandler(self);
    return YES;
}
@end

static void waitUntil(BOOL (^finished)(void)) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:10];
    while (!finished() && deadline.timeIntervalSinceNow > 0)
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.01]];
    NSCAssert(finished() && !blood_last_trap_code(), @"callback failed: %s", blood_last_trap_msg());
}

static void smokeCaptureCancel(NSView *view) {
    for (NSNumber *failed in @[@NO, @YES]) {
        CaptureStub *task = [CaptureStub new];
        task.failLaunch = failed.boolValue;
        bs_start_capture(peer(view), bloodshot_CaptureMode_Area, (__bridge bloodshot_Receiver *)task);
        NSCAssert(!blood_last_trap_code(), @"capture failed: %s", blood_last_trap_msg());
        waitUntil(^BOOL{ return !editorSession(view)->capturing; });
        NSString *dir = task.arguments.lastObject.stringByDeletingLastPathComponent;
        NSCAssert(dir && ![NSFileManager.defaultManager fileExistsAtPath:dir] &&
                  !held(view, "bsTask") && !held(task, "bsEditor") && !view.window.visible,
                  @"failed or cancelled capture leaked state");
    }
}

// The editor window stays offscreen. Let the normal responder chain handle
// Edit > Copy without activating an application or posting global events.
@interface HiddenEditorApp : NSApplication
@property(nonatomic, weak) NSWindow *testWindow;
@end
@implementation HiddenEditorApp
- (NSWindow *)keyWindow { return self.testWindow ?: [super keyWindow]; }
- (NSWindow *)mainWindow { return self.testWindow ?: [super mainWindow]; }
@end

static BOOL menuCopy(NSView *editor) {
    NSWindow *window = editor.window;
    HiddenEditorApp *app = (HiddenEditorApp *)NSApp;
    app.testWindow = window;
    [window makeFirstResponder:editor];
    NSCAssert([NSApp targetForAction:@selector(copy:)] == editor, @"wrong Copy responder");
    NSEvent *event = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint
                           modifierFlags:NSEventModifierFlagCommand timestamp:0 windowNumber:window.windowNumber
                           context:nil characters:@"c" charactersIgnoringModifiers:@"c" isARepeat:NO keyCode:kVK_ANSI_C];
    [NSApp.mainMenu update];
    BOOL sent = [NSApp.mainMenu performKeyEquivalent:event];
    app.testWindow = nil;
    return sent;
}

// Check the Carbon ABI and routing with a local synthetic event. An active
// picker rejects even a valid shortcut before it can request screen access.
static void smokeShortcut(NSView *editor) {
    EventRef event = NULL;
    NSCAssert(CreateEvent(NULL, kEventClassKeyboard, kEventHotKeyPressed, 0, kEventAttributeNone, &event) == noErr,
              @"could not create keyboard event");
    editorSession(editor)->capturing = true;
    const EventHotKeyID ids[] = {{'TstX', 0}, {'BShT', 3}, {'BShT', 0}, {'BShT', 1}, {'BShT', 2}};
    for (size_t i = 0; i < sizeof(ids) / sizeof(*ids); ++i) {
        NSCAssert(SetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, sizeof(ids[i]), &ids[i]) == noErr,
                  @"hotkey event parameters");
        OSStatus result = bs_hotkey(0, (uintptr_t)event, peer(editor));
        NSCAssert(result == (i < 2 ? eventNotHandledErr : noErr) && !held(editor, "bsTask") && !blood_last_trap_code(),
                  @"incorrect hotkey routing");
    }
    editorSession(editor)->capturing = false;
    ReleaseEvent(event);
}

static NSArray *captureArguments(Shortcut mode, NSString *path) {
    return (__bridge NSArray *)bs_capture_arguments(mode, (__bridge bloodshot_NativeString *)path);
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
- (void)showLoginOffer:(BOOL)show { bs_show_login_offer(peer(self), show); }
- (void)setCapturing:(BOOL)active { bs_set_capturing(peer(self), active); }
- (void)loadImage:(NSImage *)image {
    bloodshot_Bounds empty = {0};
    bs_editor_load(peer(self), (__bridge bloodshot_Image *)image, &empty);
}
- (void)configureFlow:(BOOL)enabled { bs_configure_flow(peer(self), enabled); }
- (void)suspend { bs_suspend(peer(self)); }
- (void)editCard:(Mark *)mark { bs_edit_card(peer(self), (__bridge bloodshot_NativeMark *)mark); }
- (void)finishCard:(BOOL)apply { bs_finish_card(peer(self), apply); }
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
    NSString *path = @"temporary folder/capture.png";
    NSArray *full = captureArguments(FullScreen, path);
    NSArray *area = captureArguments(Area, path);
    NSArray *window = captureArguments(WindowCapture, path);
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
    bloodshot_Receiver *delegate = (__bridge bloodshot_Receiver *)NSApp.delegate;
    bloodshot_Combo choices[ShortcutCount];
    bool active[ShortcutCount] = {true, true, true};
    for (Shortcut i = FullScreen; i <= WindowCapture; i++)
        choices[i] = bs_preferred(i, NSNotFound, NSNotFound);
    bs_shortcuts(delegate, choices, ShortcutCount, active, ShortcutCount);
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
        NSString *expected = [NSString stringWithFormat:@"⇧⌘%ld", (long)i + 1];
        NSRect rect = [self convertRect:button.bounds fromView:button];
        NSCAssert(NSContainsRect(self.bounds, rect) && NSMinY(rect) > NSMaxY(self.bsWelcome.frame) &&
                      NSMaxY(rect) < NSMinY(self.bsLoginOffer.frame),
                  @"%@ outside welcome %@: %@", captureNames[i], NSStringFromRect(self.bsWelcome.frame),
                  NSStringFromRect(rect));
        NSCAssert(button.tag == i && button.action == @selector(performControl:) && button.target == self &&
                      button.image && [button.shortcut isEqual:expected] && [button.toolTip hasSuffix:expected],
                  @"missing capture action for %@", captureNames[i]);
        NSCAssert([self.captureMenu itemAtIndex:i].tag == i, @"editor menu action mismatch");
    }
    choices[FullScreen].key = 0;
    active[FullScreen] = false;
    bs_shortcuts(delegate, choices, ShortcutCount, active, ShortcutCount);
    NSCAssert(![self launchButton:FullScreen].shortcut.length &&
                  [[self launchButton:FullScreen].toolTip isEqual:@"Capture the main display"],
              @"disabled shortcut still visible");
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
    NSCAssert(!self.hasUnsavedChanges && bs_update_busy(delegate), @"protect the first shot, even without edits");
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
    NSCAssert(editorSession(self)->copied_at == pb.changeCount && !bs_update_busy(delegate),
              @"copied PNG must survive a restart");
    [pb clearContents];
    [pb setString:@"Other app" forType:NSPasteboardTypeString];
    NSInteger replaced = pb.changeCount;
    NSCAssert(bs_update_busy(delegate) && pb.changeCount == replaced &&
                  [[pb stringForType:NSPasteboardTypeString] isEqual:@"Other app"],
              @"a later copy must protect the screenshot without restoring the previous clipboard");
    NSCAssert([self writeImage] && !bs_update_busy(delegate),
              @"an explicit new copy must permit a restart again");
    [self.bsUnits performClick:nil];
    NSCAssert(self.hasUnsavedChanges && [self.bsUnits.title isEqual:@"2×  pt"] &&
                  [[self.bsMarks.lastObject dimension:(*editorSession(self)).points] isEqual:@"25 pt"],
              @"switching units changes the exported gap labels");
    [self.bsUnits performClick:nil];
    NSCAssert([self.bsUnits.title isEqual:@"1×  px"], @"the units button must refresh without a resize");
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
                  testSave.exported && !testSave.copied_at && [[NSData dataWithContentsOfURL:file] isEqual:image],
              @"a file export must not depend on clipboard ownership");
    NSCAssert(bs_copy_image(&testSave, (__bridge bloodshot_Pasteboard *)pb, (__bridge bloodshot_Encoded *)image) &&
                  !testSave.copied_at, @"copy must preserve the previous save of the same image");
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
    menuCopy(self);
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
    // Give AppKit a turn to close its automatic group before the next click.
    // Manually ending it leaves its scheduled endUndoGrouping outstanding.
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.01]];
    NSCAssert(!self.window.undoManager.groupingLevel, @"unfinished gesture group");
    self.window.undoManager.groupsByEvent = NO;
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
    self.window.undoManager.groupsByEvent = YES;
    NSCAssert(!self.bsWriter && [self.bsMarks.lastObject.text isEqual:@"Align here"], @"Return must apply the label");
    [self undoEdit];
    NSCAssert([self.png isEqual:withPin], @"undo must restore the numbered pin");
    [self dragFrom:P(750, 105) to:P(750, 105)];
    [self.bsWriter insertText:@"Draft" replacementRange:self.bsWriter.selectedRange];
    NSCAssert(bs_update_busy((__bridge bloodshot_Receiver *)NSApp.delegate), @"do not interrupt a draft");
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
    // Drive the real background Vision request, including the main-thread
    // change-count check. The test only ever writes its private board.
    for (NSNumber *changed in @[@NO, @YES]) {
        bs_recognize(peer(self), (__bridge bloodshot_Image *)crop);
        NSCAssert([self.bsHint.stringValue hasPrefix:@"Reading"] && held(self, "bsRecognition") &&
                      bs_update_busy(delegate), @"let pending OCR finish before restart");
        if (changed.boolValue) {
            [pb clearContents];
            [pb setString:@"Later copy" forType:NSPasteboardTypeString];
        }
        waitUntil(^BOOL{ return ![self.bsHint.stringValue hasPrefix:@"Reading"]; });
        NSString *expected = changed.boolValue ? @"Later copy" : recognized;
        NSCAssert(!held(self, "bsRecognition") && [[pb stringForType:NSPasteboardTypeString] isEqual:expected],
                  @"unexpected OCR pasteboard write: %@", self.bsHint.stringValue);
    }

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
    NSInteger previous = pb.changeCount;
    NSCAssert(menuCopy(self) && pb.changeCount > previous && closes == 0 &&
                  [[pb dataForType:NSPasteboardTypePNG] isEqual:withPin], @"Command-C must copy the edited PNG");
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

#define CountOf(a) (sizeof(a) / sizeof((a)[0]))
_Static_assert(CountOf(((bloodshot_HotKeys *)0)->combos) == ShortcutCount, "missing capture mode");

@protocol TestDelegate <NSObject, NSApplicationDelegate, NSWindowDelegate>
- (void)prepareEditor;
@end

// Finish AppKit launch before attaching the app delegate. This exercises the
// native control tree without installing hotkeys or starting a live capture.
static id<TestDelegate> testApp(void) {
    [NSApp finishLaunching];
    bs_register_views();
    NSCAssert(!blood_last_trap_code(), @"Blood classes: %s", blood_last_trap_msg());
    bs_register_app();
    NSCAssert(!blood_last_trap_code(), @"Blood delegate: %s", blood_last_trap_msg());
    id<TestDelegate> app = [NSClassFromString(@"BSApp") new];
    NSApp.delegate = app;
    bs_bootstrap((__bridge bloodshot_Receiver *)app);
    NSCAssert(!blood_last_trap_code(), @"Blood menus: %s", blood_last_trap_msg());
    return app;
}

// Normal smoke tests never contact GitHub. The separate --live-updates
// command tests the real menu target, main run loop, cancellation and retry.
static void smokeUpdates(id<TestDelegate> owner, BOOL live) {
    bloodshot_Receiver *app = (__bridge bloodshot_Receiver *)owner;
    NSMenu *tray = held(owner, "bsTray");
    NSMenu *appMenu = [NSApp.mainMenu itemAtIndex:0].submenu;
    NSMenuItem *check = [appMenu itemWithTitle:@"Check for Updates…"];
    NSMenuItem *other = [tray itemWithTitle:check.title];
    NSCAssert(check.target == owner && check.action == NSSelectorFromString(@"checkForUpdates:") &&
              other.target == owner && other.action == check.action, @"missing update command");
    NSCAssert(!held(owner, "bsUpdates") && !held(owner, "bsUpdateTimer") && !bs_update_busy(app),
              @"launch must not check for updates");
    NSView *editor = held(owner, "bsEditor");
    editorSession(editor)->capturing = true;
    NSCAssert(bs_update_busy(app), @"the capture must veto an update");
    editorSession(editor)->capturing = false;
    if (!live) return;

    NSCAssert([NSApp sendAction:check.action to:owner from:check], @"manual update action");
    NSWindow *panel = held(owner, "bsUpdates");
    NSTimer *first = held(owner, "bsUpdateTimer");
    NSCAssert(first.valid && panel && !panel.visible, @"test must check without showing the panel");
    [panel close];
    NSCAssert(!first.valid && !held(owner, "bsUpdateTimer"), @"panel close did not cancel");
    [NSApp sendAction:other.action to:owner from:other];
    NSTimer *retry = held(owner, "bsUpdateTimer");
    NSCAssert(retry.valid && retry != first, @"could not retry");
    [NSApp sendAction:NSSelectorFromString(@"pollUpdates:") to:owner from:first];
    NSCAssert(retry == held(owner, "bsUpdateTimer"), @"a late timer must not poll the new request");
    [NSApp sendAction:other.action to:owner from:other];
    NSCAssert(retry == held(owner, "bsUpdateTimer"), @"duplicate check");
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:35];
    while (held(owner, "bsUpdateTimer") && deadline.timeIntervalSinceNow > 0)
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.05]];
    NSURL *url = held(owner, "bsReleaseURL");
    saveSnapshot(panel, @"build/release-notes.png");
    NSCAssert(!retry.valid && !held(owner, "bsUpdateTimer") && !blood_last_trap_code() &&
                  [url.absoluteString hasPrefix:@"https://github.com/cyriltovena/bloodshot/releases/tag/"],
              @"manual check failed: %s", blood_last_trap_msg());
    printf("Manual update, cancel, retry and release link OK (%s)\n", url.absoluteString.UTF8String);
    [panel close];
}

static BOOL loginLaunch(NSAppleEventDescriptor *event) {
    return bs_login_launch((__bridge bloodshot_Receiver *)event);
}

static BOOL simulateAccess(bloodshot_Receiver *app, BOOL granted, BOOL (^request)(void)) {
    bloodshot_CaptureDecision decision = bs_access_decision(app, granted, bloodshot_AccessEvent_Check);
    if (decision == bloodshot_CaptureDecision_Request)
        decision = bs_access_decision(app, request(), bloodshot_AccessEvent_Response);
    return decision == bloodshot_CaptureDecision_Capture;
}

static void smokeMenus(id<TestDelegate> owner) {
    bloodshot_Receiver *app = (__bridge bloodshot_Receiver *)owner;
    NSView *editor = held(owner, "bsEditor");
    NSMenu *tray = held(owner, "bsTray");
    NSMenu *fileMenu = held(owner, "bsFileMenu");
    NSMenuItem *trayLogin = held(owner, "bsTrayLogin");
    for (NSMenu *menu in @[ NSApp.mainMenu, tray, editor.captureMenu ]) {
        for (NSMenuItem *section in menu.itemArray) {
            NSArray *items = section.submenu ? section.submenu.itemArray : @[ section ];
            // AppKit inserts its own submenus (for example AutoFill).
            for (NSMenuItem *item in items)
                if (item.target == editor || item.target == owner || item.target == NSApp)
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
    NSCAssert(simulateAccess(app, YES, deny) && requests == 0 && !((AccessPanel *)held(owner, "bsCaptureHelp")),
              @"existing access must not prompt");
    NSCAssert(!simulateAccess(app, NO, deny) && ((AccessPanel *)held(owner, "bsCaptureHelp")) && !held(owner, "bsSettings") && requests == 1,
              @"blocked capture opened Settings or started a capture");
    AccessPanel *hint = ((AccessPanel *)held(owner, "bsCaptureHelp"));
    bs_screen_status(app, AccessWaiting);
    saveSnapshot(hint, @"build/access.png");
    smokeGuide(app, hint);
    saveSnapshot(hint, @"build/allowed.png");
    NSCAssert(!simulateAccess(app, NO, deny) && ((AccessPanel *)held(owner, "bsCaptureHelp")) == hint && !held(owner, "bsSettings") &&
                  requests == 1,
              @"repeated capture asked again or created a second access hint");
    NSCAssert(simulateAccess(app, YES, deny) && !((AccessPanel *)held(owner, "bsCaptureHelp")).visible && requests == 1,
              @"allowed capture left access UI visible");
    id fresh = [NSClassFromString(@"BSApp") new];
    bloodshot_Receiver *firstLaunch = (__bridge bloodshot_Receiver *)fresh;
    BOOL (^allow)(void) = ^BOOL {
        requests++;
        NSCAssert(!simulateAccess(firstLaunch, NO, deny),
                  @"capture reentered the permission prompt");
        return YES;
    };
    NSCAssert(simulateAccess(firstLaunch, NO, allow) && requests == 2 && !held(fresh, "bsSettings"),
              @"newly granted access should continue the capture");
    NSAppleEventDescriptor *event = [NSAppleEventDescriptor appleEventWithEventClass:kCoreEventClass
                                                                             eventID:kAEOpenApplication
                                                                    targetDescriptor:nil
                                                                            returnID:kAutoGenerateReturnID
                                                                       transactionID:kAnyTransactionID];
    NSCAssert(!loginLaunch(nil) && !loginLaunch(event), @"manual launch must open the editor");
    [event setParamDescriptor:[NSAppleEventDescriptor descriptorWithEnumCode:keyAELaunchedAsLogInItem]
                   forKeyword:keyAEPropData];
    NSCAssert(loginLaunch(event) && ![owner applicationShouldTerminateAfterLastWindowClosed:NSApp],
              @"login must leave the app in the menu bar");
    for (NSMenu *menu in @[ tray, fileMenu, editor.captureMenu ]) {
        for (Shortcut i = FullScreen; i <= WindowCapture; i++) {
            NSMenuItem *item = [menu itemAtIndex:i];
            NSCAssert(item.target == editor && item.action == @selector(capture:) && item.tag == i &&
                          [item.title isEqual:captureNames[i]],
                      @"capture menu mismatch");
        }
    }
    NSPanel *settings = (__bridge NSPanel *)bs_build_settings(app);
    bloodshot_PanelControls preferences = *(bloodshot_PanelControls *)valueSlot(owner, "_preferences");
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
    NSSwitch *automatic = panelControl(&preferences, bloodshot_Part_AutomaticUpdates, 0);
    NSCAssert(automatic.target == owner && automatic.action == NSSelectorFromString(@"toggleAutomaticUpdates:") &&
                  automatic.state == NSControlStateValueOff, @"automatic updates must require opt-in");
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
                  keyChoices.count == 18 && modChoices.count == 6 &&
                  [keyChoices.firstObject isEqual:@"Off"] && [keyChoices.lastObject isEqual:@"P"],
              @"settings controls must match their Blood catalogs");
    NSCAssert(ShortcutCount == 3 &&
                  [tray itemWithTitle:@"Copy Image"].action == @selector(copyImage) &&
                  NSMinY(windowKey.frame) > NSMaxY(warning.frame),
              @"capture shortcuts and copy");
    NSCAssert(closeOnCopySwitch.target == owner && closeOnCopySwitch.action == @selector(toggleCloseOnCopy:) &&
                  closeOnCopySwitch.state ==
                      [NSUserDefaults.standardUserDefaults boolForKey:closeOnCopyKey] &&
                  [[[NSUserDefaults.standardUserDefaults volatileDomainForName:NSRegistrationDomain]
                      objectForKey:closeOnCopyKey] boolValue],
              @"Close Editor After Copy must default on and show the saved setting");
    bs_display_login(app, SMAppServiceStatusEnabled);
    NSCAssert(trayLogin.state && loginSwitch.state && reviewLogin.hidden, @"login on");
    bs_display_login(app, SMAppServiceStatusRequiresApproval);
    NSCAssert(!trayLogin.state && [trayLogin.title isEqual:@"Review Login Items…"] &&
                  loginSwitch.hidden && !reviewLogin.hidden, @"login needs approval");
    for (NSNumber *inactive in @[ @(SMAppServiceStatusNotRegistered), @(SMAppServiceStatusNotFound) ]) {
        bs_display_login(app, inactive.integerValue);
        NSCAssert(!trayLogin.state && !loginSwitch.state && !loginSwitch.hidden && reviewLogin.hidden,
                  @"login off");
    }
    bs_screen_status(app, AccessReady);
    NSCAssert(revealApp.hidden && !held(owner, "bsAccessTimer") && [screenHint.stringValue containsString:@"Allowed"],
              @"granted access must stop permission checks");
    bs_screen_status(app, AccessWaiting);
    NSCAssert(!revealApp.hidden && reviewScreen.action == @selector(showAccessGuide),
              @"missing screen access recovery actions");
    for (Shortcut i = FullScreen; i < ShortcutCount; ++i) {
        bloodshot_Combo choice = bs_preferred(i, NSNotFound, NSNotFound);
        NSCAssert([keyChoices[choice.key] isEqual:@(i + 1).stringValue] &&
                      [modChoices[choice.modifiers] isEqual:@"⇧⌘"], @"wrong default for %@", captureNames[i]);
        NSCAssert(!bs_register_mode(app, i, &choice) &&
                      !bs_hotkeys(app).combos[i].key,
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
    bloodshot_Combo choices[] = {off, area, bad};
    bool active[] = {false, true, false};
    NSEventModifierFlags mask = NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption;
    bs_shortcuts(app, choices, CountOf(choices), active, CountOf(active));
    bloodshot_Combo shown = bs_selected_combo(&preferences, Area);
    NSCAssert(shown.key == area.key && shown.modifiers == area.modifiers &&
                  [warning.stringValue isEqual:@"Unavailable: ⇧⌘3. Choose another shortcut."],
              @"settings must match the registration result in the menus");
    for (NSMenu *menu in @[ tray, fileMenu, editor.captureMenu ]) {
        NSMenuItem *item = [menu itemAtIndex:Area];
        NSCAssert([item.keyEquivalent isEqual:@"s"] && item.keyEquivalentModifierMask == mask &&
                      ![menu itemAtIndex:FullScreen].keyEquivalent.length &&
                      [[menu itemAtIndex:WindowCapture].title hasSuffix:@"(unavailable)"],
                  @"capture menu key equivalents");
    }
    choices[Area] = (bloodshot_Combo){.key = 1, .modifiers = -1};
    bs_shortcuts(app, choices, CountOf(choices), active, CountOf(active));
    NSMenuItem *invalid = [tray itemAtIndex:Area];
    NSCAssert(!blood_last_trap_code() && !invalid.keyEquivalent.length && !invalid.keyEquivalentModifierMask,
              @"an invalid modifier must clear the old menu binding");
    bs_refresh_shortcuts(app);
    bloodshot_Motion disabled = playback();
    disabled.enabled = disabled.adjustable = disabled.preview = false;
    bs_panel_motion(&preferences, &disabled);
    NSButton *effect = panelControl(&preferences, bloodshot_Part_Effect, 0);
    NSButton *preview = panelControl(&preferences, bloodshot_Part_PreviewMotion, 0);
    NSCAssert(!effect.enabled && effect.state == disabled.selected[0] && !speed.enabled && !preview.enabled,
              @"disabling animations must preserve each selection");
    bs_refresh_motion(app);
    bloodshot_Combo current = bs_selected_combo(&preferences, Area);
    NSCAssert(!current.key && !current.modifiers && speed.selectedSegment == playback().speed,
              @"shortcut or speed control has a stale value");
    saveSnapshot(settings, @"build/settings.png");
}
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        BOOL live = argc == 2 && !strcmp(argv[1], "--live-updates");
        if (!live && (argc != 2 || strcmp(argv[1], "--smoke")))
            return 2;
        [HiddenEditorApp sharedApplication];
        @try {
            id<TestDelegate> owner = testApp();
            smokeUpdates(owner, live);
            if (live) return 0;
            smokeMenus(owner);
            NSView *editor = held(owner, "bsEditor");
            NSCAssert(!held(owner, "bsWindow") && !editor.window, @"menu bar launch must defer the editor");
            smokeCaptureCancel(editor);
            NSCAssert(!held(owner, "bsWindow") && !editor.window, @"cancel at login must leave the window deferred");
            [owner prepareEditor];
            NSCAssert(!blood_last_trap_code(), @"Blood editor: %s", blood_last_trap_msg());
            smokeShortcut(editor);
            @autoreleasepool { smokeCrossedRulers(); }
            [FlowChecks smoke];
            [editor smoke];
            smokeCaptureCancel(editor);
            [FlowChecks checkView];
            NSCAssert(NSApp.activationPolicy == NSApplicationActivationPolicyAccessory && !held(owner, "bsStatusItem"),
                      @"tests must stay out of the Dock and menu bar");
        } @catch (NSException *exception) {
            fprintf(stderr, "%s\n%s\n", exception.reason.UTF8String, exception.callStackSymbols.description.UTF8String);
            return 1;
        }
        puts("Native export OK");
    }
    return 0;
}

#import "Access.h"
#import "Capture.h"

@interface BundleCard : NSView <NSDraggingSource>
@property(nonatomic) BOOL ready;
@end

@implementation BundleCard {
    NSImage *icon;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame]))
        return nil;
    icon = [NSBundle.mainBundle imageForResource:@"Bloodshot.icns"];
    self.toolTip = NSBundle.mainBundle.bundlePath;
    self.accessibilityElement = YES;
    self.accessibilityRole = NSAccessibilityGroupRole;
    self.accessibilityLabel = NSBundle.mainBundle.bundleURL.lastPathComponent;
    return self;
}
- (void)setReady:(BOOL)ready {
    _ready = ready;
    self.accessibilityHelp = ready ? @"Screen access granted" : @"Drag this app into System Settings";
    [self.window invalidateCursorRectsForView:self];
    self.needsDisplay = YES;
}
- (void)drawRect:(NSRect)dirty {
    bloodshot_Bounds bounds = bloodRect(self.bounds);
    bs_guide_card(&bounds, _ready, (__bridge bloodshot_Image *)icon,
                  (__bridge bloodshot_NativeString *)self.accessibilityLabel);
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event {
    return YES;
}
- (BOOL)mouseDownCanMoveWindow {
    return NO;
}
- (void)resetCursorRects {
    if (!_ready)
        [self addCursorRect:self.bounds cursor:NSCursor.openHandCursor];
}
- (void)mouseDown:(NSEvent *)event {
    // Wait for a drag, so a click can bring the panel forward without moving a file.
}
- (NSDraggingItem *)itemAtPoint:(NSPoint)point {
    // Settings needs the .app URL, even when the drag starts on the icon.
    NSDraggingItem *item = [[NSDraggingItem alloc] initWithPasteboardWriter:NSBundle.mainBundle.bundleURL];
    [item setDraggingFrame:NSMakeRect(point.x - 32, point.y - 32, 64, 64) contents:icon];
    return item;
}
- (void)mouseDragged:(NSEvent *)event {
    if (_ready)
        return;
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    [self beginDraggingSessionWithItems:@[ [self itemAtPoint:p] ] event:event source:self];
}
- (NSDragOperation)draggingSession:(NSDraggingSession *)session
    sourceOperationMaskForDraggingContext:(NSDraggingContext)context {
    return context == NSDraggingContextOutsideApplication
               ? NSDragOperationCopy | NSDragOperationGeneric | NSDragOperationLink
               : NSDragOperationNone;
}
@end

static NSPoint beside(NSRect settings, NSSize panel, NSRect screen) {
    bloodshot_Bounds prefs = bloodRect(settings), visible = bloodRect(screen);
    return nativePoint(bs_guide(&prefs, panel.width, panel.height, &visible));
}

@implementation AccessPanel {
    BundleCard *card;
    NSTextField *status, *instruction, *detail, *checked;
    NSButton *open;
}
- (instancetype)init {
    self = [super initWithContentRect:NSMakeRect(0, 0, 390, 326)
                            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                                      NSWindowStyleMaskFullSizeContentView
                              backing:NSBackingStoreBuffered
                                defer:NO];
    if (!self)
        return nil;
    self.title = @"Bloodshot Screen Recording";
    self.titleVisibility = NSWindowTitleHidden;
    self.titlebarAppearsTransparent = YES;
    self.movableByWindowBackground = YES;
    self.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    self.backgroundColor = [NSColor colorWithSRGBRed:.13 green:.045 blue:.075 alpha:1];
    self.releasedWhenClosed = NO;
    self.hidesOnDeactivate = NO;
    self.floatingPanel = YES;
    self.level = NSFloatingWindowLevel;
    self.collectionBehavior =
        NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorFullScreenAuxiliary;
    bloodshot_Model state = {.width = NSWidth(self.contentView.bounds), .height = NSHeight(self.contentView.bounds),
                             .screen = bloodshot_Screen_Guide};
    Element nodes[MaxElements];
    NSUInteger count = presentScene(state, NULL, 0, nodes).count;
    card = [[BundleCard alloc] initWithFrame:NSZeroRect];
    for (NSUInteger i = 0; i < count; i++) {
        const Element *e = &nodes[i];
        bloodshot_NativeView *view = bs_guide_view((__bridge bloodshot_Receiver *)self,
                                                    (__bridge bloodshot_NativeView *)self.contentView,
                                                    (__bridge bloodshot_NativeView *)card, e, state.height);
        NSCAssert(view, @"Missing guide control: %s", blood_last_trap_msg());
        switch (e->action.part) {
        case bloodshot_Part_GuideStatus: status = (__bridge NSTextField *)view; break;
        case bloodshot_Part_GuideIntro: instruction = (__bridge NSTextField *)view; break;
        case bloodshot_Part_GuideDetail: detail = (__bridge NSTextField *)view; break;
        case bloodshot_Part_GuideChecked: checked = (__bridge NSTextField *)view; break;
        case bloodshot_Part_Access: open = (__bridge NSButton *)view; break;
        default: break;
        }
    }
    [self center];
    return self;
}
- (void)displayAccess:(const bloodshot_AccessInfo *)info {
    BOOL ready = info->allowed;
    card.ready = ready;
    status.textColor = ready ? NSColor.systemGreenColor : NSColor.systemOrangeColor;
    status.stringValue = uiText(info->status);
    instruction.stringValue = uiText(info->instruction);
    detail.stringValue = uiText(info->detail);
    open.title = ready ? @"Done" : @"Open System Settings…";
    open.action = ready ? @selector(performClose:) : @selector(openPrivacySettings);
    NSString *time = [NSDateFormatter localizedStringFromDate:NSDate.date
                                                    dateStyle:NSDateFormatterNoStyle
                                                    timeStyle:NSDateFormatterMediumStyle];
    checked.stringValue = [NSString
        stringWithFormat:ready ? @"Verified at %@" : @"Checked at %@   ·   Updates every 2 seconds", time];
}
- (void)reveal {
    [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ NSBundle.mainBundle.bundleURL ]];
}
- (void)openPrivacySettings {
    NSURL *url = [NSURL
        URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"];
    if (![NSWorkspace.sharedWorkspace openURL:url]) {
        detail.stringValue =
            @"In System Settings, open Privacy & Security, then Screen & System Audio Recording.";
        return;
    }
    [self performSelector:@selector(alignToSettings) withObject:nil afterDelay:.5];
}
- (void)alignToSettings {
    if (!self.visible)
        return;
    // Only the Settings window's geometry is needed. No screen pixels or Accessibility access.
    pid_t pid = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.systempreferences"]
                    .firstObject.processIdentifier;
    if (pid <= 0)
        return;
    NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(
        kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID));
    for (NSDictionary *info in windows) {
        if ([info[(__bridge NSString *)kCGWindowOwnerPID] intValue] != pid ||
            [info[(__bridge NSString *)kCGWindowLayer] intValue] != 0)
            continue;
        NSRect rect;
        if (!CGRectMakeWithDictionaryRepresentation(
                (__bridge CFDictionaryRef)info[(__bridge NSString *)kCGWindowBounds], &rect) ||
            NSWidth(rect) < 360 || NSHeight(rect) < 240)
            continue;
        bloodshot_Bounds window = bloodRect(rect);
        rect = nativeRect(bs_screen_rect(&window));
        [self setFrameOrigin:beside(rect, self.frame.size, shotScreen(rect).visibleFrame)];
        return;
    }
}
- (void)smoke {
    bloodshot_AccessInfo info = bs_access(AccessWaiting);
    [self displayAccess:&info];
    NSDraggingItem *item = [card itemAtPoint:NSMakePoint(90, 40)];
    id<NSPasteboardWriting> writer = item.item;
    NSString *url = [writer pasteboardPropertyListForType:NSPasteboardTypeFileURL];
    NSCAssert([url isEqual:NSBundle.mainBundle.bundleURL.absoluteString],
              @"drag must carry the app bundle's file URL");
    NSCAssert(!card.ready && open.action == @selector(openPrivacySettings) &&
                  [open.keyEquivalent isEqual:@"\r"] && status.alignment == NSTextAlignmentRight,
              @"missing setup action or misplaced status");
    NSRect display = NSMakeRect(-1440, 100, 1440, 900);
    for (NSNumber *x in @[ @(-1410), @(-780) ]) {
        NSRect prefs = NSMakeRect(x.doubleValue, 180, 640, 660);
        NSRect panel = {beside(prefs, self.frame.size, display), self.frame.size};
        NSCAssert(NSContainsRect(display, panel) && !NSIntersectsRect(panel, prefs),
                  @"guide must stay beside System Settings");
    }
    info = bs_access(AccessRestart);
    [self displayAccess:&info];
    NSCAssert([detail.stringValue containsString:@"reopen"], @"no restart instructions");
    info = bs_access(AccessReady);
    [self displayAccess:&info];
    NSCAssert(card.ready && open.action == @selector(performClose:) &&
                  [checked.stringValue containsString:@"Verified"],
              @"missing access confirmation");
}
@end

#import "Access.h"
#import "Capture.h"

static NSColor *accent(void) { return [NSColor colorWithSRGBRed:1 green:.22 blue:.32 alpha:1]; }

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
    NSColor *ink = _ready ? NSColor.systemGreenColor : accent();
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 1, 1)
                                                         xRadius:14
                                                         yRadius:14];
    [[ink colorWithAlphaComponent:.09] setFill];
    [path fill];
    [[ink colorWithAlphaComponent:.45] setStroke];
    [path stroke];
    [icon drawInRect:NSMakeRect(10, 10, 56, 56)];
    [NSBundle.mainBundle.bundleURL.lastPathComponent
           drawAtPoint:NSMakePoint(74, 39)
        withAttributes:@{
            NSFontAttributeName : [NSFont systemFontOfSize:15 weight:NSFontWeightSemibold],
            NSForegroundColorAttributeName : NSColor.labelColor
        }];
    NSString *hint = _ready ? @"Screen access granted" : @"Drag to System Settings";
    [hint drawAtPoint:NSMakePoint(74, 20)
        withAttributes:@{
            NSFontAttributeName : [NSFont systemFontOfSize:12],
            NSForegroundColorAttributeName : NSColor.secondaryLabelColor
        }];
    NSImage *mark = [NSImage imageWithSystemSymbolName:_ready ? @"checkmark.circle" : @"hand.draw"
                              accessibilityDescription:nil];
    mark = [mark
        imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[ ink ]]];
    [mark drawInRect:NSMakeRect(NSWidth(self.bounds) - 42, 27, 24, 22)];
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
    CGFloat left = NSMinX(settings) - panel.width - 12, right = NSMaxX(settings) + 12;
    CGFloat x = left >= NSMinX(screen) ? left : right;
    if (x + panel.width > NSMaxX(screen))
        x = NSMinX(screen);
    CGFloat y = NSMidY(settings) - panel.height / 2;
    return NSMakePoint(x, MAX(NSMinY(screen), MIN(round(y), NSMaxY(screen) - panel.height)));
}

@implementation AccessPanel {
    BundleCard *card;
    NSTextField *status, *instruction, *detail, *checked;
    NSButton *open;
}
- (NSTextField *)line:(NSRect)frame size:(CGFloat)size {
    NSTextField *field = [NSTextField wrappingLabelWithString:@""];
    field.font = [NSFont systemFontOfSize:size];
    field.frame = frame;
    [self.contentView addSubview:field];
    return field;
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
    NSTextField *heading = [self line:NSMakeRect(22, 255, 242, 29) size:21];
    heading.font = [NSFont boldSystemFontOfSize:21];
    heading.stringValue = @"Screen Recording";
    status = [self line:NSMakeRect(246, 260, 121, 19) size:12];
    status.alignment = NSTextAlignmentRight;
    status.font = [NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    instruction = [self line:NSMakeRect(22, 212, 346, 39) size:13];
    card = [[BundleCard alloc] initWithFrame:NSMakeRect(22, 127, 346, 76)];
    [self.contentView addSubview:card];
    detail = [self line:NSMakeRect(22, 77, 346, 39) size:12];
    detail.textColor = NSColor.secondaryLabelColor;
    checked = [self line:NSMakeRect(22, 14, 346, 16) size:11];
    checked.textColor = NSColor.secondaryLabelColor;
    NSButton *locate = [NSButton buttonWithTitle:@"Show in Finder" target:self action:@selector(reveal)];
    locate.frame = NSMakeRect(20, 40, 135, 32);
    [self.contentView addSubview:locate];
    open = [NSButton buttonWithTitle:@"Open System Settings…"
                              target:self
                              action:@selector(openPrivacySettings)];
    open.bezelColor = [NSColor colorWithSRGBRed:.85 green:.09 blue:.21 alpha:1];
    open.frame = NSMakeRect(166, 40, 204, 32);
    open.keyEquivalent = @"\r";
    [self.contentView addSubview:open];
    [self center];
    return self;
}
- (void)displayAccess:(ScreenAccess)access {
    BOOL ready = access != AccessWaiting;
    card.ready = ready;
    status.textColor = ready ? NSColor.systemGreenColor : NSColor.systemOrangeColor;
    status.stringValue = ready ? @"✓  Allowed" : @"●  Waiting";
    instruction.stringValue =
        ready ? @"macOS allows this copy of Bloodshot to capture your screen."
              : @"Open Screen & System Audio Recording. Drag the app below into the list and turn it on.";
    detail.stringValue =
        !ready ? @"Already on? Remove the old Bloodshot entry first. Then drag this copy into the list."
        : access == AccessRestart
            ? @"Save your edits. Quit and reopen Bloodshot to use the new permission."
            : @"Use a capture shortcut when you’re ready. Bloodshot only captures when you ask.";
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
        rect.origin.y = NSMaxY(NSScreen.screens.firstObject.frame) - NSMaxY(rect);
        [self setFrameOrigin:beside(rect, self.frame.size, shotScreen(rect).visibleFrame)];
        return;
    }
}
- (void)smoke {
    [self displayAccess:AccessWaiting];
    NSDraggingItem *item = [card itemAtPoint:NSMakePoint(90, 40)];
    id<NSPasteboardWriting> writer = item.item;
    NSString *url = [writer pasteboardPropertyListForType:NSPasteboardTypeFileURL];
    NSCAssert([url isEqual:NSBundle.mainBundle.bundleURL.absoluteString],
              @"drag must carry the app bundle's file URL");
    NSCAssert(!card.ready && open.action == @selector(openPrivacySettings), @"missing setup action");
    NSRect display = NSMakeRect(-1440, 100, 1440, 900);
    for (NSNumber *x in @[ @(-1410), @(-780) ]) {
        NSRect prefs = NSMakeRect(x.doubleValue, 180, 640, 660);
        NSRect panel = {beside(prefs, self.frame.size, display), self.frame.size};
        NSCAssert(NSContainsRect(display, panel) && !NSIntersectsRect(panel, prefs),
                  @"guide must stay beside System Settings");
    }
    [self displayAccess:AccessRestart];
    NSCAssert([detail.stringValue containsString:@"reopen"], @"no restart instructions");
    [self displayAccess:AccessReady];
    NSCAssert(card.ready && open.action == @selector(performClose:) &&
                  [checked.stringValue containsString:@"Verified"],
              @"missing access confirmation");
}
@end

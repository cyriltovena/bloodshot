#import "Access.h"
#import "Capture.h"

static NSPoint beside(NSRect settings, NSSize panel, NSRect screen) {
    bloodshot_Bounds prefs = bloodRect(settings), visible = bloodRect(screen);
    return nativePoint(bs_guide(&prefs, panel.width, panel.height, &visible));
}

void smokeGuide(AccessPanel *panel) {
    bloodshot_NativeWindow *win = (__bridge bloodshot_NativeWindow *)panel;
    bloodshot_PanelControls views = bs_guide_views(win);
    bloodshot_NativeView *card = bs_panel_control(&views, bloodshot_Part_GuideCard, 0);
    NSButton *open = panelControl(&views, bloodshot_Part_Access, 0);
    NSTextField *status = panelControl(&views, bloodshot_Part_GuideStatus, 0);
    NSTextField *detail = panelControl(&views, bloodshot_Part_GuideDetail, 0);
    NSTextField *checked = panelControl(&views, bloodshot_Part_GuideChecked, 0);
    bloodshot_AccessInfo info = bs_access(AccessWaiting);
    bs_display_access(win, &info);
    NSDraggingItem *item = (__bridge NSDraggingItem *)bs_drag_item(card, &(bloodshot_Point){90, 40});
    id<NSPasteboardWriting> writer = item.item;
    NSString *url = [writer pasteboardPropertyListForType:NSPasteboardTypeFileURL];
    NSCAssert([url isEqual:NSBundle.mainBundle.bundleURL.absoluteString],
              @"drag must carry the app bundle's file URL");
    NSCAssert(!bs_guide_ready(card) && open.action == @selector(openPrivacySettings) &&
                  [open.keyEquivalent isEqual:@"\r"] && status.alignment == NSTextAlignmentRight,
              @"missing setup action or misplaced status");
    NSRect display = NSMakeRect(-1440, 100, 1440, 900);
    for (NSNumber *x in @[ @(-1410), @(-780) ]) {
        NSRect prefs = NSMakeRect(x.doubleValue, 180, 640, 660);
        NSRect placed = {beside(prefs, panel.frame.size, display), panel.frame.size};
        NSCAssert(NSContainsRect(display, placed) && !NSIntersectsRect(placed, prefs),
                  @"guide must stay beside System Settings");
    }
    info = bs_access(AccessRestart);
    bs_display_access(win, &info);
    NSCAssert([detail.stringValue containsString:@"reopen"], @"no restart instructions");
    info = bs_access(AccessReady);
    bs_display_access(win, &info);
    NSCAssert(bs_guide_ready(card) && open.action == @selector(performClose:) &&
                  [checked.stringValue containsString:@"Verified"],
              @"missing access confirmation");
}

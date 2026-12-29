#import <AppKit/AppKit.h>
#import "bs.h"

static inline NSPoint nativePoint(bloodclip_Point p) { return NSMakePoint(p.x, p.y); }
static inline NSRect nativeRect(bloodclip_Bounds r) { return NSMakeRect(r.x, r.y, r.w, r.h); }
static inline bloodclip_Bounds bloodRect(NSRect r) {
    return (bloodclip_Bounds){NSMinX(r), NSMinY(r), NSWidth(r), NSHeight(r)};
}

// The content view retains the controls for as long as the panel exists.
static inline id panelControl(const bloodclip_PanelControls *panel, bloodclip_Part part, uint32_t index) {
    return (__bridge id)bs_panel_control(panel, part, index);
}

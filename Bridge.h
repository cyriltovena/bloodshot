#import <AppKit/AppKit.h>
#import "bs.h"

static inline NSPoint nativePoint(bloodshot_Point p) { return NSMakePoint(p.x, p.y); }
static inline bloodshot_Point bloodPoint(NSPoint p) { return (bloodshot_Point){p.x, p.y}; }
static inline NSRect nativeRect(bloodshot_Bounds r) { return NSMakeRect(r.x, r.y, r.w, r.h); }
static inline bloodshot_Bounds bloodRect(NSRect r) {
    return (bloodshot_Bounds){NSMinX(r), NSMinY(r), NSWidth(r), NSHeight(r)};
}

static inline NSString *uiText(const uint8_t *bytes) {
    return [NSString stringWithUTF8String:(const char *)bytes];
}

typedef bloodshot_Element Element;
enum { MaxElements = 64 };
static inline bloodshot_Changes presentScene(bloodshot_Model model, const Element *previous, size_t count,
                                             Element *elements) {
    // The Blood ABI validates enum and bool fields even in output slices.
    memset(elements, 0, MaxElements * sizeof(Element));
    bloodshot_Changes changes = bs_frame(&model, previous, count, elements, MaxElements);
    NSCAssert(changes.count && changes.count <= MaxElements, @"Blood UI frame: %llu nodes, %s",
              changes.count, blood_last_trap_msg());
    if (changes.count > MaxElements)
        changes.count = 0;
    return changes;
}

// The content view retains the controls for as long as the panel exists.
static inline id panelControl(const bloodshot_PanelControls *panel, bloodshot_Part part, uint32_t index) {
    return (__bridge id)bs_panel_control(panel, part, index);
}

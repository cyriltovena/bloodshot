#import "Bridge.h"

// The app and the icon builder use the same artwork in unflipped coordinates.
static inline void drawBloodshotIcon(NSRect bounds, BOOL menuBar, CGFloat phase) {
    bloodshot_Bounds frame = bloodRect(bounds);
    bs_icon(&frame, menuBar, phase);
    NSCAssert(!blood_last_trap_code(), @"Blood icon: %s", blood_last_trap_msg());
}

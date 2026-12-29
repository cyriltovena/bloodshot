#import "Bridge.h"

typedef bloodclip_ScreenAccess ScreenAccess;
enum {
    AccessWaiting = bloodclip_ScreenAccess_Waiting,
    AccessReady = bloodclip_ScreenAccess_Ready,
    AccessRestart = bloodclip_ScreenAccess_Restart
};

// This guide stays visible when System Settings takes focus.
@interface AccessPanel : NSPanel
- (void)openPrivacySettings;
@end
void smokeGuide(bloodclip_Receiver *app, AccessPanel *panel);

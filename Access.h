#import "Bridge.h"

typedef bloodshot_ScreenAccess ScreenAccess;
enum {
    AccessWaiting = bloodshot_ScreenAccess_Waiting,
    AccessReady = bloodshot_ScreenAccess_Ready,
    AccessRestart = bloodshot_ScreenAccess_Restart
};

// This guide stays visible when System Settings takes focus.
@interface AccessPanel : NSPanel
- (void)displayAccess:(const bloodshot_AccessInfo *)info;
- (void)openPrivacySettings;
- (void)smoke;
@end

#import <AppKit/AppKit.h>

typedef NS_ENUM(NSInteger, ScreenAccess) { AccessWaiting, AccessReady, AccessRestart };

// This guide stays visible when System Settings takes focus.
@interface AccessPanel : NSPanel
- (void)displayAccess:(ScreenAccess)access;
- (void)openPrivacySettings;
- (void)smoke;
@end

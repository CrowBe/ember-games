#import <UIKit/UIKit.h>

// App Store build only (iOS 15+). The scene life cycle is required by the iOS 27 SDK; the iOS 9
// Theos build never compiles this file, and AppDelegate makes its window itself.
@interface EGSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

#import "AppDelegate.h"
#import "GameViewController.h"
#import "EGSound.h"
#import "EGArt.h"

@implementation AppDelegate

- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)opts {
	[EGSound preload];
	app.idleTimerDisabled = NO;
	// The App Store build uses the scene life cycle (required by the iOS 27 SDK): its Info.plist
	// names EGSceneDelegate, which makes the window. The iOS 9 build has no scenes.
	if ([[NSBundle mainBundle] objectForInfoDictionaryKey:@"UIApplicationSceneManifest"]) return YES;
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 130000
	self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
	self.window.rootViewController = [GameViewController new];
	[self.window makeKeyAndVisible];
#endif
	return YES;
}

- (void)applicationDidReceiveMemoryWarning:(UIApplication *)app {
	[EGArt purge];
}

@end

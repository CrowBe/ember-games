#import "AppDelegate.h"
#import "GameViewController.h"
#import "EGSound.h"
#import "EGArt.h"

@implementation AppDelegate

- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)opts {
	[EGSound preload];
	app.idleTimerDisabled = NO;
	self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
	self.window.rootViewController = [GameViewController new];
	[self.window makeKeyAndVisible];
	return YES;
}

- (void)applicationDidReceiveMemoryWarning:(UIApplication *)app {
	[EGArt purge];
}

@end

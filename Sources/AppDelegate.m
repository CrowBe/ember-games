#import "AppDelegate.h"
@implementation AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)opts {
	self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
	UIViewController *vc = [UIViewController new];
	vc.view.backgroundColor = [UIColor colorWithRed:0.6 green:0.8 blue:1 alpha:1];
	UILabel *l = [[UILabel alloc] initWithFrame:vc.view.bounds];
	l.text = @"❄"; l.font = [UIFont systemFontOfSize:300]; l.textAlignment = NSTextAlignmentCenter;
	l.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[vc.view addSubview:l];
	self.window.rootViewController = vc;
	[self.window makeKeyAndVisible];
	return YES;
}
@end

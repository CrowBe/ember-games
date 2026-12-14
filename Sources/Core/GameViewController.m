#import "GameViewController.h"
#import <SpriteKit/SpriteKit.h>
#import "EGMenuScene.h"

@implementation GameViewController {
	BOOL _presented;
}

- (void)loadView {
	// The window sizes the root view; no screen lookup needed (and none with multiple windows).
	SKView *v = [[SKView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
	v.multipleTouchEnabled = YES;
	v.ignoresSiblingOrder = NO;
	// Launch with `-EGShowFPS YES` (or set the default) to show performance stats.
	BOOL stats = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGShowFPS"];
	v.showsFPS = stats;
	v.showsNodeCount = stats;
	v.showsDrawCount = stats;
	self.view = v;
}

- (void)viewWillLayoutSubviews {
	[super viewWillLayoutSubviews];
	if (_presented) return;
	_presented = YES;
	// Dev hook: `idevicedebug run com.ember.games -EGStartScene EGFishScene` opens a game directly.
	Class start = NSClassFromString([[NSUserDefaults standardUserDefaults] stringForKey:@"EGStartScene"]);
	if (![start isSubclassOfClass:[EGScene class]]) start = [EGMenuScene class];
	[(SKView *)self.view presentScene:[start scene]];
}

- (void)viewDidLayoutSubviews {
	[super viewDidLayoutSubviews];
	// Rotation, Split View, Stage Manager and iPadOS window resizing all land here.
	SKScene *scene = ((SKView *)self.view).scene;
	if ([scene isKindOfClass:[EGScene class]]) [(EGScene *)scene viewDidChangeSize];
}

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 110000 // not in the iOS 10.3 SDK the Theos build uses
- (void)viewSafeAreaInsetsDidChange {
	[super viewSafeAreaInsetsDidChange];
	[self.view setNeedsLayout];
}
#endif

- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)shouldAutorotate { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }

// iOS 11+: an edge swipe first shows a grabber instead of leaving the app or opening Control
// Center, so a toddler's stray swipe does not end the game.
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures { return UIRectEdgeAll; }

@end

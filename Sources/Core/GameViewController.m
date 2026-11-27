#import "GameViewController.h"
#import <SpriteKit/SpriteKit.h>
#import "EGMenuScene.h"

@implementation GameViewController {
	BOOL _presented;
}

- (void)loadView {
	SKView *v = [[SKView alloc] initWithFrame:[UIScreen mainScreen].bounds];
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

- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)shouldAutorotate { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }

@end

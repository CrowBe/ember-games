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
	// `defaults write com.ember.games EGShowFPS -bool YES` to show performance stats.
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
	[(SKView *)self.view presentScene:[EGMenuScene scene]];
}

- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)shouldAutorotate { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }

@end

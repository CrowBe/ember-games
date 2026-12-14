#import "EGSceneDelegate.h"
#import "GameViewController.h"
#import "EGArt.h"

@implementation EGSceneDelegate

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
	if (![scene isKindOfClass:[UIWindowScene class]]) return;
	UIWindowScene *ws = (UIWindowScene *)scene;

	// The game is drawn for a 1024x768 stage. On a full-screen iPad larger than that (an 11" or
	// 13" iPad Pro shows it at up to 1.34x) draw the art at a matching resolution so it stays
	// sharp. Capped at 3x to bound texture memory.
	self.window = [[UIWindow alloc] initWithWindowScene:ws];
	CGSize b = self.window.bounds.size;
	CGFloat longSide = MAX(b.width, b.height), shortSide = MIN(b.width, b.height);
	CGFloat stage = MIN(longSide / 1024.0, shortSide / 768.0);
	CGFloat displayScale = ws.traitCollection.displayScale > 0 ? ws.traitCollection.displayScale : 2;
	[EGArt setRenderScale:MIN(3.0, displayScale * MAX(1.0, stage))];

	// A window too small to tap in is no use to a toddler. (Honoured where iPadOS lets windows
	// be resized; the layout itself copes with any size.)
	ws.sizeRestrictions.minimumSize = CGSizeMake(640, 480);

	self.window.rootViewController = [GameViewController new];
	[self.window makeKeyAndVisible];
}

@end

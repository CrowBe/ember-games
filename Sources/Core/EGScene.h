#import <SpriteKit/SpriteKit.h>
#import "EGArt.h"
#import "EGSound.h"

// Every game scene adopts this so the menu can draw its tile and announce it.
@protocol EGGame <NSObject>
+ (SKTexture *)menuTileOfSize:(CGSize)size;
+ (NSString *)menuVoice; // vo_<name>.wav spoken when the tile is tapped
@end

// Z layers.
static const CGFloat EGZBackground = -100;
static const CGFloat EGZEffects = 100;
static const CGFloat EGZHome = 1000;

static inline CGFloat EGRand(CGFloat lo, CGFloat hi) {
	return lo + (hi - lo) * (CGFloat)arc4random_uniform(100001) / 100000.0;
}

static inline CGFloat EGDist(CGPoint a, CGPoint b) {
	return hypot(a.x - b.x, a.y - b.y);
}

// Base scene: home button, toddler-proof touch routing, pooled sparkle effects.
@interface EGScene : SKScene

// The scene is always 1024x768 (the iPad mini's landscape screen in points). It is scaled to fit
// the view, so on a screen or window of another shape the view shows a margin around that design
// area. Backdrops added with -setBackground:/-addBackdrop: extend their edges over the margin, and
// the home button sits in the visible top-left corner.
+ (instancetype)scene;

// The part of scene space the view shows: the 1024x768 design area plus any margin.
@property (nonatomic, readonly) CGRect visibleRect;
// GameViewController calls this whenever the view's size changes (rotation, window resizing).
- (void)viewDidChangeSize;

// Subclass hooks.
- (void)buildScene;                                     // called once, before first display
- (BOOL)showsHomeButton;                                // default YES
// Return YES if the touch hit something; NO gets a default twinkle so every tap does something.
- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p;
- (void)touchMoved:(UITouch *)touch at:(CGPoint)p;
- (void)touchEnded:(UITouch *)touch at:(CGPoint)p;      // also called on cancel
// Dev soak test (launch with `-EGAutoPlay YES`): called every 0.6 s to play one move
// through the real touch handlers (touch is nil). Default taps a random spot.
- (void)autoPlayStep;
- (void)simulateTapAt:(CGPoint)p;

// Feedback helpers.
- (void)setBackground:(SKTexture *)texture;
// A full-scene backdrop sprite (what -setBackground: adds), returned for games that fade or
// swap between several. Its edges are extended over any margin around the design area.
- (SKSpriteNode *)addBackdrop:(SKTexture *)texture;
- (void)burstAt:(CGPoint)p color:(UIColor *)color count:(int)count;
- (void)burstAt:(CGPoint)p color:(UIColor *)color count:(int)count texture:(SKTexture *)texture spread:(CGFloat)spread;
- (void)confetti;                                       // stars rain over the whole screen
- (void)bounce:(SKNode *)node;
- (void)wiggle:(SKNode *)node;
- (void)after:(NSTimeInterval)delay run:(dispatch_block_t)block;
- (void)say:(NSString *)voice after:(NSTimeInterval)delay;
- (UIColor *)randomBrightColor;
// Seconds since the previous frame (clamped), for use from -update:.
- (CGFloat)frameDelta:(NSTimeInterval)now;

- (void)goHome;
- (void)presentGame:(SKScene *)scene;
@end

#import "EGHarborScene.h"

// Ship Harbor: shapes, patterns, size order and position words, all played with boats.
// Four activities take turns, one short round each:
//   Docks    drag each cargo boat to the dock whose sign matches its crate
//            (shape and color agree, then shape only, then shape AND color).
//   Parade   a row of boats makes a pattern (red, blue, red, blue, ...); drag the one that comes next.
//   Sizes    put the boats in their berths, from small to big.
//   Seagull  put the seagull in / on / under / next to / behind things.
// Each activity has its own level (1-5) saved under eg.harbor.*: a round with no mistakes steps
// it up, two good rounds in a row step it up, two rough rounds step it down. Nothing fails: a
// wrong drop floats home while the right spot glows and the prompt repeats, and after two misses
// a sparkle shows the way. See docs/design/harbor.md.

typedef NS_ENUM(int, EGShape) {
	EGShapeCircle, EGShapeSquare, EGShapeTriangle, EGShapeStar, EGShapeHeart,
	EGShapeRectangle, EGShapeOval, EGShapeDiamond, EGShapeHexagon, EGShapeCount
};
static NSString *const kShapeVoice[EGShapeCount] = {
	@"harbor_circle", @"harbor_square", @"harbor_triangle", @"harbor_star", @"harbor_heart",
	@"harbor_rectangle", @"harbor_oval", @"harbor_diamond", @"harbor_hexagon" };
static const int kNoShape = 15; // pattern boats in a color pattern carry an empty crate

typedef NS_ENUM(int, EGActivity) { EGActDocks, EGActPattern, EGActSizes, EGActSpatial, EGActCount };
static NSString *const kActKey[EGActCount] = { @"docks", @"pattern", @"sizes", @"spatial" };

typedef NS_ENUM(int, EGSpot) {
	EGSpotInBoat, EGSpotOnBridge, EGSpotTop, EGSpotUnderBridge, EGSpotNext, EGSpotBottom, EGSpotBehind, EGSpotCount
};
static NSString *const kSpotVoice[EGSpotCount] = {
	@"harbor_gull_in_boat", @"harbor_gull_on_bridge", @"harbor_gull_top", @"harbor_gull_under_bridge",
	@"harbor_gull_next", @"harbor_gull_bottom", @"harbor_gull_behind" };
static NSString *const kSpotEcho[EGSpotCount] = {
	@"harbor_echo_in_boat", @"harbor_echo_on_bridge", @"harbor_echo_top", @"harbor_echo_under_bridge",
	@"harbor_echo_next", @"harbor_echo_bottom", @"harbor_echo_behind" };

static NSString *const kHorn[5] = { @"harbor_horn0", @"harbor_horn1", @"harbor_horn2", @"harbor_horn3", @"harbor_horn4" };

static const int kMaxLevel = 5;
static const int kStartLevel = 2;     // level 1 is the old game; Ember is past it
static const CGFloat kDockY = 118;
static const CGFloat kWaterY = 430;   // where boats wait
static const CGFloat kParadeY = 400;
static const CGFloat kChoiceY = 105;
static const CGPoint kGullHome = {512, 108};
static const CGPoint kEmblemOffset = {42, 24}; // crate panel centre, relative to the boat's centre
static int gAutoRound;                // autoplay walks every activity x level in turn

static const int kColorCount = 6;
static UIColor *HarborColor(int i) {
	switch (i) {
		case 0: return EGRGB(235, 70, 70);   // red
		case 1: return EGRGB(255, 195, 30);  // yellow
		case 2: return EGRGB(60, 185, 95);   // green
		case 3: return EGRGB(70, 130, 245);  // blue
		case 4: return EGRGB(170, 100, 230); // purple
		default: return EGRGB(255, 135, 40); // orange
	}
}
static UIColor *Navy(void) { return EGRGB(35, 55, 130); }

static UIColor *Shade(UIColor *c, CGFloat f) {
	CGFloat r, g, b, a;
	[c getRed:&r green:&g blue:&b alpha:&a];
	return [UIColor colorWithRed:r * f green:g * f blue:b * f alpha:a];
}

static NSMutableArray *Shuffled(NSArray *a) {
	NSMutableArray *m = [a mutableCopy];
	for (NSUInteger i = m.count; i > 1; i--) [m exchangeObjectAtIndex:i - 1 withObjectAtIndex:arc4random_uniform((uint32_t)i)];
	return m;
}

static NSArray<NSNumber *> *Range(int n) {
	NSMutableArray *m = [NSMutableArray arrayWithCapacity:n];
	for (int i = 0; i < n; i++) [m addObject:@(i)];
	return m;
}

#pragma mark - Drawing

static UIBezierPath *Polygon(const CGPoint *pts, int n) {
	UIBezierPath *p = [UIBezierPath bezierPath];
	[p moveToPoint:pts[0]];
	for (int i = 1; i < n; i++) [p addLineToPoint:pts[i]];
	[p closePath];
	return p;
}

// Canonical shapes, centred on c, about r in radius. Proportions keep the look-alike pairs apart:
// a rectangle is clearly long, an oval clearly squashed, a diamond tall and narrow.
static UIBezierPath *ShapePath(EGShape s, CGPoint c, CGFloat r) {
	switch (s) {
		case EGShapeCircle:
			return [UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x - r, c.y - r, 2 * r, 2 * r)];
		case EGShapeSquare:
			return [UIBezierPath bezierPathWithRoundedRect:CGRectMake(c.x - r * 0.85, c.y - r * 0.85, r * 1.7, r * 1.7) cornerRadius:r * 0.1];
		case EGShapeRectangle:
			return [UIBezierPath bezierPathWithRoundedRect:CGRectMake(c.x - r * 1.05, c.y - r * 0.56, r * 2.1, r * 1.12) cornerRadius:r * 0.08];
		case EGShapeOval:
			return [UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x - r * 1.08, c.y - r * 0.64, r * 2.16, r * 1.28)];
		case EGShapeTriangle: {
			CGPoint p[3] = { {c.x, c.y - r * 0.95}, {c.x + r * 1.02, c.y + r * 0.8}, {c.x - r * 1.02, c.y + r * 0.8} };
			return Polygon(p, 3);
		}
		case EGShapeDiamond: {
			CGPoint p[4] = { {c.x, c.y - r * 1.05}, {c.x + r * 0.64, c.y}, {c.x, c.y + r * 1.05}, {c.x - r * 0.64, c.y} };
			return Polygon(p, 4);
		}
		case EGShapeHexagon: {
			CGPoint p[6];
			for (int k = 0; k < 6; k++) p[k] = CGPointMake(c.x + r * cos(M_PI / 3 * k), c.y + r * sin(M_PI / 3 * k));
			return Polygon(p, 6);
		}
		case EGShapeStar:
			return [EGArt starPathCenter:CGPointMake(c.x, c.y + r * 0.08) outer:r * 1.08 inner:r * 0.46 points:5];
		case EGShapeHeart: {
			CGFloat k = r / 27;
			UIBezierPath *p = [UIBezierPath bezierPath];
			[p moveToPoint:CGPointMake(c.x, c.y + 26 * k)];
			[p addCurveToPoint:CGPointMake(c.x - 28 * k, c.y - 10 * k) controlPoint1:CGPointMake(c.x - 12 * k, c.y + 16 * k) controlPoint2:CGPointMake(c.x - 28 * k, c.y + 6 * k)];
			[p addArcWithCenter:CGPointMake(c.x - 14 * k, c.y - 12 * k) radius:14 * k startAngle:M_PI endAngle:0 clockwise:YES];
			[p addArcWithCenter:CGPointMake(c.x + 14 * k, c.y - 12 * k) radius:14 * k startAngle:M_PI endAngle:0 clockwise:YES];
			[p addCurveToPoint:CGPointMake(c.x, c.y + 26 * k) controlPoint1:CGPointMake(c.x + 28 * k, c.y + 6 * k) controlPoint2:CGPointMake(c.x + 12 * k, c.y + 16 * k)];
			[p closePath];
			return p;
		}
		default: return [UIBezierPath bezierPath];
	}
}

// A little cargo boat (funnel, cabin with a window, crate on the deck, smiling bow) in a
// 220x170 box at (x, y), scaled by k. ghost draws a plain white silhouette for outlines.
static void DrawCargoBoat(CGFloat x, CGFloat y, CGFloat k, UIColor *c, BOOL ghost) {
#define R(a, b, w, h) CGRectMake(x + (a) * k, y + (b) * k, (w) * k, (h) * k)
#define PT(a, b) CGPointMake(x + (a) * k, y + (b) * k)
	UIColor *white = [UIColor whiteColor];
	UIColor *dark = ghost ? white : Shade(c, 0.72);
	[(ghost ? white : c) setFill];
	UIRectFill(R(50, 8, 24, 34));
	if (!ghost) {
		[EGRGB(60, 50, 60) setFill];
		UIRectFill(R(50, 8, 24, 8));
	}
	[(ghost ? white : EGRGB(255, 250, 238)) setFill];
	[[UIBezierPath bezierPathWithRoundedRect:R(22, 40, 76, 62) cornerRadius:8 * k] fill];
	[dark setFill];
	[[UIBezierPath bezierPathWithRoundedRect:R(16, 32, 88, 12) cornerRadius:4 * k] fill];
	if (!ghost) {
		[EGRGB(150, 210, 255) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:R(34, 54, 52, 26) cornerRadius:7 * k] fill];
		[[UIColor colorWithWhite:1 alpha:0.75] setFill];
		[[UIBezierPath bezierPathWithRoundedRect:R(40, 58, 12, 7) cornerRadius:3 * k] fill];
	}
	UIBezierPath *crate = [UIBezierPath bezierPathWithRoundedRect:R(106, 20, 92, 82) cornerRadius:6 * k];
	[(ghost ? white : EGRGB(214, 160, 96)) setFill];
	[crate fill];
	if (!ghost) {
		crate.lineWidth = 4 * k;
		[EGRGB(150, 100, 55) setStroke];
		[crate stroke];
		[EGRGB(252, 244, 222) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:R(115, 28, 74, 66) cornerRadius:6 * k] fill];
	}
	UIBezierPath *hull = [UIBezierPath bezierPath];
	[hull moveToPoint:PT(2, 98)];
	[hull addLineToPoint:PT(218, 98)];
	[hull addQuadCurveToPoint:PT(192, 166) controlPoint:PT(212, 150)];
	[hull addLineToPoint:PT(30, 166)];
	[hull addQuadCurveToPoint:PT(2, 98) controlPoint:PT(10, 150)];
	[hull closePath];
	[(ghost ? white : c) setFill];
	[hull fill];
	if (!ghost) {
		CGContextRef ctx = UIGraphicsGetCurrentContext();
		CGContextSaveGState(ctx);
		[hull addClip];
		[[UIColor colorWithWhite:1 alpha:0.75] setFill];
		UIRectFill(R(0, 107, 220, 7));
		[dark setFill];
		UIRectFill(R(0, 150, 220, 20));
		CGContextRestoreGState(ctx);
		for (int i = 0; i < 3; i++) [EGArt fillEllipse:R(34 + i * 28, 120, 14, 14) color:white];
		[EGArt drawEyesAt:PT(166, 128) spacing:26 * k radius:6 * k];
		[EGArt drawSmileAt:PT(166, 140) width:20 * k];
	}
#undef R
#undef PT
}

#pragma mark - Pieces and targets

// Something the child drags: a boat, or the seagull.
@interface EGPiece : SKNode
@property (nonatomic, strong) SKNode *body;          // bobs; scaled for pick-up and bounces
@property (nonatomic, strong) SKSpriteNode *hull;
@property (nonatomic, strong) SKSpriteNode *emblem;  // shape on the crate
@property (nonatomic) int key;                       // what it matches (see each activity)
@property (nonatomic) int shape, color, pitch;
@property (nonatomic) int misses;
@property (nonatomic) BOOL placed;
@property (nonatomic) CGPoint home;
@property (nonatomic) CGFloat homeScale;
@end
@implementation EGPiece
@end

// Somewhere a piece can go.
@interface EGTarget : NSObject
@property (nonatomic) CGPoint point;   // drop zone centre
@property (nonatomic) CGFloat radius;
@property (nonatomic) CGPoint rest;    // where the piece settles
@property (nonatomic) CGFloat restScale;
@property (nonatomic) int key;
@property (nonatomic) BOOL filled;
@property (nonatomic, weak) SKNode *node; // bounced as a hint
@end
@implementation EGTarget
@end

@implementation EGHarborScene {
	BOOL _autoPlay;
	EGActivity _act;
	int _level;
	int _stage;          // puzzle / set / prompt within the round
	int _items, _firstTry, _itemMisses;
	int _placements;     // bumps on every success so late hint voices can tell they're stale
	BOOL _busy;          // arrivals, celebrations: pieces toot but don't drag
	NSMutableArray<EGPiece *> *_pieces;
	NSMutableArray<EGPiece *> *_parade;
	NSMutableArray<EGPiece *> *_pool;
	NSMutableArray<EGTarget *> *_targets;
	NSMutableArray<SKNode *> *_props;
	NSMutableDictionary<NSValue *, EGPiece *> *_drags;
	NSMutableDictionary<NSValue *, NSValue *> *_dragOffsets;
	NSArray<SKSpriteNode *> *_rings;
	SKSpriteNode *_guide;
	CGFloat _idle;
	int _idlePrompts;
	// Parade.
	EGTarget *_blank;
	// Seagull.
	EGPiece *_gull;
	SKSpriteNode *_wing;
	NSArray<SKSpriteNode *> *_landmarks;
	SKSpriteNode *_rowboat, *_lighthouse, *_bridge;
	NSArray<NSNumber *> *_spots;
	EGSpot _spot;
}

+ (NSString *)menuVoice { return @"menu_boats"; }

#pragma mark - Textures

+ (SKTexture *)hullTexture:(int)color {
	return [EGArt textureNamed:[NSString stringWithFormat:@"harbor_hull_%d", color] size:CGSizeMake(220, 170) draw:^(CGContextRef ctx, CGSize s) {
		DrawCargoBoat(0, 0, 1, HarborColor(color), NO);
	}];
}

+ (SKTexture *)ghostTexture {
	return [EGArt textureNamed:@"harbor_ghost" size:CGSizeMake(220, 170) draw:^(CGContextRef ctx, CGSize s) {
		DrawCargoBoat(0, 0, 1, nil, YES);
	}];
}

// White shape with a dark rim; tinting keeps the rim a darker shade of the same color.
+ (SKTexture *)shapeTexture:(int)shape {
	return [EGArt textureNamed:[NSString stringWithFormat:@"harbor_shape_%d", shape] size:CGSizeMake(80, 80) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *p = ShapePath((EGShape)shape, CGPointMake(40, 40), 29);
		[[UIColor whiteColor] setFill];
		[p fill];
		p.lineWidth = 5;
		p.lineJoinStyle = kCGLineJoinRound;
		[[UIColor colorWithWhite:0.3 alpha:1] setStroke];
		[p stroke];
	}];
}

// A berth cut into the pier. color < 0 is plain white; sign adds the round sign on top.
+ (SKTexture *)dockTexture:(int)color sign:(BOOL)sign {
	NSString *key = [NSString stringWithFormat:@"harbor_dock_%d_%d", color, sign];
	return [EGArt textureNamed:key size:CGSizeMake(250, 200) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *c = color < 0 ? [UIColor colorWithWhite:1 alpha:0.9] : HarborColor(color);
		UIBezierPath *berth = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(14, 52, 222, 134) cornerRadius:20];
		[EGRGB(40, 140, 200) setFill];
		[berth fill];
		berth.lineWidth = 12;
		[c setStroke];
		[berth stroke];
		for (int i = 0; i < 2; i++) {
			CGFloat bx = i ? 224 : 26;
			[EGArt fillEllipse:CGRectMake(bx - 13, 172, 26, 26) color:EGRGB(90, 60, 40)];
			[EGArt fillEllipse:CGRectMake(bx - 9, 175, 18, 14) color:EGRGB(140, 100, 70)];
		}
		if (sign) {
			[EGArt fillEllipse:CGRectMake(125 - 47, 0, 94, 94) color:EGRGB(120, 78, 45)];
			[EGArt fillEllipse:CGRectMake(125 - 42, 5, 84, 84) color:[UIColor whiteColor]];
		}
	}];
}

+ (SKTexture *)ringTexture {
	return [EGArt textureNamed:@"harbor_ring" size:CGSizeMake(200, 200) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(14, 14, 172, 172) color:[UIColor colorWithWhite:1 alpha:0.18]];
		UIBezierPath *p = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(12, 12, 176, 176)];
		p.lineWidth = 10;
		[[UIColor whiteColor] setStroke];
		[p stroke];
	}];
}

+ (SKTexture *)lighthouseTexture {
	return [EGArt textureNamed:@"harbor_lighthouse" size:CGSizeMake(130, 340) draw:^(CGContextRef ctx, CGSize s) {
		CGPoint roof[3] = { {65, 4}, {106, 46}, {24, 46} };
		[EGRGB(220, 60, 60) setFill];
		[Polygon(roof, 3) fill];
		[EGArt fillEllipse:CGRectMake(58, 0, 14, 14) color:EGRGB(220, 60, 60)];
		[EGRGB(255, 228, 110) setFill];
		UIRectFill(CGRectMake(36, 46, 58, 44));
		[EGRGB(70, 70, 80) setFill];
		for (int i = 0; i < 3; i++) UIRectFill(CGRectMake(36 + i * 27, 46, 4, 44));
		UIRectFill(CGRectMake(24, 88, 82, 9));
		CGPoint towerPts[4] = { {36, 97}, {94, 97}, {112, 336}, {18, 336} };
		UIBezierPath *tower = Polygon(towerPts, 4);
		[[UIColor whiteColor] setFill];
		[tower fill];
		CGContextSaveGState(ctx);
		[tower addClip];
		[EGRGB(230, 70, 70) setFill];
		UIRectFill(CGRectMake(0, 150, 130, 34));
		UIRectFill(CGRectMake(0, 238, 130, 34));
		CGContextRestoreGState(ctx);
		[EGRGB(60, 90, 150) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(57, 120, 16, 20) cornerRadius:6] fill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(57, 200, 16, 20) cornerRadius:6] fill];
		[EGRGB(130, 85, 50) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(49, 286, 32, 50) cornerRadius:14] fill];
	}];
}

+ (SKTexture *)islandTexture {
	return [EGArt textureNamed:@"harbor_island" size:CGSizeMake(300, 100) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(0, 22, 300, 76) color:EGRGB(130, 120, 112)];
		[EGArt fillEllipse:CGRectMake(30, 14, 150, 50) color:EGRGB(155, 145, 135)];
		[EGArt fillEllipse:CGRectMake(140, 18, 130, 44) color:EGRGB(145, 135, 125)];
		[EGArt fillEllipse:CGRectMake(60, 10, 180, 26) color:EGRGB(110, 175, 90)];
	}];
}

+ (SKTexture *)rowboatTexture {
	return [EGArt textureNamed:@"harbor_rowboat" size:CGSizeMake(220, 90) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *hull = [UIBezierPath bezierPath];
		[hull moveToPoint:CGPointMake(2, 12)];
		[hull addLineToPoint:CGPointMake(218, 12)];
		[hull addQuadCurveToPoint:CGPointMake(170, 86) controlPoint:CGPointMake(206, 74)];
		[hull addLineToPoint:CGPointMake(50, 86)];
		[hull addQuadCurveToPoint:CGPointMake(2, 12) controlPoint:CGPointMake(14, 74)];
		[hull closePath];
		[EGRGB(240, 150, 80) setFill];
		[hull fill];
		CGContextSaveGState(ctx);
		[hull addClip];
		[EGRGB(205, 115, 55) setFill];
		UIRectFill(CGRectMake(0, 40, 220, 5));
		UIRectFill(CGRectMake(0, 62, 220, 5));
		CGContextRestoreGState(ctx);
		[EGRGB(140, 85, 45) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 6, 220, 12) cornerRadius:6] fill];
	}];
}

+ (SKTexture *)bridgeTexture {
	return [EGArt textureNamed:@"harbor_bridge" size:CGSizeMake(300, 210) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *b = [UIBezierPath bezierPathWithRect:CGRectMake(12, 30, 276, 180)];
		UIBezierPath *arch = [UIBezierPath bezierPath];
		[arch moveToPoint:CGPointMake(72, 210)];
		[arch addLineToPoint:CGPointMake(72, 168)];
		[arch addArcWithCenter:CGPointMake(150, 168) radius:78 startAngle:M_PI endAngle:0 clockwise:YES];
		[arch addLineToPoint:CGPointMake(228, 210)];
		[arch closePath];
		[b appendPath:arch];
		b.usesEvenOddFillRule = YES;
		[EGRGB(205, 185, 165) setFill];
		[b fill];
		CGContextSaveGState(ctx);
		[b addClip];
		[EGRGB(180, 160, 140) setFill];
		for (int row = 0; row < 5; row++)
			for (int col = 0; col < 7; col++)
				[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(16 + col * 40 + (row % 2) * 20, 40 + row * 34, 34, 26) cornerRadius:6] fill];
		CGContextRestoreGState(ctx);
		[EGRGB(150, 125, 105) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 14, 300, 20) cornerRadius:8] fill];
		for (int i = 0; i < 6; i++) UIRectFill(CGRectMake(14 + i * 54, 0, 12, 16));
	}];
}

+ (SKTexture *)gullTexture {
	return [EGArt textureNamed:@"harbor_gull" size:CGSizeMake(120, 100) draw:^(CGContextRef ctx, CGSize s) {
		[EGRGB(255, 150, 40) setStroke];
		for (int i = 0; i < 2; i++) {
			UIBezierPath *leg = [UIBezierPath bezierPath];
			[leg moveToPoint:CGPointMake(50 + i * 16, 78)];
			[leg addLineToPoint:CGPointMake(48 + i * 20, 97)];
			leg.lineWidth = 4;
			leg.lineCapStyle = kCGLineCapRound;
			[leg stroke];
		}
		CGPoint tail[3] = { {28, 48}, {2, 38}, {8, 64} };
		[EGRGB(150, 160, 175) setFill];
		[Polygon(tail, 3) fill];
		[EGArt fillEllipse:CGRectMake(18, 34, 80, 50) color:EGRGB(235, 238, 245)];
		[EGArt fillEllipse:CGRectMake(24, 32, 72, 44) color:[UIColor whiteColor]];
		[EGArt fillEllipse:CGRectMake(68, 10, 42, 42) color:[UIColor whiteColor]];
		CGPoint beak[3] = { {104, 28}, {120, 36}, {104, 42} };
		[EGRGB(255, 160, 40) setFill];
		[Polygon(beak, 3) fill];
		[EGArt fillEllipse:CGRectMake(87, 22, 11, 12) color:EGRGB(40, 30, 40)];
		[EGArt fillEllipse:CGRectMake(91, 24, 4, 4) color:[UIColor whiteColor]];
		[EGArt fillEllipse:CGRectMake(76, 34, 10, 6) color:EGRGB(255, 180, 190)];
	}];
}

+ (SKTexture *)wingTexture {
	return [EGArt textureNamed:@"harbor_wing" size:CGSizeMake(70, 40) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *w = [UIBezierPath bezierPath];
		[w moveToPoint:CGPointMake(6, 20)];
		[w addQuadCurveToPoint:CGPointMake(68, 8) controlPoint:CGPointMake(30, -4)];
		[w addQuadCurveToPoint:CGPointMake(6, 20) controlPoint:CGPointMake(40, 40)];
		[EGRGB(165, 175, 192) setFill];
		[w fill];
		[EGArt fillEllipse:CGRectMake(52, 4, 16, 9) color:EGRGB(70, 75, 90)];
	}];
}

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_harbor2" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height * 0.6) top:EGRGB(130, 200, 255) bottom:EGRGB(200, 235, 255)];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, s.height * 0.6, s.width, s.height * 0.4) top:EGRGB(50, 160, 220) bottom:EGRGB(30, 110, 190)];
		[EGArt fillEllipse:CGRectMake(s.width - 100, 22, 66, 66) color:EGRGB(255, 220, 80)];
		CGFloat k = s.width / 420;
		DrawCargoBoat(40 * k, s.height * 0.6 - 120 * k, 1.05 * k, HarborColor(0), NO);
		UIBezierPath *star = ShapePath(EGShapeStar, CGPointMake(40 * k + 152 * 1.05 * k, s.height * 0.6 - 120 * k + 61 * 1.05 * k), 26 * k);
		[HarborColor(0) setFill];
		[star fill];
		CGFloat bx = 260 * k, by = s.height * 0.6 - 40 * k;
		DrawCargoBoat(bx, by, 0.6 * k, HarborColor(3), NO);
		[HarborColor(3) setFill];
		[ShapePath(EGShapeHeart, CGPointMake(bx + 152 * 0.6 * k, by + 61 * 0.6 * k), 17 * k) fill];
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

- (SKTexture *)background {
	return [EGArt backgroundNamed:@"harbor_bg" size:self.size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, 250) top:EGRGB(120, 195, 255) bottom:EGRGB(210, 238, 255)];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 250, s.width, s.height - 250) top:EGRGB(60, 170, 225) bottom:EGRGB(25, 105, 185)];
		[EGArt fillEllipse:CGRectMake(610, 26, 86, 86) color:EGRGB(255, 220, 80)];
		for (int i = 0; i < 3; i++) {
			CGFloat cx = 250 + i * 200, cy = 80 + (i % 2) * 36;
			[EGArt fillEllipse:CGRectMake(cx - 60, cy - 20, 120, 50) color:[UIColor whiteColor]];
			[EGArt fillEllipse:CGRectMake(cx - 30, cy - 45, 70, 60) color:[UIColor whiteColor]];
		}
		// A castle on a cliff, far across the water.
		CGPoint cliff[6] = { {800, 251}, {838, 178}, {880, 162}, {1000, 158}, {1024, 170}, {1024, 251} };
		[EGRGB(120, 150, 125) setFill];
		[Polygon(cliff, 6) fill];
		[EGRGB(100, 130, 108) setFill];
		CGPoint cliffShade[4] = { {838, 251}, {870, 200}, {900, 251}, {838, 251} };
		[Polygon(cliffShade, 4) fill];
		[EGArt drawCastle:ctx base:CGPointMake(935, 166) scale:0.42 color:EGRGB(250, 210, 228)];
		[EGRGB(235, 90, 150) setFill];
		CGPoint flag[3] = { {935, 36}, {958, 43}, {935, 50} };
		[Polygon(flag, 3) fill];
		[EGRGB(120, 90, 110) setFill];
		UIRectFill(CGRectMake(934, 36, 2, 14));
		// Gentle wave lines.
		[[UIColor colorWithWhite:1 alpha:0.35] setStroke];
		srand48(9);
		for (int i = 0; i < 14; i++) {
			CGFloat x = drand48() * s.width, y = 290 + drand48() * 260;
			UIBezierPath *wv = [UIBezierPath bezierPath];
			[wv moveToPoint:CGPointMake(x, y)];
			[wv addQuadCurveToPoint:CGPointMake(x + 30, y) controlPoint:CGPointMake(x + 15, y - 10)];
			[wv addQuadCurveToPoint:CGPointMake(x + 60, y) controlPoint:CGPointMake(x + 45, y - 10)];
			wv.lineWidth = 4;
			wv.lineCapStyle = kCGLineCapRound;
			[wv stroke];
		}
		// Wooden pier along the bottom.
		CGFloat top = s.height - 200;
		[EGRGB(170, 115, 70) setFill];
		UIRectFill(CGRectMake(0, top, s.width, 200));
		[EGRGB(140, 92, 55) setFill];
		for (int i = 0; i < 6; i++) UIRectFill(CGRectMake(0, top + 10 + i * 33, s.width, 4));
		[EGRGB(120, 78, 45) setFill];
		UIRectFill(CGRectMake(0, top - 8, s.width, 14));
	}];
}

#pragma mark - Scene

- (void)buildScene {
	[self setBackground:[self background]];
	_autoPlay = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	_pieces = [NSMutableArray array];
	_parade = [NSMutableArray array];
	_pool = [NSMutableArray array];
	_targets = [NSMutableArray array];
	_props = [NSMutableArray array];
	_drags = [NSMutableDictionary dictionary];
	_dragOffsets = [NSMutableDictionary dictionary];

	NSMutableArray *rings = [NSMutableArray array];
	for (int i = 0; i < 2; i++) {
		SKSpriteNode *r = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene ringTexture]];
		r.zPosition = 8;
		r.hidden = YES;
		[self addChild:r];
		[rings addObject:r];
	}
	_rings = rings;
	_guide = [SKSpriteNode spriteNodeWithTexture:[EGArt star]];
	_guide.color = EGRGB(255, 215, 60);
	_guide.colorBlendFactor = 1;
	_guide.zPosition = EGZEffects - 1;
	_guide.hidden = YES;
	[self addChild:_guide];

	[self buildSeagullWorld];
	[self startRound];
}

- (void)buildSeagullWorld {
	SKSpriteNode *island = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene islandTexture]];
	island.position = CGPointMake(470, 255);
	island.zPosition = 1;
	_lighthouse = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene lighthouseTexture]];
	_lighthouse.position = CGPointMake(470, 430);
	_lighthouse.zPosition = 2;
	_rowboat = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene rowboatTexture]];
	_rowboat.position = CGPointMake(170, 290);
	_rowboat.zPosition = 4;
	_bridge = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene bridgeTexture]];
	_bridge.position = CGPointMake(810, 305);
	_bridge.zPosition = 2;
	_landmarks = @[ island, _lighthouse, _rowboat, _bridge ];
	for (SKSpriteNode *n in _landmarks) {
		n.hidden = YES;
		[self addChild:n];
	}

	_gull = [EGPiece node];
	_gull.body = [SKNode node];
	[_gull addChild:_gull.body];
	_gull.hull = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene gullTexture]];
	[_gull.body addChild:_gull.hull];
	_wing = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene wingTexture]];
	_wing.anchorPoint = CGPointMake(0.1, 0.5);
	_wing.xScale = -1; // folded back over the tail
	_wing.position = CGPointMake(6, 4);
	[_gull.body addChild:_wing];
	_gull.home = kGullHome;
	_gull.homeScale = 1;
	_gull.hidden = YES;
	_gull.zPosition = 10;
	[self addChild:_gull];
}

#pragma mark - Rounds and levels

- (NSString *)defaultsKey:(NSString *)what {
	return [NSString stringWithFormat:@"eg.harbor.%@.%@", what, kActKey[_act]];
}

- (void)startRound {
	[self clearBoard];
	NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
	if (_autoPlay) {
		// Never touch Ember's saved levels; walk through every activity at every level instead.
		_act = (EGActivity)(gAutoRound % EGActCount);
		_level = 1 + (gAutoRound / EGActCount) % kMaxLevel;
		gAutoRound++;
	} else {
		_act = (EGActivity)([ud integerForKey:@"eg.harbor.next"] % EGActCount);
		[ud setInteger:(_act + 1) % EGActCount forKey:@"eg.harbor.next"];
		NSInteger lv = [ud integerForKey:[self defaultsKey:@"level"]];
		_level = lv ? (int)MAX(1, MIN(kMaxLevel, lv)) : kStartLevel;
	}
	_stage = 0;
	_items = 0;
	_firstTry = 0;
	BOOL seagull = _act == EGActSpatial;
	for (SKNode *n in _landmarks) {
		[n removeAllActions];
		n.hidden = !seagull;
		n.alpha = 1;
	}
	_gull.hidden = !seagull;
	switch (_act) {
		case EGActDocks: [self startDocks]; break;
		case EGActPattern: [self startPatternPuzzle]; break;
		case EGActSizes: [self startSizesSet]; break;
		default: [self startSpatial]; break;
	}
}

// Step the level up after a clean round (or two good ones), down after two rough rounds,
// or straight away when nothing went right first time.
- (void)adapt {
	if (_autoPlay || _items == 0) return;
	NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
	NSString *gk = [self defaultsKey:@"good"], *pk = [self defaultsKey:@"poor"];
	NSInteger good = [ud integerForKey:gk], poor = [ud integerForKey:pk];
	int level = _level;
	float acc = (float)_firstTry / _items;
	if (_firstTry == _items) {
		level++;
		good = poor = 0;
	} else if (acc >= 0.75f) {
		poor = 0;
		if (++good >= 2) { level++; good = 0; }
	} else if (acc < 0.5f) {
		good = 0;
		if (++poor >= 2 || _firstTry == 0) { level--; poor = 0; }
	} else {
		good = poor = 0;
	}
	level = MAX(1, MIN(kMaxLevel, level));
	[ud setInteger:level forKey:[self defaultsKey:@"level"]];
	[ud setInteger:good forKey:gk];
	[ud setInteger:poor forKey:pk];
	NSLog(@"EGHarbor %@ level %d: %d/%d first try -> level %d", kActKey[_act], _level, _firstTry, _items, level);
}

- (void)scoreItem:(BOOL)firstTry {
	_items++;
	if (firstTry) _firstTry++;
}

- (void)finishRound {
	_busy = YES;
	[self hideRings];
	[self adapt];
	__weak EGHarborScene *ws = self;
	[self after:0.6 run:^{
		[ws confetti];
		[EGSound say:arc4random_uniform(2) ? @"you_did_it" : @"harbor_round_done"];
	}];
	[self after:3.4 run:^{ [ws departAll]; }];
	[self after:5.6 run:^{ [ws startRound]; }];
}

- (void)departAll {
	int i = 0;
	for (EGPiece *p in [_pieces arrayByAddingObjectsFromArray:_parade]) {
		if (p == _gull) continue;
		[self sailAway:p delay:i++ * 0.2];
	}
	for (SKNode *n in _props) [n runAction:[SKAction fadeOutWithDuration:0.6]];
	if (_act == EGActSpatial) {
		[self flyGull:CGPointMake(-120, 640) duration:1.4];
		for (SKNode *n in _landmarks) [n runAction:[SKAction fadeOutWithDuration:1.2]];
	}
}

- (void)sailAway:(EGPiece *)p delay:(NSTimeInterval)delay {
	NSString *horn = kHorn[p.pitch];
	[p removeActionForKey:@"move"];
	[p runAction:[SKAction sequence:@[
		[SKAction waitForDuration:delay],
		[SKAction runBlock:^{ [EGSound play:horn volume:0.6]; }],
		[SKAction moveTo:CGPointMake(p.position.x, MAX(p.position.y, 300)) duration:0.4],
		[SKAction moveTo:CGPointMake(self.size.width + 200, kWaterY + EGRand(-40, 40)) duration:1.4] ]]
		withKey:@"move"];
}

- (void)clearBoard {
	for (EGPiece *p in [_pieces arrayByAddingObjectsFromArray:_parade]) {
		if (p == _gull) continue;
		[p removeAllActions];
		[p.body removeAllActions];
		[p removeFromParent];
		[_pool addObject:p];
	}
	[_pieces removeAllObjects];
	[_parade removeAllObjects];
	for (SKNode *n in _props) {
		[n removeAllActions];
		[n removeFromParent];
	}
	[_props removeAllObjects];
	[_targets removeAllObjects];
	[_drags removeAllObjects];
	[_dragOffsets removeAllObjects];
	[self hideRings];
	[_guide removeAllActions];
	_guide.hidden = YES;
	_blank = nil;
	_itemMisses = 0;
	_idle = 0;
	_idlePrompts = 0;
}

// Arrivals and celebrations: hold the pieces until the given delay, then say the prompt.
- (void)readyAfter:(NSTimeInterval)delay voice:(NSString *)voice {
	_busy = YES;
	__weak EGHarborScene *ws = self;
	[self after:delay run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		s->_busy = NO;
		s->_idle = 0;
		if (voice) [EGSound say:voice];
	}];
}

#pragma mark - Pieces

- (EGPiece *)boatWithColor:(int)color shape:(int)shape emblemColor:(UIColor *)ec {
	EGPiece *p = _pool.lastObject;
	if (p) {
		[_pool removeLastObject];
	} else {
		p = [EGPiece node];
		p.body = [SKNode node];
		[p addChild:p.body];
		p.hull = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene hullTexture:0]];
		[p.body addChild:p.hull];
		p.emblem = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene shapeTexture:0]];
		p.emblem.colorBlendFactor = 1;
		p.emblem.position = kEmblemOffset;
		[p.body addChild:p.emblem];
	}
	p.hull.texture = [EGHarborScene hullTexture:color];
	p.emblem.hidden = shape == kNoShape;
	if (shape != kNoShape) p.emblem.texture = [EGHarborScene shapeTexture:shape];
	p.emblem.color = ec ?: Navy();
	p.emblem.zRotation = 0;
	[p.emblem setScale:1];
	p.color = color;
	p.shape = shape;
	p.misses = 0;
	p.placed = NO;
	p.pitch = 2;
	p.alpha = 1;
	p.zRotation = 0;
	p.zPosition = 10;
	p.homeScale = 1;
	[p setScale:1];
	p.body.position = CGPointZero;
	[p.body setScale:1];
	SKAction *bob = [SKAction sequence:@[ [SKAction moveByX:0 y:6 duration:0.9], [SKAction moveByX:0 y:-6 duration:0.9] ]];
	bob.timingMode = SKActionTimingEaseInEaseOut;
	[p.body runAction:[SKAction sequence:@[ [SKAction waitForDuration:EGRand(0, 0.9)], [SKAction repeatActionForever:bob] ]] withKey:@"bob"];
	[self addChild:p];
	return p;
}

- (void)sailIn:(EGPiece *)p index:(int)i {
	p.position = CGPointMake(-170 - i * 140, p.home.y);
	SKAction *sail = [SKAction moveTo:p.home duration:1.4 + i * 0.22];
	sail.timingMode = SKActionTimingEaseOut;
	[p runAction:sail withKey:@"move"];
}

- (void)floatHome:(EGPiece *)p {
	SKAction *back = [SKAction group:@[ [SKAction moveTo:p.home duration:0.7], [SKAction scaleTo:p.homeScale duration:0.7] ]];
	back.timingMode = SKActionTimingEaseOut;
	[p runAction:back withKey:@"move"];
	if (p == _gull) [self flap:6];
}

- (EGTarget *)addTarget:(CGPoint)point radius:(CGFloat)r rest:(CGPoint)rest key:(int)key node:(SKNode *)node {
	EGTarget *t = [EGTarget new];
	t.point = point;
	t.radius = r;
	t.rest = rest;
	t.restScale = 0;
	t.key = key;
	t.node = node;
	[_targets addObject:t];
	return t;
}

- (EGTarget *)openTargetForKey:(int)key {
	for (EGTarget *t in _targets) if (t.key == key && !t.filled) return t;
	return nil;
}

#pragma mark - Hints

- (void)hideRings {
	for (SKSpriteNode *r in _rings) {
		[r removeAllActions];
		r.hidden = YES;
	}
}

// Glow around the right spot(s). Persistent rings stay until the item is done.
- (void)ringTargetsForKey:(int)key persistent:(BOOL)persistent {
	[self hideRings];
	NSUInteger i = 0;
	for (EGTarget *t in _targets) {
		if (t.key != key || t.filled || i >= _rings.count) continue;
		SKSpriteNode *r = _rings[i++];
		r.position = t.point;
		[r setScale:MAX(0.6, t.radius / 95)];
		r.alpha = 0;
		r.hidden = NO;
		SKAction *pulse = [SKAction sequence:@[ [SKAction fadeAlphaTo:0.9 duration:0.45], [SKAction fadeAlphaTo:0.25 duration:0.45] ]];
		if (persistent) {
			[r runAction:[SKAction repeatActionForever:pulse]];
		} else {
			[r runAction:[SKAction sequence:@[ [SKAction repeatAction:pulse count:3], [SKAction fadeOutWithDuration:0.3], [SKAction hide] ]]];
		}
		[self bounce:t.node];
	}
	[EGSound play:@"harbor_ding" volume:0.6];
}

// A golden star glides from a piece to where it belongs, twice: the "show me" hint.
- (void)guideFrom:(CGPoint)from to:(CGPoint)to {
	[_guide removeAllActions];
	_guide.hidden = NO;
	_guide.position = from;
	_guide.alpha = 0;
	SKAction *glide = [SKAction moveTo:to duration:0.9];
	glide.timingMode = SKActionTimingEaseInEaseOut;
	__weak EGHarborScene *ws = self;
	SKAction *once = [SKAction sequence:@[
		[SKAction moveTo:from duration:0], [SKAction fadeInWithDuration:0.15], glide,
		[SKAction runBlock:^{ [ws burstAt:to color:EGRGB(255, 215, 60) count:4]; }],
		[SKAction fadeOutWithDuration:0.2] ]];
	[_guide runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.7], once, once, [SKAction hide] ]]];
}

- (NSString *)promptVoice {
	switch (_act) {
		case EGActDocks: return _level == 1 ? @"boats_intro" : _level >= 4 ? @"harbor_docks_both" : @"harbor_docks_intro";
		case EGActPattern: return @"harbor_what_next";
		case EGActSizes: return _level <= 2 ? @"harbor_sizes_fit" : @"harbor_sizes_intro";
		default: return kSpotVoice[_spot];
	}
}

- (EGPiece *)firstOpenPiece {
	for (EGPiece *p in _pieces) if (!p.placed) return p;
	return nil;
}

// Nothing has happened for a while: say the prompt again and nudge a piece.
- (void)idleNudge {
	[EGSound say:[self promptVoice]];
	EGPiece *p = _act == EGActPattern ? [self correctChoice] : [self firstOpenPiece];
	if (p) [self wiggle:p.body];
	if (_level <= 2 && p) [self ringTargetsForKey:_act == EGActPattern ? _blank.key : p.key persistent:_act == EGActSpatial];
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	if (_busy || _drags.count) {
		_idle = 0;
		return;
	}
	_idle += dt;
	if (_idle > 11 && _idlePrompts < 3) {
		_idle = 0;
		_idlePrompts++;
		[self idleNudge];
	}
}

#pragma mark - Docks: match by shape, then by shape and color

- (void)startDocks {
	int n = (_level == 3 || _level == 5) ? 4 : 3;
	BOOL twoAttr = _level >= 4;
	BOOL colored = _level == 1 || twoAttr; // docks show color only when color is a cue
	BOOL atypical = _level == 3 || _level == 5;
	int shapePool = _level == 1 ? 5 : (_level == 2 || _level == 4) ? 7 : EGShapeCount;
	NSMutableArray<NSNumber *> *shapes = Shuffled(Range(shapePool));
	if (atypical && arc4random_uniform(2)) {
		// Put a look-alike pair side by side so the child has to look closely.
		static const int pairs[4][2] = { {EGShapeSquare, EGShapeRectangle}, {EGShapeCircle, EGShapeOval},
			{EGShapeTriangle, EGShapeDiamond}, {EGShapeHexagon, EGShapeCircle} };
		const int *pr = pairs[arc4random_uniform(4)];
		[shapes removeObject:@(pr[0])];
		[shapes removeObject:@(pr[1])];
		[shapes insertObject:@(pr[1]) atIndex:0];
		[shapes insertObject:@(pr[0]) atIndex:0];
	}
	NSArray<NSNumber *> *colors = Shuffled(Range(kColorCount));
	// Each combo is shape | color << 8.
	NSMutableArray<NSNumber *> *combos = [NSMutableArray array];
	if (twoAttr) {
		// Two colors x two shapes: every wrong dock shares one attribute with the boat.
		for (int s = 0; s < 2; s++)
			for (int c = 0; c < 2; c++) [combos addObject:@([shapes[s] intValue] | [colors[c] intValue] << 8)];
		combos = [[Shuffled(combos) subarrayWithRange:NSMakeRange(0, n)] mutableCopy];
	} else {
		for (int i = 0; i < n; i++) [combos addObject:@([shapes[i] intValue] | [colors[i] intValue] << 8)];
	}
	NSArray *dockOrder = Shuffled(combos), *boatOrder = Shuffled(combos);
	CGFloat spacing = self.size.width / n;
	for (int i = 0; i < n; i++) {
		int combo = [dockOrder[i] intValue], shape = combo & 0xff, color = combo >> 8;
		SKSpriteNode *dock = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene dockTexture:colored ? color : -1 sign:YES]];
		dock.position = CGPointMake(spacing * (i + 0.5), kDockY);
		SKSpriteNode *sign = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene shapeTexture:shape]];
		sign.colorBlendFactor = 1;
		sign.color = colored ? HarborColor(color) : Navy();
		sign.position = CGPointMake(0, 53);
		[sign setScale:1.12];
		[dock addChild:sign];
		[self addChild:dock];
		[_props addObject:dock];
		[self addTarget:dock.position radius:MIN(150, spacing * 0.6) rest:CGPointMake(dock.position.x, kDockY + 5)
			key:twoAttr ? combo : shape node:dock];
	}
	for (int i = 0; i < n; i++) {
		int combo = [boatOrder[i] intValue], shape = combo & 0xff, color = combo >> 8;
		// Shape-only levels give each boat an unrelated hull color and a navy shape.
		int hull = colored ? color : [colors[(i + 3) % kColorCount] intValue];
		EGPiece *p = [self boatWithColor:hull shape:shape emblemColor:colored ? HarborColor(color) : Navy()];
		p.key = twoAttr ? combo : shape;
		p.pitch = 1 + i;
		if (atypical) {
			// Turned and resized shapes: a triangle is still a triangle when it tips over.
			CGFloat turn = shape == EGShapeTriangle || shape == EGShapeHeart ? 0.9 : shape == EGShapeCircle ? 0 : 0.32;
			p.emblem.zRotation = EGRand(-turn, turn);
			[p.emblem setScale:EGRand(0.78, 1.05)];
		}
		p.home = CGPointMake(spacing * (i + 0.5) + EGRand(-25, 25), kWaterY + EGRand(-25, 25));
		[_pieces addObject:p];
		[self sailIn:p index:i];
	}
	[EGSound play:@"harbor_horn2"];
	[self readyAfter:1.9 voice:[self promptVoice]];
}

- (void)dockPlaced:(EGPiece *)p target:(EGTarget *)t {
	[self scoreItem:p.misses == 0];
	[EGSound play:kHorn[p.pitch]];
	[EGSound play:@"sparkle"];
	[self burstAt:t.rest color:HarborColor(p.color) count:12];
	[self bounce:t.node];
	if ([self firstOpenPiece]) {
		NSArray *praise = @[ @"toot", @"yay", @"great_job", @"hooray" ];
		[self say:praise[arc4random_uniform((uint32_t)praise.count)] after:0.35];
	} else {
		[self finishRound];
	}
}

#pragma mark - Sizes: small to big

- (void)startSizesSet {
	int n = (_level == 2 || _level >= 4) ? 4 : 3;
	BOOL outlines = _level <= 2;
	static const CGFloat s3[3] = {0.5, 0.72, 1.0}, s4[4] = {0.45, 0.6, 0.78, 1.0}, s5[4] = {0.55, 0.68, 0.83, 1.0};
	const CGFloat *scales = n == 3 ? s3 : _level == 5 ? s5 : s4;
	int color = arc4random_uniform(kColorCount);
	CGFloat spacing = self.size.width / n;
	for (int r = 0; r < n; r++) {
		SKSpriteNode *dock = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene dockTexture:-1 sign:!outlines]];
		dock.position = CGPointMake(spacing * (r + 0.5), kDockY);
		CGPoint rest = CGPointMake(dock.position.x, kDockY - 74 + 79 * scales[r]);
		SKSpriteNode *ghost = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene ghostTexture]];
		if (outlines) {
			// The berth shows the boat's own outline: a size match, no ordering needed yet.
			ghost.alpha = 0.45;
			[ghost setScale:scales[r]];
			ghost.position = CGPointMake(0, rest.y - kDockY);
		} else {
			// Only a little boat on each sign, growing left to right.
			ghost.colorBlendFactor = 1;
			ghost.color = Navy();
			[ghost setScale:0.14 + 0.22 * r / (n - 1)];
			ghost.position = CGPointMake(0, 51);
		}
		[dock addChild:ghost];
		[self addChild:dock];
		[_props addObject:dock];
		[[self addTarget:dock.position radius:MIN(140, spacing * 0.55) rest:rest key:r node:dock] setRestScale:scales[r]];
	}
	NSArray *order = Shuffled(Range(n));
	for (int i = 0; i < n; i++) {
		int r = [order[i] intValue];
		EGPiece *p = [self boatWithColor:color shape:kNoShape emblemColor:nil];
		p.key = r;
		p.pitch = 4 - r; // small boats toot high, big boats low
		p.homeScale = scales[r];
		[p setScale:scales[r]];
		p.home = CGPointMake(spacing * (i + 0.5) + EGRand(-20, 20), kWaterY + EGRand(-20, 20));
		[_pieces addObject:p];
		[self sailIn:p index:i];
	}
	[EGSound play:@"harbor_horn2"];
	[self readyAfter:1.9 voice:[self promptVoice]];
}

- (void)sizePlaced:(EGPiece *)p target:(EGTarget *)t {
	[self scoreItem:p.misses == 0];
	[EGSound play:kHorn[p.pitch]];
	[self burstAt:t.rest color:[UIColor whiteColor] count:8];
	[self bounce:t.node];
	if ([self firstOpenPiece]) return;
	// The finished line toots from small to big.
	_busy = YES;
	NSArray *line = [_pieces sortedArrayUsingComparator:^NSComparisonResult(EGPiece *a, EGPiece *b) {
		return a.key < b.key ? NSOrderedAscending : a.key > b.key ? NSOrderedDescending : NSOrderedSame;
	}];
	__weak EGHarborScene *ws = self;
	for (NSUInteger i = 0; i < line.count; i++) {
		EGPiece *b = line[i];
		[self after:0.5 + i * 0.45 run:^{
			[ws bounce:b.body];
			[EGSound play:kHorn[b.pitch] volume:0.8];
		}];
	}
	[self say:@"harbor_small_big" after:0.7 + line.count * 0.45];
	if (_stage == 0) {
		[self after:3.4 + line.count * 0.45 run:^{ [ws departAll]; }];
		[self after:5.2 + line.count * 0.45 run:^{
			EGHarborScene *s = ws;
			if (!s) return;
			[s clearBoard];
			s->_stage = 1;
			[s startSizesSet];
		}];
	} else {
		[self after:1.2 + line.count * 0.45 run:^{ [ws finishRound]; }];
	}
}

#pragma mark - Parade: what comes next?

- (CGFloat)slotX:(int)i of:(int)total {
	CGFloat spacing = total >= 8 ? 112 : 125;
	return self.size.width / 2 + (i - (total - 1) / 2.0) * spacing;
}

- (void)startPatternPuzzle {
	// Core unit and attribute by level: AB by color first, then AB by shape, then longer units.
	NSString *unit = @"AB";
	BOOL byShape = NO;
	switch (_level) {
		case 1: break;
		case 2: byShape = arc4random_uniform(2); break;
		case 3: {
			int r = arc4random_uniform(3);
			unit = r == 0 ? @"AB" : r == 1 ? @"ABB" : @"AAB";
			byShape = r == 0;
			break;
		}
		case 4: {
			NSArray *u = @[ @"ABB", @"AAB", @"AABB", @"ABC" ];
			unit = u[arc4random_uniform(4)];
			byShape = unit.length == 3 && [unit characterAtIndex:2] == 'B' ? arc4random_uniform(2) : NO;
			break;
		}
		default: {
			NSArray *u = @[ @"AABB", @"ABC", @"ABB" ];
			unit = u[arc4random_uniform(3)];
			byShape = arc4random_uniform(2);
			break;
		}
	}
	int u = (int)unit.length;
	int total = u == 2 ? 6 : u == 4 ? 8 : 7;
	// Four distinct looks: A, B, C and one spare for the choices.
	NSArray *colors = Shuffled(Range(kColorCount));
	NSArray *shapes = Shuffled(Range(7));
	int baseColor = [colors[0] intValue];
	int lookColor[4], lookShape[4];
	for (int k = 0; k < 4; k++) {
		lookColor[k] = byShape ? baseColor : [colors[k] intValue];
		lookShape[k] = byShape ? [shapes[k] intValue] : kNoShape;
	}
	static const int lookPitch[4] = {2, 4, 0, 3};
	for (int i = 0; i < total - 1; i++) {
		int k = [unit characterAtIndex:i % u] - 'A';
		EGPiece *p = [self boatWithColor:lookColor[k] shape:lookShape[k] emblemColor:Navy()];
		p.key = k;
		p.pitch = lookPitch[k];
		p.homeScale = 0.5;
		[p setScale:0.5];
		p.home = CGPointMake([self slotX:i of:total], kParadeY);
		p.placed = YES;
		[_parade addObject:p];
		[self sailIn:p index:0];
		[p.body removeActionForKey:@"bob"];
		[p runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.14], [SKAction moveTo:p.home duration:1.2] ]] withKey:@"move"];
	}
	int answer = [unit characterAtIndex:(total - 1) % u] - 'A';
	CGPoint slot = CGPointMake([self slotX:total - 1 of:total], kParadeY);
	// The empty slot: a pulsing outline. It sits in a plain node so bounce: can't unscale it.
	SKNode *blank = [SKNode node];
	blank.position = slot;
	blank.zPosition = 5;
	SKSpriteNode *outline = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene ghostTexture]];
	[outline setScale:0.5];
	outline.alpha = 0;
	[blank addChild:outline];
	[outline runAction:[SKAction sequence:@[ [SKAction waitForDuration:1.4], [SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction fadeAlphaTo:0.6 duration:0.6], [SKAction fadeAlphaTo:0.25 duration:0.6] ]]] ]]];
	[self addChild:blank];
	[_props addObject:blank];
	_blank = [self addTarget:slot radius:100 rest:slot key:answer node:blank];
	_blank.restScale = 0.5;

	// Choices on the pier: the looks in the unit, plus a spare one for AB patterns.
	NSArray *choices = Shuffled(@[ @0, @1, @2 ]);
	for (int i = 0; i < 3; i++) {
		int k = [choices[i] intValue];
		if (k == 2 && u == 2) k = 3;
		if (k == 2 && [unit rangeOfString:@"C"].location == NSNotFound) k = 3;
		EGPiece *p = [self boatWithColor:lookColor[k] shape:lookShape[k] emblemColor:Navy()];
		p.key = k;
		p.pitch = lookPitch[k];
		p.homeScale = 0.72;
		[p setScale:0.01];
		p.home = CGPointMake(290 + i * 222, kChoiceY);
		p.position = p.home;
		[p runAction:[SKAction sequence:@[ [SKAction waitForDuration:1.3 + i * 0.15], [SKAction scaleTo:0.72 duration:0.25] ]] withKey:@"move"];
		[_pieces addObject:p];
	}
	_itemMisses = 0;
	_busy = YES;
	__weak EGHarborScene *ws = self;
	BOOL first = _stage == 0;
	[self after:2.4 run:^{ [ws playParade]; }];
	[self readyAfter:2.4 + (total - 1) * 0.38 + 0.2 voice:first ? @"harbor_pattern_intro" : @"harbor_what_next"];
}

// Toot along the row so the pattern can be heard as well as seen.
- (void)playParade {
	__weak EGHarborScene *ws = self;
	NSArray *row = [_parade copy];
	for (NSUInteger i = 0; i < row.count; i++) {
		EGPiece *p = row[i];
		[self after:i * 0.38 run:^{
			[ws bounce:p.body];
			[EGSound play:kHorn[p.pitch] volume:0.75];
		}];
	}
	if (_blank && !_blank.filled) {
		SKNode *blank = _blank.node;
		[self after:row.count * 0.38 run:^{ [ws bounce:blank]; }];
	}
}

- (EGPiece *)correctChoice {
	for (EGPiece *p in _pieces) if (_blank && p.key == _blank.key) return p;
	return nil;
}

- (void)patternPlaced:(EGPiece *)p target:(EGTarget *)t {
	[self scoreItem:_itemMisses == 0];
	[self hideRings];
	[_pieces removeObject:p];
	[_parade addObject:p];
	t.node.hidden = YES;
	[EGSound play:@"sparkle"];
	[self burstAt:t.rest color:[UIColor whiteColor] count:10];
	_busy = YES;
	__weak EGHarborScene *ws = self;
	[self after:0.4 run:^{ [ws playParade]; }];
	NSTimeInterval end = 0.4 + _parade.count * 0.38;
	[self say:@"harbor_pattern_yes" after:end];
	if (++_stage >= 3) {
		[self after:end + 0.6 run:^{ [ws finishRound]; }];
		return;
	}
	[self after:end + 1.6 run:^{ [ws departAll]; }];
	[self after:end + 3.4 run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		[s clearBoard];
		[s startPatternPuzzle];
	}];
}

#pragma mark - Seagull: position words

- (void)flap:(int)beats {
	[_wing removeAllActions];
	SKAction *beat = [SKAction sequence:@[ [SKAction rotateToAngle:0.7 duration:0.08], [SKAction rotateToAngle:-0.35 duration:0.1] ]];
	[_wing runAction:[SKAction sequence:@[ [SKAction repeatAction:beat count:beats], [SKAction rotateToAngle:0 duration:0.1] ]]];
	[EGSound play:@"harbor_flap" volume:0.6];
}

- (void)flyGull:(CGPoint)to duration:(NSTimeInterval)d {
	SKAction *fly = [SKAction moveTo:to duration:d];
	fly.timingMode = SKActionTimingEaseInEaseOut;
	[_gull runAction:fly withKey:@"move"];
	[self flap:(int)(d / 0.18) + 1];
}

- (void)startSpatial {
	// Which words are in play grows with the level. From level 4 prompts come in contrasting
	// pairs (on / under the bridge, top / bottom) so the word is the only thing that changes.
	int unlocked = _level <= 1 ? 3 : _level == 2 ? 5 : EGSpotCount;
	NSMutableArray *spots = [NSMutableArray array];
	if (_level >= 4) {
		NSArray *pairs = Shuffled(@[ @[ @(EGSpotOnBridge), @(EGSpotUnderBridge) ], @[ @(EGSpotTop), @(EGSpotBottom) ],
			@[ @(EGSpotNext), @(EGSpotBehind) ], @[ @(EGSpotInBoat), @(EGSpotNext) ] ]);
		for (int i = 0; i < 2; i++) [spots addObjectsFromArray:Shuffled(pairs[i])];
	} else {
		[spots addObjectsFromArray:[Shuffled(Range(unlocked)) subarrayWithRange:NSMakeRange(0, 3)]];
	}
	_spots = spots;

	// Every spot is a target so a drop in the wrong one is noticed (and hinted).
	[self addTarget:CGPointMake(170, 318) radius:100 rest:CGPointMake(166, 346) key:EGSpotInBoat node:_rowboat];
	[self addTarget:CGPointMake(810, 450) radius:85 rest:CGPointMake(810, 458) key:EGSpotOnBridge node:_bridge];
	[self addTarget:CGPointMake(470, 648) radius:85 rest:CGPointMake(470, 650) key:EGSpotTop node:_lighthouse];
	[self addTarget:CGPointMake(810, 265) radius:72 rest:CGPointMake(810, 258) key:EGSpotUnderBridge node:_bridge];
	[self addTarget:CGPointMake(335, 430) radius:75 rest:CGPointMake(335, 430) key:EGSpotNext node:_lighthouse];
	[self addTarget:CGPointMake(605, 430) radius:75 rest:CGPointMake(605, 430) key:EGSpotNext node:_lighthouse];
	[self addTarget:CGPointMake(470, 292) radius:80 rest:CGPointMake(470, 302) key:EGSpotBottom node:_lighthouse];
	[self addTarget:CGPointMake(470, 455) radius:60 rest:CGPointMake(512, 452) key:EGSpotBehind node:_lighthouse];

	for (SKNode *n in _landmarks) {
		n.alpha = 0;
		[n runAction:[SKAction fadeInWithDuration:0.6]];
	}
	[_gull removeAllActions];
	_gull.zPosition = 10;
	_gull.position = CGPointMake(-100, 620);
	_gull.placed = NO;
	_gull.misses = 0;
	[self flyGull:kGullHome duration:1.6];
	[self after:1.7 run:^{ [EGSound play:@"harbor_gull"]; }];
	_busy = YES;
	[self say:@"harbor_gull_intro" after:1.9];
	__weak EGHarborScene *ws = self;
	[self after:4.2 run:^{ [ws spatialPrompt]; }];
}

- (void)spatialPrompt {
	[_pieces removeAllObjects];
	[_pieces addObject:_gull];
	_spot = (EGSpot)[_spots[_stage] intValue];
	_gull.key = _spot;
	_gull.placed = NO;
	_gull.misses = 0;
	_itemMisses = 0;
	_busy = NO;
	_idle = 0;
	_idlePrompts = 0;
	[EGSound say:kSpotVoice[_spot]];
	if (_level <= 2) [self ringTargetsForKey:_spot persistent:YES];
}

- (void)spatialPlaced:(EGTarget *)t {
	[self scoreItem:_itemMisses == 0];
	[self hideRings];
	_gull.placed = YES;
	_busy = YES;
	// Hide behind the tower, or sit low in the boat.
	_gull.zPosition = _spot == EGSpotBehind ? 1.5 : _spot == EGSpotInBoat ? 3.5 : 12;
	[self flap:_spot == EGSpotNext ? 14 : 3];
	[self bounce:t.node];
	[self burstAt:t.rest color:EGRGB(255, 240, 150) count:8];
	[EGSound play:@"sparkle"];
	[EGSound play:@"harbor_gull" volume:0.7];
	[self say:kSpotEcho[_spot] after:0.4];
	__weak EGHarborScene *ws = self;
	[self after:2.8 run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		s->_gull.zPosition = 10;
		[s flyGull:kGullHome duration:0.9];
	}];
	[self after:3.8 run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		if (++s->_stage < (int)s->_spots.count) [s spatialPrompt];
		else [s finishRound];
	}];
}

#pragma mark - Dropping

- (void)drop:(EGPiece *)p {
	EGTarget *best = nil;
	CGFloat bestD = CGFLOAT_MAX;
	for (EGTarget *t in _targets) {
		if (t.filled) continue;
		CGFloat d = EGDist(p.position, t.point);
		if (d < t.radius && d < bestD) { best = t; bestD = d; }
	}
	if (!best) {
		// Let go in open water: no right or wrong, it just floats home.
		[EGSound play:@"bloop" volume:0.6];
		[self floatHome:p];
		return;
	}
	if (best.key != p.key) {
		[self wrongDrop:p];
		return;
	}
	if (_act != EGActSpatial) best.filled = YES;
	p.placed = YES;
	_placements++;
	SKAction *slide = [SKAction moveTo:best.rest duration:0.25];
	slide.timingMode = SKActionTimingEaseOut;
	[p runAction:best.restScale > 0 ? [SKAction group:@[ slide, [SKAction scaleTo:best.restScale duration:0.25] ]] : slide withKey:@"move"];
	switch (_act) {
		case EGActDocks: [self dockPlaced:p target:best]; break;
		case EGActSizes: [self sizePlaced:p target:best]; break;
		case EGActPattern: [self patternPlaced:p target:best]; break;
		default: [self spatialPlaced:best]; break;
	}
}

// Never a buzzer: the piece floats home, the right spot glows, and the prompt comes again.
- (void)wrongDrop:(EGPiece *)p {
	p.misses++;
	_itemMisses++;
	[EGSound play:@"bloop"];
	[self floatHome:p];
	int key = _act == EGActPattern ? _blank.key : p.key;
	[self ringTargetsForKey:key persistent:_act == EGActSpatial && _level <= 2];
	NSString *voice;
	switch (_act) {
		case EGActDocks: voice = _level >= 4 ? @"harbor_both_hint" : kShapeVoice[p.shape]; break;
		case EGActSizes: voice = @"harbor_sizes_hint"; break;
		case EGActPattern: voice = @"harbor_what_next"; break;
		default: voice = kSpotVoice[_spot]; break;
	}
	__weak EGHarborScene *ws = self;
	int placements = _placements;
	NSTimeInterval delay = 0.5;
	if (_act == EGActPattern && _level <= 3) {
		// Listen to the parade again, then the question.
		[self after:0.8 run:^{ [ws playParade]; }];
		delay = 0.9 + _parade.count * 0.38;
	}
	[self after:delay run:^{
		EGHarborScene *s = ws;
		if (s && s->_placements == placements && !s->_busy) [EGSound say:voice];
	}];
	if (_itemMisses >= 2 || p.misses >= 2) {
		EGPiece *who = _act == EGActPattern ? [self correctChoice] : p;
		EGTarget *where = [self openTargetForKey:key];
		if (who && where) [self guideFrom:who.home to:where.point];
	}
}

#pragma mark - Touch

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)pt {
	_idle = 0;
	_idlePrompts = 0;
	EGPiece *best = nil;
	CGFloat bestD = CGFLOAT_MAX;
	NSArray *dragging = [_drags allValues];
	for (EGPiece *p in _pieces) {
		CGFloat d = EGDist(pt, p.position);
		if (d < MAX(85, 130 * p.xScale) && d < bestD && ![dragging containsObject:p]) { best = p; bestD = d; }
	}
	if (best) {
		if (best == _gull) [EGSound play:@"harbor_gull" volume:0.7];
		else [EGSound play:kHorn[best.pitch]];
		if (best.placed || _busy) {
			[self bounce:best.body];
			return YES;
		}
		[best removeActionForKey:@"move"];
		NSValue *key = [NSValue valueWithNonretainedObject:touch];
		_drags[key] = best;
		_dragOffsets[key] = [NSValue valueWithCGPoint:CGPointMake(best.position.x - pt.x, best.position.y - pt.y)];
		best.zPosition = 30;
		[best.body runAction:[SKAction scaleTo:1.12 duration:0.1]];
		if (best == _gull) [self flap:4];
		if (_act == EGActDocks) [EGSound say:kShapeVoice[best.shape]]; // name it as she picks it up
		return YES;
	}
	for (EGPiece *p in _parade) {
		if (EGDist(pt, p.position) < 65) {
			[EGSound play:kHorn[p.pitch]];
			[self bounce:p.body];
			return YES;
		}
	}
	if (_act == EGActSpatial) {
		for (SKSpriteNode *n in _landmarks) {
			if (CGRectContainsPoint(n.frame, pt)) {
				[self bounce:n];
				[EGSound play:n == _lighthouse ? @"harbor_ding" : @"bubble"];
				return YES;
			}
		}
	}
	for (SKNode *d in _props) {
		if (CGRectContainsPoint(d.frame, pt)) {
			[self bounce:d];
			[EGSound play:@"bubble"];
			return YES;
		}
	}
	return NO;
}

- (void)touchMoved:(UITouch *)touch at:(CGPoint)pt {
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	EGPiece *p = _drags[key];
	if (!p) return;
	CGPoint off = [_dragOffsets[key] CGPointValue];
	CGPoint np = CGPointMake(MIN(MAX(pt.x + off.x, 60), self.size.width - 60), MIN(MAX(pt.y + off.y, 60), self.size.height - 80));
	CGFloat dx = np.x - p.position.x;
	p.position = np;
	p.zRotation = MAX(-0.25, MIN(0.25, -dx * 0.02));
}

- (void)touchEnded:(UITouch *)touch at:(CGPoint)pt {
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	EGPiece *p = _drags[key];
	if (!p) return;
	[_drags removeObjectForKey:key];
	[_dragOffsets removeObjectForKey:key];
	[p runAction:[SKAction rotateToAngle:0 duration:0.15]];
	[p.body runAction:[SKAction scaleTo:1.0 duration:0.1]];
	p.zPosition = 10;
	if (_busy || ![_pieces containsObject:p]) {
		[self floatHome:p];
		return;
	}
	[self drop:p];
}

#pragma mark - Autoplay

// One move per tick through the real touch handlers: mostly right, often wrong (to exercise the
// hints and the guide), sometimes a stray drop in open water or an idle nudge.
- (void)autoPlayStep {
	if (_busy || _drags.count) {
		[super autoPlayStep];
		return;
	}
	NSMutableArray<EGPiece *> *open = [NSMutableArray array];
	for (EGPiece *p in _pieces) if (!p.placed && ![p actionForKey:@"move"]) [open addObject:p];
	if (!open.count) {
		[super autoPlayStep];
		return;
	}
	uint32_t roll = arc4random_uniform(8);
	if (roll == 0) {
		[self idleNudge];
		return;
	}
	EGPiece *p = open[arc4random_uniform((uint32_t)open.count)];
	CGPoint dest = CGPointMake(EGRand(150, 900), 560);
	if (roll >= 2) {
		BOOL wrong = roll <= 4;
		int rightKey = _act == EGActPattern ? _blank.key : p.key;
		if (_act == EGActPattern && !wrong) p = [self correctChoice] ?: p;
		NSMutableArray<EGTarget *> *cands = [NSMutableArray array];
		for (EGTarget *t in _targets) if (!t.filled && (t.key == rightKey) != wrong) [cands addObject:t];
		if (_act == EGActPattern) [cands setArray:_blank ? @[ _blank ] : @[]];
		if (_act == EGActPattern && wrong) {
			for (EGPiece *o in open) if (o.key != rightKey) p = o;
		}
		if (cands.count) dest = cands[arc4random_uniform((uint32_t)cands.count)].point;
	}
	CGPoint start = p.position;
	[self touchBegan:nil at:start];
	[self touchMoved:nil at:CGPointMake((start.x + dest.x) / 2, (start.y + dest.y) / 2 + 60)];
	[self touchMoved:nil at:dest];
	[self touchEnded:nil at:dest];
}

@end

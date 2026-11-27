#import "EGHarborInternal.h"

// Ship Harbor art: every texture is drawn once with Core Graphics and cached by EGArt,
// plus the names of the voice lines the activities share.

UIColor *HarborColor(int i) {
	switch (i) {
		case 0: return EGRGB(235, 70, 70);   // red
		case 1: return EGRGB(255, 195, 30);  // yellow
		case 2: return EGRGB(60, 185, 95);   // green
		case 3: return EGRGB(70, 130, 245);  // blue
		case 4: return EGRGB(170, 100, 230); // purple
		default: return EGRGB(255, 135, 40); // orange
	}
}
UIColor *HarborNavy(void) { return EGRGB(35, 55, 130); }

static UIColor *Shade(UIColor *c, CGFloat f) {
	CGFloat r, g, b, a;
	[c getRed:&r green:&g blue:&b alpha:&a];
	return [UIColor colorWithRed:r * f green:g * f blue:b * f alpha:a];
}

NSMutableArray *HarborShuffled(NSArray *a) {
	NSMutableArray *m = [a mutableCopy];
	for (NSUInteger i = m.count; i > 1; i--) [m exchangeObjectAtIndex:i - 1 withObjectAtIndex:arc4random_uniform((uint32_t)i)];
	return m;
}

NSArray<NSNumber *> *HarborRange(int n) {
	NSMutableArray *m = [NSMutableArray arrayWithCapacity:n];
	for (int i = 0; i < n; i++) [m addObject:@(i)];
	return m;
}

#pragma mark - Words

static NSString *const kShapeName[EGShapeCount] = {
	@"circle", @"square", @"triangle", @"star", @"heart", @"rectangle", @"oval", @"diamond", @"hexagon" };
static NSString *const kColorName[kColorCount] = { @"red", @"yellow", @"green", @"blue", @"purple", @"orange" };

NSString *HarborHorn(int pitch) {
	return [NSString stringWithFormat:@"harbor_horn%d", MAX(0, MIN(4, pitch))];
}

NSString *HarborShapeWord(int shape) {
	return [@"harbor_" stringByAppendingString:kShapeName[MAX(0, MIN(EGShapeCount - 1, shape))]];
}

NSString *HarborShapeChant(int shape) {
	return [@"harbor_s_" stringByAppendingString:kShapeName[MAX(0, MIN(EGShapeCount - 1, shape))]];
}

NSString *HarborColorChant(int color) {
	return [@"harbor_c_" stringByAppendingString:kColorName[MAX(0, MIN(kColorCount - 1, color))]];
}

NSString *HarborNextLine(BOOL byShape, int look) {
	NSString *name = byShape ? kShapeName[MAX(0, MIN(EGShapeCount - 1, look))] : kColorName[MAX(0, MIN(kColorCount - 1, look))];
	return [@"harbor_next_" stringByAppendingString:name];
}

// How long a voice line runs, from its WAV size (22.05 kHz mono 16-bit, 44-byte header), so
// spoken steps can follow each other without cutting in. Cached; 1 s if the file is missing.
NSTimeInterval HarborVoiceLength(NSString *voice) {
	static NSMutableDictionary<NSString *, NSNumber *> *cache;
	if (!cache) cache = [NSMutableDictionary new];
	NSNumber *known = cache[voice];
	if (known) return known.doubleValue;
	NSString *dir = [[NSBundle mainBundle].resourcePath stringByAppendingPathComponent:@"Sounds"];
	NSString *path = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"vo_%@.wav", voice]];
	unsigned long long bytes = [[[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil] fileSize];
	NSTimeInterval len = bytes > 44 ? (bytes - 44) / 44100.0 : 1.0;
	cache[voice] = @(len);
	return len;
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
UIBezierPath *HarborShapePath(EGShape s, CGPoint c, CGFloat r) {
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
void HarborDrawCargoBoat(CGFloat x, CGFloat y, CGFloat k, UIColor *c, BOOL ghost) {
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

@implementation EGHarborScene (Art)

+ (SKTexture *)hullTexture:(int)color {
	return [EGArt textureNamed:[NSString stringWithFormat:@"harbor_hull_%d", color] size:CGSizeMake(220, 170) draw:^(CGContextRef ctx, CGSize s) {
		HarborDrawCargoBoat(0, 0, 1, HarborColor(color), NO);
	}];
}

+ (SKTexture *)ghostTexture {
	return [EGArt textureNamed:@"harbor_ghost" size:CGSizeMake(220, 170) draw:^(CGContextRef ctx, CGSize s) {
		HarborDrawCargoBoat(0, 0, 1, nil, YES);
	}];
}

// White shape with a dark rim; tinting keeps the rim a darker shade of the same color.
+ (SKTexture *)shapeTexture:(int)shape {
	return [EGArt textureNamed:[NSString stringWithFormat:@"harbor_shape_%d", shape] size:CGSizeMake(80, 80) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *p = HarborShapePath((EGShape)shape, CGPointMake(40, 40), 29);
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

// The demo hand: a friendly white glove pointing up. The sprite's anchor is the fingertip, so
// putting the hand at a piece's position puts the finger on the piece.
+ (SKTexture *)handTexture {
	return [EGArt textureNamed:@"harbor_hand" size:CGSizeMake(100, 136) draw:^(CGContextRef ctx, CGSize s) {
		NSArray<UIBezierPath *> *parts = @[
			[UIBezierPath bezierPathWithRoundedRect:CGRectMake(29, 4, 24, 66) cornerRadius:12],   // pointing finger
			[UIBezierPath bezierPathWithRoundedRect:CGRectMake(20, 50, 66, 64) cornerRadius:24],  // palm
			[UIBezierPath bezierPathWithOvalInRect:CGRectMake(48, 46, 24, 26)],                    // curled fingers
			[UIBezierPath bezierPathWithOvalInRect:CGRectMake(64, 52, 22, 24)],
			[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 66, 30, 22) cornerRadius:11],    // thumb
		];
		UIColor *rim = EGRGB(120, 130, 160);
		for (UIBezierPath *p in parts) {
			p.lineWidth = 6;
			[rim setStroke];
			[p stroke];
		}
		[[UIColor whiteColor] setFill];
		for (UIBezierPath *p in parts) [p fill];
		[EGRGB(225, 230, 245) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(56, 76, 20, 4) cornerRadius:2] fill];
		UIBezierPath *cuff = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(22, 108, 62, 24) cornerRadius:10];
		[EGRGB(120, 190, 255) setFill];
		[cuff fill];
		cuff.lineWidth = 4;
		[rim setStroke];
		[cuff stroke];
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

+ (SKTexture *)harborTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_harbor2" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height * 0.6) top:EGRGB(130, 200, 255) bottom:EGRGB(200, 235, 255)];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, s.height * 0.6, s.width, s.height * 0.4) top:EGRGB(50, 160, 220) bottom:EGRGB(30, 110, 190)];
		[EGArt fillEllipse:CGRectMake(s.width - 100, 22, 66, 66) color:EGRGB(255, 220, 80)];
		CGFloat k = s.width / 420;
		HarborDrawCargoBoat(40 * k, s.height * 0.6 - 120 * k, 1.05 * k, HarborColor(0), NO);
		UIBezierPath *star = HarborShapePath(EGShapeStar, CGPointMake(40 * k + 152 * 1.05 * k, s.height * 0.6 - 120 * k + 61 * 1.05 * k), 26 * k);
		[HarborColor(0) setFill];
		[star fill];
		CGFloat bx = 260 * k, by = s.height * 0.6 - 40 * k;
		HarborDrawCargoBoat(bx, by, 0.6 * k, HarborColor(3), NO);
		[HarborColor(3) setFill];
		[HarborShapePath(EGShapeHeart, CGPointMake(bx + 152 * 0.6 * k, by + 61 * 0.6 * k), 17 * k) fill];
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

+ (SKTexture *)harborBackgroundOfSize:(CGSize)size {
	return [EGArt backgroundNamed:@"harbor_bg" size:size draw:^(CGContextRef ctx, CGSize s) {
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

@end

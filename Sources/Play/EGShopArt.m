#import "EGShopInternal.h"

// Ember's Shop art: every texture is drawn once with Core Graphics and cached by EGArt. Drawing
// uses UIKit's top-left origin (y grows downward); Y() converts a height above the screen bottom.

#define Y(up) (768 - (up))

static UIColor *Shade(UIColor *c, CGFloat f) {
	CGFloat r, g, b, a;
	[c getRed:&r green:&g blue:&b alpha:&a];
	return [UIColor colorWithRed:MIN(1, r * f) green:MIN(1, g * f) blue:MIN(1, b * f) alpha:a];
}

static UIBezierPath *Oval(CGFloat x, CGFloat y, CGFloat w, CGFloat h) {
	return [UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, y, w, h)];
}

static UIBezierPath *Round(CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat r) {
	return [UIBezierPath bezierPathWithRoundedRect:CGRectMake(x, y, w, h) cornerRadius:r];
}

// Fill a shape with an outline a shade darker, the look of a picture book.
static void Blob(UIBezierPath *p, UIColor *fill, CGFloat edge) {
	[fill setFill];
	[p fill];
	if (edge > 0) {
		p.lineWidth = edge;
		p.lineJoinStyle = kCGLineJoinRound;
		[Shade(fill, 0.62) setStroke];
		[p stroke];
	}
}

static UIBezierPath *Poly(const CGPoint *pts, int n) {
	UIBezierPath *p = [UIBezierPath bezierPath];
	[p moveToPoint:pts[0]];
	for (int i = 1; i < n; i++) [p addLineToPoint:pts[i]];
	[p closePath];
	return p;
}

static void Leaf(CGFloat x, CGFloat y, CGFloat dx, CGFloat dy, UIColor *c) {
	UIBezierPath *p = [UIBezierPath bezierPath];
	[p moveToPoint:CGPointMake(x, y)];
	[p addQuadCurveToPoint:CGPointMake(x + dx, y + dy) controlPoint:CGPointMake(x + dx * 0.2, y + dy * 1.5)];
	[p addQuadCurveToPoint:CGPointMake(x, y) controlPoint:CGPointMake(x + dx * 1.5, y + dy * 0.2)];
	Blob(p, c, 2);
}

static void Shine(CGFloat x, CGFloat y, CGFloat w, CGFloat h) {
	[[UIColor colorWithWhite:1 alpha:0.4] setFill];
	[Oval(x, y, w, h) fill];
}

#pragma mark - Goods

static void DrawApple(UIColor *fill) {
	UIBezierPath *b = [UIBezierPath bezierPath];
	[b moveToPoint:CGPointMake(50, 30)];
	[b addCurveToPoint:CGPointMake(88, 56) controlPoint1:CGPointMake(70, 18) controlPoint2:CGPointMake(92, 36)];
	[b addCurveToPoint:CGPointMake(50, 94) controlPoint1:CGPointMake(86, 82) controlPoint2:CGPointMake(70, 96)];
	[b addCurveToPoint:CGPointMake(12, 56) controlPoint1:CGPointMake(30, 96) controlPoint2:CGPointMake(14, 82)];
	[b addCurveToPoint:CGPointMake(50, 30) controlPoint1:CGPointMake(8, 36) controlPoint2:CGPointMake(30, 18)];
	[b closePath];
	Blob(b, fill, 3);
	Shine(22, 44, 13, 22);
	Blob(Round(47, 8, 6, 26, 3), EGRGB(130, 85, 45), 2);
	Leaf(53, 20, 28, -10, EGRGB(90, 190, 70));
}

static void DrawPear(void) {
	UIBezierPath *p = [UIBezierPath bezierPath];
	[p moveToPoint:CGPointMake(50, 14)];
	[p addCurveToPoint:CGPointMake(68, 40) controlPoint1:CGPointMake(62, 14) controlPoint2:CGPointMake(66, 28)];
	[p addCurveToPoint:CGPointMake(86, 70) controlPoint1:CGPointMake(70, 52) controlPoint2:CGPointMake(86, 56)];
	[p addCurveToPoint:CGPointMake(50, 96) controlPoint1:CGPointMake(86, 88) controlPoint2:CGPointMake(68, 96)];
	[p addCurveToPoint:CGPointMake(14, 70) controlPoint1:CGPointMake(32, 96) controlPoint2:CGPointMake(14, 88)];
	[p addCurveToPoint:CGPointMake(32, 40) controlPoint1:CGPointMake(14, 56) controlPoint2:CGPointMake(30, 52)];
	[p addCurveToPoint:CGPointMake(50, 14) controlPoint1:CGPointMake(34, 28) controlPoint2:CGPointMake(38, 14)];
	[p closePath];
	Blob(p, EGRGB(176, 206, 66), 3);
	Shine(26, 58, 12, 20);
	Blob(Round(48, 2, 5, 18, 2.5), EGRGB(130, 85, 45), 2);
	Leaf(53, 12, 24, -8, EGRGB(90, 170, 60));
}

static void DrawBanana(void) {
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGContextSaveGState(ctx);
	CGContextTranslateCTM(ctx, 50, 50);
	CGContextRotateCTM(ctx, -0.3);
	CGContextTranslateCTM(ctx, -50, -50);
	UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(50, 22) radius:46 startAngle:M_PI * 0.1 endAngle:M_PI * 0.9 clockwise:YES];
	arc.lineCapStyle = kCGLineCapRound;
	arc.lineWidth = 28;
	[EGRGB(160, 115, 30) setStroke];
	[arc stroke];
	arc.lineWidth = 22;
	[EGRGB(255, 218, 55) setStroke];
	[arc stroke];
	UIBezierPath *hi = [UIBezierPath bezierPathWithArcCenter:CGPointMake(50, 22) radius:40 startAngle:M_PI * 0.25 endAngle:M_PI * 0.7 clockwise:YES];
	hi.lineCapStyle = kCGLineCapRound;
	hi.lineWidth = 5;
	[EGRGB(255, 244, 150) setStroke];
	[hi stroke];
	for (int s = 0; s < 2; s++) {
		CGFloat a = M_PI * (s ? 0.9 : 0.1);
		[EGArt fillEllipse:CGRectMake(50 + 46 * cos(a) - 6, 22 + 46 * sin(a) - 6, 12, 12) color:EGRGB(110, 75, 35)];
	}
	CGContextRestoreGState(ctx);
}

static void DrawOrange(void) {
	Blob(Oval(10, 14, 80, 78), EGRGB(255, 152, 32), 3);
	[EGRGB(235, 120, 10) setFill];
	CGFloat dots[8][2] = { {28, 40}, {52, 32}, {68, 52}, {36, 64}, {58, 72}, {44, 50}, {74, 74}, {24, 56} };
	for (int i = 0; i < 8; i++) [Oval(dots[i][0], dots[i][1], 4, 4) fill];
	Shine(22, 26, 16, 24);
	Blob(Round(47, 6, 6, 14, 3), EGRGB(120, 85, 40), 2);
	Leaf(52, 14, 28, -6, EGRGB(80, 180, 60));
}

static void DrawStrawberry(void) {
	UIBezierPath *p = [UIBezierPath bezierPath];
	[p moveToPoint:CGPointMake(50, 94)];
	[p addCurveToPoint:CGPointMake(12, 48) controlPoint1:CGPointMake(26, 84) controlPoint2:CGPointMake(8, 64)];
	[p addCurveToPoint:CGPointMake(50, 32) controlPoint1:CGPointMake(14, 34) controlPoint2:CGPointMake(36, 30)];
	[p addCurveToPoint:CGPointMake(88, 48) controlPoint1:CGPointMake(64, 30) controlPoint2:CGPointMake(86, 34)];
	[p addCurveToPoint:CGPointMake(50, 94) controlPoint1:CGPointMake(92, 64) controlPoint2:CGPointMake(74, 84)];
	[p closePath];
	Blob(p, EGRGB(232, 45, 60), 3);
	[EGRGB(255, 232, 130) setFill];
	CGFloat seeds[10][2] = { {32, 50}, {50, 46}, {68, 50}, {26, 64}, {42, 62}, {58, 62}, {74, 64}, {36, 76}, {52, 76}, {50, 88} };
	for (int i = 0; i < 10; i++) [Oval(seeds[i][0] - 2.5, seeds[i][1] - 3.5, 5, 7) fill];
	Blob([EGArt starPathCenter:CGPointMake(50, 32) outer:24 inner:9 points:5], EGRGB(80, 175, 70), 2);
	Blob(Round(47, 6, 6, 18, 3), EGRGB(90, 150, 50), 2);
}

static void DrawWatermelon(void) {
	UIBezierPath *body = Oval(4, 20, 92, 72);
	Blob(body, EGRGB(78, 168, 82), 3);
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGContextSaveGState(ctx);
	[body addClip];
	[EGRGB(35, 115, 50) setStroke];
	for (int i = 0; i < 5; i++) {
		CGFloat x = 20 + i * 15;
		UIBezierPath *s = [UIBezierPath bezierPath];
		[s moveToPoint:CGPointMake(50 + (x - 50) * 0.35, 20)];
		[s addCurveToPoint:CGPointMake(50 + (x - 50) * 0.35, 92) controlPoint1:CGPointMake(x - 14 + (x - 50) * 0.3, 44) controlPoint2:CGPointMake(x - 14 + (x - 50) * 0.3, 68)];
		s.lineWidth = 7;
		[s stroke];
	}
	CGContextRestoreGState(ctx);
	Shine(18, 30, 18, 14);
	Blob(Round(47, 10, 6, 14, 3), EGRGB(90, 140, 50), 2);
}

static void DrawCarrot(void) {
	UIBezierPath *p = [UIBezierPath bezierPath];
	[p moveToPoint:CGPointMake(28, 30)];
	[p addCurveToPoint:CGPointMake(72, 30) controlPoint1:CGPointMake(36, 20) controlPoint2:CGPointMake(64, 20)];
	[p addQuadCurveToPoint:CGPointMake(50, 97) controlPoint:CGPointMake(68, 66)];
	[p addQuadCurveToPoint:CGPointMake(28, 30) controlPoint:CGPointMake(32, 66)];
	[p closePath];
	for (int i = 0; i < 3; i++) {
		CGFloat a = (i - 1) * 0.4;
		CGContextRef ctx = UIGraphicsGetCurrentContext();
		CGContextSaveGState(ctx);
		CGContextTranslateCTM(ctx, 50, 26);
		CGContextRotateCTM(ctx, a);
		Blob(Oval(-6, -26, 12, 32), EGRGB(80, 185, 70), 2);
		CGContextRestoreGState(ctx);
	}
	Blob(p, EGRGB(250, 128, 28), 3);
	[EGRGB(205, 90, 10) setStroke];
	for (int i = 0; i < 3; i++) {
		UIBezierPath *r = [UIBezierPath bezierPath];
		CGFloat yy = 44 + i * 15, half = 17 - i * 4;
		[r moveToPoint:CGPointMake(50 - half, yy)];
		[r addLineToPoint:CGPointMake(50 - half + 9, yy + 1)];
		r.lineWidth = 3;
		r.lineCapStyle = kCGLineCapRound;
		[r stroke];
	}
	Shine(34, 40, 8, 20);
}

static void DrawBroccoli(void) {
	Blob(Round(39, 54, 22, 42, 8), EGRGB(150, 205, 90), 3);
	CGFloat c[6][3] = { {10, 36, 40}, {50, 34, 42}, {26, 14, 46}, {58, 20, 34}, {22, 42, 36}, {44, 40, 38} };
	UIColor *g = EGRGB(52, 155, 62);
	for (int i = 0; i < 6; i++) Blob(Oval(c[i][0], c[i][1], c[i][2], c[i][2]), g, 3);
	[EGRGB(110, 205, 100) setFill];
	for (int i = 0; i < 6; i++) [Oval(c[i][0] + c[i][2] * 0.25, c[i][1] + c[i][2] * 0.2, 8, 8) fill];
}

static void DrawTomato(void) {
	Blob(Oval(8, 24, 84, 72), EGRGB(232, 62, 52), 3);
	Shine(20, 38, 14, 20);
	Blob([EGArt starPathCenter:CGPointMake(50, 28) outer:22 inner:8 points:5], EGRGB(80, 175, 70), 2);
	Blob(Round(47, 8, 6, 16, 3), EGRGB(90, 150, 50), 2);
}

static void DrawBread(void) {
	Blob(Round(6, 34, 88, 58, 28), EGRGB(206, 138, 66), 3);
	Blob(Round(12, 38, 76, 34, 18), EGRGB(232, 178, 100), 0);
	[EGRGB(252, 228, 176) setStroke];
	for (int i = 0; i < 3; i++) {
		UIBezierPath *s = [UIBezierPath bezierPath];
		[s moveToPoint:CGPointMake(28 + i * 20, 62)];
		[s addLineToPoint:CGPointMake(38 + i * 20, 44)];
		s.lineWidth = 6;
		s.lineCapStyle = kCGLineCapRound;
		[s stroke];
	}
}

static void DrawCupcake(UIColor *wrap, UIColor *frost) {
	CGPoint w[4] = { {20, 54}, {80, 54}, {70, 96}, {30, 96} };
	Blob(Poly(w, 4), wrap, 3);
	[Shade(wrap, 0.78) setStroke];
	for (int i = 0; i < 3; i++) {
		UIBezierPath *l = [UIBezierPath bezierPath];
		[l moveToPoint:CGPointMake(36 + i * 14, 58)];
		[l addLineToPoint:CGPointMake(39 + i * 11, 92)];
		l.lineWidth = 3;
		[l stroke];
	}
	Blob(Oval(12, 38, 76, 30), frost, 3);
	Blob(Oval(22, 24, 56, 28), frost, 3);
	Blob(Oval(33, 12, 34, 24), frost, 3);
	Blob(Oval(44, 2, 14, 14), EGRGB(230, 40, 60), 2);
	CGFloat sp[5][2] = { {26, 46}, {50, 52}, {70, 44}, {38, 32}, {60, 30} };
	UIColor *cols[3] = { EGRGB(255, 220, 60), EGRGB(255, 255, 255), EGRGB(120, 200, 255) };
	for (int i = 0; i < 5; i++) {
		[cols[i % 3] setFill];
		[Round(sp[i][0], sp[i][1], 8, 3.5, 1.7) fill];
	}
}

static void DrawCookie(void) {
	Blob(Oval(8, 12, 84, 80), EGRGB(226, 172, 92), 3);
	[EGRGB(240, 196, 120) setFill];
	[Oval(16, 18, 40, 20) fill];
	UIColor *chip = EGRGB(98, 58, 34);
	CGFloat c[6][3] = { {26, 36, 14}, {56, 26, 13}, {64, 56, 15}, {30, 62, 13}, {50, 46, 12}, {44, 72, 11} };
	for (int i = 0; i < 6; i++) Blob(Oval(c[i][0], c[i][1], c[i][2], c[i][2] * 0.85), chip, 0);
}

static void DrawMilk(void) {
	CGPoint gable[4] = { {26, 36}, {38, 12}, {62, 12}, {74, 36} };
	Blob(Poly(gable, 4), EGRGB(150, 195, 240), 3);
	Blob(Round(26, 34, 48, 62, 4), EGRGB(250, 250, 255), 3);
	[EGRGB(80, 140, 220) setFill];
	UIRectFill(CGRectMake(28, 52, 44, 16));
	[EGRGB(40, 40, 60) setFill];
	[Oval(32, 74, 14, 10) fill];
	[Oval(52, 80, 12, 9) fill];
	[Oval(58, 72, 8, 6) fill];
	[EGRGB(255, 255, 255) setFill];
	[Oval(44, 55, 12, 10) fill];
}

static void DrawJuice(void) {
	Blob(Round(26, 26, 48, 70, 5), EGRGB(255, 162, 40), 3);
	[EGRGB(255, 250, 235) setFill];
	UIRectFill(CGRectMake(28, 50, 44, 28));
	Blob(Oval(38, 52, 24, 24), EGRGB(255, 190, 70), 2);
	[EGRGB(255, 235, 170) setStroke];
	UIBezierPath *seg = [UIBezierPath bezierPath];
	[seg moveToPoint:CGPointMake(38, 64)];
	[seg addLineToPoint:CGPointMake(62, 64)];
	[seg moveToPoint:CGPointMake(50, 52)];
	[seg addLineToPoint:CGPointMake(50, 76)];
	seg.lineWidth = 2;
	[seg stroke];
	UIBezierPath *straw = [UIBezierPath bezierPath];
	[straw moveToPoint:CGPointMake(62, 28)];
	[straw addLineToPoint:CGPointMake(66, 8)];
	[straw addLineToPoint:CGPointMake(80, 4)];
	straw.lineWidth = 7;
	straw.lineCapStyle = kCGLineCapRound;
	straw.lineJoinStyle = kCGLineJoinRound;
	[EGRGB(210, 60, 70) setStroke];
	[straw stroke];
	straw.lineWidth = 3;
	[[UIColor whiteColor] setStroke];
	[straw stroke];
}

@implementation EGShopScene (Art)

+ (SKTexture *)goodTextureForItem:(int)item colour:(int)colour {
	NSString *key = [NSString stringWithFormat:@"shop_good_%d_%d", item, colour];
	return [EGArt textureNamed:key size:CGSizeMake(100, 100) draw:^(CGContextRef ctx, CGSize s) {
		switch (item) {
			case EGItemApple: DrawApple(colour == EGColGreen ? EGRGB(110, 200, 60) : EGRGB(228, 48, 52)); break;
			case EGItemPear: DrawPear(); break;
			case EGItemBanana: DrawBanana(); break;
			case EGItemOrange: DrawOrange(); break;
			case EGItemStrawberry: DrawStrawberry(); break;
			case EGItemWatermelon: DrawWatermelon(); break;
			case EGItemCarrot: DrawCarrot(); break;
			case EGItemBroccoli: DrawBroccoli(); break;
			case EGItemTomato: DrawTomato(); break;
			case EGItemBread: DrawBread(); break;
			case EGItemCupcake:
				if (colour == EGColBlue) DrawCupcake(EGRGB(80, 150, 230), EGRGB(160, 210, 255));
				else DrawCupcake(EGRGB(238, 110, 165), EGRGB(255, 176, 208));
				break;
			case EGItemCookie: DrawCookie(); break;
			case EGItemMilk: DrawMilk(); break;
			default: DrawJuice(); break;
		}
	}];
}

+ (UIColor *)swatchColour:(int)colour {
	switch (colour) {
		case EGColRed: return EGRGB(228, 48, 52);
		case EGColGreen: return EGRGB(80, 190, 70);
		case EGColYellow: return EGRGB(255, 214, 40);
		case EGColOrange: return EGRGB(255, 142, 30);
		case EGColPink: return EGRGB(245, 120, 175);
		case EGColBlue: return EGRGB(70, 140, 235);
		case EGColBrown: return EGRGB(150, 100, 60);
		default: return EGRGB(245, 245, 250);
	}
}

#pragma mark - Room

+ (SKTexture *)backgroundTexture:(CGSize)size {
	return [EGArt backgroundNamed:@"shop_bg" size:size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(255, 244, 214) bottom:EGRGB(255, 226, 184)];
		// Wallpaper stripes.
		[[UIColor colorWithRed:0.9 green:0.6 blue:0.3 alpha:0.07] setFill];
		for (int x = 0; x < 1024; x += 96) UIRectFill(CGRectMake(x, 0, 48, 768));

		// Snowy window behind the customer: sky, sea, snow hill, snowman, fir trees, flakes.
		CGRect win = CGRectMake(790, Y(500), 200, 210);
		[EGRGB(252, 252, 246) setFill];
		[Round(win.origin.x - 10, win.origin.y - 10, win.size.width + 20, win.size.height + 20, 24) fill];
		UIBezierPath *glass = Round(win.origin.x, win.origin.y, win.size.width, win.size.height, 16);
		CGContextSaveGState(ctx);
		[glass addClip];
		[EGArt fillVerticalGradient:ctx rect:win top:EGRGB(150, 205, 245) bottom:EGRGB(226, 242, 252)];
		[EGRGB(104, 168, 214) setFill];
		UIRectFill(CGRectMake(win.origin.x, win.origin.y + 112, win.size.width, 26));
		[EGRGB(246, 251, 255) setFill];
		[Oval(win.origin.x - 40, win.origin.y + 128, 280, 120) fill];
		[EGRGB(255, 255, 255) setFill];
		[Oval(win.origin.x + 100, win.origin.y + 150, 140, 80) fill];
		// Snowman.
		CGFloat sx = win.origin.x + 150, sy = win.origin.y + 158;
		[EGRGB(235, 242, 252) setFill];
		[Oval(sx - 18, sy - 6, 36, 34) fill];
		[Oval(sx - 13, sy - 28, 26, 26) fill];
		[EGRGB(40, 40, 60) setFill];
		[Oval(sx - 6, sy - 21, 3.5, 3.5) fill];
		[Oval(sx + 3, sy - 21, 3.5, 3.5) fill];
		[EGRGB(250, 130, 30) setFill];
		CGPoint nose[3] = { {sx - 1, sy - 15}, {sx + 11, sy - 12}, {sx - 1, sy - 11} };
		[Poly(nose, 3) fill];
		// Fir trees.
		for (int i = 0; i < 2; i++) {
			CGFloat fx = win.origin.x + 38 + i * 36, fy = win.origin.y + 150 - i * 8, k = 1 - i * 0.25;
			[EGRGB(46, 120, 76) setFill];
			CGPoint t1[3] = { {fx, fy - 56 * k}, {fx + 20 * k, fy}, {fx - 20 * k, fy} };
			[Poly(t1, 3) fill];
			[EGRGB(250, 252, 255) setFill];
			CGPoint t2[3] = { {fx, fy - 56 * k}, {fx + 9 * k, fy - 34 * k}, {fx - 9 * k, fy - 34 * k} };
			[Poly(t2, 3) fill];
		}
		[[UIColor whiteColor] setFill];
		CGFloat fl[9][2] = { {20, 30}, {60, 60}, {100, 24}, {140, 56}, {176, 28}, {40, 96}, {120, 90}, {160, 100}, {84, 50} };
		for (int i = 0; i < 9; i++) [Oval(win.origin.x + fl[i][0], win.origin.y + fl[i][1], 6, 6) fill];
		CGContextRestoreGState(ctx);
		[EGRGB(252, 252, 246) setFill];
		UIRectFill(CGRectMake(win.origin.x + win.size.width / 2 - 3, win.origin.y, 6, win.size.height));
		UIRectFill(CGRectMake(win.origin.x, win.origin.y + 100, win.size.width, 6));

		// Shelf units: three rows of goods on boards, with side posts.
		UIColor *wood = EGRGB(156, 100, 58);
		[EGRGB(138, 86, 50) setFill];
		UIRectFill(CGRectMake(14, Y(616), 16, 616 - kCounterEdge));
		UIRectFill(CGRectMake(732, Y(616), 16, 616 - kCounterEdge));
		for (int r = 0; r < 3; r++) {
			[EGRGB(222, 184, 136) setFill];
			UIRectFill(CGRectMake(30, Y(kShelfTop[r] + 106), 702, 106));
			[[UIColor colorWithRed:0.4 green:0.22 blue:0.1 alpha:0.10] setFill];
			UIRectFill(CGRectMake(30, Y(kShelfTop[r] + 106), 702, 10));
		}
		for (int r = 0; r < 3; r++) {
			[wood setFill];
			UIRectFill(CGRectMake(10, Y(kShelfTop[r]), 742, 16));
			[EGRGB(196, 140, 88) setFill];
			UIRectFill(CGRectMake(10, Y(kShelfTop[r]), 742, 4));
		}
		[wood setFill];
		UIRectFill(CGRectMake(10, Y(616), 742, 16));
		[EGRGB(196, 140, 88) setFill];
		UIRectFill(CGRectMake(10, Y(616), 742, 4));

		// Bunting string between the sign and the bell; the flags are sprites that pop in later.
		UIBezierPath *string = [UIBezierPath bezierPath];
		[string moveToPoint:CGPointMake(450, Y(688))];
		[string addQuadCurveToPoint:CGPointMake(690, Y(688)) controlPoint:CGPointMake(570, Y(636))];
		string.lineWidth = 3;
		[EGRGB(150, 100, 60) setStroke];
		[string stroke];

		// Awning along the top.
		for (int i = 0; i < 16; i++) {
			[(i % 2 ? EGRGB(255, 250, 240) : EGRGB(228, 50, 60)) setFill];
			UIRectFill(CGRectMake(i * 64, 0, 64, 46));
			[Oval(i * 64, 20, 64, 52) fill];
		}
		[[UIColor colorWithWhite:0 alpha:0.10] setFill];
		UIRectFill(CGRectMake(0, 70, s.width, 6));
	}];
}

+ (SKTexture *)counterTexture:(CGSize)size {
	return [EGArt backgroundNamed:@"shop_counter" size:size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(216, 160, 102) bottom:EGRGB(176, 118, 70)];
		[[UIColor colorWithRed:0.35 green:0.18 blue:0.05 alpha:0.14] setFill];
		for (int i = 1; i < 4; i++) UIRectFill(CGRectMake(0, i * 62, s.width, 3));
		[[UIColor colorWithRed:1 green:0.85 blue:0.6 alpha:0.14] setFill];
		for (int i = 0; i < 18; i++) UIRectFill(CGRectMake((i * 211) % 980, 12 + (i * 53) % 230, 90 + (i % 4) * 30, 3));
		[[UIColor colorWithRed:0.35 green:0.18 blue:0.05 alpha:0.18] setFill];
		UIRectFill(CGRectMake(0, 24, s.width, 18));
		[EGRGB(108, 66, 36) setFill];
		UIRectFill(CGRectMake(0, 0, s.width, 10));
		[EGRGB(244, 204, 152) setFill];
		UIRectFill(CGRectMake(0, 10, s.width, 12));
	}];
}

#pragma mark - Customers

static const EGCritter kCritterTable[kCritters] = {
	{ "bear",     EGVoiceLow,  {150, 96, 56},   {226, 192, 142}, 0, 3.2, 4,  0.05, 1.0, 6 },
	{ "fox",      EGVoiceLow,  {236, 126, 46},  {255, 242, 224}, 1, 1.8, 8,  0.0,  0.8, 7 },
	{ "penguin",  EGVoiceHigh, {44, 54, 86},    {250, 250, 255}, 3, 2.8, 3,  0.14, 0.9, 8 },
	{ "rabbit",   EGVoiceHigh, {232, 226, 236}, {255, 255, 255}, 2, 2.0, 26, 0.0,  0.7, 4 },
	{ "cat",      EGVoiceHigh, {142, 142, 158}, {236, 236, 242}, 1, 2.6, 2,  0.02, 0.5, 7 },
	{ "hedgehog", EGVoiceHigh, {128, 92, 68},   {242, 216, 182}, 0, 3.4, 3,  0.0,  0.3, 12 },
	{ "seal",     EGVoiceLow,  {128, 150, 178}, {222, 232, 242}, 3, 3.0, 16, 0.1,  0.9, 5 },
	{ "mouse",    EGVoiceHigh, {192, 186, 198}, {246, 240, 246}, 0, 2.2, 5,  0.0,  0.6, 10 },
};

const EGCritter *ShopCritter(int kind) { return &kCritterTable[kind % kCritters]; }

+ (SKTexture *)critterTexture:(int)kind {
	NSString *key = [NSString stringWithFormat:@"shop_critter_%d", kind];
	return [EGArt textureNamed:key size:CGSizeMake(190, 280) draw:^(CGContextRef ctx, CGSize s) {
		const EGCritter *c = ShopCritter(kind);
		UIColor *fur = EGRGB(c->fur[0], c->fur[1], c->fur[2]);
		UIColor *belly = EGRGB(c->belly[0], c->belly[1], c->belly[2]);
		UIColor *ink = EGRGB(40, 30, 44);
		CGFloat cx = 95, hy = 60; // head top
		// Hedgehog spikes sit behind the head.
		if (kind == 5) {
			[EGRGB(86, 60, 44) setFill];
			for (int i = 0; i < 15; i++) {
				CGFloat a = M_PI * (1.02 + 0.96 * i / 14.0);
				CGPoint ctr = CGPointMake(cx, hy + 66);
				CGPoint pts[3] = { {ctr.x + 56 * cos(a - 0.12), ctr.y + 56 * sin(a - 0.12)},
					{ctr.x + 88 * cos(a), ctr.y + 84 * sin(a)}, {ctr.x + 56 * cos(a + 0.12), ctr.y + 56 * sin(a + 0.12)} };
				[Poly(pts, 3) fill];
			}
		}
		// Ears.
		UIColor *inner = (kind == 1) ? EGRGB(60, 40, 40) : EGRGB(255, 170, 190);
		switch (c->ears) {
			case 0: {
				CGFloat er = kind == 7 ? 38 : kind == 5 ? 17 : 26;
				CGFloat ey = kind == 5 ? hy + 14 : hy + 4;
				for (int sd = -1; sd <= 1; sd += 2) {
					CGFloat ex = cx + sd * (kind == 7 ? 54 : 52);
					Blob(Oval(ex - er, ey - er, er * 2, er * 2), fur, 3);
					[(kind == 5 ? belly : inner) setFill];
					[Oval(ex - er * 0.6, ey - er * 0.6, er * 1.2, er * 1.2) fill];
				}
				break;
			}
			case 1:
				for (int sd = -1; sd <= 1; sd += 2) {
					CGPoint pts[3] = { {cx + sd * 66, hy + 30}, {cx + sd * 52, hy - 34}, {cx + sd * 18, hy + 12} };
					Blob(Poly(pts, 3), fur, 3);
					CGPoint in[3] = { {cx + sd * 58, hy + 18}, {cx + sd * 51, hy - 14}, {cx + sd * 32, hy + 12} };
					[inner setFill];
					[Poly(in, 3) fill];
				}
				break;
			case 2:
				for (int sd = -1; sd <= 1; sd += 2) {
					Blob(Oval(cx + sd * 30 - 16, 2, 32, 96), fur, 3);
					[inner setFill];
					[Oval(cx + sd * 30 - 8, 14, 16, 70) fill];
				}
				break;
			default: break;
		}
		// Body, then head.
		Blob(Oval(30, 164, 130, 150), fur, 3);
		Blob(Oval(52, 176, 86, 130), belly, 0);
		if (kind == 2) { // the penguin's white front is a shield
			[belly setFill];
			[Oval(48, 172, 94, 140) fill];
		}
		Blob(Oval(30, hy, 130, 118), fur, 3);
		// Face patch / muzzle.
		switch (kind) {
			case 2: [belly setFill]; [Oval(48, hy + 28, 94, 84) fill]; break;
			case 1: [belly setFill]; [Oval(44, hy + 62, 102, 52) fill]; [Oval(58, hy + 40, 74, 62) fill]; break;
			case 5: [belly setFill]; [Oval(46, hy + 34, 98, 76) fill]; break;
			default: [belly setFill]; [Oval(62, hy + 58, 66, 48) fill]; break;
		}
		if (kind == 4) { // forehead stripes
			[Shade(fur, 0.6) setStroke];
			for (int i = -1; i <= 1; i++) {
				UIBezierPath *l = [UIBezierPath bezierPath];
				[l moveToPoint:CGPointMake(cx + i * 14, hy + 4)];
				[l addLineToPoint:CGPointMake(cx + i * 11, hy + 24)];
				l.lineWidth = 5;
				l.lineCapStyle = kCGLineCapRound;
				[l stroke];
			}
		}
		// Eyes, nose, mouth.
		[EGArt drawEyesAt:CGPointMake(cx, hy + 54) spacing:56 radius:8];
		switch (kind) {
			case 2: { // beak
				CGPoint b[3] = { {cx - 12, hy + 70}, {cx + 12, hy + 70}, {cx, hy + 88} };
				Blob(Poly(b, 3), EGRGB(255, 160, 40), 2);
				break;
			}
			case 3: // pink nose, buck teeth
				Blob(Oval(cx - 8, hy + 70, 16, 11), EGRGB(255, 140, 170), 0);
				[[UIColor whiteColor] setFill];
				[Round(cx - 8, hy + 88, 7, 12, 2) fill];
				[Round(cx + 1, hy + 88, 7, 12, 2) fill];
				[EGArt drawSmileAt:CGPointMake(cx, hy + 84) width:34];
				break;
			case 4: {
				CGPoint n[3] = { {cx - 8, hy + 70}, {cx + 8, hy + 70}, {cx, hy + 80} };
				Blob(Poly(n, 3), EGRGB(255, 140, 160), 0);
				[ink setStroke];
				for (int sd = -1; sd <= 1; sd += 2) for (int i = 0; i < 3; i++) {
					UIBezierPath *w = [UIBezierPath bezierPath];
					[w moveToPoint:CGPointMake(cx + sd * 30, hy + 78 + (i - 1) * 3)];
					[w addLineToPoint:CGPointMake(cx + sd * 66, hy + 70 + (i - 1) * 12)];
					w.lineWidth = 2;
					[w stroke];
				}
				[EGArt drawSmileAt:CGPointMake(cx, hy + 84) width:30];
				break;
			}
			case 7: {
				CGPoint n[3] = { {cx - 8, hy + 70}, {cx + 8, hy + 70}, {cx, hy + 82} };
				Blob(Poly(n, 3), EGRGB(255, 130, 160), 0);
				[EGArt drawSmileAt:CGPointMake(cx, hy + 86) width:30];
				break;
			}
			default:
				Blob(Oval(cx - 11, hy + 68, 22, 15), kind == 6 ? EGRGB(40, 50, 70) : ink, 0);
				[EGArt drawSmileAt:CGPointMake(cx, hy + 86) width:34];
				break;
		}
		if (kind == 6) { // whisker dots
			[ink setFill];
			for (int sd = -1; sd <= 1; sd += 2) for (int i = 0; i < 3; i++)
				[Oval(cx + sd * (20 + i * 8) - 1.5, hy + 88 + (i % 2) * 5, 3, 3) fill];
		}
		// Cheeks.
		[[UIColor colorWithRed:1 green:0.45 blue:0.5 alpha:0.35] setFill];
		[Oval(cx - 56, hy + 76, 18, 12) fill];
		[Oval(cx + 38, hy + 76, 18, 12) fill];
	}];
}

+ (SKTexture *)armTexture {
	return [EGArt textureNamed:@"shop_arm" size:CGSizeMake(38, 96) draw:^(CGContextRef ctx, CGSize s) {
		[[UIColor whiteColor] setFill];
		[Round(4, 4, 30, 88, 15) fill];
		[[UIColor colorWithWhite:0 alpha:0.14] setStroke];
		UIBezierPath *e = Round(4, 4, 30, 88, 15);
		e.lineWidth = 3;
		[e stroke];
	}];
}

#pragma mark - Things on the counter

+ (SKTexture *)bubbleTexture {
	return [EGArt textureNamed:@"shop_bubble" size:CGSizeMake(280, 226) draw:^(CGContextRef ctx, CGSize s) {
		[[UIColor colorWithWhite:0 alpha:0.12] setFill];
		[Round(10, 12, 262, 186, 38) fill];
		[[UIColor whiteColor] setFill];
		UIBezierPath *b = Round(6, 6, 262, 186, 38);
		[b fill];
		CGPoint tail[3] = { {112, 186}, {146, 186}, {120, 220} };
		[Poly(tail, 3) fill];
		[EGRGB(255, 205, 90) setStroke];
		b.lineWidth = 6;
		[b stroke];
		UIBezierPath *t = [UIBezierPath bezierPath];
		[t moveToPoint:CGPointMake(114, 191)];
		[t addLineToPoint:CGPointMake(120, 218)];
		[t addLineToPoint:CGPointMake(144, 191)];
		t.lineWidth = 6;
		t.lineJoinStyle = kCGLineJoinRound;
		[t stroke];
		[[UIColor whiteColor] setFill];
		UIRectFill(CGRectMake(117, 183, 26, 9));
	}];
}

+ (SKTexture *)tillTexture {
	return [EGArt textureNamed:@"shop_till" size:CGSizeMake(220, 210) draw:^(CGContextRef ctx, CGSize s) {
		Blob(Round(4, 50, 212, 156, 22), EGRGB(72, 172, 192), 3);
		[[UIColor colorWithWhite:0 alpha:0.10] setFill];
		[Round(10, 150, 200, 50, 14) fill];
		Blob(Round(26, 2, 168, 74, 14), EGRGB(48, 58, 72), 3);
		[EGRGB(26, 46, 36) setFill];
		[Round(36, 10, 148, 56, 9) fill];
		[[UIColor colorWithRed:0.5 green:1 blue:0.6 alpha:0.08] setFill];
		[Round(36, 10, 148, 20, 9) fill];
		UIColor *keys[3] = { EGRGB(255, 244, 214), EGRGB(255, 214, 90), EGRGB(255, 160, 190) };
		for (int r = 0; r < 3; r++) for (int c = 0; c < 3; c++) {
			Blob(Round(26 + c * 38, 88 + r * 22, 31, 17, 6), keys[(r + c) % 3], 2);
		}
		[[UIColor colorWithWhite:0 alpha:0.12] setFill];
		[Oval(134, 94, 56, 56) fill];
		Blob(Round(24, 166, 172, 32, 9), EGRGB(52, 134, 154), 2);
		Blob(Round(78, 175, 64, 12, 6), EGRGB(150, 215, 225), 2);
	}];
}

+ (SKTexture *)trayTexture {
	return [EGArt textureNamed:@"shop_tray" size:CGSizeMake(196, 52) draw:^(CGContextRef ctx, CGSize s) {
		Blob(Round(2, 2, 192, 48, 12), EGRGB(150, 100, 60), 3);
		[EGRGB(96, 60, 36) setFill];
		for (int i = 0; i < 6; i++) [Oval(10 + i * 30, 10, 27, 30) fill];
	}];
}

+ (SKTexture *)scannerTexture {
	return [EGArt textureNamed:@"shop_scanner" size:CGSizeMake(170, 100) draw:^(CGContextRef ctx, CGSize s) {
		Blob(Round(4, 14, 162, 82, 16), EGRGB(226, 232, 238), 3);
		[EGRGB(34, 40, 52) setFill];
		[Round(20, 26, 130, 52, 10) fill];
		[[UIColor colorWithWhite:1 alpha:0.12] setFill];
		[Round(20, 26, 130, 18, 10) fill];
		[EGRGB(90, 220, 120) setFill];
		[Oval(140, 82, 8, 8) fill];
	}];
}

+ (SKTexture *)scanLineTexture {
	return [EGArt textureNamed:@"shop_scanline" size:CGSizeMake(120, 8) draw:^(CGContextRef ctx, CGSize s) {
		[[UIColor colorWithRed:1 green:0.2 blue:0.2 alpha:0.35] setFill];
		[Round(0, 0, 120, 8, 4) fill];
		[EGRGB(255, 70, 70) setFill];
		[Round(4, 2.5, 112, 3, 1.5) fill];
	}];
}

+ (SKTexture *)coinTexture {
	return [EGArt textureNamed:@"shop_coin" size:CGSizeMake(60, 60) draw:^(CGContextRef ctx, CGSize s) {
		[[UIColor colorWithWhite:0 alpha:0.15] setFill];
		[Oval(4, 8, 52, 50) fill];
		Blob(Oval(3, 3, 52, 52), EGRGB(255, 208, 62), 3);
		UIBezierPath *ring = Oval(10, 10, 38, 38);
		ring.lineWidth = 3;
		[EGRGB(240, 165, 30) setStroke];
		[ring stroke];
		[EGRGB(255, 238, 150) setFill];
		[[EGArt starPathCenter:CGPointMake(29, 30) outer:14 inner:6 points:5] fill];
	}];
}

+ (SKTexture *)bagTexture {
	return [EGArt textureNamed:@"shop_bag" size:CGSizeMake(100, 118) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *rope = [UIBezierPath bezierPath];
		[rope moveToPoint:CGPointMake(32, 36)];
		[rope addCurveToPoint:CGPointMake(68, 36) controlPoint1:CGPointMake(30, -6) controlPoint2:CGPointMake(70, -6)];
		rope.lineWidth = 6;
		[EGRGB(150, 100, 60) setStroke];
		[rope stroke];
		CGPoint body[4] = { {8, 30}, {92, 30}, {96, 112}, {4, 112} };
		Blob(Poly(body, 4), EGRGB(210, 164, 108), 3);
		[EGRGB(228, 188, 134) setFill];
		UIRectFill(CGRectMake(8, 30, 84, 12));
		[[UIColor colorWithWhite:0 alpha:0.08] setFill];
		UIRectFill(CGRectMake(48, 42, 46, 70));
		Blob(Oval(32, 56, 36, 34), EGRGB(228, 48, 52), 2);
		Leaf(50, 58, 16, -8, EGRGB(90, 190, 70));
	}];
}

+ (SKTexture *)handTexture {
	return [EGArt textureNamed:@"shop_hand" size:CGSizeMake(100, 136) draw:^(CGContextRef ctx, CGSize s) {
		NSArray<UIBezierPath *> *parts = @[
			Round(29, 4, 24, 66, 12), Round(20, 50, 66, 64, 24), Oval(48, 46, 24, 26), Oval(64, 52, 22, 24), Round(6, 66, 30, 22, 11) ];
		UIColor *rim = EGRGB(120, 130, 160);
		for (UIBezierPath *p in parts) {
			p.lineWidth = 6;
			[rim setStroke];
			[p stroke];
		}
		[[UIColor whiteColor] setFill];
		for (UIBezierPath *p in parts) [p fill];
		UIBezierPath *cuff = Round(22, 108, 62, 24, 10);
		[EGRGB(255, 160, 90) setFill];
		[cuff fill];
		cuff.lineWidth = 4;
		[rim setStroke];
		[cuff stroke];
	}];
}

+ (SKTexture *)ringTexture {
	return [EGArt textureNamed:@"shop_ring" size:CGSizeMake(130, 130) draw:^(CGContextRef ctx, CGSize s) {
		for (int i = 0; i < 3; i++) {
			UIBezierPath *r = Oval(10 + i * 3, 10 + i * 3, 110 - i * 6, 110 - i * 6);
			r.lineWidth = 16 - i * 5;
			[[UIColor colorWithRed:1 green:0.84 blue:0.25 alpha:0.28 + i * 0.3] setStroke];
			[r stroke];
		}
	}];
}

+ (SKTexture *)tickTexture {
	return [EGArt textureNamed:@"shop_tick" size:CGSizeMake(40, 40) draw:^(CGContextRef ctx, CGSize s) {
		Blob(Oval(2, 2, 36, 36), EGRGB(70, 190, 100), 3);
		UIBezierPath *t = [UIBezierPath bezierPath];
		[t moveToPoint:CGPointMake(11, 21)];
		[t addLineToPoint:CGPointMake(18, 28)];
		[t addLineToPoint:CGPointMake(30, 13)];
		t.lineWidth = 5;
		t.lineCapStyle = kCGLineCapRound;
		t.lineJoinStyle = kCGLineJoinRound;
		[[UIColor whiteColor] setStroke];
		[t stroke];
	}];
}

+ (SKTexture *)okTexture {
	return [EGArt textureNamed:@"shop_ok" size:CGSizeMake(70, 70) draw:^(CGContextRef ctx, CGSize s) {
		Blob(Oval(4, 4, 60, 60), EGRGB(70, 195, 100), 3);
		[EGRGB(120, 225, 140) setFill];
		[Oval(12, 9, 44, 30) fill];
		UIBezierPath *t = [UIBezierPath bezierPath];
		[t moveToPoint:CGPointMake(20, 36)];
		[t addLineToPoint:CGPointMake(30, 46)];
		[t addLineToPoint:CGPointMake(48, 22)];
		t.lineWidth = 8;
		t.lineCapStyle = kCGLineCapRound;
		t.lineJoinStyle = kCGLineJoinRound;
		[[UIColor whiteColor] setStroke];
		[t stroke];
	}];
}

+ (SKTexture *)signTexture {
	return [EGArt textureNamed:@"shop_sign" size:CGSizeMake(270, 76) draw:^(CGContextRef ctx, CGSize s) {
		Blob(Round(4, 4, 262, 68, 16), EGRGB(176, 118, 66), 4);
		[EGRGB(238, 190, 120) setFill];
		[Round(12, 12, 246, 52, 10) fill];
		Blob(Oval(26, 18, 40, 40), EGRGB(228, 48, 52), 2);
		Leaf(46, 20, 18, -8, EGRGB(90, 190, 70));
		Blob([EGArt starPathCenter:CGPointMake(100, 38) outer:15 inner:6.5 points:5], EGRGB(255, 220, 70), 2);
		for (int i = 0; i < 3; i++) Blob(Oval(140 + i * 40, 20, 32, 32), EGRGB(150, 100, 60), 2);
	}];
}

+ (SKTexture *)flagTexture {
	return [EGArt textureNamed:@"shop_flag" size:CGSizeMake(46, 58) draw:^(CGContextRef ctx, CGSize s) {
		CGPoint f[3] = { {2, 2}, {44, 2}, {23, 56} };
		[[UIColor whiteColor] setFill];
		[Poly(f, 3) fill];
	}];
}

+ (SKTexture *)bellTexture {
	return [EGArt textureNamed:@"shop_bell" size:CGSizeMake(56, 70) draw:^(CGContextRef ctx, CGSize s) {
		Blob(Round(22, 4, 12, 16, 4), EGRGB(210, 40, 60), 2);
		UIBezierPath *b = [UIBezierPath bezierPath];
		[b moveToPoint:CGPointMake(28, 14)];
		[b addCurveToPoint:CGPointMake(50, 52) controlPoint1:CGPointMake(42, 14) controlPoint2:CGPointMake(44, 40)];
		[b addLineToPoint:CGPointMake(6, 52)];
		[b addCurveToPoint:CGPointMake(28, 14) controlPoint1:CGPointMake(12, 40) controlPoint2:CGPointMake(14, 14)];
		Blob(b, EGRGB(255, 205, 60), 3);
		Shine(18, 24, 8, 16);
		Blob(Oval(22, 52, 12, 12), EGRGB(200, 140, 30), 2);
	}];
}

+ (SKTexture *)questionTexture {
	return [EGArt textureNamed:@"shop_question" size:CGSizeMake(80, 110) draw:^(CGContextRef ctx, CGSize s) {
		UIFont *f = [UIFont fontWithName:@"AvenirNext-Heavy" size:96] ?: [UIFont boldSystemFontOfSize:96];
		NSDictionary *a = @{ NSFontAttributeName: f, NSForegroundColorAttributeName: EGRGB(255, 150, 40),
			NSStrokeColorAttributeName: EGRGB(190, 90, 10), NSStrokeWidthAttributeName: @(-5) };
		CGSize ts = [@"?" sizeWithAttributes:a];
		[@"?" drawAtPoint:CGPointMake((s.width - ts.width) / 2, (s.height - ts.height) / 2) withAttributes:a];
	}];
}

+ (SKTexture *)tagTexture {
	return [EGArt textureNamed:@"shop_tag" size:CGSizeMake(92, 56) draw:^(CGContextRef ctx, CGSize s) {
		Blob(Round(3, 6, 86, 46, 14), EGRGB(255, 252, 240), 0);
		UIBezierPath *e = Round(3, 6, 86, 46, 14);
		e.lineWidth = 4;
		[EGRGB(235, 90, 100) setStroke];
		[e stroke];
		[EGRGB(235, 90, 100) setFill];
		[Oval(10, 25, 8, 8) fill];
	}];
}

+ (SKTexture *)numeral:(int)n lcd:(BOOL)lcd {
	NSString *str = [NSString stringWithFormat:@"%d", n];
	CGFloat h = lcd ? 44 : 84;
	CGFloat w = (lcd ? 28 : 52) * str.length + 12;
	NSString *key = [NSString stringWithFormat:@"shop_num_%d_%d", n, lcd];
	return [EGArt textureNamed:key size:CGSizeMake(w, h) draw:^(CGContextRef ctx, CGSize s) {
		UIFont *f = [UIFont fontWithName:@"AvenirNext-Heavy" size:lcd ? 40 : 76] ?: [UIFont boldSystemFontOfSize:lcd ? 40 : 76];
		NSMutableDictionary *a = [@{ NSFontAttributeName: f,
			NSForegroundColorAttributeName: lcd ? EGRGB(130, 255, 150) : EGRGB(70, 90, 190) } mutableCopy];
		if (!lcd) {
			a[NSStrokeColorAttributeName] = EGRGB(40, 50, 120);
			a[NSStrokeWidthAttributeName] = @(-4);
		}
		CGSize ts = [str sizeWithAttributes:a];
		[str drawAtPoint:CGPointMake((s.width - ts.width) / 2, (s.height - ts.height) / 2) withAttributes:a];
	}];
}

@end

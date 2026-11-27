#import "EGHarborScene.h"

// Ship Harbor: drag each boat to the dock with the same color and shape.
// Docking toots the horn; tapping any boat toots. A boat dropped elsewhere floats
// home again (never a fail). When all are docked they sail away and new ones arrive.

typedef NS_ENUM(int, EGShape) { EGShapeCircle, EGShapeTriangle, EGShapeSquare, EGShapeStar };
static const int kBoatsPerRound = 3;
static const CGFloat kDockY = 118;
static const CGFloat kSnapDistance = 175;

static UIColor *ComboColor(int i) {
	switch (i) {
		case 0: return EGRGB(235, 70, 70);
		case 1: return EGRGB(255, 195, 30);
		case 2: return EGRGB(60, 185, 95);
		default: return EGRGB(70, 130, 245);
	}
}

static void DrawShape(EGShape shape, CGPoint c, CGFloat r, UIColor *color) {
	[color setFill];
	UIBezierPath *p;
	switch (shape) {
		case EGShapeCircle: p = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x - r, c.y - r, 2 * r, 2 * r)]; break;
		case EGShapeSquare: p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(c.x - r * 0.88, c.y - r * 0.88, r * 1.76, r * 1.76) cornerRadius:r * 0.2]; break;
		case EGShapeTriangle:
			p = [UIBezierPath bezierPath];
			[p moveToPoint:CGPointMake(c.x, c.y - r)];
			[p addLineToPoint:CGPointMake(c.x + r, c.y + r * 0.8)];
			[p addLineToPoint:CGPointMake(c.x - r, c.y + r * 0.8)];
			[p closePath];
			break;
		case EGShapeStar: p = [EGArt starPathCenter:c outer:r * 1.1 inner:r * 0.5 points:5]; break;
	}
	[p fill];
	p.lineWidth = 4;
	[[UIColor whiteColor] setStroke];
	[p stroke];
}

@interface EGBoat : SKNode
@property (nonatomic, strong) SKSpriteNode *body;
@property (nonatomic) int combo;
@property (nonatomic) CGPoint home;
@property (nonatomic) BOOL docked;
@property (nonatomic, copy) NSString *horn;
@end
@implementation EGBoat
@end

@implementation EGHarborScene {
	NSMutableArray<EGBoat *> *_boats;
	NSMutableArray<SKSpriteNode *> *_docks; // userData[@"combo"]
	NSMutableDictionary<NSValue *, EGBoat *> *_drags;
	NSMutableDictionary<NSValue *, NSValue *> *_dragOffsets;
	BOOL _roundOver;
}

+ (NSString *)menuVoice { return @"menu_boats"; }

+ (void)drawBoatIn:(CGRect)r combo:(int)i {
	CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
	UIColor *c = ComboColor(i);
	// Mast and sail.
	[EGRGB(130, 85, 50) setFill];
	UIRectFill(CGRectMake(x + w * 0.47, y + h * 0.06, w * 0.05, h * 0.62));
	UIBezierPath *sail = [UIBezierPath bezierPath];
	[sail moveToPoint:CGPointMake(x + w * 0.54, y + h * 0.08)];
	[sail addLineToPoint:CGPointMake(x + w * 0.54, y + h * 0.64)];
	[sail addLineToPoint:CGPointMake(x + w * 0.92, y + h * 0.64)];
	[sail closePath];
	[EGRGB(255, 252, 240) setFill];
	[sail fill];
	UIBezierPath *jib = [UIBezierPath bezierPath];
	[jib moveToPoint:CGPointMake(x + w * 0.45, y + h * 0.14)];
	[jib addLineToPoint:CGPointMake(x + w * 0.45, y + h * 0.64)];
	[jib addLineToPoint:CGPointMake(x + w * 0.14, y + h * 0.64)];
	[jib closePath];
	[jib fill];
	DrawShape((EGShape)i, CGPointMake(x + w * 0.67, y + h * 0.48), w * 0.075, c);
	// Hull.
	UIBezierPath *hull = [UIBezierPath bezierPath];
	[hull moveToPoint:CGPointMake(x + w * 0.02, y + h * 0.68)];
	[hull addLineToPoint:CGPointMake(x + w * 0.98, y + h * 0.68)];
	[hull addLineToPoint:CGPointMake(x + w * 0.84, y + h * 0.97)];
	[hull addLineToPoint:CGPointMake(x + w * 0.16, y + h * 0.97)];
	[hull closePath];
	[c setFill];
	[hull fill];
	[[UIColor colorWithWhite:1 alpha:0.6] setFill];
	UIRectFill(CGRectMake(x + w * 0.08, y + h * 0.74, w * 0.84, h * 0.04));
	for (int k = 0; k < 3; k++) [EGArt fillEllipse:CGRectMake(x + w * (0.3 + k * 0.15), y + h * 0.81, w * 0.07, w * 0.07) color:[UIColor whiteColor]];
}

+ (SKTexture *)boatTexture:(int)i {
	return [EGArt textureNamed:[NSString stringWithFormat:@"boat_%d", i] size:CGSizeMake(220, 180) draw:^(CGContextRef ctx, CGSize s) {
		[self drawBoatIn:CGRectMake(0, 0, s.width, s.height) combo:i];
	}];
}

+ (SKTexture *)dockTexture:(int)i {
	return [EGArt textureNamed:[NSString stringWithFormat:@"dock_%d", i] size:CGSizeMake(250, 200) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *c = ComboColor(i);
		// Water berth cut into the pier.
		[EGRGB(40, 140, 200) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(14, 40, s.width - 28, s.height - 54) cornerRadius:20] fill];
		UIBezierPath *outline = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(14, 40, s.width - 28, s.height - 54) cornerRadius:20];
		outline.lineWidth = 12;
		[c setStroke];
		[outline stroke];
		// Sign with the shape.
		[EGArt fillEllipse:CGRectMake(s.width / 2 - 38, 2, 76, 76) color:[UIColor whiteColor]];
		DrawShape((EGShape)i, CGPointMake(s.width / 2, 41), 24, c);
	}];
}

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_harbor" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height * 0.6) top:EGRGB(130, 200, 255) bottom:EGRGB(200, 235, 255)];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, s.height * 0.6, s.width, s.height * 0.4) top:EGRGB(50, 160, 220) bottom:EGRGB(30, 110, 190)];
		[EGArt fillEllipse:CGRectMake(s.width - 110, 24, 70, 70) color:EGRGB(255, 220, 80)];
		[self drawBoatIn:CGRectMake(70, 40, 200, 164) combo:0];
		[self drawBoatIn:CGRectMake(260, 100, 110, 90) combo:3];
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
		[EGArt fillEllipse:CGRectMake(860, 40, 100, 100) color:EGRGB(255, 220, 80)];
		for (int i = 0; i < 3; i++) {
			CGFloat cx = 260 + i * 220, cy = 70 + (i % 2) * 40;
			[EGArt fillEllipse:CGRectMake(cx - 60, cy - 20, 120, 50) color:[UIColor whiteColor]];
			[EGArt fillEllipse:CGRectMake(cx - 30, cy - 45, 70, 60) color:[UIColor whiteColor]];
		}
		// Lighthouse on a little island.
		[EGArt fillEllipse:CGRectMake(860, 225, 160, 60) color:EGRGB(140, 130, 120)];
		[EGRGB(255, 255, 255) setFill];
		UIBezierPath *tower = [UIBezierPath bezierPath];
		[tower moveToPoint:CGPointMake(915, 240)];
		[tower addLineToPoint:CGPointMake(965, 240)];
		[tower addLineToPoint:CGPointMake(955, 130)];
		[tower addLineToPoint:CGPointMake(925, 130)];
		[tower closePath];
		[tower fill];
		[EGRGB(230, 70, 70) setFill];
		UIRectFill(CGRectMake(920, 170, 40, 18));
		UIRectFill(CGRectMake(917, 210, 46, 18));
		[EGArt fillEllipse:CGRectMake(922, 108, 36, 30) color:EGRGB(255, 230, 120)];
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
	_boats = [NSMutableArray array];
	_docks = [NSMutableArray array];
	_drags = [NSMutableDictionary dictionary];
	_dragOffsets = [NSMutableDictionary dictionary];
	[self startRoundArriving:NO];
	[self say:@"boats_intro" after:0.5];
}

- (NSArray<NSNumber *> *)shuffled:(NSArray<NSNumber *> *)a {
	NSMutableArray *m = [a mutableCopy];
	for (NSUInteger i = m.count; i > 1; i--) [m exchangeObjectAtIndex:i - 1 withObjectAtIndex:arc4random_uniform((uint32_t)i)];
	return m;
}

- (void)startRoundArriving:(BOOL)arrive {
	_roundOver = NO;
	for (SKNode *d in _docks) [d removeFromParent];
	[_docks removeAllObjects];
	[_boats removeAllObjects];

	NSArray *combos = [[self shuffled:@[ @0, @1, @2, @3 ]] subarrayWithRange:NSMakeRange(0, kBoatsPerRound)];
	NSArray *dockOrder = [self shuffled:combos];
	NSArray *boatOrder = [self shuffled:combos];
	NSArray *horns = @[ @"horn_low", @"horn_mid", @"horn_high" ];
	CGFloat xs[kBoatsPerRound] = {200, 512, 824};

	for (int i = 0; i < kBoatsPerRound; i++) {
		int c = [dockOrder[i] intValue];
		SKSpriteNode *dock = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene dockTexture:c]];
		dock.position = CGPointMake(xs[i], kDockY);
		dock.userData = [@{ @"combo" : @(c) } mutableCopy];
		[self addChild:dock];
		[_docks addObject:dock];
	}
	for (int i = 0; i < kBoatsPerRound; i++) {
		EGBoat *b = [EGBoat node];
		b.combo = [boatOrder[i] intValue];
		b.horn = horns[i];
		b.body = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene boatTexture:b.combo]];
		[b addChild:b.body];
		SKAction *bob = [SKAction sequence:@[ [SKAction moveByX:0 y:7 duration:0.9], [SKAction moveByX:0 y:-7 duration:0.9] ]];
		bob.timingMode = SKActionTimingEaseInEaseOut;
		[b.body runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.3], [SKAction repeatActionForever:bob] ]]];
		b.home = CGPointMake(xs[i] + EGRand(-30, 30), 430 + EGRand(-25, 25));
		b.zPosition = 10;
		[self addChild:b];
		[_boats addObject:b];
		if (arrive) {
			b.position = CGPointMake(-160 - i * 120, b.home.y);
			SKAction *sail = [SKAction moveTo:b.home duration:1.6 + i * 0.3];
			sail.timingMode = SKActionTimingEaseOut;
			[b runAction:sail withKey:@"move"];
		} else {
			b.position = b.home;
		}
	}
	if (arrive) [EGSound play:@"horn_mid"];
}

- (SKSpriteNode *)dockForCombo:(int)combo {
	for (SKSpriteNode *d in _docks) if ([d.userData[@"combo"] intValue] == combo) return d;
	return nil;
}

- (CGPoint)berthOf:(SKSpriteNode *)dock {
	return CGPointMake(dock.position.x, dock.position.y + 30);
}

#pragma mark - Touch

- (void)autoPlayStep {
	EGBoat *b = nil;
	for (EGBoat *o in _boats) if (!o.docked && ![o actionForKey:@"move"]) { b = o; break; }
	if (!b || _roundOver) {
		[super autoPlayStep];
		return;
	}
	SKSpriteNode *dock = arc4random_uniform(3) ? [self dockForCombo:b.combo] : _docks[arc4random_uniform((uint32_t)_docks.count)];
	[self touchBegan:nil at:b.position];
	[self touchMoved:nil at:CGPointMake((b.position.x + dock.position.x) / 2, 300)];
	[self touchMoved:nil at:[self berthOf:dock]];
	[self touchEnded:nil at:[self berthOf:dock]];
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	EGBoat *best = nil;
	CGFloat bestD = CGFLOAT_MAX;
	for (EGBoat *b in _boats) {
		CGFloat d = EGDist(p, b.position);
		if (d < 130 && d < bestD && ![[_drags allValues] containsObject:b]) { best = b; bestD = d; }
	}
	if (best) {
		[EGSound play:best.horn];
		[self burstAt:CGPointMake(best.position.x + 20, best.position.y + 80) color:[UIColor whiteColor] count:4];
		if (best.docked || _roundOver) {
			[self bounce:best.body];
			return YES;
		}
		[best removeActionForKey:@"move"];
		NSValue *key = [NSValue valueWithNonretainedObject:touch];
		_drags[key] = best;
		_dragOffsets[key] = [NSValue valueWithCGPoint:CGPointMake(best.position.x - p.x, best.position.y - p.y)];
		best.zPosition = 30;
		[best.body runAction:[SKAction scaleTo:1.1 duration:0.1]];
		return YES;
	}
	for (SKSpriteNode *d in _docks) {
		if (CGRectContainsPoint(d.frame, p)) {
			[self bounce:d];
			[EGSound play:@"bubble"];
			return YES;
		}
	}
	return NO;
}

- (void)touchMoved:(UITouch *)touch at:(CGPoint)p {
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	EGBoat *b = _drags[key];
	if (!b) return;
	CGPoint off = [_dragOffsets[key] CGPointValue];
	CGPoint np = CGPointMake(MIN(MAX(p.x + off.x, 90), self.size.width - 90), MIN(MAX(p.y + off.y, 90), self.size.height - 90));
	CGFloat dx = np.x - b.position.x;
	b.position = np;
	b.zRotation = MAX(-0.25, MIN(0.25, -dx * 0.02));
}

- (void)touchEnded:(UITouch *)touch at:(CGPoint)p {
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	EGBoat *b = _drags[key];
	if (!b) return;
	[_drags removeObjectForKey:key];
	[_dragOffsets removeObjectForKey:key];
	[b runAction:[SKAction rotateToAngle:0 duration:0.15]];
	[b.body runAction:[SKAction scaleTo:1.0 duration:0.1]];
	b.zPosition = 10;

	SKSpriteNode *match = [self dockForCombo:b.combo];
	if (match && EGDist(b.position, [self berthOf:match]) < kSnapDistance) {
		[self dock:b at:match];
		return;
	}
	// Not home yet: drift back and hint at the right dock.
	[EGSound play:@"bloop"];
	SKAction *back = [SKAction moveTo:b.home duration:0.7];
	back.timingMode = SKActionTimingEaseOut;
	[b runAction:back withKey:@"move"];
	[self bounce:match];
}

- (void)dock:(EGBoat *)b at:(SKSpriteNode *)dock {
	b.docked = YES;
	SKAction *slide = [SKAction moveTo:[self berthOf:dock] duration:0.25];
	slide.timingMode = SKActionTimingEaseOut;
	[b runAction:slide withKey:@"move"];
	[EGSound play:b.horn];
	[EGSound play:@"sparkle"];
	[self burstAt:[self berthOf:dock] color:ComboColor(b.combo) count:14];
	[self bounce:dock];

	BOOL all = YES;
	for (EGBoat *o in _boats) all = all && o.docked;
	if (!all) {
		NSArray *praise = @[ @"toot", @"yay", @"great_job", @"hooray" ];
		[self say:praise[arc4random_uniform((uint32_t)praise.count)] after:0.3];
		return;
	}
	_roundOver = YES;
	__weak EGHarborScene *ws = self;
	[self after:0.5 run:^{
		[ws confetti];
		[EGSound say:@"you_did_it"];
	}];
	[self after:3.0 run:^{ [ws sailAway]; }];
}

- (void)sailAway {
	int i = 0;
	for (EGBoat *b in _boats) {
		SKAction *go = [SKAction sequence:@[
			[SKAction waitForDuration:i * 0.35],
			[SKAction runBlock:^{ [EGSound play:b.horn volume:0.7]; }],
			[SKAction moveTo:CGPointMake(b.position.x, 430) duration:0.5],
			[SKAction moveTo:CGPointMake(self.size.width + 200, 430 + EGRand(-30, 30)) duration:1.6],
			[SKAction removeFromParent] ]];
		[b runAction:go];
		i++;
	}
	__weak EGHarborScene *ws = self;
	[self after:3.0 run:^{ [ws startRoundArriving:YES]; }];
}

@end

#import "EGFishScene.h"

// Feed the Fish: fish swim back and forth; tap one to feed it and it wiggles happily.
// A bubble at the top shows (and a voice names) the color to look for. Any fish is
// happy to be fed; the asked-for one also earns praise. Every five, a party.

static const int kFishCount = 5;

typedef struct { const char *name; CGFloat r, g, b; } EGFishColor;
static const EGFishColor kColors[kFishCount] = {
	{"red", 240, 80, 80}, {"yellow", 255, 205, 40}, {"green", 70, 195, 100},
	{"blue", 60, 140, 255}, {"purple", 170, 100, 240} };

static UIColor *FishColor(int i) { return EGRGB(kColors[i].r, kColors[i].g, kColors[i].b); }

@interface EGFish : SKNode
@property (nonatomic, strong) SKSpriteNode *body;
@property (nonatomic) int colorIndex;
@property (nonatomic) CGFloat vx, baseY, phase, boost;
@end
@implementation EGFish
@end

@implementation EGFishScene {
	NSMutableArray<EGFish *> *_fish;
	NSMutableArray<SKSpriteNode *> *_bubbles;
	SKSpriteNode *_prompt;
	SKSpriteNode *_promptFish;
	int _target;
	int _fed;
	BOOL _waitingForNext;
}

+ (NSString *)menuVoice { return @"menu_fish"; }

+ (void)drawFishIn:(CGRect)r color:(UIColor *)c mouthOpen:(BOOL)open {
	CGFloat w = r.size.width, h = r.size.height, x = r.origin.x, y = r.origin.y;
	// Tail.
	UIBezierPath *tail = [UIBezierPath bezierPath];
	[tail moveToPoint:CGPointMake(x + w * 0.28, y + h * 0.5)];
	[tail addLineToPoint:CGPointMake(x + w * 0.02, y + h * 0.12)];
	[tail addQuadCurveToPoint:CGPointMake(x + w * 0.02, y + h * 0.88) controlPoint:CGPointMake(x + w * 0.12, y + h * 0.5)];
	[tail closePath];
	[c setFill];
	[tail fill];
	// Top fin.
	UIBezierPath *fin = [UIBezierPath bezierPath];
	[fin moveToPoint:CGPointMake(x + w * 0.38, y + h * 0.2)];
	[fin addQuadCurveToPoint:CGPointMake(x + w * 0.66, y + h * 0.18) controlPoint:CGPointMake(x + w * 0.45, y - h * 0.02)];
	[fin closePath];
	[fin fill];
	// Body.
	[EGArt fillEllipse:CGRectMake(x + w * 0.2, y + h * 0.14, w * 0.76, h * 0.72) color:c];
	// Belly highlight.
	[EGArt fillEllipse:CGRectMake(x + w * 0.4, y + h * 0.5, w * 0.42, h * 0.28) color:[UIColor colorWithWhite:1 alpha:0.35]];
	// Stripe.
	[[UIColor colorWithWhite:1 alpha:0.4] setFill];
	[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + w * 0.46, y + h * 0.18, w * 0.07, h * 0.64) cornerRadius:w * 0.03] fill];
	// Eye.
	[EGArt fillEllipse:CGRectMake(x + w * 0.70, y + h * 0.28, w * 0.15, w * 0.15) color:[UIColor whiteColor]];
	[EGArt fillEllipse:CGRectMake(x + w * 0.75, y + h * 0.32, w * 0.08, w * 0.09) color:EGRGB(40, 30, 40)];
	[EGArt fillEllipse:CGRectMake(x + w * 0.78, y + h * 0.33, w * 0.03, w * 0.03) color:[UIColor whiteColor]];
	// Mouth.
	if (open) {
		[EGArt fillEllipse:CGRectMake(x + w * 0.86, y + h * 0.52, w * 0.09, h * 0.18) color:EGRGB(120, 30, 50)];
	} else {
		UIBezierPath *m = [UIBezierPath bezierPath];
		[m moveToPoint:CGPointMake(x + w * 0.84, y + h * 0.58)];
		[m addQuadCurveToPoint:CGPointMake(x + w * 0.94, y + h * 0.56) controlPoint:CGPointMake(x + w * 0.9, y + h * 0.68)];
		m.lineWidth = 4;
		m.lineCapStyle = kCGLineCapRound;
		[EGRGB(40, 30, 40) setStroke];
		[m stroke];
	}
}

+ (SKTexture *)fishTexture:(int)i open:(BOOL)open {
	NSString *key = [NSString stringWithFormat:@"fish_%d_%d", i, open];
	return [EGArt textureNamed:key size:CGSizeMake(200, 130) draw:^(CGContextRef ctx, CGSize s) {
		[self drawFishIn:CGRectMake(4, 4, s.width - 8, s.height - 8) color:FishColor(i) mouthOpen:open];
	}];
}

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_fish" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(90, 200, 240) bottom:EGRGB(20, 100, 190)];
		[EGArt fillEllipse:CGRectMake(-40, s.height - 50, s.width + 80, 120) color:EGRGB(245, 215, 150)];
		[self drawFishIn:CGRectMake(60, 50, 220, 143) color:FishColor(0) mouthOpen:NO];
		[self drawFishIn:CGRectMake(270, 150, 110, 72) color:FishColor(1) mouthOpen:NO];
		for (int i = 0; i < 4; i++) {
			CGRect b = CGRectMake(310 + i * 12, 40 + i * 26, 18 + i * 4, 18 + i * 4);
			[[UIColor colorWithWhite:1 alpha:0.7] setStroke];
			UIBezierPath *bp = [UIBezierPath bezierPathWithOvalInRect:b];
			bp.lineWidth = 3;
			[bp stroke];
		}
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

- (SKTexture *)background {
	return [EGArt backgroundNamed:@"fish_bg" size:self.size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(110, 215, 245) bottom:EGRGB(20, 85, 170)];
		// Light rays.
		[[UIColor colorWithWhite:1 alpha:0.08] setFill];
		for (int i = 0; i < 5; i++) {
			UIBezierPath *ray = [UIBezierPath bezierPath];
			CGFloat x = 120 + i * 200;
			[ray moveToPoint:CGPointMake(x, 0)];
			[ray addLineToPoint:CGPointMake(x + 70, 0)];
			[ray addLineToPoint:CGPointMake(x - 60, s.height)];
			[ray addLineToPoint:CGPointMake(x - 190, s.height)];
			[ray closePath];
			[ray fill];
		}
		// Seaweed.
		srand48(5);
		for (int i = 0; i < 9; i++) {
			CGFloat x = 40 + i * 120 + drand48() * 40, h = 120 + drand48() * 140;
			UIBezierPath *w = [UIBezierPath bezierPath];
			[w moveToPoint:CGPointMake(x, s.height - 40)];
			[w addCurveToPoint:CGPointMake(x + 10, s.height - 40 - h) controlPoint1:CGPointMake(x - 40, s.height - 40 - h * 0.33)
				controlPoint2:CGPointMake(x + 50, s.height - 40 - h * 0.66)];
			w.lineWidth = 14;
			w.lineCapStyle = kCGLineCapRound;
			[(i % 2 ? EGRGB(40, 170, 90) : EGRGB(70, 200, 110)) setStroke];
			[w stroke];
		}
		// Sand, rocks, starfish, shells.
		[EGArt fillEllipse:CGRectMake(-100, s.height - 80, s.width + 200, 200) color:EGRGB(245, 215, 150)];
		[EGArt fillEllipse:CGRectMake(700, s.height - 110, 140, 80) color:EGRGB(140, 140, 160)];
		[EGArt fillEllipse:CGRectMake(780, s.height - 90, 90, 60) color:EGRGB(120, 120, 145)];
		[EGRGB(255, 120, 90) setFill];
		[[EGArt starPathCenter:CGPointMake(300, s.height - 40) outer:30 inner:13 points:5] fill];
		[EGRGB(255, 170, 200) setFill];
		[[EGArt starPathCenter:CGPointMake(560, s.height - 28) outer:22 inner:10 points:5] fill];
	}];
}

- (SKTexture *)bubbleTexture {
	return [EGArt textureNamed:@"bubble" size:CGSizeMake(64, 64) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(3, 3, 58, 58) color:[UIColor colorWithWhite:1 alpha:0.18]];
		UIBezierPath *rim = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 58, 58)];
		rim.lineWidth = 4;
		[[UIColor colorWithWhite:1 alpha:0.85] setStroke];
		[rim stroke];
		[EGArt fillEllipse:CGRectMake(14, 12, 14, 10) color:[UIColor colorWithWhite:1 alpha:0.9]];
	}];
}

#pragma mark - Scene

- (void)buildScene {
	[self setBackground:[self background]];
	_fish = [NSMutableArray array];
	for (int i = 0; i < kFishCount; i++) {
		EGFish *f = [EGFish node];
		f.colorIndex = i;
		f.body = [SKSpriteNode spriteNodeWithTexture:[EGFishScene fishTexture:i open:NO]];
		[f addChild:f.body];
		f.baseY = 190 + i * 85 + EGRand(-15, 15);
		f.phase = EGRand(0, 6);
		f.vx = EGRand(55, 110) * (arc4random_uniform(2) ? 1 : -1);
		f.xScale = f.vx > 0 ? 1 : -1;
		f.position = CGPointMake(EGRand(180, 880), f.baseY);
		[self addChild:f];
		[_fish addObject:f];
	}

	_bubbles = [NSMutableArray array];
	for (int i = 0; i < 6; i++) {
		SKSpriteNode *b = [SKSpriteNode spriteNodeWithTexture:[self bubbleTexture]];
		[b setScale:EGRand(0.25, 0.5)];
		b.position = CGPointMake(EGRand(40, 990), EGRand(0, 700));
		b.zPosition = 5;
		[self addChild:b];
		[_bubbles addObject:b];
	}

	_prompt = [SKSpriteNode spriteNodeWithTexture:[self bubbleTexture] size:CGSizeMake(170, 170)];
	_prompt.position = CGPointMake(self.size.width / 2, self.size.height - 95);
	_prompt.zPosition = 20;
	[self addChild:_prompt];
	_promptFish = [SKSpriteNode spriteNodeWithTexture:[EGFishScene fishTexture:0 open:NO] size:CGSizeMake(120, 78)];
	[_prompt addChild:_promptFish];
	[_prompt runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction moveByX:0 y:8 duration:1.0], [SKAction moveByX:0 y:-8 duration:1.0] ]]]];

	_target = -1;
	[self newPromptAfter:0.6];
}

- (void)newPromptAfter:(NSTimeInterval)delay {
	_waitingForNext = YES;
	int next;
	do { next = arc4random_uniform(kFishCount); } while (next == _target);
	__weak EGFishScene *ws = self;
	[self after:delay run:^{ [ws showPrompt:next]; }];
}

- (void)showPrompt:(int)color {
	_target = color;
	_waitingForNext = NO;
	_promptFish.texture = [EGFishScene fishTexture:color open:NO];
	[self bounce:_prompt];
	[EGSound play:@"bubble"];
	[EGSound say:[NSString stringWithFormat:@"fish_%s", kColors[color].name]];
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	for (EGFish *f in _fish) {
		CGFloat speed = f.vx * (1 + f.boost);
		f.boost = MAX(0, f.boost - dt * 1.2);
		CGFloat x = f.position.x + speed * dt;
		if ((x > self.size.width - 110 && f.vx > 0) || (x < 110 && f.vx < 0)) {
			f.vx = -f.vx;
			f.xScale = f.vx > 0 ? 1 : -1;
		}
		f.position = CGPointMake(x, f.baseY + sin(now * 1.6 + f.phase) * 14);
	}
	for (SKSpriteNode *b in _bubbles) {
		b.position = CGPointMake(b.position.x + sin(now * 2 + b.position.y * 0.05) * 0.3, b.position.y + 40 * dt);
		if (b.position.y > self.size.height + 30) b.position = CGPointMake(EGRand(40, 990), -30);
	}
}

- (void)autoPlayStep {
	uint32_t r = arc4random_uniform(10);
	EGFish *f = _fish[r < 6 && _target >= 0 ? _target : arc4random_uniform(kFishCount)];
	if (r == 9) [self simulateTapAt:_prompt.position];
	else if (r == 8) [super autoPlayStep];
	else [self simulateTapAt:f.position];
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	if (EGDist(p, _prompt.position) < 100) {
		[self bounce:_prompt];
		[EGSound play:@"bubble"];
		if (_target >= 0 && !_waitingForNext) [EGSound say:[NSString stringWithFormat:@"fish_%s", kColors[_target].name]];
		return YES;
	}
	EGFish *best = nil;
	CGFloat bestD = CGFLOAT_MAX;
	for (EGFish *f in _fish) {
		CGFloat d = EGDist(p, f.position);
		if (d < 120 && d < bestD) { best = f; bestD = d; }
	}
	if (best) {
		[self feed:best];
		return YES;
	}
	[self dropFoodAt:p];
	return YES;
}

- (void)dropFoodAt:(CGPoint)p {
	[EGSound play:@"bubble" volume:0.7];
	for (int i = 0; i < 4; i++) {
		SKSpriteNode *pellet = [SKSpriteNode spriteNodeWithTexture:[EGArt dot] size:CGSizeMake(16, 16)];
		pellet.color = EGRGB(200, 140, 70);
		pellet.colorBlendFactor = 1;
		pellet.position = CGPointMake(p.x + EGRand(-30, 30), p.y + EGRand(-10, 20));
		pellet.zPosition = 6;
		[self addChild:pellet];
		[pellet runAction:[SKAction sequence:@[
			[SKAction group:@[ [SKAction moveByX:EGRand(-20, 20) y:-EGRand(80, 140) duration:1.6], [SKAction fadeOutWithDuration:1.6] ]],
			[SKAction removeFromParent] ]]];
	}
}

- (void)feed:(EGFish *)f {
	[EGSound play:@"munch"];
	SKTexture *open = [EGFishScene fishTexture:f.colorIndex open:YES], *closed = [EGFishScene fishTexture:f.colorIndex open:NO];
	[f.body removeActionForKey:@"chomp"];
	[f.body runAction:[SKAction animateWithTextures:@[ open, closed, open, closed ] timePerFrame:0.14] withKey:@"chomp"];
	[self wiggle:f.body];
	f.boost = 1.5;
	for (int i = 0; i < 3; i++) {
		SKSpriteNode *pellet = [SKSpriteNode spriteNodeWithTexture:[EGArt dot] size:CGSizeMake(18, 18)];
		pellet.color = EGRGB(200, 140, 70);
		pellet.colorBlendFactor = 1;
		pellet.position = CGPointMake(f.position.x + EGRand(-25, 25), f.position.y + 110);
		pellet.zPosition = 6;
		[self addChild:pellet];
		[pellet runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.05],
			[SKAction group:@[ [SKAction moveTo:f.position duration:0.25], [SKAction scaleTo:0.3 duration:0.25] ]],
			[SKAction removeFromParent] ]]];
	}
	[self burstAt:CGPointMake(f.position.x, f.position.y + 30) color:EGRGB(255, 120, 170) count:4 texture:[EGArt heart] spread:100];

	if (f.colorIndex != _target || _waitingForNext) {
		[self bounce:_prompt]; // gentle reminder, never a "wrong"
		return;
	}
	_fed++;
	[EGSound play:@"chime5"];
	[self burstAt:f.position color:FishColor(f.colorIndex) count:12];
	NSArray *praise = @[ @"yum", @"yay", @"great_job", @"thank_you", @"wow" ];
	[EGSound say:praise[arc4random_uniform((uint32_t)praise.count)]];
	if (_fed % 5 == 0) {
		[self confetti];
		[self say:@"hooray" after:1.0];
		for (EGFish *other in _fish) {
			[other.body runAction:[SKAction rotateByAngle:M_PI * 2 duration:0.7]];
			other.boost = 2;
		}
		[self newPromptAfter:3.2];
	} else {
		[self newPromptAfter:1.8];
	}
}

@end

#import "EGAnimalScene.h"

// Animal Sounds: animals hide behind bushes under the trees and peek out now and then.
// Tap a tree and its animal jumps out and says its sound. Hidden animals swap so all
// six friends show up over time.

typedef NS_ENUM(int, EGAnimal) { EGCat, EGDog, EGCow, EGPig, EGDuck, EGOwl, EGAnimalCount };
static const int kColumns = 4;
static const CGFloat kHiddenY = -10, kPeekY = 95, kPopY = 190;
static const CGSize kAnimalSize = {170, 200};

typedef NS_ENUM(int, EGSpotState) { EGHidden, EGPeeking, EGPopped };

@interface EGSpot : NSObject
@property (nonatomic, strong) SKSpriteNode *tree, *animal, *bush;
@property (nonatomic) EGAnimal kind;
@property (nonatomic) EGSpotState state;
@end
@implementation EGSpot
@end

static NSString *AnimalVoice(EGAnimal a) {
	return @[ @"cat", @"dog", @"cow", @"pig", @"duck", @"owl" ][a];
}

@implementation EGAnimalScene {
	NSMutableArray<EGSpot *> *_spots;
	NSTimeInterval _peekTimer;
	int _pops;
}

+ (NSString *)menuVoice { return @"menu_animals"; }

#pragma mark - Art

+ (void)drawAnimal:(EGAnimal)a in:(CGRect)r {
	CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
	CGFloat cx = x + w / 2, headR = w * 0.41, headY = y + h * 0.4;
	UIColor *fur, *belly;
	switch (a) {
		case EGCat: fur = EGRGB(255, 165, 70); belly = EGRGB(255, 225, 180); break;
		case EGDog: fur = EGRGB(175, 120, 75); belly = EGRGB(235, 205, 165); break;
		case EGCow: fur = EGRGB(250, 250, 250); belly = EGRGB(255, 190, 200); break;
		case EGPig: fur = EGRGB(255, 175, 195); belly = EGRGB(255, 140, 170); break;
		case EGDuck: fur = EGRGB(255, 225, 60); belly = EGRGB(255, 240, 150); break;
		default: fur = EGRGB(150, 105, 70); belly = EGRGB(230, 200, 160); break;
	}
	// Body + paws.
	[EGArt fillEllipse:CGRectMake(cx - w * 0.36, y + h * 0.66, w * 0.72, h * 0.34) color:fur];
	[EGArt fillEllipse:CGRectMake(cx - w * 0.2, y + h * 0.72, w * 0.4, h * 0.26) color:belly];
	// Ears behind the head.
	[fur setFill];
	if (a == EGCat || a == EGPig || a == EGOwl) {
		for (int s = -1; s <= 1; s += 2) {
			UIBezierPath *ear = [UIBezierPath bezierPath];
			[ear moveToPoint:CGPointMake(cx + s * headR * 0.85, headY - headR * 0.2)];
			[ear addLineToPoint:CGPointMake(cx + s * headR * 0.8, headY - headR * 1.25)];
			[ear addLineToPoint:CGPointMake(cx + s * headR * 0.15, headY - headR * 0.8)];
			[ear closePath];
			[ear fill];
		}
	} else if (a == EGDog) {
		for (int s = -1; s <= 1; s += 2)
			[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.95 - headR * 0.3, headY - headR * 0.6, headR * 0.6, headR * 1.3) color:EGRGB(120, 80, 50)];
	} else if (a == EGCow) {
		[EGRGB(240, 220, 170) setFill];
		for (int s = -1; s <= 1; s += 2) {
			UIBezierPath *horn = [UIBezierPath bezierPath];
			[horn moveToPoint:CGPointMake(cx + s * headR * 0.35, headY - headR * 0.8)];
			[horn addQuadCurveToPoint:CGPointMake(cx + s * headR * 0.85, headY - headR * 1.3) controlPoint:CGPointMake(cx + s * headR * 0.8, headY - headR * 0.9)];
			[horn addLineToPoint:CGPointMake(cx + s * headR * 0.6, headY - headR * 0.7)];
			[horn closePath];
			[horn fill];
		}
		for (int s = -1; s <= 1; s += 2)
			[EGArt fillEllipse:CGRectMake(cx + s * headR * 1.05 - headR * 0.3, headY - headR * 0.45, headR * 0.6, headR * 0.35) color:fur];
	}
	// Head.
	[EGArt fillEllipse:CGRectMake(cx - headR, headY - headR, headR * 2, headR * 2) color:fur];
	if (a == EGCow) {
		[EGArt fillEllipse:CGRectMake(cx - headR * 0.9, headY - headR * 0.7, headR * 0.6, headR * 0.5) color:EGRGB(50, 45, 50)];
		[EGArt fillEllipse:CGRectMake(cx + headR * 0.45, headY - headR * 0.3, headR * 0.4, headR * 0.45) color:EGRGB(50, 45, 50)];
	}
	if (a == EGOwl) {
		for (int s = -1; s <= 1; s += 2)
			[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.4 - headR * 0.4, headY - headR * 0.55, headR * 0.8, headR * 0.8) color:EGRGB(250, 240, 220)];
	}
	// Eyes.
	[EGArt drawEyesAt:CGPointMake(cx, headY - headR * 0.15) spacing:headR * 0.8 radius:headR * 0.13];
	// Cheeks.
	for (int s = -1; s <= 1; s += 2)
		[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.62 - headR * 0.14, headY + headR * 0.15, headR * 0.28, headR * 0.18) color:[UIColor colorWithRed:1 green:0.45 blue:0.55 alpha:0.45]];
	// Muzzle / beak / snout.
	CGFloat my = headY + headR * 0.35;
	switch (a) {
		case EGCat: {
			[EGRGB(255, 120, 150) setFill];
			UIBezierPath *n = [UIBezierPath bezierPath];
			[n moveToPoint:CGPointMake(cx - 8, my - 10)];
			[n addLineToPoint:CGPointMake(cx + 8, my - 10)];
			[n addLineToPoint:CGPointMake(cx, my)];
			[n closePath];
			[n fill];
			[EGArt drawSmileAt:CGPointMake(cx, my + 2) width:26];
			UIBezierPath *wh = [UIBezierPath bezierPath];
			for (int s = -1; s <= 1; s += 2) for (int k = -1; k <= 1; k++) {
				[wh moveToPoint:CGPointMake(cx + s * 18, my - 2 + k * 6)];
				[wh addLineToPoint:CGPointMake(cx + s * 52, my - 6 + k * 10)];
			}
			wh.lineWidth = 2;
			[EGRGB(90, 60, 40) setStroke];
			[wh stroke];
			break;
		}
		case EGDog:
			[EGArt fillEllipse:CGRectMake(cx - 30, my - 18, 60, 42) color:EGRGB(235, 205, 165)];
			[EGArt fillEllipse:CGRectMake(cx - 12, my - 16, 24, 16) color:EGRGB(40, 30, 30)];
			[EGArt fillEllipse:CGRectMake(cx - 8, my + 10, 16, 18) color:EGRGB(255, 110, 130)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 4) width:30];
			break;
		case EGCow:
			[EGArt fillEllipse:CGRectMake(cx - 40, my - 18, 80, 48) color:EGRGB(255, 190, 200)];
			[EGArt fillEllipse:CGRectMake(cx - 20, my - 6, 10, 12) color:EGRGB(180, 90, 110)];
			[EGArt fillEllipse:CGRectMake(cx + 10, my - 6, 10, 12) color:EGRGB(180, 90, 110)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 14) width:26];
			break;
		case EGPig:
			[EGArt fillEllipse:CGRectMake(cx - 28, my - 20, 56, 38) color:EGRGB(255, 140, 170)];
			[EGArt fillEllipse:CGRectMake(cx - 15, my - 8, 10, 14) color:EGRGB(190, 80, 110)];
			[EGArt fillEllipse:CGRectMake(cx + 5, my - 8, 10, 14) color:EGRGB(190, 80, 110)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 24) width:26];
			break;
		case EGDuck:
			[EGArt fillEllipse:CGRectMake(cx - 36, my - 16, 72, 26) color:EGRGB(255, 140, 30)];
			[EGArt fillEllipse:CGRectMake(cx - 30, my, 60, 20) color:EGRGB(235, 115, 20)];
			[EGArt fillEllipse:CGRectMake(cx - 8, headY - headR - 14, 16, 30) color:fur]; // tuft
			break;
		default: {
			[EGRGB(255, 170, 40) setFill];
			UIBezierPath *b = [UIBezierPath bezierPath];
			[b moveToPoint:CGPointMake(cx - 10, my - 16)];
			[b addLineToPoint:CGPointMake(cx + 10, my - 16)];
			[b addLineToPoint:CGPointMake(cx, my + 6)];
			[b closePath];
			[b fill];
			break;
		}
	}
}

+ (SKTexture *)animalTexture:(EGAnimal)a {
	return [EGArt textureNamed:[NSString stringWithFormat:@"animal_%d", a] size:kAnimalSize draw:^(CGContextRef ctx, CGSize s) {
		[self drawAnimal:a in:CGRectMake(0, 10, s.width, s.height - 10)];
	}];
}

+ (void)drawTreeIn:(CGRect)r {
	CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
	[EGRGB(140, 90, 55) setFill];
	[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + w * 0.42, y + h * 0.45, w * 0.16, h * 0.55) cornerRadius:10] fill];
	UIColor *leaf = EGRGB(60, 170, 80), *leafLight = EGRGB(95, 200, 100);
	[EGArt fillEllipse:CGRectMake(x, y + h * 0.18, w * 0.6, h * 0.36) color:leaf];
	[EGArt fillEllipse:CGRectMake(x + w * 0.4, y + h * 0.16, w * 0.6, h * 0.38) color:leaf];
	[EGArt fillEllipse:CGRectMake(x + w * 0.15, y, w * 0.7, h * 0.4) color:leafLight];
	for (int i = 0; i < 5; i++)
		[EGArt fillEllipse:CGRectMake(x + w * (0.15 + 0.15 * i), y + h * (0.12 + 0.07 * (i % 3)), w * 0.1, w * 0.1) color:EGRGB(240, 70, 70)];
}

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_animals" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(150, 215, 255) bottom:EGRGB(220, 245, 255)];
		[EGArt fillEllipse:CGRectMake(-60, s.height - 80, s.width + 120, 180) color:EGRGB(110, 200, 90)];
		[self drawTreeIn:CGRectMake(220, 20, 170, 240)];
		[self drawAnimal:EGCat in:CGRectMake(60, 60, 150, 176)];
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

- (SKTexture *)background {
	return [EGArt backgroundNamed:@"animal_bg" size:self.size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(120, 200, 255) bottom:EGRGB(215, 240, 255)];
		[EGArt fillEllipse:CGRectMake(870, 30, 110, 110) color:EGRGB(255, 220, 80)];
		for (int i = 0; i < 3; i++) {
			CGFloat cx = 300 + i * 230, cy = 80 + (i % 2) * 35;
			[EGArt fillEllipse:CGRectMake(cx - 60, cy - 20, 120, 50) color:[UIColor whiteColor]];
			[EGArt fillEllipse:CGRectMake(cx - 30, cy - 45, 70, 60) color:[UIColor whiteColor]];
		}
		[EGArt fillEllipse:CGRectMake(-200, 330, 800, 500) color:EGRGB(140, 215, 110)];
		[EGArt fillEllipse:CGRectMake(450, 360, 900, 500) color:EGRGB(120, 205, 100)];
		[EGRGB(95, 185, 80) setFill];
		UIRectFill(CGRectMake(0, 560, s.width, s.height - 560));
		srand48(4);
		for (int i = 0; i < 30; i++) {
			CGPoint c = CGPointMake(drand48() * s.width, 480 + drand48() * 270);
			UIColor *pc = @[ EGRGB(255, 255, 255), EGRGB(255, 210, 60), EGRGB(255, 130, 180) ][i % 3];
			[pc setFill];
			for (int k = 0; k < 5; k++) {
				CGFloat ang = k * 2 * M_PI / 5;
				[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x + cos(ang) * 6 - 4, c.y + sin(ang) * 6 - 4, 8, 8)] fill];
			}
			[EGArt fillEllipse:CGRectMake(c.x - 3, c.y - 3, 6, 6) color:EGRGB(255, 180, 40)];
		}
	}];
}

- (SKTexture *)bushTexture {
	return [EGArt textureNamed:@"bush" size:CGSizeMake(290, 215) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *dark = EGRGB(45, 150, 70), *light = EGRGB(80, 185, 85);
		[EGArt fillEllipse:CGRectMake(0, 60, 150, 155) color:dark];
		[EGArt fillEllipse:CGRectMake(140, 60, 150, 155) color:dark];
		[EGArt fillEllipse:CGRectMake(55, 15, 180, 180) color:light];
		[EGArt fillEllipse:CGRectMake(10, 130, 270, 85) color:dark];
		for (int i = 0; i < 4; i++) [EGArt fillEllipse:CGRectMake(60 + i * 45, 50 + (i % 2) * 40, 18, 18) color:EGRGB(255, 120, 170)];
	}];
}

#pragma mark - Scene

- (void)buildScene {
	[self setBackground:[self background]];
	SKTexture *treeTex = [EGArt textureNamed:@"tree" size:CGSizeMake(250, 430) draw:^(CGContextRef ctx, CGSize s) {
		[EGAnimalScene drawTreeIn:CGRectMake(0, 0, s.width, s.height)];
	}];
	NSMutableArray *kinds = [@[ @(EGCat), @(EGDog), @(EGCow), @(EGPig), @(EGDuck), @(EGOwl) ] mutableCopy];
	for (NSUInteger i = kinds.count; i > 1; i--) [kinds exchangeObjectAtIndex:i - 1 withObjectAtIndex:arc4random_uniform((uint32_t)i)];

	_spots = [NSMutableArray array];
	for (int i = 0; i < kColumns; i++) {
		CGFloat x = 170 + i * 228;
		EGSpot *spot = [EGSpot new];
		spot.kind = (EGAnimal)[kinds[i] intValue];
		spot.tree = [SKSpriteNode spriteNodeWithTexture:treeTex];
		spot.tree.anchorPoint = CGPointMake(0.5, 0);
		spot.tree.position = CGPointMake(x, 100);
		spot.tree.zPosition = 1;
		spot.animal = [SKSpriteNode spriteNodeWithTexture:[EGAnimalScene animalTexture:spot.kind]];
		spot.animal.anchorPoint = CGPointMake(0.5, 0);
		spot.animal.position = CGPointMake(x, kHiddenY);
		spot.animal.zPosition = 2;
		spot.bush = [SKSpriteNode spriteNodeWithTexture:[self bushTexture]];
		spot.bush.anchorPoint = CGPointMake(0.5, 0);
		spot.bush.position = CGPointMake(x, -5);
		spot.bush.zPosition = 3;
		[self addChild:spot.tree];
		[self addChild:spot.animal];
		[self addChild:spot.bush];
		[_spots addObject:spot];
	}
	_peekTimer = 1.0;
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	_peekTimer -= dt;
	if (_peekTimer > 0) return;
	_peekTimer = EGRand(1.8, 3.2);
	NSMutableArray<EGSpot *> *hidden = [NSMutableArray array];
	for (EGSpot *s in _spots) if (s.state == EGHidden) [hidden addObject:s];
	if (!hidden.count) return;
	EGSpot *s = hidden[arc4random_uniform((uint32_t)hidden.count)];
	[self peek:s];
}

- (void)peek:(EGSpot *)s {
	s.state = EGPeeking;
	[EGSound play:@"slide" volume:0.35];
	SKAction *up = [SKAction moveToY:kPeekY duration:0.35];
	up.timingMode = SKActionTimingEaseOut;
	SKAction *look = [SKAction sequence:@[ [SKAction rotateToAngle:0.15 duration:0.3], [SKAction rotateToAngle:-0.15 duration:0.5], [SKAction rotateToAngle:0 duration:0.3] ]];
	__weak EGAnimalScene *ws = self;
	[s.animal removeAllActions];
	[s.animal runAction:[SKAction sequence:@[ up, look, [SKAction moveToY:kHiddenY duration:0.35],
		[SKAction runBlock:^{ [ws hidden:s]; }] ]]];
}

- (void)pop:(EGSpot *)s {
	s.state = EGPopped;
	_pops++;
	[s.animal removeAllActions];
	s.animal.zRotation = 0;
	[EGSound play:@"slide"];
	[EGSound play:@"rustle" volume:0.6];
	[EGSound say:AnimalVoice(s.kind)];
	[self wiggle:s.tree];
	CGPoint sparkleAt = CGPointMake(s.animal.position.x, kPopY + 110);
	[self burstAt:sparkleAt color:[self randomBrightColor] count:12];
	[self burstAt:CGPointMake(s.tree.position.x, 400) color:EGRGB(80, 190, 90) count:5 texture:[EGArt dot] spread:120];

	SKAction *jump = [SKAction moveToY:kPopY + 60 duration:0.22];
	jump.timingMode = SKActionTimingEaseOut;
	SKAction *land = [SKAction moveToY:kPopY duration:0.18];
	land.timingMode = SKActionTimingEaseIn;
	SKAction *dance = [SKAction repeatAction:[SKAction sequence:@[ [SKAction rotateToAngle:0.12 duration:0.2], [SKAction rotateToAngle:-0.12 duration:0.2] ]] count:4];
	SKAction *down = [SKAction moveToY:kHiddenY duration:0.4];
	down.timingMode = SKActionTimingEaseIn;
	__weak EGAnimalScene *ws = self;
	[s.animal runAction:[SKAction sequence:@[ jump, land, dance, [SKAction rotateToAngle:0 duration:0.1],
		[SKAction waitForDuration:0.8], down, [SKAction runBlock:^{ [ws hidden:s]; }] ]]];

	if (_pops % 6 == 0) {
		[self after:1.6 run:^{
			[ws confetti];
			[EGSound say:@"hooray"];
		}];
	}
}

- (void)hidden:(EGSpot *)s {
	s.state = EGHidden;
	s.animal.zRotation = 0;
	// Sometimes swap in a different friend who isn't already out.
	if (arc4random_uniform(2) == 0) return;
	NSMutableArray *free = [NSMutableArray array];
	for (int a = 0; a < EGAnimalCount; a++) {
		BOOL used = NO;
		for (EGSpot *o in _spots) used = used || o.kind == a;
		if (!used) [free addObject:@(a)];
	}
	if (!free.count) return;
	s.kind = (EGAnimal)[free[arc4random_uniform((uint32_t)free.count)] intValue];
	s.animal.texture = [EGAnimalScene animalTexture:s.kind];
}

- (void)autoPlayStep {
	EGSpot *s = _spots[arc4random_uniform(kColumns)];
	[self simulateTapAt:CGPointMake(s.tree.position.x, EGRand(60, 500))];
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	for (EGSpot *s in _spots) {
		if (fabs(p.x - s.tree.position.x) > 114 || p.y > 560) continue;
		if (s.state == EGPopped) {
			[self bounce:s.animal];
			[EGSound play:@"giggle"];
			[EGSound say:AnimalVoice(s.kind)];
			[self burstAt:p color:[self randomBrightColor] count:6];
		} else {
			[self pop:s];
		}
		return YES;
	}
	return NO;
}

@end

#import "EGMenuScene.h"
#import "EGDoctorScene.h"
#import "EGShopScene.h"

// Ember Play's home menu: a little town street with two big tiles, clinic and shop.
static const CGSize kTileSize = {430, 290};

@implementation EGMenuScene {
	NSMutableArray<SKSpriteNode *> *_tiles;
}

+ (NSArray<Class> *)games {
	return @[ [EGDoctorScene class], [EGShopScene class] ];
}

- (BOOL)showsHomeButton { return NO; }

+ (SKTexture *)backgroundTexture {
	return [EGArt backgroundNamed:@"play_menu_bg" size:CGSizeMake(1024, 768) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(255, 226, 160) bottom:EGRGB(255, 196, 140)];
		[EGArt fillEllipse:CGRectMake(380, 20, 260, 260) color:[UIColor colorWithRed:1 green:0.95 blue:0.7 alpha:0.7]];
		// Clinic: pale blue building with a teal cross.
		[EGRGB(170, 215, 235) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(30, 70, 460, 560) cornerRadius:24] fill];
		[EGRGB(120, 175, 205) setFill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(30, 70, 460, 28)] fill];
		[[UIColor whiteColor] setFill];
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(210, 108, 100, 100)] fill];
		[EGRGB(8, 126, 131) setFill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(224, 148, 72, 20)] fill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(250, 122, 20, 72)] fill];
		// Shop: warm cream building with a striped awning.
		[EGRGB(255, 240, 215) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(534, 110, 460, 520) cornerRadius:24] fill];
		CGFloat w = 460 / 8.0;
		for (int i = 0; i < 8; i++) {
			[(i % 2 ? EGRGB(255, 250, 240) : EGRGB(228, 50, 60)) setFill];
			[[UIBezierPath bezierPathWithRect:CGRectMake(534 + i * w - 2, 110, w + 4, 90)] fill];
			[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(534 + i * w - 2, 170, w + 4, 56)] fill];
		}
		// Sidewalk and road.
		[EGRGB(225, 205, 180) setFill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(0, 620, s.width, 70)] fill];
		[EGRGB(120, 115, 125) setFill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(0, 690, s.width, 78)] fill];
		[[UIColor colorWithWhite:1 alpha:0.8] setFill];
		for (int i = 0; i < 6; i++) [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(40 + i * 170, 724, 90, 10) cornerRadius:5] fill];
	}];
}

- (void)buildScene {
	[self setBackground:[EGMenuScene backgroundTexture]];
	_tiles = [NSMutableArray array];
	NSArray<Class> *games = [EGMenuScene games];
	CGFloat gap = 50;
	CGFloat totalW = games.count * kTileSize.width + (games.count - 1) * gap;
	CGFloat x0 = (self.size.width - totalW) / 2 + kTileSize.width / 2;
	for (NSUInteger i = 0; i < games.count; i++) {
		Class<EGGame> g = games[i];
		SKSpriteNode *t = [SKSpriteNode spriteNodeWithTexture:[g menuTileOfSize:kTileSize] size:kTileSize];
		t.position = CGPointMake(x0 + i * (kTileSize.width + gap), self.size.height / 2 - 60);
		t.userData = [@{ @"game" : g } mutableCopy];
		[self addChild:t];
		[_tiles addObject:t];
		SKAction *bob = [SKAction sequence:@[ [SKAction moveByX:0 y:8 duration:1.1], [SKAction moveByX:0 y:-8 duration:1.1] ]];
		bob.timingMode = SKActionTimingEaseInEaseOut;
		[t runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.35], [SKAction repeatActionForever:bob] ]]];
		t.alpha = 0;
		[t runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.1 + i * 0.12], [SKAction fadeInWithDuration:0.25] ]]];
	}
}

- (void)autoPlayStep {
	static NSUInteger next = 0;
	if (!self.userInteractionEnabled) return; // a game is already opening
	SKSpriteNode *t = _tiles[next++ % _tiles.count];
	[self simulateTapAt:t.position];
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	for (SKSpriteNode *t in _tiles) {
		CGRect hit = CGRectInset(t.frame, -16, -16);
		if (!CGRectContainsPoint(hit, p)) continue;
		Class<EGGame> g = t.userData[@"game"];
		[EGSound play:@"sparkle"];
		[EGSound say:[g menuVoice]];
		[self bounce:t];
		[self burstAt:p color:[self randomBrightColor] count:12];
		__weak EGMenuScene *ws = self;
		self.userInteractionEnabled = NO;
		[self after:0.7 run:^{
			[ws presentGame:[(Class)g scene]];
		}];
		return YES;
	}
	return NO;
}

@end

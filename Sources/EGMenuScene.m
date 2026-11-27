#import "EGMenuScene.h"
#import "EGSnowScene.h"
#import "EGFishScene.h"
#import "EGHarborScene.h"
#import "EGAnimalScene.h"

static const CGSize kTileSize = {420, 270};

@implementation EGMenuScene {
	NSMutableArray<SKSpriteNode *> *_tiles;
	NSMutableArray<SKSpriteNode *> *_flakes;
}

+ (NSArray<Class> *)games {
	return @[ [EGSnowScene class], [EGFishScene class], [EGHarborScene class], [EGAnimalScene class] ];
}

- (BOOL)showsHomeButton { return NO; }

+ (SKTexture *)backgroundTexture {
	return [EGArt backgroundNamed:@"menu_bg" size:CGSizeMake(1024, 768) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(140, 120, 230) bottom:EGRGB(190, 220, 255)];
		// Twinkly stars in the sky.
		[[UIColor colorWithWhite:1 alpha:0.8] setFill];
		srand48(3);
		for (int i = 0; i < 40; i++) {
			CGPoint c = CGPointMake(drand48() * s.width, drand48() * s.height * 0.45);
			CGFloat r = 3 + drand48() * 5;
			[[EGArt starPathCenter:c outer:r inner:r * 0.4 points:4] fill];
		}
		// Distant ice castle and snowy hills.
		[EGArt drawCastle:ctx base:CGPointMake(512, 640) scale:1.4 color:[UIColor colorWithRed:0.86 green:0.84 blue:1 alpha:1]];
		[EGArt fillEllipse:CGRectMake(-250, 560, 800, 420) color:EGRGB(245, 248, 255)];
		[EGArt fillEllipse:CGRectMake(450, 590, 900, 400) color:EGRGB(232, 240, 255)];
		[EGArt fillEllipse:CGRectMake(150, 650, 700, 300) color:EGRGB(255, 255, 255)];
	}];
}

- (void)buildScene {
	[self setBackground:[EGMenuScene backgroundTexture]];
	_tiles = [NSMutableArray array];
	NSArray<Class> *games = [EGMenuScene games];
	NSUInteger cols = games.count <= 4 ? 2 : 3;
	NSUInteger rows = (games.count + cols - 1) / cols;
	CGFloat scale = cols == 2 ? 1.0 : 0.72;
	CGSize tile = CGSizeMake(kTileSize.width * scale, kTileSize.height * scale);
	CGFloat gapX = 50, gapY = 44;
	CGFloat totalW = cols * tile.width + (cols - 1) * gapX;
	CGFloat totalH = rows * tile.height + (rows - 1) * gapY;
	CGFloat x0 = (self.size.width - totalW) / 2 + tile.width / 2;
	CGFloat yTop = self.size.height / 2 + totalH / 2 - tile.height / 2 - 10;

	for (NSUInteger i = 0; i < games.count; i++) {
		Class<EGGame> g = games[i];
		SKSpriteNode *t = [SKSpriteNode spriteNodeWithTexture:[g menuTileOfSize:kTileSize] size:tile];
		t.position = CGPointMake(x0 + (i % cols) * (tile.width + gapX), yTop - (i / cols) * (tile.height + gapY));
		t.userData = [@{ @"game" : g } mutableCopy];
		[self addChild:t];
		[_tiles addObject:t];
		// Gentle idle bob, each tile out of phase.
		SKAction *bob = [SKAction sequence:@[ [SKAction moveByX:0 y:8 duration:1.1], [SKAction moveByX:0 y:-8 duration:1.1] ]];
		bob.timingMode = SKActionTimingEaseInEaseOut;
		[t runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.35], [SKAction repeatActionForever:bob] ]]];
		// Pop-in on arrival.
		t.alpha = 0;
		[t runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.1 + i * 0.12], [SKAction fadeInWithDuration:0.25] ]]];
	}

	// A few lazy snowflakes for charm (reused forever).
	_flakes = [NSMutableArray array];
	for (int i = 0; i < 7; i++) {
		SKSpriteNode *f = [SKSpriteNode spriteNodeWithTexture:[EGArt snowflake]];
		f.alpha = 0.8;
		f.zPosition = -10;
		[self addChild:f];
		[_flakes addObject:f];
		[self resetFlake:f fromTop:NO];
	}
}

- (void)resetFlake:(SKSpriteNode *)f fromTop:(BOOL)top {
	CGFloat s = EGRand(0.25, 0.5);
	f.xScale = f.yScale = s;
	f.position = CGPointMake(EGRand(0, self.size.width), top ? self.size.height + 40 : EGRand(0, self.size.height));
	f.userData = [@{ @"v" : @(EGRand(25, 55)), @"phase" : @(EGRand(0, 6)) } mutableCopy];
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	for (SKSpriteNode *f in _flakes) {
		CGFloat v = [f.userData[@"v"] floatValue], ph = [f.userData[@"phase"] floatValue];
		f.position = CGPointMake(f.position.x + sin(now * 0.8 + ph) * 0.4, f.position.y - v * dt);
		f.zRotation += dt * 0.4;
		if (f.position.y < -40) [self resetFlake:f fromTop:YES];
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

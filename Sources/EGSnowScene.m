#import "EGSnowScene.h"

// Snowflake Count: pop falling snowflakes; each pop counts 1..10 and adds a piece
// to the snowman. At ten the snowman (with an ice-princess tiara) celebrates.

static const int kMaxFlakes = 6;
static const int kGoal = 10;
static const CGPoint kSnowmanBase = {190, 40};

@interface EGFlake : SKSpriteNode
@property (nonatomic) CGFloat fallSpeed, phase, baseX;
@end
@implementation EGFlake
@end

@implementation EGSnowScene {
	NSMutableArray<EGFlake *> *_flakes;
	NSMutableArray<SKSpriteNode *> *_slots;
	NSMutableArray<SKSpriteNode *> *_pieces;
	SKNode *_snowman;
	int _count;
	BOOL _celebrating;
	NSTimeInterval _spawnTimer;
}

+ (NSString *)menuVoice { return @"menu_snow"; }

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_snow" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(70, 110, 210) bottom:EGRGB(150, 200, 255)];
		[EGArt fillEllipse:CGRectMake(-60, s.height - 70, s.width + 120, 160) color:[UIColor whiteColor]];
		// Snowman.
		[EGArt fillEllipse:CGRectMake(s.width - 150, s.height - 130, 100, 90) color:[UIColor whiteColor]];
		[EGArt fillEllipse:CGRectMake(s.width - 137, s.height - 190, 74, 68) color:[UIColor whiteColor]];
		[EGArt drawEyesAt:CGPointMake(s.width - 100, s.height - 165) spacing:24 radius:5];
		[EGRGB(255, 140, 40) setFill];
		UIBezierPath *nose = [UIBezierPath bezierPath];
		[nose moveToPoint:CGPointMake(s.width - 100, s.height - 154)];
		[nose addLineToPoint:CGPointMake(s.width - 70, s.height - 150)];
		[nose addLineToPoint:CGPointMake(s.width - 100, s.height - 146)];
		[nose fill];
		CGContextRestoreGState(ctx);
		[EGArt drawSnowflake:ctx center:CGPointMake(150, 120) radius:80 width:13 color:[UIColor whiteColor]];
		[EGArt drawSnowflake:ctx center:CGPointMake(300, 60) radius:30 width:6 color:[UIColor whiteColor]];
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

#pragma mark - Art

- (SKTexture *)background {
	return [EGArt backgroundNamed:@"snow_bg" size:self.size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(40, 50, 130) bottom:EGRGB(120, 150, 230)];
		[EGArt fillEllipse:CGRectMake(820, 60, 110, 110) color:EGRGB(255, 250, 220)];
		[EGArt fillEllipse:CGRectMake(845, 50, 110, 110) color:EGRGB(55, 66, 145)]; // crescent bite
		srand48(11);
		[[UIColor colorWithWhite:1 alpha:0.85] setFill];
		for (int i = 0; i < 50; i++) {
			CGPoint c = CGPointMake(drand48() * s.width, drand48() * 420);
			CGFloat r = 2 + drand48() * 4;
			[[EGArt starPathCenter:c outer:r inner:r * 0.4 points:4] fill];
		}
		[EGArt drawCastle:ctx base:CGPointMake(760, 620) scale:1.1 color:[UIColor colorWithRed:0.72 green:0.78 blue:1 alpha:1]];
		[EGArt fillEllipse:CGRectMake(-200, 560, 900, 400) color:EGRGB(235, 242, 255)];
		[EGArt fillEllipse:CGRectMake(400, 585, 900, 400) color:EGRGB(245, 249, 255)];
	}];
}

- (SKTexture *)ball:(CGSize)size key:(NSString *)key {
	return [EGArt textureNamed:key size:size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(2, 2, s.width - 4, s.height - 4) color:EGRGB(205, 220, 245)];
		[EGArt fillEllipse:CGRectMake(2, 0, s.width - 10, s.height - 8) color:[UIColor whiteColor]];
	}];
}

- (NSArray<SKSpriteNode *> *)buildPieces {
	NSMutableArray *p = [NSMutableArray array];
	SKSpriteNode *n;

	n = [SKSpriteNode spriteNodeWithTexture:[self ball:CGSizeMake(200, 180) key:@"sm_ball1"]];
	n.position = CGPointMake(0, 90); [p addObject:n];
	n = [SKSpriteNode spriteNodeWithTexture:[self ball:CGSizeMake(150, 136) key:@"sm_ball2"]];
	n.position = CGPointMake(0, 228); [p addObject:n];
	n = [SKSpriteNode spriteNodeWithTexture:[self ball:CGSizeMake(116, 106) key:@"sm_ball3"]];
	n.position = CGPointMake(0, 334); [p addObject:n];

	n = [SKSpriteNode spriteNodeWithTexture:[EGArt textureNamed:@"sm_eyes" size:CGSizeMake(70, 34) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt drawEyesAt:CGPointMake(35, 17) spacing:36 radius:8];
	}]];
	n.position = CGPointMake(0, 350); [p addObject:n];

	n = [SKSpriteNode spriteNodeWithTexture:[EGArt textureNamed:@"sm_nose" size:CGSizeMake(56, 24) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *b = [UIBezierPath bezierPath];
		[b moveToPoint:CGPointMake(2, 2)];
		[b addLineToPoint:CGPointMake(54, 12)];
		[b addLineToPoint:CGPointMake(2, 22)];
		[b closePath];
		[EGRGB(255, 140, 40) setFill];
		[b fill];
	}]];
	n.anchorPoint = CGPointMake(0, 0.5);
	n.position = CGPointMake(-4, 332); [p addObject:n];

	n = [SKSpriteNode spriteNodeWithTexture:[EGArt textureNamed:@"sm_smile" size:CGSizeMake(60, 26) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt drawSmileAt:CGPointMake(30, 6) width:44];
	}]];
	n.position = CGPointMake(0, 306); [p addObject:n];

	n = [SKSpriteNode spriteNodeWithTexture:[EGArt textureNamed:@"sm_buttons" size:CGSizeMake(26, 100) draw:^(CGContextRef ctx, CGSize s) {
		for (int i = 0; i < 3; i++) [EGArt fillEllipse:CGRectMake(3, 6 + i * 32, 20, 20) color:EGRGB(80, 110, 220)];
	}]];
	n.position = CGPointMake(0, 226); [p addObject:n];

	SKTexture *arm = [EGArt textureNamed:@"sm_arm" size:CGSizeMake(120, 50) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *b = [UIBezierPath bezierPath];
		[b moveToPoint:CGPointMake(4, 25)];
		[b addLineToPoint:CGPointMake(116, 25)];
		[b moveToPoint:CGPointMake(86, 25)];
		[b addLineToPoint:CGPointMake(106, 6)];
		[b moveToPoint:CGPointMake(90, 25)];
		[b addLineToPoint:CGPointMake(112, 42)];
		b.lineWidth = 9;
		b.lineCapStyle = kCGLineCapRound;
		[EGRGB(120, 75, 40) setStroke];
		[b stroke];
	}];
	n = [SKSpriteNode spriteNodeWithTexture:arm];
	n.anchorPoint = CGPointMake(0, 0.5);
	n.xScale = -1; // left arm mirrors the right
	n.position = CGPointMake(-62, 250);
	n.zRotation = -0.5; [p addObject:n];
	n = [SKSpriteNode spriteNodeWithTexture:arm];
	n.anchorPoint = CGPointMake(0, 0.5);
	n.position = CGPointMake(62, 250);
	n.zRotation = 0.5; [p addObject:n];

	n = [SKSpriteNode spriteNodeWithTexture:[EGArt textureNamed:@"sm_tiara" size:CGSizeMake(96, 60) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *b = [UIBezierPath bezierPath];
		[b moveToPoint:CGPointMake(6, 56)];
		[b addLineToPoint:CGPointMake(10, 22)];
		[b addLineToPoint:CGPointMake(30, 40)];
		[b addLineToPoint:CGPointMake(48, 4)];
		[b addLineToPoint:CGPointMake(66, 40)];
		[b addLineToPoint:CGPointMake(86, 22)];
		[b addLineToPoint:CGPointMake(90, 56)];
		[b closePath];
		[EGRGB(170, 220, 255) setFill];
		[b fill];
		[[UIColor whiteColor] setStroke];
		b.lineWidth = 3;
		[b stroke];
		[EGArt fillEllipse:CGRectMake(40, 30, 16, 16) color:EGRGB(200, 120, 255)];
	}]];
	n.position = CGPointMake(0, 402); [p addObject:n];
	return p;
}

#pragma mark - Scene

- (void)buildScene {
	[self setBackground:[self background]];
	_flakes = [NSMutableArray array];

	_snowman = [SKNode node];
	_snowman.position = kSnowmanBase;
	[self addChild:_snowman];
	_pieces = [[self buildPieces] mutableCopy];
	for (SKSpriteNode *piece in _pieces) {
		piece.hidden = YES;
		[_snowman addChild:piece];
	}

	// Counting row: ten slots that fill with snowflakes.
	_slots = [NSMutableArray array];
	SKTexture *slotTex = [EGArt textureNamed:@"slot" size:CGSizeMake(56, 56) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(4, 4, 48, 48) color:[UIColor colorWithWhite:1 alpha:0.25]];
	}];
	for (int i = 0; i < kGoal; i++) {
		SKSpriteNode *slot = [SKSpriteNode spriteNodeWithTexture:slotTex];
		slot.position = CGPointMake(300 + i * 62, self.size.height - 60);
		[self addChild:slot];
		SKSpriteNode *fill = [SKSpriteNode spriteNodeWithTexture:[EGArt snowflake] size:CGSizeMake(56, 56)];
		fill.hidden = YES;
		[slot addChild:fill];
		[_slots addObject:fill];
	}
	for (int i = 0; i < 3; i++) [self spawnFlakeAtY:EGRand(400, 760)];
}

- (void)spawnFlakeAtY:(CGFloat)y {
	EGFlake *f = [EGFlake spriteNodeWithTexture:[EGArt snowflake]];
	CGFloat s = EGRand(1.1, 1.4);
	f.size = CGSizeMake(128 * s, 128 * s);
	f.baseX = EGRand(330, 960);
	f.position = CGPointMake(f.baseX, y);
	f.fallSpeed = EGRand(45, 75);
	f.phase = EGRand(0, 6);
	[self addChild:f];
	[_flakes addObject:f];
	f.alpha = 0;
	[f runAction:[SKAction fadeInWithDuration:0.4]];
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	_spawnTimer -= dt;
	if (_spawnTimer <= 0 && _flakes.count < kMaxFlakes) {
		[self spawnFlakeAtY:self.size.height + 90];
		_spawnTimer = EGRand(0.8, 1.4);
	}
	for (EGFlake *f in [_flakes copy]) {
		f.position = CGPointMake(f.baseX + sin(now * 0.9 + f.phase) * 40, f.position.y - f.fallSpeed * dt);
		f.zRotation += dt * 0.5;
		if (f.position.y < 150) {
			// Lands softly in the snow; no fail state.
			[_flakes removeObject:f];
			[f runAction:[SKAction sequence:@[ [SKAction fadeOutWithDuration:0.5], [SKAction removeFromParent] ]]];
		}
	}
}

- (void)autoPlayStep {
	EGFlake *low = nil;
	for (EGFlake *f in _flakes) if (!low || f.position.y < low.position.y) low = f;
	[self simulateTapAt:low && arc4random_uniform(5) ? low.position : CGPointMake(190, 250)];
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	EGFlake *best = nil;
	CGFloat bestD = CGFLOAT_MAX;
	for (EGFlake *f in _flakes) {
		CGFloat d = EGDist(p, f.position);
		if (d < f.size.width * 0.5 + 30 && d < bestD) { best = f; bestD = d; }
	}
	if (best) {
		[self popFlake:best];
		return YES;
	}
	if (_count > 0 && p.x > 80 && p.x < 300 && p.y > 40 && p.y < 480) {
		[EGSound play:@"giggle"];
		[self wiggle:_snowman];
		[self burstAt:p color:EGRGB(180, 220, 255) count:6];
		return YES;
	}
	return NO;
}

- (void)popFlake:(EGFlake *)f {
	[_flakes removeObject:f];
	[f runAction:[SKAction sequence:@[
		[SKAction group:@[ [SKAction scaleBy:1.6 duration:0.2], [SKAction fadeOutWithDuration:0.2] ]],
		[SKAction removeFromParent] ]]];
	[EGSound play:@"pop"];
	[self burstAt:f.position color:EGRGB(200, 230, 255) count:10];
	if (_celebrating) return;

	_count++;
	[EGSound play:[NSString stringWithFormat:@"chime%d", _count]];
	NSArray *words = @[ @"one", @"two", @"three", @"four", @"five", @"six", @"seven", @"eight", @"nine", @"ten" ];
	[EGSound say:words[_count - 1]];
	[self showNumber:_count at:f.position];

	SKSpriteNode *slot = _slots[_count - 1];
	slot.hidden = NO;
	[slot setScale:0.1];
	[slot runAction:[SKAction sequence:@[ [SKAction scaleTo:1.3 duration:0.15], [SKAction scaleTo:1.0 duration:0.1] ]]];

	SKSpriteNode *piece = _pieces[_count - 1];
	piece.hidden = NO;
	piece.alpha = 0;
	CGFloat sx = piece.xScale;
	piece.xScale = sx * 0.2;
	piece.yScale = 0.2;
	[piece runAction:[SKAction group:@[ [SKAction fadeInWithDuration:0.15],
		[SKAction sequence:@[ [SKAction group:@[ [SKAction scaleXTo:sx * 1.2 duration:0.18], [SKAction scaleYTo:1.2 duration:0.18] ]],
			[SKAction group:@[ [SKAction scaleXTo:sx duration:0.12], [SKAction scaleYTo:1.0 duration:0.12] ]] ]] ]]];
	[self burstAt:[self convertPoint:piece.position fromNode:_snowman] color:EGRGB(255, 255, 255) count:6];

	if (_count == kGoal) {
		_celebrating = YES;
		__weak EGSnowScene *ws = self;
		[self after:0.9 run:^{ [ws celebrate]; }];
	}
}

- (void)showNumber:(int)n at:(CGPoint)p {
	SKLabelNode *l = [SKLabelNode labelNodeWithFontNamed:@"AvenirNext-Heavy"];
	l.text = [NSString stringWithFormat:@"%d", n];
	l.fontSize = 110;
	l.fontColor = EGRGB(255, 230, 120);
	l.verticalAlignmentMode = SKLabelVerticalAlignmentModeCenter;
	l.position = CGPointMake(MIN(MAX(p.x, 120), self.size.width - 120), MIN(MAX(p.y, 200), self.size.height - 160));
	l.zPosition = EGZEffects - 1;
	[l setScale:0.3];
	[self addChild:l];
	[l runAction:[SKAction sequence:@[
		[SKAction scaleTo:1.2 duration:0.15], [SKAction scaleTo:1.0 duration:0.1],
		[SKAction group:@[ [SKAction moveByX:0 y:60 duration:0.8], [SKAction sequence:@[ [SKAction waitForDuration:0.4], [SKAction fadeOutWithDuration:0.4] ]] ]],
		[SKAction removeFromParent] ]]];
}

- (void)celebrate {
	[EGSound say:@"snowman"];
	[self confetti];
	SKAction *hop = [SKAction sequence:@[ [SKAction moveByX:0 y:50 duration:0.22], [SKAction moveByX:0 y:-50 duration:0.22] ]];
	hop.timingMode = SKActionTimingEaseOut;
	[_snowman runAction:[SKAction repeatAction:hop count:4]];
	SKSpriteNode *armL = _pieces[7], *armR = _pieces[8];
	SKAction *waveR = [SKAction repeatAction:[SKAction sequence:@[ [SKAction rotateToAngle:1.0 duration:0.2], [SKAction rotateToAngle:0.2 duration:0.2] ]] count:5];
	SKAction *waveL = [SKAction repeatAction:[SKAction sequence:@[ [SKAction rotateToAngle:-1.0 duration:0.2], [SKAction rotateToAngle:-0.2 duration:0.2] ]] count:5];
	[armL runAction:waveL];
	[armR runAction:waveR];
	SKSpriteNode *tiara = _pieces[9];
	[tiara runAction:[SKAction repeatAction:[SKAction sequence:@[ [SKAction colorizeWithColor:EGRGB(255, 240, 120) colorBlendFactor:0.6 duration:0.2],
		[SKAction colorizeWithColorBlendFactor:0 duration:0.2] ]] count:5]];
	__weak EGSnowScene *ws = self;
	[self after:4.2 run:^{ [ws resetSnowman]; }];
}

- (void)resetSnowman {
	[EGSound play:@"sparkle"];
	for (int i = 0; i < 3; i++) {
		CGPoint p = CGPointMake(kSnowmanBase.x + EGRand(-60, 60), kSnowmanBase.y + 100 + i * 110);
		[self burstAt:p color:[UIColor whiteColor] count:7 texture:[EGArt snowflake] spread:140];
	}
	for (SKSpriteNode *piece in _pieces) {
		[piece runAction:[SKAction sequence:@[ [SKAction fadeOutWithDuration:0.35], [SKAction hide], [SKAction fadeInWithDuration:0] ]]];
	}
	for (SKSpriteNode *slot in _slots) {
		[slot runAction:[SKAction sequence:@[ [SKAction fadeOutWithDuration:0.3], [SKAction hide], [SKAction fadeInWithDuration:0] ]]];
	}
	__weak EGSnowScene *ws = self;
	[self after:0.5 run:^{ [ws finishReset]; }];
}

- (void)finishReset {
	_count = 0;
	_celebrating = NO;
	[_pieces[7] setZRotation:-0.5];
	[_pieces[8] setZRotation:0.5];
}

@end

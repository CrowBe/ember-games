#import "EGScene.h"
#import "EGMenuScene.h"

static const int kMaxParticles = 64;

@implementation EGScene {
	SKSpriteNode *_home;
	NSMutableArray<SKSpriteNode *> *_pool;
	int _liveParticles;
	BOOL _built;
	BOOL _leaving;
	NSTimeInterval _lastUpdate;
}

+ (instancetype)scene {
	EGScene *s = [[self alloc] initWithSize:CGSizeMake(1024, 768)];
	s.scaleMode = SKSceneScaleModeAspectFill;
	return s;
}

- (void)didMoveToView:(SKView *)view {
	if (_built) return;
	_built = YES;
	_pool = [NSMutableArray array];
	self.backgroundColor = [UIColor blackColor];
	[self buildScene];
	if ([self showsHomeButton]) {
		_home = [SKSpriteNode spriteNodeWithTexture:[EGArt homeButton]];
		_home.position = CGPointMake(76, self.size.height - 76);
		_home.zPosition = EGZHome;
		[self addChild:_home];
		[_home runAction:[SKAction repeatActionForever:[SKAction sequence:@[
			[SKAction scaleTo:1.06 duration:0.9], [SKAction scaleTo:1.0 duration:0.9] ]]]];
	}
}

- (void)willMoveFromView:(SKView *)view {
	// Break retain cycles from action blocks that capture the scene.
	[self removeAllActions];
	[self enumerateChildNodesWithName:@"//*" usingBlock:^(SKNode *node, BOOL *stop) {
		[node removeAllActions];
	}];
	[self removeAllChildren];
	[_pool removeAllObjects];
}

- (void)buildScene {}
- (BOOL)showsHomeButton { return YES; }
- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p { return NO; }
- (void)touchMoved:(UITouch *)touch at:(CGPoint)p {}
- (void)touchEnded:(UITouch *)touch at:(CGPoint)p {}

#pragma mark - Touch routing

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
	if (_leaving) return;
	for (UITouch *t in touches) {
		CGPoint p = [t locationInNode:self];
		if (_home && EGDist(p, _home.position) < 80) {
			[self goHome];
			return;
		}
		if (![self touchBegan:t at:p]) {
			[self burstAt:p color:[self randomBrightColor] count:5];
			[EGSound play:@"tap" volume:0.6];
		}
	}
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
	if (_leaving) return;
	for (UITouch *t in touches) [self touchMoved:t at:[t locationInNode:self]];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
	if (_leaving) return;
	for (UITouch *t in touches) [self touchEnded:t at:[t locationInNode:self]];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
	[self touchesEnded:touches withEvent:event];
}

#pragma mark - Navigation

- (void)goHome {
	if (_leaving) return;
	[EGSound play:@"whoosh"];
	[self bounce:_home];
	[self presentGame:[EGMenuScene scene]];
}

- (void)presentGame:(SKScene *)scene {
	if (_leaving) return;
	_leaving = YES;
	SKView *view = self.view;
	[view presentScene:scene transition:[SKTransition fadeWithColor:[UIColor whiteColor] duration:0.45]];
}

#pragma mark - Feedback

- (void)setBackground:(SKTexture *)texture {
	SKSpriteNode *bg = [SKSpriteNode spriteNodeWithTexture:texture size:self.size];
	bg.anchorPoint = CGPointZero;
	bg.zPosition = EGZBackground;
	bg.blendMode = SKBlendModeReplace; // opaque: skip blending work on the GPU
	[self addChild:bg];
}

- (UIColor *)randomBrightColor {
	NSArray *c = @[ EGRGB(255, 90, 110), EGRGB(255, 200, 50), EGRGB(90, 210, 120), EGRGB(80, 170, 255),
		EGRGB(190, 110, 255), EGRGB(255, 140, 60), EGRGB(255, 255, 255) ];
	return c[arc4random_uniform((uint32_t)c.count)];
}

- (SKSpriteNode *)takeParticle {
	if (_pool.count) {
		SKSpriteNode *n = _pool.lastObject;
		[_pool removeLastObject];
		return n;
	}
	if (_liveParticles >= kMaxParticles) return nil;
	_liveParticles++;
	SKSpriteNode *n = [SKSpriteNode spriteNodeWithTexture:[EGArt sparkle]];
	n.colorBlendFactor = 1.0;
	n.zPosition = EGZEffects;
	return n;
}

- (void)burstAt:(CGPoint)p color:(UIColor *)color count:(int)count {
	[self burstAt:p color:color count:count texture:[EGArt sparkle] spread:110];
}

- (void)burstAt:(CGPoint)p color:(UIColor *)color count:(int)count texture:(SKTexture *)texture spread:(CGFloat)spread {
	__weak EGScene *ws = self;
	for (int i = 0; i < count; i++) {
		SKSpriteNode *n = [self takeParticle];
		if (!n) return;
		n.texture = texture;
		n.size = texture.size;
		n.color = color;
		n.position = p;
		n.alpha = 1;
		n.zRotation = EGRand(0, M_PI);
		n.xScale = n.yScale = EGRand(0.5, 1.1);
		[self addChild:n];
		CGFloat a = EGRand(0, 2 * M_PI), d = EGRand(spread * 0.4, spread);
		SKAction *move = [SKAction moveBy:CGVectorMake(cos(a) * d, sin(a) * d) duration:0.6];
		move.timingMode = SKActionTimingEaseOut;
		SKAction *fly = [SKAction group:@[ move, [SKAction rotateByAngle:EGRand(-3, 3) duration:0.6],
			[SKAction sequence:@[ [SKAction waitForDuration:0.25], [SKAction fadeOutWithDuration:0.35] ]] ]];
		__weak SKSpriteNode *wn = n;
		[n runAction:[SKAction sequence:@[ fly, [SKAction runBlock:^{
			SKSpriteNode *sn = wn;
			[sn removeFromParent];
			if (sn && ws) [ws returnParticle:sn];
		}] ]]];
	}
}

- (void)returnParticle:(SKSpriteNode *)n {
	[_pool addObject:n];
}

- (void)confetti {
	[EGSound play:@"fanfare"];
	[EGSound play:@"sparkle"];
	__weak EGScene *ws = self;
	for (int i = 0; i < 28; i++) {
		SKSpriteNode *n = [self takeParticle];
		if (!n) break;
		n.texture = (i % 3 == 0) ? [EGArt heart] : [EGArt star];
		n.size = n.texture.size;
		n.color = [self randomBrightColor];
		n.alpha = 1;
		n.xScale = n.yScale = EGRand(0.6, 1.2);
		n.position = CGPointMake(EGRand(40, self.size.width - 40), self.size.height + 40);
		[self addChild:n];
		CGFloat dur = EGRand(1.6, 2.6);
		SKAction *fall = [SKAction moveBy:CGVectorMake(EGRand(-120, 120), -self.size.height - 120) duration:dur];
		__weak SKSpriteNode *wn = n;
		[n runAction:[SKAction sequence:@[
			[SKAction waitForDuration:EGRand(0, 0.8)],
			[SKAction group:@[ fall, [SKAction rotateByAngle:EGRand(-6, 6) duration:dur] ]],
			[SKAction runBlock:^{
				SKSpriteNode *sn = wn;
				[sn removeFromParent];
				if (sn && ws) [ws returnParticle:sn];
			}] ]]];
	}
}

- (void)bounce:(SKNode *)node {
	if (!node) return;
	[node removeActionForKey:@"bounce"];
	CGFloat sx = node.xScale < 0 ? -1 : 1;
	node.xScale = sx;
	node.yScale = 1;
	SKAction *up = [SKAction group:@[ [SKAction scaleXTo:sx * 1.25 duration:0.1], [SKAction scaleYTo:1.25 duration:0.1] ]];
	SKAction *squash = [SKAction group:@[ [SKAction scaleXTo:sx * 0.92 duration:0.1], [SKAction scaleYTo:0.92 duration:0.1] ]];
	SKAction *settle = [SKAction group:@[ [SKAction scaleXTo:sx duration:0.12], [SKAction scaleYTo:1 duration:0.12] ]];
	[node runAction:[SKAction sequence:@[ up, squash, settle ]] withKey:@"bounce"];
}

- (void)wiggle:(SKNode *)node {
	[node removeActionForKey:@"wiggle"];
	SKAction *w = [SKAction sequence:@[
		[SKAction rotateToAngle:0.25 duration:0.08], [SKAction rotateToAngle:-0.25 duration:0.12],
		[SKAction rotateToAngle:0.18 duration:0.1], [SKAction rotateToAngle:-0.12 duration:0.1],
		[SKAction rotateToAngle:0 duration:0.08] ]];
	[node runAction:w withKey:@"wiggle"];
}

- (CGFloat)frameDelta:(NSTimeInterval)now {
	CGFloat dt = (_lastUpdate == 0 || now - _lastUpdate > 0.1) ? 1.0 / 60 : now - _lastUpdate;
	_lastUpdate = now;
	return dt;
}

- (void)after:(NSTimeInterval)delay run:(dispatch_block_t)block {
	[self runAction:[SKAction sequence:@[ [SKAction waitForDuration:delay], [SKAction runBlock:block] ]]];
}

- (void)say:(NSString *)voice after:(NSTimeInterval)delay {
	[self after:delay run:^{ [EGSound say:voice]; }];
}

@end

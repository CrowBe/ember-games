#import "EGScene.h"
#import "EGMenuScene.h"
#import <mach/mach.h>

static const int kMaxParticles = 64;
// Backdrop edges cover the margin above game content (so anything parked or spawned off the
// design area stays hidden, as on a 4:3 screen) but below the home button.
static const CGFloat EGZBackdropEdge = EGZHome - 10;
static NSString *const kEdgeName = @"eg.edge";

@implementation EGScene {
	SKSpriteNode *_home;
	UIButton *_privacy;
	NSMutableArray<SKSpriteNode *> *_pool;
	int _liveParticles;
	BOOL _built;
	BOOL _leaving;
	NSTimeInterval _lastUpdate;
	BOOL _autoPlay;
	int _autoSteps;
	// Autoplay frame stats.
	CFTimeInterval _statLast, _secStart;
	int _secFrames, _worstSec, _slowFrames;
	// Resizable layout.
	CGRect _visibleRect;
	UIEdgeInsets _safeInsets; // in scene units
	NSMutableArray<SKSpriteNode *> *_backdrops;
}

+ (instancetype)scene {
	EGScene *s = [[self alloc] initWithSize:CGSizeMake(1024, 768)];
	// Fit, not fill: the whole design area is always visible, whatever the window's shape.
	// On a 4:3 screen the two are the same.
	s.scaleMode = SKSceneScaleModeAspectFit;
	return s;
}

- (CGRect)visibleRect {
	return CGRectIsEmpty(_visibleRect) ? CGRectMake(0, 0, self.size.width, self.size.height) : _visibleRect;
}

#pragma mark - Resizable layout

- (void)viewDidChangeSize {
	SKView *v = self.view;
	CGSize vs = v.bounds.size, s = self.size;
	if (!v || vs.width < 1 || vs.height < 1) return;
	CGFloat k = MIN(vs.width / s.width, vs.height / s.height); // view points per scene unit
	CGFloat w = vs.width / k, h = vs.height / k;
	_visibleRect = CGRectMake((s.width - w) / 2, (s.height - h) / 2, w, h);
	_safeInsets = UIEdgeInsetsZero;
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 110000 && __IPHONE_OS_VERSION_MIN_REQUIRED >= 110000
	UIEdgeInsets in = v.safeAreaInsets;
	_safeInsets = UIEdgeInsetsMake(in.top / k, in.left / k, in.bottom / k, in.right / k);
#endif
	[self layoutChrome];
}

- (void)layoutChrome {
	CGRect r = self.visibleRect;
	// Home button in the visible top-left corner, clear of rounded corners and the camera.
	_home.position = CGPointMake(CGRectGetMinX(r) + _safeInsets.left + 76, CGRectGetMaxY(r) - _safeInsets.top - 76);
	for (SKSpriteNode *bg in [_backdrops copy]) {
		if (!bg.parent) [_backdrops removeObject:bg];
		else [self layoutEdgesOf:bg];
	}
}

// Each backdrop gets four child sprites that fill the margins beyond its edges: left and right
// mirror the neighbouring strip of the backdrop (scenery continues naturally), top and bottom
// stretch the outermost row (sky and ground colours). They are children, so they fade, hide and
// cross-fade with their backdrop.
- (void)layoutEdgesOf:(SKSpriteNode *)bg {
	CGRect f = bg.frame, v = self.visibleRect;
	CGFloat w = f.size.width, h = f.size.height;
	if (w < 1 || h < 1 || !bg.texture) return;
	CGFloat left = MAX(0, CGRectGetMinX(f) - CGRectGetMinX(v)), right = MAX(0, CGRectGetMaxX(v) - CGRectGetMaxX(f));
	CGFloat bottom = MAX(0, CGRectGetMinY(f) - CGRectGetMinY(v)), top = MAX(0, CGRectGetMaxY(v) - CGRectGetMaxY(f));
	NSMutableArray<SKSpriteNode *> *edges = [NSMutableArray array];
	for (SKNode *n in bg.children)
		if ([n.name isEqualToString:kEdgeName]) [edges addObject:(SKSpriteNode *)n];
	while (edges.count < 4) {
		SKSpriteNode *e = [SKSpriteNode spriteNodeWithColor:[UIColor clearColor] size:CGSizeMake(1, 1)];
		e.name = kEdgeName;
		e.anchorPoint = CGPointMake(0.5, 0.5);
		[bg addChild:e];
		[edges addObject:e];
	}
	for (SKSpriteNode *e in edges) e.zPosition = EGZBackdropEdge - bg.zPosition;
	// Local coordinates of an anchor-(0,0) backdrop are scene units from its bottom-left.
	CGPoint o = CGPointMake(-bg.anchorPoint.x * w, -bg.anchorPoint.y * h);
	CGFloat edgeRow = MIN(1.0, 1.0 / h);
	// Left, right: mirrored strips as wide as the margin.
	CGFloat side[2] = {left, right};
	for (int i = 0; i < 2; i++) {
		SKSpriteNode *e = edges[i];
		CGFloat m = side[i];
		e.hidden = m < 0.5;
		if (e.hidden) continue;
		CGFloat frac = MIN(1.0, m / w);
		CGRect tr = i == 0 ? CGRectMake(0, 0, frac, 1) : CGRectMake(1 - frac, 0, frac, 1);
		e.texture = [SKTexture textureWithRect:tr inTexture:bg.texture];
		e.xScale = 1;
		e.size = CGSizeMake(m, h);
		e.xScale = -1;
		e.position = CGPointMake(o.x + (i == 0 ? -m / 2 : w + m / 2), o.y + h / 2);
	}
	// Bottom, top: the outermost row stretched, spanning the side margins too.
	CGFloat cap[2] = {bottom, top};
	for (int i = 0; i < 2; i++) {
		SKSpriteNode *e = edges[2 + i];
		CGFloat m = cap[i];
		e.hidden = m < 0.5;
		if (e.hidden) continue;
		CGRect tr = i == 0 ? CGRectMake(0, 0, 1, edgeRow) : CGRectMake(0, 1 - edgeRow, 1, edgeRow);
		e.texture = [SKTexture textureWithRect:tr inTexture:bg.texture];
		e.xScale = 1;
		e.size = CGSizeMake(w + left + right, m);
		e.position = CGPointMake(o.x + (right - left) / 2 + w / 2, o.y + (i == 0 ? -m / 2 : h + m / 2));
	}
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
#if __IPHONE_OS_VERSION_MIN_REQUIRED >= 150000
	if ([self isKindOfClass:[EGMenuScene class]]) {
		_privacy = [UIButton buttonWithType:UIButtonTypeSystem];
		UIButtonConfiguration *style = [UIButtonConfiguration filledButtonConfiguration];
		style.title = @"Privacy";
		style.baseBackgroundColor = EGRGB(45, 52, 100);
		style.baseForegroundColor = UIColor.whiteColor;
		style.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
		_privacy.configuration = style;
		[_privacy addTarget:self action:@selector(showPrivacy) forControlEvents:UIControlEventTouchUpInside];
		_privacy.translatesAutoresizingMaskIntoConstraints = NO;
		[view addSubview:_privacy];
		[NSLayoutConstraint activateConstraints:@[
			[_privacy.trailingAnchor constraintEqualToAnchor:view.safeAreaLayoutGuide.trailingAnchor constant:-16],
			[_privacy.topAnchor constraintEqualToAnchor:view.safeAreaLayoutGuide.topAnchor constant:8],
			[_privacy.heightAnchor constraintGreaterThanOrEqualToConstant:44]
		]];
	}
#endif
	[self viewDidChangeSize];
	_autoPlay = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	if (_autoPlay) {
		__weak EGScene *ws = self;
		[self runAction:[SKAction repeatActionForever:[SKAction sequence:@[
			[SKAction waitForDuration:0.6], [SKAction runBlock:^{ [ws autoPlayTick]; }] ]]]];
	}
}

- (void)showPrivacy {
	NSString *policy = @"This app works offline. We do not collect, share or sell personal information. "
		@"There are no accounts, ads, analytics or tracking.\n\n"
		@"The app saves learning progress and difficulty settings on this device to tailor activities. "
		@"They stay here until you delete the app and its data. Device backups may include this progress.";
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Privacy Policy"
		message:policy preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleDefault handler:nil]];
	[self.view.window.rootViewController presentViewController:alert animated:YES completion:nil];
}

- (void)autoPlayTick {
	if (_leaving) return;
	if (_autoSteps % 15 == 0) {
		struct mach_task_basic_info info;
		mach_msg_type_number_t n = MACH_TASK_BASIC_INFO_COUNT;
		if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info, &n) == KERN_SUCCESS)
			NSLog(@"EGAutoPlay %@ resident %.1f MB, worst second %d fps, %d frames over 20 ms",
				NSStringFromClass([self class]), info.resident_size / 1048576.0, _worstSec, _slowFrames);
		_worstSec = 0;
		_slowFrames = 0;
	}
	if (_home && ++_autoSteps > 45) {
		[self goHome];
		return;
	}
	[self autoPlayStep];
}

- (void)didFinishUpdate {
	if (!_autoPlay) return;
	CFTimeInterval now = CACurrentMediaTime();
	if (_statLast > 0 && now - _statLast > 0.020) _slowFrames++;
	_statLast = now;
	if (now - _secStart >= 1.0) {
		if (_secStart > 0 && (_worstSec == 0 || _secFrames < _worstSec)) _worstSec = _secFrames;
		_secStart = now;
		_secFrames = 0;
	}
	_secFrames++;
}

- (void)autoPlayStep {
	[self simulateTapAt:CGPointMake(EGRand(150, self.size.width - 50), EGRand(50, self.size.height - 50))];
}

- (void)simulateTapAt:(CGPoint)p {
	if (![self touchBegan:nil at:p]) {
		[self burstAt:p color:[self randomBrightColor] count:5];
		[EGSound play:@"tap" volume:0.6];
	}
	[self touchEnded:nil at:p];
}

- (void)willMoveFromView:(SKView *)view {
	[_privacy removeFromSuperview];
	// Break retain cycles from action blocks that capture the scene.
	[self removeAllActions];
	[self enumerateChildNodesWithName:@"//*" usingBlock:^(SKNode *node, BOOL *stop) {
		[node removeAllActions];
	}];
	[self removeAllChildren];
	[_pool removeAllObjects];
	[_backdrops removeAllObjects];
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
	[self addBackdrop:texture];
}

- (SKSpriteNode *)addBackdrop:(SKTexture *)texture {
	SKSpriteNode *bg = [SKSpriteNode spriteNodeWithTexture:texture size:self.size];
	bg.anchorPoint = CGPointZero;
	bg.zPosition = EGZBackground;
	bg.blendMode = SKBlendModeReplace; // opaque: skip blending work on the GPU
	[self addChild:bg];
	if (!_backdrops) _backdrops = [NSMutableArray array];
	[_backdrops addObject:bg];
	[self layoutEdgesOf:bg];
	return bg;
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

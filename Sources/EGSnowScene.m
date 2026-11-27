#import "EGSnowScene.h"

// Snowflake Count: a number-sense game. Each round is five short tasks (count the
// snowflakes, catch N snowflakes, how many?, find the number, which sled has more?).
// Each finished task builds part of a snowman; the finished snowman dances.
// Difficulty adapts (see docs/design/snow.md) and is saved under eg.snow.*.

typedef NS_ENUM(int, EGSnowTask) {
	EGSnowTaskCount,   // tap every snowflake; each one flies to the tray and is counted aloud
	EGSnowTaskCatch,   // "Can you catch seven snowflakes?" with falling flakes and seven empty slots
	EGSnowTaskHowMany, // a set of penguins/mittens/trees; tap the numeral that says how many
	EGSnowTaskFind,    // "Where is number fourteen?" among numeral snowballs
	EGSnowTaskMore,    // two sleds of penguins; tap the one with more (or fewer)
	EGSnowTaskKinds
};

typedef struct {
	int countLo, countHi;       // Count and Catch set sizes
	int howLo, howHi;           // How many? set sizes
	int findLo, findHi;         // Find: target numeral range
	int findChoices, findNear;  // Find: choices shown; distractor distance (0 = anywhere in range)
	BOOL findTeen;              // Find: sometimes pair 4 with 14 (ones vs teens)
	int moreMax;                // More: size of the bigger set
	CGFloat moreRatio;          // More: smaller/bigger ratio ceiling (closer to 1 is harder)
	BOOL fewer;                 // More: sometimes ask "fewer"
} EGSnowLevel;

static const EGSnowLevel kLevels[] = {
	//  count   howMany  find range  ch near teen  more  ratio fewer
	{  5, 10,   2,  6,   1, 10,      2, 0,  NO,    6,  0.50, NO  },
	{  6, 12,   3,  8,   1, 12,      3, 0,  NO,    8,  0.60, NO  },
	{  8, 14,   4, 10,   3, 15,      3, 4,  NO,   10,  0.67, NO  },
	{ 10, 16,   5, 13,   6, 18,      3, 3,  YES,  12,  0.75, YES },
	{ 12, 18,   6, 16,   8, 20,      4, 2,  YES,  16,  0.80, YES },
	{ 14, 20,   8, 20,  10, 20,      4, 1,  YES,  20,  0.85, YES },
};
static const int kLevelCount = sizeof(kLevels) / sizeof(kLevels[0]);
static const int kStartLevel = 2; // 1-based; counting to 12, numerals to 12

static NSString *const kLevelKey = @"eg.snow.level";
static NSString *const kHistoryKey = @"eg.snow.history";
static NSString *const kRoundsKey = @"eg.snow.rounds";

static const int kTasksPerRound = 5;
static const int kMaxCount = 20;
static const int kFlakePool = 28;
static const int kItemPool = 40;
static const int kMaxChoices = 4;
static const int kMaxFalling = 6;
static const CGPoint kSnowmanBase = {190, 40};
static const CGFloat kPlayCenterX = 675;

static int gAutoTask; // autoplay: walks every task kind at every level across visits

static int EGRandInt(int lo, int hi) {
	return hi <= lo ? lo : lo + (int)arc4random_uniform((uint32_t)(hi - lo + 1));
}

@interface EGFlake : SKSpriteNode
@property (nonatomic) CGFloat fallSpeed, phase, baseX, baseY, baseSize; // baseSize: width at scale 1
@property (nonatomic) BOOL falling;
@end
@implementation EGFlake
@end

@implementation EGSnowScene {
	// Progress (persisted unless autoplaying).
	int _level; // 1-based
	NSMutableString *_history;
	BOOL _autoPlay;

	// Round.
	EGSnowTask _plan[kTasksPerRound];
	int _tasksThisRound, _taskIndex, _round, _shownPieces;
	BOOL _celebrating;

	// Current task.
	EGSnowTask _task;
	SKNode *_clock; // task-scoped timers; cleared when the task ends
	int _target, _counted, _selfCount;
	BOOL _busy, _firstTry, _hinted;
	NSString *_prompt;
	CGFloat _idle;
	int _idleStage;
	int _choiceValue[kMaxChoices];
	BOOL _dimmed[kMaxChoices];
	int _numChoices, _correct;
	int _itemMark[kItemPool];
	int _groupSize[2];
	CGFloat _penguinSize, _penguinRowStep;
	NSTimeInterval _spawnTimer;

	// Nodes (all created once, hidden when idle).
	SKNode *_snowman;
	NSMutableArray<SKSpriteNode *> *_pieces;
	NSMutableArray<EGFlake *> *_flakePool, *_flakes, *_trayFlakes;
	NSMutableArray<SKSpriteNode *> *_itemPool, *_items;
	NSMutableArray<SKSpriteNode *> *_slots;
	NSMutableArray<SKSpriteNode *> *_choices;
	NSMutableArray<SKLabelNode *> *_choiceLabels;
	NSMutableArray<SKLabelNode *> *_markLabels;
	NSMutableArray<SKLabelNode *> *_floatLabels;
	int _nextFloat;
	NSArray<SKSpriteNode *> *_sleds;
	NSArray<SKLabelNode *> *_badges;
	SKSpriteNode *_glow;
	SKLabelNode *_bigCount;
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

- (SKTexture *)numberBall {
	return [EGArt textureNamed:@"snow_numball" size:CGSizeMake(170, 170) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(6, 10, 160, 158) color:[UIColor colorWithRed:0.2 green:0.25 blue:0.5 alpha:0.25]];
		[EGArt fillEllipse:CGRectMake(4, 4, 160, 160) color:EGRGB(200, 218, 248)];
		[EGArt fillEllipse:CGRectMake(4, 2, 152, 152) color:[UIColor whiteColor]];
		[EGArt fillEllipse:CGRectMake(30, 22, 40, 26) color:EGRGB(235, 243, 255)];
	}];
}

- (SKTexture *)slotTexture {
	return [EGArt textureNamed:@"snow_slot" size:CGSizeMake(52, 52) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(3, 3, 46, 46) color:[UIColor colorWithWhite:1 alpha:0.28]];
		[[UIColor colorWithWhite:1 alpha:0.6] setStroke];
		UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(4, 4, 44, 44)];
		ring.lineWidth = 2.5;
		[ring stroke];
	}];
}

- (SKTexture *)penguin {
	return [EGArt textureNamed:@"snow_penguin" size:CGSizeMake(84, 100) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *body = EGRGB(40, 48, 78);
		UIColor *orange = EGRGB(255, 150, 40);
		[EGArt fillEllipse:CGRectMake(18, 88, 20, 11) color:orange];
		[EGArt fillEllipse:CGRectMake(46, 88, 20, 11) color:orange];
		[EGArt fillEllipse:CGRectMake(2, 38, 18, 40) color:body];
		[EGArt fillEllipse:CGRectMake(64, 38, 18, 40) color:body];
		[EGArt fillEllipse:CGRectMake(9, 4, 66, 90) color:body];
		[EGArt fillEllipse:CGRectMake(20, 34, 44, 56) color:[UIColor whiteColor]];
		[EGArt fillEllipse:CGRectMake(20, 12, 44, 32) color:[UIColor whiteColor]];
		[EGArt drawEyesAt:CGPointMake(42, 25) spacing:18 radius:4.5];
		[EGArt fillEllipse:CGRectMake(21, 31, 9, 6) color:EGRGB(255, 170, 190)];
		[EGArt fillEllipse:CGRectMake(54, 31, 9, 6) color:EGRGB(255, 170, 190)];
		UIBezierPath *beak = [UIBezierPath bezierPath];
		[beak moveToPoint:CGPointMake(35, 33)];
		[beak addLineToPoint:CGPointMake(49, 33)];
		[beak addLineToPoint:CGPointMake(42, 43)];
		[beak closePath];
		[orange setFill];
		[beak fill];
	}];
}

// Drawn white so each task can tint it one color (colorBlendFactor).
- (SKTexture *)mitten {
	return [EGArt textureNamed:@"snow_mitten" size:CGSizeMake(80, 100) draw:^(CGContextRef ctx, CGSize s) {
		[[UIColor whiteColor] setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(18, 6, 50, 72) cornerRadius:25] fill];
		CGContextSaveGState(ctx);
		CGContextTranslateCTM(ctx, 18, 46);
		CGContextRotateCTM(ctx, -0.5);
		[EGArt fillEllipse:CGRectMake(-14, -16, 26, 36) color:[UIColor whiteColor]];
		CGContextRestoreGState(ctx);
		[[UIColor colorWithWhite:0.72 alpha:1] setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(14, 72, 58, 24) cornerRadius:7] fill];
		[[UIColor colorWithWhite:0.86 alpha:1] setFill];
		for (int i = 0; i < 4; i++) UIRectFill(CGRectMake(20 + i * 13, 74, 5, 20));
		[[UIColor colorWithWhite:0.82 alpha:1] setFill];
		[[EGArt starPathCenter:CGPointMake(44, 38) outer:12 inner:5 points:5] fill];
	}];
}

- (SKTexture *)tree {
	return [EGArt textureNamed:@"snow_tree" size:CGSizeMake(84, 104) draw:^(CGContextRef ctx, CGSize s) {
		[EGRGB(120, 78, 45) setFill];
		UIRectFill(CGRectMake(36, 84, 12, 18));
		CGFloat layers[3][3] = {{50, 40, 38}, {26, 32, 36}, {4, 24, 32}}; // top, half width, height
		for (int i = 0; i < 3; i++) {
			CGFloat top = layers[i][0], hw = layers[i][1], h = layers[i][2];
			UIBezierPath *p = [UIBezierPath bezierPath];
			[p moveToPoint:CGPointMake(42, top)];
			[p addLineToPoint:CGPointMake(42 + hw, top + h)];
			[p addLineToPoint:CGPointMake(42 - hw, top + h)];
			[p closePath];
			[EGRGB(40, 150, 95) setFill];
			[p fill];
			UIBezierPath *cap = [UIBezierPath bezierPath];
			[cap moveToPoint:CGPointMake(42, top)];
			[cap addLineToPoint:CGPointMake(42 + hw * 0.42, top + h * 0.42)];
			[cap addQuadCurveToPoint:CGPointMake(42 - hw * 0.42, top + h * 0.42) controlPoint:CGPointMake(42, top + h * 0.3)];
			[cap closePath];
			[[UIColor whiteColor] setFill];
			[cap fill];
		}
	}];
}

- (SKTexture *)sled {
	return [EGArt textureNamed:@"snow_sled" size:CGSizeMake(300, 80) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *runner = [UIBezierPath bezierPath];
		[runner moveToPoint:CGPointMake(20, 66)];
		[runner addLineToPoint:CGPointMake(262, 66)];
		[runner addQuadCurveToPoint:CGPointMake(282, 30) controlPoint:CGPointMake(296, 64)];
		[runner addQuadCurveToPoint:CGPointMake(266, 36) controlPoint:CGPointMake(272, 22)];
		runner.lineWidth = 8;
		runner.lineCapStyle = kCGLineCapRound;
		[EGRGB(150, 160, 190) setStroke];
		[runner stroke];
		[EGRGB(150, 90, 50) setFill];
		for (int i = 0; i < 4; i++) UIRectFill(CGRectMake(44 + i * 64, 40, 10, 26));
		[EGRGB(225, 60, 70) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(14, 18, 256, 28) cornerRadius:12] fill];
		[EGRGB(255, 110, 110) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(24, 22, 236, 8) cornerRadius:4] fill];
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

- (SKLabelNode *)numeralLabelSize:(CGFloat)size color:(UIColor *)color {
	SKLabelNode *l = [SKLabelNode labelNodeWithFontNamed:@"AvenirNext-Heavy"];
	l.fontSize = size;
	l.fontColor = color;
	l.verticalAlignmentMode = SKLabelVerticalAlignmentModeCenter;
	l.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeCenter;
	l.hidden = YES;
	return l;
}

#pragma mark - Scene

- (void)buildScene {
	[self setBackground:[self background]];
	_autoPlay = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	[self loadProgress];

	_clock = [SKNode node];
	[self addChild:_clock];

	_snowman = [SKNode node];
	_snowman.position = kSnowmanBase;
	[self addChild:_snowman];
	_pieces = [[self buildPieces] mutableCopy];
	for (SKSpriteNode *piece in _pieces) {
		piece.hidden = YES;
		[_snowman addChild:piece];
	}

	// Counting tray: two rows of ten, each row split 5 + 5 so totals are easy to see.
	_slots = [NSMutableArray array];
	for (int i = 0; i < kMaxCount; i++) {
		SKSpriteNode *slot = [SKSpriteNode spriteNodeWithTexture:[self slotTexture]];
		slot.position = [self slotPosition:i];
		slot.hidden = YES;
		[self addChild:slot];
		[_slots addObject:slot];
	}
	_bigCount = [self numeralLabelSize:80 color:EGRGB(255, 230, 120)];
	_bigCount.position = CGPointMake(972, 688);
	[self addChild:_bigCount];

	_flakePool = [NSMutableArray array];
	_flakes = [NSMutableArray array];
	_trayFlakes = [NSMutableArray array];
	for (int i = 0; i < kFlakePool; i++) {
		EGFlake *f = [EGFlake spriteNodeWithTexture:[EGArt snowflake]];
		f.hidden = YES;
		f.zPosition = 5;
		[self addChild:f];
		[_flakePool addObject:f];
	}

	_glow = [SKSpriteNode spriteNodeWithTexture:[EGArt dot]];
	_glow.color = EGRGB(255, 235, 120);
	_glow.colorBlendFactor = 1;
	_glow.hidden = YES;
	_glow.zPosition = 1;
	[self addChild:_glow];

	_itemPool = [NSMutableArray array];
	_items = [NSMutableArray array];
	for (int i = 0; i < kItemPool; i++) {
		SKSpriteNode *n = [SKSpriteNode spriteNodeWithTexture:[self penguin]];
		n.hidden = YES;
		n.zPosition = 4;
		[self addChild:n];
		[_itemPool addObject:n];
	}
	_markLabels = [NSMutableArray array];
	for (int i = 0; i < kMaxCount; i++) {
		SKLabelNode *l = [self numeralLabelSize:40 color:EGRGB(255, 90, 140)];
		l.zPosition = 6;
		[self addChild:l];
		[_markLabels addObject:l];
	}

	NSMutableArray *sleds = [NSMutableArray array], *badges = [NSMutableArray array];
	for (int i = 0; i < 2; i++) {
		SKSpriteNode *s = [SKSpriteNode spriteNodeWithTexture:[self sled]];
		s.hidden = YES;
		s.zPosition = 3;
		[self addChild:s];
		[sleds addObject:s];
		SKLabelNode *b = [self numeralLabelSize:84 color:EGRGB(255, 230, 120)];
		b.zPosition = 6;
		[self addChild:b];
		[badges addObject:b];
	}
	_sleds = sleds;
	_badges = badges;

	_choices = [NSMutableArray array];
	_choiceLabels = [NSMutableArray array];
	for (int i = 0; i < kMaxChoices; i++) {
		SKSpriteNode *b = [SKSpriteNode spriteNodeWithTexture:[self numberBall]];
		b.hidden = YES;
		b.zPosition = 4;
		[self addChild:b];
		SKLabelNode *l = [self numeralLabelSize:84 color:EGRGB(45, 70, 160)];
		l.hidden = NO;
		l.position = CGPointMake(-4, 2);
		l.zPosition = 1;
		[b addChild:l];
		[_choices addObject:b];
		[_choiceLabels addObject:l];
	}

	_floatLabels = [NSMutableArray array];
	for (int i = 0; i < 3; i++) {
		SKLabelNode *l = [self numeralLabelSize:110 color:EGRGB(255, 230, 120)];
		l.zPosition = EGZEffects - 1;
		[self addChild:l];
		[_floatLabels addObject:l];
	}

	// Warm the textures used later so the first task of each kind doesn't hitch.
	[self mitten];
	[self tree];

	__weak EGSnowScene *ws = self;
	[self after:0.3 run:^{ [ws startRound]; }];
}

- (CGPoint)slotPosition:(int)i {
	int row = i / 10, col = i % 10;
	return CGPointMake(380 + col * 56 + (col >= 5 ? 22 : 0), 716 - row * 58);
}

#pragma mark - Progress and adaptation

- (const EGSnowLevel *)lv {
	return &kLevels[_level - 1];
}

- (void)loadProgress {
	NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
	_level = (int)[d integerForKey:kLevelKey];
	if (_level < 1 || _level > kLevelCount) _level = kStartLevel;
	_history = [([d stringForKey:kHistoryKey] ?: @"") mutableCopy];
}

- (void)saveProgress {
	if (_autoPlay) return; // the soak test must not change Ember's level
	NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
	[d setInteger:_level forKey:kLevelKey];
	[d setObject:[_history copy] forKey:kHistoryKey];
	[d synchronize];
}

static int EGCountChar(NSString *s, unichar c, NSUInteger lastN) {
	int n = 0;
	NSUInteger len = s.length, from = len > lastN ? len - lastN : 0;
	for (NSUInteger i = from; i < len; i++) if ([s characterAtIndex:i] == c) n++;
	return n;
}

// One result per scored task: right on the first try, or not. Step up after consistent
// success (5 in a row, or 5 of the last 6); step down gently after struggles
// (2 misses in a row, or 3 of the last 5). History resets on every change.
- (void)recordResult:(BOOL)ok {
	[_history appendString:ok ? @"1" : @"0"];
	if (_history.length > 8) [_history deleteCharactersInRange:NSMakeRange(0, _history.length - 8)];
	NSUInteger n = _history.length;
	int change = 0;
	if ((n >= 5 && EGCountChar(_history, '1', 5) == 5) || (n >= 6 && EGCountChar(_history, '1', 6) >= 5)) change = 1;
	else if ((n >= 2 && EGCountChar(_history, '0', 2) == 2) || (n >= 5 && EGCountChar(_history, '0', 5) >= 3)) change = -1;
	if (change) {
		int next = MAX(1, MIN(kLevelCount, _level + change));
		if (next != _level) NSLog(@"EGSnow level %d -> %d", _level, next);
		_level = next;
		[_history setString:@""];
	}
	[self saveProgress];
}

#pragma mark - Round flow

- (void)startRound {
	_round++;
	_taskIndex = 0;
	_shownPieces = 0;
	_celebrating = NO;
	// Autoplay uses short rounds so each soak visit also reaches the celebration.
	_tasksThisRound = _autoPlay ? 2 : kTasksPerRound;
	// Open with a counting task (alternating), then the other four in random order.
	EGSnowTask first = (_round % 2) ? EGSnowTaskCount : EGSnowTaskCatch;
	EGSnowTask rest[4];
	int k = 0;
	for (int t = 0; t < EGSnowTaskKinds; t++) if (t != first) rest[k++] = t;
	for (int i = 3; i > 0; i--) {
		int j = (int)arc4random_uniform(i + 1);
		EGSnowTask tmp = rest[i]; rest[i] = rest[j]; rest[j] = tmp;
	}
	_plan[0] = first;
	for (int i = 0; i < 4; i++) _plan[i + 1] = rest[i];
	[self startTask];
}

- (void)startTask {
	[self clearTask];
	_task = _plan[_taskIndex];
	if (_autoPlay) {
		// Walk every (kind, level) pair: 5 kinds x 6 levels, coprime, so 30 tasks cover all.
		_task = gAutoTask % EGSnowTaskKinds;
		_level = 1 + gAutoTask % kLevelCount;
		gAutoTask++;
	}
	_busy = NO;
	_firstTry = YES;
	_hinted = NO;
	_idle = 0;
	_idleStage = 0;
	_counted = 0;
	_selfCount = 0;
	switch (_task) {
		case EGSnowTaskCount: [self setupCount]; break;
		case EGSnowTaskCatch: [self setupCatch]; break;
		case EGSnowTaskHowMany: [self setupHowMany]; break;
		case EGSnowTaskFind: [self setupFind]; break;
		case EGSnowTaskMore: [self setupMore]; break;
		default: break;
	}
	[self sayTask:_prompt after:0.5];
}

- (void)clearTask {
	[_clock removeAllActions];
	for (EGFlake *f in _flakes) [self poolFlake:f];
	for (EGFlake *f in _trayFlakes) [self poolFlake:f];
	[_flakes removeAllObjects];
	[_trayFlakes removeAllObjects];
	for (SKSpriteNode *n in _items) {
		[n removeAllActions];
		n.hidden = YES;
		[_itemPool addObject:n];
	}
	[_items removeAllObjects];
	for (SKSpriteNode *s in _slots) s.hidden = YES;
	for (SKLabelNode *l in _markLabels) { [l removeAllActions]; l.hidden = YES; }
	for (SKSpriteNode *b in _choices) { [b removeAllActions]; b.hidden = YES; }
	for (int i = 0; i < 2; i++) {
		[_sleds[i] removeAllActions];
		_sleds[i].hidden = YES;
		[_badges[i] removeAllActions];
		_badges[i].hidden = YES;
	}
	[self hideGlow];
	[_bigCount removeAllActions];
	_bigCount.hidden = YES;
	_numChoices = 0;
	memset(_itemMark, 0, sizeof(_itemMark));
	memset(_dimmed, 0, sizeof(_dimmed));
}

// Task-scoped delay: dropped if the task ends first.
- (void)at:(NSTimeInterval)delay do:(dispatch_block_t)block {
	[_clock runAction:[SKAction sequence:@[ [SKAction waitForDuration:delay], [SKAction runBlock:block] ]]];
}

- (void)sayTask:(NSString *)voice after:(NSTimeInterval)delay {
	if (!voice) return;
	[self at:delay do:^{ [EGSound say:voice]; }];
}

- (NSString *)numberVoice:(int)n {
	return [NSString stringWithFormat:@"snow_%d", n];
}

// The task is solved. Scored tasks record a first-try result (misses were recorded when
// they happened; tasks finished after an idle hint are not scored).
- (void)succeedScored:(BOOL)scored after:(NSTimeInterval)delay {
	_busy = YES;
	[self hideGlow];
	if (scored && _firstTry && !_hinted) [self recordResult:YES];
	int tasksLeft = _tasksThisRound - _taskIndex;
	int reveal = (int)ceil((double)((int)_pieces.count - _shownPieces) / MAX(1, tasksLeft));
	_taskIndex++;
	__weak EGSnowScene *ws = self;
	[self after:delay run:^{ [ws revealPieces:reveal]; }];
	[self after:delay + 1.4 run:^{
		EGSnowScene *s = ws;
		if (!s) return;
		if (s->_taskIndex >= s->_tasksThisRound) [s celebrate];
		else [s startTask];
	}];
}

- (void)praise {
	NSArray *lines = @[ @"yay", @"great_job", @"wow", @"snow_yes" ];
	[EGSound say:lines[arc4random_uniform((uint32_t)lines.count)]];
}

#pragma mark - Count and Catch

- (EGFlake *)takeFlake {
	EGFlake *f = _flakePool.lastObject;
	if (!f) return nil;
	[_flakePool removeLastObject];
	[f removeAllActions];
	f.hidden = NO;
	f.alpha = 1;
	f.zRotation = 0;
	f.xScale = f.yScale = 1;
	f.falling = NO;
	return f;
}

- (void)poolFlake:(EGFlake *)f {
	[f removeAllActions];
	f.hidden = YES;
	[_flakePool addObject:f];
}

- (void)showSlots:(int)n {
	for (int i = 0; i < kMaxCount; i++) {
		SKSpriteNode *s = _slots[i];
		s.hidden = i >= n;
		if (i < n) {
			s.alpha = 0;
			[s runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.03], [SKAction fadeInWithDuration:0.2] ]]];
		}
	}
}

- (void)setupCount {
	const EGSnowLevel *L = [self lv];
	_target = EGRandInt(L->countLo, L->countHi);
	_prompt = @"snow_count";
	[self showSlots:_target];
	// Hovering flakes, one per random cell of a 6x4 grid over the play area.
	CGPoint cells[24];
	int nc = [self gridCells:cells cols:6 rows:4 rect:CGRectMake(350, 140, 650, 470) count:_target];
	CGFloat size = _target > 14 ? 96 : 110;
	for (int i = 0; i < nc; i++) {
		EGFlake *f = [self takeFlake];
		if (!f) break;
		f.size = CGSizeMake(size, size);
		f.baseSize = size;
		f.baseX = cells[i].x + EGRand(-10, 10);
		f.baseY = cells[i].y + EGRand(-10, 10);
		f.phase = EGRand(0, 6);
		f.position = CGPointMake(f.baseX, f.baseY);
		[f setScale:0.1];
		[f runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.05 * i], [SKAction scaleTo:1 duration:0.25] ]]];
		[_flakes addObject:f];
	}
}

- (void)setupCatch {
	const EGSnowLevel *L = [self lv];
	_target = MAX(3, EGRandInt(L->countLo - 2, L->countHi - 2));
	_prompt = [NSString stringWithFormat:@"snow_catch_%d", _target];
	[self showSlots:_target];
	// The target numeral sits by the tray while she catches.
	_bigCount.text = [NSString stringWithFormat:@"%d", _target];
	_bigCount.hidden = NO;
	[self bounce:_bigCount];
	_spawnTimer = 0.6;
	for (int i = 0; i < 3; i++) [self spawnFallingFlakeAtY:EGRand(380, 600)];
}

- (void)spawnFallingFlakeAtY:(CGFloat)y {
	EGFlake *f = [self takeFlake];
	if (!f) return;
	CGFloat s = EGRand(0.95, 1.15);
	f.size = CGSizeMake(128 * s, 128 * s);
	f.baseSize = 128 * s;
	f.baseX = EGRand(380, 960);
	f.position = CGPointMake(f.baseX, y);
	f.fallSpeed = EGRand(40, 65);
	f.phase = EGRand(0, 6);
	f.falling = YES;
	f.alpha = 0;
	[f runAction:[SKAction fadeInWithDuration:0.4]];
	[_flakes addObject:f];
}

- (int)fallingCount {
	int n = 0;
	for (EGFlake *f in _flakes) if (f.falling) n++;
	return n;
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	if (_task == EGSnowTaskCatch && !_busy && !_celebrating) {
		_spawnTimer -= dt;
		if (_spawnTimer <= 0 && [self fallingCount] < kMaxFalling) {
			[self spawnFallingFlakeAtY:self.size.height + 70];
			_spawnTimer = EGRand(0.8, 1.3);
		}
	}
	for (NSInteger i = (NSInteger)_flakes.count - 1; i >= 0; i--) {
		EGFlake *f = _flakes[i];
		if (f.falling) {
			f.position = CGPointMake(f.baseX + sin(now * 0.9 + f.phase) * 40, f.position.y - f.fallSpeed * dt);
			f.zRotation += dt * 0.5;
			if (f.position.y < 140) {
				// Lands softly in the snow; no fail state.
				[_flakes removeObjectAtIndex:i];
				[self fadeAndPool:f];
			}
		} else {
			f.position = CGPointMake(f.baseX + sin(now * 1.3 + f.phase) * 6, f.baseY + sin(now * 1.1 + f.phase) * 8);
			f.zRotation = sin(now * 0.7 + f.phase) * 0.3;
		}
	}
	if (!_busy && !_celebrating) [self tickIdle:dt];
}

- (void)fadeAndPool:(EGFlake *)f {
	__weak EGSnowScene *ws = self;
	__weak EGFlake *wf = f;
	[f runAction:[SKAction sequence:@[ [SKAction fadeOutWithDuration:0.5], [SKAction runBlock:^{
		EGFlake *sf = wf;
		if (sf) [ws poolFlake:sf];
	}] ]]];
}

- (EGFlake *)flakeAt:(CGPoint)p {
	EGFlake *best = nil;
	CGFloat bestD = CGFLOAT_MAX;
	for (EGFlake *f in _flakes) {
		CGFloat d = EGDist(p, f.position);
		if (d < f.baseSize * 0.5 + 24 && d < bestD) { best = f; bestD = d; }
	}
	return best;
}

// One-to-one: each flake is counted exactly once, flies to its own slot, and its
// number is shown and said.
- (void)countFlake:(EGFlake *)f {
	[_flakes removeObject:f];
	[_trayFlakes addObject:f];
	_counted++;
	int n = _counted;
	[EGSound play:[NSString stringWithFormat:@"snow_n%d", n] volume:0.7];
	[EGSound say:[self numberVoice:n]];
	[self showNumber:n at:f.position];
	[self burstAt:f.position color:EGRGB(200, 230, 255) count:6];
	f.falling = NO;
	[f removeAllActions];
	f.alpha = 1;
	f.zRotation = 0;
	CGFloat scale = 50.0 / f.baseSize;
	SKAction *fly = [SKAction group:@[ [SKAction moveTo:[self slotPosition:n - 1] duration:0.35], [SKAction scaleTo:scale duration:0.35],
		[SKAction rotateByAngle:M_PI duration:0.35] ]];
	fly.timingMode = SKActionTimingEaseInEaseOut;
	[f runAction:[SKAction sequence:@[ fly, [SKAction scaleTo:scale * 1.25 duration:0.08], [SKAction scaleTo:scale duration:0.08] ]]];

	if (_task == EGSnowTaskCount) {
		_bigCount.text = [NSString stringWithFormat:@"%d", n];
		_bigCount.hidden = NO;
		[self bounce:_bigCount];
	}
	if (n == _target) [self finishCounting];
}

// The cardinal label: after the last count, the total is said again as "how many".
- (void)finishCounting {
	_busy = YES;
	int n = _target;
	for (EGFlake *f in [_flakes copy]) {
		if (f.falling) {
			[_flakes removeObject:f];
			[self fadeAndPool:f];
		}
	}
	__weak EGSnowScene *ws = self;
	[self at:0.75 do:^{
		EGSnowScene *s = ws;
		if (!s) return;
		s->_bigCount.text = [NSString stringWithFormat:@"%d", n];
		s->_bigCount.hidden = NO;
		[s->_bigCount runAction:[SKAction sequence:@[ [SKAction scaleTo:1.5 duration:0.2], [SKAction scaleTo:1.0 duration:0.25] ]]];
		[EGSound say:[NSString stringWithFormat:@"snow_flakes_%d", n]];
		[EGSound play:@"sparkle" volume:0.5];
		SKAction *pulse = [SKAction sequence:@[ [SKAction scaleBy:1.3 duration:0.12], [SKAction scaleBy:1 / 1.3 duration:0.12] ]];
		for (EGFlake *f in s->_trayFlakes) [f runAction:pulse];
	}];
	[self succeedScored:NO after:2.2];
}

#pragma mark - How many?

typedef NS_ENUM(int, EGSnowItem) { EGSnowItemPenguin, EGSnowItemMitten, EGSnowItemTree };

// Picks `count` cells of a cols x rows grid over rect, returned in reading order
// (top row first, left to right) so a modeled count sweeps the set systematically.
- (int)gridCells:(CGPoint *)out cols:(int)cols rows:(int)rows rect:(CGRect)r count:(int)count {
	int total = cols * rows;
	count = MIN(count, total);
	int idx[64];
	for (int i = 0; i < total; i++) idx[i] = i;
	for (int i = total - 1; i > 0; i--) {
		int j = (int)arc4random_uniform(i + 1);
		int t = idx[i]; idx[i] = idx[j]; idx[j] = t;
	}
	// Sort the chosen prefix ascending (insertion sort; tiny).
	for (int i = 1; i < count; i++) {
		int v = idx[i], j = i - 1;
		while (j >= 0 && idx[j] > v) { idx[j + 1] = idx[j]; j--; }
		idx[j + 1] = v;
	}
	CGFloat cw = r.size.width / cols, ch = r.size.height / rows;
	for (int i = 0; i < count; i++) {
		int c = idx[i] % cols, row = idx[i] / cols;
		out[i] = CGPointMake(r.origin.x + (c + 0.5) * cw, CGRectGetMaxY(r) - (row + 0.5) * ch);
	}
	return count;
}

- (SKSpriteNode *)takeItem:(EGSnowItem)kind size:(CGFloat)size tint:(UIColor *)tint {
	SKSpriteNode *n = _itemPool.lastObject;
	if (!n) return nil;
	[_itemPool removeLastObject];
	SKTexture *tex = kind == EGSnowItemPenguin ? [self penguin] : kind == EGSnowItemMitten ? [self mitten] : [self tree];
	n.texture = tex;
	n.size = CGSizeMake(size * tex.size.width / tex.size.height, size);
	n.color = tint ?: [UIColor whiteColor];
	n.colorBlendFactor = tint ? 1 : 0;
	n.alpha = 1;
	n.zRotation = 0;
	n.xScale = n.yScale = 1;
	n.hidden = NO;
	[_items addObject:n];
	return n;
}

- (void)popIn:(SKNode *)n delay:(NSTimeInterval)d {
	[n setScale:0.05];
	[n runAction:[SKAction sequence:@[ [SKAction waitForDuration:d], [SKAction scaleTo:1.12 duration:0.16], [SKAction scaleTo:1 duration:0.08] ]]];
}

- (void)setupHowMany {
	const EGSnowLevel *L = [self lv];
	int n = EGRandInt(L->howLo, L->howHi);
	BOOL dice = NO, rows = NO;
	// Some small sets in dice patterns, to practise seeing "how many" without counting.
	if (arc4random_uniform(10) < 3) { n = EGRandInt(2, 5); dice = YES; }
	else if (n >= 6 && arc4random_uniform(10) < 4) rows = YES; // rows of five
	_target = n;
	EGSnowItem kind = (EGSnowItem)arc4random_uniform(3);
	NSArray *names = @[ @"penguins", @"mittens", @"trees" ];
	_prompt = [NSString stringWithFormat:@"snow_howmany_%@", names[kind]];
	UIColor *tint = kind == EGSnowItemMitten ? [self randomMittenColor] : nil;

	CGPoint pos[kMaxCount];
	CGFloat size;
	if (dice) {
		static const CGFloat pat[6][5][2] = {
			{{0, 0}},
			{{-1, 1}, {1, -1}},
			{{-1, 1}, {0, 0}, {1, -1}},
			{{-1, 1}, {1, 1}, {-1, -1}, {1, -1}},
			{{-1, 1}, {1, 1}, {0, 0}, {-1, -1}, {1, -1}},
		};
		size = 110;
		for (int i = 0; i < n; i++) pos[i] = CGPointMake(kPlayCenterX + pat[n - 1][i][0] * 120, 450 + pat[n - 1][i][1] * 110);
	} else if (rows) {
		int nr = (n + 4) / 5;
		size = nr > 3 ? 66 : 80;
		CGFloat step = nr > 3 ? 74 : 92, dx = 96;
		CGFloat top = 450 + (nr - 1) * step / 2;
		for (int i = 0; i < n; i++) pos[i] = CGPointMake(kPlayCenterX + (i % 5 - 2) * dx, top - (i / 5) * step);
	} else {
		size = n > 12 ? 78 : 92;
		if (n > 12) [self gridCells:pos cols:7 rows:3 rect:CGRectMake(350, 280, 650, 340) count:n];
		else [self gridCells:pos cols:5 rows:3 rect:CGRectMake(370, 280, 610, 340) count:n];
		for (int i = 0; i < n; i++) pos[i] = CGPointMake(pos[i].x + EGRand(-12, 12), pos[i].y + EGRand(-10, 10));
	}
	for (int i = 0; i < n; i++) {
		SKSpriteNode *it = [self takeItem:kind size:size tint:tint];
		it.position = pos[i];
		[self popIn:it delay:0.04 * i];
	}

	// Three numeral choices in number-line order.
	int vals[3] = { n, 0, 0 };
	int offs[4] = { -2, -1, 1, 2 };
	if (_level <= 2) { offs[0] = -3; offs[1] = -2; offs[2] = 2; offs[3] = 3; }
	[self fillDistractors:vals have:1 count:3 target:n offsets:offs numOffsets:4 lo:1 hi:20];
	[self layoutChoices:vals count:3 y:150 size:140 spacing:180];
}

- (UIColor *)randomMittenColor {
	NSArray *c = @[ EGRGB(255, 90, 110), EGRGB(90, 170, 255), EGRGB(190, 110, 255), EGRGB(255, 160, 60), EGRGB(80, 200, 130) ];
	return c[arc4random_uniform((uint32_t)c.count)];
}

// vals[0..have-1] are taken (vals[0] is the target); fills up to `count` with distinct numbers
// target+offset in [lo, hi], falling back to the nearest unused numbers.
- (void)fillDistractors:(int *)vals have:(int)have count:(int)count target:(int)target offsets:(const int *)offs numOffsets:(int)no lo:(int)lo hi:(int)hi {
	for (int tries = 0; tries < 40 && have < count; tries++) {
		int v = target + offs[arc4random_uniform(no)];
		if (v < lo || v > hi) continue;
		BOOL dup = NO;
		for (int i = 0; i < have; i++) if (vals[i] == v) dup = YES;
		if (!dup) vals[have++] = v;
	}
	for (int d = 1; have < count && d < 20; d++) {
		for (int s = -1; s <= 1 && have < count; s += 2) {
			int v = target + s * d;
			if (v < 1 || v > 20) continue;
			BOOL dup = NO;
			for (int i = 0; i < have; i++) if (vals[i] == v) dup = YES;
			if (!dup) vals[have++] = v;
		}
	}
}

// Shows numeral snowballs sorted ascending; the one equal to vals[0] is correct.
- (void)layoutChoices:(int *)vals count:(int)count y:(CGFloat)y size:(CGFloat)size spacing:(CGFloat)spacing {
	int target = vals[0];
	int sorted[kMaxChoices];
	for (int i = 0; i < count; i++) sorted[i] = vals[i];
	for (int i = 1; i < count; i++) {
		int v = sorted[i], j = i - 1;
		while (j >= 0 && sorted[j] > v) { sorted[j + 1] = sorted[j]; j--; }
		sorted[j + 1] = v;
	}
	_numChoices = count;
	for (int i = 0; i < count; i++) {
		_choiceValue[i] = sorted[i];
		if (sorted[i] == target) _correct = i;
		SKSpriteNode *b = _choices[i];
		b.size = CGSizeMake(size, size);
		b.position = CGPointMake(kPlayCenterX + (i - (count - 1) / 2.0) * spacing, y);
		b.alpha = 1;
		b.zRotation = 0;
		b.hidden = NO;
		SKLabelNode *l = _choiceLabels[i];
		l.text = [NSString stringWithFormat:@"%d", sorted[i]];
		l.fontSize = size * 0.52;
		[self popIn:b delay:0.3 + 0.1 * i];
	}
}

- (int)choiceAt:(CGPoint)p {
	for (int i = 0; i < _numChoices; i++) {
		SKSpriteNode *b = _choices[i];
		if (EGDist(p, b.position) < b.size.width * 0.5 + 18) return i;
	}
	return -1;
}

- (int)itemAt:(CGPoint)p {
	int best = -1;
	CGFloat bestD = CGFLOAT_MAX;
	for (int i = 0; i < (int)_items.count; i++) {
		SKSpriteNode *it = _items[i];
		CGFloat d = EGDist(p, it.position);
		if (d < MAX(it.size.width, it.size.height) * 0.5 + 10 && d < bestD) { best = i; bestD = d; }
	}
	return best;
}

- (void)markItem:(int)i number:(int)n {
	_itemMark[i] = n;
	SKSpriteNode *it = _items[i];
	SKLabelNode *l = _markLabels[n - 1];
	[l removeAllActions];
	l.text = [NSString stringWithFormat:@"%d", n];
	l.position = CGPointMake(it.position.x, it.position.y + it.size.height * 0.5 + 16);
	l.hidden = NO;
	[l setScale:0.2];
	[l runAction:[SKAction scaleTo:1 duration:0.15]];
	[self bounce:it];
	[EGSound play:[NSString stringWithFormat:@"snow_n%d", n] volume:0.7];
	[EGSound say:[self numberVoice:n]];
}

- (void)clearMarks {
	memset(_itemMark, 0, sizeof(_itemMark));
	for (SKLabelNode *l in _markLabels) l.hidden = YES;
	_selfCount = 0;
}

// Wrong "how many": count the set together, one by one in reading order, then say the
// total and glow the matching numeral.
- (void)hintHowMany {
	_busy = YES;
	[self clearMarks];
	[self sayTask:@"snow_lets_count" after:0.5];
	int n = (int)_items.count;
	NSTimeInterval step = n > 12 ? 0.48 : 0.6, t0 = 1.9;
	__weak EGSnowScene *ws = self;
	for (int i = 0; i < n; i++) {
		[self at:t0 + i * step do:^{ [ws markItem:i number:i + 1]; }];
	}
	[self at:t0 + n * step + 0.3 do:^{
		EGSnowScene *s = ws;
		if (!s) return;
		[EGSound say:[s numberVoice:s->_target]];
		[s glowChoice:s->_correct];
		[s dimAllChoicesExcept:s->_correct];
		s->_busy = NO;
	}];
}

#pragma mark - Find the number

- (void)setupFind {
	const EGSnowLevel *L = [self lv];
	int t = EGRandInt(L->findLo, L->findHi);
	_target = t;
	_prompt = [NSString stringWithFormat:@"snow_find_%d", t];
	int vals[kMaxChoices] = { t, 0, 0, 0 };
	int have = 1, k = L->findChoices;
	if (L->findTeen && arc4random_uniform(2)) {
		int pair = t > 10 ? t - 10 : t + 10; // 14 vs 4, 6 vs 16
		if (pair >= 1 && pair <= 20 && pair != t) vals[have++] = pair;
	}
	for (int tries = 0; tries < 100 && have < k; tries++) {
		int v = L->findNear ? t + EGRandInt(-L->findNear, L->findNear) : EGRandInt(L->findLo, L->findHi);
		if (v < 1 || v > 20 || v == t) continue;
		if (!L->findNear && abs(v - t) < 2) continue; // early levels: clearly different numerals
		BOOL dup = NO;
		for (int i = 0; i < have; i++) if (vals[i] == v) dup = YES;
		if (!dup) vals[have++] = v;
	}
	int offs[2] = { -1, 1 };
	[self fillDistractors:vals have:have count:k target:t offsets:offs numOffsets:2 lo:1 hi:20];
	[self layoutChoices:vals count:k y:400 size:170 spacing:k > 3 ? 165 : 200];
}

#pragma mark - More or fewer

- (void)setupMore {
	const EGSnowLevel *L = [self lv];
	int big = EGRandInt(MAX(2, L->moreMax / 2), L->moreMax);
	int hi = MIN((int)floor(big * L->moreRatio), big - 1);
	int lo = MAX(1, (int)ceil(big * (L->moreRatio - 0.25)));
	if (lo > hi) lo = hi;
	int small = EGRandInt(lo, hi);
	int bigSide = (int)arc4random_uniform(2);
	BOOL fewer = L->fewer && arc4random_uniform(10) < 3;
	_groupSize[bigSide] = big;
	_groupSize[1 - bigSide] = small;
	_correct = fewer ? 1 - bigSide : bigSide;
	_target = _groupSize[_correct];
	_prompt = fewer ? @"snow_fewer" : @"snow_more";
	_numChoices = 0; // sleds are hit-tested separately

	// Same penguin size and spacing on both sleds, rows of five.
	BOOL compact = big > 10;
	CGFloat size = compact ? 50 : 62, dx = compact ? 48 : 56, dy = compact ? 54 : 68;
	_penguinSize = size;
	_penguinRowStep = dy;
	for (int g = 0; g < 2; g++) {
		SKSpriteNode *sled = _sleds[g];
		sled.position = CGPointMake(g == 0 ? 510 : 840, 270);
		sled.hidden = NO;
		sled.alpha = 1;
		sled.zRotation = 0;
		[self popIn:sled delay:0.1 * g];
		for (int i = 0; i < _groupSize[g]; i++) {
			SKSpriteNode *p = [self takeItem:EGSnowItemPenguin size:size tint:nil];
			p.position = CGPointMake(sled.position.x - 14 + (i % 5 - 2) * dx, 300 + size * 0.5 + (i / 5) * dy);
			[self popIn:p delay:0.25 + 0.03 * i + 0.1 * g];
		}
	}
	[EGSound play:@"snow_jingle" volume:0.5];
}

- (int)sledAt:(CGPoint)p {
	for (int g = 0; g < 2; g++) {
		SKSpriteNode *s = _sleds[g];
		if (s.hidden) continue;
		if (fabs(p.x - s.position.x) < 160 && p.y > s.position.y - 60 && p.y < s.position.y + 300) return g;
	}
	return -1;
}

- (CGPoint)sledCenter:(int)g {
	return CGPointMake(_sleds[g].position.x, _sleds[g].position.y + 110);
}

- (void)jiggleSled:(int)g {
	[self wiggle:_sleds[g]];
	int start = g == 0 ? 0 : _groupSize[0];
	for (int i = start; i < start + _groupSize[g] && i < (int)_items.count; i++) [self bounce:_items[i]];
}

// Wrong sled: show and say how many are on each sled, then point out the answer.
- (void)hintMore {
	_busy = YES;
	__weak EGSnowScene *ws = self;
	for (int g = 0; g < 2; g++) {
		[self at:0.6 + g * 1.0 do:^{
			EGSnowScene *s = ws;
			if (!s) return;
			SKLabelNode *b = s->_badges[g];
			b.text = [NSString stringWithFormat:@"%d", s->_groupSize[g]];
			int rows = MAX(1, (s->_groupSize[g] + 4) / 5);
			CGFloat top = 300 + s->_penguinSize * 0.5 + (rows - 1) * s->_penguinRowStep;
			b.position = CGPointMake(s->_sleds[g].position.x - 14, top + s->_penguinSize * 0.5 + 44);
			b.hidden = NO;
			[s popIn:b delay:0];
			[s jiggleSled:g];
			[EGSound say:[s numberVoice:s->_groupSize[g]]];
		}];
	}
	[self at:2.8 do:^{
		EGSnowScene *s = ws;
		if (!s) return;
		[EGSound say:[s->_prompt isEqualToString:@"snow_fewer"] ? @"snow_this_fewer" : @"snow_this_more"];
		[s glowAt:[s sledCenter:s->_correct] size:CGSizeMake(360, 330)];
		s->_sleds[1 - s->_correct].alpha = 0.5;
		s->_busy = NO;
	}];
}

#pragma mark - Hints and feedback

- (void)glowAt:(CGPoint)p size:(CGSize)size {
	[_glow removeAllActions];
	_glow.position = p;
	_glow.size = size;
	_glow.hidden = NO;
	_glow.alpha = 0.0;
	[_glow setScale:1];
	[_glow runAction:[SKAction fadeAlphaTo:0.6 duration:0.3]];
	[_glow runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction scaleTo:1.12 duration:0.5], [SKAction scaleTo:0.96 duration:0.5] ]]]];
}

- (void)glowChoice:(int)i {
	SKSpriteNode *b = _choices[i];
	[self glowAt:b.position size:CGSizeMake(b.size.width * 1.45, b.size.height * 1.45)];
	[self bounce:b];
}

- (void)hideGlow {
	[_glow removeAllActions];
	_glow.hidden = YES;
}

- (void)dimChoice:(int)i {
	_dimmed[i] = YES;
	[_choices[i] runAction:[SKAction fadeAlphaTo:0.35 duration:0.3]];
}

- (void)dimAllChoicesExcept:(int)keep {
	for (int i = 0; i < _numChoices; i++) if (i != keep && !_dimmed[i]) [self dimChoice:i];
}

- (void)missed {
	[EGSound play:@"snow_hint" volume:0.6];
	if (_firstTry) {
		_firstTry = NO;
		if (!_hinted) [self recordResult:NO];
	}
}

- (void)tickIdle:(CGFloat)dt {
	_idle += dt;
	if (_idle < 10 || _idleStage >= 3) return;
	_idle = 0;
	_idleStage++;
	[EGSound say:_prompt];
	if (_task == EGSnowTaskCount || _task == EGSnowTaskCatch) {
		EGFlake *f = _flakes.firstObject;
		if (f) [self bounce:f];
		return;
	}
	if (_idleStage >= 2 && !_hinted) {
		// Still stuck: show the answer. Not scored either way.
		_hinted = YES;
		if (_task == EGSnowTaskMore) [self glowAt:[self sledCenter:_correct] size:CGSizeMake(360, 330)];
		else [self glowChoice:_correct];
	}
}

- (void)showNumber:(int)n at:(CGPoint)p {
	SKLabelNode *l = _floatLabels[_nextFloat];
	_nextFloat = (_nextFloat + 1) % (int)_floatLabels.count;
	[l removeAllActions];
	l.text = [NSString stringWithFormat:@"%d", n];
	l.position = CGPointMake(MIN(MAX(p.x, 120), self.size.width - 120), MIN(MAX(p.y, 220), self.size.height - 200));
	l.alpha = 1;
	l.hidden = NO;
	[l setScale:0.3];
	[l runAction:[SKAction sequence:@[
		[SKAction scaleTo:1.2 duration:0.15], [SKAction scaleTo:1.0 duration:0.1],
		[SKAction group:@[ [SKAction moveByX:0 y:60 duration:0.8], [SKAction sequence:@[ [SKAction waitForDuration:0.4], [SKAction fadeOutWithDuration:0.4] ]] ]],
		[SKAction hide] ]]];
}

- (void)rightChoice:(int)i {
	SKSpriteNode *b = _choices[i];
	[EGSound play:@"snow_ding"];
	[self bounce:b];
	[self burstAt:b.position color:EGRGB(255, 235, 140) count:10];
	[EGSound say:[self numberVoice:_choiceValue[i]]];
	[self dimAllChoicesExcept:i];
	__weak EGSnowScene *ws = self;
	if (_task == EGSnowTaskHowMany) for (SKSpriteNode *it in _items) [self bounce:it];
	[self at:0.9 do:^{ [ws praise]; }];
	[self succeedScored:YES after:1.2];
}

#pragma mark - Touch

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	_idle = 0;
	if (_shownPieces > 0 && p.x > 80 && p.x < 300 && p.y > 40 && p.y < 480) {
		[EGSound play:@"giggle"];
		[self wiggle:_snowman];
		[self burstAt:p color:EGRGB(180, 220, 255) count:6];
		return YES;
	}
	if (_celebrating || _busy) return NO;
	switch (_task) {
		case EGSnowTaskCount:
		case EGSnowTaskCatch: {
			EGFlake *f = [self flakeAt:p];
			if (!f) return NO;
			[self countFlake:f];
			return YES;
		}
		case EGSnowTaskHowMany: {
			int c = [self choiceAt:p];
			if (c >= 0) { [self tapChoice:c]; return YES; }
			int it = [self itemAt:p];
			if (it < 0) return NO;
			if (_itemMark[it]) [self bounce:_items[it]];
			else if (_selfCount < kMaxCount) [self markItem:it number:++_selfCount];
			return YES;
		}
		case EGSnowTaskFind: {
			int c = [self choiceAt:p];
			if (c < 0) return NO;
			[self tapChoice:c];
			return YES;
		}
		case EGSnowTaskMore: {
			int g = [self sledAt:p];
			if (g < 0) return NO;
			[self tapSled:g];
			return YES;
		}
		default: return NO;
	}
}

- (void)tapChoice:(int)c {
	if (c == _correct) {
		[self rightChoice:c];
		return;
	}
	[self wiggle:_choices[c]];
	if (_dimmed[c]) {
		// Already ruled out: just repeat the question and point at the answer.
		[EGSound say:_prompt];
		[self glowChoice:_correct];
		return;
	}
	[self missed];
	[self dimChoice:c];
	if (_task == EGSnowTaskHowMany) {
		[self hintHowMany];
	} else {
		// Name the numeral she tapped, then ask again with the answer glowing.
		_busy = YES;
		[EGSound say:[self numberVoice:_choiceValue[c]]];
		__weak EGSnowScene *ws = self;
		[self at:1.3 do:^{
			EGSnowScene *s = ws;
			if (!s) return;
			[EGSound say:s->_prompt];
			[s glowChoice:s->_correct];
			s->_busy = NO;
		}];
	}
}

- (void)tapSled:(int)g {
	if (g == _correct) {
		[EGSound play:@"snow_jingle"];
		[EGSound play:@"snow_ding" volume:0.7];
		[self jiggleSled:g];
		[self burstAt:[self sledCenter:g] color:EGRGB(255, 235, 140) count:12];
		[EGSound say:[_prompt isEqualToString:@"snow_fewer"] ? @"snow_this_fewer" : @"snow_this_more"];
		__weak EGSnowScene *ws = self;
		[self at:1.3 do:^{ [ws praise]; }];
		// The sled glides off with its penguins.
		SKAction *glide = [SKAction moveByX:40 y:0 duration:0.5];
		glide.timingMode = SKActionTimingEaseInEaseOut;
		[_sleds[g] runAction:glide];
		int start = g == 0 ? 0 : _groupSize[0];
		for (int i = start; i < start + _groupSize[g] && i < (int)_items.count; i++) [_items[i] runAction:glide];
		[self succeedScored:YES after:1.6];
		return;
	}
	[self jiggleSled:g];
	if (!_firstTry) {
		[EGSound say:_prompt];
		[self glowAt:[self sledCenter:_correct] size:CGSizeMake(360, 330)];
		return;
	}
	[self missed];
	[self hintMore];
}

#pragma mark - Snowman

- (void)revealPieces:(int)count {
	for (int k = 0; k < count && _shownPieces < (int)_pieces.count; k++) {
		SKSpriteNode *piece = _pieces[_shownPieces++];
		CGFloat sx = piece.xScale < 0 ? -1 : 1;
		piece.hidden = NO;
		piece.alpha = 0;
		piece.xScale = sx * 0.2;
		piece.yScale = 0.2;
		SKAction *grow = [SKAction group:@[ [SKAction fadeInWithDuration:0.15],
			[SKAction sequence:@[ [SKAction group:@[ [SKAction scaleXTo:sx * 1.2 duration:0.18], [SKAction scaleYTo:1.2 duration:0.18] ]],
				[SKAction group:@[ [SKAction scaleXTo:sx duration:0.12], [SKAction scaleYTo:1.0 duration:0.12] ]] ]] ]];
		[piece runAction:[SKAction sequence:@[ [SKAction waitForDuration:k * 0.3], grow ]]];
		[self burstAt:[self convertPoint:piece.position fromNode:_snowman] color:[UIColor whiteColor] count:5];
	}
	[EGSound play:@"pop"];
}

- (void)celebrate {
	[self clearTask];
	_celebrating = YES;
	if (_shownPieces < (int)_pieces.count) [self revealPieces:(int)_pieces.count - _shownPieces];
	if (!_autoPlay) {
		NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
		[d setInteger:[d integerForKey:kRoundsKey] + 1 forKey:kRoundsKey];
	}
	[EGSound say:@"snowman"];
	[self confetti];
	SKAction *hop = [SKAction sequence:@[ [SKAction moveByX:0 y:50 duration:0.22], [SKAction moveByX:0 y:-50 duration:0.22] ]];
	hop.timingMode = SKActionTimingEaseOut;
	[_snowman runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.4], [SKAction repeatAction:hop count:4] ]]];
	SKSpriteNode *armL = _pieces[7], *armR = _pieces[8];
	SKAction *waveR = [SKAction repeatAction:[SKAction sequence:@[ [SKAction rotateToAngle:1.0 duration:0.2], [SKAction rotateToAngle:0.2 duration:0.2] ]] count:5];
	SKAction *waveL = [SKAction repeatAction:[SKAction sequence:@[ [SKAction rotateToAngle:-1.0 duration:0.2], [SKAction rotateToAngle:-0.2 duration:0.2] ]] count:5];
	[armL runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.4], waveL ]]];
	[armR runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.4], waveR ]]];
	SKSpriteNode *tiara = _pieces[9];
	[tiara runAction:[SKAction repeatAction:[SKAction sequence:@[ [SKAction colorizeWithColor:EGRGB(255, 240, 120) colorBlendFactor:0.6 duration:0.2],
		[SKAction colorizeWithColorBlendFactor:0 duration:0.2] ]] count:5]];
	__weak EGSnowScene *ws = self;
	[self after:4.4 run:^{ [ws resetSnowman]; }];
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
	__weak EGSnowScene *ws = self;
	[self after:0.5 run:^{ [ws finishReset]; }];
}

- (void)finishReset {
	_shownPieces = 0;
	[_pieces[7] setZRotation:-0.5];
	[_pieces[8] setZRotation:0.5];
	[self startRound];
}

#pragma mark - Autoplay

// Plays like a child: counts flakes (sometimes tapping empty snow), counts items before
// answering, and answers wrong about a third of the time so every hint path runs.
- (void)autoPlayStep {
	if (_celebrating || _busy) {
		if (arc4random_uniform(4) == 0) [self simulateTapAt:CGPointMake(190, 250)];
		return;
	}
	switch (_task) {
		case EGSnowTaskCount:
		case EGSnowTaskCatch: {
			EGFlake *low = nil;
			for (EGFlake *f in _flakes) if (!low || f.position.y < low.position.y) low = f;
			if (!low || arc4random_uniform(8) == 0) [self simulateTapAt:CGPointMake(EGRand(400, 950), EGRand(160, 560))];
			else [self simulateTapAt:low.position];
			break;
		}
		case EGSnowTaskHowMany: {
			if (arc4random_uniform(3) == 0) {
				for (int i = 0; i < (int)_items.count; i++) {
					if (!_itemMark[i]) { [self simulateTapAt:_items[i].position]; return; }
				}
			}
			[self autoAnswer];
			break;
		}
		case EGSnowTaskFind: [self autoAnswer]; break;
		case EGSnowTaskMore: {
			int g = (_firstTry && arc4random_uniform(3) == 0) ? 1 - _correct : _correct;
			[self simulateTapAt:[self sledCenter:g]];
			break;
		}
		default: break;
	}
}

- (void)autoAnswer {
	if (_numChoices == 0) return;
	int pick = _correct;
	if (arc4random_uniform(3) == 0) {
		int wrong = (_correct + 1 + (int)arc4random_uniform((uint32_t)_numChoices - 1)) % _numChoices;
		pick = wrong; // may be an already-dimmed one: exercises that path too
	}
	[self simulateTapAt:_choices[pick].position];
}

@end

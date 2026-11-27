#import "EGSnowScene.h"
#import "EGSkill.h"
#import "EGSnowTrace.h"

// Snowflake Count: a number-sense game. Each round is five short tasks: a counting task
// (count the snowflakes, or catch N), then write a number (tracing), which sled has
// more/fewer, how many?, and find the number, in random order. Each finished task builds
// part of the snowman; the finished snowman dances. Difficulty adapts per skill through
// EGSkill (see docs/design/snow.md).

typedef NS_ENUM(int, EGSnowTask) {
	EGSnowTaskCount,   // tap every snowflake; each one flies to the tray and is counted aloud
	EGSnowTaskCatch,   // "Can you catch seven snowflakes?" with falling flakes and seven empty slots
	EGSnowTaskHowMany, // a set of penguins/mittens/trees; tap the numeral that says how many
	EGSnowTaskFind,    // "Where is number fourteen?" among numeral snowballs
	EGSnowTaskCompare, // two sleds of penguins; tap the one with more, or the one with fewer
	EGSnowTaskTrace,   // write a numeral with a finger, following a snowflake along the path
	EGSnowTaskKinds
};

// How a Compare task runs.
typedef NS_ENUM(int, EGCompareMode) {
	EGCompareMore,   // "Which sled has more penguins?"
	EGCompareFewer,  // "Which sled has fewer penguins?"
	EGCompareIntro,  // more; the game then shows "this one has fewer"; then a fresh fewer question
};

// Old saved tier (1..6) from before EGSkill; read once to seed the new skills.
static NSString *const kOldLevelKey = @"eg.snow.level";
static NSString *const kRoundsKey = @"eg.snow.rounds";

static const int kTasksPerRound = 5;
static const int kMaxCount = 20;
static const int kFlakePool = 28;
static const int kItemPool = 40;
static const int kMaxChoices = 4;
static const int kMaxFalling = 6;
static const CGPoint kSnowmanBase = {190, 40};
static const CGFloat kPlayCenterX = 675;

// Tracing layout and pools. Single digits are 440 pt tall; two-digit numbers are drawn at
// 85% of that, side by side.
static const CGFloat kTraceScale = 4.4;
static const CGFloat kTraceTwoDigit = 0.85;
static const CGFloat kTraceStep = 3;      // path point spacing, pt
static const CGFloat kTracePad = 50;      // ghost texture margin around the 60x100 box
static const int kTracePoints = 1400;
static const int kBeadPool = 200;
static const CGFloat kDemoSpeed = 330;    // pt/s for the demo snowflake
static const CGFloat kAutoTraceSpeed = 480;

static int gAutoTask; // autoplay: walks every task kind across visits, sweeping difficulty

static int EGRandInt(int lo, int hi) {
	return hi <= lo ? lo : lo + (int)arc4random_uniform((uint32_t)(hi - lo + 1));
}

static inline CGFloat EGLerp(CGFloat a, CGFloat b, CGFloat u) {
	return a + (b - a) * u;
}

// Rounds up with probability equal to the fraction, so a level between two integers mixes
// them in proportion (4.3 gives 4 seven times in ten and 5 three times). Difficulty then
// moves smoothly with the continuous skill level instead of in big tiers.
static int EGStoch(CGFloat x) {
	int f = (int)floor(x);
	return f + (EGRand(0, 1) < x - f ? 1 : 0);
}

@interface EGFlake : SKSpriteNode
@property (nonatomic) CGFloat fallSpeed, phase, baseX, baseY, baseSize; // baseSize: width at scale 1
@property (nonatomic) BOOL falling;
@end
@implementation EGFlake
@end

@implementation EGSnowScene {
	// Skills (EGSkill persists them; autoplay never saves).
	EGSkill *_skCount, *_skHowMany, *_skNumerals, *_skMore, *_skFewer, *_skTrace;
	EGSkill *_skill;   // the skill the open trial is scored against (nil: none)
	BOOL _recorded;    // the open trial has been recorded
	CGFloat _u;        // the open trial's difficulty, 0..1 across its skill's range
	CGFloat _idleDelay; // seconds of inactivity before a reminder (longer at higher levels)
	BOOL _autoPlay;
	BOOL _nextFewer;   // Compare alternates more and fewer questions
	int _lastTraced;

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
	EGCompareMode _compareMode;
	BOOL _askFewer;    // the open Compare question is "fewer"
	NSTimeInterval _spawnTimer;

	// Tracing: the numeral's strokes as evenly spaced points (scene space), the follower's
	// progress, and which beads (the coloured snow trail) are showing.
	EGTPt _tp[kTracePoints];
	int _tpCount, _tStart[EGT_MAX_STROKES + 1], _tStrokes;
	int _tStroke, _tCur;           // current stroke; follower's point index
	int _beadPt[kBeadPool], _beadCount, _beadShown, _demoShown;
	CGFloat _traceTol;
	BOOL _turn;                    // her turn to trace (demo finished)
	BOOL _demo, _demoAll;          // demo running; demo covers all strokes (else only the current one)
	int _demoStroke;
	CGFloat _demoPos, _demoPause;  // demo progress (points into the stroke) and pause between strokes
	BOOL _autoTrace;               // stuck too long: the follower finishes the numeral itself
	CGPoint _lastFinger;
	__unsafe_unretained UITouch *_traceTouch; // compared by identity only, never messaged
	BOOL _fingerDown, _nudged;
	int _traceTurns;               // traces this visit, for the longer "your turn" line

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
	SKSpriteNode *_compareSign; // shows which question is open: a heap (more) or two (fewer)
	SKNode *_traceLayer;
	SKSpriteNode *_ghost[2], *_follower, *_startDot;
	NSMutableArray<SKSpriteNode *> *_beads;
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

// The numeral to trace: a wide pale band (the numeral's shape), a dotted centre line,
// arrows showing which way to go, and a green start dot on each stroke. One texture per
// digit, drawn at the single-digit scale (two-digit numbers scale the sprite down).
- (SKTexture *)ghostForDigit:(int)digit {
	CGFloat s = kTraceScale, w = EGT_BOX_W * s + 2 * kTracePad, h = EGT_BOX_H * s + 2 * kTracePad;
	NSString *key = [NSString stringWithFormat:@"snow_ghost_%d", digit];
	return [EGArt textureNamed:key size:CGSizeMake(w, h) draw:^(CGContextRef ctx, CGSize size) {
		EGTPt pts[kTracePoints];
		int n = 0, ns = 0, starts[EGT_MAX_STROKES + 1];
		// Built y-up with the box's top at h - pad, then flipped to the y-down context.
		egt_build_digit(digit, kTracePad, h - kTracePad, s, 2, pts, &n, kTracePoints, starts, &ns);
		starts[ns] = n;
		for (int i = 0; i < n; i++) pts[i].y = h - pts[i].y;
		CGMutablePathRef path = CGPathCreateMutable();
		for (int k = 0; k < ns; k++) {
			CGPathMoveToPoint(path, NULL, pts[starts[k]].x, pts[starts[k]].y);
			for (int i = starts[k] + 1; i < starts[k + 1]; i++) CGPathAddLineToPoint(path, NULL, pts[i].x, pts[i].y);
		}
		CGContextSetLineCap(ctx, kCGLineCapRound);
		CGContextSetLineJoin(ctx, kCGLineJoinRound);
		CGContextAddPath(ctx, path);
		CGContextSetLineWidth(ctx, 74);
		CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithRed:0.85 green:0.92 blue:1 alpha:0.28].CGColor);
		CGContextStrokePath(ctx);
		CGContextAddPath(ctx, path);
		CGContextSetLineWidth(ctx, 7);
		CGFloat dash[2] = { 0.01, 17 };
		CGContextSetLineDash(ctx, 0, dash, 2);
		CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:1 alpha:0.9].CGColor);
		CGContextStrokePath(ctx);
		CGContextSetLineDash(ctx, 0, NULL, 0);
		CGPathRelease(path);
		// Arrows every 120 pt along each stroke (point spacing is 2 pt).
		CGContextSetLineWidth(ctx, 6);
		CGContextSetStrokeColorWithColor(ctx, EGRGB(70, 120, 225).CGColor);
		for (int k = 0; k < ns; k++) {
			int a = starts[k], b = starts[k + 1] - 1;
			for (int i = a + 45; i < b - 20; i += 60) {
				EGTPt p0 = pts[i - 4], p1 = pts[i + 4], c = pts[i];
				CGFloat tx = p1.x - p0.x, ty = p1.y - p0.y, tl = hypot(tx, ty);
				if (tl < 0.01) continue;
				tx /= tl; ty /= tl;
				CGContextMoveToPoint(ctx, c.x - tx * 9 - ty * 11, c.y - ty * 9 + tx * 11);
				CGContextAddLineToPoint(ctx, c.x + tx * 7, c.y + ty * 7);
				CGContextAddLineToPoint(ctx, c.x - tx * 9 + ty * 11, c.y - ty * 9 - tx * 11);
				CGContextStrokePath(ctx);
			}
		}
		for (int k = ns - 1; k >= 0; k--) {
			EGTPt p = pts[starts[k]];
			[EGArt fillEllipse:CGRectMake(p.x - 20, p.y - 20, 40, 40) color:EGRGB(80, 200, 115)];
			[EGArt fillEllipse:CGRectMake(p.x - 8, p.y - 8, 16, 16) color:[UIColor whiteColor]];
		}
	}];
}

// One blob of the snow trail; tinted per stroke.
- (SKTexture *)beadTexture {
	return [EGArt textureNamed:@"snow_bead" size:CGSizeMake(56, 56) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(3, 3, 50, 50) color:[UIColor colorWithWhite:0.86 alpha:1]];
		[EGArt fillEllipse:CGRectMake(5, 4, 44, 44) color:[UIColor whiteColor]];
	}];
}

// The Compare sign: same-size snowballs, many for "more" (orange frame) and two for
// "fewer" (purple frame), so the picture is about how many, never about size.
- (SKTexture *)compareSignFewer:(BOOL)fewer {
	return [EGArt textureNamed:fewer ? @"snow_sign_fewer" : @"snow_sign_more" size:CGSizeMake(190, 120) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(5, 5, 180, 110) cornerRadius:24];
		[[UIColor colorWithWhite:1 alpha:0.9] setFill];
		[card fill];
		card.lineWidth = 8;
		[(fewer ? EGRGB(160, 115, 255) : EGRGB(255, 165, 50)) setStroke];
		[card stroke];
		static const CGFloat more[6][2] = { {55, 82}, {95, 82}, {135, 82}, {75, 48}, {115, 48}, {95, 16} };
		static const CGFloat two[2][2] = { {72, 62}, {118, 62} };
		int n = fewer ? 2 : 6;
		for (int i = 0; i < n; i++) {
			CGFloat x = fewer ? two[i][0] : more[i][0], y = fewer ? two[i][1] : more[i][1];
			if (!fewer) y += 8;
			[EGArt fillEllipse:CGRectMake(x - 17, y - 17, 34, 34) color:EGRGB(90, 130, 220)];
			[EGArt fillEllipse:CGRectMake(x - 14, y - 15, 28, 28) color:EGRGB(225, 236, 255)];
		}
	}];
}

- (void)showCompareSign {
	_compareSign.texture = [self compareSignFewer:_askFewer];
	_compareSign.hidden = NO;
	[self popIn:_compareSign delay:0.4];
}

- (SKTexture *)startDotTexture {
	return [EGArt textureNamed:@"snow_startdot" size:CGSizeMake(76, 76) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(4, 4, 68, 68) color:[UIColor whiteColor]];
		[EGArt fillEllipse:CGRectMake(10, 10, 56, 56) color:EGRGB(70, 200, 110)];
		[EGArt fillEllipse:CGRectMake(28, 28, 20, 20) color:[UIColor whiteColor]];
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
	[self loadSkills];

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
	_compareSign = [SKSpriteNode spriteNodeWithTexture:[self compareSignFewer:NO]];
	_compareSign.position = CGPointMake(kPlayCenterX, 690);
	_compareSign.zPosition = 6;
	_compareSign.hidden = YES;
	[self addChild:_compareSign];
	[self compareSignFewer:YES];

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

	// Tracing: the ghost numerals, the snow trail (a fixed pool of beads that all share one
	// texture, so they draw in one batch and nothing is allocated while she traces), the
	// pulsing start dot and the follower snowflake.
	_traceLayer = [SKNode node];
	_traceLayer.zPosition = 3;
	_traceLayer.hidden = YES;
	[self addChild:_traceLayer];
	for (int i = 0; i < 2; i++) {
		_ghost[i] = [SKSpriteNode spriteNodeWithTexture:[self ghostForDigit:1]];
		_ghost[i].anchorPoint = CGPointZero;
		_ghost[i].hidden = YES;
		[_traceLayer addChild:_ghost[i]];
	}
	_beads = [NSMutableArray array];
	SKTexture *bead = [self beadTexture];
	for (int i = 0; i < kBeadPool; i++) {
		SKSpriteNode *b = [SKSpriteNode spriteNodeWithTexture:bead];
		b.colorBlendFactor = 0.6;
		b.zPosition = 1;
		b.hidden = YES;
		[_traceLayer addChild:b];
		[_beads addObject:b];
	}
	_startDot = [SKSpriteNode spriteNodeWithTexture:[self startDotTexture]];
	_startDot.zPosition = 2;
	_startDot.hidden = YES;
	[_traceLayer addChild:_startDot];
	_follower = [SKSpriteNode spriteNodeWithTexture:[EGArt snowflake]];
	_follower.size = CGSizeMake(104, 104);
	_follower.zPosition = 3;
	SKSpriteNode *halo = [SKSpriteNode spriteNodeWithTexture:[EGArt dot]];
	halo.size = CGSizeMake(130, 130);
	halo.color = EGRGB(255, 240, 150);
	halo.colorBlendFactor = 1;
	halo.alpha = 0.55;
	halo.zPosition = -1;
	[_follower addChild:halo];
	_follower.hidden = YES;
	[_traceLayer addChild:_follower];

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

#pragma mark - Skills

// Every skill runs on 1..10 (tracing 1..12) and each task maps the continuous level to
// its parameters with EGLerp/EGStoch, so one small step makes a small change.
- (void)loadSkills {
	_skCount = [EGSkill named:@"snow.count" min:1 max:10 start:3];
	_skHowMany = [EGSkill named:@"snow.howmany" min:1 max:10 start:3];
	_skNumerals = [EGSkill named:@"snow.numerals" min:1 max:10 start:3];
	_skMore = [EGSkill named:@"snow.compare" min:1 max:10 start:3];
	_skFewer = [EGSkill named:@"snow.fewer" min:1 max:10 start:1];
	_skTrace = [EGSkill named:@"snow.trace" min:1 max:12 start:2];
	_nextFewer = YES; // each visit's first plain Compare question is "fewer"
	// One-time migration: the old game had one level, 1..6, for everything. Map it onto
	// 1..10 for the skills it covered. Fewer and tracing are new to her, so they start low.
	// (Old tier 2, the old default, lands on 2.8.)
	for (EGSkill *sk in @[ _skCount, _skHowMany, _skNumerals, _skMore ]) {
		if (!sk.isNew) continue;
		NSInteger old = [[NSUserDefaults standardUserDefaults] integerForKey:kOldLevelKey];
		if (old >= 1 && old <= 6) [sk seedLevel:1 + (old - 1) * 1.8];
	}
}

// Call once before building each scored trial: picks its difficulty (0..1 across the
// skill's range). Autoplay can't move a skill, so it sweeps the range itself.
- (CGFloat)beginTrial:(EGSkill *)skill {
	_skill = skill;
	_recorded = NO;
	CGFloat level = [skill trialLevel];
	CGFloat u = (level - skill.minLevel) / MAX(1, skill.maxLevel - skill.minLevel);
	if (_autoPlay) u = fmod(gAutoTask * 0.382 + 0.1, 1.0);
	_u = MAX(0, MIN(1, u));
	_idleDelay = EGLerp(8, 12, _u);
	return _u;
}

// Exactly once per trial: Solo, Hinted (after a wrong try or a hint) or Missed (the answer
// had to be shown).
- (void)recordOutcome:(EGOutcome)outcome {
	if (!_skill || _recorded) return;
	_recorded = YES;
	[_skill record:outcome];
}

- (EGOutcome)earnedOutcome {
	return (_firstTry && !_hinted) ? EGOutcomeSolo : EGOutcomeHinted;
}

#pragma mark - Round flow

- (void)startRound {
	_round++;
	_taskIndex = 0;
	_shownPieces = 0;
	_celebrating = NO;
	// Autoplay uses short rounds so each soak visit also reaches the celebration.
	_tasksThisRound = _autoPlay ? 2 : kTasksPerRound;
	// Open with a counting task (Count and Catch take turns), then tracing, comparing,
	// how many? and find the number in random order: every round writes a number and
	// compares sleds.
	EGSnowTask first = (_round % 2) ? EGSnowTaskCount : EGSnowTaskCatch;
	EGSnowTask rest[4] = { EGSnowTaskTrace, EGSnowTaskCompare, EGSnowTaskHowMany, EGSnowTaskFind };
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
		// Walk every kind in turn; beginTrial sweeps the difficulty with the same counter.
		_task = gAutoTask % EGSnowTaskKinds;
		gAutoTask++;
	}
	_busy = NO;
	_skill = nil;
	[self resetTrialState];
	_counted = 0;
	_selfCount = 0;
	switch (_task) {
		case EGSnowTaskCount: [self setupCount]; break;
		case EGSnowTaskCatch: [self setupCatch]; break;
		case EGSnowTaskHowMany: [self setupHowMany]; break;
		case EGSnowTaskFind: [self setupFind]; break;
		case EGSnowTaskCompare: [self setupCompare]; break;
		case EGSnowTaskTrace: [self setupTrace]; break;
		default: break;
	}
	[self sayTask:_prompt after:0.5];
}

- (void)resetTrialState {
	_firstTry = YES;
	_hinted = NO;
	_idle = 0;
	_idleStage = 0;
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
	[_compareSign removeAllActions];
	_compareSign.hidden = YES;
	[self hideGlow];
	[self clearTrace];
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

// The task is solved: record the trial (unless an idle reveal already recorded it as
// missed) and build the next part of the snowman.
- (void)succeedAfter:(NSTimeInterval)delay {
	_busy = YES;
	[self hideGlow];
	[self recordOutcome:[self earnedOutcome]];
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

// Count and Catch set size: about 5..10 at the bottom of the skill, 14..20 at the top.
// Neither can be answered wrong, so the skill hears Solo when she finishes without a
// reminder, Hinted after one, and Missed if she drifts off for three reminders.
- (int)countSize:(CGFloat)u {
	return MIN(kMaxCount, EGStoch(EGLerp(EGLerp(5, 14, u), EGLerp(10, 20, u), EGRand(0, 1))));
}

- (void)setupCount {
	_target = MAX(3, [self countSize:[self beginTrial:_skCount]]);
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
	_target = MAX(3, [self countSize:[self beginTrial:_skCount]] - 2);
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
	if (_task == EGSnowTaskTrace && !_celebrating) [self updateTrace:dt];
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
	[self succeedAfter:2.2];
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
	// Set size about 2..6 at the bottom of the skill, 8..20 at the top.
	CGFloat u = [self beginTrial:_skHowMany];
	int n = MAX(2, MIN(kMaxCount, EGStoch(EGLerp(EGLerp(2, 8, u), EGLerp(6, 20, u), EGRand(0, 1)))));
	BOOL dice = NO, rows = NO;
	// Some small sets in dice patterns, to practise seeing "how many" without counting.
	if (EGRand(0, 1) < EGLerp(0.35, 0.2, u)) { n = EGRandInt(2, 5); dice = YES; }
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

	// Three numeral choices in number-line order; the wrong ones close in from 2-3 away
	// to 1-2 away as the skill grows.
	int vals[3] = { n, 0, 0 };
	int near = EGStoch(EGLerp(2, 1, u));
	int offs[4] = { -near - 1, -near, near, near + 1 };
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

// Numerals 1..10 from 2 choices at the bottom of the skill; 10..20 from 4 choices, the
// wrong ones a step away and often the ones/teens twin (4 and 14), at the top.
- (void)setupFind {
	CGFloat u = [self beginTrial:_skNumerals];
	int lo = EGStoch(EGLerp(1, 10, u)), hi = MAX(lo + 3, EGStoch(EGLerp(10, 20, u)));
	hi = MIN(20, hi);
	int t = EGRandInt(lo, hi);
	_target = t;
	_prompt = [NSString stringWithFormat:@"snow_find_%d", t];
	int vals[kMaxChoices] = { t, 0, 0, 0 };
	int have = 1, k = MAX(2, MIN(kMaxChoices, EGStoch(EGLerp(2, 4, u))));
	// Distractor distance: anywhere in range (but not adjacent) low down, then closer.
	int near = u < 0.25 ? 0 : MAX(1, EGStoch(EGLerp(6, 1, u)));
	if (EGRand(0, 1) < MAX(0, (u - 0.3) / 0.7) * 0.5) {
		int pair = t > 10 ? t - 10 : t + 10; // 14 vs 4, 6 vs 16
		if (pair >= 1 && pair <= 20 && pair != t) vals[have++] = pair;
	}
	for (int tries = 0; tries < 100 && have < k; tries++) {
		int v = near ? t + EGRandInt(-near, near) : EGRandInt(lo, hi);
		if (v < 1 || v > 20 || v == t) continue;
		if (!near && abs(v - t) < 2) continue; // early on: clearly different numerals
		BOOL dup = NO;
		for (int i = 0; i < have; i++) if (vals[i] == v) dup = YES;
		if (!dup) vals[have++] = v;
	}
	int offs[2] = { -1, 1 };
	[self fillDistractors:vals have:have count:k target:t offsets:offs numOffsets:2 lo:1 hi:20];
	[self layoutChoices:vals count:k y:400 size:170 spacing:k > 3 ? 165 : 200];
}

#pragma mark - More or fewer

// "More" and "fewer" are separate skills: 3-year-olds often answer "less" questions as if
// they meant "more", so fewer gets its own level and its own introduction. While fewer is
// new (or going badly), each Compare task is an intro: a more question, then the game
// shows the other sled ("This sled has fewer. Fewer means not as many."), then a fresh
// fewer question. After that, Compare tasks alternate more and fewer.
- (void)setupCompare {
	if (_autoPlay) _compareMode = (EGCompareMode)((gAutoTask / EGSnowTaskKinds) % 3);
	else if (_skFewer.trials < 6 || (_skFewer.trials >= 4 && [_skFewer recentSuccess] < 0.4)) _compareMode = EGCompareIntro;
	else {
		_compareMode = _nextFewer ? EGCompareFewer : EGCompareMore;
		_nextFewer = !_nextFewer;
	}
	[self askCompareFewer:_compareMode == EGCompareFewer];
}

// Sets up one sled question. Sizes: the bigger sled has about 3..6 penguins at the bottom
// of the skill and 10..20 at the top; the smaller/bigger ratio rises from at most 0.5
// (easy to see) to at most 0.85 (17 vs 20).
- (void)askCompareFewer:(BOOL)fewer {
	_askFewer = fewer;
	CGFloat u = [self beginTrial:fewer ? _skFewer : _skMore];
	CGFloat ratio = EGLerp(0.5, 0.85, u);
	int big = MAX(3, MIN(kMaxCount, EGStoch(EGLerp(EGLerp(3, 10, u), EGLerp(6, 20, u), EGRand(0, 1)))));
	int hi = MIN((int)floor(big * ratio), big - 1);
	int lo = MAX(1, (int)ceil(big * (ratio - 0.25)));
	if (lo > hi) lo = hi;
	int small = EGRandInt(lo, hi);
	int bigSide = (int)arc4random_uniform(2);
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
	[self showCompareSign];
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
	// Match them up: the penguins on the bigger sled with no partner on the other are extra.
	[self at:2.9 do:^{
		EGSnowScene *s = ws;
		if (!s) return;
		[s showExtras];
		[EGSound say:@"snow_extras"];
	}];
	[self at:5.3 do:^{
		EGSnowScene *s = ws;
		if (!s) return;
		[EGSound say:s->_askFewer ? @"snow_this_fewer" : @"snow_this_more"];
		[s glowAt:[s sledCenter:s->_correct] size:CGSizeMake(360, 330)];
		s->_sleds[1 - s->_correct].alpha = 0.5;
		s->_busy = NO;
	}];
	if (_askFewer && _skFewer.trials < 12) {
		[self at:6.8 do:^{
			EGSnowScene *s = ws;
			if (s && !s->_busy) [EGSound say:@"snow_fewer_means"];
		}];
	}
}

- (int)biggerSled {
	return _groupSize[0] > _groupSize[1] ? 0 : 1;
}

// Tints and hops the bigger sled's unmatched penguins (rows of five line up across sleds).
- (void)showExtras {
	int g = [self biggerSled], small = _groupSize[1 - g];
	int start = g == 0 ? 0 : _groupSize[0];
	for (int i = start + small; i < start + _groupSize[g] && i < (int)_items.count; i++) {
		SKSpriteNode *p = _items[i];
		p.color = EGRGB(255, 205, 80);
		p.colorBlendFactor = 0.55;
		[p runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.08 * (i - start - small)],
			[SKAction moveByX:0 y:24 duration:0.14], [SKAction moveByX:0 y:-24 duration:0.14] ]]];
	}
	[EGSound play:@"sparkle" volume:0.4];
}

- (void)clearSleds {
	for (SKSpriteNode *n in _items) {
		[n removeAllActions];
		n.hidden = YES;
		[_itemPool addObject:n];
	}
	[_items removeAllObjects];
	for (int i = 0; i < 2; i++) {
		[_sleds[i] removeAllActions];
		_sleds[i].hidden = YES;
		[_badges[i] removeAllActions];
		_badges[i].hidden = YES;
	}
	[_compareSign removeAllActions];
	_compareSign.hidden = YES;
	[self hideGlow];
}

// Intro, after the more question is answered: model "fewer" on the same sleds, then ask a
// fresh fewer question.
- (void)introduceFewer {
	_busy = YES;
	int more = [self biggerSled];
	[EGSound say:@"snow_this_more"];
	[self showExtras];
	__weak EGSnowScene *ws = self;
	[self at:1.8 do:^{
		EGSnowScene *s = ws;
		if (!s) return;
		int fewer = 1 - more;
		[s glowAt:[s sledCenter:fewer] size:CGSizeMake(360, 330)];
		[s jiggleSled:fewer];
		s->_compareSign.texture = [s compareSignFewer:YES];
		[s bounce:s->_compareSign];
		[EGSound say:@"snow_this_fewer"];
	}];
	[self sayTask:@"snow_fewer_means" after:3.5];
	[self at:6.0 do:^{
		EGSnowScene *s = ws;
		if (!s) return;
		[s clearSleds];
		[s resetTrialState];
		[s askCompareFewer:YES];
		[s sayTask:s->_prompt after:0.6];
		s->_busy = NO;
	}];
}

#pragma mark - Write the number (tracing)

// Level 1..12. The frontier walks through the single digits from easiest to hardest
// (1 7 4 6 9 2 3 5 8), mixing in ones already reached; past 9.5 two-digit numbers
// (10..20) come in, more often and up to higher numbers as the level rises.
- (int)pickTraceNumber:(CGFloat)level {
	if (level > 9.5 && EGRand(0, 1) < MIN(0.75, 0.15 + (level - 9.5) * 0.25)) {
		int hi = MIN(20, 10 + EGStoch((level - 9.5) * 4));
		return EGRandInt(10, MAX(10, hi));
	}
	CGFloat frontier = MAX(0, MIN(8, level - 1));
	int idx = EGRand(0, 1) < 0.6 ? EGStoch(frontier) : EGRandInt(0, (int)floor(frontier));
	return kEGTDigitOrder[MAX(0, MIN(8, idx))];
}

- (CGPoint)tracePoint:(int)i {
	return CGPointMake(_tp[i].x, _tp[i].y);
}

- (UIColor *)strokeColor:(int)k {
	static NSArray<UIColor *> *colors;
	if (!colors) colors = @[ EGRGB(110, 190, 255), EGRGB(255, 130, 190), EGRGB(180, 140, 255), EGRGB(110, 225, 170) ];
	return colors[k % colors.count];
}

- (void)setupTrace {
	CGFloat u = [self beginTrial:_skTrace];
	CGFloat level = _skTrace.minLevel + u * (_skTrace.maxLevel - _skTrace.minLevel);
	int n = [self pickTraceNumber:level];
	for (int tries = 0; tries < 4 && n == _lastTraced; tries++) n = [self pickTraceNumber:level];
	_lastTraced = n;
	_target = n;
	_prompt = [NSString stringWithFormat:@"snow_trace_%d", n];
	// Tolerance: how far from the path her finger may stray, 95 pt down to 64 pt.
	_traceTol = EGLerp(95, 64, u);
	_idleDelay = EGLerp(6, 9, u);
	_numChoices = 0;

	int digits[2] = { n % 10, 0 }, nd = 1;
	if (n >= 10) { digits[0] = n / 10; digits[1] = n % 10; nd = 2; }
	CGFloat k = nd == 2 ? kTraceTwoDigit : 1, s = kTraceScale * k;
	CGFloat w = EGT_BOX_W * s, h = EGT_BOX_H * s, gap = 40;
	CGFloat left = kPlayCenterX - (nd * w + (nd - 1) * gap) / 2, top = 455 + h / 2;
	_tpCount = 0;
	_tStrokes = 0;
	for (int i = 0; i < nd; i++) {
		CGFloat ox = left + i * (w + gap);
		egt_build_digit(digits[i], ox, top, s, kTraceStep, _tp, &_tpCount, kTracePoints, _tStart, &_tStrokes);
		SKSpriteNode *g = _ghost[i];
		g.texture = [self ghostForDigit:digits[i]];
		g.size = CGSizeMake(g.texture.size.width * k, g.texture.size.height * k);
		g.position = CGPointMake(ox - kTracePad * k, top - h - kTracePad * k);
		g.hidden = NO;
		g.alpha = 0;
		[g runAction:[SKAction fadeInWithDuration:0.4]];
	}
	_tStart[_tStrokes] = _tpCount;

	// Lay the trail out once: a bead every few points along each stroke, plus its end.
	int every = MAX(3, (int)ceil((double)_tpCount / (kBeadPool - 2 * _tStrokes)));
	_beadCount = 0;
	for (int st = 0; st < _tStrokes; st++) {
		int a = _tStart[st], b = _tStart[st + 1] - 1;
		for (int i = a; i <= b && _beadCount < kBeadPool; i += every) _beadPt[_beadCount++] = i;
		if (_beadCount < kBeadPool && _beadPt[_beadCount - 1] != b) _beadPt[_beadCount++] = b;
	}
	for (int i = 0; i < _beadCount; i++) {
		SKSpriteNode *b = _beads[i];
		b.position = [self tracePoint:_beadPt[i]];
		b.size = CGSizeMake(56 * k, 56 * k);
		b.hidden = YES;
	}
	_beadShown = _demoShown = 0;
	_tStroke = 0;
	_tCur = 0;
	_turn = _demo = _autoTrace = _fingerDown = NO;
	_traceLayer.hidden = NO;
	_follower.position = [self tracePoint:0];
	_follower.zRotation = 0;
	_follower.hidden = NO;
	[self popIn:_follower delay:0.3];
	_startDot.hidden = YES;

	__weak EGSnowScene *ws = self;
	[self at:2.9 do:^{ [ws startDemoAll:YES]; }];
}

- (void)placeStartDot:(int)stroke {
	_startDot.position = [self tracePoint:_tStart[stroke]];
	_startDot.hidden = NO;
	[_startDot removeAllActions];
	[_startDot setScale:1];
	[_startDot runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction scaleTo:1.3 duration:0.45], [SKAction scaleTo:0.9 duration:0.45] ]]]];
}

- (void)hideStartDot {
	if (_startDot.hidden) return;
	[_startDot removeAllActions];
	_startDot.hidden = YES;
}

// The demo snowflake glides each stroke in order (all of them before her first turn, or
// just the rest of the current one when she's stuck), leaving a pale trail.
- (void)startDemoAll:(BOOL)all {
	_demo = YES;
	_demoAll = all;
	_demoStroke = all ? 0 : _tStroke;
	_demoPos = all ? 0 : _tCur - _tStart[_tStroke];
	_demoPause = 0.35;
	_demoShown = all ? 0 : _beadShown;
	[_follower removeActionForKey:@"glide"];
	_follower.position = [self tracePoint:_tStart[_demoStroke] + (int)_demoPos];
	[self placeStartDot:_demoStroke];
}

- (void)endDemo {
	_demo = NO;
	for (int i = _beadShown; i < _demoShown; i++) _beads[i].hidden = YES;
	_demoShown = _beadShown;
	SKAction *back = [SKAction moveTo:[self tracePoint:_tCur] duration:0.35];
	back.timingMode = SKActionTimingEaseInEaseOut;
	[_follower runAction:back withKey:@"glide"];
	if (_tCur == _tStart[_tStroke]) [self placeStartDot:_tStroke];
	else [self hideStartDot];
	_idle = 0;
	if (!_turn) {
		_turn = YES;
		[EGSound say:_traceTurns++ < 3 ? @"snow_trace_go" : @"snow_your_turn"];
	}
}

- (void)updateTrace:(CGFloat)dt {
	if (_demo) {
		if (_demoPause > 0) {
			_demoPause -= dt;
			return;
		}
		int a = _tStart[_demoStroke], b = _tStart[_demoStroke + 1] - 1;
		_demoPos += dt * kDemoSpeed / kTraceStep;
		int idx = MIN(b, a + (int)_demoPos);
		_follower.position = [self tracePoint:idx];
		while (_demoShown < _beadCount && _beadPt[_demoShown] <= idx) {
			SKSpriteNode *bead = _beads[_demoShown++];
			bead.color = [UIColor whiteColor];
			bead.alpha = 0.5;
			bead.hidden = NO;
		}
		if (idx >= b) {
			if (_demoAll && _demoStroke + 1 < _tStrokes) {
				_demoStroke++;
				_demoPos = 0;
				_demoPause = 0.6;
				_follower.position = [self tracePoint:_tStart[_demoStroke]];
				[self placeStartDot:_demoStroke];
			} else {
				[self endDemo];
			}
		}
	} else if (_autoTrace) {
		int b = _tStart[_tStroke + 1] - 1;
		int next = MIN(b, _tCur + MAX(1, (int)round(dt * kAutoTraceSpeed / kTraceStep)));
		[self setTraceProgress:next];
		if (next >= b) [self completeStroke];
	}
}

// Moves the follower forward to point idx and fills the trail behind it.
- (void)setTraceProgress:(int)idx {
	if (idx <= _tCur) return;
	_tCur = idx;
	[_follower removeActionForKey:@"glide"];
	_follower.position = [self tracePoint:idx];
	_follower.zRotation = -idx * 0.012;
	[self hideStartDot];
	UIColor *c = [self strokeColor:_tStroke];
	while (_beadShown < _beadCount && _beadPt[_beadShown] <= idx) {
		SKSpriteNode *b = _beads[_beadShown++];
		b.color = c;
		b.alpha = 1;
		b.hidden = NO;
	}
	if (_demoShown < _beadShown) _demoShown = _beadShown;
}

- (void)completeStroke {
	int b = _tStart[_tStroke + 1] - 1;
	[self setTraceProgress:b];
	[EGSound play:@"snow_chime"];
	[self burstAt:[self tracePoint:b] color:[self strokeColor:_tStroke] count:8];
	_tStroke++;
	_idle = 0;
	if (_tStroke >= _tStrokes) {
		[self finishTrace];
		return;
	}
	// Next stroke: the follower hops to its start, which pulses.
	_tCur = _tStart[_tStroke];
	SKAction *hop = [SKAction moveTo:[self tracePoint:_tCur] duration:0.4];
	hop.timingMode = SKActionTimingEaseInEaseOut;
	[_follower runAction:hop withKey:@"glide"];
	[self placeStartDot:_tStroke];
}

- (void)finishTrace {
	_busy = YES;
	_turn = _autoTrace = _fingerDown = NO;
	[self hideStartDot];
	[EGSound say:[self numberVoice:_target]];
	[EGSound play:@"snow_traced"];
	__weak EGSnowScene *ws = self;
	for (int i = 0; i < 5 && _beadCount > 0; i++) {
		CGPoint p = [self tracePoint:_beadPt[i * (_beadCount - 1) / 4]];
		[self at:0.12 * i do:^{ [ws burstAt:p color:[ws randomBrightColor] count:6]; }];
	}
	[_follower runAction:[SKAction group:@[ [SKAction rotateByAngle:-2 * M_PI duration:0.9],
		[SKAction sequence:@[ [SKAction scaleTo:1.5 duration:0.3], [SKAction scaleTo:1 duration:0.4] ]] ]]];
	SKAction *shimmer = [SKAction sequence:@[ [SKAction scaleTo:1.3 duration:0.15], [SKAction scaleTo:1 duration:0.2] ]];
	for (int i = 0; i < _beadShown; i++)
		[_beads[i] runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.6 * i / MAX(1, _beadShown)], shimmer ]]];
	[self at:1.1 do:^{ [ws praise]; }];
	[self succeedAfter:2.0];
}

- (void)clearTrace {
	_demo = _turn = _autoTrace = _fingerDown = NO;
	if (_traceLayer.hidden) return;
	_traceLayer.hidden = YES;
	for (SKSpriteNode *b in _beads) {
		[b removeAllActions];
		[b setScale:1];
		b.hidden = YES;
	}
	for (int i = 0; i < 2; i++) _ghost[i].hidden = YES;
	[_follower removeAllActions];
	[_follower setScale:1];
	_follower.hidden = YES;
	[self hideStartDot];
}

- (BOOL)traceTouchBegan:(CGPoint)p {
	if (_demo && _demoAll) {
		// Watch first: the snowflake is showing the way.
		[self bounce:_follower];
		return YES;
	}
	if (_demo) [self endDemo]; // a replay: her touch takes over
	if (!_turn) return NO;
	_fingerDown = YES;
	_nudged = NO;
	_lastFinger = p;
	[self dragTraceTo:p];
	return YES;
}

- (void)dragTraceTo:(CGPoint)p {
	int last = _tStart[_tStroke + 1] - 1;
	int cur = egt_drag(_tp, _tCur, last, (EGTPt){ _lastFinger.x, _lastFinger.y }, (EGTPt){ p.x, p.y }, _traceTol, kTraceStep);
	_lastFinger = p;
	if (cur > _tCur) {
		_idle = 0;
		[self setTraceProgress:cur];
		if (cur >= last - 2) [self completeStroke];
	} else if (!_nudged && EGDist(p, [self tracePoint:_tCur]) > _traceTol + 60) {
		// Away from the snowflake: show her where to go (once per touch).
		_nudged = YES;
		[self bounce:_follower];
		if (_tCur == _tStart[_tStroke]) [self placeStartDot:_tStroke];
	}
}

// No progress for _idleDelay (6..9 s): replay the demo from where she is (twice), then
// the snowflake finishes the numeral itself and the trial counts as missed.
- (void)tickTraceIdle {
	// (A finger resting on the glass, e.g. a palm, gets twice as long before a replay.)
	if (!_turn || _demo || _autoTrace || _busy || _idle < (_fingerDown ? 2 : 1) * _idleDelay) return;
	_idle = 0;
	_idleStage++;
	_hinted = YES;
	if (_idleStage >= 3) {
		[self recordOutcome:EGOutcomeMissed];
		_autoTrace = YES;
		_fingerDown = NO;
		[self hideStartDot];
		return;
	}
	[EGSound say:@"snow_trace_again"];
	[self startDemoAll:NO];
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
	_firstTry = NO; // scored as Hinted when she gets there
}

// Reminders after _idleDelay seconds without a touch (8 s low down, 12 s at the top of a
// skill), at most three per trial.
- (void)tickIdle:(CGFloat)dt {
	_idle += dt;
	if (_task == EGSnowTaskTrace) {
		[self tickTraceIdle];
		return;
	}
	if (_idle < _idleDelay || _idleStage >= 3) return;
	_idle = 0;
	_idleStage++;
	[EGSound say:_prompt];
	if (_task == EGSnowTaskCount || _task == EGSnowTaskCatch) {
		// Counting can't go wrong; a reminder makes it Hinted, drifting off for three is Missed.
		_hinted = YES;
		if (_idleStage >= 3) [self recordOutcome:EGOutcomeMissed];
		EGFlake *f = _flakes.firstObject;
		if (f) [self bounce:f];
		return;
	}
	if (_idleStage >= 2) {
		// Still stuck: show the answer.
		_hinted = YES;
		[self recordOutcome:EGOutcomeMissed];
		if (_task == EGSnowTaskCompare) [self glowAt:[self sledCenter:_correct] size:CGSizeMake(360, 330)];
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
	[self succeedAfter:1.2];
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
		case EGSnowTaskCompare: {
			int g = [self sledAt:p];
			if (g < 0) return NO;
			[self tapSled:g];
			return YES;
		}
		case EGSnowTaskTrace: {
			if (_fingerDown && touch != _traceTouch) return YES; // one tracing finger at a time
			BOOL hit = [self traceTouchBegan:p];
			if (_fingerDown) _traceTouch = touch;
			return hit;
		}
		default: return NO;
	}
}

- (void)touchMoved:(UITouch *)touch at:(CGPoint)p {
	if (_task != EGSnowTaskTrace || !_fingerDown || touch != _traceTouch || !_turn || _busy || _celebrating) return;
	if (_demo) [self endDemo]; // a replay started while her finger rested: she takes over
	[self dragTraceTo:p];
}

- (void)touchEnded:(UITouch *)touch at:(CGPoint)p {
	// Lifting keeps her progress; the next touch carries on from the snowflake.
	if (touch == _traceTouch) _fingerDown = NO;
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
		if (_compareMode == EGCompareIntro && !_askFewer) {
			[self recordOutcome:[self earnedOutcome]];
			[self hideGlow];
			_sleds[1 - g].alpha = 1;
			[self introduceFewer];
			return;
		}
		[EGSound say:_askFewer ? @"snow_this_fewer" : @"snow_this_more"];
		__weak EGSnowScene *ws = self;
		[self at:1.3 do:^{ [ws praise]; }];
		// The sled glides off with its penguins.
		SKAction *glide = [SKAction moveByX:40 y:0 duration:0.5];
		glide.timingMode = SKActionTimingEaseInEaseOut;
		[_sleds[g] runAction:glide];
		int start = g == 0 ? 0 : _groupSize[0];
		for (int i = start; i < start + _groupSize[g] && i < (int)_items.count; i++) [_items[i] runAction:glide];
		[self succeedAfter:1.6];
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
		case EGSnowTaskCompare: {
			int g = (_firstTry && arc4random_uniform(3) == 0) ? 1 - _correct : _correct;
			[self simulateTapAt:[self sledCenter:g]];
			break;
		}
		case EGSnowTaskTrace: [self autoTrace]; break;
		default: break;
	}
}

// Traces like a child: a wobbly chunk of path per step from the snowflake, sometimes a
// scribble away from it. Some visits stall so the idle replay (one in three) or the
// snowflake finishing by itself (one in three) runs.
- (void)autoTrace {
	if (_demo && _demoAll) {
		if (arc4random_uniform(4) == 0) [self simulateTapAt:_follower.position];
		return;
	}
	int stall = (gAutoTask / EGSnowTaskKinds) % 3;
	if ((stall == 1 && _idleStage == 0) || stall == 2 || !_turn) return;
	if (arc4random_uniform(6) == 0) {
		CGPoint p = CGPointMake(EGRand(400, 950), EGRand(200, 650));
		[self touchBegan:nil at:p];
		[self touchMoved:nil at:CGPointMake(p.x + 40, p.y - 30)];
		[self touchEnded:nil at:p];
		return;
	}
	CGPoint p = CGPointMake(_follower.position.x + EGRand(-12, 12), _follower.position.y + EGRand(-12, 12));
	[self touchBegan:nil at:p];
	int idx = _tCur;
	for (int k = 0; k < 8 && _turn && _tStroke < _tStrokes; k++) {
		int last = _tStart[_tStroke + 1] - 1;
		idx = MIN(last, MAX(idx, _tCur) + 9);
		CGPoint q = [self tracePoint:idx];
		CGFloat wob = sin(idx * 0.07) * _traceTol * 0.5;
		[self touchMoved:nil at:CGPointMake(q.x + wob, q.y - wob * 0.5)];
	}
	[self touchEnded:nil at:p];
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

#import "EGHarborInternal.h"

// Ship Harbor: shapes, patterns, size order and position words, all played with boats.
// Four activities take turns, one short round each:
//   Docks    drag each cargo boat to the dock whose sign matches its crate   (EGHarborDocks.m)
//   Parade   a row of boats makes a pattern; drag the one that comes next   (EGHarborParade.m)
//   Sizes    put the boats in their berths, from small to big                 (EGHarborSizes.m)
//   Seagull  put the seagull in / on / under / next to / behind things        (EGHarborSeagull.m)
//
// Each activity has one EGSkill (harbor.docks, harbor.parade, harbor.sizes, harbor.seagull). Every
// scored trial reads -trialLevel, which picks the rule (a "variant") and sets smooth knobs such as
// the number of boats or how far crates are turned, and then records Solo, Hinted or Missed once.
//
// Teaching follows "I do, we do, you do": the first time a rule comes up (and again after a week
// away, or after she misses it) a hand plays one example while the voice explains the rule. Her
// next try is guided (strong hints; it can't count as Solo), and the round then stays on that
// rule for a few more tries. Nothing fails: a wrong drop floats home while the voice re-explains
// the rule and the right spot glows, and a second miss has the hand show the way.
// See docs/design/harbor.md.

static int gAutoRound;                                // autoplay walks every activity x level in turn
static const NSTimeInterval kTeachAgain = 6 * 86400;  // re-demonstrate a rule after this long away
static const CGFloat kIdleDelay = 10;
static NSString *const kTaughtKey = @"eg.harbor.taught";

static NSString *const kSkillName[EGActCount] = { @"harbor.docks", @"harbor.parade", @"harbor.sizes", @"harbor.seagull" };
static NSString *const kOldKey[EGActCount] = { @"docks", @"pattern", @"sizes", @"spatial" };
// The old discrete levels 1-5 (eg.harbor.level.<old key>) mapped onto each skill's scale.
static const CGFloat kSeed[EGActCount][6] = {
	{ 2, 1.0, 2.0, 3.0, 4.0, 4.8 },
	{ 2, 1.0, 1.8, 2.6, 3.6, 4.5 },
	{ 2, 1.0, 1.7, 2.5, 3.2, 4.2 },
	{ 2, 1.0, 2.0, 3.0, 4.0, 4.8 },
};

@implementation EGPiece
@end

@implementation EGTarget
@end

@implementation EGHarborScene

+ (NSString *)menuVoice { return @"menu_boats"; }

+ (SKTexture *)menuTileOfSize:(CGSize)size { return [self harborTileOfSize:size]; }

#pragma mark - Scene

- (void)buildScene {
	[self setBackground:[EGHarborScene harborBackgroundOfSize:self.size]];
	_autoPlay = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	_pieces = [NSMutableArray array];
	_parade = [NSMutableArray array];
	_pool = [NSMutableArray array];
	_targets = [NSMutableArray array];
	_props = [NSMutableArray array];
	_drags = [NSMutableDictionary dictionary];
	_dragOffsets = [NSMutableDictionary dictionary];
	_plan = [NSMutableArray array];
	// Autoplay never touches what Ember has been taught: it starts fresh so every demo runs.
	NSDictionary *taught = _autoPlay ? nil : [[NSUserDefaults standardUserDefaults] dictionaryForKey:kTaughtKey];
	_taught = taught ? [taught mutableCopy] : [NSMutableDictionary dictionary];

	NSMutableArray *rings = [NSMutableArray array];
	for (int i = 0; i < 2; i++) {
		SKSpriteNode *r = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene ringTexture]];
		r.zPosition = 8;
		r.hidden = YES;
		[self addChild:r];
		[rings addObject:r];
	}
	_rings = rings;
	_hand = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene handTexture]];
	_hand.anchorPoint = CGPointMake(41.0 / 100, 1 - 4.0 / 136);
	_hand.zPosition = EGZEffects - 1;
	_hand.hidden = YES;
	[self addChild:_hand];
	_voice = [SKNode node];
	[self addChild:_voice];

	[self buildSeagullWorld];
	[self startRound];
}

#pragma mark - Skills and rules

- (EGSkill *)skillFor:(EGActivity)a {
	EGSkill *s = [EGSkill named:kSkillName[a] min:1 max:5 start:2];
	if (s.isNew && !_autoPlay) {
		// One-time move from the old per-activity level; after this only the skill is read.
		NSInteger old = [[NSUserDefaults standardUserDefaults] integerForKey:[@"eg.harbor.level." stringByAppendingString:kOldKey[a]]];
		if (old >= 1 && old <= 5) {
			[s seedLevel:kSeed[a][old]];
			// She has played this before, so she knows how; keep the demos for the harder rules.
			int n;
			const EGVariant *v = [self variantsFor:a count:&n];
			NSString *key = [NSString stringWithUTF8String:v[0].key];
			if (!_taught[key]) [self setTaught:key time:[NSDate date].timeIntervalSince1970];
		}
	}
	return s;
}

- (const EGVariant *)variantsFor:(EGActivity)a count:(int *)n {
	switch (a) {
		case EGActDocks: return [EGHarborScene docksVariants:n];
		case EGActParade: return [EGHarborScene paradeVariants:n];
		case EGActSizes: return [EGHarborScene sizesVariants:n];
		default: return [EGHarborScene seagullVariants:n];
	}
}

- (const EGVariant *)variants:(int *)count {
	return [self variantsFor:_act count:count];
}

- (NSString *)variantKey:(int)v {
	int n;
	const EGVariant *t = [self variants:&n];
	return [NSString stringWithUTF8String:t[MAX(0, MIN(n - 1, v))].key];
}

- (void)setTaught:(NSString *)key time:(NSTimeInterval)when {
	_taught[key] = @(when);
	if (!_autoPlay) [[NSUserDefaults standardUserDefaults] setObject:[_taught copy] forKey:kTaughtKey];
}

// A rule needs showing if it has a demo and was never taught, was missed last time, or hasn't
// been played for a week.
- (BOOL)wantsDemo:(int)v {
	int n;
	const EGVariant *t = [self variants:&n];
	if (v < 0 || v >= n || !t[v].demo) return NO;
	NSTimeInterval when = [_taught[[self variantKey:v]] doubleValue];
	return when <= 0 || [NSDate date].timeIntervalSince1970 - when > kTeachAgain;
}

// The newest unlocked rule comes up most (more so as she settles into it); the rest of the time
// one of the two rules before it, so practice mixes once a rule is no longer new.
- (int)chooseVariant:(CGFloat)L {
	if (_lock >= 0) return _lock;
	int n;
	const EGVariant *t = [self variants:&n];
	int newest = 0;
	for (int i = 0; i < n; i++) if (t[i].at <= L + 1e-6) newest = i;
	int v = newest;
	if (newest > 0) {
		CGFloat pNew = 0.45 + 0.35 * EGRamp(L, t[newest].at, t[newest].at + 1);
		if (EGRand(0, 1) >= pNew) v = newest - 1 - (int)arc4random_uniform(MIN(2, newest));
	}
	// One new rule per round: a second one that would need a demo waits for another round.
	while (v > 0 && _demos > 0 && v != _taughtNow && [self wantsDemo:v]) v--;
	return v;
}

- (BOOL)beginTrial {
	_L = [_skill trialLevel];
	if (_autoPlay) _L = MAX(1, MIN(5, _autoLevel - (_skill.trialIsEasy ? 1 : 0)));
	int n;
	const EGVariant *t = [self variants:&n];
	_variant = _act == EGActSeagull ? [self seagullChooseWord:_L] : [self chooseVariant:_L];
	_inTrial = YES;
	_guided = _hinted = _answerShown = NO;
	BOOL demo = [self wantsDemo:_variant] && (_demos == 0 || (_variant == _taughtNow && _demos < 2));
	if (demo) {
		_demos++;
		_taughtNow = _variant;
		_guided = YES;
		if (_act != EGActSeagull) _lock = _variant; // stay on the new rule for the rest of the round
		_roundLen = MAX(_roundLen, _stage + 3);     // the guided try plus two more
	}
	// While a rule is being learned, hold the other knobs near where it unlocked, so it is the
	// only new thing on the screen.
	_P = _variant == _taughtNow ? MIN(_L, t[_variant].at + 0.3) : _L;
	NSLog(@"EGHarbor %@ trial %d: level %.2f (%@) -> %s%@", kSkillName[_act], _stage + 1, _L,
		_skill.trialIsEasy ? @"easy" : @"normal", t[_variant].key, demo ? @" with demo" : @"");
	return demo;
}

- (void)endTrial {
	if (!_inTrial) return;
	_inTrial = NO;
	EGOutcome o = _answerShown ? EGOutcomeMissed : (_hinted || _guided) ? EGOutcomeHinted : EGOutcomeSolo;
	[_skill record:o];
	NSString *key = [self variantKey:_variant];
	BOOL rough = o != EGOutcomeSolo && !_guided;
	int n;
	BOOL hasDemo = [self variants:&n][_variant].demo;
	if (hasDemo && (o == EGOutcomeMissed || (rough && _lastRough == _variant))) {
		// She needed the answer, or struggled twice running: show this rule again next time.
		[self setTaught:key time:0];
		// Shown twice this round already: let her level pick an easier rule for the rest of it.
		if (_demos >= 2) _lock = -1;
	} else if ([_taught[key] doubleValue] > 0) {
		[self setTaught:key time:[NSDate date].timeIntervalSince1970]; // still fresh
	}
	_lastRough = rough ? _variant : -1;
	_stage++;
	NSLog(@"EGHarbor %@ %@ -> level %.2f", kSkillName[_act],
		o == EGOutcomeSolo ? @"solo" : o == EGOutcomeHinted ? @"hinted" : @"missed", _skill.level);
}

- (void)noteHint {
	if (_inTrial && !_demoing) _hinted = YES;
}

- (void)demoDoneAfter:(NSTimeInterval)t {
	__weak EGHarborScene *ws = self;
	[self after:t run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		s->_demoing = NO;
		[s setTaught:[s variantKey:s->_variant] time:[NSDate date].timeIntervalSince1970];
		[s handHide];
		switch (s->_act) {
			case EGActDocks: [s docksAfterDemo]; break;
			case EGActParade: [s paradeAfterDemo]; break;
			case EGActSizes: [s sizesAfterDemo]; break;
			default: [s seagullAfterDemo]; break;
		}
	}];
}

#pragma mark - Rounds

- (void)startRound {
	[self clearBoard];
	if (_autoPlay) {
		_act = (EGActivity)(gAutoRound % EGActCount);
		_autoLevel = MIN(5, 1 + (gAutoRound / EGActCount) % 5 + EGRand(0, 0.9));
		gAutoRound++;
	} else {
		NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
		_act = (EGActivity)([ud integerForKey:@"eg.harbor.next"] % EGActCount);
		[ud setInteger:(_act + 1) % EGActCount forKey:@"eg.harbor.next"];
	}
	_skill = [self skillFor:_act];
	_stage = 0;
	_roundLen = 0;
	_lock = -1;
	_taughtNow = -1;
	_demos = 0;
	_lastRough = -1;
	_inTrial = NO;
	_demoing = NO;
	BOOL seagull = _act == EGActSeagull;
	for (SKNode *n in _landmarks) {
		[n removeAllActions];
		n.hidden = !seagull;
		n.alpha = 1;
	}
	_gull.hidden = !seagull;
	switch (_act) {
		case EGActDocks: [self docksStart]; break;
		case EGActParade: [self paradeStart]; break;
		case EGActSizes: [self sizesStart]; break;
		default: [self seagullStart]; break;
	}
}

- (void)nextTrial {
	switch (_act) {
		case EGActDocks: [self docksNextTrial]; break;
		case EGActParade: [self paradeNextTrial]; break;
		case EGActSizes: [self sizesNextTrial]; break;
		default: [self seagullNextTrial]; break;
	}
}

- (void)nextBoardAfter:(NSTimeInterval)delay {
	_busy = YES;
	__weak EGHarborScene *ws = self;
	[self after:delay run:^{ [ws departAll]; }];
	[self after:delay + 1.8 run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		[s clearBoard];
		[s nextTrial];
	}];
}

- (void)finishRound {
	_busy = YES;
	[self hideRings];
	__weak EGHarborScene *ws = self;
	[self after:0.6 run:^{
		[ws confetti];
		[EGSound say:arc4random_uniform(2) ? @"you_did_it" : @"harbor_round_done"];
	}];
	[self after:3.4 run:^{ [ws departAll]; }];
	[self after:5.6 run:^{ [ws startRound]; }];
}

- (void)departAll {
	int i = 0;
	for (EGPiece *p in [_pieces arrayByAddingObjectsFromArray:_parade]) {
		if (p == _gull) continue;
		[self sailAway:p delay:i++ * 0.2];
	}
	for (SKNode *n in _props) [n runAction:[SKAction fadeOutWithDuration:0.6]];
	if (_act == EGActSeagull) {
		[self flyGull:CGPointMake(-120, 640) duration:1.4];
		for (SKNode *n in _landmarks) [n runAction:[SKAction fadeOutWithDuration:1.2]];
	}
}

- (void)sailAway:(EGPiece *)p delay:(NSTimeInterval)delay {
	NSString *horn = HarborHorn(p.pitch);
	[p removeActionForKey:@"move"];
	[p runAction:[SKAction sequence:@[
		[SKAction waitForDuration:delay],
		[SKAction runBlock:^{ [EGSound play:horn volume:0.6]; }],
		[SKAction moveTo:CGPointMake(p.position.x, MAX(p.position.y, 300)) duration:0.4],
		[SKAction moveTo:CGPointMake(self.size.width + 200, kWaterY + EGRand(-40, 40)) duration:1.4] ]]
		withKey:@"move"];
}

- (void)clearBoard {
	for (EGPiece *p in [_pieces arrayByAddingObjectsFromArray:_parade]) {
		if (p == _gull) continue;
		[p removeAllActions];
		[p.body removeAllActions];
		[p removeFromParent];
		[_pool addObject:p];
	}
	[_pieces removeAllObjects];
	[_parade removeAllObjects];
	for (SKNode *n in _props) {
		[n removeAllActions];
		[n removeFromParent];
	}
	[_props removeAllObjects];
	[_targets removeAllObjects];
	[_drags removeAllObjects];
	[_dragOffsets removeAllObjects];
	[self hideRings];
	[self hush];
	[_hand removeAllActions];
	_hand.hidden = YES;
	_blank = nil;
	_demoPiece = nil;
	_lastTouched = nil;
	[self beginItem];
}

- (void)beginItem {
	_itemMisses = 0;
	_idle = 0;
	_idlePrompts = 0;
	_autoHintAt = 0;
	_autoHintClock = 0;
	_autoHintFired = NO;
}

// Arrivals and demos: hold the pieces until the given delay, then say the prompt.
- (void)readyAfter:(NSTimeInterval)delay lines:(NSArray<NSString *> *)lines {
	_busy = YES;
	[self speak:lines after:delay];
	__weak EGHarborScene *ws = self;
	[self after:delay run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		s->_busy = NO;
		s->_idle = 0;
		s->_autoHintClock = 0;
	}];
}

#pragma mark - Speech

- (NSTimeInterval)speak:(NSArray<NSString *> *)lines after:(NSTimeInterval)t {
	NSMutableArray *steps = [NSMutableArray arrayWithCapacity:lines.count];
	NSTimeInterval at = t;
	for (NSString *line in lines) {
		[steps addObject:[SKAction sequence:@[ [SKAction waitForDuration:at], [SKAction runBlock:^{ [EGSound say:line]; }] ]]];
		at += HarborVoiceLength(line) + 0.15;
	}
	if (steps.count) [_voice runAction:[SKAction group:steps]];
	return at;
}

- (void)hush {
	[_voice removeAllActions];
}

#pragma mark - Pieces

- (EGPiece *)boatWithColor:(int)color shape:(int)shape emblemColor:(UIColor *)ec {
	EGPiece *p = _pool.lastObject;
	if (p) {
		[_pool removeLastObject];
	} else {
		p = [EGPiece node];
		p.body = [SKNode node];
		[p addChild:p.body];
		p.hull = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene hullTexture:0]];
		[p.body addChild:p.hull];
		p.emblem = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene shapeTexture:0]];
		p.emblem.colorBlendFactor = 1;
		p.emblem.position = kEmblemOffset;
		[p.body addChild:p.emblem];
	}
	p.hull.texture = [EGHarborScene hullTexture:color];
	p.emblem.hidden = shape == kNoShape;
	if (shape != kNoShape) p.emblem.texture = [EGHarborScene shapeTexture:shape];
	p.emblem.color = ec ?: HarborNavy();
	p.emblem.zRotation = 0;
	[p.emblem setScale:1];
	p.color = color;
	p.shape = shape;
	p.word = nil;
	p.misses = 0;
	p.placed = NO;
	p.pitch = 2;
	p.alpha = 1;
	p.zRotation = 0;
	p.zPosition = 10;
	p.homeScale = 1;
	[p setScale:1];
	p.body.position = CGPointZero;
	[p.body setScale:1];
	SKAction *bob = [SKAction sequence:@[ [SKAction moveByX:0 y:6 duration:0.9], [SKAction moveByX:0 y:-6 duration:0.9] ]];
	bob.timingMode = SKActionTimingEaseInEaseOut;
	[p.body runAction:[SKAction sequence:@[ [SKAction waitForDuration:EGRand(0, 0.9)], [SKAction repeatActionForever:bob] ]] withKey:@"bob"];
	[self addChild:p];
	return p;
}

- (void)sailIn:(EGPiece *)p index:(int)i {
	p.position = CGPointMake(-170 - i * 140, p.home.y);
	SKAction *sail = [SKAction moveTo:p.home duration:1.4 + i * 0.22];
	sail.timingMode = SKActionTimingEaseOut;
	[p runAction:sail withKey:@"move"];
}

- (void)floatHome:(EGPiece *)p {
	SKAction *back = [SKAction group:@[ [SKAction moveTo:p.home duration:0.7], [SKAction scaleTo:p.homeScale duration:0.7] ]];
	back.timingMode = SKActionTimingEaseOut;
	[p runAction:back withKey:@"move"];
	if (p == _gull) [self flap:6];
}

- (EGTarget *)addTarget:(CGPoint)point radius:(CGFloat)r rest:(CGPoint)rest key:(int)key node:(SKNode *)node {
	EGTarget *t = [EGTarget new];
	t.point = point;
	t.radius = r;
	t.rest = rest;
	t.restScale = 0;
	t.key = key;
	t.node = node;
	[_targets addObject:t];
	return t;
}

- (EGTarget *)openTargetForKey:(int)key {
	for (EGTarget *t in _targets) if (t.key == key && !t.filled) return t;
	return nil;
}

- (EGPiece *)firstOpenPiece {
	for (EGPiece *p in _pieces) if (!p.placed) return p;
	return nil;
}

#pragma mark - Hints

- (void)hideRings {
	for (SKSpriteNode *r in _rings) {
		[r removeAllActions];
		r.hidden = YES;
	}
}

// Glow around the right spot(s). Persistent rings stay until the item is done.
- (void)ringTargetsForKey:(int)key persistent:(BOOL)persistent {
	[self hideRings];
	NSUInteger i = 0;
	for (EGTarget *t in _targets) {
		if (t.key != key || t.filled || i >= _rings.count) continue;
		SKSpriteNode *r = _rings[i++];
		r.position = t.point;
		[r setScale:MAX(0.6, t.radius / 95)];
		r.alpha = 0;
		r.hidden = NO;
		SKAction *pulse = [SKAction sequence:@[ [SKAction fadeAlphaTo:0.9 duration:0.45], [SKAction fadeAlphaTo:0.25 duration:0.45] ]];
		if (persistent) {
			[r runAction:[SKAction repeatActionForever:pulse]];
		} else {
			[r runAction:[SKAction sequence:@[ [SKAction repeatAction:pulse count:3], [SKAction fadeOutWithDuration:0.3], [SKAction hide] ]]];
		}
		[self bounce:t.node];
	}
	[EGSound play:@"harbor_ding" volume:0.6];
}

// Bring the hand in (from below right if it is hidden) and rest its finger on p.
- (SKAction *)handReach:(CGPoint)p duration:(NSTimeInterval)d {
	SKAction *move = [SKAction moveTo:p duration:d];
	move.timingMode = SKActionTimingEaseInEaseOut;
	SKSpriteNode *h = _hand;
	return [SKAction sequence:@[
		[SKAction runBlock:^{
			[h removeActionForKey:@"fade"]; // cancels a fade-out (and its hide) still running
			if (h.hidden || h.alpha < 0.5) {
				h.alpha = 0;
				[h setScale:1];
				h.position = CGPointMake(MIN(p.x + 110, 980), MAX(p.y - 170, 20));
			}
			h.hidden = NO;
			[h runAction:[SKAction fadeAlphaTo:0.95 duration:0.25] withKey:@"fade"];
		}],
		move ]];
}

- (void)handMoveTo:(CGPoint)p after:(NSTimeInterval)delay {
	[_hand runAction:[SKAction sequence:@[ [SKAction waitForDuration:delay], [self handReach:p duration:0.45] ]] withKey:@"demo"];
}

- (void)handHide {
	[_hand removeActionForKey:@"demo"];
	if (_hand.hidden) return;
	[_hand runAction:[SKAction sequence:@[ [SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.45], [SKAction fadeOutWithDuration:0.45] ]],
		[SKAction hide] ]] withKey:@"fade"];
}

// I do: the hand walks to p, picks it up, carries it to t and lets go.
- (void)handCarry:(EGPiece *)p to:(EGTarget *)t after:(NSTimeInterval)delay pickup:(dispatch_block_t)pickup done:(dispatch_block_t)done {
	CGPoint rest = t.rest;
	CGFloat restScale = t.restScale;
	SKAction *carry = [SKAction moveTo:rest duration:1.5];
	carry.timingMode = SKActionTimingEaseInEaseOut;
	__weak EGPiece *wp = p, *wg = _gull;
	__weak EGHarborScene *ws = self;
	[_hand runAction:[SKAction sequence:@[
		[SKAction waitForDuration:MAX(0, delay)],
		[self handReach:p.home duration:0.8],
		[SKAction scaleTo:0.85 duration:0.12],
		[SKAction runBlock:^{
			EGPiece *q = wp;
			if (!q) return;
			[q removeActionForKey:@"move"];
			q.zPosition = 30;
			[q.body runAction:[SKAction scaleTo:1.12 duration:0.1]];
			[EGSound play:q == wg ? @"harbor_gull" : HarborHorn(q.pitch) volume:0.7];
			if (q == wg) [ws flap:8];
			SKAction *move = [SKAction moveTo:rest duration:1.5];
			move.timingMode = SKActionTimingEaseInEaseOut;
			[q runAction:restScale > 0 ? [SKAction group:@[ move, [SKAction scaleTo:restScale duration:1.5] ]] : move withKey:@"move"];
			if (pickup) pickup();
		}],
		carry,
		[SKAction runBlock:^{
			EGPiece *q = wp;
			[q.body runAction:[SKAction scaleTo:1.0 duration:0.1]];
			q.zPosition = 10;
			if (done) done();
		}],
		[SKAction scaleTo:1 duration:0.12],
		[SKAction waitForDuration:0.3],
		[SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.45], [SKAction fadeOutWithDuration:0.45] ]],
		[SKAction hide] ]] withKey:@"demo"];
}

// The "show me" hint: the hand glides from the piece to where it belongs, twice. The answer has
// been shown, so the trial counts as Missed.
- (void)showAnswer:(EGPiece *)p to:(EGTarget *)t after:(NSTimeInterval)delay {
	if (!p || !t) return;
	if (_inTrial && !_demoing) _answerShown = YES;
	CGPoint from = p.home, to = t.point;
	SKAction *glide = [SKAction moveTo:to duration:1.1];
	glide.timingMode = SKActionTimingEaseInEaseOut;
	__weak EGHarborScene *ws = self;
	SKAction *once = [SKAction sequence:@[
		[SKAction moveTo:from duration:0.35], [SKAction scaleTo:0.85 duration:0.12], glide,
		[SKAction runBlock:^{ [ws burstAt:to color:EGRGB(255, 215, 60) count:4]; }],
		[SKAction scaleTo:1 duration:0.12], [SKAction waitForDuration:0.3] ]];
	[_hand removeActionForKey:@"fade"];
	[_hand runAction:[SKAction sequence:@[ [SKAction waitForDuration:delay], [self handReach:from duration:0.5], once, once,
		[SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.45], [SKAction fadeOutWithDuration:0.45] ]], [SKAction hide] ]]
		withKey:@"demo"];
}

// Read the row aloud in time with its toots: "red, blue, red, blue...". A grouped chant pauses
// between repeats of the core unit ("red, blue, blue ... red, blue, blue") so the unit stands out.
// With point, the hand moves along under each boat. Returns when the chant ends.
- (NSTimeInterval)chantRow:(NSArray<EGPiece *> *)row unit:(int)unit grouped:(BOOL)grouped pointing:(BOOL)point after:(NSTimeInterval)t {
	NSTimeInterval beat = 0.5;
	for (EGPiece *p in row) if (p.word) beat = MAX(beat, HarborVoiceLength(p.word) + 0.08);
	beat = MIN(beat, 0.9);
	__weak EGHarborScene *ws = self;
	NSMutableArray *handSteps = [NSMutableArray array];
	NSTimeInterval at = t, handAt = 0;
	for (NSUInteger i = 0; i < row.count; i++) {
		if (grouped && unit > 0 && i > 0 && i % unit == 0) at += 0.35;
		EGPiece *p = row[i];
		NSString *word = p.word, *horn = HarborHorn(p.pitch);
		__weak EGPiece *wp = p;
		[self after:at run:^{
			[ws bounce:wp.body];
			[EGSound play:horn volume:0.35];
			if (word) [EGSound say:word];
		}];
		if (point) {
			// The finger arrives under each boat just as it is named.
			NSTimeInterval start = MAX(handAt, at - 0.3);
			[handSteps addObject:[SKAction waitForDuration:start - handAt]];
			[handSteps addObject:[self handReach:CGPointMake(p.home.x, p.home.y - 28) duration:0.3]];
			handAt = start + 0.3;
		}
		at += beat;
	}
	if (handSteps.count) [_hand runAction:[SKAction sequence:handSteps] withKey:@"demo"];
	return at;
}

// Just the toots along the row, quick: the pattern heard without words.
- (NSTimeInterval)tootRow:(NSArray<EGPiece *> *)row after:(NSTimeInterval)t {
	__weak EGHarborScene *ws = self;
	for (NSUInteger i = 0; i < row.count; i++) {
		EGPiece *p = row[i];
		NSString *horn = HarborHorn(p.pitch);
		__weak EGPiece *wp = p;
		[self after:t + i * 0.38 run:^{
			[ws bounce:wp.body];
			[EGSound play:horn volume:0.75];
		}];
	}
	return t + row.count * 0.38;
}

#pragma mark - Idle and hints over time

- (EGPiece *)answerPiece {
	switch (_act) {
		case EGActDocks: return [self docksAnswerPiece];
		case EGActParade: return [self paradeAnswerPiece];
		case EGActSizes: return [self sizesAnswerPiece];
		default: return [self seagullAnswerPiece];
	}
}

- (EGTarget *)answerTarget:(EGPiece *)p {
	if (!p) return nil;
	switch (_act) {
		case EGActDocks: return [self docksAnswerTarget:p];
		case EGActParade: return [self paradeAnswerTarget:p];
		case EGActSizes: return [self sizesAnswerTarget:p];
		default: return [self seagullAnswerTarget:p];
	}
}

// Nothing has happened for a while. First the prompt again, then the rule and a glow, and
// finally the hand shows the way.
- (void)idleNudge {
	_idlePrompts++;
	int level = MIN(_idlePrompts, 3);
	switch (_act) {
		case EGActDocks: [self docksNudge:level]; break;
		case EGActParade: [self paradeNudge:level]; break;
		case EGActSizes: [self sizesNudge:level]; break;
		default: [self seagullNudge:level]; break;
	}
	if (level >= 3) {
		EGPiece *p = [self answerPiece];
		[self showAnswer:p to:[self answerTarget:p] after:0.6];
	}
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	if (_busy || _demoing) {
		_idle = 0;
		return;
	}
	if (_autoHintAt > 0 && !_autoHintFired) {
		_autoHintClock += dt;
		if (_autoHintClock >= _autoHintAt) {
			_autoHintFired = YES;
			switch (_act) {
				case EGActDocks: [self docksAutoHint]; break;
				case EGActParade: [self paradeAutoHint]; break;
				case EGActSizes: [self sizesAutoHint]; break;
				default: [self seagullAutoHint]; break;
			}
		}
	}
	if (_drags.count) {
		_idle = 0;
		return;
	}
	_idle += dt;
	if (_idle > kIdleDelay && _idlePrompts < 3) {
		_idle = 0;
		[self idleNudge];
	}
}

#pragma mark - Dropping

- (void)drop:(EGPiece *)p {
	EGTarget *best = nil;
	CGFloat bestD = CGFLOAT_MAX;
	for (EGTarget *t in _targets) {
		if (t.filled) continue;
		CGFloat d = EGDist(p.position, t.point);
		if (d < t.radius && d < bestD) { best = t; bestD = d; }
	}
	if (!best) {
		// Let go in open water: no right or wrong, it just floats home.
		[EGSound play:@"bloop" volume:0.6];
		[self floatHome:p];
		return;
	}
	if (best.key != p.key) {
		[self wrongDrop:p target:best];
		return;
	}
	[self land:p on:best];
}

- (void)land:(EGPiece *)p on:(EGTarget *)t {
	if (_act != EGActSeagull) t.filled = YES;
	p.placed = YES;
	_placements++;
	[self hush];
	[self hideRings];
	SKAction *slide = [SKAction moveTo:t.rest duration:0.25];
	slide.timingMode = SKActionTimingEaseOut;
	[p runAction:t.restScale > 0 ? [SKAction group:@[ slide, [SKAction scaleTo:t.restScale duration:0.25] ]] : slide withKey:@"move"];
	switch (_act) {
		case EGActDocks: [self docksPlaced:p target:t]; break;
		case EGActSizes: [self sizesPlaced:p target:t]; break;
		case EGActParade: [self paradePlaced:p target:t]; break;
		default: [self seagullPlaced:p target:t]; break;
	}
}

// Never a buzzer: the piece floats home, and the activity re-explains its rule and makes the
// right spot glow. A second miss on the same item has the hand show the way.
- (void)wrongDrop:(EGPiece *)p target:(EGTarget *)t {
	p.misses++;
	_itemMisses++;
	[self noteHint];
	[EGSound play:@"bloop"];
	[self floatHome:p];
	[self hush];
	switch (_act) {
		case EGActDocks: [self docksWrong:p target:t]; break;
		case EGActSizes: [self sizesWrong:p target:t]; break;
		case EGActParade: [self paradeWrong:p target:t]; break;
		default: [self seagullWrong:p target:t]; break;
	}
}

#pragma mark - Touch

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)pt {
	_idle = 0;
	_idlePrompts = MIN(_idlePrompts, 1);
	if (_demoing) return NO; // watching: taps only twinkle
	EGPiece *best = nil;
	CGFloat bestD = CGFLOAT_MAX;
	NSArray *dragging = [_drags allValues];
	for (EGPiece *p in _pieces) {
		CGFloat d = EGDist(pt, p.position);
		if (d < MAX(85, 130 * p.xScale) && d < bestD && ![dragging containsObject:p]) { best = p; bestD = d; }
	}
	if (best) {
		if (best == _gull) [EGSound play:@"harbor_gull" volume:0.7];
		else [EGSound play:HarborHorn(best.pitch)];
		if (best.placed || _busy) {
			[self bounce:best.body];
			return YES;
		}
		[best removeActionForKey:@"move"];
		NSValue *key = [NSValue valueWithNonretainedObject:touch];
		_drags[key] = best;
		_dragOffsets[key] = [NSValue valueWithCGPoint:CGPointMake(best.position.x - pt.x, best.position.y - pt.y)];
		best.zPosition = 30;
		[best.body runAction:[SKAction scaleTo:1.12 duration:0.1]];
		_lastTouched = best;
		switch (_act) {
			case EGActDocks: [self docksPicked:best]; break;
			case EGActSizes: [self sizesPicked:best]; break;
			case EGActParade: [self paradePicked:best]; break;
			default: [self seagullPicked:best]; break;
		}
		return YES;
	}
	for (EGPiece *p in _parade) {
		if (EGDist(pt, p.position) < 65) {
			[EGSound play:HarborHorn(p.pitch)];
			if (p.word && !_busy) [EGSound say:p.word]; // tap a parade boat to hear its name
			[self bounce:p.body];
			return YES;
		}
	}
	if (_act == EGActSeagull) {
		for (SKSpriteNode *n in _landmarks) {
			if (CGRectContainsPoint(n.frame, pt)) {
				[self bounce:n];
				[EGSound play:n == _lighthouse ? @"harbor_ding" : @"bubble"];
				return YES;
			}
		}
	}
	for (SKNode *d in _props) {
		if (CGRectContainsPoint(d.frame, pt)) {
			[self bounce:d];
			[EGSound play:@"bubble"];
			return YES;
		}
	}
	return NO;
}

- (void)touchMoved:(UITouch *)touch at:(CGPoint)pt {
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	EGPiece *p = _drags[key];
	if (!p) return;
	CGPoint off = [_dragOffsets[key] CGPointValue];
	CGPoint np = CGPointMake(MIN(MAX(pt.x + off.x, 60), self.size.width - 60), MIN(MAX(pt.y + off.y, 60), self.size.height - 80));
	CGFloat dx = np.x - p.position.x;
	p.position = np;
	p.zRotation = MAX(-0.25, MIN(0.25, -dx * 0.02));
}

- (void)touchEnded:(UITouch *)touch at:(CGPoint)pt {
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	EGPiece *p = _drags[key];
	if (!p) return;
	[_drags removeObjectForKey:key];
	[_dragOffsets removeObjectForKey:key];
	[p runAction:[SKAction rotateToAngle:0 duration:0.15]];
	[p.body runAction:[SKAction scaleTo:1.0 duration:0.1]];
	p.zPosition = 10;
	if (_busy || _demoing || ![_pieces containsObject:p]) {
		[self floatHome:p];
		return;
	}
	[self drop:p];
}

#pragma mark - Autoplay

// One move per tick through the real touch handlers: mostly right, often wrong (to exercise the
// re-explanations and the hand), sometimes a stray drop in open water or an idle nudge. Demos
// and guided tries come up on their own because autoplay starts with nothing taught.
- (void)autoPlayStep {
	if (_busy || _demoing || _drags.count) {
		[super autoPlayStep];
		return;
	}
	NSMutableArray<EGPiece *> *open = [NSMutableArray array];
	for (EGPiece *p in _pieces) if (!p.placed && ![p actionForKey:@"move"]) [open addObject:p];
	if (!open.count) {
		[super autoPlayStep];
		return;
	}
	uint32_t roll = arc4random_uniform(8);
	if (roll == 0) {
		[self idleNudge];
		return;
	}
	EGPiece *p = open[arc4random_uniform((uint32_t)open.count)];
	CGPoint dest = CGPointMake(EGRand(150, 900), 560);
	if (roll >= 2) {
		BOOL wrong = roll <= 4;
		BOOL parade = _act == EGActParade;
		int rightKey = parade ? _blank.key : p.key;
		if (parade && !wrong) p = [self paradeAnswerPiece] ?: p;
		if (parade && wrong) {
			for (EGPiece *o in open) if (o.key != rightKey) p = o;
		}
		NSMutableArray<EGTarget *> *cands = [NSMutableArray array];
		for (EGTarget *t in _targets) if (!t.filled && (t.key == rightKey) != wrong) [cands addObject:t];
		if (parade) [cands setArray:_blank ? @[ _blank ] : @[]];
		if (cands.count) dest = cands[arc4random_uniform((uint32_t)cands.count)].point;
	}
	CGPoint start = p.position;
	[self touchBegan:nil at:start];
	[self touchMoved:nil at:CGPointMake((start.x + dest.x) / 2, (start.y + dest.y) / 2 + 60)];
	[self touchMoved:nil at:dest];
	[self touchEnded:nil at:dest];
}

@end

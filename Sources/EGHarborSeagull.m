#import "EGHarborInternal.h"

// Seagull: the scene changes to a lighthouse on an island, a rowboat and a stone bridge, and she
// drags the seagull to the spoken place. One trial is one prompt; a round is four.
//
// Each position word is a variant, unlocking in the order children learn them. A new word is
// shown first: the hand carries the gull there ("Behind! The seagull is behind the lighthouse.")
// and the voice says what the word means. She then tries it with the spot glowing, and the word
// comes back twice more in the round with another word in between, so she hears the contrast.
static const EGVariant kGull[] = {
	{ "seagull.in", 1.0, YES },     // in the boat (the first demo also shows how to play)
	{ "seagull.on", 1.0, NO },      // on the bridge
	{ "seagull.top", 1.4, NO },     // on top of the lighthouse
	{ "seagull.under", 1.9, YES },  // under the bridge
	{ "seagull.next", 2.4, YES },   // next to the lighthouse
	{ "seagull.bottom", 3.0, YES }, // at the bottom of the lighthouse
	{ "seagull.behind", 3.5, YES }, // behind the lighthouse
};

static NSString *const kSpotVoice[EGSpotCount] = {
	@"harbor_gull_in_boat", @"harbor_gull_on_bridge", @"harbor_gull_top", @"harbor_gull_under_bridge",
	@"harbor_gull_next", @"harbor_gull_bottom", @"harbor_gull_behind" };
// On success, the key word first: "Behind! The seagull is behind the lighthouse."
static NSString *const kSpotEcho[EGSpotCount] = {
	@"harbor_echo_in_boat", @"harbor_echo_on_bridge", @"harbor_echo_top", @"harbor_echo_under_bridge",
	@"harbor_echo_next", @"harbor_echo_bottom", @"harbor_echo_behind" };
// What the word means, for demos and after a miss.
static NSString *const kSpotMeaning[EGSpotCount] = {
	@"harbor_mean_in_boat", @"harbor_mean_on_bridge", @"harbor_mean_top", @"harbor_mean_under_bridge",
	@"harbor_mean_next", @"harbor_mean_bottom", @"harbor_mean_behind" };

// The word that differs by one idea: on / under the bridge, top / bottom, next to / behind.
static int Partner(int spot) {
	switch (spot) {
		case EGSpotOnBridge: return EGSpotUnderBridge;
		case EGSpotUnderBridge: return EGSpotOnBridge;
		case EGSpotTop: return EGSpotBottom;
		case EGSpotBottom: return EGSpotTop;
		case EGSpotNext: return EGSpotBehind;
		case EGSpotBehind: return EGSpotNext;
		default: return EGSpotNext;
	}
}

@implementation EGHarborScene (Seagull)

+ (const EGVariant *)seagullVariants:(int *)count {
	*count = sizeof(kGull) / sizeof(kGull[0]);
	return kGull;
}

- (void)buildSeagullWorld {
	SKSpriteNode *island = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene islandTexture]];
	island.position = CGPointMake(470, 255);
	island.zPosition = 1;
	_lighthouse = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene lighthouseTexture]];
	_lighthouse.position = CGPointMake(470, 430);
	_lighthouse.zPosition = 2;
	_rowboat = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene rowboatTexture]];
	_rowboat.position = CGPointMake(170, 290);
	_rowboat.zPosition = 4;
	_bridge = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene bridgeTexture]];
	_bridge.position = CGPointMake(810, 305);
	_bridge.zPosition = 2;
	_landmarks = @[ island, _lighthouse, _rowboat, _bridge ];
	for (SKSpriteNode *n in _landmarks) {
		n.hidden = YES;
		[self addChild:n];
	}

	_gull = [EGPiece node];
	_gull.body = [SKNode node];
	[_gull addChild:_gull.body];
	_gull.hull = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene gullTexture]];
	[_gull.body addChild:_gull.hull];
	_wing = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene wingTexture]];
	_wing.anchorPoint = CGPointMake(0.1, 0.5);
	_wing.xScale = -1; // folded back over the tail
	_wing.position = CGPointMake(6, 4);
	[_gull.body addChild:_wing];
	_gull.home = kGullHome;
	_gull.homeScale = 1;
	_gull.hidden = YES;
	_gull.zPosition = 10;
	[self addChild:_gull];
}

- (void)flap:(int)beats {
	[_wing removeAllActions];
	SKAction *beat = [SKAction sequence:@[ [SKAction rotateToAngle:0.7 duration:0.08], [SKAction rotateToAngle:-0.35 duration:0.1] ]];
	[_wing runAction:[SKAction sequence:@[ [SKAction repeatAction:beat count:beats], [SKAction rotateToAngle:0 duration:0.1] ]]];
	[EGSound play:@"harbor_flap" volume:0.6];
}

- (void)flyGull:(CGPoint)to duration:(NSTimeInterval)d {
	SKAction *fly = [SKAction moveTo:to duration:d];
	fly.timingMode = SKActionTimingEaseInEaseOut;
	[_gull runAction:fly withKey:@"move"];
	[self flap:(int)(d / 0.18) + 1];
}

- (void)seagullStart {
	_roundLen = 4;
	_prevSpot = -1;
	[_plan removeAllObjects];
	// Every spot is a target so a drop in the wrong one is noticed (and explained).
	[self addTarget:CGPointMake(170, 318) radius:100 rest:CGPointMake(166, 346) key:EGSpotInBoat node:_rowboat];
	[self addTarget:CGPointMake(810, 450) radius:85 rest:CGPointMake(810, 458) key:EGSpotOnBridge node:_bridge];
	[self addTarget:CGPointMake(470, 648) radius:85 rest:CGPointMake(470, 650) key:EGSpotTop node:_lighthouse];
	[self addTarget:CGPointMake(810, 265) radius:72 rest:CGPointMake(810, 258) key:EGSpotUnderBridge node:_bridge];
	[self addTarget:CGPointMake(605, 430) radius:75 rest:CGPointMake(605, 430) key:EGSpotNext node:_lighthouse];
	[self addTarget:CGPointMake(335, 430) radius:75 rest:CGPointMake(335, 430) key:EGSpotNext node:_lighthouse];
	[self addTarget:CGPointMake(470, 292) radius:80 rest:CGPointMake(470, 302) key:EGSpotBottom node:_lighthouse];
	[self addTarget:CGPointMake(470, 455) radius:60 rest:CGPointMake(512, 452) key:EGSpotBehind node:_lighthouse];

	for (SKNode *n in _landmarks) {
		n.alpha = 0;
		[n runAction:[SKAction fadeInWithDuration:0.6]];
	}
	[_gull removeAllActions];
	_gull.zPosition = 10;
	_gull.position = CGPointMake(-100, 620);
	_gull.placed = NO;
	_gull.misses = 0;
	[self flyGull:kGullHome duration:1.6];
	[self after:1.7 run:^{ [EGSound play:@"harbor_gull"]; }];
	_busy = YES;
	[self speak:@[ @"harbor_gull_intro" ] after:1.9];
	__weak EGHarborScene *ws = self;
	[self after:4.2 run:^{ [ws seagullNextTrial]; }];
}

// The words she has unlocked: the newest comes up often, from level 4 prompts come in
// contrasting pairs, and a word waiting to be taught never sneaks in untaught.
- (int)seagullChooseWord:(CGFloat)L {
	if (_plan.count) {
		int w = _plan[0].intValue;
		[_plan removeObjectAtIndex:0];
		return w;
	}
	int unlocked = 0;
	for (int i = 0; i < EGSpotCount; i++) if (kGull[i].at <= L + 1e-6) unlocked = i + 1;
	unlocked = MAX(2, unlocked);
	NSMutableArray<NSNumber *> *ok = [NSMutableArray array];
	for (int i = 0; i < unlocked; i++)
		if (i != _prevSpot && (_demos == 0 || i == _taughtNow || ![self wantsDemo:i])) [ok addObject:@(i)];
	if (!ok.count) return 0;
	int partner = _prevSpot >= 0 ? Partner(_prevSpot) : -1;
	if (L >= 4 && partner >= 0 && arc4random_uniform(2) && [ok containsObject:@(partner)]) return partner;
	int newest = unlocked - 1;
	if (EGRand(0, 1) < 0.35 && [ok containsObject:@(newest)]) return newest;
	return [ok[arc4random_uniform((uint32_t)ok.count)] intValue];
}

- (void)seagullNextTrial {
	[_pieces removeAllObjects];
	[_pieces addObject:_gull];
	BOOL demo = [self beginTrial];
	if (demo) {
		// Repeat the new word twice more this round, with a contrasting one in between.
		int other = Partner(_variant);
		if (kGull[other].at > _L + 1e-6 || [self wantsDemo:other]) other = _variant == EGSpotOnBridge ? EGSpotInBoat : EGSpotOnBridge;
		[_plan setArray:@[ @(other), @(_variant) ]];
	}
	_spot = (EGSpot)_variant;
	_prevSpot = _spot;
	_gull.key = _spot;
	_gull.placed = NO;
	_gull.misses = 0;
	[self beginItem];
	if (demo) [self seagullDemo];
	else [self seagullAsk];
}

- (void)seagullAsk {
	_busy = NO;
	_idle = 0;
	_gull.placed = NO; // the demo landed it; it is hers to move now
	_gull.misses = 0;
	[self beginItem];
	[self speak:_guided ? @[ @"harbor_your_turn", kSpotVoice[_spot] ] : @[ kSpotVoice[_spot] ] after:0];
	// Support fades with the level: a glow on the place from the start (part of the easy task),
	// then a glow that comes only if she waits (a hint), then none until a miss.
	if (_guided || _P < 1.8) [self ringTargetsForKey:_spot persistent:YES];
	else if (_P < 3.2) _autoHintAt = 3 + 6 * EGRamp(_P, 1.8, 3.2);
}

// I do: "Watch me!" and the hand carries the gull to the place.
- (void)seagullDemo {
	_demoing = YES;
	_busy = YES;
	EGTarget *t = [self openTargetForKey:_spot];
	if (!t) {
		[self demoDoneAfter:0];
		return;
	}
	NSTimeInterval go = [self speak:@[ _demos > 1 ? @"harbor_watch_again" : @"harbor_watch" ] after:0.2];
	__weak EGHarborScene *ws = self;
	__weak EGPiece *wg = _gull;
	[self handCarry:_gull to:t after:go - 0.5 pickup:nil done:^{
		EGPiece *g = wg;
		if (g) [ws land:g on:t];
	}];
}

- (void)seagullAfterDemo {
	[self seagullAsk];
}

- (void)seagullPicked:(EGPiece *)p {
	[self flap:4];
}

- (void)seagullPlaced:(EGPiece *)p target:(EGTarget *)t {
	[self hideRings];
	_gull.placed = YES;
	_busy = YES;
	// Hide behind the tower, or sit low in the boat.
	_gull.zPosition = _spot == EGSpotBehind ? 1.5 : _spot == EGSpotInBoat ? 3.5 : 12;
	[self flap:_spot == EGSpotNext ? 14 : 3];
	[self bounce:t.node];
	[self burstAt:t.rest color:EGRGB(255, 240, 150) count:8];
	[EGSound play:@"sparkle"];
	[EGSound play:@"harbor_gull" volume:0.7];
	BOOL demo = _demoing;
	NSArray *lines = demo ? @[ kSpotEcho[_spot], kSpotMeaning[_spot] ] : @[ kSpotEcho[_spot] ];
	NSTimeInterval stay = MAX(2.8, [self speak:lines after:0.4] + 0.2);
	if (!demo) [self endTrial];
	__weak EGHarborScene *ws = self;
	[self after:stay run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		s->_gull.zPosition = 10;
		[s flyGull:kGullHome duration:0.9];
	}];
	if (demo) {
		[self demoDoneAfter:stay + 1.0];
		return;
	}
	[self after:stay + 1.0 run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		if (s->_stage < s->_roundLen) [s seagullNextTrial];
		else [s finishRound];
	}];
}

// Say what the word means, then the prompt again; the place glows.
- (void)seagullWrong:(EGPiece *)p target:(EGTarget *)t {
	NSTimeInterval end = [self speak:@[ kSpotMeaning[_spot], kSpotVoice[_spot] ] after:0.5];
	[self ringTargetsForKey:_spot persistent:_guided || _P < 1.8];
	if (_itemMisses >= 2) [self showAnswer:_gull to:[self openTargetForKey:_spot] after:end];
}

- (void)seagullNudge:(int)level {
	if (level == 2) {
		[self noteHint];
		[self speak:@[ kSpotMeaning[_spot], kSpotVoice[_spot] ] after:0];
		[self ringTargetsForKey:_spot persistent:YES];
	} else {
		[self speak:@[ kSpotVoice[_spot] ] after:0];
	}
	[self wiggle:_gull.body];
}

- (void)seagullAutoHint {
	[self noteHint];
	[self ringTargetsForKey:_spot persistent:YES];
}

- (EGPiece *)seagullAnswerPiece {
	return _gull;
}

- (EGTarget *)seagullAnswerTarget:(EGPiece *)p {
	return [self openTargetForKey:_spot];
}

@end

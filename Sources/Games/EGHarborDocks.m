#import "EGHarborInternal.h"

// Docks: drag each cargo boat to the dock whose sign shows the same shape as its crate.
// One trial is one board of 3-4 boats. A round is two boards, or three when a rule is taught
// (the hand docks the first boat, she docks the rest with the right dock glowing, then two more).
//
// Rules, in the order they unlock. Each new one is demonstrated, and only one thing changes at a
// time: new shapes (rectangle and oval, later diamond and hexagon), turned crates and
// look-alike pairs each arrive at a different level.
static const EGVariant kDocks[] = {
	{ "docks.match", 1.0, YES },     // shape and colour both match (redundant cues)
	{ "docks.shape", 1.7, YES },     // shape only: white docks, unrelated hull colours
	{ "docks.turned", 2.6, YES },    // crates turned and resized: a tipped triangle is still a triangle
	{ "docks.lookalike", 3.3, YES }, // a look-alike pair side by side: square/rectangle, circle/oval...
	{ "docks.both", 4.0, YES },      // colour AND shape on a 2x2 grid: every wrong dock shares one
};
enum { DMatch, DShape, DTurned, DLookalike, DBoth };

static const int kPairs[4][2] = { { EGShapeSquare, EGShapeRectangle }, { EGShapeCircle, EGShapeOval },
	{ EGShapeTriangle, EGShapeDiamond }, { EGShapeHexagon, EGShapeCircle } };
// What tells each pair apart, said when she mixes them up (and in the look-alike demo).
static NSString *const kPairLine[4] = { @"harbor_la_square", @"harbor_la_circle", @"harbor_la_triangle", @"harbor_la_hexagon" };

static int PairIndex(int a, int b) {
	for (int i = 0; i < 4; i++)
		if ((kPairs[i][0] == a && kPairs[i][1] == b) || (kPairs[i][0] == b && kPairs[i][1] == a)) return i;
	return -1;
}

@implementation EGHarborScene (Docks)

+ (const EGVariant *)docksVariants:(int *)count {
	*count = sizeof(kDocks) / sizeof(kDocks[0]);
	return kDocks;
}

- (void)docksStart {
	_roundLen = 2;
	[self docksNextTrial];
}

- (void)docksNextTrial {
	BOOL demo = [self beginTrial];
	int v = _variant;
	CGFloat P = _P;
	BOOL teaching = v == _taughtNow;
	BOOL both = v == DBoth;

	// Smooth knobs: a fourth boat, more shapes, how far crates turn, how often a look-alike pair shows.
	int n;
	if (both) n = teaching ? 4 : (EGRand(0, 1) < 0.5 + 0.5 * EGRamp(P, 4.3, 5) ? 4 : 3);
	else if (v <= DShape) n = EGRand(0, 1) < EGRamp(P, 2.0, 3.0) ? 4 : 3;
	else n = teaching ? 4 : (EGRand(0, 1) < 0.4 + 0.6 * EGRamp(P, 2.6, 3.4) ? 4 : 3);
	int pool = v == DMatch ? 5 : 5 + (int)lround(2 * EGRamp(P, 1.7, 2.5));
	if (v >= DLookalike && !teaching) pool += (int)lround(2 * EGRamp(P, 3.8, 4.5));
	if (both && teaching) pool = 5;
	CGFloat maxTurn = 0;
	if (v == DTurned) maxTurn = teaching ? 0.75 : 0.35 + 0.55 * EGRamp(P, 2.6, 3.4);
	else if (v == DLookalike && !teaching) maxTurn = 0.6 * EGRamp(P, 3.6, 4.3);
	else if (both && !teaching) maxTurn = 0.6 * EGRamp(P, 4.4, 5.0);
	CGFloat pPair = v == DLookalike ? (teaching ? 1 : 0.7) : both ? 0.4 * EGRamp(P, 4.4, 5.0) : 0;

	NSMutableArray<NSNumber *> *shapes = HarborShuffled(HarborRange(pool));
	int pair = -1;
	if (EGRand(0, 1) < pPair) {
		NSMutableArray<NSNumber *> *ok = [NSMutableArray array];
		for (int i = 0; i < 4; i++) if (kPairs[i][0] < pool && kPairs[i][1] < pool) [ok addObject:@(i)];
		if (ok.count) {
			// Put the pair first so both are on the board and the child has to look closely.
			pair = [ok[arc4random_uniform((uint32_t)ok.count)] intValue];
			[shapes removeObject:@(kPairs[pair][0])];
			[shapes removeObject:@(kPairs[pair][1])];
			[shapes insertObject:@(kPairs[pair][1]) atIndex:0];
			[shapes insertObject:@(kPairs[pair][0]) atIndex:0];
		}
	}
	_docksPair = pair;
	_docksTurn = maxTurn;
	_docksBoth = both;
	_docksColored = v == DMatch || both; // docks show colour only when colour is a cue

	NSArray<NSNumber *> *colors = HarborShuffled(HarborRange(kColorCount));
	// Each combo is shape | color << 8.
	NSMutableArray<NSNumber *> *combos = [NSMutableArray array];
	if (both) {
		for (int s = 0; s < 2; s++)
			for (int c = 0; c < 2; c++) [combos addObject:@([shapes[s] intValue] | [colors[c] intValue] << 8)];
		combos = [[HarborShuffled(combos) subarrayWithRange:NSMakeRange(0, n)] mutableCopy];
	} else {
		for (int i = 0; i < n; i++) [combos addObject:@([shapes[i] intValue] | [colors[i] intValue] << 8)];
	}
	NSArray *dockOrder = HarborShuffled(combos), *boatOrder = HarborShuffled(combos);
	CGFloat spacing = self.size.width / n;
	for (int i = 0; i < n; i++) {
		int combo = [dockOrder[i] intValue], shape = combo & 0xff, color = combo >> 8;
		SKSpriteNode *dock = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene dockTexture:_docksColored ? color : -1 sign:YES]];
		dock.position = CGPointMake(spacing * (i + 0.5), kDockY);
		SKSpriteNode *sign = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene shapeTexture:shape]];
		sign.colorBlendFactor = 1;
		sign.color = _docksColored ? HarborColor(color) : HarborNavy();
		sign.position = CGPointMake(0, 53);
		[sign setScale:1.12];
		[dock addChild:sign];
		[self addChild:dock];
		[_props addObject:dock];
		[self addTarget:dock.position radius:MIN(150, spacing * 0.6) rest:CGPointMake(dock.position.x, kDockY + 5)
			key:both ? combo : shape node:dock];
	}
	_demoPiece = nil;
	for (int i = 0; i < n; i++) {
		int combo = [boatOrder[i] intValue], shape = combo & 0xff, color = combo >> 8;
		// Shape-only rules give each boat an unrelated hull colour and a navy shape.
		int hull = _docksColored ? color : [colors[(i + 3) % kColorCount] intValue];
		EGPiece *p = [self boatWithColor:hull shape:shape emblemColor:_docksColored ? HarborColor(color) : HarborNavy()];
		p.key = both ? combo : shape;
		p.pitch = 1 + i;
		if (maxTurn > 0) {
			// Turned and resized crates: pointy shapes turn the most, a circle not at all.
			CGFloat k = (shape == EGShapeTriangle || shape == EGShapeHeart || shape == EGShapeStar) ? 1 : shape == EGShapeCircle ? 0 : 0.55;
			p.emblem.zRotation = (arc4random_uniform(2) ? 1 : -1) * EGRand(0.5, 1) * maxTurn * k;
			[p.emblem setScale:EGRand(0.8, 1.05)];
		}
		p.home = CGPointMake(spacing * (i + 0.5) + EGRand(-25, 25), kWaterY + EGRand(-25, 25));
		[_pieces addObject:p];
		[self sailIn:p index:i];
	}
	// The hand docks the boat that shows the new rule best: the most tipped crate, or one of the
	// look-alike pair.
	CGFloat bestScore = -1;
	for (EGPiece *p in _pieces) {
		CGFloat score = v == DTurned ? fabs(p.emblem.zRotation) : (pair >= 0 && p.shape == kPairs[pair][0]) ? 1 : 0;
		if (score > bestScore) { bestScore = score; _demoPiece = p; }
	}
	if (v == DTurned && teaching && _demoPiece.shape != EGShapeCircle && fabs(_demoPiece.emblem.zRotation) < 0.5)
		_demoPiece.emblem.zRotation = arc4random_uniform(2) ? 0.7 : -0.7;
	[EGSound play:@"harbor_horn2"];
	[self beginItem];
	if (demo) {
		_busy = YES;
		__weak EGHarborScene *ws = self;
		[self after:1.9 run:^{ [ws docksDemo]; }];
	} else {
		[self readyAfter:1.9 lines:[self docksPromptLines:_stage == 0]];
	}
}

- (NSString *)docksRuleLine {
	return _docksBoth ? @"harbor_docks_both" : _docksColored ? @"harbor_docks_intro" : @"harbor_docks_shape";
}

// The prompt explains the rule. The first board of a round also points out what is tricky.
- (NSArray<NSString *> *)docksPromptLines:(BOOL)fresh {
	NSMutableArray *lines = [NSMutableArray arrayWithObject:[self docksRuleLine]];
	if (fresh && _docksTurn > 0.3) [lines addObject:@"harbor_turned_intro"];
	if (fresh && _docksPair >= 0) [lines addObject:@"harbor_lookalike_intro"];
	return lines;
}

// What the boat is: "Triangle!", or "red... star!" when colour matters too.
- (NSArray<NSString *> *)docksNames:(EGPiece *)p {
	if (_docksBoth) return @[ HarborColorChant(p.key >> 8), HarborShapeWord(p.shape) ];
	return @[ HarborShapeWord(p.shape) ];
}

// I do: "Some shapes are tipped over... Watch me!" and the hand docks one boat.
- (void)docksDemo {
	_demoing = YES;
	EGPiece *p = _demoPiece ?: [self firstOpenPiece];
	EGTarget *t = p ? [self openTargetForKey:p.key] : nil;
	if (!t) {
		[self demoDoneAfter:0];
		return;
	}
	NSMutableArray *intro = [NSMutableArray array];
	if (_demos > 1) [intro addObject:@"harbor_watch_again"];
	[intro addObject:_variant == DTurned ? @"harbor_turned_intro" : _variant == DLookalike ? @"harbor_lookalike_intro" : [self docksRuleLine]];
	if (_demos <= 1) [intro addObject:@"harbor_watch"];
	NSTimeInterval go = [self speak:intro after:0];
	NSArray *names = [self docksNames:p];
	__weak EGHarborScene *ws = self;
	__weak EGPiece *wp = p;
	[self handCarry:p to:t after:go - 0.6 pickup:^{ [ws speak:names after:0.1]; } done:^{
		EGPiece *q = wp;
		if (q) [ws land:q on:t];
	}];
}

// We do: her turn, and whichever boat she picks up, its dock glows.
- (void)docksAfterDemo {
	[self beginItem];
	[self readyAfter:0 lines:@[ @"harbor_your_turn", _docksBoth ? @"harbor_both_hint" : @"harbor_find_same" ]];
	for (EGPiece *p in _pieces) if (!p.placed) [self wiggle:p.body];
}

- (void)docksPicked:(EGPiece *)p {
	[self hush];
	[self speak:[self docksNames:p] after:0]; // name it as she picks it up
	if (_guided) [self ringTargetsForKey:p.key persistent:YES];
}

- (void)docksPlaced:(EGPiece *)p target:(EGTarget *)t {
	[EGSound play:HarborHorn(p.pitch)];
	[EGSound play:@"sparkle"];
	[self burstAt:t.rest color:HarborColor(p.color) count:12];
	[self bounce:t.node];
	// Say the key word again at the moment of success: "Triangle! Same shape!"
	NSMutableArray *lines = [[self docksNames:p] mutableCopy];
	NSString *rule = _docksBoth ? @"harbor_both_hint" : @"harbor_same_shape";
	if (_demoing) {
		if (_variant == DLookalike && _docksPair >= 0) [lines addObject:kPairLine[_docksPair]];
		else if (_variant == DTurned) [lines addObject:@"harbor_still_same"];
		else [lines addObject:rule];
		[self demoDoneAfter:[self speak:lines after:0.35] + 0.2];
		return;
	}
	if (_guided || arc4random_uniform(2)) [lines addObject:rule];
	else {
		NSArray *praise = @[ @"toot", @"yay", @"great_job", @"hooray" ];
		[lines addObject:praise[arc4random_uniform((uint32_t)praise.count)]];
	}
	[self speak:lines after:0.35];
	if ([self firstOpenPiece]) {
		[self beginItem];
		if (_guided) for (EGPiece *o in _pieces) if (!o.placed) [self wiggle:o.body];
		return;
	}
	[self endTrial];
	if (_stage < _roundLen) [self nextBoardAfter:2.0];
	else [self finishRound];
}

// Re-explain the rule, not just the action: what tells a look-alike apart, that a tipped shape
// is the same shape, or that colour and shape must both match.
- (void)docksWrong:(EGPiece *)p target:(EGTarget *)t {
	int pr = PairIndex(p.shape, t.key & 0xff);
	NSMutableArray *lines = [[self docksNames:p] mutableCopy];
	if (pr >= 0) [lines addObject:kPairLine[pr]];
	else if (_docksBoth) [lines addObject:@"harbor_both_hint"];
	else if (fabs(p.emblem.zRotation) > 0.25) [lines addObject:@"harbor_still_same"];
	else [lines addObject:@"harbor_find_same"];
	NSTimeInterval end = [self speak:lines after:0.5];
	[self ringTargetsForKey:p.key persistent:_guided];
	if (p.misses >= 2) [self showAnswer:p to:[self openTargetForKey:p.key] after:end];
}

- (void)docksNudge:(int)level {
	EGPiece *p = [self docksAnswerPiece];
	if (level == 2 && p) {
		[self noteHint];
		[self speak:[[self docksNames:p] arrayByAddingObject:_docksBoth ? @"harbor_both_hint" : @"harbor_find_same"] after:0];
		[self ringTargetsForKey:p.key persistent:NO];
	} else {
		[self speak:@[ [self docksRuleLine] ] after:0];
	}
	if (p) [self wiggle:p.body];
}

- (void)docksAutoHint {
}

- (EGPiece *)docksAnswerPiece {
	if (_lastTouched && !_lastTouched.placed && [_pieces containsObject:_lastTouched]) return _lastTouched;
	return [self firstOpenPiece];
}

- (EGTarget *)docksAnswerTarget:(EGPiece *)p {
	return [self openTargetForKey:p.key];
}

@end

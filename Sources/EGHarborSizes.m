#import "EGHarborInternal.h"

// Sizes: put the boats in their berths, from small to big. One trial is one line of boats; a
// round is two lines, or three when a rule is taught (the hand berths the smallest boat first).
static const EGVariant kSizes[] = {
	{ "sizes.fit", 1.0, YES },    // each berth shows its boat's outline: size matching
	{ "sizes.fit4", 1.6, NO },    // the same with four boats
	{ "sizes.order", 2.3, YES },  // plain berths; only a little boat on each sign grows left to right
	{ "sizes.order4", 3.0, NO },  // four boats
	{ "sizes.close", 3.8, NO },   // four boats whose sizes creep closer together with the level
};

@implementation EGHarborScene (Sizes)

+ (const EGVariant *)sizesVariants:(int *)count {
	*count = sizeof(kSizes) / sizeof(kSizes[0]);
	return kSizes;
}

- (void)sizesStart {
	_roundLen = 2;
	[self sizesNextTrial];
}

- (void)sizesNextTrial {
	BOOL demo = [self beginTrial];
	int v = _variant;
	int n = (v == 1 || v >= 3) ? 4 : 3;
	_outlines = v <= 1;
	// Sizes spread evenly from the smallest to 1.0; at the top rule the smallest grows, so
	// neighbours get harder to tell apart.
	CGFloat close = v == 4 ? 0.4 + 0.6 * EGRamp(_P, 3.8, 5) : 0;
	CGFloat smallest = n == 3 ? 0.5 + 0.12 * close : 0.45 + 0.13 * close;
	CGFloat scales[4];
	for (int r = 0; r < n; r++) scales[r] = smallest + (1 - smallest) * r / (n - 1);
	int color = arc4random_uniform(kColorCount);
	CGFloat spacing = self.size.width / n;
	for (int r = 0; r < n; r++) {
		SKSpriteNode *dock = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene dockTexture:-1 sign:!_outlines]];
		dock.position = CGPointMake(spacing * (r + 0.5), kDockY);
		CGPoint rest = CGPointMake(dock.position.x, kDockY - 74 + 79 * scales[r]);
		SKSpriteNode *ghost = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene ghostTexture]];
		if (_outlines) {
			// The berth shows the boat's own outline: a size match, no ordering needed yet.
			ghost.alpha = 0.45;
			[ghost setScale:scales[r]];
			ghost.position = CGPointMake(0, rest.y - kDockY);
		} else {
			// Only a little boat on each sign, growing left to right.
			ghost.colorBlendFactor = 1;
			ghost.color = HarborNavy();
			[ghost setScale:0.14 + 0.22 * r / (n - 1)];
			ghost.position = CGPointMake(0, 51);
		}
		[dock addChild:ghost];
		[self addChild:dock];
		[_props addObject:dock];
		[[self addTarget:dock.position radius:MIN(140, spacing * 0.55) rest:rest key:r node:dock] setRestScale:scales[r]];
	}
	NSArray *order = HarborShuffled(HarborRange(n));
	for (int i = 0; i < n; i++) {
		int r = [order[i] intValue];
		EGPiece *p = [self boatWithColor:color shape:kNoShape emblemColor:nil];
		p.key = r;
		p.pitch = 4 - r; // small boats toot high, big boats low
		p.homeScale = scales[r];
		[p setScale:scales[r]];
		p.home = CGPointMake(spacing * (i + 0.5) + EGRand(-20, 20), kWaterY + EGRand(-20, 20));
		[_pieces addObject:p];
		[self sailIn:p index:i];
	}
	[EGSound play:@"harbor_horn2"];
	[self beginItem];
	if (demo) {
		_busy = YES;
		__weak EGHarborScene *ws = self;
		[self after:1.9 run:^{ [ws sizesDemo]; }];
	} else {
		[self readyAfter:1.9 lines:@[ _outlines ? @"harbor_sizes_fit" : @"harbor_sizes_intro" ]];
	}
}

- (EGPiece *)sizesPieceForKey:(int)key {
	for (EGPiece *p in _pieces) if (p.key == key && !p.placed) return p;
	return nil;
}

// The leftmost empty berth: where the next boat goes when lining up small to big.
- (EGTarget *)sizesNextBerth {
	for (EGTarget *t in _targets) if (!t.filled) return t;
	return nil;
}

- (NSString *)sizesWord:(int)rank {
	return rank == 0 ? @"harbor_sz_small" : rank == (int)_targets.count - 1 ? @"harbor_sz_biggest" : @"harbor_sz_bigger";
}

- (NSString *)sizesRuleLine {
	return _outlines ? @"harbor_sizes_look" : @"harbor_sizes_rule";
}

// We do, plain berths: the next berth in the line glows and its boat wiggles.
- (void)sizesGuideNext {
	EGTarget *t = [self sizesNextBerth];
	if (!t) return;
	[self ringTargetsForKey:t.key persistent:YES];
	EGPiece *p = [self sizesPieceForKey:t.key];
	if (p) [self wiggle:p.body];
}

// I do: the hand berths the smallest boat. "The smallest boat goes first. Watch me!"
- (void)sizesDemo {
	_demoing = YES;
	EGPiece *p = [self sizesPieceForKey:0];
	EGTarget *t = [self openTargetForKey:0];
	if (!p || !t) {
		[self demoDoneAfter:0];
		return;
	}
	NSMutableArray *intro = [NSMutableArray array];
	if (_demos > 1) [intro addObject:@"harbor_watch_again"];
	[intro addObject:_outlines ? @"harbor_sizes_fit" : @"harbor_sizes_rule"];
	if (_demos <= 1) [intro addObject:@"harbor_watch"];
	NSTimeInterval go = [self speak:intro after:0];
	__weak EGHarborScene *ws = self;
	__weak EGPiece *wp = p;
	[self handCarry:p to:t after:go - 0.6 pickup:nil done:^{
		EGPiece *q = wp;
		if (q) [ws land:q on:t];
	}];
}

- (void)sizesAfterDemo {
	[self beginItem];
	[self readyAfter:0 lines:@[ @"harbor_your_turn", _outlines ? @"harbor_sizes_look" : @"harbor_sizes_next" ]];
	if (!_outlines) [self sizesGuideNext];
}

- (void)sizesPicked:(EGPiece *)p {
	if (_guided) [self ringTargetsForKey:p.key persistent:YES];
}

- (void)sizesPlaced:(EGPiece *)p target:(EGTarget *)t {
	[EGSound play:HarborHorn(p.pitch)];
	[self burstAt:t.rest color:[UIColor whiteColor] count:8];
	[self bounce:t.node];
	NSString *word = [self sizesWord:p.key]; // "Small!", "Bigger!", "Biggest!"
	if (_demoing) {
		NSArray *lines = _outlines ? @[ word, @"harbor_same_size" ] : @[ word, @"harbor_sizes_next" ];
		[self demoDoneAfter:[self speak:lines after:0.3] + 0.2];
		return;
	}
	[self speak:@[ word ] after:0.3];
	if ([self firstOpenPiece]) {
		[self beginItem];
		if (_guided && !_outlines) [self sizesGuideNext];
		return;
	}
	// The finished line toots from small to big.
	_busy = YES;
	NSArray *line = [_pieces sortedArrayUsingComparator:^NSComparisonResult(EGPiece *a, EGPiece *b) {
		return a.key < b.key ? NSOrderedAscending : a.key > b.key ? NSOrderedDescending : NSOrderedSame;
	}];
	__weak EGHarborScene *ws = self;
	for (NSUInteger i = 0; i < line.count; i++) {
		__weak EGPiece *b = line[i];
		NSString *horn = HarborHorn([line[i] pitch]);
		[self after:1.0 + i * 0.45 run:^{
			[ws bounce:b.body];
			[EGSound play:horn volume:0.8];
		}];
	}
	[self speak:@[ @"harbor_small_big" ] after:1.2 + line.count * 0.45];
	[self endTrial];
	if (_stage < _roundLen) [self nextBoardAfter:3.6 + line.count * 0.45];
	else [self after:1.6 + line.count * 0.45 run:^{ [ws finishRound]; }];
}

- (void)sizesWrong:(EGPiece *)p target:(EGTarget *)t {
	NSTimeInterval end = [self speak:@[ [self sizesRuleLine] ] after:0.5];
	[self ringTargetsForKey:p.key persistent:_guided];
	if (p.misses >= 2) [self showAnswer:p to:[self openTargetForKey:p.key] after:end];
}

- (void)sizesNudge:(int)level {
	EGPiece *p = [self sizesAnswerPiece];
	if (level == 2 && p) {
		[self noteHint];
		[self speak:@[ [self sizesRuleLine] ] after:0];
		[self ringTargetsForKey:p.key persistent:NO];
	} else {
		[self speak:@[ _outlines ? @"harbor_sizes_fit" : @"harbor_sizes_intro" ] after:0];
	}
	if (p) [self wiggle:p.body];
}

- (void)sizesAutoHint {
}

- (EGPiece *)sizesAnswerPiece {
	if (!_outlines) {
		EGTarget *t = [self sizesNextBerth];
		EGPiece *p = t ? [self sizesPieceForKey:t.key] : nil;
		if (p) return p;
	}
	if (_lastTouched && !_lastTouched.placed && [_pieces containsObject:_lastTouched]) return _lastTouched;
	return [self firstOpenPiece];
}

- (EGTarget *)sizesAnswerTarget:(EGPiece *)p {
	return [self openTargetForKey:p.key];
}

@end

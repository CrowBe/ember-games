#import "EGHarborInternal.h"

// Parade: a row of boats makes a pattern and the empty last slot pulses; drag the boat that comes
// next. One trial is one puzzle; a round is four. Each look has its own horn note and its own word,
// so the pattern can be heard and said as well as seen ("red, blue, blue ... red, blue, blue").
//
// A new rule is taught as a worked example first: the hand points along the row while the voice
// reads it in groups, then fetches the answer ("Red comes next!"). Her next puzzle uses the same
// rule with the pattern read aloud and the hand at the gap, and the round stays on that rule.
static const EGVariant kParade[] = {
	{ "parade.ab", 1.0, YES },         // AB by colour
	{ "parade.ab_shape", 1.6, YES },   // AB by shape (one colour)
	{ "parade.abb", 2.3, YES },        // ABB by colour
	{ "parade.aab", 2.8, YES },        // AAB by colour
	{ "parade.aabb", 3.3, YES },       // AABB by colour
	{ "parade.abc", 3.8, YES },        // ABC by colour
	{ "parade.abb_shape", 4.3, YES },  // ABB or AAB by shape
	{ "parade.long_shape", 4.7, YES }, // AABB or ABC by shape
};

static const int kLookPitch[4] = { 2, 4, 0, 3 };

@implementation EGHarborScene (Parade)

+ (const EGVariant *)paradeVariants:(int *)count {
	*count = sizeof(kParade) / sizeof(kParade[0]);
	return kParade;
}

- (CGFloat)slotX:(int)i of:(int)total {
	CGFloat spacing = total >= 8 ? 112 : 125;
	return self.size.width / 2 + (i - (total - 1) / 2.0) * spacing;
}

- (void)paradeStart {
	_roundLen = 4;
	[self paradeNextTrial];
}

- (void)paradeNextTrial {
	BOOL demo = [self beginTrial];
	[self paradeBuild:demo];
	if (demo) [self paradeDemo];
	else [self paradeAsk];
}

// Still learning this rule: read the pattern aloud in groups instead of just tooting it.
- (BOOL)paradeNewish {
	int n;
	const EGVariant *v = [self variants:&n];
	return _guided || _P - v[_variant].at < 0.8;
}

// Lay out a puzzle for the current rule. A plain puzzle (for demos) always ends on a whole number
// of repeats; harder ones can stop mid-unit, so the answer is not always the first look.
- (void)paradeBuild:(BOOL)plain {
	int v = _variant;
	int n;
	const EGVariant *table = [self variants:&n];
	NSString *unit;
	switch (v) {
		case 0: case 1: unit = @"AB"; break;
		case 2: unit = @"ABB"; break;
		case 3: unit = @"AAB"; break;
		case 4: unit = @"AABB"; break;
		case 5: unit = @"ABC"; break;
		case 6: unit = arc4random_uniform(2) ? @"ABB" : @"AAB"; break;
		default: unit = arc4random_uniform(2) ? @"AABB" : @"ABC"; break;
	}
	BOOL byShape = v == 1 || v >= 6;
	int u = (int)unit.length;
	int shown = u == 2 ? 5 : u == 3 ? 6 : 7;
	CGFloat at = table[v].at;
	if (!plain && EGRand(0, 1) < 0.5 * EGRamp(_P, at + 0.6, at + 1.4))
		shown = u == 2 ? 4 : u == 3 ? (arc4random_uniform(2) ? 5 : 7) : 6;
	int total = shown + 1;
	int choices = (v == 0 && _P < 1.4) ? 2 : 3;
	_unitLen = u;
	_byShape = byShape;

	// Four distinct looks: A, B, C and one spare for the choices.
	NSArray *colors = HarborShuffled(HarborRange(kColorCount));
	NSArray *shapes = HarborShuffled(HarborRange(7));
	int baseColor = [colors[0] intValue];
	int lookColor[4], lookShape[4];
	for (int k = 0; k < 4; k++) {
		lookColor[k] = byShape ? baseColor : [colors[k] intValue];
		lookShape[k] = byShape ? [shapes[k] intValue] : kNoShape;
	}
	for (int i = 0; i < shown; i++) {
		int k = [unit characterAtIndex:i % u] - 'A';
		EGPiece *p = [self boatWithColor:lookColor[k] shape:lookShape[k] emblemColor:HarborNavy()];
		p.key = k;
		p.pitch = kLookPitch[k];
		p.word = byShape ? HarborShapeChant(lookShape[k]) : HarborColorChant(lookColor[k]);
		p.homeScale = 0.5;
		[p setScale:0.5];
		p.home = CGPointMake([self slotX:i of:total], kParadeY);
		p.placed = YES;
		[_parade addObject:p];
		[self sailIn:p index:0];
		[p.body removeActionForKey:@"bob"];
		[p runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.14], [SKAction moveTo:p.home duration:1.2] ]] withKey:@"move"];
	}
	int answer = [unit characterAtIndex:shown % u] - 'A';
	CGPoint slot = CGPointMake([self slotX:shown of:total], kParadeY);
	// The empty slot: a pulsing outline. It sits in a plain node so bounce: can't unscale it.
	SKNode *blank = [SKNode node];
	blank.position = slot;
	blank.zPosition = 5;
	SKSpriteNode *outline = [SKSpriteNode spriteNodeWithTexture:[EGHarborScene ghostTexture]];
	[outline setScale:0.5];
	outline.alpha = 0;
	[blank addChild:outline];
	[outline runAction:[SKAction sequence:@[ [SKAction waitForDuration:1.4], [SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction fadeAlphaTo:0.6 duration:0.6], [SKAction fadeAlphaTo:0.25 duration:0.6] ]]] ]]];
	[self addChild:blank];
	[_props addObject:blank];
	_blank = [self addTarget:slot radius:100 rest:slot key:answer node:blank];
	_blank.restScale = 0.5;

	// Choices on the pier: the looks in the unit, plus a spare one when the unit has only two.
	NSMutableArray *looks = [NSMutableArray arrayWithObjects:@0, @1, nil];
	if (choices == 3) [looks addObject:[unit rangeOfString:@"C"].location == NSNotFound ? @3 : @2];
	looks = HarborShuffled(looks);
	for (int i = 0; i < choices; i++) {
		int k = [looks[i] intValue];
		EGPiece *p = [self boatWithColor:lookColor[k] shape:lookShape[k] emblemColor:HarborNavy()];
		p.key = k;
		p.pitch = kLookPitch[k];
		p.word = byShape ? HarborShapeChant(lookShape[k]) : HarborColorChant(lookColor[k]);
		p.homeScale = 0.72;
		[p setScale:0.01];
		p.home = CGPointMake(choices == 2 ? 400 + i * 224 : 290 + i * 222, kChoiceY);
		p.position = p.home;
		[p runAction:[SKAction sequence:@[ [SKAction waitForDuration:1.3 + i * 0.15], [SKAction scaleTo:0.72 duration:0.25] ]] withKey:@"move"];
		[_pieces addObject:p];
	}
	[self beginItem];
	_busy = YES;
}

- (EGPiece *)paradeAnswerPiece {
	for (EGPiece *p in _pieces) if (_blank && p.key == _blank.key && !p.placed) return p;
	return nil;
}

- (EGTarget *)paradeAnswerTarget:(EGPiece *)p {
	return _blank;
}

// You do (or we do, after a demo): hear the row, then "What comes next?"
- (void)paradeAsk {
	BOOL newish = [self paradeNewish];
	BOOL fresh = _stage == 0 && !_guided;
	NSTimeInterval t = 2.4;
	if (_guided) t = [self speak:@[ @"harbor_your_turn" ] after:t];
	else if (fresh && newish) t = [self speak:@[ @"harbor_parade_listen" ] after:t];
	t = newish ? [self chantRow:_parade unit:_unitLen grouped:YES pointing:_guided after:t] : [self tootRow:_parade after:t];
	__weak EGHarborScene *ws = self;
	SKNode *blank = _blank.node;
	CGPoint gap = CGPointMake(_blank.point.x, _blank.point.y - 28);
	BOOL guided = _guided;
	[self after:t run:^{
		[ws bounce:blank];
		if (guided) [ws handMoveTo:gap after:0]; // the finger waits at the gap
	}];
	[self readyAfter:t + 0.1 lines:@[ fresh && !newish ? @"harbor_pattern_intro" : @"harbor_what_next" ]];
	if (_guided) _autoHintAt = 4;
}

// I do: "Watch me! Let's say the pattern." The hand points along the row as it is read, waits at
// the gap ("What comes next?"), then fetches the right boat.
- (void)paradeDemo {
	_demoing = YES;
	NSTimeInterval t = [self speak:@[ _demos > 1 ? @"harbor_watch_again" : @"harbor_pattern_watch" ] after:2.4];
	t = [self chantRow:_parade unit:_unitLen grouped:YES pointing:YES after:t];
	__weak EGHarborScene *ws = self;
	SKNode *blank = _blank.node;
	CGPoint gap = CGPointMake(_blank.point.x, _blank.point.y - 28);
	[self after:t run:^{
		[ws bounce:blank];
		[ws handMoveTo:gap after:0];
	}];
	t = [self speak:@[ @"harbor_what_next" ] after:t + 0.2];
	EGPiece *answer = [self paradeAnswerPiece];
	EGTarget *target = _blank;
	__weak EGPiece *wa = answer;
	[self after:t run:^{
		EGHarborScene *s = ws;
		EGPiece *a = wa;
		if (!s || !a) return;
		[s handCarry:a to:target after:0 pickup:^{ if (a.word) [EGSound say:a.word]; } done:^{
			EGPiece *q = wa;
			if (q) [ws land:q on:target];
		}];
	}];
}

// After the worked example, a fresh puzzle with the same rule for her guided try.
- (void)paradeAfterDemo {
	_busy = YES;
	[self departAll];
	__weak EGHarborScene *ws = self;
	[self after:1.8 run:^{
		EGHarborScene *s = ws;
		if (!s) return;
		[s clearBoard];
		[s paradeBuild:YES];
		[s paradeAsk];
	}];
}

- (void)paradePicked:(EGPiece *)p {
	if (!_demoing) [self handHide];
	if (p.word) {
		[self hush];
		[EGSound say:p.word]; // name the look she picked up
	}
}

- (void)paradePlaced:(EGPiece *)p target:(EGTarget *)t {
	[self hideRings];
	[_pieces removeObject:p];
	[_parade addObject:p];
	t.node.hidden = YES;
	[EGSound play:@"sparkle"];
	[self burstAt:t.rest color:[UIColor whiteColor] count:10];
	_busy = YES;
	BOOL newish = [self paradeNewish];
	NSString *next = HarborNextLine(_byShape, _byShape ? p.shape : p.color); // "Red comes next!"
	if (_demoing) {
		NSTimeInterval e = [self speak:@[ next ] after:0.4];
		e = [self chantRow:_parade unit:_unitLen grouped:YES pointing:NO after:e + 0.1];
		[self demoDoneAfter:e + 0.3];
		return;
	}
	[self handHide];
	[self endTrial];
	// Say the whole pattern, her boat included, to finish.
	NSTimeInterval e;
	if (newish) {
		e = [self speak:@[ next ] after:0.4];
		e = [self chantRow:_parade unit:_unitLen grouped:YES pointing:NO after:e + 0.1];
	} else {
		e = [self chantRow:_parade unit:_unitLen grouped:NO pointing:NO after:0.4];
		e = [self speak:@[ @"harbor_pattern_yes" ] after:e + 0.1];
	}
	if (_stage < _roundLen) {
		[self nextBoardAfter:e + 0.6];
	} else {
		__weak EGHarborScene *ws = self;
		[self after:e + 0.3 run:^{ [ws finishRound]; }];
	}
}

// Re-explain: "Listen! A pattern goes again and again." and read the row in groups, then ask again.
- (void)paradeWrong:(EGPiece *)p target:(EGTarget *)t {
	NSTimeInterval at = 0.6;
	if (_itemMisses == 1) at = [self speak:@[ @"harbor_pattern_rule" ] after:0.5];
	at = [self chantRow:_parade unit:_unitLen grouped:YES pointing:NO after:at];
	__weak EGHarborScene *ws = self;
	SKNode *blank = _blank.node;
	[self after:at run:^{ [ws bounce:blank]; }];
	[self readyAfter:at + 0.1 lines:@[ @"harbor_what_next" ]];
	if (_itemMisses >= 2) [self showAnswer:[self paradeAnswerPiece] to:_blank after:at + 1.2];
}

- (void)paradeNudge:(int)level {
	if (level >= 3) {
		[self speak:@[ @"harbor_what_next" ] after:0]; // the hand is about to show the way
		return;
	}
	NSTimeInterval at = 0.2;
	if (level == 2) {
		[self noteHint];
		at = [self speak:@[ @"harbor_pattern_rule" ] after:0];
	}
	at = [self chantRow:_parade unit:_unitLen grouped:level >= 2 pointing:NO after:at];
	[self readyAfter:at + 0.1 lines:@[ @"harbor_what_next" ]];
	EGPiece *a = [self paradeAnswerPiece];
	if (level == 2 && a) {
		__weak EGHarborScene *ws = self;
		__weak EGPiece *wa = a;
		[self after:at + 1.2 run:^{ [ws wiggle:wa.body]; }];
	}
}

// Guided puzzles: if she hasn't moved after a few seconds, the right boat wiggles.
- (void)paradeAutoHint {
	EGPiece *a = [self paradeAnswerPiece];
	if (!a) return;
	[self noteHint];
	[self wiggle:a.body];
	[EGSound play:HarborHorn(a.pitch) volume:0.6];
}

@end

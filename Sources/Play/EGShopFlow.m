#import "EGShopInternal.h"

// The customer loop. One customer is one scored trial of one skill:
//   arrive -> hello and the order (voice and bubble) -> fetch goods -> scan -> pay -> bag and leave
// Count and find orders are scored when the goods are right; money orders when the coins are.
// The first time a rung (or scanning, or the coins) comes up, a hand does the first step while
// the voice explains, then it is her turn with strong hints: "I do, we do, you do".

static int gAutoCustomer;                              // autoplay walks every rung in turn
static const NSTimeInterval kTeachAgain = 6 * 86400;   // show a rung again after this long away
static NSString *const kTaughtKey = @"eg.shop.taught";

// How long a voice line plays, from the size of its WAV (22.05 kHz mono 16-bit).
static NSTimeInterval VoiceLength(NSString *voice) {
	static NSMutableDictionary<NSString *, NSNumber *> *cache;
	if (!cache) cache = [NSMutableDictionary new];
	NSNumber *known = cache[voice];
	if (known) return known.doubleValue;
	NSString *dir = [[NSBundle mainBundle].resourcePath stringByAppendingPathComponent:@"Sounds"];
	NSString *path = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"vo_%@.wav", voice]];
	unsigned long long bytes = [[[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil] fileSize];
	NSTimeInterval len = bytes > 44 ? (bytes - 44) / 44100.0 : 0.8;
	cache[voice] = @(len);
	return len;
}

static double SpeechLength(void *ctx, const char *name) { return VoiceLength([NSString stringWithUTF8String:name]); }

static void SpeechPlay(void *ctx, const EGUtter *u) { [(__bridge EGShopScene *)ctx speechPlay:u]; }

@implementation EGShopScene (Flow)

#pragma mark - Speech

// Everything the shop says goes through one queue (EGShopSpeech.h), which owns the gaps and decides
// what may interrupt what. Nothing here plays a voice clip directly.

- (void)setUpSpeech { EGSpeechInit(&_speech, SpeechLength, SpeechPlay, (__bridge void *)self); }

- (void)tickSpeech:(CGFloat)dt { EGSpeechAdvance(&_speech, dt); }

- (BOOL)speaking { return EGSpeechBusy(&_speech); }

- (NSTimeInterval)sayBurst:(const EGBurst *)b { return EGSpeechSay(&_speech, b); }

- (NSTimeInterval)sayClip:(NSString *)clip class:(int)cls key:(const char *)key {
	EGBurst b;
	EGBurstOne(&b, cls, key, clip.UTF8String);
	return [self sayBurst:&b];
}

- (NSTimeInterval)sayTouchedItem:(int)item {
	EGBurst b;
	EGScriptTouchName(item, &b);
	return [self sayBurst:&b];
}

- (NSTimeInterval)sayNumber:(int)n {
	EGBurst b;
	EGScriptTouchNumber(n, &b);
	return [self sayBurst:&b];
}

// A clip has just started: do what goes with it.
- (void)speechPlay:(const EGUtter *)u {
	[EGSound say:[NSString stringWithUTF8String:u->name]];
	switch (EGTagKind(u->tag)) {
		case EGTagHello:
			if (_cust) {
				[self waveAt:_cust times:2];
				[self bounce:_cust.body];
			}
			break;
		case EGTagOrder: [self orderSpoken]; break;
		case EGTagPay: [self beginPay]; break;
		case EGTagDisplay: [self showDisplay:EGTagVal(u->tag) coin:YES]; break;
		case EGTagPop: {
			NSUInteger k = (NSUInteger)EGTagVal(u->tag) - 1;
			if (k < _popGoods.count) [self pop:_popGoods[k]];
			break;
		}
		default: break;
	}
}

#pragma mark - Hints: rings

- (void)ringAt:(CGPoint)p scale:(CGFloat)s slot:(NSUInteger)i {
	if (i >= _rings.count) return;
	SKSpriteNode *r = _rings[i];
	[r removeAllActions];
	r.position = p;
	[r setScale:s];
	r.alpha = 0;
	r.hidden = NO;
	[r runAction:[SKAction repeatActionForever:[SKAction sequence:@[ [SKAction fadeAlphaTo:0.95 duration:0.45], [SKAction fadeAlphaTo:0.25 duration:0.45] ]]]];
}

- (void)hideRings {
	for (SKSpriteNode *r in _rings) {
		[r removeAllActions];
		r.hidden = YES;
	}
}

- (void)ringProducts:(NSArray<NSNumber *> *)products {
	[self hideRings];
	NSUInteger i = 0;
	for (NSNumber *n in products) {
		EGGood *g = _shelf[n.intValue];
		[self ringAt:g.position scale:0.5 + 0.45 * g.shelfScale slot:i++];
		[self pop:g];
	}
	[EGSound play:@"pop" volume:0.5];
}

- (NSArray<NSNumber *> *)acceptedProducts:(int)line {
	NSMutableArray *a = [NSMutableArray array];
	for (int p = 0; p < kShopProducts; p++) if (EGShopAccepts(_order.line[line].want, p)) [a addObject:@(p)];
	return a;
}

- (int)openLine {
	for (int i = 0; i < _order.lines; i++) if (_order.line[i].have < _order.line[i].count) return i;
	return -1;
}

- (BOOL)needsOK { return _order.pile > _order.total; }

- (EGCoin *)nextCoin {
	for (EGCoin *c in _coins) if (!c.paid) return c;
	return nil;
}

// A glow where the next thing to do is.
- (void)ringNext {
	switch (_phase) {
		case EGPhaseFetch: {
			int line = [self openLine];
			if (line >= 0) [self ringProducts:[self acceptedProducts:line]];
			break;
		}
		case EGPhaseScan:
			[self hideRings];
			[self ringAt:kScannerAt scale:1.25 slot:0];
			break;
		case EGPhasePay: {
			[self hideRings];
			if ([self needsOK] && _paid >= _order.total) {
				[self ringAt:kOKAt scale:0.7 slot:0];
			} else {
				EGCoin *c = [self nextCoin];
				if (c) [self ringAt:c.position scale:0.55 slot:0];
				[self ringAt:CGPointMake(905, 100) scale:1.5 slot:1];
			}
			break;
		}
		default: break;
	}
}

#pragma mark - Taught

- (BOOL)wantsDemo:(NSString *)key {
	NSTimeInterval when = [_taught[key] doubleValue];
	return when <= 0 || [NSDate date].timeIntervalSince1970 - when > kTeachAgain;
}

- (void)setTaught:(NSString *)key time:(NSTimeInterval)when {
	_taught[key] = @(when);
	if (!_autoPlay) [[NSUserDefaults standardUserDefaults] setObject:[_taught copy] forKey:kTaughtKey];
}

- (void)markTaught:(NSString *)key { [self setTaught:key time:[NSDate date].timeIntervalSince1970]; }

- (NSString *)variantKey {
	int n;
	return [NSString stringWithUTF8String:EGShopVariants(_focus, &n)[_variant].key];
}

#pragma mark - Scoring

- (BOOL)scoredPhase {
	return _focus == EGFocusMoney ? _phase == EGPhasePay : _phase == EGPhaseFetch;
}

- (void)noteHint {
	if (_inTrial && !_demoing && [self scoredPhase]) _hinted = YES;
}

- (void)endTrial {
	if (!_inTrial) return;
	_inTrial = NO;
	EGOutcome o = _answerShown ? EGOutcomeMissed : (_hinted || _guided) ? EGOutcomeHinted : EGOutcomeSolo;
	[_skills[_focus] record:o];
	int n;
	const EGShopVariant *t = EGShopVariants(_focus, &n);
	NSString *key = [self variantKey];
	BOOL rough = o != EGOutcomeSolo && !_guided;
	if (t[_variant].demo && (o == EGOutcomeMissed || (rough && _rough[_focus] == _variant))) {
		[self setTaught:key time:0];   // she needed the answer, or struggled twice: show it again next time
	} else if ([_taught[key] doubleValue] > 0) {
		[self markTaught:key];
	}
	_rough[_focus] = rough ? _variant : -1;
	NSLog(@"EGShop %@ %@ -> level %.2f", key, o == EGOutcomeSolo ? @"solo" : o == EGOutcomeHinted ? @"hinted" : @"missed", _skills[_focus].level);
}

#pragma mark - The hand

- (SKAction *)handReach:(CGPoint)p duration:(NSTimeInterval)d {
	SKAction *move = [SKAction moveTo:p duration:d];
	move.timingMode = SKActionTimingEaseInEaseOut;
	SKSpriteNode *h = _hand;
	return [SKAction sequence:@[
		[SKAction runBlock:^{
			[h removeActionForKey:@"fade"];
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

- (void)handHide {
	[_hand removeActionForKey:@"demo"];
	if (_hand.hidden) return;
	[_hand runAction:[SKAction sequence:@[ [SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.45], [SKAction fadeOutWithDuration:0.45] ]],
		[SKAction hide] ]] withKey:@"fade"];
}

// The hand walks to a, picks something up (grab starts it moving to b), carries it, lets go (drop),
// and leaves. done runs once the hand is gone.
- (void)handCarryFrom:(CGPoint)a to:(CGPoint)b after:(NSTimeInterval)delay grab:(dispatch_block_t)grab drop:(dispatch_block_t)drop done:(dispatch_block_t)done {
	SKAction *carry = [SKAction moveTo:b duration:1.3];
	carry.timingMode = SKActionTimingEaseInEaseOut;
	[_hand removeActionForKey:@"fade"];
	[_hand runAction:[SKAction sequence:@[
		[SKAction waitForDuration:MAX(0, delay)],
		[self handReach:a duration:0.8],
		[SKAction scaleTo:0.85 duration:0.12],
		[SKAction runBlock:grab],
		carry,
		[SKAction runBlock:drop],
		[SKAction scaleTo:1 duration:0.12],
		[SKAction waitForDuration:0.3],
		[SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.45], [SKAction fadeOutWithDuration:0.45] ]],
		[SKAction hide],
		[SKAction runBlock:^{ if (done) done(); }] ]] withKey:@"demo"];
}

static SKAction *Glide(CGPoint to) {
	SKAction *m = [SKAction moveTo:to duration:1.3];
	m.timingMode = SKActionTimingEaseInEaseOut;
	return m;
}

// The hand does the next step of whatever phase it is: fetch a good, scan a good, move a coin or
// press the green button. The step really happens, through the same handlers a finger uses.
- (void)handDoNextAfter:(NSTimeInterval)delay done:(dispatch_block_t)done {
	_demoing = YES;
	dispatch_block_t finish = ^{ self->_demoing = NO; if (done) done(); };
	switch (_phase) {
		case EGPhaseFetch: {
			int line = [self openLine];
			if (line < 0) { finish(); return; }
			int p = EGShopFetchFor(&_order, line);
			CGPoint a = _shelf[p].position, b = [self slotPoint:MIN(kShopCounterSlots - 1, (int)_counter.count)];
			__block EGGood *g = nil;
			[self handCarryFrom:a to:b after:delay grab:^{
				g = [self takeGood:p];
				g.carried = YES;
				g.position = a;
				[self addChild:g];
				[g setScale:g.shelfScale * 1.15];
				[g runAction:Glide(b) withKey:@"move"];
			} drop:^{ [self handleDrop:g at:b]; } done:finish];
			break;
		}
		case EGPhaseScan: {
			EGGood *g = nil;
			for (EGGood *c in _counter) if (!c.scanned) { g = c; break; }
			if (!g) { finish(); return; }
			CGPoint a = g.position;
			[self handCarryFrom:a to:kScannerAt after:delay grab:^{
				g.carried = YES;
				g.zPosition = 40;
				[g removeActionForKey:@"move"];
				[g runAction:Glide(kScannerAt) withKey:@"move"];
			} drop:^{ [self handleDrop:g at:kScannerAt]; } done:finish];
			break;
		}
		case EGPhasePay: {
			if ([self needsOK] && _paid >= _order.total) {
				[_hand runAction:[SKAction sequence:@[ [SKAction waitForDuration:MAX(0, delay)], [self handReach:kOKAt duration:0.8],
					[SKAction scaleTo:0.85 duration:0.12], [SKAction runBlock:^{ [self pressOK]; }], [SKAction scaleTo:1 duration:0.12],
					[SKAction waitForDuration:0.5], [SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.45], [SKAction fadeOutWithDuration:0.45] ]],
					[SKAction hide], [SKAction runBlock:finish] ]] withKey:@"demo"];
				break;
			}
			EGCoin *c = [self nextCoin];
			if (!c) { finish(); return; }
			CGPoint a = c.position, b = CGPointMake(905, 100);
			[self handCarryFrom:a to:b after:delay grab:^{
				c.zPosition = 40;
				[c removeActionForKey:@"move"];
				[c runAction:Glide(b) withKey:@"move"];
			} drop:^{ [self handleCoinDrop:c at:b]; } done:finish];
			break;
		}
		default: finish(); break;
	}
}

#pragma mark - Rounds and customers

- (void)startRound {
	for (int i = 0; i < kShopFocuses; i++) _focusPlan[i] = i;
	for (int i = kShopFocuses; i > 1; i--) {
		int j = (int)arc4random_uniform(i);
		int t = _focusPlan[i - 1];
		_focusPlan[i - 1] = _focusPlan[j];
		_focusPlan[j] = t;
	}
	_roundPos = 0;
	_demos = 0;
}

- (void)startCustomer {
	if (_roundPos >= kShopFocuses) [self startRound];
	int n;
	const EGShopVariant *t;
	if (_autoPlay) {
		// Autoplay serves every rung of every skill in turn, starting with nothing taught.
		_focus = gAutoCustomer % kShopFocuses;
		t = EGShopVariants(_focus, &n);
		_variant = (gAutoCustomer / kShopFocuses) % n;
		_L = MIN(EGShopSkillMax(_focus), t[_variant].at + EGRand(0.1, 0.8));
		[_skills[_focus] trialLevel];
		gAutoCustomer++;
		_roundPos++;
	} else {
		_focus = _focusPlan[_roundPos++];
		_L = [_skills[_focus] trialLevel];
		t = EGShopVariants(_focus, &n);
		_variant = EGShopPickVariant(_focus, _L);
		// At most two new rungs per round: a third that would need a demo waits for the next round.
		while (_variant > 0 && t[_variant].demo && [self wantsDemo:[NSString stringWithUTF8String:t[_variant].key]] && _demos >= 2) _variant--;
	}
	BOOL demo = t[_variant].demo && [self wantsDemo:[NSString stringWithUTF8String:t[_variant].key]];
	if (demo) _demos++;
	_guided = demo;
	// While a rung is being taught, hold the other knobs near where it unlocked.
	_P = demo ? MIN(_L, t[_variant].at + 0.3f) : _L;
	EGShopMakeOrder(&_order, _focus, _variant, _P);
	NSLog(@"EGShop customer: %s level %.2f%@ -> %s", EGShopSkillKey(_focus), _L, demo ? @" with demo" : @"", t[_variant].key);

	int prev = _cust ? _cust.kind : -1;
	do { _critter = (int)arc4random_uniform(kCritters); } while (_critter == prev);
	_inTrial = YES;
	_hinted = _answerShown = NO;
	_hintAt = 0;
	_hintFired = NO;
	_demoing = NO;
	_wrongs = 0;
	_scanCount = _paid = _runTotal = 0;
	_phase = EGPhaseArrive;
	_busy = YES;
	[self showDisplay:-1 coin:NO];
	[self hideBubble];
	[self hideRings];
	[self spawnCustomer];
}

- (void)spawnCustomer {
	const EGCritter *c = ShopCritter(_critter);
	EGShopCustomer *cu = [EGShopCustomer node];
	cu.kind = _critter;
	cu.body = [SKSpriteNode spriteNodeWithTexture:[EGShopScene critterTexture:_critter]];
	cu.body.anchorPoint = CGPointMake(0.5, 0);
	[cu addChild:cu.body];
	UIColor *fur = EGRGB(c->fur[0], c->fur[1], c->fur[2]);
	for (int side = -1; side <= 1; side += 2) {
		SKSpriteNode *arm = [SKSpriteNode spriteNodeWithTexture:[EGShopScene armTexture]];
		arm.anchorPoint = CGPointMake(0.5, 0.92);
		arm.colorBlendFactor = 1;
		arm.color = fur;
		arm.position = CGPointMake(side * 56, 92);
		arm.zRotation = side * -0.15;
		arm.zPosition = 1;
		[cu addChild:arm];
		if (side > 0) cu.arm = arm;
	}
	[cu.body runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction scaleYTo:1.015 duration:1.1], [SKAction scaleYTo:1.0 duration:1.1] ]]] withKey:@"breathe"];
	cu.position = CGPointMake(1160, kCustomerFeet.y);
	cu.zPosition = 5;
	[self addChild:cu];
	_cust = cu;

	// The door bell rings, and the new customer walks in.
	[EGSound play:@"shop_bell" volume:0.7];
	[_bell runAction:[SKAction sequence:@[ [SKAction rotateToAngle:0.3 duration:0.07], [SKAction rotateToAngle:-0.26 duration:0.14],
		[SKAction rotateToAngle:0.18 duration:0.12], [SKAction rotateToAngle:0 duration:0.14] ]] withKey:@"swing"];
	[cu runAction:[self walk:cu toX:kCustomerFeet.x] withKey:@"walk"];
	[self after:c->cross + 0.2 run:^{ [self greet]; }];
}

// A walk is a run of steps, each a small hop (or sway) and a footstep sound.
- (SKAction *)walk:(EGShopCustomer *)cu toX:(CGFloat)x {
	const EGCritter *c = ShopCritter(cu.kind);
	int n = c->steps;
	CGFloat dx = (x - cu.position.x) / n, d = c->cross / n;
	NSMutableArray *steps = [NSMutableArray array];
	for (int i = 0; i < n; i++) {
		SKAction *hop = [SKAction sequence:@[ [SKAction moveByX:0 y:c->hop duration:d * 0.45], [SKAction moveByX:0 y:-c->hop duration:d * 0.55] ]];
		SKAction *sway = [SKAction rotateToAngle:(i % 2 ? 1 : -1) * c->waddle duration:d];
		SKAction *body = [SKAction runBlock:^{
			[cu.body runAction:hop];
			[cu.body runAction:sway];
		}];
		[steps addObject:[SKAction group:@[ body, [SKAction moveByX:dx y:0 duration:d],
			[SKAction sequence:@[ [SKAction waitForDuration:d * 0.5], [SKAction runBlock:^{ [EGSound play:@"shop_step" volume:0.5]; }] ]] ]]];
	}
	[steps addObject:[SKAction runBlock:^{ [cu.body runAction:[SKAction rotateToAngle:0 duration:0.15]]; }]];
	return [SKAction sequence:steps];
}

- (void)waveAt:(EGShopCustomer *)cu times:(int)times {
	const EGCritter *c = ShopCritter(cu.kind);
	NSMutableArray *a = [NSMutableArray arrayWithObject:[SKAction rotateToAngle:2.2 duration:0.25]];
	for (int i = 0; i < times; i++) {
		[a addObject:[SKAction rotateToAngle:2.2 - c->wave * 0.55 duration:0.18]];
		[a addObject:[SKAction rotateToAngle:2.2 + c->wave * 0.35 duration:0.18]];
	}
	[a addObject:[SKAction rotateToAngle:-0.15 duration:0.3]];
	[cu.arm runAction:[SKAction sequence:a] withKey:@"wave"];
}

// The customer says hello and asks in one go. The wave goes with the hello and the picture bubble pops
// as the order begins (orderSpoken, from the clip's tag); then it is quiet and her turn.
- (void)greet {
	const EGCritter *c = ShopCritter(_critter);
	EGBurst b;
	BOOL hello = !(_guided && _order.lines > 1);
	EGScriptGreet(&_order, c->voice, hello, &b);
	if (!hello) {
		[self waveAt:_cust times:2];
		[self bounce:_cust.body];
	}
	[self sayBurst:&b];
}

- (void)orderSpoken {
	[self buildBubble];
	[EGSound play:@"pop" volume:0.6];
	_phase = EGPhaseFetch;
	_idle = 0;
	_idleNudges = 0;
	_busy = NO;
	if (!(_guided && _focus != EGFocusMoney && ![self isMoreDemo])) return;
	// The first time a rung comes up, the helper says what to watch for and a hand does the first step.
	const char *clip = EGScriptDemoClip([self variantKey].UTF8String);
	NSTimeInterval end = EGSpeechRemaining(&_speech);
	if (clip) {
		EGBurst d;
		EGScriptDemo(clip, &d);
		end = [self sayBurst:&d];
	}
	_demoing = YES;
	[self handDoNextAfter:end + 0.3 done:^{
		[self markTaught:[self variantKey]];
		if (!self->_busy) {   // a hand that finished the whole order leaves nothing for her turn
			[self sayYourTurn];
			[self startGuidedHints];
		}
	}];
}

- (void)sayYourTurn {
	EGBurst b;
	EGScriptYourTurn(&b);
	[self sayBurst:&b];
}

// The "one more" rung is demonstrated when the extra is asked for, not at the start.
- (BOOL)isMoreDemo { return _order.more && !_order.moreAsked && [[self variantKey] isEqualToString:@"count.more"]; }

- (void)startGuidedHints {
	if (_guided && !(_focus == EGFocusMoney && _phase != EGPhasePay)) {
		_hintAt = 4;
		_hintClock = 0;
		_hintFired = NO;
		[self ringNext];
	}
}

#pragma mark - Fetching

- (void)handleDrop:(EGGood *)g at:(CGPoint)p {
	BOOL live = !_busy || _demoing;
	BOOL overScanner = CGRectContainsPoint([self scannerRect], p);
	BOOL overCounter = p.y < 306;
	if (g.onCounter) {
		g.carried = NO;
		if (overScanner) {
			if (_phase == EGPhaseScan && live) { [self scanGood:g]; return; }
			[EGSound play:@"shop_beep" volume:0.6];   // pretend: it beeps, and the good goes back
		} else if (p.y >= 330 && p.x < 770 && _phase == EGPhaseFetch && live) {
			// Taken back off the counter: it goes home and no longer counts.
			EGShopRemove(&_order, g.product);
			[_counter removeObject:g];
			g.onCounter = NO;
			[self sendHome:g];
			[self layoutCounter:YES];
			[self refreshBubble];
			return;
		}
		[self layoutCounter:YES];
		return;
	}
	// A copy from the shelf. Anything that isn't a real try just floats home.
	g.carried = YES;
	if (overScanner) [EGSound play:@"shop_beep" volume:0.6];
	BOOL playing = _phase == EGPhaseFetch || _phase == EGPhaseScan || _phase == EGPhasePay;
	if (!(overCounter || overScanner) || !live || !playing) {
		[self sendHome:g];
		return;
	}
	int voice = ShopCritter(_critter)->voice;
	EGAdd a = EGShopAdd(&_order, g.product);
	switch (a.result) {
		case EGAddOK: {
			g.carried = NO;
			g.onCounter = YES;
			[_counter addObject:g];
			[self layoutCounter:YES];
			[EGSound play:@"shop_thud" volume:0.8];
			[self pop:g];
			[self refreshBubble];
			[self hideRings];
			EGLine *l = &_order.line[a.line];
			EGBurst say;
			if (_focus == EGFocusCount) EGScriptCount(l->have, &say);
			else EGScriptNarrate(l->want, g.product, &say);
			NSTimeInterval end = [self sayBurst:&say];
			if (EGShopComplete(&_order)) {
				[self fetchCompleteAfter:end];
			} else if (_guided && _focus != EGFocusMoney) {
				[self after:end run:^{ [self ringNext]; }];
			}
			break;
		}
		case EGAddTooMany: {
			[self noteHint];
			[self sendHome:g];
			EGLine *l = &_order.line[a.line];
			EGBurst say;
			EGScriptTooMany(l->count, voice, &say);
			[self sayBurst:&say];
			[self countTogether:a.line];
			break;
		}
		default: {
			[self noteHint];
			_wrongs++;
			[self sendHome:g];
			EGLine *l = &_order.line[a.line];
			EGBurst say;
			EGScriptWrong(l->want, g.product, a.why, voice, &say);
			NSTimeInterval end = [self sayBurst:&say];
			[self revealLine:a.line];
			[self after:0.4 run:^{ if (self->_phase == EGPhaseFetch) [self ringProducts:[self acceptedProducts:a.line]]; }];
			// A second miss: the hand shows the way.
			if (_wrongs % 2 == 0 && _phase == EGPhaseFetch) {
				if ([self scoredPhase]) _answerShown = YES;
				_demoing = YES;
				[self handDoNextAfter:end + 0.4 done:nil];
			}
			break;
		}
	}
}

// Count the line's goods on the counter together, one by one, after "I only need three".
- (void)countTogether:(int)line {
	NSMutableArray<EGGood *> *goods = [NSMutableArray array];
	for (EGGood *g in _counter) if (EGShopAccepts(_order.line[line].want, g.product)) [goods addObject:g];
	_popGoods = goods;
	EGBurst say;
	EGScriptCountTogether((int)goods.count, &say);
	[self sayBurst:&say];
}

// After a miss on a line that was only an outline, a swatch or a question mark, show the thing.
- (void)revealLine:(int)line {
	EGLine *l = &_order.line[line];
	if (l->show != EGShowSilhouette && l->show != EGShowSwatch && l->show != EGShowMystery) return;
	l->show = EGShowPicture;
	if (!EGShopAccepts(l->want, l->pic)) l->pic = EGShopFetchFor(&_order, line);
	[self buildBubble];
}

// The order is on the counter. The last count is the answer, so there is no praise to talk over it:
// a sparkle, a moment of quiet, and then the next thing to do.
- (void)fetchCompleteAfter:(NSTimeInterval)t {
	_busy = YES;
	_hintAt = 0;
	[self hideRings];
	BOOL more = _order.more && !_order.moreAsked;
	if (!more && _focus != EGFocusMoney) [self endTrial];
	[self after:t + 0.15 run:^{
		[EGSound play:@"sparkle" volume:0.7];
		[self burstAt:kBubbleAt color:EGRGB(255, 215, 60) count:10];
	}];
	[self after:t + 0.7 run:^{
		if (more) [self askMore]; else [self beginScan];
	}];
}

- (void)askMore {
	const EGCritter *c = ShopCritter(_critter);
	EGShopAskMore(&_order);
	[self buildBubble];
	EGBurst say;
	EGScriptMore(c->voice, &say);
	[self sayBurst:&say];
	_busy = NO;
	if (_guided && [self wantsDemo:@"count.more"]) {
		EGBurst d;
		EGScriptDemo(EGScriptDemoClip("count.more"), &d);
		NSTimeInterval t = [self sayBurst:&d];
		_demoing = YES;
		[self handDoNextAfter:t + 0.3 done:^{
			[self markTaught:@"count.more"];
			if (!self->_busy) {
				[self sayYourTurn];
				[self startGuidedHints];
			}
		}];
	}
}

#pragma mark - Scanning

// The scan beat: the scanner glows and pulses and the helper says "Now scan!" once. The first time
// (mech.scan) the hand does it instead and the line is "Watch me scan!".
- (void)beginScan {
	_phase = EGPhaseScan;
	_busy = NO;
	_scanCount = 0;
	_runTotal = 0;
	_idle = 0;
	_idleNudges = 0;
	[self showDisplay:0 coin:_order.priced];
	SKAction *pulse = [SKAction sequence:@[ [SKAction scaleTo:1.06 duration:0.5], [SKAction scaleTo:1 duration:0.5] ]];
	[_scanner runAction:[SKAction repeatActionForever:pulse] withKey:@"pulse"];
	[self ringNext];
	EGBurst say;
	if ([self wantsDemo:@"mech.scan"]) {
		EGScriptDemo(EGScriptDemoClip("mech.scan"), &say);
		NSTimeInterval d = [self sayBurst:&say];
		_demoing = YES;
		[self handDoNextAfter:d + 0.3 done:^{
			[self markTaught:@"mech.scan"];
			if (self->_phase == EGPhaseScan && !self->_busy) {
				[self sayYourTurn];
				[self ringNext];
			}
		}];
	} else {
		EGScriptScan(&say);
		[self sayBurst:&say];
	}
}

- (void)tapScanner {
	[EGSound play:@"shop_beep" volume:0.8];
	[_scanLine removeActionForKey:@"flash"];
	[_scanLine runAction:[SKAction sequence:@[ [SKAction scaleYTo:3 duration:0.06], [SKAction scaleYTo:1 duration:0.12] ]] withKey:@"flash"];
	[self bounce:_scanner];
	if (_phase != EGPhaseScan || (_busy && !_demoing)) return;
	// A tap scans the next good: it hops over, beeps and goes back.
	EGGood *g = nil;
	for (EGGood *c in _counter) if (!c.scanned && !c.carried) { g = c; break; }
	if (!g) return;
	g.carried = YES;
	g.zPosition = 40;
	CGPoint home = g.position;
	[g removeActionForKey:@"move"];
	SKAction *hop = [SKAction moveTo:kScannerAt duration:0.22];
	hop.timingMode = SKActionTimingEaseOut;
	[g runAction:[SKAction sequence:@[ hop, [SKAction runBlock:^{ [self scanGood:g]; }] ]] withKey:@"move"];
	(void)home;
}

- (void)scanGood:(EGGood *)g {
	g.carried = NO;
	if (g.scanned || _phase != EGPhaseScan) {
		[self layoutCounter:YES];
		return;
	}
	g.scanned = YES;
	_scanCount++;
	[EGSound play:@"shop_beep"];
	[_scanLine removeActionForKey:@"flash"];
	[_scanLine runAction:[SKAction sequence:@[ [SKAction scaleYTo:3 duration:0.06], [SKAction scaleYTo:1 duration:0.12] ]] withKey:@"flash"];
	if (!g.tick) {
		g.tick = [SKSpriteNode spriteNodeWithTexture:[EGShopScene tickTexture]];
		g.tick.position = CGPointMake(30, -30);
		g.tick.zPosition = 1;
		[g addChild:g.tick];
	}
	g.tick.hidden = NO;
	[self layoutCounter:YES];
	[self hideRings];
	// Prices are counted on out loud ("two ... three, four, five"). Plain goods only tick the display:
	// they were counted when they landed, and the till is about to count the coins.
	NSTimeInterval end = EGSpeechRemaining(&_speech);
	if (_order.priced) {
		int price = EGShopPriceOf(g.product);
		EGBurst say;
		EGScriptCountOn(_runTotal, _runTotal + price, &say);
		end = [self sayBurst:&say];
		_runTotal += price;
	} else {
		[self showDisplay:_scanCount coin:NO];
	}
	if (_scanCount >= (int)_counter.count) [self scanDoneAfter:end];
}

- (void)scanDoneAfter:(NSTimeInterval)t {
	_busy = YES;
	_hintAt = 0;
	[self hideRings];
	[_scanner removeActionForKey:@"pulse"];
	[_scanner runAction:[SKAction scaleTo:1 duration:0.1]];
	[self after:t + 0.3 run:^{
		[EGSound play:@"shop_kaching"];
		[self showDisplay:self->_order.total coin:YES];
		// The till asks for the coins and the customer answers; beginPay runs as "Here you go!" starts.
		const EGCritter *c = ShopCritter(self->_critter);
		EGBurst say;
		EGScriptPrice(self->_order.total, c->voice, &say);
		[self sayBurst:&say];
	}];
}

#pragma mark - Paying

- (void)beginPay {
	_phase = EGPhasePay;
	_paid = 0;
	_idle = 0;
	_idleNudges = 0;
	[self openTray:YES];
	if ([self needsOK]) {
		_okButton.hidden = NO;
		_okButton.alpha = 1;
		[_okButton setScale:0.2];
		[_okButton runAction:[SKAction scaleTo:1 duration:0.25]];
	}
	[self spawnCoins:_order.pile from:CGPointMake(_cust.position.x + 40, 400)];
	NSTimeInterval ready = 0.9 + _order.pile * 0.2 + 0.4;
	int n;
	BOOL variantDemo = _focus == EGFocusMoney && EGShopVariants(_focus, &n)[_variant].demo && _guided;
	BOOL mech = [self wantsDemo:@"mech.coin"];
	// The coins are down: they and the drawer glow, and it is quiet unless this is a first time.
	[self after:ready run:^{
		self->_busy = NO;
		self->_idle = 0;
		if (!(variantDemo || mech)) {
			if (self->_guided && self->_focus == EGFocusMoney) [self startGuidedHints];
			else [self ringNext];
			return;
		}
		NSString *key = [self variantKey];
		const char *clip = EGScriptDemoClip(variantDemo ? key.UTF8String : "mech.coin");
		if (!clip) clip = EGScriptDemoClip("mech.coin");
		EGBurst say;
		EGScriptDemo(clip, &say);
		NSTimeInterval d = [self sayBurst:&say];
		self->_demoing = YES;
		[self handDoNextAfter:d + 0.3 done:^{
			[self markTaught:@"mech.coin"];
			if (variantDemo) [self markTaught:key];
			if (self->_phase == EGPhasePay && !self->_busy) {
				[self sayYourTurn];
				self->_hintAt = 4;
				self->_hintClock = 0;
				self->_hintFired = NO;
				[self ringNext];
			}
		}];
	}];
}

- (void)goHomeCoin:(EGCoin *)c {
	[c removeActionForKey:@"move"];
	c.zPosition = 12;
	SKAction *back = [SKAction group:@[ [SKAction moveTo:c.home duration:0.3], [SKAction scaleTo:1 duration:0.3] ]];
	back.timingMode = SKActionTimingEaseOut;
	[c runAction:back withKey:@"move"];
}

- (CGPoint)traySlot:(int)i { return CGPointMake(830 + 30 * i, 35); }

- (void)handleCoinDrop:(EGCoin *)c at:(CGPoint)p {
	BOOL live = !_busy || _demoing;
	if (!CGRectContainsPoint([self tillRect], p) || _phase != EGPhasePay || !live) {
		[self goHomeCoin:c];
		return;
	}
	if (c.paid) return;
	c.paid = YES;
	_paid++;
	[c removeActionForKey:@"move"];
	c.zPosition = 10;
	SKAction *in = [SKAction group:@[ [SKAction moveTo:[self traySlot:MIN(5, _paid - 1)] duration:0.22], [SKAction scaleTo:0.36 duration:0.22] ]];
	in.timingMode = SKActionTimingEaseOut;
	[c runAction:in withKey:@"move"];
	[EGSound play:@"shop_drop"];
	[self hideRings];
	EGBurst count;
	EGScriptCount(_paid, &count);
	NSTimeInterval end = [self sayBurst:&count];
	if (![self needsOK]) {
		// The customer put down exactly the price: when the last coin is in, that's it.
		if (_paid >= _order.total) [self payDoneAfter:end];
		else if (_guided) [self after:end run:^{ [self ringNext]; }];
	} else if (_paid == _order.total && _guided) {
		[self after:end run:^{
			EGBurst say;
			EGScriptPressOK(&say);
			[self sayBurst:&say];
			[self ringNext];
		}];
	} else if (_guided) {
		[self after:end run:^{ [self ringNext]; }];
	}
}

// The green button says "that's the right number of coins".
- (void)pressOK {
	[EGSound play:@"shop_boop"];
	[self bounce:_okButton];
	if (_phase != EGPhasePay || (_busy && !_demoing) || ![self needsOK]) return;
	[self hideRings];
	if (_paid == _order.total) {
		[self payDoneAfter:0.2];
		return;
	}
	[self noteHint];
	const EGCritter *c = ShopCritter(_critter);
	if (_paid > _order.total) {
		// Too many: "Oops, I only need three!" One coin at a time comes back out.
		EGBurst say;
		EGScriptTooMany(_order.total, c->voice, &say);
		NSTimeInterval end = [self sayBurst:&say];
		_busy = YES;
		NSMutableArray<EGCoin *> *paidCoins = [NSMutableArray array];
		for (EGCoin *k in _coins) if (k.paid) [paidCoins addObject:k];
		int extra = _paid - _order.total;
		for (int i = 0; i < extra; i++) {
			EGCoin *k = paidCoins[paidCoins.count - 1 - i];
			[self after:end + 0.2 + i * 0.35 run:^{
				k.paid = NO;
				self->_paid--;
				[EGSound play:@"shop_clink" volume:0.7];
				[self goHomeCoin:k];
			}];
		}
		[self after:end + 0.4 + extra * 0.35 run:^{
			self->_busy = NO;
			EGBurst ok;
			EGScriptPressOK(&ok);
			[self sayBurst:&ok];
			[self ringNext];
		}];
	} else {
		// Not enough yet: "I need three coins, please!", and she takes the next one.
		EGBurst say;
		EGScriptNeedCoins(_order.total, c->voice, &say);
		NSTimeInterval end = [self sayBurst:&say];
		[self after:end run:^{ [self ringNext]; }];
	}
}

- (void)payDoneAfter:(NSTimeInterval)t {
	_busy = YES;
	_hintAt = 0;
	[self hideRings];
	if (_focus == EGFocusMoney) [self endTrial];
	_okButton.hidden = YES;
	const EGCritter *c = ShopCritter(_critter);
	[self after:t + 0.2 run:^{
		[EGSound play:@"shop_kaching"];
		[self showDisplay:-1 coin:NO];
		// Coins left on the counter go back to the customer.
		for (EGCoin *k in self->_coins) {
			if (k.paid) continue;
			SKAction *away = [SKAction group:@[ [SKAction moveTo:CGPointMake(self->_cust.position.x + 40, 380) duration:0.5], [SKAction fadeOutWithDuration:0.5] ]];
			[k runAction:away withKey:@"move"];
		}
		EGBurst say;
		EGScriptThanks(c->voice, &say);
		[self sayBurst:&say];
	}];
	[self after:t + 1.3 run:^{
		[self openTray:NO];
		for (EGCoin *k in self->_coins) [k runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.15], [SKAction fadeOutWithDuration:0.2], [SKAction removeFromParent] ]]];
		[self->_coins removeAllObjects];
		[self bagAndLeave];
	}];
}

#pragma mark - Bagging and leaving

- (void)bagAndLeave {
	_phase = EGPhaseBag;
	const EGCritter *c = ShopCritter(_critter);
	NSUInteger n = _counter.count;
	CGPoint bagTop = CGPointMake(kBagAt.x, kBagAt.y + 36);
	for (NSUInteger i = 0; i < n; i++) {
		EGGood *g = _counter[i];
		g.zPosition = 40;
		[g removeActionForKey:@"move"];
		// Up and over the rim of the bag, shrinking as it goes in.
		CGPoint from = g.position;
		CGPoint mid = CGPointMake((from.x + bagTop.x) / 2, MAX(from.y, bagTop.y) + 90);
		SKAction *up = [SKAction moveTo:mid duration:0.24];
		up.timingMode = SKActionTimingEaseOut;
		SKAction *down = [SKAction moveTo:bagTop duration:0.22];
		down.timingMode = SKActionTimingEaseIn;
		SKAction *hop = [SKAction group:@[ [SKAction sequence:@[ up, down ]], [SKAction scaleTo:g.xScale * 0.5 duration:0.46] ]];
		[g runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.2 + i * 0.3], hop,
			[SKAction runBlock:^{
				[EGSound play:@"shop_rustle" volume:0.45];
				[self bounce:self->_bag];
			}],
			[SKAction fadeOutWithDuration:0.1] ]] withKey:@"bag"];
	}
	NSTimeInterval bagged = 0.2 + n * 0.3 + 0.6;
	[self after:bagged run:^{
		[self clearCounter];
		[self hideBubble];
		[self showDisplay:-1 coin:NO];
		[self waveAt:self->_cust times:3];
		EGBurst say;
		EGScriptBye(c->voice, &say);
		[self sayBurst:&say];
	}];
	// The customer picks up the bag and walks out; the door bell rings again.
	[self after:bagged + 1.4 run:^{
		EGShopCustomer *cu = self->_cust;
		[EGSound play:@"shop_bell" volume:0.6];
		CGFloat dx = 1180 - cu.position.x;
		SKAction *lift = [SKAction moveTo:CGPointMake(cu.position.x - 10, kCounterEdge + 40) duration:0.3];
		SKAction *out = [SKAction moveByX:dx y:0 duration:c->cross];
		[self->_bag runAction:[SKAction sequence:@[ lift, out ]] withKey:@"leave"];
		[cu runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.3], [self walk:cu toX:1180] ]] withKey:@"walk"];
	}];
	[self after:bagged + 1.4 + 0.3 + c->cross + 0.5 run:^{ [self endCustomer]; }];
}

- (void)endCustomer {
	[_cust removeFromParent];
	_cust = nil;
	_bag.position = kBagAt;
	_bag.alpha = 0;
	[_bag runAction:[SKAction fadeInWithDuration:0.3]];
	_phase = EGPhaseIdle;
	_served++;
	[self lightLamps];
}

// One lamp on the sign per customer; the third lights the shop up with bunting.
- (void)lightLamps {
	int idx = (_served - 1) % 3;
	SKSpriteNode *l = _lamps[idx];
	l.color = EGRGB(255, 232, 90);
	[l runAction:[SKAction sequence:@[ [SKAction scaleTo:1.5 duration:0.12], [SKAction scaleTo:0.85 duration:0.15] ]]];
	[self burstAt:l.position color:EGRGB(255, 232, 90) count:8];
	[EGSound play:@"sparkle" volume:0.8];
	if (idx < 2) {
		[self after:1.0 run:^{ [self startCustomer]; }];
		return;
	}
	[self celebrate];
}

- (void)celebrate {
	_busy = YES;
	[self confetti];
	for (NSUInteger i = 0; i < _flags.count; i++) {
		SKSpriteNode *f = _flags[i];
		[f runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.2 + i * 0.18], [SKAction scaleTo:0.95 duration:0.18], [SKAction scaleTo:0.8 duration:0.12],
			[SKAction waitForDuration:5.4 - i * 0.18], [SKAction scaleTo:0 duration:0.3] ]]];
		[self after:0.2 + i * 0.18 run:^{ [EGSound play:@"pop" volume:0.6]; }];
	}
	for (SKSpriteNode *l in _lamps) {
		[l runAction:[SKAction repeatAction:[SKAction sequence:@[ [SKAction scaleTo:1.3 duration:0.18], [SKAction scaleTo:0.85 duration:0.18] ]] count:8]];
	}
	[self after:1.0 run:^{
		EGBurst say;
		EGScriptCelebrate(&say);
		[self sayBurst:&say];
	}];
	[self after:6.2 run:^{
		for (SKSpriteNode *l in self->_lamps) l.color = EGRGB(150, 100, 60);
		[self startCustomer];
	}];
}

#pragma mark - Customer, idle and hints

- (void)tapCustomer {
	if (!_cust) return;
	const EGCritter *c = ShopCritter(_critter);
	[self bounce:_cust.body];
	EGBurst say;
	if (_phase == EGPhaseFetch && !_bubble.hidden && !_demoing) {
		// Tap the customer or the bubble to hear the order again.
		EGScriptReask(&_order, c->voice, &say);
		[self sayBurst:&say];
		return;
	}
	[self waveAt:_cust times:1];
	EGScriptTouchHello(c->voice, &say);
	[self sayBurst:&say];
}

// The request to repeat when she has gone quiet: the same short one the beat began with.
- (void)repeatRequest {
	const EGCritter *c = ShopCritter(_critter);
	EGBurst say;
	switch (_phase) {
		case EGPhaseFetch: EGScriptReask(&_order, c->voice, &say); break;
		case EGPhaseScan: EGScriptScan(&say); break;
		default:
			if ([self needsOK] && _paid >= _order.total) EGScriptPressOK(&say);
			else EGScriptPriceAgain(_order.total, &say);
			break;
	}
	[self sayBurst:&say];
}

// Nothing has happened for a while. The same request again (with a glow), then a bigger glow, and
// finally the hand.
- (void)idleNudge {
	if (_phase != EGPhaseFetch && _phase != EGPhaseScan && _phase != EGPhasePay) return;
	_idleNudges++;
	int level = MIN(_idleNudges, 3);
	switch (level) {
		case 1:
			[self repeatRequest];
			if (_phase != EGPhaseFetch) [self ringNext];
			break;
		case 2:
			[self noteHint];
			[self repeatRequest];
			[self ringNext];
			break;
		default:
			[self noteHint];
			if ([self scoredPhase]) _answerShown = YES;
			[self hideRings];
			[self handDoNextAfter:0.3 done:nil];
			break;
	}
}

// The strong hint of a guided try, after a few seconds of nothing.
- (void)autoHint {
	[self ringNext];
}

@end

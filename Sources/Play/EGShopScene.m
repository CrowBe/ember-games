#import "EGShopInternal.h"

// Ember's Shop: she is the shopkeeper. Customers (animals drawn in code) walk up to the counter and
// ask for something with a voice and a picture bubble. She fetches goods from the shelves, scans them,
// takes the coins and bags them up. Everything on the screen can be played with first: goods name
// themselves when touched, the scanner beeps, the keys boop, the bell dings.
//
// Three skills, each an EGSkill, are taught by who walks in (see EGShopModel.h and
// docs/design/shop.md):
//   shop.count   how many ("three apples"), then two kinds, numerals, past ten, "one more"
//   shop.find    by description: name, colour, size, kind of thing, then combined
//   shop.money   price tags and coins: one coin, two, three, count out of a pile, two items
//
// This file builds the scene and routes touches. The customer loop, speech and hints are in
// EGShopFlow.m, goods/bubble/till in EGShopCounter.m, the art in EGShopArt.m, the order and rules
// (plain C, tested off-device) in EGShopModel.h.

@implementation EGGood
@end

@implementation EGCoin
@end

@implementation EGShopCustomer
@end

static const CGFloat kGrabShelf = 60, kGrabGood = 46, kGrabCoin = 48;

@implementation EGShopScene

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_shop" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(255, 232, 170) bottom:EGRGB(255, 190, 120)];
		// Striped awning over a counter with an apple.
		CGFloat w = (s.width - 12) / 8;
		for (int i = 0; i < 8; i++) {
			[(i % 2 ? EGRGB(255, 250, 240) : EGRGB(228, 50, 60)) setFill];
			[[UIBezierPath bezierPathWithRect:CGRectMake(6 + i * w, 6, w + 1, 80)] fill];
			[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(6 + i * w, 60, w + 1, 52)] fill];
		}
		[EGRGB(150, 90, 55) setFill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(0, s.height - 80, s.width, 80)] fill];
		[EGArt fillEllipse:CGRectMake(s.width / 2 - 45, s.height - 150, 90, 80) color:EGRGB(225, 45, 50)];
		[EGArt fillEllipse:CGRectMake(s.width / 2 + 2, s.height - 168, 30, 18) color:EGRGB(80, 170, 70)];
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

+ (NSString *)menuVoice { return @"menu_shop"; }

#pragma mark - Scene

- (SKSpriteNode *)sprite:(SKTexture *)t at:(CGPoint)p z:(CGFloat)z {
	SKSpriteNode *n = [SKSpriteNode spriteNodeWithTexture:t];
	n.position = p;
	n.zPosition = z;
	[self addChild:n];
	return n;
}

- (void)buildScene {
	_autoPlay = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	[self setBackground:[EGShopScene backgroundTexture:self.size]];
	_shelf = [NSMutableArray array];
	_counter = [NSMutableArray array];
	_pool = [NSMutableArray array];
	_coins = [NSMutableArray array];
	_drags = [NSMutableDictionary dictionary];
	_dragOffsets = [NSMutableDictionary dictionary];
	_dragStarts = [NSMutableDictionary dictionary];
	_lamps = [NSMutableArray array];
	_flags = [NSMutableArray array];
	for (int f = 0; f < kShopFocuses; f++) {
		_skills[f] = [EGSkill named:[NSString stringWithUTF8String:EGShopSkillKey(f)] min:1 max:EGShopSkillMax(f) start:1];
		_rough[f] = -1;
	}
	// Autoplay never touches what Ember has been taught, so every demo runs.
	NSDictionary *taught = _autoPlay ? nil : [[NSUserDefaults standardUserDefaults] dictionaryForKey:@"eg.shop.taught"];
	_taught = taught ? [taught mutableCopy] : [NSMutableDictionary dictionary];

	// Shelves: three rows of seven goods, each standing on its board.
	for (int p = 0; p < kShopProducts; p++) {
		EGGood *g = [EGGood spriteNodeWithTexture:[self goodTextureFor:p]];
		int row = p / 7, col = p % 7;
		g.product = p;
		g.slot = p;
		g.shelfScale = EGShopProduct(p).size == EGSizeSmall ? 0.6 : 0.92;
		g.restScale = g.shelfScale;
		[g setScale:g.shelfScale];
		g.position = CGPointMake(kShelfX0 + col * kShelfPitch, kShelfTop[row] + 50 * g.shelfScale - 3);
		g.zPosition = 2;
		[self addChild:g];
		[_shelf addObject:g];
	}

	// The counter, with the scanner, the till and the bag on it.
	SKSpriteNode *counter = [self sprite:[EGShopScene counterTexture:CGSizeMake(1024, 262)] at:CGPointMake(512, 131) z:6];
	counter.blendMode = SKBlendModeReplace;
	_scanner = [self sprite:[EGShopScene scannerTexture] at:kScannerAt z:8];
	_scanLine = [self sprite:[EGShopScene scanLineTexture] at:CGPointMake(kScannerAt.x, kScannerAt.y - 2) z:8.5];
	[_scanLine runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction moveByX:0 y:15 duration:0.55], [SKAction moveByX:0 y:-30 duration:1.1], [SKAction moveByX:0 y:15 duration:0.55] ]]]];
	_tillBody = [self sprite:[EGShopScene tillTexture] at:kTillAt z:8];
	_tray = [self sprite:[EGShopScene trayTexture] at:CGPointMake(905, 35) z:9];
	_tray.alpha = 0;
	_display = [self sprite:[EGShopScene numeral:0 lcd:YES] at:CGPointMake(905, 176) z:10];
	_display.hidden = YES;
	_displayCoin = [self sprite:[EGShopScene coinTexture] at:CGPointMake(940, 176) z:10];
	[_displayCoin setScale:0.52];
	_displayCoin.hidden = YES;
	_bag = [self sprite:[EGShopScene bagTexture] at:kBagAt z:8];
	_okButton = [self sprite:[EGShopScene okTexture] at:kOKAt z:10];
	_okButton.hidden = YES;

	// The door bell and the shop sign, with its three lamps; bunting waits to pop in.
	_bell = [self sprite:[EGShopScene bellTexture] at:CGPointMake(728, 692) z:12];
	_bell.anchorPoint = CGPointMake(0.5, 0.92);
	_sign = [self sprite:[EGShopScene signTexture] at:CGPointMake(310, 652) z:5];
	[_sign setScale:0.85];
	for (int i = 0; i < 3; i++) {
		SKSpriteNode *l = [self sprite:[EGArt dot] at:CGPointMake(328 + i * 34, 654) z:6];
		l.colorBlendFactor = 1;
		l.color = EGRGB(150, 100, 60);
		[l setScale:0.85];
		[_lamps addObject:l];
	}
	NSArray *flagColours = @[ EGRGB(255, 90, 110), EGRGB(255, 200, 50), EGRGB(90, 210, 120), EGRGB(80, 170, 255), EGRGB(190, 110, 255) ];
	for (int i = 0; i < 5; i++) {
		CGFloat t = (i + 0.5) / 5;
		SKSpriteNode *f = [self sprite:[EGShopScene flagTexture] at:CGPointMake(450 + 240 * t, 688 - 104 * t * (1 - t) - 2) z:5];
		f.anchorPoint = CGPointMake(0.5, 1);
		f.colorBlendFactor = 1;
		f.color = flagColours[i];
		f.zRotation = (t - 0.5) * 0.5;
		[f setScale:0];
		[_flags addObject:f];
	}

	NSMutableArray *rings = [NSMutableArray array];
	for (int i = 0; i < 6; i++) {
		SKSpriteNode *r = [self sprite:[EGShopScene ringTexture] at:CGPointZero z:13];
		r.hidden = YES;
		[rings addObject:r];
	}
	_rings = rings;
	_hand = [self sprite:[EGShopScene handTexture] at:CGPointZero z:EGZEffects - 1];
	_hand.anchorPoint = CGPointMake(0.41, 1 - 4.0 / 136);
	_hand.hidden = YES;
	_voice = [SKNode node];
	[self addChild:_voice];
	_bubble = [SKNode node];
	_bubble.position = kBubbleAt;
	_bubble.zPosition = 30;
	_bubble.hidden = YES;
	[self addChild:_bubble];

	_phase = EGPhaseIdle;
	_busy = YES;
	[EGSound say:H(@"welcome")];
	[self after:1.2 run:^{ [self startCustomer]; }];
}

#pragma mark - Update

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	if (_busy || _demoing || _phase == EGPhaseIdle || _phase == EGPhaseArrive || _phase == EGPhaseBag) {
		_idle = 0;
		return;
	}
	if (_hintAt > 0 && !_hintFired) {
		_hintClock += dt;
		if (_hintClock >= _hintAt) {
			_hintFired = YES;
			[self autoHint];
		}
	}
	if (_drags.count) {
		_idle = 0;
		return;
	}
	_idle += dt;
	if (_idle > 9 && _idleNudges < 3) {
		_idle = 0;
		[self idleNudge];
	}
}

#pragma mark - Touch

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)pt {
	_idle = 0;
	_idleNudges = MIN(_idleNudges, 1);
	if (_demoing || _leaving) return NO;
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	SKNode *picked = nil;
	CGPoint at = CGPointZero;

	// Coins first (they lie on the counter), then goods on the counter, then the shelves.
	if (_phase == EGPhasePay && !_busy) {
		EGCoin *best = nil;
		CGFloat bd = kGrabCoin;
		for (EGCoin *c in _coins) {
			CGFloat d = EGDist(pt, c.position);
			if (!c.paid && d < bd && ![_drags.allValues containsObject:c]) { best = c; bd = d; }
		}
		if (best) {
			[EGSound play:@"shop_clink" volume:0.7];
			picked = best;
			at = best.position;
			best.zPosition = 40;
		}
	}
	if (!picked) {
		EGGood *best = nil;
		CGFloat bd = kGrabGood;
		for (EGGood *g in _counter) {
			CGFloat d = EGDist(pt, g.position);
			if (d < bd && ![_drags.allValues containsObject:g]) { best = g; bd = d; }
		}
		if (best) {
			[self hush];
			[EGSound say:[NSString stringWithFormat:@"shop_name_%s", EGShopItem(EGShopProduct(best.product).item)->key]];
			if (_busy) {
				[self pop:best];
				return YES;
			}
			picked = best;
			at = best.position;
			best.carried = YES;
			best.zPosition = 40;
			[best removeActionForKey:@"move"];
		}
	}
	if (!picked) {
		EGGood *shelf = nil;
		CGFloat bd = kGrabShelf;
		for (EGGood *g in _shelf) {
			CGFloat d = EGDist(pt, CGPointMake(g.position.x, g.position.y));
			if (d < bd) { shelf = g; bd = d; }
		}
		if (shelf) {
			[self hush];
			[EGSound say:[NSString stringWithFormat:@"shop_name_%s", EGShopItem(EGShopProduct(shelf.product).item)->key]];
			[self wiggle:shelf];
			EGGood *copy = [self takeGood:shelf.product];
			copy.carried = YES;
			copy.position = shelf.position;
			[self addChild:copy];
			picked = copy;
			at = copy.position;
		}
	}
	if (picked) {
		_drags[key] = picked;
		_dragOffsets[key] = [NSValue valueWithCGPoint:CGPointMake(at.x - pt.x, at.y - pt.y)];
		_dragStarts[key] = [NSValue valueWithCGPoint:pt];
		SKAction *lift = [SKAction scaleTo:picked.xScale * 1.15 duration:0.08];
		[picked runAction:lift withKey:@"lift"];
		return YES;
	}

	// Things to play with.
	if (CGRectContainsPoint([self scannerRect], pt)) {
		[self tapScanner];
		return YES;
	}
	if (CGRectContainsPoint(CGRectInset(_bell.frame, -24, -24), pt)) {
		[EGSound play:@"shop_bell" volume:0.8];
		[_bell removeActionForKey:@"swing"];
		[_bell runAction:[SKAction sequence:@[ [SKAction rotateToAngle:0.3 duration:0.07], [SKAction rotateToAngle:-0.26 duration:0.14],
			[SKAction rotateToAngle:0.18 duration:0.12], [SKAction rotateToAngle:-0.1 duration:0.12], [SKAction rotateToAngle:0 duration:0.1] ]] withKey:@"swing"];
		return YES;
	}
	if (!_okButton.hidden && EGDist(pt, kOKAt) < 52) {
		[self pressOK];
		return YES;
	}
	if (CGRectContainsPoint(CGRectInset(_bag.frame, -10, -10), pt)) {
		[EGSound play:@"shop_rustle" volume:0.6];
		[self wiggle:_bag];
		return YES;
	}
	if (CGRectContainsPoint([self tillRect], pt)) {
		// Any press on the till is a key: boop, show the number, say it. (Not while it is busy with a bill.)
		[EGSound play:@"shop_boop"];
		[self bounce:_tillBody];
		if (_phase == EGPhasePay) {
			if (pt.y < 70) [EGSound play:@"shop_clink" volume:0.6];
		} else if (_phase != EGPhaseScan) {
			int d = (int)arc4random_uniform(10);
			[self showDisplay:d coin:NO];
			[self hush];
			[EGSound say:[NSString stringWithFormat:@"shop_n%d", d]];
			[self removeActionForKey:@"blank"];
			[self runAction:[SKAction sequence:@[ [SKAction waitForDuration:1.6], [SKAction runBlock:^{
				if (self->_phase != EGPhaseScan && self->_phase != EGPhasePay) [self showDisplay:-1 coin:NO];
			}] ]] withKey:@"blank"];
		}
		return YES;
	}
	if (_cust && fabs(pt.x - _cust.position.x) < 90 && pt.y > kCounterEdge && pt.y < 520) {
		[self tapCustomer];
		return YES;
	}
	if (!_bubble.hidden && fabs(pt.x - kBubbleAt.x) < 135 && fabs(pt.y - kBubbleAt.y) < 105) {
		[self tapCustomer];
		return YES;
	}
	return NO;
}

- (void)touchMoved:(UITouch *)touch at:(CGPoint)pt {
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	SKNode *n = _drags[key];
	if (!n) return;
	CGPoint off = [_dragOffsets[key] CGPointValue];
	CGPoint np = CGPointMake(MIN(MAX(pt.x + off.x, 40), self.size.width - 40), MIN(MAX(pt.y + off.y, 40), self.size.height - 90));
	CGFloat dx = np.x - n.position.x;
	n.position = np;
	n.zRotation = MAX(-0.25, MIN(0.25, -dx * 0.02));
	if ([n isKindOfClass:[EGGood class]]) {
		// The scanner beeps for anything held over it.
		EGGood *g = (EGGood *)n;
		BOOL over = CGRectContainsPoint([self scannerRect], np);
		if (over && !g.overScanner) {
			[EGSound play:@"shop_beep" volume:0.8];
			[_scanLine removeActionForKey:@"flash"];
			_scanLine.alpha = 1;
			[_scanLine runAction:[SKAction sequence:@[ [SKAction scaleYTo:3 duration:0.06], [SKAction scaleYTo:1 duration:0.12] ]] withKey:@"flash"];
		}
		g.overScanner = over;
	}
}

- (void)touchEnded:(UITouch *)touch at:(CGPoint)pt {
	NSValue *key = [NSValue valueWithNonretainedObject:touch];
	SKNode *n = _drags[key];
	if (!n) return;
	CGPoint start = [_dragStarts[key] CGPointValue];
	[_drags removeObjectForKey:key];
	[_dragOffsets removeObjectForKey:key];
	[_dragStarts removeObjectForKey:key];
	[n runAction:[SKAction rotateToAngle:0 duration:0.12]];
	CGPoint end = n.position;
	BOOL tapped = EGDist(pt, start) < 14;
	if ([n isKindOfClass:[EGGood class]]) {
		EGGood *g = (EGGood *)n;
		g.overScanner = NO;
		if (tapped && !g.onCounter) {
			[self sendHome:g];     // a tap on the shelf names it; the copy goes straight back
			return;
		}
		[self handleDrop:g at:end];
	} else {
		[self handleCoinDrop:(EGCoin *)n at:end];
	}
}

#pragma mark - Autoplay

// One move per tick through the real touch handlers: mostly right, sometimes wrong, sometimes too
// many, sometimes a stray drop. Demos and the guided tries come up on their own because autoplay
// starts with nothing taught.
- (void)autoPlayStep {
	if (_busy || _demoing || _drags.count || _leaving) {
		[super autoPlayStep];
		return;
	}
	uint32_t roll = arc4random_uniform(10);
	if (roll == 0) {
		[self idleNudge];
		return;
	}
	CGPoint from = CGPointZero, to = CGPointZero;
	BOOL moved = YES;
	switch (_phase) {
		case EGPhaseFetch: {
			int line = [self openLine];
			if (line < 0) { moved = NO; break; }
			int p = EGShopFetchFor(&_order, line);
			if (roll <= 2) {
				// A wrong product: anything the order does not accept.
				for (int tries = 0; tries < 30; tries++) {
					int q = (int)arc4random_uniform(kShopProducts);
					BOOL ok = NO;
					for (int i = 0; i < _order.lines; i++) ok = ok || EGShopAccepts(_order.line[i].want, q);
					if (!ok) { p = q; break; }
				}
			} else {
				// Any product the line accepts.
				int c[kShopProducts], n = 0;
				for (int q = 0; q < kShopProducts; q++) if (EGShopAccepts(_order.line[line].want, q)) c[n++] = q;
				p = c[arc4random_uniform(n)];
			}
			from = _shelf[p].position;
			to = roll == 3 ? CGPointMake(EGRand(150, 700), 600) : [self slotPoint:MIN(11, (int)_counter.count)]; // 3 = dropped back on a shelf
			break;
		}
		case EGPhaseScan: {
			EGGood *g = nil;
			for (EGGood *c in _counter) if (!c.scanned) { g = c; break; }
			if (!g) { moved = NO; break; }
			if (roll >= 7) {
				[self simulateTapAt:kScannerAt];   // a tap on the scanner scans the next one
				return;
			}
			if (roll == 1) {
				// Too many: another one of something she was asked for.
				int p = EGShopFetchFor(&_order, 0);
				from = _shelf[p].position;
				to = [self slotPoint:MIN(11, (int)_counter.count)];
				break;
			}
			from = g.position;
			to = roll == 2 ? CGPointMake(EGRand(150, 400), 110) : kScannerAt;
			break;
		}
		case EGPhasePay: {
			EGCoin *c = nil;
			for (EGCoin *k in _coins) if (!k.paid) { c = k; break; }
			if (_order.pile > _order.total && (_paid >= _order.total || !c || roll == 9)) {
				[self simulateTapAt:kOKAt];   // she thinks she has counted enough
				return;
			}
			if (!c) { moved = NO; break; }
			from = c.position;
			to = roll <= 2 ? CGPointMake(EGRand(150, 450), 120) : CGPointMake(905, 110);
			break;
		}
		default: moved = NO; break;
	}
	if (!moved) {
		[super autoPlayStep];
		return;
	}
	[self touchBegan:nil at:from];
	[self touchMoved:nil at:CGPointMake((from.x + to.x) / 2, (from.y + to.y) / 2 + 60)];
	[self touchMoved:nil at:to];
	[self touchEnded:nil at:to];
}

@end

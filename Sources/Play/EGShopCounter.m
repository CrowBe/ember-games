#import "EGShopInternal.h"

// Goods, the counter, the order bubble, the till display and the coins.

static const CGFloat kSmallGood = 0.65;     // a small apple, watermelon or cupcake next to a big one
static const CGFloat kBubbleScale = 0.935;

@implementation EGShopScene (Counter)

- (SKTexture *)goodTextureFor:(int)product {
	EGProduct q = EGShopProduct(product);
	return [EGShopScene goodTextureForItem:q.item colour:q.colour];
}

- (CGRect)tillRect { return CGRectMake(785, 0, 239, 240); }
- (CGRect)scannerRect { return CGRectMake(kScannerAt.x - 95, kScannerAt.y - 58, 190, 116); }

#pragma mark - Goods

- (EGGood *)takeGood:(int)product {
	EGGood *g = _pool.lastObject;
	SKTexture *tex = [self goodTextureFor:product];
	if (g) {
		[_pool removeLastObject];
		g.texture = tex;
	} else {
		g = [EGGood spriteNodeWithTexture:tex];
	}
	g.size = tex.size;
	g.product = product;
	g.onCounter = g.scanned = g.carried = NO;
	g.alpha = 1;
	g.zRotation = 0;
	g.zPosition = 40;
	g.tick.hidden = YES;
	g.shelfScale = _shelf[product].shelfScale;
	g.restScale = g.shelfScale;
	[g setScale:g.shelfScale];
	return g;
}

- (void)recycleGood:(EGGood *)g {
	[g removeAllActions];
	[g removeFromParent];
	g.tick.hidden = YES;
	[_pool addObject:g];
}

// A small one is a third smaller than a big one, on the shelf and on the counter.
- (CGFloat)sizeFactor:(int)product { return EGShopProduct(product).size == EGSizeSmall ? kSmallGood : 1; }

- (CGPoint)slotPoint:(int)i {
	int col = i % kSlotsPerRow;
	return i < kSlotsPerRow ? CGPointMake(62 + 80 * col, kCounterFront) : CGPointMake(102 + 80 * col, kCounterBack);
}

- (CGFloat)slotScale:(int)i { return i < kSlotsPerRow ? 0.84 : 0.74; }

- (void)layoutCounter:(BOOL)animated {
	for (NSUInteger i = 0; i < _counter.count; i++) {
		EGGood *g = _counter[i];
		CGPoint to = [self slotPoint:(int)i];
		CGFloat sc = [self slotScale:(int)i] * [self sizeFactor:g.product];
		g.zPosition = i < kSlotsPerRow ? 7.5 : 7;
		g.restScale = sc;
		if (g.carried) continue;
		[g removeActionForKey:@"move"];
		if (animated) {
			SKAction *m = [SKAction group:@[ [SKAction moveTo:to duration:0.2], [SKAction scaleTo:sc duration:0.2] ]];
			m.timingMode = SKActionTimingEaseOut;
			[g runAction:m withKey:@"move"];
		} else {
			g.position = to;
			[g setScale:sc];
		}
	}
}

// A good that is not wanted hops back to its own place on the shelf.
- (void)sendHome:(EGGood *)g {
	[g removeActionForKey:@"move"];
	g.carried = NO;
	g.zPosition = 40;
	CGPoint to = _shelf[g.product].position;
	SKAction *fly = [SKAction group:@[ [SKAction moveTo:to duration:0.45], [SKAction scaleTo:g.shelfScale duration:0.45] ]];
	fly.timingMode = SKActionTimingEaseInEaseOut;
	__weak EGShopScene *ws = self;
	__weak EGGood *wg = g;
	[g runAction:[SKAction sequence:@[ fly, [SKAction runBlock:^{
		EGGood *q = wg;
		EGShopScene *s = ws;
		if (q && s) {
			[s pop:s->_shelf[q.product]];
			[s recycleGood:q];
		}
	}] ]] withKey:@"move"];
	[EGSound play:@"bloop" volume:0.6];
}

// A little squash and stretch around the scale the thing is resting at.
- (void)pop:(SKNode *)n {
	if (!n) return;
	CGFloat base = [n isKindOfClass:[EGGood class]] ? ((EGGood *)n).restScale : n.xScale;
	[n removeActionForKey:@"pop"];
	[n runAction:[SKAction sequence:@[ [SKAction scaleTo:base * 1.22 duration:0.1], [SKAction scaleTo:base * 0.94 duration:0.1],
		[SKAction scaleTo:base duration:0.1] ]] withKey:@"pop"];
}

- (void)clearCounter {
	for (EGGood *g in _counter) [self recycleGood:g];
	[_counter removeAllObjects];
}

#pragma mark - Till

- (void)showDisplay:(int)n coin:(BOOL)coin {
	_shown = n;
	if (n < 0) {
		_display.hidden = YES;
		_displayCoin.hidden = YES;
		return;
	}
	SKTexture *t = [EGShopScene numeral:n lcd:YES];
	_display.texture = t;
	_display.size = t.size;
	_display.hidden = NO;
	_display.position = CGPointMake(coin ? 884 : 905, 176);
	_displayCoin.hidden = !coin;
	[_display removeActionForKey:@"flash"];
	_display.xScale = _display.yScale = 1.25;
	[_display runAction:[SKAction scaleTo:1 duration:0.15] withKey:@"flash"];
}

- (CGPoint)coinSpot:(int)i {
	return CGPointMake(610 + 70 * (i % 3), i < 3 ? 224 : 176);
}

- (void)spawnCoins:(int)n from:(CGPoint)from {
	for (EGCoin *c in _coins) [c removeFromParent];
	[_coins removeAllObjects];
	for (int i = 0; i < n; i++) {
		EGCoin *c = [EGCoin spriteNodeWithTexture:[EGShopScene coinTexture]];
		c.home = [self coinSpot:i];
		c.position = from;
		c.zPosition = 12;
		c.paid = NO;
		c.alpha = 0;
		[self addChild:c];
		[_coins addObject:c];
		CGPoint to = c.home;
		SKAction *fly = [SKAction group:@[ [SKAction fadeInWithDuration:0.05], [SKAction moveTo:to duration:0.4] ]];
		fly.timingMode = SKActionTimingEaseIn;
		[c runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.15 + i * 0.2], fly,
			[SKAction runBlock:^{ [EGSound play:@"shop_clink" volume:0.7]; }],
			[SKAction scaleTo:1.2 duration:0.07], [SKAction scaleTo:1 duration:0.08] ]] withKey:@"move"];
	}
}

- (void)openTray:(BOOL)open {
	[_tray removeAllActions];
	if (open) {
		[EGSound play:@"shop_drawer" volume:0.7];
		_tray.alpha = 1;
		_tray.yScale = 0.15;
		[_tray runAction:[SKAction scaleYTo:1 duration:0.25]];
	} else {
		[_tray runAction:[SKAction sequence:@[ [SKAction scaleYTo:0.15 duration:0.2], [SKAction fadeOutWithDuration:0.05] ]]];
	}
}

#pragma mark - Bubble

- (void)hideBubble {
	[_bubble removeAllActions];
	[_bubble removeAllChildren];
	_bubble.hidden = YES;
	_marks = nil;
}

// One tag: the price as a numeral, with coins beside it while the order still shows them.
- (SKNode *)tagForPrice:(int)price dots:(BOOL)dots {
	SKSpriteNode *tag = [SKSpriteNode spriteNodeWithTexture:[EGShopScene tagTexture]];
	SKSpriteNode *num = [SKSpriteNode spriteNodeWithTexture:[EGShopScene numeral:price lcd:NO]];
	num.size = CGSizeMake(num.size.width * 0.42, num.size.height * 0.42);
	num.position = CGPointMake(dots ? -20 : 4, -2);
	[tag addChild:num];
	if (dots) {
		for (int j = 0; j < price; j++) {
			SKSpriteNode *c = [SKSpriteNode spriteNodeWithTexture:[EGShopScene coinTexture]];
			[c setScale:0.27];
			c.position = CGPointMake(2 + j * 15 + (3 - price) * 7, -2);
			[tag addChild:c];
		}
	}
	return tag;
}

- (SKSpriteNode *)bubbleSprite:(SKTexture *)tex at:(CGPoint)p scale:(CGFloat)s {
	SKSpriteNode *n = [SKSpriteNode spriteNodeWithTexture:tex];
	n.position = p;
	[n setScale:s];
	n.zPosition = 1;
	[_bubble addChild:n];
	return n;
}

- (NSMutableArray<SKSpriteNode *> *)buildLine:(int)i of:(int)n {
	EGLine *l = &_order.line[i];
	CGPoint ctr = CGPointMake(-3, 13);
	CGFloat cx = ctr.x + (n == 1 ? 0 : (i == 0 ? -58 : 58));
	CGFloat w = n == 1 ? 200 : 100;
	BOOL wide = n == 1;
	NSMutableArray<SKSpriteNode *> *marks = [NSMutableArray array];
	SKTexture *pic = [self goodTextureFor:l->pic];
	CGFloat sizeMul = l->want.size == EGSizeSmall ? kSmallGood : 1;
	SKTexture *tick = [EGShopScene tickTexture];
	switch (l->show) {
		case EGShowPics: {
			int k = l->count;
			CGFloat pitch = MIN(wide ? 74 : 50, w / k);
			for (int j = 0; j < k; j++) {
				CGPoint at = CGPointMake(cx - (k - 1) * pitch / 2 + j * pitch, ctr.y);
				[self bubbleSprite:pic at:at scale:MIN(0.82, pitch / 92)];
				SKSpriteNode *t = [self bubbleSprite:tick at:CGPointMake(at.x + 18, at.y - 24) scale:0.7];
				t.zPosition = 3;
				t.alpha = 0;
				[marks addObject:t];
			}
			break;
		}
		case EGShowDots: {
			[self bubbleSprite:pic at:CGPointMake(cx - w * 0.22, ctr.y + 4) scale:wide ? 0.8 : 0.56];
			int cols = wide ? 3 : 2;
			CGFloat pitch = wide ? 31 : 24;
			int rows = (l->count + cols - 1) / cols;
			CGFloat dcx = cx + w * 0.24;
			for (int j = 0; j < l->count; j++) {
				int r = j / cols, c = j % cols;
				int inRow = (r == rows - 1) ? l->count - r * cols : cols;
				CGPoint at = CGPointMake(dcx + (c - (inRow - 1) / 2.0) * pitch, ctr.y + 4 + ((rows - 1) / 2.0 - r) * pitch);
				SKSpriteNode *d = [self bubbleSprite:[EGArt dot] at:at scale:wide ? 0.78 : 0.6];
				d.colorBlendFactor = 1;
				d.color = EGRGB(255, 140, 50);
				d.alpha = 0.28;
				[marks addObject:d];
			}
			break;
		}
		case EGShowNumeral: {
			[self bubbleSprite:pic at:CGPointMake(cx - w * 0.24, ctr.y + 2) scale:wide ? 0.8 : 0.54];
			[self bubbleSprite:[EGShopScene numeral:l->count lcd:NO] at:CGPointMake(cx + w * 0.22, ctr.y + 2) scale:wide ? 0.95 : 0.6];
			SKSpriteNode *t = [self bubbleSprite:tick at:CGPointMake(cx + w * 0.4, ctr.y + 40) scale:0.8];
			t.zPosition = 3;
			t.alpha = 0;
			[marks addObject:t];
			break;
		}
		case EGShowPicture:
		case EGShowSilhouette: {
			BOOL tagged = _order.priced;
			CGFloat s = (wide ? 0.95 : 0.7) * sizeMul;
			SKSpriteNode *p = [self bubbleSprite:pic at:CGPointMake(cx, ctr.y + (tagged ? 14 : 0)) scale:s];
			if (l->show == EGShowSilhouette) {
				p.colorBlendFactor = 1;
				p.color = EGRGB(86, 92, 112);
			}
			if (l->show == EGShowSilhouette && l->want.colour >= 0) {
				SKSpriteNode *sw = [self bubbleSprite:[EGArt dot] at:CGPointMake(cx + (wide ? 74 : 44), ctr.y + 34) scale:wide ? 1.5 : 1.1];
				sw.colorBlendFactor = 1;
				sw.color = [EGShopScene swatchColour:l->want.colour];
			}
			if (tagged) {
				SKNode *tag = [self tagForPrice:l->price dots:_order.tagDots];
				tag.position = CGPointMake(cx, ctr.y - 52);
				tag.zPosition = 2;
				[tag setScale:wide ? 0.95 : 0.8];
				[_bubble addChild:tag];
			}
			SKSpriteNode *t = [self bubbleSprite:tick at:CGPointMake(cx + (wide ? 76 : 44), ctr.y + 46) scale:0.8];
			t.zPosition = 3;
			t.alpha = 0;
			[marks addObject:t];
			break;
		}
		case EGShowSwatch: {
			SKSpriteNode *ring = [self bubbleSprite:[EGArt dot] at:CGPointMake(cx, ctr.y) scale:wide ? 3.1 : 2.2];
			ring.colorBlendFactor = 1;
			ring.color = EGRGB(190, 190, 200);
			SKSpriteNode *sw = [self bubbleSprite:[EGArt dot] at:CGPointMake(cx, ctr.y) scale:wide ? 2.8 : 2.0];
			sw.colorBlendFactor = 1;
			sw.color = [EGShopScene swatchColour:l->want.colour];
			SKSpriteNode *t = [self bubbleSprite:tick at:CGPointMake(cx + (wide ? 66 : 38), ctr.y + 46) scale:0.8];
			t.zPosition = 3;
			t.alpha = 0;
			[marks addObject:t];
			break;
		}
		default: {
			[self bubbleSprite:[EGShopScene questionTexture] at:CGPointMake(cx, ctr.y + 2) scale:wide ? 1.0 : 0.72];
			SKSpriteNode *t = [self bubbleSprite:tick at:CGPointMake(cx + (wide ? 50 : 34), ctr.y + 46) scale:0.8];
			t.zPosition = 3;
			t.alpha = 0;
			[marks addObject:t];
			break;
		}
	}
	return marks;
}

- (void)buildBubble {
	[self hideBubble];
	SKSpriteNode *bg = [SKSpriteNode spriteNodeWithTexture:[EGShopScene bubbleTexture]];
	bg.size = CGSizeMake(280 * kBubbleScale, 226 * kBubbleScale);
	[_bubble addChild:bg];
	NSMutableArray *all = [NSMutableArray array];
	for (int i = 0; i < _order.lines; i++) [all addObject:[self buildLine:i of:_order.lines]];
	_marks = all;
	_bubble.hidden = NO;
	_bubble.alpha = 1;
	[_bubble setScale:0.01];
	[_bubble runAction:[SKAction sequence:@[ [SKAction scaleTo:1.1 duration:0.18], [SKAction scaleTo:1 duration:0.1] ]]];
	[self refreshBubble];
}

// Fill in what she has already fetched: ticks on pictures, dots turning bright, a tick when done.
- (void)refreshBubble {
	for (int i = 0; i < _order.lines && i < (int)_marks.count; i++) {
		EGLine *l = &_order.line[i];
		NSArray<SKSpriteNode *> *marks = _marks[i];
		for (NSUInteger j = 0; j < marks.count; j++) {
			SKSpriteNode *m = marks[j];
			BOOL on;
			CGFloat want;
			if (l->show == EGShowPics) {
				on = (int)j < l->have;
				want = on ? 1 : 0;
			} else if (l->show == EGShowDots) {
				on = (int)j < l->have;
				want = on ? 1 : 0.28;
			} else {
				on = l->have >= l->count;
				want = on ? 1 : 0;
			}
			if (on && m.alpha < 0.5) {
				[m runAction:[SKAction sequence:@[ [SKAction scaleBy:1.5 duration:0.1], [SKAction scaleBy:1 / 1.5 duration:0.12] ]]];
			}
			m.alpha = want;
		}
	}
}

@end

#import "EGDoctorInternal.h"
#import <QuartzCore/QuartzCore.h>

// What each tool does, and what a drop means for the current step.
//
// Pretend first: dropping any tool on the patient at any time plays that tool's effect. Afterwards
// -judge asks whether it also did what the visit's step needed. A wrong tool, or the right tool
// in the wrong place, is answered kindly (the patient says what it touched and where the
// problem is) and never counts against her.

static const CGPoint kBottleDock = { 745, 410 };

@implementation EGDoctorScene (Tools)

#pragma mark - Tray and items

- (DrToolNode *)makeTool:(int)tool variant:(int)variant {
	DrToolNode *t = [DrToolNode spriteNodeWithTexture:[EGDoctorScene toolTexture:tool variant:variant]];
	t.tool = tool;
	t.variant = variant;
	SKSpriteNode *halo = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene ringTexture]];
	halo.zPosition = -1;
	halo.hidden = YES;
	[halo setScale:t.size.width > 140 ? 0.95 : 0.78];
	t.halo = halo;
	[t addChild:halo];
	return t;
}

- (void)buildTray {
	SKSpriteNode *tray = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene trayTexture]];
	tray.position = CGPointMake(512, DR_TRAY_H / 2);
	tray.zPosition = 20;
	[self addChild:tray];
	_tray = [NSMutableArray array];
	for (int i = 0; i < DrTrayCount; i++) {
		DrToolNode *t = [self makeTool:i variant:0];
		t.home = CGPointMake(DR_SLOT_W * i + DR_SLOT_W / 2, 80);
		t.homeScale = 0.9;
		t.position = t.home;
		[t setScale:t.homeScale];
		t.zPosition = 22;
		[self addChild:t];
		[_tray addObject:t];
	}
}

- (CGPoint)tipOf:(DrToolNode *)t {
	DrFPt tip = DrToolTip(t.tool);
	return CGPointMake(t.position.x + tip.x * t.xScale, t.position.y + tip.y * t.yScale);
}

- (void)restoreIcon:(DrToolNode *)t {
	SKTexture *icon = [EGDoctorScene toolTexture:t.tool variant:t.variant];
	t.texture = icon;
	t.size = icon.size;
	t.alpha = 1;
}

- (void)sendHome:(DrToolNode *)t {
	[t removeActionForKey:@"move"];
	SKAction *back = [SKAction group:@[ [SKAction moveTo:t.home duration:0.35], [SKAction scaleTo:t.homeScale duration:0.35], [SKAction rotateToAngle:0 duration:0.2] ]];
	back.timingMode = SKActionTimingEaseOut;
	__weak EGDoctorScene *ws = self;
	[t runAction:[SKAction sequence:@[ back, [SKAction runBlock:^{
		t.zPosition = t.tool < DrTrayCount ? 22 : 23;
		[ws restoreIcon:t];
	}] ]] withKey:@"move"];
	[EGSound play:@"doctor_bloop" volume:0.45];
}

// Items for the middle of a visit: cast rolls, tweezers, the warm bottle. They pop in on the left.
- (void)offerItems {
	[self clearItems];
	DrStep *st = [self step];
	if (!st || st->tool < DrTrayCount) return;
	NSMutableArray<DrToolNode *> *made = [NSMutableArray array];
	if (st->tool == DrCastRoll) {
		int order[6] = { 0, 1, 2, 3, 4, 5 };
		for (int i = 5; i > 0; i--) { int j = (int)DrRnd(i + 1), tmp = order[i]; order[i] = order[j]; order[j] = tmp; }
		static const CGPoint spots[4] = { { 100, 450 }, { 225, 450 }, { 100, 310 }, { 225, 310 } };
		for (int i = 0; i < 4; i++) {
			DrToolNode *t = [self makeTool:DrCastRoll variant:order[i]];
			t.home = spots[i];
			[made addObject:t];
		}
	} else {
		DrToolNode *t = [self makeTool:st->tool variant:0];
		t.home = CGPointMake(170, 380);
		[made addObject:t];
	}
	int i = 0;
	for (DrToolNode *t in made) {
		t.homeScale = 1;
		t.position = t.home;
		[t setScale:0.01];
		t.zPosition = 23;
		[self addChild:t];
		[_items addObject:t];
		[t runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.35 + i * 0.12], [SKAction scaleTo:1.15 duration:0.15], [SKAction scaleTo:1 duration:0.1],
			[SKAction runBlock:^{ [EGSound play:@"doctor_pop" volume:0.5]; [self glowTool:t on:YES]; }] ]]];
		i++;
	}
}

- (void)clearItems {
	for (DrToolNode *t in _items) {
		[t removeAllActions];
		[t runAction:[SKAction sequence:@[ [SKAction scaleTo:0.01 duration:0.2], [SKAction removeFromParent] ]]];
	}
	[_items removeAllObjects];
}

#pragma mark - What a step puts on screen

- (void)stepBegan {
	DrStep *st = [self step];
	if (!st) return;
	if (st->tool >= DrTrayCount) [self offerItems];
}

- (SKSpriteNode *)attach:(SKTexture *)tex at:(DrPt)p z:(CGFloat)z name:(NSString *)name {
	SKSpriteNode *n = [SKSpriteNode spriteNodeWithTexture:tex];
	n.position = CGPointMake(p.x, p.y);
	n.zPosition = z;
	n.name = name;
	[_fx addChild:n];
	[_ailNodes addObject:n];
	return n;
}

- (void)pulse:(SKNode *)n by:(CGFloat)amount {
	[n runAction:[SKAction repeatActionForever:[SKAction sequence:@[ [SKAction scaleTo:1 + amount duration:0.5], [SKAction scaleTo:1 duration:0.5] ]]]];
}

// What is wrong, drawn on the patient.
- (void)setupAilment {
	DrStep *st = &_visit.steps[0];
	int side = _visit.side;
	switch (_visit.ailment) {
		case DrABump:
			if (_visit.markShown) {
				for (int k = 0; k < st->nparts; k++) {
					DrSpot sp[4];
					int n = DrPartSpots(st->parts[k], _visit.animal, sp);
					int pick = 0;
					for (int i = 0; i < n; i++) if (sp[i].side < 0 || sp[i].side == side) { pick = i; break; }
					SKSpriteNode *m = [self attach:[EGDoctorScene markTexture] at:(DrPt){ sp[pick].c.x, sp[pick].c.y } z:4 name:@"mark"];
					m.userData = [@{ @"part" : @(st->parts[k]) } mutableCopy];
					if (_visit.markPulse) [self pulse:m by:0.18];
				}
			}
			break;
		case DrASniffles: {
			SKSpriteNode *nose = [self attach:[EGArt dot] at:(DrPt){ 0, 222 } z:4 name:@"nose"];
			nose.size = CGSizeMake(34, 28);
			nose.color = EGRGB(255, 80, 100);
			nose.colorBlendFactor = 1;
			nose.alpha = 0.7;
			SKSpriteNode *drip = [self attach:[EGDoctorScene dropletTexture] at:(DrPt){ -2, 202 } z:4 name:@"drip"];
			[drip runAction:[SKAction repeatActionForever:[SKAction sequence:@[
				[SKAction group:@[ [SKAction moveByX:0 y:-26 duration:0.9], [SKAction sequence:@[ [SKAction waitForDuration:0.5], [SKAction fadeOutWithDuration:0.4] ]] ]],
				[SKAction moveByX:0 y:26 duration:0], [SKAction fadeInWithDuration:0.15] ]]]];
			break;
		}
		case DrAFever: {
			for (int s = -1; s <= 1; s += 2) {
				SKSpriteNode *c = [self attach:[EGArt dot] at:(DrPt){ s * 58, 212 } z:4 name:@"flush"];
				c.size = CGSizeMake(54, 40);
				c.color = EGRGB(255, 70, 80);
				c.colorBlendFactor = 1;
				c.alpha = 0.5;
				[c runAction:[SKAction repeatActionForever:[SKAction sequence:@[ [SKAction fadeAlphaTo:0.75 duration:0.7], [SKAction fadeAlphaTo:0.4 duration:0.7] ]]]];
				SKSpriteNode *sweat = [self attach:[EGDoctorScene dropletTexture] at:(DrPt){ s * 72, 280 } z:4 name:@"sweat"];
				[sweat runAction:[SKAction repeatActionForever:[SKAction sequence:@[
					[SKAction group:@[ [SKAction moveByX:0 y:-32 duration:1.0], [SKAction sequence:@[ [SKAction waitForDuration:0.6], [SKAction fadeOutWithDuration:0.4] ]] ]],
					[SKAction moveByX:0 y:32 duration:0], [SKAction fadeInWithDuration:0.2] ]]]];
			}
			for (int i = 0; i < 3; i++) {
				SKSpriteNode *p = [self attach:[EGDoctorScene puffTexture] at:(DrPt){ -34 + i * 34, 312 } z:6 name:@"steam"];
				p.alpha = 0;
				[p setScale:0.6];
				[p runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.5], [SKAction repeatActionForever:[SKAction sequence:@[
					[SKAction group:@[ [SKAction moveByX:0 y:60 duration:1.5], [SKAction scaleTo:1.1 duration:1.5],
						[SKAction sequence:@[ [SKAction fadeAlphaTo:0.85 duration:0.4], [SKAction fadeOutWithDuration:1.1] ]] ]],
					[SKAction moveByX:0 y:-60 duration:0], [SKAction scaleTo:0.6 duration:0] ]]] ]]];
			}
			break;
		}
		case DrASpots: {
			DrSpotPositions(st->count, DrRnd, _spots);
			_spotMask = 0;
			for (int i = 0; i < st->count; i++) {
				SKSpriteNode *s = [self attach:[EGDoctorScene spotTexture] at:_spots[i] z:4 name:@"spot"];
				[_spotNodes addObject:s];
				[s setScale:0.01];
				[s runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.1 * i], [SKAction scaleTo:1.2 duration:0.12], [SKAction scaleTo:1 duration:0.08] ]]];
			}
			break;
		}
		case DrATummy: {
			SKSpriteNode *p = [self attach:[EGDoctorScene painTexture] at:(DrPt){ 0, 62 } z:4 name:@"pain"];
			[self pulse:p by:0.15];
			[EGSound play:@"doctor_rumble" volume:0.6];
			break;
		}
		case DrABreak: {
			DrPt b = DrBreakPoint(_visit.limb);
			SKSpriteNode *p = [self attach:[EGDoctorScene painTexture] at:(DrPt){ b.x + (b.x < 0 ? -26 : 26), b.y + 26 } z:4 name:@"pain"];
			[p setScale:0.75];
			[self pulse:p by:0.15];
			break;
		}
		default: {
			DrSpot sp[4];
			int n = DrPartSpots(DrEar, _visit.animal, sp);
			for (int i = 0; i < n; i++) {
				if (sp[i].side != side) continue;
				SKSpriteNode *p = [self attach:[EGDoctorScene painTexture] at:(DrPt){ sp[i].c.x + (side ? 30 : -30), sp[i].c.y + 24 } z:4 name:@"pain"];
				[p setScale:0.6];
				[self pulse:p by:0.2];
			}
			break;
		}
	}
}

- (void)removeAilmentNamed:(NSString *)name {
	for (SKNode *n in [_ailNodes copy]) {
		if (![n.name isEqualToString:name]) continue;
		[n removeAllActions];
		[n runAction:[SKAction sequence:@[ [SKAction fadeOutWithDuration:0.4], [SKAction removeFromParent] ]]];
		[_ailNodes removeObject:n];
	}
}

- (void)clearAilment {
	for (SKNode *n in _ailNodes) { [n removeAllActions]; [n removeFromParent]; }
	[_ailNodes removeAllObjects];
	for (SKNode *n in _plasters) { [n removeAllActions]; [n removeFromParent]; }
	[_plasters removeAllObjects];
	[_spotNodes removeAllObjects];
	_spotMask = 0;
	[_cast removeFromParent];
	_cast = nil;
	[self clearItems];
	[_bottle removeAllActions];
	if (_bottle) { _bottle.position = _bottle.home; [_bottle setScale:_bottle.homeScale]; _bottle.zPosition = 22; }
	_bottle = nil;
	for (SKNode *n in _doseDots) [n removeFromParent];
	[_doseDots removeAllObjects];
	[_bottleLabel removeFromParent];
	_bottleLabel = nil;
	[_spoon removeFromParent];
	_spoon = nil;
	[_viewBubble removeFromParent];
	_viewBubble = nil;
	_viewLady = nil;
	[_gauge removeFromParent];
	_gauge = nil;
	[_paw removeAllActions];
	_paw.hidden = YES;
	_lens.hidden = YES;
	_found = NO;
	_lensOver = NO;
	_toolBusy = NO;
	_dragging = NO;
	_dragTool = nil;
	for (DrToolNode *t in _tray) { [t removeAllActions]; t.position = t.home; [t setScale:t.homeScale]; [t setZRotation:0]; [self restoreIcon:t]; t.halo.hidden = YES; }
	_patient.hidden = YES;
}

#pragma mark - Dropping a tool

- (void)dropTool:(DrToolNode *)t {
	if (t.tool == DrXray) {
		BOOL used = _lensOver;
		_lensOver = NO;
		if (_found) return;                       // the find already closes the lens
		_lens.hidden = YES;
		t.alpha = 1;
		DrStep *st = [self step];
		if (used && st && !_demoing && st->tool != DrXray && st->tool < DrTrayCount) [self wrongToolUsed:t];
		return;
	}
	CGPoint tip = [self tipOf:t];
	DrPt local = [self localPoint:tip];
	int part = -1, side = -1;
	BOOL hit = _phase == DrPhaseTreat && DrHit(local, _visit.animal, &part, &side);
	if (!hit) {
		[self sendHome:t];
		return;
	}
	[self runEffect:t part:part side:side at:local forDemo:NO];
}

// The tool does its thing; afterwards the step is judged (unless this is a demo).
- (void)runEffect:(DrToolNode *)t part:(int)part side:(int)side at:(DrPt)local forDemo:(BOOL)demo {
	_toolBusy = YES;
	if (!demo) [self hush];    // older prompts are stale now; what this drop says queues up in order
	NSTimeInterval d = 0.8;
	BOOL judged = YES;     // does the drop go on to -judge?
	BOOL goHome = YES;
	_effectChat = nil;     // an effect may set the tool's own fun line; it is said only if the drop is not answered
	switch (t.tool) {
		case DrSteth: d = [self effectSteth:t part:part at:local]; break;
		case DrThermo: d = [self effectThermo:t at:local]; break;
		case DrPlaster: d = [self effectPlaster:t part:part side:side at:local]; break;
		case DrMedicine:
			if ([self step] && [self step]->kind == DrDose && !_bottle) { [self dockBottle:t]; _toolBusy = NO; return; }
			d = [self effectSip:t at:local];
			break;
		case DrCream: d = [self effectCream:t at:local]; break;
		case DrTissue: d = [self effectTissue:t part:part at:local]; break;
		case DrScope: d = [self effectScope:t part:part side:side at:local]; break;
		case DrCastRoll: d = [self effectCast:t part:part side:side]; goHome = ![self castFitsPart:part side:side]; break;
		case DrTweezers: d = [self effectTweezers:t at:local]; break;
		case DrWarmBottle: d = [self effectWarm:t at:local]; break;
		default: break;
	}
	if (demo) judged = NO;
	[self later:d run:^(EGDoctorScene *s) {
		s->_toolBusy = NO;
		if (goHome) [s sendHome:t];
		BOOL answered = judged && [s judge:t part:part side:side];
		NSString *chat = s->_effectChat;
		s->_effectChat = nil;
		if (!answered && chat && !s->_demoing) [s sayClip:chat after:0];
	}];
}

- (void)snap:(DrToolNode *)t toLocal:(DrPt)p duration:(NSTimeInterval)d {
	CGPoint target = [self scenePoint:p];
	DrFPt tip = DrToolTip(t.tool);
	CGPoint pos = CGPointMake(target.x - tip.x * t.xScale, target.y - tip.y * t.yScale);
	SKAction *m = [SKAction moveTo:pos duration:d];
	m.timingMode = SKActionTimingEaseOut;
	[t runAction:m withKey:@"move"];
}

- (void)heartAt:(DrPt)p delay:(NSTimeInterval)delay {
	__weak EGDoctorScene *ws = self;
	NSInteger gen = _gen;
	[self after:delay run:^{
		EGDoctorScene *s = ws;
		if (!s || s->_gen != gen) return;
		[EGSound play:@"doctor_heart"];
		SKSpriteNode *h = [SKSpriteNode spriteNodeWithTexture:[EGArt heart]];
		h.color = EGRGB(255, 80, 110);
		h.colorBlendFactor = 1;
		h.position = [s scenePoint:(DrPt){ p.x + 30, p.y + 20 }];
		h.zPosition = EGZEffects - 3;
		[h setScale:0.4];
		[s addChild:h];
		[h runAction:[SKAction sequence:@[ [SKAction group:@[ [SKAction scaleTo:1.4 duration:0.35], [SKAction moveByX:20 y:50 duration:0.7], [SKAction fadeOutWithDuration:0.7] ]],
			[SKAction removeFromParent] ]]];
		[s->_rig runAction:[SKAction sequence:@[ [SKAction scaleTo:1.015 duration:0.1], [SKAction scaleTo:1 duration:0.15] ]]];
	}];
}

- (NSTimeInterval)effectSteth:(DrToolNode *)t part:(int)part at:(DrPt)local {
	[self snap:t toLocal:local duration:0.2];
	[self heartAt:local delay:0.25];
	[self heartAt:local delay:1.0];
	BOOL tummyAche = _visit.ailment == DrATummy && [self step] && [self step]->tool == DrSteth;
	BOOL torso = part == DrTummy || part == DrNeck || part == DrShoulder;
	if (tummyAche && part == DrTummy) [self after:0.5 run:^{ [EGSound play:@"doctor_rumble" volume:0.7]; }];
	if (!torso) {
		[self flashMood:DrMoodGiggle for:1.0];
		[self after:0.3 run:^{ [EGSound play:@"doctor_giggle"]; }];
	}
	if (!tummyAche && !_demoing) _effectChat = torso ? @"doctor_heartbeat" : @"doctor_tickle";
	return 1.7;
}

- (NSTimeInterval)effectThermo:(DrToolNode *)t at:(DrPt)local {
	DrPt mouth = { 10, 196 };
	[self snap:t toLocal:mouth duration:0.25];
	[EGSound play:@"doctor_thermo"];
	BOOL fever = _visit.ailment == DrAFever;
	// A gauge beside the head climbs, red for a fever, green when all is well.
	[_gauge removeFromParent];
	_gauge = [SKNode node];
	_gauge.position = CGPointMake(DR_PATIENT_X + 190, DR_PATIENT_Y + 270);
	_gauge.zPosition = 26;
	SKSpriteNode *frame = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene gaugeTexture]];
	SKSpriteNode *fill = [SKSpriteNode spriteNodeWithColor:fever ? EGRGB(232, 52, 62) : EGRGB(67, 209, 122) size:CGSizeMake(14, 100)];
	fill.anchorPoint = CGPointMake(0.5, 0);
	fill.position = CGPointMake(0, -50);
	fill.yScale = 0.05;
	[_gauge addChild:fill];
	[_gauge addChild:frame];
	frame.zPosition = 1;
	[self addChild:_gauge];
	[fill runAction:[SKAction scaleYTo:fever ? 0.95 : 0.5 duration:1.6]];
	[self after:1.7 run:^{
		if (fever) {
			[EGSound play:@"doctor_steam"];
			[self burstAt:[self scenePoint:(DrPt){ 0, 310 }] color:EGRGB(255, 255, 255) count:8 texture:[EGDoctorScene puffTexture] spread:120];
			[self flashMood:DrMoodOoh for:1.2];
		} else {
			[EGSound play:@"sparkle" volume:0.6];
			[self burstAt:self->_gauge.position color:EGRGB(120, 230, 150) count:6];
		}
	}];
	if (!fever && !_demoing) _effectChat = @"doctor_temp_ok";
	SKNode *g = _gauge;
	[g runAction:[SKAction sequence:@[ [SKAction waitForDuration:3.0], [SKAction fadeOutWithDuration:0.3], [SKAction removeFromParent] ]]];
	return 2.5;
}

- (SKSpriteNode *)stickPlasterAt:(DrPt)p part:(int)part side:(int)side {
	DrSpot sp[4];
	int n = DrPartSpots(part, _visit.animal, sp);
	DrPt at = p;
	for (int i = 0; i < n; i++) {
		if (sp[i].side >= 0 && side >= 0 && sp[i].side != side) continue;
		if (hypotf(sp[i].c.x - p.x, sp[i].c.y - p.y) < sp[i].r + 10) { at = (DrPt){ sp[i].c.x, sp[i].c.y }; break; }
	}
	SKSpriteNode *pl = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene plasterTexture]];
	pl.position = CGPointMake(at.x, at.y);
	pl.zPosition = 5;
	pl.zRotation = EGRand(-0.5, 0.5);
	[pl setScale:1.4];
	[_fx addChild:pl];
	[_plasters addObject:pl];
	if (_plasters.count > 8) { [_plasters[0] removeFromParent]; [_plasters removeObjectAtIndex:0]; }
	[pl runAction:[SKAction scaleTo:0.9 duration:0.12]];
	[EGSound play:@"doctor_plaster"];
	return pl;
}

- (NSTimeInterval)effectPlaster:(DrToolNode *)t part:(int)part side:(int)side at:(DrPt)local {
	[self stickPlasterAt:local part:part side:side];
	[self flashMood:DrMoodOoh for:0.5];
	[self hideMarkForPart:part];
	// Naming the part is vocabulary, but only when nothing else answers the drop.
	if (!_demoing) _effectChat = DrClipS("name", DrPartTable()[part].name);
	[t runAction:[SKAction sequence:@[ [SKAction scaleTo:t.homeScale * 1.4 duration:0.06], [SKAction scaleTo:t.homeScale * 1.1 duration:0.08] ]]];
	return 0.35;
}

- (void)hideMarkForPart:(int)part {
	for (SKNode *n in [_ailNodes copy]) {
		if (![n.name isEqualToString:@"mark"] || [n.userData[@"part"] intValue] != part) continue;
		[n removeAllActions];
		[self burstAt:[self scenePoint:(DrPt){ (float)n.position.x, (float)n.position.y }] color:EGRGB(255, 215, 60) count:6];
		[n runAction:[SKAction sequence:@[ [SKAction group:@[ [SKAction scaleTo:0.1 duration:0.25], [SKAction fadeOutWithDuration:0.25] ]], [SKAction removeFromParent] ]]];
		[_ailNodes removeObject:n];
		break;
	}
}

- (NSTimeInterval)effectSip:(DrToolNode *)t at:(DrPt)local {
	[self snap:t toLocal:(DrPt){ 10, 200 } duration:0.25];
	[self after:0.4 run:^{
		[EGSound play:@"doctor_gulp"];
		[self flashMood:DrMoodOoh for:0.4];
	}];
	[self after:0.9 run:^{ [self flashMood:DrMoodHappy for:0.8]; }];
	if (!_demoing) _effectChat = @"doctor_yummy";
	return 1.5;
}

- (SKSpriteNode *)blobAt:(DrPt)p {
	SKSpriteNode *b = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene puffTexture]];
	b.position = CGPointMake(p.x, p.y);
	b.zPosition = 5;
	[b setScale:0.2];
	[_fx addChild:b];
	[b runAction:[SKAction scaleTo:0.55 duration:0.12]];
	return b;
}

- (NSTimeInterval)effectCream:(DrToolNode *)t at:(DrPt)local {
	// The drop itself dabs one blob (and a spot, if it is on one).
	[self dabAt:[self tipOf:t]];
	return 0.35;
}

- (NSTimeInterval)effectTissue:(DrToolNode *)t part:(int)part at:(DrPt)local {
	[self snap:t toLocal:local duration:0.15];
	SKAction *wipe = [SKAction sequence:@[ [SKAction moveByX:-14 y:0 duration:0.1], [SKAction moveByX:28 y:0 duration:0.14], [SKAction moveByX:-28 y:0 duration:0.14], [SKAction moveByX:14 y:0 duration:0.1] ]];
	[t runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.15], wipe ]]];
	if (part == DrNose) {
		[self after:0.3 run:^{ [EGSound play:@"doctor_honk"]; [self flashMood:DrMoodAchoo for:0.9]; }];
		[self removeAilmentNamed:@"nose"];
		[self removeAilmentNamed:@"drip"];
		return 1.3;
	}
	[self after:0.3 run:^{ [EGSound play:@"doctor_giggle" volume:0.7]; [self flashMood:DrMoodGiggle for:0.8]; }];
	return 0.9;
}

- (NSTimeInterval)effectWarm:(DrToolNode *)t at:(DrPt)local {
	[self snap:t toLocal:(DrPt){ 0, 60 } duration:0.25];
	[self after:0.3 run:^{ [EGSound play:@"doctor_warm"]; [self flashMood:DrMoodHappy for:1.2]; }];
	[self removeAilmentNamed:@"pain"];
	return 1.5;
}

#pragma mark - Otoscope and tweezers

- (void)closeBubble {
	SKSpriteNode *b = _viewBubble;
	_viewBubble = nil;
	_viewLady = nil;
	[b runAction:[SKAction sequence:@[ [SKAction group:@[ [SKAction scaleTo:0.1 duration:0.2], [SKAction fadeOutWithDuration:0.2] ]], [SKAction removeFromParent] ]]];
}

- (SKSpriteNode *)openBubble:(SKTexture *)tex at:(CGPoint)p {
	[self closeBubble];
	SKSpriteNode *b = [SKSpriteNode spriteNodeWithTexture:tex];
	b.position = CGPointMake(MIN(MAX(p.x, 130), 900), MIN(MAX(p.y, 330), 640));
	b.zPosition = 28;
	[b setScale:0.1];
	[self addChild:b];
	[b runAction:[SKAction sequence:@[ [SKAction scaleTo:1.1 duration:0.18], [SKAction scaleTo:1 duration:0.1] ]]];
	[EGSound play:@"doctor_pop" volume:0.5];
	_viewBubble = b;
	return b;
}

- (NSTimeInterval)effectScope:(DrToolNode *)t part:(int)part side:(int)side at:(DrPt)local {
	[self snap:t toLocal:local duration:0.2];
	DrStep *st = [self step];
	BOOL earStep = _visit.ailment == DrAEar && st && st->tool == DrScope;
	if (part == DrEar) {
		CGPoint ear = [self scenePoint:local];
		BOOL lady = earStep && side == _visit.side;
		SKSpriteNode *b = [self openBubble:[EGDoctorScene earViewTexture] at:CGPointMake(ear.x + (side ? 140 : -140), ear.y + 20)];
		if (lady) {
			SKSpriteNode *l = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene ladybirdTexture]];
			l.position = CGPointMake(6, -4);
			l.zPosition = 1;
			[l setScale:1.5];
			[b addChild:l];
			_viewLady = l;
			[l runAction:[SKAction repeatActionForever:[SKAction sequence:@[ [SKAction rotateToAngle:0.3 duration:0.35], [SKAction rotateToAngle:-0.3 duration:0.35] ]]]];
			[self after:0.35 run:^{ [EGSound play:@"doctor_ladybird" volume:0.6]; }];
			return 1.3;
		}
		[self after:2.2 run:^{ if (self->_viewBubble == b) [self closeBubble]; }];
		return 1.0;
	}
	if (part == DrChin || part == DrNose || part == DrCheek) {
		[self openBubble:[EGDoctorScene mouthViewTexture] at:CGPointMake(DR_PATIENT_X + 190, DR_PATIENT_Y + 200)];
		[self flashMood:DrMoodOoh for:2.0];
		if (!_demoing) _effectChat = @"doctor_aaah";
		SKSpriteNode *b = _viewBubble;
		[self after:2.2 run:^{ if (self->_viewBubble == b) [self closeBubble]; }];
		return 1.0;
	}
	[self flashMood:DrMoodGiggle for:0.9];
	[self after:0.2 run:^{ [EGSound play:@"doctor_giggle" volume:0.7]; }];
	return 0.9;
}

- (NSTimeInterval)effectTweezers:(DrToolNode *)t at:(DrPt)local {
	[self snap:t toLocal:local duration:0.2];
	[self after:0.3 run:^{ [EGSound play:@"doctor_tick"]; }];
	return 0.8;
}

// The ladybird is lifted out, buzzes round the patient and flies off to the window.
- (void)releaseLadybird {
	SKSpriteNode *l = _viewLady;
	CGPoint at = _viewBubble ? [self convertPoint:l.position fromNode:_viewBubble] : CGPointMake(600, 450);
	[l removeFromParent];
	_viewLady = nil;
	[self closeBubble];
	if (!l) return;
	l.position = at;
	l.zPosition = 30;
	[l setScale:1.0];
	l.zRotation = 0;
	[self addChild:l];
	[EGSound play:@"doctor_ladybird"];
	CGPoint head = [self scenePoint:(DrPt){ 0, 330 }];
	SKAction *path = [SKAction sequence:@[
		[SKAction moveTo:CGPointMake(head.x - 90, head.y + 30) duration:0.5],
		[SKAction moveTo:CGPointMake(head.x + 90, head.y + 70) duration:0.6],
		[SKAction moveTo:CGPointMake(710, 620) duration:0.7] ]];
	path.timingMode = SKActionTimingEaseInEaseOut;
	[l runAction:[SKAction sequence:@[ [SKAction group:@[ path, [SKAction rotateByAngle:-0.6 duration:1.8], [SKAction scaleTo:0.5 duration:1.8] ]],
		[SKAction fadeOutWithDuration:0.2], [SKAction removeFromParent] ]]];
}

#pragma mark - Cast

- (BOOL)castFitsPart:(int)part side:(int)side {
	return [self step] && [self step]->kind == DrWrap && DrLimbOf(part) == (_visit.limb < 2 ? 0 : 1) && side == (_visit.limb & 1);
}

- (NSTimeInterval)effectCast:(DrToolNode *)t part:(int)part side:(int)side {
	BOOL right = [self castFitsPart:part side:side];
	if (!right) {
		[self snap:t toLocal:[self localPoint:t.position] duration:0.1];
		return 0.5;
	}
	DrPt a, b;
	DrCastSpan(_visit.limb, &a, &b);
	[_cast removeFromParent];
	_cast = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene castTexture:t.variant]];
	_cast.position = CGPointMake((a.x + b.x) / 2, (a.y + b.y) / 2);
	CGFloat len = hypot(a.x - b.x, a.y - b.y) + 34;
	_cast.size = CGSizeMake(62, len);
	_cast.zRotation = atan2(-(a.x - b.x), (a.y - b.y));
	_cast.zPosition = 3.5;
	_cast.alpha = 0;
	[_fx addChild:_cast];
	[_cast runAction:[SKAction fadeInWithDuration:0.4]];
	[EGSound play:@"doctor_wrap"];
	[self flashMood:DrMoodHappy for:1.5];
	[t runAction:[SKAction fadeOutWithDuration:0.2]];
	[self removeAilmentNamed:@"pain"];
	return 0.9;
}

#pragma mark - Judging a drop

// A wrong tool did its pretend effect. The patient says it still hurts and the ladder moves up one
// rung: the question again, a wiggle, a clue, the name, then the hand.
- (void)wrongToolUsed:(DrToolNode *)t {
	if (![self step] || _demoing) return;
	DrBeat b;
	DrRunWrongTool(&_run, _partsDone, DrRnd, &b);
	[self perform:&b];
}

// The right tool, but not where it was needed: the patient says what that is and where the problem
// is, and the spot glows. A second miss has the hand show the way.
- (void)wrongTargetTouched:(int)touched {
	if (![self step]) return;
	DrBeat b;
	DrRunWrongAim(&_run, touched, _partsDone, &b);
	[self perform:&b];
}

// Judges a drop. YES when it was answered (something was said, or the step finished), so that the
// tool's own fun line stays quiet.
- (BOOL)judge:(DrToolNode *)t part:(int)part side:(int)side {
	DrStep *st = [self step];
	if (!st || _demoing || _phase != DrPhaseTreat) return NO;
	if (t.tool != st->tool) {
		[self wrongToolUsed:t];
		return YES;
	}
	DrBeat b;
	switch (st->kind) {
		case DrUse:
			[self judgeUse:t part:part side:side];
			return YES;
		case DrFind:
			if (st->tool != DrScope || part != DrEar) return NO;     // looking somewhere else: just pretend play
			if (side == _visit.side) {
				[self finishStepCast:0];
			} else {
				DrRunWrongSide(&_run, &b);
				[self perform:&b];
			}
			return YES;
		case DrWrap: {
			int type = DrLimbOf(part);
			BOOL right = type == (_visit.limb < 2 ? 0 : 1) && side == (_visit.limb & 1);
			if (right) {
				[self finishStepCast:t.variant];
			} else {
				DrRunWrongAim(&_run, part, _partsDone, &b);
				[self perform:&b];
			}
			return YES;
		}
		case DrDab:
			// Cream dropped where there is no spot: the first time is fine, then say what to do.
			if (!_dabbedThisDrag && ++_emptyDrops >= 2 && _run.doRung == DrDoQuiet) {
				[self idleNudge];
				return YES;
			}
			return NO;
		default: return NO;
	}
}

- (void)judgeUse:(DrToolNode *)t part:(int)part side:(int)side {
	DrStep *st = [self step];
	int hitIdx = -1;
	for (int k = 0; k < st->nparts; k++) {
		if (_partsDone & (1 << k)) continue;
		if (st->parts[k] < 0 || st->parts[k] == part) { hitIdx = k; break; }
	}
	if (hitIdx < 0) {
		[self wrongTargetTouched:part];
		return;
	}
	_partsDone |= 1 << hitIdx;
	BOOL all = __builtin_popcount(_partsDone) >= st->nparts;
	if (!all) {
		// The first of two plasters is on: remind her of the other bump.
		[self setBaseMoodForProgress];
		[EGSound play:@"sparkle" volume:0.5];
		int other = st->parts[hitIdx == 0 ? 1 : 0];
		_idle = -[self sayClip:DrClipS("and", DrPartTable()[other].name) after:0.1];
		return;
	}
	if (st->tool == DrTweezers) {
		[self releaseLadybird];
		[self removeAilmentNamed:@"pain"];
	}
	[self finishStepCast:0];
}

#pragma mark - Medicine

- (void)dockBottle:(DrToolNode *)t {
	_bottle = t;
	[t removeActionForKey:@"move"];
	SKAction *m = [SKAction group:@[ [SKAction moveTo:kBottleDock duration:0.4], [SKAction scaleTo:1.3 duration:0.4], [SKAction rotateToAngle:0 duration:0.2] ]];
	m.timingMode = SKActionTimingEaseOut;
	t.zPosition = 24;
	[t runAction:m withKey:@"move"];
	DrStep *st = [self step];
	if (_visit.numeral) {
		SKSpriteNode *label = [SKSpriteNode spriteNodeWithColor:[UIColor whiteColor] size:CGSizeMake(44, 38)];
		label.position = CGPointMake(-22, -16);
		label.zPosition = 1;
		SKSpriteNode *num = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene numeralTexture:st->count]];
		num.zPosition = 1;
		[num setScale:st->count >= 10 ? 0.62 : 0.8];
		[label addChild:num];
		[t addChild:label];
		_bottleLabel = label;
	}
	if (_visit.dots) {
		int per = 8;
		for (int i = 0; i < st->count; i++) {
			SKSpriteNode *d = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene dotTexture:NO]];
			int row = i / per, col = i % per, inRow = MIN(per, st->count - row * per);
			d.position = CGPointMake(kBottleDock.x + (col - (inRow - 1) / 2.0) * 28, kBottleDock.y - 100 - row * 30);
			d.zPosition = 24;
			[self addChild:d];
			[_doseDots addObject:d];
		}
	}
	[EGSound play:@"doctor_pop" volume:0.6];
	if (!_demoing) {
		[self hush];
		DrLines l = { 0 };
		DrLinesDock(&_visit, _stepIdx, &l);
		_idle = -[self say:&l after:0.4];
	}
}

- (void)undockBottle {
	DrToolNode *b = _bottle;
	_bottle = nil;
	[_bottleLabel removeFromParent];
	_bottleLabel = nil;
	for (SKNode *d in _doseDots) [d runAction:[SKAction sequence:@[ [SKAction fadeOutWithDuration:0.3], [SKAction removeFromParent] ]]];
	[_doseDots removeAllObjects];
	if (b) [self sendHome:b];
}

// One tap, one spoon: the spoon goes to the mouth, the patient gulps and the helper counts.
- (void)pourSpoon {
	DrStep *st = [self step];
	if (_toolBusy || !_bottle || !st || st->kind != DrDose) return;
	_toolBusy = YES;
	[self noteInteraction];
	_counted++;
	int k = _counted;
	if (!_spoon) {
		_spoon = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene spoonTexture]];
		_spoon.zPosition = 27;
		[self addChild:_spoon];
	}
	SKSpriteNode *spoon = _spoon;
	CGPoint mouth = [self scenePoint:(DrPt){ 12, 196 }];
	spoon.position = CGPointMake(_bottle.position.x - 30, _bottle.position.y + 50);
	spoon.alpha = 1;
	spoon.hidden = NO;
	spoon.zRotation = 0;
	[_bottle runAction:[SKAction sequence:@[ [SKAction rotateToAngle:0.3 duration:0.12], [SKAction rotateToAngle:0 duration:0.15] ]]];
	[EGSound play:@"doctor_plip" volume:0.7];
	SKAction *fly = [SKAction moveTo:CGPointMake(mouth.x + 44, mouth.y - 6) duration:0.45];
	fly.timingMode = SKActionTimingEaseInEaseOut;
	__weak EGDoctorScene *ws = self;
	[spoon runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.15], fly, [SKAction runBlock:^{
		EGDoctorScene *s = ws;
		if (!s) return;
		[EGSound play:@"doctor_gulp"];
		[s flashMood:DrMoodOoh for:0.5];
		[s countPopup:k at:CGPointMake(mouth.x - 70, mouth.y + 30)];
		[s sayClip:DrClipNS("n", k) after:0];
		if (k <= (int)s->_doseDots.count) {
			SKSpriteNode *dot = s->_doseDots[k - 1];
			dot.texture = [EGDoctorScene dotTexture:YES];
			[s bounce:dot];
		}
		[s setBaseMoodForProgress];
	}], [SKAction waitForDuration:0.3], [SKAction fadeOutWithDuration:0.2] ]]];
	[self later:1.25 run:^(EGDoctorScene *s) {
		s->_toolBusy = NO;
		DrStep *cur = [s step];
		if (!cur || cur->kind != DrDose || s->_counted < cur->count) return;
		[s undockBottle];
		[s removeAilmentNamed:@"flush"];
		[s removeAilmentNamed:@"steam"];
		[s removeAilmentNamed:@"sweat"];
		[s finishStepCast:0];
	}];
}

#pragma mark - Cream

- (void)dabAt:(CGPoint)tip {
	DrPt local = [self localPoint:tip];
	DrStep *st = [self step];
	BOOL over = _phase == DrPhaseTreat && DrHit(local, _visit.animal, NULL, NULL);
	if (!over) return;
	// A spot under the tip gets dabbed and counted.
	if (st && st->kind == DrDab) {
		for (int i = 0; i < (int)_spotNodes.count; i++) {
			if (_spotMask & (1u << i)) continue;
			if (hypotf(local.x - _spots[i].x, local.y - _spots[i].y) > 38) continue;
			[self dabSpot:i];
			return;
		}
	}
	// Anywhere else: a blob of cream, a little squelch, and it fades.
	if (hypot(tip.x - _lastBlob.x, tip.y - _lastBlob.y) < 50) return;
	_lastBlob = tip;
	SKSpriteNode *b = [self blobAt:local];
	[EGSound play:@"doctor_cream" volume:0.5];
	[b runAction:[SKAction sequence:@[ [SKAction waitForDuration:2.5], [SKAction fadeOutWithDuration:0.6], [SKAction removeFromParent] ]]];
	if (arc4random_uniform(4) == 0 && !_demoing) [self sayClip:@"doctor_cool_cream" after:0];
}

- (void)dabSpot:(int)i {
	DrStep *st = [self step];
	_spotMask |= 1u << i;
	_dabbedThisDrag = YES;
	_counted++;
	int k = _counted;
	SKSpriteNode *spot = _spotNodes[i];
	SKSpriteNode *b = [self blobAt:_spots[i]];
	[b setScale:0.6];
	[b runAction:[SKAction scaleTo:0.7 duration:0.12]];
	[_ailNodes addObject:b];
	[spot runAction:[SKAction fadeOutWithDuration:0.3]];
	[EGSound play:@"doctor_cream"];
	[self burstAt:[self scenePoint:_spots[i]] color:EGRGB(255, 255, 255) count:4];
	[self countPopup:k at:CGPointMake([self scenePoint:_spots[i]].x, [self scenePoint:_spots[i]].y + 50)];
	[self sayClip:DrClipNS("n", k) after:0];
	[self setBaseMoodForProgress];
	[self flashMood:DrMoodGiggle for:0.5];
	[self noteInteraction];
	if (k >= st->count) {
		[self later:0.5 run:^(EGDoctorScene *s) {
			DrStep *cur = [s step];
			if (cur) [s finishStepCast:0];
		}];
		_toolBusy = YES;
		[self later:0.9 run:^(EGDoctorScene *s) { s->_toolBusy = NO; }];
	}
}

- (void)countPopup:(int)n at:(CGPoint)p {
	SKSpriteNode *num = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene numeralTexture:n]];
	num.position = p;
	num.zPosition = EGZEffects - 4;
	[num setScale:0.5];
	[self addChild:num];
	[num runAction:[SKAction sequence:@[ [SKAction group:@[ [SKAction scaleTo:1.7 duration:0.25], [SKAction moveByX:0 y:46 duration:0.9],
		[SKAction sequence:@[ [SKAction waitForDuration:0.5], [SKAction fadeOutWithDuration:0.4] ]] ]], [SKAction removeFromParent] ]]];
}

#pragma mark - X-ray lens

- (void)buildLens {
	_lens = [SKNode node];
	_lens.zPosition = kDrZLens;
	_lens.hidden = YES;
	_lensScreen = [SKSpriteNode spriteNodeWithColor:[UIColor blackColor] size:CGSizeMake(DR_LENS_W, DR_LENS_H)];
	SKSpriteNode *frame = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene lensFrameTexture]];
	frame.zPosition = 1;
	[_lens addChild:_lensScreen];
	[_lens addChild:frame];
	[self addChild:_lens];
}

// The lens shows the part of the skeleton under it, so it is a sub-rectangle of one texture.
- (void)lensMovedTo:(CGPoint)p {
	DrPt local = [self localPoint:p];
	int limb = _visit.ailment == DrABreak ? _visit.limb : -1;
	SKTexture *skel = [EGDoctorScene skeletonTexture:limb];
	CGFloat w = DR_SKEL_W, h = DR_SKEL_H;
	CGFloat x0 = (local.x - DR_LENS_W / 2.0 + w / 2) / w;
	CGFloat y0 = (local.y - DR_LENS_H / 2.0 - (DR_SKEL_CY - h / 2)) / h;
	x0 = MAX(0, MIN(x0, 1 - DR_LENS_W / w));
	y0 = MAX(0, MIN(y0, 1 - DR_LENS_H / h));
	_lensScreen.texture = [SKTexture textureWithRect:CGRectMake(x0, y0, DR_LENS_W / w, DR_LENS_H / h) inTexture:skel];
	BOOL over = DrHit(local, _visit.animal, NULL, NULL);
	if (over && !_lensOver) {
		_lensOver = YES;
		if (!_demoing && !_found) [self sayClip:@"doctor_bones" after:0.1];
	}
	DrStep *st = [self step];
	if (st && st->kind == DrFind && st->tool == DrXray && !_demoing && !_found && _phase == DrPhaseTreat) {
		DrPt b = DrBreakPoint(_visit.limb);
		if (hypotf(local.x - b.x, local.y - b.y) < 52) [self foundBreak];
	}
}

- (void)foundBreak {
	_found = YES;
	_toolBusy = YES;
	_dragging = NO;
	_dragTouch = nil;
	DrToolNode *xr = _dragTool;
	_dragTool = nil;
	CGPoint at = [self scenePoint:DrBreakPoint(_visit.limb)];
	[_lens runAction:[SKAction moveTo:CGPointMake(at.x, at.y + 20) duration:0.25]];
	[EGSound play:@"doctor_found"];
	[self burstAt:at color:EGRGB(255, 110, 120) count:8];
	[self later:1.5 run:^(EGDoctorScene *s) {
		s->_lens.hidden = YES;
		xr.alpha = 1;
		s->_found = NO;
		s->_lensOver = NO;
		s->_toolBusy = NO;
		[s finishStepCast:0];
	}];
}

#pragma mark - The symptom, shown

// The paw goes to a place on the patient and does its motion there, then leaves.
- (void)pawAt:(DrPt)p motion:(SKAction *)motion {
	[_paw removeAllActions];
	_paw.position = CGPointMake(p.x, p.y);
	_paw.zRotation = 0;
	_paw.alpha = 0;
	_paw.hidden = NO;
	[_paw runAction:[SKAction sequence:@[ [SKAction fadeInWithDuration:0.15], motion, [SKAction fadeOutWithDuration:0.2], [SKAction hide] ]] withKey:@"symptom"];
}

- (SKAction *)rubFor:(int)times {
	return [SKAction repeatAction:[SKAction sequence:@[ [SKAction moveByX:10 y:6 duration:0.12], [SKAction moveByX:-20 y:-12 duration:0.24],
		[SKAction moveByX:10 y:6 duration:0.12] ]] count:times];
}

// What is wrong, as the patient shows it: it holds the sore place, fans a hot face, scratches the
// spots, sneezes, holds a rumbling tummy, cradles a hurt limb, shakes its head at a tickly ear.
// Plays when the symptom is said, and again whenever the ladder replays it.
- (void)playSymptom {
	if (_phase != DrPhaseTreat) return;
	DrStep *st = &_visit.steps[0];
	int side = _visit.side;
	SKAction *wince = [SKAction sequence:@[ [SKAction scaleXTo:0.97 y:0.96 duration:0.12], [SKAction scaleTo:1 duration:0.15],
		[SKAction scaleXTo:0.97 y:0.96 duration:0.12], [SKAction scaleTo:1 duration:0.15] ]];
	switch (_visit.ailment) {
		case DrABump: {
			// Holding the bump. Once the word is all she has, the mark and the paw would give it away.
			if (_visit.markShown) {
				for (int k = 0; k < st->nparts; k++) {
					if (_partsDone & (1 << k)) continue;
					DrSpot sp[4];
					int n = DrPartSpots(st->parts[k], _visit.animal, sp);
					int pick = 0;
					for (int i = 0; i < n; i++) if (sp[i].side < 0 || sp[i].side == side) { pick = i; break; }
					[self pawAt:(DrPt){ sp[pick].c.x, sp[pick].c.y } motion:[self rubFor:3]];
					break;
				}
			}
			[_rig runAction:wince withKey:@"symptom"];
			break;
		}
		case DrASniffles: {
			// ah... ah... choo: a lean back, then a jerk forward, a puff and the sneeze.
			[_rig runAction:[SKAction sequence:@[ [SKAction rotateToAngle:-0.07 duration:0.35], [SKAction rotateToAngle:-0.07 duration:0.1],
				[SKAction rotateToAngle:0.1 duration:0.08], [SKAction rotateToAngle:0 duration:0.25] ]] withKey:@"symptom"];
			[self laterStep:0.43 run:^(EGDoctorScene *s) {
				[EGSound play:@"doctor_sneeze" volume:0.8];
				[s flashMood:DrMoodAchoo for:0.9];
				[s burstAt:[s scenePoint:(DrPt){ 0, 215 }] color:EGRGB(255, 255, 255) count:5 texture:[EGDoctorScene puffTexture] spread:70];
			}];
			break;
		}
		case DrAFever: {
			// Fanning a hot face, red cheeks and steam already showing.
			SKAction *fan = [SKAction repeatAction:[SKAction sequence:@[ [SKAction rotateToAngle:0.5 duration:0.15], [SKAction rotateToAngle:-0.5 duration:0.3],
				[SKAction rotateToAngle:0 duration:0.15] ]] count:3];
			[self pawAt:(DrPt){ 84, 236 } motion:fan];
			[self flashMood:DrMoodOoh for:1.2];
			break;
		}
		case DrASpots: {
			// Scratching the spots, one then another.
			SKAction *scratch = [SKAction repeatAction:[SKAction sequence:@[ [SKAction moveByX:8 y:-4 duration:0.08], [SKAction moveByX:-16 y:8 duration:0.16],
				[SKAction moveByX:8 y:-4 duration:0.08] ]] count:4];
			if (_spotNodes.count) [self pawAt:_spots[0] motion:scratch];
			for (int i = 0; i < (int)_spotNodes.count && i < 3; i++) {
				SKSpriteNode *spot = _spotNodes[i];
				[spot runAction:[SKAction sequence:@[ [SKAction scaleTo:1.35 duration:0.15], [SKAction scaleTo:1 duration:0.15] ]] withKey:@"symptom"];
			}
			break;
		}
		case DrATummy: {
			[EGSound play:@"doctor_rumble" volume:0.6];
			[self pawAt:(DrPt){ 0, 62 } motion:[self rubFor:3]];
			[_rig runAction:wince withKey:@"symptom"];
			break;
		}
		case DrABreak: {
			// A limp limb, held and cradled.
			DrPt b = DrBreakPoint(_visit.limb);
			[self pawAt:(DrPt){ b.x + (b.x < 0 ? -34 : 34), b.y + 12 } motion:[SKAction sequence:@[ [SKAction moveByX:0 y:6 duration:0.25], [SKAction moveByX:0 y:-6 duration:0.25],
				[SKAction moveByX:0 y:6 duration:0.25], [SKAction moveByX:0 y:-6 duration:0.25] ]]];
			[_rig runAction:[SKAction sequence:@[ [SKAction rotateToAngle:b.x < 0 ? 0.05 : -0.05 duration:0.3], [SKAction waitForDuration:0.5], [SKAction rotateToAngle:0 duration:0.3] ]] withKey:@"symptom"];
			break;
		}
		default: {
			// A tickly ear: the head shakes and a paw flaps at the ear.
			SKAction *shake = [SKAction repeatAction:[SKAction sequence:@[ [SKAction rotateToAngle:0.1 duration:0.1], [SKAction rotateToAngle:-0.1 duration:0.2],
				[SKAction rotateToAngle:0 duration:0.1] ]] count:3];
			[_head runAction:shake withKey:@"symptom"];
			[_face runAction:[shake copy] withKey:@"symptom"];
			DrSpot sp[4];
			int n = DrPartSpots(DrEar, _visit.animal, sp);
			for (int i = 0; i < n; i++) if (sp[i].side == side) [self pawAt:(DrPt){ sp[i].c.x + (side ? 20 : -20), sp[i].c.y - 6 } motion:[self rubFor:3]];
			[EGSound play:@"doctor_ladybird" volume:0.3];
			break;
		}
	}
}

#pragma mark - Poking the patient

- (void)pokeAt:(CGPoint)p {
	DrPt local = [self localPoint:p];
	int part;
	if (!DrHit(local, _visit.animal, &part, NULL)) return;
	[EGSound play:@"doctor_giggle" volume:0.7];
	[self flashMood:DrMoodGiggle for:0.9];
	[_rig runAction:[SKAction sequence:@[ [SKAction scaleTo:1.03 duration:0.08], [SKAction scaleTo:1 duration:0.12] ]]];
	[self burstAt:p color:EGRGB(255, 190, 210) count:4 texture:[EGArt heart] spread:60];
	[self sayClip:DrClipS("name", DrPartTable()[part].name) after:0.15];
}

#pragma mark - "Watch me!"

// The hand carries a tool from the tray to a place and lets go there. The effect runs on arrival.
- (void)demoCarry:(DrToolNode *)t toLocal:(DrPt)dest effect:(dispatch_block_t)effect done:(dispatch_block_t)done {
	NSTimeInterval wait = MAX(1.6, _demoNarration - 2.2);   // let the effect play and the voice finish before the hand lets go
	CGPoint target = [self scenePoint:dest];
	DrFPt tip = DrToolTip(t.tool);
	CGPoint end = CGPointMake(target.x - tip.x * t.homeScale * 1.18, target.y - tip.y * t.homeScale * 1.18);
	SKSpriteNode *h = _hand;
	CGPoint start = t.position;
	[h removeAllActions];
	h.hidden = NO;
	h.alpha = 0;
	h.position = CGPointMake(MIN(start.x + 110, 980), MAX(start.y - 170, 20));
	SKAction *go = [SKAction moveTo:start duration:0.7];
	go.timingMode = SKActionTimingEaseInEaseOut;
	SKAction *carry = [SKAction moveTo:end duration:1.3];
	carry.timingMode = SKActionTimingEaseInEaseOut;
	__weak EGDoctorScene *ws = self;
	[h runAction:[SKAction sequence:@[
		[SKAction fadeAlphaTo:0.95 duration:0.2], go,
		[SKAction runBlock:^{
			EGDoctorScene *s = ws;
			if (!s) return;
			SKTexture *held = [EGDoctorScene dragTexture:t.tool];
			if (held) { t.texture = held; t.size = held.size; }
			t.zPosition = kDrZTool;
			[t runAction:[SKAction scaleTo:t.homeScale * 1.18 duration:0.1]];
			[t runAction:carry withKey:@"move"];
			[EGSound play:@"doctor_pop" volume:0.5];
		}],
		carry,
		[SKAction runBlock:^{ if (effect) effect(); }],
		[SKAction waitForDuration:wait],
		[SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.4], [SKAction fadeOutWithDuration:0.4] ]],
		[SKAction hide],
		[SKAction runBlock:^{ if (done) done(); }] ]] withKey:@"demo"];
}

// Back to her turn: the demo is over, the right tool glows with a ring on the target, and the voice says
// "Your turn!". The ladder restarts on its guided row, so this try can never score as Solo.
- (void)endDemoGuided {
	_demoing = NO;
	[self restartGuided];
	[self hush];
	_idle = -[self sayClip:@"doctor_yourturn" after:0.1];
}

- (void)demoCurrentStep {
	DrStep *st = [self step];
	if (!st || _phase != DrPhaseTreat) { _demoing = NO; return; }
	NSString *key = DrDemoKey(st->tool);
	if (!key) { _demoing = NO; return; }
	_visitDemos++;
	[self markTaught:key];
	_busy = NO;
	[self hush];
	_demoNarration = [self sayClip:[@"doctor_demo_" stringByAppendingString:key] after:0.05];
	DrToolNode *t = [self trayTool:st->tool];
	__weak EGDoctorScene *ws = self;
	// A place on the patient that is not the answer.
	int decoy = DrTummy;
	for (int k = 0; k < st->nparts; k++) if (st->parts[k] == DrTummy) decoy = DrHand;
	DrSpot sp[4];
	DrPartSpots(decoy, _visit.animal, sp);
	DrPt decoyPt = { sp[0].c.x, sp[0].c.y };
	int decoySide = sp[0].side;
	switch (st->tool) {
		case DrPlaster: {
			[self demoCarry:t toLocal:decoyPt effect:^{ EGDoctorScene *s = ws; [s stickPlasterAt:decoyPt part:decoy side:decoySide]; [s flashMood:DrMoodOoh for:0.5]; }
				done:^{ EGDoctorScene *s = ws; [s sendHome:t]; [s endDemoGuided]; }];
			break;
		}
		case DrTissue: {
			DrSpot cs[4];
			DrPartSpots(DrCheek, _visit.animal, cs);
			DrPt cheek = { cs[0].c.x, cs[0].c.y };
			[self demoCarry:t toLocal:cheek effect:^{ EGDoctorScene *s = ws; [s effectTissue:t part:DrCheek at:cheek]; }
				done:^{ EGDoctorScene *s = ws; [s sendHome:t]; [s endDemoGuided]; }];
			break;
		}
		case DrSteth: {
			DrSpot ss[4];
			DrPartSpots(DrShoulder, _visit.animal, ss);
			DrPt sh = { ss[0].c.x, ss[0].c.y };
			[self demoCarry:t toLocal:sh effect:^{ EGDoctorScene *s = ws; [s effectSteth:t part:DrShoulder at:sh]; }
				done:^{ EGDoctorScene *s = ws; [s sendHome:t]; [s endDemoGuided]; }];
			break;
		}
		case DrThermo: {
			[self demoCarry:t toLocal:(DrPt){ 10, 196 } effect:^{ EGDoctorScene *s = ws; [s effectThermo:t at:(DrPt){ 10, 196 }]; }
				done:^{
					EGDoctorScene *s = ws;
					[s sendHome:t];
					s->_demoing = NO;
					s->_run.guided = YES;    // the hand took the thermometer: it cannot score as hers
					[s judgeUse:t part:-1 side:-1];
				}];
			break;
		}
		case DrMedicine: {
			[self demoCarry:t toLocal:(DrPt){ 10, 196 } effect:^{ EGDoctorScene *s = ws; [s dockBottle:t]; }
				done:^{
					EGDoctorScene *s = ws;
					s->_toolBusy = NO;
					[s pourSpoon];
					[s later:1.6 run:^(EGDoctorScene *s2) { [s2 endDemoGuided]; }];
				}];
			break;
		}
		case DrCream: {
			[self demoCarry:t toLocal:_spots[0] effect:^{ EGDoctorScene *s = ws; [s dabSpot:0]; }
				done:^{ EGDoctorScene *s = ws; [s sendHome:t]; [s endDemoGuided]; }];
			break;
		}
		case DrXray: {
			// The hand drags the scanner over the middle of the body, away from every limb.
			[self buildDemoScan:t];
			break;
		}
		default: {
			// Otoscope: look in the other ear, which has nothing in it.
			DrSpot es[4];
			int n = DrPartSpots(DrEar, _visit.animal, es);
			DrPt ear = { es[0].c.x, es[0].c.y };
			for (int i = 0; i < n; i++) if (es[i].side != _visit.side) ear = (DrPt){ es[i].c.x, es[i].c.y };
			int sideDecoy = 1 - _visit.side;
			[self demoCarry:t toLocal:ear effect:^{ EGDoctorScene *s = ws; [s effectScope:t part:DrEar side:sideDecoy at:ear]; }
				done:^{ EGDoctorScene *s = ws; [s sendHome:t]; [s endDemoGuided]; }];
			break;
		}
	}
}

- (void)buildDemoScan:(DrToolNode *)t {
	SKSpriteNode *h = _hand;
	CGPoint start = t.position;
	[h removeAllActions];
	h.hidden = NO;
	h.alpha = 0;
	h.position = CGPointMake(MIN(start.x + 110, 980), MAX(start.y - 170, 20));
	__weak EGDoctorScene *ws = self;
	SKAction *go = [SKAction moveTo:start duration:0.7];
	go.timingMode = SKActionTimingEaseInEaseOut;
	CGPoint p0 = [self scenePoint:(DrPt){ -20, 220 }], p1 = [self scenePoint:(DrPt){ 20, 130 }], p2 = [self scenePoint:(DrPt){ -10, 40 }];
	// The lens sits 90 above the finger, as when she drags it herself.
	SKAction *(^leg)(CGPoint, NSTimeInterval) = ^SKAction *(CGPoint to, NSTimeInterval d) {
		SKAction *mv = [SKAction moveTo:CGPointMake(to.x, to.y - 90) duration:d];
		mv.timingMode = SKActionTimingEaseInEaseOut;
		SKAction *follow = [SKAction customActionWithDuration:d actionBlock:^(SKNode *node, CGFloat elapsed) {
			EGDoctorScene *s = ws;
			if (!s) return;
			s->_lens.position = CGPointMake(node.position.x, node.position.y + 90);
			[s lensMovedTo:s->_lens.position];
		}];
		return [SKAction group:@[ mv, follow ]];
	};
	[h runAction:[SKAction sequence:@[
		[SKAction fadeAlphaTo:0.95 duration:0.2], go,
		[SKAction runBlock:^{
			EGDoctorScene *s = ws;
			t.alpha = 0.35;
			s->_lens.hidden = NO;
			s->_lens.position = CGPointMake(start.x, start.y + 90);
			[EGSound play:@"doctor_pop" volume:0.5];
		}],
		leg(p0, 1.1), leg(p1, 0.9), leg(p2, 0.9),
		[SKAction waitForDuration:0.5],
		[SKAction runBlock:^{
			EGDoctorScene *s = ws;
			s->_lens.hidden = YES;
			s->_lensOver = NO;
			t.alpha = 1;
		}],
		[SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.4], [SKAction fadeOutWithDuration:0.4] ]],
		[SKAction hide],
		[SKAction runBlock:^{ [ws endDemoGuided]; }] ]] withKey:@"demo"];
}

@end

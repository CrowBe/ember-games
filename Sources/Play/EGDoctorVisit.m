#import "EGDoctorInternal.h"
#import <QuartzCore/QuartzCore.h>

// A visit from start to finish: the knock, the hop in, what is wrong, the steps, the thank-you,
// the sticker and the hop out. Also the skills (what each step records), the hint ladder and the
// "Watch me!" rule.

@implementation EGDoctorScene (Visit)

#pragma mark - Hints: tools, targets, the hand

- (void)glowTool:(DrToolNode *)t on:(BOOL)on {
	if (!t) return;
	[t.halo removeAllActions];
	if (!on) {
		t.halo.hidden = YES;
		return;
	}
	t.halo.hidden = NO;
	t.halo.alpha = 0;
	[t.halo runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction fadeAlphaTo:1 duration:0.45], [SKAction fadeAlphaTo:0.3 duration:0.45] ]]]];
	[self bounce:t];
}

// Glow around a part (the first ring) or, with a second part, both.
- (void)ringPart:(int)part side:(int)side {
	[self hideRings];
	DrSpot sp[4];
	int n = DrPartSpots(part, _visit.animal, sp);
	int used = 0;
	for (int i = 0; i < n && used < 1; i++) {
		if (sp[i].side >= 0 && side >= 0 && sp[i].side != side) continue;
		SKSpriteNode *r = _rings[used++];
		r.position = CGPointMake(sp[i].c.x, sp[i].c.y);
		[r setScale:MAX(0.35, (sp[i].r + 14) / 95.0)];
		r.alpha = 0;
		r.hidden = NO;
		[r runAction:[SKAction sequence:@[ [SKAction repeatAction:[SKAction sequence:@[ [SKAction fadeAlphaTo:0.95 duration:0.4], [SKAction fadeAlphaTo:0.25 duration:0.4] ]] count:4],
			[SKAction fadeOutWithDuration:0.3], [SKAction hide] ]]];
	}
	[EGSound play:@"doctor_pop" volume:0.5];
}

- (void)ringPoint:(DrPt)p radius:(CGFloat)r {
	[self hideRings];
	SKSpriteNode *ring = _rings[0];
	ring.position = CGPointMake(p.x, p.y);
	[ring setScale:MAX(0.3, (r + 10) / 95.0)];
	ring.alpha = 0;
	ring.hidden = NO;
	[ring runAction:[SKAction sequence:@[ [SKAction repeatAction:[SKAction sequence:@[ [SKAction fadeAlphaTo:0.95 duration:0.4], [SKAction fadeAlphaTo:0.25 duration:0.4] ]] count:4],
		[SKAction fadeOutWithDuration:0.3], [SKAction hide] ]]];
}

- (void)hideRings {
	for (SKSpriteNode *r in _rings) {
		[r removeAllActions];
		r.hidden = YES;
	}
}

- (void)handHide {
	[_hand removeActionForKey:@"demo"];
	if (_hand.hidden) return;
	[_hand runAction:[SKAction sequence:@[ [SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.4], [SKAction fadeOutWithDuration:0.4] ]],
		[SKAction hide] ]] withKey:@"fade"];
}

// The hand reaches `from`, glides to `to` n times, then leaves. Used for "show me" hints and demos.
- (void)handFrom:(CGPoint)from to:(CGPoint)to times:(int)n then:(dispatch_block_t)done {
	SKSpriteNode *h = _hand;
	[h removeActionForKey:@"fade"];
	SKAction *reach = [SKAction runBlock:^{
		if (h.hidden || h.alpha < 0.5) {
			h.alpha = 0;
			[h setScale:1];
			h.position = CGPointMake(MIN(from.x + 110, 980), MAX(from.y - 170, 20));
		}
		h.hidden = NO;
		[h runAction:[SKAction fadeAlphaTo:0.95 duration:0.25] withKey:@"fade2"];
	}];
	SKAction *go = [SKAction moveTo:from duration:0.6];
	go.timingMode = SKActionTimingEaseInEaseOut;
	SKAction *glide = [SKAction moveTo:to duration:1.0];
	glide.timingMode = SKActionTimingEaseInEaseOut;
	SKAction *once = [SKAction sequence:@[ [SKAction scaleTo:0.85 duration:0.12], glide, [SKAction scaleTo:1 duration:0.12],
		[SKAction waitForDuration:0.25], [SKAction moveTo:from duration:0.4] ]];
	NSMutableArray *seq = [NSMutableArray arrayWithObjects:reach, go, nil];
	for (int i = 0; i < n; i++) [seq addObject:once];
	[seq addObject:[SKAction group:@[ [SKAction moveByX:80 y:-120 duration:0.4], [SKAction fadeOutWithDuration:0.4] ]]];
	[seq addObject:[SKAction hide]];
	if (done) [seq addObject:[SKAction runBlock:done]];
	[h runAction:[SKAction sequence:seq] withKey:@"demo"];
}

- (void)noteInteraction {
	_idle = 0;
	_idleLevel = MIN(_idleLevel, 1);
}

// Where the right answer to the current step is (scene coordinates) and where the hand starts.
- (CGPoint)answerPoint {
	DrStep *st = [self step];
	if (!st) return CGPointMake(500, 340);
	switch (st->kind) {
		case DrDab:
			for (int i = 0; i < (int)_spotNodes.count; i++) if (!(_spotMask & (1u << i))) return [self scenePoint:_spots[i]];
			break;
		case DrFind: case DrWrap:
			if (st->tool == DrXray || st->tool == DrCastRoll) return [self scenePoint:DrBreakPoint(_visit.limb)];
			return [self earPoint];
		case DrDose:
			return [self scenePoint:(DrPt){ 0, 196 }];
		default: break;
	}
	int part = st->parts[0];
	if (st->nparts == 2 && (_partsDone & 1)) part = st->parts[1];
	if (part < 0) return [self scenePoint:(DrPt){ 0, 120 }];
	DrSpot sp[4];
	int n = DrPartSpots(part, _visit.animal, sp);
	for (int i = 0; i < n; i++) if (sp[i].side < 0 || sp[i].side == _visit.side) return [self scenePoint:(DrPt){ sp[i].c.x, sp[i].c.y }];
	return [self scenePoint:(DrPt){ sp[0].c.x, sp[0].c.y }];
}

- (CGPoint)earPoint {
	DrSpot sp[4];
	int n = DrPartSpots(DrEar, _visit.animal, sp);
	for (int i = 0; i < n; i++) if (sp[i].side == _visit.side) return [self scenePoint:(DrPt){ sp[i].c.x, sp[i].c.y }];
	return [self scenePoint:(DrPt){ sp[0].c.x, sp[0].c.y }];
}

- (void)showAnswerHand {
	DrStep *st = [self step];
	if (!st || _demoing) return;
	_shown = YES;
	CGPoint to = [self answerPoint];
	CGPoint from;
	if (_bottle) {
		from = CGPointMake(_bottle.position.x, _bottle.position.y - 30);
		to = from;
	} else {
		DrToolNode *t = [self trayTool:st->tool];
		from = t ? t.position : CGPointMake(500, 90);
		if (t && st->tool == DrXray) from = t.position;
	}
	[self handFrom:from to:to times:2 then:nil];
}


- (void)idleTick {
	DrStep *st = [self step];
	if (!st) return;
	DrToolNode *t = [self trayTool:st->tool];
	BOOL pending = st->tool < DrTrayCount && !_toolDone;
	if (pending && _visit.toolGlow > 0 && _visit.glowAfterIdle > 0 && !_toolGlowOn && _idle >= _visit.glowAfterIdle) {
		_toolGlowOn = YES;
		_toolHinted = YES;
		[self glowTool:t on:YES];
	}
	if (_idleLevel < 3 && _idle >= kDrIdleStep * (_idleLevel + 1)) {
		_idleLevel++;
		[self idleNudge];
	}
}

// Nothing has happened for a while. First the prompt again and a glow, then the rule and a ring,
// and finally the hand shows the way (which counts as Missed).
- (void)idleNudge {
	DrStep *st = [self step];
	if (!st || _demoing || _busy) return;
	int level = MAX(1, MIN(3, _idleLevel));
	NSString *tool = DrClipS("try", DrToolName(st->tool));
	BOOL traytool = st->tool < DrTrayCount;
	NSMutableArray *say = [NSMutableArray array];
	[self hush];
	if (traytool && !_toolDone) {
		_toolHinted = YES;
		if (level == 1 && !_visit.namesTool) [say addObject:@"doctor_whichtool"]; else [say addObject:tool];
		_toolGlowOn = YES;
		[self glowTool:[self trayTool:st->tool] on:YES];
		if (level >= 2) [self ringAnswer];
	} else if (st->kind == DrDose) {
		_countHinted = YES;
		[say addObject:level == 1 ? @"doctor_tap_spoon" : DrClipNS("spoons", st->count)];
		if (level == 1 && _visit.numberHeld) [say addObject:DrClipNS("spoons", st->count)];
	} else if (st->kind == DrDab) {
		_countHinted = YES;
		[say addObject:@"doctor_dab_spots"];
		[self ringAnswer];
	} else {
		_aimHinted = YES;
		switch (st->tool) {
			case DrXray: [say addObject:@"doctor_scan_find"]; break;
			case DrScope: [say addObject:_wrongTargets ? @"doctor_nothing_here" : @"doctor_scope_look"]; break;
			case DrCastRoll: [say addObject:@"doctor_pick_cast"]; break;
			case DrTweezers: [say addObject:@"doctor_pick_tweezers"]; break;
			case DrWarmBottle: [say addObject:@"doctor_tap_tummy"]; break;
			default: [say addObject:@"doctor_look_glow"]; break;
		}
		for (DrToolNode *i in _items) [self glowTool:i on:YES];
		if (level >= 2) [self ringAnswer];
	}
	[self speak:say after:0.1];
	if (level >= 3) [self showAnswerHand];
}

- (void)ringAnswer {
	DrStep *st = [self step];
	if (!st) return;
	if (st->kind == DrFind || st->kind == DrWrap) {
		if (st->tool == DrScope || st->tool == DrTweezers) [self ringPart:DrEar side:_visit.side];
		else { DrPt b = DrBreakPoint(_visit.limb); [self ringPoint:b radius:46]; }
		return;
	}
	if (st->kind == DrDab) {
		for (int i = 0; i < (int)_spotNodes.count; i++) if (!(_spotMask & (1u << i))) { [self ringPoint:_spots[i] radius:34]; return; }
		return;
	}
	int part = st->parts[0];
	if (st->nparts == 2 && (_partsDone & 1)) part = st->parts[1];
	if (part >= 0) [self ringPart:part side:_visit.side];
}


- (void)startNextVisit {
	_gen++;
	_stepGen++;
	[self clearAilment];
	[self handHide];
	[self hideRings];
	[self hush];
	_visitNo++;
	int n = _autoRound;
	int ailment = _autoPlay ? n % DrAilmentCount : DrChooseAilment(_seenMask, _lastAilment, _prevAilment, DrRnd);
	int animal = DrChooseAnimal(_lastAnimal, DrRnd);
	double bl = _skBody.level, cl = _skCount.level, rl = _skReason.level;
	if (_autoPlay) {
		_autoRound++;
		bl = 1 + fmod(n * 0.9, 4.2);
		cl = 1 + fmod(n * 1.7, 9);
		rl = 1 + fmod(n * 0.8, 4);
	} else {
		if (ailment == DrABump) bl = [_skBody trialLevel];
		if (ailment == DrAFever || ailment == DrASpots) cl = [_skCount trialLevel];
	}
	DrBuildVisit(&_visit, ailment, animal, bl, cl, rl, DrRnd);
	NSLog(@"EGDoctor visit %d: %s patient %s, body %.2f count %.2f reason %.2f", _visitNo, DrAilmentName(ailment),
		DrAnimalTable()[animal].name, bl, cl, rl);
	_prevAilment = _lastAilment;
	_lastAilment = ailment;
	_lastAnimal = animal;
	_seenMask |= 1u << ailment;
	_visitDemos = 0;
	_braveSaid = NO;
	_nextGuided = NO;
	_stepsDone = 0;
	_stepIdx = 0;
	_busy = YES;
	_demoing = NO;
	_peekKnocks = 0;
	_idle = 0;
	[self saveProgress];

	// The patient waits in the corridor.
	_body.texture = [EGDoctorScene bodyTexture:animal];
	_head.texture = [EGDoctorScene headTexture:animal];
	_mood = -1;
	_baseMood = DrMoodSad;
	[self setMood:DrMoodSad];
	[_patient removeAllActions];
	[_rig removeAllActions];
	_rig.position = CGPointZero;
	_patient.position = CGPointMake(912, 300);
	[_patient setScale:0.5];
	_patient.zRotation = 0;
	_patient.alpha = 0;
	_patient.hidden = NO;
	_doorLeaf.xScale = 1;
	_phase = DrPhasePeek;
	[self knock];
	[self later:0.75 run:^(EGDoctorScene *s) {
		[EGSound play:@"doctor_door" volume:0.6];
		[s->_doorLeaf runAction:[SKAction scaleXTo:0.14 duration:0.45]];
		[s->_patient runAction:[SKAction fadeInWithDuration:0.3]];
		[s bounce:s->_patient];
	}];
	[self later:1.5 run:^(EGDoctorScene *s) {
		if (s->_phase == DrPhasePeek) [s speak:@[ @"doctor_knock" ] after:0];
	}];
}

- (void)knock {
	[EGSound play:@"doctor_knock"];
	[self bounce:_doorLeaf];
	if (_phase == DrPhasePeek && _peekKnocks > 0) {
		[self bounce:_patient];
		[self speak:@[ @"doctor_knock" ] after:0.4];
	}
}

// Ember taps the door (or the waiting patient); the patient hops to the bed.
- (void)comeIn {
	if (_phase != DrPhasePeek) return;
	_phase = DrPhaseEnter;
	[self hush];
	[self speak:@[ @"doctor_comein" ] after:0];
	CGPoint seat = CGPointMake(DR_PATIENT_X, DR_PATIENT_Y);
	NSTimeInterval hopT = 1.6;
	SKAction *travel = [SKAction group:@[ [SKAction moveTo:seat duration:hopT], [SKAction scaleTo:1 duration:hopT] ]];
	travel.timingMode = SKActionTimingEaseOut;
	[_patient runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.5], travel ]] withKey:@"travel"];
	SKAction *hop = [SKAction sequence:@[ [SKAction moveByX:0 y:36 duration:0.16], [SKAction moveByX:0 y:-36 duration:0.16],
		[SKAction runBlock:^{ [EGSound play:@"doctor_hop" volume:0.5]; }] ]];
	[_rig runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.5], [SKAction repeatAction:hop count:5] ]] withKey:@"hop"];
	[self later:0.9 run:^(EGDoctorScene *s) {
		[s->_doorLeaf runAction:[SKAction scaleXTo:1 duration:0.4]];
	}];
	[self later:0.5 + hopT + 0.3 run:^(EGDoctorScene *s) { [s arrived]; }];
}

- (NSArray<NSString *> *)complaintLines {
	NSMutableArray *lines = [NSMutableArray array];
	DrStep *st = &_visit.steps[0];
	switch (_visit.ailment) {
		case DrABump:
			if (st->nparts == 2) {
				[lines addObject:@"doctor_bump_2"];
				[lines addObject:DrClipS("oneon", DrPartTable()[st->parts[0]].name)];
				[lines addObject:DrClipS("andon", DrPartTable()[st->parts[1]].name)];
			} else {
				[lines addObject:DrClipS("bump", DrPartTable()[st->parts[0]].name)];
			}
			break;
		case DrABreak:
			[lines addObject:_visit.limb < 2 ? @"doctor_ask_break_arm" : @"doctor_ask_break_leg"];
			break;
		default:
			[lines addObject:DrClipS("ask", DrAilmentName(_visit.ailment))];
			break;
	}
	return lines;
}

- (void)arrived {
	_phase = DrPhaseTreat;
	DrStep *st = &_visit.steps[0];
	// A dab or a dose that will be demonstrated needs enough to leave some for her.
	NSString *key = DrDemoKey(st->tool);
	if (key && [self wantsDemo:key]) {
		if (st->kind == DrDab) st->count = MAX(3, st->count);
		if (st->kind == DrDose) st->count = MAX(2, st->count);
	}
	[self setupAilment];
	NSMutableArray *lines = [NSMutableArray arrayWithObject:DrRnd(2) ? @"doctor_hello_1" : @"doctor_hello_2"];
	if (_visit.nervous) {
		[lines addObject:@"doctor_feel_scared"];
		[lines addObject:@"doctor_dont_worry"];
	}
	[lines addObjectsFromArray:[self complaintLines]];
	if (_visit.namesTool && st->tool < DrTrayCount && st->kind != DrDab) [lines addObject:DrClipS("try", DrToolName(st->tool))];
	if (st->kind == DrDab) [lines addObject:@"doctor_dab_spots"];
	NSTimeInterval dur = [self speak:lines after:0.15];
	_busy = NO;
	[self beginStep:0];
	_idle = -dur;
	[self maybeDemoAfter:dur];
}

// If this kind of step has not been shown yet (or not for a week), the hand shows it once the
// prompt has been said. Taps wait while it plays.
- (void)maybeDemoAfter:(NSTimeInterval)dur {
	DrStep *st = [self step];
	NSString *key = st ? DrDemoKey(st->tool) : nil;
	if (!key || ![self wantsDemo:key]) return;
	if (st->kind == DrDose) st->count = MAX(2, st->count);
	_demoing = YES;
	[self laterStep:dur + 0.3 run:^(EGDoctorScene *s) { [s demoCurrentStep]; }];
}

#pragma mark Steps

// A kind of step needs showing if it was never taught or a week has passed. Autoplay starts with
// nothing taught so every demo runs. One demo per visit.
- (BOOL)wantsDemo:(NSString *)key {
	if (_visitDemos > 0) return NO;
	NSTimeInterval when = [_taught[key] doubleValue];
	return when <= 0 || [NSDate date].timeIntervalSince1970 - when > kDrTeachAgain;
}

- (void)markTaught:(NSString *)key {
	_taught[key] = @([NSDate date].timeIntervalSince1970);
	[self saveProgress];
}

- (void)beginStep:(int)i {
	_stepIdx = i;
	_stepGen++;
	_toolDone = NO;
	_toolHinted = _aimHinted = _countHinted = _shown = NO;
	_wrongTools = _wrongTargets = _emptyDrops = 0;
	_partsDone = 0;
	_counted = 0;
	_idleLevel = 0;
	_idle = 0;
	_stepScored = NO;
	_toolGlowOn = NO;
	_guided = _nextGuided;
	_nextGuided = NO;
	[self hideRings];
	DrStep *st = [self step];
	if (!st) return;
	if (st->tool < DrTrayCount) {
		double rl = _autoPlay ? _visit.reasonL : [_skReason trialLevel];
		_visit.reasonL = rl;
		DrReasonKnobs(rl, &_visit);
		BOOL glow = _visit.toolGlow == 0 || _guided;
		if (glow) {
			_toolGlowOn = YES;
			[self glowTool:[self trayTool:st->tool] on:YES];
		}
	}
	[self stepBegan];
	[self setBaseMoodForProgress];
}

#pragma mark Skills

- (EGOutcome)outcomeForShown:(BOOL)shown hinted:(BOOL)hinted {
	return shown ? EGOutcomeMissed : (hinted || _guided) ? EGOutcomeHinted : EGOutcomeSolo;
}

// Each scored thing records once: which tool (doctor.reason), which part (doctor.body, bump visits)
// and how many (doctor.count, spoons and spots).
- (void)recordStepSkills {
	if (_stepScored) return;
	_stepScored = YES;
	DrStep *st = [self step];
	if (!st) return;
	if (st->tool < DrTrayCount) {
		EGOutcome o = [self outcomeForShown:_shown hinted:_toolHinted || _wrongTools > 0];
		[_skReason record:o];
		NSLog(@"EGDoctor reason %s -> %.2f (%@)", DrToolName(st->tool), _skReason.level, o == EGOutcomeSolo ? @"solo" : o == EGOutcomeHinted ? @"hinted" : @"missed");
	}
	if (_visit.ailment == DrABump) {
		[_skBody record:[self outcomeForShown:_shown hinted:_aimHinted || _wrongTargets > 0]];
		NSLog(@"EGDoctor body -> %.2f", _skBody.level);
	}
	if (st->kind == DrDose || st->kind == DrDab) {
		[_skCount record:[self outcomeForShown:_shown hinted:_countHinted]];
		NSLog(@"EGDoctor count -> %.2f", _skCount.level);
	}
}

#pragma mark Moods and progress

- (void)setBaseMoodForProgress {
	DrStep *st = [self step];
	double sub = 0;
	if (st) {
		if (st->kind == DrUse && st->nparts == 2) sub = (double)__builtin_popcount(_partsDone) / 2;
		else if (st->kind == DrDose || st->kind == DrDab) sub = st->count ? (double)_counted / st->count : 0;
	}
	double f = (_stepsDone + MIN(sub, 0.99)) / _visit.nsteps;
	int mood = _stepsDone >= _visit.nsteps ? DrMoodHappy : f < 0.01 ? DrMoodSad : f < 0.34 ? DrMoodWorried : DrMoodOk;
	_baseMood = mood;
	if (_mood != mood) [self setMood:mood];
}

// The step is done: record it, say the reaction, and begin the next step or finish the visit.
- (void)finishStepWithReaction:(NSArray<NSString *> *)lines {
	[self recordStepSkills];
	_stepsDone++;
	[self hideRings];
	[self hush];
	NSMutableArray *say = [lines mutableCopy];
	if (_visit.nervous && !_braveSaid) {
		_braveSaid = YES;
		[say addObject:@"doctor_feel_brave"];
	}
	if (_stepsDone >= _visit.nsteps) {
		[self finishVisitWithLines:say];
		return;
	}
	[self setBaseMoodForProgress];
	[self flashMood:DrMoodHappy for:1.2];
	[EGSound play:@"sparkle" volume:0.5];
	NSTimeInterval dur = [self speak:say after:0.15];
	[self beginStep:_stepIdx + 1];
	_idle = -dur;
	[self maybeDemoAfter:dur];
}

#pragma mark Leaving

- (void)finishVisitWithLines:(NSArray<NSString *> *)reaction {
	_phase = DrPhaseLeave;
	_busy = YES;
	_stepGen++;
	[self clearItems];
	[self glowTool:nil on:NO];
	for (DrToolNode *t in _tray) [self glowTool:t on:NO];
	_baseMood = DrMoodHappy;
	[self setMood:DrMoodHappy];
	[self confettiBurst];
	NSMutableArray *lines = [reaction mutableCopy];
	[lines addObject:[NSString stringWithFormat:@"doctor_thanks_%d", 1 + (int)DrRnd(3)]];
	NSTimeInterval t1 = [self speak:lines after:0.2];
	[self speak:@[ @"doctor_sticker", [NSString stringWithFormat:@"doctor_bye_%d", 1 + (int)DrRnd(2)] ] after:t1];
	// The sticker flies from the patient to the chart.
	[self later:t1 run:^(EGDoctorScene *s) { [s flySticker]; }];
	[self later:t1 + 1.0 run:^(EGDoctorScene *s) { [s hopOut]; }];
}

- (void)confettiBurst {
	[self burstAt:[self scenePoint:(DrPt){ 0, 250 }] color:EGRGB(255, 215, 60) count:10 texture:[EGArt heart] spread:150];
	[EGSound play:@"sparkle"];
}

- (void)flySticker {
	NSNumber *animal = @(_visit.animal);
	SKSpriteNode *s = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene badgeTexture:_visit.animal]];
	s.position = [self scenePoint:(DrPt){ 0, 150 }];
	s.zPosition = EGZEffects - 2;
	[s setScale:1.4];
	[self addChild:s];
	int slot = (int)_chartAnimals.count;
	CGPoint dest = [self chartSlot:MIN(slot, 4)];
	[EGSound play:@"whoosh" volume:0.6];
	SKAction *fly = [SKAction group:@[ [SKAction moveTo:dest duration:0.8], [SKAction scaleTo:DR_CHART_SCALE duration:0.8], [SKAction rotateByAngle:6.28 duration:0.8] ]];
	fly.timingMode = SKActionTimingEaseInEaseOut;
	__weak EGDoctorScene *ws = self;
	[s runAction:[SKAction sequence:@[ fly, [SKAction runBlock:^{
		EGDoctorScene *me = ws;
		if (!me) return;
		[EGSound play:@"doctor_sticker"];
		[me burstAt:dest color:EGRGB(255, 215, 60) count:8];
		[me bounce:me->_chart];
		[s removeFromParent];
		[me->_chartAnimals addObject:animal];
		[me redrawChart];
		[me saveProgress];
	}] ]]];
}

- (void)hopOut {
	if (_phase != DrPhaseLeave) return;
	[self clearAllRingsAndMarks];
	SKAction *wave = [SKAction sequence:@[ [SKAction rotateToAngle:0.12 duration:0.12], [SKAction rotateToAngle:-0.12 duration:0.2],
		[SKAction rotateToAngle:0.12 duration:0.2], [SKAction rotateToAngle:0 duration:0.12] ]];
	[_patient runAction:wave];
	[self later:0.8 run:^(EGDoctorScene *s) {
		[EGSound play:@"doctor_door" volume:0.6];
		[s->_doorLeaf runAction:[SKAction scaleXTo:0.14 duration:0.4]];
		NSTimeInterval hopT = 1.5;
		SKAction *travel = [SKAction group:@[ [SKAction moveTo:CGPointMake(912, 300) duration:hopT], [SKAction scaleTo:0.5 duration:hopT] ]];
		travel.timingMode = SKActionTimingEaseIn;
		[s->_patient runAction:travel withKey:@"travel"];
		SKAction *hop = [SKAction sequence:@[ [SKAction moveByX:0 y:30 duration:0.15], [SKAction moveByX:0 y:-30 duration:0.15],
			[SKAction runBlock:^{ [EGSound play:@"doctor_hop" volume:0.5]; }] ]];
		[s->_rig runAction:[SKAction repeatAction:hop count:5] withKey:@"hop"];
	}];
	[self later:0.8 + 1.6 run:^(EGDoctorScene *s) {
		[s->_patient runAction:[SKAction fadeOutWithDuration:0.25]];
		[s->_doorLeaf runAction:[SKAction scaleXTo:1 duration:0.35]];
	}];
	BOOL full = _chartAnimals.count + 1 >= 5;   // this sticker is the fifth
	[self later:0.8 + 2.4 run:^(EGDoctorScene *s) {
		if (s->_chartAnimals.count >= 5) [s chartCelebration];
		[s later:s->_chartAnimals.count >= 5 ? 4.6 : 1.0 run:^(EGDoctorScene *s2) { [s2 startNextVisit]; }];
	}];
	(void)full;
}

// The sticker chart is full: a cheer, the stickers dance, and the chart starts again.
- (void)chartCelebration {
	[self confetti];
	[self speak:@[ @"doctor_chart_full" ] after:0.3];
	for (NSUInteger i = 0; i < _stickers.count; i++) {
		SKSpriteNode *s = _stickers[i];
		[s runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.3 + i * 0.25],
			[SKAction group:@[ [SKAction scaleTo:DR_CHART_SCALE * 1.8 duration:0.15], [SKAction rotateByAngle:6.28 duration:0.5] ]],
			[SKAction scaleTo:DR_CHART_SCALE duration:0.15] ]]];
	}
	[self later:3.2 run:^(EGDoctorScene *s) {
		for (SKSpriteNode *st in s->_stickers) [st runAction:[SKAction group:@[ [SKAction moveByX:0 y:80 duration:0.5], [SKAction fadeOutWithDuration:0.5] ]]];
		[s later:0.6 run:^(EGDoctorScene *s2) {
			[s2->_chartAnimals removeAllObjects];
			[s2 redrawChart];
			[s2 saveProgress];
		}];
	}];
}

- (void)clearAllRingsAndMarks {
	[self hideRings];
}

@end

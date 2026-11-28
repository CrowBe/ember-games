#import "EGDoctorInternal.h"
#import <QuartzCore/QuartzCore.h>

// Ember's clinic: pretend play first, teaching inside it.
//
// A visit is a patient (a cuddly animal) with an ailment: it knocks, hops in, says what is wrong,
// and Ember treats it with the tools in the tray. Every tool works on every patient at any time and
// does something lovely; the visit's ailment only decides which tool use also makes the patient
// better. A visit is a short list of steps (EGDoctorModel.h), and each step is judged by one
// function (EGDoctorTools.m), so wrong tries are answered kindly and never fail.
//
// Three skills adapt the visits (EGSkill): doctor.body (body-part words), doctor.count (spoons and
// spots) and doctor.reason (which tool for which symptom). A new kind of step is shown first with
// "Watch me!", then tried with strong help (EGDoctorVisit.m). See docs/design/doctor.md.
//
// What is said, in what order and how far apart, and when each hint arrives, is decided by the pure-C
// script (EGDoctorScript.h: the speech queue and the hint ladder), which tools/test_doctor.sh checks
// and prints on the host. The files below play it.
//
//   EGDoctorScene.m  room, touch, dragging, idle, speech, autoplay
//   EGDoctorVisit.m  arriving, steps, the ladder's effects, demos, skills, leaving, the sticker chart
//   EGDoctorTools.m  what each tool does, and what a drop means for the current step
//   EGDoctorArt.m    textures (the drawing itself is portable C: EGDoctorDraw*.h)

static NSString *const kTaughtKey = @"eg.doctor.taught";
static NSString *const kSeenKey = @"eg.doctor.seen";
static NSString *const kChartKey = @"eg.doctor.chart";


@implementation DrToolNode
@end

@implementation EGDoctorScene

+ (SKTexture *)menuTileOfSize:(CGSize)size { return [self tileTextureOfSize:size]; }
+ (NSString *)menuVoice { return @"menu_doctor"; }

#pragma mark - Scene

- (void)buildScene {
	_autoPlay = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	[self setBackground:[EGDoctorScene roomTexture]];
	_ailNodes = [NSMutableArray array];
	_plasters = [NSMutableArray array];
	_spotNodes = [NSMutableArray array];
	_rings = [NSMutableArray array];
	_items = [NSMutableArray array];
	_stickers = [NSMutableArray array];
	_doseDots = [NSMutableArray array];
	_voiceQueue = [SKNode node];
	[self addChild:_voiceQueue];

	SKSpriteNode *bed = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene bedTexture]];
	bed.position = CGPointMake(500, 265);
	bed.zPosition = -40;
	[self addChild:bed];
	SKSpriteNode *doorway = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene doorwayTexture]];
	doorway.position = CGPointMake(DR_DOOR_X, DR_DOOR_Y);
	doorway.zPosition = -40;
	[self addChild:doorway];
	_doorGlow = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene doorGlowTexture]];   // pulses while a patient waits at the door
	_doorGlow.position = CGPointMake(DR_DOOR_X, DR_DOOR_Y);
	_doorGlow.zPosition = -39;
	_doorGlow.hidden = YES;
	[self addChild:_doorGlow];
	_doorLeaf = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene doorLeafTexture]];
	_doorLeaf.anchorPoint = CGPointMake(1, 0.5);
	_doorLeaf.position = CGPointMake(996, 376);
	_doorLeaf.zPosition = 12;
	[self addChild:_doorLeaf];
	_chart = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene chartTexture]];
	_chart.position = CGPointMake(DR_CHART_X, DR_CHART_Y);
	[_chart setScale:DR_CHART_SCALE];
	_chart.zPosition = -30;
	[self addChild:_chart];

	[self buildPatient];
	[self buildTray];
	[self buildLens];

	_hand = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene handTexture]];
	_hand.anchorPoint = CGPointMake(41.0 / 100, 1 - 4.0 / 136);
	_hand.zPosition = EGZEffects - 1;
	_hand.hidden = YES;
	[self addChild:_hand];

	NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
	NSDictionary *taught = _autoPlay ? nil : [ud dictionaryForKey:kTaughtKey];
	_taught = taught ? [taught mutableCopy] : [NSMutableDictionary dictionary];
	_seenMask = _autoPlay ? 0 : (unsigned)[ud integerForKey:kSeenKey];
	_chartAnimals = [NSMutableArray array];
	if (!_autoPlay) for (id a in [ud arrayForKey:kChartKey]) if ([a isKindOfClass:[NSNumber class]]) [_chartAnimals addObject:a];
	[self redrawChart];

	_skBody = [EGSkill named:@"doctor.body" min:1 max:5 start:1];
	_skCount = [EGSkill named:@"doctor.count" min:1 max:10 start:2];
	_skReason = [EGSkill named:@"doctor.reason" min:1 max:5 start:1];
	_lastAilment = _prevAilment = _lastAnimal = -1;
	_phase = DrPhaseIdle;
	[self later:0.7 run:^(EGDoctorScene *s) { [s startNextVisit]; }];
}

- (void)buildPatient {
	_patient = [SKNode node];
	_patient.position = CGPointMake(DR_PATIENT_X, DR_PATIENT_Y);
	_patient.zPosition = kDrZPatient;
	_patient.hidden = YES;
	_rig = [SKNode node];
	[_patient addChild:_rig];
	_body = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene bodyTexture:0]];
	_body.position = CGPointMake(0, DR_BODY_CY);
	_head = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene headTexture:0]];
	_head.position = CGPointMake(0, DR_HEAD_CY);
	_head.zPosition = 1;
	_face = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene faceTexture:0 mood:DrMoodSad]];
	_face.position = CGPointMake(0, DR_FACE_CY);
	_face.zPosition = 2;
	_fx = [SKNode node];
	_fx.zPosition = 3;
	[_rig addChild:_body];
	[_rig addChild:_head];
	[_rig addChild:_face];
	[_rig addChild:_fx];
	_paw = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene pawTexture]];   // holds a sore place, fans, scratches
	_paw.zPosition = 8;
	_paw.hidden = YES;
	[_fx addChild:_paw];
	[self addChild:_patient];
	for (int i = 0; i < 2; i++) {
		SKSpriteNode *r = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene ringTexture]];
		r.zPosition = 50;
		r.hidden = YES;
		[_fx addChild:r];
		[_rings addObject:r];
	}
}

#pragma mark - Helpers

- (void)later:(NSTimeInterval)d run:(void (^)(EGDoctorScene *))block {
	__weak EGDoctorScene *ws = self;
	NSInteger gen = _gen;
	[self after:d run:^{
		EGDoctorScene *s = ws;
		if (s && s->_gen == gen) block(s);
	}];
}

- (void)laterStep:(NSTimeInterval)d run:(void (^)(EGDoctorScene *))block {
	__weak EGDoctorScene *ws = self;
	NSInteger gen = _gen, sg = _stepGen;
	[self after:d run:^{
		EGDoctorScene *s = ws;
		if (s && s->_gen == gen && s->_stepGen == sg) block(s);
	}];
}

- (DrStep *)step {
	return _stepIdx < _visit.nsteps ? &_visit.steps[_stepIdx] : NULL;
}

- (CGPoint)scenePoint:(DrPt)l {
	return [self convertPoint:CGPointMake(l.x, l.y) fromNode:_patient];
}

- (DrPt)localPoint:(CGPoint)p {
	CGPoint q = [self convertPoint:p toNode:_patient];
	return (DrPt){ (float)q.x, (float)q.y };
}

- (DrToolNode *)trayTool:(int)tool {
	for (DrToolNode *t in _tray) if (t.tool == tool) return t;
	for (DrToolNode *t in _items) if (t.tool == tool) return t;
	return nil;
}

#pragma mark - Speech

static NSTimeInterval VoiceLength(NSString *voice) {
	static NSMutableDictionary<NSString *, NSNumber *> *cache;
	if (!cache) cache = [NSMutableDictionary new];
	NSNumber *known = cache[voice];
	if (known) return known.doubleValue;
	NSString *dir = [[NSBundle mainBundle].resourcePath stringByAppendingPathComponent:@"Sounds"];
	NSString *path = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"vo_%@.wav", voice]];
	unsigned long long bytes = [[[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil] fileSize];
	NSTimeInterval len = bytes > 44 ? (bytes - 44) / 44100.0 : 1.0;   // 22.05 kHz, 16-bit mono
	cache[voice] = @(len);
	return len;
}

static double ClipLength(const char *clip, void *ctx) { return VoiceLength(@(clip)); }

// Speech goes through the script's queue (EGDoctorScript.h): lines play one after another, because
// starting a clip cuts the last one off, with a gap that depends on who speaks. Chat is dropped while
// anything else is being said. Returns the seconds until the last line ends. -lineStart: says when each
// started, so an animation can play with its line.
- (NSTimeInterval)say:(const DrLines *)lines after:(NSTimeInterval)t {
	NSTimeInterval now = CACurrentMediaTime();
	double starts[DR_MAXLINES];
	double end = DrSpeechSay(&_speech, now, t, lines, ClipLength, NULL, starts);
	NSMutableArray *steps = [NSMutableArray arrayWithCapacity:lines->n];
	for (int i = 0; i < DR_MAXLINES; i++) _lineStart[i] = -1;
	for (int i = 0; i < lines->n; i++) {
		if (starts[i] < 0) continue;
		_lineStart[i] = starts[i] - now;
		NSString *l = @(lines->clip[i]);
		[steps addObject:[SKAction sequence:@[ [SKAction waitForDuration:starts[i] - now], [SKAction runBlock:^{ [EGSound say:l]; }] ]]];
	}
	if (steps.count) [_voiceQueue runAction:[SKAction group:steps]];
	return MAX(0, end - now);
}

- (NSTimeInterval)sayClip:(NSString *)clip after:(NSTimeInterval)t {
	DrLines l = { 0 };
	DrAdd(&l, "%s", clip.UTF8String);
	return [self say:&l after:t];
}

- (BOOL)speechBusy {
	return DrSpeechBusy(&_speech, CACurrentMediaTime());
}

// Cancels what has not started. The line that is playing carries on and the next one waits for it.
- (void)hush {
	[_voiceQueue removeAllActions];
	DrSpeechHush(&_speech, CACurrentMediaTime());
}

// A little squash and stretch that returns to whatever scale the node had (EGScene's -bounce:
// resets to 1, which would undo the patient's perspective scale or the tray's 0.9).
- (void)pop:(SKNode *)n {
	if (!n) return;
	CGFloat sx = n.xScale, sy = n.yScale;
	[n removeActionForKey:@"pop"];
	[n runAction:[SKAction sequence:@[ [SKAction group:@[ [SKAction scaleXTo:sx * 1.15 duration:0.1], [SKAction scaleYTo:sy * 1.15 duration:0.1] ]],
		[SKAction group:@[ [SKAction scaleXTo:sx duration:0.12], [SKAction scaleYTo:sy duration:0.12] ]] ]] withKey:@"pop"];
}

#pragma mark - Moods

- (void)setMood:(int)mood {
	if (mood == _mood) return;
	_mood = mood;
	_face.texture = [EGDoctorScene faceTexture:_visit.animal mood:mood];
}

- (void)flashMood:(int)mood for:(NSTimeInterval)d {
	[self setMood:mood];
	__weak EGDoctorScene *ws = self;
	NSInteger gen = _gen;
	[_face removeActionForKey:@"mood"];
	[_face runAction:[SKAction sequence:@[ [SKAction waitForDuration:d], [SKAction runBlock:^{
		EGDoctorScene *s = ws;
		if (s && s->_gen == gen) [s setMood:s->_baseMood];
	}] ]] withKey:@"mood"];
}

#pragma mark - Update

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	if (_phase == DrPhasePeek) {
		_idle += dt;
		if (_peekStage < DrPeekStages && _idle >= kDrPeekWait[_peekStage]) [self peekIdle];
		return;
	}
	if (_phase != DrPhaseTreat) return;
	if (_dragging && _dragTool.tool == DrXray && CACurrentMediaTime() - _lastHum > 0.55) {
		_lastHum = CACurrentMediaTime();
		[EGSound play:@"doctor_scan" volume:0.5];
	}
	if (_busy || _demoing || _dragging || _toolBusy) {
		_idle = 0;
		return;
	}
	_idle += dt;
	[self idleTick];
}

#pragma mark - Touch

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	[self noteInteraction];
	if (_phase == DrPhasePeek) {
		if (p.x > 780 || [self patientHitAt:p]) { [self comeIn]; return YES; }
		return NO;
	}
	if (_demoing || _dragging) return NO;
	if (_phase == DrPhaseTreat && _bottle && !_toolBusy && EGDist(p, _bottle.position) < 100) {
		[self pourSpoon];
		return YES;
	}
	if (_phase == DrPhaseTreat && !_busy && !_toolBusy) {
		DrToolNode *t = [self toolAt:p];
		if (t) {
			[self beginDrag:t at:p touch:touch];
			return YES;
		}
	}
	if (EGDist(p, _chart.position) < 110 * DR_CHART_SCALE + 20) {
		[self countStickers];
		return YES;
	}
	if (_phase == DrPhaseTreat && !_busy && [self patientHitAt:p]) {
		[self pokeAt:p];
		return YES;
	}
	return NO;
}

- (void)touchMoved:(UITouch *)touch at:(CGPoint)p {
	if (!_dragging || touch != _dragTouch) return;
	CGPoint np = CGPointMake(MIN(MAX(p.x + _dragOffset.x, 40), self.size.width - 40), MIN(MAX(p.y + _dragOffset.y, 60), self.size.height - 40));
	if (_dragTool.tool == DrXray) {
		_lens.position = np;
		[self lensMovedTo:np];
		return;
	}
	CGFloat dx = np.x - _dragTool.position.x;
	_dragTool.position = np;
	_dragTool.zRotation = MAX(-0.2, MIN(0.2, -dx * 0.015));
	if (_dragTool.tool == DrCream) [self dabAt:[self tipOf:_dragTool]];
}

- (void)touchEnded:(UITouch *)touch at:(CGPoint)p {
	if (!_dragging || touch != _dragTouch) return;
	_dragging = NO;
	_dragTouch = nil;
	DrToolNode *t = _dragTool;
	_dragTool = nil;
	[t runAction:[SKAction rotateToAngle:0 duration:0.1]];
	[self dropTool:t];
}

- (DrToolNode *)toolAt:(CGPoint)p {
	DrToolNode *best = nil;
	CGFloat bestD = 1e9;
	for (DrToolNode *t in [_items arrayByAddingObjectsFromArray:_tray]) {
		if (t.alpha < 0.9 && ![_items containsObject:t]) continue;   // a tray tool that is out being used
		CGFloat reach = t.tool >= DrTrayCount ? 78 : 80;
		CGFloat d = EGDist(p, t.position);
		if (t.tool < DrTrayCount) {
			if (p.y > DR_TRAY_H + 10 || fabs(p.x - t.position.x) > DR_SLOT_W / 2) continue;
			d = fabs(p.x - t.position.x);
			reach = DR_SLOT_W / 2;
		}
		if (d < reach && d < bestD) { best = t; bestD = d; }
	}
	return best;
}

- (void)beginDrag:(DrToolNode *)t at:(CGPoint)p touch:(UITouch *)touch {
	_dragging = YES;
	_dabbedThisDrag = NO;
	_dragTouch = touch;
	_dragTool = t;
	[t removeActionForKey:@"move"];
	[self glowTool:t on:NO];
	[EGSound play:@"doctor_pop" volume:0.6];
	// The right tool for the step: the patient says where it goes, and the score for choosing is fixed.
	DrStep *st = [self step];
	if (st && _phase == DrPhaseTreat && t.tool == st->tool) {
		DrBeat picked;
		if (DrRunPicked(&_run, &picked) && picked.say.n) {
			[self hush];
			_idle = -[self say:&picked.say after:0.1];
		}
	}
	if (t.tool == DrXray) {
		_dragOffset = CGPointMake(0, 90);
		t.alpha = 0.35;
		_lens.position = CGPointMake(p.x, p.y + 90);
		_lens.hidden = NO;
		[self lensMovedTo:_lens.position];
		return;
	}
	SKTexture *held = [EGDoctorScene dragTexture:t.tool];
	if (held) {
		t.texture = held;
		t.size = held.size;
	}
	_dragOffset = CGPointMake(t.position.x - p.x, t.position.y - p.y + 26);
	if (t.tool < DrTrayCount) _dragOffset = CGPointMake(0, 38);
	t.zPosition = kDrZTool;
	[t runAction:[SKAction scaleTo:t.homeScale * 1.18 duration:0.08]];
	t.position = CGPointMake(p.x + _dragOffset.x, p.y + _dragOffset.y);
}

- (BOOL)patientHitAt:(CGPoint)p {
	if (_patient.hidden) return NO;
	DrPt l = [self localPoint:p];
	return DrHit(l, _visit.animal, NULL, NULL);
}

#pragma mark - Chart

- (void)countStickers {
	[EGSound play:@"sparkle" volume:0.6];
	[self pop:_chart];
	DrLines lines = { 0 };
	for (NSUInteger i = 0; i < _chartAnimals.count && i < DR_MAXLINES; i++) DrAdd(&lines, "doctor_n_%d", (int)i + 1);
	if (!lines.n) return;
	[self hush];
	[self say:&lines after:0.1];
	for (NSUInteger i = 0; i < _stickers.count && (int)i < lines.n; i++) {
		SKSpriteNode *s = _stickers[i];
		[s runAction:[SKAction sequence:@[ [SKAction waitForDuration:MAX(0, _lineStart[i])], [SKAction scaleTo:1.5 duration:0.12], [SKAction scaleTo:1 duration:0.15] ]]];
	}
}

- (void)redrawChart {
	for (SKSpriteNode *s in _stickers) [s removeFromParent];
	[_stickers removeAllObjects];
	for (NSUInteger i = 0; i < _chartAnimals.count && i < 5; i++) {
		SKSpriteNode *s = [SKSpriteNode spriteNodeWithTexture:[EGDoctorScene badgeTexture:_chartAnimals[i].intValue]];
		s.position = [self chartSlot:(int)i];
		s.zPosition = -20;
		[s setScale:DR_CHART_SCALE];
		[self addChild:s];
		[_stickers addObject:s];
	}
}

- (CGPoint)chartSlot:(int)i {
	DrFPt o = DrChartSlot(i);
	return CGPointMake(DR_CHART_X + o.x * DR_CHART_SCALE, DR_CHART_Y + o.y * DR_CHART_SCALE);
}

- (void)saveProgress {
	if (_autoPlay) return;
	NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
	[ud setObject:[_taught copy] forKey:kTaughtKey];
	[ud setInteger:_seenMask forKey:kSeenKey];
	[ud setObject:[_chartAnimals copy] forKey:kChartKey];
}

#pragma mark - Autoplay

// One move per tick through the real touch handlers: knocks, treats the patient mostly right and
// sometimes wrong (to exercise the kind answers and the hand), dabs, pours, scans. Now and then it
// climbs a rung of the hint ladder instead (the door's, or the step's). Levels walk up the ladders (see
// -startNextVisit) and every demo runs because nothing starts out taught.
- (void)autoPlayStep {
	if (_phase == DrPhasePeek) {
		// Now and then the door's own hints run first (the hand, a knock) before she taps.
		if (_peekStage < DrPeekEnter && arc4random_uniform(6) == 0) { [self peekIdle]; return; }
		[self simulateTapAt:CGPointMake(900, 360)];
		return;
	}
	if (_phase != DrPhaseTreat || _busy || _demoing || _toolBusy || _dragging) {
		[super autoPlayStep];
		return;
	}
	DrStep *st = [self step];
	if (!st) return;
	uint32_t roll = arc4random_uniform(10);
	if (roll == 0) { [self idleNudge]; return; }
	if (roll == 1) { [self pokeAt:[self scenePoint:(DrPt){ 0, 70 }]]; return; }
	int tool = st->tool;
	BOOL wrongTool = roll == 2 && st->tool < DrTrayCount;
	if (wrongTool) tool = (int)arc4random_uniform(DrTrayCount);
	if (_bottle && !wrongTool) {
		[self touchBegan:nil at:_bottle.position];
		[self touchEnded:nil at:_bottle.position];
		return;
	}
	DrToolNode *t = [self trayTool:tool];
	if (st->kind == DrWrap && !wrongTool) {
		t = _items.count ? _items[arc4random_uniform((uint32_t)_items.count)] : nil;
	}
	if (!t) { [super autoPlayStep]; return; }
	DrFPt tip = DrToolTip(tool);
	CGPoint aim = [self scenePoint:(DrPt){ 0, 70 }];
	BOOL wrongSpot = roll == 3;
	DrPt target = { 0, 70 };
	int part = st->parts[0];
	if (part >= 0) {
		DrSpot sp[4];
		int n = DrPartSpots(part, _visit.animal, sp);
		int pick = 0;
		if (n > 1 && arc4random_uniform(2)) pick = n - 1;
		if (st->kind == DrUse && st->nparts == 2) {
			int want = (_partsDone & 1) ? st->parts[1] : st->parts[0];
			n = DrPartSpots(want, _visit.animal, sp);
			pick = 0;
		}
		// Armed with the right side when it matters (the ladybird's ear, the broken limb).
		for (int i = 0; i < n; i++) if (sp[i].side == _visit.side || sp[i].side < 0) { pick = i; break; }
		target = (DrPt){ sp[pick].c.x, sp[pick].c.y };
		if (st->kind == DrFind && st->tool == DrXray) target = DrBreakPoint(_visit.limb);
		if (st->kind == DrWrap) {
			DrPt b = DrBreakPoint(_visit.limb);
			target = b;
		}
	}
	if (wrongSpot) target = (DrPt){ -target.x * 0.5f, 40 };
	if (st->kind == DrDab) {
		for (int i = 0; i < (int)_spotNodes.count; i++) if (!(_spotMask & (1u << i))) { target = _spots[i]; break; }
	}
	aim = [self scenePoint:target];
	CGPoint start = t.position;
	CGPoint grab = tool == DrXray ? CGPointMake(start.x, start.y) : start;
	[self touchBegan:nil at:grab];
	if (!_dragging) return;
	CGPoint finger = CGPointMake(aim.x - tip.x * t.xScale - _dragOffset.x, aim.y - tip.y * t.xScale - _dragOffset.y);
	if (tool == DrXray) {
		finger = CGPointMake(aim.x, aim.y - 90);
		[self touchMoved:nil at:CGPointMake(grab.x, (grab.y + finger.y) / 2)];
		[self touchMoved:nil at:CGPointMake(finger.x - 30, finger.y)];
	}
	[self touchMoved:nil at:CGPointMake((grab.x + finger.x) / 2, (grab.y + finger.y) / 2 + 40)];
	[self touchMoved:nil at:finger];
	[self touchEnded:nil at:finger];
}

@end

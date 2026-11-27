#import "EGSkill.h"

// Staircase steps. With misses at -0.45 and solo at +0.15 the level settles where she solves
// about 70% alone once hinted trials and the struggle drop are counted (simulated).
static const CGFloat kStepSolo = 0.15;
static const CGFloat kStepHinted = -0.12;
static const CGFloat kStepMissed = -0.45;
static const CGFloat kEasySoloStep = 0.04;     // easy (warm-up/review) wins barely count
static const CGFloat kStruggleDrop = 0.35;     // extra drop when 3 of the last 4 weren't solo
static const NSInteger kHistory = 20;
static const NSInteger kWarmupTrials = 2;
static const CGFloat kWarmupOffset = 1.0;
static const CGFloat kReviewChance = 0.12;
static const CGFloat kReviewOffset = 1.5;
static const CGFloat kRustPerDay = 0.1;        // after 3 days away, ease back up to 1 level
static const NSTimeInterval kRustGrace = 3 * 86400;

static NSMutableDictionary<NSString *, EGSkill *> *gSkills;

@implementation EGSkill {
	NSMutableArray<NSNumber *> *_history; // EGOutcome values, oldest first
	NSInteger _sessionTrials;
	BOOL _noSave;
	NSInteger _cooldown;   // trials left before the struggle drop can fire again
}

+ (instancetype)named:(NSString *)key min:(CGFloat)min max:(CGFloat)max start:(CGFloat)start {
	if (!gSkills) gSkills = [NSMutableDictionary new];
	EGSkill *s = gSkills[key];
	if (!s) {
		s = [[EGSkill alloc] initWithKey:key min:min max:max start:start];
		gSkills[key] = s;
	}
	return s;
}

+ (NSArray<EGSkill *> *)allSkills {
	return [gSkills.allValues sortedArrayUsingComparator:^NSComparisonResult(EGSkill *a, EGSkill *b) {
		return [a.key compare:b.key];
	}];
}

- (NSString *)defaultsKey {
	return [@"eg.skill." stringByAppendingString:_key];
}

- (instancetype)initWithKey:(NSString *)key min:(CGFloat)min max:(CGFloat)max start:(CGFloat)start {
	if (!(self = [super init])) return nil;
	_key = [key copy];
	_minLevel = min;
	_maxLevel = MAX(min, max);
	_noSave = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	NSDictionary *saved = _noSave ? nil : [[NSUserDefaults standardUserDefaults] dictionaryForKey:[self defaultsKey]];
	_isNew = saved == nil;
	_level = [self clamp:start];
	_history = [NSMutableArray array];
	if (saved) {
		_level = [self clamp:[saved[@"level"] doubleValue]];
		_trials = [saved[@"trials"] integerValue];
		for (id v in saved[@"history"]) if ([v isKindOfClass:[NSNumber class]]) [_history addObject:v];
		NSTimeInterval away = [NSDate date].timeIntervalSince1970 - [saved[@"last"] doubleValue];
		if ([saved[@"last"] doubleValue] > 0 && away > kRustGrace) {
			CGFloat rust = MIN(1.0, kRustPerDay * (away - kRustGrace) / 86400.0 + kRustPerDay);
			[self moveTo:_level - rust why:@"time away"];
		}
	}
	return self;
}

- (CGFloat)clamp:(CGFloat)v {
	return MAX(_minLevel, MIN(_maxLevel, v));
}

- (void)seedLevel:(CGFloat)level {
	if (!_isNew) return;
	_isNew = NO;
	[self moveTo:level why:@"seeded"];
}

- (CGFloat)trialLevel {
	_sessionTrials++;
	CGFloat offset = 0;
	if (_sessionTrials <= kWarmupTrials) offset = kWarmupOffset;
	else if (arc4random_uniform(1000) < kReviewChance * 1000) offset = kReviewOffset;
	_trialIsEasy = offset > 0;
	return [self clamp:_level - offset];
}

- (NSInteger)trialTier {
	return (NSInteger)floor([self trialLevel] + 1e-6);
}

- (void)record:(EGOutcome)outcome {
	CGFloat step;
	switch (outcome) {
		case EGOutcomeSolo:   step = _trialIsEasy ? kEasySoloStep : kStepSolo; break;
		case EGOutcomeHinted: step = kStepHinted; break;
		case EGOutcomeMissed: step = kStepMissed; break;
	}
	_trials++;
	[_history addObject:@(outcome)];
	while (_history.count > kHistory) [_history removeObjectAtIndex:0];

	// Dial back faster when she's struggling: 3 of the last 4 not solo.
	NSInteger n = _history.count, notSolo = 0;
	for (NSInteger i = MAX(0, n - 4); i < n; i++)
		if (_history[i].integerValue != EGOutcomeSolo) notSolo++;
	BOOL struggling = _cooldown == 0 && n >= 4 && notSolo >= 3 && outcome != EGOutcomeSolo;
	if (_cooldown > 0) _cooldown--;
	if (struggling) { step -= kStruggleDrop; _cooldown = 3; }

	_trialIsEasy = NO;
	[self moveTo:_level + step why:struggling ? @"struggling" : nil];
}

- (void)moveTo:(CGFloat)level why:(NSString *)why {
	CGFloat old = _level;
	_level = [self clamp:level];
	if (floor(old) != floor(_level) || why)
		NSLog(@"EGSkill %@ %.2f -> %.2f%@", _key, old, _level, why ? [@" " stringByAppendingString:why] : @"");
	[self save];
}

- (void)save {
	if (_noSave) return;
	[[NSUserDefaults standardUserDefaults] setObject:@{
		@"level": @(_level),
		@"trials": @(_trials),
		@"history": [_history copy],
		@"last": @([NSDate date].timeIntervalSince1970),
	} forKey:[self defaultsKey]];
}

- (CGFloat)recentSuccess {
	if (!_history.count) return -1;
	NSInteger solo = 0;
	for (NSNumber *o in _history) if (o.integerValue == EGOutcomeSolo) solo++;
	return (CGFloat)solo / _history.count;
}

@end

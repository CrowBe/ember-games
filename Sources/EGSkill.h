#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

// How one scored trial went.
typedef NS_ENUM(NSInteger, EGOutcome) {
	EGOutcomeSolo,    // right on the first try, no hint
	EGOutcomeHinted,  // got there after a wrong try or a hint
	EGOutcomeMissed,  // needed the answer shown (or gave up / idle reveal)
};

// A "handicap" for one skill: a continuous difficulty level that creeps up while Ember
// succeeds on her own and dials back when she struggles. It is a weighted staircase:
// small steps up for solo successes, bigger steps down for misses, so it settles where
// she solves roughly 70% of trials alone. A run of struggles drops it faster,
// time away eases it back a little, and each session opens with a couple of warm-up
// trials below her level.
//
// Games decide what a level means (e.g. counts 5..20 across levels 1..10) and read
// -trialLevel before building each trial, then call -record: once per scored trial.
// State persists in NSUserDefaults under "eg.skill.<key>"; autoplay runs never save.
@interface EGSkill : NSObject

// Shared instance per key, e.g. [EGSkill named:@"snow.count" min:1 max:10 start:3].
// min/max/start apply when the skill is first created; later calls return the same object.
+ (instancetype)named:(NSString *)key min:(CGFloat)min max:(CGFloat)max start:(CGFloat)start;

@property (nonatomic, readonly) NSString *key;
@property (nonatomic, readonly) CGFloat level;      // her current handicap, min..max
@property (nonatomic, readonly) CGFloat minLevel, maxLevel;
@property (nonatomic, readonly) NSInteger trials;   // scored trials ever recorded
@property (nonatomic, readonly) BOOL isNew;         // no saved state existed (seed it if migrating)

// The level to build the next trial at: usually -level, lower for the session's first two
// trials and for an occasional easy review trial. Call once per trial, before building it.
- (CGFloat)trialLevel;
// Convenience: floor of -trialLevel clamped to min..max, for games with discrete tiers.
- (NSInteger)trialTier;
// YES when the trial just handed out is a warm-up or review (an easy one).
@property (nonatomic, readonly) BOOL trialIsEasy;

- (void)record:(EGOutcome)outcome;

// Share of solo successes over the last (up to) 20 trials, 0..1; -1 if none yet.
- (CGFloat)recentSuccess;

// One-time migration from a game's old discrete level when -isNew.
- (void)seedLevel:(CGFloat)level;

// Every skill touched this run, for a parent stats screen.
+ (NSArray<EGSkill *> *)allSkills;
@end

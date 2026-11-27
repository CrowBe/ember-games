// Ship Harbor internals shared by the scene (EGHarborScene.m), its art (EGHarborArt.m) and the
// four activities (EGHarborDocks.m, EGHarborParade.m, EGHarborSizes.m, EGHarborSeagull.m).
#import "EGHarborScene.h"
#import "EGSkill.h"

typedef NS_ENUM(int, EGShape) {
	EGShapeCircle, EGShapeSquare, EGShapeTriangle, EGShapeStar, EGShapeHeart,
	EGShapeRectangle, EGShapeOval, EGShapeDiamond, EGShapeHexagon, EGShapeCount
};
static const int kNoShape = 15; // pattern and size boats carry an empty crate

typedef NS_ENUM(int, EGActivity) { EGActDocks, EGActParade, EGActSizes, EGActSeagull, EGActCount };

typedef NS_ENUM(int, EGSpot) {
	EGSpotInBoat, EGSpotOnBridge, EGSpotTop, EGSpotUnderBridge, EGSpotNext, EGSpotBottom, EGSpotBehind, EGSpotCount
};

// One rule (or, for the seagull, one word) an activity can ask for. Variants unlock as her level
// passes `at`; the first time one with `demo` comes up (and again after a week away or a miss)
// it is shown before she tries it.
typedef struct {
	const char *key;
	CGFloat at;
	BOOL demo;
} EGVariant;

static const int kColorCount = 6;
static const CGFloat kDockY = 118;
static const CGFloat kWaterY = 430;   // where boats wait
static const CGFloat kParadeY = 400;
static const CGFloat kChoiceY = 105;
static const CGPoint kGullHome = {512, 108};
static const CGPoint kEmblemOffset = {42, 24}; // crate panel centre, relative to the boat's centre

// 0 at or below lo, 1 at or above hi, linear between: difficulty knobs follow the level smoothly.
static inline CGFloat EGRamp(CGFloat x, CGFloat lo, CGFloat hi) {
	return x <= lo ? 0 : x >= hi ? 1 : (x - lo) / (hi - lo);
}

// Art and words (EGHarborArt.m).
UIColor *HarborColor(int i);
UIColor *HarborNavy(void);
UIBezierPath *HarborShapePath(EGShape s, CGPoint c, CGFloat r);
void HarborDrawCargoBoat(CGFloat x, CGFloat y, CGFloat k, UIColor *c, BOOL ghost);
NSMutableArray *HarborShuffled(NSArray *a);
NSArray<NSNumber *> *HarborRange(int n);
NSString *HarborHorn(int pitch);              // sfx, 0 lowest .. 4 highest
NSString *HarborShapeWord(int shape);         // "Triangle!"
NSString *HarborShapeChant(int shape);        // "triangle" for saying a pattern aloud
NSString *HarborColorChant(int color);        // "red"
NSString *HarborNextLine(BOOL byShape, int look); // "Red comes next!"
NSTimeInterval HarborVoiceLength(NSString *voice);

// Something the child drags: a boat, or the seagull.
@interface EGPiece : SKNode
@property (nonatomic, strong) SKNode *body;          // bobs; scaled for pick-up and bounces
@property (nonatomic, strong) SKSpriteNode *hull;
@property (nonatomic, strong) SKSpriteNode *emblem;  // shape on the crate
@property (nonatomic) int key;                       // what it matches (see each activity)
@property (nonatomic) int shape, color, pitch;
@property (nonatomic, copy) NSString *word;          // spoken when a pattern is read aloud
@property (nonatomic) int misses;
@property (nonatomic) BOOL placed;
@property (nonatomic) CGPoint home;
@property (nonatomic) CGFloat homeScale;
@end

// Somewhere a piece can go.
@interface EGTarget : NSObject
@property (nonatomic) CGPoint point;   // drop zone centre
@property (nonatomic) CGFloat radius;
@property (nonatomic) CGPoint rest;    // where the piece settles
@property (nonatomic) CGFloat restScale;
@property (nonatomic) int key;
@property (nonatomic) BOOL filled;
@property (nonatomic, weak) SKNode *node; // bounced as a hint
@end

@interface EGHarborScene () {
	@package
	BOOL _autoPlay;
	EGActivity _act;
	EGSkill *_skill;
	CGFloat _autoLevel;     // autoplay walks the levels instead of reading her skill

	// The scored trial in progress (a dock board, a parade puzzle, a size line, a seagull prompt).
	BOOL _inTrial;
	CGFloat _L;             // -trialLevel this trial was built at
	CGFloat _P;             // level for the smooth knobs (held low while a rule is being taught)
	int _variant;
	BOOL _guided;           // the try right after a demo: strong hints, never Solo
	BOOL _hinted, _answerShown;
	int _lastRough;         // variant of the last unguided trial that wasn't solo, or -1

	// The round.
	int _stage, _roundLen;  // trials done, trials planned
	int _lock;              // variant the round is held to after a demo, or -1
	int _taughtNow;         // variant demonstrated this round, or -1
	int _demos;
	BOOL _demoing;          // the hand is playing; nothing scores
	BOOL _busy;             // arrivals, celebrations: pieces toot but don't drag
	int _itemMisses, _placements;
	NSMutableDictionary<NSString *, NSNumber *> *_taught; // variant key -> last practised (0 = re-teach)

	NSMutableArray<EGPiece *> *_pieces;
	NSMutableArray<EGPiece *> *_parade;
	NSMutableArray<EGPiece *> *_pool;
	NSMutableArray<EGTarget *> *_targets;
	NSMutableArray<SKNode *> *_props;
	NSMutableDictionary<NSValue *, EGPiece *> *_drags;
	NSMutableDictionary<NSValue *, NSValue *> *_dragOffsets;
	NSArray<SKSpriteNode *> *_rings;
	SKSpriteNode *_hand;
	SKNode *_voice;         // pending speech runs here so it can be cancelled
	EGPiece *_lastTouched;

	// Timers for the current item.
	CGFloat _idle;
	int _idlePrompts;
	CGFloat _autoHintAt, _autoHintClock; // seconds before a hint offers itself (0 = never)
	BOOL _autoHintFired;

	// Docks.
	EGPiece *_demoPiece;
	BOOL _docksColored, _docksBoth;
	int _docksPair;         // look-alike pair on the board, or -1
	CGFloat _docksTurn;     // how far crates may be turned, radians
	// Parade.
	EGTarget *_blank;
	int _unitLen;
	BOOL _byShape;
	// Sizes.
	BOOL _outlines;
	// Seagull.
	EGPiece *_gull;
	SKSpriteNode *_wing;
	NSArray<SKSpriteNode *> *_landmarks;
	SKSpriteNode *_rowboat, *_lighthouse, *_bridge;
	NSMutableArray<NSNumber *> *_plan;  // words queued to repeat a newly taught one
	EGSpot _spot;
	int _prevSpot;
}

// Trials (EGHarborScene.m).
- (const EGVariant *)variants:(int *)count;
- (BOOL)beginTrial;               // reads her level, picks the rule; YES = demonstrate it first
- (void)endTrial;                 // records Solo / Hinted / Missed exactly once
- (BOOL)wantsDemo:(int)variant;   // never taught, missed last time, or a week since
- (void)noteHint;
- (void)demoDoneAfter:(NSTimeInterval)t;

// Board and pieces.
- (EGPiece *)boatWithColor:(int)color shape:(int)shape emblemColor:(UIColor *)ec;
- (void)sailIn:(EGPiece *)p index:(int)i;
- (void)floatHome:(EGPiece *)p;
- (EGTarget *)addTarget:(CGPoint)point radius:(CGFloat)r rest:(CGPoint)rest key:(int)key node:(SKNode *)node;
- (EGTarget *)openTargetForKey:(int)key;
- (EGPiece *)firstOpenPiece;
- (void)clearBoard;
- (void)beginItem;                // resets idle and hint timers for the next thing she does
- (void)readyAfter:(NSTimeInterval)delay lines:(NSArray<NSString *> *)lines;
- (void)nextBoardAfter:(NSTimeInterval)delay; // boats sail off, then the activity's next trial
- (void)finishRound;
- (void)departAll;                // everything sails / flies off
- (void)land:(EGPiece *)p on:(EGTarget *)t;

// Speech: lines play one after another; -hush cancels any still waiting.
- (NSTimeInterval)speak:(NSArray<NSString *> *)lines after:(NSTimeInterval)t;
- (void)hush;

// Hints and the demo hand.
- (void)hideRings;
- (void)ringTargetsForKey:(int)key persistent:(BOOL)persistent;
- (void)handCarry:(EGPiece *)p to:(EGTarget *)t after:(NSTimeInterval)delay pickup:(dispatch_block_t)pickup done:(dispatch_block_t)done;
- (void)handMoveTo:(CGPoint)p after:(NSTimeInterval)delay;
- (void)handHide;
- (void)showAnswer:(EGPiece *)p to:(EGTarget *)t after:(NSTimeInterval)delay; // counts as Missed
- (NSTimeInterval)chantRow:(NSArray<EGPiece *> *)row unit:(int)unit grouped:(BOOL)grouped pointing:(BOOL)point after:(NSTimeInterval)t;
- (NSTimeInterval)tootRow:(NSArray<EGPiece *> *)row after:(NSTimeInterval)t;
@end

// Textures (EGHarborArt.m).
@interface EGHarborScene (Art)
+ (SKTexture *)hullTexture:(int)color;
+ (SKTexture *)ghostTexture;
+ (SKTexture *)shapeTexture:(int)shape;
+ (SKTexture *)dockTexture:(int)color sign:(BOOL)sign;
+ (SKTexture *)ringTexture;
+ (SKTexture *)handTexture;
+ (SKTexture *)lighthouseTexture;
+ (SKTexture *)islandTexture;
+ (SKTexture *)rowboatTexture;
+ (SKTexture *)bridgeTexture;
+ (SKTexture *)gullTexture;
+ (SKTexture *)wingTexture;
+ (SKTexture *)harborTileOfSize:(CGSize)size;
+ (SKTexture *)harborBackgroundOfSize:(CGSize)size;
@end

// Each activity: its rules, how it starts a trial, and what it says and shows.
// Every activity implements the same set of hooks, prefixed by its name.
#define EG_ACTIVITY_HOOKS(name) \
	+ (const EGVariant *)name##Variants:(int *)count; \
	- (void)name##Start; \
	- (void)name##NextTrial; \
	- (void)name##AfterDemo; \
	- (void)name##Placed:(EGPiece *)p target:(EGTarget *)t; \
	- (void)name##Wrong:(EGPiece *)p target:(EGTarget *)t; \
	- (void)name##Picked:(EGPiece *)p; \
	- (void)name##Nudge:(int)level; \
	- (void)name##AutoHint; \
	- (EGPiece *)name##AnswerPiece; \
	- (EGTarget *)name##AnswerTarget:(EGPiece *)p;

@interface EGHarborScene (Docks)
EG_ACTIVITY_HOOKS(docks)
@end
@interface EGHarborScene (Parade)
EG_ACTIVITY_HOOKS(parade)
@end
@interface EGHarborScene (Sizes)
EG_ACTIVITY_HOOKS(sizes)
@end
@interface EGHarborScene (Seagull)
EG_ACTIVITY_HOOKS(seagull)
- (void)buildSeagullWorld;
- (int)seagullChooseWord:(CGFloat)level;
- (void)flyGull:(CGPoint)to duration:(NSTimeInterval)d;
- (void)flap:(int)beats;
@end

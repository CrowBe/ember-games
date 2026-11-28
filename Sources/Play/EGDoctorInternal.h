// Ember Play Doctor internals shared by the scene (EGDoctorScene.m), its visits (EGDoctorVisit.m),
// the tools (EGDoctorTools.m) and its textures (EGDoctorArt.m). The pure-C model is EGDoctorModel.h
// and the portable drawing code is EGDoctorDraw*.h. See docs/design/doctor.md.
#import "EGDoctorScene.h"
#import "EGSkill.h"
#import "EGDoctorDrawProps.h"
#import "EGDoctorScript.h"

typedef NS_ENUM(int, DrPhase) { DrPhaseIdle, DrPhasePeek, DrPhaseEnter, DrPhaseTreat, DrPhaseLeave };

static inline unsigned DrRnd(unsigned n) { return n ? arc4random_uniform(n) : 0; }
// Voice clip names as strings: DrClipS("bump", "knee") is @"doctor_bump_knee".
static inline NSString *DrClipS(const char *kind, const char *word) {
	char b[64];
	return @(DrClip(b, sizeof b, kind, word));
}
static inline NSString *DrClipNS(const char *kind, int n) {
	char b[64];
	return @(DrClipN(b, sizeof b, kind, n));
}
// The kind of step a demo teaches ("Watch me!"), or nil for items that need none.
static inline NSString *DrDemoKey(int tool) {
	const char *k = DrDemoName(tool);
	return k ? @(k) : nil;
}

static const CGFloat kDrZPatient = 10;
static const CGFloat kDrZTool = 30;
static const CGFloat kDrZLens = 40;
static const NSTimeInterval kDrTeachAgain = 6 * 86400;

// A tool in the tray, or an item handed out in the middle of a visit (cast rolls, tweezers, warm bottle).
@interface DrToolNode : SKSpriteNode
@property (nonatomic) int tool;                // DrTool
@property (nonatomic) int variant;             // cast roll colour
@property (nonatomic) CGPoint home;
@property (nonatomic) CGFloat homeScale;
@property (nonatomic, strong) SKSpriteNode *halo;
@end

@interface EGDoctorScene () {
	@package
	BOOL _autoPlay;
	EGSkill *_skBody, *_skCount, *_skReason;

	// The room.
	SKSpriteNode *_doorLeaf, *_doorGlow, *_chart;
	NSMutableArray<SKSpriteNode *> *_stickers;     // on the chart now
	NSMutableArray<NSNumber *> *_chartAnimals;     // animal of each sticker (persisted)
	NSMutableArray<DrToolNode *> *_tray;
	NSMutableArray<DrToolNode *> *_items;          // contextual items on offer
	SKNode *_voiceQueue;                           // pending speech runs here so it can be cancelled
	DrSpeech _speech;                              // the speech queue: gaps, and what is never talked over
	NSTimeInterval _lineStart[DR_MAXLINES];        // seconds from the last -say: until each of its lines starts (-1: dropped)
	NSString *_effectChat;                         // the tool's own fun line, said only if the drop was not answered
	SKSpriteNode *_hand;

	// The patient.
	SKNode *_patient, *_rig, *_fx;
	SKSpriteNode *_body, *_head, *_face, *_paw;
	NSMutableArray<SKNode *> *_ailNodes;           // marks, spots, steam... removed when the visit ends
	NSMutableArray<SKSpriteNode *> *_plasters;
	NSMutableArray<SKSpriteNode *> *_spotNodes;
	NSMutableArray<SKSpriteNode *> *_rings;
	SKSpriteNode *_cast;
	int _mood, _baseMood;

	// The visit.
	DrVisit _visit;
	DrPhase _phase;
	int _stepIdx;
	NSInteger _gen, _stepGen;                      // stale delayed blocks see a newer value and do nothing
	int _visitNo, _lastAilment, _prevAilment, _lastAnimal;
	unsigned _seenMask;
	BOOL _busy;                                    // arrivals, leaving, celebrations: tools wait
	BOOL _demoing;
	int _visitDemos;
	NSMutableDictionary<NSString *, NSNumber *> *_taught;
	DrPt _spots[10];
	unsigned _spotMask;                            // spots already dabbed
	BOOL _braveSaid, _found, _lensOver, _dabbedThisDrag;
	NSTimeInterval _demoNarration;
	int _peekStage;                                // DrPeekStage: what the door does next while she waits

	// The step in progress. The hint ladder (EGDoctorScript.h) is the one place that knows how much help
	// has been given; idle time, wrong tools and the score all read it.
	DrRun _run;
	int _emptyDrops;
	int _partsDone;                                // bit per plaster part done
	int _counted;                                  // spoons given / spots dabbed
	CGFloat _idle;                                 // seconds since the last thing happened (negative while speech plays)
	BOOL _stepScored;
	int _stepsDone;
	int _taps;                                     // visit-level: tools used (for the first reaction)

	// Dragging.
	DrToolNode *_dragTool;
	UITouch *_dragTouch;
	BOOL _dragging;
	CGPoint _dragOffset;
	BOOL _toolBusy;                                // a tool is doing its thing
	CGPoint _lastBlob;
	NSTimeInterval _lastHum;
	SKNode *_lens;
	SKSpriteNode *_lensScreen;
	DrToolNode *_bottle;                           // the medicine bottle while it is docked
	SKSpriteNode *_spoon, *_viewBubble, *_viewLady;
	NSMutableArray<SKSpriteNode *> *_doseDots;
	SKSpriteNode *_bottleLabel;
	SKNode *_gauge;
}

// Implemented in EGDoctorScene.m.
- (void)later:(NSTimeInterval)d run:(void (^)(EGDoctorScene *s))block;
- (void)laterStep:(NSTimeInterval)d run:(void (^)(EGDoctorScene *s))block;
- (DrStep *)step;
- (CGPoint)scenePoint:(DrPt)local;
- (DrPt)localPoint:(CGPoint)scene;
- (DrToolNode *)trayTool:(int)tool;
- (NSTimeInterval)say:(const DrLines *)lines after:(NSTimeInterval)t;
- (NSTimeInterval)sayClip:(NSString *)clip after:(NSTimeInterval)t;
- (BOOL)speechBusy;
- (void)hush;
- (void)setMood:(int)mood;
- (void)flashMood:(int)mood for:(NSTimeInterval)d;
- (BOOL)patientHitAt:(CGPoint)p;
- (void)redrawChart;
- (CGPoint)chartSlot:(int)i;
- (void)saveProgress;
- (void)pop:(SKNode *)n;
@end

// Visits, hints and skills (EGDoctorVisit.m).
@interface EGDoctorScene (Visit)
- (void)startNextVisit;
- (void)knock;
- (void)peekIdle;
- (void)comeIn;
- (void)beginStep:(int)i quietIn:(NSTimeInterval)quiet;
- (void)idleTick;
- (void)idleNudge;
- (void)perform:(const DrBeat *)beat;
- (void)restartGuided;
- (void)wiggleTool:(DrToolNode *)t;
- (void)noteInteraction;
- (void)showAnswerHand;
- (void)glowTool:(DrToolNode *)t on:(BOOL)on;
- (void)ringPart:(int)part side:(int)side;
- (void)ringPoint:(DrPt)p radius:(CGFloat)r;
- (void)hideRings;
- (void)handFrom:(CGPoint)from to:(CGPoint)to times:(int)n then:(dispatch_block_t)done;
- (void)handHide;
- (BOOL)wantsDemo:(NSString *)key;
- (void)markTaught:(NSString *)key;
- (void)setBaseMoodForProgress;
- (void)maybeDemoAfter:(NSTimeInterval)dur;
- (void)finishStepCast:(int)castColor;
- (void)ringAnswer;
- (CGPoint)answerPoint;
- (CGPoint)earPoint;
@end

// What each tool does and what a drop means for the step (EGDoctorTools.m).
@interface EGDoctorScene (Tools)
- (void)buildTray;
- (void)buildLens;
- (void)dropTool:(DrToolNode *)t;
- (void)sendHome:(DrToolNode *)t;
- (void)offerItems;
- (void)clearItems;
- (void)stepBegan;
- (void)lensMovedTo:(CGPoint)p;
- (void)pourSpoon;
- (void)dabAt:(CGPoint)tip;
- (void)demoCurrentStep;
- (void)clearAilment;
- (void)setupAilment;
- (CGPoint)tipOf:(DrToolNode *)t;
- (void)pokeAt:(CGPoint)p;
- (void)countPopup:(int)n at:(CGPoint)p;
- (void)playSymptom;
@end

// Textures (EGDoctorArt.m).
@interface EGDoctorScene (Art)
+ (SKTexture *)roomTexture;
+ (SKTexture *)bedTexture;
+ (SKTexture *)doorwayTexture;
+ (SKTexture *)doorLeafTexture;
+ (SKTexture *)trayTexture;
+ (SKTexture *)chartTexture;
+ (SKTexture *)badgeTexture:(int)animal;
+ (SKTexture *)headTexture:(int)animal;
+ (SKTexture *)bodyTexture:(int)animal;
+ (SKTexture *)faceTexture:(int)animal mood:(int)mood;
+ (SKTexture *)skeletonTexture:(int)limb;
+ (SKTexture *)toolTexture:(int)tool variant:(int)variant;
+ (SKTexture *)dragTexture:(int)tool;           // what is held while dragging (plaster strip, tissue); nil = the icon
+ (SKTexture *)spoonTexture;
+ (SKTexture *)plasterTexture;
+ (SKTexture *)castTexture:(int)color;
+ (SKTexture *)lensFrameTexture;
+ (SKTexture *)spotTexture;
+ (SKTexture *)markTexture;
+ (SKTexture *)painTexture;
+ (SKTexture *)dropletTexture;
+ (SKTexture *)puffTexture;
+ (SKTexture *)ringTexture;
+ (SKTexture *)ladybirdTexture;
+ (SKTexture *)dotTexture:(BOOL)filled;
+ (SKTexture *)numeralTexture:(int)n;
+ (SKTexture *)earViewTexture;
+ (SKTexture *)mouthViewTexture;
+ (SKTexture *)handTexture;
+ (SKTexture *)doorGlowTexture;
+ (SKTexture *)pawTexture;
+ (SKTexture *)gaugeTexture;
+ (SKTexture *)tileTextureOfSize:(CGSize)size;
@end

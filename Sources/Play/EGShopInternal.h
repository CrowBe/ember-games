// Ember's Shop internals, shared by the scene (EGShopScene.m), the customer loop (EGShopFlow.m),
// the bubble and counter (EGShopCounter.m) and the art (EGShopArt.m).
#import "EGShopScene.h"
#import "EGSkill.h"
#import "EGShopModel.h"
#import "EGShopScript.h"

// Where things are (scene points, origin bottom left). The counter's far edge is y 262; the
// customer stands behind it on the right, and the shelves fill the left.
static const CGFloat kCounterEdge = 262;
static const CGPoint kCustomerFeet = {890, 232};
static const CGPoint kBubbleAt = {880, 612};
static const CGPoint kScannerAt = {590, 104};
static const CGPoint kTillAt = {905, 108};
static const CGPoint kBagAt = {742, 104};
static const CGPoint kOKAt = {955, 95};      // the till's green button
static const CGFloat kShelfTop[3] = { 504, 398, 292 }; // top of each board, where goods stand
static const CGFloat kShelfX0 = 100, kShelfPitch = 98;
static const CGFloat kCounterFront = 164, kCounterBack = 220;  // rows of goods on the counter
static const int kSlotsPerRow = 6;

typedef NS_ENUM(int, EGPhase) { EGPhaseIdle, EGPhaseArrive, EGPhaseFetch, EGPhaseScan, EGPhasePay, EGPhaseBag };

// Something that is a product: sits on a shelf, is carried by a finger, or lies on the counter.
@interface EGGood : SKSpriteNode
@property (nonatomic) int product;
@property (nonatomic) int slot;            // shelf slot of the shelf copy it came from
@property (nonatomic) BOOL onCounter, scanned, carried, overScanner;
@property (nonatomic) CGFloat shelfScale;  // scale on the shelf (small ones are smaller)
@property (nonatomic) CGFloat restScale;   // scale it is resting at, so a pop can return to it
@property (nonatomic, strong) SKSpriteNode *tick;
@end

@interface EGCoin : SKSpriteNode
@property (nonatomic) CGPoint home;
@property (nonatomic) BOOL paid;
@end

// A customer: body, a waving arm, a little personality.
@interface EGShopCustomer : SKNode
@property (nonatomic) int kind;
@property (nonatomic, strong) SKSpriteNode *body, *arm;
@end

typedef struct {
	const char *name;
	int voice;                 // EGVoiceHigh or EGVoiceLow
	int fur[3], belly[3];
	int ears;                  // 0 round, 1 pointed, 2 long, 3 none
	CGFloat cross;             // seconds to walk to the counter
	CGFloat hop, waddle;       // hop height, sway in radians
	CGFloat wave;              // arm swing in radians
	int steps;                 // footsteps on the way in
} EGCritter;
#define kCritters 8
const EGCritter *ShopCritter(int kind);

@interface EGShopScene () {
	@package
	BOOL _autoPlay;
	// Skills and the customer in progress.
	EGSkill *_skills[kShopFocuses];
	EGOrder _order;
	EGPhase _phase;
	int _focus, _variant, _critter, _served, _roundPos;
	int _focusPlan[kShopFocuses];
	CGFloat _L, _P, _autoLevel;
	BOOL _inTrial, _guided, _hinted, _answerShown;
	int _rough[kShopFocuses];   // rung of the last unguided trial that was not solo, or -1
	int _demos, _taughtNow;
	BOOL _demoing, _busy;
	NSMutableDictionary<NSString *, NSNumber *> *_taught;

	// Scene pieces.
	NSMutableArray<EGGood *> *_shelf;     // 21 shelf goods, index = product
	NSMutableArray<EGGood *> *_counter;   // goods on the counter, in slot order
	NSMutableArray<EGGood *> *_pool;
	NSMutableArray<EGCoin *> *_coins;
	NSMutableDictionary<NSValue *, SKNode *> *_drags;
	NSMutableDictionary<NSValue *, NSValue *> *_dragOffsets;
	NSMutableDictionary<NSValue *, NSValue *> *_dragStarts;
	NSArray<SKSpriteNode *> *_rings;
	SKSpriteNode *_hand, *_scanner, *_scanLine, *_tillBody, *_tray, *_display, *_displayCoin, *_bag, *_bell, *_sign, *_okButton;
	SKNode *_bubble, *_bunting;
	EGSpeech _speech;                     // everything the shop says goes through this queue
	NSArray<EGGood *> *_popGoods;         // the goods a counted run bounces, in order
	NSMutableArray<SKSpriteNode *> *_lamps, *_flags;
	NSArray<NSMutableArray<SKSpriteNode *> *> *_marks;  // bubble progress marks per line
	EGShopCustomer *_cust;
	int _scanCount, _paid, _runTotal, _shown;
	NSTimeInterval _idle;
	int _idleNudges;
	CGFloat _hintAt, _hintClock;
	BOOL _hintFired;
	int _wrongs;                           // wrong tries on the current trial
	SKNode *_lastTouched;
}

@end

// The customer loop, speech, hints and the demo hand (EGShopFlow.m).
@interface EGShopScene (Flow)
- (void)startCustomer;
- (void)handleDrop:(EGGood *)g at:(CGPoint)p;
- (void)handleCoinDrop:(EGCoin *)c at:(CGPoint)p;
- (void)tapScanner;
- (void)pressOK;
- (void)tapCustomer;
- (void)idleNudge;
- (void)autoHint;
- (BOOL)scoredPhase;
- (void)setUpSpeech;
- (void)speechPlay:(const EGUtter *)u;
- (void)tickSpeech:(CGFloat)dt;
- (BOOL)speaking;
- (NSTimeInterval)sayBurst:(const EGBurst *)b;
- (NSTimeInterval)sayClip:(NSString *)clip class:(int)cls key:(const char *)key;
- (NSTimeInterval)sayTouchedItem:(int)item;
- (NSTimeInterval)sayNumber:(int)n;
- (void)ringProducts:(NSArray<NSNumber *> *)products;
- (void)hideRings;
- (int)openLine;
@end

// Goods, counter, bubble, till (EGShopCounter.m).
@interface EGShopScene (Counter)
- (EGGood *)takeGood:(int)product;
- (void)recycleGood:(EGGood *)g;
- (void)pop:(SKNode *)n;
- (CGPoint)slotPoint:(int)i;
- (CGFloat)slotScale:(int)i;
- (void)layoutCounter:(BOOL)animated;
- (void)sendHome:(EGGood *)g;
- (void)buildBubble;
- (void)refreshBubble;
- (void)hideBubble;
- (void)showDisplay:(int)n coin:(BOOL)coin;
- (void)clearCounter;
- (void)spawnCoins:(int)n from:(CGPoint)from;
- (CGPoint)coinSpot:(int)i;
- (void)openTray:(BOOL)open;
- (SKTexture *)goodTextureFor:(int)product;
- (CGRect)tillRect;
- (CGRect)scannerRect;
@end

// Textures (EGShopArt.m).
@interface EGShopScene (Art)
+ (SKTexture *)backgroundTexture:(CGSize)size;
+ (SKTexture *)counterTexture:(CGSize)size;
+ (SKTexture *)goodTextureForItem:(int)item colour:(int)colour;
+ (SKTexture *)critterTexture:(int)kind;
+ (SKTexture *)armTexture;
+ (SKTexture *)bubbleTexture;
+ (SKTexture *)tillTexture;
+ (SKTexture *)trayTexture;
+ (SKTexture *)scannerTexture;
+ (SKTexture *)scanLineTexture;
+ (SKTexture *)coinTexture;
+ (SKTexture *)bagTexture;
+ (SKTexture *)handTexture;
+ (SKTexture *)ringTexture;
+ (SKTexture *)tickTexture;
+ (SKTexture *)okTexture;
+ (SKTexture *)signTexture;
+ (SKTexture *)flagTexture;
+ (SKTexture *)bellTexture;
+ (SKTexture *)questionTexture;
+ (SKTexture *)tagTexture;
+ (SKTexture *)numeral:(int)n lcd:(BOOL)lcd;
+ (UIColor *)swatchColour:(int)colour;
@end

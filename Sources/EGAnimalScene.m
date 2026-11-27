#import "EGAnimalScene.h"

// Animal Sounds: early literacy with animal friends. Each tree carries a letter sign and hides
// an animal whose name starts with that letter. A voice asks for a letter ("Find the letter
// C!"); tapping the right tree pops out the cow: "C! C is for cow!". Wrong taps pop out a
// happy animal that names its own letter, then the right tree glows. Higher levels add
// first-sound ("Which animal starts with D?", "What does pig start with?") and rhyme trials.
// Difficulty adapts and per-letter progress persists (see docs/design/animals.md).

typedef NS_ENUM(int, EGAnimal) {
	EGCat, EGDog, EGCow, EGPig, EGDuck, EGOwl, EGBear, EGElephant, EGFrog, EGHorse,
	EGMouse, EGPenguin, EGSheep, EGSeal, EGWhale, EGAnimalCount
};

typedef struct {
	const char *name;  // suffix of its voice lines and sfx_animals_<name>
	char letter;       // uppercase first letter
	BOOL clearStart;   // starts with the letter's usual sound (usable for first-sound trials)
	const char *rhyme; // rhyming word for rhyme trials, or NULL
} EGAnimalInfo;

static const EGAnimalInfo kAnimals[EGAnimalCount] = {
	{"cat", 'C', YES, "hat"}, {"dog", 'D', YES, NULL}, {"cow", 'C', YES, NULL},
	{"pig", 'P', YES, "wig"}, {"duck", 'D', YES, "truck"}, {"owl", 'O', NO, NULL},
	{"bear", 'B', YES, "chair"}, {"elephant", 'E', YES, NULL}, {"frog", 'F', YES, NULL},
	{"horse", 'H', YES, NULL}, {"mouse", 'M', YES, "house"}, {"penguin", 'P', YES, NULL},
	{"sheep", 'S', YES, "jeep"}, {"seal", 'S', YES, "wheel"}, {"whale", 'W', YES, "tail"},
};

// Introduction order: her name letter first, then distinct shapes; O last (owl's O isn't /o/).
static const char kLetterOrder[] = "ECDPBSMWFHO";
enum { kLetterCount = 11, kMaxSpots = 4 };
static const int kStartLetters = 4;
static const int kMaxBox = 4;

typedef NS_ENUM(int, EGMode) { EGFindLetter, EGWhichAnimal, EGStartsWith, EGRhyme, EGModeCount };

typedef struct {
	int choices;
	CGFloat hintDelay;  // seconds after the prompt before the hint; 0 = hint at once
	BOOL lookAlikes;    // allow a visually confusable distractor (E/F, P/B, ...)
	int weights[EGModeCount];
} EGLevel;

static const EGLevel kLevels[] = {
	{2, 0, NO, {1, 0, 0, 0}},
	{3, 4, NO, {1, 0, 0, 0}},
	{4, 6, YES, {1, 0, 0, 0}},
	{3, 6, YES, {1, 1, 0, 0}},
	{4, 6, YES, {1, 1, 2, 0}},
	{4, 7, YES, {2, 1, 3, 2}},
};
static const int kLevelCount = 6, kDefaultLevel = 2; // levels are 1-based
static const int kRoundTrials = 8;

static NSString *const kLevelKey = @"eg.animals.level";
static NSString *const kBoxesKey = @"eg.animals.letterBoxes";
static NSString *const kIntroducedKey = @"eg.animals.introduced";
static NSString *const kRoundsKey = @"eg.animals.rounds";

static const CGFloat kHiddenY = -10, kPeekY = 95, kPopY = 175, kTreeY = 100, kSignY = 345;
static const CGSize kAnimalSize = {170, 200};

static const char *LookAlikes(char c) {
	switch (c) {
		case 'E': return "FB"; case 'F': return "EH"; case 'C': return "O"; case 'O': return "CD";
		case 'D': return "OB"; case 'P': return "B"; case 'B': return "PD"; case 'M': return "WH";
		case 'W': return "M"; case 'H': return "M"; default: return "";
	}
}

static NSString *Line(NSString *kind, EGAnimal a) {
	return [NSString stringWithFormat:@"animals_%@_%s", kind, kAnimals[a].name];
}

static NSString *LetterLine(NSString *kind, char c) {
	return [NSString stringWithFormat:@"animals_%@_%c", kind, c];
}

static NSString *LetterKey(char c) { return [NSString stringWithFormat:@"%c", c]; }

static BOOL HasClearAnimal(char c) {
	for (int a = 0; a < EGAnimalCount; a++)
		if (kAnimals[a].letter == c && kAnimals[a].clearStart) return YES;
	return NO;
}

static EGAnimal RandomAnimalFor(char c, BOOL clearOnly, int avoid) {
	EGAnimal list[EGAnimalCount];
	int n = 0;
	for (int pass = 0; pass < 2 && n == 0; pass++)
		for (int a = 0; a < EGAnimalCount; a++)
			if (kAnimals[a].letter == c && (!clearOnly || kAnimals[a].clearStart) && (pass == 1 || a != avoid))
				list[n++] = (EGAnimal)a;
	return n ? list[arc4random_uniform(n)] : EGCat;
}

static int WeightedPick(const double *w, int n) {
	double total = 0;
	for (int i = 0; i < n; i++) total += w[i];
	if (total <= 0) return -1;
	double r = EGRand(0, 1) * total;
	for (int i = 0; i < n; i++) {
		if (r < w[i]) return i;
		r -= w[i];
	}
	for (int i = n - 1; i >= 0; i--) if (w[i] > 0) return i;
	return -1;
}

static void Shuffle(int *v, int n) {
	for (int i = n - 1; i > 0; i--) {
		int j = arc4random_uniform(i + 1), t = v[i];
		v[i] = v[j];
		v[j] = t;
	}
}

// Length of a bundled vo_<name>.wav, parsed from its RIFF header (cached), so voice lines can
// be chained without cutting each other off.
static NSTimeInterval VoiceDuration(NSString *name) {
	static NSMutableDictionary<NSString *, NSNumber *> *cache;
	if (!cache) cache = [NSMutableDictionary new];
	NSNumber *n = cache[name];
	if (n) return n.doubleValue;
	NSTimeInterval d = 1.2;
	NSString *path = [[NSBundle mainBundle].resourcePath stringByAppendingFormat:@"/Sounds/vo_%@.wav", name];
	NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:path];
	NSData *head = [fh readDataOfLength:4096];
	[fh closeFile];
	const uint8_t *b = head.bytes;
	NSUInteger len = head.length, off = 12;
	uint32_t byteRate = 0;
	if (len >= 12 && memcmp(b, "RIFF", 4) == 0) {
		while (off + 8 <= len) {
			uint32_t size = b[off + 4] | b[off + 5] << 8 | b[off + 6] << 16 | (uint32_t)b[off + 7] << 24;
			if (memcmp(b + off, "fmt ", 4) == 0 && off + 20 <= len) {
				byteRate = b[off + 16] | b[off + 17] << 8 | b[off + 18] << 16 | (uint32_t)b[off + 19] << 24;
			} else if (memcmp(b + off, "data", 4) == 0) {
				if (byteRate) d = (double)size / byteRate;
				break;
			}
			off += 8 + size + (size & 1);
		}
	}
	cache[name] = @(d);
	return d;
}

typedef NS_ENUM(int, EGSpotState) { EGHidden, EGPeeking, EGPopped };

@interface EGSpot : NSObject
@property (nonatomic, strong) SKSpriteNode *tree, *sign, *glyph, *animal, *bush, *glow;
@property (nonatomic) EGAnimal kind;
@property (nonatomic) char letter; // 0 = no sign
@property (nonatomic) EGSpotState state;
@property (nonatomic) BOOL active;
@end
@implementation EGSpot
@end

static int sAutoLevelCursor; // autoplay cycles levels across visits

@implementation EGAnimalScene {
	NSMutableArray<EGSpot *> *_spots;
	int _activeCount;
	CGFloat _spacing;
	SKSpriteNode *_sky, *_skyGlyph, *_skyAnimal;

	// Progress (persisted).
	int _level, _introduced, _rounds;
	NSMutableDictionary<NSString *, NSNumber *> *_boxes;
	// Recent outcomes at this level: 1 unaided success, 0 helped, -1 had a wrong tap.
	NSMutableArray<NSNumber *> *_history;
	BOOL _announceUp;

	// Current trial.
	EGMode _mode;
	int _target;           // spot index of the right answer
	char _targetLetter;    // 0 for rhyme trials
	EGAnimal _targetAnimal;
	char _lastLetter;
	EGAnimal _lastRhyme;
	BOOL _newLetter, _accepting, _hinted, _wrong, _wrongLock, _celebrating;
	int _wrongTaps, _reprompts, _trial, _roundLen;
	CGFloat _hintDelay, _sincePrompt, _idle;

	BOOL _autoMode, _autoWrongDone;
	// The trial being set up (signs/animals appear after the previous ones fold away).
	char _letters[kMaxSpots];
	EGAnimal _kinds[kMaxSpots];
	int _count;
}

+ (NSString *)menuVoice { return @"menu_animals"; }

#pragma mark - Art

+ (void)drawAnimal:(EGAnimal)a in:(CGRect)r {
	CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
	CGFloat cx = x + w / 2, headR = w * 0.41, headY = y + h * 0.4;
	UIColor *fur, *belly;
	switch (a) {
		case EGCat: fur = EGRGB(255, 165, 70); belly = EGRGB(255, 225, 180); break;
		case EGDog: fur = EGRGB(175, 120, 75); belly = EGRGB(235, 205, 165); break;
		case EGCow: fur = EGRGB(250, 250, 250); belly = EGRGB(255, 190, 200); break;
		case EGPig: fur = EGRGB(255, 175, 195); belly = EGRGB(255, 140, 170); break;
		case EGDuck: fur = EGRGB(255, 225, 60); belly = EGRGB(255, 240, 150); break;
		case EGBear: fur = EGRGB(160, 105, 65); belly = EGRGB(230, 195, 150); break;
		case EGElephant: fur = EGRGB(170, 180, 210); belly = EGRGB(205, 212, 232); break;
		case EGFrog: fur = EGRGB(110, 200, 80); belly = EGRGB(205, 240, 150); break;
		case EGHorse: fur = EGRGB(200, 130, 75); belly = EGRGB(240, 205, 165); break;
		case EGMouse: fur = EGRGB(185, 185, 200); belly = EGRGB(232, 232, 242); break;
		case EGPenguin: fur = EGRGB(50, 58, 82); belly = EGRGB(255, 255, 255); break;
		case EGSheep: fur = EGRGB(252, 250, 242); belly = EGRGB(255, 255, 255); break;
		case EGSeal: fur = EGRGB(150, 162, 182); belly = EGRGB(212, 218, 232); break;
		case EGWhale: fur = EGRGB(80, 145, 225); belly = EGRGB(190, 222, 252); break;
		default: fur = EGRGB(150, 105, 70); belly = EGRGB(230, 200, 160); break;
	}
	// Body + belly.
	[EGArt fillEllipse:CGRectMake(cx - w * 0.36, y + h * 0.66, w * 0.72, h * 0.34) color:fur];
	if (a == EGSheep)
		for (int i = 0; i < 5; i++)
			[EGArt fillEllipse:CGRectMake(cx - w * 0.4 + i * w * 0.16, y + h * 0.64 + (i % 2) * 8, w * 0.2, w * 0.2) color:fur];
	if (a == EGSeal)
		for (int s = -1; s <= 1; s += 2)
			[EGArt fillEllipse:CGRectMake(cx + s * w * 0.33 - 16, y + h * 0.72, 32, 48) color:EGRGB(125, 138, 160)];
	[EGArt fillEllipse:CGRectMake(cx - w * 0.2, y + h * 0.72, w * 0.4, h * 0.26) color:belly];
	if (a == EGPenguin)
		for (int s = -1; s <= 1; s += 2)
			[EGArt fillEllipse:CGRectMake(cx + s * 24 - 18, y + h - 14, 36, 14) color:EGRGB(255, 150, 40)];

	// Ears and things behind the head.
	[fur setFill];
	switch (a) {
		case EGCat: case EGPig: case EGOwl:
			for (int s = -1; s <= 1; s += 2) {
				UIBezierPath *ear = [UIBezierPath bezierPath];
				[ear moveToPoint:CGPointMake(cx + s * headR * 0.85, headY - headR * 0.2)];
				[ear addLineToPoint:CGPointMake(cx + s * headR * 0.8, headY - headR * 1.25)];
				[ear addLineToPoint:CGPointMake(cx + s * headR * 0.15, headY - headR * 0.8)];
				[ear closePath];
				[ear fill];
			}
			break;
		case EGHorse:
			for (int s = -1; s <= 1; s += 2) {
				UIBezierPath *ear = [UIBezierPath bezierPath];
				[ear moveToPoint:CGPointMake(cx + s * headR * 0.7, headY - headR * 0.55)];
				[ear addLineToPoint:CGPointMake(cx + s * headR * 0.62, headY - headR * 1.25)];
				[ear addLineToPoint:CGPointMake(cx + s * headR * 0.28, headY - headR * 0.82)];
				[ear closePath];
				[ear fill];
			}
			break;
		case EGDog:
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.95 - headR * 0.3, headY - headR * 0.6, headR * 0.6, headR * 1.3) color:EGRGB(120, 80, 50)];
			break;
		case EGCow:
			[EGRGB(240, 220, 170) setFill];
			for (int s = -1; s <= 1; s += 2) {
				UIBezierPath *horn = [UIBezierPath bezierPath];
				[horn moveToPoint:CGPointMake(cx + s * headR * 0.35, headY - headR * 0.8)];
				[horn addQuadCurveToPoint:CGPointMake(cx + s * headR * 0.85, headY - headR * 1.3) controlPoint:CGPointMake(cx + s * headR * 0.8, headY - headR * 0.9)];
				[horn addLineToPoint:CGPointMake(cx + s * headR * 0.6, headY - headR * 0.7)];
				[horn closePath];
				[horn fill];
			}
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 1.05 - headR * 0.3, headY - headR * 0.45, headR * 0.6, headR * 0.35) color:fur];
			break;
		case EGBear:
			for (int s = -1; s <= 1; s += 2) {
				CGPoint e = CGPointMake(cx + s * headR * 0.72, headY - headR * 0.78);
				CGFloat er = headR * 0.32;
				[EGArt fillEllipse:CGRectMake(e.x - er, e.y - er, er * 2, er * 2) color:fur];
				[EGArt fillEllipse:CGRectMake(e.x - er * 0.55, e.y - er * 0.55, er * 1.1, er * 1.1) color:EGRGB(225, 165, 135)];
			}
			break;
		case EGMouse:
			for (int s = -1; s <= 1; s += 2) {
				CGPoint e = CGPointMake(cx + s * headR * 0.82, headY - headR * 0.72);
				CGFloat er = headR * 0.5;
				[EGArt fillEllipse:CGRectMake(e.x - er, e.y - er, er * 2, er * 2) color:fur];
				[EGArt fillEllipse:CGRectMake(e.x - er * 0.62, e.y - er * 0.62, er * 1.24, er * 1.24) color:EGRGB(255, 175, 195)];
			}
			break;
		case EGElephant:
			for (int s = -1; s <= 1; s += 2) {
				CGRect ear = CGRectMake(cx + s * headR * 0.75 - headR * 0.47, headY - headR * 0.65, headR * 0.94, headR * 1.3);
				[EGArt fillEllipse:ear color:EGRGB(150, 160, 195)];
				[EGArt fillEllipse:CGRectInset(ear, headR * 0.15, headR * 0.18) color:EGRGB(238, 182, 198)];
			}
			break;
		case EGFrog:
			for (int s = -1; s <= 1; s += 2) {
				CGFloat er = headR * 0.38;
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.48 - er, headY - headR * 0.72 - er, er * 2, er * 2) color:fur];
			}
			break;
		case EGSheep:
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.9 - headR * 0.3, headY - headR * 0.25, headR * 0.6, headR * 0.32) color:EGRGB(225, 190, 165)];
			break;
		default: break;
	}

	// Head.
	if (a == EGSheep) {
		for (int k = 0; k < 9; k++) {
			CGFloat ang = M_PI * (0.95 + k * 1.1 / 8.0); // arc over the top of the head
			CGFloat pr = headR * 0.38;
			CGPoint c = CGPointMake(cx + cos(ang) * headR * 0.78, headY + sin(ang) * headR * 0.78);
			[EGArt fillEllipse:CGRectMake(c.x - pr, c.y - pr, pr * 2, pr * 2) color:fur];
		}
		[EGArt fillEllipse:CGRectMake(cx - headR * 0.7, headY - headR * 0.55, headR * 1.4, headR * 1.5) color:EGRGB(245, 218, 195)];
		[EGArt fillEllipse:CGRectMake(cx - headR * 0.45, headY - headR * 0.95, headR * 0.9, headR * 0.6) color:fur]; // fringe
	} else {
		[EGArt fillEllipse:CGRectMake(cx - headR, headY - headR, headR * 2, headR * 2) color:fur];
	}
	switch (a) {
		case EGCow:
			[EGArt fillEllipse:CGRectMake(cx - headR * 0.9, headY - headR * 0.7, headR * 0.6, headR * 0.5) color:EGRGB(50, 45, 50)];
			[EGArt fillEllipse:CGRectMake(cx + headR * 0.45, headY - headR * 0.3, headR * 0.4, headR * 0.45) color:EGRGB(50, 45, 50)];
			break;
		case EGOwl:
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.4 - headR * 0.4, headY - headR * 0.55, headR * 0.8, headR * 0.8) color:EGRGB(250, 240, 220)];
			break;
		case EGPenguin:
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.36 - headR * 0.42, headY - headR * 0.6, headR * 0.84, headR * 1.1) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - headR * 0.62, headY - headR * 0.05, headR * 1.24, headR * 0.92) color:belly];
			break;
		case EGHorse:
			for (int i = 0; i < 3; i++)
				[EGArt fillEllipse:CGRectMake(cx - 30 + i * 18, headY - headR - 8, 24, 36) color:EGRGB(115, 70, 40)];
			break;
		case EGWhale:
			[EGArt fillEllipse:CGRectMake(cx - headR * 0.82, headY + headR * 0.12, headR * 1.64, headR * 0.86) color:belly];
			for (int i = -1; i <= 1; i++) // spout
				[EGArt fillEllipse:CGRectMake(cx + i * 16 - 6, 2 + abs(i) * 6, 12, 18) color:EGRGB(150, 210, 255)];
			break;
		case EGElephant: case EGFrog: case EGSeal: case EGBear: case EGMouse:
			break;
		default: break;
	}

	// Eyes (frogs keep theirs up in the bumps).
	if (a == EGFrog) {
		for (int s = -1; s <= 1; s += 2) {
			CGFloat er = headR * 0.25;
			[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.48 - er, headY - headR * 0.72 - er, er * 2, er * 2) color:[UIColor whiteColor]];
		}
		[EGArt drawEyesAt:CGPointMake(cx, headY - headR * 0.7) spacing:headR * 0.96 radius:headR * 0.14];
	} else {
		[EGArt drawEyesAt:CGPointMake(cx, headY - headR * 0.15) spacing:headR * 0.8 radius:headR * 0.13];
	}
	// Cheeks.
	for (int s = -1; s <= 1; s += 2)
		[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.62 - headR * 0.14, headY + headR * 0.15, headR * 0.28, headR * 0.18) color:[UIColor colorWithRed:1 green:0.45 blue:0.55 alpha:0.45]];

	// Muzzle / beak / snout.
	CGFloat my = headY + headR * 0.35;
	switch (a) {
		case EGCat: case EGMouse: {
			[EGRGB(255, 120, 150) setFill];
			if (a == EGCat) {
				UIBezierPath *n = [UIBezierPath bezierPath];
				[n moveToPoint:CGPointMake(cx - 8, my - 10)];
				[n addLineToPoint:CGPointMake(cx + 8, my - 10)];
				[n addLineToPoint:CGPointMake(cx, my)];
				[n closePath];
				[n fill];
			} else {
				[EGArt fillEllipse:CGRectMake(cx - 9, my - 12, 18, 14) color:EGRGB(255, 120, 150)];
			}
			[EGArt drawSmileAt:CGPointMake(cx, my + 2) width:26];
			UIBezierPath *wh = [UIBezierPath bezierPath];
			for (int s = -1; s <= 1; s += 2) for (int k = -1; k <= 1; k++) {
				[wh moveToPoint:CGPointMake(cx + s * 18, my - 2 + k * 6)];
				[wh addLineToPoint:CGPointMake(cx + s * 52, my - 6 + k * 10)];
			}
			wh.lineWidth = 2;
			[EGRGB(90, 60, 40) setStroke];
			[wh stroke];
			break;
		}
		case EGDog:
			[EGArt fillEllipse:CGRectMake(cx - 30, my - 18, 60, 42) color:EGRGB(235, 205, 165)];
			[EGArt fillEllipse:CGRectMake(cx - 12, my - 16, 24, 16) color:EGRGB(40, 30, 30)];
			[EGArt fillEllipse:CGRectMake(cx - 8, my + 10, 16, 18) color:EGRGB(255, 110, 130)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 4) width:30];
			break;
		case EGCow:
			[EGArt fillEllipse:CGRectMake(cx - 40, my - 18, 80, 48) color:EGRGB(255, 190, 200)];
			[EGArt fillEllipse:CGRectMake(cx - 20, my - 6, 10, 12) color:EGRGB(180, 90, 110)];
			[EGArt fillEllipse:CGRectMake(cx + 10, my - 6, 10, 12) color:EGRGB(180, 90, 110)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 14) width:26];
			break;
		case EGPig:
			[EGArt fillEllipse:CGRectMake(cx - 28, my - 20, 56, 38) color:EGRGB(255, 140, 170)];
			[EGArt fillEllipse:CGRectMake(cx - 15, my - 8, 10, 14) color:EGRGB(190, 80, 110)];
			[EGArt fillEllipse:CGRectMake(cx + 5, my - 8, 10, 14) color:EGRGB(190, 80, 110)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 24) width:26];
			break;
		case EGDuck:
			[EGArt fillEllipse:CGRectMake(cx - 36, my - 16, 72, 26) color:EGRGB(255, 140, 30)];
			[EGArt fillEllipse:CGRectMake(cx - 30, my, 60, 20) color:EGRGB(235, 115, 20)];
			[EGArt fillEllipse:CGRectMake(cx - 8, headY - headR - 14, 16, 30) color:fur]; // tuft
			break;
		case EGBear:
			[EGArt fillEllipse:CGRectMake(cx - 30, my - 20, 60, 44) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - 11, my - 16, 22, 14) color:EGRGB(45, 30, 30)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 6) width:24];
			break;
		case EGHorse:
			[EGArt fillEllipse:CGRectMake(cx - 38, my - 22, 76, 56) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - 22, my - 8, 10, 12) color:EGRGB(120, 70, 50)];
			[EGArt fillEllipse:CGRectMake(cx + 12, my - 8, 10, 12) color:EGRGB(120, 70, 50)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 18) width:28];
			break;
		case EGElephant: {
			[EGArt drawSmileAt:CGPointMake(cx - 26, my + 4) width:18];
			UIBezierPath *trunk = [UIBezierPath bezierPath];
			[trunk moveToPoint:CGPointMake(cx, my - 22)];
			[trunk addCurveToPoint:CGPointMake(cx + 30, my + 40) controlPoint1:CGPointMake(cx - 4, my + 22) controlPoint2:CGPointMake(cx + 6, my + 46)];
			[trunk addQuadCurveToPoint:CGPointMake(cx + 36, my + 22) controlPoint:CGPointMake(cx + 44, my + 34)];
			trunk.lineWidth = 22;
			trunk.lineCapStyle = kCGLineCapRound;
			[EGRGB(150, 160, 195) setStroke];
			[trunk stroke];
			break;
		}
		case EGFrog:
			[EGArt drawSmileAt:CGPointMake(cx, my - 8) width:headR * 1.15];
			break;
		case EGPenguin: {
			[EGRGB(255, 165, 40) setFill];
			UIBezierPath *b = [UIBezierPath bezierPath];
			[b moveToPoint:CGPointMake(cx - 14, my - 14)];
			[b addLineToPoint:CGPointMake(cx + 14, my - 14)];
			[b addLineToPoint:CGPointMake(cx, my + 8)];
			[b closePath];
			[b fill];
			break;
		}
		case EGSheep:
			[EGArt fillEllipse:CGRectMake(cx - 9, my - 10, 18, 11) color:EGRGB(200, 110, 120)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 4) width:22];
			break;
		case EGSeal: {
			[EGArt fillEllipse:CGRectMake(cx - 27, my - 14, 28, 24) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - 1, my - 14, 28, 24) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - 11, my - 22, 22, 14) color:EGRGB(40, 35, 45)];
			UIBezierPath *wh = [UIBezierPath bezierPath];
			for (int s = -1; s <= 1; s += 2) for (int k = -1; k <= 1; k++) {
				[wh moveToPoint:CGPointMake(cx + s * 20, my - 2 + k * 5)];
				[wh addLineToPoint:CGPointMake(cx + s * 50, my - 4 + k * 9)];
			}
			wh.lineWidth = 2;
			[EGRGB(70, 70, 90) setStroke];
			[wh stroke];
			[EGArt drawSmileAt:CGPointMake(cx, my + 12) width:20];
			break;
		}
		case EGWhale:
			[EGArt drawSmileAt:CGPointMake(cx, my + 6) width:headR * 1.0];
			break;
		default: { // owl
			[EGRGB(255, 170, 40) setFill];
			UIBezierPath *b = [UIBezierPath bezierPath];
			[b moveToPoint:CGPointMake(cx - 10, my - 16)];
			[b addLineToPoint:CGPointMake(cx + 10, my - 16)];
			[b addLineToPoint:CGPointMake(cx, my + 6)];
			[b closePath];
			[b fill];
			break;
		}
	}
}

+ (SKTexture *)animalTexture:(EGAnimal)a {
	return [EGArt textureNamed:[NSString stringWithFormat:@"animal_%d", a] size:kAnimalSize draw:^(CGContextRef ctx, CGSize s) {
		[self drawAnimal:a in:CGRectMake(0, 10, s.width, s.height - 10)];
	}];
}

+ (void)drawTreeIn:(CGRect)r {
	CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
	[EGRGB(140, 90, 55) setFill];
	[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + w * 0.42, y + h * 0.45, w * 0.16, h * 0.55) cornerRadius:10] fill];
	UIColor *leaf = EGRGB(60, 170, 80), *leafLight = EGRGB(95, 200, 100);
	[EGArt fillEllipse:CGRectMake(x, y + h * 0.18, w * 0.6, h * 0.36) color:leaf];
	[EGArt fillEllipse:CGRectMake(x + w * 0.4, y + h * 0.16, w * 0.6, h * 0.38) color:leaf];
	[EGArt fillEllipse:CGRectMake(x + w * 0.15, y, w * 0.7, h * 0.4) color:leafLight];
	for (int i = 0; i < 5; i++)
		[EGArt fillEllipse:CGRectMake(x + w * (0.15 + 0.15 * i), y + h * (0.12 + 0.07 * (i % 3)), w * 0.1, w * 0.1) color:EGRGB(240, 70, 70)];
}

// Uppercase letter in a rounded, child-friendly face, centered on its cap height.
+ (void)drawLetter:(char)c center:(CGPoint)p size:(CGFloat)pt {
	UIFont *f = [UIFont fontWithName:@"ArialRoundedMTBold" size:pt] ?: [UIFont boldSystemFontOfSize:pt];
	NSString *str = LetterKey(c);
	NSDictionary *attrs = @{ NSFontAttributeName: f, NSForegroundColorAttributeName: EGRGB(45, 55, 110) };
	CGSize ts = [str sizeWithAttributes:attrs];
	[str drawAtPoint:CGPointMake(p.x - ts.width / 2, p.y + f.capHeight / 2 - f.ascender) withAttributes:attrs];
}

+ (void)drawSignIn:(CGRect)r {
	[EGArt fillEllipse:CGRectOffset(r, 0, 4) color:[UIColor colorWithWhite:0 alpha:0.2]];
	[EGArt fillEllipse:r color:EGRGB(165, 110, 65)];
	[EGArt fillEllipse:CGRectInset(r, r.size.width * 0.08, r.size.width * 0.08) color:EGRGB(255, 249, 228)];
}

+ (SKTexture *)glyphTexture:(char)c {
	return [EGArt textureNamed:[NSString stringWithFormat:@"animals_glyph_%c", c] size:CGSizeMake(120, 120) draw:^(CGContextRef ctx, CGSize s) {
		[self drawLetter:c center:CGPointMake(s.width / 2, s.height / 2) size:100];
	}];
}

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_animals" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(150, 215, 255) bottom:EGRGB(220, 245, 255)];
		[EGArt fillEllipse:CGRectMake(-60, s.height - 80, s.width + 120, 180) color:EGRGB(110, 200, 90)];
		[self drawTreeIn:CGRectMake(220, 20, 170, 240)];
		[self drawSignIn:CGRectMake(260, 50, 90, 90)];
		[self drawLetter:'C' center:CGPointMake(305, 95) size:62];
		[self drawAnimal:EGCat in:CGRectMake(60, 60, 150, 176)];
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

- (SKTexture *)background {
	return [EGArt backgroundNamed:@"animal_bg" size:self.size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(120, 200, 255) bottom:EGRGB(215, 240, 255)];
		[EGArt fillEllipse:CGRectMake(870, 30, 110, 110) color:EGRGB(255, 220, 80)];
		for (int i = 0; i < 3; i++) {
			CGFloat cx = 300 + i * 230, cy = 80 + (i % 2) * 35;
			[EGArt fillEllipse:CGRectMake(cx - 60, cy - 20, 120, 50) color:[UIColor whiteColor]];
			[EGArt fillEllipse:CGRectMake(cx - 30, cy - 45, 70, 60) color:[UIColor whiteColor]];
		}
		[EGArt fillEllipse:CGRectMake(-200, 330, 800, 500) color:EGRGB(140, 215, 110)];
		[EGArt fillEllipse:CGRectMake(450, 360, 900, 500) color:EGRGB(120, 205, 100)];
		[EGRGB(95, 185, 80) setFill];
		UIRectFill(CGRectMake(0, 560, s.width, s.height - 560));
		srand48(4);
		for (int i = 0; i < 30; i++) {
			CGPoint c = CGPointMake(drand48() * s.width, 480 + drand48() * 270);
			UIColor *pc = @[ EGRGB(255, 255, 255), EGRGB(255, 210, 60), EGRGB(255, 130, 180) ][i % 3];
			[pc setFill];
			for (int k = 0; k < 5; k++) {
				CGFloat ang = k * 2 * M_PI / 5;
				[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x + cos(ang) * 6 - 4, c.y + sin(ang) * 6 - 4, 8, 8)] fill];
			}
			[EGArt fillEllipse:CGRectMake(c.x - 3, c.y - 3, 6, 6) color:EGRGB(255, 180, 40)];
		}
	}];
}

- (SKTexture *)bushTexture {
	return [EGArt textureNamed:@"bush" size:CGSizeMake(290, 215) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *dark = EGRGB(45, 150, 70), *light = EGRGB(80, 185, 85);
		[EGArt fillEllipse:CGRectMake(0, 60, 150, 155) color:dark];
		[EGArt fillEllipse:CGRectMake(140, 60, 150, 155) color:dark];
		[EGArt fillEllipse:CGRectMake(55, 15, 180, 180) color:light];
		[EGArt fillEllipse:CGRectMake(10, 130, 270, 85) color:dark];
		for (int i = 0; i < 4; i++) [EGArt fillEllipse:CGRectMake(60 + i * 45, 50 + (i % 2) * 40, 18, 18) color:EGRGB(255, 120, 170)];
	}];
}

- (SKTexture *)signTexture {
	return [EGArt textureNamed:@"animals_sign" size:CGSizeMake(150, 154) draw:^(CGContextRef ctx, CGSize s) {
		[EGAnimalScene drawSignIn:CGRectMake(3, 0, 144, 144)];
	}];
}

- (SKTexture *)glowTexture {
	return [EGArt textureNamed:@"animals_glow" size:CGSizeMake(240, 240) draw:^(CGContextRef ctx, CGSize s) {
		for (int i = 0; i < 12; i++) {
			CGFloat r = 120 - i * 6;
			[EGArt fillEllipse:CGRectMake(120 - r, 120 - r, r * 2, r * 2) color:[UIColor colorWithRed:1 green:0.93 blue:0.45 alpha:0.09]];
		}
	}];
}

- (SKTexture *)skyCardTexture {
	return [EGArt textureNamed:@"animals_sky" size:CGSizeMake(250, 210) draw:^(CGContextRef ctx, CGSize s) {
		[[UIColor colorWithRed:0.2 green:0.35 blue:0.6 alpha:0.18] setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 12, 238, 194) cornerRadius:40] fill];
		[[UIColor whiteColor] setFill];
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 4, 238, 194) cornerRadius:40];
		[card fill];
		[EGRGB(255, 210, 80) setStroke];
		card.lineWidth = 7;
		[card stroke];
	}];
}

#pragma mark - Progress

- (EGLevel)levelInfo { return kLevels[_level - 1]; }

- (void)loadProgress {
	NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
	_level = (int)[d integerForKey:kLevelKey];
	if (_level < 1 || _level > kLevelCount) _level = kDefaultLevel;
	_introduced = (int)[d integerForKey:kIntroducedKey];
	_rounds = (int)[d integerForKey:kRoundsKey];
	_boxes = [[d dictionaryForKey:kBoxesKey] mutableCopy] ?: [NSMutableDictionary new];
	if (_introduced < kStartLetters || _introduced > kLetterCount) {
		_introduced = kStartLetters;
		// The starting letters aren't "new": she's begun to know some letters already.
		for (int i = 0; i < kStartLetters; i++)
			if (!_boxes[LetterKey(kLetterOrder[i])]) _boxes[LetterKey(kLetterOrder[i])] = @1;
	}
	if (_autoMode) { // never touch Ember's progress; start fresh and cycle levels
		_boxes = [NSMutableDictionary new];
		for (int i = 0; i < kStartLetters; i++) _boxes[LetterKey(kLetterOrder[i])] = @1;
		_introduced = kStartLetters;
	}
}

- (void)saveProgress {
	if (_autoMode) return;
	NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
	[d setInteger:_level forKey:kLevelKey];
	[d setInteger:_introduced forKey:kIntroducedKey];
	[d setInteger:_rounds forKey:kRoundsKey];
	[d setObject:[_boxes copy] forKey:kBoxesKey];
}

- (int)boxFor:(char)c { return [_boxes[LetterKey(c)] intValue]; }

// Bring in the next letter once most active letters are solid.
- (BOOL)maybeIntroduceLetter {
	if (_introduced >= kLetterCount) return NO;
	int solid = 0;
	for (int i = 0; i < _introduced; i++) if ([self boxFor:kLetterOrder[i]] >= 2) solid++;
	if (solid * 4 < _introduced * 3) return NO;
	_introduced++;
	return YES;
}

- (char)pickLetterNeedingClearAnimal:(BOOL)clear {
	double w[kLetterCount];
	for (int i = 0; i < _introduced; i++) {
		char c = kLetterOrder[i];
		w[i] = (clear && !HasClearAnimal(c)) ? 0 : 1 + 2 * (kMaxBox - [self boxFor:c]);
		if (c == _lastLetter) w[i] *= 0.1;
		if (c == 'E') w[i] *= 1.5; // her name letter
	}
	int i = WeightedPick(w, _introduced);
	return i < 0 ? 'E' : kLetterOrder[i];
}

- (void)recordOutcome:(int)o {
	if (_targetLetter) {
		NSString *k = LetterKey(_targetLetter);
		int box = [_boxes[k] intValue];
		if (o > 0) box = MIN(kMaxBox, box + 1);
		else if (o < 0) box = MAX(0, box - 2);
		_boxes[k] = @(box);
	}
	[_history addObject:@(o)];
	int n = (int)_history.count, wins = 0, struggles = 0;
	for (int i = MAX(0, n - 5); i < n; i++) wins += [_history[i] intValue] > 0;
	for (int i = MAX(0, n - 3); i < n; i++) struggles += [_history[i] intValue] < 0;
	if (wins >= 4 && _level < kLevelCount) {
		_level++;
		_announceUp = YES;
		[_history removeAllObjects];
	} else if (struggles >= 2 && _level > 1) {
		_level--;
		[_history removeAllObjects];
	}
	[self saveProgress];
}

#pragma mark - Scene

- (void)buildScene {
	_autoMode = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	[self loadProgress];
	_history = [NSMutableArray array];
	_roundLen = _autoMode ? 3 : kRoundTrials;
	_lastRhyme = EGAnimalCount;
	[self setBackground:[self background]];
	SKTexture *treeTex = [EGArt textureNamed:@"tree" size:CGSizeMake(250, 430) draw:^(CGContextRef ctx, CGSize s) {
		[EGAnimalScene drawTreeIn:CGRectMake(0, 0, s.width, s.height)];
	}];
	_spots = [NSMutableArray array];
	for (int i = 0; i < kMaxSpots; i++) {
		EGSpot *spot = [EGSpot new];
		spot.kind = (EGAnimal)i;
		spot.tree = [SKSpriteNode spriteNodeWithTexture:treeTex];
		spot.tree.anchorPoint = CGPointMake(0.5, 0);
		spot.tree.zPosition = 1;
		spot.sign = [SKSpriteNode spriteNodeWithTexture:[self signTexture]];
		spot.sign.position = CGPointMake(0, kSignY);
		spot.sign.zPosition = 0.2;
		spot.sign.xScale = spot.sign.yScale = 0; // folded until the first trial
		spot.glyph = [SKSpriteNode spriteNodeWithTexture:[EGAnimalScene glyphTexture:'E']];
		spot.glyph.position = CGPointMake(0, 5);
		spot.glyph.zPosition = 0.1;
		[spot.sign addChild:spot.glyph];
		[spot.tree addChild:spot.sign];
		spot.glow = [SKSpriteNode spriteNodeWithTexture:[self glowTexture]];
		spot.glow.zPosition = 1.1;
		spot.glow.hidden = YES;
		spot.animal = [SKSpriteNode spriteNodeWithTexture:[EGAnimalScene animalTexture:spot.kind]];
		spot.animal.anchorPoint = CGPointMake(0.5, 0);
		spot.animal.zPosition = 2;
		spot.bush = [SKSpriteNode spriteNodeWithTexture:[self bushTexture]];
		spot.bush.anchorPoint = CGPointMake(0.5, 0);
		spot.bush.zPosition = 3;
		for (SKNode *n in @[ spot.tree, spot.animal, spot.bush ]) n.hidden = YES;
		[self addChild:spot.tree];
		[self addChild:spot.glow];
		[self addChild:spot.animal];
		[self addChild:spot.bush];
		[_spots addObject:spot];
	}
	_sky = [SKSpriteNode spriteNodeWithTexture:[self skyCardTexture]];
	_sky.position = CGPointMake(512, 640);
	_sky.zPosition = 5;
	_sky.hidden = YES;
	_skyGlyph = [SKSpriteNode spriteNodeWithTexture:[EGAnimalScene glyphTexture:'E']];
	_skyGlyph.position = CGPointMake(0, 6);
	_skyGlyph.zPosition = 0.1;
	_skyGlyph.xScale = _skyGlyph.yScale = 1.35;
	_skyAnimal = [SKSpriteNode spriteNodeWithTexture:[EGAnimalScene animalTexture:EGCow]];
	_skyAnimal.position = CGPointMake(0, 6);
	_skyAnimal.zPosition = 0.1;
	_skyAnimal.xScale = _skyAnimal.yScale = 0.85;
	[_sky addChild:_skyGlyph];
	[_sky addChild:_skyAnimal];
	[self addChild:_sky];

	[self arrangeSpots:[self levelInfo].choices];
	__weak EGAnimalScene *ws = self;
	NSTimeInterval d = [self speak:@[ @"animals_intro" ] after:0.5];
	[self flow:d run:^{ [ws startTrial]; }];
}

- (void)willMoveFromView:(SKView *)view {
	[self saveProgress];
	[super willMoveFromView:view];
}

// Chain voice lines one after another; a new call replaces any lines still queued.
- (NSTimeInterval)speak:(NSArray<NSString *> *)lines after:(NSTimeInterval)delay {
	NSMutableArray *steps = [NSMutableArray array];
	NSTimeInterval t = delay;
	if (delay > 0) [steps addObject:[SKAction waitForDuration:delay]];
	for (NSString *l in lines) {
		[steps addObject:[SKAction runBlock:^{ [EGSound say:l]; }]];
		NSTimeInterval d = VoiceDuration(l) + 0.15;
		[steps addObject:[SKAction waitForDuration:d]];
		t += d;
	}
	[self runAction:[SKAction sequence:steps] withKey:@"animals_voice"];
	return t;
}

- (BOOL)speaking { return [self actionForKey:@"animals_voice"] != nil; }

// The game's next step; a new step replaces a pending one.
- (void)flow:(NSTimeInterval)delay run:(dispatch_block_t)block {
	[self runAction:[SKAction sequence:@[ [SKAction waitForDuration:delay], [SKAction runBlock:block] ]] withKey:@"animals_flow"];
}

- (void)arrangeSpots:(int)n {
	_spacing = n == 4 ? 228 : (n == 3 ? 300 : 340);
	for (int i = 0; i < kMaxSpots; i++) {
		EGSpot *s = _spots[i];
		BOOL on = i < n;
		CGFloat x = 512 + (i - (n - 1) / 2.0) * _spacing;
		NSArray<SKNode *> *nodes = @[ s.tree, s.animal, s.bush ];
		if (on && !s.active) {
			s.tree.position = CGPointMake(x, kTreeY);
			s.animal.position = CGPointMake(x, kHiddenY);
			s.bush.position = CGPointMake(x, -5);
			for (SKNode *node in nodes) {
				[node removeActionForKey:@"fade"];
				node.hidden = NO;
				node.alpha = 0;
				[node runAction:[SKAction fadeInWithDuration:0.3] withKey:@"fade"];
			}
		} else if (on) {
			for (SKNode *node in nodes) {
				SKAction *m = [SKAction moveToX:x duration:0.35];
				m.timingMode = SKActionTimingEaseInEaseOut;
				[node runAction:m withKey:@"slide"];
			}
		} else if (s.active) {
			for (SKNode *node in nodes) {
				__weak SKNode *wn = node;
				[node runAction:[SKAction sequence:@[ [SKAction fadeOutWithDuration:0.25],
					[SKAction runBlock:^{ wn.hidden = YES; }] ]] withKey:@"fade"];
			}
		}
		s.active = on;
	}
	_activeCount = n;
}

#pragma mark - Trials

- (void)startTrial {
	_trial++;
	if (_autoMode) _level = (sAutoLevelCursor++ % kLevelCount) + 1;
	EGLevel L = [self levelInfo];

	// A newly introduced letter always gets an errorless find-the-letter trial first.
	_newLetter = [self maybeIntroduceLetter];
	EGMode mode = EGFindLetter;
	if (!_newLetter) {
		double w[EGModeCount];
		for (int m = 0; m < EGModeCount; m++) w[m] = L.weights[m];
		mode = (EGMode)MAX(0, WeightedPick(w, EGModeCount));
	}
	int n = mode == EGRhyme ? 3 : L.choices;
	char *letters = _letters;
	EGAnimal *kinds = _kinds;
	memset(_letters, 0, sizeof _letters);
	_count = n;
	int target = arc4random_uniform(n);
	_targetLetter = 0;

	if (mode == EGRhyme) {
		EGAnimal pool[EGAnimalCount];
		int pn = 0;
		for (int a = 0; a < EGAnimalCount; a++) if (kAnimals[a].rhyme && a != _lastRhyme) pool[pn++] = (EGAnimal)a;
		_targetAnimal = pool[arc4random_uniform(pn)];
		_lastRhyme = _targetAnimal;
		[self fillAnimals:kinds count:n target:target with:_targetAnimal];
	} else {
		char t = _newLetter ? kLetterOrder[_introduced - 1] : [self pickLetterNeedingClearAnimal:mode != EGFindLetter];
		_targetLetter = t;
		_lastLetter = t;
		if (!_boxes[LetterKey(t)]) _boxes[LetterKey(t)] = @0;
		if (mode == EGWhichAnimal) {
			_targetAnimal = RandomAnimalFor(t, YES, _targetAnimal);
			[self fillAnimals:kinds count:n target:target with:_targetAnimal];
		} else {
			char opts[kMaxSpots];
			[self letterOptions:opts count:n target:t lookAlikes:L.lookAlikes];
			_targetAnimal = RandomAnimalFor(t, mode == EGStartsWith, _targetAnimal);
			for (int i = 0, k = 1; i < n; i++) {
				letters[i] = i == target ? t : opts[k++];
				kinds[i] = i == target ? _targetAnimal : RandomAnimalFor(letters[i], NO, -1);
			}
		}
	}

	_mode = mode;
	_target = target;
	_hinted = _wrong = _wrongLock = _autoWrongDone = NO;
	_wrongTaps = _reprompts = 0;
	_hintDelay = (_newLetter || L.hintDelay == 0) ? 0 : L.hintDelay;
	_accepting = NO;

	// Old animals duck down and signs fold away, then the new trees and letters appear.
	for (EGSpot *s in _spots) {
		[self sink:s];
		s.glow.hidden = YES;
		[s.glow removeAllActions];
		[s.sign runAction:[SKAction scaleTo:0 duration:0.15]];
	}
	[self hideSky];
	__weak EGAnimalScene *ws = self;
	[self flow:0.35 run:^{ [ws presentTrial]; }];
}

// n animals with distinct letters, the given one at `target`.
- (void)fillAnimals:(EGAnimal *)kinds count:(int)n target:(int)target with:(EGAnimal)a {
	int order[EGAnimalCount];
	for (int i = 0; i < EGAnimalCount; i++) order[i] = i;
	Shuffle(order, EGAnimalCount);
	char used[kMaxSpots + 1] = {kAnimals[a].letter};
	int u = 1, k = 0;
	for (int i = 0; i < n; i++) {
		if (i == target) { kinds[i] = a; continue; }
		while (k < EGAnimalCount && strchr(used, kAnimals[order[k]].letter)) k++;
		EGAnimal pick = k < EGAnimalCount ? (EGAnimal)order[k++] : (EGAnimal)((a + i + 1) % EGAnimalCount);
		kinds[i] = pick;
		used[u++] = kAnimals[pick].letter;
	}
}

// opts[0] is the target; opts[1..n-1] are distractor letters: known letters first.
- (void)letterOptions:(char *)opts count:(int)n target:(char)t lookAlikes:(BOOL)alike {
	int known[kLetterCount], rest[kLetterCount], kn = 0, rn = 0;
	for (int i = 0; i < kLetterCount; i++) {
		if (kLetterOrder[i] == t) continue;
		if (i < _introduced) known[kn++] = i; else rest[rn++] = i;
	}
	Shuffle(known, kn);
	Shuffle(rest, rn);
	const char *similar = LookAlikes(t);
	char out[kMaxSpots + 1] = {t};
	int k = 1;
	if (alike && similar[0] && arc4random_uniform(10) < 6)
		out[k++] = similar[arc4random_uniform((uint32_t)strlen(similar))];
	for (int pass = 0; pass < 2 && k < n; pass++) {
		int *list = pass == 0 ? known : rest, ln = pass == 0 ? kn : rn;
		for (int i = 0; i < ln && k < n; i++) {
			char c = kLetterOrder[list[i]];
			if (strchr(out, c) || (!alike && strchr(similar, c))) continue;
			out[k++] = c;
		}
	}
	for (int i = 0; i < n; i++) opts[i] = out[i];
}

- (void)presentTrial {
	int n = _count;
	const char *letters = _letters;
	const EGAnimal *kinds = _kinds;
	[self arrangeSpots:n];
	BOOL signs = _mode == EGFindLetter || _mode == EGStartsWith;
	for (int i = 0; i < n; i++) {
		EGSpot *s = _spots[i];
		s.kind = kinds[i];
		s.letter = signs ? letters[i] : 0;
		s.animal.texture = [EGAnimalScene animalTexture:s.kind];
		s.sign.hidden = !signs;
		if (signs) {
			s.glyph.texture = [EGAnimalScene glyphTexture:s.letter];
			[s.sign runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.08 * i],
				[SKAction scaleTo:1.15 duration:0.16], [SKAction scaleTo:1 duration:0.1] ]]];
		} else {
			s.sign.xScale = s.sign.yScale = 0;
			[self peek:s];
		}
	}
	if (signs) [EGSound play:@"animals_sign" volume:0.7];
	if (_mode == EGWhichAnimal) [self showSkyLetter:_targetLetter];
	if (_mode == EGStartsWith) [self showSkyAnimal:_targetAnimal];

	NSMutableArray *lines = [NSMutableArray array];
	if (_announceUp) [lines addObject:@"animals_level_up"];
	if (_newLetter) [lines addObject:@"animals_new_letter"];
	[lines addObjectsFromArray:[self promptLines]];
	_announceUp = NO;
	NSTimeInterval d = [self speak:lines after:0.35];
	_accepting = YES;
	_sincePrompt = -d;
	_idle = -d;
	if (_hintDelay == 0) [self showHint];
}

- (NSArray<NSString *> *)promptLines {
	switch (_mode) {
		case EGFindLetter: return @[ LetterLine(@"find", _targetLetter) ];
		case EGWhichAnimal: return @[ LetterLine(@"which", _targetLetter) ];
		case EGStartsWith: return @[ _wrongTaps > 1 ? Line(@"is", _targetAnimal) : Line(@"starts", _targetAnimal) ];
		default: return @[ Line(@"rhyme", _targetAnimal) ];
	}
}

- (void)showSkyLetter:(char)c {
	_skyGlyph.texture = [EGAnimalScene glyphTexture:c];
	_skyGlyph.hidden = NO;
	_skyAnimal.hidden = YES;
	[self popSky];
}

- (void)showSkyAnimal:(EGAnimal)a {
	_skyAnimal.texture = [EGAnimalScene animalTexture:a];
	_skyAnimal.hidden = NO;
	_skyGlyph.hidden = YES;
	[self popSky];
}

- (void)popSky {
	[_sky removeAllActions];
	_sky.hidden = NO;
	_sky.xScale = _sky.yScale = 0.2;
	[_sky runAction:[SKAction sequence:@[ [SKAction scaleTo:1.1 duration:0.18], [SKAction scaleTo:1 duration:0.1] ]]];
}

- (void)hideSky {
	if (_sky.hidden) return;
	__weak SKSpriteNode *ws = _sky;
	[_sky removeAllActions];
	[_sky runAction:[SKAction sequence:@[ [SKAction scaleTo:0 duration:0.15], [SKAction runBlock:^{ ws.hidden = YES; }] ]]];
}

#pragma mark - Animal motion

- (void)lookAround:(EGSpot *)s {
	CGFloat a = EGRand(0.1, 0.16);
	SKAction *look = [SKAction sequence:@[ [SKAction rotateToAngle:a duration:0.5], [SKAction rotateToAngle:-a duration:0.8],
		[SKAction rotateToAngle:0 duration:0.5], [SKAction waitForDuration:EGRand(0.4, 1.4)] ]];
	[s.animal runAction:[SKAction repeatActionForever:look] withKey:@"look"];
}

- (void)peek:(EGSpot *)s {
	if (s.state == EGPeeking) return;
	s.state = EGPeeking;
	[s.animal removeAllActions];
	[EGSound play:@"slide" volume:0.3];
	SKAction *up = [SKAction moveToY:kPeekY duration:0.35];
	up.timingMode = SKActionTimingEaseOut;
	__weak EGAnimalScene *ws = self;
	__weak EGSpot *wspot = s;
	[s.animal runAction:[SKAction sequence:@[ up, [SKAction runBlock:^{ [ws lookAround:wspot]; }] ]]];
}

- (void)sink:(EGSpot *)s {
	[s.animal removeAllActions];
	s.animal.zRotation = 0;
	s.state = EGHidden;
	SKAction *down = [SKAction moveToY:kHiddenY duration:0.25];
	down.timingMode = SKActionTimingEaseIn;
	[s.animal runAction:down];
}

// Jump out and dance. `rest` is where the animal settles afterwards (kPopY = stays out).
- (void)pop:(EGSpot *)s dances:(int)dances restAt:(CGFloat)rest {
	s.state = EGPopped;
	[s.animal removeAllActions];
	s.animal.zRotation = 0;
	[EGSound play:@"rustle" volume:0.5];
	[EGSound play:[NSString stringWithFormat:@"animals_%s", kAnimals[s.kind].name]];
	[self wiggle:s.tree];
	[self burstAt:CGPointMake(s.tree.position.x, 400) color:EGRGB(80, 190, 90) count:4 texture:[EGArt dot] spread:110];
	SKAction *jump = [SKAction moveToY:kPopY + 55 duration:0.22];
	jump.timingMode = SKActionTimingEaseOut;
	SKAction *land = [SKAction moveToY:kPopY duration:0.18];
	land.timingMode = SKActionTimingEaseIn;
	SKAction *dance = [SKAction repeatAction:[SKAction sequence:@[ [SKAction rotateToAngle:0.12 duration:0.2], [SKAction rotateToAngle:-0.12 duration:0.2] ]] count:dances];
	NSMutableArray *steps = [@[ jump, land, dance, [SKAction rotateToAngle:0 duration:0.1] ] mutableCopy];
	if (rest != kPopY) {
		SKAction *down = [SKAction moveToY:rest duration:0.35];
		down.timingMode = SKActionTimingEaseIn;
		__weak EGAnimalScene *ws = self;
		__weak EGSpot *wspot = s;
		[steps addObjectsFromArray:@[ [SKAction waitForDuration:0.3], down, [SKAction runBlock:^{
			EGSpot *sp = wspot;
			if (!sp) return;
			sp.state = rest == kPeekY ? EGPeeking : EGHidden;
			if (sp.state == EGPeeking) [ws lookAround:sp];
		}] ]];
	}
	[s.animal runAction:[SKAction sequence:steps]];
}

- (void)showHint {
	if (_hinted) return;
	_hinted = YES;
	EGSpot *t = _spots[_target];
	[EGSound play:@"animals_glow" volume:0.6];
	BOOL signs = _mode == EGFindLetter || _mode == EGStartsWith;
	t.glow.position = CGPointMake(t.tree.position.x, signs ? kTreeY + kSignY : kPeekY + 115);
	t.glow.hidden = NO;
	t.glow.alpha = 0.7;
	[t.glow runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction group:@[ [SKAction scaleTo:1.1 duration:0.6], [SKAction fadeAlphaTo:1 duration:0.6] ]],
		[SKAction group:@[ [SKAction scaleTo:0.9 duration:0.6], [SKAction fadeAlphaTo:0.6 duration:0.6] ]] ]]]];
	if (signs) {
		if (t.state == EGHidden) [self peek:t];
		[self bounce:t.sign];
	} else {
		[self bounce:t.animal];
		if (!_sky.hidden) [self bounce:_sky];
	}
}

#pragma mark - Answers

- (void)answerRight {
	_accepting = NO;
	_wrongLock = NO;
	EGSpot *s = _spots[_target];
	BOOL unaided = !_wrong && (!_hinted || _hintDelay == 0);
	[self recordOutcome:_wrong ? -1 : (unaided ? 1 : 0)];

	[self removeActionForKey:@"animals_voice"];
	[s.glow removeAllActions];
	s.glow.hidden = YES;
	[self pop:s dances:4 restAt:kPopY];
	[EGSound play:@"sparkle" volume:0.7];
	if (s.letter) [self bounce:s.sign];
	if (!_sky.hidden) [self bounce:_sky];
	[self burstAt:CGPointMake(s.tree.position.x, kPopY + 120) color:[self randomBrightColor] count:10];

	NSMutableArray *lines = [NSMutableArray arrayWithObject:_mode == EGRhyme ? Line(@"rhymed", s.kind) : Line(@"is", s.kind)];
	if (unaided && arc4random_uniform(3) == 0) [lines addObject:@[ @"yay", @"great_job", @"wow" ][arc4random_uniform(3)]];
	NSTimeInterval d = [self speak:lines after:0.6];
	__weak EGAnimalScene *ws = self;
	[self flow:MAX(d, 2.4) + 0.4 run:^{
		EGAnimalScene *ss = ws;
		if (!ss) return;
		if (ss->_trial >= ss->_roundLen) [ss celebrate]; else [ss startTrial];
	}];
}

- (void)answerWrong:(EGSpot *)s {
	_wrong = YES;
	_wrongTaps++;
	_wrongLock = YES;
	BOOL signs = _mode == EGFindLetter || _mode == EGStartsWith;
	[self pop:s dances:2 restAt:signs ? kHiddenY : kPeekY];
	[self burstAt:CGPointMake(s.tree.position.x, kPopY + 120) color:[self randomBrightColor] count:5];
	// The friend names its own letter (or makes its sound in rhyme trials), then the hint.
	NSTimeInterval d = [self speak:@[ _mode == EGRhyme ? Line(@"says", s.kind) : Line(@"is", s.kind) ] after:0.6];
	__weak EGAnimalScene *ws = self;
	[self flow:d run:^{
		EGAnimalScene *ss = ws;
		if (!ss || !ss->_accepting) return;
		ss->_wrongLock = NO;
		[ss showHint];
		NSTimeInterval p = [ss speak:[ss promptLines] after:0.1];
		ss->_idle = -p;
	}];
}

- (void)celebrate {
	_celebrating = YES;
	_rounds++;
	[self saveProgress];
	[[NSUserDefaults standardUserDefaults] synchronize];
	[self hideSky];
	for (int i = 0; i < _activeCount; i++) {
		EGSpot *s = _spots[i];
		s.glow.hidden = YES;
		__weak EGAnimalScene *ws = self;
		__weak EGSpot *wspot = s;
		if (s.state != EGPopped)
			[self after:0.35 * i run:^{ EGSpot *sp = wspot; if (sp) [ws pop:sp dances:5 restAt:kPopY]; }];
	}
	[self confetti];
	[self speak:@[ @"animals_round_done" ] after:0.8];
	__weak EGAnimalScene *ws = self;
	[self flow:5.5 run:^{ [ws startRound]; }];
}

- (void)startRound {
	_celebrating = NO;
	_trial = 0;
	for (EGSpot *s in _spots) {
		[self sink:s];
		[s.sign runAction:[SKAction scaleTo:0 duration:0.15]];
	}
	__weak EGAnimalScene *ws = self;
	// Peekaboo! Everyone peeks out to say hello before the next round.
	[self flow:0.5 run:^{
		EGAnimalScene *ss = ws;
		if (!ss) return;
		for (int i = 0; i < ss->_activeCount; i++) [ss peek:ss->_spots[i]];
		NSTimeInterval d = [ss speak:@[ @"animals_peekaboo" ] after:0.3];
		[ss flow:d + 0.6 run:^{ [ws startTrial]; }];
	}];
}

#pragma mark - Input

- (EGSpot *)spotAt:(CGPoint)p {
	if (p.y > 560) return nil;
	for (int i = 0; i < _activeCount; i++) {
		EGSpot *s = _spots[i];
		if (fabs(p.x - s.tree.position.x) < _spacing / 2) return s;
	}
	return nil;
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	if (!_accepting || _wrongLock) return;
	_sincePrompt += dt;
	_idle += dt;
	if (!_hinted && _hintDelay > 0 && _sincePrompt >= _hintDelay) [self showHint];
	if (_idle > 10 && _reprompts < 2 && ![self speaking]) {
		_reprompts++;
		[self showHint];
		_idle = -[self speak:[self promptLines] after:0];
	}
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	if (!_sky.hidden && _accepting && CGRectContainsPoint(CGRectInset(_sky.frame, -20, -20), p)) {
		[self bounce:_sky];
		if (!_wrongLock) _idle = -[self speak:[self promptLines] after:0];
		return YES;
	}
	EGSpot *s = [self spotAt:p];
	if (!s) return NO;
	_idle = 0;
	if (!_accepting) {
		// Between trials and during the party: popped friends giggle and make their sound.
		if (s.state == EGPopped && ![self speaking]) {
			[self bounce:s.animal];
			[EGSound play:@"giggle"];
			[EGSound play:[NSString stringWithFormat:@"animals_%s", kAnimals[s.kind].name] volume:0.8];
			[self speak:@[ Line(@"says", s.kind) ] after:0.4];
			return YES;
		}
		[self wiggle:s.tree];
		[EGSound play:@"rustle" volume:0.4];
		return YES;
	}
	if ([_spots indexOfObject:s] == (NSUInteger)_target) {
		[self answerRight];
	} else if (_wrongLock || s.state == EGPopped) {
		[self bounce:s.animal]; // already answering; don't stack another wrong pop
	} else {
		[self answerWrong:s];
	}
	return YES;
}

#pragma mark - Autoplay

- (void)autoTap:(EGSpot *)s {
	[self simulateTapAt:CGPointMake(s.tree.position.x, EGRand(150, 500))];
}

// Soak test: cycles every level and trial type, taps one wrong answer in about half the
// trials, sometimes waits for the delayed hint, taps the sky card, and taps during parties.
- (void)autoPlayStep {
	if (!_accepting) {
		if (_activeCount && arc4random_uniform(3) == 0) [self autoTap:_spots[arc4random_uniform(_activeCount)]];
		return;
	}
	if (_wrongLock) return;
	if (_hintDelay > 0 && !_hinted && _trial % 3 == 1) return;
	if (!_sky.hidden && arc4random_uniform(8) == 0) {
		[self simulateTapAt:_sky.position];
		return;
	}
	if (!_autoWrongDone && arc4random_uniform(2) == 0) {
		_autoWrongDone = YES;
		int i = (_target + 1 + arc4random_uniform(_activeCount - 1)) % _activeCount;
		[self autoTap:_spots[i]];
		return;
	}
	[self autoTap:_spots[_target]];
}

@end

#import "EGAnimalScene.h"
#import "EGLetterArt.h"
#import "EGSkill.h"

// Ember's Letters: uppercase letter names, whole words, her name, and first sounds, played as
// five short activities that take turns. A round is three activities, and each one earns a star:
//   Sled      spell E-M-B-E-R by putting ice-block letters on a sled (letters.name)
//   Trees     "Find the letter C!" and the cow pops out of that tree (letters.find)
//   Balloons  "Pop the B balloons!" while letter balloons float up (letters.pop)
//   Feed      "What does pig start with?" and feed the pig the P cookie (letters.firstsound)
//   Mittens   match a mitten on the line: B to B, and later B to b (letters.match)
// Each activity has its own EGSkill for difficulty. Which letters she knows is tracked here,
// per letter, so weak letters come back more often. See docs/design/animals.md.

typedef NS_ENUM(int, EGAct) { EGActSled, EGActTrees, EGActBalloons, EGActFeed, EGActMittens, EGActCount };

// Letters come in this order: her name letters first, then clear shapes; O last because owl
// does not start with the O sound.
static const char kLetterOrder[] = "EMBCRDSPWHFO";
static const char kName[] = "EMBER";
enum { kLetterCount = 12, kMaxSpots = 4, kMaxChoices = 6, kMaxBalloons = 9, kSeats = 5, kParade = 5, kSlots = 3 };
static const int kStartLetters = 4, kMaxBox = 4, kActsPerRound = 3;
static NSString *const kBoxesKey = @"eg.letters.boxes";
static NSString *const kKnownKey = @"eg.letters.known";

static const CGFloat kHiddenY = -10, kPeekY = 95, kPopY = 175, kTreeY = 100, kSignY = 345;
static const CGPoint kFeederAt = {290, 130};
static const CGPoint kMouth = {290, 262};
static const CGFloat kFeederScale = 1.45;
static const CGFloat kLineY = 676, kMittenScale = 0.8;
static const CGFloat kSlotX[kSlots] = {330, 590, 850};
static const CGPoint kSledAt = {512, 380};
static const CGFloat kSeatY = 102;

static CGFloat Clamp(CGFloat v, CGFloat lo, CGFloat hi) { return MAX(lo, MIN(hi, v)); }

// Rounds up with a probability equal to the fraction, so a small level change makes a small
// change in the average number of choices instead of a jump.
static int StochRound(CGFloat x) {
	int f = (int)floor(x);
	return f + (EGRand(0, 1) < x - f ? 1 : 0);
}

// Seconds after the prompt before the right answer glows. Below 1.8 it glows at once (errorless).
static CGFloat HintDelay(CGFloat L) { return L < 1.8 ? 0 : Clamp(1.5 + L * 0.7, 3, 8.5); }
// Chance that a choice set includes a look-alike letter (E/F, P/B, M/W).
static CGFloat LookAlikeChance(CGFloat L) { return Clamp((L - 2.5) / 6, 0, 0.75); }

static const char *LookAlikes(char c) {
	switch (c) {
		case 'E': return "FB"; case 'F': return "EH"; case 'C': return "O"; case 'O': return "CD";
		case 'D': return "OBP"; case 'P': return "BR"; case 'B': return "PRD"; case 'R': return "PB";
		case 'M': return "WH"; case 'W': return "M"; case 'H': return "M"; default: return "";
	}
}

// Look-alikes among lowercase forms (b d p, m w, c e o), named by their capitals.
static const char *LowerLookAlikes(char c) {
	switch (c) {
		case 'B': return "DP"; case 'D': return "BP"; case 'P': return "BD"; case 'M': return "W";
		case 'W': return "M"; case 'E': return "CO"; case 'C': return "OE"; case 'O': return "CE";
		case 'H': return "B"; default: return "";
	}
}

static BOOL IsNameLetter(char c) { return c && strchr("EMBR", c) != NULL; }

static NSString *Line(NSString *kind, EGAnimal a) {
	return [NSString stringWithFormat:@"animals_%@_%s", kind, EGAnimalName(a)];
}

static NSString *LetterLine(NSString *kind, char c) {
	return [NSString stringWithFormat:@"animals_%@_%c", kind, c];
}

static NSString *LetterKey(char c) { return [NSString stringWithFormat:@"%c", c]; }

static BOOL HasClearAnimal(char c) {
	for (int a = 0; a < EGAnimalCount; a++)
		if (EGAnimalLetter(a) == c && EGAnimalClearStart(a)) return YES;
	return NO;
}

static EGAnimal RandomAnimalFor(char c, BOOL clearOnly, int avoid) {
	EGAnimal list[EGAnimalCount];
	int n = 0;
	for (int pass = 0; pass < 2 && n == 0; pass++)
		for (int a = 0; a < EGAnimalCount; a++)
			if (EGAnimalLetter(a) == c && (!clearOnly || EGAnimalClearStart(a)) && (pass == 1 || a != avoid))
				list[n++] = (EGAnimal)a;
	return n ? list[arc4random_uniform(n)] : EGElephant;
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

// One tree in the Trees activity.
@interface EGLtrSpot : NSObject
@property (nonatomic, strong) SKSpriteNode *tree, *sign, *glyph, *animal, *bush, *glow;
@property (nonatomic) EGAnimal kind;
@property (nonatomic) char letter;
@property (nonatomic) EGSpotState state;
@property (nonatomic) BOOL active;
@end
@implementation EGLtrSpot
@end

// A sprite carrying one letter: balloon, cookie, mitten, ice block or sled seat.
@interface EGLtrPiece : NSObject
@property (nonatomic, strong) SKSpriteNode *sprite, *glyph, *glow;
@property (nonatomic) char letter;
@property (nonatomic) BOOL lower;
@property (nonatomic) CGPoint home;
@property (nonatomic) CGFloat scale;
@end
@implementation EGLtrPiece
@end

@implementation EGAnimalScene {
	BOOL _auto;
	SKSpriteNode *_meadow, *_snow;
	NSArray<SKNode *> *_layers;
	NSArray<SKSpriteNode *> *_stars;
	NSArray<SKSpriteNode *> *_parade;
	NSMutableArray<NSNumber *> *_met;

	// Which letters she knows (persisted): a Leitner box 0..4 per letter.
	NSMutableDictionary<NSString *, NSNumber *> *_boxes;
	NSMutableString *_known;
	char _pendingNew, _lastLetter;
	int _lastAnimal;
	NSArray<EGSkill *> *_skills;

	// Round: three activities from a rotating deck.
	EGAct _plan[kActsPerRound], _deck[EGActCount], _lastPlanned;
	int _deckPos, _actIndex, _rounds;
	EGAct _act;
	int _trial, _trialsInAct;

	// Current trial.
	EGSkill *_skill;
	CGFloat _level;
	BOOL _scored, _lowerTrial;
	char _target;
	int _wrong, _reprompts;
	BOOL _hintShown, _accepting, _lock, _autoWrongDone;
	CGFloat _hintDelay, _sincePrompt, _idle;
	NSArray<NSString *> *_prompt;

	// Trees.
	NSMutableArray<EGLtrSpot *> *_spots;
	int _spotCount, _targetSpot;
	CGFloat _spacing;
	char _treeLetters[kMaxSpots];
	EGAnimal _treeKinds[kMaxSpots];
	BOOL _treeIntro;

	// Balloons.
	NSMutableArray<EGLtrPiece *> *_balloons;
	int _balloonCount, _popsLeft, _decoyCount;
	CGFloat _balloonSpeed, _balloonScale, _clock;
	CGFloat _laneX[kMaxBalloons], _speed[kMaxBalloons], _phase[kMaxBalloons];
	BOOL _live[kMaxBalloons];
	char _decoys[kMaxChoices + 1];

	// Choice activities (cookies, mittens, ice blocks).
	NSMutableArray<EGLtrPiece *> *_cookies, *_mittens, *_blocks, *_hangers, *_pairs, *_seats;
	NSArray<EGLtrPiece *> *_choices;
	int _choiceCount, _correct, _slot, _seat;
	SKSpriteNode *_feeder;
	EGAnimal _feedAnimal;
	SKNode *_sled;

	// Dragging a choice.
	EGLtrPiece *_drag;
	UITouch *_dragTouch;
	CGPoint _dragStart, _dragOffset;
	BOOL _dragMoved;
}

+ (NSString *)menuVoice { return @"animals_menu"; }

+ (SKTexture *)menuTileOfSize:(CGSize)size { return [EGLetterArt menuTileOfSize:size]; }

#pragma mark - Progress

- (void)loadProgress {
	NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
	NSDictionary *boxes = _auto ? nil : [d dictionaryForKey:kBoxesKey];
	NSString *known = _auto ? nil : [d stringForKey:kKnownKey];
	_known = [NSMutableString stringWithFormat:@"%.*s", kStartLetters, kLetterOrder];
	if (boxes && known) {
		_boxes = [boxes mutableCopy];
		for (NSUInteger i = 0; i < known.length; i++) [self addKnown:[known characterAtIndex:i]];
	} else {
		// First run of Ember's Letters: carry over Animal Sounds' letters once. Its boxes held
		// exactly the letters it had introduced.
		NSDictionary *old = _auto ? nil : [d dictionaryForKey:@"eg.animals.letterBoxes"];
		_boxes = [NSMutableDictionary new];
		for (NSString *k in old) {
			if (k.length != 1 || ![old[k] isKindOfClass:[NSNumber class]]) continue;
			char c = (char)[k characterAtIndex:0];
			if (!strchr(kLetterOrder, c)) continue;
			_boxes[k] = old[k];
			[self addKnown:c];
		}
	}
	for (int i = 0; i < kStartLetters; i++) {
		NSString *k = LetterKey(kLetterOrder[i]);
		if (!_boxes[k]) _boxes[k] = @1; // she has begun to know some letters already
	}

	_skills = @[
		[EGSkill named:@"letters.name" min:1 max:10 start:1],
		[EGSkill named:@"letters.find" min:1 max:10 start:3],
		[EGSkill named:@"letters.pop" min:1 max:10 start:2],
		[EGSkill named:@"letters.firstsound" min:1 max:10 start:1.5],
		[EGSkill named:@"letters.match" min:1 max:10 start:2],
	];
	// Seed from the old game's level (1..6) the first time each skill is used.
	id oldLevel = _auto ? nil : [d objectForKey:@"eg.animals.level"];
	if ([oldLevel isKindOfClass:[NSNumber class]]) {
		CGFloat old = Clamp([oldLevel doubleValue], 1, 6), find = 1 + (old - 1) * 1.5;
		CGFloat seeds[EGActCount] = { 1, find, MAX(1, find - 1), old >= 5 ? 3 : (old >= 4 ? 2 : 1), MAX(1, find - 1) };
		for (int i = 0; i < EGActCount; i++)
			if (_skills[i].isNew && i != EGActSled) [_skills[i] seedLevel:seeds[i]];
	}
}

- (void)addKnown:(unichar)c {
	if (c < 'A' || c > 'Z' || !strchr(kLetterOrder, (char)c)) return;
	if ([_known rangeOfString:[NSString stringWithCharacters:&c length:1]].location == NSNotFound)
		[_known appendFormat:@"%C", c];
}

- (BOOL)isKnown:(char)c { return [_known rangeOfString:LetterKey(c)].location != NSNotFound; }

- (void)saveProgress {
	if (_auto) return;
	NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
	[d setObject:[_boxes copy] forKey:kBoxesKey];
	[d setObject:[_known copy] forKey:kKnownKey];
}

- (int)boxFor:(char)c { return [_boxes[LetterKey(c)] intValue]; }

// Solo moves a letter up a box, a miss moves it down two, a hinted answer leaves it.
- (void)noteLetter:(char)c outcome:(EGOutcome)o {
	if (!c) return;
	int box = [self boxFor:c];
	if (o == EGOutcomeSolo) box = MIN(kMaxBox, box + 1);
	else if (o == EGOutcomeMissed) box = MAX(0, box - 2);
	_boxes[LetterKey(c)] = @(box);
	// Bring in the next letter once three quarters of the known ones are solid (box 2+).
	if (!_pendingNew && _known.length < kLetterCount) {
		int solid = 0;
		for (NSUInteger i = 0; i < _known.length; i++) if ([self boxFor:(char)[_known characterAtIndex:i]] >= 2) solid++;
		if (solid * 4 >= (int)_known.length * 3)
			for (int i = 0; i < kLetterCount; i++)
				if (![self isKnown:kLetterOrder[i]]) { _pendingNew = kLetterOrder[i]; break; }
	}
	[self saveProgress];
}

// A known letter, weighted toward weak ones; name letters a little more often.
- (char)pickLetterFrom:(const char *)pool clearOnly:(BOOL)clear {
	double w[kLetterCount + 1];
	char c[kLetterCount + 1];
	int n = 0;
	for (const char *p = pool; *p && n < kLetterCount; p++) {
		if (clear && !HasClearAnimal(*p)) continue;
		c[n] = *p;
		w[n] = 1 + 2 * (kMaxBox - [self boxFor:*p]);
		if (*p == _lastLetter) w[n] *= 0.15;
		if (IsNameLetter(*p)) w[n] *= 1.3;
		n++;
	}
	int i = WeightedPick(w, n);
	return i < 0 ? 'E' : c[i];
}

- (char)pickKnownLetterClearOnly:(BOOL)clear {
	return [self pickLetterFrom:_known.UTF8String clearOnly:clear];
}

// out[0] is the target; out[1..n-1] are distractors: maybe one look-alike (more likely at
// higher levels; never at the lowest), then letters she knows, then the rest.
- (void)options:(char *)out count:(int)n target:(char)t lower:(BOOL)lower {
	memset(out, 0, kMaxChoices + 1);
	n = MIN(n, kMaxChoices);
	const char *similar = lower ? LowerLookAlikes(t) : LookAlikes(t);
	CGFloat chance = LookAlikeChance(_level);
	out[0] = t;
	int k = 1;
	if (similar[0] && EGRand(0, 1) < chance) out[k++] = similar[arc4random_uniform((uint32_t)strlen(similar))];
	int known[kLetterCount], rest[kLetterCount], kn = 0, rn = 0;
	for (int i = 0; i < kLetterCount; i++) {
		if (kLetterOrder[i] == t) continue;
		if ([self isKnown:kLetterOrder[i]]) known[kn++] = i; else rest[rn++] = i;
	}
	Shuffle(known, kn);
	Shuffle(rest, rn);
	for (int pass = 0; pass < 2 && k < n; pass++) {
		int *list = pass == 0 ? known : rest, ln = pass == 0 ? kn : rn;
		for (int i = 0; i < ln && k < n; i++) {
			char c = kLetterOrder[list[i]];
			if (strchr(out, c) || (chance == 0 && strchr(similar, c))) continue;
			out[k++] = c;
		}
	}
}

#pragma mark - Building

- (SKSpriteNode *)backdrop:(SKTexture *)t {
	SKSpriteNode *bg = [SKSpriteNode spriteNodeWithTexture:t size:self.size];
	bg.anchorPoint = CGPointZero;
	bg.zPosition = EGZBackground;
	bg.blendMode = SKBlendModeReplace;
	[self addChild:bg];
	return bg;
}

- (EGLtrPiece *)pieceWith:(SKTexture *)t glyphAt:(CGPoint)g glyphScale:(CGFloat)gs in:(SKNode *)parent {
	EGLtrPiece *p = [EGLtrPiece new];
	p.scale = 1;
	p.sprite = [SKSpriteNode spriteNodeWithTexture:t];
	p.sprite.zPosition = 5;
	p.sprite.hidden = YES;
	p.glow = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt glow]];
	p.glow.position = g;
	p.glow.xScale = p.glow.yScale = MAX(t.size.width, t.size.height) * 1.25 / 240;
	p.glow.zPosition = -0.5;
	p.glow.hidden = YES;
	p.glyph = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt glyph:'E' lower:NO]];
	p.glyph.position = g;
	p.glyph.xScale = p.glyph.yScale = gs;
	p.glyph.zPosition = 0.1;
	[p.sprite addChild:p.glow];
	[p.sprite addChild:p.glyph];
	[parent addChild:p.sprite];
	return p;
}

- (void)setPiece:(EGLtrPiece *)p letter:(char)c lower:(BOOL)lower {
	p.letter = c;
	p.lower = lower;
	p.glyph.texture = [EGLetterArt glyph:c lower:lower];
}

- (UIColor *)pastel {
	NSArray *c = @[ EGRGB(255, 120, 140), EGRGB(255, 205, 70), EGRGB(110, 210, 130), EGRGB(100, 180, 255),
		EGRGB(195, 130, 255), EGRGB(255, 150, 80), EGRGB(90, 215, 215) ];
	return c[arc4random_uniform((uint32_t)c.count)];
}

- (void)buildScene {
	_auto = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	_lastAnimal = -1;
	[self loadProgress];
	_meadow = [self backdrop:[EGLetterArt meadow]];
	NSMutableArray *layers = [NSMutableArray array];
	for (int i = 0; i < EGActCount; i++) {
		SKNode *n = [SKNode node];
		n.hidden = YES;
		[self addChild:n];
		[layers addObject:n];
	}
	_layers = layers;
	[self buildTrees];
	[self buildBalloons];
	[self buildFeed];
	[self buildMittens];
	[self buildSled];
	[self buildHUD];
	_met = [NSMutableArray array];
	_act = _lastPlanned = EGActCount;
	_deckPos = EGActCount;

	__weak EGAnimalScene *ws = self;
	NSTimeInterval d = [self speak:@[ @"animals_intro" ] after:0.5];
	[self flow:d run:^{ [ws startRound]; }];
}

- (void)buildTrees {
	SKNode *layer = _layers[EGActTrees];
	_spots = [NSMutableArray array];
	for (int i = 0; i < kMaxSpots; i++) {
		EGLtrSpot *spot = [EGLtrSpot new];
		spot.kind = (EGAnimal)i;
		spot.tree = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt tree]];
		spot.tree.anchorPoint = CGPointMake(0.5, 0);
		spot.tree.zPosition = 1;
		spot.sign = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt sign]];
		spot.sign.position = CGPointMake(0, kSignY);
		spot.sign.zPosition = 0.2;
		spot.sign.xScale = spot.sign.yScale = 0;
		spot.glyph = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt glyph:'E' lower:NO]];
		spot.glyph.position = CGPointMake(0, 5);
		spot.glyph.zPosition = 0.1;
		[spot.sign addChild:spot.glyph];
		[spot.tree addChild:spot.sign];
		spot.glow = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt glow]];
		spot.glow.zPosition = 1.1;
		spot.glow.hidden = YES;
		spot.animal = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt animal:spot.kind]];
		spot.animal.anchorPoint = CGPointMake(0.5, 0);
		spot.animal.zPosition = 2;
		spot.bush = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt bush]];
		spot.bush.anchorPoint = CGPointMake(0.5, 0);
		spot.bush.zPosition = 3;
		for (SKNode *n in @[ spot.tree, spot.animal, spot.bush ]) n.hidden = YES;
		[layer addChild:spot.tree];
		[layer addChild:spot.glow];
		[layer addChild:spot.animal];
		[layer addChild:spot.bush];
		[_spots addObject:spot];
	}
}

- (void)buildBalloons {
	_balloons = [NSMutableArray array];
	for (int i = 0; i < kMaxBalloons; i++)
		[_balloons addObject:[self pieceWith:[EGLetterArt balloon] glyphAt:CGPointMake(0, 31) glyphScale:0.85 in:_layers[EGActBalloons]]];
}

- (void)buildFeed {
	SKNode *layer = _layers[EGActFeed];
	SKSpriteNode *stump = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt stump]];
	stump.position = CGPointMake(kFeederAt.x, kFeederAt.y - 40);
	stump.zPosition = 2;
	[layer addChild:stump];
	_feeder = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt animal:EGPig]];
	_feeder.anchorPoint = CGPointMake(0.5, 0);
	_feeder.position = CGPointMake(kFeederAt.x, -320);
	_feeder.xScale = _feeder.yScale = kFeederScale;
	_feeder.zPosition = 1;
	[layer addChild:_feeder];
	_cookies = [NSMutableArray array];
	for (int i = 0; i < 4; i++)
		[_cookies addObject:[self pieceWith:[EGLetterArt cookie] glyphAt:CGPointZero glyphScale:0.8 in:layer]];
}

- (void)buildMittens {
	SKNode *layer = _layers[EGActMittens];
	SKSpriteNode *line = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt clothesline]];
	line.position = CGPointMake(512, kLineY - 36);
	line.zPosition = 1;
	[layer addChild:line];
	_hangers = [NSMutableArray array];
	_pairs = [NSMutableArray array];
	_mittens = [NSMutableArray array];
	CGPoint g = CGPointMake(5, 12);
	for (int i = 0; i < kSlots; i++) {
		EGLtrPiece *h = [self pieceWith:[EGLetterArt mitten] glyphAt:g glyphScale:0.8 in:layer];
		EGLtrPiece *m = [self pieceWith:[EGLetterArt mitten] glyphAt:g glyphScale:0.8 in:layer];
		for (EGLtrPiece *p in @[ h, m ]) {
			p.scale = kMittenScale;
			p.sprite.xScale = p.sprite.yScale = kMittenScale;
			p.sprite.colorBlendFactor = 0.85;
		}
		h.sprite.position = CGPointMake(kSlotX[i] - 66, kLineY - 68);
		m.sprite.position = CGPointMake(kSlotX[i] + 66, kLineY - 68);
		m.sprite.xScale = -kMittenScale; // a right-hand mitten to make the pair
		m.glyph.xScale = -0.8;
		[_hangers addObject:h];
		[_pairs addObject:m];
	}
	for (int i = 0; i < 4; i++) {
		EGLtrPiece *p = [self pieceWith:[EGLetterArt mitten] glyphAt:g glyphScale:0.8 in:layer];
		p.sprite.colorBlendFactor = 0.85;
		[_mittens addObject:p];
	}
}

- (void)buildSled {
	SKNode *layer = _layers[EGActSled];
	_sled = [SKNode node];
	_sled.position = kSledAt;
	[layer addChild:_sled];
	SKSpriteNode *sled = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt sled]];
	sled.zPosition = 1;
	[_sled addChild:sled];
	_seats = [NSMutableArray array];
	for (int i = 0; i < kSeats; i++) {
		EGLtrPiece *s = [self pieceWith:[EGLetterArt seat] glyphAt:CGPointZero glyphScale:0.85 in:_sled];
		s.sprite.position = CGPointMake(-25 + (i - 2) * 134, kSeatY);
		s.sprite.hidden = NO;
		s.sprite.zPosition = 2;
		[self setPiece:s letter:kName[i] lower:NO];
		[_seats addObject:s];
	}
	_blocks = [NSMutableArray array];
	for (int i = 0; i < kMaxChoices; i++)
		[_blocks addObject:[self pieceWith:[EGLetterArt iceBlock] glyphAt:CGPointMake(0, 6) glyphScale:0.85 in:layer]];
}

- (void)buildHUD {
	NSMutableArray *stars = [NSMutableArray array];
	for (int i = 0; i < kActsPerRound; i++) {
		SKSpriteNode *s = [SKSpriteNode spriteNodeWithTexture:[EGArt star]];
		s.position = CGPointMake(452 + i * 60, 726);
		s.zPosition = 60;
		s.colorBlendFactor = 1;
		[self addChild:s];
		[stars addObject:s];
	}
	_stars = stars;
	NSMutableArray *parade = [NSMutableArray array];
	for (int i = 0; i < kParade; i++) {
		SKSpriteNode *a = [SKSpriteNode spriteNodeWithTexture:[EGLetterArt animal:EGCat]];
		a.anchorPoint = CGPointMake(0.5, 0);
		a.zPosition = 50;
		a.hidden = YES;
		[self addChild:a];
		[parade addObject:a];
	}
	_parade = parade;
}

- (void)resetStars {
	for (SKSpriteNode *s in _stars) {
		[s removeAllActions];
		s.color = [UIColor whiteColor];
		s.alpha = 0.5;
		s.xScale = s.yScale = 0.6;
	}
}

- (void)willMoveFromView:(SKView *)view {
	[self saveProgress];
	[super willMoveFromView:view];
}

#pragma mark - Voice and timing

- (NSTimeInterval)speak:(NSArray<NSString *> *)lines after:(NSTimeInterval)delay {
	return [self speak:lines after:delay each:nil];
}

// Chain voice lines one after another; a new call replaces any lines still queued. `each` runs
// as each line starts.
- (NSTimeInterval)speak:(NSArray<NSString *> *)lines after:(NSTimeInterval)delay each:(void (^)(NSUInteger i))each {
	NSMutableArray *steps = [NSMutableArray array];
	NSTimeInterval t = delay;
	if (delay > 0) [steps addObject:[SKAction waitForDuration:delay]];
	for (NSUInteger i = 0; i < lines.count; i++) {
		NSString *l = lines[i];
		[steps addObject:[SKAction runBlock:^{
			[EGSound say:l];
			if (each) each(i);
		}]];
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

- (NSArray<NSString *> *)praiseFor:(EGOutcome)o {
	if (o != EGOutcomeSolo || arc4random_uniform(3) != 0) return @[];
	return @[ @[ @"yay", @"great_job", @"wow" ][arc4random_uniform(3)] ];
}

// A bounce that keeps the node's own scale (EGScene's bounce assumes scale 1).
- (void)boop:(SKNode *)n scale:(CGFloat)s {
	[n removeActionForKey:@"boop"];
	CGFloat sx = n.xScale < 0 ? -s : s;
	n.xScale = sx;
	n.yScale = s;
	[n runAction:[SKAction sequence:@[
		[SKAction group:@[ [SKAction scaleXTo:sx * 1.2 duration:0.1], [SKAction scaleYTo:s * 1.2 duration:0.1] ]],
		[SKAction group:@[ [SKAction scaleXTo:sx * 0.94 duration:0.1], [SKAction scaleYTo:s * 0.94 duration:0.1] ]],
		[SKAction group:@[ [SKAction scaleXTo:sx duration:0.12], [SKAction scaleYTo:s duration:0.12] ]] ]] withKey:@"boop"];
}

#pragma mark - Rounds and activities

- (void)startRound {
	_actIndex = 0;
	[_met removeAllObjects];
	[self resetStars];
	static int sAutoCursor;
	for (int i = 0; i < kActsPerRound; i++) {
		if (_auto) { // each autoplay visit starts on the next activity
			_plan[i] = (EGAct)((sAutoCursor + i) % EGActCount);
			continue;
		}
		if (_deckPos >= EGActCount) [self shuffleDeckAvoiding:_plan count:i];
		_plan[i] = _deck[_deckPos++];
	}
	if (_auto) sAutoCursor++;
	_lastPlanned = _plan[kActsPerRound - 1];
	[self nextActivity];
}

// Activities come from a shuffled deck of all five: the first two rounds of a visit show all
// five, none repeats within a round or back to back, and none sits out more than two rounds.
// A new deck puts last any activity already in this round (or just played), and her name
// sled opens the first round of a visit.
- (void)shuffleDeckAvoiding:(const EGAct *)used count:(int)k {
	int order[EGActCount], m = 0;
	for (int i = 0; i < EGActCount; i++) order[i] = i;
	Shuffle(order, EGActCount);
	BOOL first = _rounds == 0 && _lastPlanned == EGActCount;
	if (first) _deck[m++] = EGActSled;
	for (int pass = 0; pass < 2; pass++)
		for (int i = 0; i < EGActCount; i++) {
			EGAct a = (EGAct)order[i];
			if (first && a == EGActSled) continue;
			BOOL avoid = a == _lastPlanned;
			for (int j = 0; j < k; j++) avoid |= used[j] == a;
			if ((pass == 1) == avoid) _deck[m++] = a;
		}
	_deckPos = 0;
}

- (void)nextActivity {
	if (_actIndex >= kActsPerRound) {
		[self celebrate];
		return;
	}
	EGAct a = _plan[_actIndex];
	[self showLayer:a];
	_act = a;
	_trial = 0;
	static const int kTrials[EGActCount] = { kSeats, 3, 1, 3, 3 };
	_trialsInAct = _auto ? 1 : kTrials[a];
	NSString *intro[EGActCount] = { @"animals_go_sled", @"animals_go_trees", @"animals_go_balloons", @"animals_go_feed", @"animals_go_mittens" };
	if (a == EGActSled) [self resetSled];
	if (a == EGActMittens) for (int i = 0; i < kSlots; i++) { _hangers[i].sprite.hidden = YES; _pairs[i].sprite.hidden = YES; }
	if (a == EGActTrees) [self arrangeSpots:2];
	__weak EGAnimalScene *ws = self;
	NSTimeInterval d = [self speak:@[ intro[a] ] after:0.4];
	[self flow:d + 0.1 run:^{ [ws nextTrial]; }];
}

- (void)showLayer:(EGAct)a {
	for (int i = 0; i < EGActCount; i++) {
		SKNode *l = _layers[i];
		[l removeAllActions];
		if (i == a) {
			l.hidden = NO;
			l.alpha = 0;
			[l runAction:[SKAction fadeInWithDuration:0.3]];
		} else if (!l.hidden) {
			__weak SKNode *wl = l;
			[l runAction:[SKAction sequence:@[ [SKAction fadeOutWithDuration:0.25], [SKAction runBlock:^{ wl.hidden = YES; }] ]]];
		}
	}
	BOOL snow = a == EGActSled || a == EGActMittens;
	if (snow && !_snow) {
		_snow = [self backdrop:[EGLetterArt snowfield]];
		_snow.zPosition = EGZBackground + 1;
		_snow.blendMode = SKBlendModeAlpha; // it cross-fades over the meadow
		_snow.alpha = 0;
	}
	[_snow removeAllActions];
	if (_snow) [_snow runAction:[SKAction fadeAlphaTo:snow ? 1 : 0 duration:0.4]];
}

- (void)nextTrial {
	switch (_act) {
		case EGActSled: [self startSledTrial]; break;
		case EGActTrees: [self startTreeTrial]; break;
		case EGActBalloons: [self startBalloons]; break;
		case EGActFeed: [self startFeedTrial]; break;
		case EGActMittens: [self startMittenTrial]; break;
		default: break;
	}
}

- (void)advance {
	_trial++;
	if (_act == EGActSled) {
		if (_seat >= kSeats) [self sledFinale];
		else [self startSledTrial];
		return;
	}
	if (_trial >= _trialsInAct) [self finishActivity];
	else [self nextTrial];
}

- (void)finishActivity {
	_accepting = NO;
	if (_act == EGActTrees)
		for (EGLtrSpot *s in _spots) {
			[self sink:s];
			[s.sign runAction:[SKAction scaleTo:0 duration:0.15]];
		}
	if (_act == EGActFeed) [self hideChoices];
	SKSpriteNode *star = _stars[MIN(_actIndex, kActsPerRound - 1)];
	star.color = EGRGB(255, 205, 50);
	star.alpha = 1;
	[star runAction:[SKAction sequence:@[ [SKAction scaleTo:1.3 duration:0.15], [SKAction scaleTo:0.85 duration:0.15] ]]];
	[self burstAt:star.position color:EGRGB(255, 220, 80) count:8];
	[EGSound play:@"sparkle"];
	_actIndex++;
	__weak EGAnimalScene *ws = self;
	[self flow:1.2 run:^{ [ws nextActivity]; }];
}

- (void)celebrate {
	_accepting = NO;
	_rounds++;
	[self saveProgress];
	if (!_auto) [[NSUserDefaults standardUserDefaults] synchronize];
	// A letter parade: the animals she met this round hop across the bottom.
	NSMutableArray<NSNumber *> *who = [NSMutableArray array];
	for (NSNumber *n in _met) if (![who containsObject:n] && who.count < kParade) [who addObject:n];
	while (who.count < kParade) [who addObject:@(arc4random_uniform(EGAnimalCount))];
	for (int i = 0; i < kParade; i++) {
		SKSpriteNode *a = _parade[i];
		[a removeAllActions];
		a.texture = [EGLetterArt animal:(EGAnimal)who[i].intValue];
		a.position = CGPointMake(-110 - i * 185, 40);
		a.hidden = NO;
		SKAction *hop = [SKAction sequence:@[ [SKAction moveByX:0 y:46 duration:0.22], [SKAction moveByX:0 y:-46 duration:0.22] ]];
		__weak SKSpriteNode *wa = a;
		[a runAction:[SKAction sequence:@[
			[SKAction group:@[ [SKAction moveByX:1350 + i * 185 y:0 duration:6.5], [SKAction repeatAction:hop count:14] ]],
			[SKAction runBlock:^{ wa.hidden = YES; }] ]]];
	}
	[self confetti];
	[self speak:@[ @"animals_round_done" ] after:0.8];
	__weak EGAnimalScene *ws = self;
	[self flow:7.0 run:^{ [ws startRound]; }];
}

#pragma mark - Trials (shared)

- (void)beginTrialScored:(BOOL)scored {
	_skill = _skills[_act];
	_scored = scored;
	_level = scored ? [_skill trialLevel] : _skill.level;
	if (_auto) _level = EGRand(_skill.minLevel, _skill.maxLevel); // exercise every difficulty
	_wrong = _reprompts = 0;
	_hintShown = _lock = _autoWrongDone = _accepting = NO;
	_lowerTrial = NO;
	_hintDelay = HintDelay(_level);
	[self clearHints];
}

- (void)openWith:(NSArray<NSString *> *)prompt before:(NSArray<NSString *> *)lead {
	_prompt = prompt;
	NSTimeInterval d = [self speak:[lead arrayByAddingObjectsFromArray:prompt] after:0.3];
	_accepting = YES;
	_sincePrompt = _idle = -d;
	if (_hintDelay == 0) [self showHint];
}

// Solo: right first time with no delayed hint (the instant hint at the lowest levels is part
// of the level). Hinted: one wrong try or the hint showed. Missed: two wrong tries, or she
// waited through both re-prompts.
- (EGOutcome)endTrial {
	_accepting = NO;
	_lock = NO;
	EGOutcome o = EGOutcomeSolo;
	if (_wrong >= 2 || _reprompts >= 2) o = EGOutcomeMissed;
	else if (_wrong || (_hintShown && _hintDelay > 0)) o = EGOutcomeHinted;
	if (_scored) {
		[_skill record:o];
		[self noteLetter:_target outcome:o];
	}
	[self clearHints];
	return o;
}

- (void)afterWrongSay:(NSArray<NSString *> *)lines {
	_lock = YES;
	__weak EGAnimalScene *ws = self;
	NSTimeInterval d = [self speak:lines after:0.35];
	[self flow:d run:^{
		EGAnimalScene *ss = ws;
		if (!ss || !ss->_accepting) return;
		ss->_lock = NO;
		[ss showHint];
		ss->_idle = -[ss speak:ss->_prompt after:0.1];
	}];
}

- (void)pulse:(SKSpriteNode *)g {
	g.hidden = NO;
	g.alpha = 0.7;
	[g runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction fadeAlphaTo:1 duration:0.6], [SKAction fadeAlphaTo:0.5 duration:0.6] ]]] withKey:@"pulse"];
}

- (void)unpulse:(SKSpriteNode *)g {
	[g removeActionForKey:@"pulse"];
	g.hidden = YES;
}

- (void)clearHints {
	for (EGLtrSpot *s in _spots) {
		[s.glow removeAllActions];
		s.glow.hidden = YES;
	}
	for (EGLtrPiece *p in _balloons) [self unpulse:p.glow];
	for (EGLtrPiece *p in _choices) [self unpulse:p.glow];
}

- (void)showHint {
	if (_hintShown) return;
	_hintShown = YES;
	[EGSound play:@"animals_glow" volume:0.6];
	if (_act == EGActTrees) {
		EGLtrSpot *t = _spots[_targetSpot];
		t.glow.position = CGPointMake(t.tree.position.x, kTreeY + kSignY);
		t.glow.hidden = NO;
		t.glow.alpha = 0.7;
		[t.glow runAction:[SKAction repeatActionForever:[SKAction sequence:@[
			[SKAction group:@[ [SKAction scaleTo:1.1 duration:0.6], [SKAction fadeAlphaTo:1 duration:0.6] ]],
			[SKAction group:@[ [SKAction scaleTo:0.9 duration:0.6], [SKAction fadeAlphaTo:0.6 duration:0.6] ]] ]]]];
		if (t.state == EGHidden) [self peek:t];
		[self bounce:t.sign];
	} else if (_act == EGActBalloons) {
		for (int i = 0; i < _balloonCount; i++)
			if (_balloons[i].letter == _target) [self pulse:_balloons[i].glow];
	} else if (_correct < (int)_choices.count) {
		EGLtrPiece *p = _choices[_correct];
		[self pulse:p.glow];
		[self boop:p.sprite scale:p.scale];
		if (_act == EGActSled) { // and the seat shows the letter's shape again
			EGLtrPiece *seat = _seats[_seat];
			seat.glyph.alpha = MAX(seat.glyph.alpha, 0.45);
		}
	}
}

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	_clock += dt;
	if (_act == EGActBalloons) [self moveBalloons:dt];
	if (!_accepting || _lock) return;
	_sincePrompt += dt;
	_idle += dt;
	if (!_hintShown && _hintDelay > 0 && _sincePrompt >= _hintDelay) [self showHint];
	if (_idle > 10 && _reprompts < 2 && !_drag && ![self speaking]) {
		_reprompts++;
		[self showHint];
		_idle = -[self speak:_prompt after:0];
	}
}

#pragma mark - Trees: find the letter

- (void)arrangeSpots:(int)n {
	_spacing = n == 4 ? 228 : (n == 3 ? 300 : 340);
	for (int i = 0; i < kMaxSpots; i++) {
		EGLtrSpot *s = _spots[i];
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
	_spotCount = n;
}

- (void)startTreeTrial {
	// A newly introduced letter gets an errorless, unscored first trial here.
	_treeIntro = _pendingNew && _trial == 0;
	[self beginTrialScored:!_treeIntro];
	char t;
	if (_treeIntro) {
		t = _pendingNew;
		_pendingNew = 0;
		[self addKnown:t];
		if (!_boxes[LetterKey(t)]) _boxes[LetterKey(t)] = @0;
		_hintDelay = 0;
		[self saveProgress];
	} else {
		t = [self pickKnownLetterClearOnly:NO];
	}
	_target = _lastLetter = t;
	int n = (int)Clamp(StochRound(2 + (_level - 1) / 3), 2, kMaxSpots);
	char opts[kMaxChoices + 1];
	[self options:opts count:n target:t lower:NO];
	int target = arc4random_uniform(n);
	opts[0] = opts[target];
	opts[target] = t;
	for (int i = 0; i < n; i++) {
		_treeLetters[i] = opts[i];
		_treeKinds[i] = RandomAnimalFor(opts[i], NO, i == target ? _lastAnimal : -1);
	}
	_lastAnimal = _treeKinds[target];
	[_met addObject:@(_treeKinds[target])];
	_targetSpot = target;
	_spotCount = n;
	for (EGLtrSpot *s in _spots) {
		[self sink:s];
		[s.sign runAction:[SKAction scaleTo:0 duration:0.15]];
	}
	__weak EGAnimalScene *ws = self;
	[self flow:0.35 run:^{ [ws presentTrees]; }];
}

- (void)presentTrees {
	int n = _spotCount;
	[self arrangeSpots:n];
	for (int i = 0; i < n; i++) {
		EGLtrSpot *s = _spots[i];
		s.kind = _treeKinds[i];
		s.letter = _treeLetters[i];
		s.animal.texture = [EGLetterArt animal:s.kind];
		s.glyph.texture = [EGLetterArt glyph:s.letter lower:NO];
		[s.sign runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.08 * i],
			[SKAction scaleTo:1.15 duration:0.16], [SKAction scaleTo:1 duration:0.1] ]]];
	}
	[EGSound play:@"animals_sign" volume:0.7];
	[self openWith:@[ LetterLine(@"find", _target) ] before:_treeIntro ? @[ @"animals_new_letter" ] : @[]];
}

- (void)lookAround:(EGLtrSpot *)s {
	CGFloat a = EGRand(0.1, 0.16);
	SKAction *look = [SKAction sequence:@[ [SKAction rotateToAngle:a duration:0.5], [SKAction rotateToAngle:-a duration:0.8],
		[SKAction rotateToAngle:0 duration:0.5], [SKAction waitForDuration:EGRand(0.4, 1.4)] ]];
	[s.animal runAction:[SKAction repeatActionForever:look] withKey:@"look"];
}

- (void)peek:(EGLtrSpot *)s {
	if (s.state == EGPeeking) return;
	s.state = EGPeeking;
	[s.animal removeAllActions];
	[EGSound play:@"slide" volume:0.3];
	SKAction *up = [SKAction moveToY:kPeekY duration:0.35];
	up.timingMode = SKActionTimingEaseOut;
	__weak EGAnimalScene *ws = self;
	__weak EGLtrSpot *wspot = s;
	[s.animal runAction:[SKAction sequence:@[ up, [SKAction runBlock:^{ [ws lookAround:wspot]; }] ]]];
}

- (void)sink:(EGLtrSpot *)s {
	[s.animal removeAllActions];
	s.animal.zRotation = 0;
	s.state = EGHidden;
	SKAction *down = [SKAction moveToY:kHiddenY duration:0.25];
	down.timingMode = SKActionTimingEaseIn;
	[s.animal runAction:down];
}

// Jump out and dance. `rest` is where the animal settles afterwards (kPopY = stays out).
- (void)pop:(EGLtrSpot *)s dances:(int)dances restAt:(CGFloat)rest {
	s.state = EGPopped;
	[s.animal removeAllActions];
	s.animal.zRotation = 0;
	[EGSound play:@"rustle" volume:0.5];
	[EGSound play:[NSString stringWithFormat:@"animals_%s", EGAnimalName(s.kind)]];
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
		__weak EGLtrSpot *wspot = s;
		[steps addObjectsFromArray:@[ [SKAction waitForDuration:0.3], down, [SKAction runBlock:^{
			EGLtrSpot *sp = wspot;
			if (!sp) return;
			sp.state = rest == kPeekY ? EGPeeking : EGHidden;
			if (sp.state == EGPeeking) [ws lookAround:sp];
		}] ]];
	}
	[s.animal runAction:[SKAction sequence:steps]];
}

- (EGLtrSpot *)spotAt:(CGPoint)p {
	if (p.y > 560) return nil;
	for (int i = 0; i < _spotCount; i++) {
		EGLtrSpot *s = _spots[i];
		if (s.active && fabs(p.x - s.tree.position.x) < _spacing / 2) return s;
	}
	return nil;
}

- (BOOL)treeTouch:(CGPoint)p {
	EGLtrSpot *s = [self spotAt:p];
	if (!s) return NO;
	if (!_accepting) {
		// Between trials, popped friends giggle and make their sound.
		if (s.state == EGPopped && ![self speaking]) {
			[self bounce:s.animal];
			[EGSound play:@"giggle"];
			[EGSound play:[NSString stringWithFormat:@"animals_%s", EGAnimalName(s.kind)] volume:0.8];
			[self speak:@[ Line(@"says", s.kind) ] after:0.4];
			return YES;
		}
		[self wiggle:s.tree];
		[EGSound play:@"rustle" volume:0.4];
		return YES;
	}
	if ([_spots indexOfObject:s] == (NSUInteger)_targetSpot) {
		EGOutcome o = [self endTrial];
		[self removeActionForKey:@"animals_voice"];
		[self pop:s dances:4 restAt:kPopY];
		[EGSound play:@"sparkle" volume:0.7];
		[self bounce:s.sign];
		[self burstAt:CGPointMake(s.tree.position.x, kPopY + 120) color:[self randomBrightColor] count:10];
		NSMutableArray *lines = [NSMutableArray arrayWithObject:Line(@"is", s.kind)];
		if (s.letter != 'E' && IsNameLetter(s.letter) && arc4random_uniform(2) == 0) [lines addObject:@"animals_in_name"];
		[lines addObjectsFromArray:[self praiseFor:o]];
		NSTimeInterval d = [self speak:lines after:0.6];
		__weak EGAnimalScene *ws = self;
		[self flow:MAX(d, 2.4) + 0.4 run:^{ [ws advance]; }];
	} else if (_lock || s.state == EGPopped) {
		[self bounce:s.animal];
	} else {
		// The wrong friend pops out happily and names its own letter; then the hint.
		_wrong++;
		[self pop:s dances:2 restAt:kHiddenY];
		[self burstAt:CGPointMake(s.tree.position.x, kPopY + 120) color:[self randomBrightColor] count:5];
		[self afterWrongSay:@[ Line(@"is", s.kind) ]];
	}
	return YES;
}

#pragma mark - Balloons: pop every balloon with the letter

- (void)startBalloons {
	[self beginTrialScored:YES];
	_target = _lastLetter = [self pickKnownLetterClearOnly:NO];
	CGFloat L = _level;
	_balloonCount = (int)Clamp(StochRound(4 + (L - 1) * 0.55), 4, kMaxBalloons);
	_popsLeft = _auto ? 2 : (int)Clamp(StochRound(2 + (L - 1) * 0.22), 2, 4);
	_balloonSpeed = 32 + L * 5;
	_balloonScale = _balloonCount > 6 ? 0.8 : 0.92;
	char opts[kMaxChoices + 1];
	[self options:opts count:(int)Clamp(StochRound(2 + L / 3), 2, kMaxChoices) target:_target lower:NO];
	_decoyCount = 0;
	for (int i = 1; opts[i]; i++) _decoys[_decoyCount++] = opts[i];
	int lanes[kMaxBalloons];
	for (int i = 0; i < _balloonCount; i++) lanes[i] = i;
	Shuffle(lanes, _balloonCount);
	// Spread them up the screen. Two targets start in view (or just below it).
	CGFloat ys[kMaxBalloons];
	BOOL isTarget[kMaxBalloons] = {NO};
	for (int i = 0; i < _balloonCount; i++) ys[i] = -130 + fmod(i * 0.618 + 0.2, 1.0) * 760;
	for (int pass = 0, targets = 0; pass < 2; pass++)
		for (int i = 0; i < _balloonCount && targets < MIN(_popsLeft, 2); i++)
			if (!isTarget[i] && (pass ? ys[i] < 450 : ys[i] > 40 && ys[i] < 450)) { isTarget[i] = YES; targets++; }
	for (int i = 0; i < kMaxBalloons; i++) {
		EGLtrPiece *b = _balloons[i];
		[b.sprite removeAllActions];
		_live[i] = i < _balloonCount;
		b.sprite.hidden = !_live[i];
		if (!_live[i]) continue;
		_laneX[i] = 200 + (lanes[i] + 0.5) * (760.0 / _balloonCount);
		_speed[i] = _balloonSpeed * EGRand(0.85, 1.15);
		_phase[i] = EGRand(0, 6.2);
		[self dressBalloon:i target:isTarget[i]];
		b.sprite.position = CGPointMake(_laneX[i], ys[i]);
	}
	[self openWith:@[ LetterLine(@"pop", _target) ] before:@[]];
}

- (void)dressBalloon:(int)i target:(BOOL)isTarget {
	EGLtrPiece *b = _balloons[i];
	char c = isTarget || !_decoyCount ? _target : _decoys[arc4random_uniform(_decoyCount)];
	[self setPiece:b letter:c lower:NO];
	b.sprite.color = [self pastel];
	b.sprite.colorBlendFactor = 0.8;
	b.sprite.xScale = b.sprite.yScale = _balloonScale;
	b.sprite.alpha = 1;
	b.sprite.zRotation = 0;
	if (isTarget && _hintShown && _accepting) [self pulse:b.glow]; else [self unpulse:b.glow];
}

- (void)respawnBalloon:(int)i {
	int visible = 0;
	for (int k = 0; k < _balloonCount; k++)
		if (k != i && _live[k] && _balloons[k].letter == _target && _balloons[k].sprite.position.y < 700) visible++;
	BOOL target = _popsLeft > 0 && visible < MIN(_popsLeft, 2);
	[self dressBalloon:i target:target];
	_balloons[i].sprite.position = CGPointMake(_laneX[i], -130 - EGRand(0, 120));
	_balloons[i].sprite.hidden = NO;
	_live[i] = YES;
}

- (void)moveBalloons:(CGFloat)dt {
	for (int i = 0; i < _balloonCount; i++) {
		if (!_live[i]) continue;
		SKSpriteNode *s = _balloons[i].sprite;
		CGFloat y = s.position.y + _speed[i] * dt;
		s.position = CGPointMake(_laneX[i] + sin(_clock * 0.9 + _phase[i]) * 16, y);
		if (y > 768 + 130) [self respawnBalloon:i];
	}
}

- (int)balloonAt:(CGPoint)p {
	int best = -1;
	CGFloat bestD = 80 * _balloonScale;
	for (int i = 0; i < _balloonCount; i++) {
		if (!_live[i]) continue;
		CGPoint c = _balloons[i].sprite.position;
		CGFloat d = EGDist(p, CGPointMake(c.x, c.y + 31 * _balloonScale));
		if (d < bestD) { bestD = d; best = i; }
	}
	return best;
}

- (BOOL)balloonTouch:(CGPoint)p {
	int i = [self balloonAt:p];
	if (i < 0) return NO;
	EGLtrPiece *b = _balloons[i];
	if (_accepting && b.letter == _target) {
		_live[i] = NO;
		[EGSound play:@"pop"];
		[self burstAt:b.sprite.position color:b.sprite.color count:8];
		__weak EGAnimalScene *ws = self;
		[b.sprite runAction:[SKAction sequence:@[
			[SKAction group:@[ [SKAction scaleTo:_balloonScale * 1.4 duration:0.1], [SKAction fadeOutWithDuration:0.1] ]],
			[SKAction runBlock:^{ [ws respawnBalloon:i]; }] ]]];
		_popsLeft--;
		if (_popsLeft > 0) {
			[self speak:@[ LetterLine(@"l", _target) ] after:0];
			return YES;
		}
		EGOutcome o = [self endTrial];
		NSArray *lines = [@[ LetterLine(@"l", _target), @"animals_pop_done" ] arrayByAddingObjectsFromArray:[self praiseFor:o]];
		NSTimeInterval d = [self speak:lines after:0.1];
		[self flow:d + 0.4 run:^{ [ws advance]; }];
		return YES;
	}
	[self wiggle:b.sprite];
	[EGSound play:@"boing" volume:0.5];
	if (_accepting && !_lock) {
		_wrong++;
		[self afterWrongSay:@[ LetterLine(@"that", b.letter) ]];
	}
	return YES;
}

#pragma mark - Choice activities (feed, mittens, sled)

- (void)hideChoices {
	for (EGLtrPiece *p in _choices) {
		[p.sprite removeAllActions];
		p.sprite.hidden = YES;
	}
}

// Lay out n pieces in a row and pop them in.
- (void)dealChoices:(NSArray<EGLtrPiece *> *)pieces count:(int)n letters:(const char *)letters lower:(BOOL)lower at:(CGPoint *)spots {
	[self hideChoices];
	_choices = pieces;
	_choiceCount = n;
	for (int i = 0; i < (int)pieces.count; i++) {
		EGLtrPiece *p = pieces[i];
		[p.sprite removeAllActions];
		[self unpulse:p.glow];
		p.sprite.hidden = i >= n;
		if (i >= n) continue;
		[self setPiece:p letter:letters[i] lower:lower];
		p.home = spots[i];
		p.sprite.position = spots[i];
		p.sprite.zRotation = 0;
		p.sprite.alpha = 1;
		p.sprite.zPosition = 5;
		p.sprite.xScale = p.sprite.yScale = 0;
		[p.sprite runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.07 * i],
			[SKAction scaleTo:p.scale * 1.12 duration:0.15], [SKAction scaleTo:p.scale duration:0.1] ]]];
	}
	[EGSound play:@"animals_sign" volume:0.6];
}

// Shuffle letters so the target (letters[0]) lands at a random index; returns that index.
static int PlaceTarget(char *letters, int n) {
	int at = arc4random_uniform(n);
	char t = letters[0];
	letters[0] = letters[at];
	letters[at] = t;
	return at;
}

- (CGPoint)dropTarget {
	switch (_act) {
		case EGActFeed: return kMouth;
		case EGActMittens: return _pairs[_slot].sprite.position;
		case EGActSled: {
			CGPoint s = _seats[MIN(_seat, kSeats - 1)].sprite.position;
			return CGPointMake(_sled.position.x + s.x, _sled.position.y + s.y);
		}
		default: return CGPointZero;
	}
}

// Where the question's picture is: the hungry animal, the mitten on the line, the sled seats.
- (CGPoint)promptPoint {
	switch (_act) {
		case EGActFeed: return CGPointMake(kFeederAt.x, kFeederAt.y + 150);
		case EGActMittens: return _hangers[_slot].sprite.position;
		default: return CGPointMake(kSledAt.x - 25, kSledAt.y + kSeatY);
	}
}

// Tapping the question's picture says the question again.
- (BOOL)promptHit:(CGPoint)p {
	CGPoint c = [self promptPoint];
	switch (_act) {
		case EGActFeed: return EGDist(p, c) < 140;
		case EGActMittens: return EGDist(p, c) < 80;
		case EGActSled: return fabs(p.y - c.y) < 70 && fabs(p.x - c.x) < 340;
		default: return NO;
	}
}

- (SKNode *)promptNode {
	switch (_act) {
		case EGActFeed: return _feeder;
		case EGActMittens: return _hangers[_slot].sprite;
		default: return _seats[MIN(_seat, kSeats - 1)].sprite;
	}
}

- (BOOL)choiceTouch:(UITouch *)touch at:(CGPoint)p {
	if (_drag || !_accepting) return NO;
	if ([self promptHit:p]) {
		[self boop:[self promptNode] scale:_act == EGActFeed ? kFeederScale : (_act == EGActMittens ? kMittenScale : 1)];
		if (!_lock && ![self speaking]) _idle = -[self speak:_prompt after:0];
		return YES;
	}
	EGLtrPiece *hit = nil;
	CGFloat best = 85;
	for (int i = 0; i < _choiceCount; i++) {
		EGLtrPiece *c = _choices[i];
		CGFloat d = EGDist(p, c.sprite.position);
		if (!c.sprite.hidden && d < best) { best = d; hit = c; }
	}
	if (!hit) return NO;
	if (_lock) {
		[self wiggle:hit.sprite];
		return YES;
	}
	_drag = hit;
	_dragTouch = touch;
	_dragStart = p;
	_dragOffset = CGPointMake(hit.sprite.position.x - p.x, hit.sprite.position.y - p.y);
	_dragMoved = NO;
	[hit.sprite removeAllActions];
	hit.sprite.zPosition = 20;
	hit.sprite.xScale = hit.sprite.yScale = hit.scale * 1.08;
	[EGSound play:@"tap" volume:0.5];
	return YES;
}

- (void)touchMoved:(UITouch *)touch at:(CGPoint)p {
	if (!_drag || touch != _dragTouch) return;
	if (EGDist(p, _dragStart) > 18) _dragMoved = YES;
	_drag.sprite.position = CGPointMake(p.x + _dragOffset.x, p.y + _dragOffset.y);
}

- (void)touchEnded:(UITouch *)touch at:(CGPoint)p {
	if (!_drag || touch != _dragTouch) return;
	EGLtrPiece *d = _drag;
	_drag = nil;
	_dragTouch = nil;
	d.sprite.zPosition = 5;
	d.sprite.xScale = d.sprite.yScale = d.scale;
	// A tap answers; a drag answers only when dropped on the target.
	BOOL dropped = _dragMoved;
	if (!_accepting || _lock || (dropped && EGDist(d.sprite.position, [self dropTarget]) > 170)) {
		[self sendHome:d];
		return;
	}
	if (d == _choices[_correct]) [self choiceRight:d];
	else [self choiceWrong:d dragged:dropped];
}

- (void)sendHome:(EGLtrPiece *)p {
	SKAction *m = [SKAction moveTo:p.home duration:0.3];
	m.timingMode = SKActionTimingEaseOut;
	[p.sprite runAction:m];
}

- (void)choiceRight:(EGLtrPiece *)p {
	EGOutcome o = [self endTrial];
	SKAction *fly = [SKAction moveTo:[self dropTarget] duration:0.3];
	fly.timingMode = SKActionTimingEaseOut;
	NSMutableArray *lines = [NSMutableArray array];
	__weak EGAnimalScene *ws = self;
	__weak EGLtrPiece *wp = p;
	dispatch_block_t land = nil;
	if (_act == EGActFeed) {
		[lines addObject:Line(@"is", _feedAnimal)];
		land = ^{
			EGAnimalScene *ss = ws;
			if (!ss) return;
			wp.sprite.hidden = YES;
			[EGSound play:@"munch"];
			[EGSound play:[NSString stringWithFormat:@"animals_%s", EGAnimalName(ss->_feedAnimal)]];
			[ss boop:ss->_feeder scale:kFeederScale];
			[ss burstAt:kMouth color:EGRGB(245, 200, 120) count:6 texture:[EGArt dot] spread:90];
		};
	} else if (_act == EGActMittens) {
		[lines addObject:LetterLine(p.lower ? @"pair" : @"same", _target)];
		EGLtrPiece *pair = _pairs[_slot];
		land = ^{
			EGAnimalScene *ss = ws;
			if (!ss) return;
			wp.sprite.hidden = YES;
			[ss setPiece:pair letter:wp.letter lower:wp.lower];
			pair.sprite.color = wp.sprite.color;
			pair.sprite.hidden = NO;
			pair.sprite.alpha = 1;
			[ss boop:pair.sprite scale:kMittenScale];
			[ss boop:ss->_hangers[ss->_slot].sprite scale:kMittenScale];
			[EGSound play:@"sparkle" volume:0.7];
			[ss burstAt:CGPointMake(kSlotX[ss->_slot], kLineY - 80) color:[ss randomBrightColor] count:8];
		};
	} else {
		[lines addObject:LetterLine(@"l", _target)];
		EGLtrPiece *seat = _seats[_seat];
		_seat++;
		land = ^{
			EGAnimalScene *ss = ws;
			if (!ss) return;
			wp.sprite.hidden = YES;
			[seat.glyph removeAllActions];
			seat.glyph.alpha = 1;
			[seat.sprite removeActionForKey:@"current"];
			[ss boop:seat.sprite scale:1];
			[EGSound play:@"animals_sign"];
			CGPoint at = [seat.sprite.parent convertPoint:seat.sprite.position toNode:ss];
			[ss burstAt:at color:[ss randomBrightColor] count:6];
		};
	}
	[p.sprite runAction:[SKAction sequence:@[ fly, [SKAction runBlock:land] ]]];
	[lines addObjectsFromArray:[self praiseFor:o]];
	NSTimeInterval d = [self speak:lines after:0.4];
	[self flow:MAX(d, 1.6) + 0.3 run:^{ [ws advance]; }];
}

- (void)choiceWrong:(EGLtrPiece *)p dragged:(BOOL)dragged {
	_wrong++;
	if (dragged) {
		[self sendHome:p];
	} else { // a little hop toward the target, then home
		CGPoint t = [self dropTarget], h = p.home;
		CGPoint mid = CGPointMake(h.x + (t.x - h.x) * 0.3, h.y + (t.y - h.y) * 0.3);
		[p.sprite runAction:[SKAction sequence:@[ [SKAction moveTo:mid duration:0.18], [SKAction moveTo:h duration:0.25] ]]];
	}
	[self wiggle:p.sprite];
	if (_act == EGActFeed) [self wiggle:_feeder];        // "not that one"
	if (_act == EGActMittens) [self wiggle:_hangers[_slot].sprite];
	NSMutableArray *lines = [NSMutableArray arrayWithObject:LetterLine(@"that", p.letter)];
	if (_act == EGActFeed && _wrong >= 2) _prompt = @[ Line(@"is", _feedAnimal) ];       // give the answer
	if (_act == EGActSled) _prompt = @[ LetterLine(@"find", _target) ];                  // name the letter
	if (_act == EGActMittens && _wrong >= 2 && _lowerTrial) _prompt = @[ LetterLine(@"pair", _target) ];
	[self afterWrongSay:lines];
}

#pragma mark - Feed: what does it start with?

- (void)startFeedTrial {
	[self beginTrialScored:YES];
	_target = _lastLetter = [self pickKnownLetterClearOnly:YES];
	_feedAnimal = RandomAnimalFor(_target, YES, _lastAnimal);
	_lastAnimal = _feedAnimal;
	[_met addObject:@(_feedAnimal)];
	int n = (int)Clamp(StochRound(2 + (_level - 1) * 0.25), 2, 4);
	char letters[kMaxChoices + 1];
	[self options:letters count:n target:_target lower:NO];
	_correct = PlaceTarget(letters, n);
	CGPoint spots[4];
	for (int i = 0; i < n; i++) spots[i] = CGPointMake(735 + (i - (n - 1) / 2.0) * 135, 200);
	// The next hungry friend hops up onto the stump.
	[_feeder removeAllActions];
	_feeder.zRotation = 0;
	_feeder.xScale = _feeder.yScale = kFeederScale;
	EGAnimal next = _feedAnimal;
	SKAction *down = [SKAction moveToY:-320 duration:_feeder.position.y > -300 ? 0.25 : 0];
	SKAction *up = [SKAction moveToY:kFeederAt.y duration:0.35];
	up.timingMode = SKActionTimingEaseOut;
	__weak SKSpriteNode *wf = _feeder;
	[_feeder runAction:[SKAction sequence:@[ down, [SKAction runBlock:^{ wf.texture = [EGLetterArt animal:next]; }], up ]]];
	[self dealChoices:_cookies count:n letters:letters lower:NO at:spots];
	__weak EGAnimalScene *ws = self;
	[self flow:0.55 run:^{
		EGAnimalScene *ss = ws;
		[EGSound play:[NSString stringWithFormat:@"animals_%s", EGAnimalName(next)] volume:0.7];
		[ss openWith:@[ Line(@"starts", next) ] before:@[]];
	}];
}

#pragma mark - Mittens: find the match

- (void)startMittenTrial {
	[self beginTrialScored:YES];
	_slot = MIN(_trial, kSlots - 1);
	// Lowercase comes in from the middle levels; c o s w p look like their capitals, so those
	// come first.
	_lowerTrial = EGRand(0, 1) < Clamp((_level - 4) / 4, 0, 0.7);
	_target = _lastLetter = (_lowerTrial && _level < 7) ? [self pickLetterFrom:"COSWP" clearOnly:NO] : [self pickKnownLetterClearOnly:NO];
	int n = (int)Clamp(StochRound(2 + (_level - 1) * 0.3), 2, 4);
	char letters[kMaxChoices + 1];
	[self options:letters count:n target:_target lower:_lowerTrial];
	_correct = PlaceTarget(letters, n);
	CGPoint spots[4];
	for (int i = 0; i < n; i++) spots[i] = CGPointMake(512 + (i - (n - 1) / 2.0) * 200, 200);
	EGLtrPiece *h = _hangers[_slot];
	[self setPiece:h letter:_target lower:NO];
	h.sprite.color = [self pastel];
	h.sprite.hidden = NO;
	h.sprite.xScale = h.sprite.yScale = 0;
	[h.sprite runAction:[SKAction sequence:@[ [SKAction scaleTo:kMittenScale * 1.15 duration:0.18], [SKAction scaleTo:kMittenScale duration:0.1] ]]];
	[self dealChoices:_mittens count:n letters:letters lower:_lowerTrial at:spots];
	for (int i = 0; i < n; i++) _mittens[i].sprite.color = [self pastel];
	[self openWith:@[ LetterLine(_lowerTrial ? @"little" : @"another", _target) ] before:@[]];
}

#pragma mark - Sled: spell E-M-B-E-R

- (void)resetSled {
	[_sled removeAllActions];
	_sled.position = kSledAt;
	_sled.alpha = 1;
	_seat = _auto ? 3 : 0; // autoplay skips ahead to reach the finale
	for (int i = 0; i < kSeats; i++) {
		EGLtrPiece *s = _seats[i];
		[s.sprite removeAllActions];
		[s.glyph removeAllActions];
		s.sprite.xScale = s.sprite.yScale = 1;
		s.glyph.alpha = i < _seat ? 1 : 0;
	}
}

- (void)startSledTrial {
	[self beginTrialScored:YES];
	_target = kName[_seat];
	CGFloat L = _level;
	// Faint letters in the seats show the shapes at first and fade out as she improves.
	CGFloat ghost = Clamp(0.55 - (L - 1) * 0.09, 0, 0.55);
	for (int i = _seat; i < kSeats; i++) _seats[i].glyph.alpha = ghost;
	SKSpriteNode *cur = _seats[_seat].sprite;
	[cur runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction scaleTo:1.08 duration:0.5], [SKAction scaleTo:1 duration:0.5] ]]] withKey:@"current"];
	// At the top she says what comes next herself.
	BOOL recall = EGRand(0, 1) < Clamp((L - 7) / 3, 0, 1) * 0.7;
	int n = 1 + (int)Clamp(StochRound(1 + (L - 1) * 0.4), 1, kMaxChoices - 1);
	char letters[kMaxChoices + 1];
	[self options:letters count:n target:_target lower:NO];
	_correct = PlaceTarget(letters, n);
	int cells[10];
	for (int i = 0; i < 10; i++) cells[i] = i;
	Shuffle(cells, 10);
	CGPoint spots[kMaxChoices];
	for (int i = 0; i < n; i++)
		spots[i] = CGPointMake(150 + (cells[i] % 5) * 180 + EGRand(-20, 20), (cells[i] < 5 ? 225 : 90) + EGRand(-10, 10));
	[self dealChoices:_blocks count:n letters:letters lower:NO at:spots];
	[self openWith:@[ recall ? @"animals_sled_next" : LetterLine(@"find", _target) ] before:@[]];
}

- (void)sledFinale {
	_accepting = NO;
	[self hideChoices];
	NSMutableArray *lines = [NSMutableArray array];
	for (int i = 0; i < kSeats; i++) [lines addObject:LetterLine(@"l", kName[i])];
	[lines addObject:@"animals_spells_ember"];
	__weak EGAnimalScene *ws = self;
	NSTimeInterval d = [self speak:lines after:0.5 each:^(NSUInteger i) {
		EGAnimalScene *ss = ws;
		if (!ss) return;
		if (i < kSeats) {
			[ss boop:ss->_seats[i].sprite scale:1];
		} else {
			[EGSound play:@"animals_bells"];
			for (EGLtrPiece *s in ss->_seats) [ss boop:s.sprite scale:1];
		}
	}];
	SKAction *go = [SKAction moveToX:1500 duration:1.6];
	go.timingMode = SKActionTimingEaseIn;
	[_sled runAction:[SKAction sequence:@[ [SKAction waitForDuration:d], go ]]];
	[self after:d run:^{ [ws burstAt:CGPointMake(600, 420) color:EGRGB(255, 220, 80) count:12]; }];
	[self flow:d + 1.4 run:^{ [ws finishActivity]; }];
}

#pragma mark - Input

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	_idle = 0;
	switch (_act) {
		case EGActTrees: return [self treeTouch:p];
		case EGActBalloons: return [self balloonTouch:p];
		case EGActFeed: case EGActMittens: case EGActSled: return [self choiceTouch:touch at:p];
		default: return NO;
	}
}

#pragma mark - Autoplay

// Soak test: each visit starts on the next activity and cycles levels; about half the trials
// get one wrong answer first, some wait for the delayed hint, and choices are both tapped and
// dragged.
- (void)autoPlayStep {
	if (!_accepting) {
		if (_act == EGActTrees && _spotCount && arc4random_uniform(3) == 0)
			[self simulateTapAt:CGPointMake(_spots[arc4random_uniform(_spotCount)].tree.position.x, EGRand(150, 500))];
		return;
	}
	if (_lock || _drag) return;
	if (_hintDelay > 0 && !_hintShown && _trial % 3 == 1 && _sincePrompt < _hintDelay + 0.5) return;
	BOOL wrong = !_autoWrongDone && arc4random_uniform(2) == 0;
	_autoWrongDone = YES;
	if (_act == EGActTrees) {
		int i = wrong ? (_targetSpot + 1 + arc4random_uniform(_spotCount - 1)) % _spotCount : _targetSpot;
		[self simulateTapAt:CGPointMake(_spots[i].tree.position.x, EGRand(150, 500))];
	} else if (_act == EGActBalloons) {
		_autoWrongDone = NO; // decide again on the next step; balloons keep moving
		for (int i = 0; i < _balloonCount; i++) {
			EGLtrPiece *b = _balloons[i];
			CGPoint c = b.sprite.position;
			if (!_live[i] || c.y < 80 || c.y > 640 || (b.letter == _target) == wrong) continue;
			if (wrong) _autoWrongDone = YES;
			[self simulateTapAt:CGPointMake(c.x, c.y + 31 * _balloonScale)];
			return;
		}
	} else {
		if (arc4random_uniform(8) == 0) {
			[self simulateTapAt:[self promptPoint]];
			return;
		}
		int i = wrong ? (_correct + 1 + arc4random_uniform(_choiceCount - 1)) % _choiceCount : _correct;
		CGPoint from = _choices[i].sprite.position, to = [self dropTarget];
		if (wrong || arc4random_uniform(2)) {
			[self simulateTapAt:from];
		} else {
			[self touchBegan:nil at:from];
			[self touchMoved:nil at:CGPointMake((from.x + to.x) / 2, (from.y + to.y) / 2 + 60)];
			[self touchMoved:nil at:to];
			[self touchEnded:nil at:to];
		}
	}
}

@end

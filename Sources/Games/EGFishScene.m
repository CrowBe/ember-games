#import "EGFishScene.h"
#import "EGSkill.h"

// Feed the Fish: colours, attribute words, combined descriptions, counting, sorting, and mixing.
// A voice asks for a fish ("Feed the yellow fish, with red stripes!"); the child taps it.
// Difficulty is four EGSkill handicaps (fish.find, fish.count, fish.sort, fish.mix): each trial
// is built from a continuous level, so the number of attributes, fish, near-miss distractors,
// and the hint delay all creep up in small steps. Wrong taps are never punished: the fish still
// munches, the voice names what she picked ("That fish has blue stripes!"), and hints escalate
// from a repeat and a picture in the bubble to a glow on the right fish. See docs/design/fish.md.

// BEGIN MODEL (plain C: tools/test_fish.sh compiles this part on Linux)

typedef NS_ENUM(int, EGFishSize) { EGSizeNormal, EGSizeBig, EGSizeSmall };
typedef NS_ENUM(int, EGPattern) { EGPlain, EGStripes, EGSpots };
typedef NS_ENUM(int, EGTaskKind) { EGTaskFind, EGTaskCount, EGTaskSort, EGTaskMix };

enum {
	cRed, cOrange, cYellow, cGreen, cBlue, cPurple, cPink, cBrown, cGrey, cBlack, cWhite,
	cLightBlue, cDarkBlue, cLightGreen, cDarkGreen, cLightPurple, cDarkPurple, kColorCount
};
static const int kBasicCount = cWhite + 1;

typedef struct { const char *name; CGFloat r, g, b; } EGFishColor;
static const EGFishColor kColors[kColorCount] = {
	{"red", 232, 60, 60}, {"orange", 255, 140, 30}, {"yellow", 255, 218, 40}, {"green", 60, 180, 75},
	{"blue", 45, 105, 235}, {"purple", 145, 75, 215}, {"pink", 255, 135, 195}, {"brown", 135, 82, 45},
	{"grey", 150, 152, 162}, {"black", 38, 38, 46}, {"white", 252, 252, 252},
	{"light_blue", 150, 215, 255}, {"dark_blue", 22, 40, 140}, {"light_green", 165, 235, 130},
	{"dark_green", 20, 100, 45}, {"light_purple", 205, 165, 250}, {"dark_purple", 85, 30, 130} };

// Colours she is least sure of; the first rung asks for these two times in three.
static const int kUncommon[] = { cOrange, cPink, cBrown, cGrey, cBlack, cWhite };
// Body colours that have size, pattern, two-step, and count voice lines.
static const int kBody[] = { cRed, cOrange, cYellow, cGreen, cBlue, cPink };
static const int kBodyCount = sizeof kBody / sizeof kBody[0];
// Colours stripes and spots come in ("the fish with red stripes").
static const int kPatternColors[] = { cRed, cYellow, cGreen, cBlue, cPink, cWhite, cBlack };
static const int kPatternColorCount = sizeof kPatternColors / sizeof kPatternColors[0];
// Neighbouring colours a child is most likely to confuse (near-miss distractors).
static const int kNear[kBasicCount][3] = {
	{cOrange, cPink, cPurple}, {cRed, cYellow, cBrown}, {cOrange, cWhite, cGreen}, {cYellow, cBlue, cBrown},
	{cPurple, cGreen, cGrey}, {cPink, cBlue, cRed}, {cRed, cPurple, cWhite}, {cOrange, cBlack, cRed},
	{cWhite, cBlack, cBlue}, {cGrey, cBrown, cPurple}, {cGrey, cYellow, cPink} };
// Light, dark, and the plain hue (never shown next to its shades: "blue" would be ambiguous).
static const int kShades[3][3] = { {cLightBlue, cDarkBlue, cBlue}, {cLightGreen, cDarkGreen, cGreen},
	{cLightPurple, cDarkPurple, cPurple} };
// Bodies for "same shell" sorting; their patterns are white.
static const int kSortMatchColors[] = { cRed, cOrange, cGreen, cBlue, cPurple };

typedef struct { int a, b, result; } EGMix;
static const EGMix kMixes[] = { {cBlue, cYellow, cGreen}, {cRed, cYellow, cOrange}, {cRed, cBlue, cPurple},
	{cRed, cWhite, cPink}, {cBlack, cWhite, cGrey}, {cBlue, cWhite, cLightBlue} };
static const int kMixCount = sizeof kMixes / sizeof kMixes[0];

// The find ladder: what a prompt names, from one colour word up to four attributes.
enum {
	kRungColour = 1,        // "Feed the orange fish!"           far colours
	kRungNear,              // "Feed the red fish!"              near colours, patterns as noise
	kRungShade,             // "Feed the light blue fish!"       the other shade is on screen
	kRungSize,              // "Feed the big blue fish!"
	kRungPattern,           // "Feed the spotty fish!"
	kRungColourPattern,     // "Feed the blue fish, with stripes!"
	kRungPatternColour,     // "Feed the fish, with red stripes!"   a red fish is the lure
	kRungTwoColour,         // "Feed the yellow fish, with red stripes!"   and the swapped fish
	kRungSizeColourPattern, // "Feed the small blue fish, with spots!"
	kRungTwoStep,           // "Feed the big fish, then the spotty fish!"
	kRungAll,               // "Feed the big yellow fish, with red stripes!"
	kRungMax = kRungAll
};
// Sorting rules, one per round.
enum { kSortColour2 = 1, kSortColour3, kSortSize, kSortPattern, kSortMatch, kSortMax = kSortMatch };

static const int kMaxFish = 7;
static const int kMaxClips = 2;

// A fish's look. pcolor is the stripe/spot colour (-1 when plain). In a wanted look, -1 = any.
typedef struct { int color, size, pattern, pcolor; } EGLook;
static EGLook Look(int c, int s, int p, int q) { return (EGLook){ c, s, p, p == EGPlain ? -1 : q }; }
static const EGLook kAny = { -1, -1, -1, -1 };
static BOOL Matches(EGLook l, EGLook want) {
	return (want.color < 0 || l.color == want.color) && (want.size < 0 || l.size == want.size)
		&& (want.pattern < 0 || l.pattern == want.pattern) && (want.pcolor < 0 || l.pcolor == want.pcolor);
}

typedef char EGClip[32];

typedef struct {
	EGTaskKind kind;
	int rung;               // find: the ladder rung; sort: the rule
	CGFloat sim;            // 0..1: how far into its rung (more fish, closer distractors)
	int nSteps;             // find: 1, or 2 for "X, then Y"
	EGLook want[2];         // find/count/mix: the fish to feed (per step)
	int need;               // count: how many to feed
	int nFish;
	EGLook fish[kMaxFish];
	int nHomes;             // sort: each home takes the fish matching its look
	EGLook homes[3];
	int mix;                // index into kMixes, or -1
	CGFloat hintDelay;      // seconds of quiet before the first hint
	CGFloat revealDelay;    // mix: seconds before the octopus shows the answer
	int nClips;             // the prompt, played back to back (two-step: one clip per step)
	EGClip clips[kMaxClips];
} EGTask;

static int RandInt(int n) { return n <= 1 ? 0 : (int)arc4random_uniform((uint32_t)n); }
static CGFloat Rand01(void) { return arc4random_uniform(1000000) / 1000000.0; }
static CGFloat Clamp01(CGFloat x) { return x < 0 ? 0 : x > 1 ? 1 : x; }
static int ClampInt(int x, int lo, int hi) { return x < lo ? lo : x > hi ? hi : x; }
static int RoundInt(CGFloat x) { return (int)floor(x + 0.5); }
static int OtherSize(int s) { return s == EGSizeBig ? EGSizeSmall : EGSizeBig; }
static int RandomSize(void) { return RandInt(2) ? EGSizeBig : EGSizeSmall; }
static int RandomPattern(void) { return RandInt(2) ? EGStripes : EGSpots; }
static const char *SizeName(int s) { return s == EGSizeBig ? "big" : "small"; }
static const char *PatternAdj(int p) { return p == EGStripes ? "striped" : "spotty"; }
static const char *PatternNoun(int p) { return p == EGStripes ? "stripes" : "spots"; }

// Stripes and spots must stand out from the body: CIE Lab distance of at least 65
// (rules out pink on red, orange on yellow, white on pink, blue on purple, ...).
static void ToLab(int c, double lab[3]) {
	double rgb[3] = { kColors[c].r / 255.0, kColors[c].g / 255.0, kColors[c].b / 255.0 };
	for (int i = 0; i < 3; i++) rgb[i] = rgb[i] <= 0.04045 ? rgb[i] / 12.92 : pow((rgb[i] + 0.055) / 1.055, 2.4);
	double xyz[3] = { (0.4124 * rgb[0] + 0.3576 * rgb[1] + 0.1805 * rgb[2]) / 0.9505,
		0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2],
		(0.0193 * rgb[0] + 0.1192 * rgb[1] + 0.9505 * rgb[2]) / 1.089 };
	for (int i = 0; i < 3; i++) xyz[i] = xyz[i] > 0.008856 ? cbrt(xyz[i]) : 7.787 * xyz[i] + 16.0 / 116;
	lab[0] = 116 * xyz[1] - 16;
	lab[1] = 500 * (xyz[0] - xyz[1]);
	lab[2] = 200 * (xyz[1] - xyz[2]);
}

static BOOL Contrasts(int body, int q) {
	if (body == q) return NO;
	double a[3], b[3];
	ToLab(body, a);
	ToLab(q, b);
	return sqrt((a[0] - b[0]) * (a[0] - b[0]) + (a[1] - b[1]) * (a[1] - b[1]) + (a[2] - b[2]) * (a[2] - b[2])) >= 65;
}

// A pattern colour that reads on this body, other than `avoid` (-1 for none); -1 if none fits.
static int PatternColorFor(int body, int avoid) {
	int ok[kPatternColorCount], n = 0;
	for (int i = 0; i < kPatternColorCount; i++)
		if (kPatternColors[i] != avoid && Contrasts(body, kPatternColors[i])) ok[n++] = kPatternColors[i];
	return n ? ok[RandInt(n)] : -1;
}

static int RandomBasic(void) { return RandInt(kBasicCount); }

// Gives the look a random pattern (or none), `odds` percent of the time.
static void Dress(EGLook *l, int odds) {
	l->pattern = EGPlain;
	l->pcolor = -1;
	if (RandInt(100) >= odds) return;
	int q = PatternColorFor(l->color, -1);
	if (q < 0) return;
	l->pattern = RandomPattern();
	l->pcolor = q;
}

static void AddClip(EGTask *t, const char *fmt, const char *a, const char *b) {
	if (t->nClips >= kMaxClips) return;
	snprintf(t->clips[t->nClips++], sizeof(EGClip), fmt, a, b);
}

static void AddFish(EGTask *t, EGLook l) {
	if (t->nFish < kMaxFish) t->fish[t->nFish++] = l;
}

static void Shuffle(EGTask *t) {
	for (int i = t->nFish - 1; i > 0; i--) {
		int j = RandInt(i + 1);
		EGLook tmp = t->fish[i];
		t->fish[i] = t->fish[j];
		t->fish[j] = tmp;
	}
}

static EGTask NewTask(EGTaskKind kind) {
	EGTask t;
	memset(&t, 0, sizeof t);
	t.kind = kind;
	t.nSteps = 1;
	t.need = 1;
	t.mix = -1;
	t.want[0] = t.want[1] = kAny;
	t.hintDelay = 7;
	return t;
}

// A random distractor: basic colour, the task's sizes, `noise` percent patterned.
static EGLook RandomFish(BOOL sizes, int noise) {
	EGLook l = Look(RandomBasic(), sizes ? RandomSize() : EGSizeNormal, EGPlain, -1);
	Dress(&l, noise);
	return l;
}

// A near miss: the target with exactly one named attribute changed (unnamed ones reshuffled),
// so she has to listen to every word. `close` picks a neighbouring colour when changing colour.
static BOOL NearMiss(EGLook target, EGLook want, int attr, BOOL sizes, int noise, BOOL close, EGLook *out) {
	for (int tries = 0; tries < 40; tries++) {
		EGLook l = target;
		if (want.color < 0) l.color = RandomBasic();
		if (want.size < 0) l.size = sizes ? RandomSize() : EGSizeNormal;
		if (want.pattern < 0) Dress(&l, noise);
		else if (want.pcolor < 0 && l.pattern != EGPlain) l.pcolor = PatternColorFor(l.color, -1);
		switch (attr) {
		case 0:
			l.color = close && tries < 20 && target.color < kBasicCount ? kNear[target.color][RandInt(3)] : RandomBasic();
			break;
		case 1:
			l.size = OtherSize(target.size);
			break;
		case 2: {
			// With a named pattern colour, the same colour in the other pattern ("red spots").
			int p = want.pcolor >= 0 ? 3 - target.pattern : (target.pattern + 1 + RandInt(2)) % 3;
			l.pattern = p;
			l.pcolor = p == EGPlain ? -1 : want.pcolor >= 0 ? want.pcolor : PatternColorFor(l.color, -1);
			break;
		}
		case 3:
			l.pcolor = PatternColorFor(l.color, target.pcolor);
			break;
		}
		if (want.pcolor < 0 && l.pattern != EGPlain && (l.pcolor < 0 || !Contrasts(l.color, l.pcolor)))
			l.pcolor = PatternColorFor(l.color, -1);
		if (l.pattern != EGPlain && (l.pcolor < 0 || !Contrasts(l.color, l.pcolor))) continue;
		if (Matches(l, want)) continue;
		*out = l;
		return YES;
	}
	return NO;
}

// Fills a one-target find task: the target, near misses (one per named attribute, more as sim
// rises), an optional lure whose body is the named pattern colour, then random fish.
static void FillFind(EGTask *t, EGLook target, int nFish, BOOL sizes, int noise, BOOL lure) {
	EGLook want = t->want[0];
	AddFish(t, target);
	int named[4], k = 0;
	if (want.color >= 0) named[k++] = 0;
	if (want.size >= 0) named[k++] = 1;
	if (want.pattern >= 0) named[k++] = 2;
	if (want.pcolor >= 0) named[k++] = 3;
	int nNear = ClampInt(RoundInt(k * (0.5 + t->sim)), 1, nFish - 1);
	if (lure && want.pcolor >= 0 && t->nFish < nFish) {
		EGLook l = target;
		l.color = want.pcolor;
		int q = want.color >= 0 && Contrasts(want.pcolor, want.color) ? want.color : PatternColorFor(l.color, want.pcolor);
		if (q >= 0) {
			l.pcolor = q;
			if (!Matches(l, want)) {
				AddFish(t, l);
				nNear--;
			}
		}
	}
	int start = RandInt(k);
	for (int i = 0; i < nNear && t->nFish < nFish; i++) {
		EGLook l;
		if (NearMiss(target, want, named[(start + i) % k], sizes, noise, t->sim > 0.5, &l)) AddFish(t, l);
	}
	while (t->nFish < nFish) {
		EGLook l = RandomFish(sizes, noise);
		if (!Matches(l, want)) AddFish(t, l);
	}
}

// A body colour with voice lines, and a pattern colour that reads on it.
static EGLook PatternedBody(int p) {
	int c, q;
	do {
		c = kBody[RandInt(kBodyCount)];
		q = PatternColorFor(c, -1);
	} while (q < 0);
	return Look(c, EGSizeNormal, p, q);
}

static void TwoStepSpec(int type, int value, EGLook *want, EGClip np, EGClip then) {
	*want = kAny;
	const char *word = "";
	if (type == 0) { want->color = value; word = kColors[value].name; }
	if (type == 1) { want->size = value; word = SizeName(value); }
	if (type == 2) { want->pattern = value; word = PatternAdj(value); }
	snprintf(np, sizeof(EGClip), "fish_np_%s", word);
	snprintf(then, sizeof(EGClip), "fish_then_%s", word);
}

// "Feed the big fish, then the spotty fish!": two single-attribute targets, each matched by
// exactly one fish, and no fish matches both.
static void MakeTwoStep(EGTask *t) {
	int ta, tb;
	do { ta = RandInt(3); tb = RandInt(3); } while (ta == 1 && tb == 1);
	int va = ta == 0 ? kBody[RandInt(kBodyCount)] : ta == 1 ? RandomSize() : RandomPattern();
	int vb;
	do {
		vb = tb == 0 ? kBody[RandInt(kBodyCount)] : tb == 1 ? RandomSize() : RandomPattern();
	} while (ta == tb && va == vb);
	EGClip npA, thenA, npB, thenB;
	TwoStepSpec(ta, va, &t->want[0], npA, thenA);
	TwoStepSpec(tb, vb, &t->want[1], npB, thenB);
	t->nSteps = 2;
	AddClip(t, "%s%s", npA, "");
	AddClip(t, "%s%s", thenB, "");
	BOOL sizes = ta == 1 || tb == 1;
	int nFish = ClampInt(RoundInt(4 + 2 * t->sim), 4, 6);
	for (int step = 0; step < 2; step++) {
		EGLook want = t->want[step], other = t->want[1 - step];
		for (;;) {
			EGLook l = RandomFish(sizes, 60);
			if (want.color >= 0) { l.color = want.color; Dress(&l, 60); }
			if (want.size >= 0) l.size = want.size;
			if (want.pattern >= 0) { l.pattern = want.pattern; l.pcolor = PatternColorFor(l.color, -1); }
			if (l.pattern != EGPlain && l.pcolor < 0) continue;
			if (Matches(l, want) && !Matches(l, other)) { AddFish(t, l); break; }
		}
	}
	while (t->nFish < nFish) {
		EGLook l = RandomFish(sizes, 60);
		if (!Matches(l, t->want[0]) && !Matches(l, t->want[1])) AddFish(t, l);
	}
}

// One find trial at a continuous level (1..11.5). The rung is the level dithered by up to half
// a step, so a new kind of prompt fades in gradually; sim is how far into that rung it is.
static EGTask MakeFind(CGFloat level) {
	EGTask t = NewTask(EGTaskFind);
	t.rung = ClampInt((int)floor(level - 0.5 + Rand01()), kRungColour, kRungMax);
	t.sim = Clamp01(level - t.rung + 0.5);
	int nFish = ClampInt(RoundInt(3.6 + 0.22 * t.rung + 1.3 * t.sim), 3, kMaxFish);
	if (t.rung == kRungColour) nFish = 4 + (t.sim > 0.8); // the very first rung stays small
	switch (t.rung) {
	case kRungColour: {
		int c = RandInt(3) ? kUncommon[RandInt(6)] : RandomBasic();
		t.want[0].color = c;
		unsigned used = 1u << c;
		for (int i = 0; i < 3; i++) used |= 1u << kNear[c][i]; // keep it easy: no look-alikes
		AddFish(&t, Look(c, EGSizeNormal, EGPlain, -1));
		while (t.nFish < nFish) {
			int d = RandomBasic();
			if (used & (1u << d)) continue;
			used |= 1u << d;
			AddFish(&t, Look(d, EGSizeNormal, EGPlain, -1));
		}
		AddClip(&t, "fish_%s%s", kColors[c].name, "");
		break;
	}
	case kRungNear: {
		int c = RandomBasic(), noise = RoundInt(30 + 50 * t.sim);
		t.want[0].color = c;
		unsigned used = 1u << c;
		EGLook l = Look(c, EGSizeNormal, EGPlain, -1);
		Dress(&l, noise);
		AddFish(&t, l);
		int nNear = ClampInt(1 + RoundInt(2 * t.sim), 1, 3), start = RandInt(3);
		for (int i = 0; i < nNear; i++) {
			int d = kNear[c][(start + i) % 3];
			used |= 1u << d;
			l = Look(d, EGSizeNormal, EGPlain, -1);
			Dress(&l, noise);
			AddFish(&t, l);
		}
		while (t.nFish < nFish) {
			int d = RandomBasic();
			if (used & (1u << d)) continue;
			used |= 1u << d;
			l = Look(d, EGSizeNormal, EGPlain, -1);
			Dress(&l, noise);
			AddFish(&t, l);
		}
		AddClip(&t, "fish_%s%s", kColors[c].name, "");
		break;
	}
	case kRungShade: {
		int family = RandInt(3);
		const int *fam = kShades[family];
		int pick = RandInt(2), c = fam[pick];
		t.want[0].color = c;
		unsigned used = 1u << fam[2]; // the plain hue stays out
		AddFish(&t, Look(c, EGSizeNormal, EGPlain, -1));
		AddFish(&t, Look(fam[1 - pick], EGSizeNormal, EGPlain, -1));
		if (t.sim > 0.6) { // a shade of another family too
			const int *o = kShades[(family + 1 + RandInt(2)) % 3];
			AddFish(&t, Look(o[RandInt(2)], EGSizeNormal, EGPlain, -1));
		}
		while (t.nFish < nFish) {
			int d = RandomBasic();
			if (used & (1u << d)) continue;
			used |= 1u << d;
			AddFish(&t, Look(d, EGSizeNormal, EGPlain, -1));
		}
		AddClip(&t, "fish_%s%s", kColors[c].name, "");
		break;
	}
	case kRungSize: {
		int c = kBody[RandInt(kBodyCount)], s = RandomSize(), noise = t.sim > 0.5 ? 50 : 0;
		t.want[0] = (EGLook){ c, s, -1, -1 };
		EGLook target = Look(c, s, EGPlain, -1);
		Dress(&target, noise);
		FillFind(&t, target, nFish, YES, noise, NO);
		AddClip(&t, "fish_%s_%s", SizeName(s), kColors[c].name);
		break;
	}
	case kRungPattern: {
		int p = RandomPattern();
		t.want[0] = (EGLook){ -1, -1, p, -1 };
		EGLook target = Look(RandomBasic(), EGSizeNormal, p, -1);
		target.pcolor = PatternColorFor(target.color, -1);
		if (target.pcolor < 0) target = PatternedBody(p);
		FillFind(&t, target, nFish, NO, 70, NO);
		AddClip(&t, "fish_%s%s", PatternAdj(p), "");
		break;
	}
	case kRungColourPattern: {
		EGLook target = PatternedBody(RandomPattern());
		t.want[0] = (EGLook){ target.color, -1, target.pattern, -1 };
		FillFind(&t, target, nFish, NO, 70, NO);
		AddClip(&t, "fish_np_%s%s", kColors[target.color].name, "");
		AddClip(&t, "fish_pp_%s%s", PatternNoun(target.pattern), "");
		break;
	}
	case kRungPatternColour: {
		int p = RandomPattern(), q = kPatternColors[RandInt(kPatternColorCount)], c;
		do { c = RandomBasic(); } while (!Contrasts(c, q));
		EGLook target = Look(c, EGSizeNormal, p, q);
		t.want[0] = (EGLook){ -1, -1, p, q };
		FillFind(&t, target, nFish, NO, 70, t.sim > 0.3);
		AddClip(&t, "fish_np_none%s%s", "", "");
		AddClip(&t, "fish_pp_%s_%s", kColors[q].name, PatternNoun(p));
		break;
	}
	case kRungTwoColour:
	case kRungAll: {
		BOOL all = t.rung == kRungAll;
		EGLook target = PatternedBody(RandomPattern());
		if (all) target.size = RandomSize();
		t.want[0] = (EGLook){ target.color, all ? target.size : -1, target.pattern, target.pcolor };
		FillFind(&t, target, nFish, all, 70, t.sim > 0.25);
		if (all) AddClip(&t, "fish_np_%s_%s", SizeName(target.size), kColors[target.color].name);
		else AddClip(&t, "fish_np_%s%s", kColors[target.color].name, "");
		AddClip(&t, "fish_pp_%s_%s", kColors[target.pcolor].name, PatternNoun(target.pattern));
		break;
	}
	case kRungSizeColourPattern: {
		EGLook target = PatternedBody(RandomPattern());
		target.size = RandomSize();
		t.want[0] = (EGLook){ target.color, target.size, target.pattern, -1 };
		FillFind(&t, target, nFish, YES, 70, NO);
		AddClip(&t, "fish_np_%s_%s", SizeName(target.size), kColors[target.color].name);
		AddClip(&t, "fish_pp_%s%s", PatternNoun(target.pattern), "");
		break;
	}
	case kRungTwoStep:
	default:
		MakeTwoStep(&t);
		break;
	}
	// Longer prompts and busier tanks get a little more quiet time before the first hint.
	t.hintDelay = 6 + 0.25 * t.rung + 0.5 * t.sim;
	Shuffle(&t);
	return t;
}

// "Feed three red fish!" at a continuous level (1..6): counts 2-4, sometimes one extra matching
// fish so she has to stop at the number, and later counting by size or pattern.
static EGTask MakeCount(CGFloat level) {
	EGTask t = NewTask(EGTaskCount);
	t.rung = ClampInt((int)floor(level), 1, 6);
	t.sim = Clamp01(level - 1);
	int need = 2 + (Rand01() < Clamp01((level - 1.3) / 1.5)) + (Rand01() < Clamp01((level - 4.2) / 1.5));
	int extra = Rand01() < Clamp01((level - 1.5) / 2.5);
	int dim = Rand01() < Clamp01((level - 3.4) * 0.6) ? 1 + RandInt(2) : 0; // colour, size, pattern
	int others = ClampInt(RoundInt(2 + 0.4 * level), 2, kMaxFish - need - extra);
	int noise = level > 2 ? 60 : 0;
	const char *nums[] = { "", "", "two", "three", "four" };
	t.need = need;
	if (dim == 0) {
		int c = kBody[RandInt(kBodyCount)];
		t.want[0].color = c;
		for (int i = 0; i < need + extra; i++) {
			EGLook l = Look(c, EGSizeNormal, EGPlain, -1);
			Dress(&l, noise);
			AddFish(&t, l);
		}
		while (t.nFish < need + extra + others) {
			int d = level > 3 && RandInt(2) ? kNear[c][RandInt(3)] : RandomBasic();
			if (d == c) continue;
			EGLook l = Look(d, EGSizeNormal, EGPlain, -1);
			Dress(&l, noise);
			AddFish(&t, l);
		}
		AddClip(&t, "fish_%s_%s", nums[need], kColors[c].name);
	} else if (dim == 1) {
		int s = RandomSize();
		t.want[0].size = s;
		for (int i = 0; i < need + extra; i++) {
			EGLook l = RandomFish(NO, noise);
			l.size = s;
			AddFish(&t, l);
		}
		while (t.nFish < need + extra + others) {
			EGLook l = RandomFish(NO, noise);
			l.size = OtherSize(s);
			AddFish(&t, l);
		}
		AddClip(&t, "fish_%s_%s", nums[need], SizeName(s));
	} else {
		int p = RandomPattern();
		t.want[0].pattern = p;
		for (int i = 0; i < need + extra; i++) {
			EGLook l = PatternedBody(p);
			l.color = RandomBasic();
			l.pcolor = PatternColorFor(l.color, -1);
			if (l.pcolor < 0) l = PatternedBody(p);
			AddFish(&t, l);
		}
		while (t.nFish < need + extra + others) {
			EGLook l = RandomFish(NO, 100);
			if (l.pattern != p) AddFish(&t, l);
		}
		AddClip(&t, "fish_%s_%s", nums[need], PatternAdj(p));
	}
	t.hintDelay = 7 + 0.5 * need;
	Shuffle(&t);
	return t;
}

// One sorting trial. The rule is fixed for the whole round; the level adds fish and shells.
static EGTask MakeSort(int rule, CGFloat level) {
	EGTask t = NewTask(EGTaskSort);
	t.rung = rule;
	t.sim = Clamp01(level - rule + 0.5);
	int extra = t.sim > 0.5;
	switch (rule) {
	case kSortColour2:
	case kSortColour3: {
		t.nHomes = rule == kSortColour3 ? 3 : 2;
		int per[3] = { 2, 2 + extra, t.nHomes == 3 ? 1 + extra : 0 };
		unsigned used = 0;
		for (int h = 0; h < t.nHomes; h++) {
			int c;
			do { c = h == 0 && RandInt(2) ? kUncommon[RandInt(6)] : RandomBasic(); } while (used & (1u << c));
			used |= 1u << c;
			t.homes[h] = (EGLook){ c, -1, -1, -1 };
			for (int i = 0; i < per[h]; i++) {
				EGLook l = Look(c, EGSizeNormal, EGPlain, -1);
				Dress(&l, t.sim > 0.3 ? 60 : 0);
				AddFish(&t, l);
			}
		}
		AddClip(&t, "fish_sort_colour%s%s", "", "");
		break;
	}
	case kSortSize: {
		t.nHomes = 2;
		t.homes[0] = (EGLook){ -1, EGSizeBig, -1, -1 };
		t.homes[1] = (EGLook){ -1, EGSizeSmall, -1, -1 };
		// Colours vary and do not matter; one pair shares a colour so colour cannot be the rule.
		int shared = RandomBasic();
		AddFish(&t, Look(shared, EGSizeBig, EGPlain, -1));
		AddFish(&t, Look(shared, EGSizeSmall, EGPlain, -1));
		for (int i = 0; i < 1 + extra; i++) {
			EGLook l = RandomFish(NO, 60);
			l.size = EGSizeBig;
			AddFish(&t, l);
			l = RandomFish(NO, 60);
			l.size = EGSizeSmall;
			AddFish(&t, l);
		}
		AddClip(&t, "fish_sort_size%s%s", "", "");
		break;
	}
	case kSortPattern: {
		t.nHomes = 2;
		t.homes[0] = (EGLook){ -1, -1, EGStripes, -1 };
		t.homes[1] = (EGLook){ -1, -1, EGSpots, -1 };
		// One stripy and one spotty fish share a body colour, so colour cannot be the rule.
		EGLook a = PatternedBody(EGStripes), b = a;
		b.pattern = EGSpots;
		AddFish(&t, a);
		AddFish(&t, b);
		for (int i = 0; i < 1 + extra; i++) {
			AddFish(&t, PatternedBody(EGStripes));
			AddFish(&t, PatternedBody(EGSpots));
		}
		AddClip(&t, "fish_sort_pattern%s%s", "", "");
		break;
	}
	case kSortMatch:
	default: {
		// Three shells that pairwise share a colour or a pattern: red stripes, blue stripes,
		// red spots. Every fish belongs to exactly one, so both attributes matter.
		int n = sizeof kSortMatchColors / sizeof kSortMatchColors[0];
		int c1 = kSortMatchColors[RandInt(n)], c2;
		do { c2 = kSortMatchColors[RandInt(n)]; } while (c2 == c1);
		int p1 = RandomPattern(), p2 = 3 - p1;
		t.nHomes = 3;
		t.homes[0] = (EGLook){ c1, -1, p1, -1 };
		t.homes[1] = (EGLook){ c2, -1, p1, -1 };
		t.homes[2] = (EGLook){ c1, -1, p2, -1 };
		int per[3] = { 1 + extra, 1, 1 + (t.sim > 0.8) };
		for (int h = 0; h < 3; h++)
			for (int i = 0; i < per[h]; i++)
				AddFish(&t, Look(t.homes[h].color, EGSizeNormal, t.homes[h].pattern, cWhite));
		AddClip(&t, "fish_sort_same%s%s", "", "");
		break;
	}
	}
	t.hintDelay = 10;
	Shuffle(&t);
	return t;
}

// The octopus mixes two colours (level 1..3.5): the three classic mixes first, then all six,
// later with the result's look-alike colours as extra lures and a longer wait before the reveal.
static EGTask MakeMix(CGFloat level) {
	EGTask t = NewTask(EGTaskMix);
	t.rung = ClampInt((int)floor(level), 1, 3);
	t.sim = Clamp01(level - 1);
	t.mix = RandInt(level < 1.8 ? 3 : kMixCount);
	EGMix m = kMixes[t.mix];
	t.want[0].color = m.result;
	unsigned used = (1u << m.a) | (1u << m.b);
	if (m.result < kBasicCount) used |= 1u << m.result;
	if (m.result == cLightBlue) used |= 1u << cBlue;
	AddFish(&t, Look(m.result, EGSizeNormal, EGPlain, -1));
	AddFish(&t, Look(m.a, EGSizeNormal, EGPlain, -1)); // the ingredients are lures
	AddFish(&t, Look(m.b, EGSizeNormal, EGPlain, -1));
	int total = ClampInt(RoundInt(4 + 1.2 * t.sim), 4, 6);
	if (level > 2.4 && m.result < kBasicCount) {
		for (int i = 0; i < 3 && t.nFish < total; i++) {
			int d = kNear[m.result][i];
			if (used & (1u << d)) continue;
			used |= 1u << d;
			AddFish(&t, Look(d, EGSizeNormal, EGPlain, -1));
		}
	}
	while (t.nFish < total) {
		int d = RandomBasic();
		if (used & (1u << d)) continue;
		used |= 1u << d;
		AddFish(&t, Look(d, EGSizeNormal, EGPlain, -1));
	}
	AddClip(&t, "fish_mix_%s_%s", kColors[m.a].name, kColors[m.b].name);
	t.revealDelay = 2.8 + 0.8 * (level - 1);
	t.hintDelay = t.revealDelay + 7;
	Shuffle(&t);
	return t;
}

// What the voice says about a fish she tapped: the first named attribute that differs, said
// postnominally ("That fish is pink!", "That fish has blue stripes!"). For a match, the
// confirming line. Returns the clip count (1).
static int LabelFor(EGLook l, EGLook want, EGClip out) {
	BOOL qNamed = want.pcolor >= 0;
	if (want.color >= 0 && l.color != want.color)
		snprintf(out, sizeof(EGClip), "fish_is_%s", kColors[l.color].name);
	else if (want.size >= 0 && l.size != want.size)
		snprintf(out, sizeof(EGClip), "fish_this_%s", SizeName(l.size));
	else if (want.pattern >= 0 && l.pattern != want.pattern) {
		if (l.pattern == EGPlain) snprintf(out, sizeof(EGClip), "fish_no_%s", PatternNoun(want.pattern));
		else if (qNamed) snprintf(out, sizeof(EGClip), "fish_has_%s_%s", kColors[l.pcolor].name, PatternNoun(l.pattern));
		else snprintf(out, sizeof(EGClip), "fish_this_%s", PatternNoun(l.pattern));
	} else if (qNamed && l.pattern != EGPlain)
		snprintf(out, sizeof(EGClip), "fish_has_%s_%s", kColors[l.pcolor].name, PatternNoun(l.pattern));
	else
		snprintf(out, sizeof(EGClip), "fish_is_%s", kColors[l.color].name);
	return 1;
}

// What the voice says about a fish while sorting, by the round's rule.
static int SortLabel(EGLook l, int rule, EGClip out[2]) {
	if (rule == kSortSize) {
		snprintf(out[0], sizeof(EGClip), "fish_this_%s", SizeName(l.size));
		return 1;
	}
	if (rule == kSortPattern) {
		snprintf(out[0], sizeof(EGClip), "fish_this_%s", PatternNoun(l.pattern));
		return 1;
	}
	snprintf(out[0], sizeof(EGClip), "fish_is_%s", kColors[l.color].name);
	if (rule != kSortMatch) return 1;
	snprintf(out[1], sizeof(EGClip), "fish_it_%s", PatternNoun(l.pattern));
	return 2;
}

// END MODEL

static UIColor *ColorOf(int c) { return EGRGB(kColors[c].r, kColors[c].g, kColors[c].b); }

static CGFloat SizeScale(int s) { return s == EGSizeBig ? 1.0 : s == EGSizeSmall ? 0.56 : 0.78; }

#pragma mark - Drawing

static const CGSize kFishTex = { 240, 156 };
static UIColor *RimColor(void) { return EGRGB(25, 40, 75); }

// Fish geometry inside r (UIKit coordinates, facing right).
static CGRect FishBodyRect(CGRect r) {
	return CGRectMake(r.origin.x + r.size.width * 0.2, r.origin.y + r.size.height * 0.14,
		r.size.width * 0.76, r.size.height * 0.72);
}

static NSArray<UIBezierPath *> *FishParts(CGRect r) {
	CGFloat w = r.size.width, h = r.size.height, x = r.origin.x, y = r.origin.y;
	UIBezierPath *tail = [UIBezierPath bezierPath];
	[tail moveToPoint:CGPointMake(x + w * 0.28, y + h * 0.5)];
	[tail addLineToPoint:CGPointMake(x + w * 0.02, y + h * 0.12)];
	[tail addQuadCurveToPoint:CGPointMake(x + w * 0.02, y + h * 0.88) controlPoint:CGPointMake(x + w * 0.12, y + h * 0.5)];
	[tail closePath];
	UIBezierPath *fin = [UIBezierPath bezierPath];
	[fin moveToPoint:CGPointMake(x + w * 0.38, y + h * 0.2)];
	[fin addQuadCurveToPoint:CGPointMake(x + w * 0.66, y + h * 0.18) controlPoint:CGPointMake(x + w * 0.45, y - h * 0.02)];
	[fin closePath];
	return @[ tail, fin, [UIBezierPath bezierPathWithOvalInRect:FishBodyRect(r)] ];
}

// The pattern shapes, sized to read at small-fish scale on the iPad mini (stripes ~11 px wide,
// spots ~10-13 px across when the fish is small).
static NSArray<UIBezierPath *> *PatternParts(CGRect r, int pattern) {
	CGFloat w = r.size.width, h = r.size.height, x = r.origin.x, y = r.origin.y;
	NSMutableArray *parts = [NSMutableArray array];
	if (pattern == EGStripes) {
		for (int i = 0; i < 3; i++)
			[parts addObject:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + w * (0.3 + i * 0.145), y, w * 0.088, h)
				cornerRadius:w * 0.03]];
	} else if (pattern == EGSpots) {
		const CGFloat spots[][3] = { {0.35, 0.36, 0.08}, {0.52, 0.64, 0.085}, {0.57, 0.3, 0.065},
			{0.32, 0.67, 0.06}, {0.68, 0.7, 0.055} };
		for (int i = 0; i < 5; i++) {
			CGFloat d = w * spots[i][2] * 2;
			[parts addObject:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x + w * spots[i][0] - d / 2, y + h * spots[i][1] - d / 2, d, d)]];
		}
	}
	return parts;
}

// Pattern fill plus a thin dark outline, clipped to `clip`, so white on yellow still reads.
static void DrawPattern(CGContextRef ctx, CGRect r, UIBezierPath *clip, int pattern, UIColor *c) {
	if (pattern == EGPlain) return;
	CGContextSaveGState(ctx);
	[clip addClip];
	for (UIBezierPath *p in PatternParts(r, pattern)) {
		[c setFill];
		[p fill];
		p.lineWidth = 3;
		[[RimColor() colorWithAlphaComponent:0.5] setStroke];
		[p stroke];
	}
	CGContextRestoreGState(ctx);
}

static const CGFloat kMouth[4] = { 0.845, 0.47, 0.115, 0.26 }; // open mouth, as fractions of the fish rect

static void DrawFish(CGContextRef ctx, CGRect r, EGLook l) {
	CGFloat w = r.size.width, h = r.size.height, x = r.origin.x, y = r.origin.y;
	// A dark rim under the body so every colour (white and light blue too) stands out in water.
	[RimColor() setFill];
	[RimColor() setStroke];
	for (UIBezierPath *p in FishParts(r)) {
		p.lineWidth = 8;
		p.lineJoinStyle = kCGLineJoinRound;
		[p fill];
		[p stroke];
	}
	[ColorOf(l.color) setFill];
	for (UIBezierPath *p in FishParts(r)) [p fill];
	if (l.pattern != EGPlain && l.pcolor >= 0)
		DrawPattern(ctx, r, [UIBezierPath bezierPathWithOvalInRect:FishBodyRect(r)], l.pattern, ColorOf(l.pcolor));
	// Face: belly shine, eye, and a closed smile that the open-mouth sprite fully covers.
	[EGArt fillEllipse:CGRectMake(x + w * 0.4, y + h * 0.52, w * 0.4, h * 0.24) color:[UIColor colorWithWhite:1 alpha:0.3]];
	[EGArt fillEllipse:CGRectMake(x + w * 0.69, y + h * 0.26, w * 0.16, w * 0.16) color:[UIColor whiteColor]];
	[EGArt fillEllipse:CGRectMake(x + w * 0.745, y + h * 0.31, w * 0.085, w * 0.095) color:EGRGB(40, 30, 40)];
	[EGArt fillEllipse:CGRectMake(x + w * 0.775, y + h * 0.32, w * 0.03, w * 0.03) color:[UIColor whiteColor]];
	UIBezierPath *m = [UIBezierPath bezierPath];
	[m moveToPoint:CGPointMake(x + w * 0.86, y + h * 0.58)];
	[m addQuadCurveToPoint:CGPointMake(x + w * 0.94, y + h * 0.56) controlPoint:CGPointMake(x + w * 0.9, y + h * 0.67)];
	m.lineWidth = 4;
	m.lineCapStyle = kCGLineCapRound;
	[EGRGB(40, 30, 40) setStroke];
	[m stroke];
}

static CGRect FishRect(CGSize s) { return CGRectMake(7, 7, s.width - 14, s.height - 14); }

// Each look is flattened into one texture (rim, body, pattern, face), so a fish is one sprite.
// Only the looks in use are drawn; the cache is capped so a long session cannot pile them up
// (sprites keep the textures they show alive).
static SKTexture *FishTexture(EGLook l) {
	static NSMutableDictionary<NSNumber *, SKTexture *> *cache;
	if (!cache) cache = [NSMutableDictionary new];
	NSNumber *key = @(l.color * 10000 + l.pattern * 100 + (l.pcolor + 1));
	SKTexture *tex = cache[key];
	if (tex) return tex;
	if (cache.count >= 48) [cache removeAllObjects];
	UIGraphicsBeginImageContextWithOptions(kFishTex, NO, 0);
	DrawFish(UIGraphicsGetCurrentContext(), FishRect(kFishTex), l);
	UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	tex = [SKTexture textureWithImage:img];
	cache[key] = tex;
	return tex;
}

// The open mouth, a small sprite shown over the face only while munching.
static SKTexture *MouthTexture(CGSize *size) {
	CGRect r = FishRect(kFishTex);
	CGSize s = CGSizeMake(ceil(r.size.width * kMouth[2]) + 4, ceil(r.size.height * kMouth[3]) + 4);
	if (size) *size = s;
	return [EGArt textureNamed:@"fish_mouth" size:s draw:^(CGContextRef ctx, CGSize sz) {
		[EGArt fillEllipse:CGRectMake(2, 2, sz.width - 4, sz.height - 4) color:EGRGB(120, 30, 50)];
	}];
}

static CGPoint MouthOffset(void) {
	CGRect r = FishRect(kFishTex);
	CGFloat cx = r.origin.x + r.size.width * (kMouth[0] + kMouth[2] / 2);
	CGFloat cy = r.origin.y + r.size.height * (kMouth[1] + kMouth[3] / 2);
	return CGPointMake(cx - kFishTex.width / 2, kFishTex.height / 2 - cy);
}

static SKTexture *GlowTexture(void) {
	return [EGArt textureNamed:@"fish_glow" size:CGSizeMake(128, 128) draw:^(CGContextRef ctx, CGSize s) {
		CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
		NSArray *colors = @[ (__bridge id)[UIColor colorWithWhite:1 alpha:0.95].CGColor,
			(__bridge id)[UIColor colorWithWhite:1 alpha:0.5].CGColor, (__bridge id)[UIColor colorWithWhite:1 alpha:0].CGColor ];
		const CGFloat stops[] = { 0, 0.55, 1 };
		CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, stops);
		CGContextDrawRadialGradient(ctx, g, CGPointMake(64, 64), 0, CGPointMake(64, 64), 64, 0);
		CGGradientRelease(g);
		CGColorSpaceRelease(cs);
	}];
}

// Scallop shell home, flattened per look: colour (or sand when colour is not the rule), an
// optional stripe/spot pattern (white on coloured shells, navy on sand), and the ridges.
static const CGSize kShellTex = { 180, 140 };

static SKTexture *ShellTexture(EGLook home) {
	NSString *key = [NSString stringWithFormat:@"fish_shell_%d_%d", home.color, home.pattern];
	return [EGArt textureNamed:key size:kShellTex draw:^(CGContextRef ctx, CGSize s) {
		UIColor *fill = home.color >= 0 ? ColorOf(home.color) : EGRGB(255, 225, 205);
		UIBezierPath *shape = [UIBezierPath bezierPath];
		UIBezierPath *dome = [UIBezierPath bezierPathWithArcCenter:CGPointMake(90, 112) radius:78 startAngle:M_PI endAngle:0 clockwise:YES];
		[dome closePath];
		[shape appendPath:dome];
		[fill setFill];
		// Fill each piece separately so overlapping lobes never cancel out.
		[dome fill];
		for (int i = 0; i <= 6; i++) {
			CGFloat a = M_PI + i * M_PI / 6;
			UIBezierPath *lobe = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(90 + 74 * cos(a) - 14, 112 + 74 * sin(a) - 14, 28, 28)];
			[lobe fill];
		}
		UIBezierPath *base = [UIBezierPath bezierPath];
		[base moveToPoint:CGPointMake(68, 108)];
		[base addLineToPoint:CGPointMake(112, 108)];
		[base addLineToPoint:CGPointMake(122, 134)];
		[base addLineToPoint:CGPointMake(58, 134)];
		[base closePath];
		[base fill];
		if (home.pattern > EGPlain) {
			UIColor *pc = home.color >= 0 ? [UIColor whiteColor] : EGRGB(45, 60, 120);
			DrawPattern(ctx, CGRectMake(-2, 28, 190, 100), dome, home.pattern, pc);
		}
		[[UIColor colorWithRed:0.1 green:0.15 blue:0.3 alpha:0.35] setStroke];
		for (int i = 1; i < 6; i++) {
			CGFloat a = M_PI + i * M_PI / 6;
			UIBezierPath *l = [UIBezierPath bezierPath];
			[l moveToPoint:CGPointMake(90, 122)];
			[l addLineToPoint:CGPointMake(90 + 70 * cos(a), 112 + 70 * sin(a))];
			l.lineWidth = 4;
			l.lineCapStyle = kCGLineCapRound;
			[l stroke];
		}
		UIBezierPath *edge = [UIBezierPath bezierPathWithArcCenter:CGPointMake(90, 112) radius:80 startAngle:M_PI endAngle:0 clockwise:YES];
		edge.lineWidth = 4;
		[edge stroke];
		[EGArt fillEllipse:CGRectMake(52, 46, 30, 16) color:[UIColor colorWithWhite:1 alpha:0.45]];
	}];
}

// Voice clip length from its WAV header, so composed prompts can be chained tightly.
static NSTimeInterval VoiceDuration(NSString *name) {
	static NSMutableDictionary<NSString *, NSNumber *> *cache;
	if (!cache) cache = [NSMutableDictionary new];
	NSNumber *known = cache[name];
	if (known) return known.doubleValue;
	NSString *path = [[[NSBundle mainBundle].resourcePath stringByAppendingPathComponent:@"Sounds"]
		stringByAppendingPathComponent:[NSString stringWithFormat:@"vo_%@.wav", name]];
	NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:path];
	NSData *d = [fh readDataOfLength:512];
	[fh closeFile];
	NSTimeInterval dur = 0;
	const uint8_t *b = d.bytes;
	if (d.length >= 12 && !memcmp(b, "RIFF", 4) && !memcmp(b + 8, "WAVE", 4)) {
		uint32_t byteRate = 0;
		for (NSUInteger off = 12; off + 8 <= d.length;) {
			uint32_t size = b[off + 4] | b[off + 5] << 8 | b[off + 6] << 16 | (uint32_t)b[off + 7] << 24;
			if (!memcmp(b + off, "fmt ", 4) && off + 20 <= d.length)
				byteRate = b[off + 16] | b[off + 17] << 8 | b[off + 18] << 16 | (uint32_t)b[off + 19] << 24;
			if (!memcmp(b + off, "data", 4)) {
				if (byteRate) dur = (NSTimeInterval)size / byteRate;
				break;
			}
			off += 8 + size + (size & 1);
		}
	}
	cache[name] = @(dur);
	return dur;
}

#pragma mark - Nodes

@interface EGFish : SKNode
@property (nonatomic, strong) SKNode *art;   // scaled/wiggled as one
@property (nonatomic, strong) SKSpriteNode *body, *mouth, *glow;
@property (nonatomic) EGLook look;
@property (nonatomic) CGFloat unit, vx, baseY, phase, boost;
@property (nonatomic) BOOL active, fed, held, homing;
@property (nonatomic) int taps;
@end

@implementation EGFish

+ (instancetype)fishWithUnit:(CGFloat)unit {
	EGFish *f = [EGFish node];
	f.unit = unit;
	f.glow = [SKSpriteNode spriteNodeWithTexture:GlowTexture() size:CGSizeMake(330, 250)];
	f.glow.color = EGRGB(255, 235, 120);
	f.glow.colorBlendFactor = 1;
	f.glow.zPosition = -1;
	f.glow.hidden = YES;
	[f addChild:f.glow];
	f.art = [SKNode node];
	[f addChild:f.art];
	f.body = [SKSpriteNode spriteNodeWithTexture:FishTexture(Look(cWhite, EGSizeNormal, EGPlain, -1)) size:kFishTex];
	[f.art addChild:f.body];
	CGSize ms;
	f.mouth = [SKSpriteNode spriteNodeWithTexture:MouthTexture(&ms) size:ms];
	f.mouth.position = MouthOffset();
	f.mouth.zPosition = 0.1;
	f.mouth.hidden = YES;
	[f.art addChild:f.mouth];
	[f setLook:Look(cWhite, EGSizeNormal, EGPlain, -1)];
	return f;
}

- (CGFloat)sizeScale { return SizeScale(_look.size) * _unit; }

- (void)setLook:(EGLook)l {
	_look = l;
	self.body.texture = FishTexture(l);
	[self orient:YES];
}

// Re-applies scale and facing after a look or direction change.
- (void)orient:(BOOL)right {
	CGFloat s = [self sizeScale];
	self.xScale = right ? s : -s;
	self.yScale = s;
}

- (void)chomp {
	[self.mouth removeActionForKey:@"chomp"];
	SKAction *show = [SKAction unhide], *hide = [SKAction hide], *beat = [SKAction waitForDuration:0.14];
	[self.mouth runAction:[SKAction sequence:@[ show, beat, hide, beat, show, beat, hide ]] withKey:@"chomp"];
}

@end

@interface EGHome : SKSpriteNode
@property (nonatomic) EGLook look;
@property (nonatomic) CGFloat baseScale; // big and small shells differ, so no shared -bounce:
@property (nonatomic, strong) SKSpriteNode *glow;
@end
@implementation EGHome
@end

#pragma mark - Scene

static const int kMaxRound = 6;
static const int kMaxIcons = 4;
// A composed prompt starts its next clip this long before the previous one ends: the clip's
// trailing silence and fade, so the words run on naturally without overlapping.
static const NSTimeInterval kClipJoin = 0.05;
static NSString *const kOldLevelKey = @"eg.fish.level"; // the nine-level game; read once to seed the skills
static int gAutoCycle;   // autoplay walks every task kind, across visits
static int gAutoLevel[4]; // and sweeps each kind's level

@implementation EGFishScene {
	NSMutableArray<EGFish *> *_fish;
	NSMutableArray<EGFish *> *_icons;     // pictures inside the prompt bubble
	NSMutableArray<EGHome *> *_homes;
	NSMutableArray<SKSpriteNode *> *_bubbles, *_pellets, *_pearls;
	SKSpriteNode *_prompt, *_blobA, *_blobB, *_shellIcon;
	SKSpriteNode *_octopus, *_chest, *_turtle;
	CGPoint _pearlHome[kMaxRound];

	BOOL _autoPlay;
	EGSkill *_find, *_count, *_sort, *_mix;
	EGSkill *_skill;          // the skill the current trial is scored on
	int _round, _step, _roundLength, _sortRule;
	BOOL _sortRound, _saidSortNew;

	EGTask _task;
	BOOL _playing;            // accepting answers for the current task
	int _wrong, _fedCount, _sorted, _autoHomed;
	BOOL _reminded, _glowShown, _revealed, _hinted;
	BOOL _stepFed[2];
	EGFish *_hintFish;

	EGFish *_drag;
	UITouch *_dragTouch;
	CGPoint _dragStart, _dragOffset;
}

+ (NSString *)menuVoice { return @"menu_fish"; }

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_fish" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(90, 200, 240) bottom:EGRGB(20, 100, 190)];
		[EGArt fillEllipse:CGRectMake(-40, s.height - 50, s.width + 80, 120) color:EGRGB(245, 215, 150)];
		CGRect big = CGRectMake(50, 45, 230, 150), small = CGRectMake(275, 150, 115, 75);
		DrawFish(ctx, big, Look(cYellow, EGSizeBig, EGStripes, cRed));
		DrawFish(ctx, small, Look(cBlue, EGSizeSmall, EGSpots, cYellow));
		for (int i = 0; i < 4; i++) {
			UIBezierPath *bp = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(310 + i * 12, 40 + i * 26, 18 + i * 4, 18 + i * 4)];
			bp.lineWidth = 3;
			[[UIColor colorWithWhite:1 alpha:0.7] setStroke];
			[bp stroke];
		}
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

- (SKTexture *)background {
	return [EGArt backgroundNamed:@"fish_bg" size:self.size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(110, 215, 245) bottom:EGRGB(20, 85, 170)];
		[[UIColor colorWithWhite:1 alpha:0.08] setFill];
		for (int i = 0; i < 5; i++) {
			UIBezierPath *ray = [UIBezierPath bezierPath];
			CGFloat x = 120 + i * 200;
			[ray moveToPoint:CGPointMake(x, 0)];
			[ray addLineToPoint:CGPointMake(x + 70, 0)];
			[ray addLineToPoint:CGPointMake(x - 60, s.height)];
			[ray addLineToPoint:CGPointMake(x - 190, s.height)];
			[ray closePath];
			[ray fill];
		}
		srand48(5);
		for (int i = 0; i < 9; i++) {
			CGFloat x = 40 + i * 120 + drand48() * 40, h = 120 + drand48() * 140;
			UIBezierPath *w = [UIBezierPath bezierPath];
			[w moveToPoint:CGPointMake(x, s.height - 40)];
			[w addCurveToPoint:CGPointMake(x + 10, s.height - 40 - h) controlPoint1:CGPointMake(x - 40, s.height - 40 - h * 0.33)
				controlPoint2:CGPointMake(x + 50, s.height - 40 - h * 0.66)];
			w.lineWidth = 14;
			w.lineCapStyle = kCGLineCapRound;
			[(i % 2 ? EGRGB(40, 170, 90) : EGRGB(70, 200, 110)) setStroke];
			[w stroke];
		}
		[EGArt fillEllipse:CGRectMake(-100, s.height - 80, s.width + 200, 200) color:EGRGB(245, 215, 150)];
		[EGArt fillEllipse:CGRectMake(700, s.height - 110, 140, 80) color:EGRGB(140, 140, 160)];
		[EGArt fillEllipse:CGRectMake(760, s.height - 90, 70, 50) color:EGRGB(120, 120, 145)];
		[EGRGB(255, 120, 90) setFill];
		[[EGArt starPathCenter:CGPointMake(300, s.height - 40) outer:30 inner:13 points:5] fill];
		[EGRGB(255, 170, 200) setFill];
		[[EGArt starPathCenter:CGPointMake(560, s.height - 28) outer:22 inner:10 points:5] fill];
	}];
}

- (SKTexture *)bubbleTexture {
	return [EGArt textureNamed:@"bubble" size:CGSizeMake(64, 64) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(3, 3, 58, 58) color:[UIColor colorWithWhite:1 alpha:0.18]];
		UIBezierPath *rim = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 58, 58)];
		rim.lineWidth = 4;
		[[UIColor colorWithWhite:1 alpha:0.85] setStroke];
		[rim stroke];
		[EGArt fillEllipse:CGRectMake(14, 12, 14, 10) color:[UIColor colorWithWhite:1 alpha:0.9]];
	}];
}

- (SKTexture *)octopusTexture {
	return [EGArt textureNamed:@"fish_octopus" size:CGSizeMake(200, 190) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *skin = EGRGB(250, 115, 135);
		[skin setStroke];
		for (int i = 0; i < 6; i++) {
			CGFloat x0 = 52 + i * 19, x1 = 18 + i * 33, curl = i < 3 ? -16 : 16;
			UIBezierPath *t = [UIBezierPath bezierPath];
			[t moveToPoint:CGPointMake(x0, 105)];
			[t addCurveToPoint:CGPointMake(x1 + curl, 168) controlPoint1:CGPointMake(x0, 140) controlPoint2:CGPointMake(x1 - curl, 150)];
			[t addQuadCurveToPoint:CGPointMake(x1, 150) controlPoint:CGPointMake(x1 + curl * 1.6, 180)];
			t.lineWidth = 20;
			t.lineCapStyle = kCGLineCapRound;
			[t stroke];
		}
		[EGArt fillEllipse:CGRectMake(35, 8, 130, 120) color:skin];
		[EGArt fillEllipse:CGRectMake(60, 22, 40, 24) color:[UIColor colorWithWhite:1 alpha:0.3]];
		[EGArt fillEllipse:CGRectMake(125, 40, 14, 12) color:EGRGB(225, 85, 110)];
		[EGArt fillEllipse:CGRectMake(56, 48, 10, 9) color:EGRGB(225, 85, 110)];
		[EGArt drawEyesAt:CGPointMake(100, 72) spacing:44 radius:10];
		[EGArt fillEllipse:CGRectMake(58, 88, 20, 12) color:EGRGB(255, 170, 185)];
		[EGArt fillEllipse:CGRectMake(122, 88, 20, 12) color:EGRGB(255, 170, 185)];
		[EGArt drawSmileAt:CGPointMake(100, 96) width:32];
	}];
}

- (SKTexture *)turtleTexture {
	return [EGArt textureNamed:@"fish_turtle" size:CGSizeMake(210, 130) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *skin = EGRGB(120, 200, 120);
		[EGArt fillEllipse:CGRectMake(20, 80, 50, 26) color:skin];
		[EGArt fillEllipse:CGRectMake(118, 86, 58, 28) color:skin];
		[EGArt fillEllipse:CGRectMake(122, 22, 54, 26) color:skin];
		[EGArt fillEllipse:CGRectMake(150, 42, 54, 44) color:skin];
		[EGArt fillEllipse:CGRectMake(178, 54, 12, 13) color:EGRGB(40, 30, 40)];
		[EGArt fillEllipse:CGRectMake(182, 56, 4, 4) color:[UIColor whiteColor]];
		[EGArt drawSmileAt:CGPointMake(188, 74) width:14];
		[EGArt fillEllipse:CGRectMake(22, 76, 144, 24) color:EGRGB(235, 215, 140)];
		UIBezierPath *shell = [UIBezierPath bezierPathWithArcCenter:CGPointMake(94, 88) radius:72 startAngle:M_PI endAngle:0 clockwise:YES];
		[shell closePath];
		[EGRGB(55, 140, 80) setFill];
		[shell fill];
		const CGFloat plates[][3] = { {94, 50, 20}, {58, 70, 15}, {130, 70, 15}, {76, 36, 11}, {112, 36, 11} };
		for (int i = 0; i < 5; i++)
			[EGArt fillEllipse:CGRectMake(plates[i][0] - plates[i][2], plates[i][1] - plates[i][2], plates[i][2] * 2, plates[i][2] * 2)
				color:EGRGB(95, 180, 105)];
	}];
}

- (SKTexture *)chestTexture:(BOOL)open {
	return [EGArt textureNamed:open ? @"fish_chest_open" : @"fish_chest" size:CGSizeMake(170, 140) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *wood = EGRGB(150, 90, 40), *dark = EGRGB(115, 65, 30), *gold = EGRGB(245, 195, 60);
		if (open) {
			[dark setFill];
			[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(14, 2, 142, 40) cornerRadius:14] fill];
			[EGArt fillEllipse:CGRectMake(14, 40, 142, 32) color:EGRGB(70, 35, 15)];
			for (int i = 0; i < 9; i++)
				[EGArt fillEllipse:CGRectMake(22 + i * 14, 38 + (i % 3) * 6, 24, 20) color:i % 4 == 2 ? EGRGB(255, 225, 120) : gold];
			[EGArt fillEllipse:CGRectMake(50, 34, 16, 16) color:EGRGB(255, 110, 170)];
			[EGArt fillEllipse:CGRectMake(96, 30, 16, 16) color:EGRGB(90, 180, 255)];
			[EGArt fillEllipse:CGRectMake(120, 40, 14, 14) color:EGRGB(110, 220, 120)];
		} else {
			[dark setFill];
			[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 26, 158, 42) cornerRadius:18] fill];
		}
		[wood setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(10, 60, 150, 76) cornerRadius:10] fill];
		[gold setFill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(30, open ? 60 : 26, 13, open ? 76 : 110)] fill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(127, open ? 60 : 26, 13, open ? 76 : 110)] fill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(73, 58, 24, 28) cornerRadius:5] fill];
		[EGArt fillEllipse:CGRectMake(81, 66, 8, 10) color:dark];
	}];
}


- (void)buildScene {
	_autoPlay = [[NSUserDefaults standardUserDefaults] boolForKey:@"EGAutoPlay"];
	_find = [EGSkill named:@"fish.find" min:kRungColour max:kRungMax + 0.5 start:1.5];
	_count = [EGSkill named:@"fish.count" min:1 max:6 start:1.5];
	_sort = [EGSkill named:@"fish.sort" min:kSortColour2 max:kSortMax + 0.5 start:1.2];
	_mix = [EGSkill named:@"fish.mix" min:1 max:3.5 start:1.2];
	[self seedFromOldLevel];

	[self setBackground:[self background]];

	_bubbles = [NSMutableArray array];
	for (int i = 0; i < 6; i++) {
		SKSpriteNode *b = [SKSpriteNode spriteNodeWithTexture:[self bubbleTexture]];
		[b setScale:EGRand(0.25, 0.5)];
		b.position = CGPointMake(EGRand(40, 990), EGRand(0, 700));
		b.zPosition = 5;
		[self addChild:b];
		[_bubbles addObject:b];
	}

	_octopus = [SKSpriteNode spriteNodeWithTexture:[self octopusTexture]];
	_octopus.position = CGPointMake(104, 112);
	_octopus.zPosition = 7;
	[self addChild:_octopus];
	[_octopus runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction moveByX:0 y:10 duration:1.4], [SKAction moveByX:0 y:-10 duration:1.4] ]]]];

	_chest = [SKSpriteNode spriteNodeWithTexture:[self chestTexture:NO]];
	_chest.position = CGPointMake(916, 88);
	_chest.zPosition = 7;
	[self addChild:_chest];
	[self chestTexture:YES]; // render now, not mid-celebration

	_pearls = [NSMutableArray array];
	for (int i = 0; i < kMaxRound; i++) {
		SKSpriteNode *p = [SKSpriteNode spriteNodeWithTexture:[EGArt dot] size:CGSizeMake(26, 26)];
		p.color = EGRGB(255, 240, 245);
		p.colorBlendFactor = 1;
		_pearlHome[i] = CGPointMake(843 + i * 29, 178 + (i % 2) * 6);
		p.position = _pearlHome[i];
		p.zPosition = 8;
		[self addChild:p];
		[_pearls addObject:p];
	}

	_turtle = [SKSpriteNode spriteNodeWithTexture:[self turtleTexture]];
	_turtle.zPosition = 15;
	_turtle.hidden = YES;
	[self addChild:_turtle];

	_homes = [NSMutableArray array];
	for (int i = 0; i < 3; i++) {
		EGHome *h = [EGHome spriteNodeWithTexture:ShellTexture(kAny)];
		h.zPosition = 8;
		h.hidden = YES;
		h.glow = [SKSpriteNode spriteNodeWithTexture:GlowTexture() size:CGSizeMake(280, 230)];
		h.glow.color = EGRGB(255, 235, 120);
		h.glow.colorBlendFactor = 1;
		h.glow.zPosition = -1;
		h.glow.hidden = YES;
		[h addChild:h.glow];
		[self addChild:h];
		[_homes addObject:h];
	}

	_fish = [NSMutableArray array];
	for (int i = 0; i < kMaxFish; i++) {
		EGFish *f = [EGFish fishWithUnit:1];
		f.zPosition = 10;
		f.hidden = YES;
		f.phase = EGRand(0, 6);
		[self addChild:f];
		[_fish addObject:f];
	}

	_pellets = [NSMutableArray array];
	for (int i = 0; i < 16; i++) {
		SKSpriteNode *p = [SKSpriteNode spriteNodeWithTexture:[EGArt dot] size:CGSizeMake(16, 16)];
		p.color = EGRGB(200, 140, 70);
		p.colorBlendFactor = 1;
		p.zPosition = 12;
		[_pellets addObject:p];
	}

	_prompt = [SKSpriteNode spriteNodeWithTexture:[self bubbleTexture] size:CGSizeMake(180, 180)];
	_prompt.position = CGPointMake(self.size.width / 2, self.size.height - 98);
	_prompt.zPosition = 20;
	[self addChild:_prompt];
	[_prompt runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction moveByX:0 y:8 duration:1.0], [SKAction moveByX:0 y:-8 duration:1.0] ]]]];
	_icons = [NSMutableArray array];
	for (int i = 0; i < kMaxIcons; i++) {
		EGFish *icon = [EGFish fishWithUnit:0.55];
		icon.zPosition = 1;
		icon.hidden = YES;
		[_prompt addChild:icon];
		[_icons addObject:icon];
	}
	for (int i = 0; i < 2; i++) {
		SKSpriteNode *rim = [SKSpriteNode spriteNodeWithTexture:[EGArt dot] size:CGSizeMake(70, 70)];
		rim.color = EGRGB(25, 40, 75);
		rim.colorBlendFactor = 1;
		rim.zPosition = 1;
		rim.hidden = YES;
		SKSpriteNode *blob = [SKSpriteNode spriteNodeWithTexture:[EGArt dot] size:CGSizeMake(60, 60)];
		blob.colorBlendFactor = 1;
		blob.zPosition = 0.5;
		[rim addChild:blob];
		[_prompt addChild:rim];
		if (i == 0) _blobA = rim; else _blobB = rim;
	}
	_shellIcon = [SKSpriteNode spriteNodeWithTexture:ShellTexture(kAny) size:CGSizeMake(100, 78)];
	_shellIcon.zPosition = 1;
	_shellIcon.hidden = YES;
	[_prompt addChild:_shellIcon];

	[self speak:@"fish_hello"];
	[self startRoundAfter:1.8];
}

// The nine-level game saved one number; turn it into starting handicaps once.
- (void)seedFromOldLevel {
	if (!_find.isNew) return;
	NSInteger old = [[NSUserDefaults standardUserDefaults] integerForKey:kOldLevelKey];
	if (old <= 0) return;
	const CGFloat findSeed[] = { 1.5, 1.5, 2.3, 3.3, 4.3, 5.3, 6, 6, 6, 6 };
	[_find seedLevel:findSeed[MIN(old, 9)]];
	if (old >= 6) [_count seedLevel:2.5];
	if (old >= 8) [_sort seedLevel:3.3];
	else if (old == 7) [_sort seedLevel:1.6];
	if (old >= 9) [_mix seedLevel:1.5];
}

#pragma mark - Timing and voice

// Hint delays shrink in autoplay so the soak test reaches every hint stage.
- (NSTimeInterval)wait:(NSTimeInterval)s { return _autoPlay ? s * 0.3 : s; }

- (void)schedule:(NSString *)key after:(NSTimeInterval)delay run:(dispatch_block_t)block {
	[self runAction:[SKAction sequence:@[ [SKAction waitForDuration:delay], [SKAction runBlock:block] ]] withKey:key];
}

// Plays clips back to back on the one voice channel ("Feed the yellow fish," + "with red
// stripes!"). Anything said later cancels the rest of the chain.
- (void)sayClips:(NSArray<NSString *> *)clips {
	[self removeActionForKey:@"voice"];
	if (!clips.count) return;
	[EGSound say:clips[0]];
	if (clips.count == 1) return;
	NSMutableArray<SKAction *> *seq = [NSMutableArray array];
	for (NSUInteger i = 1; i < clips.count; i++) {
		NSString *next = clips[i];
		[seq addObject:[SKAction waitForDuration:MAX(0.1, VoiceDuration(clips[i - 1]) - kClipJoin)]];
		[seq addObject:[SKAction runBlock:^{ [EGSound say:next]; }]];
	}
	[self runAction:[SKAction sequence:seq] withKey:@"voice"];
}

- (void)speak:(NSString *)clip {
	[self sayClips:@[ clip ]];
}

- (void)speak:(NSString *)clip after:(NSTimeInterval)delay {
	__weak EGFishScene *ws = self;
	[self after:delay run:^{ [ws speak:clip]; }];
}

static NSArray<NSString *> *ClipArray(const EGClip *clips, int n) {
	NSMutableArray *a = [NSMutableArray array];
	for (int i = 0; i < n; i++) [a addObject:[NSString stringWithUTF8String:clips[i]]];
	return a;
}

#pragma mark - Rounds

- (void)startRoundAfter:(NSTimeInterval)delay {
	_round++;
	_step = 0;
	// Every third round is a sorting round once she is past big and small; one rule per round.
	_sortRound = !_autoPlay && _find.level >= 4.5 && _round % 3 == 0;
	_roundLength = _autoPlay ? 4 : _sortRound ? 3 : kMaxRound;
	for (int i = 0; i < kMaxRound; i++) {
		SKSpriteNode *p = _pearls[i];
		[p removeAllActions];
		p.position = _pearlHome[i];
		p.hidden = i >= _roundLength;
		p.alpha = 0.3;
		[p setScale:1];
	}
	if (_sortRound && !_saidSortNew) {
		_saidSortNew = YES;
		[self speak:@"fish_new_game" after:delay];
		delay += 1.6;
	}
	__weak EGFishScene *ws = self;
	[self schedule:@"task" after:delay run:^{ [ws nextTask]; }];
}

// A round is mostly finding; counting joins at slot 3 once colours are solid, and colour mixing
// or a second count at slot 5 later on.
- (EGTaskKind)kindForStep {
	if (_autoPlay) {
		static const EGTaskKind cycle[] = { EGTaskFind, EGTaskCount, EGTaskFind, EGTaskSort, EGTaskFind, EGTaskMix };
		return cycle[gAutoCycle % 6];
	}
	if (_sortRound) return EGTaskSort;
	BOOL canCount = _find.level >= 3, canMix = _find.level >= 6.5;
	if (_step == 2 && canCount) return EGTaskCount;
	if (_step == 4 && canMix && _round % 2) return EGTaskMix;
	if (_step == 4 && canCount) return EGTaskCount;
	return EGTaskFind;
}

// Autoplay ignores the handicap and sweeps every level of every kind instead.
- (CGFloat)autoLevelFor:(EGSkill *)skill kind:(EGTaskKind)kind {
	CGFloat span = skill.maxLevel - skill.minLevel;
	return skill.minLevel + fmod(gAutoLevel[kind]++ * 0.7, span + 0.01);
}

- (void)nextTask {
	EGTaskKind kind = [self kindForStep];
	gAutoCycle++;
	_skill = kind == EGTaskCount ? _count : kind == EGTaskSort ? _sort : kind == EGTaskMix ? _mix : _find;
	CGFloat level = [_skill trialLevel];
	if (_autoPlay) level = [self autoLevelFor:_skill kind:kind];
	switch (kind) {
	case EGTaskFind: _task = MakeFind(level); break;
	case EGTaskCount: _task = MakeCount(level); break;
	case EGTaskMix: _task = MakeMix(level); break;
	case EGTaskSort:
		if (_step == 0 || _autoPlay) _sortRule = ClampInt((int)floor(level - 0.5 + Rand01()), kSortColour2, kSortMax);
		_task = MakeSort(_sortRule, level);
		break;
	}
	_wrong = _fedCount = _sorted = _autoHomed = 0;
	_reminded = _glowShown = _revealed = _hinted = NO;
	_stepFed[0] = _stepFed[1] = NO;
	_hintFish = nil;
	[self layoutTask];
	__weak EGFishScene *ws = self;
	[self schedule:@"task" after:0.7 run:^{ [ws showPrompt]; }];
}

- (void)taskDone {
	_playing = NO;
	[self removeActionForKey:@"idle"];
	[self removeActionForKey:@"reveal"];
	[self removeActionForKey:@"revealSay"];
	[self clearGlows];
	// Solo: right first time with no hint. Hinted: after a wrong try, a reminder, or the mix
	// reveal. Missed: the answer was shown (the glow, or a fish swimming home by itself).
	EGOutcome o = (_glowShown || _autoHomed) ? EGOutcomeMissed : (_wrong || _hinted) ? EGOutcomeHinted : EGOutcomeSolo;
	[_skill record:o];

	SKSpriteNode *pearl = _pearls[MIN(_step, kMaxRound - 1)];
	pearl.alpha = 1;
	[self bounce:pearl];
	[EGSound play:@"sparkle" volume:0.5];

	_step++;
	__weak EGFishScene *ws = self;
	if (_step >= _roundLength) [self schedule:@"task" after:1.6 run:^{ [ws endRound]; }];
	else [self schedule:@"task" after:1.6 run:^{ [ws nextTask]; }];
}

- (void)endRound {
	[self speak:@"fish_round_done"];
	[EGSound play:@"fish_chest"];
	_chest.texture = [self chestTexture:YES];
	[self bounce:_chest];
	for (int i = 0; i < _roundLength; i++) {
		SKSpriteNode *p = _pearls[i];
		SKAction *fly = [SKAction moveTo:CGPointMake(_chest.position.x, _chest.position.y + 20) duration:0.45];
		fly.timingMode = SKActionTimingEaseIn;
		[p runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.4 + i * 0.12],
			[SKAction group:@[ fly, [SKAction scaleTo:0.4 duration:0.45] ]], [SKAction fadeOutWithDuration:0.1] ]]];
	}
	__weak EGFishScene *ws = self;
	[self after:0.9 run:^{ [ws confetti]; }];
	for (EGFish *f in _fish) {
		if (!f.active) continue;
		[f.art runAction:[SKAction rotateByAngle:M_PI * 2 duration:0.8]];
		f.boost = 2;
	}
	_turtle.hidden = NO;
	_turtle.position = CGPointMake(-120, 430);
	[_turtle runAction:[SKAction sequence:@[
		[SKAction group:@[ [SKAction moveTo:CGPointMake(self.size.width + 120, 480) duration:5.5],
			[SKAction sequence:@[ [SKAction rotateToAngle:0.08 duration:0.7], [SKAction rotateToAngle:-0.08 duration:1.4],
				[SKAction rotateToAngle:0.08 duration:1.4], [SKAction rotateToAngle:0 duration:0.7] ]] ]],
		[SKAction hide] ]]];
	[self speak:@"hooray" after:2.6];
	[self schedule:@"task" after:5.2 run:^{
		EGFishScene *ss = ws;
		if (!ss) return;
		ss->_chest.texture = [ss chestTexture:NO];
		[ss startRoundAfter:0.3];
	}];
}

#pragma mark - Laying out a task

- (void)layoutTask {
	_drag = nil;
	_dragTouch = nil;
	BOOL sort = _task.kind == EGTaskSort;
	CGFloat lo = sort ? 235 : 215, hi = 555; // clear of the prompt bubble and the octopus
	for (int i = 0; i < kMaxFish; i++) {
		EGFish *f = _fish[i];
		BOOL use = i < _task.nFish;
		EGLook look = use ? _task.fish[i] : f.look;
		CGFloat lane = lo + (hi - lo) * (i + 0.5) / MAX(1, _task.nFish);
		[f removeAllActions];
		[f.art removeAllActions];
		[f.mouth removeAllActions];
		f.mouth.hidden = YES;
		f.glow.hidden = YES;
		[f.glow removeAllActions];
		if (use) FishTexture(look); // draw it now, while the old fish shrink
		void (^configure)(void) = ^{
			f.active = use;
			f.hidden = !use;
			f.fed = f.held = f.homing = NO;
			f.taps = 0;
			f.alpha = 1;
			f.zPosition = 10;
			f.art.zRotation = 0;
			if (!use) return;
			[f setLook:look];
			f.baseY = lane + EGRand(-10, 10);
			f.vx = EGRand(sort ? 35 : 45, sort ? 60 : 85) * (RandInt(2) ? 1 : -1);
			f.boost = 0;
			[f orient:f.vx > 0];
			f.position = CGPointMake(EGRand(200, 830), f.baseY);
			[f.art setScale:0];
			SKAction *pop = [SKAction scaleTo:1 duration:0.3];
			pop.timingMode = SKActionTimingEaseOut;
			[f.art runAction:[SKAction sequence:@[ [SKAction waitForDuration:EGRand(0, 0.25)], pop ]]];
		};
		if (f.hidden) {
			configure();
		} else {
			SKAction *shrink = [SKAction scaleTo:0 duration:0.2];
			shrink.timingMode = SKActionTimingEaseIn;
			[f.art runAction:[SKAction sequence:@[ shrink, [SKAction runBlock:configure] ]]];
		}
	}
	[EGSound play:@"bubble" volume:0.6];

	CGFloat xs2[] = { 380, 644 }, xs3[] = { 300, 512, 724 };
	for (int h = 0; h < 3; h++) {
		EGHome *home = _homes[h];
		[home removeAllActions];
		home.glow.hidden = YES;
		if (h >= _task.nHomes) {
			home.hidden = YES;
			continue;
		}
		EGLook hl = _task.homes[h];
		home.look = hl;
		home.texture = ShellTexture(hl);
		home.size = kShellTex;
		home.position = CGPointMake(_task.nHomes == 3 ? xs3[h] : xs2[h], hl.size == EGSizeSmall ? 92 : 108);
		home.hidden = NO;
		CGFloat scale = hl.size == EGSizeBig ? 1.15 : hl.size == EGSizeSmall ? 0.7 : 1.0;
		home.baseScale = scale;
		[home setScale:0];
		[home runAction:[SKAction scaleTo:scale duration:0.3]];
	}
}

- (EGLook)sampleTarget:(EGLook)want {
	for (int i = 0; i < _task.nFish; i++)
		if (Matches(_task.fish[i], want)) return _task.fish[i];
	return _task.fish[0];
}

- (void)setIcon:(EGFish *)icon mystery:(BOOL)mystery look:(EGLook)look {
	icon.hidden = NO;
	if (mystery) {
		[icon setLook:Look(cWhite, EGSizeNormal, EGPlain, -1)];
		icon.alpha = 0.45;
	} else {
		[icon setLook:look];
		icon.alpha = 1;
	}
}

// The step she is on: two-step prompts move to the second once the first fish is fed.
- (int)currentStep {
	return _task.nSteps == 2 && _stepFed[0] ? 1 : 0;
}

// The bubble starts with pale "mystery fish": the words come first, and the picture is the
// first hint (or, when counting, fills in one fish per feed).
- (void)showPrompt {
	for (EGFish *icon in _icons) icon.hidden = YES;
	_blobA.hidden = _blobB.hidden = YES;
	_shellIcon.hidden = YES;
	switch (_task.kind) {
	case EGTaskFind:
		for (int s = 0; s < _task.nSteps; s++) {
			EGFish *icon = _icons[s];
			icon.unit = _task.nSteps == 2 ? 0.34 : 0.55;
			[self setIcon:icon mystery:YES look:kAny];
			icon.position = _task.nSteps == 2 ? CGPointMake(s ? 40 : -40, 0) : CGPointZero;
		}
		break;
	case EGTaskCount: {
		CGFloat gap = _task.need > 3 ? 42 : 56;
		for (int i = 0; i < _task.need; i++) {
			EGFish *icon = _icons[i];
			icon.unit = _task.need > 3 ? 0.2 : 0.26;
			[self setIcon:icon mystery:YES look:kAny];
			icon.position = CGPointMake((i - (_task.need - 1) / 2.0) * gap, 0);
		}
		break;
	}
	case EGTaskSort:
		_shellIcon.hidden = NO;
		break;
	case EGTaskMix: {
		EGMix m = kMixes[_task.mix];
		SKSpriteNode *blobs[2] = { _blobA, _blobB };
		int cols[2] = { m.a, m.b };
		for (int i = 0; i < 2; i++) {
			SKSpriteNode *b = blobs[i];
			[b removeAllActions];
			b.hidden = NO;
			b.alpha = 1;
			[b setScale:1];
			b.position = CGPointMake(i ? 38 : -38, 0);
			((SKSpriteNode *)b.children.firstObject).color = ColorOf(cols[i]);
		}
		break;
	}
	}
	[self bounce:_prompt];
	[EGSound play:@"bubble"];
	_playing = YES;
	[self sayClips:[self promptClips]];
	__weak EGFishScene *ws = self;
	if (_task.kind == EGTaskMix) {
		[self wiggle:_octopus];
		[self schedule:@"reveal" after:[self wait:_task.revealDelay] run:^{ [ws revealMix:YES hint:YES]; }];
	}
	[self armIdle:_task.hintDelay];
}

- (NSArray<NSString *> *)promptClips {
	if (_task.kind == EGTaskMix && _revealed)
		return @[ [NSString stringWithFormat:@"fish_made_%s", kColors[kMixes[_task.mix].result].name] ];
	if (_task.nSteps == 2 && (_stepFed[0] || _stepFed[1]))
		return @[ [NSString stringWithUTF8String:_task.clips[_stepFed[0] ? 1 : 0]] ];
	return ClipArray(_task.clips, _task.nClips);
}

#pragma mark - Hints

// Progressive prompt delay: each stage fires after a pause, or sooner after a wrong answer.
- (void)armIdle:(NSTimeInterval)first {
	__weak EGFishScene *ws = self;
	dispatch_block_t stage = ^{ [ws hintStage]; };
	NSTimeInterval gap = [self wait:6.5];
	[self runAction:[SKAction sequence:@[
		[SKAction waitForDuration:[self wait:first]], [SKAction runBlock:stage],
		[SKAction waitForDuration:gap], [SKAction runBlock:stage],
		[SKAction waitForDuration:gap], [SKAction runBlock:stage] ]] withKey:@"idle"];
}

- (void)hintStage {
	if (!_playing) return;
	if (_task.kind == EGTaskSort) {
		[self sortHint];
		return;
	}
	if (!_reminded) {
		_reminded = _hinted = YES;
		[self revealPicture];
	} else {
		_glowShown = YES;
		[EGSound play:@"fish_glow"];
		EGLook want = _task.want[[self currentStep]];
		for (EGFish *f in _fish)
			if (f.active && !f.fed && Matches(f.look, want)) [self glow:f.glow];
	}
	[self bounce:_prompt];
	[self sayClips:[self promptClips]];
}

- (void)revealPicture {
	if (_task.kind == EGTaskMix) {
		[self revealMix:NO hint:YES];
		return;
	}
	if (_task.kind == EGTaskFind) {
		for (int s = 0; s < _task.nSteps; s++) {
			if (_stepFed[s]) continue;
			[self setIcon:_icons[s] mystery:NO look:[self sampleTarget:_task.want[s]]];
			[self bounce:_icons[s].art];
		}
	} else if (_task.kind == EGTaskCount) {
		EGLook target = [self sampleTarget:_task.want[0]];
		for (int i = _fedCount; i < _task.need; i++) {
			[self setIcon:_icons[i] mystery:NO look:target];
			_icons[i].alpha = 0.6;
		}
	}
}

- (void)glow:(SKSpriteNode *)g {
	g.hidden = NO;
	g.alpha = 0.6;
	[g removeAllActions];
	[g runAction:[SKAction repeatActionForever:[SKAction sequence:@[
		[SKAction fadeAlphaTo:1 duration:0.5], [SKAction fadeAlphaTo:0.45 duration:0.5] ]]]];
}

- (void)clearGlows {
	for (EGFish *f in _fish) {
		[f.glow removeAllActions];
		f.glow.hidden = YES;
	}
	for (EGHome *h in _homes) {
		[h.glow removeAllActions];
		h.glow.hidden = YES;
	}
}

- (void)pulseHome:(EGHome *)h {
	[h runAction:[SKAction sequence:@[ [SKAction scaleTo:h.baseScale * 1.15 duration:0.1],
		[SKAction scaleTo:h.baseScale duration:0.15] ]] withKey:@"pulse"];
}

- (void)glowHomeBriefly:(EGHome *)h {
	[self glow:h.glow];
	[self pulseHome:h];
	[h.glow runAction:[SKAction sequence:@[ [SKAction waitForDuration:2.5], [SKAction hide] ]] withKey:@"off"];
}

- (NSString *)labelFor:(EGFish *)f want:(EGLook)want {
	EGClip c;
	LabelFor(f.look, want, c);
	return [NSString stringWithUTF8String:c];
}

#pragma mark - Mixing

// Shows the mixed colour. `hint` marks it as help (the timed reveal or a hint stage), not the
// reveal that follows a right answer.
- (void)revealMix:(BOOL)speak hint:(BOOL)hint {
	if (_revealed || _task.kind != EGTaskMix) return;
	_revealed = YES;
	if (hint) _hinted = YES;
	[self removeActionForKey:@"reveal"];
	[EGSound play:@"fish_swirl"];
	[self wiggle:_octopus];
	for (SKSpriteNode *b in @[ _blobA, _blobB ]) {
		CGFloat side = b == _blobA ? -1 : 1;
		SKAction *spin = [SKAction customActionWithDuration:0.9 actionBlock:^(SKNode *n, CGFloat t) {
			CGFloat k = t / 0.9, a = k * M_PI * 2;
			CGFloat r = 38 * (1 - k);
			n.position = CGPointMake(side * r * cos(a), side * r * sin(a));
		}];
		[b runAction:[SKAction sequence:@[ [SKAction group:@[ spin, [SKAction scaleTo:0.5 duration:0.9] ]], [SKAction hide] ]]];
	}
	EGFish *icon = _icons[0];
	icon.unit = 0.55;
	[icon.art setScale:0];
	[self setIcon:icon mystery:NO look:Look(kMixes[_task.mix].result, EGSizeNormal, EGPlain, -1)];
	icon.position = CGPointZero;
	SKAction *pop = [SKAction scaleTo:1 duration:0.3];
	pop.timingMode = SKActionTimingEaseOut;
	[icon.art runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.9], pop ]]];
	if (!speak) return;
	__weak EGFishScene *ws = self;
	[self schedule:@"revealSay" after:1.0 run:^{ [ws sayClips:[ws promptClips]]; }];
}
#pragma mark - Update

- (void)update:(NSTimeInterval)now {
	CGFloat dt = [self frameDelta:now];
	CGFloat w = self.size.width;
	for (EGFish *f in _fish) {
		if (!f.active || f.held || f.homing) continue;
		CGFloat speed = f.vx * (1 + f.boost);
		f.boost = MAX(0, f.boost - dt * 1.2);
		CGFloat x = f.position.x + speed * dt;
		if ((x > w - 110 && f.vx > 0) || (x < 110 && f.vx < 0)) {
			f.vx = -f.vx;
			[f orient:f.vx > 0];
		}
		f.position = CGPointMake(x, f.baseY + sin(now * 1.6 + f.phase) * 14);
	}
	for (SKSpriteNode *b in _bubbles) {
		b.position = CGPointMake(b.position.x + sin(now * 2 + b.position.y * 0.05) * 0.3, b.position.y + 40 * dt);
		if (b.position.y > self.size.height + 30) b.position = CGPointMake(EGRand(40, 990), -30);
	}
}

#pragma mark - Touch

- (EGFish *)fishAt:(CGPoint)p {
	EGFish *best = nil;
	CGFloat bestK = 1;
	for (EGFish *f in _fish) {
		if (!f.active || f.homing) continue;
		CGFloat k = EGDist(p, f.position) / (95 * [f sizeScale] + 32);
		if (k < bestK) { best = f; bestK = k; }
	}
	return best;
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p {
	if (EGDist(p, _prompt.position) < 90) {
		[self bounce:_prompt];
		[EGSound play:@"bubble"];
		if (_playing) [self sayClips:[self promptClips]];
		return YES;
	}
	if (EGDist(p, _octopus.position) < 85) {
		[self wiggle:_octopus];
		[EGSound play:@"giggle"];
		return YES;
	}
	if (!_turtle.hidden && EGDist(p, _turtle.position) < 100) {
		[self bounce:_turtle];
		[EGSound play:@"giggle"];
		return YES;
	}
	EGFish *f = [self fishAt:p];
	if (f && _playing && _task.kind == EGTaskSort) {
		if (_drag) { // one fish at a time; a second finger just tickles
			[self wiggle:f.art];
			return YES;
		}
		_drag = f;
		_dragTouch = touch;
		_dragStart = p;
		_dragOffset = CGPointMake(f.position.x - p.x, f.position.y - p.y);
		f.held = YES;
		f.zPosition = 30;
		[f.art runAction:[SKAction scaleTo:1.12 duration:0.1]];
		[EGSound play:@"pop" volume:0.6];
		return YES;
	}
	if (f) {
		[self tapFish:f];
		return YES;
	}
	if (EGDist(p, _chest.position) < 90) {
		[self bounce:_chest];
		[EGSound play:@"fish_chest" volume:0.5];
		return YES;
	}
	for (EGHome *h in _homes) {
		if (!h.hidden && EGDist(p, h.position) < 90) {
			[self pulseHome:h];
			[EGSound play:@"bubble"];
			return YES;
		}
	}
	[self dropFoodAt:p];
	return YES;
}

- (void)touchMoved:(UITouch *)touch at:(CGPoint)p {
	if (!_drag || touch != _dragTouch) return;
	_drag.position = CGPointMake(MIN(MAX(p.x + _dragOffset.x, 70), self.size.width - 70),
		MIN(MAX(p.y + _dragOffset.y, 60), self.size.height - 150));
}

- (void)touchEnded:(UITouch *)touch at:(CGPoint)p {
	if (!_drag || touch != _dragTouch) return;
	EGFish *f = _drag;
	_drag = nil;
	_dragTouch = nil;
	f.held = NO;
	f.zPosition = 10;
	[f.art runAction:[SKAction scaleTo:1 duration:0.1]];
	if (!_playing) return;
	EGHome *right = [self homeFor:f];
	if (EGDist(p, _dragStart) < 25) { // a tap, not a drag
		f.taps++;
		if (f.taps >= 2) { // errorless: she has asked twice, so the fish shows her
			_autoHomed++;
			[self sendHome:f to:right];
			return;
		}
		_reminded = _hinted = YES;
		[self wiggle:f.art];
		[self sayClips:[self sortLabel:f]];
		[self glowHomeBriefly:right];
		return;
	}
	EGHome *near = nil;
	CGFloat best = 150;
	for (EGHome *h in _homes) {
		if (h.hidden) continue;
		CGFloat d = EGDist(f.position, CGPointMake(h.position.x, h.position.y + 20));
		if (d < best) { best = d; near = h; }
	}
	if (near == right) {
		[self sendHome:f to:right];
		return;
	}
	if (near) { // the wrong shell: name the fish, light the right shell, swim back
		_wrong++;
		[self wiggle:f.art];
		[EGSound play:@"bloop"];
		[self sayClips:[self sortLabel:f]];
		[self glowHomeBriefly:right];
		f.homing = YES;
		SKAction *back = [SKAction moveTo:CGPointMake(f.position.x, f.baseY) duration:0.6];
		back.timingMode = SKActionTimingEaseOut;
		[f runAction:[SKAction sequence:@[ back, [SKAction runBlock:^{ f.homing = NO; }] ]]];
		return;
	}
	// Let go in open water: it swims on from here.
	f.baseY = MIN(MAX(f.position.y, 235), 555);
}

#pragma mark - Feeding

// Which unfed step this fish answers (the current step first), or -1.
- (int)stepFor:(EGFish *)f {
	if (f.fed) return -1;
	int cur = [self currentStep];
	if (Matches(f.look, _task.want[cur])) return cur;
	for (int s = 0; s < _task.nSteps; s++)
		if (!_stepFed[s] && Matches(f.look, _task.want[s])) return s;
	return -1;
}

- (void)tapFish:(EGFish *)f {
	if (!_playing) {
		[self munch:f];
		return;
	}
	if (f.fed) { // counted already, or the first fish of a two-step prompt
		[self wiggle:f.art];
		[EGSound play:@"bubble" volume:0.6];
		[self speak:@"fish_full"];
		return;
	}
	int step = [self stepFor:f];
	[self munch:f];
	if (step < 0) {
		[self wrongTap:f];
		return;
	}
	[EGSound play:@"chime5"];
	[self burstAt:f.position color:ColorOf(f.look.color) count:10];
	[f.glow removeAllActions];
	f.glow.hidden = YES;
	if (_task.kind == EGTaskCount) {
		f.fed = YES;
		EGFish *icon = _icons[_fedCount];
		[self setIcon:icon mystery:NO look:f.look];
		[self bounce:icon.art];
		_fedCount++;
		[self speak:[NSString stringWithFormat:@"snow_%d", MIN(_fedCount, 4)]];
		[self armIdle:_task.hintDelay];
		if (_fedCount < _task.need) return;
	} else if (_task.nSteps == 2 && !(_stepFed[0] || _stepFed[1])) {
		// First of two. Out of order still counts, but not as a clean solo answer.
		if (step != [self currentStep]) _hinted = YES;
		_stepFed[step] = YES;
		f.fed = YES;
		[self setIcon:_icons[step] mystery:NO look:f.look];
		[self bounce:_icons[step].art];
		[f.art runAction:[SKAction rotateByAngle:M_PI * 2 duration:0.7]];
		f.boost = 1.5;
		__weak EGFishScene *ws = self;
		[self schedule:@"voiceDelay" after:0.6 run:^{ [ws sayClips:[ws promptClips]]; }];
		[self armIdle:_task.hintDelay];
		return;
	} else {
		if (_task.kind == EGTaskMix) [self revealMix:NO hint:NO];
		// Say the colour (or the pattern colour) again postnominally; other prompts get praise.
		EGLook want = _task.want[step];
		BOOL label = _task.nSteps == 1 && ((want.size < 0 && want.pattern < 0) || want.pcolor >= 0);
		NSArray *praise = @[ @"yum", @"yay", @"great_job", @"thank_you", @"wow" ];
		[self speak:label ? [self labelFor:f want:want] : praise[RandInt((int)praise.count)]];
	}
	[f.art runAction:[SKAction rotateByAngle:M_PI * 2 duration:0.7]];
	f.boost = 1.5;
	[self bounce:_octopus];
	[self taskDone];
}

- (void)wrongTap:(EGFish *)f {
	_wrong++;
	[self removeActionForKey:@"voiceDelay"];
	[self speak:[self labelFor:f want:_task.want[[self currentStep]]]];
	[self removeActionForKey:@"idle"];
	// The next hint stage comes after the label; the stage repeats the prompt.
	if (_task.kind == EGTaskMix && !_revealed) {
		__weak EGFishScene *ws = self;
		[self schedule:@"reveal" after:1.5 run:^{ [ws revealMix:YES hint:YES]; }];
		[self armIdle:9];
		return;
	}
	[self armIdle:1.6];
}

- (void)munch:(EGFish *)f {
	[EGSound play:@"munch"];
	[f chomp];
	[self wiggle:f.art];
	f.boost = MAX(f.boost, 1.0);
	for (int i = 0; i < 3; i++) {
		SKSpriteNode *pellet = [self takePellet];
		if (!pellet) break;
		pellet.position = CGPointMake(f.position.x + EGRand(-25, 25), f.position.y + 100);
		[pellet setScale:1];
		pellet.alpha = 1;
		[self addChild:pellet];
		[pellet runAction:[SKAction sequence:@[ [SKAction waitForDuration:i * 0.05],
			[SKAction group:@[ [SKAction moveTo:f.position duration:0.25], [SKAction scaleTo:0.3 duration:0.25] ]],
			[SKAction removeFromParent] ]]];
	}
	[self burstAt:CGPointMake(f.position.x, f.position.y + 30) color:EGRGB(255, 120, 170) count:3 texture:[EGArt heart] spread:90];
}

- (SKSpriteNode *)takePellet {
	for (SKSpriteNode *p in _pellets)
		if (!p.parent) return p;
	return nil;
}

- (void)dropFoodAt:(CGPoint)p {
	[EGSound play:@"bubble" volume:0.7];
	for (int i = 0; i < 4; i++) {
		SKSpriteNode *pellet = [self takePellet];
		if (!pellet) return;
		pellet.position = CGPointMake(p.x + EGRand(-30, 30), p.y + EGRand(-10, 20));
		[pellet setScale:1];
		pellet.alpha = 1;
		[self addChild:pellet];
		[pellet runAction:[SKAction sequence:@[
			[SKAction group:@[ [SKAction moveByX:EGRand(-20, 20) y:-EGRand(80, 140) duration:1.6], [SKAction fadeOutWithDuration:1.6] ]],
			[SKAction removeFromParent] ]]];
	}
}

#pragma mark - Sorting

- (EGHome *)homeFor:(EGFish *)f {
	for (int h = 0; h < _task.nHomes; h++)
		if (Matches(f.look, _task.homes[h])) return _homes[h];
	return _homes[0];
}

- (NSArray<NSString *> *)sortLabel:(EGFish *)f {
	EGClip clips[2];
	return ClipArray(clips, SortLabel(f.look, _task.rung, clips));
}

- (void)sendHome:(EGFish *)f to:(EGHome *)h {
	if (f.homing) return;
	f.homing = YES;
	[f removeAllActions];
	[EGSound play:@"fish_home"];
	[self sayClips:[self sortLabel:f]];
	[self burstAt:h.position color:ColorOf(f.look.color) count:8];
	SKAction *swim = [SKAction moveTo:CGPointMake(h.position.x, h.position.y + 25) duration:0.5];
	swim.timingMode = SKActionTimingEaseInEaseOut;
	__weak EGFishScene *ws = self;
	[f runAction:[SKAction sequence:@[
		[SKAction group:@[ swim, [SKAction scaleXTo:f.xScale * 0.3 duration:0.5], [SKAction scaleYTo:f.yScale * 0.3 duration:0.5] ]],
		[SKAction fadeOutWithDuration:0.15],
		[SKAction runBlock:^{
			f.active = NO;
			f.hidden = YES;
			[ws pulseHome:h];
		}] ]]];
	if (f == _hintFish) _hintFish = nil;
	[self clearGlows];
	if (++_sorted < _task.nFish) {
		[self armIdle:10];
		return;
	}
	[self speak:@"fish_all_home" after:1.1];
	[self bounce:_octopus];
	[self taskDone];
}

// Sort hints: first say how, and light one fish and its shell; then that fish swims home itself.
- (void)sortHint {
	EGFish *f = _hintFish;
	if (!f || !f.active || f.homing) {
		f = nil;
		for (EGFish *o in _fish)
			if (o.active && !o.homing && !o.held) { f = o; break; }
	}
	if (!f) return;
	if (f != _hintFish || !_reminded) {
		_hintFish = f;
		_reminded = _hinted = YES;
		[self speak:@"fish_drag_hint"];
		[EGSound play:@"fish_glow"];
		[self glow:f.glow];
		[self glow:[self homeFor:f].glow];
		return;
	}
	_autoHomed++;
	[self sendHome:f to:[self homeFor:f]];
}

#pragma mark - Autoplay

// Plays through the real touch handlers: right and wrong answers, drags to right and wrong
// shells, single taps (the sort hint and auto-home), idle pauses, and taps on the extras.
- (void)autoPlayStep {
	uint32_t r = arc4random_uniform(20);
	if (r == 0) { [self simulateTapAt:_prompt.position]; return; }
	if (r == 1) { [super autoPlayStep]; return; }
	if (r == 2) { [self simulateTapAt:_octopus.position]; return; }
	if (r == 3 && !_turtle.hidden) { [self simulateTapAt:_turtle.position]; return; }
	if (r == 4) return; // pause so idle hints fire
	NSMutableArray<EGFish *> *right = [NSMutableArray array], *wrong = [NSMutableArray array];
	for (EGFish *f in _fish) {
		if (!f.active || f.homing) continue;
		BOOL m = _task.kind == EGTaskSort || [self stepFor:f] >= 0;
		[(m ? right : wrong) addObject:f];
	}
	if (!_playing || _task.kind != EGTaskSort) {
		NSArray *pool = (r < 9 && wrong.count) || !right.count ? wrong : right;
		if (pool.count) [self simulateTapAt:[pool[RandInt((int)pool.count)] position]];
		return;
	}
	if (!right.count) return;
	EGFish *f = right[RandInt((int)right.count)];
	if (r < 7) {
		[self simulateTapAt:f.position];
		return;
	}
	EGHome *target = [self homeFor:f];
	if (r < 11) {
		for (EGHome *h in _homes)
			if (!h.hidden && h != target) { target = h; break; }
	}
	CGPoint drop = CGPointMake(target.position.x, target.position.y + 20);
	[self touchBegan:nil at:f.position];
	[self touchMoved:nil at:CGPointMake((f.position.x + drop.x) / 2, 300)];
	[self touchMoved:nil at:drop];
	[self touchEnded:nil at:drop];
}

@end

#import "EGFishScene.h"

// Feed the Fish: colours, attribute words, counting within a colour, sorting, and mixing.
// A voice asks for a fish ("Feed the big blue fish!"); the child taps it. Nine levels adapt at
// round ends and are saved under eg.fish.level. Wrong taps are never punished: the fish still
// munches, the voice names what she picked ("That fish is pink!"), and hints escalate from a
// repeat to a picture in the bubble to a glow on the right fish. See docs/design/fish.md.

#pragma mark - Model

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

// Colours she is least sure of; level 1 asks for these two times in three.
static const int kUncommon[] = { cOrange, cPink, cBrown, cGrey, cBlack, cWhite };
// Colours with size, pattern, and count voice lines.
static const int kCombo[] = { cRed, cOrange, cYellow, cGreen, cBlue, cPink };
// Neighbouring colours a child is most likely to confuse (level 2 distractors).
static const int kNear[kBasicCount][3] = {
	{cOrange, cPink, cPurple}, {cRed, cYellow, cBrown}, {cOrange, cWhite, cGreen}, {cYellow, cBlue, cBrown},
	{cPurple, cGreen, cGrey}, {cPink, cBlue, cRed}, {cRed, cPurple, cWhite}, {cOrange, cBlack, cRed},
	{cWhite, cBlack, cBlue}, {cGrey, cBrown, cPurple}, {cGrey, cYellow, cPink} };
// Light, dark, and the plain hue (never shown next to its shades: "blue" would be ambiguous).
static const int kShades[3][3] = { {cLightBlue, cDarkBlue, cBlue}, {cLightGreen, cDarkGreen, cGreen},
	{cLightPurple, cDarkPurple, cPurple} };

typedef struct { int a, b, result; } EGMix;
static const EGMix kMixes[] = { {cBlue, cYellow, cGreen}, {cRed, cYellow, cOrange}, {cRed, cBlue, cPurple},
	{cRed, cWhite, cPink}, {cBlack, cWhite, cGrey}, {cBlue, cWhite, cLightBlue} };
static const int kMixCount = sizeof kMixes / sizeof kMixes[0];

enum { kLevelColours = 1, kLevelClose, kLevelShades, kLevelSize, kLevelPattern, kLevelCount,
	kLevelSortColour, kLevelSortSize, kLevelMix, kLevelMax = kLevelMix };
static NSString *const kLevelKey = @"eg.fish.level";
static const int kMaxFish = 7;
static const int kMaxRound = 6;

// A fish's look. In a wanted look, -1 means "any".
typedef struct { int color, size, pattern; } EGLook;
static EGLook Look(int c, int s, int p) { return (EGLook){ c, s, p }; }
static BOOL Matches(EGLook l, EGLook want) {
	return (want.color < 0 || l.color == want.color) && (want.size < 0 || l.size == want.size)
		&& (want.pattern < 0 || l.pattern == want.pattern);
}

typedef struct {
	EGTaskKind kind;
	int level;
	BOOL review;          // an easier task mixed in for spaced review; not scored
	EGLook want;          // find/count/mix: the fish to feed
	int need;             // how many to feed
	int nFish;
	EGLook fish[kMaxFish];
	int nHomes;           // sort: each home takes the fish matching its look
	EGLook homes[3];
	int mix;              // index into kMixes, or -1
	char prompt[40];      // voice line
} EGTask;

static int RandInt(int n) { return (int)arc4random_uniform((uint32_t)n); }

// A basic colour not yet in *used; marks it used.
static int FreshColor(unsigned *used) {
	int c;
	do { c = RandInt(kBasicCount); } while (*used & (1u << c));
	*used |= 1u << c;
	return c;
}

static int OtherSize(int s) { return s == EGSizeBig ? EGSizeSmall : EGSizeBig; }

static EGTask MakeTask(int level, int step) {
	EGTask t;
	memset(&t, 0, sizeof t);
	t.kind = EGTaskFind;
	t.level = level;
	t.need = 1;
	t.mix = -1;
	t.want = Look(-1, -1, -1);
	unsigned used = 0;
	switch (level) {
	case kLevelColours: {
		int c = RandInt(3) ? kUncommon[RandInt(6)] : RandInt(kBasicCount);
		t.want.color = c;
		used = 1u << c;
		for (int i = 0; i < 3; i++) used |= 1u << kNear[c][i]; // keep it easy: no look-alikes
		t.fish[t.nFish++] = Look(c, EGSizeNormal, EGPlain);
		while (t.nFish < 4) t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, EGPlain);
		snprintf(t.prompt, sizeof t.prompt, "fish_%s", kColors[c].name);
		break;
	}
	case kLevelClose: {
		int c = RandInt(kBasicCount);
		t.want.color = c;
		used = 1u << c;
		t.fish[t.nFish++] = Look(c, EGSizeNormal, RandInt(3));
		int skip = RandInt(3);
		for (int i = 0; i < 3; i++) {
			if (i == skip) continue;
			used |= 1u << kNear[c][i];
			t.fish[t.nFish++] = Look(kNear[c][i], EGSizeNormal, RandInt(3));
		}
		while (t.nFish < 5) t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, RandInt(3));
		snprintf(t.prompt, sizeof t.prompt, "fish_%s", kColors[c].name);
		break;
	}
	case kLevelShades: {
		const int *fam = kShades[RandInt(3)];
		int pick = RandInt(2), c = fam[pick];
		t.want.color = c;
		used = 1u << fam[2]; // the plain hue stays out
		t.fish[t.nFish++] = Look(c, EGSizeNormal, EGPlain);
		t.fish[t.nFish++] = Look(fam[1 - pick], EGSizeNormal, EGPlain);
		while (t.nFish < 5) t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, EGPlain);
		snprintf(t.prompt, sizeof t.prompt, "fish_%s", kColors[c].name);
		break;
	}
	case kLevelSize: {
		int c = kCombo[RandInt(6)], s = RandInt(2) ? EGSizeBig : EGSizeSmall;
		t.want = Look(c, s, -1);
		used = 1u << c;
		int d = FreshColor(&used);
		t.fish[t.nFish++] = Look(c, s, EGPlain);
		t.fish[t.nFish++] = Look(c, OtherSize(s), EGPlain); // same colour, other size
		t.fish[t.nFish++] = Look(d, s, EGPlain);            // same size, other colour
		t.fish[t.nFish++] = Look(d, OtherSize(s), EGPlain);
		t.fish[t.nFish++] = Look(FreshColor(&used), RandInt(2) ? EGSizeBig : EGSizeSmall, EGPlain);
		snprintf(t.prompt, sizeof t.prompt, "fish_%s_%s", s == EGSizeBig ? "big" : "small", kColors[c].name);
		break;
	}
	case kLevelPattern: {
		int p = RandInt(2) ? EGStripes : EGSpots, other = p == EGStripes ? EGSpots : EGStripes;
		const char *pname = p == EGStripes ? "striped" : "spotty";
		if (RandInt(2)) { // pattern alone
			t.want = Look(-1, -1, p);
			t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, p);
			while (t.nFish < 5) t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, RandInt(2) ? other : EGPlain);
			snprintf(t.prompt, sizeof t.prompt, "fish_%s", pname);
		} else {          // pattern and colour
			int c = kCombo[RandInt(6)];
			t.want = Look(c, -1, p);
			used = 1u << c;
			t.fish[t.nFish++] = Look(c, EGSizeNormal, p);
			t.fish[t.nFish++] = Look(c, EGSizeNormal, RandInt(2) ? other : EGPlain);
			t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, p);
			while (t.nFish < 5) t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, RandInt(3));
			snprintf(t.prompt, sizeof t.prompt, "fish_%s_%s", pname, kColors[c].name);
		}
		break;
	}
	case kLevelCount: {
		int c = kCombo[RandInt(6)], n = 2 + RandInt(2);
		t.kind = EGTaskCount;
		t.want.color = c;
		t.need = n;
		used = 1u << c;
		int same = n + RandInt(2); // sometimes one extra, so she has to stop at the number
		for (int i = 0; i < same; i++) t.fish[t.nFish++] = Look(c, EGSizeNormal, RandInt(3));
		int total = MIN(kMaxFish, same + 2 + RandInt(2));
		while (t.nFish < total) t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, RandInt(3));
		snprintf(t.prompt, sizeof t.prompt, "fish_%s_%s", n == 2 ? "two" : "three", kColors[c].name);
		break;
	}
	case kLevelSortColour: {
		t.kind = EGTaskSort;
		t.nHomes = step >= 2 ? 3 : 2;
		int per[3] = { 2, 2, t.nHomes == 3 ? 1 : 0 };
		for (int h = 0; h < t.nHomes; h++) {
			int c = h == 0 && RandInt(2) ? kUncommon[RandInt(6)] : FreshColor(&used);
			used |= 1u << c;
			t.homes[h] = Look(c, -1, -1);
			for (int i = 0; i < per[h]; i++) t.fish[t.nFish++] = Look(c, EGSizeNormal, RandInt(3));
		}
		snprintf(t.prompt, sizeof t.prompt, "fish_sort_colour");
		break;
	}
	case kLevelSortSize: {
		t.kind = EGTaskSort;
		t.nHomes = 2;
		t.homes[0] = Look(-1, EGSizeBig, -1);
		t.homes[1] = Look(-1, EGSizeSmall, -1);
		// Colours vary and do not matter; one pair shares a colour so colour cannot be the rule.
		int shared = RandInt(kBasicCount);
		t.fish[t.nFish++] = Look(shared, EGSizeBig, EGPlain);
		t.fish[t.nFish++] = Look(shared, EGSizeSmall, EGPlain);
		t.fish[t.nFish++] = Look(RandInt(kBasicCount), EGSizeBig, RandInt(3));
		t.fish[t.nFish++] = Look(RandInt(kBasicCount), EGSizeSmall, RandInt(3));
		snprintf(t.prompt, sizeof t.prompt, "fish_sort_size");
		break;
	}
	case kLevelMix: default: {
		t.kind = EGTaskMix;
		t.mix = RandInt(kMixCount);
		EGMix m = kMixes[t.mix];
		t.want.color = m.result;
		used = (1u << m.a) | (1u << m.b);
		if (m.result < kBasicCount) used |= 1u << m.result;
		t.fish[t.nFish++] = Look(m.result, EGSizeNormal, EGPlain);
		t.fish[t.nFish++] = Look(m.a, EGSizeNormal, EGPlain); // the ingredients are lures
		t.fish[t.nFish++] = Look(m.b, EGSizeNormal, EGPlain);
		int total = 4 + RandInt(2);
		while (t.nFish < total) t.fish[t.nFish++] = Look(FreshColor(&used), EGSizeNormal, EGPlain);
		snprintf(t.prompt, sizeof t.prompt, "fish_made_%s", kColors[m.result].name);
		break;
	}
	}
	for (int i = t.nFish - 1; i > 0; i--) {
		int j = RandInt(i + 1);
		EGLook tmp = t.fish[i];
		t.fish[i] = t.fish[j];
		t.fish[j] = tmp;
	}
	return t;
}

static UIColor *ColorOf(int c) { return EGRGB(kColors[c].r, kColors[c].g, kColors[c].b); }

// Stripes and spots: a darker shade on light fish, pale on dark fish.
static UIColor *PatternColorOf(int c) {
	EGFishColor k = kColors[c];
	if (0.3 * k.r + 0.59 * k.g + 0.11 * k.b < 100) return [UIColor colorWithWhite:0.92 alpha:1];
	return EGRGB(k.r * 0.55, k.g * 0.55, k.b * 0.55);
}

static CGFloat SizeScale(int s) { return s == EGSizeBig ? 1.0 : s == EGSizeSmall ? 0.56 : 0.78; }

#pragma mark - Drawing

static const CGSize kFishTex = { 240, 156 };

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

static void FillFish(CGRect r, UIColor *c) {
	[c setFill];
	for (UIBezierPath *p in FishParts(r)) [p fill];
}

// A dark rim drawn under the body so every colour (white and light blue too) stands out in water.
static void RimFish(CGRect r) {
	UIColor *rim = EGRGB(25, 40, 75);
	[rim setFill];
	[rim setStroke];
	for (UIBezierPath *p in FishParts(r)) {
		p.lineWidth = 8;
		p.lineJoinStyle = kCGLineJoinRound;
		[p fill];
		[p stroke];
	}
}

static void PatternFish(CGContextRef ctx, CGRect r, int pattern, UIColor *c) {
	if (pattern == EGPlain) return;
	CGFloat w = r.size.width, h = r.size.height, x = r.origin.x, y = r.origin.y;
	CGContextSaveGState(ctx);
	[[UIBezierPath bezierPathWithOvalInRect:FishBodyRect(r)] addClip];
	[c setFill];
	if (pattern == EGStripes) {
		for (int i = 0; i < 3; i++)
			[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + w * (0.3 + i * 0.14), y, w * 0.075, h) cornerRadius:w * 0.03] fill];
	} else {
		const CGFloat spots[][3] = { {0.34, 0.34, 0.07}, {0.5, 0.62, 0.075}, {0.58, 0.28, 0.055},
			{0.3, 0.62, 0.05}, {0.66, 0.62, 0.05}, {0.45, 0.45, 0.04} };
		for (int i = 0; i < 6; i++) {
			CGFloat d = w * spots[i][2] * 2;
			[EGArt fillEllipse:CGRectMake(x + w * spots[i][0] - d / 2, y + h * spots[i][1] - d / 2, d, d) color:c];
		}
	}
	CGContextRestoreGState(ctx);
}

static void FaceFish(CGRect r, BOOL open) {
	CGFloat w = r.size.width, h = r.size.height, x = r.origin.x, y = r.origin.y;
	[EGArt fillEllipse:CGRectMake(x + w * 0.4, y + h * 0.52, w * 0.4, h * 0.24) color:[UIColor colorWithWhite:1 alpha:0.3]];
	[EGArt fillEllipse:CGRectMake(x + w * 0.69, y + h * 0.26, w * 0.16, w * 0.16) color:[UIColor whiteColor]];
	[EGArt fillEllipse:CGRectMake(x + w * 0.745, y + h * 0.31, w * 0.085, w * 0.095) color:EGRGB(40, 30, 40)];
	[EGArt fillEllipse:CGRectMake(x + w * 0.775, y + h * 0.32, w * 0.03, w * 0.03) color:[UIColor whiteColor]];
	if (open) {
		[EGArt fillEllipse:CGRectMake(x + w * 0.86, y + h * 0.5, w * 0.09, h * 0.2) color:EGRGB(120, 30, 50)];
	} else {
		UIBezierPath *m = [UIBezierPath bezierPath];
		[m moveToPoint:CGPointMake(x + w * 0.84, y + h * 0.58)];
		[m addQuadCurveToPoint:CGPointMake(x + w * 0.94, y + h * 0.56) controlPoint:CGPointMake(x + w * 0.9, y + h * 0.68)];
		m.lineWidth = 4;
		m.lineCapStyle = kCGLineCapRound;
		[EGRGB(40, 30, 40) setStroke];
		[m stroke];
	}
}

static CGRect FishRect(CGSize s) { return CGRectMake(7, 7, s.width - 14, s.height - 14); }

// Fish are drawn as layers: a dark rim, a white body and pattern (tinted per fish), and an
// untinted face. Five small textures cover every colour, size, and pattern.
static SKTexture *FishTexture(NSString *part) {
	return [EGArt textureNamed:[@"fish_" stringByAppendingString:part] size:kFishTex draw:^(CGContextRef ctx, CGSize s) {
		CGRect r = FishRect(s);
		if ([part isEqualToString:@"rim"]) RimFish(r);
		else if ([part isEqualToString:@"body"]) FillFish(r, [UIColor whiteColor]);
		else if ([part isEqualToString:@"stripes"]) PatternFish(ctx, r, EGStripes, [UIColor whiteColor]);
		else if ([part isEqualToString:@"spots"]) PatternFish(ctx, r, EGSpots, [UIColor whiteColor]);
		else FaceFish(r, [part isEqualToString:@"open"]);
	}];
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

// Scallop shell home: a white fill (tinted) and an untinted ridges overlay.
static SKTexture *ShellTexture(BOOL ridges) {
	return [EGArt textureNamed:ridges ? @"fish_shell_lines" : @"fish_shell" size:CGSizeMake(180, 140) draw:^(CGContextRef ctx, CGSize s) {
		if (!ridges) {
			[[UIColor whiteColor] setFill];
			// Fill each piece separately so overlapping lobes never cancel out.
			UIBezierPath *dome = [UIBezierPath bezierPathWithArcCenter:CGPointMake(90, 112) radius:78 startAngle:M_PI endAngle:0 clockwise:YES];
			[dome closePath];
			[dome fill];
			for (int i = 0; i <= 6; i++) {
				CGFloat a = M_PI + i * M_PI / 6;
				[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(90 + 74 * cos(a) - 14, 112 + 74 * sin(a) - 14, 28, 28)] fill];
			}
			UIBezierPath *base = [UIBezierPath bezierPath];
			[base moveToPoint:CGPointMake(68, 108)];
			[base addLineToPoint:CGPointMake(112, 108)];
			[base addLineToPoint:CGPointMake(122, 134)];
			[base addLineToPoint:CGPointMake(58, 134)];
			[base closePath];
			[base fill];
			return;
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

#pragma mark - Nodes

@interface EGFish : SKNode
@property (nonatomic, strong) SKNode *art;   // scaled/wiggled as one
@property (nonatomic, strong) SKSpriteNode *body, *pattern, *face, *glow;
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
	[f.art addChild:[SKSpriteNode spriteNodeWithTexture:FishTexture(@"rim")]];
	f.body = [SKSpriteNode spriteNodeWithTexture:FishTexture(@"body")];
	f.body.colorBlendFactor = 1;
	[f.art addChild:f.body];
	f.pattern = [SKSpriteNode spriteNodeWithTexture:FishTexture(@"stripes")];
	f.pattern.colorBlendFactor = 1;
	[f.art addChild:f.pattern];
	f.face = [SKSpriteNode spriteNodeWithTexture:FishTexture(@"closed")];
	[f.art addChild:f.face];
	[f setLook:Look(cWhite, EGSizeNormal, EGPlain)];
	return f;
}

- (CGFloat)sizeScale { return SizeScale(_look.size) * _unit; }

- (void)setLook:(EGLook)l {
	_look = l;
	self.body.color = ColorOf(l.color);
	self.pattern.hidden = l.pattern == EGPlain;
	if (l.pattern != EGPlain) {
		self.pattern.texture = FishTexture(l.pattern == EGStripes ? @"stripes" : @"spots");
		self.pattern.color = PatternColorOf(l.color);
	}
	[self orient:YES];
}

// Re-applies scale and facing after a look or direction change.
- (void)orient:(BOOL)right {
	CGFloat s = [self sizeScale];
	self.xScale = right ? s : -s;
	self.yScale = s;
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

static int gAutoCycle; // autoplay walks every level, one task each, across visits

@implementation EGFishScene {
	NSMutableArray<EGFish *> *_fish;
	NSMutableArray<EGFish *> *_icons;     // pictures inside the prompt bubble
	NSMutableArray<EGHome *> *_homes;
	NSMutableArray<SKSpriteNode *> *_bubbles, *_pellets, *_pearls;
	SKSpriteNode *_prompt, *_blobA, *_blobB, *_shellIcon;
	SKSpriteNode *_octopus, *_chest, *_turtle;
	CGPoint _pearlHome[kMaxRound];

	BOOL _autoPlay;
	int _level;
	BOOL _leveledUp;
	int _step, _roundLength;
	int _scores[kMaxRound], _nScores;

	EGTask _task;
	BOOL _playing;            // accepting answers for the current task
	int _wrong, _fedCount, _sorted, _autoHomed;
	BOOL _reminded, _glowShown, _revealed;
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
		RimFish(big);
		FillFish(big, ColorOf(cOrange));
		PatternFish(ctx, big, EGStripes, PatternColorOf(cOrange));
		FaceFish(big, NO);
		RimFish(small);
		FillFish(small, ColorOf(cPink));
		PatternFish(ctx, small, EGSpots, PatternColorOf(cPink));
		FaceFish(small, NO);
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
	NSInteger saved = [[NSUserDefaults standardUserDefaults] integerForKey:kLevelKey];
	_level = (int)MAX(kLevelColours, MIN(kLevelMax, saved ?: kLevelColours));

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
		EGHome *h = [EGHome spriteNodeWithTexture:ShellTexture(NO)];
		h.colorBlendFactor = 1;
		h.zPosition = 8;
		h.hidden = YES;
		h.glow = [SKSpriteNode spriteNodeWithTexture:GlowTexture() size:CGSizeMake(280, 230)];
		h.glow.color = EGRGB(255, 235, 120);
		h.glow.colorBlendFactor = 1;
		h.glow.zPosition = -1;
		h.glow.hidden = YES;
		[h addChild:h.glow];
		[h addChild:[SKSpriteNode spriteNodeWithTexture:ShellTexture(YES)]];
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
	for (int i = 0; i < 3; i++) {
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
	_shellIcon = [SKSpriteNode spriteNodeWithTexture:ShellTexture(NO) size:CGSizeMake(100, 78)];
	_shellIcon.zPosition = 1;
	_shellIcon.hidden = YES;
	[_shellIcon addChild:[SKSpriteNode spriteNodeWithTexture:ShellTexture(YES) size:CGSizeMake(100, 78)]];
	[_prompt addChild:_shellIcon];

	[EGSound say:@"fish_hello"];
	[self startRoundAfter:1.8];
}

#pragma mark - Timing helpers

// Hint delays shrink in autoplay so the soak test reaches every hint stage.
- (NSTimeInterval)wait:(NSTimeInterval)s { return _autoPlay ? s * 0.3 : s; }

- (void)schedule:(NSString *)key after:(NSTimeInterval)delay run:(dispatch_block_t)block {
	[self runAction:[SKAction sequence:@[ [SKAction waitForDuration:delay], [SKAction runBlock:block] ]] withKey:key];
}

#pragma mark - Rounds and adaptation

- (void)startRoundAfter:(NSTimeInterval)delay {
	_step = 0;
	_nScores = 0;
	_roundLength = _autoPlay ? 4 : (_level == kLevelSortColour || _level == kLevelSortSize) ? 3 : kMaxRound;
	for (int i = 0; i < kMaxRound; i++) {
		SKSpriteNode *p = _pearls[i];
		[p removeAllActions];
		p.position = _pearlHome[i];
		p.hidden = i >= _roundLength;
		p.alpha = 0.3;
		[p setScale:1];
	}
	if (_leveledUp) {
		_leveledUp = NO;
		[self say:@"fish_new_game" after:delay];
		delay += 1.6;
	}
	__weak EGFishScene *ws = self;
	[self schedule:@"task" after:delay run:^{ [ws nextTask]; }];
}

- (int)levelForStep {
	if (_autoPlay) return gAutoCycle++ % kLevelMax + 1;
	return _level;
}

- (void)nextTask {
	int level = [self levelForStep];
	BOOL review = !_autoPlay && _step == 3 && level >= kLevelClose && level != kLevelSortColour && level != kLevelSortSize;
	if (review) level = 1 + RandInt(MIN(level - 1, kLevelCount));
	_task = MakeTask(level, _step);
	_task.review = review;
	_wrong = _fedCount = _sorted = _autoHomed = 0;
	_reminded = _glowShown = _revealed = NO;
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
	int grade = (_glowShown || _autoHomed || _wrong >= 2) ? 0 : (_wrong || _reminded) ? 1 : 2;
	if (!_task.review && _nScores < kMaxRound) _scores[_nScores++] = grade;

	SKSpriteNode *pearl = _pearls[MIN(_step, kMaxRound - 1)];
	pearl.alpha = 1;
	[self bounce:pearl];
	[EGSound play:@"sparkle" volume:0.5];

	_step++;
	__weak EGFishScene *ws = self;
	if (_step >= _roundLength) [self schedule:@"task" after:1.6 run:^{ [ws endRound]; }];
	else [self schedule:@"task" after:1.6 run:^{ [ws nextTask]; }];
}

// Step up when at least 80% of the round was first try; step down when half needed the glow.
- (void)adapt {
	int first = 0, glow = 0;
	for (int i = 0; i < _nScores; i++) {
		first += _scores[i] == 2;
		glow += _scores[i] == 0;
	}
	int old = _level;
	if (_nScores && first * 5 >= _nScores * 4 && _level < kLevelMax) _level++;
	else if (_nScores && glow * 2 >= _nScores && _level > kLevelColours) _level--;
	_leveledUp = _level > old;
	if (_level != old && !_autoPlay) [[NSUserDefaults standardUserDefaults] setInteger:_level forKey:kLevelKey];
}

- (void)endRound {
	[self adapt];
	[EGSound say:@"fish_round_done"];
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
	[self say:@"hooray" after:2.6];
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
		[f.face removeAllActions];
		f.glow.hidden = YES;
		[f.glow removeAllActions];
		void (^configure)(void) = ^{
			f.active = use;
			f.hidden = !use;
			f.fed = f.held = f.homing = NO;
			f.taps = 0;
			f.alpha = 1;
			f.zPosition = 10;
			f.art.zRotation = 0;
			f.face.texture = FishTexture(@"closed");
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
		home.color = hl.color >= 0 ? ColorOf(hl.color) : EGRGB(255, 225, 205);
		home.position = CGPointMake(_task.nHomes == 3 ? xs3[h] : xs2[h], hl.size == EGSizeSmall ? 92 : 108);
		home.hidden = NO;
		CGFloat scale = hl.size == EGSizeBig ? 1.15 : hl.size == EGSizeSmall ? 0.7 : 1.0;
		home.baseScale = scale;
		[home setScale:0];
		[home runAction:[SKAction scaleTo:scale duration:0.3]];
	}
}

- (EGLook)sampleTarget {
	for (int i = 0; i < _task.nFish; i++)
		if (Matches(_task.fish[i], _task.want)) return _task.fish[i];
	return _task.fish[0];
}

- (void)setIcon:(EGFish *)icon mystery:(BOOL)mystery look:(EGLook)look {
	icon.hidden = NO;
	if (mystery) {
		[icon setLook:Look(cWhite, EGSizeNormal, EGPlain)];
		icon.alpha = 0.45;
	} else {
		[icon setLook:look];
		icon.alpha = 1;
	}
}

// The bubble starts with a pale "mystery fish": the words come first, and the picture is the
// first hint (or, when counting, fills in one fish per feed).
- (void)showPrompt {
	for (EGFish *icon in _icons) {
		icon.hidden = YES;
		icon.unit = _task.kind == EGTaskCount ? 0.26 : 0.55;
	}
	_blobA.hidden = _blobB.hidden = YES;
	_shellIcon.hidden = YES;
	EGLook target = [self sampleTarget];
	switch (_task.kind) {
	case EGTaskFind:
		[self setIcon:_icons[0] mystery:YES look:target];
		_icons[0].position = CGPointZero;
		break;
	case EGTaskCount:
		for (int i = 0; i < _task.need; i++) {
			EGFish *icon = _icons[i];
			[self setIcon:icon mystery:YES look:target];
			icon.position = CGPointMake((i - (_task.need - 1) / 2.0) * 56, 0);
		}
		break;
	case EGTaskSort:
		_shellIcon.hidden = NO;
		_shellIcon.color = EGRGB(255, 225, 205);
		_shellIcon.colorBlendFactor = 1;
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
	[EGSound say:[self promptVoice]];
	__weak EGFishScene *ws = self;
	if (_task.kind == EGTaskMix) {
		[self wiggle:_octopus];
		[self schedule:@"reveal" after:[self wait:2.8] run:^{ [ws revealMix:YES]; }];
		[self armIdle:9.8];
	} else {
		[self armIdle:_task.kind == EGTaskSort ? 10 : 7];
	}
}

- (NSString *)promptVoice {
	if (_task.kind == EGTaskMix && !_revealed) {
		EGMix m = kMixes[_task.mix];
		return [NSString stringWithFormat:@"fish_mix_%s_%s", kColors[m.a].name, kColors[m.b].name];
	}
	return [NSString stringWithUTF8String:_task.prompt];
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
		_reminded = YES;
		[self revealPicture];
	} else if (!_glowShown) {
		_glowShown = YES;
		[EGSound play:@"fish_glow"];
		for (EGFish *f in _fish)
			if (f.active && !f.fed && Matches(f.look, _task.want)) [self glow:f.glow];
	}
	[self bounce:_prompt];
	[EGSound say:[self promptVoice]];
}

- (void)revealPicture {
	EGLook target = [self sampleTarget];
	if (_task.kind == EGTaskMix) {
		[self revealMix:NO];
		return;
	}
	if (_task.kind == EGTaskFind) {
		[self setIcon:_icons[0] mystery:NO look:target];
		[self bounce:_icons[0].art];
	} else if (_task.kind == EGTaskCount) {
		for (int i = 0; i < _task.need; i++) {
			[self setIcon:_icons[i] mystery:NO look:target];
			if (i >= _fedCount) _icons[i].alpha = 0.6;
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

// What the voice says about a fish she tapped: the attribute that differs, said postnominally.
- (NSString *)labelFor:(EGFish *)f want:(EGLook)want {
	EGLook l = f.look;
	if (want.color >= 0 && l.color != want.color) return [NSString stringWithFormat:@"fish_is_%s", kColors[l.color].name];
	if (want.size >= 0 && l.size != want.size) return l.size == EGSizeBig ? @"fish_this_big" : @"fish_this_small";
	if (want.pattern >= 0 && l.pattern != want.pattern) {
		if (l.pattern == EGStripes) return @"fish_this_stripes";
		if (l.pattern == EGSpots) return @"fish_this_spots";
		return want.pattern == EGStripes ? @"fish_no_stripes" : @"fish_no_spots";
	}
	return [NSString stringWithFormat:@"fish_is_%s", kColors[l.color].name];
}

#pragma mark - Mixing

- (void)revealMix:(BOOL)speak {
	if (_revealed || _task.kind != EGTaskMix) return;
	_revealed = YES;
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
	EGLook result = Look(kMixes[_task.mix].result, EGSizeNormal, EGPlain);
	[icon.art setScale:0];
	[self setIcon:icon mystery:NO look:result];
	icon.position = CGPointZero;
	SKAction *pop = [SKAction scaleTo:1 duration:0.3];
	pop.timingMode = SKActionTimingEaseOut;
	[icon.art runAction:[SKAction sequence:@[ [SKAction waitForDuration:0.9], pop ]]];
	if (!speak) return;
	__weak EGFishScene *ws = self;
	[self schedule:@"revealSay" after:1.0 run:^{ [EGSound say:[ws promptVoice]]; }];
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
		if (_playing) [EGSound say:[self promptVoice]];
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
		_reminded = YES;
		[self wiggle:f.art];
		[EGSound say:[self sortLabel:f]];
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
		[EGSound say:[self sortLabel:f]];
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

- (void)tapFish:(EGFish *)f {
	if (!_playing) {
		[self munch:f];
		return;
	}
	BOOL match = Matches(f.look, _task.want);
	if (_task.kind == EGTaskCount && match && f.fed) {
		[self wiggle:f.art];
		[EGSound play:@"bubble" volume:0.6];
		[EGSound say:@"fish_full"];
		return;
	}
	[self munch:f];
	if (!match) {
		[self wrongTap:f];
		return;
	}
	[EGSound play:@"chime5"];
	[self burstAt:f.position color:ColorOf(f.look.color) count:10];
	if (_task.kind == EGTaskCount) {
		f.fed = YES;
		[f.glow removeAllActions];
		f.glow.hidden = YES;
		EGFish *icon = _icons[_fedCount];
		[self setIcon:icon mystery:NO look:f.look];
		[self bounce:icon.art];
		_fedCount++;
		NSArray *numbers = @[ @"snow_1", @"snow_2", @"snow_3" ];
		[EGSound say:numbers[MIN(_fedCount, 3) - 1]];
		[self armIdle:7];
		if (_fedCount < _task.need) return;
	} else {
		if (_task.kind == EGTaskMix) [self revealMix:NO];
		// Single-colour tasks hear the colour again, postnominally; combined ones get praise.
		BOOL colourOnly = _task.want.size < 0 && _task.want.pattern < 0;
		NSArray *praise = @[ @"yum", @"yay", @"great_job", @"thank_you", @"wow" ];
		[EGSound say:colourOnly ? [self labelFor:f want:_task.want] : praise[RandInt((int)praise.count)]];
	}
	[f.art runAction:[SKAction rotateByAngle:M_PI * 2 duration:0.7]];
	f.boost = 1.5;
	[self bounce:_octopus];
	[self taskDone];
}

- (void)wrongTap:(EGFish *)f {
	_wrong++;
	[EGSound say:[self labelFor:f want:_task.want]];
	[self removeActionForKey:@"idle"];
	// The next hint stage comes after the label; the stage repeats the prompt.
	if (_task.kind == EGTaskMix && !_revealed) {
		__weak EGFishScene *ws = self;
		[self schedule:@"reveal" after:1.5 run:^{ [ws revealMix:YES]; }];
		[self armIdle:9];
		return;
	}
	[self armIdle:1.6];
}

- (void)munch:(EGFish *)f {
	[EGSound play:@"munch"];
	SKTexture *open = FishTexture(@"open"), *closed = FishTexture(@"closed");
	[f.face removeActionForKey:@"chomp"];
	[f.face runAction:[SKAction animateWithTextures:@[ open, closed, open, closed ] timePerFrame:0.14] withKey:@"chomp"];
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

- (NSString *)sortLabel:(EGFish *)f {
	if (_task.level == kLevelSortSize) return f.look.size == EGSizeBig ? @"fish_this_big" : @"fish_this_small";
	return [NSString stringWithFormat:@"fish_is_%s", kColors[f.look.color].name];
}

- (void)sendHome:(EGFish *)f to:(EGHome *)h {
	if (f.homing) return;
	f.homing = YES;
	[f removeAllActions];
	[EGSound play:@"fish_home"];
	[EGSound say:[self sortLabel:f]];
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
	[self say:@"fish_all_home" after:1.1];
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
		_reminded = YES;
		[EGSound say:@"fish_drag_hint"];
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
		BOOL m = _task.kind == EGTaskSort || (Matches(f.look, _task.want) && !f.fed);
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

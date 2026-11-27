// Ember Play Doctor: the pure-C model. No Foundation, no UIKit, so the same code runs on the
// iPad and in tools/test/doctor_visits.c (tools/test_doctor.sh). It holds
//   - the patient's body: named parts, where they are, and how a drop is matched to one;
//   - the ailment registry: each ailment is a short list of steps (tool, target, count);
//   - how Ember's three skill levels (body, count, reason) turn into one visit;
//   - the names of the voice clips a visit can ask for (checked against tools/voice/play/doctor.txt).
// See docs/design/doctor.md.
#ifndef EGDOCTOR_MODEL_H
#define EGDOCTOR_MODEL_H

#include <math.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define DR_FN static __attribute__((unused))

typedef struct { float x, y; } DrPt;
typedef unsigned (*DrRand)(unsigned n);   // uniform in 0..n-1

// Patient-local space: origin at the seat, +y up, +x to the viewer's right, units are points at
// scale 1. All animals share one body layout, so one skeleton and one set of anchors fit them all.

typedef enum {
	DrHead, DrTummy, DrArm, DrLeg, DrFoot, DrHand, DrEar, DrNose,              // tier 1
	DrKnee, DrElbow, DrShoulder, DrChin, DrNeck, DrCheek,                      // tier 2
	DrWrist, DrAnkle, DrThumb, DrHeel, DrEyebrow,                              // tier 3
	DrPartCount
} DrPart;

typedef enum { DrTeddy, DrBunny, DrPuppy, DrKitten, DrDuckling, DrElephant, DrPenguin, DrAnimalCount } DrAnimal;

typedef struct { float x, y, r; } DrAnchor;
typedef struct {
	const char *name;      // voice key and word: "knee"
	int tier;              // 1..3, the rung of the body-parts ladder it joins on
	bool paired;           // one on each side (x mirrored)
	int n;
	DrAnchor a[2];         // right-hand side
} DrPartInfo;

DR_FN const DrPartInfo *DrPartTable(void) {
	static const DrPartInfo t[DrPartCount] = {
		[DrHead]     = { "head",     1, false, 1, {{ 0, 268, 52 }} },
		[DrTummy]    = { "tummy",    1, false, 1, {{ 0, 62, 66 }} },
		[DrArm]      = { "arm",      1, true,  1, {{ 118, 108, 26 }} },
		[DrLeg]      = { "leg",      1, true,  2, {{ 50, -22, 24 }, { 57, -78, 24 }} },
		[DrFoot]     = { "foot",     1, true,  1, {{ 62, -126, 28 }} },
		[DrHand]     = { "hand",     1, true,  1, {{ 116, 8, 28 }} },
		[DrEar]      = { "ear",      1, true,  1, {{ 66, 290, 34 }} },   // x, y replaced per animal
		[DrNose]     = { "nose",     1, false, 1, {{ 0, 222, 22 }} },
		[DrKnee]     = { "knee",     2, true,  1, {{ 54, -50, 20 }} },
		[DrElbow]    = { "elbow",    2, true,  1, {{ 130, 78, 20 }} },
		[DrShoulder] = { "shoulder", 2, true,  1, {{ 92, 142, 26 }} },
		[DrChin]     = { "chin",     2, false, 1, {{ 0, 168, 24 }} },
		[DrNeck]     = { "neck",     2, false, 1, {{ 0, 136, 26 }} },
		[DrCheek]    = { "cheek",    2, true,  1, {{ 58, 212, 26 }} },
		[DrWrist]    = { "wrist",    3, true,  1, {{ 122, 34, 15 }} },
		[DrAnkle]    = { "ankle",    3, true,  1, {{ 58, -104, 16 }} },
		[DrThumb]    = { "thumb",    3, true,  1, {{ 94, 12, 14 }} },
		[DrHeel]     = { "heel",     3, true,  1, {{ 62, -146, 15 }} },
		[DrEyebrow]  = { "eyebrow",  3, true,  1, {{ 30, 272, 16 }} },
	};
	return t;
}

// Ears differ by animal (floppy, round, big...), so the ear anchor lives with the animal.
typedef struct {
	const char *name;
	DrPt ear;      // right ear centre
	float earR;
} DrAnimalInfo;

DR_FN const DrAnimalInfo *DrAnimalTable(void) {
	static const DrAnimalInfo t[DrAnimalCount] = {
		[DrTeddy]    = { "teddy",    { 66, 292 }, 34 },
		[DrBunny]    = { "bunny",    { 98, 212 }, 36 },
		[DrPuppy]    = { "puppy",    { 100, 232 }, 36 },
		[DrKitten]   = { "kitten",   { 62, 298 }, 32 },
		[DrDuckling] = { "duckling", { 90, 238 }, 30 },
		[DrElephant] = { "elephant", { 120, 236 }, 40 },
		[DrPenguin]  = { "penguin",  { 90, 238 }, 30 },
	};
	return t;
}

// The anchors of a part for one animal, both sides: out[i] with its radius. Returns the count.
typedef struct { DrPt c; float r; int part; int side; } DrSpot;
DR_FN int DrPartSpots(int part, int animal, DrSpot *out) {
	const DrPartInfo *pi = &DrPartTable()[part];
	int n = 0;
	for (int s = 0; s < (pi->paired ? 2 : 1); s++) {
		for (int k = 0; k < pi->n; k++) {
			DrAnchor a = pi->a[k];
			float r = a.r;
			if (part == DrEar) { a.x = DrAnimalTable()[animal].ear.x; a.y = DrAnimalTable()[animal].ear.y; r = DrAnimalTable()[animal].earR; }
			float x = pi->paired ? (s ? a.x : -a.x) : a.x;
			out[n++] = (DrSpot){ { x, a.y }, r, part, pi->paired ? s : -1 };
		}
	}
	return n;
}

// Which part is under a point (patient-local)? The smallest part whose disc holds the point wins,
// so a thumb beats the hand and a heel beats the foot. A point just outside every disc goes to the
// nearest one, within a finger's width. Returns false if the point is not on the patient.
static const float kHitMargin = 22;
DR_FN bool DrHit(DrPt p, int animal, int *part, int *side) {
	DrSpot sp[4];
	int bestPart = -1, bestSide = -1;
	float bestR = 1e9, bestGap = 1e9;
	for (int i = 0; i < DrPartCount; i++) {
		int n = DrPartSpots(i, animal, sp);
		for (int k = 0; k < n; k++) {
			float d = hypotf(p.x - sp[k].c.x, p.y - sp[k].c.y);
			if (d <= sp[k].r) {
				if (sp[k].r < bestR) { bestR = sp[k].r; bestPart = i; bestSide = sp[k].side; bestGap = -1; }
			} else if (bestGap >= 0 && d - sp[k].r < bestGap && d - sp[k].r <= kHitMargin) {
				bestGap = d - sp[k].r; bestPart = i; bestSide = sp[k].side;
			}
		}
	}
	if (bestPart < 0) return false;
	if (part) *part = bestPart;
	if (side) *side = bestSide;
	return true;
}

// Limbs: an arm or a leg, for casts and the x-ray. 0 arm, 1 leg, -1 neither.
DR_FN int DrLimbOf(int part) {
	switch (part) {
		case DrArm: case DrElbow: case DrWrist: case DrHand: case DrThumb: return 0;
		case DrLeg: case DrKnee: case DrAnkle: case DrFoot: case DrHeel: return 1;
		default: return -1;
	}
}
// limb index for the break: 0 left arm, 1 right arm, 2 left leg, 3 right leg (left = viewer's left).
DR_FN DrPt DrBreakPoint(int limb) {
	float sx = (limb & 1) ? 1 : -1;
	return limb < 2 ? (DrPt){ sx * 126, 58 } : (DrPt){ sx * 57, -78 };
}
// Where the cast is drawn: from one end of the limb to the other (cast sprite spans a..b).
DR_FN void DrCastSpan(int limb, DrPt *a, DrPt *b) {
	float sx = (limb & 1) ? 1 : -1;
	if (limb < 2) { *a = (DrPt){ sx * 130, 84 }; *b = (DrPt){ sx * 118, 22 }; }
	else { *a = (DrPt){ sx * 52, -40 }; *b = (DrPt){ sx * 60, -108 }; }
}

#pragma mark - Tools and steps

// The tray holds the first eight. The last three are handed out in the middle of a visit.
typedef enum {
	DrSteth, DrThermo, DrPlaster, DrMedicine, DrCream, DrXray, DrTissue, DrScope, DrTrayCount,
	DrCastRoll = DrTrayCount, DrTweezers, DrWarmBottle, DrToolCount
} DrTool;

DR_FN const char *DrToolName(int tool) {
	static const char *n[DrToolCount] = { "steth", "thermo", "plaster", "medicine", "cream", "xray", "tissue",
		"scope", "cast", "tweezers", "bottle" };
	return n[tool];
}

typedef enum {
	DrUse,    // touch the tool to a part (or anywhere on the patient when parts[0] < 0)
	DrDose,   // medicine: the bottle docks, each tap is one spoon, count to `count`
	DrDab,    // cream: dab every spot, counting
	DrFind,   // drag a lens over the patient until the hidden thing is found (x-ray, otoscope)
	DrWrap    // choose a cast colour and put it on the broken limb
} DrStepKind;

typedef struct {
	DrStepKind kind;
	int tool;
	int nparts;       // DrUse: parts to touch (two plasters: 2, in either order)
	int parts[2];     // -1 = anywhere on the patient
	int count;        // DrDose, DrDab
} DrStep;

typedef enum { DrABump, DrASniffles, DrAFever, DrASpots, DrATummy, DrABreak, DrAEar, DrAilmentCount } DrAilment;
// (Introduced in this order; once she has met them all they come up at random.)

DR_FN const char *DrAilmentName(int a) {
	static const char *n[DrAilmentCount] = { "bump", "sniffles", "fever", "spots", "tummy", "break", "ear" };
	return n[a];
}

typedef struct {
	int ailment, animal;
	int side;            // which side the bump, the broken limb or the ladybird is on: 0 left, 1 right
	int limb;            // DrBreak: 0 L arm, 1 R arm, 2 L leg, 3 R leg
	int nsteps;
	DrStep steps[2];
	bool nervous;        // arrives a little scared (a friendly visit shows how it goes)
	// What her levels turned into.
	double bodyL, countL, reasonL;
	int maxTier;         // body-part tiers in play
	bool markShown;      // a mark shows where it hurts
	bool markPulse;
	bool numeral;        // the medicine label shows the number
	bool numberHeld;     // the number is not said until she asks for help (top of the count ladder)
	bool dots;           // a row of dots shows how many spoons
	int toolGlow;        // 0 the right tool glows from the start; 1..3 later and later
	int glowAfterWrong;  // wrong tools before it glows
	float glowAfterIdle; // seconds idle before it glows
	bool namesTool;      // the first prompt names the tool
	bool namesFollowUp;  // the follow-up step's prompt names its tool
} DrVisit;

DR_FN float DrRamp(double x, double lo, double hi) { return x <= lo ? 0 : x >= hi ? 1 : (float)((x - lo) / (hi - lo)); }

#pragma mark - Levels

static const double kTier2At = 1.8, kTier3At = 2.8, kTwoAt = 3.8;   // doctor.body unlocks
DR_FN int DrBodyTier(double L) { return L >= kTier3At ? 3 : L >= kTier2At ? 2 : 1; }

// doctor.count (1..10): how many spoons or spots. Index floor(level) - 1.
DR_FN void DrCountRange(double L, int *lo, int *hi) {
	static const int los[10] = { 1, 1, 2, 2, 3, 3, 4, 5, 6, 8 };
	static const int his[10] = { 2, 3, 4, 5, 6, 8, 10, 10, 12, 15 };
	int i = (int)floor(L + 1e-9) - 1;
	if (i < 0) i = 0;
	if (i > 9) i = 9;
	*lo = los[i];
	*hi = his[i];
}
static const double kNumeralAt = 6.5, kHeldAt = 8.5, kNoDotsAt = 4.0;

// doctor.reason (1..5): how long until the right tool is pointed out.
DR_FN void DrReasonKnobs(double L, DrVisit *v) {
	v->toolGlow = L < 2 ? 0 : L < 3 ? 1 : L < 4 ? 2 : 3;
	static const int wrong[4] = { 0, 1, 2, 2 };
	static const float idle[4] = { 0, 6, 10, 14 };
	v->glowAfterWrong = wrong[v->toolGlow];
	v->glowAfterIdle = idle[v->toolGlow];
	v->namesTool = L < 3;
	v->namesFollowUp = L < 2.5;
}

DR_FN bool DrPartsApart(int a, int b, int animal) {
	DrSpot sa[4], sb[4];
	int na = DrPartSpots(a, animal, sa), nb = DrPartSpots(b, animal, sb);
	for (int i = 0; i < na; i++)
		for (int j = 0; j < nb; j++)
			if (hypotf(sa[i].c.x - sb[j].c.x, sa[i].c.y - sb[j].c.y) < 64) return false;
	return true;
}

// A part for her level. The newest tier comes up 45..80% of the time (more as she settles into it),
// otherwise a part from an earlier tier, so words she knows keep coming back.
DR_FN int DrPickPart(double L, int exclude, int animal, DrRand rnd) {
	int maxTier = DrBodyTier(L);
	double unlock = maxTier == 3 ? kTier3At : maxTier == 2 ? kTier2At : 1.0;
	int tier = maxTier;
	if (maxTier > 1) {
		double pNew = 0.45 + 0.35 * DrRamp(L, unlock, unlock + 1);
		if (rnd(1000) >= (unsigned)(pNew * 1000)) tier = 1 + (int)rnd((unsigned)(maxTier - 1));
	}
	int cand[DrPartCount], n = 0;
	for (int i = 0; i < DrPartCount; i++) {
		if (DrPartTable()[i].tier != tier || i == exclude) continue;
		if (exclude >= 0 && !DrPartsApart(i, exclude, animal)) continue;
		cand[n++] = i;
	}
	if (!n) return DrHead;
	return cand[rnd((unsigned)n)];
}

#pragma mark - Building a visit

DR_FN void DrOneStep(DrVisit *v, DrStepKind kind, int tool, int part, int count) {
	DrStep *s = &v->steps[v->nsteps++];
	memset(s, 0, sizeof *s);
	s->kind = kind;
	s->tool = tool;
	s->nparts = 1;
	s->parts[0] = part;
	s->parts[1] = -1;
	s->count = count;
}

DR_FN void DrBuildVisit(DrVisit *v, int ailment, int animal, double bodyL, double countL, double reasonL, DrRand rnd) {
	memset(v, 0, sizeof *v);
	v->ailment = ailment;
	v->animal = animal;
	v->side = (int)rnd(2);
	v->bodyL = bodyL;
	v->countL = countL;
	v->reasonL = reasonL;
	v->maxTier = DrBodyTier(bodyL);
	v->markShown = bodyL < 2.6;
	v->markPulse = bodyL < kTier2At;
	v->numeral = countL >= kNumeralAt;
	v->numberHeld = countL >= kHeldAt;
	v->dots = countL < kNoDotsAt;
	v->nervous = rnd(100) < 30;
	DrReasonKnobs(reasonL, v);
	int lo, hi;
	DrCountRange(countL, &lo, &hi);
	switch (ailment) {
		case DrABump: {
			int p1 = DrPickPart(bodyL, -1, animal, rnd);
			DrOneStep(v, DrUse, DrPlaster, p1, 0);
			if (bodyL >= kTwoAt && rnd(1000) < (unsigned)((0.3 + 0.4 * DrRamp(bodyL, kTwoAt, kTwoAt + 0.8)) * 1000)) {
				int p2 = DrPickPart(bodyL, p1, animal, rnd);
				v->steps[0].nparts = 2;
				v->steps[0].parts[1] = p2;
			}
			break;
		}
		case DrASniffles:
			DrOneStep(v, DrUse, DrTissue, DrNose, 0);
			break;
		case DrAFever:
			DrOneStep(v, DrUse, DrThermo, -1, 0);
			DrOneStep(v, DrDose, DrMedicine, -1, lo + (int)rnd((unsigned)(hi - lo + 1)));
			break;
		case DrASpots: {
			int slo = lo < 2 ? 2 : lo, shi = hi > 10 ? 10 : hi;
			if (shi < slo) shi = slo;
			DrOneStep(v, DrDab, DrCream, -1, slo + (int)rnd((unsigned)(shi - slo + 1)));
			break;
		}
		case DrATummy:
			DrOneStep(v, DrUse, DrSteth, DrTummy, 0);
			DrOneStep(v, DrUse, DrWarmBottle, DrTummy, 0);
			break;
		case DrABreak:
			v->limb = (int)rnd(4);
			DrOneStep(v, DrFind, DrXray, v->limb < 2 ? DrArm : DrLeg, 0);
			DrOneStep(v, DrWrap, DrCastRoll, v->limb < 2 ? DrArm : DrLeg, 0);
			break;
		default:
			DrOneStep(v, DrFind, DrScope, DrEar, 0);
			DrOneStep(v, DrUse, DrTweezers, DrEar, 0);
			break;
	}
}

// Meet the ailments in order, one at a time; afterwards a weighted draw that skips the last two.
DR_FN int DrChooseAilment(unsigned seenMask, int last, int prev, DrRand rnd) {
	for (int a = 0; a < DrAilmentCount; a++)
		if (!(seenMask & (1u << a)) && a != last) return a;
	static const int weight[DrAilmentCount] = { 5, 2, 4, 4, 3, 4, 3 };
	int total = 0, w[DrAilmentCount];
	for (int a = 0; a < DrAilmentCount; a++) {
		w[a] = (a == last || a == prev) ? 0 : weight[a];
		total += w[a];
	}
	int r = (int)rnd((unsigned)total);
	for (int a = 0; a < DrAilmentCount; a++) {
		if (r < w[a]) return a;
		r -= w[a];
	}
	return DrABump;
}

DR_FN int DrChooseAnimal(int last, DrRand rnd) {
	int a = (int)rnd(DrAnimalCount - 1);
	return a >= last ? a + 1 : a;   // never the same patient twice running
}

// Spots on the patient: well apart, never on the eyes. Positions are patient-local.
typedef struct { DrPt c; float rx, ry; } DrArea;
DR_FN int DrSpotAreas(DrArea *out) {
	int n = 0;
	out[n++] = (DrArea){ { 0, 72 }, 66, 70 };       // tummy and chest
	out[n++] = (DrArea){ { -118, 100 }, 14, 22 };   // upper arms
	out[n++] = (DrArea){ { 118, 100 }, 14, 22 };
	out[n++] = (DrArea){ { 0, 262 }, 36, 12 };      // forehead
	out[n++] = (DrArea){ { -60, 208 }, 14, 12 };    // cheeks
	out[n++] = (DrArea){ { 60, 208 }, 14, 12 };
	out[n++] = (DrArea){ { -50, -20 }, 14, 22 };    // legs
	out[n++] = (DrArea){ { 50, -20 }, 14, 22 };
	return n;
}
static const float kSpotGap = 40;
DR_FN void DrSpotPositions(int n, DrRand rnd, DrPt *out) {
	DrArea ar[8];
	int na = DrSpotAreas(ar);
	float total = 0, wt[8];
	for (int i = 0; i < na; i++) { wt[i] = ar[i].rx * ar[i].ry; total += wt[i]; }
	float gap = kSpotGap;
	int placed = 0, tries = 0;
	while (placed < n) {
		if (++tries > 300) { gap *= 0.85f; tries = 0; }
		float pick = (float)rnd(10000) / 10000 * total;
		int ai = 0;
		while (ai < na - 1 && pick >= wt[ai]) { pick -= wt[ai]; ai++; }
		DrPt c = { ar[ai].c.x + ((float)rnd(2001) / 1000 - 1) * ar[ai].rx, ar[ai].c.y + ((float)rnd(2001) / 1000 - 1) * ar[ai].ry };
		float ex = (c.x - ar[ai].c.x) / ar[ai].rx, ey = (c.y - ar[ai].c.y) / ar[ai].ry;
		if (ex * ex + ey * ey > 1) continue;
		bool ok = true;
		for (int i = 0; i < placed; i++) if (hypotf(c.x - out[i].x, c.y - out[i].y) < gap) { ok = false; break; }
		if (!ok) continue;
		out[placed++] = c;
	}
}

#pragma mark - Voice clip names

// Every clip is "doctor_<kind>_<word>". Builders write into buf.
DR_FN const char *DrClip(char *buf, size_t n, const char *kind, const char *word) {
	snprintf(buf, n, "doctor_%s_%s", kind, word);
	return buf;
}
DR_FN const char *DrClipN(char *buf, size_t n, const char *kind, int num) {
	snprintf(buf, n, "doctor_%s_%d", kind, num);
	return buf;
}
static const int kMaxCount = 15;   // counting clips n_1 .. n_15
static const char *const kCastColors[6] = { "red", "orange", "yellow", "green", "blue", "purple" };

#endif

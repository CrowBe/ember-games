// Host-side test of the Feed the Fish task generator (run via tools/test_fish.sh).
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef double CGFloat;
typedef signed char BOOL;
#define YES 1
#define NO 0
#define NS_ENUM(type, name) type name; enum

#include "model.inc"

static char gVoices[1024][40];
static int gNVoices, gFailures;

static void fail(const char *what, const EGTask *t) {
	if (gFailures++ < 30) {
		fprintf(stderr, "FAIL %s (kind %d rung %d sim %.2f clips", what, t->kind, t->rung, t->sim);
		for (int i = 0; i < t->nClips; i++) fprintf(stderr, " %s", t->clips[i]);
		fprintf(stderr, ")\n");
		for (int i = 0; i < t->nFish; i++)
			fprintf(stderr, "   fish %d: color %d size %d pattern %d pcolor %d\n", i, t->fish[i].color,
				t->fish[i].size, t->fish[i].pattern, t->fish[i].pcolor);
	}
}

static void voice(const char *name, const EGTask *t) {
	for (int i = 0; i < gNVoices; i++)
		if (!strcmp(gVoices[i], name)) return;
	char msg[80];
	snprintf(msg, sizeof msg, "missing voice %s", name);
	fail(msg, t);
}

static int countMatches(const EGTask *t, EGLook want) {
	int n = 0;
	for (int i = 0; i < t->nFish; i++) n += Matches(t->fish[i], want);
	return n;
}

static void checkFish(const EGTask *t) {
	if (t->nFish < 3 || t->nFish > kMaxFish) fail("fish count", t);
	for (int i = 0; i < t->nFish; i++) {
		EGLook l = t->fish[i];
		if (l.color < 0 || l.color >= kColorCount) fail("bad colour", t);
		if (l.pattern == EGPlain && l.pcolor != -1) fail("plain fish with a pattern colour", t);
		if (l.pattern != EGPlain && (l.pcolor < 0 || !Contrasts(l.color, l.pcolor))) fail("pattern does not contrast", t);
		BOOL shadeTask = (t->kind == EGTaskFind && t->rung == kRungShade) || t->kind == EGTaskMix;
		if (l.color >= kBasicCount && !shadeTask) fail("shade outside shade task", t);
		if (t->kind != EGTaskSort && t->kind != EGTaskMix) {
			EGClip c;
			for (int s = 0; s < t->nSteps; s++) {
				LabelFor(l, t->want[s], c);
				voice(c, t);
			}
		}
	}
	for (int i = 0; i < t->nClips; i++) voice(t->clips[i], t);
}

// Stats per find rung.
static double sFish[kRungMax + 1], sNear[kRungMax + 1], sAllNeeded[kRungMax + 1], sLure[kRungMax + 1];
static double sHiAll[kRungMax + 1], sHiFish[kRungMax + 1], sLoFish[kRungMax + 1];
static int sN[kRungMax + 1], sHi[kRungMax + 1];

static int named(EGLook w) { return (w.color >= 0) + (w.size >= 0) + (w.pattern >= 0) + (w.pcolor >= 0); }

static void findStats(const EGTask *t) {
	EGLook w = t->want[0];
	int k = named(w), near = 0, lure = 0;
	int needed[4] = { 0 };
	for (int i = 0; i < t->nFish; i++) {
		EGLook l = t->fish[i];
		if (Matches(l, w)) continue;
		int diff = (w.color >= 0 && l.color != w.color) + (w.size >= 0 && l.size != w.size)
			+ (w.pattern >= 0 && l.pattern != w.pattern) + (w.pcolor >= 0 && l.pcolor != w.pcolor);
		if (diff == 1) near++;
		if (w.pcolor >= 0 && l.color == w.pcolor) lure++;
		EGLook drop[4] = { w, w, w, w };
		// The word is needed if some distractor fits the prompt without it.
		drop[0].color = drop[1].size = drop[2].pattern = drop[3].pcolor = -1;
		for (int a = 0; a < 4; a++) if (Matches(l, drop[a])) needed[a] = 1;
	}
	int all = 1;
	if (w.color >= 0) all &= needed[0];
	if (w.size >= 0) all &= needed[1];
	if (w.pattern >= 0) all &= needed[2];
	if (w.pcolor >= 0) all &= needed[3];
	sN[t->rung]++;
	sFish[t->rung] += t->nFish;
	sNear[t->rung] += near;
	sAllNeeded[t->rung] += k >= 2 ? all : 1;
	sLure[t->rung] += lure > 0;
	if (t->sim >= 0.7) { sHi[t->rung]++; sHiAll[t->rung] += k >= 2 ? all : 1; sHiFish[t->rung] += t->nFish; }
	else if (t->sim < 0.3) sLoFish[t->rung] += t->nFish;
}

int main(int argc, char **argv) {
	FILE *f = fopen(argv[1], "r");
	while (gNVoices < 1024 && fgets(gVoices[gNVoices], 40, f)) {
		gVoices[gNVoices][strcspn(gVoices[gNVoices], "\r\n ")] = 0;
		gNVoices++;
	}
	fclose(f);
	int per = argc > 2 ? atoi(argv[2]) : 1000, total = 0;
	int rungSeen[kRungMax + 1] = { 0 };

	// Every body colour must take at least one pattern colour.
	for (int c = 0; c < kColorCount; c++)
		if (PatternColorFor(c, -1) < 0) fprintf(stderr, "note: no pattern colour reads on %s\n", kColors[c].name);

	for (CGFloat level = 1; level <= 11.5 + 1e-9; level += 0.1) {
		for (int i = 0; i < per; i++, total++) {
			EGTask t = MakeFind(level);
			rungSeen[t.rung]++;
			checkFish(&t);
			if (t.nSteps == 1) {
				if (countMatches(&t, t.want[0]) != 1) fail("find: not exactly one right fish", &t);
				if (t.nClips < 1 || t.nClips > 2) fail("find: clip count", &t);
			} else {
				if (countMatches(&t, t.want[0]) != 1 || countMatches(&t, t.want[1]) != 1) fail("two-step: not one per step", &t);
				for (int j = 0; j < t.nFish; j++)
					if (Matches(t.fish[j], t.want[0]) && Matches(t.fish[j], t.want[1])) fail("two-step: fish matches both", &t);
				if (t.nClips != 2) fail("two-step: clip count", &t);
			}
			if (t.nSteps == 1) findStats(&t);
			EGClip c;
			LabelFor(t.fish[0], t.want[0], c);
			voice(c, &t);
		}
	}
	for (CGFloat level = 1; level <= 6 + 1e-9; level += 0.1) {
		for (int i = 0; i < per; i++, total++) {
			EGTask t = MakeCount(level);
			checkFish(&t);
			int m = countMatches(&t, t.want[0]);
			if (t.need < 2 || t.need > 4 || m < t.need || m > t.need + 1) fail("count: wrong number of right fish", &t);
			char num[16];
			snprintf(num, sizeof num, "snow_%d", t.need);
			voice(num, &t);
		}
	}
	for (int rule = kSortColour2; rule <= kSortMax; rule++) {
		for (CGFloat level = rule - 0.5; level <= rule + 0.5; level += 0.1) {
			for (int i = 0; i < per; i++, total++) {
				EGTask t = MakeSort(rule, level);
				checkFish(&t);
				int used[3] = { 0 };
				for (int j = 0; j < t.nFish; j++) {
					int homes = 0;
					for (int h = 0; h < t.nHomes; h++)
						if (Matches(t.fish[j], t.homes[h])) { homes++; used[h] = 1; }
					if (homes != 1) fail("sort: fish without exactly one home", &t);
					EGClip lab[2];
					int n = SortLabel(t.fish[j], rule, lab);
					for (int k = 0; k < n; k++) voice(lab[k], &t);
				}
				for (int h = 0; h < t.nHomes; h++) if (!used[h]) fail("sort: empty home", &t);
			}
		}
	}
	for (CGFloat level = 1; level <= 3.5 + 1e-9; level += 0.1) {
		for (int i = 0; i < per; i++, total++) {
			EGTask t = MakeMix(level);
			checkFish(&t);
			if (countMatches(&t, t.want[0]) != 1) fail("mix: not exactly one right fish", &t);
			char made[40];
			snprintf(made, sizeof made, "fish_made_%s", kColors[t.want[0].color].name);
			voice(made, &t);
			for (int j = 0; j < t.nFish; j++) {
				snprintf(made, sizeof made, "fish_is_%s", kColors[t.fish[j].color].name);
				voice(made, &t);
			}
		}
	}

	printf("%d tasks, %d failures\n", total, gFailures);
	printf("Find rungs (one-step prompts). near = distractors one word away; needed = every word in the\n"
		"prompt rules out some fish; hi = trials at sim >= 0.7. Rung 10 is the two-step prompt.\n");
	printf("rung   seen  fish  fish@hi  near  needed  needed@hi  lure\n");
	for (int r = 1; r <= kRungMax; r++) {
		double n = sN[r] ? sN[r] : 1, h = sHi[r] ? sHi[r] : 1;
		printf("%4d %6d  %4.1f  %7.1f  %4.1f  %5.0f%%  %8.0f%%  %3.0f%%\n", r, rungSeen[r], sFish[r] / n, sHiFish[r] / h,
			sNear[r] / n, 100 * sAllNeeded[r] / n, 100 * sHiAll[r] / h, 100 * sLure[r] / n);
	}
	return gFailures ? 1 : 0;
}

// Host-side test of the Doctor model (run via tools/test_doctor.sh).
// Checks the body (every part reachable, none swallowed by a neighbour), the visit builder at every
// level combination, the ailment order, spot placement, and that every voice clip it can name exists.
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "EGDoctorModel.h"

static char gVoices[2048][64];
static int gNVoices, gFailures;
static unsigned gSeed = 12345;

static unsigned rnd(unsigned n) {   // xorshift, deterministic
	gSeed ^= gSeed << 13; gSeed ^= gSeed >> 17; gSeed ^= gSeed << 5;
	return gSeed % n;
}

static void fail(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
#include <stdarg.h>
static void fail(const char *fmt, ...) {
	if (gFailures++ < 40) {
		va_list ap;
		va_start(ap, fmt);
		fputs("FAIL ", stderr);
		vfprintf(stderr, fmt, ap);
		fputc('\n', stderr);
		va_end(ap);
	}
}

static bool haveVoice(const char *name) {
	for (int i = 0; i < gNVoices; i++) if (!strcmp(gVoices[i], name)) return true;
	return false;
}
static void needVoice(const char *name) {
	if (!haveVoice(name)) fail("missing voice clip %s", name);
}

static void checkBody(void) {
	for (int a = 0; a < DrAnimalCount; a++) {
		for (int p = 0; p < DrPartCount; p++) {
			DrSpot sp[4];
			int n = DrPartSpots(p, a, sp);
			for (int k = 0; k < n; k++) {
				int part, side;
				if (!DrHit(sp[k].c, a, &part, &side)) { fail("%s %s centre misses the patient", DrAnimalTable()[a].name, DrPartTable()[p].name); continue; }
				if (part != p) fail("%s: centre of %s hits %s", DrAnimalTable()[a].name, DrPartTable()[p].name, DrPartTable()[part].name);
				if (DrPartTable()[p].paired && side != sp[k].side) fail("%s side wrong", DrPartTable()[p].name);
			}
		}
	}
	// How much of its own disc each part keeps (a thumb or heel must stay big enough to hit).
	printf("part       area kept of its disc (teddy / elephant)\n");
	for (int p = 0; p < DrPartCount; p++) {
		double kept[2] = { 0, 0 };
		for (int ai = 0; ai < 2; ai++) {
			int a = ai ? DrElephant : DrTeddy, inside = 0, mine = 0;
			DrSpot sp[4];
			int n = DrPartSpots(p, a, sp);
			DrSpot s = sp[n > 1 && p != DrLeg ? 1 : 0];
			for (int dx = -40; dx <= 40; dx++) for (int dy = -40; dy <= 40; dy++) {
				DrPt q = { s.c.x + dx, s.c.y + dy };
				if (hypotf(dx, dy) > s.r) continue;
				inside++;
				int part;
				if (DrHit(q, a, &part, NULL) && part == p) mine++;
			}
			kept[ai] = inside ? (double)mine / inside : 0;
			if (kept[ai] < 0.30) fail("%s keeps only %.0f%% of its disc on %s", DrPartTable()[p].name, kept[ai] * 100, DrAnimalTable()[a].name);
		}
		printf("%-10s %3.0f%% / %3.0f%%\n", DrPartTable()[p].name, kept[0] * 100, kept[1] * 100);
	}
	// Open bed must not count as the patient.
	int part;
	if (DrHit((DrPt){ 300, 100 }, DrTeddy, &part, NULL)) fail("bed beside the patient hits %s", DrPartTable()[part].name);
	if (DrHit((DrPt){ 0, -60 }, DrTeddy, &part, NULL)) fail("gap between the legs hits %s", DrPartTable()[part].name);
}

static void checkStep(const DrVisit *v, const DrStep *s) {
	if (s->tool < 0 || s->tool >= DrToolCount) fail("bad tool");
	if (s->nparts < 1 || s->nparts > 2) fail("bad nparts");
	for (int i = 0; i < s->nparts; i++) {
		if (s->parts[i] >= DrPartCount) fail("bad part");
		if (s->kind == DrUse && s->tool == DrPlaster && (s->parts[i] < 0 || DrPartTable()[s->parts[i]].tier > v->maxTier))
			fail("plaster part %d above tier %d", s->parts[i], v->maxTier);
	}
	if (s->nparts == 2 && (s->parts[0] == s->parts[1] || !DrPartsApart(s->parts[0], s->parts[1], v->animal))) fail("two plasters too close");
	if (s->kind == DrDose && (s->count < 1 || s->count > kMaxCount)) fail("dose count %d", s->count);
	if (s->kind == DrDab && (s->count < 2 || s->count > 10)) fail("spot count %d", s->count);
}

static void checkVisits(void) {
	int made = 0, twos = 0, maxDose = 0, tierSeen[4] = { 0 };
	int perAilment[DrAilmentCount] = { 0 };
	for (int a = 0; a < DrAilmentCount; a++)
		for (double b = 1; b <= 5; b += 0.25)
			for (double c = 1; c <= 10; c += 0.5)
				for (double r = 1; r <= 5; r += 1) {
					for (int rep = 0; rep < 6; rep++) {
						DrVisit v;
						DrBuildVisit(&v, a, DrChooseAnimal(rep % DrAnimalCount, rnd), b, c, r, rnd);
						made++;
						perAilment[a]++;
						if (v.nsteps < 1 || v.nsteps > 2) fail("nsteps %d", v.nsteps);
						for (int i = 0; i < v.nsteps; i++) checkStep(&v, &v.steps[i]);
						if (a == DrABump) {
							if (v.steps[0].nparts == 2) { twos++; if (b < kTwoAt) fail("two plasters at body level %.2f", b); }
							tierSeen[DrPartTable()[v.steps[0].parts[0]].tier]++;
							if (b < kTier2At && DrPartTable()[v.steps[0].parts[0]].tier > 1) fail("tier above level");
						}
						if (a == DrAFever && v.steps[1].count > maxDose) maxDose = v.steps[1].count;
						if (a == DrAFever) {
							int lo, hi;
							DrCountRange(c, &lo, &hi);
							if (v.steps[1].count < lo || v.steps[1].count > hi) fail("dose %d outside %d..%d at %.1f", v.steps[1].count, lo, hi, c);
						}
						if (a == DrABreak && (v.limb < 0 || v.limb > 3)) fail("limb");
						if (v.toolGlow == 0 && v.glowAfterWrong != 0) fail("baked glow with wrong-tool delay");
					}
				}
	printf("visits %d (bump tiers %d/%d/%d, two-plaster visits %d, biggest dose %d)\n", made, tierSeen[1], tierSeen[2], tierSeen[3], twos, maxDose);
	for (int a = 0; a < DrAilmentCount; a++) if (!perAilment[a]) fail("ailment %d never built", a);
	if (maxDose < 12) fail("dose never reaches beyond ten");
	// Every part comes up at the top level.
	int seen[DrPartCount] = { 0 };
	for (int i = 0; i < 4000; i++) {
		DrVisit v;
		DrBuildVisit(&v, DrABump, DrTeddy, 5, 5, 3, rnd);
		for (int k = 0; k < v.steps[0].nparts; k++) seen[v.steps[0].parts[k]]++;
	}
	for (int p = 0; p < DrPartCount; p++) if (!seen[p]) fail("part %s never asked for", DrPartTable()[p].name);
	// A part's tier comes up at its level but not before.
	for (double L = 1; L < 1.8; L += 0.1) for (int i = 0; i < 300; i++)
		if (DrPartTable()[DrPickPart(L, -1, DrBunny, rnd)].tier != 1) fail("tier 2 part below its unlock");
}

static void checkOrder(void) {
	unsigned seen = 0;
	int last = -1, prev = -1;
	for (int i = 0; i < DrAilmentCount; i++) {
		int a = DrChooseAilment(seen, last, prev, rnd);
		if (a != i) fail("introduction order: visit %d is ailment %d", i, a);
		seen |= 1u << a;
		prev = last;
		last = a;
	}
	int count[DrAilmentCount] = { 0 };
	for (int i = 0; i < 20000; i++) {
		int a = DrChooseAilment(seen, last, prev, rnd);
		if (a == last || a == prev) fail("repeat within two visits");
		count[a]++;
		prev = last;
		last = a;
	}
	printf("ailment share after the introductions:");
	for (int a = 0; a < DrAilmentCount; a++) printf(" %s %.0f%%", DrAilmentName(a), count[a] / 200.0);
	printf("\n");
	// A mask with only the first seen still introduces the rest in order.
	if (DrChooseAilment(1u, DrABump, -1, rnd) != DrASniffles) fail("resume order");
	int lastA = -1;
	for (int i = 0; i < 200; i++) {
		int a = DrChooseAnimal(lastA, rnd);
		if (a == lastA) fail("same patient twice");
		lastA = a;
	}
}

static void checkSpots(void) {
	DrArea ar[8];
	int na = DrSpotAreas(ar);
	double worst = 1e9;
	for (int n = 2; n <= 10; n++) for (int rep = 0; rep < 400; rep++) {
		DrPt pts[10];
		DrSpotPositions(n, rnd, pts);
		for (int i = 0; i < n; i++) {
			bool in = false;
			for (int k = 0; k < na; k++) {
				float ex = (pts[i].x - ar[k].c.x) / ar[k].rx, ey = (pts[i].y - ar[k].c.y) / ar[k].ry;
				if (ex * ex + ey * ey <= 1.001f) in = true;
			}
			if (!in) fail("spot outside the body");
			for (int j = 0; j < i; j++) {
				double d = hypotf(pts[i].x - pts[j].x, pts[i].y - pts[j].y);
				if (d < worst) worst = d;
			}
		}
	}
	printf("closest two spots ever: %.0f pt\n", worst);
	if (worst < 26) fail("spots only %.0f pt apart", worst);
}

static void checkClips(void) {
	char b[64];
	static const char *const kinds[] = { "bump", "name", "thats", "find", "oneon", "andon" };
	for (int p = 0; p < DrPartCount; p++)
		for (unsigned k = 0; k < sizeof kinds / sizeof *kinds; k++) needVoice(DrClip(b, sizeof b, kinds[k], DrPartTable()[p].name));
	for (int n = 1; n <= kMaxCount; n++) { needVoice(DrClipN(b, sizeof b, "n", n)); needVoice(DrClipN(b, sizeof b, "spoons", n)); needVoice(DrClipN(b, sizeof b, "got", n)); }
	for (int n = 1; n <= 10; n++) needVoice(DrClipN(b, sizeof b, "gone", n));
	for (int c = 0; c < 6; c++) needVoice(DrClip(b, sizeof b, "cast", kCastColors[c]));
	for (int t = 0; t < DrTrayCount; t++) needVoice(DrClip(b, sizeof b, "try", DrToolName(t)));
	for (int a = 0; a < DrAilmentCount; a++) {
		if (a == DrABreak) { needVoice("doctor_ask_break_arm"); needVoice("doctor_ask_break_leg"); }
		else needVoice(DrClip(b, sizeof b, "ask", DrAilmentName(a)));
		needVoice(DrClip(b, sizeof b, "still", DrAilmentName(a)));
	}
}

int main(int argc, char **argv) {
	if (argc > 1) {
		FILE *f = fopen(argv[1], "r");
		char line[128];
		while (f && fgets(line, sizeof line, f) && gNVoices < 2048) {
			line[strcspn(line, "\n")] = 0;
			if (line[0]) strncpy(gVoices[gNVoices++], line, 63);
		}
		if (f) fclose(f);
	}
	checkBody();
	checkVisits();
	checkOrder();
	checkSpots();
	if (gNVoices) checkClips();
	if (gFailures) { fprintf(stderr, "%d failures\n", gFailures); return 1; }
	printf("OK\n");
	return 0;
}

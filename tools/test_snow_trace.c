// Off-device check of the numeral tracing rule in Sources/Games/EGSnowTrace.h.
// Run: cc -O2 -ISources/Games tools/test_snow_trace.c -lm -o /tmp/tt && /tmp/tt
//
// Simulates fingers on every digit at the game's scale and tolerance range: careful,
// wobbly and fast tracing must finish every stroke; a straight shortcut, scribbling and
// tapping ahead must not.
#include <stdio.h>
#include <stdlib.h>
#include "EGSnowTrace.h"

#define MAXP 2400
static float kScale = 4.4f; // single digits; two-digit numbers use 4.4 * 0.85
static const float kStep = 3.0f;

typedef struct { EGTPt pts[MAXP]; int n, starts[EGT_MAX_STROKES + 1], ns; } Path;

static void build(Path *p, int digit) {
	p->n = 0; p->ns = 0;
	egt_build_digit(digit, 100, 700, kScale, kStep, p->pts, &p->n, MAXP, p->starts, &p->ns);
	p->starts[p->ns] = p->n;
}

static float frand(void) { return (float)rand() / RAND_MAX; }

// Runs one stroke with a list of finger positions (one touch event each, first = touch down).
static int run(const Path *p, int s, const EGTPt *f, int nf, float tol) {
	int cur = p->starts[s], last = p->starts[s + 1] - 1;
	for (int i = 1; i < nf; i++) cur = egt_drag(p->pts, cur, last, f[i - 1], f[i], tol, kStep);
	return cur;
}

static float frac(const Path *p, int s, int cur) {
	int a = p->starts[s], b = p->starts[s + 1] - 1;
	return b > a ? (float)(cur - a) / (b - a) : 1;
}

static EGTPt finger[20000];

// Finger follows the path with every `every`-th point, offset sideways by `wobble`
// (a slow sine plus jitter).
static int along(const Path *p, int s, int every, float wobble, float jitter) {
	int a = p->starts[s], b = p->starts[s + 1] - 1, n = 0;
	for (int i = a; ; i += every) {
		if (i > b) i = b;
		int i2 = i < b ? i + 1 : i, i1 = i < b ? i : i - 1;
		float tx = p->pts[i2].x - p->pts[i1].x, ty = p->pts[i2].y - p->pts[i1].y, tl = hypotf(tx, ty);
		if (tl == 0) tl = 1;
		float off = wobble * sinf((i - a) * 0.05f) + jitter * (frand() * 2 - 1);
		finger[n++] = (EGTPt){ p->pts[i].x - ty / tl * off, p->pts[i].y + tx / tl * off };
		if (i == b) break;
	}
	// Keep sliding a little past the end, as a finger does.
	finger[n] = finger[n - 1]; n++;
	return n;
}

int main(void) {
	srand(7);
	int fails = 0;
	const float tols[2] = { 64, 95 };
	printf("digit strokes points length(px)\n");
	for (int d = 0; d <= 9; d++) {
		Path p; build(&p, d);
		printf("  %d  %d  %4d  %5.0f\n", d, p.ns, p.n, p.n * kStep);
	}
	for (int ti = 0; ti < 4; ti++) {
		float tol = tols[ti % 2];
		kScale = ti < 2 ? 4.4f : 4.4f * 0.85f;
		printf("\nscale %.2f, tolerance %.0f px: share of each stroke completed (min over strokes)\n", kScale, tol);
		printf("digit careful wobbly fast  shortcut scribble ahead-tap\n");
		for (int d = 0; d <= 9; d++) {
			Path p; build(&p, d);
			float careful = 1, wobbly = 1, fast = 1, shortcut = 0, scrib = 0, tap = 0;
			for (int s = 0; s < p.ns; s++) {
				int last = p.starts[s + 1] - 1, n;
				n = along(&p, s, 5, 0, 0);            // 15 px per event, on the line
				float f = frac(&p, s, run(&p, s, finger, n, tol)); if (f < careful) careful = f;
				n = along(&p, s, 7, tol * 0.6f, 12);   // sideways wobble up to 60% of tolerance
				f = frac(&p, s, run(&p, s, finger, n, tol)); if (f < wobbly) wobbly = f;
				n = along(&p, s, 20, 10, 8);           // 60 px per event (a quick swipe)
				f = frac(&p, s, run(&p, s, finger, n, tol)); if (f < fast) fast = f;
				// Straight line from the stroke's start to its end.
				EGTPt a = p.pts[p.starts[s]], b = p.pts[last];
				n = 0;
				for (int k = 0; k <= 40; k++) finger[n++] = (EGTPt){ a.x + (b.x - a.x) * k / 40, a.y + (b.y - a.y) * k / 40 };
				// (Only curved strokes: on a straight stroke the shortcut is the path.)
				f = frac(&p, s, run(&p, s, finger, n, tol));
				if (egt_dist(a, b) < 0.9f * (last - p.starts[s]) * kStep && f > shortcut) shortcut = f;
				// Scribble: 150 random 30 px moves over the numeral's box, starting at the start dot.
				n = 0; finger[n++] = a;
				for (int k = 0; k < 150; k++) {
					EGTPt q = finger[n - 1];
					float ang = frand() * 6.2832f;
					q.x += cosf(ang) * 30; q.y += sinf(ang) * 30;
					q.x = fminf(fmaxf(q.x, 80), 100 + 60 * kScale + 20);
					q.y = fminf(fmaxf(q.y, 700 - 100 * kScale - 20), 720);
					finger[n++] = q;
				}
				f = frac(&p, s, run(&p, s, finger, n, tol)); if (f > scrib) scrib = f;
				// Touch down 2/3 along the stroke (at least 150 px ahead) and wiggle there.
				int ahead = p.starts[s] + (last - p.starts[s]) * 2 / 3;
				if (ahead < p.starts[s] + 50) ahead = p.starts[s] + 50;
				if (ahead > last) ahead = last;
				EGTPt e = p.pts[ahead];
				n = 0;
				for (int k = 0; k < 30; k++) finger[n++] = (EGTPt){ e.x + (frand() - 0.5f) * 20, e.y + (frand() - 0.5f) * 20 };
				f = frac(&p, s, run(&p, s, finger, n, tol)); if (f > tap) tap = f;
			}
			printf("  %d   %4.2f   %4.2f  %4.2f   %4.2f     %4.2f     %4.2f\n", d, careful, wobbly, fast, shortcut, scrib, tap);
			// Pass: tracing finishes (within the last 2 points, the game's threshold); tapping ahead does nothing.
			if (careful < 0.99f || wobbly < 0.99f || fast < 0.99f || tap > 0.05f) { fails++; printf("     ^ FAIL\n"); }
			if (shortcut > 0.8f) { fails++; printf("     ^ FAIL (shortcut finished a curve)\n"); }
		}
	}
	kScale = 4.4f;
	// Lift mid-stroke: the second touch starts at the follower and finishes; a touch elsewhere does nothing.
	{
		Path p; build(&p, 2);
		int n = along(&p, 0, 5, 0, 0), half = n / 2;
		int cur = run(&p, 0, finger, half, 64);
		int last = p.starts[1] - 1, c2 = cur;
		EGTPt far = { 600, 300 };
		c2 = egt_drag(p.pts, c2, last, far, (EGTPt){ 610, 290 }, 64, kStep);
		int c3 = cur;
		for (int i = half; i < n; i++) c3 = egt_drag(p.pts, c3, last, finger[i - 1], finger[i], 64, kStep);
		printf("\nlift: after half %.2f, far touch %.2f, resumed %.2f\n", frac(&p, 0, cur), frac(&p, 0, c2), frac(&p, 0, c3));
		if (c2 != cur || c3 < last - 2) { fails++; printf("  ^ FAIL\n"); }
	}
	printf("\n%s\n", fails ? "FAILED" : "all passed");
	return fails != 0;
}

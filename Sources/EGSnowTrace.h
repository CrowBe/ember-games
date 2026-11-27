// Numeral tracing geometry for Snowflake Count: hand-authored stroke paths for the digits
// and the path-following rule. Plain C with no UIKit/Foundation, so tools/test_snow_trace.c
// can compile and test exactly this code on Linux.
//
// Digits are authored in a 60 x 100 box, y down (like writing on paper), every stroke
// starting at its top. Each "M" starts a new stroke (a pen lift). See docs/design/snow.md
// for why each digit has the shape and stroke order it has.
#ifndef EG_SNOW_TRACE_H
#define EG_SNOW_TRACE_H

#include <math.h>

typedef struct { float x, y; } EGTPt;

enum { EGT_END = 0, EGT_MOVE, EGT_LINE, EGT_CUBIC };

#define EGT_BOX_W 60.0f
#define EGT_BOX_H 100.0f
#define EGT_MAX_STROKES 6

// clang-format off
static const float kEGTDigit0[] = {
	EGT_MOVE, 30, 0,
	EGT_CUBIC, 13, 0, 3, 22, 3, 50,
	EGT_CUBIC, 3, 78, 13, 100, 30, 100,
	EGT_CUBIC, 47, 100, 57, 78, 57, 50,
	EGT_CUBIC, 57, 22, 47, 0, 30, 0,
	EGT_END };
// One straight line down (no flag, no base: the simplest form for a 3-year-old).
static const float kEGTDigit1[] = {
	EGT_MOVE, 30, 0, EGT_LINE, 30, 100, EGT_END };
// Over the top, slide down to the left corner, then across: one stroke.
static const float kEGTDigit2[] = {
	EGT_MOVE, 6, 24,
	EGT_CUBIC, 8, 8, 20, 0, 31, 0,
	EGT_CUBIC, 46, 0, 56, 10, 56, 25,
	EGT_CUBIC, 56, 44, 36, 62, 5, 100,
	EGT_LINE, 58, 100,
	EGT_END };
// Around the top bump to the middle, around the bottom bump: one stroke.
static const float kEGTDigit3[] = {
	EGT_MOVE, 7, 12,
	EGT_CUBIC, 15, 3, 25, 0, 32, 0,
	EGT_CUBIC, 46, 0, 54, 10, 54, 23,
	EGT_CUBIC, 54, 37, 43, 47, 27, 48,
	EGT_CUBIC, 45, 48, 57, 60, 57, 74,
	EGT_CUBIC, 57, 90, 45, 100, 30, 100,
	EGT_CUBIC, 19, 100, 10, 96, 4, 88,
	EGT_END };
// Open 4, as most preschool programs teach it: little line down and across, then a
// big line down. Two strokes, no diagonal.
static const float kEGTDigit4[] = {
	EGT_MOVE, 10, 0, EGT_LINE, 7, 62, EGT_LINE, 58, 62,
	EGT_MOVE, 44, 0, EGT_LINE, 44, 100,
	EGT_END };
// Down, around the belly, then the flat hat on top: two strokes.
static const float kEGTDigit5[] = {
	EGT_MOVE, 11, 2,
	EGT_LINE, 8, 45,
	EGT_CUBIC, 17, 38, 25, 36, 32, 36,
	EGT_CUBIC, 48, 36, 57, 50, 57, 67,
	EGT_CUBIC, 57, 87, 44, 100, 29, 100,
	EGT_CUBIC, 18, 100, 9, 95, 4, 87,
	EGT_MOVE, 11, 2, EGT_LINE, 55, 2,
	EGT_END };
// Curve down the left side and loop round: one stroke.
static const float kEGTDigit6[] = {
	EGT_MOVE, 50, 4,
	EGT_CUBIC, 30, -4, 6, 14, 5, 55,
	EGT_CUBIC, 4, 85, 15, 100, 31, 100,
	EGT_CUBIC, 48, 100, 57, 88, 57, 74,
	EGT_CUBIC, 57, 58, 45, 48, 31, 48,
	EGT_CUBIC, 17, 48, 7, 58, 6, 70,
	EGT_END };
// Flat top, then a straight slide down: one stroke.
static const float kEGTDigit7[] = {
	EGT_MOVE, 5, 4, EGT_LINE, 55, 4, EGT_LINE, 22, 100, EGT_END };
// The "S then back up" 8: one stroke that ends where it began.
static const float kEGTDigit8[] = {
	EGT_MOVE, 52, 15,
	EGT_CUBIC, 48, 5, 40, 0, 30, 0,
	EGT_CUBIC, 17, 0, 8, 9, 8, 22,
	EGT_CUBIC, 8, 36, 20, 43, 30, 48,
	EGT_CUBIC, 43, 54, 56, 62, 56, 76,
	EGT_CUBIC, 56, 91, 45, 100, 30, 100,
	EGT_CUBIC, 15, 100, 4, 91, 4, 76,
	EGT_CUBIC, 4, 62, 17, 54, 30, 48,
	EGT_CUBIC, 40, 43, 52, 36, 52, 15,
	EGT_END };
// A ball, then a straight line down: one stroke.
static const float kEGTDigit9[] = {
	EGT_MOVE, 54, 24,
	EGT_CUBIC, 52, 9, 43, 2, 31, 2,
	EGT_CUBIC, 17, 2, 7, 12, 7, 26,
	EGT_CUBIC, 7, 40, 17, 50, 31, 50,
	EGT_CUBIC, 45, 50, 54, 40, 54, 24,
	EGT_LINE, 54, 100,
	EGT_END };
// clang-format on

static const float *const kEGTDigits[10] = {
	kEGTDigit0, kEGTDigit1, kEGTDigit2, kEGTDigit3, kEGTDigit4,
	kEGTDigit5, kEGTDigit6, kEGTDigit7, kEGTDigit8, kEGTDigit9,
};

// Single digits from easiest to hardest to form: straight lines first, then one curve,
// then curves that change direction, then 5 (two strokes, curve + hat) and 8 (crossing).
static const int kEGTDigitOrder[9] = { 1, 7, 4, 6, 9, 2, 3, 5, 8 };

static inline float egt_dist(EGTPt a, EGTPt b) {
	return hypotf(a.x - b.x, a.y - b.y);
}

// Uniform-spacing resampler state.
typedef struct {
	EGTPt *out;
	int n, max;
	EGTPt prev;
	float acc, step;
} EGTSampler;

static inline void egt_emit(EGTSampler *s, EGTPt p) {
	if (s->n < s->max) s->out[s->n++] = p;
}

// Feed one densely sampled raw point; emits points every `step` units of arc length.
static inline void egt_feed(EGTSampler *s, EGTPt q) {
	float d = egt_dist(s->prev, q);
	while (d > 0 && s->acc + d >= s->step) {
		float t = (s->step - s->acc) / d;
		EGTPt e = { s->prev.x + (q.x - s->prev.x) * t, s->prev.y + (q.y - s->prev.y) * t };
		egt_emit(s, e);
		s->prev = e;
		s->acc = 0;
		d = egt_dist(s->prev, q);
	}
	s->acc += d;
	s->prev = q;
}

// Builds digit `digit` (0..9) with its box's top-left at (ox, oy) in a y-up screen space,
// scaled by `scale`, resampled every `step` screen units. Appends to out[*n..max) and
// appends each stroke's first index to starts[*nStrokes]. Returns the number of strokes added.
static inline int egt_build_digit(int digit, float ox, float oy, float scale, float step,
	EGTPt *out, int *n, int max, int *starts, int *nStrokes) {
	const float *d = kEGTDigits[digit % 10];
	EGTSampler s = { out, *n, max, { 0, 0 }, 0, step };
	int added = 0;
	EGTPt cur = { 0, 0 };
	int i = 0;
#define EGT_MAP(px, py) ((EGTPt){ ox + (px) * scale, oy - (py) * scale })
	for (;;) {
		int op = (int)d[i];
		if (op == EGT_MOVE || op == EGT_END) {
			// Close the previous stroke on its exact end point.
			if (added > 0) {
				if (s.acc > step * 0.35f) egt_emit(&s, cur);
				else if (s.n > 0) s.out[s.n - 1] = cur;
			}
			if (op == EGT_END) break;
			cur = EGT_MAP(d[i + 1], d[i + 2]);
			if (*nStrokes < EGT_MAX_STROKES) starts[(*nStrokes)++] = s.n;
			added++;
			egt_emit(&s, cur);
			s.prev = cur;
			s.acc = 0;
			i += 3;
		} else if (op == EGT_LINE) {
			EGTPt a = cur, b = EGT_MAP(d[i + 1], d[i + 2]);
			int k = (int)ceilf(egt_dist(a, b) / 1.5f);
			if (k < 1) k = 1;
			for (int j = 1; j <= k; j++) {
				float t = (float)j / k;
				egt_feed(&s, (EGTPt){ a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t });
			}
			cur = b;
			i += 3;
		} else { // EGT_CUBIC
			EGTPt p0 = cur, p1 = EGT_MAP(d[i + 1], d[i + 2]), p2 = EGT_MAP(d[i + 3], d[i + 4]),
				p3 = EGT_MAP(d[i + 5], d[i + 6]);
			int k = 96;
			for (int j = 1; j <= k; j++) {
				float t = (float)j / k, u = 1 - t;
				float a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, e = t * t * t;
				egt_feed(&s, (EGTPt){ a * p0.x + b * p1.x + c * p2.x + e * p3.x,
					a * p0.y + b * p1.y + c * p2.y + e * p3.y });
			}
			cur = p3;
			i += 7;
		}
	}
#undef EGT_MAP
	*n = s.n;
	return added;
}

// The path-following rule. The follower sits on point `cur` of a stroke whose last point is
// `last`. A finger at `p` moves it forward only to the nearest point within the next
// `window` points, only if the finger is within `tol` of that point, and by at most
// `maxStep` points. So progress snaps to the path, never runs backwards, and can't jump to
// a later part of the numeral (the second loop of an 8, the end of a 0). The finger must
// also stay near the follower itself: touching down far ahead and wiggling does nothing.
static inline int egt_advance(const EGTPt *pts, int cur, int last, EGTPt p, float tol, int window, int maxStep) {
	if (egt_dist(pts[cur], p) > tol + 20) return cur;
	int hi = cur + window;
	if (hi > last) hi = last;
	int best = cur;
	float bd = egt_dist(pts[cur], p);
	for (int j = cur + 1; j <= hi; j++) {
		float dj = egt_dist(pts[j], p);
		if (dj < bd) { bd = dj; best = j; }
	}
	if (bd > tol) return cur;
	if (best - cur > maxStep) best = cur + maxStep;
	return best;
}

// A finger moved from `from` to `to` (one touch event). Walks the movement in small
// sub-steps so a fast swipe still follows the path, and caps each sub-step's progress to
// about the distance the finger really travelled (scribbling on the spot gets nowhere).
// `step` is the point spacing. Returns the new progress index.
static inline int egt_drag(const EGTPt *pts, int cur, int last, EGTPt from, EGTPt to, float tol, float step) {
	const float sub = 10;
	float len = egt_dist(from, to);
	int k = (int)ceilf(len / sub);
	if (k < 1) k = 1;
	float travel = len / k;
	int maxStep = (int)ceilf(travel * 1.6f / step) + 2;
	int window = (int)ceilf(60 / step);
	for (int j = 1; j <= k; j++) {
		float t = (float)j / k;
		EGTPt q = { from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t };
		cur = egt_advance(pts, cur, last, q, tol, window, maxStep);
	}
	return cur;
}

#endif

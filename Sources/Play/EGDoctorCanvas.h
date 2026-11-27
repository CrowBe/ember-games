// A tiny portable drawing layer for the Doctor game's art. The same drawing code runs on the iPad
// (Core Graphics, called from EGDoctorArt.m) and on the host (cairo, tools/test/doctor_preview.c),
// so every texture can be looked at without the device. Coordinates are y-up; DrBegin sets that
// up and centres the canvas on a chosen point. Colours are 0xRRGGBB plus an alpha.
//
// Only paths, fills, strokes, clips and two kinds of gradient. No arcs (their direction flips with
// the axes), no text: numerals are drawn with strokes (DrNumber).
#ifndef EGDOCTOR_CANVAS_H
#define EGDOCTOR_CANVAS_H

#include <math.h>
#ifdef DR_CAIRO
#include <cairo.h>
typedef cairo_t *DrCtx;
#else
#include <CoreGraphics/CoreGraphics.h>
typedef CGContextRef DrCtx;
#endif

#ifndef DR_FN
#define DR_FN static __attribute__((unused))
#endif

static float gDrFill[4], gDrStroke[4];
// Set while one texture's drawing is nested inside another's (the menu tile reuses the patient art):
// DrBegin then leaves the caller's transform alone.
static int gDrNested;

DR_FN float DrHexR(unsigned h) { return ((h >> 16) & 255) / 255.0f; }
DR_FN float DrHexG(unsigned h) { return ((h >> 8) & 255) / 255.0f; }
DR_FN float DrHexB(unsigned h) { return (h & 255) / 255.0f; }

// A colour nudged toward black (f < 1) or white (f > 1).
DR_FN unsigned DrShade(unsigned h, float f) {
	float r = DrHexR(h), g = DrHexG(h), b = DrHexB(h);
	if (f <= 1) { r *= f; g *= f; b *= f; }
	else { float t = f - 1; r += (1 - r) * t; g += (1 - g) * t; b += (1 - b) * t; }
	#define DR_CLAMP(v) ((v) < 0 ? 0 : (v) > 1 ? 1 : (v))
	return ((unsigned)(DR_CLAMP(r) * 255 + 0.5f) << 16) | ((unsigned)(DR_CLAMP(g) * 255 + 0.5f) << 8) | (unsigned)(DR_CLAMP(b) * 255 + 0.5f);
}

DR_FN void DrBegin(DrCtx c, float w, float h, float cx, float cy) {
	if (gDrNested) return;
#ifdef DR_CAIRO
	cairo_translate(c, w / 2 - cx, h / 2 + cy);
	cairo_scale(c, 1, -1);
#else
	CGContextTranslateCTM(c, w / 2 - cx, h / 2 + cy);
	CGContextScaleCTM(c, 1, -1);
	CGContextSetLineCap(c, kCGLineCapRound);
	CGContextSetLineJoin(c, kCGLineJoinRound);
#endif
}

DR_FN void DrSave(DrCtx c) {
#ifdef DR_CAIRO
	cairo_save(c);
#else
	CGContextSaveGState(c);
#endif
}
DR_FN void DrRestore(DrCtx c) {
#ifdef DR_CAIRO
	cairo_restore(c);
#else
	CGContextRestoreGState(c);
#endif
}
DR_FN void DrTranslate(DrCtx c, float x, float y) {
#ifdef DR_CAIRO
	cairo_translate(c, x, y);
#else
	CGContextTranslateCTM(c, x, y);
#endif
}
DR_FN void DrRotate(DrCtx c, float a) {
#ifdef DR_CAIRO
	cairo_rotate(c, a);
#else
	CGContextRotateCTM(c, a);
#endif
}
DR_FN void DrScale(DrCtx c, float sx, float sy) {
#ifdef DR_CAIRO
	cairo_scale(c, sx, sy);
#else
	CGContextScaleCTM(c, sx, sy);
#endif
}

DR_FN void DrFillHex(DrCtx c, unsigned hex, float a) {
	gDrFill[0] = DrHexR(hex); gDrFill[1] = DrHexG(hex); gDrFill[2] = DrHexB(hex); gDrFill[3] = a;
#ifndef DR_CAIRO
	CGContextSetRGBFillColor(c, gDrFill[0], gDrFill[1], gDrFill[2], a);
#endif
}
DR_FN void DrStrokeHex(DrCtx c, unsigned hex, float a) {
	gDrStroke[0] = DrHexR(hex); gDrStroke[1] = DrHexG(hex); gDrStroke[2] = DrHexB(hex); gDrStroke[3] = a;
#ifndef DR_CAIRO
	CGContextSetRGBStrokeColor(c, gDrStroke[0], gDrStroke[1], gDrStroke[2], a);
#endif
}

#pragma mark - Paths

DR_FN void DrNewPath(DrCtx c) {
#ifdef DR_CAIRO
	cairo_new_path(c);
#else
	CGContextBeginPath(c);
#endif
}
DR_FN void DrMoveTo(DrCtx c, float x, float y) {
#ifdef DR_CAIRO
	cairo_move_to(c, x, y);
#else
	CGContextMoveToPoint(c, x, y);
#endif
}
DR_FN void DrLineTo(DrCtx c, float x, float y) {
#ifdef DR_CAIRO
	cairo_line_to(c, x, y);
#else
	CGContextAddLineToPoint(c, x, y);
#endif
}
DR_FN void DrCurveTo(DrCtx c, float x1, float y1, float x2, float y2, float x, float y) {
#ifdef DR_CAIRO
	cairo_curve_to(c, x1, y1, x2, y2, x, y);
#else
	CGContextAddCurveToPoint(c, x1, y1, x2, y2, x, y);
#endif
}
DR_FN void DrClosePath(DrCtx c) {
#ifdef DR_CAIRO
	cairo_close_path(c);
#else
	CGContextClosePath(c);
#endif
}

// Current-path operations. Each one uses up the path (so build it again to fill and stroke).
DR_FN void DrFillPath(DrCtx c) {
#ifdef DR_CAIRO
	cairo_set_source_rgba(c, gDrFill[0], gDrFill[1], gDrFill[2], gDrFill[3]);
	cairo_fill(c);
#else
	CGContextFillPath(c);
#endif
}
DR_FN void DrStrokePath(DrCtx c, float w) {
#ifdef DR_CAIRO
	cairo_set_source_rgba(c, gDrStroke[0], gDrStroke[1], gDrStroke[2], gDrStroke[3]);
	cairo_set_line_width(c, w);
	cairo_set_line_cap(c, CAIRO_LINE_CAP_ROUND);
	cairo_set_line_join(c, CAIRO_LINE_JOIN_ROUND);
	cairo_stroke(c);
#else
	CGContextSetLineWidth(c, w);
	CGContextStrokePath(c);
#endif
}
DR_FN void DrFillStrokePath(DrCtx c, float w) {
#ifdef DR_CAIRO
	cairo_set_source_rgba(c, gDrFill[0], gDrFill[1], gDrFill[2], gDrFill[3]);
	cairo_fill_preserve(c);
	DrStrokePath(c, w);
#else
	CGContextSetLineWidth(c, w);
	CGContextDrawPath(c, kCGPathFillStroke);
#endif
}
DR_FN void DrClipPath(DrCtx c) {
#ifdef DR_CAIRO
	cairo_clip(c);
#else
	CGContextClip(c);
#endif
}

// Gradients fill the current path.
DR_FN void DrGradLinear(DrCtx c, float x0, float y0, float x1, float y1, unsigned h0, float a0, unsigned h1, float a1) {
#ifdef DR_CAIRO
	cairo_pattern_t *p = cairo_pattern_create_linear(x0, y0, x1, y1);
	cairo_pattern_add_color_stop_rgba(p, 0, DrHexR(h0), DrHexG(h0), DrHexB(h0), a0);
	cairo_pattern_add_color_stop_rgba(p, 1, DrHexR(h1), DrHexG(h1), DrHexB(h1), a1);
	cairo_set_source(c, p);
	cairo_fill(c);
	cairo_pattern_destroy(p);
#else
	CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
	CGFloat comps[8] = { DrHexR(h0), DrHexG(h0), DrHexB(h0), a0, DrHexR(h1), DrHexG(h1), DrHexB(h1), a1 };
	CGGradientRef g = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
	CGContextSaveGState(c);
	CGContextClip(c);
	CGContextDrawLinearGradient(c, g, CGPointMake(x0, y0), CGPointMake(x1, y1), kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
	CGContextRestoreGState(c);
	CGGradientRelease(g);
	CGColorSpaceRelease(cs);
#endif
}
DR_FN void DrGradRadial(DrCtx c, float cx, float cy, float r0, float r1, unsigned h0, float a0, unsigned h1, float a1) {
#ifdef DR_CAIRO
	cairo_pattern_t *p = cairo_pattern_create_radial(cx, cy, r0, cx, cy, r1);
	cairo_pattern_add_color_stop_rgba(p, 0, DrHexR(h0), DrHexG(h0), DrHexB(h0), a0);
	cairo_pattern_add_color_stop_rgba(p, 1, DrHexR(h1), DrHexG(h1), DrHexB(h1), a1);
	cairo_set_source(c, p);
	cairo_fill(c);
	cairo_pattern_destroy(p);
#else
	CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
	CGFloat comps[8] = { DrHexR(h0), DrHexG(h0), DrHexB(h0), a0, DrHexR(h1), DrHexG(h1), DrHexB(h1), a1 };
	CGGradientRef g = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
	CGContextSaveGState(c);
	CGContextClip(c);
	CGContextDrawRadialGradient(c, g, CGPointMake(cx, cy), r0, CGPointMake(cx, cy), r1, kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
	CGContextRestoreGState(c);
	CGGradientRelease(g);
	CGColorSpaceRelease(cs);
#endif
}

#pragma mark - Shapes

DR_FN void DrOvalPath(DrCtx c, float cx, float cy, float rx, float ry) {
	const float k = 0.5522847498f;
	DrNewPath(c);
	DrMoveTo(c, cx + rx, cy);
	DrCurveTo(c, cx + rx, cy + k * ry, cx + k * rx, cy + ry, cx, cy + ry);
	DrCurveTo(c, cx - k * rx, cy + ry, cx - rx, cy + k * ry, cx - rx, cy);
	DrCurveTo(c, cx - rx, cy - k * ry, cx - k * rx, cy - ry, cx, cy - ry);
	DrCurveTo(c, cx + k * rx, cy - ry, cx + rx, cy - k * ry, cx + rx, cy);
	DrClosePath(c);
}
DR_FN void DrOval(DrCtx c, float cx, float cy, float rx, float ry, unsigned hex, float a) {
	DrFillHex(c, hex, a);
	DrOvalPath(c, cx, cy, rx, ry);
	DrFillPath(c);
}
// Filled with an outline.
DR_FN void DrOvalO(DrCtx c, float cx, float cy, float rx, float ry, unsigned hex, unsigned line, float lw) {
	DrFillHex(c, hex, 1);
	DrStrokeHex(c, line, 1);
	DrOvalPath(c, cx, cy, rx, ry);
	DrFillStrokePath(c, lw);
}
// Filled with a top-light gradient and an outline: the plush look.
DR_FN void DrOvalPlush(DrCtx c, float cx, float cy, float rx, float ry, unsigned hex, unsigned line, float lw) {
	DrStrokeHex(c, line, 1);
	DrOvalPath(c, cx, cy, rx, ry);
	DrStrokePath(c, lw * 2);              // outline first (half hidden by the fill)
	DrOvalPath(c, cx, cy, rx, ry);
	DrGradLinear(c, cx, cy + ry, cx, cy - ry, DrShade(hex, 1.22f), 1, DrShade(hex, 0.92f), 1);
}
DR_FN void DrRRectPath(DrCtx c, float x, float y, float w, float h, float r) {
	if (r > w / 2) r = w / 2;
	if (r > h / 2) r = h / 2;
	const float k = 0.5522847498f * r;
	DrNewPath(c);
	DrMoveTo(c, x + r, y);
	DrLineTo(c, x + w - r, y);
	DrCurveTo(c, x + w - r + k, y, x + w, y + r - k, x + w, y + r);
	DrLineTo(c, x + w, y + h - r);
	DrCurveTo(c, x + w, y + h - r + k, x + w - r + k, y + h, x + w - r, y + h);
	DrLineTo(c, x + r, y + h);
	DrCurveTo(c, x + r - k, y + h, x, y + h - r + k, x, y + h - r);
	DrLineTo(c, x, y + r);
	DrCurveTo(c, x, y + r - k, x + r - k, y, x + r, y);
	DrClosePath(c);
}
DR_FN void DrRRect(DrCtx c, float x, float y, float w, float h, float r, unsigned hex, float a) {
	DrFillHex(c, hex, a);
	DrRRectPath(c, x, y, w, h, r);
	DrFillPath(c);
}
DR_FN void DrRRectO(DrCtx c, float x, float y, float w, float h, float r, unsigned hex, unsigned line, float lw) {
	DrFillHex(c, hex, 1);
	DrStrokeHex(c, line, 1);
	DrRRectPath(c, x, y, w, h, r);
	DrFillStrokePath(c, lw);
}
DR_FN void DrLineW(DrCtx c, float x0, float y0, float x1, float y1, float w, unsigned hex, float a) {
	DrStrokeHex(c, hex, a);
	DrNewPath(c);
	DrMoveTo(c, x0, y0);
	DrLineTo(c, x1, y1);
	DrStrokePath(c, w);
}
// A thick round-ended limb through up to four points, with an outline.
DR_FN void DrTube(DrCtx c, const float *pts, int n, float w, unsigned hex, unsigned line, float lw) {
	for (int pass = 0; pass < 2; pass++) {
		DrStrokeHex(c, pass ? hex : line, 1);
		DrNewPath(c);
		DrMoveTo(c, pts[0], pts[1]);
		for (int i = 1; i < n; i++) DrLineTo(c, pts[2 * i], pts[2 * i + 1]);
		DrStrokePath(c, pass ? w : w + lw * 2);
	}
}
DR_FN void DrPolyPath(DrCtx c, const float *pts, int n) {
	DrNewPath(c);
	DrMoveTo(c, pts[0], pts[1]);
	for (int i = 1; i < n; i++) DrLineTo(c, pts[2 * i], pts[2 * i + 1]);
	DrClosePath(c);
}
DR_FN void DrPoly(DrCtx c, const float *pts, int n, unsigned hex, float a) {
	DrFillHex(c, hex, a);
	DrPolyPath(c, pts, n);
	DrFillPath(c);
}
DR_FN void DrPolyO(DrCtx c, const float *pts, int n, unsigned hex, unsigned line, float lw) {
	DrFillHex(c, hex, 1);
	DrStrokeHex(c, line, 1);
	DrPolyPath(c, pts, n);
	DrFillStrokePath(c, lw);
}
// A smile (or frown) through three points: the middle one's y sets the curve.
DR_FN void DrArcLine(DrCtx c, float x0, float y0, float cx, float cy, float x1, float y1, float w, unsigned hex) {
	DrStrokeHex(c, hex, 1);
	DrNewPath(c);
	DrMoveTo(c, x0, y0);
	DrCurveTo(c, x0 + (cx - x0) * 0.9f, y0 + (cy - y0) * 0.9f, x1 + (cx - x1) * 0.9f, y1 + (cy - y1) * 0.9f, x1, y1);
	DrStrokePath(c, w);
}

#pragma mark - Numerals

// A rounded stroke digit, h tall, centred on (cx, cy).
DR_FN void DrDigit(DrCtx c, int d, float cx, float cy, float h, float lw, unsigned hex) {
	DrSave(c);
	DrTranslate(c, cx, cy);
	DrScale(c, h, h);
	DrStrokeHex(c, hex, 1);
	DrNewPath(c);
	switch (d) {
		case 0: DrOvalPath(c, 0, 0, 0.27f, 0.5f); break;
		case 1: DrMoveTo(c, -0.14f, 0.3f); DrLineTo(c, 0.06f, 0.5f); DrLineTo(c, 0.06f, -0.5f); break;
		case 2: DrMoveTo(c, -0.26f, 0.3f); DrCurveTo(c, -0.2f, 0.56f, 0.26f, 0.56f, 0.26f, 0.22f);
			DrCurveTo(c, 0.26f, 0, -0.1f, -0.2f, -0.27f, -0.5f); DrLineTo(c, 0.28f, -0.5f); break;
		case 3: DrMoveTo(c, -0.25f, 0.4f); DrCurveTo(c, -0.1f, 0.6f, 0.26f, 0.5f, 0.25f, 0.25f);
			DrCurveTo(c, 0.24f, 0.05f, 0, 0.02f, -0.08f, 0.02f); DrCurveTo(c, 0, 0.02f, 0.28f, -0.03f, 0.27f, -0.27f);
			DrCurveTo(c, 0.26f, -0.55f, -0.15f, -0.6f, -0.28f, -0.38f); break;
		case 4: DrMoveTo(c, 0.12f, -0.5f); DrLineTo(c, 0.12f, 0.5f); DrLineTo(c, -0.28f, -0.18f); DrLineTo(c, 0.3f, -0.18f); break;
		case 5: DrMoveTo(c, 0.25f, 0.5f); DrLineTo(c, -0.18f, 0.5f); DrLineTo(c, -0.22f, 0.06f);
			DrCurveTo(c, -0.05f, 0.2f, 0.28f, 0.12f, 0.28f, -0.18f); DrCurveTo(c, 0.28f, -0.55f, -0.12f, -0.6f, -0.28f, -0.38f); break;
		case 6: DrMoveTo(c, 0.22f, 0.45f); DrCurveTo(c, 0, 0.6f, -0.28f, 0.3f, -0.28f, -0.2f);
			DrCurveTo(c, -0.28f, -0.6f, 0.28f, -0.6f, 0.28f, -0.2f); DrCurveTo(c, 0.28f, 0.15f, -0.2f, 0.2f, -0.28f, -0.05f); break;
		case 7: DrMoveTo(c, -0.28f, 0.5f); DrLineTo(c, 0.28f, 0.5f); DrLineTo(c, -0.08f, -0.5f); break;
		case 8: DrOvalPath(c, 0, 0.26f, 0.22f, 0.24f); DrOvalPath(c, 0, -0.24f, 0.26f, 0.27f); break;
		default: DrMoveTo(c, -0.22f, -0.45f); DrCurveTo(c, 0, -0.6f, 0.28f, -0.3f, 0.28f, 0.2f);
			DrCurveTo(c, 0.28f, 0.6f, -0.28f, 0.6f, -0.28f, 0.2f); DrCurveTo(c, -0.28f, -0.15f, 0.2f, -0.2f, 0.28f, 0.05f); break;
	}
	DrStrokePath(c, lw / h);
	DrRestore(c);
}
DR_FN void DrNumber(DrCtx c, int n, float cx, float cy, float h, float lw, unsigned hex) {
	if (n >= 10) {
		float dx = h * 0.34f;
		DrDigit(c, n / 10, cx - dx, cy, h, lw, hex);
		DrDigit(c, n % 10, cx + dx, cy, h, lw, hex);
	} else {
		DrDigit(c, n, cx, cy, h, lw, hex);
	}
}

#endif

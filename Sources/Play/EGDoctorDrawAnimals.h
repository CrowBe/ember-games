// The patients: seven generic cuddly animals drawn from one body plan, plus the face (seven
// moods), and the skeleton the x-ray shows. Portable C on EGDoctorCanvas.h; patient-local
// coordinates (see EGDoctorModel.h). Each function draws one texture; the DR_*_W/H/CY macros give
// the canvas and where its centre sits in patient space, so the scene can place the sprite.
#ifndef EGDOCTOR_DRAW_ANIMALS_H
#define EGDOCTOR_DRAW_ANIMALS_H

#include "EGDoctorCanvas.h"
#include "EGDoctorModel.h"

#define DR_HEAD_W 380
#define DR_HEAD_H 250
#define DR_HEAD_CY 238
#define DR_BODY_W 400
#define DR_BODY_H 350
#define DR_BODY_CY 12
#define DR_FACE_W 170
#define DR_FACE_H 120
#define DR_FACE_CY 236
#define DR_SKEL_W 440
#define DR_SKEL_H 500
#define DR_SKEL_CY 60

typedef enum { DrMoodSad, DrMoodWorried, DrMoodOk, DrMoodHappy, DrMoodGiggle, DrMoodOoh, DrMoodAchoo, DrMoodCount } DrMood;

typedef struct {
	unsigned main, belly, inner, scarf, scarf2, brow, line, foot, pad;
} DrLook;

DR_FN DrLook DrLookOf(int a) {
	switch (a) {
		case DrTeddy:    return (DrLook){ 0xBE7F45, 0xEFD3A8, 0xEFD3A8, 0xE0414F, 0xFFFFFF, 0x5B3418, 0x6E4120, 0xBE7F45, 0xEFD3A8 };
		case DrBunny:    return (DrLook){ 0xF3EEF2, 0xFFFFFF, 0xF7A8BC, 0x3FB27F, 0xFFFFFF, 0x8C7E88, 0x9A8B96, 0xF3EEF2, 0xF7A8BC };
		case DrPuppy:    return (DrLook){ 0xEBC17C, 0xF9E8C6, 0x8B5A33, 0x3F86E0, 0xFFD54A, 0x5B3A1E, 0x8A6233, 0xEBC17C, 0x8B5A33 };
		case DrKitten:   return (DrLook){ 0xF4A85C, 0xFFF1DC, 0xF7B7C4, 0x8E5BD0, 0xFFFFFF, 0x9A5420, 0xB8702E, 0xF4A85C, 0xF7B7C4 };
		case DrDuckling: return (DrLook){ 0xFFD93F, 0xFFF0A0, 0xFFC21F, 0x4FB6E8, 0xFFFFFF, 0xA87400, 0xC99700, 0xFF9A1F, 0xFFB35C };
		case DrElephant: return (DrLook){ 0xA9B8CB, 0xD7E0EA, 0xF2B8C6, 0xF2872E, 0xFFFFFF, 0x56677C, 0x73839A, 0xA9B8CB, 0xF2B8C6 };
		default:         return (DrLook){ 0x2F3E5C, 0xFFFFFF, 0xFFB224, 0xE0414F, 0xFFFFFF, 0xFFD34E, 0x1B2640, 0xFF9A1F, 0xFFB35C };
	}
}

#pragma mark - Head

DR_FN void DrHeadArt(DrCtx c, int a) {
	DrLook k = DrLookOf(a);
	const float lw = 4;
	float hx = a == DrElephant ? 80 : 84, hy = a == DrElephant ? 74 : 76;
	// Ears behind the head.
	for (int s = -1; s <= 1; s += 2) {
		switch (a) {
			case DrTeddy:
				DrOvalPlush(c, s * 66, 292, 31, 30, k.main, k.line, lw);
				DrOval(c, s * 66, 290, 17, 16, k.inner, 1);
				break;
			case DrBunny: {
				float p[4] = { s * 84, 262, s * 112, 168 };
				DrTube(c, p, 2, 54, k.main, k.line, lw);
				float q[4] = { s * 84, 252, s * 110, 184 };
				DrStrokeHex(c, k.inner, 1);
				DrNewPath(c); DrMoveTo(c, q[0], q[1]); DrLineTo(c, q[2], q[3]); DrStrokePath(c, 28);
				break;
			}
			case DrPuppy: {
				float p[4] = { s * 78, 274, s * 106, 192 };
				DrTube(c, p, 2, 50, k.inner, 0x5A3A1E, lw);
				break;
			}
			case DrKitten: {
				float t[6] = { s * 34, 280, s * 90, 282, s * 72, 338 };
				DrPolyO(c, t, 3, k.main, k.line, lw);
				float u[6] = { s * 46, 286, s * 80, 287, s * 70, 320 };
				DrPoly(c, u, 3, k.inner, 1);
				break;
			}
			case DrElephant:
				DrOvalPlush(c, s * 120, 236, 48, 58, k.main, k.line, lw);
				DrOval(c, s * 122, 236, 31, 42, k.inner, 1);
				break;
			default: break;
		}
	}
	// Head.
	DrOvalPlush(c, 0, 230, hx, hy, k.main, k.line, lw);
	switch (a) {
		case DrTeddy:
			DrOvalO(c, 0, 210, 38, 30, k.belly, DrShade(k.belly, 0.85f), 2);
			DrOval(c, 0, 224, 14, 10, 0x4A2A1A, 1);
			DrOval(c, -4, 227, 4, 2.5f, 0xFFFFFF, 0.8f);
			break;
		case DrBunny:
			DrOvalO(c, 0, 208, 30, 22, 0xFFFFFF, 0xE2D8DE, 2);
			DrOval(c, 0, 222, 10, 7, 0xF48FB1, 1);
			break;
		case DrPuppy:
			DrOval(c, 31, 244, 29, 26, k.inner, 1);                 // eye patch
			DrOvalO(c, 0, 208, 40, 30, k.belly, 0xD9BE8C, 2);
			DrOval(c, 0, 222, 17, 12, 0x2B2024, 1);
			DrOval(c, -5, 225, 5, 3, 0xFFFFFF, 0.8f);
			break;
		case DrKitten:
			for (int i = -1; i <= 1; i++) DrLineW(c, i * 18, 296 - (i ? 2 : 0), i * 14, 278, 6, 0xC9772F, 1);
			DrOvalO(c, 0, 207, 34, 26, k.belly, 0xE8D3B5, 2);
			{ float n[6] = { -9, 225, 9, 225, 0, 214 }; DrPolyO(c, n, 3, 0xF08FA4, 0xC96B83, 2); }
			for (int s = -1; s <= 1; s += 2) {
				DrLineW(c, s * 30, 214, s * 80, 224, 3, 0x7A5A44, 0.8f);
				DrLineW(c, s * 30, 208, s * 82, 206, 3, 0x7A5A44, 0.8f);
				DrLineW(c, s * 30, 202, s * 78, 190, 3, 0x7A5A44, 0.8f);
			}
			break;
		case DrDuckling:
			for (int i = -1; i <= 1; i++) DrOvalPlush(c, i * 13, 304 - (i ? 3 : 0), 9, 13, k.main, k.line, 3);
			for (int s = -1; s <= 1; s += 2) DrOvalPlush(c, s * 90, 238, 18, 24, k.inner, k.line, 3);   // ear patch
			DrOvalO(c, 0, 212, 38, 18, 0xFF9A1F, 0xD97400, 3);
			DrOval(c, -10, 216, 3, 2.5f, 0xB55A00, 1);
			DrOval(c, 10, 216, 3, 2.5f, 0xB55A00, 1);
			break;
		case DrElephant: {
			float tr[8] = { 0, 240, 0, 204, 6, 190, 20, 184 };
			DrTube(c, tr, 4, 32, k.main, k.line, lw);
			DrOval(c, 21, 183, 9, 6, DrShade(k.main, 0.7f), 1);
			for (int i = 0; i < 3; i++) DrLineW(c, -8, 226 - i * 11, 8, 226 - i * 11, 2.5f, k.line, 0.6f);
			break;
		}
		default: {   // penguin
			DrOval(c, -28, 226, 40, 44, 0xFFFFFF, 1);
			DrOval(c, 28, 226, 40, 44, 0xFFFFFF, 1);
			DrOval(c, 0, 204, 44, 32, 0xFFFFFF, 1);
			for (int s = -1; s <= 1; s += 2) DrOvalPlush(c, s * 90, 238, 19, 25, k.inner, k.line, 3);   // ear patch
			float b[6] = { -15, 226, 15, 226, 0, 204 };
			DrPolyO(c, b, 3, 0xFF9A1F, 0xD97400, 3);
			break;
		}
	}
}

DR_FN void DrDrawHead(DrCtx c, int a) {
	DrBegin(c, DR_HEAD_W, DR_HEAD_H, 0, DR_HEAD_CY);
	DrHeadArt(c, a);
}

#pragma mark - Face

DR_FN void DrFaceArt(DrCtx c, int a, int mood) {
	DrLook k = DrLookOf(a);
	const unsigned ink = 0x2C1E22;
	float ex = 31, ey = 244;
	float my = a == DrElephant ? 171 : a == DrDuckling ? 189 : a == DrPenguin ? 194 : 196;
	// Cheeks first, so they sit under the features.
	if (mood == DrMoodHappy || mood == DrMoodGiggle)
		for (int s = -1; s <= 1; s += 2) DrOval(c, s * 58, 212, 15, 10, 0xFF6F8E, 0.55f);
	// Eyes.
	for (int s = -1; s <= 1; s += 2) {
		float x = s * ex;
		if (mood == DrMoodGiggle) {                       // happy arcs
			DrArcLine(c, x - 10, ey - 3, x, ey + 12, x + 10, ey - 3, 5, ink);
		} else if (mood == DrMoodAchoo) {                 // squeezed shut
			DrLineW(c, x - s * 10, ey + 9, x + s * 9, ey, 5, ink, 1);
			DrLineW(c, x - s * 10, ey - 9, x + s * 9, ey, 5, ink, 1);
		} else {
			float rx = mood == DrMoodOoh ? 10 : 9, ry = mood == DrMoodOoh ? 13 : mood == DrMoodSad ? 12 : 11;
			DrOval(c, x, ey, rx, ry, ink, 1);
			DrOval(c, x + 3, ey + 4, 3.6f, 3.6f, 0xFFFFFF, 1);
			if (mood == DrMoodSad) DrOval(c, x - 3, ey - 4, 2, 2, 0xFFFFFF, 0.8f);
		}
	}
	// Brows (the eyebrow part): slanted up toward the middle when sad.
	for (int s = -1; s <= 1; s += 2) {
		float in = 0, out = 0, arch = 0;
		switch (mood) {
			case DrMoodSad: in = 9; out = -3; break;
			case DrMoodWorried: in = 5; out = -1; break;
			case DrMoodOk: arch = 3; break;
			case DrMoodHappy: case DrMoodGiggle: arch = 7; out = 2; in = 1; break;
			case DrMoodOoh: arch = 9; out = 3; in = 3; break;
			default: in = -6; out = 2; break;                  // achoo: scrunched
		}
		float xi = s * 17, xo = s * 45, yb = 270;
		DrArcLine(c, xi, yb + in, (xi + xo) / 2, yb + (in + out) / 2 + arch * 1.6f, xo, yb + out, 5.5f, k.brow);
	}
	// Mouth.
	switch (mood) {
		case DrMoodSad:
			DrArcLine(c, -14, my - 6, 0, my + 10, 14, my - 6, 4.5f, ink);
			break;
		case DrMoodWorried:
			DrArcLine(c, -12, my - 2, 0, my + 3, 12, my - 2, 4.5f, ink);
			break;
		case DrMoodOk:
			DrArcLine(c, -15, my + 1, 0, my - 9, 15, my + 1, 4.5f, ink);
			break;
		case DrMoodHappy: case DrMoodGiggle: {
			float w = mood == DrMoodGiggle ? 26 : 22, d = mood == DrMoodGiggle ? 30 : 24;
			DrFillHex(c, 0x6B1F2A, 1);
			DrNewPath(c);
			DrMoveTo(c, -w, my + 2);
			DrCurveTo(c, -w + 4, my - d, w - 4, my - d, w, my + 2);
			DrClosePath(c);
			DrFillPath(c);
			DrOval(c, 0, my - d * 0.62f, w * 0.45f, d * 0.22f, 0xFF8FA3, 1);
			break;
		}
		case DrMoodOoh:
			DrOvalO(c, 0, my - 2, 12, 15, 0x6B1F2A, ink, 3);
			DrOval(c, 0, my - 9, 6, 4, 0xFF8FA3, 1);
			break;
		default:
			DrOvalO(c, 0, my - 3, 19, 15, 0x6B1F2A, ink, 3);
			DrOval(c, 0, my - 10, 9, 5, 0xFF8FA3, 1);
			break;
	}
	// Tears when sad.
	if (mood == DrMoodSad) {
		for (int s = -1; s <= 1; s += 2) {
			float x = s * (ex + 6);
			DrFillHex(c, 0x6FC3FF, 0.95f);
			DrNewPath(c);
			DrMoveTo(c, x, 234);
			DrCurveTo(c, x - 9, 220, x - 7, 208, x, 207);
			DrCurveTo(c, x + 7, 208, x + 9, 220, x, 234);
			DrFillPath(c);
			DrOval(c, x - 2, 214, 2, 3.5f, 0xFFFFFF, 0.85f);
		}
	}
}

DR_FN void DrDrawFace(DrCtx c, int a, int mood) {
	DrBegin(c, DR_FACE_W, DR_FACE_H, 0, DR_FACE_CY);
	DrFaceArt(c, a, mood);
}

#pragma mark - Body

DR_FN void DrDrawBody(DrCtx c, int a) {
	DrLook k = DrLookOf(a);
	DrBegin(c, DR_BODY_W, DR_BODY_H, 0, DR_BODY_CY);
	const float lw = 4;
	// Legs and feet.
	for (int s = -1; s <= 1; s += 2) {
		float leg[6] = { s * 46, -2, s * 54, -50, s * 58, -100 };
		DrTube(c, leg, 3, 46, k.main, k.line, lw);
		if (a == DrDuckling || a == DrPenguin) {
			DrOvalPlush(c, s * 62, -128, 34, 22, k.foot, 0xC97100, 3);
			for (int i = -1; i <= 1; i += 2) DrLineW(c, s * 62 + i * 11, -112, s * 62 + i * 11, -134, 2.5f, 0xC97100, 0.9f);
		} else {
			DrOvalPlush(c, s * 62, -126, 32, 28, k.foot, k.line, lw);
			DrOval(c, s * 62, -132, 20, 15, k.pad, 1);
			for (int i = -1; i <= 1; i++) DrOval(c, s * 62 + i * 14, -112 - (i ? 0 : 3), 6, 7, k.pad, 1);
			DrOval(c, s * 62, -146, 13, 6, DrShade(k.pad, 0.82f), 0.8f);   // heel
		}
	}
	// Torso and belly.
	DrOvalPlush(c, 0, 70, 84, 96, k.main, k.line, lw);
	if (a == DrPenguin) DrOval(c, 0, 62, 62, 80, 0xFFFFFF, 1);
	else DrOval(c, 0, 58, 52, 58, k.belly, 0.95f);
	// Arms: shoulder, elbow, wrist, hand.
	for (int s = -1; s <= 1; s += 2) {
		float arm[8] = { s * 92, 138, s * 130, 78, s * 122, 34, s * 116, 12 };
		DrTube(c, arm, 4, 38, k.main, k.line, lw);
		DrOvalPlush(c, s * 92, 138, 24, 22, k.main, k.line, lw);
		DrOvalPlush(c, s * 116, 8, 25, 22, k.main, k.line, lw);
		DrOval(c, s * 118, 5, 12, 10, k.pad, 1);
		DrOvalPlush(c, s * 95, 14, 11, 9, k.main, k.line, 3);        // thumb
	}
	// Scarf: band, knot and tail.
	float tail[4] = { 34, 124, 46, 80 };
	DrTube(c, tail, 2, 26, k.scarf, DrShade(k.scarf, 0.7f), 3);
	for (int i = 0; i < 3; i++) DrLineW(c, 36 + i * 3, 112 - i * 14, 52 + i * 3, 112 - i * 14, 4, k.scarf2, 0.9f);
	DrRRectO(c, -76, 120, 152, 38, 18, k.scarf, DrShade(k.scarf, 0.7f), 3);
	for (int i = -3; i <= 3; i++) DrLineW(c, i * 22 - 4, 124, i * 22 + 6, 154, 6, k.scarf2, 0.85f);
	DrOvalPlush(c, 30, 134, 17, 17, k.scarf, DrShade(k.scarf, 0.7f), 3);
}

#pragma mark - Skeleton (x-ray)

// limb: -1 none, 0 left arm, 1 right arm, 2 left leg, 3 right leg. The break shows as a gap and a crack.
DR_FN void DrBone(DrCtx c, float x0, float y0, float x1, float y1, float w) {
	DrLineW(c, x0, y0, x1, y1, w + 8, 0x66E0FF, 0.22f);
	DrLineW(c, x0, y0, x1, y1, w, 0xEAF8FF, 1);
	DrOval(c, x0, y0, w * 0.72f, w * 0.72f, 0xEAF8FF, 1);
	DrOval(c, x1, y1, w * 0.72f, w * 0.72f, 0xEAF8FF, 1);
}

DR_FN void DrDrawSkeleton(DrCtx c, int limb) {
	DrBegin(c, DR_SKEL_W, DR_SKEL_H, 0, DR_SKEL_CY);
	DrRRectPath(c, -DR_SKEL_W / 2, DR_SKEL_CY - DR_SKEL_H / 2, DR_SKEL_W, DR_SKEL_H, 0);
	DrGradLinear(c, 0, 310, 0, -190, 0x0E3358, 1, 0x081C36, 1);
	// A faint glow in the shape of the body, so the bones sit in a patient.
	DrOval(c, 0, 70, 84, 96, 0x39A9E8, 0.18f);
	DrOval(c, 0, 230, 84, 76, 0x39A9E8, 0.18f);
	for (int s = -1; s <= 1; s += 2) {
		float arm[8] = { s * 92, 138, s * 130, 78, s * 122, 34, s * 116, 12 };
		DrStrokeHex(c, 0x39A9E8, 0.16f);
		DrNewPath(c); DrMoveTo(c, arm[0], arm[1]);
		for (int i = 1; i < 4; i++) DrLineTo(c, arm[2 * i], arm[2 * i + 1]);
		DrStrokePath(c, 40);
		float leg[6] = { s * 46, -2, s * 54, -50, s * 58, -100 };
		DrStrokeHex(c, 0x39A9E8, 0.16f);
		DrNewPath(c); DrMoveTo(c, leg[0], leg[1]);
		for (int i = 1; i < 3; i++) DrLineTo(c, leg[2 * i], leg[2 * i + 1]);
		DrStrokePath(c, 46);
		DrOval(c, s * 62, -126, 32, 28, 0x39A9E8, 0.16f);
	}
	// Scan lines.
	for (int y = -180; y < 310; y += 8) DrLineW(c, -DR_SKEL_W / 2, y, DR_SKEL_W / 2, y, 1, 0x66E0FF, 0.06f);
	// Skull.
	DrOval(c, 0, 236, 56, 50, 0xEAF8FF, 1);
	DrOval(c, 0, 196, 34, 20, 0xEAF8FF, 1);
	DrOval(c, -22, 242, 13, 14, 0x0A2342, 1);
	DrOval(c, 22, 242, 13, 14, 0x0A2342, 1);
	{ float n[6] = { -5, 220, 5, 220, 0, 208 }; DrPoly(c, n, 3, 0x0A2342, 1); }
	for (int i = -2; i <= 2; i++) DrLineW(c, i * 9, 196, i * 9, 188, 2.5f, 0x0A2342, 0.9f);
	// Spine, ribs, collar bones, pelvis.
	for (int i = 0; i < 11; i++) DrRRect(c, -9, 168 - i * 15.5f, 18, 11, 5, 0xEAF8FF, 1);
	for (int r = 0; r < 4; r++) {
		float y = 150 - r * 24;
		for (int s = -1; s <= 1; s += 2) {
			DrStrokeHex(c, 0x66E0FF, 0.22f);
			DrNewPath(c); DrMoveTo(c, 0, y); DrCurveTo(c, s * 30, y + 14, s * 62, y + 6, s * 60, y - 26); DrStrokePath(c, 14);
			DrStrokeHex(c, 0xEAF8FF, 1);
			DrNewPath(c); DrMoveTo(c, 0, y); DrCurveTo(c, s * 30, y + 14, s * 62, y + 6, s * 60, y - 26); DrStrokePath(c, 7);
		}
	}
	DrBone(c, 0, 154, -90, 142, 8);
	DrBone(c, 0, 154, 90, 142, 8);
	DrOvalO(c, 0, 4, 64, 24, 0xEAF8FF, 0x66E0FF, 1);
	DrOval(c, 0, 4, 18, 9, 0x0A2342, 1);
	// Limbs.
	for (int s = -1; s <= 1; s += 2) {
		int armIdx = s < 0 ? 0 : 1, legIdx = s < 0 ? 2 : 3;
		DrBone(c, s * 92, 138, s * 130, 78, 12);                                  // upper arm
		if (limb == armIdx) {                                                     // forearm, broken
			DrBone(c, s * 130 - s * 2, 78, s * 128, 66, 9);
			DrBone(c, s * 120, 50, s * 122, 34, 9);
			DrBone(c, s * 136 - s * 2, 78, s * 134, 66, 7);
			DrBone(c, s * 126, 50, s * 128, 34, 7);
		} else {
			DrBone(c, s * 126, 78, s * 118, 34, 9);
			DrBone(c, s * 134, 78, s * 126, 34, 7);
		}
		for (int i = -1; i <= 2; i++) DrBone(c, s * (116 + i * 5), 30, s * (112 + i * 6), 8, 5);   // hand bones
		DrBone(c, s * 46, -2, s * 54, -50, 15);                                    // thigh
		if (limb == legIdx) {
			DrBone(c, s * 54, -50, s * 55, -68, 11);
			DrBone(c, s * 59, -84, s * 58, -100, 11);
		} else {
			DrBone(c, s * 54, -50, s * 58, -100, 11);
		}
		for (int i = -1; i <= 1; i++) DrBone(c, s * (58 + i * 10), -106, s * (62 + i * 14), -128, 6);
	}
	if (limb >= 0) {
		DrPt b = DrBreakPoint(limb);
		float cx = b.x, cy = b.y;
		DrOval(c, cx, cy, 30, 30, 0xFF3B4F, 0.20f);
		DrOval(c, cx, cy, 18, 18, 0xFF3B4F, 0.25f);
		DrStrokeHex(c, 0xFF5468, 1);
		DrNewPath(c);
		DrMoveTo(c, cx - 15, cy + 8); DrLineTo(c, cx - 5, cy - 2); DrLineTo(c, cx + 2, cy + 8); DrLineTo(c, cx + 10, cy - 4); DrLineTo(c, cx + 16, cy + 4);
		DrStrokePath(c, 4);
	}
}

#endif

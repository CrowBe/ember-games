// The clinic room and everything in it except the patients: the room, bed, door, tool tray, tools,
// sticker chart, marks and small effects. Portable C on EGDoctorCanvas.h (see EGDoctorDrawAnimals.h).
// Scene-sized textures are drawn in scene coordinates (y up); small ones are centred on their own origin.
#ifndef EGDOCTOR_DRAW_PROPS_H
#define EGDOCTOR_DRAW_PROPS_H

#include "EGDoctorDrawAnimals.h"

// Where things stand in the 1024 x 768 scene.
#define DR_PATIENT_X 500
#define DR_PATIENT_Y 340
#define DR_TRAY_H 170
#define DR_SLOT_W 128
#define DR_ICON 128
#define DR_CHART_X 255
#define DR_CHART_Y 625
#define DR_CHART_SCALE 0.85f
#define DR_DOOR_X 915
#define DR_DOOR_Y 375
#define DR_LENS_W 176
#define DR_LENS_H 136

typedef struct { float x, y; } DrFPt;

#pragma mark - Room

DR_FN void DrDrawRoom(DrCtx c) {
	DrBegin(c, 1024, 768, 512, 384);
	// Wallpaper.
	DrRRectPath(c, 0, 240, 1024, 528, 0);
	DrGradLinear(c, 0, 768, 0, 240, 0xFFF6DE, 1, 0xFFE8B8, 1);
	for (int row = 0; row < 8; row++)
		for (int col = 0; col < 19; col++) {
			float x = col * 56 + (row % 2 ? 28 : 0) - 10, y = 405 + row * 48;
			DrOval(c, x, y, 5, 5, 0xFFC9B0, 0.55f);
			DrOval(c, x + 14, y + 8, 2.5f, 2.5f, 0xFFD9A0, 0.7f);
		}
	// Wainscot, rail and skirting.
	DrRRect(c, 0, 240, 1024, 142, 0, 0x93D5CB, 1);
	for (int x = 20; x < 1024; x += 64) DrRRect(c, x, 262, 40, 100, 8, 0xA8E0D6, 1);
	DrRRect(c, 0, 376, 1024, 14, 0, 0xFFFFFF, 1);
	DrRRect(c, 0, 376, 1024, 3, 0, 0xD7ECE8, 1);
	DrRRect(c, 0, 240, 1024, 20, 0, 0xFFFFFF, 1);
	// Floor.
	DrRRectPath(c, 0, 0, 1024, 240, 0);
	DrGradLinear(c, 0, 240, 0, 0, 0xE9BD87, 1, 0xD79E66, 1);
	for (int i = 0; i < 6; i++) DrLineW(c, 0, 225 - i * 42, 1024, 225 - i * 42, 2, 0xB98350, 0.5f);
	for (int i = 0; i < 6; i++)
		for (int j = 0; j < 9; j++) DrLineW(c, (i % 2 ? 60 : 0) + j * 130, 225 - i * 42, (i % 2 ? 60 : 0) + j * 130, 183 - i * 42, 2, 0xB98350, 0.4f);
	// Rug.
	DrOvalO(c, 500, 218, 340, 56, 0xF4A3A8, 0xE48790, 4);
	DrOval(c, 500, 218, 300, 44, 0xFFE3E0, 0.55f);
	DrOval(c, 500, 218, 262, 34, 0xF4A3A8, 0.8f);

	// Window with a snowy view: hills, pines, a little sea.
	DrRRectO(c, 604, 506, 212, 212, 12, 0xFFFFFF, 0xD9C7A8, 3);
	DrSave(c);
	DrRRectPath(c, 618, 520, 184, 184, 6);
	DrClipPath(c);
	DrRRectPath(c, 618, 520, 184, 184, 0);
	DrGradLinear(c, 0, 704, 0, 520, 0xBDE5FA, 1, 0xF3FAFF, 1);
	DrOval(c, 770, 668, 20, 20, 0xFFF3B0, 0.9f);
	{
	  float poly[16] = { 618, 520, 618, 590, 660, 650, 700, 600, 740, 640, 802, 590, 802, 520, 618, 520 };
	  DrPoly(c, poly, 7, 0xE7F2FD, 1);
	  float shade[10] = { 660, 650, 700, 600, 690, 560, 670, 560, 660, 650 };
	  DrPoly(c, shade, 5, 0xCFE3F5, 0.9f); }
	DrRRect(c, 618, 520, 184, 52, 0, 0x6DB6E8, 1);                          // sea
	for (int i = 0; i < 6; i++) DrLineW(c, 628 + i * 30, 548 - (i % 2) * 14, 646 + i * 30, 548 - (i % 2) * 14, 3, 0xFFFFFF, 0.8f);
	DrOval(c, 700, 520, 150, 34, 0xFFFFFF, 1);                              // snowy hill
	DrOval(c, 650, 522, 80, 24, 0xEAF4FF, 1);
	for (int t = 0; t < 2; t++) {
		float x = t ? 760 : 656, y = t ? 556 : 560, s = t ? 1.1f : 0.9f;
		DrLineW(c, x, y - 4, x, y + 6, 6, 0x7A5A44, 1);
		for (int k = 0; k < 3; k++) {
			float w = (30 - k * 7) * s, yy = y + 8 + k * 18 * s;
			float tri[6] = { x - w, yy, x + w, yy, x, yy + 26 * s };
			DrPoly(c, tri, 3, 0x3F8F6A, 1);
			float cap[6] = { x - w * 0.55f, yy + 12 * s, x + w * 0.55f, yy + 12 * s, x, yy + 26 * s };
			DrPoly(c, cap, 3, 0xFFFFFF, 0.95f);
		}
	}
	for (int i = 0; i < 14; i++) DrOval(c, 626 + (i * 53) % 170, 530 + (i * 37) % 170, 2.2f, 2.2f, 0xFFFFFF, 0.9f);
	DrRestore(c);
	DrRRect(c, 706 - 4, 520, 8, 184, 0, 0xFFFFFF, 1);
	DrRRect(c, 618, 608, 184, 8, 0, 0xFFFFFF, 1);
	DrRRectO(c, 592, 494, 236, 18, 6, 0xFFFFFF, 0xD9C7A8, 3);               // sill
	// Curtains.
	for (int s = -1; s <= 1; s += 2) {
		float x = s < 0 ? 590 : 830;
		float p[10] = { x, 724, x + s * 56, 724, x + s * 50, 520, x + s * 30, 470, x, 500 };
		DrPoly(c, p, 5, 0xF7B6C2, 1);
		for (int i = 1; i < 3; i++) DrLineW(c, x + s * i * 17, 722, x + s * i * 15, 505, 3, 0xE897A6, 0.8f);
		DrRRect(c, s < 0 ? 586 : 826, 720, 8, 10, 3, 0xD9A24A, 1);
	}
	DrRRect(c, 576, 722, 264, 8, 4, 0xB98350, 1);
	// Wall clock.
	DrOvalO(c, 440, 722, 32, 32, 0xFFFFFF, 0xE0414F, 6);
	for (int i = 0; i < 12; i++) {
		float a = i * 0.5236f;
		DrLineW(c, 440 + 23 * sinf(a), 722 + 23 * cosf(a), 440 + 27 * sinf(a), 722 + 27 * cosf(a), 2.5f, 0x5A4A42, 1);
	}
	DrLineW(c, 440, 722, 440, 743, 3.5f, 0x3A2F2A, 1);
	DrLineW(c, 440, 722, 454, 716, 3.5f, 0x3A2F2A, 1);
	// Rainbow poster by the door.
	DrRRectO(c, 855, 604, 120, 96, 8, 0xFFFFFF, 0xD9C7A8, 3);
	{ unsigned rc[5] = { 0xE0414F, 0xF2872E, 0xFFD93F, 0x3FB27F, 0x4FA3D9 };
	  for (int i = 0; i < 5; i++) {
		  float r = 40 - i * 6;
		  DrStrokeHex(c, rc[i], 1);
		  DrNewPath(c);
		  DrMoveTo(c, 915 - r, 636);
		  DrCurveTo(c, 915 - r, 636 + r * 1.35f, 915 + r, 636 + r * 1.35f, 915 + r, 636);
		  DrStrokePath(c, 6);
	  } }
	DrOval(c, 880, 636, 14, 9, 0xEAF4FF, 1);
	DrOval(c, 950, 636, 14, 9, 0xEAF4FF, 1);
	DrOval(c, 940, 640, 11, 8, 0xEAF4FF, 1);
}

DR_FN void DrDrawBed(DrCtx c) {
	DrBegin(c, 580, 190, 500, 265);
	// Base and chrome legs.
	DrRRect(c, 262, 172, 12, 90, 5, 0xB8C4D0, 1);
	DrRRect(c, 726, 172, 12, 90, 5, 0xB8C4D0, 1);
	DrRRect(c, 250, 172, 36, 10, 5, 0x8A98A8, 1);
	DrRRect(c, 714, 172, 36, 10, 5, 0x8A98A8, 1);
	DrRRect(c, 262, 214, 476, 8, 4, 0xB8C4D0, 1);
	// Front panel with drawer lines.
	DrRRectO(c, 240, 250, 520, 64, 16, 0xE4F0F8, 0xA9BFD0, 3);
	DrRRect(c, 262, 262, 230, 38, 10, 0xF4FAFF, 1);
	DrRRect(c, 508, 262, 230, 38, 10, 0xF4FAFF, 1);
	DrRRect(c, 360, 276, 34, 8, 4, 0xB8C4D0, 1);
	DrRRect(c, 606, 276, 34, 8, 4, 0xB8C4D0, 1);
	// Mattress and paper sheet.
	DrRRectO(c, 226, 306, 548, 40, 20, 0x6EC6E0, 0x3E9DBB, 3);
	DrRRect(c, 250, 330, 500, 8, 4, 0xA6E3F2, 0.9f);
	DrRRect(c, 360, 340, 280, 6, 3, 0xFFFFFF, 0.9f);
}

DR_FN void DrDrawDoorway(DrCtx c) {
	DrBegin(c, 190, 400, DR_DOOR_X, DR_DOOR_Y);
	DrRRectPath(c, 836, 196, 158, 360, 0);
	DrGradLinear(c, 0, 556, 0, 196, 0x34476A, 1, 0x1E2C47, 1);
	DrRRect(c, 836, 196, 158, 22, 0, 0x6F9BD0, 1);                    // floor glow of the corridor
	DrOval(c, 915, 330, 36, 36, 0xFFF1B0, 0.12f);                       // light further down the hall
	DrStrokeHex(c, 0x8B5A3C, 1);
	DrNewPath(c);
	DrMoveTo(c, 836, 196); DrLineTo(c, 836, 556); DrLineTo(c, 994, 556); DrLineTo(c, 994, 196);
	DrStrokePath(c, 14);
	DrStrokeHex(c, 0xA9754F, 1);
	DrNewPath(c);
	DrMoveTo(c, 830, 196); DrLineTo(c, 830, 562); DrLineTo(c, 1000, 562); DrLineTo(c, 1000, 196);
	DrStrokePath(c, 3);
}

// The door leaf, hinged on its right edge, so scaling x about that edge opens it.
DR_FN void DrDrawDoorLeaf(DrCtx c) {
	DrBegin(c, 160, 360, 0, 0);
	DrRRectO(c, -76, -176, 152, 352, 6, 0x5BB0E0, 0x2F7DB0, 4);
	DrRRect(c, -56, 20, 112, 130, 10, 0x7BC4EE, 1);
	DrRRect(c, -56, -150, 112, 140, 10, 0x7BC4EE, 1);
	DrOvalO(c, 0, 88, 26, 26, 0xFFF6D6, 0x2F7DB0, 3);                   // little round window
	DrOval(c, -26 + 8, 72, 8, 8, 0xFFFFFF, 0.5f);
	DrOvalO(c, -56, -6, 10, 10, 0xF2C94C, 0xB68B1E, 2);                 // knob
}

DR_FN void DrDrawTray(DrCtx c) {
	DrBegin(c, 1024, DR_TRAY_H, 512, DR_TRAY_H / 2);
	DrRRectPath(c, 0, 0, 1024, DR_TRAY_H, 0);
	DrGradLinear(c, 0, DR_TRAY_H, 0, 0, 0xD79A5F, 1, 0xB8793F, 1);
	DrRRect(c, 0, DR_TRAY_H - 14, 1024, 14, 0, 0xEDB77A, 1);
	DrRRect(c, 0, DR_TRAY_H - 17, 1024, 3, 0, 0x9A6430, 1);
	for (int i = 0; i < 8; i++) {
		float x = DR_SLOT_W * i + 7;
		DrRRectO(c, x, 8, DR_SLOT_W - 14, 142, 20, 0xAE7440, 0x8C5A2C, 2);
		DrRRect(c, x + 5, 12, DR_SLOT_W - 24, 136, 16, 0xFFF1D6, 1);
	}
}

#pragma mark - Sticker chart and badges

DR_FN DrFPt DrChartSlot(int i) {
	static const DrFPt s[5] = { { -66, 14 }, { 0, 14 }, { 66, 14 }, { -33, -52 }, { 33, -52 } };
	return s[i];
}

DR_FN void DrDrawChart(DrCtx c) {
	DrBegin(c, 250, 230, 0, 0);
	DrRRectO(c, -112, -104, 224, 208, 14, 0xFFFDF3, 0xE0414F, 6);
	DrRRectO(c, -92, 56, 184, 36, 12, 0xFFD54A, 0xE0A800, 3);
	for (int i = -2; i <= 2; i++) {
		DrFillHex(c, i % 2 ? 0xFFFFFF : 0xFF8FA3, 1);
		DrPolyPath(c, (float[]){ i * 32, 82, i * 32 + 7, 72, i * 32, 62, i * 32 - 7, 72 }, 4);
		DrFillPath(c);
	}
	for (int i = 0; i < 5; i++) {
		DrFPt p = DrChartSlot(i);
		DrOvalO(c, p.x, p.y, 28, 28, 0xF4EEDC, 0xD6C9A6, 3);
		DrOval(c, p.x, p.y, 20, 20, 0xFFFFFF, 0.6f);
	}
	DrOval(c, -100, 96, 6, 6, 0xE0414F, 1);
	DrOval(c, 100, 96, 6, 6, 0xE0414F, 1);
}

DR_FN void DrDrawBadge(DrCtx c, int animal) {
	DrBegin(c, 64, 64, 0, 0);
	DrOvalO(c, 0, 0, 29, 29, 0xFFFFFF, 0xE6D9B8, 3);
	DrOval(c, 0, 0, 24, 24, DrShade(DrLookOf(animal).main, 1.45f), 1);
	DrSave(c);
	DrScale(c, 0.27f, 0.27f);
	DrTranslate(c, 0, -228);
	DrHeadArt(c, animal);
	DrFaceArt(c, animal, DrMoodHappy);
	DrRestore(c);
}

#pragma mark - Marks and small effects

DR_FN void DrDrawSpot(DrCtx c) {
	DrBegin(c, 44, 44, 0, 0);
	DrOval(c, 0, 0, 17, 17, 0xE24A5A, 0.3f);
	DrOvalO(c, 0, 0, 14, 14, 0xF0556A, 0xB8283C, 2.5f);
	DrOval(c, -4, 4, 4.5f, 3.5f, 0xFFFFFF, 0.65f);
}
// A bump: bruise and stars. Hurts-here marker.
DR_FN void DrDrawMark(DrCtx c) {
	DrBegin(c, 84, 84, 0, 0);
	DrOval(c, 0, 0, 24, 21, 0x9A5BC0, 0.55f);
	DrOval(c, 2, -2, 15, 13, 0xD0508A, 0.55f);
	for (int i = 0; i < 3; i++) {
		float a = 0.6f + i * 2.1f;
		float x = 32 * cosf(a), y = 32 * sinf(a);
		DrPolyO(c, (float[]){ x, y + 9, x + 3, y + 3, x + 9, y, x + 3, y - 3, x, y - 9, x - 3, y - 3, x - 9, y, x - 3, y + 3 }, 8, 0xFFE066, 0xE0A800, 1.5f);
	}
}
// An "ouch" burst for a tummy, an ear or a limb that hurts.
DR_FN void DrDrawPain(DrCtx c) {
	DrBegin(c, 90, 90, 0, 0);
	float p[24];
	for (int i = 0; i < 12; i++) { float r = i % 2 ? 22 : 38, a = i * 0.5236f; p[2 * i] = r * cosf(a); p[2 * i + 1] = r * sinf(a); }
	DrPolyO(c, p, 12, 0xFF9A3C, 0xE0561F, 3);
	DrOval(c, 0, 0, 13, 13, 0xFFE9A8, 1);
	DrLineW(c, 0, 6, 0, -2, 4, 0xE0561F, 1);
	DrOval(c, 0, -9, 2.6f, 2.6f, 0xE0561F, 1);
}
DR_FN void DrDrawDroplet(DrCtx c) {
	DrBegin(c, 28, 38, 0, 0);
	DrFillHex(c, 0x6FC3FF, 0.95f);
	DrNewPath(c);
	DrMoveTo(c, 0, 16);
	DrCurveTo(c, -13, -2, -10, -14, 0, -15);
	DrCurveTo(c, 10, -14, 13, -2, 0, 16);
	DrFillPath(c);
	DrOval(c, -3, -3, 2.5f, 4, 0xFFFFFF, 0.8f);
}
DR_FN void DrDrawPuff(DrCtx c) {
	DrBegin(c, 64, 56, 0, 0);
	DrOval(c, 0, -2, 26, 18, 0xFFFFFF, 1);
	DrOval(c, -14, 4, 15, 13, 0xFFFFFF, 1);
	DrOval(c, 14, 5, 14, 12, 0xFFFFFF, 1);
	DrOval(c, 2, 10, 14, 12, 0xFFFFFF, 1);
	DrOval(c, -6, 7, 6, 4, 0xDCEAF4, 0.5f);
}
DR_FN void DrDrawRing(DrCtx c) {
	DrBegin(c, 200, 200, 0, 0);
	DrStrokeHex(c, 0xFFE066, 0.25f);
	DrOvalPath(c, 0, 0, 78, 78);
	DrStrokePath(c, 34);
	DrStrokeHex(c, 0xFFD23A, 0.95f);
	DrOvalPath(c, 0, 0, 78, 78);
	DrStrokePath(c, 10);
	DrStrokeHex(c, 0xFFFFFF, 0.8f);
	DrOvalPath(c, 0, 0, 78, 78);
	DrStrokePath(c, 3);
}
DR_FN void DrDrawLadybird(DrCtx c) {
	DrBegin(c, 64, 56, 0, 0);
	DrLineW(c, -4, 16, -12, 26, 2, 0x222222, 1);
	DrLineW(c, 4, 16, 12, 26, 2, 0x222222, 1);
	for (int s = -1; s <= 1; s += 2) for (int i = 0; i < 3; i++) DrLineW(c, s * 18, 6 - i * 10, s * 28, 8 - i * 12, 2.5f, 0x222222, 1);
	DrOvalO(c, 0, -3, 22, 20, 0xE8342E, 0x8E1D1A, 2.5f);
	DrLineW(c, 0, 16, 0, -22, 2.5f, 0x2A1414, 1);
	DrOval(c, -10, 4, 4, 4, 0x2A1414, 1);
	DrOval(c, 10, 4, 4, 4, 0x2A1414, 1);
	DrOval(c, -11, -10, 3.5f, 3.5f, 0x2A1414, 1);
	DrOval(c, 11, -10, 3.5f, 3.5f, 0x2A1414, 1);
	DrOvalO(c, 0, 19, 11, 8, 0x2A1414, 0x000000, 1);
	DrOval(c, -4, 21, 2, 2, 0xFFFFFF, 1);
	DrOval(c, 4, 21, 2, 2, 0xFFFFFF, 1);
}
DR_FN void DrDrawDot(DrCtx c, int filled) {
	DrBegin(c, 30, 30, 0, 0);
	if (filled) {
		DrOvalO(c, 0, 0, 11, 11, 0xB07CE8, 0x7C4FC0, 2.5f);
		DrOval(c, -3, 3, 3, 3, 0xFFFFFF, 0.7f);
	} else {
		DrStrokeHex(c, 0xB9A6D6, 0.9f);
		DrOvalPath(c, 0, 0, 10, 10);
		DrStrokePath(c, 3);
	}
}
DR_FN void DrDrawNumeral(DrCtx c, int n) {
	DrBegin(c, 64, 64, 0, 0);
	DrNumber(c, n, 0, 0, 36, 6, 0xD6364A);
}

#pragma mark - Views through a lens

DR_FN void DrViewRing(DrCtx c) {
	DrStrokeHex(c, 0x8895A5, 1);
	DrOvalPath(c, 0, 0, 100, 100);
	DrStrokePath(c, 16);
	DrStrokeHex(c, 0xDDE6EE, 1);
	DrOvalPath(c, 0, 0, 100, 100);
	DrStrokePath(c, 8);
	DrStrokeHex(c, 0xFFFFFF, 0.8f);
	DrNewPath(c); DrMoveTo(c, -70, 70); DrCurveTo(c, -90, 40, -92, 20, -90, 10); DrStrokePath(c, 4);
}
DR_FN void DrDrawEarView(DrCtx c) {
	DrBegin(c, 220, 220, 0, 0);
	DrOvalPath(c, 0, 0, 94, 94);
	DrGradRadial(c, 0, 0, 10, 96, 0x7E2F3A, 1, 0xF7B0A6, 1);
	for (int i = 0; i < 3; i++) {
		DrStrokeHex(c, 0xE58B86, 0.5f);
		DrOvalPath(c, 4, 0, 30 + i * 18, 36 + i * 17);
		DrStrokePath(c, 3);
	}
	DrOval(c, 6, 0, 24, 30, 0xC9776F, 0.85f);
	DrOval(c, 8, 4, 15, 20, 0xF5CFC4, 0.9f);       // ear drum
	DrViewRing(c);
}
DR_FN void DrDrawMouthView(DrCtx c) {
	DrBegin(c, 220, 220, 0, 0);
	DrOvalPath(c, 0, 0, 94, 94);
	DrGradRadial(c, 0, 10, 20, 96, 0xFFB8BE, 1, 0xE0707C, 1);
	DrOval(c, 0, 8, 38, 34, 0x6B1F2A, 1);
	DrOval(c, 0, -52, 66, 34, 0xFF8FA3, 1);
	DrLineW(c, 0, -26, 0, -70, 3, 0xE0707C, 0.9f);
	DrOval(c, 0, 14, 11, 22, 0xFF9AA8, 1);
	for (int i = -3; i <= 3; i++) DrRRect(c, i * 22 - 9, 62 - abs(i) * 5, 18, 22, 8, 0xFFFFFF, 1);
	DrViewRing(c);
}
DR_FN void DrDrawLensFrame(DrCtx c) {
	DrBegin(c, 220, 180, 0, 0);
	DrRRectPath(c, -94, -74, 188, 148, 16);
	DrStrokeHex(c, 0x6C7A8A, 1);
	DrStrokePath(c, 18);
	DrRRectPath(c, -94, -74, 188, 148, 16);
	DrStrokeHex(c, 0xC9D5E0, 1);
	DrStrokePath(c, 11);
	DrRRectPath(c, -94, -74, 188, 148, 16);
	DrStrokeHex(c, 0xFFFFFF, 0.5f);
	DrStrokePath(c, 3);
	for (int i = 0; i < 4; i++) DrOval(c, i < 2 ? -92 : 92, i % 2 ? 72 : -72, 4.5f, 4.5f, 0x6C7A8A, 1);
	DrOval(c, 70, -80, 6, 6, 0x43D17A, 1);
}
DR_FN void DrDrawCast(DrCtx c, int color) {
	static const unsigned hex[6] = { 0xE0414F, 0xF2872E, 0xFFD93F, 0x3FB27F, 0x4FA3D9, 0x9A5BC0 };
	DrBegin(c, 64, 160, 0, 0);
	unsigned h = hex[color];
	DrRRectO(c, -24, -74, 48, 148, 22, h, DrShade(h, 0.7f), 3);
	for (int i = 0; i < 7; i++) DrLineW(c, -22, -62 + i * 20, 22, -48 + i * 20, 5, DrShade(h, 1.35f), 0.7f);
	DrRRect(c, -17, 66, 34, 6, 3, DrShade(h, 1.5f), 0.9f);
}

#pragma mark - Tools (128 x 128 icons; the working tip is listed in DrToolTip)

DR_FN void DrDrawStethoscope(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	const unsigned tube = 0x37556E;
	DrStrokeHex(c, tube, 1);
	DrNewPath(c); DrMoveTo(c, -30, 46); DrCurveTo(c, -36, 22, -8, 24, 0, 8); DrStrokePath(c, 7);
	DrNewPath(c); DrMoveTo(c, 30, 46); DrCurveTo(c, 36, 22, 8, 24, 0, 8); DrStrokePath(c, 7);
	DrNewPath(c); DrMoveTo(c, 0, 8); DrCurveTo(c, 14, -10, -14, -20, 0, -34); DrStrokePath(c, 7);
	DrLineW(c, -30, 50, -33, 58, 8, 0xB8C4D0, 1);
	DrLineW(c, 30, 50, 33, 58, 8, 0xB8C4D0, 1);
	DrOval(c, -33, 58, 6, 6, 0x8A98A8, 1);
	DrOval(c, 33, 58, 6, 6, 0x8A98A8, 1);
	DrLineW(c, 2, 4, 3, -6, 9, 0xE0414F, 1);
	DrOvalO(c, 0, -46, 19, 19, 0xD7E0EA, 0x6C7A8A, 3);
	DrOvalPath(c, 0, -46, 12, 12);
	DrGradRadial(c, -3, -43, 1, 14, 0xF5F8FB, 1, 0x93A3B4, 1);
}
DR_FN void DrDrawThermometer(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	DrRotate(c, 0.78f);
	DrRRectO(c, -50, -10, 108, 20, 10, 0xF4FBFF, 0x7C93A6, 3);
	DrOvalO(c, -52, 0, 15, 15, 0xE8343E, 0x9B1F28, 3);
	DrRRect(c, -50, -4, 62, 8, 4, 0xE8343E, 1);
	for (int i = 0; i < 5; i++) DrLineW(c, 18 + i * 8, 8, 18 + i * 8, i % 2 ? 3 : 0, 2, 0x7C93A6, 1);
	DrOval(c, -56, 6, 4, 4, 0xFFFFFF, 0.8f);
}
DR_FN void DrDrawPlasterBox(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	DrSave(c);
	DrRotate(c, 0.35f);
	DrRRectO(c, 6, -2, 62, 22, 10, 0xF3C089, 0xC78F54, 2.5f);
	DrRRect(c, 26, 3, 22, 12, 4, 0xFFF6E8, 1);
	DrRestore(c);
	DrRRectO(c, -52, -50, 98, 76, 14, 0x6EC6F0, 0x3A97C4, 3);
	DrRRect(c, -42, -6, 78, 8, 3, 0xFFFFFF, 0.5f);
	DrOvalO(c, -3, -22, 20, 20, 0xFFFFFF, 0xE0414F, 3);
	DrRRect(c, -14, -25, 22, 6, 2, 0xE0414F, 1);
	DrRRect(c, -6, -33, 6, 22, 2, 0xE0414F, 1);
}
DR_FN void DrDrawPlaster(DrCtx c) {
	DrBegin(c, 104, 48, 0, 0);
	DrRRectO(c, -48, -17, 96, 34, 17, 0xF3C089, 0xC78F54, 3);
	for (int i = 0; i < 6; i++) { DrOval(c, -38 + i * 3, 8 - (i % 2) * 10, 1.6f, 1.6f, 0xD9A06A, 0.8f); DrOval(c, 26 + i * 3, 8 - (i % 2) * 10, 1.6f, 1.6f, 0xD9A06A, 0.8f); }
	DrRRectO(c, -19, -13, 38, 26, 6, 0xFFF6E8, 0xE5CFA8, 2);
	DrOval(c, 0, 0, 5, 5, 0xE0414F, 0.0f);
}
DR_FN void DrDrawMedicine(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	DrRRectO(c, -48, -46, 52, 70, 16, 0xE8A23B, 0xA86F1A, 3);
	DrRRectO(c, -38, 22, 32, 14, 4, 0xE8A23B, 0xA86F1A, 3);
	DrRRectO(c, -42, 34, 40, 18, 6, 0xE0414F, 0x9B232F, 3);
	DrRRectO(c, -44, -36, 44, 40, 6, 0xFFFFFF, 0xD7C08A, 2);
	DrRRect(c, -32, -20, 20, 6, 2, 0xE0414F, 1);
	DrRRect(c, -25, -27, 6, 20, 2, 0xE0414F, 1);
	DrOval(c, -40, 6, 4, 12, 0xFFFFFF, 0.35f);
	DrLineW(c, 36, -48, 44, 6, 9, 0xB8C4D0, 1);
	DrOvalO(c, 47, 22, 16, 20, 0xDDE6EE, 0x7C93A6, 3);
	DrOval(c, 47, 21, 10, 13, 0xB07CE8, 1);
}
DR_FN void DrDrawSpoon(DrCtx c, int liquid) {
	DrBegin(c, 100, 60, 0, 0);
	DrLineW(c, -44, -14, 6, 6, 9, 0xB8C4D0, 1);
	DrOvalO(c, 22, 10, 22, 14, 0xDDE6EE, 0x7C93A6, 3);
	if (liquid) DrOval(c, 22, 10, 15, 8, 0xB07CE8, 1);
}
DR_FN void DrDrawCreamTube(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	DrRotate(c, 0.5f);
	DrScale(c, 0.88f, 0.88f);
	DrRRectO(c, -22, -62, 44, 14, 3, 0x7FD6C8, 0x3DA597, 2.5f);
	DrPolyPath(c, (float[]){ -23, -50, 23, -50, 19, 24, -19, 24 }, 4);
	DrGradLinear(c, -23, 0, 23, 0, 0xFFFFFF, 1, 0xDDE9F2, 1);
	DrPolyO(c, (float[]){ -19, 24, 19, 24, 8, 40, -8, 40 }, 4, 0xF3F8FC, 0xA9BBCB, 2.5f);
	DrPolyO(c, (float[]){ -23, -50, 23, -50, 19, 24, -19, 24 }, 4, 0xFFFFFF, 0xA9BBCB, 2.5f);
	DrRRect(c, -21, -26, 42, 26, 0, 0xFF8FA3, 1);
	DrOvalO(c, 0, -13, 9, 9, 0xFFFFFF, 0xE0414F, 2);
	DrRRectO(c, -9, 40, 18, 20, 6, 0x4FA3D9, 0x2F7DB0, 2.5f);
}
DR_FN void DrDrawScanner(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	DrRRectO(c, -16, -62, 32, 34, 10, 0x8895A5, 0x5C6877, 3);
	DrRRectO(c, -52, -40, 104, 82, 14, 0xDDE6EE, 0x6C7A8A, 3.5f);
	DrRRectO(c, -42, -30, 84, 62, 8, 0x0E3358, 0x4A5868, 2.5f);
	DrOval(c, 0, 8, 13, 12, 0xEAF8FF, 1);
	DrOval(c, -5, 10, 3.5f, 4, 0x0E3358, 1);
	DrOval(c, 5, 10, 3.5f, 4, 0x0E3358, 1);
	DrRRect(c, -8, -8, 16, 8, 3, 0xEAF8FF, 1);
	DrLineW(c, -28, -22, 28, -22, 2, 0x66E0FF, 0.5f);
	DrOval(c, 40, -36, 4, 4, 0x43D17A, 1);
}
DR_FN void DrDrawTissueBox(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	DrNewPath(c);
	DrMoveTo(c, -22, -8);
	DrCurveTo(c, -34, 20, -8, 24, -14, 44);
	DrCurveTo(c, -6, 58, 14, 40, 18, 52);
	DrCurveTo(c, 26, 40, 30, 20, 22, -8);
	DrClosePath(c);
	DrFillHex(c, 0xFFFFFF, 1);
	DrStrokeHex(c, 0xC9D9E6, 1);
	DrFillStrokePath(c, 2.5f);
	DrLineW(c, -6, 10, -4, 36, 2, 0xC9D9E6, 0.8f);
	DrRRectO(c, -50, -50, 100, 50, 12, 0x7ED6D0, 0x3FA79F, 3);
	DrRRect(c, -26, -4, 52, 8, 4, 0x2F8A83, 1);
	DrOval(c, -30, -28, 7, 7, 0xFFFFFF, 0.6f);
	DrOval(c, -14, -28, 7, 7, 0xFFFFFF, 0.6f);
	DrOval(c, 30, -28, 7, 7, 0xFFFFFF, 0.6f);
}
DR_FN void DrDrawTissue(DrCtx c) {
	DrBegin(c, 96, 80, 0, 0);
	DrNewPath(c);
	DrMoveTo(c, -36, -26);
	DrCurveTo(c, -46, 0, -34, 20, -26, 34);
	DrCurveTo(c, -8, 44, 8, 30, 24, 36);
	DrCurveTo(c, 40, 18, 44, -10, 34, -26);
	DrCurveTo(c, 14, -36, -14, -22, -36, -26);
	DrClosePath(c);
	DrFillHex(c, 0xFFFFFF, 1);
	DrStrokeHex(c, 0xC9D9E6, 1);
	DrFillStrokePath(c, 3);
	DrArcLine(c, -22, 8, -8, 16, 8, 6, 2, 0xD7E4EE);
	DrArcLine(c, 4, -8, 18, 2, 28, -10, 2, 0xD7E4EE);
}
DR_FN void DrDrawOtoscope(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	DrRotate(c, 0.6f);
	DrScale(c, 0.88f, 0.88f);
	DrRRectO(c, -13, -62, 26, 62, 10, 0xF2F6FA, 0x8A98A8, 3);
	DrRRect(c, -14, -34, 28, 6, 2, 0x4FA3D9, 1);
	DrRRectO(c, -34, -2, 68, 34, 12, 0x3E8FA8, 0x25677B, 3);
	DrPolyO(c, (float[]){ -22, 32, 22, 32, 8, 56, -8, 56 }, 4, 0xDDE6EE, 0x8A98A8, 2.5f);
	DrOval(c, 0, 56, 9, 5, 0xFFF1A0, 1);
	DrOval(c, -18, 14, 5, 5, 0xFFFFFF, 0.5f);
}
DR_FN void DrDrawCastRoll(DrCtx c, int color) {
	static const unsigned hex[6] = { 0xE0414F, 0xF2872E, 0xFFD93F, 0x3FB27F, 0x4FA3D9, 0x9A5BC0 };
	unsigned h = hex[color];
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	DrPolyO(c, (float[]){ 14, -26, 38, -26, 44, -52, 22, -54 }, 4, h, DrShade(h, 0.7f), 3);
	DrRRectO(c, -46, -28, 92, 56, 14, h, DrShade(h, 0.7f), 3.5f);
	for (int i = 0; i < 4; i++) DrLineW(c, -26 + i * 24, -26, -26 + i * 24, 26, 3, DrShade(h, 1.4f), 0.55f);
	DrOvalO(c, -46, 0, 15, 28, DrShade(h, 1.25f), DrShade(h, 0.7f), 3);
	DrOvalO(c, -46, 0, 9, 17, DrShade(h, 1.5f), DrShade(h, 0.7f), 2);
	DrOval(c, -46, 0, 3.5f, 6, 0xFFFFFF, 0.8f);
}
DR_FN void DrDrawTweezers(DrCtx c) {
	DrBegin(c, DR_ICON, DR_ICON, 0, 0);
	for (int pass = 0; pass < 2; pass++) {
		DrStrokeHex(c, pass ? 0xDDE6EE : 0x6C7A8A, 1);
		for (int s = -1; s <= 1; s += 2) {
			DrNewPath(c);
			DrMoveTo(c, 0, 56);
			DrCurveTo(c, s * 30, 22, s * 16, -30, s * 2, -56);
			DrStrokePath(c, pass ? 9 : 15);
		}
	}
	DrRRectO(c, -14, 44, 28, 16, 7, 0xB8C4D0, 0x6C7A8A, 2.5f);
	for (int i = 0; i < 4; i++) DrLineW(c, -24 + i * 1.2f, 20 - i * 12, -16 + i * 1.2f, 20 - i * 12, 2, 0x6C7A8A, 0.7f);
	for (int i = 0; i < 4; i++) DrLineW(c, 24 - i * 1.2f, 20 - i * 12, 16 - i * 1.2f, 20 - i * 12, 2, 0x6C7A8A, 0.7f);
}
DR_FN void DrDrawWarmBottle(DrCtx c) {
	DrBegin(c, 170, 140, 0, 0);
	DrRRectO(c, -68, -52, 124, 88, 34, 0xFF8FB0, 0xD05A83, 4);
	for (int i = 0; i < 5; i++) DrLineW(c, -46 + i * 22, -42, -46 + i * 22, 28, 4, 0xFFB5CB, 0.8f);
	DrRRectO(c, 38, 4, 30, 24, 8, 0xFF6F9B, 0xD05A83, 3);
	DrRRectO(c, 46, 26, 26, 16, 6, 0xFFF1D6, 0xC9A25A, 3);
	DrPolyO(c, (float[]){ -28, -8, -20, 2, -10, -8, -2, 2, 8, -8, -2, -28, -10, -32, -20, -22 }, 8, 0xFFFFFF, 0xFFD6E2, 1);
	DrOval(c, -44, 12, 10, 6, 0xFFFFFF, 0.5f);
}
DR_FN void DrDrawHand(DrCtx c) {
	DrBegin(c, 100, 136, 0, 0);
	// The finger tip is at (-9, 64) in local space: pixel (41, 4), the anchor in the scene.
	const unsigned line = 0xB5C3D1;
	DrRRectO(c, -40, -64, 80, 30, 10, 0xE0414F, 0xA9283A, 3);                     // cuff
	DrOvalO(c, -2, -26, 36, 40, 0xFFFFFF, line, 3);                              // palm
	DrOvalO(c, -34, -20, 14, 22, 0xFFFFFF, line, 3);                             // thumb
	for (int i = 0; i < 3; i++) DrOvalO(c, 22 + (i == 1 ? 4 : 0), 12 - i * 14, 14, 11, 0xFFFFFF, line, 3);
	DrRRectO(c, -19, 6, 20, 58, 10, 0xFFFFFF, line, 3);                           // index finger
}

// A soft glow around the doorway while the next patient waits at the door: tap it.
DR_FN void DrDrawDoorGlow(DrCtx c) {
	DrBegin(c, 240, 450, 0, 0);
	for (int i = 0; i < 6; i++) {
		DrRRectPath(c, -108 - i * 2.0f, -208 - i * 2.0f, 216 + i * 4.0f, 416 + i * 4.0f, 22 + i * 3.0f);
		DrStrokeHex(c, i % 2 ? 0xFFE066 : 0xFFF3B0, 0.09f + 0.045f * (5 - i));
		DrStrokePath(c, 34 - i * 5.0f);
	}
	DrRRectPath(c, -104, -204, 208, 408, 22);
	DrStrokeHex(c, 0xFFFFFF, 0.55f);
	DrStrokePath(c, 4);
}
// A paw: how the patient holds a sore place, fans a hot face or scratches a spot.
DR_FN void DrDrawPaw(DrCtx c) {
	DrBegin(c, 64, 64, 0, 0);
	const unsigned fur = 0xF3D9B5, line = 0xB98A57;
	DrOvalO(c, 0, -6, 21, 19, fur, line, 3);
	for (int i = 0; i < 3; i++) DrOvalO(c, -13 + i * 13, 16 - (i == 1 ? -3 : 0), 8.5f, 10, fur, line, 3);
	DrOval(c, 0, -8, 9, 7, 0xE9A9A0, 0.8f);
}

#pragma mark - Where each tool works

// The working tip of each tray icon (and of the dragged item) as an offset from the icon centre.
DR_FN DrFPt DrToolTip(int tool) {
	switch (tool) {
		case DrSteth: return (DrFPt){ 0, -46 };
		case DrThermo: return (DrFPt){ -38, -37 };
		case DrPlaster: return (DrFPt){ 0, 0 };
		case DrMedicine: return (DrFPt){ -22, 0 };
		case DrCream: return (DrFPt){ -23, 46 };
		case DrXray: return (DrFPt){ 0, 0 };
		case DrTissue: return (DrFPt){ 0, 0 };
		case DrScope: return (DrFPt){ -26, 39 };
		case DrCastRoll: return (DrFPt){ 0, 0 };
		case DrTweezers: return (DrFPt){ 0, -54 };
		default: return (DrFPt){ 0, 0 };
	}
}

#endif

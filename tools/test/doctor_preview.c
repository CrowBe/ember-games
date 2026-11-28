// Host-side preview of the Doctor art (tools/preview_doctor.sh). The drawing code in
// Sources/Play/EGDoctorDraw*.h is portable C; here it runs on cairo and writes PNG sheets, so the
// art can be looked at without the iPad.  Usage: doctor_preview <out dir> [sheet ...]
#define DR_CAIRO 1
#include <cairo.h>
#include <stdio.h>
#include <string.h>

#include "EGDoctorDrawAnimals.h"
#include "EGDoctorDrawProps.h"

static const char *gOut;

// Render one texture into its own surface, then place it on the sheet with its centre at (x, y)
// (sheet pixels, y down), scaled by s.
typedef void (*DrawFn)(DrCtx c, int a, int b);
typedef DrawFn DrFn;
static void place(cairo_t *sheet, int w, int h, float x, float y, float s, DrawFn fn, int a, int b) {
	cairo_surface_t *t = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, w, h);
	cairo_t *tc = cairo_create(t);
	fn(tc, a, b);
	cairo_destroy(tc);
	cairo_save(sheet);
	cairo_translate(sheet, x, y);
	cairo_scale(sheet, s, s);
	cairo_set_source_surface(sheet, t, -w / 2.0, -h / 2.0);
	cairo_paint(sheet);
	cairo_restore(sheet);
	cairo_surface_destroy(t);
}

static cairo_t *newSheet(int w, int h, cairo_surface_t **surf, double r, double g, double b) {
	*surf = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, w, h);
	cairo_t *c = cairo_create(*surf);
	cairo_set_source_rgb(c, r, g, b);
	cairo_paint(c);
	return c;
}
static void save(cairo_t *c, cairo_surface_t *s, const char *name) {
	char path[512];
	snprintf(path, sizeof path, "%s/%s.png", gOut, name);
	cairo_surface_write_to_png(s, path);
	cairo_destroy(c);
	cairo_surface_destroy(s);
	printf("wrote %s\n", path);
}

static void fHead(DrCtx c, int a, int b) { (void)b; DrDrawHead(c, a); }
static void fBody(DrCtx c, int a, int b) { (void)b; DrDrawBody(c, a); }
static void fFace(DrCtx c, int a, int m) { DrDrawFace(c, a, m); }
static void fSkel(DrCtx c, int a, int b) { (void)b; DrDrawSkeleton(c, a); }

// A whole patient, as the scene stacks it: body, head, face. Origin of patient space at (ox, oy).
static void patient(cairo_t *sheet, float ox, float oy, float s, int animal, int mood) {
	place(sheet, DR_BODY_W, DR_BODY_H, ox, oy - DR_BODY_CY * s, s, fBody, animal, 0);
	place(sheet, DR_HEAD_W, DR_HEAD_H, ox, oy - DR_HEAD_CY * s, s, fHead, animal, 0);
	place(sheet, DR_FACE_W, DR_FACE_H, ox, oy - DR_FACE_CY * s, s, fFace, animal, mood);
}

static void fRoom(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawRoom(c); }
static void fBed(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawBed(c); }
static void fDoor(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawDoorway(c); }
static void fLeaf(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawDoorLeaf(c); }
static void fTray(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawTray(c); }
static void fChart(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawChart(c); }
static void fBadge(DrCtx c, int a, int b) { (void)b; DrDrawBadge(c, a); }
static void fSteth(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawStethoscope(c); }
static void fThermo(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawThermometer(c); }
static void fPlBox(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawPlasterBox(c); }
static void fPlaster(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawPlaster(c); }
static void fMed(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawMedicine(c); }
static void fSpoon(DrCtx c, int a, int b) { (void)b; DrDrawSpoon(c, a); }
static void fCream(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawCreamTube(c); }
static void fScan(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawScanner(c); }
static void fTissueBox(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawTissueBox(c); }
static void fTissue(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawTissue(c); }
static void fScope(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawOtoscope(c); }
static void fRoll(DrCtx c, int a, int b) { (void)b; DrDrawCastRoll(c, a); }
static void fTweez(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawTweezers(c); }
static void fBottle(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawWarmBottle(c); }
static void fHand(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawHand(c); }
static void fSpot(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawSpot(c); }
static void fMark(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawMark(c); }
static void fPain(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawPain(c); }
static void fDrop(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawDroplet(c); }
static void fPuff(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawPuff(c); }
static void fRing(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawRing(c); }
static void fPaw(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawPaw(c); }
static void fDoorGlow(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawDoorGlow(c); }
static void fLady(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawLadybird(c); }
static void fDot(DrCtx c, int a, int b) { (void)b; DrDrawDot(c, a); }
static void fNum(DrCtx c, int a, int b) { (void)b; DrDrawNumeral(c, a); }
static void fEar(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawEarView(c); }
static void fMouth(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawMouthView(c); }
static void fLens(DrCtx c, int a, int b) { (void)a; (void)b; DrDrawLensFrame(c); }
static void fCast(DrCtx c, int a, int b) { (void)b; DrDrawCast(c, a); }

// The scene as it will look: room, bed, door, tray with the eight tools, chart with stickers, patient.
static void propSheets(void) {
	cairo_surface_t *surf;
	cairo_t *c = newSheet(1024, 768, &surf, 0, 0, 0);
	place(c, 1024, 768, 512, 384, 1, fRoom, 0, 0);
	place(c, 580, 190, 500, 768 - 265, 1, fBed, 0, 0);
	place(c, 190, 400, DR_DOOR_X, 768 - DR_DOOR_Y, 1, fDoor, 0, 0);
	patient(c, DR_PATIENT_X, 768 - DR_PATIENT_Y, 1, DrBunny, DrMoodHappy);
	place(c, 1024, DR_TRAY_H, 512, 768 - DR_TRAY_H / 2, 1, fTray, 0, 0);
	place(c, 250, 230, DR_CHART_X, 768 - DR_CHART_Y, DR_CHART_SCALE, fChart, 0, 0);
	for (int i = 0; i < 3; i++) place(c, 64, 64, DR_CHART_X + DrChartSlot(i).x * DR_CHART_SCALE, 768 - DR_CHART_Y - DrChartSlot(i).y * DR_CHART_SCALE, DR_CHART_SCALE, fBadge, i * 2, 0);
	DrFn icons[8] = { fSteth, fThermo, fPlBox, fMed, fCream, fScan, fTissueBox, fScope };
	for (int i = 0; i < 8; i++) place(c, DR_ICON, DR_ICON, DR_SLOT_W * i + DR_SLOT_W / 2, 768 - 82, 1, icons[i], 0, 0);
	place(c, 100, 136, 700, 300, 1, fHand, 0, 0);
	place(c, 240, 450, DR_DOOR_X, 768 - DR_DOOR_Y, 1, fDoorGlow, 0, 0);   // the glow while a patient waits at the door
	place(c, 64, 64, 420, 768 - 300, 1, fPaw, 0, 0);
	save(c, surf, "scene");

	c = newSheet(1500, 700, &surf, 0.9, 0.93, 0.9);
	float x = 90, y = 90;
	DrFn all[] = { fSteth, fThermo, fPlBox, fPlaster, fMed, fCream, fScan, fTissueBox, fTissue, fScope, fTweez, fHand, fRing, fLady, fSpot, fMark, fPain, fDrop, fPuff, fTweez };
	for (unsigned i = 0; i < sizeof all / sizeof *all; i++) {
		int w = all[i] == fHand ? 100 : all[i] == fPlaster ? 104 : all[i] == fRing ? 200 : all[i] == fSpot ? 44 : all[i] == fMark ? 84 : all[i] == fPain ? 90 : all[i] == fDrop ? 28 : all[i] == fPuff ? 64 : all[i] == fLady ? 64 : all[i] == fTissue ? 96 : DR_ICON;
		int h = all[i] == fHand ? 136 : all[i] == fPlaster ? 48 : all[i] == fRing ? 200 : all[i] == fSpot ? 44 : all[i] == fMark ? 84 : all[i] == fPain ? 90 : all[i] == fDrop ? 38 : all[i] == fPuff ? 56 : all[i] == fLady ? 56 : all[i] == fTissue ? 80 : DR_ICON;
		cairo_set_source_rgb(c, 1, 1, 1);
		cairo_rectangle(c, x - 64, y - 64, 128, 128);
		cairo_set_line_width(c, 0.5);
		cairo_set_source_rgba(c, 0, 0, 0, 0.2);
		cairo_stroke(c);
		place(c, w, h, x, y, w > 128 ? 0.6f : 1, all[i], 0, 0);
		x += 140;
		if (x > 1420) { x = 90; y += 150; }
	}
	for (int i = 0; i < 6; i++) { place(c, DR_ICON, DR_ICON, x, y, 1, fRoll, i, 0); x += 140; if (x > 1420) { x = 90; y += 150; } }
	place(c, 170, 140, x, y, 1, fBottle, 0, 0);
	save(c, surf, "tools");

	c = newSheet(1200, 330, &surf, 0.8, 0.85, 0.8);
	place(c, 220, 220, 120, 120, 1, fEar, 0, 0);
	place(c, 220, 220, 360, 120, 1, fMouth, 0, 0);
	place(c, 220, 180, 600, 120, 1, fLens, 0, 0);
	for (int i = 0; i < 6; i++) place(c, 64, 160, 760 + i * 64, 120, 0.8f, fCast, i, 0);
	for (int i = 0; i < 7; i++) place(c, 64, 64, 60 + i * 70, 280, 1, fBadge, i, 0);
	place(c, 30, 30, 600, 280, 1, fDot, 0, 0);
	place(c, 30, 30, 640, 280, 1, fDot, 1, 0);
	place(c, 64, 64, 700, 280, 1, fNum, 7, 0);
	place(c, 64, 64, 770, 280, 1, fNum, 12, 0);
	place(c, 64, 64, 840, 280, 1, fNum, 15, 0);
	place(c, 100, 60, 930, 280, 1, fSpoon, 1, 0);
	place(c, 160, 360, 1100, 160, 0.6f, fLeaf, 0, 0);
	save(c, surf, "bits");
}

int main(int argc, char **argv) {
	if (argc < 2) return 1;
	gOut = argv[1];
	cairo_surface_t *surf;
	cairo_t *c;
	// Sheet 1: all seven patients, happy.
	c = newSheet(1700, 640, &surf, 0.85, 0.93, 0.95);
	for (int a = 0; a < DrAnimalCount; a++) patient(c, 120 + a * 230, 420, 0.5f, a, DrMoodHappy);
	for (int a = 0; a < DrAnimalCount; a++) patient(c, 120 + a * 230, 600, 0.0f + 0.001f, a, DrMoodHappy);
	save(c, surf, "patients");
	// Sheet 2: one patient, all moods, at full size (teddy and elephant).
	c = newSheet(2000, 520, &surf, 0.85, 0.93, 0.95);
	for (int m = 0; m < DrMoodCount; m++) patient(c, 150 + m * 280, 300, 0.7f, m % 2 ? DrElephant : DrTeddy, m);
	save(c, surf, "moods");
	// Sheet 3: skeletons.
	c = newSheet(2300, 520, &surf, 0.2, 0.2, 0.2);
	for (int l = -1; l < 4; l++) place(c, DR_SKEL_W, DR_SKEL_H, 230 + (l + 1) * 460, 260, 1, fSkel, l, 0);
	save(c, surf, "skeleton");
	// Sheet 4: one patient at 1:1 with the part anchors drawn, to check the hit map against the art.
	for (int a = 0; a < DrAnimalCount; a += 3) {
		char name[32];
		snprintf(name, sizeof name, "anchors_%d", a);
		c = newSheet(520, 620, &surf, 0.85, 0.93, 0.95);
		patient(c, 260, 400, 1, a, DrMoodOk);
		for (int p = 0; p < DrPartCount; p++) {
			DrSpot sp[4];
			int n = DrPartSpots(p, a, sp);
			for (int k = 0; k < n; k++) {
				cairo_arc(c, 260 + sp[k].c.x, 400 - sp[k].c.y, sp[k].r, 0, 6.2832);
				cairo_set_source_rgba(c, 0, 0.3, 1, 0.9);
				cairo_set_line_width(c, 1.2);
				cairo_stroke(c);
			}
		}
		save(c, surf, name);
	}
	propSheets();
	return 0;
}

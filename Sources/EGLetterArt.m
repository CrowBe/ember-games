#import "EGLetterArt.h"

typedef struct {
	const char *name;
	char letter;
	BOOL clearStart;
} EGAnimalInfo;

static const EGAnimalInfo kAnimals[EGAnimalCount] = {
	{"cat", 'C', YES}, {"dog", 'D', YES}, {"cow", 'C', YES}, {"pig", 'P', YES}, {"duck", 'D', YES},
	{"owl", 'O', NO}, {"bear", 'B', YES}, {"elephant", 'E', YES}, {"frog", 'F', YES}, {"horse", 'H', YES},
	{"mouse", 'M', YES}, {"penguin", 'P', YES}, {"sheep", 'S', YES}, {"seal", 'S', YES}, {"whale", 'W', YES},
	{"rabbit", 'R', YES},
};

const char *EGAnimalName(EGAnimal a) { return kAnimals[a].name; }
char EGAnimalLetter(EGAnimal a) { return kAnimals[a].letter; }
BOOL EGAnimalClearStart(EGAnimal a) { return kAnimals[a].clearStart; }

static UIColor *Ink(void) { return EGRGB(45, 55, 110); }

static void DrawAnimal(EGAnimal a, CGRect r) {
	CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
	CGFloat cx = x + w / 2, headR = w * 0.41, headY = y + h * 0.4;
	UIColor *fur, *belly;
	switch (a) {
		case EGCat: fur = EGRGB(255, 165, 70); belly = EGRGB(255, 225, 180); break;
		case EGDog: fur = EGRGB(175, 120, 75); belly = EGRGB(235, 205, 165); break;
		case EGCow: fur = EGRGB(250, 250, 250); belly = EGRGB(255, 190, 200); break;
		case EGPig: fur = EGRGB(255, 175, 195); belly = EGRGB(255, 140, 170); break;
		case EGDuck: fur = EGRGB(255, 225, 60); belly = EGRGB(255, 240, 150); break;
		case EGBear: fur = EGRGB(160, 105, 65); belly = EGRGB(230, 195, 150); break;
		case EGElephant: fur = EGRGB(170, 180, 210); belly = EGRGB(205, 212, 232); break;
		case EGFrog: fur = EGRGB(110, 200, 80); belly = EGRGB(205, 240, 150); break;
		case EGHorse: fur = EGRGB(200, 130, 75); belly = EGRGB(240, 205, 165); break;
		case EGMouse: fur = EGRGB(185, 185, 200); belly = EGRGB(232, 232, 242); break;
		case EGPenguin: fur = EGRGB(50, 58, 82); belly = EGRGB(255, 255, 255); break;
		case EGSheep: fur = EGRGB(252, 250, 242); belly = EGRGB(255, 255, 255); break;
		case EGSeal: fur = EGRGB(150, 162, 182); belly = EGRGB(212, 218, 232); break;
		case EGWhale: fur = EGRGB(80, 145, 225); belly = EGRGB(190, 222, 252); break;
		case EGRabbit: fur = EGRGB(236, 226, 216); belly = EGRGB(255, 250, 244); break;
		default: fur = EGRGB(150, 105, 70); belly = EGRGB(230, 200, 160); break;
	}
	// Body + belly.
	[EGArt fillEllipse:CGRectMake(cx - w * 0.36, y + h * 0.66, w * 0.72, h * 0.34) color:fur];
	if (a == EGSheep)
		for (int i = 0; i < 5; i++)
			[EGArt fillEllipse:CGRectMake(cx - w * 0.4 + i * w * 0.16, y + h * 0.64 + (i % 2) * 8, w * 0.2, w * 0.2) color:fur];
	if (a == EGSeal)
		for (int s = -1; s <= 1; s += 2)
			[EGArt fillEllipse:CGRectMake(cx + s * w * 0.33 - 16, y + h * 0.72, 32, 48) color:EGRGB(125, 138, 160)];
	[EGArt fillEllipse:CGRectMake(cx - w * 0.2, y + h * 0.72, w * 0.4, h * 0.26) color:belly];
	if (a == EGPenguin)
		for (int s = -1; s <= 1; s += 2)
			[EGArt fillEllipse:CGRectMake(cx + s * 24 - 18, y + h - 14, 36, 14) color:EGRGB(255, 150, 40)];

	// Ears and things behind the head.
	[fur setFill];
	switch (a) {
		case EGCat: case EGPig: case EGOwl:
			for (int s = -1; s <= 1; s += 2) {
				UIBezierPath *ear = [UIBezierPath bezierPath];
				[ear moveToPoint:CGPointMake(cx + s * headR * 0.85, headY - headR * 0.2)];
				[ear addLineToPoint:CGPointMake(cx + s * headR * 0.8, headY - headR * 1.25)];
				[ear addLineToPoint:CGPointMake(cx + s * headR * 0.15, headY - headR * 0.8)];
				[ear closePath];
				[ear fill];
			}
			break;
		case EGHorse:
			for (int s = -1; s <= 1; s += 2) {
				UIBezierPath *ear = [UIBezierPath bezierPath];
				[ear moveToPoint:CGPointMake(cx + s * headR * 0.7, headY - headR * 0.55)];
				[ear addLineToPoint:CGPointMake(cx + s * headR * 0.62, headY - headR * 1.25)];
				[ear addLineToPoint:CGPointMake(cx + s * headR * 0.28, headY - headR * 0.82)];
				[ear closePath];
				[ear fill];
			}
			break;
		case EGDog:
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.95 - headR * 0.3, headY - headR * 0.6, headR * 0.6, headR * 1.3) color:EGRGB(120, 80, 50)];
			break;
		case EGCow:
			[EGRGB(240, 220, 170) setFill];
			for (int s = -1; s <= 1; s += 2) {
				UIBezierPath *horn = [UIBezierPath bezierPath];
				[horn moveToPoint:CGPointMake(cx + s * headR * 0.35, headY - headR * 0.8)];
				[horn addQuadCurveToPoint:CGPointMake(cx + s * headR * 0.85, headY - headR * 1.3) controlPoint:CGPointMake(cx + s * headR * 0.8, headY - headR * 0.9)];
				[horn addLineToPoint:CGPointMake(cx + s * headR * 0.6, headY - headR * 0.7)];
				[horn closePath];
				[horn fill];
			}
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 1.05 - headR * 0.3, headY - headR * 0.45, headR * 0.6, headR * 0.35) color:fur];
			break;
		case EGBear:
			for (int s = -1; s <= 1; s += 2) {
				CGPoint e = CGPointMake(cx + s * headR * 0.72, headY - headR * 0.78);
				CGFloat er = headR * 0.32;
				[EGArt fillEllipse:CGRectMake(e.x - er, e.y - er, er * 2, er * 2) color:fur];
				[EGArt fillEllipse:CGRectMake(e.x - er * 0.55, e.y - er * 0.55, er * 1.1, er * 1.1) color:EGRGB(225, 165, 135)];
			}
			break;
		case EGMouse:
			for (int s = -1; s <= 1; s += 2) {
				CGPoint e = CGPointMake(cx + s * headR * 0.82, headY - headR * 0.72);
				CGFloat er = headR * 0.5;
				[EGArt fillEllipse:CGRectMake(e.x - er, e.y - er, er * 2, er * 2) color:fur];
				[EGArt fillEllipse:CGRectMake(e.x - er * 0.62, e.y - er * 0.62, er * 1.24, er * 1.24) color:EGRGB(255, 175, 195)];
			}
			break;
		case EGElephant:
			for (int s = -1; s <= 1; s += 2) {
				CGRect ear = CGRectMake(cx + s * headR * 0.75 - headR * 0.47, headY - headR * 0.65, headR * 0.94, headR * 1.3);
				[EGArt fillEllipse:ear color:EGRGB(150, 160, 195)];
				[EGArt fillEllipse:CGRectInset(ear, headR * 0.15, headR * 0.18) color:EGRGB(238, 182, 198)];
			}
			break;
		case EGFrog:
			for (int s = -1; s <= 1; s += 2) {
				CGFloat er = headR * 0.38;
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.48 - er, headY - headR * 0.72 - er, er * 2, er * 2) color:fur];
			}
			break;
		case EGRabbit:
			for (int s = -1; s <= 1; s += 2) {
				CGContextRef c = UIGraphicsGetCurrentContext();
				CGContextSaveGState(c);
				CGContextTranslateCTM(c, cx + s * headR * 0.42, headY - headR * 1.2);
				CGContextRotateCTM(c, s * 0.18);
				[EGArt fillEllipse:CGRectMake(-headR * 0.26, -headR * 0.6, headR * 0.52, headR * 1.2) color:fur];
				[EGArt fillEllipse:CGRectMake(-headR * 0.13, -headR * 0.45, headR * 0.26, headR * 0.9) color:EGRGB(255, 185, 200)];
				CGContextRestoreGState(c);
			}
			break;
		case EGSheep:
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.9 - headR * 0.3, headY - headR * 0.25, headR * 0.6, headR * 0.32) color:EGRGB(225, 190, 165)];
			break;
		default: break;
	}

	// Head.
	if (a == EGSheep) {
		for (int k = 0; k < 9; k++) {
			CGFloat ang = M_PI * (0.95 + k * 1.1 / 8.0); // arc over the top of the head
			CGFloat pr = headR * 0.38;
			CGPoint c = CGPointMake(cx + cos(ang) * headR * 0.78, headY + sin(ang) * headR * 0.78);
			[EGArt fillEllipse:CGRectMake(c.x - pr, c.y - pr, pr * 2, pr * 2) color:fur];
		}
		[EGArt fillEllipse:CGRectMake(cx - headR * 0.7, headY - headR * 0.55, headR * 1.4, headR * 1.5) color:EGRGB(245, 218, 195)];
		[EGArt fillEllipse:CGRectMake(cx - headR * 0.45, headY - headR * 0.95, headR * 0.9, headR * 0.6) color:fur]; // fringe
	} else {
		[EGArt fillEllipse:CGRectMake(cx - headR, headY - headR, headR * 2, headR * 2) color:fur];
	}
	switch (a) {
		case EGCow:
			[EGArt fillEllipse:CGRectMake(cx - headR * 0.9, headY - headR * 0.7, headR * 0.6, headR * 0.5) color:EGRGB(50, 45, 50)];
			[EGArt fillEllipse:CGRectMake(cx + headR * 0.45, headY - headR * 0.3, headR * 0.4, headR * 0.45) color:EGRGB(50, 45, 50)];
			break;
		case EGOwl:
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.4 - headR * 0.4, headY - headR * 0.55, headR * 0.8, headR * 0.8) color:EGRGB(250, 240, 220)];
			break;
		case EGPenguin:
			for (int s = -1; s <= 1; s += 2)
				[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.36 - headR * 0.42, headY - headR * 0.6, headR * 0.84, headR * 1.1) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - headR * 0.62, headY - headR * 0.05, headR * 1.24, headR * 0.92) color:belly];
			break;
		case EGHorse:
			for (int i = 0; i < 3; i++)
				[EGArt fillEllipse:CGRectMake(cx - 30 + i * 18, headY - headR - 8, 24, 36) color:EGRGB(115, 70, 40)];
			break;
		case EGWhale:
			[EGArt fillEllipse:CGRectMake(cx - headR * 0.82, headY + headR * 0.12, headR * 1.64, headR * 0.86) color:belly];
			for (int i = -1; i <= 1; i++) // spout
				[EGArt fillEllipse:CGRectMake(cx + i * 16 - 6, 2 + abs(i) * 6, 12, 18) color:EGRGB(150, 210, 255)];
			break;
		case EGElephant: case EGFrog: case EGSeal: case EGBear: case EGMouse:
			break;
		default: break;
	}

	// Eyes (frogs keep theirs up in the bumps).
	if (a == EGFrog) {
		for (int s = -1; s <= 1; s += 2) {
			CGFloat er = headR * 0.25;
			[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.48 - er, headY - headR * 0.72 - er, er * 2, er * 2) color:[UIColor whiteColor]];
		}
		[EGArt drawEyesAt:CGPointMake(cx, headY - headR * 0.7) spacing:headR * 0.96 radius:headR * 0.14];
	} else {
		[EGArt drawEyesAt:CGPointMake(cx, headY - headR * 0.15) spacing:headR * 0.8 radius:headR * 0.13];
	}
	// Cheeks.
	for (int s = -1; s <= 1; s += 2)
		[EGArt fillEllipse:CGRectMake(cx + s * headR * 0.62 - headR * 0.14, headY + headR * 0.15, headR * 0.28, headR * 0.18) color:[UIColor colorWithRed:1 green:0.45 blue:0.55 alpha:0.45]];

	// Muzzle / beak / snout.
	CGFloat my = headY + headR * 0.35;
	switch (a) {
		case EGCat: case EGMouse: {
			[EGRGB(255, 120, 150) setFill];
			if (a == EGCat) {
				UIBezierPath *n = [UIBezierPath bezierPath];
				[n moveToPoint:CGPointMake(cx - 8, my - 10)];
				[n addLineToPoint:CGPointMake(cx + 8, my - 10)];
				[n addLineToPoint:CGPointMake(cx, my)];
				[n closePath];
				[n fill];
			} else {
				[EGArt fillEllipse:CGRectMake(cx - 9, my - 12, 18, 14) color:EGRGB(255, 120, 150)];
			}
			[EGArt drawSmileAt:CGPointMake(cx, my + 2) width:26];
			UIBezierPath *wh = [UIBezierPath bezierPath];
			for (int s = -1; s <= 1; s += 2) for (int k = -1; k <= 1; k++) {
				[wh moveToPoint:CGPointMake(cx + s * 18, my - 2 + k * 6)];
				[wh addLineToPoint:CGPointMake(cx + s * 52, my - 6 + k * 10)];
			}
			wh.lineWidth = 2;
			[EGRGB(90, 60, 40) setStroke];
			[wh stroke];
			break;
		}
		case EGDog:
			[EGArt fillEllipse:CGRectMake(cx - 30, my - 18, 60, 42) color:EGRGB(235, 205, 165)];
			[EGArt fillEllipse:CGRectMake(cx - 12, my - 16, 24, 16) color:EGRGB(40, 30, 30)];
			[EGArt fillEllipse:CGRectMake(cx - 8, my + 10, 16, 18) color:EGRGB(255, 110, 130)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 4) width:30];
			break;
		case EGCow:
			[EGArt fillEllipse:CGRectMake(cx - 40, my - 18, 80, 48) color:EGRGB(255, 190, 200)];
			[EGArt fillEllipse:CGRectMake(cx - 20, my - 6, 10, 12) color:EGRGB(180, 90, 110)];
			[EGArt fillEllipse:CGRectMake(cx + 10, my - 6, 10, 12) color:EGRGB(180, 90, 110)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 14) width:26];
			break;
		case EGPig:
			[EGArt fillEllipse:CGRectMake(cx - 28, my - 20, 56, 38) color:EGRGB(255, 140, 170)];
			[EGArt fillEllipse:CGRectMake(cx - 15, my - 8, 10, 14) color:EGRGB(190, 80, 110)];
			[EGArt fillEllipse:CGRectMake(cx + 5, my - 8, 10, 14) color:EGRGB(190, 80, 110)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 24) width:26];
			break;
		case EGDuck:
			[EGArt fillEllipse:CGRectMake(cx - 36, my - 16, 72, 26) color:EGRGB(255, 140, 30)];
			[EGArt fillEllipse:CGRectMake(cx - 30, my, 60, 20) color:EGRGB(235, 115, 20)];
			[EGArt fillEllipse:CGRectMake(cx - 8, headY - headR - 14, 16, 30) color:fur]; // tuft
			break;
		case EGBear:
			[EGArt fillEllipse:CGRectMake(cx - 30, my - 20, 60, 44) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - 11, my - 16, 22, 14) color:EGRGB(45, 30, 30)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 6) width:24];
			break;
		case EGHorse:
			[EGArt fillEllipse:CGRectMake(cx - 38, my - 22, 76, 56) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - 22, my - 8, 10, 12) color:EGRGB(120, 70, 50)];
			[EGArt fillEllipse:CGRectMake(cx + 12, my - 8, 10, 12) color:EGRGB(120, 70, 50)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 18) width:28];
			break;
		case EGElephant: {
			[EGArt drawSmileAt:CGPointMake(cx - 26, my + 4) width:18];
			UIBezierPath *trunk = [UIBezierPath bezierPath];
			[trunk moveToPoint:CGPointMake(cx, my - 22)];
			[trunk addCurveToPoint:CGPointMake(cx + 30, my + 40) controlPoint1:CGPointMake(cx - 4, my + 22) controlPoint2:CGPointMake(cx + 6, my + 46)];
			[trunk addQuadCurveToPoint:CGPointMake(cx + 36, my + 22) controlPoint:CGPointMake(cx + 44, my + 34)];
			trunk.lineWidth = 22;
			trunk.lineCapStyle = kCGLineCapRound;
			[EGRGB(150, 160, 195) setStroke];
			[trunk stroke];
			break;
		}
		case EGFrog:
			[EGArt drawSmileAt:CGPointMake(cx, my - 8) width:headR * 1.15];
			break;
		case EGPenguin: {
			[EGRGB(255, 165, 40) setFill];
			UIBezierPath *b = [UIBezierPath bezierPath];
			[b moveToPoint:CGPointMake(cx - 14, my - 14)];
			[b addLineToPoint:CGPointMake(cx + 14, my - 14)];
			[b addLineToPoint:CGPointMake(cx, my + 8)];
			[b closePath];
			[b fill];
			break;
		}
		case EGSheep:
			[EGArt fillEllipse:CGRectMake(cx - 9, my - 10, 18, 11) color:EGRGB(200, 110, 120)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 4) width:22];
			break;
		case EGSeal: {
			[EGArt fillEllipse:CGRectMake(cx - 27, my - 14, 28, 24) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - 1, my - 14, 28, 24) color:belly];
			[EGArt fillEllipse:CGRectMake(cx - 11, my - 22, 22, 14) color:EGRGB(40, 35, 45)];
			UIBezierPath *wh = [UIBezierPath bezierPath];
			for (int s = -1; s <= 1; s += 2) for (int k = -1; k <= 1; k++) {
				[wh moveToPoint:CGPointMake(cx + s * 20, my - 2 + k * 5)];
				[wh addLineToPoint:CGPointMake(cx + s * 50, my - 4 + k * 9)];
			}
			wh.lineWidth = 2;
			[EGRGB(70, 70, 90) setStroke];
			[wh stroke];
			[EGArt drawSmileAt:CGPointMake(cx, my + 12) width:20];
			break;
		}
		case EGWhale:
			[EGArt drawSmileAt:CGPointMake(cx, my + 6) width:headR * 1.0];
			break;
		case EGRabbit: {
			[[UIColor whiteColor] setFill];
			UIRectFill(CGRectMake(cx - 9, my + 4, 8, 12));
			UIRectFill(CGRectMake(cx + 1, my + 4, 8, 12));
			[EGArt fillEllipse:CGRectMake(cx - 9, my - 12, 18, 13) color:EGRGB(255, 120, 150)];
			[EGArt drawSmileAt:CGPointMake(cx, my + 2) width:24];
			UIBezierPath *wh = [UIBezierPath bezierPath];
			for (int s = -1; s <= 1; s += 2) for (int k = -1; k <= 1; k++) {
				[wh moveToPoint:CGPointMake(cx + s * 16, my - 4 + k * 5)];
				[wh addLineToPoint:CGPointMake(cx + s * 44, my - 8 + k * 9)];
			}
			wh.lineWidth = 2;
			[EGRGB(120, 100, 90) setStroke];
			[wh stroke];
			break;
		}
		default: { // owl
			[EGRGB(255, 170, 40) setFill];
			UIBezierPath *b = [UIBezierPath bezierPath];
			[b moveToPoint:CGPointMake(cx - 10, my - 16)];
			[b addLineToPoint:CGPointMake(cx + 10, my - 16)];
			[b addLineToPoint:CGPointMake(cx, my + 6)];
			[b closePath];
			[b fill];
			break;
		}
	}
}

static void DrawTree(CGRect r) {
	CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
	[EGRGB(140, 90, 55) setFill];
	[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + w * 0.42, y + h * 0.45, w * 0.16, h * 0.55) cornerRadius:10] fill];
	UIColor *leaf = EGRGB(60, 170, 80), *leafLight = EGRGB(95, 200, 100);
	[EGArt fillEllipse:CGRectMake(x, y + h * 0.18, w * 0.6, h * 0.36) color:leaf];
	[EGArt fillEllipse:CGRectMake(x + w * 0.4, y + h * 0.16, w * 0.6, h * 0.38) color:leaf];
	[EGArt fillEllipse:CGRectMake(x + w * 0.15, y, w * 0.7, h * 0.4) color:leafLight];
	for (int i = 0; i < 5; i++)
		[EGArt fillEllipse:CGRectMake(x + w * (0.15 + 0.15 * i), y + h * (0.12 + 0.07 * (i % 3)), w * 0.1, w * 0.1) color:EGRGB(240, 70, 70)];
}

// A letter in a rounded, child-friendly face, centered on its ink (cap height for capitals;
// x-height, ascender or descender for lowercase).
static void DrawLetter(char c, BOOL lower, CGPoint p, CGFloat pt, UIColor *color) {
	UIFont *f = [UIFont fontWithName:@"ArialRoundedMTBold" size:pt] ?: [UIFont boldSystemFontOfSize:pt];
	char ch = lower ? (char)tolower(c) : c;
	NSString *str = [NSString stringWithFormat:@"%c", ch];
	NSDictionary *attrs = @{ NSFontAttributeName: f, NSForegroundColorAttributeName: color };
	CGSize ts = [str sizeWithAttributes:attrs];
	CGFloat top = f.capHeight, bottom = 0; // ink extent above the baseline
	if (lower) {
		if (strchr("bdfhklt", ch)) top = f.capHeight * 1.02;
		else if (strchr("gjpqy", ch)) { top = f.xHeight; bottom = f.descender * 0.85; }
		else top = f.xHeight;
	}
	CGFloat baseline = p.y + (top + bottom) / 2;
	[str drawAtPoint:CGPointMake(p.x - ts.width / 2, baseline - f.ascender) withAttributes:attrs];
}

static void DrawSign(CGRect r) {
	[EGArt fillEllipse:CGRectOffset(r, 0, 4) color:[UIColor colorWithWhite:0 alpha:0.2]];
	[EGArt fillEllipse:r color:EGRGB(165, 110, 65)];
	[EGArt fillEllipse:CGRectInset(r, r.size.width * 0.08, r.size.width * 0.08) color:EGRGB(255, 249, 228)];
}

static void DrawSled(CGRect r) {
	CGFloat x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
	// Runners with a curl at the front (right).
	UIColor *gold = EGRGB(200, 170, 60);
	UIBezierPath *run = [UIBezierPath bezierPath];
	[run moveToPoint:CGPointMake(x + 20, y + h - 10)];
	[run addLineToPoint:CGPointMake(x + w - 70, y + h - 10)];
	[run addQuadCurveToPoint:CGPointMake(x + w - 20, y + h * 0.35) controlPoint:CGPointMake(x + w, y + h - 6)];
	run.lineWidth = MAX(6, h * 0.07);
	run.lineCapStyle = kCGLineCapRound;
	[gold setStroke];
	[run stroke];
	[gold setFill];
	for (int i = 0; i < 4; i++) UIRectFill(CGRectMake(x + w * 0.09 + i * (w * 0.7) / 3.0, y + h * 0.55, MAX(6, h * 0.06), h * 0.4));
	// Body.
	[EGRGB(220, 60, 70) setFill];
	[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + 10, y + h * 0.2, w - 70, h * 0.42) cornerRadius:h * 0.12] fill];
	[EGRGB(250, 110, 110) setFill];
	[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x + 22, y + h * 0.24, w - 94, h * 0.1) cornerRadius:h * 0.04] fill];
	// Little stars painted along the side.
	[EGRGB(255, 215, 100) setFill];
	for (int i = 0; i < 6; i++) {
		CGPoint c = CGPointMake(x + w * 0.08 + i * (w * 0.75) / 5.0, y + h * 0.48);
		[[EGArt starPathCenter:c outer:h * 0.05 inner:h * 0.022 points:5] fill];
	}
}

@implementation EGLetterArt

+ (SKTexture *)animal:(EGAnimal)a {
	return [EGArt textureNamed:[NSString stringWithFormat:@"animal_%d", a] size:EGAnimalSize draw:^(CGContextRef ctx, CGSize s) {
		// The rabbit is drawn a little smaller so its long ears fit.
		CGRect r = a == EGRabbit ? CGRectMake(s.width * 0.09, 48, s.width * 0.82, s.height - 48) : CGRectMake(0, 10, s.width, s.height - 10);
		DrawAnimal(a, r);
	}];
}

+ (SKTexture *)glyph:(char)c lower:(BOOL)lower {
	NSString *key = [NSString stringWithFormat:@"letters_glyph_%c%d", c, lower];
	return [EGArt textureNamed:key size:CGSizeMake(120, 120) draw:^(CGContextRef ctx, CGSize s) {
		DrawLetter(c, lower, CGPointMake(s.width / 2, s.height / 2), 100, Ink());
	}];
}

+ (SKTexture *)tree {
	return [EGArt textureNamed:@"tree" size:CGSizeMake(250, 430) draw:^(CGContextRef ctx, CGSize s) {
		DrawTree(CGRectMake(0, 0, s.width, s.height));
	}];
}

+ (SKTexture *)bush {
	return [EGArt textureNamed:@"bush" size:CGSizeMake(290, 215) draw:^(CGContextRef ctx, CGSize s) {
		UIColor *dark = EGRGB(45, 150, 70), *light = EGRGB(80, 185, 85);
		[EGArt fillEllipse:CGRectMake(0, 60, 150, 155) color:dark];
		[EGArt fillEllipse:CGRectMake(140, 60, 150, 155) color:dark];
		[EGArt fillEllipse:CGRectMake(55, 15, 180, 180) color:light];
		[EGArt fillEllipse:CGRectMake(10, 130, 270, 85) color:dark];
		for (int i = 0; i < 4; i++) [EGArt fillEllipse:CGRectMake(60 + i * 45, 50 + (i % 2) * 40, 18, 18) color:EGRGB(255, 120, 170)];
	}];
}

+ (SKTexture *)sign {
	return [EGArt textureNamed:@"animals_sign" size:CGSizeMake(150, 154) draw:^(CGContextRef ctx, CGSize s) {
		DrawSign(CGRectMake(3, 0, 144, 144));
	}];
}

+ (SKTexture *)glow {
	return [EGArt textureNamed:@"animals_glow" size:CGSizeMake(240, 240) draw:^(CGContextRef ctx, CGSize s) {
		for (int i = 0; i < 12; i++) {
			CGFloat r = 120 - i * 6;
			[EGArt fillEllipse:CGRectMake(120 - r, 120 - r, r * 2, r * 2) color:[UIColor colorWithRed:1 green:0.93 blue:0.45 alpha:0.09]];
		}
	}];
}

+ (SKTexture *)balloon {
	return [EGArt textureNamed:@"letters_balloon" size:CGSizeMake(150, 230) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *str = [UIBezierPath bezierPath];
		[str moveToPoint:CGPointMake(75, 172)];
		[str addCurveToPoint:CGPointMake(75, 228) controlPoint1:CGPointMake(60, 190) controlPoint2:CGPointMake(92, 208)];
		str.lineWidth = 3;
		[[UIColor colorWithWhite:0.55 alpha:1] setStroke];
		[str stroke];
		UIBezierPath *knot = [UIBezierPath bezierPath];
		[knot moveToPoint:CGPointMake(75, 160)];
		[knot addLineToPoint:CGPointMake(64, 176)];
		[knot addLineToPoint:CGPointMake(86, 176)];
		[knot closePath];
		[[UIColor colorWithWhite:0.85 alpha:1] setFill];
		[knot fill];
		[EGArt fillEllipse:CGRectMake(5, 2, 140, 165) color:[UIColor colorWithWhite:0.86 alpha:1]];
		[EGArt fillEllipse:CGRectMake(12, 4, 126, 152) color:[UIColor whiteColor]];
		[EGArt fillEllipse:CGRectMake(28, 16, 22, 34) color:[UIColor colorWithWhite:1 alpha:1]];
	}];
}

+ (SKTexture *)cookie {
	return [EGArt textureNamed:@"letters_cookie" size:CGSizeMake(150, 150) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(5, 11, 140, 136) color:[UIColor colorWithWhite:0 alpha:0.15]];
		[EGArt fillEllipse:CGRectMake(5, 5, 140, 140) color:EGRGB(215, 150, 70)];
		[EGArt fillEllipse:CGRectMake(14, 14, 122, 122) color:EGRGB(245, 200, 120)];
		for (int i = 0; i < 12; i++) {
			CGFloat a = i * M_PI / 6;
			[EGArt fillEllipse:CGRectMake(75 + cos(a) * 56 - 4, 75 + sin(a) * 56 - 4, 8, 8) color:EGRGB(200, 130, 60)];
		}
		[EGArt fillEllipse:CGRectMake(25, 25, 100, 100) color:EGRGB(255, 240, 210)];
	}];
}

+ (SKTexture *)mitten {
	return [EGArt textureNamed:@"letters_mitten" size:CGSizeMake(150, 190) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillEllipse:CGRectMake(2, 62, 50, 64) color:[UIColor colorWithWhite:0.88 alpha:1]];  // thumb
		[[UIColor whiteColor] setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(22, 8, 116, 150) cornerRadius:56] fill];
		[[UIColor colorWithWhite:0.75 alpha:1] setFill];                                          // cuff
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(18, 146, 124, 40) cornerRadius:12] fill];
		[[UIColor colorWithWhite:0.9 alpha:1] setFill];
		for (int i = 0; i < 6; i++) UIRectFill(CGRectMake(28 + i * 19, 152, 7, 28));
	}];
}

+ (SKTexture *)clothesline {
	return [EGArt textureNamed:@"letters_line" size:CGSizeMake(1024, 120) draw:^(CGContextRef ctx, CGSize s) {
		[EGRGB(150, 100, 60) setFill];
		UIRectFill(CGRectMake(150, 0, 20, s.height));
		UIRectFill(CGRectMake(s.width - 34, 0, 20, s.height));
		UIBezierPath *line = [UIBezierPath bezierPath];
		[line moveToPoint:CGPointMake(160, 24)];
		[line addQuadCurveToPoint:CGPointMake(s.width - 24, 24) controlPoint:CGPointMake(s.width * 0.57, 44)];
		line.lineWidth = 4;
		[[UIColor colorWithWhite:0.4 alpha:1] setStroke];
		[line stroke];
	}];
}

+ (SKTexture *)sled {
	return [EGArt textureNamed:@"letters_sled" size:CGSizeMake(820, 190) draw:^(CGContextRef ctx, CGSize s) {
		DrawSled(CGRectMake(0, 0, s.width, s.height));
	}];
}

+ (SKTexture *)seat {
	return [EGArt textureNamed:@"letters_seat" size:CGSizeMake(130, 130) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, 118, 118) cornerRadius:22];
		[[UIColor colorWithWhite:1 alpha:0.6] setFill];
		[p fill];
		CGFloat dash[] = {14, 10};
		[p setLineDash:dash count:2 phase:0];
		p.lineWidth = 5;
		[EGRGB(150, 190, 235) setStroke];
		[p stroke];
	}];
}

+ (SKTexture *)iceBlock {
	return [EGArt textureNamed:@"letters_ice" size:CGSizeMake(130, 136) draw:^(CGContextRef ctx, CGSize s) {
		CGRect r = CGRectMake(5, 2, 120, 120);
		[[UIColor colorWithWhite:0 alpha:0.15] setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectOffset(r, 0, 10) cornerRadius:22] fill];
		[EGRGB(150, 200, 240) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:22] fill];
		[EGRGB(235, 247, 255) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 8, 8) cornerRadius:16] fill];
		[[UIColor whiteColor] setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(20, 14, 34, 10) cornerRadius:5] fill];
	}];
}

+ (SKTexture *)stump {
	return [EGArt textureNamed:@"letters_stump" size:CGSizeMake(300, 120) draw:^(CGContextRef ctx, CGSize s) {
		[EGRGB(140, 90, 55) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(30, 30, 240, 90) cornerRadius:20] fill];
		[EGArt fillEllipse:CGRectMake(20, 4, 260, 56) color:EGRGB(205, 160, 105)];
		[EGArt fillEllipse:CGRectMake(70, 16, 160, 32) color:EGRGB(225, 185, 130)];
		[EGArt fillEllipse:CGRectMake(120, 26, 60, 12) color:EGRGB(205, 160, 105)];
	}];
}

+ (SKTexture *)meadow {
	return [EGArt backgroundNamed:@"animal_bg" size:CGSizeMake(1024, 768) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(120, 200, 255) bottom:EGRGB(215, 240, 255)];
		[EGArt fillEllipse:CGRectMake(870, 30, 110, 110) color:EGRGB(255, 220, 80)];
		for (int i = 0; i < 3; i++) {
			CGFloat cx = 300 + i * 230, cy = 80 + (i % 2) * 35;
			[EGArt fillEllipse:CGRectMake(cx - 60, cy - 20, 120, 50) color:[UIColor whiteColor]];
			[EGArt fillEllipse:CGRectMake(cx - 30, cy - 45, 70, 60) color:[UIColor whiteColor]];
		}
		[EGArt fillEllipse:CGRectMake(-200, 330, 800, 500) color:EGRGB(140, 215, 110)];
		[EGArt fillEllipse:CGRectMake(450, 360, 900, 500) color:EGRGB(120, 205, 100)];
		[EGRGB(95, 185, 80) setFill];
		UIRectFill(CGRectMake(0, 560, s.width, s.height - 560));
		srand48(4);
		for (int i = 0; i < 30; i++) {
			CGPoint c = CGPointMake(drand48() * s.width, 480 + drand48() * 270);
			UIColor *pc = @[ EGRGB(255, 255, 255), EGRGB(255, 210, 60), EGRGB(255, 130, 180) ][i % 3];
			[pc setFill];
			for (int k = 0; k < 5; k++) {
				CGFloat ang = k * 2 * M_PI / 5;
				[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x + cos(ang) * 6 - 4, c.y + sin(ang) * 6 - 4, 8, 8)] fill];
			}
			[EGArt fillEllipse:CGRectMake(c.x - 3, c.y - 3, 6, 6) color:EGRGB(255, 180, 40)];
		}
	}];
}

+ (SKTexture *)snowfield {
	return [EGArt backgroundNamed:@"letters_snow_bg" size:CGSizeMake(1024, 768) draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(150, 175, 240) bottom:EGRGB(220, 232, 255)];
		[[UIColor colorWithWhite:1 alpha:0.8] setFill];
		srand48(9);
		for (int i = 0; i < 26; i++) {
			CGPoint c = CGPointMake(drand48() * s.width, 20 + drand48() * 260);
			CGFloat r = 3 + drand48() * 4;
			[[EGArt starPathCenter:c outer:r inner:r * 0.4 points:4] fill];
		}
		[EGArt drawCastle:ctx base:CGPointMake(800, 360) scale:0.9 color:EGRGB(225, 222, 255)];
		// Snowy pines on the far hill.
		for (int i = 0; i < 6; i++) {
			CGFloat x = 60 + i * 105 + (i % 2) * 30, base = 370 + (i % 3) * 8, hgt = 120 + (i % 3) * 25;
			if (x > 620) x += 260; // leave room for the castle
			[EGRGB(70, 140, 120) setFill];
			UIBezierPath *t = [UIBezierPath bezierPath];
			[t moveToPoint:CGPointMake(x, base - hgt)];
			[t addLineToPoint:CGPointMake(x - hgt * 0.32, base)];
			[t addLineToPoint:CGPointMake(x + hgt * 0.32, base)];
			[t closePath];
			[t fill];
			[[UIColor whiteColor] setFill];
			UIBezierPath *cap = [UIBezierPath bezierPath];
			[cap moveToPoint:CGPointMake(x, base - hgt)];
			[cap addLineToPoint:CGPointMake(x - hgt * 0.12, base - hgt * 0.62)];
			[cap addLineToPoint:CGPointMake(x + hgt * 0.12, base - hgt * 0.62)];
			[cap closePath];
			[cap fill];
		}
		[EGArt fillEllipse:CGRectMake(-250, 330, 900, 420) color:EGRGB(240, 245, 255)];
		[EGArt fillEllipse:CGRectMake(400, 350, 900, 400) color:EGRGB(228, 238, 255)];
		[[UIColor whiteColor] setFill];
		UIRectFill(CGRectMake(0, 520, s.width, s.height - 520));
		for (int i = 0; i < 18; i++)
			[EGArt fillEllipse:CGRectMake(drand48() * s.width, 560 + drand48() * 200, 40 + drand48() * 60, 10) color:EGRGB(225, 235, 250)];
	}];
}

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_letters" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(150, 205, 255) bottom:EGRGB(225, 240, 255)];
		[EGArt fillEllipse:CGRectMake(-60, s.height - 80, s.width + 120, 200) color:[UIColor whiteColor]];
		// Her name on ice blocks, riding a little sled, with the elephant (E, like Ember).
		DrawSled(CGRectMake(14, 150, 340, 78));
		const char *name = "EMBER";
		NSArray *tints = @[ EGRGB(255, 225, 120), EGRGB(255, 200, 220), EGRGB(200, 235, 255), EGRGB(255, 225, 120), EGRGB(210, 245, 200) ];
		for (int i = 0; i < 5; i++) {
			CGRect r = CGRectMake(26 + i * 60, 104 - (i % 2) * 8, 54, 54);
			[[UIColor colorWithWhite:0 alpha:0.15] setFill];
			[[UIBezierPath bezierPathWithRoundedRect:CGRectOffset(r, 0, 4) cornerRadius:12] fill];
			[tints[i] setFill];
			[[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:12] fill];
			DrawLetter(name[i], NO, CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r)), 42, Ink());
		}
		DrawAnimal(EGElephant, CGRectMake(318, 70, 100, 150));
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

@end

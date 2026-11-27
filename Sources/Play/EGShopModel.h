// Ember's Shop: the plain-C model. No UIKit and no SpriteKit in here, so tools/test_shop.sh can
// compile it on the host and check every order the game can build.
//
// What it holds:
//   goods       21 products on the shelves (14 kinds; apples, cupcakes and watermelons come in
//               sizes, apples and cupcakes in two colours)
//   wants       a description a customer can ask for ("a green apple", "something to drink")
//   orders      what one customer asks for, built from a skill level (count, find or money)
//   rules       what happens when she puts a product on the counter (right, wrong, too many)
//   clips       the voice lines that say an order, a correction or a price
//
// Three skills, each an EGSkill in the game. A customer exercises one of them. The tables
// below say which rung (variant) unlocks at which level; see docs/design/shop.md.
#ifndef EG_SHOP_MODEL_H
#define EG_SHOP_MODEL_H

#include <math.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>

#ifndef EG_SHOP_RAND
#include <stdint.h>
#include <stdlib.h>
#define EG_SHOP_RAND(n) ((int)arc4random_uniform((uint32_t)(n)))
#endif

enum { EGFocusCount, EGFocusFind, EGFocusMoney, kShopFocuses };

enum {
	EGItemApple, EGItemPear, EGItemBanana, EGItemOrange, EGItemStrawberry, EGItemWatermelon,
	EGItemCarrot, EGItemBroccoli, EGItemTomato, EGItemBread, EGItemCupcake, EGItemCookie,
	EGItemMilk, EGItemJuice, kShopItems
};
enum { EGColRed, EGColGreen, EGColYellow, EGColOrange, EGColPink, EGColBlue, EGColBrown, EGColWhite, kShopColours };
#define kShopAskColours 6   // red .. blue can be asked for
enum { EGSizeSmall, EGSizeBig, EGSizeNone };
enum { EGCatFruit, EGCatVeg, EGCatDrink, EGCatTreat, EGCatOther, kShopCats };
#define kShopAskCats 4      // fruit, vegetable, drink, treat can be asked for

#define kShopProducts 21
#define kShopCounterSlots 12            // two rows of six
#define kShopMaxClips 20

// What she can ask for is described by up to four attributes; -1 means "any".
typedef struct { signed char item, colour, size, cat; } EGWant;
typedef struct { signed char item, colour, size; } EGProduct;

static inline EGWant EGShopWantNone(void) { EGWant w = { -1, -1, -1, -1 }; return w; }

typedef struct { const char *key; int cat; int price; } EGItemInfo;

static inline const EGItemInfo *EGShopItem(int i) {
	static const EGItemInfo items[kShopItems] = {
		{ "apple", EGCatFruit, 1 }, { "pear", EGCatFruit, 1 }, { "banana", EGCatFruit, 1 },
		{ "orange", EGCatFruit, 1 }, { "strawberry", EGCatFruit, 2 }, { "watermelon", EGCatFruit, 3 },
		{ "carrot", EGCatVeg, 1 }, { "broccoli", EGCatVeg, 2 }, { "tomato", EGCatVeg, 1 },
		{ "bread", EGCatOther, 2 }, { "cupcake", EGCatTreat, 2 }, { "cookie", EGCatTreat, 1 },
		{ "milk", EGCatDrink, 3 }, { "juice", EGCatDrink, 2 },
	};
	return &items[i];
}

static inline const char *EGShopColourKey(int c) {
	static const char *k[kShopColours] = { "red", "green", "yellow", "orange", "pink", "blue", "brown", "white" };
	return k[c];
}
static inline const char *EGShopSizeKey(int s) { return s == EGSizeBig ? "big" : "small"; }
static inline const char *EGShopCatKey(int c) {
	static const char *k[kShopCats] = { "fruit", "vegetable", "drink", "treat", "other" };
	return k[c];
}

// Shelf order: three rows of seven, left to right (row one is the top shelf).
static inline EGProduct EGShopProduct(int p) {
	static const EGProduct t[kShopProducts] = {
		{ EGItemApple, EGColRed, EGSizeBig }, { EGItemApple, EGColRed, EGSizeSmall },
		{ EGItemApple, EGColGreen, EGSizeBig }, { EGItemApple, EGColGreen, EGSizeSmall },
		{ EGItemPear, EGColGreen, EGSizeNone }, { EGItemBanana, EGColYellow, EGSizeNone },
		{ EGItemOrange, EGColOrange, EGSizeNone },
		{ EGItemStrawberry, EGColRed, EGSizeNone }, { EGItemWatermelon, EGColGreen, EGSizeBig },
		{ EGItemWatermelon, EGColGreen, EGSizeSmall }, { EGItemCarrot, EGColOrange, EGSizeNone },
		{ EGItemBroccoli, EGColGreen, EGSizeNone }, { EGItemTomato, EGColRed, EGSizeNone },
		{ EGItemBread, EGColBrown, EGSizeNone },
		{ EGItemCupcake, EGColPink, EGSizeBig }, { EGItemCupcake, EGColPink, EGSizeSmall },
		{ EGItemCupcake, EGColBlue, EGSizeBig }, { EGItemCupcake, EGColBlue, EGSizeSmall },
		{ EGItemCookie, EGColBrown, EGSizeNone }, { EGItemMilk, EGColWhite, EGSizeNone },
		{ EGItemJuice, EGColOrange, EGSizeNone },
	};
	return t[p];
}

static inline int EGShopCatOf(int p) { return EGShopItem(EGShopProduct(p).item)->cat; }
static inline int EGShopPriceOf(int p) { return EGShopItem(EGShopProduct(p).item)->price; }

static inline int EGShopAccepts(EGWant w, int p) {
	EGProduct q = EGShopProduct(p);
	if (w.item >= 0 && q.item != w.item) return 0;
	if (w.colour >= 0 && q.colour != w.colour) return 0;
	if (w.size >= 0 && q.size != w.size) return 0;
	if (w.cat >= 0 && EGShopCatOf(p) != w.cat) return 0;
	return 1;
}

static inline int EGShopAcceptCount(EGWant w) {
	int n = 0;
	for (int p = 0; p < kShopProducts; p++) n += EGShopAccepts(w, p);
	return n;
}

// The product a bubble draws for an item (the big one, in its first colour).
static inline int EGShopRep(int item) {
	for (int p = 0; p < kShopProducts; p++)
		if (EGShopProduct(p).item == item && EGShopProduct(p).size != EGSizeSmall) return p;
	return 0;
}

static inline int EGShopExact(int item, int colour, int size) {
	for (int p = 0; p < kShopProducts; p++) {
		EGProduct q = EGShopProduct(p);
		if (q.item == item && q.colour == colour && q.size == size) return p;
	}
	return -1;
}

// Why a product is wrong for a want, in the order the voice mentions it.
enum { EGWhyOK, EGWhyItem, EGWhyCat, EGWhyColour, EGWhySize };
static inline int EGShopWhy(EGWant w, int p) {
	EGProduct q = EGShopProduct(p);
	if (w.item >= 0 && q.item != w.item) return EGWhyItem;
	if (w.cat >= 0 && EGShopCatOf(p) != w.cat) return EGWhyCat;
	if (w.colour >= 0 && q.colour != w.colour) return EGWhyColour;
	if (w.size >= 0 && q.size != w.size) return EGWhySize;
	return EGWhyOK;
}

// ---------------------------------------------------------------------------------------------
// Skills and rungs

typedef struct { const char *key; float at; int demo; } EGShopVariant;

static inline const EGShopVariant *EGShopVariants(int focus, int *n) {
	static const EGShopVariant count[] = {
		{ "count.pics", 1.0, 1 },     // 1-3 of one kind, as that many pictures
		{ "count.dots", 2.0, 1 },     // one picture and dots, up to 6
		{ "count.two", 3.0, 1 },      // two kinds in one order
		{ "count.numeral", 4.0, 1 },  // a numeral instead of dots, up to 10
		{ "count.big", 5.0, 0 },      // past ten
		{ "count.more", 5.8, 1 },     // "one more, please!"
		{ "count.mixed", 6.5, 0 },    // two kinds with numerals
	};
	static const EGShopVariant find[] = {
		{ "find.name", 1.0, 1 },       // "a banana", shown as a picture
		{ "find.colour", 1.8, 1 },     // "a green apple"
		{ "find.anycolour", 2.6, 1 },  // "something yellow"
		{ "find.size", 3.4, 1 },       // "a big watermelon"
		{ "find.category", 4.2, 1 },   // "something to drink"
		{ "find.combo", 5.0, 1 },      // "a big red apple"
		{ "find.two", 5.8, 0 },        // "a green apple and something to drink"
	};
	static const EGShopVariant money[] = {
		{ "money.one", 1.0, 1 },       // one coin
		{ "money.two", 1.7, 0 },       // two coins, exactly the coins on the counter
		{ "money.three", 2.4, 0 },     // three coins
		{ "money.pile", 3.1, 1 },      // count the price out of a pile of five
		{ "money.total", 4.0, 1 },     // two items, counted on
		{ "money.numerals", 5.0, 0 },  // two items, numerals only
	};
	switch (focus) {
		case EGFocusCount: *n = sizeof count / sizeof count[0]; return count;
		case EGFocusFind: *n = sizeof find / sizeof find[0]; return find;
		default: *n = sizeof money / sizeof money[0]; return money;
	}
}

static inline const char *EGShopSkillKey(int focus) {
	static const char *k[kShopFocuses] = { "shop.count", "shop.find", "shop.money" };
	return k[focus];
}
static inline float EGShopSkillMax(int focus) { return focus == EGFocusMoney ? 6 : 7; }

// 0 at or below lo, 1 at or above hi, linear between.
static inline float EGShopRamp(float x, float lo, float hi) {
	return x <= lo ? 0 : x >= hi ? 1 : (x - lo) / (hi - lo);
}

static inline int EGShopRnd(int n) { return n <= 1 ? 0 : EG_SHOP_RAND(n); }

// lo..hi by t, with the fraction decided by a coin so the average follows t smoothly.
static inline int EGShopSpan(float lo, float hi, float t) {
	float x = lo + (hi - lo) * t;
	int f = (int)floorf(x);
	if (EGShopRnd(1000) < (int)((x - f) * 1000)) f++;
	return f;
}

// The newest unlocked rung comes up most (more so as she settles into it); otherwise one of the
// two before it, so older rungs stay in the mix.
static inline int EGShopPickVariant(int focus, float L) {
	int n;
	const EGShopVariant *t = EGShopVariants(focus, &n);
	int newest = 0;
	for (int i = 0; i < n; i++) if (t[i].at <= L + 1e-6f) newest = i;
	if (newest == 0) return 0;
	float pNew = 0.45f + 0.35f * EGShopRamp(L, t[newest].at, t[newest].at + 1);
	if (EGShopRnd(1000) < (int)(pNew * 1000)) return newest;
	return newest - 1 - EGShopRnd(newest < 2 ? 1 : 2);
}

// ---------------------------------------------------------------------------------------------
// Orders

// How a bubble pictures one line of an order.
enum {
	EGShowPics,       // one picture per item
	EGShowDots,       // one picture, then a dot per item
	EGShowNumeral,    // one picture, then the number
	EGShowPicture,    // one picture, the thing itself
	EGShowSilhouette, // a grey outline (big or small) and a swatch of the colour
	EGShowSwatch,     // just a swatch of the colour
	EGShowMystery,    // a question mark: she has to listen
};

typedef struct {
	EGWant want;
	int count, have;
	int show;
	int pic;        // product the bubble draws
	int price;      // per item, coins; 0 when the order has no price tags
} EGLine;

typedef struct {
	int focus, variant;
	int lines;
	EGLine line[2];
	int more;       // one extra is asked for once the first batch is done
	int moreAsked;
	int priced;     // price tags are shown (money orders)
	int tagDots;    // tags show coins as well as the numeral
	int total;      // coins due
	int pile;       // coins the customer puts on the counter
} EGOrder;

static inline void EGShopSet(EGLine *l, EGWant w, int count, int show, int pic) {
	l->want = w;
	l->count = count;
	l->have = 0;
	l->show = show;
	l->pic = pic;
	l->price = 0;
}

static inline EGWant EGShopWantItem(int item) { EGWant w = EGShopWantNone(); w.item = item; return w; }

static inline int EGShopTotalCount(const EGOrder *o) {
	int n = 0;
	for (int i = 0; i < o->lines; i++) n += o->line[i].count;
	return n;
}

static inline int EGShopComplete(const EGOrder *o) {
	for (int i = 0; i < o->lines; i++) if (o->line[i].have < o->line[i].count) return 0;
	return 1;
}

static inline int EGShopOverlap(EGWant a, EGWant b) {
	for (int p = 0; p < kShopProducts; p++) if (EGShopAccepts(a, p) && EGShopAccepts(b, p)) return 1;
	return 0;
}

// A find want for one rung of the find skill.
static inline void EGShopFindLine(EGLine *l, int variant, float P) {
	EGWant w = EGShopWantNone();
	int show = EGShowPicture, pic = 0, nv;
	// Support fades: a full picture while the rung is new, then an outline and a swatch.
	float at = EGShopVariants(EGFocusFind, &nv)[variant].at;
	int fade = EGShopRnd(1000) < (int)(EGShopRamp(P, at + 0.8f, at + 2.2f) * 1000);
	switch (variant) {
		case 0:
			w.item = EGShopRnd(kShopItems);
			pic = EGShopRep(w.item);
			break;
		case 1: {
			static const int items[2] = { EGItemApple, EGItemCupcake };
			static const int cols[2][2] = { { EGColRed, EGColGreen }, { EGColPink, EGColBlue } };
			int k = EGShopRnd(2);
			w.item = items[k];
			w.colour = cols[k][EGShopRnd(2)];
			pic = EGShopExact(w.item, w.colour, EGSizeBig);
			if (fade) show = EGShowSilhouette;
			break;
		}
		case 2:
			w.colour = EGShopRnd(kShopAskColours);
			show = EGShowSwatch;
			for (int p = 0; p < kShopProducts; p++) if (EGShopAccepts(w, p)) { pic = p; break; }
			break;
		case 3: {
			static const int items[3] = { EGItemApple, EGItemWatermelon, EGItemCupcake };
			w.item = items[EGShopRnd(3)];
			w.size = EGShopRnd(2) ? EGSizeBig : EGSizeSmall;
			pic = EGShopRep(w.item);
			show = fade ? EGShowSilhouette : EGShowPicture; // either way drawn big or small
			break;
		}
		case 4:
			w.cat = EGShopRnd(kShopAskCats);
			show = EGShowMystery;
			for (int p = 0; p < kShopProducts; p++) if (EGShopAccepts(w, p)) { pic = p; break; }
			break;
		default: {
			static const int items[2] = { EGItemApple, EGItemCupcake };
			static const int cols[2][2] = { { EGColRed, EGColGreen }, { EGColPink, EGColBlue } };
			int k = EGShopRnd(2);
			w.item = items[k];
			w.colour = cols[k][EGShopRnd(2)];
			w.size = EGShopRnd(2) ? EGSizeBig : EGSizeSmall;
			pic = EGShopExact(w.item, w.colour, w.size);
			show = fade ? EGShowSilhouette : EGShowPicture;
			break;
		}
	}
	EGShopSet(l, w, 1, show, pic);
}

static inline void EGShopMakeOrder(EGOrder *o, int focus, int variant, float P) {
	memset(o, 0, sizeof *o);
	o->focus = focus;
	o->variant = variant;
	o->lines = 1;
	o->total = 1;
	o->pile = 1;
	if (focus == EGFocusCount) {
		int item = EGShopRnd(kShopItems), other = (item + 1 + EGShopRnd(kShopItems - 1)) % kShopItems;
		switch (variant) {
			case 0: EGShopSet(&o->line[0], EGShopWantItem(item), 1 + EGShopRnd(EGShopSpan(2, 3, EGShopRamp(P, 1, 2.2f))), EGShowPics, EGShopRep(item)); break;
			case 1: {
				int hi = EGShopSpan(4, 6, EGShopRamp(P, 2, 3));
				EGShopSet(&o->line[0], EGShopWantItem(item), 2 + EGShopRnd(hi - 1), EGShowDots, EGShopRep(item));
				break;
			}
			case 2: {
				int hi = EGShopSpan(3, 4, EGShopRamp(P, 3, 4));
				o->lines = 2;
				EGShopSet(&o->line[0], EGShopWantItem(item), 1 + EGShopRnd(hi), EGShowDots, EGShopRep(item));
				EGShopSet(&o->line[1], EGShopWantItem(other), 1 + EGShopRnd(hi), EGShowDots, EGShopRep(other));
				break;
			}
			case 3: {
				int hi = EGShopSpan(6, 10, EGShopRamp(P, 4, 5));
				EGShopSet(&o->line[0], EGShopWantItem(item), 3 + EGShopRnd(hi - 2), EGShowNumeral, EGShopRep(item));
				break;
			}
			case 4: {
				int hi = EGShopSpan(10, 12, EGShopRamp(P, 5, 6));
				EGShopSet(&o->line[0], EGShopWantItem(item), 8 + EGShopRnd(hi - 7), EGShowNumeral, EGShopRep(item));
				break;
			}
			case 5: {
				int hi = EGShopSpan(4, 8, EGShopRamp(P, 5.8f, 6.8f));
				int n = 2 + EGShopRnd(hi - 1);
				EGShopSet(&o->line[0], EGShopWantItem(item), n, (n <= 6 && P < 6.3f) ? EGShowDots : EGShowNumeral, EGShopRep(item));
				o->more = 1;
				break;
			}
			default: {
				int hi = EGShopSpan(4, 6, EGShopRamp(P, 6.5f, 7));
				o->lines = 2;
				EGShopSet(&o->line[0], EGShopWantItem(item), 2 + EGShopRnd(hi - 1), EGShowNumeral, EGShopRep(item));
				EGShopSet(&o->line[1], EGShopWantItem(other), 2 + EGShopRnd(hi - 1), EGShowNumeral, EGShopRep(other));
				break;
			}
		}
	} else if (focus == EGFocusFind) {
		if (variant < 6) {
			EGShopFindLine(&o->line[0], variant, P);
		} else {
			// Two descriptions that cannot be answered by the same thing.
			o->lines = 2;
			for (int tries = 0; tries < 40; tries++) {
				EGShopFindLine(&o->line[0], EGShopRnd(5), P);
				EGShopFindLine(&o->line[1], EGShopRnd(5), P);
				if (!EGShopOverlap(o->line[0].want, o->line[1].want)) break;
			}
		}
	} else {
		// Money: one or two items, each with a price of 1 to 3 coins.
		int items[2] = { 0, 0 };
		int n = variant >= 4 ? 2 : 1;
		int prices[2] = { 1, 1 };
		if (n == 1) {
			prices[0] = variant == 0 ? 1 : variant == 1 ? 2 : variant == 2 ? 3 : 1 + EGShopRnd(3);
		} else {
			int maxTotal = variant == 4 ? EGShopSpan(4, 5, EGShopRamp(P, 4, 5)) : 6;
			do {
				prices[0] = 1 + EGShopRnd(3);
				prices[1] = 1 + EGShopRnd(3);
			} while (prices[0] + prices[1] > maxTotal || prices[0] + prices[1] < 3);
		}
		for (int i = 0; i < n; i++) {
			int cand[kShopItems], nc = 0;
			for (int k = 0; k < kShopItems; k++)
				if (EGShopItem(k)->price == prices[i] && (i == 0 || k != items[0])) cand[nc++] = k;
			items[i] = cand[EGShopRnd(nc)];
		}
		o->lines = n;
		o->priced = 1;
		o->tagDots = variant < 5;
		o->total = 0;
		for (int i = 0; i < n; i++) {
			EGShopSet(&o->line[i], EGShopWantItem(items[i]), 1, EGShowPicture, EGShopRep(items[i]));
			o->line[i].price = EGShopItem(items[i])->price;
			o->total += o->line[i].price;
		}
		// Up to variant 2 the customer puts down exactly the coins due; after that, a bigger pile.
		int spare = o->total + 1 + EGShopRnd(2);
		o->pile = variant <= 2 ? o->total : n == 1 ? 5 : spare > 6 ? 6 : spare;
	}
}

// ---------------------------------------------------------------------------------------------
// Putting a product on the counter

enum { EGAddOK, EGAddWrong, EGAddTooMany };
typedef struct { int result, line, why; } EGAdd;

static inline EGAdd EGShopAdd(EGOrder *o, int p) {
	EGAdd r = { EGAddWrong, 0, EGWhyItem };
	for (int i = 0; i < o->lines; i++) {
		if (o->line[i].have < o->line[i].count && EGShopAccepts(o->line[i].want, p)) {
			o->line[i].have++;
			r.result = EGAddOK;
			r.line = i;
			r.why = EGWhyOK;
			return r;
		}
	}
	for (int i = 0; i < o->lines; i++) {
		if (EGShopAccepts(o->line[i].want, p)) {
			r.result = EGAddTooMany;
			r.line = i;
			r.why = EGWhyOK;
			return r;
		}
	}
	// Wrong: teach against the open line she was closest to (a colour slip beats a whole new thing).
	int best = -1, bestWhy = 99;
	for (int i = 0; i < o->lines; i++) {
		if (o->line[i].have >= o->line[i].count) continue;
		int why = EGShopWhy(o->line[i].want, p);
		int rank = why == EGWhyItem ? 3 : why == EGWhyCat ? 2 : 1;
		if (rank < bestWhy) { bestWhy = rank; best = i; r.why = why; }
	}
	r.line = best < 0 ? 0 : best;
	if (best < 0) r.why = EGShopWhy(o->line[0].want, p);
	return r;
}

// Takes a product back off the counter; returns the line it counted for, or -1.
static inline int EGShopRemove(EGOrder *o, int p) {
	for (int i = o->lines - 1; i >= 0; i--) {
		if (o->line[i].have > 0 && EGShopAccepts(o->line[i].want, p)) {
			o->line[i].have--;
			return i;
		}
	}
	return -1;
}

// "One more, please!" asks for one extra of the first kind.
static inline void EGShopAskMore(EGOrder *o) {
	o->moreAsked = 1;
	o->line[0].count++;
	if (o->line[0].show == EGShowPics) o->line[0].show = EGShowDots;
}

// A product to fetch for a line that still needs something (for hints and for the demo hand).
static inline int EGShopFetchFor(const EGOrder *o, int line) {
	const EGLine *l = &o->line[line];
	if (EGShopAccepts(l->want, l->pic)) return l->pic;
	for (int p = 0; p < kShopProducts; p++) if (EGShopAccepts(l->want, p)) return p;
	return 0;
}

// ---------------------------------------------------------------------------------------------
// Voice clips. A clip is "shop_<base>" for the helper's own voice, "shop_hi_<base>" or
// "shop_lo_<base>" for a customer with a high or low voice (tools/gen_shop_lines.py writes them).

enum { EGVoiceHelper, EGVoiceHigh, EGVoiceLow };

typedef struct { char c[kShopMaxClips][44]; int n; } EGClips;

static inline void EGClipsAdd(EGClips *cl, int voice, const char *fmt, ...) {
	if (cl->n >= kShopMaxClips) return;
	char base[32];
	va_list ap;
	va_start(ap, fmt);
	vsnprintf(base, sizeof base, fmt, ap);
	va_end(ap);
	snprintf(cl->c[cl->n++], 44, "shop_%s%s", voice == EGVoiceHigh ? "hi_" : voice == EGVoiceLow ? "lo_" : "", base);
}

// "a banana", "a green apple", "a big red apple", "something red", "something to drink".
static inline void EGShopSayWant(EGWant w, int voice, EGClips *cl) {
	if (w.item >= 0) {
		const char *item = EGShopItem(w.item)->key;
		if (w.colour < 0 && w.size < 0) { EGClipsAdd(cl, voice, "s_%s", item); return; }
		if (w.size >= 0) {
			EGClipsAdd(cl, voice, "a_%s", EGShopSizeKey(w.size));
			if (w.colour >= 0) EGClipsAdd(cl, voice, "%s", EGShopColourKey(w.colour));
		} else {
			EGClipsAdd(cl, voice, "a_%s", EGShopColourKey(w.colour));
		}
		EGClipsAdd(cl, voice, "name_%s", item);
	} else if (w.colour >= 0) {
		EGClipsAdd(cl, voice, "something_%s", EGShopColourKey(w.colour));
	} else {
		static const char *cat[kShopAskCats] = { "a_fruit", "a_vegetable", "something_to_drink", "a_treat" };
		EGClipsAdd(cl, voice, "%s", cat[w.cat < kShopAskCats ? w.cat : 0]);
	}
}

static inline void EGShopSayLine(const EGLine *l, int voice, EGClips *cl) {
	if (l->count >= 2) {
		EGClipsAdd(cl, voice, "n%d", l->count);
		EGClipsAdd(cl, voice, "p_%s", EGShopItem(l->want.item)->key);
	} else {
		EGShopSayWant(l->want, voice, cl);
	}
}

// "Can I have three apples, please?"
static inline void EGShopAsk(const EGOrder *o, int voice, EGClips *cl) {
	EGClipsAdd(cl, voice, "can_i_have");
	for (int i = 0; i < o->lines; i++) {
		if (i) EGClipsAdd(cl, voice, "and");
		EGShopSayLine(&o->line[i], voice, cl);
	}
	EGClipsAdd(cl, voice, "please");
}

// "That's a pear! I'd like an apple, please."
static inline void EGShopWrong(EGWant w, int p, int why, int voice, EGClips *cl) {
	EGProduct q = EGShopProduct(p);
	const char *item = EGShopItem(q.item)->key;
	EGClipsAdd(cl, voice, "thats");
	if (why == EGWhyColour && w.item >= 0) {
		EGClipsAdd(cl, voice, "a_%s", EGShopColourKey(q.colour));
		EGClipsAdd(cl, voice, "name_%s", item);
	} else if (why == EGWhySize) {
		EGClipsAdd(cl, voice, "a_%s", EGShopSizeKey(q.size));
		EGClipsAdd(cl, voice, "name_%s", item);
	} else {
		EGClipsAdd(cl, voice, "s_%s", item);
	}
	EGClipsAdd(cl, voice, "id_like");
	EGShopSayWant(w, voice, cl);
	EGClipsAdd(cl, voice, "please");
}

// "Oops, that's four! I only need three."
static inline void EGShopTooMany(int have, int need, int voice, EGClips *cl) {
	EGClipsAdd(cl, voice, "oops_thats");
	EGClipsAdd(cl, voice, "n%d", have);
	EGClipsAdd(cl, voice, "i_only_need");
	EGClipsAdd(cl, voice, "n%d", need);
}

// The helper names what she fetched: "Banana!", "Green apple!", "Milk! A drink!".
static inline void EGShopNarrate(EGWant w, int p, EGClips *cl) {
	EGProduct q = EGShopProduct(p);
	if (w.size >= 0) EGClipsAdd(cl, EGVoiceHelper, "%s", EGShopSizeKey(q.size));
	if (w.colour >= 0) EGClipsAdd(cl, EGVoiceHelper, "%s", EGShopColourKey(q.colour));
	EGClipsAdd(cl, EGVoiceHelper, "name_%s", EGShopItem(q.item)->key);
	if (w.item < 0 && w.colour < 0 && w.cat >= 0) EGClipsAdd(cl, EGVoiceHelper, "cat_%s", EGShopCatKey(EGShopCatOf(p)));
}

// "Two coins, please!" (the shopkeeper says it: one clip per price, 1 to 6)
static inline void EGShopSayPrice(int coins, EGClips *cl) {
	EGClipsAdd(cl, EGVoiceHelper, "price_%d", coins);
}

#endif

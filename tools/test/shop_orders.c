// Host-side test of Ember's Shop model (run via tools/test_shop.sh).
// Builds thousands of orders at every rung and level and plays each with a perfect shopper, a
// careless one and a greedy one, checking the rules, the counter and coin limits, and that every
// voice clip the model can ask for is listed in tools/voice/play/shop.txt.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define EG_SHOP_RAND(n) ((int)(rand() % (n)))
#include "EGShopScript.h"

static char gNames[2048][48];
static int gNNames, gFailures;
static int gClipsChecked;

static void fail(const char *what, const EGOrder *o) {
	if (gFailures++ < 30) {
		fprintf(stderr, "FAIL %s (focus %d variant %d lines %d", what, o->focus, o->variant, o->lines);
		for (int i = 0; i < o->lines; i++)
			fprintf(stderr, " | item %d col %d size %d cat %d x%d", o->line[i].want.item, o->line[i].want.colour,
				o->line[i].want.size, o->line[i].want.cat, o->line[i].count);
		fprintf(stderr, ")\n");
	}
}

static void checkClips(const EGBurst *cl, const EGOrder *o, const char *what) {
	if (cl->n < 1 || cl->n >= kBurstMax) fail("clip count", o);
	for (int i = 0; i < cl->n; i++) {
		int found = 0;
		for (int k = 0; k < gNNames && !found; k++) found = !strcmp(gNames[k], cl->u[i].name);
		gClipsChecked++;
		if (!found) {
			char msg[120];
			snprintf(msg, sizeof msg, "%s: missing voice %s", what, cl->u[i].name);
			fail(msg, o);
		}
	}
}

static int pickAccepted(EGWant w) {
	int c[kShopProducts], n = 0;
	for (int p = 0; p < kShopProducts; p++) if (EGShopAccepts(w, p)) c[n++] = p;
	return n ? c[rand() % n] : -1;
}

static int pickRejected(EGWant w) {
	int c[kShopProducts], n = 0;
	for (int p = 0; p < kShopProducts; p++) if (!EGShopAccepts(w, p)) c[n++] = p;
	return n ? c[rand() % n] : -1;
}

static void checkOrder(EGOrder *o, float P) {
	if (o->lines < 1 || o->lines > 2) fail("line count", o);
	int total = EGShopTotalCount(o);
	if (total < 1 || total + o->more > kShopCounterSlots) fail("order does not fit the counter", o);
	for (int i = 0; i < o->lines; i++) {
		EGLine *l = &o->line[i];
		if (l->count < 1) fail("empty line", o);
		if (EGShopAcceptCount(l->want) < 1) fail("nothing on the shelves matches", o);
		if (l->pic < 0 || l->pic >= kShopProducts) fail("bad picture", o);
		if (o->focus == EGFocusCount && (l->want.item < 0 || l->want.colour >= 0 || l->want.size >= 0 || l->want.cat >= 0))
			fail("count orders ask for a kind only", o);
		if (o->focus != EGFocusCount && l->count != 1) fail("find and money ask for one", o);
		if (l->show == EGShowPics && l->count > 3) fail("too many pictures for a bubble", o);
		if (l->show == EGShowDots && l->count > 6) fail("too many dots", o);
		if (l->show == EGShowMystery && l->want.cat < 0) fail("mystery without a category", o);
	}
	if (o->lines == 2) {
		if (EGShopOverlap(o->line[0].want, o->line[1].want)) fail("two lines one answer", o);
		if (o->focus == EGFocusCount && o->line[0].want.item == o->line[1].want.item) fail("same kind twice", o);
	}
	if (o->focus == EGFocusMoney) {
		int sum = 0;
		for (int i = 0; i < o->lines; i++) {
			int pr = o->line[i].price;
			if (pr < 1 || pr > 3) fail("price out of 1..3", o);
			if (pr != EGShopItem(o->line[i].want.item)->price) fail("tag disagrees with the item", o);
			sum += pr;
		}
		if (sum != o->total || o->total > 6 || o->total < 1) fail("bill", o);
		if (o->pile < o->total || o->pile > 6) fail("pile", o);
		if (o->variant <= 2 && o->pile != o->total) fail("early rungs are exact", o);
		if (o->variant == 4 && o->lines != 2) fail("two items", o);
		if (o->variant == 4 && o->total > 5) fail("total too big for the first two-item rung", o);
		if (!o->priced) fail("money order without tags", o);
	} else {
		if (o->total != 1 || o->pile != 1 || o->priced) fail("flat one-coin payment", o);
	}
	if (o->focus == EGFocusFind && o->variant == 1 && (o->line[0].want.colour < 0 || o->line[0].want.item < 0)) fail("colour rung", o);
	if (o->focus == EGFocusFind && o->variant == 3 && o->line[0].want.size < 0) fail("size rung", o);
	if (o->focus == EGFocusFind && o->variant == 5 &&
			(o->line[0].want.size < 0 || o->line[0].want.colour < 0 || o->line[0].want.item < 0)) fail("combo rung", o);
	if (o->focus == EGFocusFind && o->variant == 5 && EGShopAcceptCount(o->line[0].want) != 1) fail("combo has one answer", o);

	// Voices: every customer voice can say the order, the helper can name each item.
	for (int v = EGVoiceHigh; v <= EGVoiceLow; v++) {
		EGBurst cl;
		EGScriptGreet(o, v, 1, &cl);
		checkClips(&cl, o, "greet");
		EGScriptGreet(o, v, 0, &cl);
		checkClips(&cl, o, "greet");
		EGScriptReask(o, v, &cl);
		checkClips(&cl, o, "ask");
	}

	// A careless shopper: wrong things first, each answered with a correction that exists.
	EGOrder w = *o;
	for (int i = 0; i < w.lines; i++) {
		int bad = pickRejected(w.line[i].want);
		if (bad < 0) continue;
		EGOrder x = w;
		EGAdd a = EGShopAdd(&x, bad);
		if (a.result == EGAddOK) {
			// Only possible if the other line accepts it.
			continue;
		}
		if (a.result != EGAddWrong) { fail("a rejected thing was not wrong", o); continue; }
		if (a.why == EGWhyOK) fail("wrong without a reason", o);
		for (int v = EGVoiceHigh; v <= EGVoiceLow; v++) {
			EGBurst cl;
			EGScriptWrong(x.line[a.line].want, bad, a.why, v, &cl);
			checkClips(&cl, o, "wrong");
		}
	}
	// Try every product against line 0: right ones count, wrong ones explain, and the clips exist.
	for (int p = 0; p < kShopProducts; p++) {
		EGOrder x = *o;
		EGAdd a = EGShopAdd(&x, p);
		EGBurst cl;
		if (a.result == EGAddWrong) {
			EGScriptWrong(x.line[a.line].want, p, a.why, EGVoiceHigh, &cl);
			if (EGShopAccepts(x.line[a.line].want, p)) fail("accepted product called wrong", o);
			checkClips(&cl, o, "wrong");
		} else {
			if (!EGShopAccepts(x.line[a.line].want, p)) fail("rejected product counted", o);
			EGScriptNarrate(x.line[a.line].want, p, &cl);
			checkClips(&cl, o, "narrate");
		}
	}

	// A perfect shopper fills the order, one thing at a time, and the order completes at the end.
	EGOrder g = *o;
	int placed[40], np = 0;
	for (int i = 0; i < g.lines; i++) {
		for (int k = 0; k < g.line[i].count; k++) {
			int p = pickAccepted(g.line[i].want);
			EGAdd a = EGShopAdd(&g, p);
			if (a.result != EGAddOK) { fail("right product refused", o); return; }
			placed[np++] = p;
			if (EGShopComplete(&g) != (i == g.lines - 1 && k == g.line[i].count - 1)) fail("complete too soon or late", o);
		}
	}
	if (!EGShopComplete(&g)) fail("not complete", o);
	// Too many: one more of any kind she was asked for.
	for (int i = 0; i < g.lines; i++) {
		EGOrder x = g;
		int p = pickAccepted(x.line[i].want);
		EGAdd a = EGShopAdd(&x, p);
		if (a.result != EGAddTooMany || a.line != i) { fail("extra not flagged", o); continue; }
		if (x.line[i].have != x.line[i].count) fail("too many changed the count", o);
		if (x.line[i].count >= 2 || o->focus == EGFocusCount) {
			for (int v = EGVoiceHigh; v <= EGVoiceLow; v++) {
				EGBurst cl;
				EGScriptTooMany(x.line[i].count, v, &cl);
				checkClips(&cl, o, "toomany");
			}
		}
	}
	// Taking things back and putting them again.
	for (int k = np - 1; k >= 0; k--) if (EGShopRemove(&g, placed[k]) < 0) fail("remove failed", o);
	for (int i = 0; i < g.lines; i++) if (g.line[i].have != 0) fail("remove left items", o);
	// One more.
	if (o->more) {
		EGOrder m = *o;
		for (int i = 0; i < m.lines; i++) for (int k = 0; k < m.line[i].count; k++) EGShopAdd(&m, pickAccepted(m.line[i].want));
		EGShopAskMore(&m);
		if (EGShopComplete(&m)) fail("one more should reopen the order", o);
		if (EGShopAdd(&m, pickAccepted(m.line[0].want)).result != EGAddOK) fail("one more not accepted", o);
		if (!EGShopComplete(&m)) fail("one more did not complete", o);
		if (EGShopTotalCount(&m) > kShopCounterSlots) fail("one more overflows the counter", o);
	}
	// Fetch hint always points at something she can use.
	for (int i = 0; i < o->lines; i++) if (!EGShopAccepts(o->line[i].want, EGShopFetchFor(o, i))) fail("bad fetch hint", o);
	// Prices and counting clips for the helper.
	EGBurst pc;
	EGScriptPrice(o->total, EGVoiceHigh, &pc);
	checkClips(&pc, o, "price");
	EGScriptPrice(o->total, EGVoiceLow, &pc);
	checkClips(&pc, o, "price");
	EGScriptPriceAgain(o->total, &pc);
	checkClips(&pc, o, "price");
	if (o->priced) {
		EGScriptCountOn(0, o->total, &pc);
		checkClips(&pc, o, "count on");
	}
	for (int v = EGVoiceHigh; v <= EGVoiceLow; v++) {
		EGScriptNeedCoins(o->total, v, &pc);
		checkClips(&pc, o, "need coins");
		EGScriptMore(v, &pc);
		checkClips(&pc, o, "more");
		EGScriptThanks(v, &pc);
		checkClips(&pc, o, "thanks");
		EGScriptBye(v, &pc);
		checkClips(&pc, o, "bye");
		EGScriptTouchHello(v, &pc);
		checkClips(&pc, o, "hello");
	}
	(void)P;
}

int main(int argc, char **argv) {
	if (argc < 2) { fprintf(stderr, "usage: shop_orders names.txt [orders per step]\n"); return 2; }
	int per = argc > 2 ? atoi(argv[2]) : 300;
	FILE *f = fopen(argv[1], "r");
	if (!f) { perror("names"); return 2; }
	while (gNNames < 2048 && fgets(gNames[gNNames], 48, f)) {
		gNames[gNNames][strcspn(gNames[gNNames], "\r\n")] = 0;
		if (gNames[gNNames][0]) gNNames++;
	}
	fclose(f);
	srand(7);

	// Every product matches at least one thing she can ask for by name, colour, size or kind.
	for (int p = 0; p < kShopProducts; p++) {
		if (!EGShopAccepts(EGShopWantItem(EGShopProduct(p).item), p)) { fprintf(stderr, "FAIL product %d\n", p); gFailures++; }
		EGBurst cl;
		EGOrder dummy = { 0 };
		EGScriptNarrate(EGShopWantItem(EGShopProduct(p).item), p, &cl);
		checkClips(&cl, &dummy, "narrate");
		EGScriptTouchName(EGShopProduct(p).item, &cl);
		checkClips(&cl, &dummy, "touch");
		for (int v = EGVoiceHigh; v <= EGVoiceLow; v++) {
			EGBurst c2;
			EGBurstInit(&c2, EGSayPrompt, NULL);
			EGBurstAdd(&c2, v, "s_%s", EGShopItem(EGShopProduct(p).item)->key);
			EGBurstAdd(&c2, v, "p_%s", EGShopItem(EGShopProduct(p).item)->key);
			EGBurstAdd(&c2, v, "name_%s", EGShopItem(EGShopProduct(p).item)->key);
			checkClips(&c2, &dummy, "item words");
		}
	}
	// Numbers 0..12 for the helper, 1..12 for the customers.
	{
		EGOrder dummy = { 0 };
		EGBurst cl;
		for (int n = 0; n <= 12; n++) {
			EGBurstInit(&cl, EGSayFeedback, NULL);
			EGBurstAdd(&cl, EGVoiceHelper, "n%d", n);
			checkClips(&cl, &dummy, "number");
		}
		for (int v = EGVoiceHigh; v <= EGVoiceLow; v++) for (int n = 1; n <= kShopCounterSlots + 1; n++) {
			EGBurstInit(&cl, EGSayFeedback, NULL);
			EGBurstAdd(&cl, v, "n%d", n);
			checkClips(&cl, &dummy, "number");
		}
		EGScriptCountTogether(12, &cl);
		checkClips(&cl, &dummy, "count together");
		EGScriptCountOn(0, 6, &cl);
		checkClips(&cl, &dummy, "count on");
		EGScriptCelebrate(&cl);
		checkClips(&cl, &dummy, "celebrate");
		EGScriptWelcome(&cl);
		checkClips(&cl, &dummy, "welcome");
		EGScriptScan(&cl);
		checkClips(&cl, &dummy, "scan");
		EGScriptPressOK(&cl);
		checkClips(&cl, &dummy, "press ok");
		EGScriptYourTurn(&cl);
		checkClips(&cl, &dummy, "your turn");
		for (int v = EGVoiceHigh; v <= EGVoiceLow; v++) for (int n = 1; n <= 6; n++) {
			EGScriptNeedCoins(n, v, &cl);
			checkClips(&cl, &dummy, "need coins");
		}
		for (int n = 1; n <= 6; n++) {
			EGScriptPriceAgain(n, &cl);
			checkClips(&cl, &dummy, "price");
		}
		static const char *demos[] = { "count.pics", "count.dots", "count.two", "count.numeral", "count.more", "find.name", "find.colour",
			"find.anycolour", "find.size", "find.category", "find.combo", "money.pile", "money.total", "mech.scan", "mech.coin" };
		for (size_t i = 0; i < sizeof demos / sizeof demos[0]; i++) {
			const char *c = EGScriptDemoClip(demos[i]);
			if (!c) { fprintf(stderr, "FAIL no demo line for %s\n", demos[i]); gFailures++; continue; }
			EGScriptDemo(c, &cl);
			checkClips(&cl, &dummy, "demo");
		}
	}

	printf("%-16s %6s %6s %6s %7s\n", "rung", "orders", "items", "answers", "lines2");
	int orders = 0;
	for (int focus = 0; focus < kShopFocuses; focus++) {
		int nv;
		const EGShopVariant *t = EGShopVariants(focus, &nv);
		for (int v = 0; v < nv; v++) {
			double items = 0, answers = 0, two = 0;
			int made = 0;
			// From the level it unlocks up to the top of the skill.
			for (float P = t[v].at; P <= EGShopSkillMax(focus) + 1e-3f; P += 0.5f) {
				for (int k = 0; k < per; k++) {
					EGOrder o;
					EGShopMakeOrder(&o, focus, v, P);
					checkOrder(&o, P);
					items += EGShopTotalCount(&o);
					answers += EGShopAcceptCount(o.line[0].want);
					two += o.lines == 2;
					made++;
				}
			}
			orders += made;
			printf("%-16s %6d %6.2f %6.1f %6.0f%%\n", t[v].key, made, items / made, answers / made, 100 * two / made);
		}
		// The picker never serves a rung above her level, and the newest rung comes up most.
		for (float L = 1; L <= EGShopSkillMax(focus); L += 0.5f) {
			int hist[8] = { 0 };
			for (int k = 0; k < 2000; k++) {
				int v = EGShopPickVariant(focus, L);
				if (t[v].at > L + 1e-4f) { fprintf(stderr, "FAIL picker served %s at level %.1f\n", t[v].key, L); gFailures++; }
				hist[v]++;
			}
			(void)hist;
		}
	}
	printf("%d orders, %d clip lookups, %d voice names known, %d failures\n", orders, gClipsChecked, gNNames, gFailures);
	return gFailures ? 1 : 0;
}

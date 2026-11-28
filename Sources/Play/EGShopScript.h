// Ember's Shop: what is said at each beat of a customer. Plain C, shared by the scene and by the
// host-side transcript (tools/test_shop.sh --script), so what the printout shows is what the scene says.
//
// The customer loop has five beats, and each ends with one thing to do and then quiet:
//   order     "Hello!"  "Can I have three apples, please!"        (take goods to the counter)
//   scan      "Now scan!"                                          (take each good to the scanner)
//   pay       "Three coins, please!"  "Here you go!"               (coins into the drawer)
//   goodbye   "Thank you!" ... "Bye-bye!"                          (nothing to do; watch them go)
// Between them the shop only counts and names, in short feedback lines that queue behind whatever
// is being asked. Clips are in tools/voice/play/shop.txt (tools/gen_shop_lines.py writes it).
#ifndef EG_SHOP_SCRIPT_H
#define EG_SHOP_SCRIPT_H

#include "EGShopModel.h"
#include "EGShopSpeech.h"

// "a banana", "a green apple", "a big red apple", "something red", "something to drink".
static inline void EGScriptWant(EGWant w, int voice, EGBurst *b) {
	if (w.item >= 0) {
		const char *item = EGShopItem(w.item)->key;
		if (w.colour < 0 && w.size < 0) { EGBurstAdd(b, voice, "s_%s", item); return; }
		if (w.size >= 0) {
			EGBurstAdd(b, voice, "a_%s", EGShopSizeKey(w.size));
			if (w.colour >= 0) EGBurstAdd(b, voice, "%s", EGShopColourKey(w.colour));
		} else {
			EGBurstAdd(b, voice, "a_%s", EGShopColourKey(w.colour));
		}
		EGBurstAdd(b, voice, "name_%s", item);
	} else if (w.colour >= 0) {
		EGBurstAdd(b, voice, "something_%s", EGShopColourKey(w.colour));
	} else {
		static const char *cat[kShopAskCats] = { "a_fruit", "a_vegetable", "something_to_drink", "a_treat" };
		EGBurstAdd(b, voice, "%s", cat[w.cat < kShopAskCats ? w.cat : 0]);
	}
}

static inline void EGScriptLine(const EGLine *l, int voice, EGBurst *b) {
	if (l->count >= 2) {
		EGBurstAdd(b, voice, "n%d", l->count);
		EGBurstAdd(b, voice, "p_%s", EGShopItem(l->want.item)->key);
	} else {
		EGScriptWant(l->want, voice, b);
	}
}

// "Can I have three apples, please!" Two kinds make two sentences: "Can I have two bananas."
// "And three carrots, please!"
static inline void EGScriptAsk(const EGOrder *o, int voice, EGBurst *b) {
	for (int i = 0; i < o->lines; i++) {
		EGBurstBreak(b);
		EGBurstAdd(b, voice, i ? "and" : "can_i_have");
		EGScriptLine(&o->line[i], voice, b);
		if (i == o->lines - 1) EGBurstAdd(b, voice, "please");
	}
}

// The customer asks again, for a tap on them or the bubble, or an idle nudge.
static inline void EGScriptReask(const EGOrder *o, int voice, EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "order");
	EGScriptAsk(o, voice, b);
}

// The first thing a customer says: hello, then the order. The scene waves at the hello and pops
// the picture bubble as the order begins. With hello off (a first-time demo of a two-kind order, which
// would be four sentences with it) the customer only waves.
static inline void EGScriptGreet(const EGOrder *o, int voice, int hello, EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "order");
	if (hello) EGBurstAdd(b, voice, "hello")->tag = EGTag(EGTagHello, 0);
	int first = b->n;
	EGScriptAsk(o, voice, b);
	b->u[first].tag = EGTag(EGTagOrder, 0);
}

// "One more, please!"
static inline void EGScriptMore(int voice, EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "more");
	EGBurstAdd(b, voice, "one_more");
}

// "That's a pear." "I'd like an apple, please!"
static inline void EGScriptWrong(EGWant w, int p, int why, int voice, EGBurst *b) {
	EGProduct q = EGShopProduct(p);
	const char *item = EGShopItem(q.item)->key;
	EGBurstInit(b, EGSayPrompt, "wrong");
	EGBurstAdd(b, voice, "thats");
	if (why == EGWhyColour && w.item >= 0) {
		EGBurstAdd(b, voice, "a_%s", EGShopColourKey(q.colour));
		EGBurstAdd(b, voice, "name_%s", item);
	} else if (why == EGWhySize) {
		EGBurstAdd(b, voice, "a_%s", EGShopSizeKey(q.size));
		EGBurstAdd(b, voice, "name_%s", item);
	} else {
		EGBurstAdd(b, voice, "s_%s", item);
	}
	EGBurstBreak(b);
	EGBurstAdd(b, voice, "id_like");
	EGScriptWant(w, voice, b);
	EGBurstAdd(b, voice, "please");
}

// "Oops, I only need three!" (goods or coins)
static inline void EGScriptTooMany(int need, int voice, EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "toomany");
	EGBurstAdd(b, voice, "oops_i_only_need");
	EGBurstAdd(b, voice, "n%d", need);
}

// "I need three coins, please!"
static inline void EGScriptNeedCoins(int need, int voice, EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "needcoins");
	EGBurstAdd(b, voice, "i_need");
	EGBurstAdd(b, voice, "n%d", need);
	EGBurstAdd(b, voice, need == 1 ? "coin" : "coins");
	EGBurstAdd(b, voice, "please");
}

// The helper names what she fetched: "Banana!", "Green apple!", "Milk! A drink!"
static inline void EGScriptNarrate(EGWant w, int p, EGBurst *b) {
	EGProduct q = EGShopProduct(p);
	EGBurstInit(b, EGSayFeedback, NULL);
	if (w.size >= 0) EGBurstAdd(b, EGVoiceHelper, "m_%s", EGShopSizeKey(q.size));
	if (w.colour >= 0) EGBurstAdd(b, EGVoiceHelper, "m_%s", EGShopColourKey(q.colour));
	EGBurstAdd(b, EGVoiceHelper, "name_%s", EGShopItem(q.item)->key);
	if (w.item < 0 && w.colour < 0 && w.cat >= 0) EGBurstAdd(b, EGVoiceHelper, "cat_%s", EGShopCatKey(EGShopCatOf(p)));
}

// The helper counts as each one lands: "Three!"
static inline void EGScriptCount(int n, EGBurst *b) {
	EGBurstInit(b, EGSayFeedback, NULL);
	EGBurstAdd(b, EGVoiceHelper, "n%d", n > 12 ? 12 : n);
}

// "Three, four, five": counting on from a number. Each number shows on the till display as it is said.
static inline void EGScriptCountOn(int from, int to, EGBurst *b) {
	EGBurstInit(b, EGSayFeedback, NULL);
	for (int v = from + 1; v <= to && v <= 12; v++) {
		EGBurstAdd(b, EGVoiceHelper, "n%d", v)->tag = EGTag(EGTagDisplay, v);
		EGBurstRun(b);
	}
}

// "One, two, three": the goods on the counter, counted together; each one bounces as it is said.
static inline void EGScriptCountTogether(int n, EGBurst *b) {
	EGBurstInit(b, EGSayFeedback, NULL);
	for (int k = 1; k <= n && k <= 12; k++) {
		EGBurstAdd(b, EGVoiceHelper, "n%d", k)->tag = EGTag(EGTagPop, k);
		EGBurstRun(b);
	}
}

static inline void EGScriptScan(EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "scan");
	EGBurstAdd(b, EGVoiceHelper, "scan_them");
}

// The till says the price; the customer says "Here you go!" and puts the coins down (the scene
// starts the coins at that clip).
static inline void EGScriptPrice(int total, int voice, EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "price");
	EGBurstAdd(b, EGVoiceHelper, "price_%d", total);
	EGBurstBreak(b);
	EGBurstAdd(b, voice, "here_you_go")->tag = EGTag(EGTagPay, 0);
}

// The same request again, for an idle nudge.
static inline void EGScriptPriceAgain(int total, EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "price");
	EGBurstAdd(b, EGVoiceHelper, "price_%d", total);
}

static inline void EGScriptPressOK(EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "ok");
	EGBurstAdd(b, EGVoiceHelper, "press_ok");
}

static inline void EGScriptYourTurn(EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "turn");
	EGBurstAdd(b, EGVoiceHelper, "your_turn");
}

// Feedback from the customer: "Thank you!" when the coins are in, "Bye-bye!" at the door.
static inline void EGScriptThanks(int voice, EGBurst *b) {
	EGBurstInit(b, EGSayFeedback, NULL);
	EGBurstAdd(b, voice, "thank_you");
}

static inline void EGScriptBye(int voice, EGBurst *b) {
	EGBurstInit(b, EGSayFeedback, NULL);
	EGBurstAdd(b, voice, "bye");
}

static inline void EGScriptCelebrate(EGBurst *b) {
	EGBurstInit(b, EGSayFeedback, NULL);
	EGBurstAdd(b, EGVoiceHelper, "celebrate");
}

static inline void EGScriptWelcome(EGBurst *b) {
	EGBurstInit(b, EGSayFeedback, NULL);
	EGBurstAdd(b, EGVoiceHelper, "welcome");
}

// Playing with the shop: a good names itself when touched, a till key says its number, a tap says hello.
static inline void EGScriptTouchName(int item, EGBurst *b) {
	EGBurstInit(b, EGSayIncidental, NULL);
	EGBurstAdd(b, EGVoiceHelper, "name_%s", EGShopItem(item)->key);
}

static inline void EGScriptTouchNumber(int n, EGBurst *b) {
	EGBurstInit(b, EGSayIncidental, NULL);
	EGBurstAdd(b, EGVoiceHelper, "n%d", n);
}

static inline void EGScriptTouchHello(int voice, EGBurst *b) {
	EGBurstInit(b, EGSayIncidental, NULL);
	EGBurstAdd(b, voice, "hello");
}

// The demo line for a rung or a mechanic: one short sentence that goes with the hand.
static inline const char *EGScriptDemoClip(const char *key) {
	static const struct { const char *key, *clip; } t[] = {
		{ "count.pics", "demo_count" }, { "count.dots", "demo_dots" }, { "count.two", "demo_two" },
		{ "count.numeral", "demo_numeral" }, { "count.more", "demo_more" },
		{ "find.name", "demo_find" }, { "find.colour", "demo_colour" }, { "find.anycolour", "demo_anycolour" },
		{ "find.size", "demo_size" }, { "find.category", "demo_category" }, { "find.combo", "demo_combo" },
		{ "money.pile", "demo_pile" }, { "money.total", "demo_total" },
		{ "mech.scan", "demo_scan" }, { "mech.coin", "demo_coin" },
	};
	for (size_t i = 0; i < sizeof t / sizeof t[0]; i++) if (!strcmp(t[i].key, key)) return t[i].clip;
	return NULL;
}

static inline void EGScriptDemo(const char *clip, EGBurst *b) {
	EGBurstInit(b, EGSayPrompt, "demo");
	EGBurstAdd(b, EGVoiceHelper, "%s", clip);
}

#endif

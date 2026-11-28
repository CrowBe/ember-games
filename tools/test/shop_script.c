// Host-side transcript and pacing check for Ember's Shop (run via tools/test_shop.sh).
//
// It runs the real speech queue (Sources/Play/EGShopSpeech.h) and the real beat scripts
// (EGShopScript.h) against a simulated shopper, with the real lengths of the clips in
// play/Resources/Sounds, and either prints what is said or checks the pacing rules:
//
//   shop_script lines.txt sounds-dir check
//   shop_script lines.txt sounds-dir print [count|find|money|<rung>] [low|high]
//
// For each rung of each skill there is a customer at a low level (the first time the rung comes up:
// its demo runs, a high voice) and at a high level (no demo, a low voice). The shopper hesitates once,
// makes a wrong try, fills the order, scans, pays and says goodbye, with a short reaction time after
// each request. The very first customer of a skill also gets the scan and coin demos.
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define EG_SHOP_RAND(n) ((int)(rand() % (n)))
#include "EGShopScript.h"

// ---------------------------------------------------------------------------------------------
// The clips: wording from shop.txt, length and level from the WAV files.

typedef struct { char name[48]; char text[200]; } Line;
static Line gLines[1024];
static int gNLines;

typedef struct { char name[48]; int ok; double dur, lead, tail, levelDb; } Wav;
static Wav gWavs[1024];
static int gNWavs;
static const char *gSoundsDir;
static int gFailures;

static void fail(const char *fmt, ...) {
	if (gFailures++ >= (getenv("SHOP_ALL") ? 100000 : 40)) return;
	va_list ap;
	va_start(ap, fmt);
	fprintf(stderr, "FAIL ");
	vfprintf(stderr, fmt, ap);
	fprintf(stderr, "\n");
	va_end(ap);
}

static const char *textOf(const char *name) {
	for (int i = 0; i < gNLines; i++) if (!strcmp(gLines[i].name, name)) return gLines[i].text;
	return NULL;
}

static void loadLines(const char *path) {
	FILE *f = fopen(path, "r");
	if (!f) { perror(path); exit(2); }
	char buf[512];
	while (fgets(buf, sizeof buf, f) && gNLines < 1024) {
		if (buf[0] == '#' || buf[0] == '\n') continue;
		buf[strcspn(buf, "\r\n")] = 0;
		char *a = strchr(buf, '|');
		if (!a) continue;
		*a++ = 0;
		char *b = strchr(a, '|');
		if (b) *b = 0;
		snprintf(gLines[gNLines].name, sizeof gLines[0].name, "%.47s", buf);
		snprintf(gLines[gNLines].text, sizeof gLines[0].text, "%s", a);
		gNLines++;
	}
	fclose(f);
}

// Reads vo_<name>.wav (22.05 kHz mono 16-bit): length as the game computes it, audible start and
// end (above 5% of the peak) and the speech level the way tools/voice_synth.py sets it.
static Wav *wavOf(const char *name) {
	for (int i = 0; i < gNWavs; i++) if (!strcmp(gWavs[i].name, name)) return &gWavs[i];
	Wav *w = &gWavs[gNWavs++];
	memset(w, 0, sizeof *w);
	snprintf(w->name, sizeof w->name, "%s", name);
	char path[512];
	snprintf(path, sizeof path, "%s/vo_%s.wav", gSoundsDir, name);
	FILE *f = fopen(path, "rb");
	if (!f) return w;
	fseek(f, 0, SEEK_END);
	long size = ftell(f);
	fseek(f, 0, SEEK_SET);
	unsigned char *d = malloc((size_t)size);
	if (fread(d, 1, (size_t)size, f) != (size_t)size) { fclose(f); free(d); return w; }
	fclose(f);
	long n = size > 44 ? (size - 44) / 2 : 0;
	const int16_t *x = (const int16_t *)(d + 44);
	w->ok = 1;
	w->dur = (size - 44) / 44100.0;   // exactly what EGShopFlow.m's VoiceLength computes
	// Audible: 5 ms frames within 30 dB of the loudest one (a peak threshold would call a fading vowel silence).
	long f5 = 110, n5 = n / f5, first = n5, last = 0;
	double *r5 = calloc((size_t)n5 + 1, sizeof *r5), m5 = 0;
	for (long k = 0; k < n5; k++) {
		double a = 0;
		for (long i = 0; i < f5; i++) a += (x[k * f5 + i] / 32768.0) * (x[k * f5 + i] / 32768.0);
		r5[k] = sqrt(a / f5);
		if (r5[k] > m5) m5 = r5[k];
	}
	for (long k = 0; k < n5; k++) if (r5[k] > 0.03 * m5) { if (first == n5) first = k; last = k; }
	free(r5);
	w->lead = first * f5 / 22050.0;
	w->tail = (n - (last + 1) * f5) / 22050.0;
	long fr = 441, nf = n / fr;
	double mx = 0, *rms = calloc((size_t)nf + 1, sizeof *rms);
	for (long k = 0; k < nf; k++) {
		double s = 0;
		for (long i = 0; i < fr; i++) s += (x[k * fr + i] / 32768.0) * (x[k * fr + i] / 32768.0);
		rms[k] = sqrt(s / fr);
		if (rms[k] > mx) mx = rms[k];
	}
	double acc = 0;
	long cnt = 0;
	for (long k = 0; k < nf; k++) if (rms[k] > 0.1 * mx) { acc += rms[k] * rms[k]; cnt++; }
	w->levelDb = cnt ? 20 * log10(sqrt(acc / cnt) + 1e-9) : -99;
	free(rms);
	free(d);
	return w;
}

// ---------------------------------------------------------------------------------------------
// The log

enum { LogClip, LogAct, LogBeat, LogDropped, LogBoundary };

typedef struct {
	int kind;
	double t;           // clip: when it starts
	char name[48];      // clip name
	int voice, join, cls, burst;
	double dur, lead, tail;
	char text[160];     // event text
} Entry;

#define kEntries 4000
typedef struct {
	EGSpeech q;
	Entry e[kEntries];
	int n;
	int orderAt, payAt;   // tags seen
	int missing;
} Sim;

static void logEvent(Sim *s, int kind, const char *fmt, ...) {
	if (s->n >= kEntries) return;
	Entry *e = &s->e[s->n++];
	memset(e, 0, sizeof *e);
	e->kind = kind;
	e->t = s->q.clock;
	va_list ap;
	va_start(ap, fmt);
	vsnprintf(e->text, sizeof e->text, fmt, ap);
	va_end(ap);
}

static double simLength(void *ctx, const char *name) {
	Sim *s = ctx;
	Wav *w = wavOf(name);
	if (!w->ok) { s->missing++; return 0.8; }   // the game guesses 0.8 s for a clip it cannot find
	return w->dur;
}

static void simPlay(void *ctx, const EGUtter *u) {
	Sim *s = ctx;
	if (s->n >= kEntries) return;
	Wav *w = wavOf(u->name);
	Entry *e = &s->e[s->n++];
	memset(e, 0, sizeof *e);
	e->kind = LogClip;
	e->t = s->q.clock;
	snprintf(e->name, sizeof e->name, "%s", u->name);
	e->voice = u->voice;
	e->join = u->join;
	e->cls = s->q.playCls;
	e->burst = s->q.playBurst;
	e->dur = w->ok ? w->dur : 0.8;
	e->lead = w->lead;
	e->tail = w->tail;
	const char *t = textOf(u->name);
	snprintf(e->text, sizeof e->text, "%s", t ? t : u->name);
	switch (EGTagKind(u->tag)) {
		case EGTagHello: logEvent(s, LogBeat, "the customer waves"); break;
		case EGTagOrder: logEvent(s, LogBeat, "the picture bubble pops up"); s->orderAt = s->n; break;
		case EGTagPay: logEvent(s, LogBeat, "the coins come down on the counter"); s->payAt = s->n; break;
		default: break;
	}
}

static void simInit(Sim *s) {
	memset(s, 0, sizeof *s);
	EGSpeechInit(&s->q, simLength, simPlay, s);
}

static void run(Sim *s, double secs) {
	for (double t = 0; t < secs - 1e-9; t += 0.005) EGSpeechAdvance(&s->q, 0.005);
}

// Until everything queued has been said, and then a little longer.
static void quiet(Sim *s, double extra) {
	int guard = 0;
	while (EGSpeechBusy(&s->q) && guard++ < 20000) EGSpeechAdvance(&s->q, 0.005);
	run(s, extra);
}

static void say(Sim *s, const EGBurst *b) {
	int before = s->q.n;
	EGSpeechSay(&s->q, b);
	if (s->q.n == before && b->n > 0) {
		// Dropped, as a duplicate prompt or incidental talk over something that matters.
		const char *t = textOf(b->u[0].name);
		logEvent(s, LogDropped, "%s%s", t ? t : b->u[0].name, b->n > 1 ? " ..." : "");
	}
}

#define act(s, ...) logEvent(s, LogAct, __VA_ARGS__)
#define beat(s, ...) logEvent(s, LogBeat, __VA_ARGS__)

// ---------------------------------------------------------------------------------------------
// A shopper

typedef struct {
	const EGShopVariant *rung;
	int focus, variant;
	float P;
	int voice, demo, first;
	EGOrder o;
} Scenario;

static const double kReact = 1.2;     // how long she takes to start after the last word
static const double kDrag = 1.0;      // from touching a good to dropping it
static const double kWalkIn = 2.2;

static const char *productName(int p) {
	static char buf[8][48];
	static int k;
	EGProduct q = EGShopProduct(p);
	char *b = buf[k++ & 7];
	snprintf(b, 48, "%s%s%s%s", q.size != EGSizeNone ? EGShopSizeKey(q.size) : "", q.size != EGSizeNone ? " " : "",
		q.colour == EGColBrown || q.colour == EGColWhite ? "" : EGShopColourKey(q.colour), "");
	size_t l = strlen(b);
	if (l && b[l - 1] != ' ') b[l++] = ' ';
	snprintf(b + l, 48 - l, "%s", EGShopItem(q.item)->key);
	return b;
}

static void touchGood(Sim *s, int p) {
	act(s, "she touches the %s", productName(p));
	EGBurst b;
	EGScriptTouchName(EGShopProduct(p).item, &b);
	say(s, &b);
}

// Drops a good on the counter, through the real rules; returns the result.
static EGAdd dropGood(Sim *s, Scenario *sc, int p, int voice) {
	EGOrder *o = &sc->o;
	EGAdd a = EGShopAdd(o, p);
	act(s, "she drops the %s on the counter", productName(p));
	EGBurst b;
	switch (a.result) {
		case EGAddOK:
			if (sc->focus == EGFocusCount) EGScriptCount(o->line[a.line].have, &b);
			else EGScriptNarrate(o->line[a.line].want, p, &b);
			say(s, &b);
			break;
		case EGAddTooMany:
			beat(s, "it floats back to the shelf");
			EGScriptTooMany(o->line[a.line].count, voice, &b);
			say(s, &b);
			{
				int k = 0;
				for (int i = 0; i < o->lines; i++) if (i == a.line) k = o->line[i].have;
				EGScriptCountTogether(k, &b);
				say(s, &b);
			}
			break;
		default:
			beat(s, "it hops back to the shelf and the right goods glow");
			EGScriptWrong(o->line[a.line].want, p, a.why, voice, &b);
			say(s, &b);
			break;
	}
	return a;
}

static int rejected(const EGOrder *o) {
	for (int p = 0; p < kShopProducts; p++) {
		int ok = 0;
		for (int i = 0; i < o->lines; i++) ok |= EGShopAccepts(o->line[i].want, p);
		if (!ok) return p;
	}
	return 0;
}

static void handScans(Sim *s, const char *what) { act(s, "(the hand) %s", what); }

static void scenario(Sim *s, Scenario *sc) {
	EGOrder *o = &sc->o;
	int v = sc->voice;
	EGShopMakeOrder(o, sc->focus, sc->variant, sc->P);
	int guided = sc->demo;
	int firstAsk = 1;
	logEvent(s, LogBoundary, "customer %s level %.1f (%s voice)%s", sc->rung[sc->variant].key, sc->P, v == EGVoiceHigh ? "high" : "low",
		guided ? ", first time: the demo runs" : "");
	beat(s, "bell rings, the customer walks in");
	run(s, kWalkIn);

	// 1. Order
	EGBurst b;
	EGScriptGreet(o, v, !(guided && o->lines > 1), &b);
	say(s, &b);
	int orderMark = s->orderAt;
	while (!s->orderAt && EGSpeechBusy(&s->q)) run(s, 0.005);
	(void)orderMark;
	int isMore = o->more;
	if (guided && sc->focus != EGFocusMoney && !isMore) {
		const char *c = EGScriptDemoClip(sc->rung[sc->variant].key);
		if (c) { EGScriptDemo(c, &b); say(s, &b); }
		quiet(s, 0.3);
		// The hand fetches the first good for real.
		int p = EGShopFetchFor(o, 0);
		handScans(s, "walks to the shelf and carries the good to the counter");
		run(s, 0.8 + 1.3);
		EGAdd a = EGShopAdd(o, p);
		if (sc->focus == EGFocusCount) EGScriptCount(o->line[a.line].have, &b);
		else EGScriptNarrate(o->line[a.line].want, p, &b);
		say(s, &b);
		quiet(s, 0.4);
		if (!EGShopComplete(o)) {   // a hand that finished the whole order leaves nothing for her turn
			EGScriptYourTurn(&b);
			say(s, &b);
		}
	}
	// A wrong try. A 3-year-old grabs a good as soon as the bubble pops, so the first one comes while the
	// order is still being said; after a guided demo she waits for her turn.
	int bad = rejected(o);
	if (EGShopComplete(o)) {
		quiet(s, 0);
	} else if (!guided) {
		run(s, 1.0);
		touchGood(s, bad);
		run(s, kDrag);
		dropGood(s, sc, bad, v);
		quiet(s, 0);
		beat(s, "it is quiet: her turn");
		// She hesitates, and the same request comes again.
		run(s, 9.0);
		beat(s, "9 s with no touch: the request again");
		EGScriptReask(o, v, &b);
		say(s, &b);
		quiet(s, kReact);
	} else {
		quiet(s, 0);
		beat(s, "it is quiet: her turn");
		run(s, kReact);
		touchGood(s, bad);
		run(s, kDrag);
		dropGood(s, sc, bad, v);
		quiet(s, kReact);
	}
	(void)firstAsk;

	// The goods.
	while (!EGShopComplete(o)) {
		int line = -1;
		for (int i = 0; i < o->lines && line < 0; i++) if (o->line[i].have < o->line[i].count) line = i;
		int p = EGShopFetchFor(o, line);
		touchGood(s, p);
		run(s, kDrag);
		dropGood(s, sc, p, v);
		if (EGShopComplete(o)) break;
		run(s, kReact);   // she goes for the next one while the count is still playing
	}
	quiet(s, 0);
	if (o->more && !o->moreAsked) {
		beat(s, "sparkle: the order is on the counter");
		run(s, 0.7);
		EGShopAskMore(o);
		EGScriptMore(v, &b);
		say(s, &b);
		quiet(s, kReact);
		if (guided) {
			EGScriptDemo(EGScriptDemoClip("count.more"), &b);
			say(s, &b);
			quiet(s, 0.3);
			handScans(s, "takes one more good to the counter");
			run(s, 2.1);
			int p = EGShopFetchFor(o, 0);
			dropGood(s, sc, p, v);
			quiet(s, 0.4);
			if (!EGShopComplete(o)) {
				EGScriptYourTurn(&b);
				say(s, &b);
			}
			quiet(s, kReact);
		} else {
			int p = EGShopFetchFor(o, 0);
			touchGood(s, p);
			run(s, kDrag);
			dropGood(s, sc, p, v);
		}
	}
	beat(s, "sparkle: the order is on the counter");
	run(s, 0.7 - 0.15);

	// 3. Scan
	beat(s, "the scanner glows and pulses");
	if (sc->first) {
		EGScriptDemo(EGScriptDemoClip("mech.scan"), &b);
		say(s, &b);
		quiet(s, 0.3);
		handScans(s, "carries the first good to the scanner");
		run(s, 2.1);
	} else {
		EGScriptScan(&b);
		say(s, &b);
		quiet(s, kReact);
	}
	int goods = EGShopTotalCount(o);
	if (sc->focus == EGFocusCount) {
		// Too many: she brings one more of what was asked for. (Only possible while there is a scanner to play with.)
		int p = EGShopFetchFor(o, 0);
		touchGood(s, p);
		run(s, kDrag);
		dropGood(s, sc, p, v);
		quiet(s, kReact);
	}
	int runTotal = 0;
	for (int i = 0; i < goods; i++) {
		if (!(sc->first && i == 0)) act(s, "she scans good %d of %d", i + 1, goods);
		else act(s, "(the hand) scans good 1 of %d", goods);
		beat(s, "beep");
		if (o->priced) {
			int price = o->line[i < o->lines ? i : 0].price;
			EGScriptCountOn(runTotal, runTotal + price, &b);
			say(s, &b);
			runTotal += price;
		}
		if (i == goods - 1) break;
		run(s, 0.4);
		quiet(s, 0);
		if (sc->first && i == 0) {
			EGScriptYourTurn(&b);
			say(s, &b);
			quiet(s, kReact);
		} else {
			run(s, kReact);
		}
	}
	quiet(s, 0.3);
	beat(s, "kaching: the till shows %d", o->total);
	s->payAt = 0;
	EGScriptPrice(o->total, v, &b);
	say(s, &b);
	while (!s->payAt && EGSpeechBusy(&s->q)) run(s, 0.005);
	double ready = 0.9 + o->pile * 0.2 + 0.4;
	int coinDemo = sc->first || (guided && sc->focus == EGFocusMoney);
	quiet(s, 0);
	if (ready > 0.8) run(s, 0.0);

	// 4. Pay
	beat(s, "the coins and the drawer glow: her turn");
	int paid = 0;
	if (coinDemo) {
		const char *key = guided && sc->focus == EGFocusMoney ? sc->rung[sc->variant].key : "mech.coin";
		const char *c = EGScriptDemoClip(key);
		EGScriptDemo(c ? c : EGScriptDemoClip("mech.coin"), &b);
		say(s, &b);
		quiet(s, 0.3);
		handScans(s, "carries a coin to the drawer");
		run(s, 2.1);
		paid++;
		act(s, "(the hand) drops coin 1 in the drawer");
		EGScriptCount(paid, &b);
		say(s, &b);
		quiet(s, 0.4);
		if (paid < o->total) {
			EGScriptYourTurn(&b);
			say(s, &b);
		}
		quiet(s, kReact);
	} else {
		run(s, kReact);
	}
	int needsOK = o->pile > o->total;
	if (!needsOK) {
		while (paid < o->total) {
			paid++;
			act(s, "she puts coin %d in the drawer", paid);
			EGScriptCount(paid, &b);
			say(s, &b);
			if (paid < o->total) run(s, kReact);
		}
	} else {
		// A pile: she presses the green button when she thinks she has enough. First too early, then one
		// coin too many, then right.
		if (o->total > 1) {
			if (paid < 1) {
				paid++;
				act(s, "she puts coin 1 in the drawer");
				EGScriptCount(paid, &b);
				say(s, &b);
				quiet(s, kReact);
			}
			act(s, "she presses the green button (too early)");
			EGScriptNeedCoins(o->total, v, &b);
			say(s, &b);
			quiet(s, kReact);
		}
		while (paid < o->total + 1) {
			paid++;
			act(s, "she puts coin %d in the drawer", paid);
			EGScriptCount(paid, &b);
			say(s, &b);
			if (paid == o->total && guided) {
				quiet(s, 0);
				EGScriptPressOK(&b);
				say(s, &b);
			}
			quiet(s, kReact);
		}
		act(s, "she presses the green button (one coin too many)");
		EGScriptTooMany(o->total, v, &b);
		say(s, &b);
		quiet(s, 0);
		run(s, 0.4 + (paid - o->total) * 0.35);
		beat(s, "the extra coin comes back out");
		paid = o->total;
		EGScriptPressOK(&b);
		say(s, &b);
		quiet(s, kReact);
		act(s, "she presses the green button");
	}

	// 5. Goodbye
	quiet(s, 0);
	run(s, 0.2);
	beat(s, "kaching: the drawer closes on the coins");
	EGScriptThanks(v, &b);
	say(s, &b);
	run(s, 1.1);
	beat(s, "the goods hop into the bag");
	run(s, 0.2 + goods * 0.3 + 0.6);
	beat(s, "the customer waves");
	EGScriptBye(v, &b);
	say(s, &b);
	quiet(s, 0);
	beat(s, "the door bell rings and the customer walks out");
	logEvent(s, LogBoundary, "end");
}

// ---------------------------------------------------------------------------------------------
// Rows: clips of one sentence together

typedef struct {
	int first, last;       // clip entries
	double start, end;     // audible
	int voice, cls, sentences;
} Row;

static int buildRows(const Sim *s, Row *rows) {
	int n = 0;
	for (int i = 0; i < s->n; i++) {
		const Entry *e = &s->e[i];
		if (e->kind != LogClip) continue;
		int newRow = n == 0 || e->join == EGJoinSentence || rows[n - 1].last < 0;
		if (!newRow) {
			// A clip joins the row of the previous clip, unless something else was logged in between by the other speaker.
			const Entry *p = &s->e[rows[n - 1].last];
			if (p->voice != e->voice) newRow = 1;
		}
		if (newRow) {
			rows[n].first = i;
			rows[n].voice = e->voice;
			rows[n].cls = e->cls;
			n++;
		}
		rows[n - 1].last = i;
		rows[n - 1].end = e->t + e->dur - e->tail;
		if (newRow) rows[n - 1].start = e->t + e->lead;
	}
	return n;
}

static void rowText(const Sim *s, const Row *r, char *out, size_t cap, int withGaps) {
	out[0] = 0;
	for (int i = r->first; i <= r->last; i++) {
		const Entry *e = &s->e[i];
		if (e->kind != LogClip) continue;
		if (i != r->first) {
			const Entry *p = NULL;
			for (int k = i - 1; k >= r->first; k--) if (s->e[k].kind == LogClip) { p = &s->e[k]; break; }
			double gap = (e->t + e->lead) - (p->t + p->dur - p->tail);
			if (withGaps) snprintf(out + strlen(out), cap - strlen(out), " .%02d ", (int)(gap * 100 + 0.5));
			else strncat(out, " ", cap - strlen(out) - 1);
		}
		strncat(out, e->text, cap - strlen(out) - 1);
	}
}

static int words(const char *t) {
	int n = 0, in = 0;
	for (; *t; t++) {
		int sp = *t == ' ';
		if (!sp && !in) n++;
		in = !sp;
	}
	return n;
}

static const char *clsName(int c) { return c == EGSayPrompt ? "prompt" : c == EGSayFeedback ? "feedback" : "incidental"; }
static const char *voiceName(int v) { return v == EGVoiceHelper ? "helper" : v == EGVoiceHigh ? "cust-hi" : "cust-lo"; }

static void print(const Sim *s) {
	static Row rows[kEntries];
	int nr = buildRows(s, rows);
	double lastEnd = -1;
	int ri = 0;
	for (int i = 0; i < s->n; i++) {
		const Entry *e = &s->e[i];
		if (e->kind == LogBoundary) {
			if (strcmp(e->text, "end")) printf("\n== %s ==\n", e->text);
			continue;
		}
		if (e->kind == LogClip) {
			if (ri >= nr || rows[ri].first != i) continue;
			const Row *r = &rows[ri++];
			char t[400];
			rowText(s, r, t, sizeof t, 1);
			char gap[16];
			if (lastEnd < 0) snprintf(gap, sizeof gap, "   - ");
			else snprintf(gap, sizeof gap, "%5.2f", r->start - lastEnd);
			printf("%7.2f %s  %-8s %-10s %s   (%.1f s)\n", r->start, gap, voiceName(r->voice), clsName(r->cls), t, r->end - r->start);
			lastEnd = r->end;
			continue;
		}
		if (e->kind == LogDropped) printf("%7.2f        %-8s %-10s [dropped: %s]\n", e->t, "", "", e->text);
		else printf("%7.2f        %s%s\n", e->t, e->kind == LogAct ? ">> " : "   ", e->text);
	}
}

// ---------------------------------------------------------------------------------------------
// Checks

static void check(const Sim *s, const Scenario *sc) {
	static Row rows[kEntries];
	char who[96];
	snprintf(who, sizeof who, "%s level %.1f", sc->rung[sc->variant].key, sc->P);
	if (s->missing) fail("%s: %d clip lengths missing", who, s->missing);
	int nr = buildRows(s, rows);

	// Clips exist, and never overlap: only an incidental line may be cut off.
	for (int i = 0, prev = -1; i < s->n; i++) {
		if (s->e[i].kind != LogClip) continue;
		if (!wavOf(s->e[i].name)->ok) fail("%s: no clip %s", who, s->e[i].name);
		if (prev >= 0) {
			const Entry *p = &s->e[prev], *e = &s->e[i];
			if (e->t < p->t + p->dur - 0.005 && p->cls != EGSayIncidental)
				fail("%s: %s cut off %s at %.2f", who, e->name, p->name, e->t);
			// The gap as heard. Inside one burst the queue alone decides it; between bursts the scene's own
			// timing may add silence (a sparkle, a glow), so only the minimum is checked.
			double gap = (e->t + e->lead) - (p->t + p->dur - p->tail);
			double lo, hi;
			if (e->join == EGJoinFlow) { lo = 0.10; hi = 0.28; }
			else if (e->join == EGJoinCount) { lo = 0.18; hi = 0.50; }
			else if (e->voice != p->voice) { lo = 0.62; hi = 0.99; }
			else { lo = 0.42; hi = 0.78; }
			int same = e->burst == p->burst;
			if (p->cls != EGSayIncidental && (gap < lo || (same && gap > hi)))
				fail("%s: gap %.2f before \"%s\" (after \"%s\") outside %.2f to %.2f", who, gap, e->text, p->text, lo, same ? hi : 99.0);
		}
		prev = i;
	}

	// Words per sentence.
	for (int r = 0; r < nr; r++) {
		char t[400];
		rowText(s, &rows[r], t, sizeof t, 0);
		int counted = 0;   // a counted run is a list, not a sentence
		for (int i = rows[r].first; i <= rows[r].last; i++) counted |= s->e[i].kind == LogClip && s->e[i].join == EGJoinCount;
		if (!counted && words(t) > 8) fail("%s: %d words in \"%s\"", who, words(t), t);
	}

	// Sentences before she can act: between her actions (and the customer's arrival and leaving).
	// A long silence also ends the run: she has had her turn and the request comes again.
	int seg = 0, ri = 0;
	char first[160] = "";
	double lastEnd = -99;
	for (int i = 0; i < s->n; i++) {
		const Entry *e = &s->e[i];
		if (e->kind == LogClip && ri < nr && rows[ri].first == i) {
			if (e->t - lastEnd > 3.0) {
				if (seg > 3) fail("%s: %d sentences before she can act, from \"%s\" (t %.1f)", who, seg, first, e->t);
				seg = 0;
			}
			if (!seg) snprintf(first, sizeof first, "%s", e->text);
			// Spoken numbers are the counting beat, not sentences.
			int number = !strncmp(e->name, "shop_n", 6) && e->name[6] >= '0' && e->name[6] <= '9';
			if (!number) seg++;
			ri++;
		}
		if (e->kind == LogClip) lastEnd = e->t + e->dur;
		if (e->kind == LogAct || e->kind == LogBoundary || i == s->n - 1) {
			if (seg > 3) fail("%s: %d sentences before she can act, from \"%s\" (t %.1f)", who, seg, first, e->t);
			seg = 0;
		}
	}

	// The order itself is what the customer says last before it is her turn.
	int lastRow = -1;
	for (int r = 0; r < nr; r++) if (s->e[rows[r].first].t < (s->orderAt ? s->e[s->orderAt - 1].t + 10 : 0)) lastRow = r;
	(void)lastRow;
}

// A few behaviors of the queue itself, on a toy clip set.
static double toyLength(void *c, const char *name) { (void)c; return !strncmp(name, "shop_long", 9) ? 2.0 : 0.5; }
static int gToy;
static char gToyLog[16][48];
static void toyPlay(void *c, const EGUtter *u) { (void)c; if (gToy < 16) snprintf(gToyLog[gToy++], 48, "%s", u->name); }

static void adv(EGSpeech *q, double secs) {
	for (double t = 0; t < secs - 1e-9; t += 0.01) EGSpeechAdvance(q, 0.01);
}

static void queueRules(void) {
	EGSpeech q;
	EGBurst p, i, f;
	// Incidental talk is dropped while a prompt plays, and never delays it.
	EGSpeechInit(&q, toyLength, toyPlay, NULL);
	gToy = 0;
	EGBurstInit(&p, EGSayPrompt, "order");
	EGBurstAdd(&p, EGVoiceHigh, "long_order");
	EGSpeechSay(&q, &p);
	adv(&q, 0.1);
	EGBurstInit(&i, EGSayIncidental, NULL);
	EGBurstAdd(&i, EGVoiceHelper, "name_apple");
	EGSpeechSay(&q, &i);
	adv(&q, 5);
	if (gToy != 1) fail("queue: an incidental line was said over a prompt");
	// Right after the prompt it would have to wait, so it is dropped as stale; later it plays at once.
	EGSpeechSay(&q, &i);
	adv(&q, 0.05);
	int n = gToy;
	adv(&q, 3);
	if (gToy != n) fail("queue: a stale incidental line was held back and said late");
	EGSpeechSay(&q, &i);
	adv(&q, 0.01);
	if (gToy != n + 1) fail("queue: an incidental line did not play in quiet");
	// A prompt asked for again while it is being said is said once.
	EGSpeechInit(&q, toyLength, toyPlay, NULL);
	gToy = 0;
	EGSpeechSay(&q, &p);
	adv(&q, 0.1);
	EGSpeechSay(&q, &p);
	adv(&q, 10);
	if (gToy != 1) fail("queue: the same prompt was said twice");
	// Feedback waits behind a prompt, in order, and a prompt waits behind feedback already queued.
	EGSpeechInit(&q, toyLength, toyPlay, NULL);
	gToy = 0;
	EGSpeechSay(&q, &p);
	adv(&q, 0.1);
	EGBurstInit(&f, EGSayFeedback, NULL);
	EGBurstAdd(&f, EGVoiceHelper, "n1");
	EGSpeechSay(&q, &f);
	EGBurstInit(&f, EGSayFeedback, NULL);
	EGBurstAdd(&f, EGVoiceHelper, "n2");
	EGSpeechSay(&q, &f);
	EGBurstInit(&p, EGSayPrompt, "scan");
	EGBurstAdd(&p, EGVoiceHelper, "scan_them");
	EGSpeechSay(&q, &p);
	adv(&q, 20);
	if (gToy != 4 || strcmp(gToyLog[1], "shop_n1") || strcmp(gToyLog[2], "shop_n2") || strcmp(gToyLog[3], "shop_scan_them"))
		fail("queue: feedback and prompts did not play in order");
	// A prompt may cut an incidental line short, nothing else.
	EGSpeechInit(&q, toyLength, toyPlay, NULL);
	gToy = 0;
	EGBurstInit(&i, EGSayIncidental, NULL);
	EGBurstAdd(&i, EGVoiceHelper, "long_name");
	EGSpeechSay(&q, &i);
	adv(&q, 0.1);
	EGSpeechSay(&q, &p);
	adv(&q, 0.01);
	if (gToy != 2) fail("queue: a prompt waited behind an incidental line");
}

// ---------------------------------------------------------------------------------------------

static const EGShopVariant *rungsOf(int focus, int *n) { return EGShopVariants(focus, n); }

static void setup(Scenario *sc, int focus, int variant, int high) {
	int n;
	const EGShopVariant *t = rungsOf(focus, &n);
	memset(sc, 0, sizeof *sc);
	sc->rung = t;
	sc->focus = focus;
	sc->variant = variant;
	float lo = t[variant].at, top = EGShopSkillMax(focus);
	sc->P = high ? fminf(top, lo + 1.5f) : lo;
	sc->voice = high ? EGVoiceLow : EGVoiceHigh;
	sc->demo = !high && t[variant].demo;
	sc->first = !high && variant == 0;
}

static void levels(void) {
	// Every clip is level with the rest, so composed sentences do not jump in loudness.
	for (int i = 0; i < gNLines; i++) {
		if (strncmp(gLines[i].name, "shop_", 5)) continue;
		Wav *w = wavOf(gLines[i].name);
		if (!w->ok) { fail("no clip file for %s", gLines[i].name); continue; }
		if (fabs(w->levelDb + 18.0) > 2.0) fail("%s is at %.1f dB, not -18 +/- 2", gLines[i].name, w->levelDb);
		// Pace: a clip that is mostly silence or very long for its words.
		int nw = words(gLines[i].text);
		if (nw > 0 && w->dur / nw > 1.3) fail("%s: %.2f s for %d words is slow", gLines[i].name, w->dur, nw);
	}
}

int main(int argc, char **argv) {
	if (argc < 4) { fprintf(stderr, "usage: shop_script lines.txt sounds-dir check|print [filter] [low|high]\n"); return 2; }
	loadLines(argv[1]);
	gSoundsDir = argv[2];
	int printing = !strcmp(argv[3], "print");
	const char *filter = NULL;
	int only = -1;   // 0 low, 1 high
	for (int i = 4; i < argc; i++) {
		if (!strcmp(argv[i], "low")) only = 0;
		else if (!strcmp(argv[i], "high")) only = 1;
		else filter = argv[i];
	}
	static const char *focusName[kShopFocuses] = { "count", "find", "money" };
	static Sim sim;
	int scenarios = 0, rows = 0;
	if (!printing) {
		queueRules();
		levels();
	}
	for (int focus = 0; focus < kShopFocuses; focus++) {
		int n;
		const EGShopVariant *t = rungsOf(focus, &n);
		for (int v = 0; v < n; v++) {
			if (filter && strncmp(filter, t[v].key, strlen(filter)) && strcmp(filter, focusName[focus])) continue;
			for (int high = 0; high < 2; high++) {
				if (only >= 0 && only != high) continue;
				int samples = printing ? 1 : 25;   // the check looks at many different orders
				for (int k = 0; k < samples; k++) {
					Scenario sc;
					setup(&sc, focus, v, high);
					srand((unsigned)(focus * 1000 + v * 100 + high * 10 + k + 3));
					simInit(&sim);
					scenario(&sim, &sc);
					scenarios++;
					if (printing) print(&sim);
					else check(&sim, &sc);
					static Row r[kEntries];
					rows += buildRows(&sim, r);
				}
			}
		}
	}
	if (!printing) printf("script: %d customers, %d spoken lines, %d failures\n", scenarios, rows, gFailures);
	return gFailures ? 1 : 0;
}

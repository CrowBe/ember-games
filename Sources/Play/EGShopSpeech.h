// Ember's Shop: the speech queue. Plain C, so tools/test_shop.sh can run the real thing on the host
// (it prints every line the shop says, with times, for pacing review).
//
// What is said is built as a burst: clips grouped into sentences, with a class that says how much
// it matters. The queue plays the clips one after another and owns all of the timing:
//
//   gaps       clips that make one sentence flow (about 0.15 s), a new sentence (0.5 s), the other
//              speaker (0.7 s), a counted run (0.3 s). The gap is the silence you hear, so the
//              queue takes the silence every clip file starts and ends with out of it.
//   classes    a prompt (the order, a correction, the price: the one thing to do next) is never cut
//              off and never waits behind chatter. Feedback (the count, the name of what she
//              fetched, thanks) waits its turn. Incidental talk (a good's name when touched, a till
//              key) is dropped while anything else is said, and is never held for long.
//   dedupe     asking again for a prompt that is already being said (tapping the customer during the
//              order) does nothing.
//
// Nothing here cuts a clip off, except that a prompt or feedback line may cut an incidental one.
#ifndef EG_SHOP_SPEECH_H
#define EG_SHOP_SPEECH_H

#include <stdarg.h>
#include <stdio.h>
#include <string.h>

enum { EGVoiceHelper, EGVoiceHigh, EGVoiceLow };

// How a clip follows the one before it.
enum { EGJoinFlow, EGJoinSentence, EGJoinCount };
// How much a burst matters, lowest first.
enum { EGSayIncidental, EGSayFeedback, EGSayPrompt };

// Silence between clips, in seconds, as heard.
static const double kGapFlow = 0.15;       // inside one sentence: "Can I have" / "three" / "apples" / "please!"
static const double kGapSentence = 0.5;    // between sentences, same speaker
static const double kGapSpeaker = 0.7;     // when the speaker changes
static const double kGapCount = 0.3;       // between the numbers of a counted run
static const double kClipLead = 0.02;      // silence every clip file starts with and ends with
static const double kClipTail = 0.10;      // (tools/level_shop_voice.py makes them so)
static const double kIncidentalWait = 0.35; // an incidental line that would start later than this is dropped

// A tag asks the scene to do something at the moment a clip starts (kind in the low byte, a value above).
enum { EGTagNone, EGTagHello, EGTagOrder, EGTagPay, EGTagDisplay, EGTagPop };
#define EGTag(kind, val) ((kind) | ((val) << 8))
#define EGTagKind(t) ((t) & 0xff)
#define EGTagVal(t) ((t) >> 8)

#define kBurstMax 24

typedef struct {
	char name[44];
	signed char voice, join;
	int tag;
} EGUtter;

typedef struct {
	EGUtter u[kBurstMax];
	int n, cls, nextJoin;
	char key[12];
} EGBurst;

static inline void EGBurstInit(EGBurst *b, int cls, const char *key) {
	memset(b, 0, sizeof *b);
	b->cls = cls;
	b->nextJoin = EGJoinSentence;
	if (key) snprintf(b->key, sizeof b->key, "%s", key);
}

// The next clip starts a new sentence / a counted run.
static inline void EGBurstBreak(EGBurst *b) { b->nextJoin = EGJoinSentence; }
static inline void EGBurstRun(EGBurst *b) { b->nextJoin = EGJoinCount; }

static inline const char *EGVoicePrefix(int voice) {
	return voice == EGVoiceHigh ? "hi_" : voice == EGVoiceLow ? "lo_" : "";
}

static inline int EGVoiceOfClip(const char *name) {
	return !strncmp(name, "shop_hi_", 8) ? EGVoiceHigh : !strncmp(name, "shop_lo_", 8) ? EGVoiceLow : EGVoiceHelper;
}

// Adds shop_<voice prefix><base>; the clip starts a sentence or flows on, as the burst says.
static inline EGUtter *EGBurstAdd(EGBurst *b, int voice, const char *fmt, ...) {
	static EGUtter spill;
	if (b->n >= kBurstMax) return &spill;
	EGUtter *u = &b->u[b->n++];
	char base[32];
	va_list ap;
	va_start(ap, fmt);
	vsnprintf(base, sizeof base, fmt, ap);
	va_end(ap);
	snprintf(u->name, sizeof u->name, "shop_%s%s", EGVoicePrefix(voice), base);
	u->voice = (signed char)voice;
	u->join = (signed char)b->nextJoin;
	u->tag = EGTagNone;
	b->nextJoin = EGJoinFlow;
	return u;
}

// A burst of one clip that already has its full name.
static inline void EGBurstOne(EGBurst *b, int cls, const char *key, const char *clip) {
	EGBurstInit(b, cls, key);
	EGUtter *u = &b->u[b->n++];
	snprintf(u->name, sizeof u->name, "%s", clip);
	u->voice = (signed char)EGVoiceOfClip(clip);
	u->join = EGJoinSentence;
}

static inline int EGBurstSentences(const EGBurst *b) {
	int s = 0;
	for (int i = 0; i < b->n; i++) s += b->u[i].join == EGJoinSentence || (i && b->u[i].voice != b->u[i - 1].voice);
	return s;
}

// ---------------------------------------------------------------------------------------------
// The queue

#define kSpeechMax 64

typedef struct {
	EGUtter u;
	signed char cls;
	int burst;
	char key[12];
} EGSpeechItem;

typedef struct {
	EGSpeechItem q[kSpeechMax];
	int n;
	double clock;
	double slotEnd;       // when the last clip started stops being heard (its length minus the tail)
	double soundEnd;      // when it stops sounding
	int lastVoice;
	int playCls, playBurst;
	char playKey[12];
	int seq;
	double (*length)(void *ctx, const char *name);
	void (*play)(void *ctx, const EGUtter *u);
	void *ctx;
} EGSpeech;

static inline void EGSpeechInit(EGSpeech *s, double (*length)(void *, const char *), void (*play)(void *, const EGUtter *), void *ctx) {
	memset(s, 0, sizeof *s);
	s->slotEnd = s->soundEnd = -1e9;
	s->playBurst = -1;
	s->length = length;
	s->play = play;
	s->ctx = ctx;
}

// How long after the previous clip's audible end this one starts (the silence heard, less the new clip's own lead-in).
static inline double EGSpeechGap(const EGUtter *u, int lastVoice) {
	double heard = u->join == EGJoinFlow ? kGapFlow : u->join == EGJoinCount ? kGapCount : u->voice != lastVoice ? kGapSpeaker : kGapSentence;
	return heard - kClipLead;
}

static inline int EGSpeechSounding(const EGSpeech *s) { return s->clock < s->soundEnd; }
static inline int EGSpeechBusy(const EGSpeech *s) { return s->n > 0 || EGSpeechSounding(s); }

// Seconds from now until everything queued has been said.
static inline double EGSpeechRemaining(const EGSpeech *s) {
	double slot = s->slotEnd, sound = s->soundEnd;
	int voice = s->lastVoice;
	for (int i = 0; i < s->n; i++) {
		double start = slot + EGSpeechGap(&s->q[i].u, voice);
		if (start < s->clock) start = s->clock;
		double len = s->length(s->ctx, s->q[i].u.name);
		slot = start + len - kClipTail;
		sound = start + len;
		voice = s->q[i].u.voice;
	}
	return sound > s->clock ? sound - s->clock : 0;
}

// A clip that has been waiting, or is sounding, at or above this class.
static inline int EGSpeechHolds(const EGSpeech *s, int cls) {
	for (int i = 0; i < s->n; i++) if (s->q[i].cls >= cls) return 1;
	return EGSpeechSounding(s) && s->playCls >= cls;
}

static inline void EGSpeechDrop(EGSpeech *s, int cls) {
	int k = 0;
	for (int i = 0; i < s->n; i++) if (s->q[i].cls != cls) s->q[k++] = s->q[i];
	s->n = k;
}

// Cut a sounding incidental line short so something that matters can start now.
static inline void EGSpeechCutIncidental(EGSpeech *s) {
	if (EGSpeechSounding(s) && s->playCls == EGSayIncidental) {
		s->soundEnd = s->clock;
		s->slotEnd = s->clock - 5;
	}
}

// Says the burst, by its class. Returns the seconds until the queue is quiet again.
static inline double EGSpeechSay(EGSpeech *s, const EGBurst *b) {
	if (b->n == 0) return EGSpeechRemaining(s);
	if (b->cls == EGSayIncidental) {
		if (EGSpeechHolds(s, EGSayFeedback)) return EGSpeechRemaining(s);
		EGSpeechDrop(s, EGSayIncidental);
		double start = s->slotEnd + EGSpeechGap(&b->u[0], s->lastVoice);
		if (EGSpeechSounding(s) && s->playCls == EGSayIncidental) start = s->clock;
		if (start - s->clock > kIncidentalWait) return EGSpeechRemaining(s);
		EGSpeechCutIncidental(s);
	} else {
		if (b->cls == EGSayPrompt && b->key[0]) {
			// Already being said, or about to be: do not say it twice.
			for (int i = 0; i < s->n; i++)
				if (s->q[i].cls == EGSayPrompt && !strcmp(s->q[i].key, b->key)) return EGSpeechRemaining(s);
			if (EGSpeechSounding(s) && s->playCls == EGSayPrompt && !strcmp(s->playKey, b->key)) return EGSpeechRemaining(s);
		}
		EGSpeechDrop(s, EGSayIncidental);
		EGSpeechCutIncidental(s);
	}
	s->seq++;
	for (int i = 0; i < b->n && s->n < kSpeechMax; i++) {
		EGSpeechItem *it = &s->q[s->n++];
		it->u = b->u[i];
		it->cls = (signed char)b->cls;
		it->burst = s->seq;
		snprintf(it->key, sizeof it->key, "%s", b->key);
	}
	return EGSpeechRemaining(s);
}

// Time moves on: start the next clip when its gap is over.
static inline void EGSpeechAdvance(EGSpeech *s, double dt) {
	s->clock += dt;
	if (!s->n) return;
	EGSpeechItem it = s->q[0];
	if (s->clock < s->slotEnd + EGSpeechGap(&it.u, s->lastVoice)) return;
	memmove(&s->q[0], &s->q[1], (size_t)(s->n - 1) * sizeof s->q[0]);
	s->n--;
	double len = s->length(s->ctx, it.u.name);
	s->soundEnd = s->clock + len;
	s->slotEnd = s->clock + len - kClipTail;
	s->lastVoice = it.u.voice;
	s->playCls = it.cls;
	s->playBurst = it.burst;
	snprintf(s->playKey, sizeof s->playKey, "%s", it.key);
	s->play(s->ctx, &it.u);
}

#endif

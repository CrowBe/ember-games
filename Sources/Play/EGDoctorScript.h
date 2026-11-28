// Ember Play Doctor: the script. Pure C, no Foundation, so the iPad and tools/test/doctor_script.c
// (tools/test_doctor.sh) run the same code. It holds
//   - who speaks each clip and how much it matters (an instruction, a reaction or a bit of chatter);
//   - the speech queue: gaps between lines by who speaks, and what never gets talked over;
//   - the hint ladder: one table and one small state machine that idle time, a wrong tool and the
//     score all read, so the pacing can be reviewed without the device;
//   - the lines for each moment (arriving, the question, a rung, a reaction), as clip names.
// The scene only plays what this file decides. See docs/design/doctor.md.
#ifndef EGDOCTOR_SCRIPT_H
#define EGDOCTOR_SCRIPT_H

#include <stdarg.h>

#include "EGDoctorModel.h"

#pragma mark - Who says what, and how much it matters

typedef enum { DrHelper, DrPatient } DrVoice;
// Ask: an instruction or a question, the line she acts on. Say: a symptom, a reaction, praise.
// Chat: a tool's own fun line, which is dropped whenever anything else is still being said.
typedef enum { DrAsk, DrSay, DrChat } DrRole;
typedef struct { DrVoice voice; DrRole role; bool known; } DrClipInfo;

DR_FN DrClipInfo DrClipInfoFor(const char *clip) {
	static const struct { const char *prefix; DrVoice voice; DrRole role; } kinds[] = {
		{ "door_knock", DrHelper, DrSay }, { "door_tap", DrHelper, DrAsk }, { "comein", DrHelper, DrSay },
		{ "hello_", DrPatient, DrSay }, { "brave", DrPatient, DrSay },
		{ "bump_", DrPatient, DrSay }, { "and_", DrPatient, DrSay }, { "ail_", DrPatient, DrSay },
		{ "q_", DrHelper, DrAsk }, { "clue_", DrHelper, DrAsk }, { "try_", DrHelper, DrAsk }, { "item_", DrHelper, DrAsk },
		{ "still_", DrPatient, DrSay }, { "on_", DrPatient, DrAsk }, { "thats_", DrPatient, DrSay }, { "find_", DrPatient, DrAsk },
		{ "name_", DrHelper, DrChat },
		{ "yourturn", DrHelper, DrAsk }, { "demo_", DrHelper, DrSay },
		{ "n_", DrHelper, DrSay }, { "spoons_", DrPatient, DrAsk }, { "got_", DrHelper, DrSay }, { "gone_", DrHelper, DrSay },
		{ "tap_spoon", DrHelper, DrAsk }, { "readbottle", DrHelper, DrAsk }, { "dab_spots", DrHelper, DrAsk },
		{ "look_glow", DrHelper, DrAsk }, { "scan_find", DrHelper, DrAsk }, { "scope_look", DrHelper, DrAsk },
		{ "nothing_here", DrHelper, DrAsk },
		{ "better_", DrPatient, DrSay }, { "hot_reading", DrPatient, DrSay }, { "gurgle", DrPatient, DrSay },
		{ "found_crack", DrHelper, DrSay }, { "ladybird_gone", DrPatient, DrSay }, { "ladybird", DrHelper, DrSay },
		{ "tummy_better", DrPatient, DrSay }, { "cast_", DrPatient, DrSay },
		{ "heartbeat", DrPatient, DrChat }, { "tickle", DrPatient, DrChat }, { "yummy", DrPatient, DrChat },
		{ "cool_cream", DrPatient, DrChat }, { "aaah", DrPatient, DrChat }, { "temp_ok", DrPatient, DrChat },
		{ "bones", DrHelper, DrChat },
		{ "thanks_", DrPatient, DrSay }, { "bye_", DrPatient, DrSay }, { "chart_full", DrHelper, DrSay },
	};
	const char *w = strncmp(clip, "doctor_", 7) ? clip : clip + 7;
	for (unsigned i = 0; i < sizeof kinds / sizeof *kinds; i++)
		if (!strncmp(w, kinds[i].prefix, strlen(kinds[i].prefix))) return (DrClipInfo){ kinds[i].voice, kinds[i].role, true };
	return (DrClipInfo){ DrHelper, DrSay, false };
}

#pragma mark - Lines: the clips one moment says, in order

#define DR_MAXLINES 6
typedef struct {
	int n;
	char clip[DR_MAXLINES][40];
	bool join[DR_MAXLINES];     // builds one sentence with the line before it
} DrLines;

DR_FN void DrAdd(DrLines *l, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
DR_FN void DrAdd(DrLines *l, const char *fmt, ...) {
	if (l->n >= DR_MAXLINES) return;
	va_list ap;
	va_start(ap, fmt);
	vsnprintf(l->clip[l->n], sizeof l->clip[0], fmt, ap);
	va_end(ap);
	l->join[l->n++] = false;
}
DR_FN void DrAddJoined(DrLines *l, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
DR_FN void DrAddJoined(DrLines *l, const char *fmt, ...) {
	if (l->n >= DR_MAXLINES) return;
	va_list ap;
	va_start(ap, fmt);
	vsnprintf(l->clip[l->n], sizeof l->clip[0], fmt, ap);
	va_end(ap);
	l->join[l->n] = l->n > 0;
	l->n++;
}

#pragma mark - The speech queue

// How long to wait between two lines. A change of speaker is the longest, so a child can tell that
// someone else is talking; separate sentences are shorter; clips that build one sentence run on.
static const double kDrGapJoin = 0.15, kDrGapSentence = 0.5, kDrGapSpeaker = 0.7;

DR_FN double DrGap(DrVoice prev, DrVoice next, bool join) {
	if (prev != next) return kDrGapSpeaker;
	return join ? kDrGapJoin : kDrGapSentence;
}

typedef double (*DrLenFn)(const char *clip, void *ctx);   // seconds a clip plays
typedef struct { char clip[40]; DrClipInfo info; double start, end; bool dropped; } DrSpoken;

// One channel: a line never starts while another plays, because starting a clip cuts the last
// one off. `win` is the recent lines, so a hush can cancel what has not started. `log` is optional
// and keeps every line for the tests and the transcript printer.
typedef struct {
	double endAt;                 // when the last live line ends
	DrClipInfo last;              // who spoke it
	bool haveLast;
	DrSpoken win[8];
	int nwin;
	DrSpoken *log;
	int nlog, logCap;
} DrSpeech;

// Queue lines `after` seconds from `now`, behind whatever is already queued. Chat is dropped when
// the channel is busy then, so an instruction is never cut off or delayed by incidental talk. Writes
// each line's start time into starts[] (-1 when dropped) and returns the time the last one ends.
DR_FN double DrSpeechSay(DrSpeech *q, double now, double after, const DrLines *lines, DrLenFn len, void *ctx, double *starts) {
	double t0 = now + after;
	for (int i = 0; i < lines->n; i++) {
		DrClipInfo info = DrClipInfoFor(lines->clip[i]);
		if (starts) starts[i] = -1;
		if (info.role == DrChat && q->haveLast && q->endAt > t0) continue;
		double start = t0;
		if (q->haveLast) {
			double g = q->endAt + DrGap(q->last.voice, info.voice, lines->join[i]);
			if (g > start) start = g;
		}
		DrSpoken s = { "", info, start, start + len(lines->clip[i], ctx), false };
		snprintf(s.clip, sizeof s.clip, "%s", lines->clip[i]);
		if (q->nwin == 8) { memmove(q->win, q->win + 1, 7 * sizeof q->win[0]); q->nwin--; }
		q->win[q->nwin++] = s;
		if (q->log && q->nlog < q->logCap) q->log[q->nlog++] = s;
		q->endAt = s.end;
		q->last = info;
		q->haveLast = true;
		if (starts) starts[i] = start;
	}
	return q->haveLast ? q->endAt : now;
}

// Cancel what has not started. The line that is playing carries on, and the next one waits for it.
DR_FN void DrSpeechHush(DrSpeech *q, double now) {
	int keep = 0;
	for (int i = 0; i < q->nwin; i++) {
		if (q->win[i].start <= now) { q->win[keep++] = q->win[i]; continue; }
		for (int k = q->nlog - 1; k >= 0 && q->log; k--)
			if (q->log[k].start == q->win[i].start && !strcmp(q->log[k].clip, q->win[i].clip)) { q->log[k].dropped = true; break; }
	}
	q->nwin = keep;
	q->haveLast = keep > 0;
	q->endAt = keep ? q->win[keep - 1].end : 0;
	if (keep) q->last = q->win[keep - 1].info;
}

DR_FN bool DrSpeechBusy(const DrSpeech *q, double now) { return q->haveLast && q->endAt > now; }

#pragma mark - The ladder

// Hints climb one rung at a time, on idle time and on wrong tries. The scene performs each rung's
// effects and the words come from the lines below; nothing else decides when help arrives.
//   L0 nothing   L1 the symptom replays   L2 the right tool wiggles   L3 a glow and a clue by what the
//   tool does   L4 the name, glow and a ring on the target   L5 the hand shows the way
typedef enum { DrRungQuiet, DrRungReplay, DrRungWiggle, DrRungGlow, DrRungName, DrRungHand, DrRungCount } DrRung;
typedef enum { DrFxReplay = 1, DrFxWiggle = 2, DrFxGlow = 4, DrFxRing = 8, DrFxHand = 16 } DrFx;
static const unsigned kDrRungFx[DrRungCount] = { 0, DrFxReplay, DrFxWiggle, DrFxGlow, DrFxGlow | DrFxRing,
	DrFxGlow | DrFxRing | DrFxHand };
static const char *const kDrRungName[DrRungCount] = { "L0 quiet", "L1 replay", "L2 wiggle", "L3 clue", "L4 name", "L5 hand" };

// start: the rung a step opens on. wait[r]: idle seconds spent on rung r before climbing to r + 1
// (on L5, before the hand shows again). doctor.reason picks the row, so low levels start higher with
// short waits and high levels start quiet and wait longer.
typedef struct { int start; float wait[DrRungCount]; } DrLadderProfile;
static const DrLadderProfile kDrLadders[4] = {
	{ DrRungWiggle, { 0, 0, 4, 5, 5, 6 } },       // doctor.reason below 2
	{ DrRungReplay, { 0, 5, 5, 6, 6, 8 } },       // 2 to 3
	{ DrRungQuiet,  { 8, 7, 7, 8, 8, 10 } },      // 3 to 4
	{ DrRungQuiet,  { 10, 9, 9, 9, 9, 12 } },     // 4 and up
};
// After "Watch me!" the answer is already shown: glow and ring straight away, and it cannot score as Solo.
static const DrLadderProfile kDrGuided = { DrRungName, { 0, 0, 0, 0, 8, 10 } };
// Handed-out items (cast rolls, tweezers, the warm bottle) pop in glowing, so there is nothing to choose.
static const DrLadderProfile kDrItems = { DrRungGlow, { 0, 0, 0, 7, 7, 10 } };

DR_FN const DrLadderProfile *DrLadderFor(double reasonL) {
	return &kDrLadders[reasonL < 2 ? 0 : reasonL < 3 ? 1 : reasonL < 4 ? 2 : 3];
}

// Once the right tool is in her hand the hints are about where, or how many: ring, then the hand.
typedef enum { DrDoQuiet, DrDoRing, DrDoHand, DrDoCount } DrDoRung;
static const float kDrDoWait[DrDoCount] = { 8, 8, 10 };

typedef enum { DrSolo, DrHinted, DrMissed } DrOutcome;
typedef enum { DrChoosing, DrDoing } DrStage;

typedef struct {
	const DrVisit *v;
	int step;
	DrLadderProfile prof;
	DrStage stage;
	int rung;                // choosing: the ladder above
	int pickRung;            // the rung she was on when she picked the right tool
	int doRung;              // doing: 0 quiet, 1 ring and the words again, 2 the hand
	int wrongTools, wrongAims;
	bool guided;
} DrRun;

// What a rung does and says. say is empty when the rung is silent.
typedef struct { unsigned fx; int rung; bool wrong; DrLines say; } DrBeat;

DR_FN const DrStep *DrRunStep(const DrRun *r) { return &r->v->steps[r->step]; }
DR_FN bool DrIsTrayStep(const DrStep *s) { return s->tool < DrTrayCount; }

#pragma mark - Lines for each moment

DR_FN const char *DrPartName(int part) { return DrPartTable()[part].name; }

// What is wrong, in one short line (two for two bumps). partsDone says which bumps are already covered.
DR_FN void DrLinesSymptom(const DrVisit *v, int partsDone, DrLines *out) {
	const DrStep *st = &v->steps[0];
	switch (v->ailment) {
		case DrABump: {
			int first = 1;
			for (int k = 0; k < st->nparts; k++) {
				if (partsDone & (1 << k)) continue;
				if (first) DrAdd(out, "doctor_bump_%s", DrPartName(st->parts[k]));
				else DrAddJoined(out, "doctor_and_%s", DrPartName(st->parts[k]));
				first = 0;
			}
			break;
		}
		case DrABreak: DrAdd(out, v->limb < 2 ? "doctor_ail_break_arm" : "doctor_ail_break_leg"); break;
		default: DrAdd(out, "doctor_ail_%s", DrAilmentName(v->ailment)); break;
	}
}

// The question. One of a few, so a repeat visit does not sound recorded; the follow-up asks what is next.
DR_FN void DrLinesQuestion(const DrVisit *v, int step, DrRand rnd, DrLines *out) {
	if (step == 0) {
		if (rnd(2)) DrAdd(out, "doctor_q_help");
		else DrAdd(out, "doctor_q_needs_%s", DrAnimalTable()[v->animal].name);
		return;
	}
	if (v->ailment == DrAFever && rnd(2)) DrAdd(out, "doctor_q_fever");
	else DrAdd(out, "doctor_q_next");
}

DR_FN const char *DrItemClip(int tool) {
	return tool == DrCastRoll ? "doctor_item_cast" : tool == DrTweezers ? "doctor_item_tweezers" : "doctor_item_bottle";
}

// The patient still hurts: the line a wrong tool gets.
DR_FN void DrLinesStill(const DrVisit *v, int partsDone, DrLines *out) {
	const DrStep *st = &v->steps[0];
	if (v->ailment == DrABump) {
		for (int k = 0; k < st->nparts; k++)
			if (!(partsDone & (1 << k))) { DrAdd(out, "doctor_still_%s", DrPartName(st->parts[k])); return; }
		DrAdd(out, "doctor_still_%s", DrPartName(st->parts[0]));
		return;
	}
	DrAdd(out, "doctor_still_a_%s", v->ailment == DrABreak ? "break" : DrAilmentName(v->ailment));
}

// The clue (L3) and the name (L4) for a step's tool.
DR_FN void DrLinesClue(const DrStep *st, DrLines *out) {
	if (st->tool >= DrTrayCount) DrAdd(out, "%s", DrItemClip(st->tool));
	else DrAdd(out, "doctor_clue_%s", DrToolName(st->tool));
}
DR_FN void DrLinesName(const DrStep *st, DrLines *out) {
	if (st->tool >= DrTrayCount) DrAdd(out, "%s", DrItemClip(st->tool));
	else DrAdd(out, "doctor_try_%s", DrToolName(st->tool));
}

// The words that go with a rung. Idle: nothing at L2 (the wiggle speaks for itself). A wrong try: the
// patient says it still hurts first. Whatever comes last is the one question or instruction.
DR_FN void DrLinesRung(const DrRun *r, int partsDone, int rung, bool wrong, DrRand rnd, DrLines *out) {
	const DrStep *st = DrRunStep(r);
	switch (rung) {
		case DrRungReplay:
			if (wrong) DrLinesStill(r->v, partsDone, out);
			else DrLinesSymptom(r->v, partsDone, out);
			DrLinesQuestion(r->v, r->step, rnd, out);
			break;
		case DrRungWiggle:
			if (wrong) { DrLinesStill(r->v, partsDone, out); DrLinesQuestion(r->v, r->step, rnd, out); }
			break;
		case DrRungGlow:
			if (wrong) DrLinesStill(r->v, partsDone, out);
			DrLinesClue(st, out);
			break;
		case DrRungName: case DrRungHand:
			if (wrong) DrLinesStill(r->v, partsDone, out);
			DrLinesName(st, out);
			break;
		default: break;
	}
}

// Hints once the tool is chosen: where, or how many. Written for each kind of step.
DR_FN void DrLinesDoing(const DrRun *r, int partsDone, int counted, DrLines *out) {
	const DrStep *st = DrRunStep(r);
	int part = st->parts[0];
	if (st->nparts == 2 && (partsDone & 1)) part = st->parts[1];
	switch (st->kind) {
		case DrDose:
			if (r->doRung <= DrDoRing) {
				DrAdd(out, "doctor_tap_spoon");
				if (r->v->numberHeld) DrAdd(out, "doctor_spoons_%d", st->count);
			} else {
				DrAdd(out, "doctor_spoons_%d", st->count);
			}
			(void)counted;
			break;
		case DrDab: DrAdd(out, "doctor_dab_spots"); break;
		case DrFind:
			if (st->tool == DrXray) DrAdd(out, "doctor_scan_find");
			else DrAdd(out, r->wrongAims ? "doctor_nothing_here" : "doctor_scope_look");
			break;
		case DrWrap: DrAdd(out, "doctor_item_cast"); break;
		default:
			if (st->tool >= DrTrayCount) DrAdd(out, "%s", DrItemClip(st->tool));
			else if (part >= 0) DrAdd(out, "doctor_on_%s", DrPartName(part));
			else DrAdd(out, "doctor_look_glow");
			break;
	}
}

// Appends every line of `more`, keeping which ones join.
DR_FN void DrAppend(DrLines *out, const DrLines *more) {
	for (int i = 0; i < more->n && out->n < DR_MAXLINES; i++) {
		bool join = more->join[i] && out->n > 0;
		memcpy(out->clip[out->n], more->clip[i], sizeof out->clip[0]);
		out->join[out->n] = join;
		out->n++;
	}
}

#pragma mark - The ladder machine

DR_FN void DrRunBegin(DrRun *r, const DrVisit *v, int step, bool guided, DrBeat *start) {
	memset(r, 0, sizeof *r);
	r->v = v;
	r->step = step;
	const DrStep *st = &v->steps[step];
	r->guided = guided;
	r->prof = guided ? kDrGuided : DrIsTrayStep(st) ? *DrLadderFor(v->reasonL) : kDrItems;
	r->rung = r->prof.start;
	if (start) {
		memset(start, 0, sizeof *start);
		start->rung = r->rung;
		start->fx = kDrRungFx[r->rung];
	}
}

DR_FN int DrRungUp(int rung) { return rung < DrRungHand ? rung + 1 : DrRungHand; }

// Idle time since the last thing that happened. Climbs one rung when the wait for this one is up.
// Returns false when nothing happens yet.
DR_FN bool DrRunIdle(DrRun *r, double idle, int partsDone, int counted, DrRand rnd, DrBeat *out) {
	memset(out, 0, sizeof *out);
	if (r->stage == DrChoosing) {
		float w = r->prof.wait[r->rung];
		if (w <= 0 || idle < w) return false;
		r->rung = DrRungUp(r->rung);
		out->rung = r->rung;
		out->fx = kDrRungFx[r->rung];
		DrLinesRung(r, partsDone, r->rung, false, rnd, &out->say);
		return true;
	}
	if (idle < kDrDoWait[r->doRung]) return false;
	if (r->doRung < DrDoHand) r->doRung++;
	out->rung = r->doRung;
	out->fx = r->doRung >= DrDoHand ? DrFxRing | DrFxHand : DrFxRing;
	DrLinesDoing(r, partsDone, counted, &out->say);
	return true;
}

// A wrong tool: it did its pretend effect, and now the ladder moves up one rung.
DR_FN void DrRunWrongTool(DrRun *r, int partsDone, DrRand rnd, DrBeat *out) {
	memset(out, 0, sizeof *out);
	r->wrongTools++;
	r->rung = DrRungUp(r->rung);
	out->rung = r->rung;
	out->wrong = true;
	out->fx = kDrRungFx[r->rung];
	DrLinesRung(r, partsDone, r->rung, true, rnd, &out->say);
}

// The right tool, in the wrong place: what was touched, and where it is. A second miss shows the way.
DR_FN void DrRunWrongAim(DrRun *r, int touched, int partsDone, DrBeat *out) {
	memset(out, 0, sizeof *out);
	r->wrongAims++;
	if (r->doRung < DrDoHand) r->doRung++;
	out->rung = r->doRung;
	out->wrong = true;
	out->fx = r->wrongAims >= 2 ? DrFxRing | DrFxHand : DrFxRing;
	const DrStep *st = DrRunStep(r);
	int want = st->parts[0];
	if (st->nparts == 2 && (partsDone & 1)) want = st->parts[1];
	if (touched >= 0) DrAdd(&out->say, "doctor_thats_%s", DrPartName(touched));
	if (want >= 0) DrAdd(&out->say, "doctor_find_%s", DrPartName(want));
}

// The ear light in the wrong ear: nothing in there. The ring on the right ear comes on the second miss,
// the hand on the third.
DR_FN void DrRunWrongSide(DrRun *r, DrBeat *out) {
	memset(out, 0, sizeof *out);
	r->wrongAims++;
	if (r->doRung < DrDoHand) r->doRung++;
	out->rung = r->doRung;
	out->wrong = true;
	out->fx = r->wrongAims >= 3 ? DrFxRing | DrFxHand : r->wrongAims == 2 ? DrFxRing : 0;
	DrAdd(&out->say, "doctor_nothing_here");
}

// She picked up the tool this step needs. Said once: where it goes (a plaster: "On my knee!"), or how
// to use it. The score for choosing is fixed here, by how far up the ladder she was.
DR_FN bool DrRunPicked(DrRun *r, DrBeat *out) {
	memset(out, 0, sizeof *out);
	if (r->stage == DrDoing) return false;
	r->stage = DrDoing;
	r->pickRung = r->rung;
	const DrStep *st = DrRunStep(r);
	if (st->kind == DrUse && st->tool < DrTrayCount && st->nparts == 1 && st->parts[0] >= 0)
		DrAdd(&out->say, "doctor_on_%s", DrPartName(st->parts[0]));
	else if (st->kind == DrDab) DrAdd(&out->say, "doctor_dab_spots");
	return out->say.n > 0;
}

// Solo if she chose before L2, Hinted after, Missed if the hand showed it. A step that opens on L2 or
// higher (low doctor.reason, or right after "Watch me!") counts what the level gave as no hint, but
// the hand is always a miss and a guided step is never Solo.
DR_FN DrOutcome DrRunReasonOutcome(const DrRun *r) {
	if (r->pickRung >= DrRungHand) return DrMissed;
	if (r->guided) return DrHinted;
	int free = r->prof.start > DrRungReplay ? r->prof.start : DrRungReplay;
	return r->pickRung <= free ? DrSolo : DrHinted;
}
DR_FN bool DrRunShown(const DrRun *r) { return r->pickRung >= DrRungHand || r->doRung >= DrDoHand; }
// Where (body) and how many (count): hinted by any help once the tool was chosen, missed by the hand.
DR_FN DrOutcome DrRunDoingOutcome(const DrRun *r, bool aimMistakesCount) {
	if (DrRunShown(r)) return DrMissed;
	if (r->guided || r->doRung >= DrDoRing || (aimMistakesCount && r->wrongAims > 0)) return DrHinted;
	return DrSolo;
}

#pragma mark - The door, arriving, and a step done

// Seconds, so the scene and the transcript printer agree: the door opens a crack and the patient peeks
// in after the knock; the helper speaks once it is in view; the hop to the bed takes this long after a tap.
static const double kDrKnockToPeek = 0.75, kDrDoorSpeechAt = 1.2, kDrHopSecs = 2.4, kDrArriveLead = 0.15;
// How long the hand takes to show one tap, or the way twice (handFrom:to:times: in EGDoctorVisit.m).
static const double kDrHandOneSecs = 2.9, kDrHandTwiceSecs = 4.8;

// The knock, who is at the door, what to do. When she waits, just the instruction again.
DR_FN void DrLinesDoor(bool again, DrLines *out) {
	if (!again) DrAdd(out, "doctor_door_knock");
	DrAdd(out, "doctor_door_tap");
}
// What the door does while she waits: idle seconds before each stage. The hand taps the door, then a
// knock, then the hand again, and last the patient lets itself in (nothing here is a dead end).
typedef enum { DrPeekHand, DrPeekKnock, DrPeekHandAgain, DrPeekEnter, DrPeekStages } DrPeekStage;
static const float kDrPeekWait[DrPeekStages] = { 5, 8, 8, 8 };

// Arriving: a greeting, the symptom and the question, never more than three lines. A symptom of two
// lines (two bumps) skips the greeting. A step that is about to be demonstrated skips the question,
// because the demo does the telling.
DR_FN void DrLinesArrival(const DrVisit *v, bool demo, DrRand rnd, DrLines *out) {
	DrLines sym = { 0 };
	DrLinesSymptom(v, 0, &sym);
	if (sym.n == 1) {
		if (v->nervous) DrAdd(out, "doctor_hello_scared");
		else DrAdd(out, "doctor_hello_%d", 1 + (int)rnd(2));
	}
	DrAppend(out, &sym);
	if (!demo && DrIsTrayStep(&v->steps[0])) DrLinesQuestion(v, 0, rnd, out);
}

// What the patient or the helper says when a step is done. castColor: the roll that was used.
DR_FN void DrLinesReaction(const DrVisit *v, int step, int castColor, DrRand rnd, DrLines *out) {
	const DrStep *st = &v->steps[step];
	switch (st->tool) {
		case DrPlaster: case DrTissue: DrAdd(out, "doctor_better_%d", 1 + (int)rnd(3)); break;
		case DrThermo: if (v->ailment == DrAFever) DrAdd(out, "doctor_hot_reading"); break;
		case DrSteth: DrAdd(out, "doctor_gurgle"); break;
		case DrWarmBottle: DrAdd(out, "doctor_tummy_better"); break;
		case DrXray: DrAdd(out, "doctor_found_crack"); break;
		case DrCastRoll: DrAdd(out, "doctor_cast_%s", kCastColors[castColor % 6]); break;
		case DrScope: DrAdd(out, "doctor_ladybird"); break;
		case DrTweezers: DrAdd(out, "doctor_ladybird_gone"); break;
		case DrMedicine: DrAdd(out, "doctor_got_%d", st->count); break;
		case DrCream: DrAdd(out, "doctor_gone_%d", st->count); break;
		default: break;
	}
}

// Step `done` is finished and another follows: the reaction, then a question (a tray tool) or the
// instruction (a handed-out item, which is already glowing). The rare brave beat rides on the
// reaction. With a demo next, the demo does the telling.
DR_FN void DrLinesNext(const DrVisit *v, int done, int castColor, bool brave, bool demoNext, DrRand rnd, DrLines *out) {
	DrLinesReaction(v, done, castColor, rnd, out);
	if (brave) DrAdd(out, "doctor_brave");
	if (demoNext) return;
	const DrStep *nx = &v->steps[done + 1];
	if (DrIsTrayStep(nx)) DrLinesQuestion(v, done + 1, rnd, out);
	else DrAdd(out, "%s", DrItemClip(nx->tool));
}

// The last step is done: the reaction, thanks (or the brave beat) and goodbye.
DR_FN void DrLinesFinish(const DrVisit *v, int done, int castColor, bool brave, DrRand rnd, DrLines *out) {
	DrLinesReaction(v, done, castColor, rnd, out);
	if (brave) DrAdd(out, "doctor_brave");
	else DrAdd(out, "doctor_thanks_%d", 1 + (int)rnd(3));
	DrAdd(out, "doctor_bye_%d", 1 + (int)rnd(2));
}

// The bottle is docked: how many spoons, and how to give them. At the top of the count ladder the
// number is not said until she asks; she reads it from the bottle.
DR_FN void DrLinesDock(const DrVisit *v, int step, DrLines *out) {
	if (v->numberHeld) { DrAdd(out, "doctor_readbottle"); return; }
	DrAdd(out, "doctor_spoons_%d", v->steps[step].count);
	DrAdd(out, "doctor_tap_spoon");
}

// "Watch me!" names the kind of step a demo teaches; items that need none give NULL.
DR_FN const char *DrDemoName(int tool) {
	switch (tool) {
		case DrPlaster: return "plaster";
		case DrTissue: return "tissue";
		case DrThermo: return "thermo";
		case DrSteth: return "steth";
		case DrMedicine: return "dose";
		case DrCream: return "dab";
		case DrXray: return "xray";
		case DrScope: return "scope";
		default: return NULL;
	}
}

// "Watch me!" and what the hand shows.
DR_FN void DrLinesDemo(int tool, DrLines *out) {
	const char *k = DrDemoName(tool);
	if (k) DrAdd(out, "doctor_demo_%s", k);
}

#endif

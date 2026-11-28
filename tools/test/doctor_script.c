// Host-side checks and transcript printer for the Doctor script (Sources/Play/EGDoctorScript.h).
// Run through tools/test_doctor.sh:
//   doctor_script <doctor.txt> <sounds dir>                       the checks
//   doctor_script <doctor.txt> <sounds dir> --script [filters]    a transcript of sample visits
// Filters: --ailment bump|sniffles|fever|spots|tummy|break|ear  --reason 1.2  --scenario quiet|wrong|quick|demo
//          --seed N
// A transcript walks one visit through the same functions the scene calls: the door, the arrival,
// the question and every rung of the ladder, with each line's speaker, text, start and end time (the
// real length of its WAV) and the gap before it. "Burst" is the lines said in one go.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "EGDoctorScript.h"

#define MAXV 700
static struct { char name[48]; char text[96]; bool patient; double len; bool haveWav; } gV[MAXV];
static int gNV, gFailures;
static const char *gSounds;
static unsigned gSeed = 12345;

static unsigned rnd(unsigned n) {
	gSeed ^= gSeed << 13; gSeed ^= gSeed >> 17; gSeed ^= gSeed << 5;
	return gSeed % n;
}

static void fail(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
static void fail(const char *fmt, ...) {
	if (gFailures++ < 40) {
		va_list ap;
		va_start(ap, fmt);
		fputs("FAIL ", stderr);
		vfprintf(stderr, fmt, ap);
		fputc('\n', stderr);
		va_end(ap);
	}
}

static int findV(const char *name) {
	for (int i = 0; i < gNV; i++) if (!strcmp(gV[i].name, name)) return i;
	return -1;
}

static void loadVoices(const char *path) {
	FILE *f = fopen(path, "r");
	if (!f) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
	char line[512];
	while (fgets(line, sizeof line, f) && gNV < MAXV) {
		if (strncmp(line, "doctor_", 7)) continue;
		line[strcspn(line, "\n")] = 0;
		char *name = strtok(line, "|"), *text = strtok(NULL, "|"), *opts = strtok(NULL, "|");
		if (!name || !text) continue;
		snprintf(gV[gNV].name, sizeof gV[gNV].name, "%s", name);
		snprintf(gV[gNV].text, sizeof gV[gNV].text, "%s", text);
		gV[gNV].patient = opts && strstr(opts, "pitch=1.18");
		char wav[512];
		snprintf(wav, sizeof wav, "%s/vo_%s.wav", gSounds, name);
		FILE *w = fopen(wav, "rb");
		if (w) {
			fseek(w, 0, SEEK_END);
			long bytes = ftell(w);
			fclose(w);
			gV[gNV].len = bytes > 44 ? (bytes - 44) / 44100.0 : 0;   // 22.05 kHz, 16-bit mono
			gV[gNV].haveWav = true;
		}
		for (int i = 0; i < gNV; i++) if (!strcmp(gV[i].name, name)) { fprintf(stderr, "two lines named %s\n", name); exit(2); }
		gNV++;
	}
	fclose(f);
}

static double lenOf(const char *clip, void *ctx) {
	(void)ctx;
	int i = findV(clip);
	return i >= 0 && gV[i].haveWav ? gV[i].len : 1.0;
}

#pragma mark - Simulating a visit

typedef enum { ScnQuick, ScnWrong, ScnQuiet, ScnDemo } Scenario;
static const char *const kScn[] = { "quick", "wrong", "quiet", "demo" };

typedef struct {
	bool print;
	DrSpeech sp;
	DrSpoken log[512];
	int maxBurst, events, bursts3plus;
	int rungsSeen;          // bit per rung reached by idle time
	bool handShown;
	DrOutcome reasonOutcome[2];
	int nreason;
	double endTime;
} Sim;

static void pr(const Sim *s, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
static void pr(const Sim *s, const char *fmt, ...) {
	if (!s->print) return;
	va_list ap;
	va_start(ap, fmt);
	vprintf(fmt, ap);
	va_end(ap);
}

// One event: the lines are queued the way the scene queues them. expectsAsk: she is meant to act next,
// so the last line has to be the question or instruction.
static double say(Sim *s, const char *what, double now, double after, const DrLines *l, bool expectsAsk) {
	double starts[DR_MAXLINES];
	int from = s->sp.nlog;
	double prevEnd = s->sp.haveLast ? s->sp.endAt : -1;
	DrSpeechSay(&s->sp, now, after, l, lenOf, NULL, starts);
	s->events++;
	if (l->n > s->maxBurst) s->maxBurst = l->n;
	if (l->n > 3) { s->bursts3plus++; fail("%s says %d lines in one go", what, l->n); }
	if (expectsAsk && l->n) {
		DrClipInfo li = DrClipInfoFor(l->clip[l->n - 1]);
		if (li.role != DrAsk) fail("%s ends on %s, which is not a question or instruction", what, l->clip[l->n - 1]);
	}
	pr(s, "  -- %s (%d line%s)\n", what, l->n, l->n == 1 ? "" : "s");
	for (int i = from; i < s->sp.nlog; i++) {
		const DrSpoken *sp = &s->sp.log[i];
		double gap = prevEnd < 0 ? 0 : sp->start - prevEnd;
		int vi = findV(sp->clip);
		pr(s, "  %7.2f %6.2f  gap %4.2f  %-7s %s\n", sp->start, sp->end, gap, sp->info.voice == DrPatient ? "patient" : "helper",
			vi >= 0 ? gV[vi].text : sp->clip);
		prevEnd = sp->end;
	}
	for (int i = 0; i < l->n; i++) if (starts[i] < 0) pr(s, "          dropped (channel busy): %s\n", l->clip[i]);
	return s->sp.haveLast ? s->sp.endAt : now;
}

static void fx(Sim *s, double t, unsigned f, const char *extra) {
	static const struct { unsigned bit; const char *what; } names[] = { { DrFxReplay, "symptom replays" }, { DrFxWiggle, "tool wiggles" },
		{ DrFxGlow, "tool glows" }, { DrFxRing, "target ring" }, { DrFxHand, "hand shows the way" } };
	char buf[160] = "";
	for (unsigned i = 0; i < sizeof names / sizeof *names; i++)
		if (f & names[i].bit) { strcat(buf, buf[0] ? ", " : ""); strcat(buf, names[i].what); }
	if (buf[0] || extra) pr(s, "  %7.2f                 ~ %s%s%s\n", t, buf, buf[0] && extra ? ", " : "", extra ? extra : "");
	if (f & DrFxHand) s->handShown = true;
}

static const char *outcomeName(DrOutcome o) { return o == DrSolo ? "Solo" : o == DrHinted ? "Hinted" : "Missed"; }

// Wait on the ladder, doing nothing, until `rungWanted` (or the wait runs out) and return the time.
static double idleOn(Sim *s, DrRun *r, double t, int partsDone, int rungWanted) {
	int guard = 0;
	while (guard++ < 12) {
		double w = r->stage == DrChoosing ? r->prof.wait[r->rung] : kDrDoWait[r->doRung];
		if (r->stage == DrChoosing && r->rung >= rungWanted) break;
		if (w <= 0) break;
		double start = s->sp.haveLast && s->sp.endAt > t ? s->sp.endAt : t;
		double at = start + w;
		DrBeat b;
		if (!DrRunIdle(r, w, partsDone, 0, rnd, &b)) break;
		DrSpeechHush(&s->sp, at);
		s->rungsSeen |= 1 << b.rung;
		char what[80];
		snprintf(what, sizeof what, "idle %.0f s -> %s", w, r->stage == DrChoosing ? kDrRungName[b.rung] : "doing");
		if (b.say.n) t = say(s, what, at, 0, &b.say, true);
		else { pr(s, "  -- %s (silent)\n", what); t = at; }
		fx(s, at, b.fx, NULL);
		if (b.fx & DrFxHand) t += 0.2 + kDrHandTwiceSecs;      // the hand is on screen; the wait starts after it
	}
	return t;
}

// Walks one visit. The door, the hop, the arrival, then each step: the question and the ladder.
static void simVisit(Sim *s, int ailment, int animal, double reasonL, Scenario scn, int part) {
	DrVisit v;
	DrBuildVisit(&v, ailment, animal, 1.0, 3, reasonL, rnd);
	v.nervous = false;
	if (part >= 0 && ailment == DrABump) { v.steps[0].parts[0] = part; v.steps[0].nparts = 1; }
	if (ailment == DrAFever) v.steps[1].count = 3;
	memset(&s->sp, 0, sizeof s->sp);
	s->sp.log = s->log;
	s->sp.logCap = 512;
	s->rungsSeen = 0;
	s->handShown = false;
	s->nreason = 0;
	double t = 0;
	pr(s, "== %s, %s patient, reason %.1f, scenario %s\n", DrAilmentName(ailment), DrAnimalTable()[animal].name, reasonL, kScn[scn]);
	pr(s, "  %7.2f                 ~ knock, door wobbles and glows softly\n", t);

	// The door.
	DrLines door = { 0 };
	DrLinesDoor(false, &door);
	t = say(s, "door", 0, kDrDoorSpeechAt, &door, true);
	double tapAt;
	if (scn == ScnQuick || scn == ScnWrong) {
		tapAt = t + 2;
	} else {
		double at = t + kDrPeekWait[DrPeekHand];
		DrLines again = { 0 };
		DrLinesDoor(true, &again);
		pr(s, "  %7.2f                 ~ hand taps the door (%.1f s)\n", at, kDrHandOneSecs);
		t = say(s, "door, idle: the hand showed, the question repeats", at, kDrHandOneSecs, &again, true);
		tapAt = t + 2;
	}
	pr(s, "  %7.2f                 ~ she taps the door\n", tapAt);
	DrSpeechHush(&s->sp, tapAt);
	DrLines ci = { 0 };
	DrAdd(&ci, "doctor_comein");
	say(s, "come in", tapAt, 0, &ci, false);
	double arriveAt = tapAt + kDrHopSecs;
	pr(s, "  %7.2f                 ~ the patient has hopped to the bed\n", arriveAt);

	// The arrival.
	bool demo = scn == ScnDemo;
	DrLines arr = { 0 };
	DrLinesArrival(&v, demo, rnd, &arr);
	t = say(s, demo ? "arrival (first time: no question, the demo comes next)" : "arrival", arriveAt, kDrArriveLead, &arr, !demo);
	DrRun run;
	DrBeat beat;
	int partsDone = 0;
	for (int step = 0; step < v.nsteps; step++) {
		const DrStep *st = &v.steps[step];
		bool guided = demo && step == 0 && DrDemoName(st->tool);
		if (guided) {
			DrLines dm = { 0 };
			DrLinesDemo(st->tool, &dm);
			double dt = say(s, "demo", t + 1.0, 0, &dm, false);
			pr(s, "  %7.2f                 ~ the hand shows how, 4 s\n", dt + 0.3);
			DrLines yt = { 0 };
			DrAdd(&yt, "doctor_yourturn");
			t = say(s, "your turn", dt + 4.0, 0, &yt, true);
		}
		DrRunBegin(&run, &v, step, guided, &beat);
		fx(s, t, beat.fx, NULL);
		double quiet = t;
		const char *how = scn == ScnQuiet ? "waits" : scn == ScnWrong ? "wrong tool first" : "picks the right tool";
		pr(s, "  %7.2f                 . step %d (%s), then quiet; she %s\n", quiet, step + 1, DrToolName(st->tool), how);
		double pickAt;
		if (scn == ScnQuiet && DrIsTrayStep(st)) {
			t = idleOn(s, &run, t, partsDone, DrRungHand);
			pickAt = t + 3;
		} else if (scn == ScnWrong && DrIsTrayStep(st) && !guided) {
			double dropAt = quiet + 3;
			pr(s, "  %7.2f                 ~ she drops the wrong tool (its pretend effect plays, 1.5 s)\n", dropAt);
			DrSpeechHush(&s->sp, dropAt);
			DrRunWrongTool(&run, partsDone, rnd, &beat);
			t = say(s, "wrong tool", dropAt, 1.5 + 0.2, &beat.say, true);
			fx(s, dropAt + 1.7, beat.fx, NULL);
			s->rungsSeen |= 1 << beat.rung;
			pickAt = t + 3;
		} else {
			pickAt = quiet + 2;
		}
		pr(s, "  %7.2f                 ~ she picks up the right tool\n", pickAt);
		DrSpeechHush(&s->sp, pickAt);
		if (DrIsTrayStep(st) && s->nreason < 2) {
			if (DrRunPicked(&run, &beat)) t = say(s, "picked up: where", pickAt, 0, &beat.say, true);
			s->reasonOutcome[s->nreason++] = DrRunReasonOutcome(&run);
			pr(s, "                          score for choosing: %s (reached %s)\n", outcomeName(DrRunReasonOutcome(&run)), kDrRungName[run.pickRung]);
		}
		if (st->kind == DrDose) {
			DrLines dk = { 0 };
			DrLinesDock(&v, step, &dk);
			pr(s, "  %7.2f                 ~ the bottle docks\n", pickAt + 1.0);
			t = say(s, "bottle docked", pickAt + 1.0, 0, &dk, true);
			double spoons = t + 2 + st->count * 1.4;
			pr(s, "  %7.2f                 ~ she taps %d times, counting aloud\n", spoons, st->count);
			t = spoons;
		}
		double doneAt = (s->sp.haveLast && s->sp.endAt > pickAt ? s->sp.endAt : pickAt) + 2.5;
		if (st->kind == DrDose && t > doneAt) doneAt = t;
		pr(s, "  %7.2f                 ~ the tool does the job\n", doneAt);
		DrSpeechHush(&s->sp, doneAt);
		bool last = step == v.nsteps - 1;
		DrLines out = { 0 };
		if (last) DrLinesFinish(&v, step, 0, false, rnd, &out);
		else DrLinesNext(&v, step, 0, false, false, rnd, &out);
		t = say(s, last ? "done: the last step" : "done: reaction, then the next step", doneAt, 0.2, &out, !last);
		partsDone = 0;
		if (!last) pr(s, "  %7.2f                 . quiet\n", t);
	}
	s->endTime = t;
	pr(s, "  max burst %d line%s; ", s->maxBurst, s->maxBurst == 1 ? "" : "s");
	double talking = 0;
	for (int i = 0; i < s->sp.nlog; i++) if (!s->sp.log[i].dropped) talking += s->sp.log[i].end - s->sp.log[i].start;
	pr(s, "speech %.1f s of %.1f s\n\n", talking, t);

	// Nothing may overlap, and the gap after a line is at least the one its speakers call for.
	const DrSpoken *prev = NULL;
	for (int i = 0; i < s->sp.nlog; i++) {
		const DrSpoken *c = &s->sp.log[i];
		if (c->dropped) continue;
		if (prev) {
			double need = DrGap(prev->info.voice, c->info.voice, false);
			double got = c->start - prev->end;
			if (got + 1e-6 < kDrGapJoin) fail("%s starts %.2f s after %s", c->clip, got, prev->clip);
			if (prev->info.voice != c->info.voice && got + 1e-6 < need) fail("speaker change %s -> %s only %.2f s apart", prev->clip, c->clip, got);
		}
		prev = c;
	}
}

#pragma mark - Checks

static void collect(const DrLines *l, bool *seen) {
	for (int i = 0; i < l->n; i++) {
		int vi = findV(l->clip[i]);
		if (vi < 0) { fail("missing voice clip %s", l->clip[i]); continue; }
		if (!gV[vi].haveWav) fail("no WAV for %s", l->clip[i]);
		if (seen) seen[vi] = true;
		DrClipInfo ci = DrClipInfoFor(l->clip[i]);
		if (!ci.known) fail("clip %s is not in DrClipInfoFor", l->clip[i]);
		else if ((ci.voice == DrPatient) != gV[vi].patient) fail("%s: the script says %s speaks it, doctor.txt tunes it for the %s", l->clip[i],
			ci.voice == DrPatient ? "the patient" : "the helper", gV[vi].patient ? "patient" : "helper");
	}
}

// Every clip any builder can ask for exists, has a WAV, and is spoken by the voice the script says.
static void checkClipsExist(bool *seen) {
	char b[64];
	DrLines l;
	for (int n = 1; n <= kMaxCount; n++) {
		l = (DrLines){ 0 }; DrAdd(&l, "%s", DrClipN(b, sizeof b, "n", n)); DrAdd(&l, "%s", DrClipN(b, sizeof b, "spoons", n)); DrAdd(&l, "%s", DrClipN(b, sizeof b, "got", n));
		collect(&l, seen);
	}
	for (int n = 1; n <= 10; n++) { l = (DrLines){ 0 }; DrAdd(&l, "%s", DrClipN(b, sizeof b, "gone", n)); collect(&l, seen); }
	for (int p = 0; p < DrPartCount; p++) {
		static const char *const kinds[] = { "bump", "and", "still", "on", "thats", "find", "name" };
		for (unsigned k = 0; k < sizeof kinds / sizeof *kinds; k++) { l = (DrLines){ 0 }; DrAdd(&l, "%s", DrClip(b, sizeof b, kinds[k], DrPartName(p))); collect(&l, seen); }
	}
	static const char *const fixed[] = { "doctor_heartbeat", "doctor_tickle", "doctor_yummy", "doctor_cool_cream", "doctor_aaah", "doctor_temp_ok",
		"doctor_bones", "doctor_look_glow", "doctor_chart_full", "doctor_nothing_here", "doctor_scope_look", "doctor_scan_find",
		"doctor_door_knock", "doctor_door_tap", "doctor_comein", "doctor_yourturn", "doctor_dab_spots", "doctor_tap_spoon",
		"doctor_readbottle", "doctor_brave", "doctor_hello_1", "doctor_hello_2", "doctor_hello_scared" };
	for (unsigned i = 0; i < sizeof fixed / sizeof *fixed; i++) { l = (DrLines){ 0 }; DrAdd(&l, "%s", fixed[i]); collect(&l, seen); }
	for (int t = 0; t < DrToolCount; t++) {
		DrStep st = { DrUse, t, 1, { DrKnee, -1 }, 3 };
		l = (DrLines){ 0 }; DrLinesClue(&st, &l); DrLinesName(&st, &l);
		if (DrDemoName(t)) DrLinesDemo(t, &l);
		collect(&l, seen);
	}
	// Everything the builders can say, over many visits at every level and both ladders' rungs.
	for (int i = 0; i < 12000; i++) {
		DrVisit v;
		int a = (int)rnd(DrAilmentCount);
		double reason = 1 + rnd(40) / 10.0;
		DrBuildVisit(&v, a, (int)rnd(DrAnimalCount), 1 + rnd(40) / 10.0, 1 + rnd(90) / 10.0, reason, rnd);
		v.nervous = rnd(4) == 0;
		int cast = (int)rnd(6);
		bool demo = rnd(3) == 0;
		l = (DrLines){ 0 }; DrLinesArrival(&v, demo, rnd, &l); collect(&l, seen);
		for (int s = 0; s < v.nsteps; s++) {
			l = (DrLines){ 0 };
			if (s == v.nsteps - 1) DrLinesFinish(&v, s, cast, v.nervous, rnd, &l);
			else DrLinesNext(&v, s, cast, v.nervous, demo, rnd, &l);
			collect(&l, seen);
			if (v.steps[s].kind == DrDose) { l = (DrLines){ 0 }; DrLinesDock(&v, s, &l); collect(&l, seen); }
			for (int guided = 0; guided < 2; guided++) {
				DrRun r;
				DrBeat b2;
				for (int pd = 0; pd < 2; pd++) {
					DrRunBegin(&r, &v, s, guided, &b2);
					for (int rung = 0; rung < DrRungCount; rung++) {
						l = (DrLines){ 0 }; DrLinesRung(&r, pd, rung, false, rnd, &l); collect(&l, seen);
						l = (DrLines){ 0 }; DrLinesRung(&r, pd, rung, true, rnd, &l); collect(&l, seen);
					}
					for (int dr = 0; dr < DrDoCount; dr++) { r.doRung = dr; l = (DrLines){ 0 }; DrLinesDoing(&r, pd, 0, &l); collect(&l, seen); }
					DrRunWrongAim(&r, (int)rnd(DrPartCount), pd, &b2); collect(&b2.say, seen);
					DrRunPicked(&r, &b2); collect(&b2.say, seen);
				}
			}
		}
	}
}

static void checkLadderTable(void) {
	// Low levels start higher with short waits; high levels start quiet and wait 8 to 12 s on L0.
	for (int i = 1; i < 4; i++) {
		if (kDrLadders[i].start > kDrLadders[i - 1].start) fail("ladder row %d starts higher than row %d", i, i - 1);
		int s0 = kDrLadders[i - 1].start, s1 = kDrLadders[i].start;
		if (kDrLadders[i].wait[s1] < kDrLadders[i - 1].wait[s0]) fail("ladder row %d waits less than row %d on its first rung", i, i - 1);
	}
	if (kDrLadders[0].start != DrRungWiggle || kDrLadders[1].start != DrRungReplay) fail("low rows should open on L2, L1");
	for (int i = 2; i < 4; i++) {
		if (kDrLadders[i].start != DrRungQuiet) fail("high row %d should open on L0", i);
		if (kDrLadders[i].wait[DrRungQuiet] < 8 || kDrLadders[i].wait[DrRungQuiet] > 10) fail("row %d waits %.0f s on L0, want 8 to 10", i, kDrLadders[i].wait[0]);
	}
	for (int i = 0; i < 4; i++) for (int r = kDrLadders[i].start; r < DrRungCount; r++)
		if (kDrLadders[i].wait[r] <= 0) fail("ladder row %d has no wait on rung %d", i, r);
	// A step the hand can always finish: even a child who never acts reaches L5 within a minute.
	for (int i = 0; i < 4; i++) {
		double sum = 0;
		for (int r = kDrLadders[i].start; r < DrRungHand; r++) sum += kDrLadders[i].wait[r];
		if (sum > 60) fail("ladder row %d takes %.0f s to show the hand", i, sum);
	}
	double ds = kDrDoWait[0] + kDrDoWait[1];
	if (ds > 25) fail("the doing ladder takes %.0f s to show the hand", ds);
}

static void checkScoring(void) {
	DrVisit v;
	DrBuildVisit(&v, DrABump, DrBunny, 1, 3, 1, rnd);
	for (int row = 0; row < 4; row++) {
		for (int pickRung = 0; pickRung < DrRungCount; pickRung++) {
			DrRun r;
			DrBeat b;
			v.reasonL = row + 1.0;
			DrRunBegin(&r, &v, 0, false, &b);
			if (pickRung < r.prof.start) continue;
			r.rung = pickRung;
			DrRunPicked(&r, &b);
			DrOutcome o = DrRunReasonOutcome(&r);
			int free = r.prof.start > DrRungReplay ? r.prof.start : DrRungReplay;
			DrOutcome want = pickRung >= DrRungHand ? DrMissed : pickRung <= free ? DrSolo : DrHinted;
			if (o != want) fail("row %d picked on %s scores %s, want %s", row, kDrRungName[pickRung], outcomeName(o), outcomeName(want));
			if (pickRung < DrRungWiggle && o != DrSolo) fail("choosing before L2 must be Solo (row %d, %s)", row, kDrRungName[pickRung]);
		}
	}
	DrRun g;
	DrBeat b;
	DrRunBegin(&g, &v, 0, true, &b);
	DrRunPicked(&g, &b);
	if (DrRunReasonOutcome(&g) == DrSolo) fail("a step right after the demo scored Solo");
}

// The speech queue's promises, on made-up lines.
static void checkQueue(void) {
	DrSpeech q;
	memset(&q, 0, sizeof q);
	DrSpoken log[32];
	q.log = log;
	q.logCap = 32;
	DrLines l = { 0 };
	DrAdd(&l, "doctor_q_help");                  // helper, Ask
	DrSpeechSay(&q, 0, 0, &l, lenOf, NULL, NULL);
	double askEnd = q.endAt;
	l = (DrLines){ 0 };
	DrAdd(&l, "doctor_tickle");                  // patient, Chat: dropped while the question plays
	double st[DR_MAXLINES];
	DrSpeechSay(&q, 0.5, 0, &l, lenOf, NULL, st);
	if (st[0] >= 0 || q.endAt != askEnd) fail("incidental line was queued behind a question");
	l = (DrLines){ 0 };
	DrAdd(&l, "doctor_still_knee");              // patient, Say: waits, with a speaker-change gap
	DrSpeechSay(&q, 0.5, 0, &l, lenOf, NULL, st);
	if (fabs(st[0] - (askEnd + kDrGapSpeaker)) > 1e-6) fail("a change of speaker waited %.2f s, want %.2f", st[0] - askEnd, kDrGapSpeaker);
	l = (DrLines){ 0 };
	DrAdd(&l, "doctor_bump_knee");
	DrAddJoined(&l, "doctor_and_chin");
	DrAdd(&l, "doctor_on_elbow");
	DrSpeechHush(&q, 10);
	double e0 = q.endAt;
	DrSpeechSay(&q, 20, 0, &l, lenOf, NULL, st);
	if (fabs(st[1] - (st[0] + lenOf("doctor_bump_knee", NULL) + kDrGapJoin)) > 1e-6) fail("joined clips are not %.2f s apart", kDrGapJoin);
	if (fabs(st[2] - (st[1] + lenOf("doctor_and_chin", NULL) + kDrGapSentence)) > 1e-6) fail("separate sentences are not %.2f s apart", kDrGapSentence);
	if (st[0] != 20) fail("an idle channel delayed the first line (%.2f)", st[0]);
	(void)e0;
	// A hush cancels what has not started but never cuts the line that is playing.
	memset(&q, 0, sizeof q);
	l = (DrLines){ 0 };
	DrAdd(&l, "doctor_q_help"); DrAdd(&l, "doctor_clue_plaster");
	DrSpeechSay(&q, 0, 0, &l, lenOf, NULL, st);
	DrSpeechHush(&q, st[0] + 0.1);
	if (fabs(q.endAt - (st[0] + lenOf("doctor_q_help", NULL))) > 1e-6) fail("hush cut the playing line or kept the pending one");
	l = (DrLines){ 0 };
	DrAdd(&l, "doctor_still_knee");
	double after[DR_MAXLINES];
	DrSpeechSay(&q, st[0] + 0.1, 0.2, &l, lenOf, NULL, after);
	if (after[0] < st[0] + lenOf("doctor_q_help", NULL) + kDrGapSpeaker - 1e-6) fail("a line started over the one still playing after a hush");
}

// Every sample visit, many times over, behaves: no burst above three lines, instructions last, a child
// who does nothing reaches the hand, and the same visit with a hand never takes longer than a minute a step.
static void checkVisits(void) {
	static Sim s;
	s.print = false;
	for (int i = 0; i < 1500; i++) {
		int a = (int)rnd(DrAilmentCount);
		double reason = 1 + rnd(40) / 10.0;
		Scenario scn = (Scenario)rnd(4);
		int bumpPart = a == DrABump ? (int)rnd(DrPartCount) : -1;
		simVisit(&s, a, (int)rnd(DrAnimalCount), reason, scn, bumpPart);
		if (scn == ScnQuiet && !s.handShown && s.nreason) {
			// A quiet child must have been shown the answer.
			fail("a quiet child never saw the hand (%s at %.1f)", DrAilmentName(a), reason);
		}
		if (s.maxBurst > 3) fail("burst of %d lines", s.maxBurst);
		if (s.endTime > 200) fail("a visit took %.0f s", s.endTime);
	}
}

#pragma mark - Main

static int ailmentByName(const char *n) {
	for (int a = 0; a < DrAilmentCount; a++) if (!strcmp(n, DrAilmentName(a))) return a;
	return -1;
}

int main(int argc, char **argv) {
	if (argc < 3) { fprintf(stderr, "usage: doctor_script doctor.txt soundsdir [--script ...]\n"); return 2; }
	gSounds = argv[2];
	loadVoices(argv[1]);
	if (argc > 3 && !strcmp(argv[3], "--script")) {
		int only = -1, scenario = -1;
		double reason = -1;
		for (int i = 4; i + 1 < argc; i += 2) {
			if (!strcmp(argv[i], "--ailment")) only = ailmentByName(argv[i + 1]);
			else if (!strcmp(argv[i], "--reason")) reason = atof(argv[i + 1]);
			else if (!strcmp(argv[i], "--scenario")) { for (int k = 0; k < 4; k++) if (!strcmp(argv[i + 1], kScn[k])) scenario = k; }
			else if (!strcmp(argv[i], "--seed")) gSeed = (unsigned)atoi(argv[i + 1]) | 1;
		}
		printf("Doctor transcript. Columns: start, end (s), gap since the last line, speaker, text.\n");
		printf("Gaps: %.2f s inside one sentence, %.2f s between sentences, %.2f s when the speaker changes.\n\n", kDrGapJoin, kDrGapSentence, kDrGapSpeaker);
		static Sim s;
		s.print = true;
		double reasons[2] = { 1.2, 4.2 };
		int nr = 2;
		if (reason >= 0) { reasons[0] = reason; nr = 1; }
		for (int a = 0; a < DrAilmentCount; a++) {
			if (only >= 0 && a != only) continue;
			int part = a == DrABump ? DrKnee : -1;
			if (scenario >= 0) {
				for (int r = 0; r < nr; r++) simVisit(&s, a, DrBunny, reasons[r], (Scenario)scenario, part);
				continue;
			}
			// Low reason: a wrong try first. High reason: she waits on every rung. And the first-time demo.
			if (reason < 0 || reason < 2) simVisit(&s, a, DrBunny, reason < 0 ? 1.2 : reason, ScnWrong, part);
			if (reason < 0 || reason >= 2) simVisit(&s, a, DrBunny, reason < 0 ? 4.2 : reason, ScnQuiet, part);
			if (reason < 0) simVisit(&s, a, DrBunny, 1.2, ScnDemo, part);
		}
		return gFailures ? 1 : 0;
	}
	checkQueue();
	checkLadderTable();
	checkScoring();
	static bool seen[MAXV];
	checkClipsExist(seen);
	checkVisits();
	if (gFailures) { fprintf(stderr, "%d failures\n", gFailures); return 1; }
	// Nothing in doctor.txt that nothing asks for: a line that no builder, and no literal in the scene,
	// can reach costs a WAV and a regeneration for nothing.
	for (int i = 0; i < gNV; i++) if (!seen[i]) fail("%s is in doctor.txt but nothing asks for it", gV[i].name);
	if (gFailures) { fprintf(stderr, "%d failures\n", gFailures); return 1; }
	printf("script OK (all %d clips are asked for, and play with the voice the script says)\n", gNV);
	return 0;
}

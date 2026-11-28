# Doctor: design note

Doctor is the clinic in Ember Play (bundle `com.ember.play`). Ember is 3. She can't read yet, counts
past ten, knows most colours and loves animals, snow and the sea. She plays doctor at home, so the
game is pretend play first. The teaching sits inside the play and never blocks it.

## What the research says

1. **Pretend play is the right form, but don't oversell it.** Lillard and colleagues reviewed the
   evidence and found little causal support for claims about creativity, intelligence or
   problem solving. They did find that pretend play may contribute to language, storytelling and
   self-regulation. So Doctor uses play as the setting and does not claim that play alone teaches.
   ([Lillard et al. 2013, Psychological Bulletin](https://pubmed.ncbi.nlm.nih.gov/22905949/))
2. **Medical play can make real visits less scary, with mixed evidence.** Play interventions
   reduced anxiety and negative feelings in hospitalised children in one randomised trial. A
   systematic review of pretend medical play found two studies with lower anxiety and two with
   better knowledge of healthcare, so the benefit is not guaranteed. We still keep the tone
   friendly: a patient can arrive scared, the tools are gentle ("That didn't hurt at all!"), and
   every visit ends well. The scared beat is rare (15 percent) and one line each way.
   ([Play interventions in hospitalised children, PMC4787017](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4787017/),
   [BMJ Open 2021 review of pretend medical play](https://doi.org/10.1136/bmjopen-2020-041506))
3. **Body-part words are not equally easy.** In 26 to 41 month olds, facial and broad body features
   were known best, and joints and small parts attached to bigger parts were known least, partly
   because caregivers name them less often. I found no published item-by-item order, so the
   ladder below applies that principle by judgement: big and facial parts first, then joints and
   neck, then the small parts.
   ([Camões-Costa, Erjavec & Horne 2011](https://research.monash.edu/en/publications/comprehension-and-production-of-body-part-labels-in-2-to-3-year-o/))
4. **Counting is not the same as knowing how many.** Many 2 to 4 year olds can recite counting
   words and still fail "give me three". Learning that the last number in a count tells the size of
   the set (the cardinal principle) comes later, between about 34 and 51 months. Medicine is a
   give-N task (three spoons, then stop), and spots are a counting task that ends with the total
   said aloud ("Three spots, all gone!").
   ([Sarnecka & Wright 2013](https://sites.socsci.uci.edu/~lpearl/courses/readings/SarneckaWright2013_ExactNumber.pdf))
5. **Show, then guide, then let go.** A new kind of step is demonstrated first, then tried with
   strong help, then done alone ("I do, we do, you do"). The details and sources are in
   `harbor.md` (findings 6 to 8) and apply unchanged: NSW gradual release of responsibility,
   most-to-least prompting, and fading the help as she succeeds.
6. **Big targets, kind feedback.** Children aged 2 to 3 can drag, and their errors come mostly from
   small drop targets, so every tool is at least 120 pt and a drop snaps to the nearest part.
   ([Nacher et al. 2015](https://riunet.upv.es/bitstream/handle/10251/64752/IJHCS-Nacher.pdf?sequence=2))

7. **Help that rises when she struggles and falls when she succeeds.** Wood, Bruner and Ross
   coined "scaffolding" for a tutor who simplifies the task, keeps the child interested, controls
   frustration and shows an idealised version of the act, with support that is temporary. Later work
   by Wood and colleagues turns it into a contingency rule: more help after a failure, less after a
   success. The 1978 study with young children found contingent tutoring got them through a hard
   construction task better than tutoring that did not follow the child. A recent preregistered
   replication reproduced the tutor-side result but not the gain in later independent solving, so
   treat it as a good way to run a session, not as a proven way to make her faster.
   ([Wood, Bruner & Ross 1976](https://pubmed.ncbi.nlm.nih.gov/932126/),
   [replication](https://research-portal.uu.nl/en/publications/what-it-takes-to-tutora-preregistered-direct-replication-of-the-s/))
8. **Hint ladders: the evidence is thin for three year olds.** The prompting literature is
   single-case studies, mostly of children with developmental delay or autism. Most-to-least prompting
   tends to give fewer errors, and adding a short wait before the prompt (time delay) helps. A
   systematic review of prompting for preschoolers with developmental delay found prompting
   worthwhile. None of this is a trial of a tablet game with typical three year olds, so the ladder is
   a design judgement. It borrows the one idea that is consistent: give help in small steps that the
   child can feel coming, and wait before each step.
   ([prompting for preschoolers with developmental delay](https://igi-global.com/chapter/a-systematic-review-of-the-use-of-prompting-for-preschoolers-with-developmental-delay/274226),
   [prompt fading review](https://pmc.ncbi.nlm.nih.gov/articles/PMC5118260))
9. **Minds-on, not fingers-on.** Hirsh-Pasek and colleagues call an app active when it asks for
   thinking, not tapping. A tool glowing at the start turns choosing into following. A question, then
   quiet, leaves the thinking to her. ([Hirsh-Pasek et al. 2015](https://www.psychologicalscience.org/publications/educational-apps.html))
10. **Slow, short speech.** Nineteen month olds recognised words better in a slow speaking rate. Doctor
    speaks at about 3 syllables a second (it was 3.7 to 4.2), one idea to a line, with the longest pause
    when the speaker changes. ([Song, Demuth & Morgan 2010](https://pmc.ncbi.nlm.nih.gov/articles/PMC2921436))

## A visit

1. **Knock.** A knock sounds, the door wobbles and pulses softly, and the patient peeks in from the
   corridor. The helper says "Knock, knock! Someone's at the door." and then "Tap the door!". Ember taps
   the door or the patient. If she does nothing for 5 s, the hand shows a tap and "Tap the door!" repeats.
   Then a knock, the hand again, and last the patient lets itself in. It is never a dead end.
2. **Hop in.** The patient hops to the bed, growing as it comes closer, and says one line of hello.
   A few patients (15 percent) say "I'm a bit scared" in that line, and later "That didn't hurt! I feel
   brave!".
3. **What is wrong.** One short line and an animation: it holds the bump, fans a hot face, scratches,
   sneezes, holds a rumbling tummy, cradles a hurt arm or leg, shakes its head at a tickly ear. Then
   the helper asks one question ("What will Doctor Ember do to help?", "What does Bunny need?") and it is
   quiet. Nothing glows yet.
4. **Treat.** She chooses a tool from the tray and the hint ladder helps only as much as she needs
   (below). Every tool works on every patient at any time (see Pretend first). The face brightens
   step by step: sad, worried, brave, happy.
5. **Better.** The patient thanks her, a sticker flies to the wall chart, it waves and hops out.
   The next one knocks.
6. **Chart.** Five stickers (one per patient, drawn as that animal's face) fill the chart. Then
   there is confetti, a cheer, the stickers dance, and the chart starts again. The chart is saved,
   and tapping it counts the stickers aloud.

There are no timers, no fail states and no words to read. Numerals appear only on the medicine label
and as the counted number pops up.

### Pretend first

Dropping any tool on the patient does something lovely, whatever the ailment:

| Tool | Always does |
|---|---|
| Stethoscope | Heartbeat ("Boom, boom! That's my heart!") on the body, a giggle and "That tickles!" on a limb |
| Thermometer | A gauge climbs with rising beeps and a ding, green when well, red with steam when feverish |
| Plasters | A plaster sticks where it is dropped (the helper names the part, "Knee!", only if nothing else answers the drop) |
| Medicine | A spoon to the mouth, a gulp and "Mmm, yummy!" |
| Cream | Blobs of cream wherever the tube is dragged |
| X-ray scanner | A window that follows the finger and shows the skeleton under it ("I can see your bones!") |
| Tissues | Honk at the nose, a giggle elsewhere |
| Ear light | A magnified ear, or the inside of the mouth ("Aaah!") |

Poking the patient (no tool) giggles and says the name of the part touched, which is free
vocabulary practice. The ailment only decides which uses also make the patient better.

## Ailments

An ailment is a short list of steps in `EGDoctorModel.h`; each step has a kind, a tool and a target.
The first eight tools are in the tray. Three items only appear when a step needs them (cast rolls,
tweezers, the warm bottle). They are the treatment that follows a diagnosis, so the tray stays at
eight.

| Ailment | Patient says | Steps | Teaches |
|---|---|---|---|
| Bump | "Ouch! My knee!" (or two bumps: "Ouch! My elbow!" "And my chin!") | plaster on the named part (one or two plasters) | body parts, tool choice |
| Sniffles | "Achoo! My nose is sniffly!" | tissue on the nose | nose, tool choice |
| Fever | "Ooh, I feel hot!" | thermometer, then N spoons of medicine | tool choice, counting out N |
| Spots | "Look! I have spots!" | cream on every spot, counting | counting |
| Tummy ache | "Ooh, my tummy hurts!" | stethoscope on the tummy, then the warm bottle | tool choice, tummy |
| Broken arm or leg | "Ouch! My arm hurts!" | x-ray finds the crack, then a cast in a colour she picks | tool choice, colours |
| Ladybird in the ear | "Something tickles my ear!" | ear light finds a ladybird, tweezers lift it out, it flies away | ear, looking carefully |

The first seven visits meet the ailments in this order (saved in `eg.doctor.seen`), then they come at
random, never the same one twice running. The patient is never the same animal twice running. The
seven patients are a teddy, bunny, puppy, kitten, duckling, baby elephant and penguin, drawn in
code from one body plan, so one skeleton and one set of part positions fit all of them. Each wears
a scarf, which is also what makes "neck" findable.

### Choosing a tool: the hint ladder

Nothing is a buzzer and nothing is lost. After the question it is quiet, and help climbs one rung at a
time, on idle time and on wrong tries. The table is in `EGDoctorScript.h` (`kDrLadders`); idle time, a
wrong tool and the score all read it, and the scene only plays the effects.

| Rung | What happens | Words |
|---|---|---|
| L0 | nothing | none |
| L1 | the symptom replays | the patient restates it, then the question again |
| L2 | the right tool wiggles once in the tray | none |
| L3 | a soft glow on the right tool | a clue by what it does: "Something to cover the bump?" |
| L4 | glow and a ring on the target | the name: "Try the plaster!" |
| L5 | the hand shows the way | the name again |

`doctor.reason` picks the row. Waits are idle seconds on a rung before the next one, counted after the
speech ends.

| doctor.reason | Starts on | Waits on L0, L1, L2, L3, L4, L5 (s) |
|---|---|---|
| below 2 | L2 | , , 4, 5, 5, 6 |
| 2 to 3 | L1 | , 5, 5, 6, 6, 8 |
| 3 to 4 | L0 | 8, 7, 7, 8, 8, 10 |
| 4 and up | L0 | 10, 9, 9, 9, 9, 12 |

A wrong tool still does its pretend effect, then the patient says it still hurts ("Hee hee! But my knee
still hurts.") and the ladder moves up one rung, with that rung's words after it. The right tool in the
wrong place ("That's my elbow!" then "Here's my knee!") rings the spot, and a second miss shows the
hand. Once the right tool is in her hand the patient says where ("On my knee!"), and after that the
hints are about where or how many: a ring and the words again after 8 s, then the hand after 8 more.
The ear light in the wrong ear says "Nothing in here. Try the other ear!". Handed-out items (cast
rolls, tweezers, the warm bottle) pop in glowing and are said once, so they open on L3.

Scoring (`doctor.reason`): Solo if the right tool is picked before L2, Hinted after, Missed if the hand
showed it. A step that opens on L2 or higher (the lowest levels, or right after "Watch me!") counts what
the level gave as free, so Solo is still possible at level 1, but the hand is always a miss and a step
after a demo is never Solo.

## Teaching: three skills

Each is an `EGSkill` (a handicap that rises on solo successes, falls faster on misses and settles near
70 percent solo). A scored trial reads the level once before it is built and records Solo, Hinted
or Missed once when it ends. A step after a demo can only be Hinted or Missed.

### `doctor.body` (1 to 5): body-part words

Trial: one bump visit. Hinted means a wrong part or a hint. Missed means the hand showed it.

| Level | What it asks |
|---|---|
| 1.0 | head, tummy, arm, leg, foot, hand, ear, nose. A pulsing mark shows where it hurts |
| 1.8 | adds knee, elbow, shoulder, chin, neck, cheek. The mark stays but stops pulsing |
| 2.6 | the mark goes: the word is all she has |
| 2.8 | adds wrist, ankle, thumb, heel, eyebrow |
| 3.8 | two plasters in one instruction: "One on my elbow. And one on my chin!" (parts far apart) |

The newest rung comes up 45 to 80 percent of the time, otherwise an earlier one, so known words keep
coming back. A paired part (knee, ear) counts on either side. Which part is touched is decided by the
smallest part under the finger, so a thumb beats the hand and a heel beats the foot. The test
(`tools/test_doctor.sh`) checks that every part keeps at least a third of its target disc.

### `doctor.count` (1 to 10): spoons and spots

Trial: one dose or one spot-dabbing. Hinted means a nudge was needed. Missed means the hand showed it.

| Level | Spoons or spots | Support |
|---|---|---|
| 1 to 2 | 1 to 3 | a row of dots shows how many spoons |
| 3 to 4 | 2 to 5 | dots up to level 4 |
| 5 to 6 | 3 to 8 | the number is said, nothing is shown |
| 6.5 | up to 10 | the numeral is on the bottle label |
| 7 to 8 | 4 to 10 | numeral and voice |
| 8.5 | 5 to 10 | "Read the bottle! How many spoons?" The number is said only after a nudge |
| 9 to 10 | 6 to 15 | beyond ten (12 at level 9, up to 15 at 10) |

Each spoon is one tap on the docked bottle (one-to-one counting, each count said and shown as a
numeral). When the last spoon goes in the helper says "That's three spoons! Just right!". Spots are
capped at ten and counted the same way, ending "Three spots, all gone!".

### `doctor.reason` (1 to 5): which tool for which symptom

Trial: every step that needs a tray tool. Solo means chosen before L2 on the ladder above. The level
only moves the starting rung and the waits (the second table above); it replaces the old
toolGlow and namesTool knobs. The follow-up step is asked as a question too ("What helps a fever?",
"What's next, Doctor Ember?"), and a tool is only ever named from L4.

### I do, we do, you do

The first time each kind of step comes up (and again after six days away), the hand shows it once,
before she tries: a plaster on the tummy, the scanner along the middle of the body, the ear light in
the *other* ear. The demo does the technique but leaves the step open, so she still solves it. For
the thermometer, the first spoon and the first dab the hand does the first part and she does the
rest. One demo plays per visit, her next try has the right tool and target glowing, and that try
cannot score as Solo. Taught steps are saved in `eg.doctor.taught`. Autoplay starts with nothing
taught so every demo runs.

## Voice and pacing

- **Two voices.** The patient is a child: first person, short exclamations, higher pitch
  (`pitch=1.18,speed=0.65`; the tape-style pitch shift speeds it up again). The helper is a calm
  narrator who asks and suggests (`speed=0.76`). Both come out at about 3.1 syllables a second, down from
  3.7 and 4.2, and equal to each other. One voice per patient would multiply every line by seven, so all
  patients share one child voice.
- **Lines.** 281 lines in `tools/voice/play/doctor.txt`, written by `tools/gen_doctor_lines.py` (edit
  that, run it, then `tools/gen_voice.sh play/doctor`). One idea to a line, about eight words or fewer.
  Families: the door, hello, the symptom (`bump_<part>`, `ail_<ailment>`), the question (`q_`), clues by
  function (`clue_<tool>`), the name (`try_<tool>`), a wrong tool (`still_<part>`, `still_a_<ailment>`),
  where (`on_<part>`), wrong place (`thats_`, `find_`), demos, counts, reactions, incidental lines and
  leaving.
- **The speech queue** (`DrSpeech` in `EGDoctorScript.h`). A line never starts while another plays,
  because starting a clip cuts the last one off. The gap before a line depends on who speaks: 0.15 s
  between clips that build one sentence, 0.5 s between separate sentences, 0.7 s when the speaker
  changes. A hush cancels what has not started and never cuts the line that is playing. Each line has a
  role. Ask (a question or instruction), Say (symptom, reaction) or Chat (a tool's own fun line):
  chat is dropped whenever anything else is being said, and a tool's fun line is only said if the drop
  was not answered.
- **At most three lines before she can act**, and the last one is the question or the instruction,
  followed by quiet. An idle re-prompt repeats the same short question.
- **Review the pacing from the transcript:** `tools/test_doctor.sh --script` prints sample visits
  (with `--ailment`, `--reason`, `--scenario quick|wrong|quiet|demo`) with each line's speaker, text,
  start and end (the real WAV lengths) and the gap before it. The default run fails if a burst has more
  than three lines, ends on something that is not an instruction, or a clip is missing.

## Sound

`tools/sounds_doctor.py` synthesizes the effects (door knock, hop, heartbeat, rising thermometer beeps,
plaster peel and pat, scanner hum, "found it" chime, sneeze, honk, giggle, gulp, cream, tummy
rumble, ladybird buzz, tweezer click, cast wrap, warm chime, sticker stamp). Run with
`EG_SOUNDS_OUT=play/Resources/Sounds`.

## Code

- `EGDoctorModel.h`: pure C (parts, hit test, ailment registry, visit builder, skill-to-knob
  mapping, clip names). `tools/test_doctor.sh` builds and runs `tools/test/doctor_visits.c` on the
  host: every part reachable, a few tens of thousands of visits at every level combination, the
  introduction order and spot spacing.
- `EGDoctorScript.h`: pure C too: who speaks each clip, the speech queue, the hint ladder and its
  scoring, and the lines for each moment. `tools/test/doctor_script.c` (`tools/test_doctor.sh`) checks it
  and prints the transcripts. The scene plays what it decides.
- `EGDoctorCanvas.h`, `EGDoctorDrawAnimals.h`, `EGDoctorDrawProps.h`: all art as portable C. On the
  iPad it draws with Core Graphics (`EGDoctorArt.m`, once, into cached textures). On the host
  `tools/preview_doctor.sh` draws the same code with cairo into PNG sheets, so the art can be
  looked at without the device.
- `EGDoctorScene.m` (room, touch, drag, autoplay), `EGDoctorVisit.m` (visit flow, hints, demos,
  skills, chart), `EGDoctorTools.m` (tool effects and judging a drop).
- Textures: about 6 MB for the patients and the room, drawn lazily. Nodes: about 60 (plus a door glow and a paw).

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
   every visit ends well.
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

## A visit

1. **Knock.** Three knocks, the door opens a little and the next patient waves from the corridor:
   "Knock, knock! Can I come in?" Ember taps the door or the patient. If she doesn't, it knocks
   again (twice) and then comes in by itself.
2. **Hop in.** The patient hops to the bed, growing as it comes closer, and says hello. Some patients
   are "a little bit scared" (30 percent), and the helper says "Don't worry. Doctor Ember will take
   good care of you!"
3. **What is wrong.** The patient says it ("Ouch! I bumped my knee!") and it shows on the body: a
   bruise, spots, steam, a sore tummy burst. The face is sad, with tears.
4. **Treat.** Ember drags tools from the tray. Every tool works on every patient at any time (see
   Pretend first). The face brightens step by step: sad, worried, brave, happy.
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
| Plasters | A plaster sticks where it is dropped and the helper names the part ("Knee!") |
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
| Bump | "Ouch! I bumped my knee!" (or two bumps) | plaster on the named part (one or two plasters) | body parts, tool choice |
| Sniffles | "Achoo! My nose is all sniffly!" | tissue on the nose | nose, tool choice |
| Fever | "I feel hot and funny." | thermometer, then N spoons of medicine | tool choice, counting out N |
| Spots | "Look! I have spots all over!" | cream on every spot, counting | counting |
| Tummy ache | "My tummy hurts. It's rumbling!" | stethoscope on the tummy, then the warm bottle | tool choice, tummy |
| Broken arm or leg | "Ouch! I fell and hurt my arm." | x-ray finds the crack, then a cast in a colour she picks | tool choice, colours |
| Ladybird in the ear | "Something is tickling my ear!" | ear light finds a ladybird, tweezers lift it out, it flies away | ear, looking carefully |

The first seven visits meet the ailments in this order (saved in `eg.doctor.seen`), then they come at
random, never the same one twice running. The patient is never the same animal twice running. The
seven patients are a teddy, bunny, puppy, kitten, duckling, baby elephant and penguin, drawn in
code from one body plan, so one skeleton and one set of part positions fit all of them. Each wears
a scarf, which is also what makes "neck" findable.

### Wrong tries

Nothing is a buzzer and nothing is lost.

- **Wrong tool.** The tool still does its lovely thing, then the patient says "Thank you! But I still
  feel hot." and the helper names the tool or asks "Which tool can help?". The right tool glows
  after one or two tries, and after three the hand shows the way.
- **Right tool, wrong place.** "That's my elbow!" then "Here's my knee!", and the knee glows. The
  second miss shows the way with the hand.
- **Idle.** About every nine seconds: the prompt again, a glow, a ring on the target, and then the hand.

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

Trial: every step that needs a tray tool. Solo means the right tool first, with no hint. A glow
that is part of the level does not count against her.

| Level | Help |
|---|---|
| below 2 | the right tool glows from the start, and the prompt names it ("Try the thermometer!") |
| 2 | it glows after 6 seconds or one wrong tool; the prompt still names it |
| 3 | it glows after 10 seconds or two wrong tools; the prompt only describes the feeling |
| 4 and up | it glows after 14 seconds or two wrong tools |

From 2.5 the follow-up step stops naming its tool too ("Medicine helps a fever" is no longer said).

### I do, we do, you do

The first time each kind of step comes up (and again after six days away), the hand shows it once,
before she tries: a plaster on the tummy, the scanner along the middle of the body, the ear light in
the *other* ear. The demo does the technique but leaves the step open, so she still solves it. For
the thermometer, the first spoon and the first dab the hand does the first part and she does the
rest. One demo plays per visit, her next try has the right tool and target glowing, and that try
cannot score as Solo. Taught steps are saved in `eg.doctor.taught`. Autoplay starts with nothing
taught so every demo runs.

## Voice

- **Two voices.** The patient speaks in a higher voice (`pitch=1.18,speed=0.76`, about 15 percent
  higher than the helper in a measured test and the same pace). The helper is the default voice.
  One voice per patient would multiply every line by seven, so all patients share one child voice.
- **Lines.** 256 lines in `tools/voice/play/doctor.txt`, named `doctor_<kind>_<word>`: six per body part
  (bump, name, thats, find, one on, and on), counts 1 to 15, spoons 1 to 15, "just right" 1 to 15,
  spots 1 to 10, and the prompts, feelings, and thank-yous. The model builds the names, and the
  test checks that every name exists.
- **Speech is queued.** Lines play one after another using the length of each WAV, so a tool's own
  line is never cut off by the reply to it, and a new drop cancels older prompts.

## Sound

`tools/sounds_doctor.py` synthesizes the effects (door knock, hop, heartbeat, rising thermometer beeps,
plaster peel and pat, scanner hum, "found it" chime, sneeze, honk, giggle, gulp, cream, tummy
rumble, ladybird buzz, tweezer click, cast wrap, warm chime, sticker stamp). Run with
`EG_SOUNDS_OUT=play/Resources/Sounds`.

## Code

- `EGDoctorModel.h`: pure C (parts, hit test, ailment registry, visit builder, skill-to-knob
  mapping, clip names). `tools/test_doctor.sh` builds and runs `tools/test/doctor_visits.c` on the
  host: every part reachable, a few tens of thousands of visits at every level combination, the
  introduction order, spot spacing, and that every clip exists.
- `EGDoctorCanvas.h`, `EGDoctorDrawAnimals.h`, `EGDoctorDrawProps.h`: all art as portable C. On the
  iPad it draws with Core Graphics (`EGDoctorArt.m`, once, into cached textures). On the host
  `tools/preview_doctor.sh` draws the same code with cairo into PNG sheets, so the art can be
  looked at without the device.
- `EGDoctorScene.m` (room, touch, drag, autoplay), `EGDoctorVisit.m` (visit flow, hints, demos,
  skills, chart), `EGDoctorTools.m` (tool effects and judging a drop).
- Textures: about 6 MB for the patients and the room, drawn lazily. Nodes: about 60.

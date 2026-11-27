# Snowflake Count: design note

Goal: number sense for Ember (age 3, pre-reader, counts past 10, starting to know numerals).
The old game (tap falling flakes from 1 to 10) asked for no thinking. Every flake counted
whether or not she was paying attention, and the game stopped at ten.

## What the research says

- **Counting skills come in stages.** Children recite the count list first. Then they learn
  one-to-one counting, one word per object. Cardinality comes later: the last word said
  tells how many there are. Repeating the last word in answer to "how many?" is a known
  in-between step that can hide a lack of real understanding. Subitizing, seeing how many
  are in a small set without counting, is widely treated as a foundation.
  ([NSF PAR, HLT for counting](https://par.nsf.gov/servlets/purl/10401756),
  [Johnson et al. 2019](https://www.sci.sdsu.edu/crmse/msed/papers/johnson_et_al_2019_mtl.pdf),
  [Head Start counting and cardinality goals](https://headstart.gov/school-readiness/effective-practice-guides/counting-cardinality-know))
- **Pair the count with a cardinal label.** Mix, Sandhofer, Moore and Russell (2012) trained
  3½-year-olds with four kinds of input. Only one improved cardinality: say the set's number
  ("seven"), then count it straight away. The label and the count must come close together.
  ([PMC summary](https://pmc.ncbi.nlm.nih.gov/articles/PMC4013244),
  [Mix & Sandhofer 2007](https://babytalk.psych.ucla.edu/wp-content/uploads/sites/271/2021/03/Mix_Sandhofer2007.pdf))
- **Counting apps tend to skip cardinality.** A review of 15 counting apps found that they
  drill reciting and one-to-one counting, and do little on cardinality.
  ([Counting "games" for young children, TAU](https://cris.tau.ac.il/en/publications/counting-games-for-young-children-affordances-and-limitations-of-/))
- **Laying numbers out in order helps.** In Siegler and Ramani's studies, playing a linear
  number board game improved magnitude comparison, counting and numeral identification in
  preschoolers. A colour version of the same game did not. The What Works Clearinghouse
  found the comparison gains less consistent.
  ([Siegler & Ramani 2009](https://www.cmu.edu/dietrich/psychology/cs/research-teaching/docs/SieglerBoardGamesCDPerp2009.pdf),
  [PubMed 2008](https://pubmed.ncbi.nlm.nih.gov/18801120/),
  [WWC review](https://ies.ed.gov/ncee/wwc/study/73725))
- **Structured arrangements help subitizing.** Clements and Sarama: subitizing grows from
  perceptual (instant, up to about 4 or 5 items) to conceptual (seeing 5 and 3 in 8). Dice
  patterns and rows of five are easier to see at a glance than scattered sets.
  ([IES REL subitizing progression](https://ies.ed.gov/ncee/rel/math-young-children/pdf/TMYC_Mod1_Subitizing_Developmental_Progression.pdf),
  [KQED MindShift](https://www.kqed.org/mindshift/65004/a-visual-way-of-learning-numbers-without-counting-gains-popularity))
- **Design for minds-on learning without distractions.** The "four pillars" of Hirsh-Pasek et
  al. (2015) are active (minds-on, not just tapping), engaged (no distracting extras),
  meaningful, and social. Decorative sounds and animations unrelated to the goal hurt
  learning. Feedback tied to the content helps.
  ([APS report](https://www.psychologicalscience.org/publications/educational-apps.html),
  [Meyer et al. 2021 app audit](https://pmc.ncbi.nlm.nih.gov/articles/PMC8916741),
  [UCI e-book study](https://news.uci.edu/research/enhanced-e-book-features-unrelated-to-narrative-may-reduce-learning-for-preschoolers))
- **Feedback should teach.** Preschool games praise often but rarely give feedback that
  helps learning. Audio plus visual support works better than none.
  ([Harvard Reach Every Reader review](https://reacheveryreader.gse.harvard.edu/review-of-feedback-in-edutainment-games-for-preschoolers-in-the-usa),
  [ERIC EJ1220749](https://files.eric.ed.gov/fulltext/EJ1220749.pdf))

### Writing numerals (added in round 3)

- **Watching the movement helps.** Wright and Wright (1980) found that children copied
  letters better from models that showed the motion than from static ones. Handwriting is
  both a shape and a movement, and young children rely heavily on seeing their own trace.
  ([Vinter & Chartrel 2010, *Learning and Instruction*](https://lead.ube.fr/wp-content/uploads/2023/09/000425-effects-of-different-types-of-learning-on-handwriting-movements-in-young-children.pdf),
  doi 10.1016/j.learninstruc.2009.07.001)
- **A finger on glass works.** Preschoolers (41–65 months) who practised letters with a
  finger on a tablet wrote more letters correctly afterwards than those who used a stylus.
  Stylus practice matched paper and pencil. The authors credit the finger's touch
  feedback. In the same study, the tablet's immediate right/wrong feedback added nothing.
  ([Patchan & Puranik 2016, *Computers & Education*](https://researchconnections.org/childcare/resources/32955))
- **Direction matters because digits get reversed.** About 95% of 5–6-year-olds reverse at
  least one character when writing from memory. Reversals cluster on the digits that face
  left (1, 2, 3, 7, 9), because children apply an implicit "characters face right" rule:
  3 is reversed about half the time, 4 about one time in eight. Reversals drop sharply
  when a model is in view.
  (Fischer & Tazouti 2012, *J Educ Psychol* 104:193, doi 10.1037/a0025735, summarised in
  [Frontiers in Communication 2021](https://www.frontiersin.org/journals/communication/articles/10.3389/fcomm.2021.719652/pdf);
  [McIntosh et al. 2018](https://www.pure.ed.ac.uk/ws/files/50841517/McIntosh_2018_JECP_character_facing_bias_preprint.pdf))
- **Programs teach a fixed start and few strokes.** Handwriting Without Tears starts every
  number at the top. It builds them from four strokes (big and little lines, big and
  little curves) and teaches an open 4 ("little line down, walk across, jump to the top,
  big line down") and a 5 drawn as "down, around, then the hat".
  ([Learning Without Tears](https://lwtears.com/node/1539),
  [OT Toolbox on HWT order](https://theottoolbox.com/handwriting-without-tears-letter-order))
- **A caution about forcing one order.** Merritt et al. (2020) taught children under 4½ new
  symbols. Those who chose their own stroke order recognised the symbols better than those
  given a fixed order. Those symbols were new, not real numerals, and the movement itself
  still helped. So the game shows one order but keeps the constraint gentle: a generous
  tolerance and no error messages.
  ([Merritt et al. 2020, *Frontiers in Psychology*](https://pmc.ncbi.nlm.nih.gov/articles/PMC7098985))
- **Motor ability at 3.** Most 3-year-olds copy a vertical line and a circle. Diagonals and
  crosses come around age 4 to 5 (the usual norms, e.g. those behind the Beery VMI; not
  re-checked for this note). Lines and one simple curve come first, and digits that
  need a diagonal or a change of direction (2, 3, 5, 8) come later.
- **Practical app conventions** (vendor descriptions, not evidence): an animated stroke
  demonstration before tracing, tracing kept to the model, and three repetitions.
  ([iTrace](https://apps.apple.com/app/id645416621),
  [Handwriting Wizard](https://apps.apple.com/us/app/id1071890681))

### More versus fewer (added in round 3)

- **3-year-olds often treat "less" as "more".** Donaldson and Balfour (1968): asked which
  tree had less fruit, most children aged about 3½ to 4 picked the one with more. Six
  months later, only one child in fifteen answered "less" correctly every time. Carey
  (1978) argued that this comes from the task: a child who doesn't know the word falls
  back on the bigger set, rather than believing "less" means "more". Either way, the
  child needs to hear "fewer" contrasted with "more", with feedback.
  (Donaldson & Balfour 1968, *Br J Psychol* 59:461, doi 10.1111/j.2044-8295.1968.tb01163.x;
  summary in [Odic et al. 2013](https://odic.psych.ubc.ca/files/pdfs/Odic%20et%20al%20(2013)%20Young%20children's%20understanding%20of%20'more'.pdf))
- **"More" itself is understood at about 3.3 years**, for both countable things ("more
  dots") and substances ("more goo"). The answer rests on approximate number, so close
  ratios are harder. ([Odic et al. 2013](https://odic.psych.ubc.ca/files/pdfs/Odic%20et%20al%20(2013)%20Young%20children's%20understanding%20of%20'more'.pdf))
- **Which word to use.** English uses "fewer" for countable things and "less" for
  amounts. Children learn the count/mass forms of nouns before they learn which
  quantifier goes with them.
  ([Gordon 1985](https://www.tc.columbia.edu/faculty/pg328/faculty-profile/files/Gordon1985CognCountMass.pdf),
  [Cambridge J Child Lang, much/many](https://www.cambridge.org/core/journals/journal-of-child-language/article/he-has-too-much-hard-questions-the-acquisition-of-the-linguistic-masscount-distinction-in-much-and-many/235FEA6822340CD75D01C9ED6AE4EF01))
- **Matching shows the difference.** Pairing items one-to-one shows which set has extras
  without counting. The game's rows of five already line the two sleds up.

## Design decisions

**Five tasks per round.** A counting task always comes first, alternating between Count and
Catch. Write the number, Compare, How many? and Find the number follow in random order, so
every round has tracing and comparing in it. Each solved task adds two pieces to the
snowman. After the fifth task the snowman dances, wearing its tiara, with confetti. That is
the only big reward. Smaller successes get a ding, a sparkle and a spoken word. A round
lasts about 2 minutes, then a new one starts.

| Task | Skill | What happens |
| --- | --- | --- |
| Count | one-to-one counting, then cardinality | N snowflakes hover in place. Each tap sends a flake to its own slot in the tray, and the game says its number and shows the numeral. A flake cannot be counted twice. After the last one the game says "Seven snowflakes!" and the tray numeral pulses. |
| Catch N | label first, then count (Mix et al.) | "Can you catch seven snowflakes?" The numeral 7 and seven empty slots appear. She catches falling flakes and each one is counted aloud. When the slots are full the game says "Seven snowflakes!" |
| How many? | cardinality, subitizing | Penguins, mittens or trees appear as dice patterns, rows of five, or scattered. She picks from three numeral snowballs. Tapping an item counts it, so she can count first. |
| Find the number | numeral recognition | "Where is number fourteen?" She picks from 2 to 4 numeral snowballs. |
| Compare | more, and fewer as a separate skill | Two sleds of penguins in rows of five. "Which sled has more penguins?" or "...fewer penguins?" See below. |
| Write the number | numeral formation | A big numeral to trace with a finger, after a snowflake shows the way. See below. |

**Numerals always come with their spoken names.** Every count, answer and hint shows the
numeral and says the word together. Choices are sorted in ascending order, like a number line.
The tray holds 2 rows of 10, and each row is split into 5 + 5, so 13 looks like "ten and
three". Each counting note is one step higher in pitch, so bigger numbers sound higher.

### Write the number (tracing)

What it looks like: the numeral is 440 pt tall, about half the screen height, in the
play area to the right of the snowman. It is a wide pale band (the numeral's shape)
with a dotted centre line, blue arrows every 120 pt showing the direction, and a green
dot where each stroke starts.

1. "Let's write seven! Watch the snowflake." A glowing snowflake glides along each stroke
   in order at 330 pt/s. It leaves a pale trail and pauses briefly at the next stroke's
   start dot, which pulses. Touching during this first demo only makes the snowflake
   bounce: she watches first.
2. "Your turn! Start at the green dot." (After the third time in a visit, just "Your
   turn!".) The start dot pulses. She drags the snowflake, which is the follower. It
   moves along the path only as far as her finger has progressed, and always sits on the
   path, never under her finger. So a wobbly finger still draws a clean numeral, and
   scribbling across the numeral gets nowhere.
3. Behind the follower the stroke fills with coloured snow: blue for the first stroke,
   pink for the second, and so on. Finishing a stroke plays a chime and a sparkle. The
   follower hops to the next stroke's start, and that start dot pulses.
4. After the last stroke the game says the numeral ("Seven!"). Sparkles run along it, the
   trail shimmers, the snowflake spins, and a voice praises her. Then the snowman grows.

The path-following rule, in `Sources/Games/EGSnowTrace.h`:
- Each stroke is resampled into points 3 pt apart.
- Each touch movement is walked in steps of 10 pt.
- At each step, the follower moves to the path point nearest her finger, but only within
  the next 60 pt of path. The finger must be within the tolerance of that point, and
  within the tolerance plus 20 pt of the follower.
- Progress per step is capped at about 1.6 times the distance the finger moved.
- Progress never goes backwards, so the follower can't jump to the second loop of an 8 or
  the end of a 0. Touching down far ahead does nothing.
- If she lifts her finger mid-stroke, the progress stays. Her next touch carries on from
  the snowflake. If a touch lands away from it, the snowflake bounces once to show where
  to go.

The tolerance, the furthest her finger may be from the path, goes from 95 pt down to
64 pt as the skill rises. Both are wider than a 3-year-old's finger wobble.

`tools/test_snow_trace.c` compiles this exact header on Linux. It simulates fingers on
all ten digits at both scales and both tolerances:
- Careful tracing, wobbly tracing (sideways wobble up to 60% of the tolerance) and fast
  tracing (60 pt per touch event) all finish every stroke.
- A straight shortcut across a curved stroke gets at most 37% of the way.
- Touching 2/3 of the way along and wiggling there gets 0%.
- Lifting halfway and resuming finishes the stroke.
- Random scribbling does finish some short straight strokes (the 5's hat, the 7, the 4).
  On those strokes a rough scribble along the line is close to a trace.

Run the test:

```sh
cc -O2 -ISources/Games tools/test_snow_trace.c -lm -o /tmp/tt && /tmp/tt
```

**Idle handling.** If she makes no progress for 6 to 9 s (longer at higher levels), the
game says "Let's watch again." and replays the demo from where she is. A finger resting
on the glass waits twice as long. After two replays the snowflake finishes the numeral
by itself, and the trial counts as missed.

**Digit shapes and stroke order.** The shapes are hand-authored in a 60 x 100 box with
lines and cubic Béziers. Every stroke starts at the top, and digits use as few lifts as
possible.

| Digit | Strokes | Form |
| --- | --- | --- |
| 1 | 1 | A straight line down, with no flag and no base. |
| 7 | 1 | Flat top, then a straight slide down. |
| 4 | 2 | Open 4: little line down and across, then a big line down. A closed 4 needs a diagonal, which is harder at 3, and the open 4 is what HWT and most preschool programs teach. |
| 6 | 1 | Curve down the left side and round into the loop. |
| 9 | 1 | A ball drawn anticlockwise from the top right, then a line down. |
| 2 | 1 | Over the top, a slide to the bottom-left corner, then across. |
| 3 | 1 | Top bump to the middle, then the bottom bump. |
| 5 | 2 | Down and around the belly, then the flat hat, starting from the same dot. |
| 8 | 1 | The "S then back up" 8, starting at the top right and ending where it began. |
| 0 | 1 | Anticlockwise from the top. Used only inside 10 and 20. |

The difficulty order is 1, 7, 4, 6, 9, 2, 3, 5, 8. Straight lines come first, then one
curve, then curves that change direction, then 5 (a curve and a hat) and 8 (a crossing).
Showing the direction matters most for 1, 2, 3, 7 and 9, the left-facing digits that
children reverse most.

**Smooth on the A5.**
- The ghost is one texture per digit, drawn once and cached by EGArt. Two-digit numbers
  scale the sprite to 85%.
- The trail is a fixed pool of 200 sprites that share one texture. They are placed along
  the path when the trial is set up. While she traces, the game only unhides beads and
  sets their colour, so the GPU draws them in one batch.
- Nothing is allocated per frame, and the path search covers 20 points per 10 pt of
  finger movement.

### Compare: more and fewer

The parent had never seen a "fewer" question: it came up only from level 4, and only 30%
of the time. Now:
- **Fewer is its own skill**, `snow.fewer`, starting at the bottom of its range. Children
  confuse "fewer" with "more" more than they find the comparison itself hard, so its level
  must not ride on the "more" skill.
- **Introduction by contrast.** For the first 6 fewer trials, and again whenever she
  solves fewer than 40% of recent fewer trials alone, each Compare task is an intro:
  1. "Which sled has more penguins?" (scored for more).
  2. She answers, and the game models fewer on the same sleds. "This sled has more!" The
     extra penguins, the ones with no partner on the other sled, turn gold and hop. Then
     the other sled glows: "This sled has fewer! Fewer means not as many."
  3. A fresh pair of sleds comes in: "Which sled has fewer penguins?" (scored for fewer).
- **After that, Compare tasks alternate more and fewer.** Each visit's first one is
  "fewer", so she meets it in every other round.
- **A sign shows which question is open.** Above the sleds is a card with a heap of six
  snowballs and an orange frame for "more", or two snowballs and a purple frame for
  "fewer". The snowballs are all the same size, so the picture is about how many, never
  about how big. During the intro the card switches to "fewer" as the game says it.
- **Hints use matching, not just numbers.** A wrong sled shows each sled's numeral, which
  is said aloud. Then: "Look! These penguins are extra." The unmatched penguins turn gold
  and hop. Last: "This sled has fewer!" For her first 12 fewer trials, if she still
  hasn't answered, the game adds "Fewer means not as many."
- **Word choice.** Penguins are countable, so the game says "fewer", which is correct
  English. The explanatory line "Fewer means not as many" ties it to words she already
  knows. "Less" is left for amounts, such as snow.

**No fail state.** Hints are gentle and they teach. A wrong tap never gets a buzzer. It gets
a soft two-note "hmm?", a wiggle, and the wrong choice fades.
- How many? The game says "Let's count them together." It counts every item aloud in
  reading order, which models a systematic count, then says the total and glows the right
  numeral. The other choices fade.
- Find the number: the game names the numeral she tapped ("Twelve!"), asks the question
  again, and glows the answer.
- Compare: see above.
- Idle: if she does nothing for 8 to 12 s (longer at higher levels), the game asks the
  question again. At the second reminder the answer glows. After three reminders the game
  stops repeating itself. Tracing has its own idle handling, described above.

### Adaptive difficulty: one EGSkill per skill

`EGSkill` keeps a continuous level per skill, saved under `eg.skill.<key>`. It is a
weighted staircase: small steps up for solo wins, bigger steps down for misses, with a
warm-up, review trials and a faster drop when she struggles. The game calls `trialLevel`
once before building each scored trial and `record:` exactly once after it:
- **Solo**: right on the first try with no hint.
- **Hinted**: right after a wrong try or a hint.
- **Missed**: the answer had to be shown (idle reveal), or the snowflake finished the
  numeral.

Count and Catch can't go wrong. They count Hinted if she needed a reminder, and Missed if
she drifted off for three.

Each task turns the level into its parameters by linear interpolation. For whole numbers it
uses stochastic rounding: a level of 4.3 gives 4 seven times in ten and 5 three times. So a
0.15 step makes a small change, not a jump between tiers. In the table below, u is the
trial level scaled to 0..1 over the skill's range.

| Skill (key, range, start) | Used by | At u = 0 | At u = 1 |
| --- | --- | --- | --- |
| `snow.count` 1–10, 3 | Count, Catch | 5–10 flakes (Catch: 2 fewer, at least 3) | 14–20 |
| `snow.howmany` 1–10, 3 | How many? | 2–6 items, distractors 2–3 away, 35% dice patterns | 8–20, distractors 1–2 away, 20% dice |
| `snow.numerals` 1–10, 3 | Find | numerals 1–10, 2 choices, distractors anywhere but not adjacent | 10–20, 4 choices, ±1, teen pair 50% |
| `snow.compare` 1–10, 3 | Compare (more) | bigger sled 3–6, ratio ≤ 0.5 | 10–20, ratio ≤ 0.85 |
| `snow.fewer` 1–10, 1 | Compare (fewer) | same mapping as `snow.compare` | same |
| `snow.trace` 1–12, 2 | Write the number | digit 1 only (level 1); tolerance 95 pt; replay after 6 s | all digits, then 10–20; 64 pt; 9 s |

All skills: idle reminders come after 8 to 12 s, rising with u.

Tracing's level walks a frontier through the difficulty order. At level L the frontier is
digit L-1 in the order (level 2: 1 and 7; level 5: up to 9). 60% of trials sit at the
frontier, and 40% review digits already reached. From level 9.5 two-digit numbers come in:
first 10 to 12 about 15% of the time, rising to 10 to 20 about 75% of the time at level
12. The same number never comes twice in a row.

The "teen pair" in Find puts 4 next to 14, or 16 next to 6. Telling ones from teens is a
common early numeral confusion.

**Migration.** The old single level, `eg.snow.level` (1–6), is read once, the first time
each new skill has no saved state. It seeds `snow.count`, `snow.howmany`, `snow.numerals`
and `snow.compare` at 1 + (old − 1) × 1.8: old level 2, the old default, becomes 2.8, and
old level 6 becomes 10. Fewer and tracing are new to her, so they start low. The
`eg.snow.level` and `eg.snow.history` keys are no longer written. `eg.snow.rounds` still
counts finished snowmen.

**Calm presentation.** Effects are short and tied to the number. Nothing on screen is
decorative while a question is open. Confetti appears only at the end of a round.

**Autoplay.** With `-EGAutoPlay YES`:
- Rounds have two tasks, so each soak visit reaches the celebration.
- Tasks walk all six kinds in turn.
- EGSkill never saves in autoplay and its level can't be set, so the game sweeps the
  difficulty itself (u steps by 0.382 per task, wrapping).
- Compare cycles through more, fewer and intro.
- Tracing drags the real touch handlers along the path with a sideways wobble, and
  sometimes scribbles away from the snowflake. One trace in three waits for an idle
  replay, and one in three never traces, so the snowflake finishes by itself if the visit
  lasts long enough.
- Wrong answers come about a third of the time.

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

## Design decisions

**Five task types.** Each round has five short tasks. A counting task always comes first,
alternating between Count and Catch. The other four follow in random order. Each solved task
adds two pieces to the snowman. After the fifth task the snowman dances, wearing its tiara,
with confetti. That is the only big reward. Smaller successes get a ding, a sparkle and a
spoken word. A round lasts about 1 to 2 minutes, then a new one starts.

| Task | Skill | What happens |
| --- | --- | --- |
| Count | one-to-one counting, then cardinality | N snowflakes hover in place. Each tap sends a flake to its own slot in the tray, and the game says its number and shows the numeral. A flake cannot be counted twice. After the last one the game says "Seven snowflakes!" and the tray numeral pulses. |
| Catch N | label first, then count (Mix et al.) | "Can you catch seven snowflakes?" The numeral 7 and seven empty slots appear. She catches falling flakes and each one is counted aloud. When the slots are full the game says "Seven snowflakes!" |
| How many? | cardinality, subitizing | Penguins, mittens or trees appear as dice patterns, rows of five, or scattered. She picks from three numeral snowballs. Tapping an item counts it, so she can count first. |
| Find the number | numeral recognition | "Where is number fourteen?" She picks from 2 to 4 numeral snowballs. |
| Which sled has more? | comparing sets | Two sleds of penguins in rows of five. From level 4, the question is sometimes "fewer". |

**Numerals always come with their spoken names.** Every count, answer and hint shows the
numeral and says the word together. Choices are sorted in ascending order, like a number line.
The tray holds 2 rows of 10, and each row is split into 5 + 5, so 13 looks like "ten and
three". Each counting note is one step higher in pitch, so bigger numbers sound higher.

**No fail state.** Hints are gentle and they teach. A wrong tap never gets a buzzer. It gets
a soft two-note "hmm?", a wiggle, and the wrong choice fades.
- How many? The game says "Let's count them together." It counts every item aloud in
  reading order, which models a systematic count, then says the total and glows the right
  numeral. The other choices fade.
- Find the number: the game names the numeral she tapped ("Twelve!"), asks the question
  again, and glows the answer.
- More: a numeral appears over each sled and is said aloud. The game then says "This sled
  has more!" and glows the answer.
- If she does nothing for 10 seconds, the game asks the question again. After 20 seconds the
  answer glows, and that task is not scored. After three reminders the game stops repeating
  itself.

**Adaptive levels, saved in `eg.snow.*`.** How many?, Find and More are scored, and only on
the first try. Count and Catch cannot be answered wrong, so they are not scored.
- The level goes up after 5 first-try successes in a row, or 5 of the last 6.
- The level goes down after 2 misses in a row, or 3 misses in the last 5.
- The history resets after every level change. Keys: `eg.snow.level` (1–6),
  `eg.snow.history` (last results, for example `"1101"`), `eg.snow.rounds`.
- New players start at level 2. Ember already counts past 10, and level 2 is just above the
  old game.

| Level | Count/Catch | How many? | Find (range, choices, distractors) | More (bigger set, max ratio) |
| --- | --- | --- | --- | --- |
| 1 | 5–10 | 2–6 | 1–10, 2, any | ≤6, 1:2 |
| 2 | 6–12 | 3–8 | 1–12, 3, any | ≤8, 0.6 |
| 3 | 8–14 | 4–10 | 3–15, 3, ±4 | ≤10, 0.67 |
| 4 | 10–16 | 5–13 | 6–18, 3, ±3 + teen pair | ≤12, 0.75, +fewer |
| 5 | 12–18 | 6–16 | 8–20, 4, ±2 + teen pair | ≤16, 0.8, +fewer |
| 6 | 14–20 | 8–20 | 10–20, 4, ±1 + teen pair | ≤20, 0.85, +fewer |

The "teen pair" puts 4 next to 14, or 16 next to 6. Telling ones from teens is a common
early numeral confusion. At every level, 30% of How many? sets are small (2 to 5) and
shown as dice patterns, for subitizing practice.

**Calm presentation.** Effects are short and tied to the number. Nothing on screen is
decorative while a question is open. Confetti appears only at the end of a round.

**Autoplay.** With `-EGAutoPlay YES`, rounds have two tasks, so each soak visit reaches the
celebration. Each task steps through every (task, level) pair, and over 30 tasks every
pair runs. Wrong answers come about a third of the time, and some taps land on items,
empty snow and already-faded choices. Autoplay never writes the saved level.

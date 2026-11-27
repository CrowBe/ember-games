# Ember's Letters: design note

Ember's Letters (formerly Animal Sounds; the class is still `EGAnimalScene`) teaches early
literacy: uppercase letter names, the link between a letter and a word ("C is for cow"), the
letters of her own name, first-sound awareness, and, later, lowercase forms. Five short
activities take turns so the play keeps changing while the content stays the same.

Player: Ember, age 3, pre-reader, starting to identify some letters and numerals.

The old version had one loop: find the lettered tree, an animal pops out. It worked but felt
the same every time. The parent's note was that the best moment was the elephant saying "E is
for Ember". This version keeps that line and the animals, and builds the rest around her name.

## Research findings

1. **Her own name is the best way in.** Children know the letters of their own name, and
   above all its first letter, better than other letters. Justice et al. found 4-year-olds
   about 11 times more likely to know their first initial than other letters. The advantage is
   for letter names, not sounds, and it holds for uppercase letters. Learning to name uppercase
   letters rests mostly on name letters; lowercase rests more on shape similarity to the
   capital.
   [Justice et al. 2006 (PMC)](https://pmc.ncbi.nlm.nih.gov/articles/PMC2885812),
   [Treiman and Broderick 1998](https://sites.wustl.edu/treiman/files/2020/02/Treiman-Broderick-1998-Whats-in-a-name.pdf),
   [Learning to name upper- and lowercase letters](https://lead.ube.fr/wp-content/uploads/2023/10/Learning-to-Name-Uppercase-and-Lowercase-Letters-in-Preschoolers-and-Kindergarteners-An-Investigation-of-the-Effects-of-Child-and-Letter-Related-Fac.pdf)
2. **Alphabet instruction works, best as brief, explicit practice cycled with review.** The
   Piasta and Wagner meta-analysis found clear gains in letter-name and letter-sound knowledge
   from alphabet instruction. Jones, Clark and Reutzel recommend short lessons that cover the
   letter name, finding the letter, and its form, with distributed cycles of review rather
   than one letter a week.
   [Piasta and Wagner 2010 (PMC)](https://pmc.ncbi.nlm.nih.gov/articles/PMC2910925),
   [Jones, Clark and Reutzel 2013](https://www.readingrockets.org/resources/resource-library/enhancing-alphabet-knowledge-instruction-research-implications-and),
   [Roberts, Vadasy and Sanders, via ERIC](https://files.eric.ed.gov/fulltext/ED583491.pdf)
3. **Look-alike letters are where errors happen, and fading prompts help.** Visual
   similarity drives naming errors (b/d/p, E/F, M/W). In preschool discrimination training,
   fading a prompt (errorless learning) gave fewer errors than plain reinforcement.
   [Letter features and letter-name learning (PMC)](https://pmc.ncbi.nlm.nih.gov/articles/PMC8734658),
   [Errorless letter discrimination with fading, 1976](https://journals.sagepub.com/doi/full/10.2466/pms.1976.42.2.387)
4. **Touchscreen letter apps can help when they are focused.** A small randomized trial
   (ages 2 to 5, letter matching and other alphabet apps, three letters a week) found gains in
   letter names, letter sounds, and name writing. Reviews say apps help most with constrained
   skills such as letter knowledge, and that evidence is still thin.
   [Neumann 2018, Early Childhood Research Quarterly](https://researchportal.scu.edu.au/esploro/outputs/journalArticle/Using-tablets-and-apps-to-enhance/991013006098002368),
   [Chen et al. 2022, iPad letter matching](https://ijte.net/index.php/ijte/article/download/360/pdf)
5. **Variety must stay on task.** Apps work when the child is minds-on and the content means
   something to her. Extras outside the learning goal (hotspots, unrelated mini-games, loud
   rewards) distract young children and lower learning. So every activity here is a letter
   task, and the rewards are the letters and words themselves.
   [Hirsh-Pasek et al. 2015, "Putting Education in Educational Apps"](https://www.psychologicalscience.org/publications/educational-apps.html),
   [Takacs, Swart and Bus 2015 meta-analysis](https://journals.sagepub.com/doi/full/10.3102/0034654314566989)
6. **Multisensory, hands-on letter work helps** (feeling or moving letters improved letter
   recognition over looking alone), but tracing is the snow game's mechanic this round. Here
   the hands-on part is dragging letters: onto the sled, into a mouth, onto the line. A tap
   works as well as a drag.
   [Bara, Gentaz et al. 2004 (HAL)](https://hal.archives-ouvertes.fr/hal-00733557),
   [Bara et al. 2013](https://oraprdnt.uqtr.uquebec.ca/portail/docs/GSC456/O0006726058_Bara_et_al__2013.pdf)
7. **Phonological awareness grows from big units to small.** First-sound awareness comes
   before single phonemes, and it is still hard at 3. So first sounds are asked as "What does
   pig start with?" with a picture, never as a bare sound, and that activity starts easiest.
   [Anthony and Lonigan, developmental progression (PMC)](https://pmc.ncbi.nlm.nih.gov/articles/PMC4450148)

## Activities

A round is three activities, each earning a star at the top of the screen. Then the animals
she met hop across in a parade with confetti: "Hooray, Ember! You know so many letters!"
Activities come from a shuffled deck: the sled opens the first round of a visit, the first two
rounds show all five, none repeats within a round, and none sits out more than two rounds
(checked off-device over 16,000 simulated rounds).

| Activity | What she does | Skill | Trials |
|---|---|---|---|
| **Sled** (snow) | "Let's spell Ember on the sled!" Five seats; ice-block letters lie in the snow. "Find E! E, like Ember!" She taps or drags the E onto the first seat: "E!" Then M, B, E, R. At the end the voice reads it back, each seat bouncing in time: "E. M. B. E. R. That spells Ember!", sleigh bells, and the sled whooshes off. | `letters.name` | 5 (one per letter) |
| **Trees** (meadow) | "Find the letter C!" Lettered trees; the right one pops out the cow: "C! C is for cow!" A wrong tree's animal pops out and names its own letter. M, B and R sometimes add "That letter is in your name!" | `letters.find` | 3 |
| **Balloons** (meadow) | "Pop the B balloons!" Letter balloons float up; she pops every B ("B!") until "You popped them all!" | `letters.pop` | 1 (2 to 4 pops) |
| **Feed** (meadow) | A hungry animal sits on a stump: "What does pig start with?" She feeds it the P cookie: munch, oink, "P! P is for pig!" | `letters.firstsound` | 3 |
| **Mittens** (snow) | A mitten hangs on the line: "Find another B!" She matches it from the mittens in the snow: "B and B! They match!" From the middle levels some are lowercase: "Find little B!" ... "Big B, little B!" Three pairs fill the line. | `letters.match` | 3 |

Mitten and balloon colours are random, so colour is never a clue. Letters are drawn in Arial
Rounded MT Bold in one dark ink.

## Difficulty: one EGSkill per activity

Each activity has its own `EGSkill` (range 1 to 10). `trialLevel` is read once per scored trial
and `record:` is called once when it ends. Difficulty is a smooth function of the continuous
level: counts use stochastic rounding (2.3 means 2 choices 70% of the time and 3 choices 30%), so
each small step up changes the average a little.

- **Solo**: right first try, and no delayed hint. At the lowest levels the hint shows at once
  (errorless); a right answer there still counts as Solo, or the level could never rise.
- **Hinted**: one wrong try, or the delayed hint showed.
- **Missed**: two or more wrong tries, or she waited through both idle re-prompts.

Shared by all activities: the hint (the right answer glows) shows at once below level 1.8,
then after `1.5 + 0.7 L` seconds (3 to 8.5 s). The chance that a set includes a look-alike
letter is `(L - 2.5) / 6`, capped at 75%; below 2.5, look-alikes are kept out entirely.
Distractors come from the letters she knows first.

Average values at each whole level (from the off-device harness):

| L | Trees: trees | Balloons: balloons, pops, speed | Feed: cookies | Mittens: mittens, lowercase | Sled: blocks, ghost letter, "What comes next?" | Hint delay | Look-alike |
|---|---|---|---|---|---|---|---|
| 1 | 2.0 | 4.0, 2.0, 37 pt/s | 2.0 | 2.0, 0% | 2.0, 55%, 0% | at once | 0% |
| 3 | 2.7 | 5.1, 2.4, 47 | 2.5 | 2.6, 0% | 2.8, 37%, 0% | 3.6 s | 8% |
| 5 | 3.3 | 6.2, 2.9, 57 | 3.0 | 3.2, 25% | 3.6, 19%, 0% | 5.0 s | 42% |
| 7 | 4.0 | 7.3, 3.3, 67 | 3.5 | 3.8, 70% | 4.4, 1%, 0% | 6.4 s | 75% |
| 10 | 4.0 | 8.9, 4.0, 82 | 4.0 | 4.0, 70% | 5.6, 0%, 70% | 8.5 s | 75% |

Activity details:

- **Sled.** The seats show a faint copy of the letter (55% opacity at level 1, gone by level
  7), so early on it is a matching task with the name said aloud. From level 7 the prompt may
  be "What comes next?" with no letter named, so she recalls the spelling of her name. A wrong
  block wobbles, the voice names it ("That one is F."), the seat's faint letter comes back, the
  right block glows, and the prompt names the letter again.
- **Mittens.** Lowercase trials start at level 4 and reach their cap of 70% just before level 7. Below level 7 they
  use letters whose lowercase looks like the capital (c, o, s, w, p); after that, any letter.
  Lowercase look-alikes (b/d/p, m/w, c/e/o) come in with the look-alike chance.
- **Feed.** Only animals whose name starts with the letter's usual sound (no owl). After a
  second wrong cookie the prompt gives the answer: "P! P is for pig!"
- **Balloons.** At least two targets are kept in view while pops remain; tapping a different
  letter wobbles it and names it, with no pop.

Starting levels: sled 1, trees 3, balloons 2, feed 1.5, mittens 2. On the first run, skills are
seeded once from the old `eg.animals.level` (1 to 6): trees `1 + 1.5 (old - 1)`, balloons and
mittens one below that, feed 3 at old level 5+, 2 at 4, else 1. The sled starts fresh.

## Letters she knows (per-letter memory)

EGSkill sets how hard; the scene decides which letters. Each letter has a Leitner box 0 to 4:
a Solo answer moves it up one, a Missed answer down two, a Hinted answer leaves it. The target
letter is picked by weight `1 + 2 (4 - box)`, times 1.3 for her name letters (E M B R) and 0.15
for the letter just used, so weak letters come back often.

Letter order: **E M B C R D S P W H F O**. Her name letters lead, then clear shapes; O is last
because owl does not start with the O sound. She starts with E M B C. When three quarters of
her letters reach box 2, the next one is introduced at the start of the next Trees activity:
"Ooh, a new letter!", with the hint shown at once and the trial not scored. The sled always
uses all of E M B E R, with its faint seat letters as support, so R gets practice before it is
formally introduced.

Saved under `eg.letters.boxes` and `eg.letters.known`, plus `eg.skill.letters.*`. On first run
the old `eg.animals.letterBoxes` are copied in (those keys held exactly the letters the old game
had introduced); after that the old keys are never read. Autoplay never saves.

## Feedback and rewards

- **No failing.** No buzzer, no lost progress. A wrong pick gets a kind naming ("That one is
  D.", or the wrong animal pops out happily with "D! D is for dog!"), the right answer glows,
  and the question is asked again. The wrong answer still teaches a letter name.
- **Re-prompts.** After 10 seconds of no touches the question is repeated with the hint, at most
  twice per trial. Tapping the question's picture (the hungry animal, the mitten on the line,
  the sled) repeats it. Popped animals in the trees giggle and make their sound when tapped
  between trials.
- **Rewards are the lesson.** Each right answer says the letter or the letter and word. There
  are sparkles, an occasional "Yay!" after a Solo answer, a star per activity, and confetti and
  the parade only at the end of a round.
- **Her name.** "Hello, Ember!", the sled, "E, like Ember!" on E prompts, "E is for elephant, and E
  is for Ember!", "That letter is in your name!" for M, B and R, and "Hooray, Ember!" at the end.
  The menu tile shows E M B E R on the sled, and the menu says "Ember's letters!".

## Art, sound, performance

Art lives in `Sources/Games/EGLetterArt.{h,m}`: 16 animals (rabbit added for R), trees, balloons,
cookies, mittens, ice blocks, the sled, and two backgrounds (meadow, and a snowfield with pines
and a distant castle, rendered on first use). Every node is built once in `buildScene` and reused;
activity layers are hidden when not in use. Balloon motion runs from C arrays in `update:` with
no allocation. New effects: `sfx_animals_rabbit` (two soft hops) and `sfx_animals_bells` (sleigh
bells), from `uv run tools/sounds_animals.py`.

Autoplay starts each visit on the next activity, picks a random level per trial, gives a wrong
answer first in about half the trials, waits for the delayed hint on some, taps the question
picture, and both taps and drags choices. The sled starts at the fourth seat in autoplay so a
27-second visit reaches the finale.

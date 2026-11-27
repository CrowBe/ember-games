# Animal Sounds: design note

Animal Sounds teaches early literacy: letter names (uppercase), the link between a letter and
a word ("C is for cow"), first-sound awareness, and, at the top level, rhyme. The animals are
the carrier: each one hides behind a lettered tree and says its letter when it pops out.

Player: Ember, age 3, pre-reader, starting to identify some letters and numerals.

## Research findings

1. **Letters in the child's own name, and above all the first letter, are learned first.**
   Justice, Pence, Bowles and Wiggins (2006) found that 4-year-olds were about 11 times more
   likely to know the first letter of their own name than other letters. Treiman and
   Broderick (1998) found the same own-name advantage for letter names, but not for letter
   sounds.
   [Justice et al. 2006 (PMC)](https://pmc.ncbi.nlm.nih.gov/articles/PMC2885812),
   [Treiman and Broderick 1998](https://sites.wustl.edu/treiman/files/2020/02/Treiman-Broderick-1998-Whats-in-a-name.pdf)
2. **Uppercase letters are usually learned before lowercase letters. Letter names help
   children work out letter sounds**, mostly for letters whose names contain the sound
   (B "bee", D "dee"). Researchers still argue about whether names or sounds should come
   first. For a TTS voice and a 3-year-old, letter names plus whole words are the safe choice.
   [Learning to name upper- and lowercase letters](https://lead.ube.fr/wp-content/uploads/2023/10/Learning-to-Name-Uppercase-and-Lowercase-Letters-in-Preschoolers-and-Kindergarteners-An-Investigation-of-the-Effects-of-Child-and-Letter-Related-Fac.pdf),
   [Roberts, Vadasy and Sanders, via ERIC](https://files.eric.ed.gov/fulltext/ED583491.pdf),
   [Piasta and Wagner review (PMC)](https://pmc.ncbi.nlm.nih.gov/articles/PMC2978809)
3. **Phonological awareness grows from large units to small units.** Rhyme and first-sound
   (onset) awareness come before work on single phonemes, and these skills grow a lot between
   ages 3 and 4. Rhyme is the easiest phonological task, but many 3-year-olds still find it
   hard, so it belongs at the top level only.
   [Anthony and Lonigan, developmental progression (PMC)](https://pmc.ncbi.nlm.nih.gov/articles/PMC4450148),
   [Anthony and Francis, Current Directions](https://homepage.villanova.edu/diego.fernandezduque/Teaching/CognitivePsychology/Lectures_and_Labs/s9Language/CurrDirPhonoAwareness.pdf)
4. **Spaced and expanding retrieval works for preschoolers.** Children remember more when
   practice comes back after short gaps that grow longer. Fading prompts (errorless learning)
   cut errors in preschool letter discrimination.
   [Haebig et al. 2021, retrieval practice in preschoolers](https://learninglab.psych.purdue.edu/downloads/2021/2021_Haebig_et_al_JSLHR.pdf),
   [Learning Scientists summary](https://www.learningscientists.org/blog/2022/2/3-1),
   [Errorless letter discrimination with fading, 1976](https://journals.sagepub.com/doi/full/10.2466/pms.1976.42.2.387)
5. **Educational apps work when the child is minds-on, engaged with the content, the content
   means something to her, and the app supports social interaction.** Extras that are not part
   of the learning goal (hotspots, unrelated mini-games, loud rewards) distract young children
   and lower learning, most of all for children who are easily distracted.
   [Hirsh-Pasek et al. 2015, "Putting Education in Educational Apps"](https://www.psychologicalscience.org/publications/educational-apps.html),
   [Takacs, Swart and Bus 2015 meta-analysis](https://journals.sagepub.com/doi/full/10.3102/0034654314566989)

## Design decisions

- **Uppercase only, letter names plus whole words.** Every voice line says the letter name and
  a word: "C! C is for cow!" No line uses a bare phoneme such as "kuh", which avoids the added
  schwa. Letters are drawn in Arial Rounded MT Bold, in one dark ink color, so color is never a
  shortcut to the answer.
- **E comes first, with "E, like Ember!"** E is the first letter introduced, it gets extra
  weight when a target letter is picked, and its lines connect it to her name. The elephant
  says "E is for elephant, and E is for Ember!"
- **Letters come in gradually.** The order is E C D P B S M W F H O: her name letter, then
  letters with clear, distinct shapes, and O last because "owl" does not start with the O sound.
  Four letters are active at the start. The next letter is added when 75% of the active letters
  have reached box 2. A new letter's first trial is errorless: the right tree glows and its
  animal peeks out at once.
- **Spaced repetition, lite.** Each letter has a Leitner box from 0 to 4. An answer with no
  help moves the letter up one box. A wrong tap moves it down two. An answer given after a
  hint leaves it where it is. The target letter is picked by weight `1 + 2*(4 - box)`, so weak
  letters come back often and known letters still appear. A letter is not repeated on two
  trials in a row.
- **Hints by time delay (fading prompts).** Level 1 shows the hint at once: the correct sign
  glows and the animal peeks out. Higher levels wait 4 to 7 seconds after the prompt ends
  before they show the same hint. After a wrong tap the hint appears right away.
- **Progression from easy to hard**, from recognizing a letter to linking letters and sounds:

  | Level | Trials | Choices | Hint delay |
  |---|---|---|---|
  | 1 | Find the letter | 2, shapes not alike | immediate |
  | 2 | Find the letter | 3, shapes not alike | 4 s |
  | 3 | Find the letter | 4, may include a look-alike (E/F, P/B, M/W, C/O) | 6 s |
  | 4 | Find the letter, or "Which animal starts with C?" | 3 | 6 s |
  | 5 | adds "What does cow start with?" (picture to letter) | 4 | 6 s |
  | 6 | adds "Which animal rhymes with hat?" | 4 (rhyme 3) | 7 s |

  Mixing trial types at levels 4 to 6 is interleaving, so she keeps practicing letter
  recognition while she works on first sounds.
- **Adaptive difficulty.** The level goes up after 4 unaided successes in the last 5 trials,
  and the game says "Wow! You're getting so good at this!" The level goes down quietly after 2
  trials with wrong taps in the last 3. The game starts at level 2, just above "beginning to
  identify letters". Progress is saved in NSUserDefaults under `eg.animals.level`,
  `eg.animals.letterBoxes`, `eg.animals.introduced` and `eg.animals.rounds`. Autoplay never
  writes these keys.
- **No failing.** A wrong tap still pops out a happy animal that names its own letter ("D! D is
  for dog!"), so she learns something from the wrong tap too. Then the right answer glows, its
  animal peeks out, and the prompt is said again. There is no buzzer and no lost progress.
- **Short rounds, calm rewards.** A round is 8 trials, about 1 to 2 minutes. Each correct
  answer gets a reward that is the lesson itself: the animal jumps out, makes its call, and says
  the letter and word. There are a few sparkles, and an occasional "Yay!" after an answer with
  no help. Confetti comes only at the end of a round, when every animal dances. A new round then
  starts with "Peekaboo!".
- **Voice for the chain of turns.** Tapping the sky card repeats the question. Re-tapping an
  animal that has popped out makes it giggle and say its sound ("The cow says moo!"). If she
  waits about 10 seconds, the question is repeated, at most twice per trial.
- **Animals tie into her themes:** farm (cat, cow, dog, duck, horse, pig, sheep, mouse), forest
  (bear, owl, frog), snow (penguin, seal) and sea (whale, seal), plus elephant for E. That makes
  15 animals across 11 letters. Some letters have two animals (C: cow and cat, D: dog and duck,
  P: pig and penguin, S: sheep and seal), so she learns that a letter goes with many words.

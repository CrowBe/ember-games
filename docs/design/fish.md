# Feed the Fish: design note

Learning goal: colour vocabulary past the basic eleven, attribute words (big/small, light/dark,
stripes/spots), descriptions that combine up to four attributes ("the big yellow fish with red
stripes"), two-step instructions, small counts inside a set, sorting by one rule (up to a
combined colour-and-pattern rule), and colour mixing as a stretch. Ember is 3, knows most basic
colours, and cannot read.

## Findings and what they changed

| Finding | Design decision |
| --- | --- |
| Toddlers understand basic colour words by about 30 months, but production and correct use keep improving to 4-5. The hard part is learning where one colour word stops and the next begins, not seeing the hue ([UEA eye-tracking preprint](https://ueaeprints.uea.ac.uk/66406/1/Accepted_manuscript.pdf), [colour-boundary learning paper](https://repositories.cdlib.org/content/qt0fd2k5pj/qt0fd2k5pj.pdf?t=op9xxj)). | Rung 2 puts near colours side by side: orange next to red and yellow, pink next to purple, grey next to white and black. Rung 3 adds light and dark pairs of one hue. |
| Toddlers learned colour words better from postnominal sentences ("this crayon is yellow") than from prenominal ones ("a yellow crayon") (Ramscar et al. 2010, *Cognitive Science*; [summary](https://www.scientificamerican.com/article/a-simple-trick-helps-kids-learn-colors/)). | Feedback lines are postnominal. A correct tap gets "That fish is pink!" and a wrong tap gets the colour she actually picked. Wrong taps teach the boundary instead of just saying "no". |
| Relative words like big and small are judged against nearby objects. At 2-4, children use them most reliably at the extremes of a set (["Big and little: nominal and relative uses"](https://experts.umn.edu/en/publications/big-and-little-nominal-and-relative-uses/), [Syrett 2007](https://linguistics.northwestern.edu/documents/dissertations/linguistics-research-graduate-dissertations-syrettdissertation2007.pdf)). | Big fish are almost twice the size of small ones, and every size task shows the target colour in both sizes at once. |
| Nearly all 3-year-olds sort correctly by one dimension, but most cannot switch rules partway through. Labels help them ([DCCS review](https://pmc.ncbi.nlm.nih.gov/articles/PMC7451357/), [3-year-olds in the DCCS](https://pubmed.ncbi.nlm.nih.gov/25441395/)). | Sorting keeps one rule for a whole round, says it aloud, and colours the homes. Sorting by size is a separate, later rule and is never mixed with colour sorting in one round. |
| Apps teach when the activity is active, engaged, and meaningful and serves a clear learning goal. Distracting hotspots and heavy effects lower engagement in learning ([Hirsh-Pasek et al. 2015](https://www.psychologicalscience.org/publications/educational-apps.html), [2021 coding study of 100 apps](https://pmc.ncbi.nlm.nih.gov/articles/PMC8916741)). | The tap is the answer. Ambient friends (octopus, turtle) stay at the edges or appear only at the round's end. Confetti comes only at the end of a round, and each correct answer gets a small chime. |
| Errorless teaching with progressive prompt delay keeps learners succeeding while support fades. A history of many errors slows later learning ([prompt-delay review](https://link.springer.com/article/10.1007/s10864-020-09407-0)). | Hint ladder: a wrong tap or about 7 s idle repeats the prompt. A second wrong tap or about 13 s idle makes the right fish glow. Wrong fish still munch happily. In sorting, a fish tapped twice swims home by itself. In mixing, the answer is revealed after a short wait, so she can answer before the reveal. |

## Round 2: combined attributes (findings and decisions)

| Finding | Design decision |
| --- | --- |
| Speech therapists grade spoken instructions by *information-carrying words*: words that rule out a choice the child can see. Clinical teaching norms put about 3 such words at age 3 and 4 at age 4, and services rarely go past 4 ([Cambridgeshire NHS: information carrying words](https://cambspborochildrenshealth.nhs.uk/services/cambridgeshire-childrens-speech-and-language-therapy-service/supporting-the-understanding-of-language/information-carrying-words/), [Southern Trust handout](https://southerntrust.hscni.net/download/687/understanding-of-language/12803/introduction-to-information-carrying-key-words.pdf); the norms trace to Knowles and Masidlover 1978 and are not peer-reviewed data). A word only carries information when the screen has a fish that it rules out. | The ladder counts these words, not adjectives. Prompts stay at 1-3 key words until near the top: "the yellow fish with red stripes" is 3, and "the big yellow fish with red stripes" (4) is the last rung. Distractors are built so that each named word rules out at least one fish. At the start of a rung only about half the words have to be used. By the end of it every word does (checked off-device: `tools/test_fish.sh`). |
| Three-year-olds integrate an adjective with its noun and find the referent by the end of the phrase, even with several distractors. They make the harder contrastive inference only when speech is slowed and the contrast is visually salient (Davies et al. 2021, *Cognition* 212, ["Three-year-olds' comprehension of contrastive and descriptive adjectives"](https://eprints.whiterose.ac.uk/172758); [preprint](https://par.nsf.gov/servlets/purl/10321132)). Toddlers process prenominal adjectives incrementally and use them to predict the noun ([Utrecht visual-world study](https://dspace.library.uu.nl/bitstream/handle/1874/426128/978_3_030_99891_2_4.pdf?sequence=1)). | Prompts use normal English order: size, then colour, then "fish", then "with red stripes" ("the big yellow fish, with red stripes"). The body colour comes before the noun, where she already processes it. The pattern comes after the noun as its own chunk, with a short natural pause, which keeps the speech slow. Stripes and spots are large, high-contrast, and outlined, so they are visually salient. |
| In 2- to 6-year-olds, attending to a conjunction of features is slower and less accurate than finding a single feature, and the cost grows with the number of items. It improves with age as search becomes more organised ([Lynn, Festa, Heindel and Amso 2020](https://dcnlab.psychology.columbia.edu/sites/default/files/content/Lynn_Festa_Heindel_Amso_2020.pdf), [Child Development 2024](https://academic.oup.com/chidev/article/95/2/391/8255371)). | The number of fish, the number of near-miss distractors (one word away from the target), and the hint delay rise together and slowly within each rung (3-7 fish). A conjunction prompt appears first with few fish and few near misses. |
| Working memory predicts how well 3- to 7-year-olds understand sentences with two ordered events ("before"/"after") ([Child Development 2015](https://academic.oup.com/chidev/article/86/6/1922/8264148)). | Two-step instructions ("Feed the big fish, then the spotty fish!") are a late stretch, with one attribute per step. Feeding them out of order still counts, but is scored as hinted, and the voice then repeats only the step that is left. |
| (Kept from round 1.) Postnominal colour sentences teach colour words better than prenominal ones (Ramscar et al. 2010). | Feedback stays postnominal. A wrong tap names the first word that differs: "That fish is pink!", "That fish has blue stripes!", "No spots on that one!". A right answer to a colour or pattern-colour prompt is confirmed the same way: "That fish has red stripes!". |

The lure. In "the fish with red stripes", the hardest distractor is a red fish with stripes of
another colour. It tests whether she maps "red" onto the stripes and not the body. In
"the yellow fish with red stripes", the hardest distractor is the swapped fish, a red fish with
yellow stripes. From partway through these rungs, every such trial includes the lure.

## Difficulty: four handicaps (EGSkill)

Each skill is a continuous `EGSkill` level that creeps up after solo answers and drops after
misses (see `Sources/Core/EGSkill.h`). The scene calls `-trialLevel` once before building each
trial and `-record:` once when the trial ends:

- **Solo**: right on the first try, with no reminder.
- **Hinted**: a wrong tap, an idle reminder, the mix reveal, a sorting tap-for-help, or two
  steps fed out of order.
- **Missed**: the glow showed the answer, or a sorting fish swam home by itself.

Each trial is generated from that level as a smooth function:

- **Rung.** `rung = floor(level - 0.5 + U(0,1))`. A new kind of prompt fades in over one level:
  at 4.3, rung 4 comes up 80% of the time and rung 3 20%.
- **Sim.** `sim = clamp(level - rung + 0.5)` is how far into its rung the trial is. It drives
  the fish count, `round(3.6 + 0.22 rung + 1.3 sim)` (4-5 on rung 1), capped at 7. It drives the near misses,
  about `k × (0.5 + sim)` for k named words. It turns on the lure (sim > 0.25-0.3), neighbouring
  colours as near misses (sim > 0.5), and pattern noise on colour rungs.
- **Hint delay.** The first hint waits `6 + 0.25 rung + 0.5 sim` seconds, about 6.5 s at the
  bottom and 9 s at the top. Longer prompts get more time.

**fish.find** (1-11.5), the attribute ladder:

| Rung | Prompt | Distractors |
| --- | --- | --- |
| 1 | "Feed the orange fish!" (2/3 of targets are less-common colours) | Far colours only, plain |
| 2 | "Feed the red fish!" | 1-3 neighbouring colours; patterns as noise |
| 3 | "Feed the light blue fish!" | The other shade is always there; later a shade of another hue |
| 4 | "Feed the big blue fish!" | Same colour in the other size, and the same size in other colours; all fish big or small |
| 5 | "Feed the spotty fish!" | Spots versus stripes and plain, in many colours |
| 6 | "Feed the blue fish, with stripes!" | Blue with spots or plain, and other colours with stripes |
| 7 | "Feed the fish, with red stripes!" | Red spots, blue stripes, and the lure: a red fish with blue stripes |
| 8 | "Feed the yellow fish, with red stripes!" | Each word changed once, plus the swapped red fish with yellow stripes |
| 9 | "Feed the small blue fish, with spots!" | Size, colour, and pattern near misses |
| 10 | "Feed the big fish, then the spotty fish!" | One fish per step, none fitting both |
| 11 | "Feed the big yellow fish, with red stripes!" | All four words needed; 7 fish |

**fish.count** (1-6): counts 2, then 3, then 4. Sometimes there is one extra matching fish, so
she has to stop at the number. From about level 3.5, she counts by size or pattern ("Feed three
spotty fish!"), and the distractors get closer and more numerous. The snow game's number voices
count along.

**fish.sort** (1-5.5): one rule per round, chosen with the same dithering at the round's
first trial. The rules are colour with 2 shells, colour with 3 shells, big/small, stripy/spotty
shells, and "the shell that looks just the same". In the last rule, the shells are red stripes,
blue stripes, and red spots, so every fish shares one attribute with a wrong shell. Sim adds
fish and pattern noise.

**fish.mix** (1-3.5): the three classic mixes, then all six. Later rounds add the result's
look-alike colours as lures, and the reveal waits longer (2.8 s, rising to 4.8 s).

**Rounds.** A round is 6 trials, ending with the treasure chest. Counting joins at slot 3 once
fish.find reaches 3. Mixing (on odd rounds) or a second count joins at slot 5 from 6.5. From
fish.find 4.5, every third round is a 3-trial sorting round. `EGSkill` supplies warm-up trials
at the start of each session and occasional easy review trials.

**Migration.** The first time the new game runs, the old `eg.fish.level` (1-9) seeds the
skills once: find 1.5-6, count 2.5 if she had reached counting, sort 1.6/3.3, and mix 1.5.
After that, the old level is never read.

**Autoplay** (`-EGAutoPlay YES`) cycles find, count, find, sort, find, mix. It sweeps each
kind's level over its whole range in 0.7 steps and ignores the handicap, which is not saved.
It taps a wrong fish on about a quarter of its moves, drags to wrong shells, and waits for idle hints.

## Art

Each look (body colour, pattern, pattern colour) is drawn once into a single 240×156 texture:
rim, body, stripes or spots, and face. It is cached in a capped table of 48 entries, so a fish
on screen is one sprite. Round 1 used four sprites per fish. The open mouth is a small extra
sprite that is shown only while the fish munches. Shells are also flattened per look. Stripes
are 0.088 of the fish width (about 11 px on a small fish on the iPad mini) and spots are 0.11-0.17,
each with a thin dark outline. A stripe or spot colour is used only when its CIE Lab distance
from the body is at least 65. This rules out pink on red, orange on yellow, white on pink,
and blue on purple.

## Voice

Combined prompts are composed from two clips played back to back. The first is a noun
phrase that ends in a comma, so Kokoro gives it a continuing intonation ("Feed the big yellow
fish,"). The second is a final phrase ("with red stripes!", "then the spotty fish!"). The
scene reads each clip's length from its WAV header and starts the next clip 50 ms before the
first one ends, which is its silent tail. Anything spoken later cancels the rest of the chain.
Single-attribute prompts and counts stay one clip each. Rungs 6-11 need 49 composable clips
(23 first halves, 26 second halves). One clip per combination would have needed about 330.
`tools/voice/fish.txt` has about 175 lines in total.

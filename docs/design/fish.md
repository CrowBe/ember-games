# Feed the Fish: design note

Learning goal: colour vocabulary past the basic eleven, attribute words (big/small, light/dark,
stripes/spots), combining two attributes, small counts inside a colour, sorting by one rule,
and colour mixing as a stretch. Ember is 3, knows most basic colours, and cannot read.

## Findings and what they changed

| Finding | Design decision |
| --- | --- |
| Toddlers understand basic colour words by about 30 months, but production and correct use keep improving to 4-5. The hard part is learning where one colour word stops and the next begins, not seeing the hue ([UEA eye-tracking preprint](https://ueaeprints.uea.ac.uk/66406/1/Accepted_manuscript.pdf), [colour-boundary learning paper](https://repositories.cdlib.org/content/qt0fd2k5pj/qt0fd2k5pj.pdf?t=op9xxj)). | Level 2 puts near colours side by side: orange next to red and yellow, pink next to purple, grey next to white and black. Level 3 adds light and dark pairs of one hue. |
| Toddlers learned colour words better from postnominal sentences ("this crayon is yellow") than from prenominal ones ("a yellow crayon") (Ramscar et al. 2010, *Cognitive Science*; [summary](https://www.scientificamerican.com/article/a-simple-trick-helps-kids-learn-colors/)). | Feedback lines are postnominal. A correct tap gets "That fish is pink!" and a wrong tap gets the colour she actually picked. Wrong taps teach the boundary instead of just saying "no". |
| Relative words like big and small are judged against nearby objects. At 2-4, children use them most reliably at the extremes of a set (["Big and little: nominal and relative uses"](https://experts.umn.edu/en/publications/big-and-little-nominal-and-relative-uses/), [Syrett 2007](https://linguistics.northwestern.edu/documents/dissertations/linguistics-research-graduate-dissertations-syrettdissertation2007.pdf)). | Big fish are almost twice the size of small ones, and every size task shows the target colour in both sizes at once. |
| Nearly all 3-year-olds sort correctly by one dimension, but most cannot switch rules partway through. Labels help them ([DCCS review](https://pmc.ncbi.nlm.nih.gov/articles/PMC7451357/), [3-year-olds in the DCCS](https://pubmed.ncbi.nlm.nih.gov/25441395/)). | Sorting keeps one rule for a whole round, says it aloud, and colours the homes. Sorting by size is a separate, later level and is never mixed with colour sorting in one round. |
| Apps teach when the activity is active, engaged, and meaningful and serves a clear learning goal. Distracting hotspots and heavy effects lower engagement in learning ([Hirsh-Pasek et al. 2015](https://www.psychologicalscience.org/publications/educational-apps.html), [2021 coding study of 100 apps](https://pmc.ncbi.nlm.nih.gov/articles/PMC8916741)). | The tap is the answer. Ambient friends (octopus, turtle) stay at the edges or appear only at the round's end. Confetti comes only at the end of a round, and each correct answer gets a small chime. |
| Errorless teaching with progressive prompt delay keeps learners succeeding while support fades. A history of many errors slows later learning ([prompt-delay review](https://link.springer.com/article/10.1007/s10864-020-09407-0)). | Hint ladder: a wrong tap or about 7 s idle repeats the prompt. A second wrong tap or about 13 s idle makes the right fish glow. Wrong fish still munch happily. In sorting, a fish tapped twice swims home by itself. In mixing, the answer is revealed after a short wait, so she can answer before the reveal. |

## Levels

The level is saved in `NSUserDefaults` as `eg.fish.level` (1-9, default 1). A round is 6
tasks (3 for sorting), about 1-2 minutes, and ends with the treasure chest opening.

1. **Colours**: 4 fish, all different colours. Targets lean toward orange, pink, brown, grey,
   black, and white.
2. **Close colours**: 5 fish, with distractors near the target's colour. Fish wear random
   stripes or spots, so she has to pick out the colour from other features.
3. **Light and dark**: light and dark blue, green, and purple. The other shade is always on
   screen.
4. **Big and small**: "the big blue fish". The same colour appears in the other size, and the
   same size appears in other colours.
5. **Stripes and spots**: pattern alone, or pattern plus colour ("the spotty pink fish").
6. **Count by colour**: "Feed two red fish" (2-3, sometimes with one extra red). The bubble
   shows the count as fish icons that fill in, and the snow game's number voices count along.
7. **Sort by colour**: drag fish to the shell of their colour (2 shells, then 3).
8. **Sort by size**: big fish go to the big shell and small fish to the small shell. Colours
   vary and do not matter.
9. **Mixing**: the octopus mixes two colours in the bubble ("Blue and yellow make..."). She can
   answer before the reveal. Both ingredient colours swim on screen as lures.

Every round from level 2 up (except the sorting levels) includes one review task from an
easier level. Review tasks are not scored.

**Adapting** happens only at the end of a round, so the rules never change mid-round. Each
scored task is graded as first try, needed one reminder, or needed the glow. She steps up a
level when at least 80% of the round was first try, and steps down one level when half or
more needed the glow. Otherwise she stays. In autoplay, the level cycles every task and
nothing is saved.

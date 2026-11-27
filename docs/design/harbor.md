# Ship Harbor: design note

Ship Harbor teaches shapes, matching, repeating patterns, size order and position words. The
player is Ember, age 3. She can't read yet, and she already knows circle, square and most colours.

## What the research says

1. **Patterning predicts later maths.** Rittle-Johnson's group found that preschool repeating-pattern
   skill predicts maths knowledge months later, even after controlling for earlier maths knowledge.
   It also predicts maths in grades 1, 4, 5 and 6, separately from spatial skill. Patterning
   training has improved preschool maths knowledge.
   ([Rittle-Johnson, Zippert & Boice 2018, ECRQ](https://cdn.vanderbilt.edu/vu-sub/wp-content/uploads/sites/280/2023/07/19031046/BRJZippertBoice.pdf),
   [Vanderbilt news 2016](https://news.vanderbilt.edu/2016/12/06/early-math-knowledge-related-to-later-achievement/))
2. **Pattern skills develop in a fixed order.** At about age 3, children notice and fill in AB
   patterns. Between about 4 and 7 they handle longer core units (ABB, AABB, ABC). AB is easier than
   longer units, and AABB is easier than ABC. Children duplicate a pattern before they extend it,
   and they abstract it (rebuild it in new materials) last.
   ([Stanford Preschool Math: Patterns at a Glance](https://preschoolmath.stanford.edu/toolkit/patterns-at-a-glance),
   [Miller et al., Vanderbilt poster](https://cdn.vanderbilt.edu/vu-sub/wp-content/uploads/sites/280/2023/08/04180531/ATPT_4b_Miller_etal_APS2013_poster.pdf))
3. **Shape knowledge needs atypical examples.** Young children recognise typical shapes but often
   reject a triangle that is rotated, skinny or unusually sized. Teaching with a mix of typical
   and atypical examples, and pointing out the defining features, gives better shape concepts
   than naming typical shapes alone.
   ([Verdine et al. 2015, J. Cognition & Development](https://pmc.ncbi.nlm.nih.gov/articles/PMC4808058),
   [Clements et al. 1999, JRME](https://www.nctm.org/Publications/Journal-for-Research-in-Mathematics-Education/1999/Vol30/Issue2/Young-Children_s-Concepts-of-Shape/))
4. **Hearing spatial words builds spatial skill.** Children who heard and used more spatial
   language as toddlers did better on spatial tasks at age 4½, controlling for overall
   vocabulary. Children usually learn *in* and *on* first, then *under*, then *next to*,
   *behind* and *in front of* at about 2½–3 years.
   ([Pruden, Levine & Huttenlocher 2011](https://pmc.ncbi.nlm.nih.gov/articles/PMC3372906),
   [Farran et al., spatial categories](https://discovery-pp.ucl.ac.uk/id/eprint/1503132/1/farran_spatialcategoryTDMay16.pdf))
5. **What makes an app educational, and how small hands use touchscreens.** The four pillars are
   active, engaged (not distracted), meaningful and socially interactive learning toward a clear
   goal. Distracting "enhancements" are the most common fault in apps.
   ([Hirsh-Pasek et al. 2015](https://www.psychologicalscience.org/publications/educational-apps.html))
   Children aged 2–3 can drag, but drag-and-drop errors mostly come from drop targets that are too
   small. Large targets, generous snapping and clear visual feedback while dragging all help.
   ([Nacher et al. 2015](https://riunet.upv.es/bitstream/handle/10251/64752/IJHCS-Nacher.pdf?sequence=2),
   [NN/g: children's physical development](https://www.nngroup.com/articles/children-ux-physical-development/))

## Decisions

- **Four activities take turns, one short round each** (about 1 minute): Docks (shape matching),
  Parade (patterns), Sizes (small to big) and Seagull (position words). The next activity is
  saved, so every session gets variety.
- **Each activity adapts on its own.** It has a level from 1 to 5, saved as
  `eg.harbor.level.<activity>`, plus good and poor streaks (`eg.harbor.good.*`, `eg.harbor.poor.*`).
  Only first-try success counts.
  - A round with every item right first time goes up a level.
  - Two rounds in a row at 75% or better go up a level.
  - Two rounds in a row under 50% go down a level.
  - A round with no first-try successes goes down a level straight away.
  - New players start at level 2, because level 1 is the old game and she is past it.
- **Errorless feel.** A boat dropped in open water floats home and doesn't count. A drop on the
  wrong target does count:
  1. The boat floats home with a soft *bloop*.
  2. The right target glows (a pulsing ring and a bounce) and the prompt plays again.
  3. After two misses, a gold star glides from the piece to its place, twice, which is the
     "show me" hint.
  - Idle for about 11 seconds: the prompt repeats (up to 3 times) and a piece wiggles.
  - No buzzer, no lives, no timers.
- **Docks**: pickup names the shape aloud ("Triangle!"), which ties the word to the shape at
  the moment she attends to it (finding 3).
  - L1: shape and colour both match (redundant cues); circle, square, triangle, star, heart.
  - L2: shape only. Docks are white with navy signs and the hull colours are unrelated, so colour
    can't give the answer. Adds rectangle and oval.
  - L3: four boats and all nine shapes (adds diamond and hexagon). Crate shapes are rotated and
    resized as atypical examples. A look-alike pair is often included (square/rectangle,
    circle/oval, triangle/diamond).
  - L4: two attributes. Docks form a 2×2 grid of colour × shape, so every wrong dock shares one
    attribute with the boat.
  - L5: two attributes, four boats, all shapes, atypical examples.
- **Parade**: a row of boats makes a pattern and the empty last slot pulses. She drags one of
  three boats from the pier into it. Each look has its own horn note and the row toots in order,
  so she can hear the pattern as well as see it. At L1–3 a wrong answer replays the toots before
  the question.
  - L1: AB by colour.
  - L2: AB by colour or shape.
  - L3: AB by shape, or ABB/AAB by colour.
  - L4: ABB, AAB, AABB or ABC.
  - L5: AABB, ABC, or ABB by shape.
  - Three puzzles per round, following finding 2.
- **Sizes**: two sets per round. When the line is complete, the boats toot from small to big,
  high to low, and the voice says "Small, bigger, biggest!"
  - L1: each berth shows the boat's own outline (size matching).
  - L2: as L1, with four boats.
  - L3: plain berths. Only a small boat icon on each sign, growing left to right, so this is
    real ordering.
  - L4: four boats.
  - L5: four boats with sizes closer together.
- **Seagull**: the scene changes to a lighthouse on an island, a rowboat and a stone bridge. She
  drags the seagull to the spoken place. When she gets it right, the voice repeats the phrase
  ("Under the bridge!") so she hears the word again at success (finding 4). Every place is a
  target, so a drop on the wrong place gets a hint.
  - L1: *in*, *on*, *on top of*. A glowing ring marks the place.
  - L2: adds *under* and *next to*, ring still shown.
  - L3: adds *at the bottom of* and *behind*. The ring appears only after a miss.
  - L4–5: four prompts in contrasting pairs (on / under the bridge, top / bottom of the
    lighthouse), so the word is the only thing that changes.
- **Calm rewards (finding 5)**: each success gets a small sparkle and a toot. There is one
  confetti burst per round. Animation is limited to the bob, bounce and wiggle.
- **Theme**: smiling cargo boats with shape crates, a lighthouse, a rowboat, a stone bridge and
  a generic pink castle on a cliff. No numerals or letters are taught here; those belong to the
  other games.

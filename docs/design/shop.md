# Ember's Shop: design note

Ember's Shop is a pretend-play game in Ember Play (`EGShopScene`, files `Sources/Play/EGShop*`).
Ember is the shopkeeper. Animal customers walk up to the counter and ask for things, and she fetches,
scans, takes the coins and bags. She is 3, can't read yet, counts past 10, knows most colours and is
starting on numerals. The game teaches three things through that play: how many, which one (describing
words) and what things cost.

## What the research says

1. **Pretend play is good for her, but it is not magic.** Lillard et al.'s review found no strong
   evidence that pretend play is uniquely necessary for development, and some evidence that it
   contributes to language, storytelling, social development and self-regulation. So the shop is a game
   she loves first, and the teaching has to earn its place inside it, not rely on "play" to do the work.
   ([Lillard et al. 2013, Psychological Bulletin](https://pubmed.ncbi.nlm.nih.gov/22905949/))
2. **Shop talk is number and money talk.** In pretend grocery play with 4-year-olds, the most common
   topics were prices and swapping money for goods. How much parents talked about money alongside
   numbers predicted the children's money-related maths. Money is rarely taught before grade 2 or 3, so
   this play is where it first shows up.
   ([Duong et al. 2024, J. Numerical Cognition](https://jnc.psychopen.eu/index.php/jnc/article/download/11351/11351.pdf))
   Teaching guides for pretend shops use the same ingredients: a till, play coins, price tags, orders.
   ([Illinois Early Learning: money tip sheet](https://ieltesting.web.illinois.edu/tipsheets/money/))
3. **"Give me three" is how number knowledge is measured and built.** In Wynn's give-a-number task a
   child is asked for a number of objects from a larger set. Children master one, then two, then three,
   one at a time, over about a year, and only later grasp that the last count word says how many
   (the cardinal principle, around 3 to 4). So Ember hears the number word while each item lands, the
   last number is the answer, and orders start at one to three before they grow.
   ([Wynn's give-N task and later work](https://pmc.ncbi.nlm.nih.gov/articles/PMC3151703),
   [measuring emerging number knowledge in toddlers](https://par.nsf.gov/biblio/10278121-measuring-emerging-number-knowledge-toddlers))
4. **Early counting is rote before it is one-to-one.** Skipping an object or counting one twice
   (coordination and keeping-track errors) is normal for months. Counting on from a number is a later
   strategy. So a wrong count is never a failure: the item goes back, and the voice and the bouncing
   goods count together, one to one. Counting on appears only as support, when two prices are added
   ("two ... three, four, five").
   ([IES: Teaching Math to Young Children glossary](https://ies.ed.gov/ncee/rel/math-young-children/pdf/TMYC_Glossary.pdf),
   [counting understandings in preschoolers](https://www.sci.sdsu.edu/crmse/msed/papers/johnson_et_al_2019_mtl.pdf))
5. **Colour and size words are slow and different from each other.** Two-year-olds find colour and size
   adjectives hard, learn colour words in a fixed order, and learn size words on a different path:
   they can match by size before they can name it. So colour and size get separate rungs, shown with
   different pictures (a swatch for colour, a big or small outline for size).
   ([Sandhofer & Smith 1999](https://babytalk.psych.ucla.edu/wp-content/uploads/sites/271/2021/03/Sandhofer_Smith_1999.pdf))
6. **"Fruit" and "drink" are harder than "apple".** Young children learn basic-level names first, and
   superordinate words ("fruit", "vegetable") are harder, but easier when they are linked to a name
   she already knows ("a carrot is a vegetable"). Category orders therefore come late (rung 5), and
   the helper names the thing and then the category when she gets it right ("Milk! A drink!").
   ([Rosch et al. 1976](https://www.cns.nyu.edu/~msl/courses/2223/Readings/Rosch-CogPsych1976.pdf),
   [basic-level bias in word learning](https://pubmed.ncbi.nlm.nih.gov/8126396/))
7. **Show, then guide, then let go, and prompts that fade.** The "I do, we do, you do" teaching and the
   prompt-fading rationale are in `harbor.md` (findings 6 to 9). The shop reuses them: a hand does the
   first step of the first example, her next try has strong hints and counts as at most Hinted, and
   the support (a full picture, then an outline, then a question mark) fades with her level.
8. **Active, meaningful, no distractions.** The four pillars and the large-target advice in `harbor.md`
   (finding 5) apply: big drop zones everywhere, nothing that can only be won, no timers.

## The game

She stands behind the counter. Shelves hold 21 goods in tidy rows (apples red and green, big and small,
pear, banana, orange, strawberry, watermelon big and small, carrot, broccoli, tomato, bread, cupcakes
pink and blue, big and small, cookie, milk, juice). On the counter are a scanner, a till with a display and
drawer, and a bag. A snowy window is behind the customer. Everything is drawn in code.

One customer, in order:

1. The door bell rings and an animal walks in (bear, fox, penguin, rabbit, cat, hedgehog, seal or mouse),
   says "Hello!" and waves. The animals differ: pace, hops or waddle, size of wave, high or low voice.
2. A bubble pops up with pictures (no words) and the voice says it: "Can I have / three / apples / please!"
   Then it is quiet.
3. She drags goods from the shelves to the counter. Each good names itself when touched ("Apple!", unless a
   request is being said) and a copy is carried, so the shelf never runs out. On the counter it lands in the
   next slot and the helper counts it ("One!", "Two!", "Three!"). The bubble fills in as she goes: ticks on
   pictures, dots turning bright. Dragging a good back to the shelves takes it off the order.
4. A sparkle, then the scanner glows and pulses and the helper says "Now scan!". She drags each good over it
   or taps it (a tap scans the next one). Beep, a tick on the good, and the till display counts up (out loud
   only when the goods have prices).
5. The till says the price ("Three coins, please!") and the customer answers "Here you go!" and puts coins
   down. The coins and the drawer glow. She drags the coins into the drawer, counting together.
6. The goods hop into the bag, the customer says "Thank you!" at the coins and "Bye-bye!" at the door, and
   walks out with it.
   Each customer lights one lamp on the sign; the third lights the shop up with bunting and confetti.

Everything is also a toy: the scanner beeps for anything held over it, the keys boop and show a number
that is spoken, the bell dings, the bag rustles, tapping a customer or the bubble says the order
again. Nothing is a gate except the order itself. There are no timers, no buzzers and no words to read.

## Difficulty: three skills, one customer each

Each customer is one scored trial of one skill, and a round is three customers, one per skill in a
random order. Each skill is an `EGSkill` (`eg.skill.shop.<name>`); the customer's order is built at
`trialLevel`. The order model is plain C (`EGShopModel.h`) and is checked off the device by
`tools/test_shop.sh`.

- Solo: no wrong try and no hint. Hinted: a wrong try, an idle hint, or the guided try after a demo.
  Missed: the hand had to do it.
- Count and find orders are scored when the goods are right. Money orders are scored when the coins are.
  A mistake in an unscored part of the order is still corrected kindly, but does not count against that skill.
- Rungs unlock at a level. The newest comes up 45 to 80% of the time, otherwise one of the two before it.
  The knobs within a rung (largest count, how long support lasts) follow the level smoothly.

| Skill | Rung (unlocks at) | What she is asked | Bubble shows |
|---|---|---|---|
| `shop.count` | `count.pics` 1.0 | 1 to 3 of one kind ("two bananas") | that many pictures |
| | `count.dots` 2.0 | 2 to 6 | one picture and dots |
| | `count.two` 3.0 | two kinds, each 1 to 4 ("two bananas and three carrots") | two pictures with dots |
| | `count.numeral` 4.0 | 3 to 10 | picture and numeral |
| | `count.big` 5.0 | 8 to 12 (past ten) | picture and numeral |
| | `count.more` 5.8 | 2 to 8, then "one more, please!" (counting on) | dots or numeral, then one extra |
| | `count.mixed` 6.5 | two kinds, 2 to 6 each, numerals | two numerals |
| `shop.find` | `find.name` 1.0 | "a banana" | the picture |
| | `find.colour` 1.8 | "a green apple", "a pink cupcake" | picture, later outline and swatch |
| | `find.anycolour` 2.6 | "something yellow" (any of them is right) | a swatch |
| | `find.size` 3.4 | "a big watermelon", "a small cupcake" | picture or outline, drawn big or small |
| | `find.category` 4.2 | "something to drink", "a fruit", "a vegetable", "a treat" | a question mark |
| | `find.combo` 5.0 | "a big red apple" (one right answer) | picture, later outline and swatch |
| | `find.two` 5.8 | "a green apple and something to drink" | two of the above |
| `shop.money` | `money.one` 1.0 | one item, 1 coin; one coin on the counter | picture and price tag |
| | `money.two` 1.7 | 2 coins, exactly the coins on the counter | tag with 2 |
| | `money.three` 2.4 | 3 coins | tag with 3 |
| | `money.pile` 3.1 | 1 to 3 coins out of a pile of five; green button to say "that's right" | tag |
| | `money.total` 4.0 | two items, total 3 to 5, pile of up to six, display counts on | two tags |
| | `money.numerals` 5.0 | two items, total up to 6, tags show the numeral only | two numeral tags |

Skills run 1 to 7 (count, find) and 1 to 6 (money). A new skill starts at 1.0.

### Money and prices

Prices are 1 to 3 coins per kind (apple, pear, banana, orange, tomato, carrot, cookie 1; strawberry,
broccoli, bread, cupcake, juice 2; watermelon, milk 3). Price tags appear only in money orders. In count
and find orders everything costs one coin, so a bill never needs more counting than the order itself.
When the customer puts down exactly the price, the last coin finishes the sale. Once there is a pile
bigger than the price, she decides when she has counted enough and presses the green button. Too many
gets "Oops, I only need three!" and the extras come back out one at a time, then "Press the green button!";
too few gets "I need three coins, please!".

### Wrong tries are teaching

- A wrong good hops back to its shelf while the right ones glow: "That's a pear." "I'd like an apple, please!"
  The correction names what is wrong (the item, the colour, the size, or the kind) and what is wanted.
- A good that is the right kind but too many: "Oops, I only need three!" One goes back
  and the helper counts the ones on the counter together, each bouncing in turn.
- After a wrong try on a line that was an outline, a swatch or a question mark, the bubble shows the picture.
- A second wrong try, or about 27 seconds with no touch, shows the hand. Before that, each idle nudge says the
  same short request again (the order, "Now scan!", or the price) and glows the next thing to do.

### Instruction: I do, we do, you do

The first time a rung comes up (and again after a week away, or after she needed the answer or struggled
twice running) the customer asks, then a voice says one short thing and a hand does the first step for real
("Watch me get them one by one!" then "Your turn!"). Her try has strong hints (a glow, again after 4 seconds of nothing) and can score at most
Hinted. At most two new rungs come up per round. Taught rungs are saved in `eg.shop.taught`; autoplay
starts with nothing taught so every demo runs.

Scanning and taking coins have their own first-time demos (`mech.scan`, `mech.coin`), not scored.

The demo line is one sentence that goes with the hand: "Watch me get them one by one!", "Watch me count the
dots!", "Watch me get one kind first!", "Listen for the colour, then watch me!", "Any one of that colour will
do!", "Watch me scan it!", "Watch me put the coin in!", "Watch me take just what we need!", "Watch me add them
up!" and so on (`EGScriptDemoClip` has the full list).

## Voice and pacing

Ember is 3 and can't read, so the voice is the interface. Each beat of a customer says one thing to do and
then is quiet; the visual cue (the bubble, the scanner glow, the coins and drawer glow) says the same.

| Beat | Said | Then she |
|---|---|---|
| order | "Hello!" "Can I have three apples, please!" | fetches goods |
| scan | "Now scan!" (scanner glows) | takes each good to the scanner |
| pay | "Three coins, please!" "Here you go!" (coins and drawer glow) | drags the coins into the drawer |
| goodbye | "Thank you!" at the coins, "Bye-bye!" at the door | watches them go |

Between the beats the shop only counts and names ("One!", "Green apple!"), and there is no praise to talk
over the last count: a sparkle does that job. A first-time demo adds one sentence for the hand to go with.

### The rules, encoded in the speech queue

All speech goes through one queue (`EGShopSpeech.h`, plain C). The scene never plays a clip itself;
`tools/test_shop.sh` fails if it does. What is said at each beat is in `EGShopScript.h`, shared by the scene
and by the transcript printer.

- **Gaps belong to the clip, not the call site.** Clips that make one sentence flow, about 0.15 s apart
  ("Can I have" / "three" / "apples" / "please!"). A new sentence takes 0.5 s, a change of speaker (customer to
  helper) 0.7 s, and the numbers of a counted run 0.3 s. These are the silences heard: each clip file ends
  in about 0.1 s of silence, which the queue takes off its length.
- **Classes decide who may interrupt.** A prompt (the order, a correction, the price, "Now scan!") is never cut
  off and nothing is said over it. Feedback (counts, names of what she fetched, thanks) waits its turn behind
  it. Incidental talk (a good's name when touched, a till key's number) is dropped while anything else is
  said or waiting, and never held for more than a moment, so it cannot arrive late.
- **A prompt asked for again does nothing** while it is being said (tapping the customer during the order).
- **At most 3 sentences before she can act**, one idea in each, 8 words or fewer. A two-kind order is two
  sentences ("Can I have two bananas." "And three carrots, please!").
- **An idle nudge says the same short request**, with a glow. Then the hand.

### Reviewing the pacing

`tools/test_shop.sh --script [count|find|money|<rung>] [low|high]` prints a transcript for a sample customer of
each rung: speaker, class, text, start time, and the silence heard before each line (the pauses inside a
sentence are printed between its clips, in hundredths of a second). The low customer is the first time the rung
comes up (its demo runs, a high voice, and the first of each skill gets the scan and coin demos); the high one is
a later visit (no demo, a low voice). `tools/test_shop.sh` runs the same simulation for 25 random orders of each
and checks the clips exist and are level, clips never overlap, gaps are as designed, no sentence is over 8 words,
and no more than 3 are said before she can act.

### The voices

Orders are composed from short clips, never recorded whole. Customers are a high or a low voice (pitch 1.14 or
0.88) and the helper who counts and explains is the default voice. The same vocabulary therefore exists three
times (about 250 lines). `tools/gen_shop_lines.py` writes `tools/voice/play/shop.txt`; `tools/gen_voice.sh
play/shop` makes the clips; `uv run tools/level_shop_voice.py` then levels them (peaky words like "apple" come out
4 dB quiet) and pads each with 0.02 s before and 0.10 s after, which is what the queue's gap timing assumes.

All three voices speak at the same pace (speed 0.76, a little under Kokoro's default 0.88, so the words are
unhurried). A pitch shift also changes tempo like a tape, so a customer line carries a tempo that puts the speed
back; before, the high customer ran 14% faster than the helper and the low one 12% slower. Describing words
before a noun ("green" / "apple!") have no end punctuation so they flow into the noun.

## Autoplay

`-EGAutoPlay YES` serves real customers through the touch handlers: it walks every rung of every skill in
turn, drags goods to the counter (often wrong, sometimes too many, sometimes dropped back on the shelf),
scans by drag or by tap, moves coins (sometimes dropping them elsewhere, and pressing the green button
too early). Idle nudges and the hand come up on their own.

## Files

| File | What is in it |
|---|---|
| `EGShopModel.h` | plain C: goods, wants, orders, rungs, rules |
| `EGShopSpeech.h` | plain C: the speech queue (gaps, classes, who may interrupt) |
| `EGShopScript.h` | plain C: what is said at each beat, built from the model |
| `EGShopScene.m` | scene, touches, autoplay |
| `EGShopFlow.m` | customer loop, speech tags, demos, hints, scoring |
| `EGShopCounter.m` | goods on the counter, order bubble, till, coins |
| `EGShopArt.m` | every texture, drawn once |
| `tools/test_shop.sh`, `tools/test/shop_orders.c` | off-device order test |
| `tools/test/shop_script.c` | off-device pacing check and the `--script` transcript |

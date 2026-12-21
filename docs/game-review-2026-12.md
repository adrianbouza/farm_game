# Sementeira: game review (December 2026)

A review of the game as it stands on `feature/playtest-11`, with the three uncommitted fixes
of 18 December applied. It suggests no new mechanics and no new map: everything here is a
fix, a tuning choice, clearer guidance, or something outside the game loop (sharing,
notifications, the store page).

## The short version

The game is in good shape where it has been play-tested: the first half hour is dense and
generous, the art reads well, saves are safe, and the logs are clean. The problems are in
the parts no play-test has reached yet (from about minute 40 on) and in what happens outside
a session.

What I would do first, in this order:

1. **Stop drawing crops that are not there.** Every unlocked field block draws about
   370,000 hidden triangles in every pass. With all ten blocks the view over the fields draws
   14.6 million triangles a frame, against 0.5 million on a new farm. This is the largest
   risk for frame rate, heat and battery on a phone. (Measured.)
2. **Show the way out when the stand is full.** The stand holds 6 shelves, then 10, and only
   the $40,000 Country Store holds all 17. When it is full, the next shelf's pad is simply
   hidden, and the journal never mentions the Farm Shop or most shelves. In the long bot run
   the stall's six places filled up, the bot never built the Farm Shop, and bread, pies, eggs
   and strawberries were made for 95 minutes with no shelf to sell them on.
3. **Do not let one journal goal freeze the journal.** Goals are paid strictly in order. A
   goal the player skips holds back every later reward ($63,700 of the $66,865 total sits
   after goal 35) and all later guidance.
4. **Stop tall grass from filling the basket by accident.** Grass is cut by walking into it,
   and the Old Copse and Field Stones stand beside it. A basket full of unsellable grass
   carries nothing else until it is emptied at a bin.
5. **Repair the pacing safety net.** Both pacing bots dead-lock on that grass and CI ignores
   it, so the pacing reports have meant nothing since the copse was added.
6. **Look at the price ladder as a whole.** The 42 pads of the main line cost $17,550 in
   total; the other 54 cost $648,120. The Jam Cottage, the last workshop, costs $130.
7. **Give players a reason and a reminder to come back**, and something to show other
   people. Today the game has no notification, no share button, no Game Center, no cloud
   save, and offline earnings stop at $600 to $4,000.

## How I looked, and what I did not do

| What | How |
|---|---|
| Progression data | Dumped all 104 unlocks, 35 upgrades, 8 restorations, 12 recipes, 65 goals and 36 achievements from the running game and analysed the graph: order, prerequisites, materials, costs. |
| Pacing | Five bot runs (four focused, one casual), up to 180 game minutes. Two were helped past bot limits, as noted where it matters. |
| Rendering load | Draw calls and triangles per frame in a real window (Mac, 1280x720), new farm and everything unlocked, five camera spots. |
| Collisions | A scan of every solid body for something visible in it (now a permanent world check). |
| First impression | Screenshots of a new farm, a full farm and the journal. |
| Code | Saves, offline earnings, the journal's step logic, shelf room, the harvest combo. |

Not done: no play on a real iPhone, no human play-test, no check of the sound, the portrait
layout, the quality of the translations or the store page. The bot is a simple greedy
player: it never taps a shelf and never fills a vehicle order. Where a finding rests on the
bot alone I say so.

## 1. Bugs and risks

| # | What | Evidence | Weight |
|---|---|---|---|
| 1 | Hidden crops are drawn | Each block keeps 15 crop meshes (5 crops x sprout, ripe, golden) with 12 instances each; unused ones are shrunk to 0.0001 and still sent to the GPU (`Field._update_cell`). 370,000 triangles a block, 3.7 of the scene's 4.65 million with ten blocks. A ripe strawberry plant alone is 8,084 triangles, a tomato vine 3,968. | High on phones |
| 2 | Pacing bots dead-lock; CI hides it | Basket 18/18 cut grass at minute 37 (focused) and minute 10 (casual); the bot then stands at a tree for good. The CI steps are `continue-on-error`. | High for tuning |
| 3 | Shelf pad hidden with no reason given | With 6/6 shelves and Stand level 3 or 4, the bread shelf's pad is not shown. The Farm Shop's pad shows locked on "Stand Level 5", a level nothing asks for, and nothing links the two. | High |
| 4 | Journal step can name the wrong thing | For a shelf with no room, the step reads "First: " followed by the shelf's own name (`GoalTracker._missing_name` falls through to it). Read in code, not seen on screen. | Medium |
| 5 | Journal asks for the Jam Room before the Farmhouse | Goals 61 and 62 need the restoration that is goal 63. The journal copes ("First: Farmhouse"), but the order is backwards. | Low |
| 6 | "In the Flow" may be out of reach | A 50-harvest combo with 1.5 s between cuts, on a farm of 40 cells. The steps (10, 25, 50) date from 16-cell fields. Not proven either way. | Low |
| 7 | Stale text | Farm Block 1 says "nine cells"; a block has four. The README says the farm starts with $20; it starts with $10. | Low |
| 8 | Navigation error at every farm start | "navigation map query failed because it was made before first map synchronization". Harmless, but it is the only error in the logs. | Low |
| 9 | Achievements go nowhere | Game Center reporting is written but no plugin is in the export. | Medium for retention |

Fixed on 18 December and waiting to be pushed: the launch picture that changed size, the
11 seconds of frozen loading bar, the invisible wall in the Farmhouse garden.

### On number 1

Three changes, smallest first:

- Hide a crop's mesh while the block has no cell showing it (one `visible` flag per mesh),
  or use `visible_instance_count`. A block that grows carrots then draws carrots only.
- Give the golden variant the ripe mesh with a material override on the instances that are
  golden, instead of a third mesh.
- Lower the strawberry and tomato plants. At this camera distance 8,000 triangles a plant
  buys nothing.

The whole scene is otherwise modest: 330 to 390 draw calls on a new farm, 800 to 1,240 with
everything open, where the outline pass doubles them. Worth measuring on the phone once
number 1 is done, with the FPS line of the debug overlay.

## 2. Progression: where it flows and where it stops

### The shape of three hours

The fairest run (focused bot, 180 minutes, the tap-only goal credited, grass emptied three
times):

| Half hour | Purchases | New things (pads, workers, restorations) | Income per minute |
|---|---|---|---|
| 1 | 49 | 24 | $75 |
| 2 | 78 | 8 | $320 |
| 3 | 48 | 10 | $560 |
| 4 | 25 | 2 | $690 |
| 5 | 18 | 7 | $860 |
| 6 | 10 | 2 | $930 |

After three hours: 50 of 104 unlocks, 4 of 8 restorations, 38 hearts in hand. Milestones:
first helper 2:49, Stone Mill 14:09, tomato seeds 15:22, Sawmill 15:59, pumpkin seeds 64:08,
Bakery 84:50, strawberry seeds 112:09, Chicken Coop 147:24.

Read with care: this bot never fills an order, so its journal stood at "Fill a pickup
order" from minute 40 and it missed about $64,000 of goal rewards. A player who follows the
journal is faster than this. A player who skips one goal is not.

What the table shows regardless: the first half hour hands out a new thing every 75
seconds, and the fourth and sixth half hours hand out two each, with upgrades in between.
(Five of the seven in the fifth are extra chickens bought in one minute.) The hour from
minute 87 to minute 147 has three new things. That is where I would expect people to leave.

### The stand's shelf room

- 2 places at the start, 6 with the Farm Stall, 10 with the Farm Shop, 18 with the Country
  Store. The farm makes 17 products with a shelf.
- The journal asks for 7 shelves: carrot is there, then wheat, flour, tomato, sauce, pumpkin
  and strawberry. It never asks for bread, pie, jam, eggs, milk, cheese, cake, truffles,
  wool or cloth, and it never asks for the Farm Shop or the Country Store.
- The Farm Shop needs Stand level 5, 40 planks, 30 bricks and $750. The Country Store needs
  Stand level 7, $40,000, 80 bricks, 60 planks, 8 hearts and 10 cloth. Cloth comes from the
  Loom ($30,000), which needs the Sheep Fold ($25,000 and 5 hearts), which needs the
  Footbridge.
- So seven products cannot be put on sale until about $95,000 has been spent on the way to
  the Country Store. A player who builds the Dairy ($12,000) or the Pig Sty ($15,000) with
  ten shelves taken makes cheese and truffles that only vehicle orders will take.

Suggestions, none of them a new mechanic:

- Keep a full stand's next shelf pad visible but locked, with what it waits for written on
  it ("Farm Shop"), the way a worker's pad shows "Bigger Hut 3".
- Show the Farm Shop and Country Store pads as soon as the stand is full, locked on "Stand
  level 5" if need be.
- Add journal goals for the Farm Shop, the Country Store and the missing shelves, each
  placed after the building that makes the product.
- Consider whether the Country Store should need cloth at all. It makes the last building
  of the animal line a condition for selling the first product of the same line.

### The journal

- Strictly sequential (`GoalTracker.current` is the first goal not done). In my two long
  runs it stood at "Make a shelf bigger: tap it" for 140 minutes and at "Fill a pickup
  order" for 140 minutes. Those were bot limits, but they show what a skipped goal does.
- Rewards are back-loaded: goals 0 to 18 pay $355, 19 to 35 pay $2,810, 36 to 64 pay
  $63,700. The money a late player needs most is the money a stalled journal holds back.

Suggestions: pay a goal when its condition is met whatever the order, and let the journal
show the first open goal the player can act on. Or keep the order and add a quiet "skip"
after a few minutes on the same goal.

### Prices

- The main line is solved by `tools/pacing_plan.py` against measured income and comes out
  cheap and uneven: Bakehouse $400, then Bakery $110; strawberry seeds $1,100, then Jam
  Room, Jam Cottage, jam shelf, strawberry harvester and jam runner at $130 each. 38 of its
  42 pads cost under $1,000.
- Everything else keeps its list price: Chicken Coop $2,000, Cow Barn $8,000, Dairy $12,000,
  Sheep Fold $25,000, Loom $30,000, Country Store $40,000, hórreos up to $34,000, Farm Block
  8 at $1,100 and then Block 9 at $60,000 and Block 10 at $120,000.
- A price tells the player what a thing is worth. A $130 Jam Cottage next to a $10,000
  truffle shelf tells them nothing, and the jump from a $1,100 world to a $25,000 world
  arrives without a bridge.

You have said the slower mid-game is fine, and I have not touched it. If you do revisit it,
I would look at the ladder as one curve rather than two, and at the hour from minute 87 to
147 first.

### Other things the runs showed

- **Always behind.** The Busy level sat at 1, the quietest, for 79% of the run, with the
  director's list of needs "at the limit" nearly all the time. Carrot and pumpkin shelves
  were full 69% and 42% of the time while tomato and sauce were empty over 40%. Even at its
  calmest the mid-game asked for more than one farmer could do. A bot is not a person, so
  this needs a human check, but if it holds, the first Runners and harvesters for each new
  crop come too late or cost too much attention.
- **Hearts are not a wall at this pace.** The farm needs 95 in all. The bot earned 30 from
  happy customers in three hours and held 38. Worth watching again once orders are played.
- **Materials before their workshop.** Level 3 of Fertiliser ($45), Seed Deals ($45) and
  Hardy Seeds ($60) needs planks, so these cheap tracks stop at level 2 until the Sawmill.
  Harmless at the bot's pace (Sawmill at minute 16), but the panel should say "needs the
  Sawmill" rather than show a material the player has never seen.
- **Offline earnings stay small.** Half the automated income, capped at $600 rising to
  $4,000 with Night Shift. At three hours the farm earns $900 a minute, so a night away
  pays four minutes of play. See section 4.

### Tall grass

Grass within 0.95 m is cut whenever the basket has room. The copse and the field stones,
the only wood and stone before the Woodlot and the Quarry, are next to the patch. Options
that change no mechanic: cut grass only while something wants it (a field that needs
scraps, a journal goal, the Hay Baler); or never let grass take the last places of the
basket; or let the farmer drop it anywhere.

## 3. The first minutes

- The opening is good. A new farm shows one clear instruction, a dotted trail and one pad.
  The bot bought Block 2 after 26 seconds and had a helper before minute 3.
- There are three screens between "Play" and the farm on a first launch: save slots, farmer
  editor, farm name. For a game people try on impulse I would start a first-time player on
  the farm at once with a default farmer and name, and offer the editor from the pause menu
  (it is already there as "Change outfit").
- The home screen and journal are clean. The level titles in Galician (Aprendiz,
  Xornaleiro, Labrego) are a nice touch and should stay untranslated.

## 4. Coming back tomorrow

What exists: autosave every 10 seconds and on pause, atomic writes, a "Welcome back" card,
rush hours, lucky parcels, the harvest combo, product stars, farm levels, 36 achievements
and a completion percentage. That is a solid base inside a session. Between sessions there
is almost nothing.

- **Local notifications**, two or three at most: the farm has stopped earning (the offline
  cap is reached), a restoration or building finished, a cargo ship is in port. No server
  needed.
- **Make the night worth it.** Let the offline cap follow the farm's income (for example a
  number of hours of it) instead of a fixed sum that the prices outgrow.
- **End a session on a promise.** On the pause menu and the home screen's Continue button,
  show the next thing and how far it is ("Bakery: $260 of $400").
- **Game Center.** The reporting code is written; ship the plugin. Achievements then show
  on a friend's profile, which is free reach.
- **iCloud save.** Today a new phone or a reinstall loses the farm. Nothing ends a
  player's time with a game faster.
- **A daily reason that is not a mechanic.** The cargo ship already has a 15-minute
  cooldown; a ship that calls once a day with a better deal is a schedule, not a system.
- **Measure it.** There are no analytics, so nobody knows where players stop. Five events
  would do: first sale, first helper, first restoration, session start, session end, each
  with the minute of play.

## 5. Being shared

Nothing in the game can be shared today. No game goes viral on request, but these make it
possible, and they use what is already built:

- **The build time-lapse is the clip.** A ruin becoming a granite building in a few seconds
  is exactly what short video rewards. Offer "Save this clip" or at least "Share a picture"
  when a restoration finishes, with the farm's name on it.
- **A farm postcard.** The save slots already take a thumbnail. A share button in the pause
  menu that sends a larger picture with the farm name, level title and completion
  percentage costs little.
- **Lean on Galicia.** Hórreos, granite, the level titles and the name are the game's
  identity and the one thing no other farm game has. Use it in the store text, the
  screenshots and the trailer.
- **Add Galician, and European Portuguese.** The game ships in six languages and not in the
  language of the place it is set. A Galician version is a story local press and
  communities will carry by themselves. The existing translations are machine-made and need
  a fluent reader before release, as the README says.
- **Before and after.** The first frame of a new farm (ruins and bare soil) beside the same
  view at 100% is the store page's best picture, and a natural thing for a player to post
  at the Grand Opening.
- **The store page**: a 15 to 20 second preview that opens on the time-lapse, five
  screenshots that each say one thing, and the word "Galicia" in the subtitle.

## 6. What to keep

- The first half hour: its rhythm is the best part of the game.
- No action button, pads that keep partial payments, nothing that ever takes anything away.
- The journal's single arrow and trail.
- The safety of the saves.
- The world checks and the test suite (1,707 checks), which made this review far quicker.

## Appendix: numbers

- Scene load, Mac, 1280x720. New farm: 330 to 390 draw calls, 0.45 to 0.86 million
  triangles a frame. Everything open: 800 to 1,240 draw calls; 14.6 million triangles over
  the fields, 9.1 million over the workshops, 1.0 to 1.4 million elsewhere.
- Money: all unlocks $666,615, all 195 upgrade levels $612,417, restorations $3,320, goal
  rewards $66,865.
- Still unbought after three hours of the fair run: 54 things for $648,120. Of that, animals
  and their workshops $204,500, blocks 9 and 10 $180,000, stand and farmhouse stages
  $125,750, hórreos $111,000, the whole jam line $1,750.
- Materials for everything: 244 logs, 601 stones, 1,491 planks, 1,261 bricks, 35 cloth.
- Hearts for everything: 95.

## Follow-up: what was applied (19 December 2026)

Points 1 to 6 of the short version and the smaller bugs were applied; point 7 (what brings
players back and lets them share) was left for later, as asked. The details are in the
README under "After the review of December 2026"; the tests are `tests/review_tests.gd`.

| Point | State |
| --- | --- |
| 1. Hidden crops drawn | Fixed: 1.0 to 1.8 million triangles a frame over the fields (14.6 before); lighter tomato and strawberry plants |
| 2. A full stand shows no way out | Fixed: the shelf's pad stays, locked, and names the stand level or stage it waits for |
| 3. One goal freezes the journal | Fixed: goals for every shelf and stand stage, paid in any order, and a Later button |
| 4. Tall grass fills the basket | Fixed: cut only while the bins, the Hay Baler or a goal want it, half a basket at most |
| 5. Bots dead-lock, CI hides it | Fixed: the bots follow the journal's taps, no longer lose their logs in the compost bins, report dead-locks and stalls, and CI fails on either. Both 55-minute runs end clean (155 and 141 purchases) |
| 6. Two price curves | Fixed for the main line, the jam line, blocks 9 and 10, the gardeners and the Country Store |
| 7. Coming back and sharing | Not done |
| Smaller bugs | "Nine cells", the 50-harvest combo (now 20), the navigation error at start, the README's $20, "First: Sawmill" on what asks for planks or bricks too early |

Two corrections to the review itself, found while applying it: the 3,968-triangle plant is
the tomato vine, not the pumpkin; and at a full stall the Farm Shop's pad was shown (locked
on "Stand Level 5"), only the next shelf's pad was hidden.

Left out on purpose: skipping the farmer editor on the first launch (a matter of taste, and
the editor is part of the game's charm).

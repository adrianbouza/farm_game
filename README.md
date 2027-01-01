# Sementeira

(Called "Harvest Haul" until play-test 13.)

A casual 3D isometric carry-and-deliver farm tycoon built in Godot 4 (GDScript only).
Harvest crops onto a wobbling back stack, stock the Farm Stand, serve customers, scoop up
the cash and spend it on glowing unlock pads until the farm runs itself.

Open `project.godot` in Godot 4.3 or newer (built and tested on 4.7) and press Play.
All models, icons and sounds are original and generated procedurally; the only third-party
file is the Baloo 2 font (SIL Open Font License, see `fonts/OFL.txt`).

## Controls

| Input | Action |
| --- | --- |
| WASD / arrow keys | Walk |
| Mouse drag or touch | Joystick (a wooden wheel with a leaf knob): appears where you press; Settings can fix it bottom-left or bottom-right |
| Stand in a zone | Everything else: harvest, chop, mine, drop off, pick up, serve, collect cash, pay for unlocks |
| Quick tap / click on an object | Info card: what it does, what it needs, how full it is (never moves the player) |
| Tap the Farm Journal note (under the money plank) | Camera pans to the current goal and an arrow leads there. The note folds into a notebook badge after 5 s; tap the badge to unfold it |
| Barn badge (top right) | Pause menu: Resume, Settings, Change outfit, Save and return to home screen |
| Toolbar (bottom right: a row in landscape, a column in portrait) | Hammer = Upgrades, truck = Orders (active orders and timers), crate = the hórreos and what each holds (read-only) |
| F1 (three-finger tap on touch) | Debug overlay: money, hearts, time x1/x5/x20, unlock next/all, finish a restoration stage, fill the hórreos with materials, save now, FPS, navmesh |

**God mode (test)** in Settings (debug builds only) lets you unlock everything without
grinding: money and hearts stay full, unlock pads and restoration sites supply the
materials you don't have while you stand on them, and upgrades need no materials. Turning it
off gives back your real money and hearts; anything you unlocked stays unlocked.

There is no action button. Unlock pads start draining money after you stand still on them
for 0.3 s; walking across one spends nothing, and partial payments are kept.

## v5: calm complexity and travel

The v5 design document is `docs/Harvest Haul — v5 Calm Complexity and Travel Requirements.pdf`.
Its tests are `tests/v5_tests.gd` (`-- --test --v5` runs only them).

| Part | What it is | Where |
|---|---|---|
| Start and balance (2) | 3 ripe carrot tiles, $10 (the document says $20), no crates, whole-job helpers, Runners, 13 bins | `tools/gen_project.py`, `scripts/ai/helper.gd` |
| Demand follows supply (2.5) | Customers ask for what reaches the shelves; arrivals follow total supply | `scripts/market/shelf.gd` (`stock_rate`, `demand_weight`), `scripts/market/farm_stand.gd` (`make_order`, `demand_governor`) |
| Busy level (4) | Five levels that move customers, orders, rush hours and pay; never purchase prices | `autoload/adaptive.gd`, `scripts/market/market_mood.gd` |
| Farm Director (6) | At most 2 to 4 things ask for attention; the rest is held and kept moving by farmhands | `scripts/world/farm_director.gd`, `scripts/ai/farmhand.gd`, `scripts/ui/need_arrows.gd` |
| Mature chains, overview (7) | A chain with every step automated is celebrated once and goes quiet (its gold flag went in play-test 22); clipboard badge | `scripts/world/chain_tracker.gd`, `scripts/data/chain_data.gd`, `scripts/ui/overview_panel.gd` |
| Station finale (8.1) | No train or lumber orders. The Train Station is the last restoration: Grand Opening, then tourist trains (the Harbour and its cargo ship came back after play-testing) | `scripts/world/tourist_trains.gd`, `scripts/world/landmarks.gd` (railway scenery) |
| Stand and Farmhouse stages (8.3, 8.4) | Ordinary pads of kind `stage`; their limits and bonuses are stats | `scripts/world/stage_building.gd`, `UnlockData.stat_effects / requires_upgrade / stage_group` |
| Achievements, completion (8.5) | 36 achievements, a percentage of 7 weighted parts, the Farm Journal | `autoload/achievements.gd`, `scripts/data/achievement_data.gd`, `scripts/ui/journal_panel.gd` |
| On the move (9) | Pass-through hand-overs, coin trails, berry bushes, lost animals, momentum, the flow meter | `scripts/world/travel.gd` |
| Languages (10.2) | English, Spanish, German, French, Italian, Portuguese (Brazil) | `autoload/loc.gd`, `scripts/i18n/pattern_translation.gd`, `locale/*.po`, `tools/i18n_extract.py` |

### How the stages work

A stage is an unlock pad like any other, so cash, materials and hearts are paid the usual
way and the old building stays open while it is paid (scaffolding goes up). What a stage
changes is data: `shelf_slots`, `queue_max`, `tills`, `carrier_tier_max`, `max_customers`,
`price_mult`, `offline_mult`, `processed_price_mult` (see `Config.BASE_STATS`). A shelf pad
only shows while the stand has a free slot (`GameState.prerequisites_met`).

### Languages

The English text is the key (gettext style): a text with no translation shows in English and
a key is never shown. Godot translates every Label, Button, tooltip and Label3D by itself;
`PatternTranslation` also recognises finished sentences ("Old Barn restored!") from their
template ("%s restored!") and translates the parts, so texts with names and numbers need no
special code.

- `python3 tools/i18n_extract.py` collects every text into `locale/messages.pot` and packs each
  `locale/<lang>.po` into `locale/<lang>.json.gz`, the file the exported game reads (see
  "Size of the exported game"). **Run it after editing a `.po` file.**
- `python3 tools/i18n_extract.py --check` lists what each `locale/<lang>.po` is missing and says
  when a packed file is out of date (CI runs it).
- The debug overlay has a **Pseudo-language** button: every string 40% longer, with accents.
- The translations were written by a machine. **Each language needs a review by a fluent speaker before release.**

### Pacing logs

`docs/pacing/focused` and `docs/pacing/casual` hold one bot run each (47 minutes since
play-test 5: `devtools/pacing_bot.tscn -- --test --minutes=47 --profile=focused|casual --out=DIR`).
Customers are random, so two runs of the same build differ: in three focused runs of this
build, two met every target within 20% and one reached Zone 3 32% early. The casual profile
is only held to the gap rule (no wait over 3 minutes in the first 30). Early prices sit on a
knife edge (the bot buys whatever it can afford first), which is why Quick Hands level 1
costs a little more than the Zone 2 gate: see `START_UPGRADES` and `PRICE_BIAS` in
`tools/pacing_plan.py`.

### Where v5 differs from its document

- **Farm Stall has no planks in it.** The document asks for 15 planks and for the stall at
  about minute 8, but the Woodlot opens at minute 15. The stall costs cash only.
- **The Country Store holds 18 shelves, not 16**, because the farm has 18 products with a shelf.
- **Second and third checkout** are extra tills on the same counter (the queue moves 2 and 3
  times as fast); there is still one queue and one cash pad.
- **Stand looks are open frames** (posts, rafters, signs, floors): a closed roof would hide the
  shelves from the camera.
- **Busy Day** is earned at the top Busy level (play-test 13: there is no Pace setting any
  more, the level always ranges from 1 to 5).
- **Helpers take turns** between the places that want a product (shelf, workshop, pen,
  building site) instead of always serving the shelf first, which starved the workshops.
- **Bins:** 13, one per pick-up area, to keep every pick-up spot within 10 m of one.
- **Demand:** arrivals aim a little under what reaches the shelves (110% supply to demand)
  rather than the 70 to 90% of the document, which kept shelves empty more than half the time
  and so broke the shelf rule of the same section. The Busy level adds the pressure instead.
- **Achievement toasts** use the banner at the top (no icon in it); Game Center and Play
  Games reporting is wired to those plugins' singletons but no plugin is in the export yet.

### Changes after play-testing v5

- **No conveyors or output chutes.** The Egg and Hay Conveyors, the Sauce Kitchen's chute
  and the Faster Belts upgrade are gone; feeders and Runners do that work. A v4 save gets
  back what it paid for them (`removed_unlocks`, `removed_upgrades` in `WorldData`).
- **No paving.** Paths stay plain earth; they are still 20% faster than grass.
- **Compost Bins** carry a dustbin icon (`art/icons/trash.png`, model `icon_trash`). The
  start bin stands in the yard west of the Farm Stand, the Berry Hill bin inside Berry Hill.
- **Storage signs:** one sign for the item stored most and one "+N" sign for the other types.
- **A roomier Barnyard:** the farm's west edge moved from x = -35 to x = -42; the pens are
  further apart and no building touches a fence.
- **Old Footbridge:** its pad is on the farm side of the river.

### Changes after the second play-test

- **Railway:** the line runs at z = -31, clear of the farm's north fence (z = -28). The
  scenery keeps the rail strip free of trees (`Scenery.clear_rects`).
- **The Harbour is a project again** (restoration `harbour`, after the third hórreo: 80 planks,
  then 60 stone and 50 bricks, then 12 hearts). Its yard is south of the road at the river
  mouth: leave the farm by the yard gate, walk east along the road and go through the gate
  in the south fence. Once built, a **Cargo Ship** (`cargo_ship`) sails up the river for
  orders of 4 containers of processed or animal goods (x3 reward, 8 hearts). The ship's
  slots are on the quay; its money lands on `ShipCashPad`. The old `harbour_dock` and
  `ship` ids stay retired for the v4 migration.
- **The market is a hall** (`StageBuilding.stand_parts`). There are three rows of six shelves,
  2.7 m apart, facing the south door. Customers browse a row's south side and the farmer
  restocks from its north side. An aisle runs from the north door to the south door, with
  the checkout and cash pad in it. From the Farm Stall on, walls with four doors enclose the hall:
  - Farm Stall: a rail fence.
  - Farm Shop: plaster.
  - Country Store: brick with a glass roof.

  The far walls (north and west) are high with windows. The near walls stay low and
  there is no ceiling, so the farmer is always in view.
- **Helpers level up one by one.** A new hire is slow (x0.55 speed and work rate). Tap a
  helper and press **Train** for the next level, up to level 6 (x1.65). Each level also
  carries two more items, and a level-1 cashier serves more slowly. A level costs 25% of
  that helper's hiring price, x1.6 for each level after. The farm-wide Helper Boots and
  Helper Bags upgrades are gone. A v5 save (save version 6) gets back what it paid for
  them, and the helpers it already has start at level 4 (the old pace).

### Changes after the third play-test

- **One farmland.** The crop plots sit side by side in one fenced block (`FARMLAND`), west
  to east: Pumpkin, Wheat, Carrot, Tomato, Strawberry. The carrot plot is in the middle,
  straight north of the till, and the farm grows out from it. Each locked plot keeps its
  zone's gate, order and price. The workshops stand in a row behind their plots, and the
  Cruceiro (the Old Windmill until play-test 22) stands next to the Stone Mill.
- **Fences and gates:**
  - Fences skip a post where another fence or a gate already has one.
  - Gates open as two half leaves, which swing to the side where they cross no fence.
- **The market hall** is 24.8 x 12.1 m. Its displays are 3.4 m apart, and each product has
  furniture that fits it (`scripts/art/furniture.gd`):
  - crates, punnets and sacks
  - a bread rack and a bakery table
  - a dresser, a deli case and a chill cabinet
  - a fabric table

  The Shop and the Store have real roofs, which fade away while the farmer is inside.
- **Output furniture:** piles stand on furniture that fits what they hold:
  - pallets for building materials
  - crates for vegetables
  - tables for baked goods and jars
  - a cooler for milk
  - baskets for wool
  - a till table for the cash
- **The Farmhouse** starts as a small lived-in cottage; its restoration stages extend it.
- **Upgrades are bought at buildings.** The Upgrades menu is gone. Stand on a building's door
  mat, or tap the building, to open its upgrades (`scripts/world/upgrade_station.gd`):

  | Building | Upgrades |
  |---|---|
  | Farmhouse | Player and Farm |
  | Workers Hut | Helpers |
  | Seed Shed (new) | Fields |
  | Old Barn | Animals |
  | Farm Stand (mat by the hall's east door) | Farm Stand |
  | Loading Bay | Orders |
- **Workers are hired at the Workers Hut**, which has no pads on the map any more:
  - Its panel lists the open jobs, the team with each worker's level, and the hut itself.
  - The hut holds 3 workers, plus 3 for each **Bigger Hut** level, and grows with it.
  - Saves are version 7 (8 after the hórreos, below). A v6 farm keeps everything, and gets enough hut levels for the
    workers it already has.
- **Economy and feel:**
  - A new farm starts with $0, and the first extra carrot tile is free.
  - At the checkout the items hop into a paper bag (up to 5) or a box, which is closed and
    handed over. Each sale takes 0.7 s, plus 0.08 s per item.
  - Every sale price of $5 or more went up 20%, to make up for the longer walks.
  - A happiness bar in the hearts tag fills by 1 for every happy customer and loses 2 for a
    sad one. At 80 it gives a heart.
  - The momentum and combo speed boost and its bar are gone. Walking is a steady 10% faster
    instead.
  - Lost animals only appear for kinds whose pen the farm has.
- **Hórreos replace the Storage Shed and the Warehouse** (`scripts/components/horreo.gd`,
  model `horreo`). A hórreo is a small Galician granary:
  - two pairs of granite pillars with round rat stones on top;
  - a slatted chamber with a terracotta roof;
  - a cross on one gable and a finial on the other.
- **Where they stand:** up to six, in two columns of three east of the Workers Hut
  (`HORREOS` and `HORREO_POS` in `tools/gen_project.py`).
  - Each one is turned 45 degrees so its long side faces the camera. A pad north or west
    of a building would be hidden behind it.
  - The first costs what the Storage Shed did. Each later one needs the one before it,
    and they also cost stone, planks and bricks.
- **How they work:**
  - Each hórreo holds one kind of item, up to 80 (`Config.HORREO_CAPACITY`).
  - An empty hórreo takes any kind: the first item that arrives sets it.
  - Walk onto the pad at the **east** end (right on screen) to push in what you carry.
    Walking past hands over nothing.
  - Walk onto the pad at the **west** end (left on screen) to pull the items onto your
    stack. There are no Take buttons any more.
  - The arrows on the pads show the way items flow.
- **Helpers and farmhands** store a kind in the hórreo that already holds it. When that one
  is full, they use the nearest empty hórreo.
- **The Storage badge** lists every hórreo and what it holds.
- **The Warehouse project is gone.** The Harbour now needs the third hórreo and the Old Barn.
- **Saves are version 8.** Nothing is lost:
  - A Storage Shed becomes one hórreo for each kind it held (at least one).
  - A restored Warehouse becomes all six hórreos.
  - The items move in one kind per hórreo; what does not fit is paid at base price.
  - Money paid into an unfinished Warehouse comes back.
- **Map labels:** pad signs are small pills with an icon and a number. Settings > **Pad labels**
  hides them; a hidden label still shows when the farmer is near.
- **Art:**
  - Tomatoes grow as tall staked vines. Strawberries grow as low rosettes with white flowers.
  - The trash bin shows its icon on the lid only.
  - The stray mark on the money and hearts tags is gone.

### Changes after the fourth play-test

- **A new way to farm** (`scripts/farm/field.gd`). The farmland is ten blocks of 3 x 3 cells
  in two rows of five (`World/Fields/Block1` to `Block10`). Block 1 is open from the start;
  the others are bought on their pads. Every cell takes any crop. A cell goes:
  1. wild: stand on it to **dig** it;
  2. dug: walk over it carrying **scraps** to compost it;
  3. composted: walk over it carrying a **seed bag** to plant it (since play-test 19 one
     bag sows the block's four cells; it was a packet a cell);
  4. growing, then ripe: it gives `Config.CELL_HARVESTS` harvests (4; **Hardy Seeds** adds
     more), then it goes wild again and remembers its crop.
- **The Seed Shed has an inside** (`scripts/world/interior_building.gd`, style
  `seed_shed`). Its roof fades while the farmer is inside, where there is:
  - one counter per crop (`scripts/farm/seed_stall.gd`). Stand on its mat to buy packets
    onto the stack, one by one.
  - the pads that unlock new seeds (`seeds_wheat`, `seeds_tomato`, ...), in front of
    their counters.
  - the Seed Shed's upgrade pad (Fields tab: Hardy Seeds, Seed Deals, ...).

  Carrot packets are free when the farm cannot pay for them, so a farm never gets stuck.
- **Scraps** come from the green bins. A bin turns two binned items into one scrap, and it
  also makes one on its own every `Config.BIN_SCRAPS_EVERY` seconds. The farmer only picks
  up as many scraps as the wild and dug cells can use (`TransferZone.take_limit`).
  Animals make scraps too: every `Config.PEN_SCRAPS_EVERY` products, a pen sends one to
  the nearest bin.
- **Bins** stand at the corners of the farmland and beside the workshops and the Barn.
  They are never in the middle of a road or close to another bin.
- **Two kinds of worker on the fields:**
  - Harvesters pick their crop on every block.
  - The **Gardener** (Workers Hut) digs worn-out cells, adds scraps and plants the same
    crop again, paying for the packets.

  The hut shows every worker's face, not their tool.
- **The Barn** replaces the Old Barn and its pens. It is restored in the same place and
  has an inside:
  - a stall each for the chickens, the cows and the pigs;
  - a hay loft (`scripts/components/hay_loft.gd`): drop hay on the left mat, take it from
    the right one. Feeders fetch hay there.
  - the Barn's upgrade pad.

  Double doors open onto one fenced yard behind the Barn, where all the animals roam
  together. The sheep keep their meadow.
- **Workshops are slower** (recipes take x1.75, `RECIPE_SLOW`). Each workshop has its own
  upgrade pad by its door with a **Faster ...** upgrade: five levels, +25% speed each
  (`WORKSHOP_SPEED` in `tools/gen_project.py`).
- **Upgrade pads** are round glowing mats; no icon floats over the building's entrance any
  more.
- **Output tables** show their goods again after a save is loaded (sauce, jam, bread, ...).
- **Vehicles** park at the dock beside the Farmhouse (`scripts/world/vehicle_dock.gd`). Both
  are bought at the Farmhouse. Step on a vehicle's spot to take it; step on it again to
  park it. A vehicle is parked only when the stack fits in the farmer's arms.
  - **Wheelbarrow:** carries 40 more items.
  - **Bicycle:** 1.6x faster, hops over wooden fences (not stone walls), and has a basket
    for 12 items.

  The farmer uses one vehicle at a time.
- **Hórreos** now stand square to the map like the other buildings. Their pads are on the
  long sides: push in on the east side, pull out on the west side.
- **The property's limits are Galician dry-stone walls** of granite with capstones
  (`scripts/world/stone_wall.gd`, `STONE_FENCES`). The fences inside the farm stay wooden.
- **The Farmhouse is a Galician stone house:**
  - two storeys of granite with light corner stones;
  - a low terracotta roof;
  - an outside stone stair up to a wooden balcony with geraniums;
  - wooden shutters and a granite chimney.

  Its stages add a terrace under a vine pergola, a granite kitchen wing (the house becomes
  an L), then a glazed galería and a store behind.
- **Tips** (`scripts/ui/tip_card.gd`): a paper card at the bottom-left explains each new
  mechanic the first time it shows up. It covers:
  - digging, scraps and seeds;
  - regrowth;
  - new blocks and new seeds;
  - the Gardener and the Barn;
  - animal scraps;
  - workshop speed;
  - the wheelbarrow and the bicycle.

  A tap closes it. Each tip is shown once per farm (`GameState.flags["tip_<id>"]`).
- **Saves are version 9.** Old saves are migrated:
  - The old crop fields become blocks with the same crops planted.
  - Money paid towards a field tile or a crop zone comes back.
  - A farm that owned the wheelbarrow starts with it in hand.

### Changes after the fifth play-test

- **One crop per block** (`scripts/farm/field.gd`). The first packet planted in a block sets
  its crop (`block_crop()`); other seeds are refused there until no cell of the block grows
  anything. A stake at the block's corner shows its crop. The farmer plants the block's
  seed from anywhere in the stack (`Player.seed_for`).
- **Tall grass** grows where the Bakery, the Stone Mill and the Sauce Kitchen stood
  (`World/Gather/TallGrass`, a `GatherArea` of soft nodes: `ResourceNodeData.solid = false`).
  Walking into it cuts it with a swing and gives **cut grass**. Cut grass goes:
  - into a Compost Bin, which makes one scrap of each;
  - or to the Hay Baler, which presses three into a hay bale (it no longer takes wheat).

  Bins make no scraps on their own any more. A bin takes the whole stack, cut grass
  first (play-test 7: whatever its scraps pile holds). The **Mower** (Workers Hut) cuts the grass and carries it to a bin.
- **The guide** (`scripts/ui/coach.gd`, steps in `GoalTracker.coach_step()`). One short line
  at the bottom of the screen says what to do now ("Walk into the tall grass to cut it"),
  with a gold ring and arrow on the spot, a dotted line from the farmer and the HUD's arrow
  when the spot is off screen. It follows what the farmer carries and what the farm needs:
  cut, compost, dig, spread, buy seeds, plant, harvest, stock the market, take the money.
  - During the first steps (until wheat seeds are bought) it is always on screen.
  - Later it comes up for a few seconds when the next thing to do changes, or when the
    goal note is tapped.

  The tip cards are now one or two sentences; the long "How farming works" card is gone.
- **Upgrades have no pads** (until play-test 19, which gave buildings with an inside
  their pads). Tap a building: its card has an **Upgrades** button. The
  hammer badge in the toolbar opens a menu of every building that sells upgrades
  (`UpgradePanel.open_menu()`). A gold arrow floats over a building while something there
  can be bought (`scripts/world/upgrade_station.gd`).
- **The market hall is bigger.** It grew 6 m to the west for the **seed corner**: the seed
  counters stand there on a plank floor behind a low divider, with their own north door
  (`StageBuilding.HALL_W`, `SEED_X`). The Seed Shed is gone. (Play-test 6 moved the
  counters again, to the Seed Hut, and the hall went back to its old size.)
  - Bread, pastry, eggs, milk and cheese are sold from **units against the back wall**
    (bread racks, a pastry case, an egg dresser, a fridge and a cheese counter:
    `Furniture.WALL_KIND`, `Shelf.wall_unit`).
  - Produce and preserves keep their tables on the floor.
- **The Farmhouse is a long house you walk into** (`InteriorBuilding`, style `farmhouse`):
  - a kitchen with the Bakery's stone oven and the Sauce Kitchen's iron range, a table
    and a Compost Bin of its own;
  - a bedroom with a bed, a wardrobe and a rug;
  - doors to the garden (south), to the market (east) and to the Barnyard (north, across
    the lane from a second Barnyard gate).

  It starts under an old patched roof. Its restoration is now roof works in the garden: a
  new roof and an upper floor. The stages add a pergola and garden, a herb patch and a
  second chimney, then a glazed galería over the door.
- **The Workers Hut** stands where the Seed Shed was, in the same design. Inside there is
  one bed for every worker the hut has room for.
- **A third row of hórreos** stands where the hut was (nine in all). **Bigger Hórreos**
  (tap a hórreo) adds 20 to what each one holds, six times.
- **The Stone Mill is a water mill** on the river bank, with a wheel that turns all the
  time and faster while it grinds (`Models.SPINNER_AXIS`, `SPINNER_ALWAYS`).
- **The Egg Packer is gone.** Eggs go straight to their shelf.
- **The Train Station has its own yard**, fenced off from the Quarry, with an access road
  up from the lane.
- **More room on the road.** The road lies 3 m further south; walls and the hall stand
  clear of it. The Well is in the yard between the Farmhouse and the market. The sheep
  have a cabin in their meadow.
- **Workshops in Galician dress:** granite, whitewash, wood, tiles and slate (the Barn
  keeps its red boards). The property walls are irregular dry stone with moss
  (`scripts/world/stone_wall.gd`).
- **Build sites look tidy** (`UnlockPad.site_props`). A pad that costs materials no longer
  has a soil heap spilling over its rope: the materials it asks for (planks, granite,
  bricks or logs) wait in neat stacks in its left and right corners, and a small orange
  survey flag stands on the top peg. The "unlock" word is smaller on small pads and sits
  where the rope cannot cover it.
- **Fixes:**
  - Flicker and dark patches: the sun stands higher in the south-east, fading roofs cast
    no shadow, and a roof does not blink in a doorway.
  - Customers walk at 2.7 m/s (the farmer at 5).
  - The bicycle cannot hop into the river.
- **The Farm Journal asks for every shelf.** Flour, tomatoes, sauce, pumpkins and
  strawberries get a "Set up the ... shelf" goal right after their seeds or workshop, so a
  block is never planted with a crop that has nowhere to be sold.
- **Texts with a number or a name in them** (goal notes like "...: 0/3", tips, the guide's
  line) are translated as finished sentences: `tr()` on a template with `%d` or `%s` finds
  nothing (see `scripts/i18n/pattern_translation.gd`).
- **World checks** (`tests/world_checks.gd`): every pad lies on clear ground, not across a
  fence, a wall, a decoration, a pile, a worker's spot or another pad.
- **The pacing bot** (`devtools/pacing_bot.gd`) plays by the new rules:
  - it cuts grass and composts it when the fields need scraps and no bin has any;
  - it gives an empty block the crop that has the fewest blocks;
  - it buys upgrades from the menu, wherever it stands. Because that takes no walking, it
    spends on upgrades and training at most half of what the Farm Journal's next purchase
    costs, and saves the rest (`_within_budget`). Without that rule it never saved up for
    anything.

  Two runs of the same build still differ by minutes (customers are random).
- **Saves are version 10.** Old saves are migrated:
  - The Egg Packer, its shelf, its runner and its speed upgrade are paid back.
  - Egg cartons anywhere on the farm are paid at their old price; an order that asked for
    them is cancelled and what was loaded is paid.
  - A farm that already has something built skips the tall-grass lessons and the
    first-steps guide.

### Changes after the sixth play-test

- **Recipes are Bakery upgrades.** The pie and cake recipe pads are gone. Tap the Bakery
  (or open the hammer menu): **Pumpkin Pie Recipe** and **Cake Recipe** are one-level
  upgrades on its tab. The cake needs the Chicken Coop and the Cow Barn first
  (`UpgradeData.also_requires`). A workshop's recipe slot can name an upgrade or an unlock
  (`ProcessingBuilding.recipe_active`); the pie and cake shelves wait for their recipe.
- **The Seed Hut.** The seed counters left the market for their own walk-in building, a
  stone hut with a slate roof where the western tall grass grew (`World/Buildings/SeedHut`,
  `InteriorBuilding` style `seed_shed`). Three counters stand along its north wall and two
  along its west wall; locked crops are bought on a pad on the counter's mat. The market
  hall is back to its old size, and the Seed Hut sells the field upgrades. The tall grass
  east of the windmill stays, with its bin in its south-west corner.
- **The Workers Hut is built and rebuilt.** At first only its pad lies there. Built, it
  is a small stone **Cabin**; Bigger Hut levels 1, 3 and 5 rebuild it as a **Cottage**, a
  **Stone House** and a **Bunkhouse** (`InteriorBuilding.grow_*`, sizes in
  `HUT_SIZES` in the generator). It rises again with dust each time, and its south wall
  and door stay where they were. The beds fill the north wall, then either side of the
  door, then as bunks, so there is a bed for every worker at every size. Whoever stands
  inside when it goes up or is rebuilt steps out of its door (they could be walled in
  among the beds before), and the walk map is baked again once the new walls have
  risen (baked while they were still squashed, it let walkers head through them).
- **The market hall's roof is glass**: panes in a white frame (green iron at the end),
  glazing bars and glints (`StageBuilding.roof_parts`). It still fades while you are inside.
- **The Farmhouse grows into an L.** The farm starts with a small stone cottage: the
  farmer's bed, a wardrobe and a hearth. Two wings are built onto it on pads that cover
  their own ground:
  - the **Farmhouse Kitchen**, south of it, along the farm's west wall (after tomato
    seeds; the Sauce Kitchen needs it). The range stands in the middle like a *lareira*,
    with its chimney on the south gable;
  - the **Bakehouse**, east of it (after pumpkin seeds; the Bakery needs it). The oven
    stands in it, and it has the upper floor and the glazed gallery once the house is
    restored.

  The three are `InteriorBuilding`s with `link = "farmhouse"`, so going into any of them
  fades every roof of the house. The garden (terrace, flower beds, kitchen garden, herb
  patch) lies in the corner of the L. The late "Kitchen Extension" stage is now
  **Pantry and Herb Patch**. A new bin stands in the yard by the Bakehouse for the Well's
  water and the oven's products.
- **Stone walls are rubble with moss** (`scripts/art/rubble.gd`): field stones of many
  sizes in columns with their own joints (no courses), dark joints, moss on low ledges, in
  patches on the lower stones and along the foot. The Farmhouse, the Workers Hut, the
  Seed Hut and every workshop with granite walls use it.
- Scene texts (building titles and descriptions, the hut's sizes) are now collected for
  translation (`tools/i18n_extract.py`, `SCENE_GLOBS`).
- **Saves are version 11.** A farm that had learnt a recipe on its pad has the Bakery
  upgrade instead (what was paid on an unfinished recipe pad is paid back), and a farm
  with the Sauce Kitchen or the Bakery gets the Farmhouse wing it now stands in.
- **Crops grow about 40% faster**: carrot 7 s (was 12), wheat 9 (15), tomato 11 (18),
  pumpkin 15 (25), strawberry 12 (20). Prices were solved again for it.
- **The pacing bot** takes its scraps to the nearest bin by path (it used to take the first
  one in the list), and when two ways round flip from step to step and it stays on the
  spot for 3 s, it keeps to one path for a while. It weighs how far a tray is against
  the shelves by the till, and prints `STUCK` (where, doing what, what is around) when
  the farmer has not moved for 30 s.
  With the Seed Hut a walk away it buys packets for the dug cells too (up to half its
  stack), not only for the composted ones.

### Changes after the seventh play-test

- **The Farmhouse is a square of four workshop rooms.** The bedroom is gone. The old
  stone cottage keeps its hearth, a spinning wheel and wool baskets, and the **Loom**
  stands in it (it was a build site by the Sheep Meadow; it is still built with planks).
  A fourth room, the **Jam Room**, fills the corner where the garden was (unlock
  `house_jam_room`, after strawberry seeds), and the **Jam Cottage** is now its stove
  (`jam_stove` model; it needs the Jam Room first). The Jam Room is an `InteriorBuilding`
  with `wall_off = "nw"`: the Kitchen's and the Bakehouse's walls close it, and their
  garden doors open into it. Its east door is the house's front door. The porch stages
  (terrace, pergola, table, flower beds, kitchen garden, herb patch, lanterns, flag) now
  stand along the east wall by that door (`StageBuilding.house_parts`). The Loom is a
  walk from the Sheep Meadow; the world check allows that walk for the wool
  (`LOOM_IN_HOUSE`). The pacing plan prices the Jam Room just before its stove.
- **The Sauce Kitchen's range stands against the Kitchen's north wall** (it stood in the
  middle), west of the cottage's door. Its chimney rises through the roof above it
  (`InteriorBuilding.RANGE_X`), and the dresser and the copper pans moved along the west
  wall to make room.
- **Inside a room, a tap reaches what stands in it.** A walk-in building's tap box covers
  its whole floor, so a tap on the Loom, the range, the oven, the stove or a Barn stall
  opened the room's card. While its roof is faded the room lets the tap through
  (`Tappable.pass_through`, `HUD.pick`); a tap on the bare floor still opens the room.
- **Compost Bins always take trash**, even when their scraps pile is full; the badge shows
  the count only, never FULL. They stand in corners and clear of the farm blocks, pads and
  fences. The bins by the Windmill and the Sawmill are gone, as is one of the two in the
  Barn. The farmland bin is in its south-east corner, and the Quarry and Woodlot bins are
  in their corners.
- **Seed counters appear when bought.** A counter whose seeds are still locked is not there
  (nothing to see or tap) until its pad is paid; then it rises with dust.
- **The guide can be turned off.** A cross next to each guide line turns the guide and the
  tips off ("Guide off. Turn it back on in Settings."). **Settings > Guide and tips**
  turns them back on (`ProfileManager` setting `guide`, `Coach.enabled`).
- **The Barn keeps the products, the troughs stand in the yard.** Eggs, milk and truffles
  wait at the back of each stall. The feed and water troughs stand outside along the
  Barn's south wall, under the animal's name (`AnimalPen.trough_pos`). The Hay Baler moved
  to the yard's east fence, clear of the Barn's east door. The Dairy moved to the
  Barnyard's south-west corner, clear of the south gate.
- **Art.**
  - The Stone Mill's walls are irregular mossy stones.
  - The tall grass is wider tussocks of blades.
  - The restored Train Station has a granite platform with a canopy, lamps, a bench and a
    name board.
  - The Loom and the jam stove have their own models.
- **Less flicker.** Faces that lay in the same plane were pulled apart (found with a
  coplanar-box check). These were door frames flush with the wall ends, the corner joint
  boxes, window crosses, the hall's flower boxes, the Barn's door trims, the seam between
  two roofs, and the gable barge boards.
- **Saves are version 12.** A farm that has the Jam Cottage, or has started paying for it,
  gets the Jam Room it now stands in.

### Changes after the eighth play-test

- **A new start and a tutorial.** A new farm owns no block. It starts with exactly the
  price of **Farm Block 1** ($10, unlock `block_1`, on a pad where the block lies), whose
  nine cells are composted and ready for seed; there are no carrots yet. Carrot seeds are
  free until the block is bought, so the money goes on the block. The first Farm Journal
  goals are the tutorial:
  1. buy the block;
  2. plant 3 carrot seeds;
  3. stock 3 carrots in the market;
  4. serve the first customer.

  No customer comes until the market has something on a table; then the first one comes
  at once, alone (`FarmStand.tutorial_done`). Serving them ends the tutorial (the checkout
  sets the `coach_done` flag; counters `stocked` and `served`). After that the guide no
  longer pops up by itself: a **?** badge at the bottom left brings it back and keeps it on,
  step after step, until its cross is tapped (`Coach.follow`, `Coach.ask`). During the
  tutorial the cross still turns the guide off; the **?** turns it back on too.
- **Every block grows one crop**, set by the generator (`BLOCK_CROPS`, `Field.crop`), shown
  on its sign from the start: a column of the farmland each. Carrots are in the middle
  (Blocks 1 and 2), wheat to the west (3, 5), tomatoes to the east (4, 6), pumpkins (7, 9)
  and strawberries (8, 10) at the ends. Other seed packets are refused. A crop's first
  block needs its seeds, and the pacing plan buys it right after them.
- **Signs and prices.** The block's sign is a bigger board with a 0.78 m picture (was
  0.44 m). In the Seed Hut the crop's picture is 0.85 m and the price is in a larger type.
- **The bicycle is slower**: x1.3 the walking speed (was x1.6).
- **The train's visitors no longer get stuck.** Play-test 7's platform made the station's
  collision box bigger, and the visitors stepped off inside it. They now step off past
  the platform's west end (`TouristTrains.EXIT_OFFSET`).
- **The hay loft keeps its bales inside.** The bales stand 4 by 3 to a layer in a wider,
  deeper bay with sides as high as a full loft. Forty bales stacked 3 by 2 had made a tower
  out of the bay and into the Barn's wall.
- **Gates swing open and shut.** A bought gate no longer stands open for good. It swings
  open as anyone walks up to it and falls shut behind them (`ZoneGate` sensor; it never
  blocks the way).
- **A carrying frame.** The farmer and the workers carry their stacks on a wooden frame on
  their backs (model `backpack`), so the items sit on its shelf instead of floating.
  Workers with a hand truck keep the truck, and the frame is hidden on the wheelbarrow and
  the bicycle.
- **No bin by the Seed Hut.** The Sawmill's planks are now up to 25 m from a bin; they go
  to building sites anyway.
- **Money kept while away is capped by Night Shift**: $600 with no levels, then $1,000,
  $1,500, $2,000, $2,600, $3,300 and **$4,000** at level 6 (`Config.OFFLINE_MONEY_CAP`).
  The welcome-back card says when the cap was reached.
- **Saves are version 13.** A farm from before owns Block 1 and skips the new tutorial.
- **Tests:** the older tests start from the old new farm (Block 1 owned with six ripe
  carrots, customers coming; `_fresh(..., classic = true)`, the default). The play-test 8
  tests (`tests/playtest8_tests.gd`, `-- --test --p8`) start from the real new farm.

### Changes after the ninth play-test

- **Eucalyptus in the Woodlot**, after the player's drawing. The trees to fell (model
  `wood_tree`) have a tall, slender, pale trunk with a brown flared foot and roots, and
  grey-brown patches of peeling bark. Their branches fork up and out to feathery,
  drooping teal clumps of leaves, up to about 5 m. Each tree is a little taller or
  shorter than the next. A stump shows its pale cut face with rings.
- **The first customer comes quickly.** During the tutorial the first customer starts on
  the road a few steps from the market's south door (`FarmStand.first_customer_point`)
  instead of a hidden point at the edge of the map. They appear with a pop and walk 1.6
  times as fast, so they wait at the till about 3 seconds after the table is stocked.
- **Whole pictures on the block signs.** The crop picture is painted flat on the board.
  Turned towards the camera, its top had leaned back into the board and was cut off.
- **Translated pad texts.** A pad waiting for an upgrade translates the upgrade's name
  before adding the level ("Nivel del puesto 3"; "Stand Level 3" is no text of its own).
  The word on every pad is "Unlock", translated and set smaller when the translation is
  longer.
- The "A new farm block" tip no longer says the first seed sets the block's crop.
- **Tests:** `tests/playtest9_tests.gd` (`-- --test --p9`).

### Changes after the tenth play-test

- **The Farmhouse and the Seed Hut are built as the farm grows.** A new farm has neither.
  The Farmhouse's ground is a plot: granite footings where its walls will stand, a heap of
  stone and a stack of beams. The cottage rises with the Farmhouse Kitchen. The carrot
  seed counter stands in the open on a plank deck (beside a striped parasol until
  play-test 22). The Seed Hut
  rises round it with the wheat seeds. (`InteriorBuilding.appears_with`; the walls, the
  roof and their colliders are in a `Shell` node, the plot or counter in `Before`.) The
  unlocks and their prices are unchanged. The price on a seed counter now floats in front
  of its packet display, which hid half of it.
- **The farmland's gaps open onto the tracks.** Every gap in the farmland's fence, north
  and south, is on a track between two blocks, never behind a block. A gap behind a block
  made the farmer walk over it to get out. Two new world checks:
  - every unlock and upgrade pad can be reached without crossing a planted block or
    another pad on show;
  - from every track between two blocks the farmer walks straight out of the farmland.
- **A longer tune.** The background music is about two minutes long (52 bars: intro, two
  themes, a bridge, a break and an outro), against 35 seconds before. It still loops
  without a seam. The sound effects are unchanged.
- **The Farmhouse's new outside.** The glazed galería is gone. The back range (the cottage
  and the Bakehouse) has two storeys once the house is restored. The front wings (the
  Kitchen and the Jam Room) have one storey and share one lean-to roof. That roof is a
  single plane falling from under the back range's eaves to the road, where the two
  gables side by side had made a W. The Kitchen's roof stops at its east wall once the
  Jam Room carries the plane on, so the two never overlap.
- **Upgrade pads at the Farm Stand.** In front of the market hall, east of its door, four
  pads sell the next level of Stand Level, Wide Shelves, Piggy Bank and Premium Labels
  (`UpgradePad`). Each shows once the first steps are done, while its upgrade is on offer
  and not at its top level. Stand on it a moment and it pays the whole price of the next
  level. The Upgrades menu and the stand's card still sell the same levels.
- **Pad borders.** Every pad (unlock pads, building sites, restoration sites, upgrade
  pads and seed mats) has a progress bar along its border (`PadBorder`). It lights up as
  soon as the farmer steps on the pad and pulses until the pad starts paying. Then it
  fills, clockwise from the top corner, with how much is paid. On a seed mat it fills
  with the basket. It turns red when nothing more can be paid and goes out when the
  farmer steps off, so a player on the wrong pad sees it at once.
- **Tests:** `tests/playtest10_tests.gd` (`-- --test --p10`).

### Changes after the eleventh play-test

- **Better soil on every farm block.** A block's card has an "Improve soil" button. Each of
  its four levels gives more harvests per planting (+2, +5, +10). At the top level the
  crops regrow on their own and a planted cell never needs digging again. Crops already
  in the ground get the extra harvests at once. The price rises with each level
  ($150, $600, $2,500, $10,000) and is 15% higher for every later block. The level is
  saved with the block (`Field.soil_level`, `harvests_here`, `improve_soil`).
- **One item at a time on a pad.** A bin's pad and a seed mat no longer empty or fill the
  stack in a rush. A bar runs round the pad's border; when it is full the top item is
  dumped (or one packet is bought), and the bar starts again for the next one. Each
  item loads faster than the one before while the farmer stands still (0.55 s, then
  28% less each time, down to 0.08 s). Walking on the pad pauses the bar and loses the
  speed, and stepping off and on again starts from the first, slow load
  (`PadLoader`). On a seed mat the bar waits, red, when there is no money for a packet.
- **The farmland's bins stand clear of the blocks.** The farmland is 0.6 m wider on each
  side. Each of its two bins stands against the outer fence with its pad to the north
  and its scraps pile to the south, in one row (`DisposalBin.side_pad`). A walkway of
  about 1.4 m runs between the row and the blocks. A new world check confirms that every
  farmland bin's pad and scraps pile can be reached without crossing a planted block.
- **A tap on a building opens its upgrades.** Tapping a building that has an upgrade
  station (the Farm Stand's till, a workshop, the Old Barn) opens its upgrade panel
  straight away. The panel's "Details" button shows the building's card. Things inside a
  building, such as the seed counters or a hórreo, still open their own cards.
- **No upgrade pads at the Farm Stand.** The four upgrade pads from play-test 10 are
  gone; the stand's upgrades are bought in its menu, like every other building's. Only
  restoring and building happen on a pad.
- **A clearer guide.** The guide is one card in the top-left corner, where the goal note
  was (the note hides while the card shows). Its top line names the goal beside a "Got
  it" button; the step is written under them, left-aligned across the whole card, so it
  wraps cleanly on a phone. The card keeps out of the middle of the screen: if it would
  reach there, its words get smaller, and on a phone held sideways it becomes a column
  on the left. A toast with no room beside the card shows over it for its two seconds
  while the card fades out. "Got it" replaces the cross: it puts the step away and
  leaves the guide on, and the first time a banner says "Tap ? to see the guide again".
  The next step comes up by itself during the first steps. Turning the guide off is only
  in Settings > "Guide and tips".
- **Tests:** `tests/playtest11_tests.gd` (`-- --test --p11`).

### Changes after the twelfth play-test

- **Buildings are built from materials.** Every building pad now asks for logs and
  stones as well as money. The first ones ask for only a few: the Seed Hut and the Stone
  Mill 8, the first hórreo 12, the house kitchen and the
  Loading Bay 16. Later wings take planks (the bakehouse, after the Sawmill is restored)
  and bricks (the jam room, after the Kiln). The Woodlot and the Quarry open early, for
  $25 each, right after the second farm block, so there is wood and stone to build with.
  Prices were solved again with the materials in the plan: the Seed Hut is $30, the
  Workers Hut $30, the Stone Mill $40, the kitchen $90, tomato seeds $30 (was $80), the
  bakery $110 (was $400).
- **Upgrades have material levels too.** The Bigger Hut, the hórreos' capacity and every
  "faster" upgrade take materials at each level: logs and stone at first, then planks,
  then bricks (`UpgradeData.material_levels`, `GameState.upgrade_materials`). The upgrade
  panel says what else a level needs.
- **The guide shows where materials come from.** Short of logs or stone, its step points
  to a tree or a rock ("Stand next to a tree to chop logs"); short of planks or bricks, to
  the building that makes them.
- **The Seed Hut is built, not handed over.** Buying wheat seeds opens the wheat counter
  in the open, beside the carrots'. The hut is a pad of its own (4 logs, 4 stones, $30)
  in front of the counters, out once the Woodlot and the Quarry are open.
- **A sign you can read.** A board on two posts stands in front of the Seed Hut, turned to
  the camera, with the hut's name and its five seed packets.
- **Through the Train Station to the platform.** The farm's north wall has a gap behind the
  station, and the station has a back door. The farmer walks in at the front, out at
  the back and up a ramp onto the platform, which is raised 0.46 m (raised floors:
  `ModelsV2.floor_height`). The platform's ends and the track's edge stop the farmer.
  Tourists come out of the front door.
- **Less blinking.** Roofs come off and go back at once when the farmer walks in or out.
  Their 0.25 s "fade" never showed (the toon shader is opaque), and meanwhile the roof was
  drawn in the transparent pass, without depth. The roof comes off only once the farmer
  is past the wall, not in the doorway (`InteriorBuilding.on_floor`). The faded badges of a
  settled chain hide beyond 12 m from the farmer but show again only within 10 m, so
  walking about 12 m away no longer makes them blink.
- **Tests:** `tests/playtest12_tests.gd` (`-- --test --p12`).

### Changes after the thirteenth play-test

- **The game is called Sementeira** (a seedbed). The project, the Android and iOS
  exports, the credits and the home screen's wooden sign carry the new name; the sign
  is painted again by `devtools/build_theme.tscn -- --logo` (only the sign). The Android
  package id stays `com.example.harvesthaul`, so an installed copy updates in place. On a
  computer Godot keeps a game's files in a folder named after it: the first start under
  the new name copies the farms and settings from the old "Harvest Haul" folder, once,
  and leaves that folder as it was (`ProfileManager._bring_old_saves`; never in tests).
- **A clear glass joystick.** It is a faint disc with a thin light rim and a frosted knob,
  so the farm shows through it. It always floats under the thumb: the "Joystick side"
  setting is gone.
- **No Pace setting.** The farm's busyness already adapts to how the player is doing
  (the hidden Busy level, `Adaptive`); it now always moves over the whole range, 1 to 5.
- **Settings has a HUD page.** The main page has the volumes, vibration, graphics quality,
  the language and a "HUD" button. The HUD page has the map's pad labels, the guide and
  tips, and the FPS counter.
- **Back buttons.** A panel reached from another one has a Back button at the top left,
  across from the close button: Settings from the pause menu (Back returns to the pause
  menu; the cross goes straight back to the farm), the HUD page (back to Settings), a
  building's upgrades opened from the Upgrades menu (back to the menu), and a building's
  card opened with "Details" (back to its upgrades). `FitPanel.set_back`.
- **The language is a selector:** ‹ Español ›, each language in its own name, round the list.
- **The Workers Hut is early again.** Play-test 12 had made it wait for the Woodlot and 5
  logs, so a new farm had neither the hut nor its pad. Its pad is back right after the
  wheat seeds, for money only ($30): there is no wood that early. Its Bigger Hut levels
  take the materials.
- **A building goes up for money, its upgrades take materials.** Every building pad (the
  Seed Hut, the Workers Hut, the Stone Mill, the house's kitchen, bakehouse and jam room,
  the Loading Bay, every hórreo) is money only again, as before play-test 12. What
  goes up is a poor wooden hut that already works: weathered boards, a plank roof, open
  shutters (`BuildingLook`). Every upgrade sold at a building then asks for materials
  as well as money, a few logs at first, then stone, planks and bricks (the Seed Hut's
  four, the Workers Hut's two, every "faster" workshop, Bigger Hórreos, Better Deals,
  Big Troughs and the Bakery's recipes). The first level rebuilds it in stone (dust,
  confetti, "Seed Hut rebuilt in stone!"); with four levels bought it gets flower pots
  and a pennant. The house's wings stay stone, as part of the house (the Farmhouse's
  restoration rebuilds that). The Farm Stand grows by its stages and the Farmhouse's
  upgrades are for the farmer: those stay money only. The build sites (Hay Baler, Dairy,
  Loom) still take their materials: building them is the point.
- **The Farmhouse's works open early.** They waited for the Footbridge, which waited for
  the Old Barn's three stages and the pumpkins, so no one reached them in the first hour.
  They now open with the Workers Hut and the Quarry: $150, 10 logs and 10 stones for the
  first stage, then $600 and 30 planks, then $2,500, 40 bricks and 10 hearts. The new roof
  and its +10% prices come with the last stage.
- **A tidy home screen.** The farm behind the menu had its animal pen standing on the
  pumpkin field, a fence across the crops, and its barn was missing (an old model name).
  Now the paths cross in the middle, every field has its own fence with a gate on the
  path, the buildings stand to one side and the pen on its own, and the grass reaches past
  every edge the orbiting camera sees.
- **One box of instructions.** The tip card that popped up at the bottom-left the first
  time something new appeared ("A new farm block…", "Tap to close") is gone: with the
  guide's card at the top it made two boxes of instructions at once. The guide's card
  is the only one.
- **No "?" badge.** It was a second button for the same thing as the goal note's
  notebook. Tapping the goal note (or the notebook it folds into) opens the guide's card
  with the step in full, and it stays, step after step, until "Got it". The first "Got
  it" says "Tap the goal note to see the guide again".
- **Tests:** `tests/playtest13_tests.gd` (`-- --test --p13`).

### Changes after the fourteenth play-test

- **Farm blocks of 2 x 2 big cells.** Nine small cells a block made every step (dig,
  spread, plant, harvest) nine times over. A block now has four cells, 1.5 m apart and
  1.35 m across, each growing a cluster of three plants (`Field.GRID`, `PITCH`,
  `CLUSTER`); the block
  still covers 3 m (`Field.SIZE`). A ripe cell gives two items (`Field.YIELD`: the farmer,
  the harvesters and the farmhands take both, room allowing), so a block yields 8 a round,
  about the 9 it gave. Radii (harvest, Wide Scythe) are counted in cells. A farm saved with
  3 x 3 blocks loads them as 2 x 2: each big cell takes the most advanced small cell of
  its quarter (`Field.from_nine`).
- **A new farm starts on wild ground.** Farm Block 1 used to come composted and ready for
  seed. Now its four cells are wild, and the tutorial goes through the whole cycle first:
  buy the block, cut 3 tall grass, compost it into 3 scraps, dig 3 cells, spread the
  scraps, then plant 3 carrots, stock the market and serve the first customer.
- **Calmer loading and unloading.** Items go one every 0.16 to 0.18 s (were 0.08 and
  0.10) and only speed up to about half that on a long transfer (was a quarter); they fly
  a slower, eased arc (0.34 s). Quick Hands now speeds up handing over as well as picking
  up. Every item in or out of the backpack buzzes the phone, now 25 ms at half strength
  (12 ms could not be felt on many phones; the Vibration setting still turns it off).
- **Tap the farmer.** Their card shows their name (a ready-made farmer's, or "Farmer"),
  their portrait, hair and clothes, how full the basket is and each item in it, with a
  "Change look" button that opens the wardrobe. A person's card can show a portrait
  (`"portrait"` in the info dictionary) and plain rows can have an icon.
- **A new Bigger Hut icon** (the Workers Hut's upgrades): a log cabin with a gable roof,
  a chimney, two workers in straw hats at the door and a gold plus, instead of a box with
  a blue lid.
- **Characters.** The six faces were the same two dots and smile; now each has its own
  eyes (oval, big and sparkly, small dots, relaxed half-shut, winged, round with a brown
  iris) and mouth (smile, open, wide grin, ":3", smirk, a moustache), some with a nose
  and no blush (`FaceKit.SETS`). Trousers differ: jeans have gold stitching, a turned-up
  cuff and back pockets; work trousers are baggy with a belt, a cargo pocket and a
  patched knee; shorts are short, with bare knees and socks; a skirt comes with knee
  socks. Boots stand on rounded soles (they had flat slabs, like platforms) and have
  lower shafts, so the trousers show.
- **Knees and a softer run.** Legs have knees (`CharacterRig.knee_l` / `knee_r`; the shin
  and the boot hang from them). Running, a leg bends as it comes through and the foot
  kicks back; the thighs swing less, the chest twists against the hips and leans into
  the run, and the head keeps looking ahead. Walking is a smaller version of the same.
  Each action moves the whole body: harvesting is a low, twisting sweep; chopping and
  mining a wide stance that gives at the knees; hammering is done half kneeling; pouring
  steps forward; a celebration jumps with the knees tucked.
- **Less flicker on phones.** The farmland, the beds and their furrows were thin layers
  2 mm apart; with the coarse depth buffer of some phones they fought and flickered in
  dark triangles. They now stand 8 mm apart (the flat pad and zone markings were raised
  to stay above them). The sun's shadow map is 32-bit, reaches 100 m (was 130) and has
  a larger normal bias, against shadow shimmer on the same phones.
- **Tests:** `tests/playtest14_tests.gd` (`-- --test --p14`).

### Changes after the fifteenth play-test

- **Pads are tiles.** Every spot the farmer stands on to do something (buying a block, a
  building or a worker, a building site, a seed counter, the compost bin) is a chunky
  rounded tile laid on the ground, like a painted wooden sign: a wood rim, a light face,
  a big icon of what it is for and the price printed on it in large type (`PadTile`). It
  replaced a rope with pegs, a straw mat, a ring and a small "Unlock" word that were hard
  to read. A pad the wallet can pay breathes (its icon swells gently); standing on it
  presses the tile down, a glowing band runs round the inside of its rim, and its face
  fills with gold from the bottom of the screen up as the money goes in (`PadBorder`, now
  laid over the tile; the price counts down on it). The name and any material or heart
  badges float just past the tile's far edge. Building sites are sand on orange, seed
  counters are in their seed's colour with the packet on them, the compost bin's pad is
  brown with the cut grass it takes, and the many drop zones by tables and workshops are
  light see-through tiles. A pad that waits for something says so on the tile in red,
  its icon greyed. The guide's yellow arrow still points at the next one.
- **Icons for what a pad builds:** the crop of a farm block, the packet of a seed, the
  item of a table, the tool of a worker, and new icons for the hórreo, the Seed Hut, the
  mill, the kitchen, the bakery, the pickup, the van and the four animals
  (`UnlockPad.icon_for`, rendered by `devtools/render_icons.tscn`).
- **Tests:** `tests/playtest15_tests.gd` (`-- --test --p15`).

### Changes after the sixteenth play-test

- **The Farmhouse is built by its restoration.** Its works opened early (play-test 13) but
  the cottage only rose with the Kitchen, so restoring it built nothing, and its pad stood
  out in the yard. Now the works and their pad stand in the garden by the cottage's plot,
  and the cottage rises when the restoration is done, or with the Kitchen if that comes
  first, since the Kitchen leans on the cottage's wall (`InteriorBuilding.appears_or`).
  The porch stages are built at the Jam Room's front door, so they wait for the Jam Room.
  The Jam Room waits for the restoration, whose works stand on its ground.
- **One common pad.** Every pad the farmer stands on (buying, building sites, seed counters,
  the Compost Bin) is the same 1.6 m tile in the same cream on wood, whatever the size of
  what it builds; only the icon and the price change (`PadTile.STANDARD`). A building
  site's tile shows the money left on it. The drop zones by tables keep their own size.
- **Seed counters:** the board on two posts above each counter and the floating price are
  gone. The crop and the price are on the counter's tile, and its front is painted in the
  crop's colour. The Seed Hut's name hangs on a wooden sign from a post with an arm, in big
  letters (on two lines when long), instead of a white board on two posts.
- **One seed packet a visit.** Standing on a seed counter's mat fills its tile and hands
  over one packet; the tile then stays full until the farmer steps off, and the next
  packet takes a step back on. The packets used to come faster and faster and filled the
  basket in two seconds, far more than the cells waiting for them. Seeding stays cell by
  cell, one packet each. (Play-test 19: the packet became a bag that sows a block.)
- **The Compost Bin's trash mark** is on its pad, upright for the camera however the bin is
  turned, and no longer on its lid.
- **The farmer's card fits a phone held sideways.** The name is the title, and what the
  farmer carries sits beside the portrait as a bar and icons with their counts (the card
  had room only for its button). On a phone, cards are centred in the room above the
  toolbar, not on the screen, so they get almost twice the height.
- **Coin trails** run single file down the middle of a lane. Two trails in one lane, at
  random offsets, made a ragged double row; a new trail now keeps 2.5 m from any other.
- **Buildings grow in more steps.** The Seed Hut, the Workers Hut and the Stone Mill start
  as a lean-to: low board walls or what works low down, and four posts under a plank roof
  over the back, open at the front. One level of their upgrades makes them a wooden shack,
  the second builds them properly, and four add flower pots and a pennant
  (`BuildingLook.SHELTER`, `BUILT_AT`). Hórreos start as the wooden shack and are rebuilt
  in granite after two levels.
- **Arms:** carrying a load, the farmer holds it from below with the hands behind, swinging
  a little with the stride, instead of holding both arms up over the head (odd, above all
  when running). A harvest is a quick reach down with one hand, not a sweep with both.
  Every tool action blends in and out of the walk instead of snapping, so the arms no
  longer jump up and down with each harvest.
- **Tests:** `tests/playtest16_tests.gd` (`-- --test --p16`).

### Changes after the seventeenth play-test

The request: look the game over and improve it; make the buildings stone, since the farm
is in Galicia, starting as stone ruins; make it harder to put down; and let the player
understand the mechanics and their options.

- **Stone, from ruin to house** (`scripts/art/building_look.gd`). Nothing is a wooden
  shack any more. A building's looks are `RUIN`, `PATCHED`, `BUILT`, `FINE`:
  - *Before it is paid for:* what is left of the old building: a course or two of granite
    in the grass, one corner still standing, bramble where the floor was
    (`BuildingLook.remnant`). It was neat new footings with pegs and string. The open-air
    seed counter stands in the old seed store's ruin.
  - *Paid for (`RUIN`):* that ruin put to use: broken walls of mossy field stone, ragged
    stone by stone, open to the sky, ivy up the tall corner, fallen stones at their feet,
    and a lean-to of thatch on posts over the back (`broken_wall`, `ruin_height`,
    `litter`, `lean_to`). The front walls stay low so the counters and beds show.
  - *One upgrade level (`PATCHED`):* mended: the walls up to the eaves, a roof of thatch
    (colmo), old boards for lintels and shutters, old lime inside, no glass.
  - *Two levels (`BUILT`)* build it properly (tiles or slate, glass, whitewash) and *four
    (`FINE`)* add the flower pots and the pennant, as before.
  - The Stone Mill's ruin is its own broken walls round the millstone, its wheel pier and
    flume still standing (`RUIN_WALLS`, `ruin_model`). A hórreo is never a ruin: it starts
    mended, granite legs under old boards and thatch (`patched`).
- **The restorations' ruins are ruins.** The Sawmill, the Brick Kiln, the Old Windmill and
  the Train Station were the lower half of their finished model painted grey. They are
  now broken walls of stone with a doorway, a fallen roof beam, ivy and rubble; the
  Windmill's and the Kiln's are round (`RestorationSite.STONE_RUINS`, `BuildingLook.ruin`,
  `round_ruin`). The Footbridge, the Harbour and the Old Barn are as they were.
- (The Old Barn was made granite here too, with chestnut doors. Play-test 18 took that
  back: it is the red board barn with white trim again.)
- **The Farm Journal opens on "What next"** (`scripts/ui/journal_panel.gd`,
  `scripts/ui/farm_options.gd`). To know one's options one had to walk the farm and read
  every pad. The page lists:
  - the farm's level and how far the next one is;
  - the goal in full, its bar and what it pays, with a Go button;
  - **what can be paid for now**, then **what the farm is saving up for** (the six
    nearest): every pad in view, the restoration under way, the upgrades and workers on
    sale. Each shows its picture, what it does, and what it takes (money, hearts,
    materials: "have/need", green once it is at hand, counting what is carried and in
    the hórreos), with a Go button that draws the line there.
  The Journal's badge shows a dot when a pad or a restoration stage can be paid in full.
- **"How it works"**, the Journal's last page: ten entries of two or three lines each (the
  field, scraps, seeds, selling, pads, workers, upgrades, ruins, hearts, tapping things),
  to read whenever one likes. Nothing pops up (the tip cards went in play-test 13).
- **The goal note says what the goal pays** ("+$5" at its end) and has a thin bar along its
  foot. For a pad, the bar is how much of the price is paid or in the purse, so it fills
  as the money comes in. When a goal is met its pay flies from the note to the purse as
  coins (`EventBus.goal_done`).
- **The farm has a level** (`scripts/world/farm_level.gd`): one number that always goes up.
  A sale is a point, a goal 15, a pad 10, an upgrade level 6, a restoration 60; level n
  starts at 25 x (n - 1)^2 points, so the first come in minutes and the later ones take
  longer. Each stretch has a Galician name (Aprendiz, Xornaleiro, Labrego, Caseiro,
  Feirante, Mordomo, Mestre labrego, Señor do pazo). Going up is a banner and the level-up
  moment; the Journal's badge wears the number. **A level pays nothing**, so the prices'
  pacing is untouched. It is counted from what the save already holds (only the last
  level celebrated is kept, in the counter `farm_level`).
- **Small fixes found on the way:**
  - A block's text said "Nine more cells"; a block has had four since play-test 14.
  - The Journal's Progress page named each part with its count in the name ("Areas and
    buildings 7/74" beside the bar's own "7/74"), which also kept it from being
    translated. The name is now alone.
  - A pad's card had "How: Stand on the pad to pay" as a row, three words to a line. It
    is a line of its own under the costs, and adds that walking across spends nothing.
- **Tests:** `tests/playtest17_tests.gd` (`-- --test --p17`).

### Changes after the eighteenth play-test

- **Gates are pushed open** (`scripts/unlock/zone_gate.gd`). A bought zone's gate used to
  open by itself for anyone within two metres, always to the same side. Now it hangs
  shut until somebody walks into it: the leaves swing away from the walker, the way they
  are going, as far as they have walked into them (they start to give 0.6 m before the
  gate's line and stand square just past it), so a runner bursts through and a slow
  walker eases them open. They are held while anybody is between them, then swing back
  on a spring, through shut and back, like a tavern's doors. From the other side they
  swing the other way. Workers and animals push them too. Where a fence stands close on
  one side (the lane by the Barnyard, the Sheep Meadow's track) the leaves stop at 60
  degrees on that side (`tight`, set by the generator's `gate_tight()`). A gate still
  never blocks the way.
- **The Old Barn is wood again:** red boards, white trim, the big doors with their white
  cross-braces, as before play-test 17. So is its ruin (it is not in
  `RestorationSite.STONE_RUINS`). Everything else stays stone.
- **The hórreo is on the loading screen and on the home screen.**
  - The loading picture (`devtools/build_loading_bg.gd`, also the boot splash) has a
    hórreo on the near ground right of the path: granite legs under their rat stones,
    slats between granite posts, a tiled roof, the cross and the finial. It is placed
    to show beside the logo and the farmer on a screen held either way; the windmill
    moved a little left to make room.
  - The home screen's farm (`scripts/world/showcase.gd`) has one west of the crossing,
    near the middle of the orbit, so it is in view at every angle and on a phone held
    upright (`HORREO_SPOT`; the world's `showcase.tscn` lists it).
- **Arms bend** (`characters/rig/character_rig.gd`, `character_parts.gd`). An arm was one
  stiff length swinging from the shoulder like a pendulum, spread wide at a run. Each
  arm is now an upper arm and a forearm on an elbow (`elbow_l`, `elbow_r`; the hand and
  the tool it holds are on the forearm):
  - *Running:* a runner's arms: elbows near a right angle, the hand coming up to the
    chest in front and the elbow driving back behind, each arm against the leg on its
    side, close to the body and turned in a little.
  - *Walking:* loose and nearly straight. *Standing:* hanging down.
  - *Carrying a load:* the hands hold its straps at the chest, elbows tucked in, giving a
    little with the stride (play-test 16 held it from below with straight arms behind
    the back).
  - Tool actions keep their swings; the elbow gives at the top of a chop, on the hammer
    and on the watering can.
- **Pad tiles are roomier** (`PadTile.SIDE` 1.9 m, was 1.6). What is printed on a tile is
  still laid out for 1.6 m (`CONTENT`) in its middle: the icon and the price reached the
  rim, and on a tile seen corner-on their corners touched it. A long price is also a
  little smaller (three quarters of the content's width at most).
  - Found on the way: a seed counter opened during play kept its crop's icon big and
    centred, under the price, until the farm was loaded again (a new label counted as
    already shown, so the icon was not laid out again).
- **The Farm Stand's pads** (and every drop zone by a shelf, a table or a workshop) were a
  milky see-through slab made of boxes and discs, blotched where they lay over each
  other; the till's was a flat pale band across the floor. A drop zone is now a clean
  cream outline with rounded corners and a faint wash inside (`PadTile` style `drop`,
  `drop_meshes`), which lights up while somebody stands in it (`set_lit`). The till's
  zone is the same outline (`Checkout`'s `ServeZone`); it breathes while a customer
  waits with nobody behind the counter (`set_glow`).
- **Tests:** `tests/playtest18_tests.gd` (`-- --test --p18`).

### Changes after the nineteenth play-test

- **No beds in the Seed Hut.** Any upgrade bought while the Seed Hut stood put the
  workers' beds in it. Every building that changes its look listens for upgrades since
  play-test 13, and the handler ended by laying out the beds whatever the building.
  Only the Workers Hut builds beds now (`InteriorBuilding._build_beds`).
- **A bag of seed sows a block.** A seed counter sells a bag, still one each time the
  farmer steps onto its mat. Walking onto a composted cell opens it: every composted cell
  of the block is planted at once, and the seed that is left stays with the block and
  plants its other cells as soon as they are composted. So a bag is never spent on one
  cell, in whatever order the block is worked (`Field.sow`, `seed_left`, `use_seed`; the
  seed left is saved with the block and shown on its card). Digging and adding scraps are
  still done cell by cell. A bag costs what four packets did ($8 carrots, $12 wheat, $20
  tomatoes, $36 pumpkins, $48 strawberries), so a planted block costs the same as before.
  A gardener buys a bag for a block that has no seed left.
- **Three ways to a building's upgrades:** the Upgrades menu, a tap on the building, and
  now a pad (`scripts/unlock/upgrade_pad.gd`, `UPGRADE_PADS` in the generator).
  - *Outside, by the door:* the building's own next stage. Standing on it pays the whole
    level, the money and the materials from the basket and the hórreos; it waits, red,
    while the farm cannot pay. The Workers Hut's pays Bigger Hut, the Seed Hut's its new
    stages. The Farm Stand, the Farmhouse and the Old Barn already grew on pads outside
    (their stage and restoration pads).
  - *Inside:* what is sold in there. Standing on it a moment opens the building's panel
    (hiring and training at the Workers Hut, the seed upgrades, the farmer's own at the
    Farmhouse, the Farm Stand's, the animals' at the Barn). It opens again after a step
    off. A ruin has no inside: the Farmhouse's pad comes with its walls.
  - *No pad* for things with no inside (workshops, hórreos, the Loading Bay, shelves,
    farm blocks): they are tapped.
  - The pads wait for the end of the first steps.
- **Every hut has stages of its own.** A hut's look used to follow whatever was bought
  inside it. Now it follows the building's own upgrade (`UpgradeData.building`): Bigger
  Hut for the Workers Hut, and three new stages for the Seed Hut (`seed_hut_build`: $90
  and 5 logs mend it under thatch, $500 with logs and stone build it in stone and slate,
  $3,000 with planks and bricks give it flowers and a pennant). Each Seed Hut stage lets
  what is sold inside go three levels further (`UpgradeData.cap_stat`, the stat
  `seed_hut_cap`: level 3 in the ruin, then 6, 9 and no limit), and a row that waits says
  so. The first three cheap levels are never held back. A farm from before keeps the look
  its Seed Hut had earned (save version 14).
- **The building's next stage heads its panel.** At the huts it is the first row, marked
  as also paid on the pad by the door. At the Farm Stand and the Farmhouse a row shows
  the next stage, what it takes and a Go button that draws the way to its pad.
- **A shelf can be made bigger** from its card (a tap: a shelf has no pad): three sizes,
  6 more of its product each, on top of what Wide Shelves gives every shelf
  (`Shelf.enlarge`). The price follows what the product sells for ($30, $100 and $300
  for carrots). Each size shows as one more board along the shelf's front.
- **The way through the game, checked.**
  - New goals in the Farm Journal: build the Seed Hut, build the Workers Hut (the hiring
    goal used to be the first mention of it), make a shelf bigger, and mend the Seed Hut
    once the first logs are chopped. The guide leads to the pad by the door for a
    building's stage, and to the cheapest shelf for the shelf goal.
  - The guide's planting step and "How it works" explain the bag, the three ways to the
    upgrades and the shelf's button.
  - An upgrade row said "8 Plank (have 0)" in every language: the sentence was translated
    as a template with numbers in it, which is never found. Fixed.
  - The pacing bot plays again (`devtools/pacing_bot.gd`). It had been stuck since the
    bins take one item at a time: it dumped one cut grass, found itself one short and
    went back to cut it, for ever; and it stood where the farmland bins' pads used to
    be. A focused run of 32 minutes now hires its first worker at 3:21, builds the Stone
    Mill at 12:23, buys tomato seeds at 25:30 and restores the Sawmill at 26:31, with
    one gap over the limit (112 s, before the Seed Hut) and a purchase every 30 s on
    average.
- **Tests:** `tests/playtest19_tests.gd` (`-- --test --p19`).

### Changes after the twentieth play-test

- **Nothing flickers.** Three causes, each with its own fix.
  - *Two colours in one plane.* A board flush on a wall, a patch on a trouser leg, a
    drop zone's outline on a floor tile: the graphics card cannot tell which is in
    front, and its answer changes pixel by pixel as the camera moves. Every colour of a
    model is now its own depth layer (`MeshKit.LAYER_STEP`: the layer travels in the
    vertex colour's alpha and the toon shader moves the vertex a hair towards the
    camera), a drop zone's outline lies above the market's floor tiles
    (`PadTile.DROP_TOP`), and the hay loft stands 6 mm off the barn's wall.
  - *The camera between two pixels.* It glided to rest for ever and every outline swam.
    It now moves in whole pixels of the window and comes to rest (`CameraRig.pixel_snap`).
  - *Shadows.* The shadow map covered 70 m of depth from the camera's lens; it covers
    the farm only (`CameraRig.NEAR`), so its texels are finer, and phones filter it.
  - `devtools/flicker_check.tscn` finds what fights: every pair of camera-facing faces of
    different colours in one plane, on the new farm, the built farm and three stages of
    its buildings. It found 221 pairs on the built farm; there are none now. The test
    suite runs the same scan.
- **The Workers Hut's upgrade icon** is a granite hut under thatch with a farmhand at its
  door and a green plus (it read as a hospital: a gold cross on a yellow roof).
- **Every upgrade keeps what it is given.** A building site took its goods a stack at a
  time; an upgrade took everything at once, out of the basket and the hórreos, or nothing.
  Now every upgrade is paid like a site (`GameState.upgrade_progress`, saved):
  - *On a pad:* the money drains while the farmer stands there and the materials come
    off the stack, then out of the hórreos, one by one. The pad shows what is left to
    pay and how many of each it has been given. The level is bought when all is in.
  - *In a panel:* a row says what it still needs. While the level cannot be bought but
    some of its materials are at hand, the button says **Give 5** and hands them over;
    then it says Buy with what is left of the price.
- **Upgrade pads stand out of the way.** The Seed Hut's was in the middle of the room,
  between the door and the counters. Each inside pad now stands by a wall, off the lines
  from every door to every counter, shelf and trough of its room (the Seed Hut's by the
  east wall, the Barn's in its south-west corner, the Farmhouse's in the nook between the
  hearth and the east door, the Farm Stand's in the shelf grid's empty cell). The world
  checks measure those lines (`_check_upgrade_pad_lines`); the Farm Stand's old spot lay
  on the egg shelf's drop zone.
- **Every building takes wood and stone.** The first huts cost money only, because
  there was no wood before the Woodlot.
  - *An Old Copse and a few Field Stones* stand on the farm from the start, east of the
    tall grass: three trees and three stones (`GATHER` in the generator, no gate). The
    Woodlot and the Quarry are where the big loads come from. The Farm Journal sends
    the farmer there first (chop 3 logs, break 3 stones) and the guide points at the
    nearest open trees or rocks. They are for building: a pickup does not ask for
    their logs or stones (`GatherArea.feeds_orders`).
  - *Costs:* the Seed Hut 3 logs and 3 stones, the Workers Hut 4 and 4, the Stone Mill 6
    and 10, the Farm Stall 8 and 6 (it no longer waits for the Woodlot, which its goal
    came long before), the Farmhouse Kitchen 8 and 10, the Sauce Kitchen 4 and 8, the
    Loading Bay 10 and 10. Further on: planks and stone (Bakehouse, Bakery, pens, Hay
    Baler, Loom, hórreos 3 to 5), then planks and bricks (Jam Room, Jam Cottage, Dairy,
    Pig Sty, hórreos 6 to 9). Every stage of the Workers Hut, the Seed Hut and Bigger
    Hórreos takes both, and the Sawmill's first stage takes 8 stones with its 12 logs.
  - Money prices are unchanged.
- **A building goes up as a time-lapse** (`scripts/art/build_lapse.gd`). Paid for, a
  building popped out of nothing or stretched up from a flat copy of itself; only the
  restorations were built piece by piece. Now everything that is built or rebuilt goes up
  course by course from the ground, each course dropping in with a thud: huts and the
  Farmhouse's rooms, workshops, hórreos, the Farm Stand's stages, and every new look or
  size a building earns. Its walls block and its pads work from the first moment; only
  the look takes its two or three seconds.
- **The ruin is the foundation.** A restoration began with "clear the rubble": three
  seconds on the pad and the ruin was gone. That stage is gone (a site starts at stage 1
  and asks for its materials at once; save version 15 moves an uncleared site there).
  The ruin stays and the building goes up on it: the first parts paid for, the floor and
  the posts, stand among its stones, which are taken down from the top as the work goes
  on, the footing last. A building bought on a pad goes up on the ruin of its plot in
  the same way, and a new look on the old one.
- **The way through the game, checked.**
  - The pacing bot learned the new rules: it brings the logs and stone the Farm Journal's
    next purchase asks for while the money is still being earned, delivers a full stack
    in trips, and fetches for a building's own stages. A focused run of 32 minutes builds
    the Seed Hut at 2:22 and hires its first worker at 2:47 (3:16 and 3:26 before these
    changes), builds the Stone Mill at 13:01 (10:51), buys tomato seeds at 19:39 (15:11)
    and restores the Sawmill at 25:00 (21:19); by minute 27 both runs own Block 4 and the
    tomato shelf. Income per minute is the same: the difference is the walk for
    materials, and it varies by a few minutes from run to run.
  - The world checks used to measure walks while newly paid buildings were still a
    speck, so their ground counted as free. They measure the built farm now. That showed
    the Dairy's cheese 11.3 m from a bin; the limit is 11.5 m (the bin cannot stand
    nearer: its scraps would lie on the Dairy's milk tray).
  - Two goals for the same product ("chop 3 logs", "chop 12") have ids of their own.
  - "How it works" in the Farm Journal says where the first wood and stone come from
    and that a pad keeps what it is brought.
- **Tests:** `tests/playtest20_tests.gd` (`-- --test --p20`).

### Workers hired beside their work (after the twentieth play-test)

- Every worker is hired on a pad beside its job again (play-tests 3 to 20 hired
  them from the Workers Hut's Hire tab). The field hands' pads stand at the head of
  their crop's column, north of the farmland across lane L3; their start spots in
  lane L1 were hidden behind the market's back shelves (generator `HIRE_PADS`). The
  Bakery runner's pad is in the yard past the well. A worker's pad shows as soon as
  its job is there; it takes no place from the farm's other pads.
- The pad keeps what it is given, like every pad. The new worker appears on it and
  walks to its job.
- The Workers Hut still gives the beds: with every bed taken, a worker's pad waits
  with "Bigger Hut N" and the guide points at the hut's Bigger Hut pad.
- The hut's panel keeps the Team tab (training, with "Workers n/m" on top) and the
  hut's own upgrades. There is no Hire tab.
- The second Gardener comes after the first (their pads share a spot).
- The Workers Hut has its own picture in the Upgrades menu and the journal: the hut
  with two farmhands. The harvester's badge is a basket of the harvest (the sickle
  read as broken sticks, then as a question mark).

### An invisible wall in the Farmhouse's garden (after the twentieth play-test)

- **What it was.** The Farmhouse's works (`SiteFarmhouse`, a `RestorationSite` with
  `tidy_start`) begin as a small pile of boards in the garden, but their body was a 2 m
  high box as big as the finished works (2.5 x 2.3 m) from the first moment. Nothing was
  drawn in it until the first materials came, and the works only open with the Workers Hut
  and the Quarry: for a long while the farmer bumped into nothing, beside the garden's bin.
- **Now** such a site has no body until its first piece is up, and then the body wraps only
  what stands (`RestorationSite._fit_body`). Sites that start as a ruin keep their body: the
  ruin is there to see.
- **World check:** "nothing solid is invisible". Every solid body on the map must have
  something drawn in it (at least 8 vertices of the visible meshes within 25 cm), on a new
  farm and with everything open. It found this one and no other.

### After the review of December 2026

The review is `docs/game-review-2026-12.md`. Its points 1 to 6 and its smaller bugs were
applied; point 7 (notifications, sharing, cloud saves) was not. Tests:
`tests/review_tests.gd` (run alone with `-- --test --review`).

- **A block draws only what grows on it.** Every block used to hold eighteen MultiMeshes
  (soil, and a sprout, a ripe and a golden mesh for each of the five crops), each with all
  its instances drawn, the unused ones scaled to nothing. Now a mesh is drawn only while a
  cell shows it, and only for as many instances as there are (`Field._pack_plants`,
  `visible_instance_count`). With everything unlocked and ripe a frame over the fields has
  1.0 to 1.8 million triangles (it had 14.6). The tomato vine (3,968 triangles to 1,640)
  and the strawberry plant (8,084 to 2,604) are made of lower spheres (`MeshKit.sph_low`).
- **A full stand says what it waits for.** A shelf's pad no longer hides when the stand has
  no place left: it stays, locked, with "Needs Stand Level 5" or "Needs Farm Shop"
  (`GameState.waiting_for`), and the journal's step leads to that.
- **The journal cannot freeze.** It has a goal for every shelf and every stage of the stand,
  in an order that can be followed (81 goals; they were 65). A goal that is met is paid
  whichever goal the journal shows, and a **Later** button beside Go puts the shown goal at
  the end of the line (`GoalTracker.later`, saved in the farm's flags).
- **Tall grass is cut only while the farm wants it**: for the compost bins (as many scraps
  as the blocks still need), for the Hay Baler's tray, or for a journal goal, and never
  more than half a basket of it (four at least). Otherwise the farmer walks through it
  with their basket as it was (`GatherArea.grass_wanted`); the grass's card says so.
- **Prices.** Along the main line a price never falls within its kind (`pacing_plan._level`
  pools neighbours whose price fell). The jam line has real prices ($1,100 to $1,300; it
  was $130 each, the plan's floor, because the simulation never owned the Farmhouse, the
  Farm Shop or the Country Store: `OWNED_AT`). Blocks 9 and 10 cost $6,000 and $20,000
  (were $60,000 and $120,000), the gardeners $300 and $2,500 (were $600 and $8,000), and
  the Country Store $5,000, 80 bricks, 80 planks and 8 hearts (was $40,000 and 10 cloth,
  which made the animals' shelves wait for the sheep).
- **Pacing bots.** The bot presses Later on goals it cannot do and enlarges a shelf when
  the journal asks. It composts the grass it carries before it fetches anything, waits on a
  pad until the pad has taken what it takes, and carries the logs and stone it holds to
  where they are wanted before it walks to a compost bin (a bin takes whatever is in the
  basket: the focused bot cut 1,539 logs in a run and delivered none). Its summary says
  `no dead-lock` or `DEADLOCK` (five minutes on one spot while going somewhere) and
  `no stall` or `STALLED` (fifteen minutes without buying anything); a blocking CI step
  fails on `DEADLOCK` or `STALLED`. On 19 December both 55-minute runs ended clean: 155 and
  141 purchases, 52 and 49 of the 81 goals, the longest time without a purchase 418 s and
  460 s. Strawberry seeds were not reached by minute 55 (the plan's 50:40); the journal was
  asking for them.
- **Smaller things.** Farm Block 1 no longer speaks of nine cells. Harvest combos pay at 5,
  12 and 20 cells (were 10, 25 and 50: a farm has forty cells, and In the Flow asked for
  50). An upgrade level or a pad that asks for planks or bricks before the farm can make
  them says "First: Sawmill" (`GameState.maker_to_build`). No navigation error in the log
  at a farm's start (`Main._free_player` and the coach wait for the first map).
- **Cards in the middle.** The card of a tapped thing (the cashier, a workshop, a shelf, a
  pad) used to keep clear of the toolbar: on a phone it stood in the top half of the
  screen, short and scrolling. It is centred like every other panel now, and the toolbar
  steps aside while the card is over it (`Hud._process`). In a row the label takes the
  width of its words and the value has the rest ("Serves the checkout" on one line). On a
  phone held sideways the card is 680 wide and its rows stand two abreast; a lone button
  takes the free cell beside the last row. All panels may use 95% of the height of a short
  screen (`FitPanel.height_share`; 88% elsewhere).
- **No coloured bars in the Country Store.** Its four section boards (Bakery, Dairy,
  Produce, Preserves) hung under the roof on two rods each. The roof fades away while the
  farmer is inside, and the boards then read as red, green, blue and yellow bars lying on
  the floor between the shelves. They are gone (`StageBuilding.stand_parts`); the bell by
  the door stays.

### Play-test 21

Tests: `tests/playtest21_tests.gd` (run alone with `-- --test --p21`).

- **The title is one colour.** "Sementeira" is cream from end to end (its last three
  letters were gold). `devtools/build_theme.gd` paints the sign; `-- --logo` repaints only
  that.
- **"Main menu".** The pause menu's last button said "Save and go to home screen".
- **The home screen** shows the farmhouse with the hórreo beside it, four cows in a meadow
  and three small fields (carrots, wheat, pumpkins), all within a few metres of the point
  the camera turns round, so a phone held upright sees them too. The barn, the windmill,
  the hut, the hens and the sheep are gone (`scripts/world/showcase.gd`; the lists are in
  `showcase.tscn`, written by the generator).
- **Doors in the Barn's yard.** The two gaps in its fence have a two-leaf door each
  (`SwingDoor`, `scripts/world/swing_door.gd`): never locked, pushed open by whoever walks
  into it, shut again on its spring, like the zone gates. The generator places them
  (`BARN_YARD_DOORS`).
- **The Workers Hut's door.** A plain brown board hung in the doorway, clear of the
  ground: it read as a cloth. The doorway now stands open with two plank leaves (ledges,
  hinges, a handle) swung back against the wall (`InteriorBuilding.door_leaf`); the same
  for the Seed Hut.
- **A block is worked as one.** The farmer went from cell to cell. Now they stand anywhere
  in the block: its wild cells are dug one after another (0.6 s each), then the dug ones
  take the scraps carried (one each, still four a block, 0.42 s each), then a seed bag is
  opened and the composted cells are sown one after another (0.32 s each). A farmer who
  walks off after opening the bag leaves no block half sown: the block sows the rest by
  itself, a little slower (`Field._finish_sowing`). `Player._tend`,
  `Field.nearest_in_state`, `Field.open_bag`, `Config.DIG_TIME`, `SPREAD_TIME`, `SOW_TIME`.
  Gardeners still go from cell to cell.
- **Tools in hand.** A hoe to dig, an axe for trees, a pickaxe for stone, a sickle for
  tall grass: `CharacterRig.play(action, loop, tool)` holds the tool while the action
  plays (`prop_hoe` is new). New actions: `hoe`, `toss` (scraps thrown down) and `sow`
  (seed cast from the hand). Gardeners dig with the hoe too.
- **Customers do not arrive in waves.** They came one every `spawn_interval()` seconds,
  seven in ten from the same end of the road, all at the same pace, and the demand
  governor jumped the moment a basket was put on the shelves. Now the wait before each one
  is drawn afresh (`FarmStand.gap_factor`: 0.36 to 2.5 times the interval, 1 on average),
  each walks at their own pace (0.88 to 1.14) and the governor is followed over 30 s. The
  average rate, and so the farm's income, is as before.
- **Texts that stayed in English.** `tools/i18n_extract.py` skipped any line that also
  held a colour or a stat, so 27 texts never reached the language files (the combo, the
  golden crop, the tip, "Wardrobe", "One every" ...): it now always takes what is handed
  to `Fx.float_text`, `Tappable.row/bar`, `tr`, a banner or a card, and every text of a
  line marked `# i18n`. Texts put together in code are matched in parts
  (`PatternTranslation`: padded texts, lists with commas, the strip of boosters at the top
  of the screen). The rubber stamp on a full basket is painted in each language
  (`ui/theme/stamp_full_<lang>.png`, `UiKit.stamp_full`; `build_theme.tscn -- --stamps`).

### Play-test 22

Tests: `tests/playtest22_tests.gd` (run alone with `-- --test --p22`).

- **A cruceiro where the Old Windmill stood.** The late restoration beside the Stone Mill
  is a Galician cruceiro: three granite steps, a slender eight-sided shaft, its capital and
  the cross, turned to face the camera (`ModelsV2` "cruceiro"; its ruin is
  `BuildingLook.cross_ruin`: parted steps, a stump, the fallen drums and the broken cross).
  It is built of stone and logs for the scaffold (40 and 10), then stone and brick (30
  and 20), then 8 hearts; the windmill
  took brick, planks, wheat and cloth. Raised again it brings 2 more customers at a time
  ("Pilgrims on the Way stop at the cross"); the windmill doubled the Stone Mill's speed.
  Its id is still `windmill` (and its node `SiteWindmill`): saved farms know it by that
  name. The loading picture has a cruceiro on the hill too
  (`devtools/build_loading_bg.gd`).
- **Workers are no match for the farmer.** However well trained, a worker carries at most
  80% of what the farmer carries (and at least one item fewer) and walks at most at 85%
  of the farmer's pace (`Config.HELPER_CARRY_SHARE`, `HELPER_SPEED_SHARE`,
  `Helper.carry_limit`, `speed_limit`, `walk_speed`). A level 6 worker carried 14 to 16
  items to the farmer's 10 and, with Team Spirit, walked at 6.2 m/s to the farmer's 5. A
  Bigger Basket and Running Shoes for the farmer raise the workers' limits with them.
- **"Make plank here" led nowhere.** That was all the guide said for a workshop's product,
  whatever the workshop was waiting for; and the Sawmill's pile holds 16 planks while the
  journal asks for 20, so a farmer who waited by it never got there. The guide now goes
  step by step (`GoalTracker._step_make`): the pile is full, pick the planks up; nothing
  on the tray, fetch logs (from the farmer's back, a hórreo, or the trees); enough on the
  tray, wait. The same for a building's materials that a workshop makes.
- **The folded goal is a "?".** It was a notebook, the same badge as the Farm Journal in
  the toolbar (`Hud._note_badge`, `UiIcons` "help").
- **The guide points at the bin's drop pad.** The farmland's bins have their pad at their
  side; the guide's marker lay 2 m off, in front of them (`DisposalBin.pad_position`). The
  scraps goal's arrow leads there too.
- **Carrots from nowhere.** A wild berry bush by a path put three of a crop in the
  backpack of whoever walked past, carrots on every farm. A bush now pays what three of
  the dearest crop on sale are worth, in coins ("Wild berries +$6", `Travel.bush_value`).
- **No pad across another.** `world_check` now measures every tile painted on the ground
  (`WorldChecks.pad_tiles`: 224 on a new farm) against every other that can lie there at
  the same time. It found overlaps in seven places: the till's zone across the drop pads of the tables
  either side of it (the zone is 1.2 m deep now, `Checkout.ZONE`), the Seed Hut's mats
  across each other (they are 1.6 m tiles now, 1.63 m apart, `SeedStall.TILE_SCALE`, and
  the seeds' buy pads with them, `UnlockPad.tile_scale`), a barn stall's two troughs
  (their pads are as wide as their spacing), the Stone Mill's bin across the flour's pad
  (0.8 m north), the Seed Hut's rebuilding pad across the wheat harvester's hiring pad
  (0.7 m nearer the door), the hens' pad across the barn's upgrade pad (0.65 m east) and
  the Jam Cottage's pad across the kitchen bin's scraps (0.3 m nearer its stove).
- **The Seed Hut.** The striped parasol beside the open-air seed counter is gone. The
  hut's door is 1.4 m further west (`SEED_HUT_DOOR_X`): the upgrades' pad by the east
  wall lay just inside the doorway and the rebuilding pad just outside it; both are now
  to one side of the way in.
  Its first stage, the ruin put to use, is open to the sky: the lean-to of thatch over
  its counters read as a roof too small for the hut (`InteriorBuilding._roof_parts`; the
  Workers Hut keeps the one over its beds). The whole roof of thatch comes with the first
  rebuilding, as before.
- **No bins by the Farmhouse.** The Farmhouse's bin (`BinKitchen`, in the garden corner the
  Jam Room is later built round) and the yard's (`BinYard`, by the Bakehouse's east wall)
  are gone: on a new farm they stood on the open grass, 14 m apart, long before the rooms
  they served. A new farm has one bin, the farmland's. `world_check` lets
  the Farmhouse's kitchens be up to 28.5 m from a bin (`HOUSE_BIN_REACH`; 11.5 m
  elsewhere).
- **The Stone Mill's bin is gone too** (`BinMill`; `MILL_BIN_REACH` in `world_check`), and
  **the Sheep Meadow's stands against its west wall**, north of the gate: its pad, the bin
  and its scraps in one row along the wall (the farmland bins' layout, `side_pad`). It
  stood out in the grass by the fold. Nine bins on the map.
- **No still sheep in the Sheep Meadow.** Five sheep that never moved stood about the
  meadow as decoration (`sheep_far`, "seen long before the bridge is rebuilt"): they read
  as bushes shaped like sheep. Gone; the fold's own sheep are the only ones.
- **Every bin is a row, the bin in the middle.** Pad, bin, scraps, in one line along a
  fence or a wall (the farmland's layout since play-test 11, now the only one:
  `DisposalBin` lost `side_pad` and `scraps_ahead`). Three bins had the pad in front and
  the scraps beside it, an L (the workshop row's, the Kiln's, the Barnyard's, the barn's);
  the Woodlot's and the Quarry's had the bin at the end of the row. The extra-pig pad
  moved 0.65 m for the barn's row; the Old Copse's sign stands clear of the scraps.
- **Hiring pads off the buildings.** With every building at its biggest, no worker's pad
  lies across a wall, a well, a sign, a stone or the tall grass (`_hire_pads` in
  `playtest22_tests.gd` measures all 23). Moved: the pumpkin harvester's and the gardeners'
  (they lay in the Store's front wall) to the farmland's side strips, north of its bins;
  the Bakery runner's off the Well; the Sauce Kitchen runner's out of the wall between
  Kitchen and cottage; the mill runner's from under the grown Workers Hut's eaves; the
  wheat harvester's off the Store's rubble; the Mower's out of the grass. The Field
  Stones' sign stood on the strawberry harvester's pad and a flower pot on the cashier's:
  those moved instead. Two tufts of tall grass grew through the tomato harvester's: they
  are gone (planted again north of the patch they stood on the way to the Old Copse, and
  the farmer cut both on every walk).
- **The Stone Mill's upgrade has a pad** (`UpgradePad_Mill`, beside its wheat tray, off the
  path): standing on it pays "Faster Stone Mill", money and materials, like the Workers
  Hut's and the Store's own. The mill can still be tapped. The other workshops are tapped
  as before.
- **Upgrade pads show one of two pictures** (`UpgradePad.pad_icon()`): a stone house with a
  green arrow up where a building is upgraded (`pad_upgrade.png`), a farmhand at the
  Workers Hut, where workers are hired and trained (`pad_worker.png`). Each pad showed
  its own: a hut and a plus, a shed, tools, a sack of fertiliser. Hiring pads keep the
  tool of their job.
- **The Well makes no buckets on its own** (`ProcessingBuilding.on_demand`). It filled a
  rack of 20 all day. Now it has a pad with a bucket on it: stand there and a bucket
  comes up, one per cycle (2.6 s; Faster Well shortens it), straight into the basket,
  for as long as the farmer stays. Step off and the draw stops; nothing is left on the
  pad. Workers draw the same way (`Helper.waiting_at`, `ItemContainer.on_demand` keeps the
  empty Well a source of water for `GameState.find_source`). Water Pump is unchanged.
- **The menu button is a gear** (it was a barn).
- **The guide points at a rock for stones.** For "Break 3 stones from the Field Stones" it
  said "Make Stone here" with its ring among the crops: a gather area's own node stands at
  the middle of the farm, wherever its rocks are. For anything chopped, broken or cut the
  guide and the journal's arrow now go to the nearest ready tree or rock
  (`GoalTracker.gather_place`) and say "Stand next to a rock to mine stone" or "... a tree
  to chop logs". An animal's product says "Collect ... here", at its pen's pile.
- **The paths go round works in progress.** The Farmhouse's works start as a pile of
  boards with no body, and grow one with their first walls. The navigation mesh was not
  baked again when they did, so the way across the garden still led straight through
  them: a worker sent that way walked into the wall and stayed. `RestorationSite` now asks
  for a bake whenever that body appears or changes by a cell (`_works_paths` in
  `playtest22_tests.gd`). Both pacing bots found it: they stood there for half an hour.
- **Customers do not stand at a held shelf for ever** (`Config.CUSTOMER_HELD_WAIT`, 90 s).
  At an empty shelf the Farm Director holds back, a customer waits without losing
  patience. Needs that show keep their place, so two workshops nobody could feed kept
  theirs for good, every empty shelf stayed held, and all seven customers stood at one:
  none reached the carrots on the next shelf, nothing sold, no seed could be bought. A dead
  end (a pacing bot stood in it for half an hour with $2). After 90 s they now go for the
  rest of their list, or home without a complaint: it counts against nobody
  (`_held_shelf` in `playtest22_tests.gd`).
- **The pacing bot plays more like a player** (`devtools/pacing_bot.gd`). It buys what the
  Farm Journal asks for as soon as the wallet covers it (it went on fetching logs for five
  other things with the tomato shelf's price in hand), finishes a trip to a pad once begun
  (another pad on the way took one log, and it turned round five steps short), composts
  all the grass it carries (it kept two), and stands on a side of a tree the paths reach
  (the Woodlot's south row is 1.3 m from its fence).
- **The Farmhouse's building works stand by the house.** Two things stood where they made
  no sense. *The scaffold of the house's stages* (the Porch, the Pantry, the Grand
  Farmhouse) was still placed for the L-shaped house of play-test 6: on the square house,
  whose stages' node stands turned on the east wall, its two frames stood 7 m out in the
  yard and across the farm's wall, on the road. It is a real scaffold now, two decks and a
  ladder against the east wall south of the front door, between the wall and the kitchen
  garden (`StageBuilding.house_scaffold_parts`, `SCAFFOLD_X`, `SCAFFOLD_Z`). *The
  restoration's works* were a scaffold tower that went up pole by pole on its own in the
  garden, metres from the walls it was for (the cottage is a ruin until then, or stands
  across the garden with its Kitchen). They are a builders' yard: stone, beams, planks,
  sheets of uralita, lime and a tub of mortar stacked beside the pad as they are paid for,
  nothing over a metre high (`"roof_works"` in `ModelsV2`). And the house itself shows the
  result: restored, its new roof and upper floor go up on the old roof course by course
  (`InteriorBuilding._on_house_unlock`, a `BuildLapse`; the old roof was swapped for the
  new one in a blink). From a ruin the whole house goes up in one time-lapse, as before.
- **No bunting.** The two tall posts and the cord of paper flags across the market hall on
  a busy day are gone (`MarketMood`). The faster music stays. (The "Busy day!" sign post
  went in play-test 23.)
- **A hiring pad shows a person.** The tile of a pad that hires a worker shows the farmhand
  (`UnlockPad.tile_icon_for`, `art/icons/pad_worker.png`), whatever the job; it showed the
  job's thing (a watering can, a crate, a sack) and read as one more thing to buy. The
  Workers Hut's list keeps the pictures of the jobs.
- **Roofs of uralita.** Every building's roof (until its last version: see "Tiles on
  the last version" below) is the grey corrugated fibre cement of a Galician farm: the Farmhouse's four rooms, the Workers Hut, the Warehouse, the Old Barn
  (red boards under grey sheets), the mill, the Sawmill, the workshops, the animals'
  cabins and the vehicles' lean-to. `ModelsV2.URALITA` and `URALITA_D` are the sheet and
  its ribs; a roof in those colours is drawn with ribs down the slope and one lap line
  (`ModelsV2.gable_roof`, `ModelsV2.sheet` for a lean-to; the rooms of the Farmhouse's
  south range in `InteriorBuilding._leg_roof_parts`). A building that is only mended has
  old sheets, dark and mossy (`URALITA_OLD`; it was thatch), and so has the Farmhouse
  before its restoration and the lean-to of a ruin put to use. Not changed: the hórreos
  (tiles, thatch while mended), the Well's cap, the Train Station, the market hall's
  glass, and the small pictures on pads and in lists.
- **The oven against the wall.** The Bakery's oven stood in the middle of the Bakehouse;
  it backs onto the north wall now (`BAKERY_Z` in the generator), its flue up the wall
  and the house's chimney over it (`InteriorBuilding.OVEN_FLUE`). Its trays and tables
  keep their rows in the room (`ProcessingBuilding.rows_z`), and its pad its place on the
  floor. The window that would be behind it moved east, between the oven and the back
  door. Then 0.7 m further west (`BAKERY_X`), and its tables 0.2 m nearer it: the bread
  table stood in front of the back door. No further: a helper filling the far trays
  stands 1.2 m west of them, by the cottage's wall. With no way behind the oven and the
  trays further in, the eggs from the Barn walk 37 m to their tray (35 m before):
  `STALL_TO_WORKSHOP` in the world checks is 38 m.
- **The Loom against the wall.** It stood in the middle of the old cottage; its back is
  to the north wall now (`LOOM_Z`), between the spinning wheel and the hearth, the
  window beside it. The wool's tray, the cloth's pallet and its pad keep their places.
- **The Old Barn is concrete blocks.** The player's choice, with a photo of a hollow
  block ("this concrete brick typical of galicia"): bare blocks in running bond inside
  and out (`ModelsV2.block_joints`, `BLOCK`, `BLOCK_D`), cast concrete for the ring beam,
  lintels and corner pillars (`BLOCK_L`), uralita on top. Its big doors are a sliding
  door of galvanised sheet (below). The barn the restoration raises (`old_barn`) and the
  picture on its pad are blocks too. The app's icon keeps the red barn
  (`app_icon_barn`), and so does the loading picture. The world's description says "an
  old barn" (it said "a red barn").
- **Galvanised sliding doors.** The Warehouse and the Old Barn had two plank leaves
  standing open; each has the sliding door of a Galician shed now
  (`ModelsV2.sliding_door`): one leaf of ribbed galvanised sheet in a frame with three
  rails, hung from a track over the doorway and slid open along the wall, to the side
  with more wall (`InteriorBuilding.sliding_door_side`). On a stone wall it hangs
  0.14 m off the face, clear of the stones and the moss. The Warehouse's is dull and
  rusty until the Warehouse is built. The Workers Hut and the Farmhouse keep their
  wooden doors; the barn's pad picture shows the door shut.
- **Fences of stakes and wire, gates of bed frames.** Every wooden fence of the farm is
  a row of chestnut stakes, none quite upright, with three wires (`ModelsV2.stake_fence`),
  and every gate and yard door an old bed frame on its side (`ModelsV2.somier`: a frame
  of rusty tube, its wire mesh, its four legs), as in rural Galicia. The wires are
  18 mm and drawn without the outline (`Fence.wired`: under it they were bars). A gate
  is one frame, hung on one post and as long as the gap (it was two leaves): it reaches
  3.2 m when pushed open, so a walker holds it longer (`ZoneGate.hold`), and the
  generator picks its post and how far it opens each way (`gate_somiers`: square,
  but 85 degrees onto the footbridge, along its rail; the Barnyard's east gate hangs on
  its north post, clear of the bin across the lane). The wooden gate keeps its two
  leaves. The footbridge's two rails are rail fences always (`Fence.rails`). One upgrade in the
  Farmhouse's Farm tab, **Wooden Fences** (`wood_fences`: $3,000 and 40 planks, bought
  once), puts back the rail fences and wooden gates the farm had. It changes the look
  only: colliders, gates and the bicycle's hop are the same (`Fence.wooden()`,
  `Fence.follow` redraws fences, `ZoneGate` and `SwingDoor` when it is bought or a save
  is loaded). The stone walls and the animals' pens are not changed. In the upgrade
  lists, an upgrade bought once (this one, the Wheelbarrow, the Bicycle, the Water Pump,
  the two recipes) no longer shows a row of one leaf: with it and the line of materials
  the card was a line taller, and the Farm tab scrolled by 8 px on a phone held
  sideways.
- **Tiles on the last version.** "The first versions of the buildings should have
  uralita roof but the latest should have the typical red-orange tiles of galicia."
  A building with versions has clay tiles (`ModelsV2.TILE`, `TILE_D`; channels down the
  slope, closer than a sheet's ribs) at its last one, `BuildingLook.FINE`: the
  Warehouse, the Workers Hut, the Stone Mill (`BuildingLook.tiled`,
  `InteriorBuilding._colours`). The Farmhouse has them as the Grand Farmhouse
  (`InteriorBuilding.house_tiled`). Before that: old sheets when mended, new sheets when
  built. Buildings with one version keep their uralita: the Old Barn, the Sawmill, the
  workshops, the animals' cabins. Found on the way: one grey of the wall stones
  (`Rubble.STONES`, `a3a29a`) was within the tolerance of `ModelsV2.is_sheet` and was
  taken for a sheet's rib (a mended building darkened those stones; a tiled one would
  have turned them red). `is_sheet` and `is_tile` compare the colour itself now.
- **Galicia's green and damp earth.** "In galicia grass is darker green, with darker
  more humid dirt": the grass went from lime (`a8dc6a`) to a deep green (`6fa848`), the
  paths from sand (`f6c77e`) to damp brown earth (`ad8658`), and with them the road,
  the land round the beds, the beds and furrows, the river's banks (`Ground.FARMLAND`,
  `BED`, `FURROW`, `BANK`), the border of the world and the cells of a block
  (`Field.COL_*`). `WORLD_PALETTE` in the generator and the `COL_*` fallbacks in
  `Config`. Not changed: the loading picture and the small pictures of icons.
- **The Farmhouse's entrance.** The vine that covered the porch's pergola is gone
  ("remove this green area at the entrance"; the pergola is bare slats, its lanterns
  stay), and so is the farm's flag on its pole in the yard (the Grand Farmhouse's text
  says "a roof of tiles" where it said "a flag"). The yard's earth now starts under
  the house's east wall: a strip of grass showed in its doorways.
- **No gold flags.** A chain whose every step is automated was given a gold flag on a
  pole beside it (`ChainTracker`). It is celebrated once, as before, and nothing is
  planted. (The red pennant of a building at its finest look is another thing and
  stays.)
- **No welcome mat.** The red mat that lay in front of the Farmhouse's door (the reward of
  Home Sweet Home; on the open path until the Jam Room is built behind it) is gone. The
  achievement gives 3 hearts instead.
- **The Train Station's invisible wall.** Until a restoration is finished, one box the
  size of the finished building stopped the farmer. The Station's, with its platform, is
  10 m wide: it stood round a ruin whose doorway and floor lie open, and reached over all
  but a strip of the pad the works are paid on. A stone ruin with walls (the Sawmill's,
  the Station's) now stops the farmer with its standing walls only, and is walked into
  (`BuildingLook.ruin_blocks`, `RestorationSite._shape_body`); while the Station is being
  built it blocks as when it is done, with its hall's walls.
- **No fence round the crop fields.** The farmland's wooden fence, with its gaps onto the
  tracks, is gone: the fields are walked onto from any side. The other fences stand.
- **The Seed Hut is the Warehouse** (it was the Store for a few days). Its pads, its card
  and the journal's goals say "Warehouse" ("Buy wheat seeds in the Warehouse"); Almacén,
  Lagerhaus, Entrepôt, Magazzino, Depósito (in Brazilian Portuguese "Armazém" is the
  market's Country Store). Its ids, nodes and files keep `seed_hut` (saved farms). **Its
  sign on a post is gone** (`InteriorBuilding._build_seed_sign`, the hanging board in front
  of it).
- **Seed comes in sacks.** A seed counter is a low bench with three open sacks of seed,
  their tops rolled down, a label with the crop on each (`SeedStall._counter_parts`; it
  was a tall counter with trays of paper packets). What the farmer carries off is a tied
  burlap sack (`ModelsV2._seed_sack`, 0.34 m in a stack; a flat packet before), and the
  five seed icons are painted from it (`devtools/render_icons.tscn -- --only=seed_carrot,...`).

### Play-test 23: a small farm, parcels and "mover marcos"

Tests: `tests/playtest23_tests.gd` (run alone with `-- --test --p23`).

"I want to limit the map at the beginning, right now it is too big. You should buy new
parcels to amplify the land": the map is the same one, cut into the home plot and ten
parcels (`LAND` in `tools/gen_project.py`; node `World/Land`, `scripts/world/land.gd`).

- **The home plot, "A Sementeira".** A new farm owns a strip 16 m wide: the Farm Stand,
  the carrot, wheat and tomato columns of the farmland (six beds), the tall grass, a
  compost bin and the carrot seed, sold from a counter at the back of the stand until
  the Warehouse's field is bought (`SeedStall.away`, `away_until`). That is under a
  quarter of the map. The bin (`BinHome`, on the grass along the lane, west of the tall
  grass) is taken away when the field with the farmland's own bin is bought, and its
  scraps go there (`DisposalBin.until`, `BIN_UNTIL`): a farm with its fields has the bins
  it had. The camera stops 3 m past the farm's own boundary
  (`Land.view_rect`, `CameraRig._update_bounds`).
- **Everything else is the neighbour's.** His meadow lies behind a stake-and-wire fence
  with a granite marco at each corner (`ModelsV2.marco`): solid, baked out of the
  navigation mesh, with plots of kale, maize and potatoes on it (`LAND_PLOTS`) and the
  neighbour himself walking them with his hoe (`scripts/ai/neighbour.gd`). The farm's
  paths, bed outlines and lanes stop at the fence (`Ground.redraw` clips them with
  `Land.clip`); trees, rocks and ruins on his land stay in sight. The road is walked only
  in front of land the farm owns (`Land.road_limits`).
- **Parcels are bought on a pad** (unlock kind `land`, a track of its own, icon
  `pad_land`), which lies on the farm's side of the fence at the end of a lane. Each
  waits for the parcel before it:

  | parcel | price | after | what stands on it |
  |---|---|---|---|
  | Leira do Pendello | $20 | home | the Warehouse (seeds) |
  | Souto Vello | $40 | home | the Old Copse and the Field Stones |
  | Chousa do Medio | $60 | Souto Vello | the Workers Hut |
  | Cortiña de Abaixo | $75 | home | the stand's east wing, the strawberry beds |
  | Veiga do Muíño | $90 | Chousa do Medio | the Stone Mill, the footbridge |
  | Curro do Pozo | $120 | home | the stand's west wing, the well |
  | Casa Vella | $160 | Curro do Pozo | the Farmhouse and its garden |
  | Eira dos Hórreos | $250 | Cortiña de Abaixo | the hórreos, the Loading Bay |
  | Camiño do Monte | $30 | Leira do Pendello | the track to the Woodlot |
  | Leira Longa | $400 | Leira do Pendello | the pumpkin beds |

  A parcel costs about 20 to 25 seconds of the income of the moment it is first needed
  on the plan (`pacing_plan.PLAN`), a little more than the pads round it; the ten cost
  $1,245 together. **No other price changed**: the plan is solved without the land
  (`_solve_prices` in the generator takes the parcels and their ids out first), so
  `tools/pacing_prices.json` keeps its key. (Solved with them the first time, the
  solver re-priced the whole game.)

  Every unlock, restoration, bin and gate on a parcel waits for it (the generator adds
  `land_<id>` to its prerequisites; a `GATED` node may now wait for several ids,
  `Main._gate_open`). The zones behind gates (Barnyard, Woodlot, Quarry, Sheep Meadow)
  are not parcels. The field names are Galician and are not translated.
- **The stand is as wide as the farm's land.** On the home plot the Farm Stand and the
  Farm Stall are 15.7 m wide (`StageBuilding.SMALL_X`), with no side doors. The field to
  the east and the yard to the west each give it a wing (`hall_w`, `hall_e`,
  `wall_segments(lv)`); a shelf in a wing waits for that wing's parcel, and the roofed
  Farm Shop waits for both. Shelves and tills keep their places. The stand's Upgrades pad
  lies in the east wing: an upgrade pad on a field that is still the neighbour's is not
  shown (`UpgradePad.wanted`; the till is tapped, or the Upgrades menu opened).
- **Mover marcos.** Where a field for sale touches the farm, a marco with a small tile
  stands on the line (`scripts/world/marco_spot.gd`). Standing beside it for 2.5 s pushes
  it into the neighbour's field: the strip behind it is the farm's (fence, paths and
  navigation follow), and the field costs 10% less to buy (`Land.price`), up to three
  pushes a field. A push is free; the next one waits 90 s (`GameState.marco_wait`).
  Leira do Pendello and Casa Vella have no marco: a building stands on their line. The
  stand's two are on its frontage, south of the stall's rails. A pad's ring, its card and
  the Farm Journal's bar count against the price asked now (`GameState.money_price`).
- **It is hide and seek with the neighbour** ("the moving marco mechanic should be fun
  like a play and catch game"; `scripts/ai/neighbour.gd`). He sees what is in front of
  him, in the wedge drawn on the ground at his feet: 10 m and 100 degrees wide at his
  work, and whatever is within 2.2 m of him. A push he looks at grows a "?" over his
  head; after 0.6 s of looking he is sure (`Land.noticed`, called by the marco for every
  frame of the push) and the farmer is caught, before the stone has moved. Behind his
  back, or stopped in time, the push goes through.
  - *Caught*: a comic speech bubble over him, red and shaking, with one of ten things an
    angry neighbour says ("Eh! O meu marco!", "Ladrón de leiras!", "Hei de pór un can!";
    `scripts/ui/speech_bubble.gd`; Galician like the fields' names, in every language),
    he jumps up and down, the farm pays 15% of the field's price ($5 at least), and he
    runs to his marco and puts it back a step if it had been moved before
    ("Así! No seu sitio."). The next push waits 30 s.
  - *Alert* ("the neighbour should be alert after he catches you the first time"): for
    two minutes (a minute more for each catch in that time, four at most) his wedge is
    red, 13 m long and 150 degrees wide, he is sure after 0.35 s, he walks half as fast
    again, and he goes up and down between the marco he caught the farmer at and the
    nearest of his field's points, looking from side to side at each end. The chance is
    while he walks away. *Then he relaxes* ("Bah...") and goes back to his hoe.
  - At his work, each time he comes to a field with a moved marco he has one chance in
    four of seeing it ("Quen moveu isto?!"): he walks to it, puts it back a step and is
    alert for a minute.
- **The neighbour walks** ("he becomes small and disappears. That should not happen").
  From one field to another he goes on foot: across his own land where his fields join
  (the navigation mesh; his plots are solid, so his way goes round his crops), and where
  the farm lies between two of them he hops his fence and takes the road past the stand
  (`Neighbour._route`, `_frontage`). A field sold under his feet he leaves at once, over
  the nearest fence (`_escape`); when the last one is sold he goes off down the road.
  A way of his never crosses the farm's land (`_own`).
- **Stone behind his fence.** The field stones lie in Souto Vello. Asked for stone before
  that field is bought, the guide says "Buy this field first: Souto Vello" and points at
  its pad (`GoalTracker._field_with`); `gather_place` leaves out rocks and trees on land
  that is not the farm's. A bot that bought the track to the Woodlot first had set out for
  them round the valley and stood at the end of the road for 53 minutes
  (`pacing_bot._reachable` asks `Land.is_owned_at` now).
- **The dark flash** ("a big triangle that darkens the scenery"): for a few frames
  the sun's shadow covered most of the picture. It came from a customer's head: a
  character's parts wear a material of their own (its palette), and with that
  material in the shadow pass the renderer now and then drew the head's shadow as
  one giant triangle. A character's coloured parts cast no shadow any more; the
  head and the body each have a twin that is never drawn and only casts, in one
  plain material for everybody (`MeshKit.shade_material()`). The bot in a window,
  four game minutes: about 50 flashes before, none after (two runs); the
  character's picture is the same.
- **After the neighbour's rework** the bots ran again on the small farm, 55 minutes each:
  no dead-lock and no stall. Focused: 136 purchases, 48 goals, Leira Longa at 54:58;
  a second focused run of 45 minutes had it at 42:53 (45:40 before the rework), so the
  mid-game differs from run to run by ten minutes or so. Casual: 123 purchases, 52 goals,
  pumpkin seeds at 51:37.
- **Goals.** A goal for each parcel sits just before the first goal that needs it, and
  one, "Move a marco", after the third parcel (met at once on a farm that owns every
  field). The pacing bot buys the parcels like any pad and pushes a marco when the
  journal asks, while the neighbour is out of sight; `--whole-map` plays a farm that
  owns every parcel from the start, to compare.
- **A parcel comes with the way to its door.** Both bots stood inside the new Warehouse
  for the rest of their first runs: with its field bought and the long field south of it
  not, the neighbour's fence ran 1.7 m from the Warehouse's door, too narrow for the
  navigation mesh. Leira do Pendello now takes the lane in front of the Warehouse, and
  Leira Longa begins at the farmland's edge. `_walked_to` in the tests buys the parcels
  one by one, builds everything the land owned so far allows, and walks from the stand
  to every pad shown, every marco, every bin and the inside of every building that
  stands (190 places).
- **What buying the land does to the pace** (one 55-minute bot run each, so within the
  usual spread between runs; no dead-lock and no stall in any):

  | | focused, small start | focused, whole map | casual, small start | casual, whole map |
  |---|---|---|---|---|
  | First helper | 3:24 | 3:40 | 5:41 | 4:39 |
  | Stone Mill | 5:49 | 4:21 | 8:17 | 5:16 |
  | Tomato seeds | 6:05 | 5:16 | 8:40 | 6:16 |
  | Woodlot | 2:28 | 0:52 | 4:26 | 1:14 |
  | Pumpkin seeds | 45:47 | 42:25 | not in 55 min | 49:51 |
  | Purchases | 130 | 138 | 108 | 121 |
  | Journal goals done | 55 of 92 | 62 of 92 | 47 of 92 | 52 of 92 |

  The early game comes one to three minutes later, which is nearer the plan's own
  moments (first helper at 5:00, the mill at 6:30, tomatoes at 10:40); the pumpkins come
  three minutes later or more. Nothing was re-tuned for it. The guide leads to the nearest marco and says to wait while the neighbour
  watches (`GoalTracker._step_marco`).
- **Saves.** Version 16 keeps the pushes and the wait (`marcos`, `marco_wait`); a farm
  saved before owns every parcel (`SaveManager._migrate_v16`), so nothing it has built is
  fenced off. The other tests, the world checks and the flicker check run on a farm that
  owns the whole map (`GameState.land_all`). The flicker check also looks at a farm on
  its home plot and at one with three parcels and every marco moved (`--small`,
  `--small --land=pendello,souto,cortina`): nothing of the neighbour's meadow, plots or
  fence fights with the ground.

### Play-test 24: corn, potatoes and kale

Tests: `tests/playtest24_tests.gd` (run alone with `-- --test --p24`).

"I want to change the following products to more Galician-like products: wheat -> corn,
pumpkin -> patatas, strawberry -> berza". The farm now grows what the neighbour's fields
already did. Prices, growing times, recipes and the order of the unlocks are the same:
only what the things are has changed.

| Before | Now | Id | Spanish |
| --- | --- | --- | --- |
| Wheat | Corn | `corn` | Maíz |
| Pumpkin | Potato | `potato` | Patata |
| Strawberry | Kale | `kale` | Berza |
| Pumpkin Pie | Empanada | `empanada` | Empanada |
| Strawberry Jam | Caldo | `caldo` | Caldo gallego |
| Jam Cottage | Caldo Pot | `caldo_pot` | Pote del caldo |
| Jam Room | Caldo Room | `house_caldo_room` | Sala del caldo |

- **Ids too, not only names.** Items, crops, seeds (`seed_corn`...), unlocks (`seeds_corn`,
  `corn_shelf`, `harvester_potato_1`, `caldo_shelf`...), upgrades (`empanada_recipe`,
  `caldo_pot_speed`), nodes (`HarvesterCorn1`, `CaldoPot`), scenes, data files and icons
  are all renamed, so the code says what the game shows. **The sections above are history
  and keep the old words**: read "wheat" there as corn, and so on down the table.
- **The pie and the jam went with their crops** (my choice: the request named the three
  crops only). A pumpkin pie without pumpkins had to become something: an **empanada**,
  potato and flour, baked in the Bakery. Jam cannot be made of kale: the stove of the old
  Jam Room boils kale into **caldo**. Flour is ground corn; the chickens eat corn; "Carrot
  Bread" is as it was.
- **Looks** (`Models`): corn is a tall stalk with arching leaves, a tassel and two cobs; a
  potato plant is a low bush with white flowers and potatoes showing in the earth; kale
  stands on its bare stalk, as by every Galician house. On the shelf: a cob in its husk, a
  heap of three potatoes, a tied bunch of kale leaves, a closed golden empanada, a clay
  pot of green caldo. The seed sacks' labels, the harvester's badge (cobs in the basket)
  and the Caldo Room (clay pots, a bowl of kale, chourizos under the hood) follow. The
  eight icons were painted again (`devtools/render_icons.tscn -- --only=corn,potato,...`).
- **Saves are version 17.** `SaveManager._migrate_v17` renames every old id and node name
  all through an older save, in keys and in values (purchases, upgrades, what shelves,
  workshops and hórreos hold, what grows in each bed, goals met, sales counted), before
  the older steps run, which now speak the new names. The farm's name, the farmer's looks
  and the settings are left as typed. The first time an older slot is loaded, the file as
  it was is copied to `slots/slot_N.before_v17.json` (deleted with the farm).
- **The app icon is a hórreo** ("use this as the app icon", with the picture): see
  "Mobile details" under Exporting. The loading picture showed the red barn until the bullet "The picture's barn" below.
- **Paths round what a restoration brings** (found by the casual pacing bot, which stood
  against the Kiln's compost bin from the minute the Kiln was restored to the end of its
  run). A finished restoration's bin pops in from a tiny scale, and the walkable ground was
  cut once, at that moment, round a bin of half its size: it ran 0.3 m from the bin's faces,
  nearer than the farmer's own width, and 6 of 387 walks away from around the bin wedged
  the walker on its corner. The paths are laid again when a new thing has its full size
  (`Main.set_node_active`); 0 of 387 now.
- **No board over the Warehouse's door** ("remove the board of the ceiling. also it has
  some flickering while moving", with a picture of the Warehouse at stage 2). A cream board
  with three squares in the seeds' colours hung over the door, on the wall under the old
  roof; the roofs of play-test 22 come down in front of that wall, so it stood through the
  sheets. It is gone at every stage. (Panning the camera over the roof a pixel a frame, and
  at walking speed, no flat surface of the roof changes from frame to frame, with the board
  or without: the flicker was not reproduced in a measurement.)
- **What a pad waits for is printed large** ("this pad is completely wrong. the text is too
  small", with a picture of the woodcutter's pad waiting for a bed: "Cabaña más grande 1" in
  one line of letters 9 cm high, a third of a price's). A caption of several words and ten
  letters or more goes on two lines, cut at the space nearest its middle, as large as both
  fit the tile seen corner-on (27 cm in Spanish, 33 cm in English; 18 cm or more is checked
  in the six languages), and the picture over it is
  smaller to make room (`PadTile.wrapped`, `set_caption`). Prices and single words are
  printed as before.
- **No slate boards on posts** ("remove the post signs", with a picture of the tall grass,
  the field stones and the copse, a board beside each). A board stood by each of the five
  gather areas to open its info card, and one more in front of the stand as an ornament.
  They are gone, and so is the model; an area's card opens on a tap of any of its trees,
  stones or tufts (`GatherArea._build_taps`). The boards with a crop's picture by the beds
  and the pens' signs are other things, and stay.
- **Translations**: 64 texts in the five languages (Maíz, Patata, Berza; Mais, Kartoffel,
  Grünkohl; Maïs, Pomme de terre, Chou; Mais, Patata, Cavolo; Milho, Batata, Couve). In
  Italian the caldo is "Zuppa di cavolo" ("caldo" means hot there).
- **A setting for the camera's distance** ("I want a setting to make the camera closer or
  more far away"). Settings has a "Camera distance" slider between Vibration and Graphics
  quality: 70% to 130% of the usual view in steps of 10 (`ProfileManager.CAMERA_KEY`,
  stored in the profile, so it holds for every farm). 100% is the view as it was; lower is
  closer, higher shows more of the farm. `CameraRig._desired_size()` multiplies its size by
  it and glides there, so the change is seen behind the card while the slider moves.
  `SpawnPlanner.max_camera_size` counts a setting above 100%, so customers and vehicles
  still appear out of sight (at 130% customers appear some 10 m further down the road), and
  the neighbour walks home as far as that view reaches. A stored value that is no step of
  the slider reads as 100%. A stacked row's name stands 2 units over its control (4 before), so the
  card still fits an upright phone without scrolling.
- **The picture's barn** ("The main picture with the barn should use the new style of the
  barn"). The loading picture, also the boot splash (`devtools/build_loading_bg.gd`,
  `_barn`), shows the barn of the game: concrete blocks in running bond between concrete
  pillars, a low uralita roof with its ribs down the slope, and the galvanised sliding
  door on its track, a little way open. The red barn of boards is gone from it.
- **The loading runner carries nothing** ("the guy running in the loading screen should
  run without carrots"): `LoadingScreen` no longer puts a stack on the farmer's back, and
  his arms swing (`CharacterRig.Carry.NONE`).

### Play-test 25: one kind of upgrade per place, workers that say what they do

Tests: `tests/playtest25_tests.gd` (run alone with `-- --test --p25`).

"The upgrade system is confusing, there is a upgrade building and an upgrade other things
in the same building. Also in the market there is an upgrade that points to another
upgrade pad."

- **A pad builds, a panel improves.** A building's own stage (the Warehouse's, the Workers
  Hut's Bigger Hut, the Farm Stand's and the Farmhouse's) is paid on its pad outside and
  nowhere else. A building's panel lists only what it sells (`UpgradeStation.sold()`): the
  stage row is gone from the Warehouse and the hut, and so is the "next stage ... Go" card
  that sent you from the Farm Stand's panel to another pad.
- **A level that waits for a stage says so.** Fertiliser, Hardy Seeds, Seed Deals and
  Golden Crops stop at the Warehouse's stage: their row reads "Needs stage 2 of the
  Warehouse: the pad by its door." and its button "Locked".
- **One way to grow a shelf** ("whats the purpose of this if each shelve is upgraded
  independently?"). Wide Shelves is gone. A shelf grows from its own card, six sizes of 6
  (6 to 42; `Shelf.SIZE_PRICE`, with the same sales floors as before for the first three).
  A farm saved with Wide Shelves gets its levels as sizes of every shelf; sizes that do
  not fit are paid back (`SaveManager._migrate_v18`, save version 18).

"The workers system is confusing aswell. Epecially for farming. We dont know easily what a
worker is doing. And why is he almost always waiting. There are workers that make little
sense, like the constructor. And others have a little duty that gets complete too fast
and become idle. Like the lumberjack."

- **Field hands** (four, `field_hand_1` to `4`; they were five harvesters, one for each
  crop, and two gardeners). A field hand works every block, whatever grows on it: picks
  what is ripe and carries it to its shelf, a workshop or a hórreo, and between harvests
  digs the worn-out ground, composts it with scraps and sows the same crop again, paying
  for the seed. It never picks more than the place it goes to can take, so a load it
  cannot put down does not keep it from the other crops; two of them do not run to the
  same block (`Helper._tick_field_hand`, `_ripe_pick`).
- **Labourers** (two, `labourer_1` with the Sawmill and `labourer_2` with the Kiln; they
  were the lumberjack, the quarry worker and the builder). A building site that waits for
  materials comes first; the rest of the time a labourer cuts wood in the Woodlot and
  breaks stone in the Quarry for whatever wants them: a site, then the Sawmill and the
  Kiln, then the hórreos (`Helper._tick_labourer`, `_pick_gather`). The Mower is the one
  gatherer left.
- **What it is doing.** Every worker's card opens with "Now": "Picking Carrot", "Carrying
  Corn to its shelf", "Digging the worn-out ground", "Waiting for the Corn to ripen",
  "Nowhere to put the Carrot: its shelf and the hórreos are full", "No scraps to compost
  the dug ground" (`Helper.status_text()`). The card's rows are Now, Level, Job and
  Carries (load and pace together), so it shows whole on a phone held sideways.
- **Why it waits.** A worker that stands still for a second and a half has a bubble over
  its head: a picture of what it waits for or cannot put down, and a mark. Three dots on
  blue: it is on its way (a crop ripening, a tree growing back, a workshop at work). A
  white block on orange: no room for it (a full shelf). A red "!": it cannot go on until
  the farmer does something (no scraps, no money for seed, nothing planted, the Woodlot
  shut) (`Helper.Wait`, `_tick_bubble`).
- **Nothing to do: off to the hut.** A worker with a red "!" waits eight seconds by its
  work and then walks to the Workers Hut and sits down against its south wall, awake
  (`Helper.rest_spot`, `CharacterRig.set_sitting`); it gets up the moment there is work.
  One that waits for something on its way, or for room on a shelf, stays by its work.
- **Old farms** (`SaveManager._merge_workers`): the dearest of the old field workers
  become the field hands (four at most) and of the yard workers the labourers (two), each
  with its own training; the others are paid back, hire and training, and so is money
  paid in on the pad of a worker that is gone.
- A panel grows when its content turns out taller after it opened (a row whose text
  wrapped onto a second line): `FitPanel._wants_room`.
- The pacing bot writes what the farmer did, minute by minute, at the end of
  `pacing_summary.txt`, so a run that stalls on a machine nobody watches explains itself.


### Play-test 26: stop to work, one building pad for the market, Galician names

Tests: `tests/playtest26_tests.gd` (run alone with `-- --test --p26`).

The user's notes after play-test 25, and what each became:

- **"You should not interact with something while running. You have to stop."**
  The farmer picks, digs, composts, sows, cuts, chops, mines, hands over, takes,
  serves at the till and takes or parks a vehicle only while standing
  (`Player.is_still()`, the rule the pads always had: under 35% of walking
  speed). Running through a ripe block, the tall grass or a shelf's zone does
  nothing. The v5 pass-through (three items handed over while walking past a
  shelf, `Travel._tick_pass`) and its achievement, Pass It On, are gone: 35
  achievements. What lies on the ground to be picked up on the way (trail
  coins, berry bushes, lost animals, the cash by the till) is still picked up
  on the way.
- **"Sometimes I can't collect grass."** The farmer cut tall grass only while
  the farm wanted some (a goal, wild cells, the Hay Baler), because the walk to
  the Old Copse filled the basket with it. Nothing is cut on the run now, so
  the rule is gone: standing in the grass cuts it, always
  (`GatherArea.player_gathers()`). `GatherArea.grass_wanted()` still tells the
  mower and the pacing bot how much is worth cutting.
- **"The upgrade of the market should be a building with an up arrow as well
  like the rest of the buildings. The machines, fields etc. should be inside
  another upgrades pad or by tapping the item."** Three pictures, one meaning
  each (`UpgradePad.pad_icon()`, `UnlockPad.tile_icon_for()`):
  - the house and the arrow: the building itself grows (the Workers Hut, the
    Warehouse, the Farm Stand, and every stage pad: the stand's showed a sign,
    the Farmhouse's a cottage);
  - crossed tools: a panel of improvements opens (the fields' in the
    Warehouse, the animals' in the Barn, the farmer's in the Farmhouse, the
    market's labels and piggy bank, the Stone Mill's speed, which was paid on
    a house-and-arrow pad);
  - a farmhand: workers (the Workers Hut's inside pad, every hiring pad).
  Stand Level is the Farm Stand's own level, so it left the stand's panel for
  the pad in front of the hall, the spot its stages are built from: three
  levels, the Farm Stall, two levels, the Farm Shop, two levels, the Country
  Store, the last level (stat `stand_cap`, 3, lifted by the stages; the level's
  pad gives way to the stage's pad while the level waits for it). A farm that
  bought more levels than its stage allows keeps them.
- **"Remove the cross from the hórreo in the loading screen as well as the
  cruceiro."** `devtools/build_loading_bg.gd`: a finial on each gable of the
  hórreo, an oak on the hill where the cruceiro stood. (The Cruceiro on the
  farm itself is untouched.)
- **"The default names of the characters and places should follow Galician
  name style, like Maruxa."** The ready-made farmers are Maruxa, Uxía, Xoán,
  Sabela, Brais and Antía; a farm nobody named is "A Miña Leira" (one still
  called "My Farm" as well); the valley is Valverde. Names read the same in
  every language. (The parcels, the farm levels and the crops already were
  Galician.)

## v5: platform fixes (M24.5)

First milestone of the v5 requirements (Sections 10.1 and 10.3 to 10.5). Languages (10.2)
come in a later milestone; new texts are plain English in the scripts for now.

- **One world.** Green Valley is the whole game. The Choose world screen, the "Coming soon"
  worlds, world unlock requirements and the `WorldRegistry` autoload are gone. A new game
  goes empty slot > Create your farmer > Name your farm > Start farming
  (`SceneRouter.NEW_GAME_STEPS`). The farm's content still lives in `worlds/green_valley/`
  and its `world.tres`, loaded once by `GameState.load_world()` (`GameState.WORLD_PATH`).
  Slot cards show the farm (thumbnail with the farmer's portrait, name, money, hearts, play
  time, restorations), no world. The profile no longer keeps `unlocked_worlds` and
  `completed_worlds` (an older profile loads fine; the keys are dropped at the next save)
  and has a new `language` string ("" = not chosen yet; no screen sets it so far). A
  `world_id` found in a slot file is ignored and no longer written. The Language row in
  Settings, which only ever offered English, is removed until the language milestone.
- **Loading screen** (`scripts/ui/loading_screen.gd`, `scenes/ui/loading_screen.tscn`, owned
  by `SceneRouter`). The engine's boot splash is the loading screen's own farm illustration
  (`ui/theme/loading_bg.png`, painted by `devtools/build_loading_bg.gd`; stretch mode
  Cover), and the boot scene puts the loading screen up before it draws its first frame, so
  splash, loading screen and home screen follow each other with no blank frame. The same
  screen is up in the frame Continue, a slot or Start farming is tapped, before the save
  file is read: illustration, logo, a wooden bar, the slot's farmer running on the spot with
  empty hands (three carrots until play-test 24), and a tip that changes every 4 s (`LoadingScreen.TIPS`, the one list). The
  farm is loaded on a background thread (`ResourceLoader.load_threaded_request`) and the
  bar shows the loader's own progress up to 85%; the rest is the farm being built (92%) and
  its first three frames drawn under the screen (100%), which is also what compiles its
  shaders. It stays at least 0.8 s and fades out over 0.3 s. Going back to the home screen
  uses the same screen without tips.
  *Web:* the Web preset is single-threaded, so there the scene's files are loaded one by one
  between frames (`_load_in_steps`) and the bar counts files; the animation can still
  hitch on a large file. Sub-threads (`use_sub_threads`) are left off everywhere.
  *Limits:* the farm's `_ready` (it builds its procedural meshes) runs on the main thread:
  measured on an M1 Mac, about 2.8 s of the first load with the bar standing at 85% and the
  farmer not moving; a later load in the same session is about 1 s. Shaders of things that are not on screen in the first frames
  (later unlocks, particles) still compile when first seen.
- **Panels that always fit** (`scripts/ui/fit_panel.gd`, class `FitPanel`; with
  `scripts/ui/fade_scroll.gd`). The v4 bottom sheets and `PaperCard` are removed. Every
  panel is a FitPanel on every device: upgrades, orders, info cards, settings, pause,
  credits, save slots, the farmer editor, welcome back, the delete and rename dialogs and
  the one-time notice. The rule: as wide and tall as the content needs, at most 92% of the
  safe-area width (720 units at most) and 88% of its height, in the centre of the safe
  area. If the content is taller, only the body scrolls; the title bar and close button
  stay at the top, `top` (tab strips) under them and `footer` (action buttons) at the
  bottom. A soft fade at the top or bottom edge and the thin scroll bar show there is more.
  The fit is redone on rotation and resize, when the on-screen keyboard opens (the panel
  shrinks to stand above it) and when the content changes. Panels close with their close
  button; only info cards also close on a tap outside; nothing is swiped. Use:
  `var p := FitPanel.create("Title"); add_child(p); p.content.add_child(...);
  p.add_action(button); p.open()`.
  The farmer editor sets `body_scrolls = false`: it takes the largest size the rule allows
  and lays out character and options itself (only the option tiles scroll).
  The Farm Journal is the note on the HUD, not a panel, so it has nothing to convert; "Name
  your farm" keeps its own card, which already moved above the keyboard.
- **iOS sound**: see "Music on mobile".

`tests/ui_checks.gd` checks all of this at the five sizes: every panel's top and bottom
edges and its close button inside the safe area without scrolling, the limits, the centre,
the fixed title bar and footer, the keyboard, rotation, content changes, the scroll hints,
that only info cards close on a tap outside, that no bottom sheet is left in the project,
the loading screen's layout, timing and loading, and the audio rules.

## v4: mobile UI

The game is laid out for a phone held upright first; tablets and desktop get the same
screens with more room. Rules are in Section 2 of the v4 requirements.

- **One scale for everything** (`autoload/ui_scale.gd`, autoload `UiScale`). At start and on
  every resize or rotation it sets the window's `content_scale_factor` so that the shortest
  side of the screen is 400 logical units on phones and 640 on tablets and desktop. A phone
  is a screen whose shortest side is under 600 dp (on desktop one window pixel counts as one
  dp, so a 390x844 window behaves like that phone). `UiScale.layout_changed` tells screens to
  lay themselves out again; portrait and landscape switch when the aspect crosses 1:1.
  Run with `-- --device=phone` or `--device=tablet` to force one (tests set
  `UiScale.override_device`).
- **Safe area** (`scripts/ui/safe_area_container.gd`). The HUD and every menu screen live in
  a `SafeAreaContainer`, a MarginContainer that follows the notch, rounded corners and the
  home indicator. `--fake-safe=left,top,right,bottom` pretends to have them on desktop.
- **Panels**: v4 showed panels as bottom sheets on phones. v5 replaced them: see "Panels
  that always fit" above.
- **HUD** (`scripts/ui/hud.gd`). Money and hearts plank top-left, Menu badge top-right, the
  goal note under the plank (one line, at most 60% of the width, folding into a 56x56
  notebook badge after 5 s), toolbar bottom-right. Toasts sit at the top centre; on an
  upright phone the top row is full, so they go under the goal note and a "+$" ticket
  goes beside it. Tickets are shown with
  `get_tree().call_group("hud", "show_ticket", "+$12")`; the farm's own coin pop-ups
  (`Fx.float_text`) are still drawn over the world and do not call it yet. The joystick
  takes any touch that does not start on a HUD element (`covers()`). Other systems add
  their own top banners to the HUD's `banner_box()`.
- **Sizes** (constants in `UiScale`): anything tappable is at least 56x56 with 12 between
  neighbours, toolbar badges 64x64, icons in buttons 32, body text 16, HUD numbers 22, panel
  titles 24. World-space badges grow so their text never reads under 14
  (`UiScale.world_text_scale`).
- **Lists** scroll by finger drag with momentum (`UiKit.scroll_list`, `UiKit.touch_scroll`);
  a press that turns into a scroll does not fire the button under it. Upgrade rows are at
  least 72 tall with the Buy button on the right; the upgrade tabs are a strip that scrolls
  sideways.

`tests/ui_checks.gd` loads the HUD, every panel and every menu screen at 360x640, 390x844,
844x390, 768x1024 and 1920x1080 (with a pretend notch) and fails if a Control is outside the
safe area, overlaps another HUD Control or is under the sizes above. It runs with the full
suite, or alone: `godot --headless --path . res://tests/ui_checks.tscn -- --test`.
Screenshots of the same screens: `godot --path . --resolution 390x844 devtools/shots.tscn --
--test --ui --out=<dir>` (`--menus` for the front end; on a small monitor double the
resolution and add `--device=phone`).

Not verified here, because it needs a real phone: the dp reading
(`DisplayServer.screen_get_scale`) and the safe-area numbers on iOS and Android, the feel of
list momentum under a finger, and the on-screen keyboard height
(`DisplayServer.virtual_keyboard_get_height()`; the tests use a pretend keyboard).
World-space labels drawn by the farm itself (unlock pad prices, zone names, the "+$" coin
pop-ups) are not part of this layer and can still read small on a phone.

## Music on mobile

### iOS: nothing was heard (v5, Section 10.4)

Reported on a real iPhone after v4: no music and no sound effects at all.

**Cause (most probable, not confirmed on a device).** The project never set an iOS audio
session category, so Godot used its default, **Ambient**. iOS mutes an Ambient app
completely, effects and music alike, while the ringer switch on the side of the phone is on
silent (or Silent Mode is on in Control Centre). That fits "nothing plays at all" exactly,
and it is the usual cause. v4 had kept Ambient on purpose ("respect the silent switch"),
which is why the v4 fix changed nothing on a phone that is always on silent. Nobody could
listen on an iPhone while this was written, so this is the cause that fits the code and the
report, not a measured one.

What was changed, following the steps of Section 10.4:

1. *Silent switch*: see above; to be confirmed by the checklist below.
2. *Audio session*: `project.godot` now has `audio/general/ios/session_category=3`
   (**Playback**) and `audio/general/ios/mix_with_others=true`. The names and values were
   read from Godot 4.7's own project settings: Ambient 0, Multi Route 1, Play and Record 2,
   Playback 3, Record 4, Solo Ambient 5. With Playback the game is heard with the switch on
   silent, and with "mix with others" the player's own music or podcast keeps playing.
3. *Files in the export*: the iOS, Android and Web presets in `export_presets.cfg` all use
   `export_filter="all_resources"` with the same exclude filter (`devtools/*, tests/*,
   tools/*, docs/*, build/*`), so `audio/music.ogg` and the `.wav` effects are exported on
   all three; the music is also referenced from `worlds/green_valley/world.tres`, not only
   by a path string. Nothing was wrong here. Not checked: the contents of a real `.ipa`.
4. *Debug lines* (F1, or a three-finger tap; debug builds): "music playing: yes/no", the
   playback position and the stream length ("pos: 12.3 s of 17.8 s"; the position must keep
   growing), the Music bus volume as the 0 to 100 setting and in dB, whether the first
   input has arrived, how many times the stream was started, and the last audio event.
   The volume scale was followed end to end and is consistent: the sliders go from 0 to
   100 in steps of 5, the profile stores whole numbers from 0 to 100 (anything else is
   reset to 60 / 80), and `AudioManager._set_bus` divides by 100 before `linear_to_db`.
5. *Interruptions*: on phones and in browsers, "app resumed" and "focus in" now stop the
   stream and start it again from where it was, instead of trusting a player that only
   thinks it is playing (`AudioManager.resume_music`). Those two notifications are what
   the game gets when it comes back from the background or the lock screen; a call, Siri
   or an alarm is expected to arrive as focus out / focus in as well, but that has not
   been watched on a device. The watchdog and the first-touch start of v4 are still there.
6. *Test sound*: the debug overlay has a "Test sound" button. It plays a 0.6 s two-note
   tone on the Music bus, made in code, so it does not depend on any file in the export.

**To check on the iPhone** (TestFlight build; each line with the ringer switch on silent
and again with it off):

- at launch, on the home screen: music is heard, and button taps click;
- after entering a farm: music goes on, effects are heard;
- lock the phone, unlock it: music comes back within a second or two;
- take or make a short phone call (or trigger Siri or an alarm), come back: music comes
  back;
- start a song or a podcast in another app, open the game: both are heard.

If anything is still silent, open the debug overlay (three-finger tap, debug build) and
note: "music playing" yes or no; whether "pos" grows; the dB value; and whether "Test sound"
is heard. Tone heard but no music points at the music file or player; neither heard points
at the device or the session (volume, output route, the category not applied); "playing:
no" points at the start logic. Also check the phone's volume and that no Bluetooth output
is taking the sound.

Known limit: with "mix with others" the game's music plays over the player's own audio. The
v4 wish "if the user is playing their own audio, the game's music stays off" needs
`AVAudioSession.secondaryAudioShouldBeSilencedHint`, which Godot does not expose to scripts
(it would take a small iOS plugin); the player can turn the music down in Settings.

### v4 notes (kept for reference)

**Cause found in v4 (most probable; not confirmed on a device).** v3 started the music exactly once, in
`AudioManager._ready()`, when the app launched and before any touch. Phone browsers, and
some phone setups, drop audio that starts before the first gesture. Nothing ever tried
again: `play_music()` returned at once when asked for the track that was already chosen
(the scene router asks for the same farm theme when the farm loads), and nothing watched
whether the player was really playing. Sound effects start from taps, so they worked.
Nobody could listen on a real phone while this was written, so this is the cause that fits
the code and the symptom, not a measured one.

The checklist of Section 3.1 against the v3 code:

1. *Playback started before the first touch*: yes, as above. The most probable cause.
2. *iOS audio session*: v3 used Godot's default category (Ambient) with "mix with others"
   on, and v4 kept it. With the silent switch on, the iPhone then mutes the whole game,
   effects included. v5 changed this to Playback: see above.
3. *Music not restarted after pause*: true in v3. Going to the background muted the master
   bus and nothing restarted a stream the system had stopped; if the "resumed" notification
   was missed, the mute stayed. A second, smaller cause of silence.
4. *Music bus muted by a migrated profile*: not found. v3 stored 0 to 100, and the v2 to v3
   migration wrote 60 or 0 from the old on/off switch. But the loader turned any fraction
   into a whole number, so a 0-to-1 value such as 0.6 would have become 0; that is closed
   now.
5. *Player freed on scene change*: no. The player already lived in the AudioManager autoload.
6. *Stream format or import*: nothing wrong found. v3 played a WAV whose loop points were set
   at run time. It is now OGG Vorbis with the loop flag set by the importer.

What v4 does (`autoload/audio_manager.gd`):

- One music player in AudioManager, on the Music bus, running while the game is paused.
- The first touch, click or key press starts the music; on phones and in browsers it
  restarts it, because the start made at launch may have been dropped. In a browser the
  engine itself resumes the audio context on that same input (GDScript has no call for it).
- A watchdog looks every 2 s: music wanted (volume above 0) and not playing, start it.
- Focus out: 1 s fade, then pause. App paused: pause at once. Focus in or app resumed:
  resume with a 1 s fade. A new track fades the old one out for 1 s and the new one in.
- The master-bus mute used in the background belongs to AudioManager
  (`set_background`). Coming back, focus-in, any touch and the watchdog all clear it, so it
  cannot stay stuck.
- Volumes are whole numbers from 0 to 100. A stored value that is not one (a fraction, a
  true/false, text, out of range) goes back to the default: music 60, effects 80.
- The debug overlay (F1, or a three-finger tap) has a line with: music playing yes/no, bus
  volume, whether the first input has arrived, and the last audio event with its age (v5
  adds the playback position, the stream length and the dB value).
- `audio/music.ogg`: mono, 44.1 kHz, 17.8 s loop, encoded at a nominal 112 kbps (the file
  averages about 81 kbps because the tune is sparse). It is made from
  `tools/music_src/music.wav` (written by `tools/gen_audio.py`) with Blender's built-in
  encoder: `blender -b --python devtools/encode_music.py` (any Vorbis encoder will do; the
script's header has the ffmpeg line).

Still to do on real devices: the iPhone checklist above, and the same listening on an
Android phone and in Safari and Chrome on a phone (after launch, after entering the farm,
after locking and unlocking, and after 10 minutes).

## v4: fields, pacing and the compact farm

Sections 4 to 9 of the v4 requirements. The mobile UI and the music are described above.

### What changed in play

- **Fields grow tile by tile.** A field starts with a few tiles; a peg at its edge sells the
  next one (each costs 22 % more than the one before, `Field.tile_price`). Some tiles also
  ask for goods (for example 6 flour). A full field gets a gold frame and pays a reward once.
  "Field 2" pads are gone.
- **Harvest baskets belong to harvesters.** A field or gather area shows its basket only once
  a harvester works it.
- **Customers** come on foot, with a basket, a trolley, a cart or a cargo bike
  (`CarrierData`); bigger carriers arrive as the stand levels up. A filled order tips 10 %.
- **The farmer goes first.** While the farmer stands at a pile taking goods, helpers leave it
  alone (`ItemContainer.player_taking`).
- **Small pleasures** (`scripts/world/engagement.gd`, switches in `data/engagement.tres`):
  harvest combo, rush hour, lucky parcels, level-up moments, product stars. None of them
  takes anything away: no timers to lose, no energy, no penalties.
- **Shop:** an upgrade appears when the farm owns what it improves (`UpgradeData.requires`).
  The first three levels have their own low prices (`early_costs`); the usual growth starts
  at level 4.
- **World edges:** fog, hills, far fields and farmhouses beyond the fences
  (`scripts/world/scenery.gd`); the camera never shows where the ground ends
  (`SpawnPlanner`, checked at five screen shapes).

### Layout rules and how they are checked

```
godot --headless --path . res://devtools/world_check.tscn -- --test [--verbose]
```

90 checks on the generated map: walking distances between each field, its shelf, the
checkout and the cash pad; that every building faces the path; that customers and vehicles
appear and leave outside the camera at every screen shape. It exits with 1 when one fails.
Places where the check reads the rule in a particular way:

- Shelves in the barn stalls (the v2 animal goods) may be up to 21 m from the checkout; the
  short limit is applied to the crop and kitchen shelves on the stand island.
- "Distance to the hub" is measured from the edge of the stand island, not its centre.
- Distance to the cash pad is measured to where cash is picked up (its radius is 2.5 m).
- Fields less than 6 m apart may have a gap of 1.5 to 3 m between them.
- "The gate is behind the previous zone" is checked as: the gate is on the side facing the hub.

### Pacing: prices come from a plan, not from hand

- `tools/pacing_plan.py` holds the moment each guided purchase should happen (`PLAN`, taken
  from Section 4 of the requirements) and the income curve. Its solver replays the bot's
  rule (cheapest thing first) against that income and gives every pad the price at which it
  becomes the cheapest thing left at its moment. Results are cached in
  `tools/pacing_prices.json`.
- `devtools/pacing_bot.tscn` plays the game: harvest, stock, serve, collect, buy the
  cheapest purchase as soon as it can be paid.

```
godot --headless --path . res://devtools/pacing_bot.tscn -- --test --minutes=47   # about 3.5 min
python3 tools/pacing_fit.py        # feed the measured income back into the plan
python3 tools/gen_project.py       # new prices (add --plan to print them)
```

Repeat the three until the milestones stop moving. The bot writes
`docs/pacing/pacing_log.csv` (every purchase, its gap, the money) and
`docs/pacing/pacing_summary.txt`, and exits with 1 when a milestone is off by more than
25 % or a gap breaks the rule. The run kept in the repo:

| Milestone | Target | Bot |
|---|---|---|
| First carrot tile | 0:20 | 0:15 |
| Zone 2 (wheat) | 2:00 | 1:51 |
| First helper | 3:30 | 3:16 |
| Stone Mill | 4:30 | 3:45 |
| Zone 3 (tomato) | 7:00 | 5:59 |
| Woodlot | 10:00 | 8:13 |
| First restoration | 10:00 | 10:06 |
| Zone 4 (pumpkin) | 16:00 | 16:36 |
| Zone 5 (strawberry) | 30:00 | 30:06 |

223 purchases in 47 minutes, no gap over the limit, never fewer than two things to buy.

What to know before trusting that table:

- **Runs differ.** Customers are random. Of the last four runs with the final bot, one
  passed everything; the others each had one item out (a single gap of 81 s where 60 s is
  the limit, or the Woodlot 28 % early). In CI the bot reports and does not block.
- **The bot is not a person.** It walks perfect lines and never hesitates, so a new player
  will be slower, mostly in the first minutes. Nobody has played these prices by hand yet.
- **Only the upper gap limit is enforced** (30 s, 60 s, then 4 min). Gaps shorter than the
  10 s lower bound happen often (the bot buys several cheap things in one go) and are
  reported, not failed.
- **Materials count as money for "cheapest".** A purchase that needs goods is ranked by its
  money plus what the goods would sell for. The bot also keeps going to a chosen purchase
  for up to 25 s, and picks up the cash pile when it is worth more than the wallet.
- **Checked to 47 minutes.** The plan covers the path up to the second Strawberry
  harvester. Later content (Barnyard, Sheep Meadow, train, harbour) keeps its v3 prices and
  has not been run through the bot.
- **The barnyard is thin when nobody plays.** With everything unlocked and the farm left
  alone for 10 minutes, the chickens and cows get little wheat (one wheat field now feeds
  the mill, the shelf, the baler and the troughs). Feeders now wait at an empty basket
  for their turn, which is enough for the automated test, not for a well-fed barn.
- The Sawmill restoration now needs 12 logs (was 20) and a money stage worth about
  8 seconds of income, so that the first restoration can land at 10:00.

### Saves from v3

`SaveManager._migrate_v4`: removed pads ("Field 2") and anything half paid into them are
paid back in cash, and a banner says how much. Fields the player owned arrive complete (all
tiles). Renamed upgrades keep their level, capped at the new maximum.

## v3: front end, farmers and the wood-and-paper look

v3 changes how the game looks and how it is organised; rules and balance are those of v2.

- **Home screen** over a live, slowly orbiting showcase of Green Valley: Continue (only when
  a save exists), Play, Settings, Credits, and Quit on desktop.
- **Five save slots** with farm name, thumbnail, farmer portrait, money, hearts, play
  time and restorations (v5: no world name or icon). Rename, or delete by holding the red
  "Delete forever" button for 1 s.
- **New game flow**: empty slot > Create your farmer > Name your farm > Start farming.
  Nothing is written to disk before Start farming. (v3 had a Choose world step with two
  "Coming soon" worlds; v5 removed it: Green Valley is the whole game.)
- **Characters**: chibi farmers with faces and expressions, built from swappable parts
  (body, skin, face, hair, hat, top, bottom, boots, extra). Customers are random civilians.
  **Helpers wear a work outfit per job** (hat, clothes, tool, badge) and get it in a
  "poof" when hired.
- **HUD and panels** in one wood-and-paper theme (`ui/theme/farm_theme.tres`): money and
  hearts on a hanging plank, round wooden badges, paper cards with a fabric title tab,
  seed-packet upgrade rows, wooden capacity signs, a red FULL stamp, rope-and-peg unlock
  pads with a price tag on a signpost.
- **Settings** are global (`user://profile.json`): music and sound volume, vibration,
  graphics quality (shadows, outlines, particle count), the language, and on a HUD page
  the map's pad labels, the guide and tips, and show FPS.

A v2 save is moved into slot 1 on first launch ("My Farm", Green Valley, preset farmer 1);
the old file is kept as `save_v2_backup.json` and its sound settings go to the profile.

### v3 notes and deviations
- Journal: when the note is folded, tapping the notebook badge unfolds it; tapping the
  unfolded note pans to the goal (v2 behaviour kept).
- The Storage badge opens the first Storage Shed/Warehouse you own; before you own one it
  shows "Build the Storage Shed first". (Play-test 3: it lists the hórreos instead.)
- Heads lean back slightly in the farm view so faces read from the high camera.
- "Graphics quality: Auto" picks Low in mobile browsers, Medium in desktop browsers and on
  phones, High on desktop.
- Not verified here: Web and Android exports (frame rate, download size, safe areas on a
  real phone). Layout was checked in screenshots at 16:9, 21:9 and 9:16 on desktop only
  (v4 adds an automated check at five sizes, see "v4: mobile UI").

## v2: restore the old family farm

South of the road lies the run-down half of the farm. v2 adds, on top of everything in v1:

- **Compost Bins** (one per zone): stand on the pad to dump the stack for a 20 % refund;
  once pigs are owned, every 2 dumped items make 1 Scraps.
- **Info cards** on every object, a **Farm Journal** goal pill and **status icons**
  (red "!" = missing input, orange = output full, clock = vehicle about to leave).
- **Woodlot and Quarry**: trees and rocks drop logs and stone while you stand next to them
  and grow back. Sawmill (planks) and Brick Kiln (bricks) turn them into building materials.
- **Restoration sites**: 9 ruins rebuilt in stages (clear the rubble, then deliver
  materials, money and hearts). The building grows piece by piece; finishing one opens a
  zone, a building or a bonus.
- **Animals**: chickens, cows, pigs and sheep in pens with a feed trough, a water trough
  and a product spot. Happy pens (fed and watered more than 80 % of the last 5 minutes)
  work 25 % faster and earn hearts.
- **Vehicle orders**: pickup, van, lumber truck, freight train and cargo ship ask for
  products the farm can make; filling one in time pays bonus cash and **hearts**, the
  second currency (spent on a few pads and the last restoration stages).
- **Storage Shed / Warehouse**, **conveyors**, five new helper roles (feeder, lumberjack,
  quarry worker, builder, loader) and eight new upgrades (tabs "Animals" and "Orders").

A v1 save loads as it is: money, unlocks, upgrades and containers are kept, hearts start at
0, and a one-time gift (20 logs in a crate by the road, +$500) starts the first project.

## Folder overview

```
boot.tscn        main scene: puts up the loading screen and opens the home screen
autoload/        config.gd (tuning constants, feature flags), event_bus.gd, profile_manager.gd
                 (global settings), game_state.gd, save_manager.gd (slots),
                 audio_manager.gd, pool.gd, fx.gd, order_generator.gd, goal_tracker.gd,
                 scene_router.gd (home <-> menus <-> farm, behind the loading screen)
menus/           front_end (showcase + one screen), home, save_slots,
                 farmer_editor, name_farm, pause, settings, credits
worlds/
  green_valley/  world.tres (WorldData), map.tscn (the whole farm, every object pre-placed),
                 showcase.tscn (home screen background), preview.png, icon.png,
                 data/ crops/ recipes/ unlocks/ upgrades/ animals/ resource_nodes/
                       restorations/ vehicles/ goals/   <- every gameplay number
data/items/      the items
characters/      appearance_data.gd, outfit_data.gd, outfits/<job>.tres, props/,
                 rig/ (character_rig.gd, character_parts.gd, face_kit.gd, character_props.gd)
ui/theme/        farm_theme.tres and its painted textures
scenes/          player/, helpers/, customers/, farm/, buildings/, market/, unlock/, orders/,
                 items/, world/, ui/ (fit_panel.tscn, loading_screen.tscn and the in-game panels)
scripts/
  components/    ItemContainer, PileContainer, ItemStack, TransferZone, Item, Tappable,
                 StatusIcon, SinkContainer, Horreo, DisposalBin
  ai/            player.gd, npc.gd, helper.gd, customer.gd
  farm/ market/ buildings/ unlock/ orders/ world/
  ui/            hud.gd, ui_kit.gd, fit_panel.gd, fade_scroll.gd, loading_screen.gd, wood_badge.gd, ui_icons.gd, info_card.gd, ...
  art/           mesh_kit.gd (primitive mesh builder), models.gd + models_v2.gd (the model library)
  data/          Resource classes: WorldData, ItemData, CropData, RecipeData, UnlockData, ...
art/             shaders (toon with palette + inverted-hull outline), rendered icons
audio/           generated .wav effects and music.ogg (Music and SFX buses)
tests/           headless acceptance tests
devtools/        bot player, screenshot tool, icon renderer, theme builder (not exported)
tools/           gen_project.py, gen_audio.py (how the content was first generated),
                 ci/patch_ios_preset.py (fills in team ID and version for CI builds)
.github/         workflows/tests.yml (headless tests), workflows/ios.yml (TestFlight builds)
```

## How it fits together

- **Data first.** Prices, grow times, recipes, unlock costs and upgrade curves are `.tres`
  files in `worlds/<world>/data/` (items in `data/items/`); everything else (speeds, intervals, capacities, camera) is in
  `autoload/config.gd`. No gameplay number lives in a scene script.
- **Stats.** `GameState.get_stat("player_capacity")` = base + level x effect for every upgrade
  that touches the stat. Components read stats when they need them.
- **Unlocks.** Every unlockable object already sits in the world's `map.tscn`. Each `UnlockData`
  names its `target_node`; locked targets are hidden and disabled at load, and
  `GameState.unlock(id)` reveals them with a pop. At most 3 pads are visible, in `order`.
- **Items.** Containers change their contents instantly; pooled visuals fly to catch up.
- **Navigation.** One `NavigationRegion3D` (`World`) is baked from the static colliders at
  start and again whenever something is unlocked.

## Retuning the economy

- Sale price or stack height of a product: `data/items/<id>.tres`
- Grow time: `worlds/green_valley/data/crops/<id>.tres`
- Recipe inputs, cycle time, tray and pad capacities: `worlds/green_valley/data/recipes/<id>.tres`
- Unlock price, materials, prerequisites, position in the sequence: `worlds/green_valley/data/unlocks/NN_<id>.tres`
- Upgrade base cost, growth, max level, effect per level: `worlds/green_valley/data/upgrades/<id>.tres`
- Player/helper/customer speeds and intervals, starting money, crate size, patience, offline
  rate, camera: `autoload/config.gd` (`BASE_STATS`, `STAT_LIMITS` and the constants)

v4: prices of the guided pads, the first three upgrade levels and the Sawmill money stage
come from `tools/pacing_plan.py`; change the plan there, not the `.tres` files (see
"Pacing" above). Use the debug overlay at x20 to feel the pacing quickly.

## Adding content

### A new crop
1. Add its model to `scripts/art/models.gd` twice: `"item_<id>"` (carried) and `"crop_<id>"` (planted).
2. Duplicate `scenes/items/item_carrot.tscn` and `scenes/farm/crops/crop_carrot.tscn`, set `model_id`.
3. Duplicate `data/items/carrot.tres` and `worlds/green_valley/data/crops/carrot.tres`, set ids, price, grow time, scenes.
4. Run `godot --path . res://devtools/render_icons.tscn` to render the icon, then set it on the item.
5. In `map.tscn` instance `scenes/farm/field.tscn` under `World/Fields` (set `crop`, `cols`, `rows`)
   and `scenes/market/shelf.tscn` under `World/FarmStand` (set `item`).
6. Add unlocks for the field and the shelf (below).

### A new processing building
1. Add the product as an item (steps 1 to 4 above, item only).
2. Create `worlds/green_valley/data/recipes/<id>.tres` (inputs, output, cycle time, caps).
3. Add a building model to `models.gd` (plus `"<model>_spinner"` if a part should rotate).
4. Duplicate `scenes/buildings/stone_mill.tscn`, set `model_id` and `recipes`. Trays and
   output pads are created automatically, one tray per input type and one pad per recipe.
5. Place it under `World/Buildings` in `map.tscn`, add a shelf for the product, add unlocks.

### A new unlock
1. Create `worlds/green_valley/data/unlocks/NN_<id>.tres`: `kind`, `order`, `money_cost`, `material_costs`
   (e.g. `{"wheat": 8}`), `prerequisites`, and `target_node` (path from the `Main` node).
2. Instance `scenes/unlock/unlock_pad.tscn` (or `build_site.tscn` for material costs) under
   `World/Pads`, set `unlock_id` and `footprint`.
3. For a helper: instance `scenes/helpers/helper.tscn` under `World/Helpers`, set `job`,
   `source_path`, and for carriers `dest_path` and `item_id`. Sources and destinations can be
   any Field, ProcessingBuilding or Shelf.

### A new animal
1. `worlds/green_valley/data/animals/<id>.tres` (AnimalData: feed items, product, cycle, start/max count,
   model, sound) and a model `animal_<id>` in `scripts/art/models_v2.gd`.
2. Place a `scenes/farm/animal_pen.tscn` instance in `map.tscn` with that data.
3. Unlocks: one for the pen (target = the pen node) and `<id>_extra_1..N` for extra animals.

### A new restoration project
`worlds/green_valley/data/restorations/NN_<id>.tres` (RestorationData): `stages` is a list of
`{materials, money, hearts, piece_count}` (stage 1, clearing the rubble, is implicit),
`prerequisites`, `stat_effects`, `model`. Place a `scenes/unlock/restoration_site.tscn`
instance. Finishing it unlocks the id `restore_<id>`: use that as a prerequisite of
unlocks, or in the `gated` dictionary of the Main node to make any node appear with it.

### A new vehicle or goal
- Vehicle: `worlds/green_valley/data/vehicles/<id>.tres` (slots, item range, allowed categories or items, time
  limit, cooldown, reward multiplier, hearts) plus a `scenes/orders/vehicle_bay.tscn`.
- Goal: `worlds/green_valley/data/goals/NN_<kind>_<target>.tres`; kinds are `unlock`, `restore`, `produce`
  (count of an item made) and `order` (orders completed for a vehicle id).

### Another world
v5 has one world. `WorldData` (`worlds/green_valley/world.tres`) still holds everything
that belongs to the farm (content lists, `map_scene`, `showcase_scene`, `music`, `palette`),
but nothing lists or offers a second one: `GameState.load_world()` loads
`GameState.WORLD_PATH`.

### A new helper outfit or character part
- Outfit: `characters/outfits/<job>.tres` (OutfitData: hat, top, bottom, boots, colours,
  accessories, `prop_scene`, `badge_icon`, tool `action`). `Helper.outfit_for(job)` picks it.
- Option for the farmer editor: add the name to the table in `characters/appearance_data.gd`
  and its shape to `characters/rig/character_parts.gd`.
- Artist-made part: save a scene at `characters/rig/parts/<kind>_<option>.tscn` (for example
  `hat_straw.tscn`); the rig uses it instead of the primitive part. Colours come from material
  parameters (`pal_1..pal_8` of the toon shader: skin, hair, top, top 2, bottom, boots, hat,
  accent), so one mesh serves every colour.

### Changing the UI theme
`godot --path . res://devtools/build_theme.tscn` paints the textures into `ui/theme/`;
import, then run it again with `-- --theme` to rebuild `farm_theme.tres`. Every panel is a
`FitPanel` (`scenes/ui/fit_panel.tscn`), every round button a `WoodBadge`.

### Swapping in artist-made models
Item and crop scenes are plain scenes: replace their content with a `.glb`. For props
(buildings, shelves, crates) save a scene at `scenes/models/<model_id>.tscn` and
`MeshKit.model()` uses it instead of the procedural mesh. Sounds: replace the `.wav` files
in `audio/` keeping the names.

## Saving

- `user://profile.json`: version, settings (music_volume, sfx_volume, vibration,
  graphics, show_fps, pad_labels, guide; older "joystick" and "pace" values are ignored), last_slot, language ("" until a language is chosen), notices.
  v5 dropped `unlocked_worlds` and `completed_worlds`.
- `user://slots/slot_N.json` (N = 1..5, version 4; v4 adds the tiles of each field and the
  number sold of each product; see "Saves from v3"): everything v2 saved (money, unlocked,
  partial payments, upgrades, containers, hearts, restoration, pens, orders, goals...) plus
  farm_name, player_appearance, play_time_s, created_at, last_played_at. (`world_id`, written
  by v3 and v4, is ignored.)
- `user://slots/slot_N.png`: 320 x 180 thumbnail, refreshed at most once a minute and on
  "Save and return to home screen".

Files are written to a temporary file and renamed, so a crash cannot leave half a save.
Autosaves every 10 s, on every unlock and upgrade, on close and when the app or tab goes to
the background. Old versions go through `SaveManager.migrate()`; a corrupted slot shows
as empty and is renamed to `slot_N.bak.json` when it is loaded or reused. Deleting a slot removes only its two files.
Crop timers and NPCs are not saved: fields load fully ripe. Offline earnings are 50 % of the
automated income rate times the time away, capped by the Night Shift upgrade. Vehicle orders
do not fill while the game is closed.

## Tests

```
godot --headless --path . res://tests/test_runner.tscn -- --test
```

Runs the acceptance criteria (first loop within 30 s, stack limits, mixed deliveries,
checkout rules, partial payments, build sites, upgrade costs, the full unlock sequence at
x20, 10 unattended minutes of helpers, save/load and offline earnings) and the v2 ones
(compost bin, the hórreos' push and pull pads, info cards, gathering, restoration stages with a save in the
middle, animals and happiness, vehicle orders, the v1 save migration) and the v3 ones (fresh
install, five slots and the refused sixth, delete by holding, nothing on disk before Start
farming, v2 save into slot 1, the single world, appearance and outfits) and the layout,
panel, loading screen and music checks (`tests/ui_checks.gd`, see "v5: platform fixes" and
"v4: mobile UI"). With `--test`
all files go to `user://test/`, never the real saves (set `HH_TEST_DIR=<name>` to use
`user://<name>/`, so two runs do not share files); it exits with code 0 when everything
passes.

The v4 game rules (tiles, baskets, customers and carriers, tips, combo, rush hour, parcels,
the v3 save migration, the world edges) are in `tests/v4_tests.gd`; `-- --test --v4` runs
only those (about a minute), `-- --test --p4` runs only the play-test 4 tests
(`tests/playtest4_tests.gd`), `-- --test --p5` only the play-test 5 ones
(`tests/playtest5_tests.gd`), `-- --test --p6` only the play-test 6 ones
(`tests/playtest6_tests.gd`), `-- --test --p7` only the play-test 7 ones
(`tests/playtest7_tests.gd`), `-- --test --p8` only the play-test 8 ones
(`tests/playtest8_tests.gd`), `-- --test --p9` only the play-test 9 ones
(`tests/playtest9_tests.gd`), `-- --test --p10` only the play-test 10 ones
(`tests/playtest10_tests.gd`), `-- --test --p11` only the play-test 11 ones
(`tests/playtest11_tests.gd`), `-- --test --p12` only the play-test 12 ones
(`tests/playtest12_tests.gd`), `-- --test --p13` only the play-test 13 ones
(`tests/playtest13_tests.gd`), `-- --test --p14` only the play-test 14 ones
(`tests/playtest14_tests.gd`), `-- --test --p15` only the play-test 15 ones
(`tests/playtest15_tests.gd`), `-- --test --p16` only the play-test 16 ones
(`tests/playtest16_tests.gd`), `-- --test --p17` only the play-test 17 ones
(`tests/playtest17_tests.gd`), `-- --test --p18` only the play-test 18 ones
(`tests/playtest18_tests.gd`), `-- --test --p19` only the play-test 19 ones
(`tests/playtest19_tests.gd`), `-- --test --p20` only the play-test 20 ones
(`tests/playtest20_tests.gd`), `-- --test --p21` only the play-test 21 ones
(`tests/playtest21_tests.gd`), `-- --test --p22` only the play-test 22 ones
(`tests/playtest22_tests.gd`), `-- --test --p23` only the play-test 23 ones
(`tests/playtest23_tests.gd`), `-- --test --p24`, `-- --test --p25` and `-- --test --p26` those of play-tests
24, 25 and 26 (`tests/playtest24_tests.gd`, `tests/playtest25_tests.gd`, `tests/playtest26_tests.gd`), `-- --test --review` only the ones of the review of
December 2026 (`tests/review_tests.gd`), and `-- --test --only=_test_partial_payment` runs one test
function of `tests/test_runner.gd`. Do not run two of these (or the pacing bot) at once
without `HH_TEST_DIR`: they share the test save folder.

Screenshots for a visual check: `godot --path . res://devtools/shots.tscn -- --test --out=<dir>`
(add `--menus` for the front end, `--jobs` for the helper line-up in colour and greyscale,
`--resolution 540x960` before the scene for portrait).

## Exporting

Presets for **Web** (single-threaded, Compatibility renderer) and **Android** (arm64) are in
`export_presets.cfg`. Install the matching export templates in the editor
(Editor > Manage Export Templates), then:

```
godot --headless --path . --export-release "Web" build/web/index.html
godot --headless --path . --export-release "Android" build/android/harvest_haul.apk
```

Android also needs the Android SDK and a keystore configured in the Editor Settings.
`devtools/`, `tests/`, `tools/` and `docs/` are excluded from exports, and the debug overlay
is off in release builds (`Config.debug_overlay_enabled`).

### iOS (TestFlight through GitHub Actions)

The **iOS** preset (bundle ID `com.adriapps.sementeira`) exports an Xcode project only;
`.github/workflows/ios.yml` builds, signs and uploads it on a macOS runner. It only runs by
hand: **Actions > iOS > Run workflow**, with these inputs:

| Input | Meaning |
|---|---|
| version | version shown in TestFlight, e.g. `0.1.0` (the build number is the run number) |
| signed | on: signed App Store build; off: unsigned build that only proves the project compiles |
| upload | on: upload the signed build to TestFlight (the `.ipa` is kept as an artifact either way) |

The run starts with the headless test suite and stops if a test fails.
`.github/workflows/tests.yml` also runs that suite on every push to `main` and every pull
request. The signed `.ipa` and the dSYMs are kept as a workflow artifact for 14 days.

One-time Apple setup (needs a paid Apple Developer Program membership):

1. developer.apple.com > Identifiers: register the App ID `com.adriapps.sementeira`.
2. App Store Connect > Apps > New App: create the app with that bundle ID (the store name
   must be unique).
3. Certificates: create an **Apple Distribution** certificate, add it to Keychain Access
   and export it with its private key as a `.p12` with a password.
4. Profiles: create an **App Store Connect** distribution profile for the App ID and that
   certificate, and download the `.mobileprovision`.
5. App Store Connect > Users and Access > Integrations > App Store Connect API: create a key
   with the **App Manager** role, download the `.p8` (only possible once), and note the
   key ID and the issuer ID.
6. GitHub repo > Settings > Secrets and variables > Actions, add:

| Secret | Value |
|---|---|
| `APPLE_TEAM_ID` | 10-character team ID (Membership details) |
| `IOS_DIST_CERT_P12_BASE64` | `base64 -i dist.p12 \| pbcopy` |
| `IOS_DIST_CERT_PASSWORD` | the `.p12` password |
| `IOS_APPSTORE_PROFILE_BASE64` | `base64 -i profile.mobileprovision \| pbcopy` |
| `ASC_KEY_ID` | API key ID |
| `ASC_ISSUER_ID` | API issuer ID |
| `ASC_KEY_P8_BASE64` | `base64 -i AuthKey_XXXX.p8 \| pbcopy` |
| `KEYCHAIN_PASSWORD` | any random string (temporary CI keychain) |

Then run the workflow (Actions > iOS > Run workflow). The build appears in
TestFlight after Apple has processed it (usually 5 to 30 minutes); add yourself as an
internal tester to install it with the TestFlight app. Every upload needs a higher build
number or a new version; the run number takes care of that.

To check the export locally (Godot 4.7 iOS templates and Xcode with the iOS platform
installed):

```
python3 tools/ci/patch_ios_preset.py --team-id ABCDE12345 --short-version 0.1.0 --build 1
godot --headless --path . --export-release "iOS" build/ios/HarvestHaul.xcodeproj
git checkout export_presets.cfg   # drop the team ID again
```

**Mobile details.** The app icon is `art/app_icon_1024.png` (opaque, made by
`devtools/render_icons.tscn -- --app-icon`, which also saves the 128 px `art/app_icon_128.png`,
the project's own icon). Since play-test 24 it is made from a picture, `art/app_icon_source.png`
(a hórreo on its stone legs; to change the icon, replace that file and run the tool again):
the tool cuts the green tile out of its white paper and fills its rounded corners with its
own green, since the phone rounds the icon itself. The launch screen is the leaf-green boot splash
with the wooden logo. Menus, cards, the farmer editor and the HUD keep clear of notches and
the home indicator (`UiKit.safe_margins`), and the name fields move above the on-screen
keyboard (`UiKit.keyboard_height`). The status bar and home indicator are hidden, sound
follows the mute switch and mixes with the player's own music, the export declares no
encryption (`ITSAppUsesNonExemptEncryption = false`) and the privacy manifest declares no
tracking.

### Size of the exported game

Measured on the iOS export (13 December 2026, Godot 4.7 with the stock export template):

| Part | Size |
|---|---|
| Godot engine (linked and stripped, arm64) | about 62 MB |
| The game's data (`.pck`) | 3.8 MB (was 4.9 MB) |

The engine is nine tenths of the app, and the stock template carries all of Godot. Only an
export template built from the engine's source with the unused parts left out makes the app
much smaller.

The data holds, in MB: the music 1.16, the scripts 0.96, images 0.5, the font 0.34, scenes
and data 0.46, the five languages 0.14. What keeps it small:

- **The languages are packed.** A `.po` file is plain text with a comment a line and the game's
  data is not compressed, so five of them were 0.7 MB. The export takes
  `locale/<lang>.json.gz` in their place (0.14 MB together; `Loc.read_packed`) and leaves
  the `.po` files out. From the project the game still reads the `.po` files
  (`Loc.read_po`), and a test fails when a packed file does not say what its `.po` says.
- **The big app icon stays out.** The project's own icon (`config/icon`) is always copied
  into the data as it is, and was the 1024 px App Store icon (0.37 MB with its imported
  copy). It is now the 128 px `art/app_icon_128.png`; the iOS and Android presets name the
  1024 px one themselves.
- **The loading picture is there once.** The boot splash's PNG is always copied into the
  data; the loading screen showed an imported copy of the same picture. It now reads the
  PNG (`LoadingScreen.background`), and the imported copy is left out.
- **The save slots' thumbnail** (`worlds/green_valley/preview.png`) is imported lossy.
- `exclude_filter` in `export_presets.cfg` lists what is left out, the same in every preset.

To see what is in the data: `godot --headless --path . --export-pack "iOS" /tmp/game.zip`,
then `unzip -lv /tmp/game.zip | sort -rn | head -30`.

### Launch screen and loading time (iPhone)

- **The picture never changes size.** The iOS launch screen (`storyboard/image_scale_mode=3`,
  "Scale to Fill", which is aspect fill), the boot splash (`boot_splash/stretch_mode` Cover)
  and the loading screen (`STRETCH_KEEP_ASPECT_COVERED`) all cover the screen with
  the same square picture. The launch screen used to follow the logo setting
  (`0`), which *fits* the picture, with bands, before the splash covers it. The storyboard
  setting takes effect at the next iOS export.
- **The bar no longer stands still.** The scene loads on a thread, but the farm's
  meshes are built in `_ready` on the main thread, and the screen cannot draw meanwhile.
  `MeshKit.build` made a Godot primitive mesh (`BoxMesh`, `SphereMesh`...) for each of
  a farm's ~14,000 parts. With a real renderer each one costs most of a millisecond,
  so entering a farm took 11 s on a Mac (more on a phone) with the bar frozen. Each shape is
  now made once at unit size and scaled (`MeshKit._unit_arrays`). The geometry is the
  same, and the farm is built in about 1.4 s and the home screen in about 0.2 s.
  Headless runs never showed this: there, a primitive mesh is nearly free.

## Regenerating content

`tools/gen_project.py` wrote the `.tres` files, the small asset scenes, the world files, outfits and `map.tscn` from
tables at the top of the script; `tools/gen_audio.py` wrote the sounds. They are kept for
reference. Re-running `gen_project.py` overwrites hand edits to those files.

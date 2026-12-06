# Harvest Haul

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
| Toolbar (bottom right: a row in landscape, a column in portrait) | Hammer = Upgrades, truck = Orders (active orders and timers), crate = Storage Shed contents (read-only) |
| F1 (three-finger tap on touch) | Debug overlay: money, hearts, time x1/x5/x20, unlock next/all, finish a restoration stage, fill storage, save now, FPS, navmesh |

**God mode (test)** in Settings (debug builds only) lets you unlock everything without
grinding: money and hearts stay full, unlock pads and restoration sites supply the
materials you don't have while you stand on them, and upgrades need no materials. Turning it
off gives back your real money and hearts; anything you unlocked stays unlocked.

There is no action button. Unlock pads start draining money after you stand still on them
for 0.3 s; walking across one spends nothing, and partial payments are kept.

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
- **Panels** (`scripts/ui/paper_card.gd`, `scripts/ui/bottom_sheet.gd`). `PaperCard` picks its
  presentation from `UiScale`: on phones a bottom sheet (92% of the width, 60% to 90% of the
  height, drag handle; swipe down, tap outside or the 56x56 close button closes it), on
  tablets and desktop a centred card of at most 720 units. Info cards open at 45% on an
  upright phone and grow to 90% on a swipe up; on tablets and desktop they stay docked at
  the bottom, clear of the toolbar. Welcome back cannot be dismissed: one tap on Collect.
  Save slots, world select and the farmer editor are sheets on phones too.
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
swipes and of list momentum under a finger, and the on-screen keyboard height.
World-space labels drawn by the farm itself (unlock pad prices, zone names, the "+$" coin
pop-ups) are not part of this layer and can still read small on a phone.

## Music on mobile

**Cause (most probable; not confirmed on a device).** v3 started the music exactly once, in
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
   on. That is the behaviour v4 asks for, so it is kept, and now set explicitly
   (`audio/general/ios/session_category=0`). With the silent switch on, the iPhone mutes the
   whole game, effects included; that is intended and is not this bug, but a tester with the
   switch on hears nothing.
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
  volume, whether the first input has arrived, and the last audio event with its age.
- `audio/music.ogg`: mono, 44.1 kHz, 17.8 s loop, encoded at a nominal 112 kbps (the file
  averages about 81 kbps because the tune is sparse). It is made from
  `tools/music_src/music.wav` (written by `tools/gen_audio.py`) with Blender's built-in
  encoder: `blender -b --python devtools/encode_music.py` (any Vorbis encoder will do; the
script's header has the ffmpeg line).

iOS: the Ambient session respects the silent switch and mixes with the user's own music or
podcast. The last part of the rule, "if the user is playing their own audio, the game's
music stays off", is **not done**: it needs `AVAudioSession.secondaryAudioShouldBeSilencedHint`,
which Godot does not expose to scripts (it would take a small iOS plugin). Today the game's
music plays quietly over the user's audio.

Still to do on real devices (Section 3.3): listen on an iPhone (silent switch off and on),
an Android phone, and Safari and Chrome on a phone; after launch, after entering the farm,
after locking and unlocking, and after 10 minutes. If music is still missing, the debug
overlay line says whether the player thinks it is playing and what happened last.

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
- **Five save slots** with farm name, thumbnail, farmer portrait, world, money, hearts, play
  time, restorations and last played date. Rename, or delete by holding the red
  "Delete forever" button for 1 s.
- **New game flow**: empty slot > Choose world > Create your farmer > Name your farm >
  Start farming. Nothing is written to disk before Start farming.
- **Worlds**: Green Valley is the v2 farm. Desert Oasis and Snowy Peaks are "Coming soon"
  cards that prove the screen is data-driven.
- **Characters**: chibi farmers with faces and expressions, built from swappable parts
  (body, skin, face, hair, hat, top, bottom, boots, extra). Customers are random civilians.
  **Helpers wear a work outfit per job** (hat, clothes, tool, badge) and get it in a
  "poof" when hired.
- **HUD and panels** in one wood-and-paper theme (`ui/theme/farm_theme.tres`): money and
  hearts on a hanging plank, round wooden badges, paper cards with a fabric title tab,
  seed-packet upgrade rows, wooden capacity signs, a red FULL stamp, rope-and-peg unlock
  pads with a price tag on a signpost.
- **Settings** are global (`user://profile.json`): music and sound volume, vibration,
  joystick side, graphics quality (shadows, outlines, particle count), show FPS, language.

A v2 save is moved into slot 1 on first launch ("My Farm", Green Valley, preset farmer 1);
the old file is kept as `save_v2_backup.json` and its sound settings go to the profile.

### v3 notes and deviations
- Journal: when the note is folded, tapping the notebook badge unfolds it; tapping the
  unfolded note pans to the goal (v2 behaviour kept).
- The Storage badge opens the first Storage Shed/Warehouse you own; before you own one it
  shows "Build the Storage Shed first".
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
boot.tscn        main scene: opens the home screen
autoload/        config.gd (tuning constants, feature flags), event_bus.gd, profile_manager.gd
                 (global settings), world_registry.gd, game_state.gd, save_manager.gd (slots),
                 audio_manager.gd, pool.gd, fx.gd, order_generator.gd, goal_tracker.gd,
                 scene_router.gd (home <-> menus <-> farm)
menus/           front_end (showcase + one screen), home, save_slots, world_select,
                 farmer_editor, name_farm, pause, settings, credits
worlds/
  green_valley/  world.tres (WorldData), map.tscn (the whole farm, every object pre-placed),
                 showcase.tscn (home screen background), preview.png, icon.png,
                 data/ crops/ recipes/ unlocks/ upgrades/ animals/ resource_nodes/
                       restorations/ vehicles/ goals/ conveyors/   <- every gameplay number
  desert_oasis/  world.tres (placeholder, coming_soon)
  snowy_peaks/   world.tres (placeholder, coming_soon)
data/items/      items are shared by all worlds
characters/      appearance_data.gd, outfit_data.gd, outfits/<job>.tres, props/,
                 rig/ (character_rig.gd, character_parts.gd, face_kit.gd, character_props.gd)
ui/theme/        farm_theme.tres and its painted textures
scenes/          player/, helpers/, customers/, farm/, buildings/, market/, unlock/, orders/,
                 items/, world/, ui/ (paper_card.tscn and the in-game panels)
scripts/
  components/    ItemContainer, PileContainer, ItemStack, TransferZone, Item, Tappable,
                 StatusIcon, SinkContainer, StorageContainer, DisposalBin
  ai/            player.gd, npc.gd, helper.gd, customer.gd
  farm/ market/ buildings/ unlock/ orders/ world/
  ui/            hud.gd, ui_kit.gd, paper_card.gd, wood_badge.gd, ui_icons.gd, info_card.gd, ...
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

### A new vehicle, goal or conveyor
- Vehicle: `worlds/green_valley/data/vehicles/<id>.tres` (slots, item range, allowed categories or items, time
  limit, cooldown, reward multiplier, hearts) plus a `scenes/orders/vehicle_bay.tscn`.
- Goal: `worlds/green_valley/data/goals/NN_<kind>_<target>.tres`; kinds are `unlock`, `restore`, `produce`
  (count of an item made) and `order` (orders completed for a vehicle id).
- Conveyor: `worlds/green_valley/data/conveyors/<id>.tres` (from node, to node, item) plus a
  `scenes/buildings/conveyor.tscn` instance.

### A new world
1. Create `worlds/<id>/world.tres` (WorldData): `id`, `display_name`, `description`, `order`,
   `icon`, `preview_image`, `map_scene`, `showcase_scene`, the content lists (crops, animals,
   recipes, restorations, vehicles, upgrades, goals, `unlock_table`), `starting_money`,
   `music`, `palette` (ground, path, water, sky...) and `unlock_requirement`
   (`always` or `finish:<world id>`). Set `coming_soon` while it is only a card.
2. That is all for the menu: `WorldRegistry` reads every `worlds/*/world.tres` at startup and
   the world select screen shows a card for it. No code changes.
3. Build `map.tscn` like Green Valley's (root script `scripts/world/main.gd`); a world can
   override helper outfits through `WorldData.outfits` (`job id -> OutfitData`).
One save slot belongs to one world.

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
`PaperCard` (`scenes/ui/paper_card.tscn`), every round button a `WoodBadge`.

### Swapping in artist-made models
Item and crop scenes are plain scenes: replace their content with a `.glb`. For props
(buildings, shelves, crates) save a scene at `scenes/models/<model_id>.tscn` and
`MeshKit.model()` uses it instead of the procedural mesh. Sounds: replace the `.wav` files
in `audio/` keeping the names.

## Saving

- `user://profile.json`: version, settings (music_volume, sfx_volume, vibration, joystick,
  graphics, show_fps, language), last_slot, unlocked_worlds, completed_worlds.
- `user://slots/slot_N.json` (N = 1..5, version 4; v4 adds the tiles of each field and the
  number sold of each product; see "Saves from v3"): everything v2 saved (money, unlocked,
  partial payments, upgrades, containers, hearts, restoration, pens, orders, goals...) plus
  world_id, farm_name, player_appearance, play_time_s, created_at, last_played_at.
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
(compost bin, storage and Take, info cards, gathering, restoration stages with a save in the
middle, animals and happiness, vehicle orders, the v1 save migration) and the v3 ones (fresh
install, five slots and the refused sixth, delete by holding, nothing on disk before Start
farming, v2 save into slot 1, world cards from data, appearance and outfits) and the v4
layout and music checks (`tests/ui_checks.gd`, see "v4: mobile UI"). With `--test`
all files go to `user://test/`, never the real saves (set `HH_TEST_DIR=<name>` to use
`user://<name>/`, so two runs do not share files); it exits with code 0 when everything
passes.

The v4 game rules (tiles, baskets, customers and carriers, tips, combo, rush hour, parcels,
the v3 save migration, the world edges) are in `tests/v4_tests.gd`; `-- --test --v4` runs
only those (about a minute), and `-- --test --only=_test_partial_payment` runs one test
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

**Mobile details.** The app icon is `art/app_icon_1024.png` (opaque, painted by
`devtools/render_icons.tscn -- --app-icon`); the launch screen is the leaf-green boot splash
with the wooden logo. Menus, cards, the farmer editor and the HUD keep clear of notches and
the home indicator (`UiKit.safe_margins`), and the name fields move above the on-screen
keyboard (`UiKit.keyboard_height`). The status bar and home indicator are hidden, sound
follows the mute switch and mixes with the player's own music, the export declares no
encryption (`ITSAppUsesNonExemptEncryption = false`) and the privacy manifest declares no
tracking.

## Regenerating content

`tools/gen_project.py` wrote the `.tres` files, the small asset scenes, the world files, outfits and `map.tscn` from
tables at the top of the script; `tools/gen_audio.py` wrote the sounds. They are kept for
reference. Re-running `gen_project.py` overwrites hand edits to those files.

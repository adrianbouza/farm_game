# Harvest Haul

A casual 3D isometric carry-and-deliver farm tycoon built in Godot 4 (GDScript only).
Harvest crops onto a wobbling back stack, stock the Farm Stand, serve customers, scoop up
the cash and spend it on glowing unlock pads until the farm runs itself.

Open `project.godot` in Godot 4.3 or newer (built and tested on 4.7) and press Play.
All models, icons and sounds are original and generated procedurally; the only third-party
file is the Fredoka font (SIL Open Font License, see `fonts/OFL.txt`).

## Controls

| Input | Action |
| --- | --- |
| WASD / arrow keys | Walk |
| Mouse drag or touch | Floating joystick: appears where you press, release to stop |
| Stand in a zone | Everything else: harvest, chop, mine, drop off, pick up, serve, collect cash, pay for unlocks |
| Quick tap / click on an object | Info card: what it does, what it needs, how full it is (never moves the player) |
| Tap the goal pill (top centre) | Camera pans to the current goal and an arrow leads there |
| F1 (three-finger tap on touch) | Debug overlay: money, hearts, time x1/x5/x20, unlock next/all, finish a restoration stage, fill storage, reset save, FPS, navmesh |

**God mode (test)** in Settings (debug builds only) lets you unlock everything without
grinding: money and hearts stay full, unlock pads and restoration sites supply the
materials you don't have while you stand on them, and upgrades need no materials. Turning it
off gives back your real money and hearts; anything you unlocked stays unlocked.

There is no action button. Unlock pads start draining money after you stand still on them
for 0.3 s; walking across one spends nothing, and partial payments are kept.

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
autoload/        config.gd (tuning constants, feature flags), event_bus.gd, game_state.gd,
                 save_manager.gd, audio_manager.gd, pool.gd (item/bill pool), fx.gd,
                 order_generator.gd, goal_tracker.gd
data/            items/ crops/ recipes/ unlocks/ upgrades/ animals/ resource_nodes/
                 restorations/ vehicles/ goals/ conveyors/   <- every gameplay number (.tres)
scenes/          main.tscn (the whole farm, every object pre-placed), player/, helpers/,
                 customers/, farm/, buildings/, market/, unlock/, orders/, items/, world/, ui/
scripts/
  components/    ItemContainer, PileContainer, ItemStack, TransferZone, Item, Tappable,
                 StatusIcon, SinkContainer, StorageContainer, DisposalBin
  ai/            player.gd, npc.gd, helper.gd, customer.gd
  farm/ market/ buildings/ unlock/ orders/ world/ ui/
  art/           mesh_kit.gd (primitive mesh builder), models.gd + models_v2.gd (the model library),
                 character_model.gd, procedural_model.gd
  data/          Resource classes: ItemData, CropData, RecipeData, UnlockData, UpgradeData
art/             shaders (toon + inverted-hull outline), rendered icons
audio/           generated .wav files (Music and SFX buses)
tests/           headless acceptance tests
devtools/        bot player, screenshot tool, icon renderer (not exported)
tools/           gen_project.py, gen_audio.py (how the content was first generated)
```

## How it fits together

- **Data first.** Prices, grow times, recipes, unlock costs and upgrade curves are `.tres`
  files in `data/`; everything else (speeds, intervals, capacities, camera) is in
  `autoload/config.gd`. No gameplay number lives in a scene script.
- **Stats.** `GameState.get_stat("player_capacity")` = base + level x effect for every upgrade
  that touches the stat. Components read stats when they need them.
- **Unlocks.** Every unlockable object already sits in `scenes/main.tscn`. Each `UnlockData`
  names its `target_node`; locked targets are hidden and disabled at load, and
  `GameState.unlock(id)` reveals them with a pop. At most 3 pads are visible, in `order`.
- **Items.** Containers change their contents instantly; pooled visuals fly to catch up.
- **Navigation.** One `NavigationRegion3D` (`World`) is baked from the static colliders at
  start and again whenever something is unlocked.

## Retuning the economy

- Sale price or stack height of a product: `data/items/<id>.tres`
- Grow time: `data/crops/<id>.tres`
- Recipe inputs, cycle time, tray and pad capacities: `data/recipes/<id>.tres`
- Unlock price, materials, prerequisites, position in the sequence: `data/unlocks/NN_<id>.tres`
- Upgrade base cost, growth, max level, effect per level: `data/upgrades/<id>.tres`
- Player/helper/customer speeds and intervals, starting money, crate size, patience, offline
  rate, camera: `autoload/config.gd` (`BASE_STATS`, `STAT_LIMITS` and the constants)

Use the debug overlay at x20 to feel the pacing quickly.

## Adding content

### A new crop
1. Add its model to `scripts/art/models.gd` twice: `"item_<id>"` (carried) and `"crop_<id>"` (planted).
2. Duplicate `scenes/items/item_carrot.tscn` and `scenes/farm/crops/crop_carrot.tscn`, set `model_id`.
3. Duplicate `data/items/carrot.tres` and `data/crops/carrot.tres`, set ids, price, grow time, scenes.
4. Run `godot --path . res://devtools/render_icons.tscn` to render the icon, then set it on the item.
5. In `main.tscn` instance `scenes/farm/field.tscn` under `World/Fields` (set `crop`, `cols`, `rows`)
   and `scenes/market/shelf.tscn` under `World/FarmStand` (set `item`).
6. Add unlocks for the field and the shelf (below).

### A new processing building
1. Add the product as an item (steps 1 to 4 above, item only).
2. Create `data/recipes/<id>.tres` (inputs, output, cycle time, caps).
3. Add a building model to `models.gd` (plus `"<model>_spinner"` if a part should rotate).
4. Duplicate `scenes/buildings/stone_mill.tscn`, set `model_id` and `recipes`. Trays and
   output pads are created automatically, one tray per input type and one pad per recipe.
5. Place it under `World/Buildings` in `main.tscn`, add a shelf for the product, add unlocks.

### A new unlock
1. Create `data/unlocks/NN_<id>.tres`: `kind`, `order`, `money_cost`, `material_costs`
   (e.g. `{"wheat": 8}`), `prerequisites`, and `target_node` (path from the `Main` node).
2. Instance `scenes/unlock/unlock_pad.tscn` (or `build_site.tscn` for material costs) under
   `World/Pads`, set `unlock_id` and `footprint`.
3. For a helper: instance `scenes/helpers/helper.tscn` under `World/Helpers`, set `job`,
   `source_path`, and for carriers `dest_path` and `item_id`. Sources and destinations can be
   any Field, ProcessingBuilding or Shelf.

### A new animal
1. `data/animals/<id>.tres` (AnimalData: feed items, product, cycle, start/max count,
   model, sound) and a model `animal_<id>` in `scripts/art/models_v2.gd`.
2. Place a `scenes/farm/animal_pen.tscn` instance in `main.tscn` with that data.
3. Unlocks: one for the pen (target = the pen node) and `<id>_extra_1..N` for extra animals.

### A new restoration project
`data/restorations/NN_<id>.tres` (RestorationData): `stages` is a list of
`{materials, money, hearts, piece_count}` (stage 1, clearing the rubble, is implicit),
`prerequisites`, `stat_effects`, `model`. Place a `scenes/unlock/restoration_site.tscn`
instance. Finishing it unlocks the id `restore_<id>`: use that as a prerequisite of
unlocks, or in the `gated` dictionary of the Main node to make any node appear with it.

### A new vehicle, goal or conveyor
- Vehicle: `data/vehicles/<id>.tres` (slots, item range, allowed categories or items, time
  limit, cooldown, reward multiplier, hearts) plus a `scenes/orders/vehicle_bay.tscn`.
- Goal: `data/goals/NN_<kind>_<target>.tres`; kinds are `unlock`, `restore`, `produce`
  (count of an item made) and `order` (orders completed for a vehicle id).
- Conveyor: `data/conveyors/<id>.tres` (from node, to node, item) plus a
  `scenes/buildings/conveyor.tscn` instance.

### Swapping in artist-made models
Item and crop scenes are plain scenes: replace their content with a `.glb`. For props
(buildings, shelves, crates) save a scene at `scenes/models/<model_id>.tscn` and
`MeshKit.model()` uses it instead of the procedural mesh. Sounds: replace the `.wav` files
in `audio/` keeping the names.

## Saving

`user://save.json` (version 2): version, saved_at_unix, money, unlocked, partial_payments,
material_progress, upgrades, containers, cash_pad_value, income_history, settings, and for
v2 hearts, partial_hearts, restoration, pens, orders, goals_done, production,
produced_total, counters, bay_cash, flags. Unknown keys are ignored. Vehicle orders do not
fill while the game is closed.
Autosaves every 10 s, on every unlock and upgrade, on close and when the app or tab goes to
the background. Old versions go through `SaveManager.migrate()`; a corrupted file is copied
to `save.bak.json` and a new game starts. Crop timers and NPCs are not saved: fields load
fully ripe. Offline earnings are 50 % of the automated income rate (sales of helper-stocked
items over the last 5 minutes) times the time away, capped by the Night Shift upgrade.

## Tests

```
godot --headless --path . res://tests/test_runner.tscn -- --test
```

Runs the acceptance criteria (first loop within 30 s, stack limits, mixed deliveries,
checkout rules, partial payments, build sites, upgrade costs, the full unlock sequence at
x20, 10 unattended minutes of helpers, save/load and offline earnings) and the v2 ones
(compost bin, storage and Take, info cards, gathering, restoration stages with a save in the
middle, animals and happiness, vehicle orders, the v1 save migration). It uses a separate
`test_save.json` and exits with code 0 when everything passes.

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

## Regenerating content

`tools/gen_project.py` wrote the `.tres` files, the small asset scenes and `main.tscn` from
tables at the top of the script; `tools/gen_audio.py` wrote the sounds. They are kept for
reference. Re-running `gen_project.py` overwrites hand edits to those files.

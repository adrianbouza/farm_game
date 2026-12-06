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
| Tap the Farm Journal note (top centre) | Camera pans to the current goal and an arrow leads there. The note folds into a notebook badge after 5 s; tap the badge to unfold it |
| Barn badge (top right) | Pause menu: Resume, Settings, Change outfit, Save and return to home screen |
| Toolbar (bottom right; bottom centre in portrait) | Hammer = Upgrades, truck = Orders (active orders and timers), crate = Storage Shed contents (read-only) |
| F1 (three-finger tap on touch) | Debug overlay: money, hearts, time x1/x5/x20, unlock next/all, finish a restoration stage, fill storage, save now, FPS, navmesh |

**God mode (test)** in Settings (debug builds only) lets you unlock everything without
grinding: money and hearts stay full, unlock pads and restoration sites supply the
materials you don't have while you stand on them, and upgrades need no materials. Turning it
off gives back your real money and hearts; anything you unlocked stays unlocked.

There is no action button. Unlock pads start draining money after you stand still on them
for 0.3 s; walking across one spends nothing, and partial payments are kept.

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
  real phone). Layout was checked in screenshots at 16:9, 21:9 and 9:16 on desktop only.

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
audio/           generated .wav files (Music and SFX buses)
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

Use the debug overlay at x20 to feel the pacing quickly.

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
- `user://slots/slot_N.json` (N = 1..5, version 3): everything v2 saved (money, unlocked,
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
farming, v2 save into slot 1, world cards from data, appearance and outfits). With `--test`
all files go to `user://test/`, never the real saves; it exits with code 0 when everything
passes.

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

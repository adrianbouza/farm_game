#!/usr/bin/env python3
"""Generates the data .tres files, the small asset scenes and the world files
(worlds/green_valley/map.tscn, world.tres, showcase.tscn).

This is how the project content was first produced. The generated files are
ordinary Godot resources and can be edited by hand or in the editor afterwards;
re-running this script OVERWRITES them, so either keep editing here or stop
using the script once you start tuning in the editor.

    python3 tools/gen_project.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pacing_plan  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def write(rel, text):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def exists(rel):
    return os.path.exists(os.path.join(ROOT, rel))


def camel(s):
    return "".join(w.capitalize() for w in s.split("_"))


def num(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    s = ("%.4f" % v).rstrip("0").rstrip(".")
    return s if s not in ("", "-0") else "0"


def xform(x, z, yaw=0.0, scale=1.0, y=0.0):
    c = math.cos(math.radians(yaw)) * scale
    s = math.sin(math.radians(yaw)) * scale
    vals = [c, 0, s, 0, scale, 0, -s, 0, c, x, y, z]
    return "Transform3D(%s)" % ", ".join(num(float(v)) for v in vals)


# ============================================================ data tables
# id, name, stack height, base price
ITEMS = [  # sale price: play-test 3 raised every price from $5 up by 20% (longer walks, slower till)
    ("carrot", "Carrot", 0.2, 2),
    ("corn", "Corn", 0.18, 3),
    ("tomato", "Tomato", 0.3, 6),
    ("potato", "Potato", 0.36, 11),
    ("kale", "Kale", 0.26, 14),
    ("flour", "Flour", 0.2, 12),
    ("sauce", "Tomato Sauce", 0.28, 24),
    ("bread", "Carrot Bread", 0.24, 36),
    ("empanada", "Empanada", 0.14, 54),
    ("caldo", "Caldo", 0.21, 66),
    # ---- v2 (appended, so v1 files keep their names)
    ("log", "Log", 0.22, 2), ("plank", "Plank", 0.15, 4), ("stone", "Stone", 0.26, 2), ("brick", "Brick", 0.24, 6),
    ("water", "Water", 0.34, 0), ("hay", "Hay Bale", 0.31, 10), ("scraps", "Scraps", 0.24, 0),
    ("egg", "Egg", 0.25, 7), ("milk", "Milk", 0.44, 14), ("truffle", "Truffle", 0.24, 48), ("wool", "Wool", 0.3, 18),
    ("cheese", "Cheese", 0.19, 48), ("cake", "Cake", 0.3, 96), ("cloth", "Cloth", 0.27, 72),
    # ---- play-test 4: seed (the price is what the Seed Hut asks). Play-test 19: a bag
    # sows a whole block of four cells, at four times what a one-cell packet cost.
    # (play-test 22: a sack, 0.34 m in a stack; it was a flat packet, 0.07 m)
    ("seed_carrot", "Carrot Seeds", 0.34, 8), ("seed_corn", "Corn Seeds", 0.34, 12), ("seed_tomato", "Tomato Seeds", 0.34, 20),
    ("seed_potato", "Seed Potatoes", 0.34, 36), ("seed_kale", "Kale Seeds", 0.34, 48),
    # ---- play-test 5: cut in the tall grass; a Compost Bin makes scraps of it, the Hay Baler hay
    ("cut_grass", "Cut Grass", 0.14, 0),
]
# id -> (category, sellable, description)
ITEM_META = {
    "seed_carrot": ("seed", False, "A bag of carrot seeds. Stand in a composted block: one bag sows its four cells."),
    "seed_corn": ("seed", False, "A bag of corn seeds. Stand in a composted block: one bag sows its four cells."),
    "seed_tomato": ("seed", False, "A bag of tomato seeds. Stand in a composted block: one bag sows its four cells."),
    "seed_potato": ("seed", False, "A bag of seed potatoes. Stand in a composted block: one bag sows its four cells."),
    "seed_kale": ("seed", False, "A bag of kale seeds. Stand in a composted block: one bag sows its four cells."),
    "carrot": ("crop", True, "The first crop of the farm. Sells cheap, grows fast."),
    "cut_grass": ("material", False, "Cut in the tall grass. A Compost Bin turns it into scraps, the Hay Baler presses it into hay. It cannot be sold."),
    "corn": ("crop", True, "Golden grain. Mill it into flour or feed it to the chickens."),
    "tomato": ("crop", True, "Juicy and red. The Sauce Kitchen loves them."),
    "potato": ("crop", True, "Slow to grow and valuable. They go into empanadas."),
    "kale": ("crop", True, "The best-selling raw crop. Boiled into caldo."),
    "flour": ("processed", True, "Ground corn. Sold as it is or baked."),
    "sauce": ("processed", True, "Three tomatoes in a jar."),
    "bread": ("processed", True, "Carrot bread, fresh from the Bakery."),
    "empanada": ("processed", True, "A potato empanada in its golden crust. Customers queue for it."),
    "caldo": ("processed", True, "Kale and potato broth, hot from the pot."),
    "log": ("material", True, "Chopped in the Woodlot. Saw it into planks."),
    "plank": ("material", True, "Building material for coops, barns and repairs."),
    "stone": ("material", True, "Mined in the Quarry. Used for foundations and bricks."),
    "brick": ("material", True, "Fired in the Kiln from stone and a log."),
    "water": ("material", False, "Drawn from the Well. Animals need it. It cannot be sold."),
    "hay": ("processed", True, "Three cut grass pressed into a bale. Cows and sheep eat it."),
    "scraps": ("material", False, "Made by Compost Bins from cut grass and anything else dumped in them. Compost for the fields and pig feed. It cannot be sold."),
    "egg": ("animal", True, "Laid by happy chickens."),
    "milk": ("animal", True, "Fresh from the cow."),
    "truffle": ("animal", True, "Sniffed out by pigs. Very valuable."),
    "wool": ("animal", True, "Sheared from the sheep of the meadow."),
    "cheese": ("processed", True, "Two milk turned into a wheel of cheese."),
    "cake": ("processed", True, "Flour, an egg and milk. The best thing the Bakery makes."),
    "cloth": ("processed", True, "Three wool woven on the Loom."),
}
CROP_TEXT = {
    "carrot": "Carrots regrow quickly. Walk over ripe plants to harvest them.",
    "corn": "Corn feeds the Stone Mill and the chickens.",
    "tomato": "Tomatoes take a little longer and sell for more.",
    "potato": "Potatoes are slow to grow and worth the wait.",
    "kale": "Kale is the most valuable crop.",
}
# id, grow time, start tiles, max tiles, first extra tile cost, milestone tiles {tile number: {item: count}}
TILE_GROWTH = 1.22
# Play-test 3: a farm starts with $0; the first extra carrot tile is free, so the
# first goal ("Buy a carrot tile") can be met before the first sale.
FREE_TILES = {"carrot": 1}
# Play-test 3: crops whose seedling has its own look (the others share crop_sprout).
SPROUT_MODELS = {"tomato": "crop_sprout_tomato", "kale": "crop_sprout_kale"}
# v5 (2.2): small, slower fields. More output comes from upgrades and new crops.
# Play-test 6: about 40% faster (carrot 12 -> 7 s ...): with the seed cycle of
# play-test 4 (dig, compost, buy seeds, plant) the mid-game ran twice as slow.
CROPS = [
    ("carrot", 7.0, 3, 9, 15, {6: {"carrot": 4}, 9: {"carrot": 8}}),
    ("corn", 9.0, 3, 9, 40, {6: {"carrot": 6}, 9: {"flour": 6}}),
    ("tomato", 11.0, 2, 6, 150, {4: {"flour": 6}, 6: {"flour": 10}}),
    ("potato", 15.0, 2, 4, 500, {4: {"sauce": 6}}),
    ("kale", 12.0, 2, 6, 1500, {4: {"bread": 6}, 6: {"bread": 10}}),
]
# id, inputs, output, cycle time, input cap, output cap
RECIPES = [
    ("flour", {"corn": 2}, "flour", 3.0, 8, 12),
    ("sauce", {"tomato": 3}, "sauce", 4.0, 9, 12),
    ("bread", {"flour": 1, "carrot": 1}, "bread", 5.0, 8, 12),
    ("empanada", {"potato": 1, "flour": 1}, "empanada", 6.0, 8, 12),
    ("caldo", {"kale": 3}, "caldo", 5.0, 9, 12),
    # ---- v2
    ("plank", {"log": 1}, "plank", 3.0, 12, 16),
    ("brick", {"stone": 2, "log": 1}, "brick", 5.0, 12, 15),
    ("water", {}, "water", 1.5, 8, 20),
    ("hay", {"cut_grass": 3}, "hay", 4.0, 12, 12),
    ("cheese", {"milk": 2}, "cheese", 6.0, 8, 12),
    ("cake", {"flour": 1, "egg": 1, "milk": 1}, "cake", 7.0, 8, 12),
    ("cloth", {"wool": 3}, "cloth", 6.0, 9, 12),
]
RECIPE_COUNT = {"plank": 2, "brick": 3}
# Play-test 4: workshops start slower (cycle times x1.75) and every workshop has
# its own speed upgrade, sold on a pad at its door (+25% speed a level: level 3
# is the old speed, level 5 is faster than it ever was).
RECIPE_SLOW = 1.75
WORKSHOP_SPEED = [  # building id, node name, display name, first three level costs
    ("stone_mill", "StoneMill", "Stone Mill", [80, 200, 450]), ("sauce_kitchen", "SauceKitchen", "Sauce Kitchen", [250, 600, 1300]),
    ("bakery", "Bakery", "Bakery", [900, 2000, 4500]), ("caldo_pot", "CaldoPot", "Caldo Pot", [5000, 11000, 24000]),
    ("sawmill", "Sawmill", "Sawmill", [300, 700, 1500]), ("kiln", "Kiln", "Brick Kiln", [500, 1100, 2400]),
    ("well", "Well", "Well", [400, 900, 2000]), ("hay_baler", "HayBaler", "Hay Baler", [500, 1100, 2400]),
    ("dairy", "Dairy", "Dairy", [800, 1800, 4000]),
    ("loom", "Loom", "Loom", [1200, 2600, 5600]),
]
RECIPE_TEXT = {
    "flour": "Grinds corn into flour.", "sauce": "Cooks tomatoes into sauce.", "bread": "Bakes carrot bread.",
    "empanada": "Bakes potato empanadas.", "caldo": "Boils kale into caldo.", "plank": "Saws every log into two planks.",
    "brick": "Fires stone into bricks, burning one log per batch.", "water": "Stand on its pad to draw water, a bucket at a time.",
    "hay": "Presses cut grass into hay bales for cows and sheep.",
    "cheese": "Turns milk into cheese.", "cake": "Bakes a cake from flour, an egg and milk.",
    "cloth": "Weaves wool into cloth.",
}
# id, tab, name, icon model, max level, base cost, growth, stat, effect, extra effects, text, first three level costs
# v4: the first three levels of an upgrade are cheap (a purchase every 15-30 s);
# from the fourth level on the cost grows from the third one at the v1 rate.
# An empty list keeps the v1 formula (base x growth ^ level).
UPGRADES = [
    ("bigger_basket", "Player", "Bigger Basket", "up_basket", 17, 50, 1.55, "player_capacity", 2.0, {}, "Capacity {from} to {to}", [8, 20, 45]),
    ("running_shoes", "Player", "Running Shoes", "up_shoes", 10, 80, 1.6, "player_speed", 0.25, {}, "Speed {from} to {to} m/s", [12, 30, 70]),
    ("quick_hands", "Player", "Quick Hands", "up_hands", 10, 120, 1.6, "pickup_interval", -0.01, {}, "Pick-up every {from} to {to} s", [15, 40, 90]),
    # Play-test 3: the Workers Hut has room for 3 workers; every level adds 3 more.
    ("bigger_hut", "Helpers", "Bigger Hut", "up_hut", 7, 300, 2.7, "worker_slots", 3.0, {}, "Workers {from} to {to}", [60, 120, 300]),
    ("team_spirit", "Helpers", "Team Spirit", "up_coffee", 5, 1000, 1.8, "helper_speed_mult", 0.05, {}, "Helper speed {from%} to {to%}", [150, 300, 600]),
    # Play-test 19: the Seed Hut's own stages (mended, rebuilt in stone, fine), paid on
    # the pad by its door. Each lets what is sold inside go three levels further.
    ("seed_hut_build", "Fields", "Warehouse", "pad_seed_shed", 3, 0, 1.0, "seed_hut_cap", 3.0, {}, "Its upgrades go up to level {from} to {to}", [90, 500, 3000]),
    ("fertiliser", "Fields", "Fertiliser", "up_fertiliser", 10, 150, 1.65, "grow_time_mult", -0.05, {}, "Grow time {from%} to {to%}", [25, 60, 120]),
    ("wide_shelves", "Farm Stand", "Wide Shelves", "shelf", 6, 300, 1.8, "shelf_capacity", 6.0, {}, "Shelf capacity {from} to {to}", [30, 70, 150]),
    ("stand_level", "Farm Stand", "Stand Level", "up_sign", 8, 500, 1.7, "stand_level", 1.0, {"spawn_interval": -0.3, "max_customers": 1.0},
     "Stand level {from} to {to}", [10, 25, 90]),
    ("premium_labels", "Farm Stand", "Premium Labels", "up_labels", 10, 1000, 1.75, "price_mult", 0.1, {}, "Sale prices {from%} to {to%}", [60, 140, 320]),
    ("piggy_bank", "Farm Stand", "Piggy Bank", "up_piggy", 5, 400, 2.2, "piggy_level", 1.0, {}, "Cash flies to you from further away, level {from} to {to}", [20, 60, 200]),
    ("night_shift", "Farm", "Night Shift", "up_night", 6, 2000, 1.9, "offline_cap_hours", 1.0, {}, "Offline cap {from} to {to} h", [300, 700, 1500]),
    # Play-test 22: the farm's fences are stakes and wire and its gates old bed
    # frames; this puts up the rail fences and wooden gates they were.
    ("wood_fences", "Farm", "Wooden Fences", "up_fence", 1, 3000, 1.0, "wood_fences", 1.0, {}, "Rail fences and wooden gates", []),
    # ---- v2
    ("wide_scythe", "Player", "Wide Scythe", "up_scythe", 6, 2000, 1.8, "scythe_level", 1.0, {}, "Harvest in a circle, level {from} to {to}", [250, 600, 1400]),
    ("sharp_tools", "Player", "Sharp Tools", "up_tools", 5, 1500, 1.7, "gather_speed_mult", 0.15, {}, "Chop and mine speed {from%} to {to%}", [200, 450, 1000]),
    # Play-test 4: vehicles are parked at the Farmhouse (taken and left there).
    ("wheelbarrow", "Player", "Wheelbarrow", "wheelbarrow", 1, 20000, 1.0, "wheelbarrow", 1.0, {}, "Carry 40 more items while pushing it", []),
    ("bicycle", "Player", "Bicycle", "bicycle", 1, 12000, 1.0, "bicycle", 1.0, {}, "Ride fast, hop wooden fences, a basket for 12", []),
    ("golden_crops", "Fields", "Golden Crops", "up_golden", 6, 5000, 1.9, "golden_chance", 0.005, {}, "Golden crop chance {from%1} to {to%1}", [800, 1800, 4000]),
    ("big_troughs", "Animals", "Big Troughs", "trough_feed", 4, 3000, 1.8, "trough_capacity", 10.0, {}, "Trough capacity {from} to {to}", [600, 1300, 2800]),
    ("water_pump", "Animals", "Water Pump", "up_pump", 1, 15000, 1.0, "water_pump", 1.0, {}, "Water troughs fill themselves", []),
    ("better_deals", "Orders", "Better Deals", "up_deals", 8, 4000, 1.8, "order_reward_mult", 0.1, {}, "Order bonus {from%} to {to%}", [700, 1600, 3500]),
    # ---- play-test 4: the Seed Shed's own upgrades
    ("hardy_seeds", "Fields", "Hardy Seeds", "up_fertiliser", 3, 400, 3.0, "hardy_seeds", 1.0, {}, "Harvests per planting {from} to {to}", [120, 900, 5000]),
    ("seed_deals", "Fields", "Seed Deals", "up_deals", 5, 200, 2.2, "seed_price_mult", -0.1, {}, "Seed prices {from%} to {to%}", [60, 200, 700]),
    # ---- play-test 5: every hórreo holds more (tap a hórreo)
    ("horreo_capacity", "Storage", "Bigger Hórreos", "horreo", 6, 1500, 1.9, "horreo_capacity", 20.0, {}, "Hórreo capacity {from} to {to}", [400, 900, 2000]),
    # ---- play-test 6: the Bakery's recipes are learned at the Bakery (one level each)
    ("empanada_recipe", "Bakery", "Empanada Recipe", "empanada", 1, 500, 1.0, "empanada_recipe", 1.0, {}, "Bake empanadas", []),
    ("cake_recipe", "Bakery", "Cake Recipe", "cake", 1, 10000, 1.0, "cake_recipe", 1.0, {}, "Bake cakes", []),
]
for (_bid, _node, _title, _costs) in WORKSHOP_SPEED:
    UPGRADES.append((_bid + "_speed", _title, "Faster " + _title, "up_tools", 5, _costs[2] * 2, 2.0,
                     "mill_speed_mult" if _bid == "stone_mill" else _bid + "_speed_mult", 0.25, {}, "Work speed {from%} to {to%}", _costs))
# What customers carry (v4, Section 6): id, name, items (min, max), product types (min, max), stand level, share at level 8, prop model, pile
CARRIERS = [
    ("hands", "Hands", (1, 2), (1, 1), 0, 10, "", False),
    ("basket", "Wicker basket", (3, 5), (1, 2), 2, 20, "carrier_basket", False),
    ("trolley", "Shopping trolley", (6, 10), (2, 3), 4, 30, "carrier_trolley", True),
    ("cart", "Wooden hand cart", (12, 18), (2, 4), 6, 25, "carrier_cart", True),
    ("bike", "Cargo bike", (20, 30), (3, 4), 8, 15, "carrier_bike", True),
]
# v3 upgrade ids that became another upgrade (levels carry over on migration).
# Play-test 19: a building's own stages (the pad outside it pays them; BuildingLook
# shows them), and the stat that caps what is sold inside it until the next stage.
BUILDING_UPGRADES = ["bigger_hut", "seed_hut_build"]
UPGRADE_CAPS = {"fertiliser": "seed_hut_cap", "hardy_seeds": "seed_hut_cap", "seed_deals": "seed_hut_cap", "golden_crops": "seed_hut_cap"}
# Upgrades the price plan leaves alone (priced by hand, bought when the player likes).
UNPLANNED_UPGRADES = ["seed_hut_build", "wood_fences"]
RENAMED_UPGRADES = {"bigger_sign": "stand_level", "coffee_machine": "team_spirit"}
UPGRADE_MATS = {"wheelbarrow": {"plank": 30}, "bicycle": {"plank": 10, "brick": 10}, "water_pump": {"brick": 20}, "wood_fences": {"plank": 40}}
# Play-test 12: a building's upgrades rebuild it bit by bit, so each level asks
# for materials as well as money: a few logs or stones for the first levels,
# then planks, then bricks (one entry per level; the last one repeats).
WOOD_TO_BRICK = [{"log": 3}, {"log": 4, "stone": 4}, {"plank": 8}, {"plank": 10, "brick": 6}, {"brick": 15}]
UPGRADE_MAT_LEVELS = {
    # (play-test 20: wood and stone at every level of a building's own stages)
    "bigger_hut": [{"log": 4, "stone": 4}, {"log": 6, "stone": 6}, {"plank": 10, "stone": 8}, {"plank": 14, "brick": 6}, {"plank": 8, "brick": 15},
                   {"plank": 10, "brick": 20}, {"plank": 12, "brick": 25}],
    "horreo_capacity": [{"log": 6, "stone": 4}, {"log": 4, "stone": 8}, {"plank": 10, "stone": 6}, {"plank": 14, "stone": 10}, {"plank": 8, "brick": 12},
                        {"plank": 10, "brick": 18}],
    "seed_hut_build": [{"log": 5, "stone": 4}, {"log": 6, "stone": 8}, {"plank": 12, "brick": 8}],
}
for (_bid, _node, _title, _costs) in WORKSHOP_SPEED:
    UPGRADE_MAT_LEVELS[_bid + "_speed"] = WOOD_TO_BRICK
# Play-test 13: every upgrade sold at a building rebuilds it, so each takes
# materials too (the Farm Stand grows by its stages, the Farmhouse by its
# restoration: their upgrades stay money only).
PLANK_TO_BRICK = [{"log": 6, "stone": 4}, {"plank": 8}, {"plank": 10, "brick": 6}, {"brick": 15}]
for _uid in ("fertiliser", "hardy_seeds", "seed_deals", "team_spirit"):
    UPGRADE_MAT_LEVELS[_uid] = WOOD_TO_BRICK
for _uid in ("golden_crops", "better_deals"):
    UPGRADE_MAT_LEVELS[_uid] = PLANK_TO_BRICK
UPGRADE_MAT_LEVELS["big_troughs"] = [{"plank": 8}, {"plank": 12, "brick": 6}, {"brick": 15}]
UPGRADE_MATS.update({"empanada_recipe": {"plank": 6}, "cake_recipe": {"brick": 12, "plank": 10}})
# Which upgrades rebuild which building (BuildingLook): node name -> ids.
LOOK_UPGRADES = {
    # (play-test 19: a hut's look follows its own stages, no longer what is sold inside)
    "SeedHut": ["seed_hut_build"],
    "HelperHut": ["bigger_hut"],
    "StoneMill": ["stone_mill_speed"],
}
UPGRADE_TEXT = {
    "bigger_basket": "Carry a taller stack.", "running_shoes": "Walk faster.", "quick_hands": "Pick up and drop items faster.",
    "bigger_hut": "Beds for three more workers in the Workers Hut. The hut is rebuilt bigger as it grows.",
    "seed_hut_build": "Rebuilds the Warehouse: first a patched roof, then stone walls and a new roof, then a roof of tiles, flowers and a pennant. Each stage lets its seed upgrades go three levels further.",
    "wood_fences": "Takes down the stakes and wire round the farm and puts up rail fences, and hangs wooden gates where the old bed frames were. For the look of it only.",
    "team_spirit": "A happy team works faster.", "fertiliser": "Crops regrow sooner.",
    "wide_shelves": "Shelves hold more stock.",
    "stand_level": "More customers, more often. Higher levels bring customers with baskets, trolleys, hand carts and cargo bikes.",
    "premium_labels": "Everything sells for more.", "piggy_bank": "Cash on the pad flies to you from further and further away.",
    "night_shift": "Earn for longer while away, and keep more: up to $4K at the top level.",
    "wide_scythe": "Harvest every ripe plant around you at once.", "sharp_tools": "Trees and rocks give up their items faster.",
    "wheelbarrow": "A wheelbarrow for much bigger loads. Take it and leave it at the Farmhouse.",
    "bicycle": "A farm bicycle: fast, hops over wooden fences and carries a basket. Take it and leave it at the Farmhouse.", "golden_crops": "Now and then a crop grows golden, worth ten times as much.",
    "big_troughs": "Feed and water troughs hold more.", "water_pump": "Pipes water straight to every pen.",
    "better_deals": "Vehicle orders pay a bigger bonus.",
    "hardy_seeds": "Every planting gives one more harvest before the cell needs digging again.",
    "seed_deals": "The Warehouse sells its seed cheaper.",
    "horreo_capacity": "Longer granaries: every hórreo holds 20 more.",
    "empanada_recipe": "A potato and a sack of flour make an empanada. Customers queue for it.",
    "cake_recipe": "Flour, an egg and milk make a cake. Needs the Chicken Coop and the Cow Barn.",
}
# Play-test 6: more unlocks an upgrade waits for, besides UPGRADE_REQUIRES.
UPGRADE_ALSO_REQUIRES = {"cake_recipe": ["chicken_pen", "cow_pen"]}
for (_bid, _node, _title, _costs) in WORKSHOP_SPEED:
    UPGRADE_TEXT[_bid + "_speed"] = "Oil the machines and train the hands: the %s works faster." % _title

# ============================================================ map layout (play-test 3: one big farmland)
# North is -Z. From the road (south edge) northwards:
#   south row     Farmhouse, the market hall (Farm Stand, the hub), Loading Bay, Workers Hut, the hórreos
#   lane L1
#   farmland      one fenced block of five plots side by side: Potato, Corn, Carrot, Tomato,
#                 Kale. The Carrot plot (open from the start) is in the middle, straight north
#                 of the hall's till; the farm grows outwards from it (Corn, Tomato, Potato,
#                 Kale). The Barnyard lies to the west, the Seed Shed and the path to the
#                 footbridge to the east.
#   lane L3
#   workshop row  Bakery, Stone Mill, the Cruceiro, Sauce Kitchen, Caldo Pot, each behind its plot
#                 (the input trays face the farmland, the products come out at the back)
#   lane L4
#   north row     Woodlot + Sawmill | Quarry + Brick Kiln, Train Station, then the railway
# The river runs north to south along the east side; the Sheep Meadow and the
# Loom are on its east bank, the harbour yard at its mouth.
WEST, EAST, NORTH = -42.0, 40.5, -28.0
# Play-test 5: the road lies 3 m further south and the property walls stand 1 m
# back from it, so neither the market hall nor a wall crowds the road.
ROAD_N, ROAD_S = 22.0, 27.0    # the road's north and south edge
SOUTH = ROAD_N - 1.0           # the farm's south wall
HARBOUR_N = ROAD_S + 1.0       # the harbour yard's north wall
# Play-test 5: the Train Station has its own yard east of the Quarry, behind a
# fence, with an access road up from lane L4.
STATION_FENCE_X = 25.0
STATION_X = 35.5               # the Train Station (its restoration site)
STATION_ROAD_X = 31.1
SX = 3.0                       # x of the market hall and of the farmland's middle plot
PLOT_PITCH = 5.4
# Plot centres by crop (carrot, corn, tomato, potato, kale). The carrot plot is
# the middle one: the first minutes are a loop between it, its shelf and the till, so
# it sits right above the till (a west-to-east row put it 17 m away, and the pacing bot
# spent its first minutes walking).
PLOT_X = [SX + k * PLOT_PITCH for k in (0, -1, 1, -2, 2)]
BED = 4.2                      # every plot is a 4.2 m square bed; the tiles start 0.6 m in from its south edge
BED_S, BED_N = 1.3, -2.9       # south (hall) and north (workshop) edge of the beds
# Play-test 11: 0.6 m wider each side, so the strips beside the blocks hold a
# bin, its pad and its scraps with a walkway past them.
FARMLAND = (-12.3, -4.1, 30.6, 8.5)   # the fenced block (x, z, w, d): a farm track around and between the beds
FL_X0, FL_Z0 = FARMLAND[0], FARMLAND[1]
FL_X1, FL_Z1 = FL_X0 + FARMLAND[2], FL_Z0 + FARMLAND[3]
L1 = (FL_Z1, 6.4)              # east-west lanes (z from, to): farmland | hall
L3 = (-6.4, FL_Z0)             #   workshop row | farmland
L4 = (-19.5, -15.5)            #   north row | workshop row and Barnyard
NORTH_ROW = L4[0]              # fence between the open farm and the Woodlot / Quarry
LANE_A = (-14.0, FL_X0)        # north-south lane between the Barnyard and the farmland (x from, to)
LANE_E = (FL_X1, 20.2)         # north-south lane east of the farmland
BARNYARD_N = L4[1]
WORKSHOP_Z = -9.6              # the workshops' centre line (the Bakery, with two columns of trays, 2 m further back)
OLD_BARN = (-28.0, BARNYARD_N + 1.9)   # (v5) its back wall closed the Barnyard's north fence
# Play-test 4: the restored Old Barn is a barn the farmer walks into (red
# boards then; concrete blocks since play-test 22), along
# the Barnyard's north fence. Inside: a stall for each animal along the back wall
# (troughs and product), the hay loft, a compost bin and the Animals upgrade pad
# by the east door. Its wide south doors open onto the yard where every animal
# roams together.
BARN = (-31.5, -11.5, 0)
BARN_SIZE = (18.0, 7.0)
BARN_YARD = (-40.5, -7.6, 18.0, 5.8)          # x, z, w, d (the barn's south wall is its north side)
BARN_STALL_Z = BARN[1] - BARN_SIZE[1] / 2 + 1.7
BARN_STALL = (4.6, 3.4)
# Play-test 7: what the animals make stays in their stalls; their troughs stand
# outside, along the barn's south wall in the yard (clear of its big doors),
# filled from the yard. Pen name -> the middle of its feed and water troughs.
TROUGH_Z = BARN[1] + BARN_SIZE[1] / 2 + 0.85
STALL_TROUGHS = {"ChickenPen": (-38.0, TROUGH_Z), "CowPen": (-29.3, TROUGH_Z), "PigPen": (-25.1, TROUGH_Z)}


def plot_rect(k):
    """The fence (and veil) around plot k while it is locked: its bed and 0.2 m."""
    return (PLOT_X[k] - BED / 2 - 0.2, BED_N - 0.2, BED + 0.4, BED + 0.4)


ZONES = {  # name: (x, z, w, d)
    "home": (WEST, NORTH_ROW, EAST - WEST, SOUTH - NORTH_ROW),
    "woodlot": (WEST, NORTH, LANE_A[0] - WEST, NORTH_ROW - NORTH),
    "barnyard": (WEST, BARNYARD_N, LANE_A[0] - WEST, L1[0] - BARNYARD_N),
    "quarry": (LANE_A[0], NORTH, STATION_FENCE_X - LANE_A[0], NORTH_ROW - NORTH),
    "station": (STATION_FENCE_X, NORTH, EAST - STATION_FENCE_X, NORTH_ROW - NORTH),
    "sheep_meadow": (47.5, -12.0, 19.0, 18.5),
    # Play-test 2: the harbour yard south of the road, at the river mouth.
    "harbour": (30.5, HARBOUR_N, 10.5, 14.0),
}
# Play-test 3: the plots' beds (drawn on the farmland's tracks).
BEDS = []   # play-test 4: set below, one per farm block (the look of a block not bought yet)
RIVERS = [(41, -110, 6, 260)]
STONE_BRIDGE = (44, ROAD_N + 2.5)
# Camera/veil rectangles of zones that differ from the painted ground (the meadow includes the river).
GATE_RECTS = {"sheep_meadow": (40.5, -12.0, 26.0, 18.5)}
# Camera rectangle of a zone when it is larger than its veil (lanes that open with it).
CAMERA_RECTS = {}
# The road runs far past anything the camera can show (see SpawnPlanner).
ROAD = (-130, ROAD_N, 280, ROAD_S - ROAD_N)
# (play-test 12: 2 m past the north wall, for the Train Station's platform; the
# wall, with its one gap behind the station, keeps the rest of that strip out)
WALK = (WEST - 0.5, NORTH - 2.5, 67.0 - (WEST - 0.5), HARBOUR_N + 13.5 - (NORTH - 2.5))   # down to the harbour yard (fences keep the rest out)
FARM_RECT = (WEST - 0.5, NORTH - 0.5, 67.0 - (WEST - 0.5), ROAD_S + 0.5 - (NORTH - 0.5))   # the farm without the harbour yard (scenery stays out)
HARBOUR_YARD = (30.5, HARBOUR_N, 10.5, 14.0)
HARBOUR_GAP_X = 34.0                                  # the opening in the south fence
# Play-test 5: the Stone Mill is a water mill on the river bank; its wheel turns
# in the river through a gap in the east wall.
MILL = (38.6, -7.6)
# The farmer cannot follow the road over the stone bridge (customers can).
PLAYER_WALLS = [(EAST, SOUTH - 0.5, 1.0, HARBOUR_N + 1.0 - (SOUTH - 0.5)),
                # Play-test 5: nobody ends up in the river (the bicycle hopped the
                # footbridge's rails): walls over the water, open at the footbridge.
                (RIVERS[0][0] + 0.3, -110.0, RIVERS[0][2] - 0.6, 110.0 - 2.0), (RIVERS[0][0] + 0.3, 2.2, RIVERS[0][2] - 0.6, 150.0)]
# Play-test 6: the Farmhouse grows into an L round its garden. It starts as a
# small stone cottage (the farmer's bedroom) in the plot's north-west corner;
# the Farmhouse Kitchen (the Sauce Kitchen's range) is built onto its south
# side, along the farm's west wall, and the Bakehouse (the Bakery's oven) onto
# its east side. Each is a walk-in InteriorBuilding (inner size), linked so
# their roofs fade together.
COTTAGE = (-36.6, 11.0)
COTTAGE_SIZE = (8.0, 6.0)
COTTAGE_DOOR_X = 2.2                   # its south door (into the Kitchen once that is built)
HOUSE_KITCHEN = (-36.6, 17.0)          # the L's leg (no north wall: the cottage's south wall)
HOUSE_KITCHEN_SIZE = (8.0, 5.4)
KITCHEN_DOOR_Z = -0.8                  # its east door, onto the garden (into the Caldo Room once that is built)
BAKEHOUSE = (-26.9, 11.0)              # the L's arm (no west wall: the cottage's east wall)
BAKEHOUSE_SIZE = (10.8, 6.0)
BAKEHOUSE_EAST_DOOR_Z = 0.5
BAKEHOUSE_DOOR_X = 4.4                 # its south (garden) and north (back) doors, house space
HOUSE_E = BAKEHOUSE[0] + BAKEHOUSE_SIZE[0] / 2 + 0.3     # outer face of the east wall
HOUSE_S = COTTAGE[1] + COTTAGE_SIZE[1] / 2 + 0.3         # ... and of the main range's south wall
FARMHOUSE = ((COTTAGE[0] - COTTAGE_SIZE[0] / 2 - 0.3 + HOUSE_E) / 2, COTTAGE[1])    # the middle of the main range
GARDEN_DOOR_X = BAKEHOUSE[0] + BAKEHOUSE_DOOR_X        # the Bakehouse's door onto the garden ...
BACK_DOOR_X = BAKEHOUSE[0] + BAKEHOUSE_DOOR_X          # ... and its back door, across lane L1 from the Barnyard's south gate
HOUSE_NORTH = COTTAGE[1] - COTTAGE_SIZE[1] / 2 - 0.3
# Play-test 7: the house is a square. The fourth room, the Caldo Room, fills the
# old garden (the corner of the L: no north or west wall of its own); its east
# door is the house's front door, onto the yard, with the porch round it. The
# cottage has no bed any more: the Loom stands in it, by the old hearth.
CALDO_ROOM = (BAKEHOUSE[0], HOUSE_KITCHEN[1])
CALDO_ROOM_SIZE = (BAKEHOUSE_SIZE[0], HOUSE_KITCHEN_SIZE[1])
CALDO_DOOR_Z = -1.4                      # its east door, house space
FRONT_DOOR_Z = CALDO_ROOM[1] + CALDO_DOOR_Z
# Play-test 16: the Farmhouse's restoration works, in the garden (the Caldo
# Room's ground, which waits for them) by the cottage's south-east corner.
FARMHOUSE_WORKS = (CALDO_ROOM[0] - 0.4, CALDO_ROOM[1] - 1.4, 0)
HALL_WEST = SX - 12.4         # the market hall's west wall (StageBuilding.HALL_W)
YARD_X = (HOUSE_E + HALL_WEST) / 2     # the middle of the yard between the two
# The vehicles' lean-to and the Well stand in that yard.
VEHICLE_DOCK = (YARD_X + 2.0, 18.2)      # play-test 7: clear of the porch
WELL = (YARD_X, 8.4)
# Play-test 5: the Workers Hut stands east of the farmland: beds inside.
# Play-test 6: it is built on a pad as a small stone cabin and rebuilt bigger
# as Bigger Hut levels up (InteriorBuilding.grow_*); its south wall stays put.
HUT_X = 27.6
HUT_SOUTH = -5.6               # its inner south face
HUT_SIZES = [(5.0, 4.4), (7.6, 5.2), (10.6, 6.0), (12.4, 6.6)]
HUT_LEVELS = [0, 1, 3, 5]      # the Bigger Hut level each size comes with
HUT_HEIGHTS = [2.3, 2.5, 2.7, 2.9]
HUT_NAMES = ["Cabin", "Cottage", "Stone House", "Bunkhouse"]
HUT = (HUT_X, HUT_SOUTH - HUT_SIZES[0][1] / 2, 0)
HUT_SIZE = HUT_SIZES[0]
# Play-test 6: the Seed Hut, where the west patch of tall grass was: three seed
# counters along its north wall and two along its west wall.
SEED_HUT = (-6.0, -10.8)
SEED_HUT_SIZE = (7.6, 5.4)
# (Play-test 22: the door is 1.4 m further west: the upgrades' pad by the east
# wall lay just inside it and the rebuilding pad just outside.)
SEED_HUT_DOOR_X = -0.2
# crop: (x, z, yaw) of its counter's mat, hut space (CROPS order)
# (Play-test 22: 1.63 m apart along the north wall, clear of the west wall's
# two: the mats, 1.6 m tiles, lay across each other.)
SEED_STALLS = [(-0.61, -1.15, 0), (1.02, -1.15, 0), (2.65, -1.15, 0), (-2.25, 0.15, 90), (-2.25, 1.85, 90)]
SEED_TILE_SCALE = 0.845      # SeedStall.TILE_SCALE: a seed's buy pad is as big as the mat it lies on
PATHS = [
    (WEST, L1[0], EAST - WEST, L1[1] - L1[0]),            # L1, along the hall's farm side
    # the yard around the market hall, from the Farmhouse down to the road (play-test 22: from
    # under the house's east wall: a strip of grass showed in its doorways and along its foot)
    (HOUSE_E - 0.32, L1[1], 17.4 - HOUSE_E + 0.32, ROAD_N - L1[1]),
    (16.0, 18.0, 15.5, ROAD_N - 18.0),                   # Loading Bay apron
    (LANE_A[0], NORTH_ROW, LANE_A[1] - LANE_A[0], L1[0] - NORTH_ROW),
    (LANE_E[0], NORTH_ROW, LANE_E[1] - LANE_E[0], L1[0] - NORTH_ROW),
    (WEST, L4[0], EAST - WEST, L4[1] - L4[0]),           # L4, behind the meadow
    (LANE_A[1], L3[0], LANE_E[0] - LANE_A[1], L3[1] - L3[0]),   # L3, between the farmland and the tall grass
    (BACK_DOOR_X - 1.2, L1[1], 2.4, HOUSE_NORTH - L1[1]),   # lane L1 to the Bakehouse's back door
    (LANE_E[1], -1.0, 47.0 - LANE_E[1], 2.2),            # to the footbridge ...
    (HUT_X - 1.1, HUT_SOUTH + 0.3, 2.2, -1.0 - HUT_SOUTH - 0.3),   # up to the Workers Hut's door
    (34.2, -12.6, 2.2, 11.6),                            # up to the water mill
    (STATION_ROAD_X - 1.2, -26.4, 2.4, NORTH_ROW + 26.4),   # the Train Station's access road, up from L4
    (47.0, -1.0, 8.0, 2.2),                              # ... and across it
    (HARBOUR_GAP_X - 1.4, ROAD_S, 2.8, 5.6),             # into the harbour yard
    (31.5, HARBOUR_N + 4.6, 9.0, 9.0),                   # the harbour quay
]
# Play-test 5: tall grass grows where the Stone Mill and the Sauce Kitchen
# stood (east of the Cruceiro). Walking into it cuts it. Play-test 6: the
# Seed Hut stands on the west patch.
GRASS_PATCHES = [(5.6, -13.6, 5.2, 6.4)]     # x, z, w, d
GRASS_PITCH = 1.05
GRASS_POINTS = []
for (_gx, _gz, _gw, _gd) in GRASS_PATCHES:
    _nx, _nz = int(_gw / GRASS_PITCH) + 1, int(_gd / GRASS_PITCH) + 1
    for _j in range(_nz):
        for _i in range(_nx):
            # every other row is shifted half a step, so the grass does not stand in ranks
            _ox = (GRASS_PITCH / 2 if _j % 2 and _i < _nx - 1 else 0.0)
            _pt = (round(_gx + (_gw - (_nx - 1) * GRASS_PITCH) / 2 + _i * GRASS_PITCH + _ox, 2),
                   round(_gz + (_gd - (_nz - 1) * GRASS_PITCH) / 2 + _j * GRASS_PITCH, 2))
            # (play-test 6: none in the patch's south-west corner, where its bin stood.
            # Play-test 22: nor beside the tomato harvester's hiring pad, which
            # stands in that corner with the Mower's: grass grew through it.)
            if not ((_pt[0] < _gx + 2.5 and _pt[1] > _gz + _gd - 3.6) or (_pt[0] < _gx + 3.4 and _pt[1] > _gz + _gd - 1.6)):
                GRASS_POINTS.append(_pt)
# (The two tufts that took are not planted again elsewhere. They stood for a
# while north of the patch, on the way to the Old Copse: the farmer cut both
# on every walk and carried two cut grass about for the rest of the day.)
GRASS_BIN = (5.9, -8.6)       # where the Mower starts (play-test 7: no bin here any more)
QUARRY_GATE_X = -5.0   # east of the Bakery's pads in lane L4
# name, zone display name, x, z, yaw, zone key
GATES = [
    ("GateWoodlot", "Woodlot", -22.5, NORTH_ROW, 0, "woodlot"),
    ("GateQuarry", "Quarry", QUARRY_GATE_X, NORTH_ROW, 0, "quarry"),
    ("GateBarnyard", "Barnyard", LANE_A[0], -0.5, 90, "barnyard"),
    # Play-test 5: a second gate, straight across the lane from the Farmhouse's kitchen door
    # (eggs and milk go from the Barn to the oven without walking round the Barnyard).
    ("GateBarnyardSouth", "Barnyard", BACK_DOOR_X, L1[0], 0, "barnyard"),
    ("GateSheepMeadow", "Sheep Meadow", EAST, 0.1, 90, "sheep_meadow"),
]
GAP = 1.75  # half width of a gate opening (the gate's posts stand on the fence's line at +-GAP)


def opening(centre, half=1.2):
    """A gap in a fence with no gate in it (a farm track goes through)."""
    return (centre, half)


# Play-test 10: every gap in the farmland's fence opens onto a track between
# two blocks, north and south, never onto a block (the blocks reach almost to
# the fence: a gap behind a block made the farmer walk over it to get out).
# The hall's west and east north doors face two of the south gaps; its middle
# door is half a block from the next ones, along the lane.
FARM_DOORS_X = [(a + b) / 2 for a, b in zip(sorted(PLOT_X), sorted(PLOT_X)[1:])]
FARM_BACK_X = FARM_DOORS_X
FARM_SIDE_GAP_Z = -2.3
# fences: (axis, fixed coordinate, from, to, [gate centres or opening(centre, half)])
# Play-test 4: the property's limits are Galician stone walls (the farm's edge,
# the harbour yard and the Sheep Meadow); the fences inside stay wooden.
STONE_FENCES = [
    # the edge of the farm (the east wall opens for the water mill and for the footbridge's gate)
    # Play-test 12: a gap behind the Train Station, its back door's way to the platform.
    ("z", WEST, NORTH, SOUTH, []), ("x", NORTH, WEST, EAST, [opening(STATION_X, 0.85)]), ("z", EAST, NORTH, SOUTH, [opening(MILL[1], 1.5), 0.1]),
    ("x", SOUTH, WEST, HALL_WEST - 1.4, []), ("x", SOUTH, 31.5, EAST, []),
    ("x", HARBOUR_N, WEST, 41.0, [HARBOUR_GAP_X]), ("x", HARBOUR_N, 41.0, 47.0, []),
    # the harbour yard (the river side is the quay: the ship's slots are on it)
    ("z", 30.5, HARBOUR_N, HARBOUR_N + 14.0, []), ("x", HARBOUR_N + 14.0, 30.5, 41.0, []), ("z", 41.0, HARBOUR_N, HARBOUR_N + 14.0, []),
    # the Sheep Meadow
    ("z", 47.5, -12.0, 6.5, [opening(0.1, GAP)]), ("x", -12.0, 47.5, 66.5, []), ("x", 6.5, 47.5, 66.5, []), ("z", 66.5, -12.0, 6.5, []),
]
# Play-test 21: the two ways into the Barn's yard have a door each (SwingDoor).
BARN_YARD_DOORS = [-37.4, -26.6]
WOOD_FENCES = [
    # the north row: Woodlot | Quarry | the Train Station's yard (play-test 5: its own, with an access road)
    ("x", NORTH_ROW, WEST, EAST, [-22.5, QUARRY_GATE_X, opening(STATION_ROAD_X, 1.4)]), ("z", LANE_A[0], NORTH, NORTH_ROW, []),
    ("z", STATION_FENCE_X, NORTH, NORTH_ROW, []),
    # the Barnyard (the Old Barn's back wall closes the north side between its corners)
    ("x", BARNYARD_N, WEST, LANE_A[0], []),
    # the Barn's yard (the barn's south wall closes its north side)
    ("z", BARN_YARD[0], BARN_YARD[1], BARN_YARD[1] + BARN_YARD[3], []), ("x", BARN_YARD[1] + BARN_YARD[3], BARN_YARD[0], BARN_YARD[0] + BARN_YARD[2], [opening(x) for x in BARN_YARD_DOORS]),
    ("z", BARN_YARD[0] + BARN_YARD[2], BARN_YARD[1], BARN_YARD[1] + BARN_YARD[3], []),
    ("z", LANE_A[0], BARNYARD_N, L1[0], [-0.5]), ("x", L1[0], WEST, LANE_A[0], [BACK_DOOR_X]),
    # Play-test 22: no fence round the farmland any more (it was one fenced
    # block with gaps to the hall, the tall grass and the side lanes: FARM_DOORS_X,
    # FARM_BACK_X, FARM_SIDE_GAP_Z): the crop fields lie open, walked onto from
    # any side.
    # the footbridge
    ("x", -1.65, EAST, 47.5, []), ("x", 1.85, EAST, 47.5, []),
]
FENCES = STONE_FENCES + WOOD_FENCES
BRIDGE_RAILS_Z = (-1.65, 1.85)


def plot_fence(k):
    x0, z0, w, d = plot_rect(k)
    return [("x", z0 + d, x0, x0 + w, [PLOT_X[k]]), ("z", x0, z0, z0 + d, []), ("z", x0 + w, z0, z0 + d, []), ("x", z0, x0, x0 + w, [])]


# Fences that are taken away when a gate opens (same format): the locked plot
# becomes open ground inside the farmland.
# Play-test 4: no crop zones any more (blocks and seeds replace them).
PLOT_FENCES = {}
# Play-test 4: the farmland is ten blocks of 3 x 3 cells (play-test 14: 2 x 2
# bigger ones, see Field.GRID), two rows of five. Any
# crop grows in any cell. Block1 (the middle of the south row, right above the
# till) is the farm's from the start; the others are bought on a pad in their
# middle, outwards from it.
BLOCK_X = sorted(PLOT_X)                  # five columns, west to east
BLOCK_ROW_Z = (2.4, -2.1)                 # south row, north row (centres): 1.5 m of track between
BLOCK_ORDER = [(2, 0), (2, 1), (1, 0), (3, 0), (1, 1), (3, 1), (0, 0), (4, 0), (0, 1), (4, 1)]
BLOCKS = [("Block%d" % (k + 1), BLOCK_X[c], BLOCK_ROW_Z[r]) for k, (c, r) in enumerate(BLOCK_ORDER)]
BLOCK_POS = {b[0]: b for b in BLOCKS}
# Play-test 8: every block grows one crop, set here (not by the first packet
# planted): a column of the farmland each, carrots in the middle, corn west
# of them, tomatoes east, potatoes and kale at the ends.
BLOCK_CROPS = {1: "carrot", 2: "carrot", 3: "corn", 5: "corn", 4: "tomato", 6: "tomato",
               7: "potato", 9: "potato", 8: "kale", 10: "kale"}
# Play-test 8: a new farm owns no block. It starts with exactly the price of
# the first one (play-test 14: its cells are wild ground).
BLOCK1_PRICE = 10
BEDS[:] = [(x - 1.7, z - 1.7, 3.4, 3.4) for (_n, x, z) in BLOCKS]
# Hand prices of the blocks the pacing plan does not place (the late ones).
# Review of December 2026: the last two blocks follow the eighth ($1,100 once
# solved) at $6,000 and $20,000; they were $60,000 and $120,000, list prices
# from before the main line was solved against the farm's income.
BLOCK_PRICES = [0, 30, 80, 300, 1200, 3000, 9000, 30000, 6000, 20000]
# The cells the farm starts with in Block1: [state, crop, harvests left] by cell
# (row by row from the north-west); state 4 = ripe, 2 = composted, 0 = wild ground.
# Play-test 8: no carrots at the start; the first block's cells wait for seed.
# Play-test 14: wild ground (the tutorial goes through the whole cycle: cut
# grass, compost it, dig, spread the scraps, plant); 2 x 2 big cells.
START_CELLS = [[0, "", 0]] * 4
# Play-test 22: the Bakery's oven against the Bakehouse's north wall (the oven
# is 2.3 m deep, its stones a little more, and its flue rises along the wall), and how far south of it the
# middle row of its trays and tables lies (where the oven stood).
BAKERY_Z = BAKEHOUSE[1] - BAKEHOUSE_SIZE[1] / 2 + 1.3
# The Loom likewise, against the old cottage's north wall (its warp beam is
# 0.73 m behind its middle).
LOOM_Z = COTTAGE[1] - COTTAGE_SIZE[1] / 2 + 0.8
LOOM_ROWS_Z = COTTAGE[1] - 0.6 - LOOM_Z
BAKERY_X = 0.3                 # in the Bakehouse's space (interior_building.gd: OVEN_FLUE)
BAKERY_ROWS_Z = BAKEHOUSE[1] - 0.1 - BAKERY_Z
# name, scene, x, z, yaw. Trays are on a building's local -X side and output
# pads on +X: yaw 90 puts the trays south (towards the farmland) and the outputs north.
BUILDINGS = [
    # Play-test 5: the water mill on the river bank (its wheel is on its east side).
    ("StoneMill", "stone_mill", MILL[0], MILL[1], 90),
    # Play-test 6: the Sauce Kitchen's range in the Farmhouse Kitchen and the
    # Bakery's oven in the Bakehouse (yaw 0: trays west, products east, by the
    # doors). Play-test 7: the range backs onto the Kitchen's north wall, west
    # of the cottage's door (RANGE_X in interior_building.gd: its chimney).
    ("SauceKitchen", "sauce_kitchen", HOUSE_KITCHEN[0] - 1.2, HOUSE_KITCHEN[1] - HOUSE_KITCHEN_SIZE[1] / 2 + 0.73, 0),
    # (play-test 22: the oven stands with its back to the Bakehouse's north wall;
    # it stood in the middle of the room. Its trays and tables keep their rows:
    # BAKERY_ROWS_Z.)
    # Then 0.7 m further west ("move the oven out of the middle of the door.
    # move it left"), and its tables 0.9 m: the bread table stood in front of
    # the back door (x 3.5 to 5.3 in the room). No further: a helper filling
    # the far trays stands 1.2 m west of them, by the cottage's wall.
    ("Bakery", "bakery", BAKEHOUSE[0] + BAKERY_X, BAKERY_Z, 0),
    ("CaldoPot", "caldo_pot", CALDO_ROOM[0] - 0.6, HOUSE_S + 1.0, 0),      # play-test 7: in the Caldo Room, against its north wall
    # The Well's bucket rack is on its south side (yaw -90), clear of the Farmhouse's east door.
    ("Sawmill", "sawmill", -19.0, -24.3, 0), ("Kiln", "kiln", 16.5, -24.0, 0), ("Well", "well", WELL[0], WELL[1], -90),
    # Play-test 7: out of the ways in: the Hay Baler against the Barnyard's east
    # fence (it stood before the barn's east door), the Dairy in the south-west
    # corner facing the yard (it stood across the path from the south gate).
    ("HayBaler", "hay_baler", -15.6, -10.8, -90), ("Dairy", "dairy", -38.0, 2.4, 180),
    # (play-test 7: in the old cottage; play-test 20: 0.4 m further west, so the
    # nook between the hearth and the east door holds the upgrades pad)
    # Play-test 22: its back to the cottage's north wall ("this cloth machine
    # should be against the wall"); the wool's tray and the cloth's pallet keep
    # their places in the room (LOOM_ROWS_Z).
    ("Loom", "loom", COTTAGE[0] - 1.2, LOOM_Z, 0),
]
BUILDING_POS = {b[0]: b for b in BUILDINGS}
# Play-test 3: a bigger market hall (24.8 x 12.1 m) with room between the
# displays. Three rows of six face the south door (customers browse on a row's
# south side, the farmer restocks from its north side). The north row, next to
# the farmland's doors, holds the crops and flour under their plots; carrots and
# flour flank the middle aisle, which runs from the middle north door (straight
# down from the carrot plot) to the south door, with the checkout at its north end.
# The middle row has the Bakery's goods on the west (the Bakery is west) and the
# Sauce Kitchen's and Caldo Pot's on the east. Displays are 3.4 m apart (1.5 m
# between their ends) and the aisles between the rows are 2.4 m wide.
STAND = (SX, 12.5)
# Play-test 5: the back wall is lined with wall units between the three farm
# doors (the bakery's bread and pastries on the west half, towards the
# Farmhouse kitchen; the dairy fridges on the east half): customers and the
# farmer both use their front. Two rows of floor displays stand south of them
# (customers browse on a row's south side, the farmer restocks from its north
# side): the crops and flour nearest the farm doors, preserves and cloth by
# the entrance.
WALL_Z = -5.5
WALL_X = (-10.85, -5.4, -2.75, 2.75, 5.4, 10.85)
ROWS_Z = (WALL_Z, 0.0, 3.4)
COLS_X = (-9.7, -6.3, -2.9, 2.9, 6.3, 9.7)
SHELVES = {}
WALL_SHELVES = ["bread", "empanada", "cake", "egg", "milk", "cheese"]
for _x, _item in zip(WALL_X, WALL_SHELVES):
    SHELVES[_item] = (_x, WALL_Z, 0)
for _items, _z in ((["potato", "corn", "flour", "carrot", "tomato", "kale"], ROWS_Z[1]),
                   (["sauce", "caldo", "truffle", "wool", "cloth"], ROWS_Z[2])):
    for _x, _item in zip(COLS_X, _items):
        SHELVES[_item] = (_x, _z, 0)
ROW_Z = ROWS_Z[1]
SHELF_ORDER = list(SHELVES)
STALL_ITEMS = ["egg", "milk", "truffle", "wool", "cheese", "cake", "cloth"]
# The till is pulled 1.2 m north of the middle row, towards the farm doors: the
# farmer serves there until a Cashier is hired. The queue runs south down the aisle.
CHECKOUT = (0, ROWS_Z[1] - 1.2)
CASH_PAD = (0, CHECKOUT[1] - 2.75)     # the cash table, just behind the counter
# Far ends of the road; SpawnPlanner picks the points customers really use.
ROAD_ENDS = [(-125, ROAD_N + 1.2), (145, ROAD_N + 1.2)]
# In the hall, in the aisle between the north and middle rows: near the till but
# out of the cash table's reach (standing on it would pick the cash up at once).
PLAYER_START = (SX - 4.6, STAND[1] - 1.7)
# Ground the decoration keeps clear (x, z, w, d).
RESERVED = {
    "FarmhouseDoor": (HOUSE_E + 0.15, FRONT_DOOR_Z - 1.25, 2.1, 2.5),       # play-test 7: the Caldo Room's east door
    "FarmhouseEastDoor": (HOUSE_E + 0.15, BAKEHOUSE[1] + BAKEHOUSE_EAST_DOOR_Z - 1.25, 2.1, 2.5),
    "HutDoor": (HUT_X - 1.25, HUT_SOUTH + 0.45, 2.5, 2.4),
    "SeedHutDoor": (SEED_HUT[0] + SEED_HUT_DOOR_X - 1.25, SEED_HUT[1] + SEED_HUT_SIZE[1] / 2 + 0.45, 2.5, 2.0),
    "BarnDoor": (BARN[0] + BARN_SIZE[0] / 2 + 0.5, BARN[1] + 0.5 - 1.0, 2.4, 2.0),   # outside the east door
    "LoadingBaySpot": (31.0, 18.0, 2.5, 2.5),
}
# Play-test 3: the hórreos (Galician granaries) replace the Storage Shed and the
# Warehouse. Play-test 4: they stand like the other buildings (long side north to
# south) east of the Workers Hut and are used from their long sides: the push pad
# on the east side, the pull pad on the west side. Six fit in two columns of
# three, between lane L1 and the Loading Bay; 6.8 m apart across (2.7 m between
# the pads in the middle), 3.4 m apart along. Numbered row by row from the north.
HORREO_YAW = 0.0


def _horreo_pos(row, col, base=(28.2, 7.55)):
    return (round(base[0] + col * 6.8, 2), round(base[1] + row * 3.4, 2))


# Play-test 5: a third column of three where the Workers Hut stood (hórreos 7 to 9).
HORREO_POS = [_horreo_pos(r, c) for r in range(3) for c in range(2)] + [_horreo_pos(r, -1) for r in range(3)]
# id, money, materials, extra prerequisites (each also needs the one before it)
HORREOS = [
    # Play-test 13: money only (a plain wooden hórreo); Bigger Hórreos rebuilds them in granite.
    # Play-test 20: wood and stone as well, like every building: a granary
    # is a wooden chamber on stone legs.
    ("horreo_1", 800, {"log": 8, "stone": 8}, ["gate_woodlot"]),
    ("horreo_2", 1500, {"log": 10, "stone": 10}, []),
    ("horreo_3", 3000, {"plank": 10, "stone": 12}, ["gate_quarry"]),
    ("horreo_4", 6000, {"plank": 14, "stone": 14}, ["restore_old_barn"]),
    ("horreo_5", 10000, {"plank": 16, "stone": 16}, []),
    ("horreo_6", 15000, {"plank": 18, "brick": 8}, []),
    ("horreo_7", 20000, {"plank": 20, "brick": 10}, []),
    ("horreo_8", 26000, {"plank": 22, "brick": 12}, []),
    ("horreo_9", 34000, {"plank": 24, "brick": 14}, []),
]

F = "World/Fields/"
B = "World/Buildings/"
S = "World/FarmStand/Shelf"
H = "World/Helpers/"
G = "World/Zones/"

# Helpers: name -> (job, source, dest, item, colour variant, home x, home z)
HELPERS = {}


def harvester(name, crop, x, z, variant=0):
    """Play-test 4: harvests its crop on every farm block."""
    HELPERS[name] = (0, "World/Fields", "", crop, variant, x, z)
    return H + name


def gardener(name, x, z, variant=0):
    """Play-test 4: digs worn-out cells, composts them and replants what grew there."""
    HELPERS[name] = (7, "World/Fields", "", "", variant, x, z)
    return H + name


def runner(name, src, x, z, variant=0):
    """v5: carries everything a workshop makes to its shelf, a workshop that uses it, or storage."""
    HELPERS[name] = (1, src, "", "", variant, x, z)
    return H + name


def cashier(name, x, z):
    HELPERS[name] = (2, "World/FarmStand/Checkout", "", "", 0, x, z)
    return H + name


def feeder(name, pen, x, z, variant=0):
    HELPERS[name] = (3, "World/Pens/" + pen, "", "", variant, x, z)
    return H + name


def gatherer(name, area, x, z, variant=0):
    HELPERS[name] = (4, "World/Gather/" + area, "", "", variant, x, z)
    return H + name


def builder(name, x, z):
    HELPERS[name] = (5, "", "", "", 0, x, z)
    return H + name


def loader(name, x, z):
    HELPERS[name] = (6, "World/Orders", "", "", 0, x, z)
    return H + name


def block(k):
    """Placement of farm block k (1-10): its pad is the block itself."""
    name, x, z = BLOCKS[k - 1]
    return dict(target=F + name, pad=(x, z), fp=(3.0, 3.0))


# The oven's and the range's pads lie on the floor in front of them (dx, dz).
# (Play-test 22: the Caldo Pot's 0.3 m nearer its stove: it lay across the
# pad of the kitchen bin's scraps.)
KITCHEN_PADS = {"Bakery": (0.0, 2.2 + BAKERY_ROWS_Z), "SauceKitchen": (0.0, 2.0), "CaldoPot": (0.0, 1.7), "Loom": (0.0, 1.9 + LOOM_ROWS_Z)}


def seed_pad(crop):
    """Placement of a crop's seed unlock: on its counter's mat in the Seed Hut."""
    x, z, yaw = SEED_STALLS[[c[0] for c in CROPS].index(crop)]
    return dict(target="", pad=(SEED_HUT[0] + x, SEED_HUT[1] + z), fp=(1.4, 1.1) if yaw == 0 else (1.1, 1.4), tile_scale=SEED_TILE_SCALE)


def shelf(item):
    x, z, _yaw = SHELVES[item]
    return dict(target=S + camel(item), pad=(x + STAND[0], z + STAND[1]), fp=(2.0, 1.2) if _yaw in (0, 180) else (1.2, 2.0))


def building(name):
    b = BUILDING_POS[name]
    if name in KITCHEN_PADS:
        # Play-test 5: the oven and the range stand in the Farmhouse, against a
        # wall: their pads lie on the floor in front of them.
        dx, dz = KITCHEN_PADS[name]
        return dict(target=B + name, pad=(b[2] + dx, b[3] + dz), fp=(2.0, 1.4))
    return dict(target=B + name, pad=(b[2], b[3]), fp=(3.0, 3.0) if b[4] in (0, 180) else (2.6, 3.0))


# Play-test 21: where a worker is hired, when its start spot is no place for a
# pad (the field hands start in lane L1, behind the market's back shelves).
# The field hands' pads stand at the head of their crop's column, across lane
# L3 north of the farmland: seen by the camera and off every lane.
# Play-test 22: none lies across a building any more. The potato harvester's
# and the gardeners' lay in the Warehouse's front wall (its yard is 0.9 m deep):
# they stand in the farmland's two side strips, north of its bins, the
# potatoes' beside their column and the gardeners' by the first bin. The
# kale harvester's had the Field Stones' sign on it, the tomato
# harvester's and the Mower's had tall grass growing through them, the Bakery
# runner's lay against the Well, the Sauce Kitchen runner's in the wall
# between the Kitchen and the cottage, the mill runner's under the eaves of
# the grown Workers Hut. (tests: `_hire_pads` in playtest22_tests.gd.)
FARM_SIDE_PAD_Z = -2.5
HIRE_PADS = {
    "harvester_carrot_1": (5.15, -7.3), "harvester_corn_1": (-0.1, -7.3), "harvester_tomato_1": (7.2, -7.3),
    "harvester_potato_1": (FL_X0 + 1.35, FARM_SIDE_PAD_Z), "harvester_kale_1": (14.75, -7.3),
    "gardener_1": (FL_X1 - 1.35, FARM_SIDE_PAD_Z), "gardener_2": (FL_X1 - 1.35, FARM_SIDE_PAD_Z),
    # (the Bakery runner starts in the Bakehouse's east doorway, on the cake pile:
    # its pad stands in the yard, past the well, on the way to the bread shelf)
    "carrier_bread_shelf": (-12.5, 9.1),
    "carrier_sauce_shelf": (-33.8, 15.45),
    "carrier_flour_shelf": (35.6, -12.2),
    "mower": (6.3, -9.5),
}


def worker(path, uid=None):
    h = HELPERS[path.split("/")[-1]]
    return dict(target=path, pad=HIRE_PADS.get(uid, (h[5], h[6])), fp=(1.7, 1.7))


def gate(name, px, pz):
    return dict(target=G + name, pad=(px, pz), fp=(2.6, 2.6))


# The guided unlock sequence: id, name, kind, money, materials, prerequisites, placement
U = []


def unlock(uid, name, kind, cost, mats, prereqs, place, hearts=0, track="main", text="", effects=None, requires=None, group=""):
    U.append(dict(id=uid, name=name, kind=kind, cost=cost, mats=mats, prereqs=prereqs, hearts=hearts, track=track,
                  text=text, effects=effects or {}, requires_upgrade=requires or {}, group=group, **place))


def stage(uid, name, group, cost, mats, prereqs, pad, hearts=0, text="", effects=None, requires=None):
    unlock(uid, name, "stage", cost, mats, prereqs, dict(target="", pad=pad, fp=(2.2, 2.2)), hearts=hearts, track="side",
           text=text, effects=effects, requires=requires, group=group)


def hire_harvester(uid, name, cost, prereqs, node, crop, x, z, variant=0):
    unlock(uid, name, "worker", cost, {}, prereqs + ["helper_hut"], worker(harvester(node, crop, x, z, variant), uid),
           text="Harvests its crop on every farm block and carries each load to its shelf, a workshop that uses it, or a hórreo.")


def hire_runner(uid, name, cost, prereqs, node, src, x, z, variant=0, track="main"):
    unlock(uid, name, "worker", cost, {}, prereqs + ["helper_hut"], worker(runner(node, src, x, z, variant), uid), track=track,
           text="Carries what the workshop makes to its shelf, to a workshop that uses it, or to a hórreo.")


# Play-test 3: where pads go. Gate pads on the farm track in front of each plot, hiring
# pads for the harvesters in lane L1 (between the hall's doors), runners behind their workshop.
PLOT_PAD_Z = BED_S + 0.2 + 1.45
# The Bakery's recipe pads: in the Farmhouse garden, under the kitchen windows.
HIRE_Z = (L1[0] + L1[1]) / 2
RUN_Z = -17.5
# Costs are solved by tools/pacing_plan.py and checked by the pacing bot (docs/pacing).
unlock("start", "Home Field", "preplaced", 0, {}, [], dict(target="", pad=None, fp=None))
# ---- Play-test 4: farm blocks (bought on a pad in their middle) and seeds (in the market's seed corner)
BLOCK_TEXT = "Four more cells to dig, compost and plant. Its sign shows the one crop it grows."
unlock("block_1", "Farm Block 1", "field", BLOCK1_PRICE, {}, [], block(1),
       text="Your first farm block: four cells of wild ground to dig, compost and plant with carrots.")
unlock("block_2", "Farm Block 2", "field", BLOCK_PRICES[1], {}, ["block_1"], block(2), text=BLOCK_TEXT)
unlock("block_3", "Farm Block 3", "field", BLOCK_PRICES[2], {}, ["block_2", "seeds_corn"], block(3), text=BLOCK_TEXT)
unlock("seeds_corn", "Corn Seeds", "seeds", 60, {}, ["block_2"], seed_pad("corn"),
       text="Corn seeds in the Warehouse. The Stone Mill grinds corn into flour.")
unlock("corn_shelf", "Corn Shelf", "shelf", 25, {}, ["seeds_corn"], shelf("corn"))
# Play-test 12: every building is built from what the farm gathers, a little at
# first. The Seed Hut no longer rises with the corn seeds: their counter stands
# in the open beside the carrots' until the hut is built round them, on a pad
# inside its door.
# Play-test 13: every building is first put up for money alone, as a poor
# wooden hut that already works; its own upgrades (money and materials)
# rebuild it in stone (BuildingLook).
# Play-test 20: every building takes wood and stone (the copse and the field
# stones by the tall grass give the first ones): a few logs and stones for the
# first huts, planks and stone further on, planks and bricks at the end.
unlock("seed_hut", "Warehouse", "building", 40, {"log": 3, "stone": 3}, ["seeds_corn"],
       dict(target="", pad=(SEED_HUT[0] + SEED_HUT_DOOR_X, SEED_HUT[1] + 1.5), fp=(2.2, 1.6)),
       text="The old seed store, mended with a few logs and stones round the seed counters. Its upgrades rebuild it in stone.")
# Play-test 6: the hut's pad is the cabin's own ground (the rope shows where it will stand).
# Play-test 13: back to right after the corn seeds, for money only (there is
# no wood that early); its Bigger Hut levels take the logs, stone and bricks.
unlock("helper_hut", "Workers Hut", "building", 40, {"log": 4, "stone": 4}, ["seeds_corn"], dict(target=B + "HelperHut", pad=(HUT[0], HUT[1]), fp=(HUT_SIZE[0] + 0.6, HUT_SIZE[1] + 0.6)),
       text="A wooden cabin where the workers live. Workers are hired on a pad beside their work and sleep here; tap it (or use the Upgrades menu) to train them and make room for more. Its upgrades rebuild it in stone, and bigger.")
hire_harvester("harvester_carrot_1", "Carrot Harvester", 120, ["seeds_corn"], "HarvesterCarrot1", "carrot", PLOT_X[0] + 2.7, HIRE_Z)
unlock("cashier", "Cashier", "worker", 80, {}, ["corn_shelf", "helper_hut"], worker(cashier("Cashier", 17.0, 8.0)),
       text="Serves the checkout so you never have to stand there.")
unlock("stone_mill", "Stone Mill", "building", 250, {"log": 6, "stone": 10}, ["seeds_corn"], building("StoneMill"))
unlock("flour_shelf", "Flour Shelf", "shelf", 80, {}, ["stone_mill"], shelf("flour"))
hire_harvester("harvester_corn_1", "Corn Harvester", 250, ["stone_mill"], "HarvesterCorn1", "corn", PLOT_X[1], HIRE_Z, 1)
hire_runner("carrier_flour_shelf", "Runner: Stone Mill", 350, ["harvester_corn_1", "flour_shelf"], "RunnerStoneMill", B + "StoneMill", MILL[0] - 3.0, MILL[1] - 4.6, 1)
# ---- Tomatoes
unlock("seeds_tomato", "Tomato Seeds", "seeds", 700, {}, ["flour_shelf"], seed_pad("tomato"),
       text="Tomato seeds in the Warehouse. The Sauce Kitchen cooks them into sauce.")
unlock("block_4", "Farm Block 4", "field", BLOCK_PRICES[3], {}, ["block_3", "seeds_tomato"], block(4), text=BLOCK_TEXT)
# Review of December 2026: $300 (it was $600 beside harvesters at $40 to $130).
unlock("gardener_1", "Gardener", "worker", 300, {}, ["block_4", "helper_hut"], worker(gardener("Gardener1", PLOT_X[0] - 2.7, HIRE_Z), "gardener_1"),
       text="Digs worn-out cells, adds scraps and plants the same crop again. Pays for the seed.")
unlock("tomato_shelf", "Tomato Shelf", "shelf", 200, {}, ["seeds_tomato"], shelf("tomato"))
# Play-test 6: the Farmhouse grows before its workshops move in. Their pads are
# the new wing's own ground.
unlock("house_kitchen", "Farmhouse Kitchen", "building", 900, {"log": 8, "stone": 10}, ["seeds_tomato"],
       dict(target=B + "FarmhouseKitchen", pad=(HOUSE_KITCHEN[0], HOUSE_KITCHEN[1] + 0.2), fp=(HOUSE_KITCHEN_SIZE[0], HOUSE_KITCHEN_SIZE[1] - 0.4)),
       text="A stone kitchen built onto the cottage, with room for the Sauce Kitchen's range.")
unlock("sauce_kitchen", "Sauce Kitchen", "building", 1200, {"log": 4, "stone": 8}, ["house_kitchen"], building("SauceKitchen"))
unlock("sauce_shelf", "Sauce Shelf", "shelf", 400, {}, ["sauce_kitchen"], shelf("sauce"))
hire_harvester("harvester_tomato_1", "Tomato Harvester", 900, ["sauce_kitchen"], "HarvesterTomato1", "tomato", PLOT_X[2], HIRE_Z)
hire_runner("carrier_sauce_shelf", "Runner: Sauce Kitchen", 1100, ["harvester_tomato_1", "sauce_shelf"], "RunnerSauceKitchen", B + "SauceKitchen", HOUSE_KITCHEN[0] + 2.8, HOUSE_KITCHEN[1] - 1.9, 1)
# ---- Potatoes
unlock("block_5", "Farm Block 5", "field", BLOCK_PRICES[4], {}, ["block_4", "seeds_tomato"], block(5), text=BLOCK_TEXT)
unlock("block_6", "Farm Block 6", "field", BLOCK_PRICES[5], {}, ["block_5"], block(6), text=BLOCK_TEXT)
unlock("seeds_potato", "Seed Potatoes", "seeds", 5000, {}, ["sauce_kitchen", "gate_quarry"], seed_pad("potato"),
       text="Seed potatoes in the Warehouse. Potatoes go into the Bakery's empanadas.")
unlock("potato_shelf", "Potato Shelf", "shelf", 1200, {}, ["seeds_potato"], shelf("potato"))
unlock("house_bakehouse", "Bakehouse", "building", 5000, {"plank": 20, "stone": 20}, ["seeds_potato"],
       dict(target=B + "Bakehouse", pad=BAKEHOUSE, fp=(BAKEHOUSE_SIZE[0] - 0.4, BAKEHOUSE_SIZE[1] - 0.4)),
       text="The Farmhouse's other wing: a stone bakehouse with room for the Bakery's oven. The house is an L now.")
unlock("bakery", "Bakery", "building", 6000, {"plank": 10, "stone": 20}, ["house_bakehouse"], building("Bakery"))
unlock("bread_shelf", "Bread Shelf", "shelf", 2500, {}, ["bakery"], shelf("bread"))
# Play-test 6: the empanada and cake recipes are Bakery upgrades (tap the Bakery);
# their shelves wait for them.
unlock("empanada_shelf", "Empanada Shelf", "shelf", 2500, {}, ["bakery"], shelf("empanada"), requires={"empanada_recipe": 1})
hire_harvester("harvester_potato_1", "Potato Harvester", 4000, ["bakery"], "HarvesterPotato1", "potato", PLOT_X[3], HIRE_Z, 1)
hire_runner("carrier_bread_shelf", "Runner: Bakery", 5000, ["bread_shelf"], "RunnerBakery", B + "Bakery", BAKEHOUSE[0] + 4.0, BAKEHOUSE[1] + 1.8)
# ---- Kale, and the last blocks
unlock("block_7", "Farm Block 7", "field", BLOCK_PRICES[6], {}, ["block_6", "seeds_potato"], block(7), text=BLOCK_TEXT)
unlock("seeds_kale", "Kale Seeds", "seeds", 40000, {}, ["bakery"], seed_pad("kale"),
       text="Kale seeds in the Warehouse. The Caldo Pot boils kale into caldo.")
# Review of December 2026: $2,500 (it was $8,000 beside workers at $600).
unlock("gardener_2", "Gardener", "worker", 2500, {}, ["block_7", "gardener_1", "helper_hut"], worker(gardener("Gardener2", PLOT_X[0] - 3.6, HIRE_Z, 1), "gardener_2"),
       text="Digs worn-out cells, adds scraps and plants the same crop again. Pays for the seed.")
for _k in range(8, 11):
    # (play-test 8: Block 8 is the kale' own, so it is on the main track)
    unlock("block_%d" % _k, "Farm Block %d" % _k, "field", BLOCK_PRICES[_k - 1], {}, ["block_%d" % (_k - 1), "seeds_kale"], block(_k),
           track="main" if _k == 8 else "side", text=BLOCK_TEXT)
unlock("kale_shelf", "Kale Shelf", "shelf", 11000, {}, ["seeds_kale"], shelf("kale"))
# Play-test 7: the Caldo Room, the square's last corner, then the stove in it
# (together the old Caldo Pot's price).
unlock("house_caldo_room", "Caldo Room", "building", 20000, {"plank": 40, "brick": 30}, ["seeds_kale", "restore_farmhouse"],    # (play-test 16: its ground holds the Farmhouse's works till then)
       dict(target=B + "CaldoRoom", pad=(CALDO_ROOM[0] + 1.6, CALDO_ROOM[1] + 0.2), fp=(CALDO_ROOM_SIZE[0] - 3.6, CALDO_ROOM_SIZE[1] - 0.6)),
       text="The last corner of the Farmhouse, where the garden was: a stone room for the Caldo Pot and its stove. The house is a square now.")
unlock("caldo_pot", "Caldo Pot", "building", 30000, {"plank": 15, "brick": 25}, ["house_caldo_room"], building("CaldoPot"))
unlock("caldo_shelf", "Caldo Shelf", "shelf", 24000, {}, ["caldo_pot"], shelf("caldo"))
hire_harvester("harvester_kale_1", "Kale Harvester", 12000, ["caldo_pot"], "HarvesterKale1", "kale", PLOT_X[4], HIRE_Z)
hire_runner("carrier_caldo_shelf", "Runner: Caldo Pot", 10000, ["harvester_kale_1", "caldo_shelf"], "RunnerCaldoPot", B + "CaldoPot", CALDO_ROOM[0] + 3.4, CALDO_ROOM[1] + 1.4, 1)


# ---- v5 (8.3): the Farm Stand grows into a store. Cash for the Stall and the
# Shop comes from the pacing plan; the Stall has no planks in it because the
# Woodlot only opens at minute 15 and the Stall is due around minute 6.
# Play-test 20: its logs and stones come from the copse and the field stones
# (it waited for the Woodlot, which its goal comes long before).
STAND_PAD = (STAND[0] - 6.0, STAND[1] + 7.7)    # in front of the hall, west of its door
stage("stand_stall", "Farm Stall", "stand", 400, {"log": 8, "stone": 6}, ["block_2"], STAND_PAD, requires={"stand_level": 3},
      text="A wooden stall with a striped awning. Room for 6 shelves, a queue of 6, customers with baskets, +5% on every sale.",
      effects={"shelf_slots": 4.0, "queue_max": 2.0, "carrier_tier_max": 1.0, "price_mult": 0.05})
stage("stand_shop", "Farm Shop", "stand", pacing_plan.stage_money("stand_shop", 6000), {"plank": 40, "brick": 30}, ["stand_stall"], STAND_PAD,
      requires={"stand_level": 5},
      text="An open-fronted shop with a second till. Room for 10 shelves, customers with trolleys, +10% on every sale.",
      effects={"shelf_slots": 4.0, "queue_max": 2.0, "tills": 1.0, "carrier_tier_max": 1.0, "price_mult": 0.05})
# Review of December 2026: the Country Store is where the animals' products are
# sold (the Shop's ten places are the main line's ten products), so it comes
# at the start of the animal line: no cloth in it (cloth is the line's last
# product, from the Loom) and $5,000, between the Coop and the Cow Barn. It was
# $40,000 with 10 cloth: eggs, milk, cheese and truffles had no shelf until
# about $95,000 had been spent.
stage("stand_store", "Country Store", "stand", 5000, {"brick": 80, "plank": 80}, ["stand_shop"], STAND_PAD, hearts=8,
      requires={"stand_level": 7},
      text="A brick-and-timber store with a third till. Room for every shelf, hand carts and cargo bikes, 4 more customers, +15% on every sale.",
      effects={"shelf_slots": 8.0, "queue_max": 2.0, "tills": 1.0, "carrier_tier_max": 2.0, "max_customers": 4.0, "price_mult": 0.05})
# ---- v5 (8.4): the Farmhouse grows after its restoration.
HOUSE_PAD = (HOUSE_E + 4.4, FRONT_DOOR_Z)        # in the yard, in front of the porch
# Play-test 16: the porch is at the Caldo Room's front door: it waits for the house to be whole.
stage("farmhouse_porch", "Porch and Garden", "farmhouse", 5000, {"plank": 30, "stone": 20}, ["restore_farmhouse", "house_caldo_room"], HOUSE_PAD, hearts=5,
      text="A porch with a rocking chair and a kitchen garden. Change the farmer's outfit at the porch; Welcome Back earnings x1.25.",
      effects={"offline_mult": 0.25})
stage("farmhouse_kitchen", "Pantry and Herb Patch", "farmhouse", 20000, {"plank": 50, "brick": 40}, ["farmhouse_porch"], HOUSE_PAD, hearts=8,
      text="A pantry of preserves and a herb patch by the garden door. Family recipes: +5% on everything the workshops make.",
      effects={"processed_price_mult": 0.05})
stage("farmhouse_grand", "Grand Farmhouse", "farmhouse", 60000, {"brick": 80, "plank": 60, "cloth": 15}, ["farmhouse_kitchen"], HOUSE_PAD, hearts=15,
      text="A second floor, a balcony and a roof of tiles. A trophy wall shows the product stars; +5% on every sale.",
      effects={"price_mult": 0.05})


def _solve_prices():
    crops = [dict(id=c[0], start=c[2], max=c[3], first=c[4], milestones=c[5]) for c in CROPS]
    ups = [dict(id=u[0], max=u[4], base=u[5], growth=u[6], mats=UPGRADE_MATS.get(u[0], {}), early=pacing_plan.early_costs(u[0], u[11]),
                requires=pacing_plan.UPGRADE_REQUIRES.get(u[0], "")) for u in UPGRADES if u[0] not in UNPLANNED_UPGRADES]
    # Play-test 23: the plan is solved without the land. A parcel is priced by
    # hand from the same income (see LAND): the pads keep the prices they had,
    # to the dollar, and the cache keeps its key.
    kept = {u["id"]: u["prereqs"] for u in U}
    pads = [u for u in U if u["kind"] != "land"]
    for u in pads:
        u["prereqs"] = [q for q in u["prereqs"] if not q.startswith("land_")]
    try:
        return pacing_plan.solve(pads, crops, ups, TILE_GROWTH)
    finally:
        for u in U:
            u["prereqs"] = kept[u["id"]]


# Purchases that no longer exist, with the price a save paid for them (it is paid back once).
# v4 removed the "Field 2" pads (fields grow tile by tile).
REMOVED_UNLOCKS = {"carrot_field_2": 40, "corn_field_2": 400, "tomato_field_2": 2000, "potato_field_2": 8000, "kale_field_2": 12000}
# v5 (11.2): helpers carry whole jobs, so the carriers that only moved field
# baskets, the second harvesters and two long conveyors are gone (v4 prices).
REMOVED_UNLOCKS.update({
    "carrier_carrot_shelf": 25, "carrier_corn_mill": 25, "carrier_tomato_kitchen": 65, "harvester_carrot_2": 90,
    "carrier_corn_shelf": 100, "carrier_potato_bakery": 350, "carrier_flour_bakery": 350, "carrier_carrot_bakery": 400,
    "carrier_empanada_shelf": 500, "harvester_corn_2": 550, "harvester_tomato_2": 650, "carrier_tomato_shelf": 750,
    "carrier_kale_caldo": 1300, "harvester_potato_2": 2200, "carrier_potato_shelf": 2600, "harvester_kale_2": 5700,
    "carrier_kale_shelf": 450, "carrier_log_sawmill": 500, "carrier_stone_kiln": 4500, "belt_planks": 8000,
    "carrier_egg_shelf": 4000, "carrier_corn_baler": 4000, "carrier_milk_shelf": 6000,
    # v5 follow-up: conveyors and output chutes are gone, the helpers do that work.
    "belt_eggs": 5000, "belt_hay": 6000, "chute_sauce": 3000,
})
# Upgrades that no longer exist -> what a save paid in total for each level (index = level - 1).
REMOVED_UPGRADES = {"faster_belts": [1000, 3400, 8400, 17400]}
# Play-test 2: every helper levels up on its own (tap the helper), so the
# farm-wide Helper Boots and Helper Bags are gone (v5 prices, levels 1-10).
REMOVED_UNLOCKS.update({"egg_packer": 4000, "carton_shelf": 3000, "runner_egg_packer": 4000})   # play-test 5: no egg cartons
# Play-test 6: recipe pads became Bakery upgrades (a save that owned one gets the
# upgrade instead, see SaveManager._migrate_v11; only what was paid on an
# unfinished pad is paid back).
RECIPE_UNLOCKS_TO_UPGRADES = {"bakery_empanada": "empanada_recipe", "bakery_cake": "cake_recipe"}
REMOVED_UPGRADES.update({
    "egg_packer_speed": [600, 1900, 4700, 10300, 21500],
    "helper_boots": [20, 50, 90, 154, 254, 414, 674, 1094, 1764, 2864],
    "helper_bags": [70, 170, 310, 550, 950, 1640, 2840, 4840, 8240, 13940],
})
# Restorations that no longer exist (v5: the harbour is scenery).
REMOVED_RESTORATIONS = ["harbour_dock"]
# Vehicles that no longer call (their open orders are paid in full once).
REMOVED_VEHICLES = ["lumber", "train", "ship"]


# ============================================================ v2: restore the old family farm
P = "World/Pens/"
O = "World/Orders/"
# name, animal, x, z, w, d
PENS = [
    ("ChickenPen", "chicken", -38.0, BARN_STALL_Z, BARN_STALL[0], BARN_STALL[1]),
    ("CowPen", "cow", -33.2, BARN_STALL_Z, BARN_STALL[0], BARN_STALL[1]),
    ("PigPen", "pig", -28.4, BARN_STALL_Z, BARN_STALL[0], BARN_STALL[1]),
    ("SheepPen", "sheep", 56.5, -5.5, 8, 4),
]
PEN_POS = {p[0]: p for p in PENS}
# id, name, feed, product, cycle, start, max, pen cost, extra cost, sound, text
ANIMALS = [
    ("chicken", "Chicken", ["corn"], "egg", 8.0, 3, 8, 2000, 300, "cluck", "Chickens eat corn and lay eggs."),
    ("cow", "Cow", ["hay"], "milk", 12.0, 1, 4, 8000, 1500, "moo", "Cows eat hay and give milk."),
    ("pig", "Pig", ["scraps", "carrot"], "truffle", 20.0, 1, 4, 15000, 3000, "oink", "Pigs eat scraps or carrots and dig up truffles."),
    ("sheep", "Sheep", ["hay"], "wool", 15.0, 2, 6, 25000, 2500, "baa", "Sheep eat hay and grow wool."),
]
# id, name, item, yield, interval, regrow, model, depleted model, sound, text
RESOURCE_NODES = [
    ("tree", "Tree", "log", 4, 0.35, 30.0, "wood_tree", "wood_stump", "chop", "Stand next to a tree to chop it. It grows back."),
    ("rock", "Rock", "stone", 4, 0.45, 40.0, "rock", "rock_rubble", "mine", "Stand next to a rock to mine it. It comes back."),
    # Play-test 5: tall grass. Walking into it cuts it; it grows back.
    ("grass", "Tall Grass", "cut_grass", 1, 0.3, 22.0, "tall_grass", "grass_stubble", "chop",
     "Walk into the tall grass to cut it. A Compost Bin turns cut grass into scraps; the Hay Baler presses it into hay."),
]
# Nodes the farmer walks through (no collider).
SOFT_NODES = {"grass"}
# (the trees at the back, the stones in front of them: seen from the south-east,
# a tree hides what stands behind it)
COPSE_TREES = [(12.8, -13.8), (15.2, -13.4), (13.9, -11.5)]
FIELD_STONES = [(13.0, -8.7), (15.5, -9.4), (16.9, -7.9)]
# node, area name, node id, points, signpost
GATHER = [
    # Play-test 7: 1.5 m further east, for the bin in the south-west corner.
    ("Woodlot", "Woodlot", "tree", [(x, z) for z in (-26.0, -23.4, -20.8) for x in (-37.5, -34.0, -30.5, -27.0)], (-25.0, -18.4)),
    ("Quarry", "Quarry", "rock", [(x, z) for z in (-25.6, -22.0) for x in (1.0, 4.3, 7.6, 10.9)], (QUARRY_GATE_X - 2.3, -18.4)),
    ("TallGrass", "Tall Grass", "grass", GRASS_POINTS, (GRASS_PATCHES[0][0] + GRASS_PATCHES[0][2] - 0.5, GRASS_PATCHES[0][1] + GRASS_PATCHES[0][3] + 0.3)),
    # Play-test 20: every building takes wood and stone, the first huts too,
    # so a few trees and a few field stones are on the farm from the start
    # (in the green east of the tall grass). The Woodlot and the Quarry are
    # where the real loads come from.
    # (play-test 22: the Copse's sign clear of the bin's scraps; the stones'
    # clear of the kale harvester's hiring pad, which it stood on)
    ("Copse", "Old Copse", "tree", COPSE_TREES, (15.6, -10.9)),
    ("FieldStones", "Field Stones", "rock", FIELD_STONES, (16.5, -6.9)),
]
# Too small to feed vehicle orders (the first logs and stones, for building).
SMALL_GATHER = {"Copse", "FieldStones"}
# Areas behind a gate (the others are open from the start).
GATHER_GATES = {"Woodlot": "gate_woodlot", "Quarry": "gate_quarry"}
# id, name, stages, prerequisites, effect text, stat effects, model, replaced, (x, z, yaw), pad offset, pad size, solid, text
RESTORATIONS = [
    ("sawmill", "Sawmill Shack", [dict(materials={"log": 12, "stone": 8}, piece_count=10), dict(money=pacing_plan.restoration_money("sawmill", 1500), piece_count=8)],
     ["gate_woodlot"], "Opens the Sawmill (1 log makes 2 planks).", {}, "sawmill", True,
     (-19.0, -24.3, 0), (0, 0, 3.3), (3.0, 2.2), True, "Grandpa's old sawmill. The blade still turns."),
    ("kiln", "Brick Kiln", [dict(materials={"stone": 30}, piece_count=10), dict(materials={"plank": 20}, piece_count=8)],
     ["gate_quarry"], "Opens the Brick Kiln (2 stone and 1 log make 3 bricks).", {}, "kiln", True,
     (16.5, -24.0, 0), (0, 0, 3.2), (3.0, 2.2), True, "A crumbling kiln at the edge of the quarry."),
    ("old_barn", "Old Barn", [dict(materials={"stone": 30}, piece_count=8), dict(materials={"plank": 40}, piece_count=12),
                              dict(materials={"plank": 60, "brick": 30}, hearts=4, piece_count=14)],
     ["restore_sawmill"], "Opens the Barnyard: a barn with stalls for chickens, cows and pigs, and a yard they share.", {}, "old_barn", True,
     BARN, (0, 0, -5.5), (3.0, 2.2), True, "The heart of the old family farm."),
    ("river_bridge", "Old Footbridge", [dict(materials={"log": 20}, piece_count=8), dict(materials={"plank": 40, "stone": 30}, piece_count=14)],
     ["restore_old_barn", "seeds_potato"], "Opens the Sheep Meadow across the river.", {}, "bridge", False,
     # The pad is on the farm side of the river (local +Z is world -X at yaw -90).
     (44, 0.1, -90), (0, 0, 4.7), (2.2, 2.0), False, "Washed away years ago. The meadow lies beyond."),
    # Play-test 22: a Galician cruceiro, the granite cross of a crossroads,
    # where the Old Windmill stood: stone for its steps (and logs for the
    # scaffold: every building takes wood and stone; planks, which the Old Barn
    # and the footbridge are waiting for at that point, cost the pacing bot 30
    # purchases in 55 minutes), stone and brick for its
    # shaft, and the valley's goodwill for the cross. (Its id is still
    # "windmill": saved farms know the project by that name.)
    ("windmill", "Cruceiro", [dict(materials={"stone": 40, "log": 10}, piece_count=8), dict(materials={"stone": 30, "brick": 20}, piece_count=8),
                              dict(hearts=8, piece_count=6)],
     ["restore_old_barn", "stone_mill"], "Pilgrims on the Way stop at the cross: 2 more customers at a time.",
     {"max_customers": 2.0}, "cruceiro", False,
     (PLOT_X[0], WORKSHOP_Z, 0), (0, 0, 3.3), (2.2, 3.0), True, "The old cross of the crossroads. Its stones lie in the grass."),
    # Play-test 13: the Farmhouse's works open early (they waited for the
    # Footbridge, past an hour in): money and a few logs and stones first, then
    # planks, then bricks.
    ("farmhouse", "Farmhouse", [dict(money=150, materials={"log": 10, "stone": 10}, piece_count=8),
                                dict(money=600, materials={"plank": 30}, piece_count=14),
                                dict(money=2500, materials={"brick": 40}, hearts=10, piece_count=12)],
     ["helper_hut", "gate_quarry"], "A new roof and an upper floor. Offline cap +2 h and every price +10%.", {"offline_cap_hours": 2.0, "price_mult": 0.1}, "roof_works", True,
     # Play-test 16: the works stand in the garden beside the cottage's plot,
     # their pad by its south-east corner; the cottage rises when they are done.
     FARMHOUSE_WORKS, (-3.3, 0, -0.2), (2.2, 2.2), True, "Home. It deserves a new roof and an upper floor."),
    # Play-test 2: the harbour can be built again; cargo ships then call at its quay.
    ("harbour", "Harbour", [dict(materials={"plank": 80}, piece_count=10), dict(materials={"stone": 60, "brick": 50}, piece_count=12),
                            dict(hearts=12, piece_count=8)],
     ["horreo_3", "restore_old_barn"], "Cargo ships call at the quay for big orders.", {}, "dock", False,
     # On the river bank (yaw 90: local -Z is west, towards the gate).
     (37.8, HARBOUR_N + 2.6, 90), (0, 0, -4.0), (2.0, 3.0), True, "An old quay where the river meets the sea."),
    # v5: the last project of Green Valley (the finale, Section 8.1).
    ("train_station", "Train Station", [dict(materials={"plank": 80}, piece_count=10), dict(materials={"brick": 60, "stone": 50}, piece_count=14),
                                        dict(hearts=15, piece_count=8)],
     ["restore_farmhouse", "restore_windmill"], "The Grand Opening: tourist trains bring visitors to the store.", {}, "station", False,
     (STATION_X, -24.6, 0), (-4.4, 0, 0), (2.2, 3.0), True, "The branch line still runs past the farm."),
]
SITE_POS = {r[0]: r for r in RESTORATIONS}
# id, name, slots (min, max), items (min, max), per slot, categories, items, time, cooldown, multiplier, hearts, model, text
VEHICLES = [
    ("pickup", "Pickup Truck", (1, 2), (10, 30), False, ["crop", "processed", "animal", "material"], [], 240, 30, 1.5, 1, "veh_pickup",
     "A neighbour with a small order."),
    ("van", "Delivery Van", (2, 3), (30, 70), False, ["crop", "processed", "animal", "material"], [], 360, 60, 2.0, 2, "veh_van",
     "The grocer's van takes a mixed load."),
    ("cargo_ship", "Cargo Ship", (4, 4), (40, 100), True, ["processed", "animal"], [], 600, 900, 3.0, 8, "veh_ship",
     "Four containers of farm goods, loaded at the harbour quay."),
]
# node, vehicle, x, z, yaw, slot offset, slot spacing, cash pad, extra props
BAYS = [
    # parked on the near side of the road, so the slots are a short walk from the stand
    ("PickupBay", "pickup", 19.5, ROAD_N + 1.3, 180, 2.9, 1.7, "BayCashPad", {"drive_distance": "133.0"}),
    ("VanBay", "van", 25.5, ROAD_N + 1.3, 180, 2.9, 1.7, "BayCashPad", {"drive_distance": "127.0"}),
    # On the river, sailing in from the sea (south) and back; the slots are on the west quay.
    ("ShipBay", "cargo_ship", 44.0, HARBOUR_N + 9.3, 90, -4.3, 2.2, "ShipCashPad", {"return_same_way": "true", "drive_distance": "106.0"}),
]
BAY_POS = {b[0]: b for b in BAYS}
CASH_PADS = [("BayCashPad", 22.5, 19.4, "loading_bay"), ("ShipCashPad", 34.0, HARBOUR_N + 11.4, "cargo_ship")]
ORDERS_BOARD = (29.2, 19.0)
GIFT_CRATE = (YARD_X + 0.9, 15.4)
# node, x, z, yaw, gate unlock id ("" = always there), the side to walk past on.
# v5 (2.4): one at the start, one more in every area.
# Play-test 22: every bin is one row, the bin in the middle: its pad on the
# bin's local -X side, its scraps on its +X side (three had the pad in front
# and the scraps beside it, an L; two the pad and then the scraps in front,
# the bin at the row's end). A row lies along a fence or a wall, with room to
# walk past on the other side (local +Z = 1, -Z = -1).
FARM_BIN_Z = 1.5
BINS = [
    # Play-test 4: bins stand in corners, at least 8 m apart and never on a lane: the
    # farmland's two inner south corners (the scraps pile on the strip beside the
    # blocks) and the back of the workshop row, between buildings, the pile facing
    # away from lane L4.
    # Play-test 7: in the strips beside the blocks, against the south fence, the pad
    # and then the scraps pile to the north (clear of the blocks and the fence).
    # Play-test 11: the bin in the middle of a row along the outer fence, its pad
    # to the north (at the end of the track between the two rows of blocks)
    # and its scraps to the south, with a walkway between the row and the
    # blocks: nothing there is reached across a block.
    ("BinFarmEast", FL_X1 - 0.85, FARM_BIN_Z, -90, "", 1.0), ("BinFarmWest", FL_X0 + 0.85, FARM_BIN_Z, -90, "block_3", -1.0),
    # Play-test 23: the home plot's own, until the field with the farmland's
    # east bin is bought (BIN_UNTIL; a whole farm has the bins it had): on the
    # grass along the lane, west of the tall grass (north of it the grass hid
    # its pad from the camera), the walkway on the lane's side.
    ("BinHome", 2.4, L4[1] + 0.95, 0, "", -1.0),
    # Play-test 8: no bin by the Seed Hut any more.
    # Play-test 7: no bin by the Old Windmill any more (the tall grass goes to the
    # farmland's). The Farmhouse has its own, in the garden corner by the
    # Kitchen's door: the Caldo Room is built round it. The mill has one at its back.
    # Play-test 6: the yard had its own, by the Bakehouse's east wall.
    # Play-test 22: neither the Farmhouse's (BinKitchen) nor the yard's (BinYard)
    # any more: two bins on the open grass by the house, 14 m apart, before the
    # rooms they served were built. The farmland's west bin is the nearest.
    # (Play-test 22: the Stone Mill's own, at its back, is gone too.)
    # (the workshop row's north-east corner: along lane E, the pad to the north)
    ("BinWorkshopsEast", LANE_E[0] - 0.85, L4[1] + 2.5, -90, "seeds_tomato", 1.0),
    # Play-test 7: the Woodlot's and the Quarry's in their south-west corners (the
    # trees moved east for it); none by the Sawmill. (Play-test 22: along the
    # west wall and the west fence, the scraps in the corner.)
    ("BinWoodlot", WEST + 1.25, NORTH_ROW - 3.2, -90, "gate_woodlot", -1.0),
    ("BinQuarry", LANE_A[0] + 1.05, NORTH_ROW - 3.2, -90, "gate_quarry", -1.0),
    # (along the yard's south fence, the pad in its south-east corner)
    ("BinKiln", 22.2, NORTH_ROW - 1.0, 180, "restore_kiln", 1.0),
    # (along the Barnyard's south fence, clear of the south gate's swing and the Dairy)
    ("BinBarnyardWest", -31.0, 3.3, 180, "restore_old_barn", 1.0),
    # Play-test 7: one bin in the barn, by its east door (the west one is gone).
    # Play-test 22: the Sheep Meadow's against its west wall, north of the gate,
    # pad, bin and scraps in one row along it (it stood out in the grass by the
    # fold, its pad in front and its scraps beside it).
    ("BinSheepMeadow", 48.55, -4.7, 90, "restore_river_bridge", 1.0),
    # (along the barn's south wall, the scraps in its south-east corner)
    ("BinBarn", BARN[0] + 6.0, BARN[1] + 2.7, 0, "restore_old_barn", -1.0),
]
# Play-test 23: a bin that is taken away when this is bought.
BIN_UNTIL = {"BinHome": "land_cortina"}
# Nodes that appear with an unlock id without being the single target of an UnlockData.
GATED = {
    G + "GateBarnyard": "restore_old_barn", G + "GateBarnyardSouth": "restore_old_barn", G + "GateSheepMeadow": "restore_river_bridge",
    B + "Sawmill": "restore_sawmill", B + "Kiln": "restore_kiln", B + "Well": "restore_old_barn", B + "Barn": "restore_old_barn",
    O + "BayCashPad": "loading_bay", O + "OrdersBoard": "loading_bay",
    O + "ShipBay": "restore_harbour", O + "ShipCashPad": "restore_harbour",
}
for _b in BINS:
    if _b[4]:
        GATED["World/Bins/" + _b[0]] = _b[4]

# ============================================================ upgrade stations
# Every upgrade category is sold at one building. Play-test 5: no pads or mats.
# Tap the building (its card has an Upgrades button, or the tap opens the
# panel) or use the Upgrades menu; a gold arrow floats over a building while
# something there can be bought.
# name, building (path under Main), where the arrow floats (x, z), its height,
# categories, title, unlock that builds it ("" = there from the start), tap box
# over the building (None = it has its own card, which gets an Upgrades button),
# where a new worker appears (offset; the Workers Hut only).
STATIONS = [
    ("Farmhouse", B + "Farmhouse", (COTTAGE[0], COTTAGE[1]), 6.6, ["Player", "Farm"], "Farmhouse", "", None, None),
    # (the hut's door offset from the arrow: its south wall stays put as it grows)
    ("WorkersHut", B + "HelperHut", (HUT_X, HUT_SOUTH - 3.0), 4.6, ["Helpers"], "Workers Hut", "helper_hut", None, (0.0, 4.3)),
    ("SeedHut", B + "SeedHut", (SEED_HUT[0], SEED_HUT[1]), 4.4, ["Fields"], "Warehouse", "", None, None),
    ("OldBarn", B + "Barn", (BARN[0], BARN[1]), 5.2, ["Animals"], "Barn", "restore_old_barn", None, None),
    ("Counter", "World/FarmStand/Checkout", (STAND[0] + CHECKOUT[0], STAND[1] + CHECKOUT[1]), 2.4, ["Farm Stand"], "Farm Stand", "", None, None),
    ("LoadingBay", O + "OrdersBoard", ORDERS_BOARD, 2.8, ["Orders"], "Loading Bay", "loading_bay", None, None),
    # Play-test 5: the hórreos' own upgrade (tap any hórreo).
    ("Horreos", "World/Storage", HORREO_POS[0], 3.6, ["Storage"], "Hórreos", "horreo_1", None, None),
]
for (_bid, _node, _title, _costs) in WORKSHOP_SPEED:
    # (the oven and the range are under the Farmhouse's roof: their arrows float over it)
    STATIONS.append((_node + "Upgrades", B + _node, BUILDING_POS[_node][2:4], 7.0 if _node in KITCHEN_PADS else 3.7, [_title], _title, "", None, None))


# Play-test 19: the third way to a building's upgrades (with the Upgrades menu and a
# tap on it). A building with rooms has a pad inside that opens what is sold there
# (hiring, the seed upgrades...); a building that grows by an upgrade of its own has
# a pad outside, by its door, that pays its next stage. (The Farm Stand, the
# Farmhouse and the Old Barn grow on their stage and restoration pads, outside too.)
# Workshops, hórreos and the Loading Bay have no inside and no pad: they are tapped.
# name, station, upgrade ("" = opens the panel), where (x, z)
UPGRADE_PADS = [
    ("UpgradePad_HutBuild", "WorkersHut", "bigger_hut", (HUT_X + 3.1, HUT_SOUTH + 1.9)),
    ("UpgradePad_Hut", "WorkersHut", "", (HUT_X, HUT_SOUTH - 1.15)),
    # (play-test 22: 0.7 m further west: it lay across the corn harvester's
    # hiring pad; the door moved west of it, so it is not in the way in)
    ("UpgradePad_SeedHutBuild", "SeedHut", "seed_hut_build", (SEED_HUT[0] + 3.4, SEED_HUT[1] + SEED_HUT_SIZE[1] / 2 + 1.9)),
    # Play-test 20: an inside pad lies against a wall, off every line the farmer
    # walks from a door to a counter, a stall or a shelf (the Seed Hut's lay in
    # the middle of the room, the barn's in its aisle, the cottage's inside its
    # door and the Farm Stand's between the fields and the till; world_check
    # measures it). The Seed Hut's: by the east wall, where its sacks stood.
    # (A low wall on the camera's side hides the half metre of floor behind it:
    # the pads keep that far from the south and east walls.)
    ("UpgradePad_SeedHut", "SeedHut", "", (SEED_HUT[0] + 2.65, SEED_HUT[1] + 1.3)),
    # (the barn's south-west corner, past its doors; the cottage's nook between
    # the hearth and its east door: the range's hood next door hides the west
    # of the room; the one cell of the market hall's shelf grid that has no shelf)
    ("UpgradePad_Barn", "OldBarn", "", (BARN[0] - BARN_SIZE[0] / 2 + 1.2, BARN[1] + BARN_SIZE[1] / 2 - 1.45)),
    ("UpgradePad_Farmhouse", "Farmhouse", "", (COTTAGE[0] + COTTAGE_SIZE[0] / 2 - 1.2, COTTAGE[1] - 0.9)),
    # Play-test 22: the Stone Mill's own, like the Workers Hut's and the
    # Warehouse's: it pays "Faster Stone Mill" (the mill was tapped for it). On the
    # grass south of the mill, beside its corn tray and off the path.
    ("UpgradePad_Mill", "StoneMillUpgrades", "stone_mill_speed", (MILL[0] - 1.25, MILL[1] + 4.75)),
    ("UpgradePad_Stand", "Counter", "", (STAND[0] + COLS_X[5], STAND[1] + ROWS_Z[2] - 0.6)),
]


def station_at(base, off):
    """World (x, z) of a point given in a building's frame (Godot's yaw)."""
    x, z, yaw = base
    c, s_ = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return x + off[0] * c + off[1] * s_, z - off[0] * s_ + off[1] * c


def place(target, x, z, w, d):
    return dict(target=target, pad=(x, z), fp=(w, d))


def pen(name):
    p = PEN_POS[name]
    return dict(target=P + name, pad=(p[2], p[3]), fp=(p[4] - 0.6, p[5] - 0.8))


def extras(animal, pen_name, noun, start, maximum, cost, prereq):
    """One chained pad per extra animal, inside the pen."""
    p = PEN_POS[pen_name]
    last = prereq
    for i in range(1, maximum - start + 1):
        uid = "%s_extra_%d" % (animal, i)
        pad = (p[2], p[3] + p[5] / 2 + 1.2) if pen_name != "SheepPen" else (p[2] - 2.6, p[3] + 0.2)
        if pen_name == "ChickenPen":
            pad = (pad[0] + 0.65, pad[1])      # (play-test 22: clear of the barn's upgrade pad in the corner)
        if pen_name == "PigPen":
            pad = (pad[0] - 0.65, pad[1])      # (play-test 22: clear of the pad of the barn's bin)
        unlock(uid, "Another %s" % noun, "animal", cost, {}, [last], dict(target="", pad=pad, fp=(1.6, 1.6)),
               track="side", text="Adds one more %s to the pen." % noun.lower())
        last = uid


V2 = dict(track="v2")
unlock("gate_woodlot", "Woodlot", "expansion", 1500, {}, ["block_2"], gate("GateWoodlot", -22.5, NORTH_ROW + 1.75),
       text="Twelve trees to chop for logs, and grandpa's old sawmill.", **V2)
unlock("loading_bay", "Loading Bay", "building", 1000, {"log": 10, "stone": 10}, ["helper_hut"], place(O + "PickupBay", 19.5, 20.4, 3.4, 2.2),
       text="Vehicles park here with orders. Fill one in time for bonus cash and hearts.", **V2)


def horreo(k):
    """Hórreo k (0-based): the first is on the guided path, the rest are a side track."""
    hid, cost, mats, req = HORREOS[k]
    unlock(hid, "Hórreo", "build_site" if mats else "building", cost, mats, ([HORREOS[k - 1][0]] if k > 0 else []) + req,
           place("World/Storage/Horreo%d" % (k + 1), HORREO_POS[k][0], HORREO_POS[k][1], 1.6, 1.6),
           text="A Galician granary for one kind of item, up to 80. Push items in at the east side, pull them out at the west side.",
           track="v2" if k == 0 else "side")


horreo(0)
unlock("mower", "Mower", "worker", 500, {}, ["block_3", "helper_hut"], worker(gatherer("Mower", "TallGrass", GRASS_BIN[0] + 0.2, GRASS_BIN[1] - 2.6, 1), "mower"),
       text="Cuts the tall grass and carries it to a Compost Bin (for scraps) or the Hay Baler.", **V2)
unlock("gate_quarry", "Quarry", "expansion", 4000, {}, ["seeds_corn", "gate_woodlot"], gate("GateQuarry", QUARRY_GATE_X, NORTH_ROW + 1.75),
       text="Eight rocks to mine for stone, and a kiln to repair.", **V2)
unlock("lumberjack", "Lumberjack", "worker", 3000, {}, ["restore_sawmill", "helper_hut"], worker(gatherer("Lumberjack", "Woodlot", -16.4, -26.6)),
       text="Chops the Woodlot and carries the logs to the Sawmill, the Kiln or a building site.", **V2)
unlock("delivery_van", "Delivery Van", "build_site", 6000, {"plank": 20, "stone": 10}, ["loading_bay", "restore_sawmill"], place(O + "VanBay", 25.5, 20.4, 3.4, 2.2),
       text="A second parking spot, for bigger mixed orders.", **V2)
unlock("builder", "Builder", "worker", 5000, {}, ["restore_sawmill", "helper_hut"], worker(builder("Builder", -12.85, -12.8)), hearts=2,
       text="Carries materials to the restoration site you are working on.", **V2)
unlock("quarry_worker", "Quarry Worker", "worker", 4000, {}, ["restore_kiln", "helper_hut"], worker(gatherer("QuarryWorker", "Quarry", 13.6, -20.7, 1)),
       text="Mines the Quarry and carries the stone to the Kiln or a building site.", **V2)
unlock("loader", "Loader", "worker", 6000, {}, ["delivery_van", "helper_hut"], worker(loader("Loader", 30.4, 21.0)), hearts=3,
       text="Carries stock to waiting vehicles.", **V2)
# ---- Barnyard (opened by the Old Barn)
unlock("chicken_pen", "Chicken Coop", "build_site", 2000, {"plank": 15, "stone": 10}, ["restore_old_barn"], pen("ChickenPen"),
       text="Three chickens. Give them corn and water, collect eggs.", **V2)
unlock("egg_shelf", "Egg Shelf", "shelf", 1500, {}, ["chicken_pen"], shelf("egg"), **V2)
extras("chicken", "ChickenPen", "Chicken", 3, 8, 300, "chicken_pen")
unlock("hay_baler", "Hay Baler", "build_site", 3000, {"plank": 15, "stone": 10}, ["restore_old_barn"], building("HayBaler"),
       text="Presses 3 cut grass from the tall grass into a hay bale.", **V2)
unlock("feeder_chicken", "Feeder: Chickens", "worker", 2500, {}, ["chicken_pen", "helper_hut"], worker(feeder("FeederChicken", "ChickenPen", -39.9, -0.4)),
       text="Keeps the chickens' troughs full and takes the eggs to their shelf.", **V2)
unlock("cow_pen", "Cow Barn", "build_site", 8000, {"plank": 30, "stone": 20}, ["hay_baler"], pen("CowPen"),
       text="One cow. Give her hay and water, collect milk.", **V2)
unlock("milk_shelf", "Milk Shelf", "shelf", 4000, {}, ["cow_pen"], shelf("milk"), **V2)
extras("cow", "CowPen", "Cow", 1, 4, 1500, "cow_pen")
unlock("feeder_cow", "Feeder: Cows", "worker", 2500, {}, ["cow_pen", "helper_hut"], worker(feeder("FeederCow", "CowPen", -28.5, -0.4, 1)),
       text="Keeps the cows' troughs full and takes the milk to its shelf or the Dairy.", **V2)
unlock("dairy", "Dairy", "build_site", 12000, {"brick": 30, "plank": 20}, ["cow_pen"], building("Dairy"),
       text="Turns 2 milk into cheese.", **V2)
unlock("cheese_shelf", "Cheese Shelf", "shelf", 8000, {}, ["dairy"], shelf("cheese"), **V2)
hire_runner("runner_dairy", "Runner: Dairy", 6000, ["cheese_shelf", "feeder_cow"], "RunnerDairy", B + "Dairy", -26.0, 2.6, 1, "v2")
unlock("cake_shelf", "Cake Shelf", "shelf", 12000, {}, ["bakery", "cow_pen", "chicken_pen"], shelf("cake"), requires={"cake_recipe": 1}, **V2)
unlock("pig_pen", "Pig Sty", "build_site", 15000, {"brick": 30, "plank": 20}, ["cow_pen"], pen("PigPen"),
       text="One pig. Feed it scraps or carrots, collect truffles. Compost Bins start making scraps.", **V2)
unlock("truffle_shelf", "Truffle Shelf", "shelf", 10000, {}, ["pig_pen"], shelf("truffle"), **V2)
extras("pig", "PigPen", "Pig", 1, 4, 3000, "pig_pen")
unlock("feeder_pig", "Feeder: Pigs", "worker", 2500, {}, ["pig_pen", "helper_hut"], worker(feeder("FeederPig", "PigPen", -15.2, -0.2)),
       text="Keeps the pigs' troughs full and takes the truffles to their shelf.", **V2)
# ---- Sheep Meadow (opened by the Old Footbridge)
unlock("sheep_pen", "Sheep Fold", "build_site", 25000, {"plank": 30, "stone": 20}, ["restore_river_bridge"], pen("SheepPen"), hearts=5,
       text="Two sheep. Give them hay and water, collect wool.", **V2)
unlock("wool_shelf", "Wool Shelf", "shelf", 12000, {}, ["sheep_pen"], shelf("wool"), **V2)
extras("sheep", "SheepPen", "Sheep", 2, 6, 2500, "sheep_pen")
unlock("feeder_sheep", "Feeder: Sheep", "worker", 2500, {}, ["sheep_pen", "helper_hut"], worker(feeder("FeederSheep", "SheepPen", 50.6, -7.6, 1)),
       text="Keeps the sheep's troughs full and takes the wool to the Loom or its shelf.", **V2)
unlock("loom", "Loom", "build_site", 30000, {"plank": 40, "stone": 20}, ["sheep_pen"], building("Loom"),
       text="Weaves 3 wool into cloth, in the Farmhouse's old cottage by the hearth.", **V2)
unlock("cloth_shelf", "Cloth Shelf", "shelf", 15000, {}, ["loom"], shelf("cloth"), **V2)
hire_runner("runner_loom", "Runner: Loom", 12000, ["cloth_shelf", "feeder_sheep"], "RunnerLoom", B + "Loom", COTTAGE[0] - 3.0, COTTAGE[1] + 2.0, 0, "v2")
# Play-test 3: more hórreos (listed last so the other unlock files keep their numbers).
for _k in range(1, len(HORREOS)):
    horreo(_k)

# ============================================================ land (play-test 23)
# "I want to limit the map at the beginning. Right now is too big. You should
# buy new parcels to amplify the land. A fun thing in Galicia is the 'mover
# marcos', which consists on moving the delimiters of a field to steal from
# the neighbour." Today's map, cut into parcels: the farm starts on the home
# plot (the stand, three columns of the farmland, the tall grass) and the
# rest is the neighbour's, behind boundary stones (marcos) and a wire fence,
# until it is bought at the pad where a lane meets that fence. The zones
# behind their own gates (Woodlot, Quarry, Barnyard, Sheep Meadow, station,
# harbour) are not parcels: their gates' pads stand on parcels.
HOME_W = BLOCK_X[1] - PLOT_PITCH / 2      # between the potato and the corn columns
HOME_E = BLOCK_X[3] + PLOT_PITCH / 2      # between the tomato and the kale columns
HOME_GRASS_W = -1.6                       # north of the farmland: clear of the Warehouse's east wall
HUT_E = 32.0                              # between the Workers Hut's field and the Stone Mill's
LAND_ROW_S = L3[0]                        # the workshop row's south edge (lane L3 is the farmland's)
LAND_FIELD_S = L1[0]                      # the farmland's south edge (lane L1 is the yards')
# Prices: about 20 to 25 seconds of the income of the moment the parcel is
# first needed on the plan (pacing_plan.PLAN), a little more than the pads
# round it: the plan itself is solved without the land (_solve_prices) and
# every pad keeps its price. The ten cost $1,245 together.
# id, name, rectangles (x0, z0, x1, z1), price, the parcel it is bought from,
# its pad (x, z), marco, what it says. A marco is (side of the parcel the
# stone stands on, from, to along that side, metres a push moves it), or None.
LAND = [
    ("home", "A Sementeira", [(HOME_W, LAND_ROW_S, HOME_E, SOUTH), (HOME_GRASS_W, NORTH_ROW, HOME_E, LAND_ROW_S)], 0, "", None, None, ""),
    # (with the lane in front of the Warehouse: the long field's fence ran
    # 1.7 m from its door, too narrow to walk, and both pacing bots stood
    # inside the new Warehouse for the rest of their runs)
    ("pendello", "Leira do Pendello", [(LANE_A[0], NORTH_ROW, HOME_GRASS_W, LAND_ROW_S), (LANE_A[0], LAND_ROW_S, HOME_W, L3[1])], 20, "home", (HOME_GRASS_W + 1.05, -17.5), None,
     "The neighbour's field with the old warehouse on it, where the seeds are kept."),
    ("souto", "Souto Vello", [(HOME_E, NORTH_ROW, LANE_E[1], LAND_ROW_S)], 40, "home", (HOME_E - 2.8, -18.4),
     # (pad and marco in a row along the lane's north edge: further south the
     # tall grass and the copse's first birch stand in front of a tile)
     ("w", NORTH_ROW, LAND_ROW_S, 0.4, -18.4),
     "The old copse and the field stones: the first logs and stones."),
    ("chousa", "Chousa do Medio", [(LANE_E[1], NORTH_ROW, HUT_E, LAND_FIELD_S)], 60, "souto", (LANE_E[1] - 1.05, -17.5),
     ("w", NORTH_ROW, LAND_ROW_S, 0.8, -11.0),
     "The field where the Workers Hut stood."),
    ("cortina", "Cortiña de Abaixo", [(HOME_E, LAND_ROW_S, LANE_E[1], SOUTH)], 75, "home", (HOME_E - 1.05, (L1[0] + L1[1]) / 2),
     # (on the frontage, south of the stall's floor: the stall's rails stand on the line)
     ("w", LAND_FIELD_S, SOUTH, 0.5, 19.7),
     "The field east of the stand: room for the stand to grow, and the kale beds."),
    ("veiga", "Veiga do Muíño", [(HUT_E, NORTH_ROW, EAST, LAND_FIELD_S)], 90, "chousa", (HUT_E - 1.05, 0.1),
     ("w", NORTH_ROW, LAND_FIELD_S, 0.7, -3.4),
     "The meadow by the river, with the old mill and the footbridge."),
    ("curro", "Curro do Pozo", [(HOUSE_E, LAND_FIELD_S, HOME_W, SOUTH)], 120, "home", (HOME_W + 1.05, (L1[0] + L1[1]) / 2),
     ("e", LAND_FIELD_S, SOUTH, 0.5, 19.7),
     "The yard west of the stand, with the well: room for the stand to grow, on the way to the old house."),
    # (no marco: the old house stands on the boundary)
    ("casa", "Casa Vella", [(WEST, LAND_FIELD_S, HOUSE_E, SOUTH)], 160, "curro", (HOUSE_E + 1.05, (L1[0] + L1[1]) / 2), None,
     "The old house and its garden."),
    # (its marco south of the hórreos' places, which reach the boundary)
    ("eira", "Eira dos Hórreos", [(LANE_E[1], LAND_FIELD_S, EAST, SOUTH)], 250, "cortina", (LANE_E[1] - 1.05, (L1[0] + L1[1]) / 2),
     ("w", 15.8, SOUTH, 0.8, 17.0),
     "The threshing yard: hórreos to keep the harvest, and the loading bay."),
    ("camino", "Camiño do Monte", [(WEST, NORTH_ROW, LANE_A[0], L4[1])], 30, "pendello", (LANE_A[0] + 1.05, -18.45),
     ("e", NORTH_ROW, L4[1], 1.0, -16.3),
     "The track to the Woodlot, past the old barn."),
    ("leira", "Leira Longa", [(LANE_A[0], L3[1], HOME_W, LAND_FIELD_S)], 400, "pendello", (-11.0, LAND_ROW_S - 1.15),
     ("n", LANE_A[0], HOME_W, 0.7, -8.7),
     "The long field west of yours: the potato beds."),
]
# Where the neighbour walks on a parcel that is still his (open ground, in
# the order he goes: the straight lines between them are clear).
LAND_WALK = {
    "pendello": [(-11.3, -10.5), (-11.3, -14.6), (-6.0, -17.3)],
    "souto": [(12.0, -17.4), (19.2, -17.4), (19.2, -8.0)],
    "chousa": [(30.5, -15.0), (22.5, -14.8), (23.0, -3.5), (25.0, 2.8)],
    "cortina": [(19.2, -2.0), (19.2, 5.4), (17.6, 12.0), (17.6, 17.0)],
    "veiga": [(33.3, -15.0), (33.3, -3.0), (37.5, 2.8)],
    "curro": [(-15.6, 11.5), (-12.0, 13.5), (-8.5, 19.6)],
    "casa": [(-38.0, 5.4), (-30.0, 5.4), (-24.5, 5.4)],
    "eira": [(24.5, 5.4), (38.0, 6.0), (38.0, 12.0)],
    "camino": [(-17.0, -17.5), (-28.0, -17.5), (-38.0, -17.5)],
    "leira": [(-13.1, -5.2), (-13.1, 3.4), (-6.0, 3.4)],
}
# What the neighbour grows on a parcel while it is his (x0, z0, x1, z1, crop):
# kale ("berzas"), maize ("millo") and potatoes ("patacas"), on open ground
# (where the farm's beds, its hall's wings and its hórreos will be).
_B = [(b[0], b[1], b[0] + b[2], b[1] + b[3]) for b in BEDS]      # the ten beds, in BLOCKS' order
LAND_PLOTS = {
    "cortina": [_B[7] + ("millo",), _B[9] + ("berzas",)],
    "leira": [_B[6] + ("patacas",), _B[8] + ("millo",)],
    "chousa": [(20.9, -12.6, 23.6, -4.6, "berzas"), (21.0, 2.0, 31.2, 4.0, "patacas")],
    "veiga": [(36.8, 1.7, 40.0, 4.0, "berzas")],
    "curro": [(-9.2, 7.0, -5.6, 18.0, "patacas"), (-20.4, 8.0, -16.8, 14.0, "millo")],
    "eira": [(21.0, 7.6, 26.0, 14.4, "berzas"), (29.0, 7.6, 35.4, 14.4, "millo")],
}
LAND_IDS = [l[0] for l in LAND]
# The side of the farm that no wall closes: the road. A parcel not bought yet
# is fenced along it (x0, z0, x1, z1).
LAND_OPEN = [(-10.8, SOUTH, 31.5, SOUTH)]
# Unlocks that belong to another parcel than their pad lies on.
LAND_OF = {"loading_bay": "eira"}       # (the Orders Board stands in the yard)


def land_at(x, z):
    """The parcel a point lies on ("" outside them all: a zone, the road)."""
    for l in LAND:
        for (x0, z0, x1, z1) in l[2]:
            if x0 <= x < x1 and z0 <= z < z1:
                return l[0]
    return ""


def site_pad(r):
    """World position of a restoration's pad."""
    (x, z, yaw), (ox, _oy, oz) = r[8], r[9]
    a = math.radians(yaw)
    return (x + ox * math.cos(a) + oz * math.sin(a), z - ox * math.sin(a) + oz * math.cos(a))


for _u in U:
    if _u["pad"] is None:
        continue
    _l = LAND_OF.get(_u["id"]) or land_at(*_u["pad"])
    if _l and _l != "home":
        _u["prereqs"] = _u["prereqs"] + ["land_" + _l]
# The roofed hall stands on both wings.
for _u in U:
    if _u["id"] == "stand_shop":
        _u["prereqs"] = _u["prereqs"] + ["land_curro", "land_cortina"]
for _r in RESTORATIONS:
    _l = land_at(*site_pad(_r))
    if _l and _l != "home":
        _r[3].append("land_" + _l)
# The Barnyard is entered from the old house's lane and from the long field.
SITE_POS["old_barn"][3].append("land_casa")
for (_id, _name, _rects, _price, _from, _pad, _marco, _text) in LAND[1:]:
    unlock("land_" + _id, _name, "land", _price, {}, [] if _from == "home" else ["land_" + _from],
           dict(target="", pad=_pad, fp=(1.9, 1.9)), track="land", text=_text)      # (a track of its own: no cap on the pads shown)
# What stands on a parcel waits for it too (as well as for its own unlock).
for _k in list(GATED):
    if _k.startswith("World/Bins/"):
        _b = [b for b in BINS if b[0] == _k.split("/")[-1]][0]
        _l = land_at(_b[1], _b[2])
        if _l and _l != "home":
            GATED[_k] += ",land_" + _l
for _b in BINS:
    _l = land_at(_b[1], _b[2])
    if not _b[4] and _l and _l != "home":
        GATED["World/Bins/" + _b[0]] = "land_" + _l
GATED[G + "GateBarnyard"] += ",land_leira"
GATED[G + "GateBarnyardSouth"] += ",land_casa"

# Where the carrot seed is sold until the Warehouse's field is bought: at the
# back of the stand, in its west corner (the farmer starts beside it).
SEED_CART = (STAND[0] - 5.9, STAND[1] - 4.2)

# The Farm Journal: kind, target, count, reward, text
GOALS = [
    # Play-test 8: the tutorial. Buy the first block with the money the farm
    # starts with, plant carrots, stock the market; then the first customer
    # comes, and serving them ends the tutorial (no customers before that).
    # Play-test 14: the block starts wild, so the tutorial goes through the
    # whole farming cycle first (play-test 5's steps, from the tall grass on).
    ("unlock", "block_1", 1, 5, "Buy Farm Block 1"),
    ("produce", "cut_grass", 3, 5, "Cut 3 tall grass"),
    ("produce", "scraps", 3, 5, "Compost it: get 3 scraps"),
    ("counter", "dug", 3, 5, "Dig 3 wild cells"),
    ("counter", "composted", 3, 5, "Add scraps to 3 dug cells"),
    ("counter", "planted", 3, 5, "Plant 3 carrot seeds"),
    ("counter", "stocked", 3, 5, "Stock 3 carrots in the market"),
    ("counter", "served", 1, 10, "Serve your first customer"),
    ("unlock", "block_2", 1, 15, "Buy Farm Block 2"),
    # Play-test 23: the land is bought parcel by parcel, each one just before
    # what stands on it is asked for.
    ("unlock", "land_pendello", 1, 10, "Buy the Warehouse's field: Leira do Pendello"),
    ("unlock", "seeds_corn", 1, 25, "Buy corn seeds in the Warehouse"),
    ("unlock", "corn_shelf", 1, 30, "Set up the corn shelf"),
    # Play-test 19: the two huts are goals of their own (the hiring goal only
    # said "first build the Workers Hut", and nothing led to the Seed Hut).
    # Play-test 20: the huts take logs and stone: where those come from, first.
    ("unlock", "land_souto", 1, 15, "Buy the old copse: Souto Vello"),
    ("produce", "log", 3, 15, "Chop 3 logs in the Old Copse"),
    ("produce", "stone", 3, 15, "Break 3 stones from the Field Stones"),
    ("unlock", "seed_hut", 1, 30, "Build the Warehouse"),
    ("unlock", "land_chousa", 1, 20, "Buy the Workers Hut's field: Chousa do Medio"),
    ("counter", "marcos_moved", 1, 25, "Move a marco: push the neighbour's stone into his field"),
    ("unlock", "helper_hut", 1, 30, "Build the Workers Hut"),
    ("unlock", "harvester_carrot_1", 1, 40, "Hire a carrot harvester (Workers Hut)"),
    ("unlock", "land_cortina", 1, 30, "Buy the field east of the stand: Cortiña de Abaixo"),
    ("unlock", "cashier", 1, 40, "Hire a cashier (Workers Hut)"),
    ("upgrade", "stand_level", 3, 30, "Raise the Farm Stand to level 3"),
    # Play-test 19: a shelf is made bigger from its card.
    ("counter", "shelf_enlarged", 1, 40, "Make a shelf bigger: tap it"),
    ("unlock", "stand_stall", 1, 60, "Build the Farm Stall"),
    ("unlock", "land_veiga", 1, 40, "Buy the mill's meadow: Veiga do Muíño"),
    ("unlock", "stone_mill", 1, 60, "Build the Stone Mill"),
    # Play-test 5: every new product gets its shelf before the next big step
    # (a block of tomatoes with nowhere to sell them earns nothing).
    ("unlock", "flour_shelf", 1, 40, "Set up the flour shelf"),
    ("unlock", "seeds_tomato", 1, 150, "Buy tomato seeds in the Warehouse"),
    ("unlock", "tomato_shelf", 1, 80, "Set up the tomato shelf"),
    ("unlock", "land_curro", 1, 50, "Buy the yard west of the stand: Curro do Pozo"),
    ("unlock", "land_casa", 1, 60, "Buy the old house: Casa Vella"),
    ("unlock", "house_kitchen", 1, 150, "Build the Farmhouse Kitchen"),      # play-test 6: the range's room
    ("unlock", "sauce_kitchen", 1, 250, "Build the Sauce Kitchen"),
    ("unlock", "sauce_shelf", 1, 120, "Set up the sauce shelf"),
    ("unlock", "gardener_1", 1, 150, "Hire a gardener (Workers Hut)"),
    ("unlock", "land_camino", 1, 15, "Buy the track to the Woodlot: Camiño do Monte"),
    ("unlock", "gate_woodlot", 1, 300, "Open the Woodlot"),
    ("produce", "log", 12, 150, "Chop logs"),
    # Play-test 19: the first building stage paid on the pad by a door.
    ("upgrade", "seed_hut_build", 1, 150, "Mend the Warehouse: the pad by its door"),
    ("restore", "sawmill", 1, 300, "Restore the Sawmill shack"),
    ("produce", "plank", 20, 200, "Saw planks"),
    ("unlock", "land_eira", 1, 100, "Buy the threshing yard: Eira dos Hórreos"),
    ("unlock", "loading_bay", 1, 200, "Build the Loading Bay"),
    ("order", "pickup", 1, 300, "Fill a pickup order"),
    ("unlock", "horreo_1", 1, 150, "Build a hórreo"),
    ("unlock", "gate_quarry", 1, 300, "Open the Quarry"),
    ("restore", "kiln", 1, 500, "Restore the Brick Kiln"),
    ("produce", "brick", 15, 400, "Fire bricks"),
    ("unlock", "land_leira", 1, 150, "Buy the long field: Leira Longa"),
    ("unlock", "seeds_potato", 1, 1500, "Buy seed potatoes in the Warehouse"),
    ("unlock", "potato_shelf", 1, 400, "Set up the potato shelf"),
    # Review of December 2026: the stall's six places are full now. The journal
    # leads to the Farm Shop, and every product gets a goal for its shelf (it
    # asked for seven of the seventeen, and never for the Shop or the Warehouse).
    ("upgrade", "stand_level", 5, 400, "Raise the Farm Stand to level 5"),
    ("unlock", "stand_shop", 1, 800, "Build the Farm Shop"),
    ("unlock", "house_bakehouse", 1, 1000, "Build the Bakehouse"),            # play-test 6: the oven's room
    ("unlock", "bakery", 1, 2000, "Build the Bakery"),
    ("unlock", "bread_shelf", 1, 500, "Set up the bread shelf"),
    ("upgrade", "empanada_recipe", 1, 800, "Learn the empanada recipe"),
    ("unlock", "empanada_shelf", 1, 500, "Set up the empanada shelf"),
    # Review of December 2026: kale and caldo end the main line, before
    # the animals (they were the journal's last goals, after a $30,000 Loom,
    # while their prices are the main line's). The Farmhouse comes before the
    # Caldo Room, which stands on its works.
    ("unlock", "seeds_kale", 1, 1500, "Buy kale seeds in the Warehouse"),
    ("unlock", "kale_shelf", 1, 800, "Set up the kale shelf"),
    ("restore", "farmhouse", 1, 2000, "Restore the Farmhouse"),
    ("unlock", "house_caldo_room", 1, 1500, "Build the Caldo Room"),              # play-test 7: the stove's room
    ("unlock", "caldo_pot", 1, 2000, "Build the Caldo Pot"),
    ("unlock", "caldo_shelf", 1, 800, "Set up the caldo shelf"),
    ("restore", "old_barn", 1, 1000, "Restore the Old Barn"),
    ("unlock", "chicken_pen", 1, 500, "Build the Chicken Coop"),
    ("upgrade", "stand_level", 7, 1000, "Raise the Farm Stand to level 7"),
    ("unlock", "stand_store", 1, 2000, "Build the Country Store"),
    ("unlock", "egg_shelf", 1, 800, "Set up the egg shelf"),
    ("produce", "egg", 20, 500, "Collect eggs"),
    ("unlock", "hay_baler", 1, 500, "Build the Hay Baler"),
    ("unlock", "cow_pen", 1, 1000, "Build the Cow Barn"),
    ("unlock", "milk_shelf", 1, 1000, "Set up the milk shelf"),
    ("produce", "milk", 15, 800, "Collect milk"),
    ("unlock", "dairy", 1, 2000, "Build the Dairy"),
    ("unlock", "cheese_shelf", 1, 1500, "Set up the cheese shelf"),
    ("unlock", "delivery_van", 1, 1500, "Build the Delivery Van"),
    ("order", "van", 2, 1500, "Fill delivery van orders"),
    ("restore", "river_bridge", 1, 2000, "Rebuild the Old Footbridge"),
    ("unlock", "pig_pen", 1, 2000, "Build the Pig Sty"),
    ("unlock", "truffle_shelf", 1, 2000, "Set up the truffle shelf"),
    ("produce", "truffle", 5, 2000, "Find truffles"),
    ("unlock", "sheep_pen", 1, 3000, "Build the Sheep Fold"),
    ("unlock", "wool_shelf", 1, 2500, "Set up the wool shelf"),
    ("unlock", "loom", 1, 3000, "Build the Loom"),
    ("produce", "cloth", 10, 3000, "Weave cloth"),
    ("unlock", "cloth_shelf", 1, 3000, "Set up the cloth shelf"),
    ("restore", "windmill", 1, 4000, "Raise the Cruceiro again"),
    ("upgrade", "cake_recipe", 1, 3000, "Learn the cake recipe"),
    ("unlock", "cake_shelf", 1, 3000, "Set up the cake shelf"),
    ("restore", "train_station", 1, 10000, "Restore the Train Station"),
]
BUILDING_INFO = {
    "stone_mill": ("Stone Mill", "mill_speed_mult"), "sauce_kitchen": ("Sauce Kitchen", "sauce_kitchen_speed_mult"), "bakery": ("Bakery", "bakery_speed_mult"),
    "caldo_pot": ("Caldo Pot", "caldo_pot_speed_mult"), "sawmill": ("Sawmill", "sawmill_speed_mult"), "kiln": ("Brick Kiln", "kiln_speed_mult"),
    "well": ("Well", "well_speed_mult"), "hay_baler": ("Hay Baler", "hay_baler_speed_mult"),
    "dairy": ("Dairy", "dairy_speed_mult"), "loom": ("Loom", "loom_speed_mult"),
}

# v5 (7.1): production chains. id, name, products, requires, steps [(name, cover ids)], nodes, place.
# A step is covered by any one of its ids (an unlock, or "upgrade:<id>").
WATER = ("Water", ["upgrade:water_pump"])
CHAINS = [
    ("carrot", "Carrots", ["carrot"], "", [("Harvest and deliver", ["harvester_carrot_1"])],
     [F + "Block1", S + "Carrot"], F + "Block1"),
    ("corn", "Corn and flour", ["corn", "flour"], "seeds_corn",
     [("Harvest and deliver", ["harvester_corn_1"]), ("Flour to the shelf", ["carrier_flour_shelf"])],
     [F + "Block3", S + "Corn", B + "StoneMill", S + "Flour"], F + "Block3"),
    ("tomato", "Tomatoes and sauce", ["tomato", "sauce"], "seeds_tomato",
     [("Harvest and deliver", ["harvester_tomato_1"]), ("Sauce to the shelf", ["carrier_sauce_shelf"])],
     [F + "Block4", S + "Tomato", B + "SauceKitchen", S + "Sauce"], F + "Block4"),
    ("potato", "Potatoes and the Bakery", ["potato", "bread", "empanada"], "seeds_potato",
     [("Harvest and deliver", ["harvester_potato_1"]), ("Baking to the shelves", ["carrier_bread_shelf"])],
     [F + "Block6", S + "Potato", B + "Bakery", S + "Bread", S + "Empanada", S + "Cake"], F + "Block6"),
    ("kale", "Kale and caldo", ["kale", "caldo"], "seeds_kale",
     [("Harvest and deliver", ["harvester_kale_1"]), ("Caldo to the shelf", ["carrier_caldo_shelf"])],
     [F + "Block7", S + "Kale", B + "CaldoPot", S + "Caldo"], F + "Block7"),
    ("wood", "Logs and planks", ["log", "plank"], "gate_woodlot", [("Chop and deliver", ["lumberjack"])],
     ["World/Gather/Woodlot", B + "Sawmill"], B + "Sawmill"),
    ("stone", "Stone and bricks", ["stone", "brick"], "gate_quarry", [("Mine and deliver", ["quarry_worker"])],
     ["World/Gather/Quarry", B + "Kiln"], B + "Kiln"),
    ("egg", "Eggs", ["egg"], "chicken_pen", [("Feed and collect", ["feeder_chicken"]), WATER],
     [P + "ChickenPen", S + "Egg"], P + "ChickenPen"),
    ("milk", "Milk and cheese", ["hay", "milk", "cheese"], "cow_pen",
     [("Feed and collect", ["feeder_cow"]), WATER, ("Cheese to the shelf", ["runner_dairy"])],
     [P + "CowPen", S + "Milk", B + "HayBaler", B + "Dairy", S + "Cheese"], P + "CowPen"),
    ("truffle", "Truffles", ["truffle"], "pig_pen", [("Feed and collect", ["feeder_pig"]), WATER],
     [P + "PigPen", S + "Truffle"], P + "PigPen"),
    ("wool", "Wool and cloth", ["wool", "cloth"], "sheep_pen",
     [("Feed and collect", ["feeder_sheep"]), WATER, ("Cloth to the shelf", ["runner_loom"])],
     [P + "SheepPen", S + "Wool", B + "Loom", S + "Cloth"], P + "SheepPen"),
]

# v5 (8.1): the railway along the north edge (scenery). Play-test 2: it runs
# clear of the north fence (z -28); the harbour is a project now (RESTORATIONS).
RAIL_Z = -31.0
RAIL_RECT = (-130.0, RAIL_Z - 1.6, 280.0, 3.2)

# v5 (8.5): achievements. group, id, name, condition, kind, param, target, reward, icon.
# Reward: "cash" | ("hearts", n) | ("cosmetic", id, name).
ACHIEVEMENTS = [
    ("First steps", "first_harvest", "First Harvest", "Harvest your first carrot", "produced", "carrot", 1, "cash", "carrot"),
    ("First steps", "open_for_business", "Open for Business", "Make your first sale", "sold_any", "", 1, "cash", "coin"),
    ("First steps", "green_thumb", "Green Thumb", "Plant your first seeds", "counter", "planted", 1, "cash", "leaf"),
    ("First steps", "helping_hands", "Helping Hands", "Hire your first helper", "helpers", "", 1, ("hearts", 1), "heart"),
    ("First steps", "tidy_farmer", "Tidy Farmer", "Use a Compost Bin", "counter", "binned", 1, "cash", "leaf"),
    ("Growing", "golden_acres", "Golden Grain", "Buy corn seeds", "unlock", "seeds_corn", 1, "cash", "corn"),
    ("Growing", "five_crops", "Five Crops", "Unlock all 5 crops", "crops", "", 5, ("hearts", 2), "heart"),
    ("Growing", "full_field", "Full Field", "Plant every cell of a farm block", "fields_full", "", 1, "cash", "leaf"),
    ("Growing", "every_tile", "Every Block", "Own all ten farm blocks with every cell planted", "fields_full", "", 0, ("cosmetic", "flower_straw", "Straw hat with a flower"), "star"),
    ("Growing", "lucky_find", "Lucky Find", "Harvest a golden crop", "counter", "golden", 1, "cash", "star"),
    ("Growing", "in_the_flow", "In the Flow", "Reach a 20 harvest combo", "counter", "combo_best", 20, "cash", "star"),
    ("Market", "stand_to_stall", "Stand to Stall", "Build the Farm Stall", "unlock", "stand_stall", 1, "cash", "coin"),
    ("Market", "country_store", "Country Store", "Build the Country Store", "unlock", "stand_store", 1, ("cosmetic", "awning_colour", "Shop awning colour choice"), "star"),
    ("Market", "big_basket", "Big Basket", "Serve one customer buying 25 items or more", "counter", "big_basket", 1, "cash", "coin"),
    ("Market", "tip_jar", "Tip Jar", "Earn 100 tips", "counter", "tips", 100, ("hearts", 2), "heart"),
    ("Market", "busy_day", "Busy Day", "Reach the busiest market mood of your pace", "busy_top", "", 1, "cash", "coin"),
    ("Market", "first_star", "First Star", "Earn any bronze product star", "star_any", "1", 1, "cash", "star"),
    ("Market", "gold_standard", "Gold Standard", "Earn a gold star on any product", "star_any", "3", 1, ("hearts", 3), "heart"),
    ("Market", "prize_produce", "Prize Produce", "Earn a gold star on every product", "star_all", "", 0, ("cosmetic", "rosette", "Blue-ribbon rosette for the farmer"), "star"),
    ("Animals", "cluck_cluck", "Cluck Cluck", "Collect your first egg", "produced", "egg", 1, "cash", "egg"),
    ("Animals", "full_barnyard", "Full Barnyard", "Fill every pen to its maximum animals", "pens_full", "", 0, ("hearts", 3), "heart"),
    ("Animals", "truffle_hunter", "Truffle Hunter", "Collect 100 truffles", "produced", "truffle", 100, "cash", "truffle"),
    ("Animals", "spun_gold", "Spun Gold", "Make your first cloth", "produced", "cloth", 1, "cash", "cloth"),
    ("Builders", "fixer_upper", "Fixer-Upper", "Finish your first restoration", "restorations", "", 1, ("hearts", 2), "heart"),
    ("Builders", "barn_raiser", "Barn Raiser", "Restore the Old Barn", "unlock", "restore_old_barn", 1, "cash", "coin"),
    ("Builders", "wind_in_the_sails", "The Cross at the Crossroads", "Raise the Cruceiro again", "unlock", "restore_windmill", 1, "cash", "coin"),
    ("Builders", "home_sweet_home", "Home Sweet Home", "Restore the Farmhouse", "unlock", "restore_farmhouse", 1, ("hearts", 3), "heart"),
    ("Builders", "grand_home", "Grand Home", "Build the Grand Farmhouse", "unlock", "farmhouse_grand", 1, ("cosmetic", "weather_vane", "Weather vane decoration"), "star"),
    ("Builders", "all_aboard", "All Aboard", "Restore the Train Station", "unlock", "restore_train_station", 1, ("cosmetic", "conductor", "Conductor's cap"), "star"),
    ("Automation", "hands_off", "Hands Off", "Make your first chain mature", "chains", "", 1, "cash", "coin"),
    ("Automation", "clockwork_farm", "Clockwork Farm", "Make every chain mature", "chains", "", 0, ("cosmetic", "golden_can", "Golden watering can decoration"), "star"),
    ("Orders", "first_delivery", "First Delivery", "Fill your first vehicle order", "orders", "", 1, "cash", "coin"),
    ("Orders", "fleet_favourite", "Fleet Favourite", "Fill 50 vehicle orders", "orders", "", 50, ("hearts", 3), "heart"),
    ("On the move", "coin_collector", "Coin Collector", "Pick up 500 trail coins", "counter", "trail_coins", 500, "cash", "coin"),
    ("On the move", "pass_it_on", "Pass It On", "Hand over 500 items without stopping", "counter", "pass_items", 500, "cash", "coin"),
    ("On the move", "good_shepherd", "Good Shepherd", "Send 20 lost animals home", "counter", "lost_animals", 20, "cash", "heart"),
]
assert len(ACHIEVEMENTS) == 36

# Objects owned from the start (no unlock id).
PREPLACED_TARGETS = {S + "Carrot"}      # play-test 8: Block1 is bought on its pad
# The areas of the master map (Section 8.2) with a point in each, used by the
# layout test: areas must keep their west-east and north-south order.
# name: (x, z, column west-to-east, row north-to-south); 0 = not compared on that axis.
MAP_AREAS = {
    "woodlot": (-33.75, -23.4, 1, 1), "sawmill": (-19.0, -24.3, 2, 1), "quarry": (5.95, -23.8, 3, 1), "kiln": (16.5, -24.0, 4, 1),
    "train_station": (35.5, -24.6, 5, 0),
    "barnyard": (BARN[0], BARN[1], 1, 2), "seed_hut": (SEED_HUT[0], WORKSHOP_Z, 2, 2),
    "windmill": (PLOT_X[0], WORKSHOP_Z, 3, 2),
    "workers_hut": (HUT[0], HUT[1], 5, 2), "stone_mill": (MILL[0], MILL[1], 6, 2),
    "sheep_meadow": (56.5, -5.5, 7, 2),
    "block_7": (PLOT_X[3], 2.4, 1, 3), "block_3": (PLOT_X[1], 2.4, 2, 3), "block_1": (PLOT_X[0], 2.4, 3, 3),
    "block_4": (PLOT_X[2], 2.4, 4, 3), "block_8": (PLOT_X[4], 2.4, 5, 3), "horreos": (HORREO_POS[0][0], HORREO_POS[0][1], 6, 3),
    "farmhouse": (FARMHOUSE[0], FARMHOUSE[1], 1, 4), "farm_stand": (STAND[0], STAND[1], 2, 4), "loading_bay": (19.5, ROAD_N + 1.3, 3, 4),
}
DECOR_V2 = [
    # east of the farmland: an orchard corner around the Workers Hut and the water mill
    ("tree", 24.0, -13.6, 0, 1.1), ("tree", 31.4, -14.4, 0, 1.0),
    ("bush", 24.2, -3.6, 0, 0.9), ("bush", 39.6, -2.6, 0, 1.0), ("flowers", 31.6, -4.2, 0, 1.2), ("hay_bale", 27.6, -16.0, 15, 1.0),
    # north row
    ("pine", -25.6, -26.6, 0, 1.1), ("bush", -40.6, -27.0, 0, 0.9), ("pine", -12.4, -26.6, 0, 1.0), ("bush", -9.6, -20.4, 0, 0.9),
    ("pine", 23.4, -26.5, 0, 1.1), ("bush", 26.6, -21.2, 0, 1.0), ("flowers", 38.6, -21.0, 0, 1.2), ("barrel", 20.8, -26.8, 15, 1.0),
    ("bush", 38.8, -26.0, 0, 0.9), ("pine", 27.0, -26.4, 0, 1.0), ("flowers", 34.4, -21.4, 0, 1.1),
    # barnyard and home
    ("hay_bale", -24.6, -3.4, -10, 1.0), ("hay_bale", -39.2, -2.9, 25, 0.9), ("hay_bale", -36.0, 2.2, 40, 1.0),
    ("flowers", -20.6, 20.4, 0, 1.2),
    ("tree", 38.6, 18.8, 0, 1.0), ("bush", 36.0, 19.4, 0, 0.9), ("barrel", 24.6, 17.0, 0, 1.0), ("hay_bale", 38.6, 16.6, 20, 1.0),
    ("flowers", 39.4, 2.6, 0, 1.1),
    # the far bank of the river. (Play-test 22: its five still sheep, "seen long
    # before the bridge is rebuilt", are gone: in the meadow's shade they read
    # as bushes shaped like sheep, beside the fold's real ones.)
    ("tree", 66.0, 0.9, 0, 1.2), ("tree", 49.2, -10.6, 0, 1.1), ("flowers", 62.4, 5.2, 0, 1.3), ("bush", 65.2, -3.4, 0, 1.0),
    # Play-test 5: the sheep's own cabin, in the meadow's north-east corner.
    ("sheep_cabin", 62.4, -9.6, 0, 1.0),
    # where the road leaves the farm
    ("bollard", WEST - 0.3, ROAD_N + 0.3, 0, 1.0), ("bollard", WEST - 0.3, ROAD_S - 0.3, 0, 1.0),
    ("stone_bridge", STONE_BRIDGE[0], STONE_BRIDGE[1], 0, 1.0),
]
DECOR = [
    ("flower_pot", STAND[0] + 12.4, L1[1] + 0.6, 0, 1.0), ("flower_pot", STAND[0] + 2.8, STAND[1] + 6.9, 0, 1.0),
    ("flower_pot", STAND[0] - 2.8, STAND[1] + 6.9, 0, 1.0), ("sign", STAND[0] + 6.4, STAND[1] + 7.6, 0, 1.0), ("barrel", STAND[0] + 10.6, STAND[1] + 7.2, 10, 1.0),
]

# ============================================================ writers
def gdict(d):
    return "{" + ", ".join('"%s": %s' % (k, gval(v)) for k, v in d.items()) + "}"


def gval(v):
    if isinstance(v, dict):
        return gdict(v)
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, list):
        return "[%s]" % ", ".join(gval(x) for x in v)
    return num(v)


def names(ids):
    return "Array[StringName]([%s])" % ", ".join('&"%s"' % i for i in ids)


def resource(rel, cls, script, ext, body):
    """Writes a .tres; ext = [(type, path)], referenced as ExtResource("2"), ("3")..."""
    lines = ['[ext_resource type="Script" path="res://scripts/data/%s" id="1"]' % script]
    for i, (kind, path) in enumerate(ext):
        lines.append('[ext_resource type="%s" path="res://%s" id="%d"]' % (kind, path, i + 2))
    write(rel, '[gd_resource type="Resource" script_class="%s" load_steps=%d format=3]\n\n%s\n\n[resource]\nscript = ExtResource("1")\n%s\n'
          % (cls, len(lines) + 1, "\n".join(lines), "\n".join(body)))


def clean(rel, suffix=".tres"):
    """Empties a folder this script owns, so files of removed ids do not linger."""
    path = os.path.join(ROOT, rel)
    if os.path.isdir(path):
        for name in os.listdir(path):
            if name.endswith(suffix):
                os.remove(os.path.join(path, name))


def gen_data():
    plan = _solve_prices()
    if "--plan" in sys.argv:
        print("planned purchase moments (cheapest-first against the measured income):")
        for uid, t_want in pacing_plan.PLAN:
            got = plan.get(uid)
            cost = next(u["cost"] for u in U if u["id"] == uid)
            print("  %-26s $%-6d planned %2d:%02d  model %s" % (uid, cost, t_want // 60, t_want % 60,
                  "%2d:%02d" % (int(got) // 60, int(got) % 60) if got is not None else "never"))
    for folder in ("unlocks", "upgrades", "goals"):
        clean("worlds/green_valley/data/" + folder)
    for (iid, name, h, price) in ITEMS:
        icon = "art/icons/%s.png" % iid
        ext = ['[ext_resource type="Script" path="res://scripts/data/item_data.gd" id="1"]',
               '[ext_resource type="PackedScene" path="res://scenes/items/item_%s.tscn" id="2"]' % iid]
        body = ['script = ExtResource("1")', 'id = &"%s"' % iid, 'display_name = "%s"' % name]
        if exists(icon):
            ext.append('[ext_resource type="Texture2D" path="res://%s" id="3"]' % icon)
            body.append('icon = ExtResource("3")')
        cat, sellable, text = ITEM_META[iid]
        body += ['scene = ExtResource("2")', "stack_height = %s" % num(h), "base_price = %d" % price,
                 'description = "%s"' % text, "sellable = %s" % num(sellable), 'category = &"%s"' % cat]
        write("data/items/%s.tres" % iid,
              '[gd_resource type="Resource" script_class="ItemData" load_steps=%d format=3]\n\n%s\n\n[resource]\n%s\n'
              % (len(ext) + 1, "\n".join(ext), "\n".join(body)))
    for (cid, grow, start_tiles, max_tiles, first_cost, milestones) in CROPS:
        write("worlds/green_valley/data/crops/%s.tres" % cid, """[gd_resource type="Resource" script_class="CropData" load_steps=5 format=3]

[ext_resource type="Script" path="res://scripts/data/crop_data.gd" id="1"]
[ext_resource type="Resource" path="res://data/items/%s.tres" id="2"]
[ext_resource type="PackedScene" path="res://scenes/farm/crops/crop_%s.tscn" id="3"]
[ext_resource type="PackedScene" path="res://scenes/farm/crops/%s.tscn" id="4"]

[resource]
script = ExtResource("1")
id = &"%s"
item = ExtResource("2")
grow_time_s = %s
ripe_scene = ExtResource("3")
sprout_scene = ExtResource("4")
description = "%s"
start_tiles = %d
max_tiles = %d
first_tile_cost = %d
tile_growth = %s
free_tiles = %d
milestone_costs = {%s}
""" % (cid, cid, SPROUT_MODELS.get(cid, "crop_sprout"), cid, num(grow), CROP_TEXT[cid], start_tiles, max_tiles, first_cost, num(TILE_GROWTH), FREE_TILES.get(cid, 0),
       ", ".join("%d: %s" % (k, gdict(v)) for k, v in milestones.items())))
    for (rid, inputs, out, cycle, icap, ocap) in RECIPES:
        write("worlds/green_valley/data/recipes/%s.tres" % rid, """[gd_resource type="Resource" script_class="RecipeData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/data/recipe_data.gd" id="1"]
[ext_resource type="Resource" path="res://data/items/%s.tres" id="2"]

[resource]
script = ExtResource("1")
id = &"%s"
inputs = %s
output = ExtResource("2")
output_count = %d
cycle_time_s = %s
input_cap = %d
output_cap = %d
description = "%s"
""" % (out, rid, gdict(inputs), RECIPE_COUNT.get(rid, 1), num(round(cycle * RECIPE_SLOW, 2)), icap, ocap, RECIPE_TEXT[rid]))
    for i, u in enumerate(U):
        prereqs = ", ".join('&"%s"' % p for p in u["prereqs"])
        write("worlds/green_valley/data/unlocks/%02d_%s.tres" % (i, u["id"]), """[gd_resource type="Resource" script_class="UnlockData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/data/unlock_data.gd" id="1"]

[resource]
script = ExtResource("1")
id = &"%s"
display_name = "%s"
kind = &"%s"
order = %d
money_cost = %d
material_costs = %s
prerequisites = Array[StringName]([%s])
target_node = NodePath("%s")
heart_cost = %d
track = &"%s"
description = "%s"
stat_effects = %s
requires_upgrade = %s
stage_group = &"%s"
""" % (u["id"], u["name"], u["kind"], i, u["cost"], gdict(u["mats"]), prereqs, u["target"], u["hearts"], u["track"], u["text"],
       gdict(u["effects"]), gdict(u["requires_upgrade"]), u["group"]))
    for i, (uid, tab, name, icon_model, max_level, base, growth, stat, effect, extra, text, early) in enumerate(UPGRADES):
        icon = "art/icons/%s.png" % icon_model
        ext = ['[ext_resource type="Script" path="res://scripts/data/upgrade_data.gd" id="1"]']
        body = ['script = ExtResource("1")', 'id = &"%s"' % uid, 'tab = "%s"' % tab, 'display_name = "%s"' % name]
        if exists(icon):
            ext.append('[ext_resource type="Texture2D" path="res://%s" id="2"]' % icon)
            body.append('icon = ExtResource("2")')
        body += ["order = %d" % i, "max_level = %d" % max_level, "base_cost = %d" % base, "growth = %s" % num(growth),
                 'stat_key = "%s"' % stat, "effect_per_level = %s" % num(effect), "extra_effects = %s" % gdict(extra),
                 'effect_text = "%s"' % text, "material_costs = %s" % gdict(UPGRADE_MATS.get(uid, {})),
                 "material_levels = [%s]" % ", ".join(gdict(m) for m in UPGRADE_MAT_LEVELS.get(uid, [])),
                 'description = "%s"' % UPGRADE_TEXT[uid],
                 "early_costs = PackedInt32Array(%s)" % ", ".join(str(c) for c in pacing_plan.early_costs(uid, early)),
                 'requires = &"%s"' % pacing_plan.UPGRADE_REQUIRES.get(uid, ""),
                 "building = %s" % ("true" if uid in BUILDING_UPGRADES else "false"),
                 'cap_stat = "%s"' % UPGRADE_CAPS.get(uid, ""),
                 "also_requires = Array[StringName]([%s])" % ", ".join('&"%s"' % x for x in UPGRADE_ALSO_REQUIRES.get(uid, []))]
        write("worlds/green_valley/data/upgrades/%s.tres" % uid,
              '[gd_resource type="Resource" script_class="UpgradeData" load_steps=%d format=3]\n\n%s\n\n[resource]\n%s\n'
              % (len(ext) + 1, "\n".join(ext), "\n".join(body)))


def gen_chains():
    clean("worlds/green_valley/data/chains")
    for i, (cid, name, items, requires, steps, nodes, place_path) in enumerate(CHAINS):
        resource("worlds/green_valley/data/chains/%02d_%s.tres" % (i, cid), "ChainData", "chain_data.gd", [], [
            'id = &"%s"' % cid, 'display_name = "%s"' % name, "items = " + names(items), 'requires = &"%s"' % requires,
            "step_names = PackedStringArray(%s)" % ", ".join('"%s"' % s[0] for s in steps),
            "step_covers = PackedStringArray(%s)" % ", ".join('"%s"' % "|".join(s[1]) for s in steps),
            "nodes = Array[NodePath]([%s])" % ", ".join('NodePath("%s")' % n for n in nodes),
            'place = NodePath("%s")' % place_path])


def gen_achievements():
    clean("worlds/green_valley/data/achievements")
    for i, (group, aid, name, cond, kind, param, target, reward, icon) in enumerate(ACHIEVEMENTS):
        body = ['id = &"%s"' % aid, 'group = "%s"' % group, 'display_name = "%s"' % name, 'condition = "%s"' % cond,
                'kind = &"%s"' % kind, 'param = &"%s"' % param, "target = %d" % target, 'icon = "%s"' % icon]
        if reward == "cash":
            body.append('reward_kind = &"cash"')
        elif reward[0] == "hearts":
            body += ['reward_kind = &"hearts"', "reward_amount = %d" % reward[1]]
        else:
            body += ['reward_kind = &"cosmetic"', 'reward_id = &"%s"' % reward[1], 'reward_text = "%s"' % reward[2]]
        resource("worlds/green_valley/data/achievements/%02d_%s.tres" % (i, aid), "AchievementData", "achievement_data.gd", [], body)


def gen_carriers():
    clean("worlds/green_valley/data/carriers")
    for tier, (cid, name, items, types, level, weight, model, pile) in enumerate(CARRIERS):
        ext = []
        body = ['id = &"%s"' % cid, 'display_name = "%s"' % name, "tier = %d" % tier, "items_min = %d" % items[0], "items_max = %d" % items[1],
                "types_min = %d" % types[0], "types_max = %d" % types[1], "unlock_stand_level = %d" % level, "mix_weight = %s" % num(float(weight))]
        if model:
            model_scene("scenes/customers/%s.tscn" % model, camel(model), model)
            ext.append(("PackedScene", "scenes/customers/%s.tscn" % model))
            body.append('prop_scene = ExtResource("2")')
            if cid == "basket":
                body += ["prop_offset = Vector3(0.34, 0.62, 0.3)", "load_offset = Vector3(0.34, 0.74, 0.3)"]
            elif cid == "trolley":
                body += ["prop_offset = Vector3(0, 0, 0.95)", "load_offset = Vector3(0, 0.36, 0.95)"]
            elif cid == "cart":
                body += ["prop_offset = Vector3(0, 0, 1.45)", "load_offset = Vector3(0, 0.42, 1.45)"]
            else:
                body += ["prop_offset = Vector3(0, 0, 1.3)", "load_offset = Vector3(0, 0.48, 1.85)"]
        if pile:
            body.append("pile = true")
        resource("worlds/green_valley/data/carriers/%d_%s.tres" % (tier, cid), "CarrierData", "carrier_data.gd", ext, body)


def gen_data_v2():
    for (aid, name, feed, product, cycle, start, maximum, pen_cost, extra_cost, sound, text) in ANIMALS:
        resource("worlds/green_valley/data/animals/%s.tres" % aid, "AnimalData", "animal_data.gd", [("Resource", "data/items/%s.tres" % product)], [
            'id = &"%s"' % aid, 'display_name = "%s"' % name, 'description = "%s"' % text, "feed_items = %s" % names(feed),
            'product = ExtResource("2")', "cycle_s = %s" % num(cycle), "start_count = %d" % start, "max_count = %d" % maximum,
            "extra_cost = %d" % extra_cost, "pen_cost = %d" % pen_cost, 'model = "animal_%s"' % aid, 'sound = "%s"' % sound])
    for (nid, name, item, count, interval, regrow, model, depleted, sound, text) in RESOURCE_NODES:
        soft = [("solid", "false")] if nid in SOFT_NODES else []
        resource("worlds/green_valley/data/resource_nodes/%s.tres" % nid, "ResourceNodeData", "resource_node_data.gd", [("Resource", "data/items/%s.tres" % item)], [
            'id = &"%s"' % nid, 'display_name = "%s"' % name, 'description = "%s"' % text, 'item = ExtResource("2")',
            "yield_count = %d" % count, "interval_s = %s" % num(interval), "regrow_s = %s" % num(regrow),
            'model = "%s"' % model, 'depleted_model = "%s"' % depleted, 'sound = "%s"' % sound] + ["solid = false"] * len(soft))
    clean("worlds/green_valley/data/restorations")
    clean("worlds/green_valley/data/vehicles")
    for i, (rid, name, stages, prereqs, effect, stats, model, replaced, _pos, _off, _size, _solid, text) in enumerate(RESTORATIONS):
        resource("worlds/green_valley/data/restorations/%02d_%s.tres" % (i, rid), "RestorationData", "restoration_data.gd", [], [
            'id = &"%s"' % rid, 'display_name = "%s"' % name, 'description = "%s"' % text, "order = %d" % i,
            "stages = Array[Dictionary]([%s])" % ", ".join(gdict(st) for st in stages),
            "prerequisites = %s" % names(prereqs), 'effect_id = &"restore_%s"' % rid, 'effect_text = "%s"' % effect,
            "stat_effects = %s" % gdict(stats), 'model = "%s"' % model, "replaced_when_done = %s" % num(replaced)])
    for (vid, name, slots, items, per_slot, cats, allowed, limit, cooldown, mult, hearts, model, text) in VEHICLES:
        resource("worlds/green_valley/data/vehicles/%s.tres" % vid, "VehicleData", "vehicle_data.gd", [], [
            'id = &"%s"' % vid, 'display_name = "%s"' % name, 'description = "%s"' % text,
            "slots_min = %d" % slots[0], "slots_max = %d" % slots[1], "items_min = %d" % items[0], "items_max = %d" % items[1],
            "per_slot = %s" % num(per_slot), "allowed_categories = %s" % names(cats), "allowed_items = %s" % names(allowed),
            "time_limit_s = %s" % num(float(limit)), "cooldown_s = %s" % num(float(cooldown)),
            "reward_multiplier = %s" % num(mult), "hearts = %d" % hearts, 'model = "%s"' % model])
    # (play-test 20: two goals for the same thing, "chop 3 logs" long before
    # "chop 12": the biggest keeps the plain id, as farms saved before know it)
    # (review of December 2026: three goals for the Farm Stand's level: the
    # first, level 3, keeps the plain id)
    most = {}
    least = {}
    for (kind, target, count, _reward, _text) in GOALS:
        most[(kind, target)] = max(most.get((kind, target), 0), count)
        least[(kind, target)] = min(least.get((kind, target), count), count)
    for i, (kind, target, count, reward, text) in enumerate(GOALS):
        numbered = kind in ("tiles", "counter") or (kind == "produce" and count < most[(kind, target)]) \
            or (kind == "upgrade" and count > least[(kind, target)])
        resource("worlds/green_valley/data/goals/%02d_%s_%s.tres" % (i, kind, target), "GoalData", "goal_data.gd", [], [
            'id = &"%s_%s%s"' % (kind, target, "_%d" % count if numbered else ""), "order = %d" % i, 'text = "%s"' % text, 'kind = &"%s"' % kind,
            'target = &"%s"' % target, "count = %d" % count, "reward_money = %d" % reward])


def script_scene(rel, name, node_type, script, props=None, groups=None):
    lines = ['[gd_scene load_steps=2 format=3]', '',
             '[ext_resource type="Script" path="res://%s" id="1"]' % script, '']
    g = ' groups=[%s]' % ", ".join('"%s"' % x for x in groups) if groups else ""
    lines.append('[node name="%s" type="%s"%s]' % (name, node_type, g))
    lines.append('script = ExtResource("1")')
    for k, v in (props or {}).items():
        lines.append("%s = %s" % (k, v))
    write(rel, "\n".join(lines) + "\n")


def model_scene(rel, name, model_id):
    script_scene(rel, name, "MeshInstance3D", "scripts/art/procedural_model.gd", {"model_id": '"%s"' % model_id})


def building_scene(rel, name, model, recipes, unlock_ids=None, grind=False, collider=None, compact=False, layout=None, on_demand=False, rows_z=0.0):
    ext = ['[ext_resource type="Script" path="res://scripts/buildings/processing_building.gd" id="1"]',
           '[ext_resource type="Script" path="res://scripts/data/recipe_data.gd" id="2"]']
    refs = []
    for i, r in enumerate(recipes):
        ext.append('[ext_resource type="Resource" path="res://worlds/green_valley/data/recipes/%s.tres" id="r%d"]' % (r, i))
        refs.append('ExtResource("r%d")' % i)
    body = ['[node name="%s" type="Node3D"]' % name, 'script = ExtResource("1")', 'model_id = "%s"' % model,
            'recipes = Array[ExtResource("2")]([%s])' % ", ".join(refs)]
    if unlock_ids:
        body.append("recipe_unlock_ids = Array[StringName]([%s])" % ", ".join('&"%s"' % x for x in unlock_ids))
    if grind:
        body.append("grind_sound = true")
    title, speed_stat = BUILDING_INFO[os.path.basename(rel)[:-5]]
    body.append('display_name = "%s"' % title)
    if speed_stat:
        body.append('speed_stat = "%s"' % speed_stat)
    if name in LOOK_UPGRADES:
        body.append("look_upgrades = PackedStringArray(%s)" % ", ".join('"%s"' % x for x in LOOK_UPGRADES[name]))
    if collider:
        body.append("collider_size = Vector3(%s, %s, %s)" % tuple(num(float(c)) for c in collider))
    if on_demand:
        body.append("on_demand = true")
    if rows_z:
        body.append("rows_z = %s" % num(float(rows_z)))
    if compact:
        # (the Bakery. Play-test 22: its tables 0.2 m nearer the oven, clear
        # of the back door; the trays' tiles are 1.9 m wide, so their columns
        # stay 1.9 m apart)
        body.append("tray_x = -2.1\ntray_pitch = 1.9\nout_x = 2.1")
    elif layout:
        body.append("tray_x = %s\ntray_pitch = 1.9\nout_x = %s" % layout)
    write(rel, "[gd_scene load_steps=%d format=3]\n\n%s\n\n%s\n" % (len(ext) + 1, "\n".join(ext), "\n".join(body)))


def gen_scenes():
    for (iid, _n, _h, _p) in ITEMS:
        model_scene("scenes/items/item_%s.tscn" % iid, "Item" + camel(iid), "item_" + iid)
    model_scene("scenes/items/item_cash.tscn", "ItemCash", "item_cash")
    for cid in [c[0] for c in CROPS]:
        model_scene("scenes/farm/crops/crop_%s.tscn" % cid, "Crop" + camel(cid), "crop_" + cid)
    model_scene("scenes/farm/crops/crop_sprout.tscn", "CropSprout", "crop_sprout")
    for sprout in SPROUT_MODELS.values():
        model_scene("scenes/farm/crops/%s.tscn" % sprout, camel(sprout), sprout)
    model_scene("scenes/world/decor.tscn", "Decor", "bush")
    script_scene("scenes/player/player.tscn", "Player", "CharacterBody3D", "scripts/ai/player.gd", groups=["player"])
    script_scene("scenes/player/camera_rig.tscn", "CameraRig", "Node3D", "scripts/world/camera_rig.gd")
    script_scene("scenes/helpers/helper.tscn", "Helper", "CharacterBody3D", "scripts/ai/helper.gd")
    script_scene("scenes/customers/customer.tscn", "Customer", "CharacterBody3D", "scripts/ai/customer.gd")
    script_scene("scenes/farm/field.tscn", "Field", "Node3D", "scripts/farm/field.gd")
    script_scene("scenes/world/swing_door.tscn", "SwingDoor", "Node3D", "scripts/world/swing_door.gd")
    script_scene("scenes/market/shelf.tscn", "Shelf", "Node3D", "scripts/market/shelf.gd")
    script_scene("scenes/market/checkout.tscn", "Checkout", "Node3D", "scripts/market/checkout.gd")
    script_scene("scenes/market/cash_pad.tscn", "CashPad", "Node3D", "scripts/market/cash_pad.gd")
    script_scene("scenes/unlock/unlock_pad.tscn", "UnlockPad", "Node3D", "scripts/unlock/unlock_pad.gd")
    script_scene("scenes/unlock/upgrade_pad.tscn", "UpgradePad", "Node3D", "scripts/unlock/upgrade_pad.gd")
    script_scene("scenes/unlock/build_site.tscn", "BuildSite", "Node3D", "scripts/unlock/unlock_pad.gd", {"site_style": "true"})
    script_scene("scenes/unlock/zone_gate.tscn", "ZoneGate", "Node3D", "scripts/unlock/zone_gate.gd")
    script_scene("scenes/world/ground.tscn", "Ground", "Node3D", "scripts/world/ground.gd")
    script_scene("scenes/world/fence.tscn", "Fence", "Node3D", "scripts/world/fence.gd")
    script_scene("scenes/world/scenery.tscn", "Scenery", "Node3D", "scripts/world/scenery.gd")
    looks = lambda node: "PackedStringArray(%s)" % ", ".join('"%s"' % x for x in LOOK_UPGRADES[node])
    vec2s = lambda vs: "PackedVector2Array(%s)" % ", ".join("%s, %s" % (num(float(a)), num(float(b))) for a, b in vs)
    script_scene("scenes/buildings/helper_hut.tscn", "HelperHut", "Node3D", "scripts/world/interior_building.gd",
                 {"size": "Vector2(%s, %s)" % HUT_SIZE, "style": '"hut"', "title": '"Workers Hut"', "back_height": num(HUT_HEIGHTS[0]), "door_width": "1.6",
                  "grow_upgrade": '&"bigger_hut"', "grow_sizes": vec2s(HUT_SIZES),
                  "grow_levels": "PackedInt32Array(%s)" % ", ".join(str(x) for x in HUT_LEVELS),
                  "grow_heights": "PackedFloat32Array(%s)" % ", ".join(num(float(x)) for x in HUT_HEIGHTS),
                  "grow_names": "PackedStringArray(%s)" % ", ".join('"%s"' % x for x in HUT_NAMES),
                  "look_upgrades": looks("HelperHut"),
                  "description": '"Where the workers live: a bed for each of them. Workers are hired, trained and given more beds here."'})
    # Play-test 6: the Farmhouse's wings (see COTTAGE); play-test 7: four, round a square.
    house = {"style": '"farmhouse"', "link": '&"farmhouse"'}
    script_scene("scenes/buildings/farmhouse.tscn", "Farmhouse", "Node3D", "scripts/world/interior_building.gd",
                 dict(house, size="Vector2(%s, %s)" % COTTAGE_SIZE, title='"Farmhouse"', back_height="3.0", room='"loom"',
                      # play-test 16: it rises when restored (or with its Kitchen, if that comes first)
                      appears_with='&"restore_farmhouse"', appears_or='&"house_kitchen"',
                      door_x=num(COTTAGE_DOOR_X), door_width="1.4", east_door_z="0.8", east_door_width="1.6",
                      description='"Home: an old stone cottage with a hearth, where the Loom will stand. A kitchen, a bakehouse and a caldo room are built round it."'))
    script_scene("scenes/buildings/farmhouse_kitchen.tscn", "FarmhouseKitchen", "Node3D", "scripts/world/interior_building.gd",
                 dict(house, size="Vector2(%s, %s)" % HOUSE_KITCHEN_SIZE, title='"Farmhouse Kitchen"', back_height="2.4", room='"kitchen"',
                      wall_off='"n"', roof_along_z="true", upper_floor="false", door_width="0.0",
                      east_door_z=num(KITCHEN_DOOR_Z), east_door_width="2.0",
                      description='"The Farmhouse\'s kitchen, where the Sauce Kitchen\'s range stands."'))
    script_scene("scenes/buildings/bakehouse.tscn", "Bakehouse", "Node3D", "scripts/world/interior_building.gd",
                 dict(house, size="Vector2(%s, %s)" % BAKEHOUSE_SIZE, title='"Bakehouse"', back_height="3.0", room='"bakehouse"',
                      wall_off='"w"', roof_trim_w="0.41", door_x=num(BAKEHOUSE_DOOR_X), door_width="1.8",
                      north_door_x=num(BAKEHOUSE_DOOR_X), north_door_width="1.8",
                      east_door_z=num(BAKEHOUSE_EAST_DOOR_Z), east_door_width="2.0",
                      description='"The Farmhouse\'s bakehouse, where the Bakery\'s oven stands."'))
    script_scene("scenes/buildings/caldo_room.tscn", "CaldoRoom", "Node3D", "scripts/world/interior_building.gd",
                 dict(house, size="Vector2(%s, %s)" % CALDO_ROOM_SIZE, title='"Caldo Room"', back_height="2.4", room='"caldo"',
                      wall_off='"nw"', roof_along_z="true", upper_floor="false", door_width="0.0",
                      east_door_z=num(CALDO_DOOR_Z), east_door_width="2.0",
                      description='"The Farmhouse\'s caldo room, where the Caldo Pot stands on its stove. Its east door is the house\'s front door."'))
    script_scene("scenes/buildings/seed_hut.tscn", "SeedHut", "Node3D", "scripts/world/interior_building.gd",
                 {"size": "Vector2(%s, %s)" % SEED_HUT_SIZE, "style": '"seed_shed"', "title": '"Warehouse"', "back_height": "2.6", "appears_with": '&"seed_hut"',
                  "look_upgrades": looks("SeedHut"),
                  "door_x": num(SEED_HUT_DOOR_X), "door_width": "2.0",
                  "description": '"Bags of seed for every crop. Stand on a counter\'s mat to buy one."'})
    script_scene("scenes/farm/seed_stall.tscn", "SeedStall", "Node3D", "scripts/farm/seed_stall.gd")
    script_scene("scenes/buildings/barn.tscn", "Barn", "Node3D", "scripts/world/interior_building.gd",
                 {"size": "Vector2(%s, %s)" % BARN_SIZE, "style": '"barn"', "title": '"Barn"', "back_height": "3.2",
                  "door_x": num(-33.2 - BARN[0]), "door_width": "3.4", "east_door_z": "0.5", "east_door_width": "2.4",
                  "description": '"A stall for every animal, where you take what it makes; their troughs are outside in the yard. The hay loft keeps spare hay, the bin fills with the animals\' scraps, and the doors open onto the yard."'})
    script_scene("scenes/buildings/hay_loft.tscn", "HayLoft", "Node3D", "scripts/components/hay_loft.gd")
    script_scene("scenes/world/vehicle_dock.tscn", "VehicleDock", "Node3D", "scripts/world/vehicle_dock.gd")
    script_scene("scenes/world/stone_wall.tscn", "StoneWall", "Node3D", "scripts/world/stone_wall.gd")
    script_scene("scenes/world/upgrade_station.tscn", "UpgradeStation", "Node3D", "scripts/world/upgrade_station.gd")
    script_scene("scenes/ui/hud.tscn", "HUD", "CanvasLayer", "scripts/ui/hud.gd")
    script_scene("scenes/ui/joystick.tscn", "Joystick", "Control", "scripts/ui/joystick.gd")
    script_scene("scenes/ui/upgrade_panel.tscn", "UpgradePanel", "Control", "scripts/ui/upgrade_panel.gd")
    script_scene("scenes/ui/welcome_back.tscn", "WelcomeBack", "Control", "scripts/ui/welcome_back.gd")
    # Play-test 5: the water mill fills the gap in the east wall (yaw 90: local z is west-east).
    building_scene("scenes/buildings/stone_mill.tscn", "StoneMill", "water_mill", ["flour"], grind=True, collider=(2.8, 2.0, 4.0))
    # The Farmhouse kitchen's range and oven: trays and products close in.
    building_scene("scenes/buildings/sauce_kitchen.tscn", "SauceKitchen", "range", ["sauce"], collider=(2.2, 2.0, 2.0), layout=("-1.6", "1.75"))
    building_scene("scenes/buildings/bakery.tscn", "Bakery", "bread_oven", ["bread", "empanada", "cake"], ["", "empanada_recipe", "cake_recipe"],
                   collider=(2.2, 2.0, 2.4), compact=True, rows_z=BAKERY_ROWS_Z)
    building_scene("scenes/buildings/sawmill.tscn", "Sawmill", "sawmill", ["plank"])
    building_scene("scenes/buildings/kiln.tscn", "Kiln", "kiln", ["brick"], collider=(2.4, 2.0, 2.4))
    # (play-test 22: it draws a bucket while someone stands on its pad, 2 m from it)
    building_scene("scenes/buildings/well.tscn", "Well", "well", ["water"], collider=(1.9, 1.6, 1.9), layout=("-2.9", "2.0"), on_demand=True)
    building_scene("scenes/buildings/hay_baler.tscn", "HayBaler", "baler", ["hay"], collider=(2.5, 1.8, 2.0))
    building_scene("scenes/buildings/dairy.tscn", "Dairy", "dairy", ["cheese"], collider=(2.7, 2.0, 2.2))
    building_scene("scenes/buildings/loom.tscn", "Loom", "loom_frame", ["cloth"], collider=(2.2, 2.0, 1.5), layout=("-1.75", "1.95"), rows_z=LOOM_ROWS_Z)
    script_scene("scenes/farm/animal_pen.tscn", "AnimalPen", "Node3D", "scripts/farm/animal_pen.gd")
    script_scene("scenes/farm/gather_area.tscn", "GatherArea", "Node3D", "scripts/farm/gather_area.gd")
    script_scene("scenes/unlock/restoration_site.tscn", "RestorationSite", "Node3D", "scripts/unlock/restoration_site.gd")
    script_scene("scenes/orders/vehicle_bay.tscn", "VehicleBay", "Node3D", "scripts/orders/vehicle_bay.gd")
    script_scene("scenes/orders/orders_board.tscn", "OrdersBoard", "Node3D", "scripts/orders/orders_board.gd")
    script_scene("scenes/buildings/horreo.tscn", "Horreo", "Node3D", "scripts/components/horreo.gd")
    script_scene("scenes/world/compost_bin.tscn", "CompostBin", "Node3D", "scripts/components/disposal_bin.gd")
    script_scene("scenes/world/gift_crate.tscn", "GiftCrate", "Node3D", "scripts/world/gift_crate.gd")
    building_scene("scenes/buildings/caldo_pot.tscn", "CaldoPot", "caldo_stove", ["caldo"], collider=(2.2, 2.0, 1.8), layout=("-1.75", "1.95"))
    write("scenes/market/farm_stand.tscn", """[gd_scene load_steps=4 format=3]

[ext_resource type="Script" path="res://scripts/market/farm_stand.gd" id="1"]
[ext_resource type="PackedScene" path="res://scenes/market/checkout.tscn" id="2"]
[ext_resource type="PackedScene" path="res://scenes/market/cash_pad.tscn" id="3"]

[node name="FarmStand" type="Node3D"]
script = ExtResource("1")

[node name="Checkout" parent="." instance=ExtResource("2")]
transform = %s

[node name="CashPad" parent="." instance=ExtResource("3")]
transform = %s

[node name="Customers" type="Node3D" parent="."]
""" % (xform(CHECKOUT[0], CHECKOUT[1]), xform(CASH_PAD[0], CASH_PAD[1])))


# ---- play-test 3: fences, gate posts and the way the gates swing
def rot(lx, lz, yaw):
    """Local (x, z) -> world offset for a node turned `yaw` degrees (see xform)."""
    c, s_ = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return (lx * c + lz * s_, -lx * s_ + lz * c)


class Posts:
    """Fence posts already placed. Matched by distance, not by rounding: a
    rounded key split -1.65 from 0.1 - 1.75 and drew two posts in one spot."""
    def __init__(self, points=()):
        self.points = list(points)

    def __contains__(self, p):
        return any(abs(p[0] - x) < 0.1 and abs(p[1] - z) < 0.1 for x, z in self.points)

    def add(self, p):
        self.points.append(p)

    def copy(self):
        return Posts(self.points)


def fence_post_count(length):
    """Same as Fence._ready (GDScript rounds halves away from zero)."""
    return max(2, int(math.floor(length / 2.0 + 0.5)) + 1)


def gate_posts():
    out = []
    for (_n, _t, gx, gz, yaw, _z) in GATES:
        for lx in (-GAP, GAP):
            wx, wz = rot(lx, 0, yaw)
            out.append((gx + wx, gz + wz))
    return out


def fence_segments(rows, seen):
    """(start, end, axis, fixed, posts to skip) for every fence piece of `rows`.
    A gap is a gate centre (GAP each side) or opening(centre, half)."""
    out = []
    for (axis, fixed, a, b, gaps) in rows:
        cuts = [a]
        for g in sorted(gaps, key=lambda g: g[0] if isinstance(g, tuple) else g):
            c, half = g if isinstance(g, tuple) else (g, GAP)
            cuts += [c - half, c + half]
        cuts.append(b)
        for i in range(0, len(cuts), 2):
            start, end = cuts[i], cuts[i + 1]
            if end - start < 0.2:
                continue
            n = fence_post_count(end - start)
            skip = []
            for k in range(n):
                t = start + (end - start) * k / (n - 1)
                key = (t, fixed) if axis == "x" else (fixed, t)
                if key in seen:
                    skip.append(k)
                else:
                    seen.add(key)
            out.append((start, end, axis, fixed, skip))
    return out


def fence_rects():
    """Every fence piece (also the plots' fences) as a thin rectangle (x0, z0, x1, z1)."""
    out = []
    for rows in [FENCES] + list(PLOT_FENCES.values()):
        for (start, end, axis, fixed, _skip) in fence_segments(rows, Posts()):
            out.append((start, fixed - 0.12, end, fixed + 0.12) if axis == "x" else (fixed - 0.12, start, fixed + 0.12, end))
    return out


LEAF = 1.6   # each gate has two leaves of LEAF metres hinged on its posts; open, they stand at right angles


def leaf_rects(gate, swing):
    """Ground the two open leaves of `gate` cover when they swing to local +Z (swing 1) or -Z (-1)."""
    (_n, _t, gx, gz, yaw, _z) = gate
    out = []
    for lx in (-GAP + 0.12, GAP - 0.12):
        pts = [rot(lx + dx, swing * dz, yaw) for dx in (-0.08, 0.08) for dz in (0.15, LEAF + 0.1)]
        xs = [gx + p[0] for p in pts]
        zs = [gz + p[1] for p in pts]
        out.append((min(xs), min(zs), max(xs), max(zs)))
    return out


def _hit(a, b):
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def gate_swings():
    """Which way each gate opens: into its zone when that side is clear of fences
    and kept-free spots, else the other way. Open leaves never cross a fence."""
    fr = fence_rects()
    keep = [(x, z, x + w, z + d) for (x, z, w, d) in RESERVED.values()]
    out = {}
    for g in GATES:
        zx, zz, zw, zd = GATE_RECTS.get(g[5], ZONES[g[5]])
        cx, cz = zx + zw / 2 - g[2], zz + zd / 2 - g[3]
        fx, fz = rot(0, 1, g[4])                       # the gate's local +Z in the world
        into = 1.0 if cx * fx + cz * fz > 0 else -1.0
        for swing in (into, -into):
            if not any(_hit(r, f) for r in leaf_rects(g, swing) for f in fr + keep):
                out[g[0]] = swing
                break
        else:
            raise AssertionError("gate %s cannot open without its leaves crossing a fence" % g[0])
    return out


GATE_SWING = gate_swings()


def gate_tight():
    """Play-test 18: a gate is pushed open either way. The side (if any) where a
    fence stands so near that the leaves stop short of square."""
    fr = fence_rects()
    out = {}
    for g in GATES:
        for side in (1.0, -1.0):
            if any(_hit(r, f) for r in leaf_rects(g, side) for f in fr):
                assert g[0] not in out, "gate %s has a fence at both sides" % g[0]
                out[g[0]] = side
    return out


GATE_TIGHT = gate_tight()


# Play-test 22: until the Wooden Fences upgrade a gate is one old bed frame
# ("the mattress door should be one sheet"), hung on one post and as long as
# the gap. Open, it stands 3.2 m out from its hinge, twice as far as a wooden
# leaf.
SOMIER = 2 * GAP - 0.3


def somier_clear(gate, hinge, side, degrees, rects):
    """True when the bed frame, hung on the post at local x = hinge * GAP and
    pushed `degrees` open to local +Z (side 1) or -Z, touches none of `rects`."""
    (_n, _t, gx, gz, yaw, _z) = gate
    a = math.radians(degrees)
    r = 0.6            # (a fence that ends at the gate's own post is not in its way)
    while r <= SOMIER + 0.05:
        ox, oz = rot(hinge * (GAP - 0.12) - hinge * r * math.cos(a), side * r * math.sin(a), yaw)
        # (5 cm of air: the Sheep Meadow's gate opens onto the footbridge, whose
        # rails are as far apart as its posts: the frame folds back along one)
        spot = (gx + ox - 0.05, gz + oz - 0.05, gx + ox + 0.05, gz + oz + 0.05)
        if any(_hit(spot, f) for f in rects):
            return False
        r += 0.1
    return True


def gate_somiers():
    """For each gate: (the post its bed frame hangs on (-1, 1), how far it opens
    to local +Z and to local -Z, in degrees). It opens square, or 85 degrees
    where a rail runs along it (the footbridge). The post is the one that lets
    it open widest, clear of the fences and the bins (hung on its south post,
    the Barnyard's gate swept the bin across the lane, 3 m away)."""
    fr = fence_rects() + [(b[1] - 0.9, b[2] - 0.9, b[1] + 0.9, b[2] + 0.9) for b in BINS]
    out = {}
    for g in GATES:
        best = None
        for hinge in (-1.0, 1.0):
            limits = [next((d for d in (90, 85) if somier_clear(g, hinge, side, d, fr)), 0) for side in (1.0, -1.0)]
            if best is None or sum(limits) > sum(best[1]):
                best = (hinge, limits)
        assert min(best[1]) >= 85, "gate %s: something stands in the sweep of its bed frame on either post (%s)" % (g[0], best[1])
        out[g[0]] = best
    return out


GATE_SOMIER = gate_somiers()
print("somier gates:", GATE_SOMIER)


def rect(r):
    return "Rect2(%s)" % ", ".join(num(float(v)) for v in r)


def gen_main():
    ext = {}
    order = []

    def res(key, kind, path):
        if key not in ext:
            ext[key] = '[ext_resource type="%s" path="res://%s" id="%s"]' % (kind, path, key)
            order.append(key)
        return 'ExtResource("%s")' % key

    nodes = []

    def node(name, parent, inst=None, ntype=None, props=None, groups=None):
        head = '[node name="%s"' % name
        if ntype:
            head += ' type="%s"' % ntype
        if parent is not None:
            head += ' parent="%s"' % parent
        if inst:
            head += " instance=%s" % inst
        if groups:
            head += " groups=[%s]" % ", ".join('"%s"' % g for g in groups)
        head += "]"
        lines = [head] + ["%s = %s" % (k, v) for k, v in (props or {}).items()]
        nodes.append("\n".join(lines))

    def rel(from_parent, target):
        """NodePath from a child of `from_parent` (path under Main) to `target` (path under Main)."""
        up = "../" * (len(from_parent.split("/")) + 1)
        return 'NodePath("%s%s")' % (up, target)

    node("Main", None, ntype="Node3D", groups=["main"], props={
        "script": res("main", "Script", "scripts/world/main.gd"),
        "gated": "{%s}" % ", ".join('NodePath("%s"): &"%s"' % (k, v) for k, v in GATED.items())})
    node("World", ".", ntype="NavigationRegion3D")
    node("Ground", "World", inst=res("ground", "PackedScene", "scenes/world/ground.tscn"), props={
        "zone_rects": "Array[Rect2]([%s])" % ", ".join(rect(z) for z in ZONES.values()),
        "path_rects": "Array[Rect2]([%s])" % ", ".join(rect(p) for p in PATHS),
        "bed_rects": "Array[Rect2]([%s])" % ", ".join(rect(b) for b in BEDS),
        "farmland_rect": rect(FARMLAND),
        "reserved_rects": "Array[Rect2]([%s])" % ", ".join(rect(r) for r in RESERVED.values()),
        "road_rect": rect(ROAD), "walk_rect": rect(WALK), "water_rects": "Array[Rect2]([%s])" % ", ".join(rect(r) for r in RIVERS),
        "player_walls": "Array[Rect2]([%s])" % ", ".join(rect(r) for r in PLAYER_WALLS)})

    # Play-test 23: the land. (Before the fences: they ask it what is owned.)
    def land_entry(l):
        (lid, name, rects, _price, src, _pad, marco, _text) = l
        body = ['"name": "%s"' % name, '"rects": [%s]' % ", ".join(rect((x0, z0, x1 - x0, z1 - z0)) for (x0, z0, x1, z1) in rects),
                '"from": &"%s"' % src]
        if marco:
            body.append('"marco": ["%s", %s]' % (marco[0], ", ".join(num(float(v)) for v in marco[1:])))
        if lid in LAND_PLOTS:
            body.append('"plots": [%s]' % ", ".join('[%s, "%s"]' % (rect((x0, z0, x1 - x0, z1 - z0)), kind)
                                                    for (x0, z0, x1, z1, kind) in LAND_PLOTS[lid]))
        if lid in LAND_WALK:
            body.append('"walk": [%s]' % ", ".join("Vector2(%s, %s)" % (num(float(x)), num(float(z))) for x, z in LAND_WALK[lid]))
        return '&"%s": {%s}' % (lid, ", ".join(body))
    node("Land", "World", ntype="Node3D", props={
        "script": res("land", "Script", "scripts/world/land.gd"),
        "parcels": "{%s}" % ", ".join(land_entry(l) for l in LAND),
        "open_sides": "Array[Rect2]([%s])" % ", ".join(rect((x0, z0, x1 - x0, z1 - z0)) for (x0, z0, x1, z1) in LAND_OPEN)})

    node("Fences", "World", ntype="Node3D")
    fence = res("fence", "PackedScene", "scenes/world/fence.tscn")
    count = [0]

    # Play-test 3: one post per spot. A fence leaves out the posts that another
    # fence (or a gate) already has there, so corners and gate sides do not
    # show two posts inside each other.
    seen = Posts(gate_posts())

    def fences(parent, rows, seen):
        for (start, end, axis, fixed, skip) in fence_segments(rows, seen):
            count[0] += 1
            t = xform(start, fixed) if axis == "x" else xform(fixed, start, -90)
            props = {"transform": t, "length": num(float(end - start))}
            if skip:
                props["skip_posts"] = "PackedInt32Array(%s)" % ", ".join(str(k) for k in skip)
            # Play-test 22: the footbridge's two rails are rails whatever the
            # farm's fences are (stakes and wire stood along a wooden bridge).
            if axis == "x" and fixed in BRIDGE_RAILS_Z and start >= EAST - 0.01:
                props["rails"] = "true"
            node("Fence%02d" % count[0], parent, inst=fence, props=props)

    fences("World/Fences", WOOD_FENCES, seen)
    door = res("swing_door", "PackedScene", "scenes/world/swing_door.tscn")
    for i, x in enumerate(BARN_YARD_DOORS):
        node("YardDoor%d" % (i + 1), "World/Fences", inst=door, props={"transform": xform(x, BARN_YARD[1] + BARN_YARD[3]), "width": "2.4"})
    node("Walls", "World", ntype="Node3D")
    wall = res("stone_wall", "PackedScene", "scenes/world/stone_wall.tscn")
    for (start, end, axis, fixed, _skip) in fence_segments(STONE_FENCES, seen.copy()):
        count[0] += 1
        t = xform(start, fixed) if axis == "x" else xform(fixed, start, -90)
        node("Wall%02d" % count[0], "World/Walls", inst=wall, props={"transform": t, "length": num(float(end - start))})
    node("PlotFences", "World", ntype="Node3D")
    for gname, rows in PLOT_FENCES.items():
        node(gname, "World/PlotFences", ntype="Node3D")
        fences("World/PlotFences/" + gname, rows, seen.copy())
    node("Scenery", "World", inst=res("scenery", "PackedScene", "scenes/world/scenery.tscn"), props={
        "inner_rect": rect(FARM_RECT), "road_rect": rect(ROAD), "water_rects": "Array[Rect2]([%s])" % ", ".join(rect(r) for r in RIVERS),
        "clear_rects": "Array[Rect2]([%s])" % ", ".join(rect(r) for r in [HARBOUR_YARD, RAIL_RECT])})

    node("Decor", "World", ntype="Node3D")
    decor = res("decor", "PackedScene", "scenes/world/decor.tscn")
    for i, (model, x, z, yaw, sc) in enumerate(DECOR + DECOR_V2):
        node("%s%02d" % (camel(model), i), "World/Decor", inst=decor,
             props={"transform": xform(x, z, yaw, sc), "model_id": '"%s"' % model})

    node("Zones", "World", ntype="Node3D")
    gate_scene = res("zone_gate", "PackedScene", "scenes/unlock/zone_gate.tscn")
    for (name, title, x, z, yaw, zone) in GATES:
        props = {"transform": xform(x, z, yaw), "zone_name": '"%s"' % title, "zone_rect": rect(GATE_RECTS.get(zone, ZONES[zone]))}
        if zone in CAMERA_RECTS:
            props["camera_rect"] = rect(CAMERA_RECTS[zone])
        if name in PLOT_FENCES:
            props["plot_fences"] = 'NodePath("../../PlotFences/%s")' % name
        if GATE_SWING[name] < 0:
            props["swing"] = "-1.0"
        if name in GATE_TIGHT:
            props["tight"] = "%.1f" % GATE_TIGHT[name]
        hinge, limits = GATE_SOMIER[name]
        if hinge > 0:
            props["somier_hinge"] = "1.0"
        if limits != [90, 90]:
            props["somier_limits"] = "Vector2(%d, %d)" % (limits[0], limits[1])
        node(name, "World/Zones", inst=gate_scene, props=props)

    node("Fields", "World", ntype="Node3D")
    field_scene = res("field", "PackedScene", "scenes/farm/field.tscn")
    for k, (name, x, z) in enumerate(BLOCKS):
        props = {"transform": xform(x, z), "block": k + 1, "crop": '&"%s"' % BLOCK_CROPS[k + 1]}
        if k == 0:
            props["start_cells"] = "[%s]" % ", ".join('[%d, "%s", %d]' % tuple(c) for c in START_CELLS)
        node(name, "World/Fields", inst=field_scene, props=props)

    node("Buildings", "World", ntype="Node3D")
    for (name, scene, x, z, yaw) in BUILDINGS:
        node(name, "World/Buildings", inst=res("b_" + scene, "PackedScene", "scenes/buildings/%s.tscn" % scene),
             props={"transform": xform(x, z, yaw)})
    node("VehicleDock", "World/Buildings", inst=res("vehicle_dock", "PackedScene", "scenes/world/vehicle_dock.tscn"),
         props={"transform": xform(VEHICLE_DOCK[0], VEHICLE_DOCK[1])})
    node("Barn", "World/Buildings", inst=res("b_barn", "PackedScene", "scenes/buildings/barn.tscn"),
         props={"transform": xform(BARN[0], BARN[1], BARN[2])})
    node("HayLoft", "World/Buildings/Barn", inst=res("hay_loft", "PackedScene", "scenes/buildings/hay_loft.tscn"),
         props={"transform": xform(7.5, -BARN_SIZE[1] / 2 + 1.0)})       # play-test 8: a wider bay
    node("HelperHut", "World/Buildings", inst=res("b_helper_hut", "PackedScene", "scenes/buildings/helper_hut.tscn"),
         props={"transform": xform(HUT[0], HUT[1], HUT[2])})
    node("Farmhouse", "World/Buildings", inst=res("b_farmhouse", "PackedScene", "scenes/buildings/farmhouse.tscn"),
         props={"transform": xform(COTTAGE[0], COTTAGE[1])})
    node("FarmhouseKitchen", "World/Buildings", inst=res("b_farmhouse_kitchen", "PackedScene", "scenes/buildings/farmhouse_kitchen.tscn"),
         props={"transform": xform(HOUSE_KITCHEN[0], HOUSE_KITCHEN[1])})
    node("Bakehouse", "World/Buildings", inst=res("b_bakehouse", "PackedScene", "scenes/buildings/bakehouse.tscn"),
         props={"transform": xform(BAKEHOUSE[0], BAKEHOUSE[1])})
    node("CaldoRoom", "World/Buildings", inst=res("b_caldo_room", "PackedScene", "scenes/buildings/caldo_room.tscn"),
         props={"transform": xform(CALDO_ROOM[0], CALDO_ROOM[1])})
    # Play-test 6: the seed counters, in the Seed Hut (its space). The stall stands
    # behind its mat (the mat is at the stall's local +z).
    node("SeedHut", "World/Buildings", inst=res("b_seed_hut", "PackedScene", "scenes/buildings/seed_hut.tscn"),
         props={"transform": xform(SEED_HUT[0], SEED_HUT[1])})
    stall_scene = res("seed_stall", "PackedScene", "scenes/farm/seed_stall.tscn")
    for k, c in enumerate(CROPS):
        x, z, yaw = SEED_STALLS[k]
        props = {"transform": xform(x, z, yaw), "crop_id": '&"%s"' % c[0]}
        if k > 0:
            props["requires"] = '&"seeds_%s"' % c[0]
        else:
            # Play-test 23: until the Warehouse's field is bought the carrot
            # seed is sold from a counter at the back of the stand.
            props["away"] = "Vector3(%s, 0, %s)" % (num(float(SEED_CART[0])), num(float(SEED_CART[1])))
            props["away_until"] = '&"land_pendello"'
        node("Stall" + camel(c[0]), "World/Buildings/SeedHut", inst=stall_scene, props=props)

    node("FarmStand", "World", inst=res("farm_stand", "PackedScene", "scenes/market/farm_stand.tscn"), props={
        "transform": xform(STAND[0], STAND[1]),
        "road_ends": "Array[Vector3]([%s])" % ", ".join("Vector3(%s, 0, %s)" % (num(float(x)), num(float(z))) for x, z in ROAD_ENDS)})
    shelf_scene = res("shelf", "PackedScene", "scenes/market/shelf.tscn")
    for item in SHELF_ORDER:
        node("Shelf" + camel(item), "World/FarmStand", inst=shelf_scene, props={
            "transform": xform(*SHELVES[item]), "item": res("item_" + item, "Resource", "data/items/%s.tres" % item)} | (
            {"wall_unit": "true"} if item in WALL_SHELVES else {}))

    # ---- v2 objects
    def item_res(item):
        return res("item_" + item, "Resource", "data/items/%s.tres" % item)

    def vec3(x, y, z):
        return "Vector3(%s, %s, %s)" % (num(float(x)), num(float(y)), num(float(z)))

    node("Gather", "World", ntype="Node3D")
    gather_scene = res("gather_area", "PackedScene", "scenes/farm/gather_area.tscn")
    for (name, title, nid, points, signpost) in GATHER:
        node(name, "World/Gather", inst=gather_scene, props={
            "node_data": res("rn_" + nid, "Resource", "worlds/green_valley/data/resource_nodes/%s.tres" % nid), "area_name": '"%s"' % title,
            "points": "PackedVector2Array(%s)" % ", ".join("%s, %s" % (num(float(x)), num(float(z))) for x, z in points),
            "sign_position": vec3(signpost[0], 0, signpost[1])} | (
            {"gate_id": '&"%s"' % GATHER_GATES[name]} if name in GATHER_GATES else {}) | (
            {"feeds_orders": "false"} if name in SMALL_GATHER else {}))

    node("Pens", "World", ntype="Node3D")
    pen_scene = res("animal_pen", "PackedScene", "scenes/farm/animal_pen.tscn")
    for (name, animal, x, z, w, d) in PENS:
        node(name, "World/Pens", inst=pen_scene, props={
            "transform": xform(x, z), "data": res("animal_" + animal, "Resource", "worlds/green_valley/data/animals/%s.tres" % animal),
            "size": "Vector2(%s, %s)" % (num(float(w)), num(float(d)))} | (
            {"yard": "Rect2(%s, %s, %s, %s)" % tuple(num(float(c)) for c in BARN_YARD),
             "trough_pos": "Vector2(%s, %s)" % tuple(num(float(c)) for c in STALL_TROUGHS[name])} if name != "SheepPen" else {}))

    node("Sites", "World", ntype="Node3D")
    site_res = res("restoration_site", "PackedScene", "scenes/unlock/restoration_site.tscn")
    for i, (rid, _name, _st, _pre, _eff, _stats, _model, _repl, pos, off, size, solid, _text) in enumerate(RESTORATIONS):
        props = {"transform": xform(pos[0], pos[1], pos[2]),
                 "data": res("restore_" + rid, "Resource", "worlds/green_valley/data/restorations/%02d_%s.tres" % (i, rid)),
                 "pad_size": "Vector2(%s, %s)" % (num(float(size[0])), num(float(size[1]))), "pad_offset": vec3(*off)}
        if not solid:
            props["solid"] = "false"
        if rid == "farmhouse":
            props["tidy_start"] = "true"       # a lived-in house: a neat pile waits, not a ruin
        node("Site" + camel(rid), "World/Sites", inst=site_res, props=props)

    node("Storage", "World", ntype="Node3D")
    horreo_scene = res("horreo", "PackedScene", "scenes/buildings/horreo.tscn")
    for k, (hx, hz) in enumerate(HORREO_POS):
        node("Horreo%d" % (k + 1), "World/Storage", inst=horreo_scene,
             props={"transform": xform(hx, hz, HORREO_YAW), "save_id": '"horreo_%d"' % (k + 1)})
    node("GiftCrate", "World", inst=res("gift_crate", "PackedScene", "scenes/world/gift_crate.tscn"),
         props={"transform": xform(GIFT_CRATE[0], GIFT_CRATE[1])})

    node("Orders", "World", ntype="Node3D")
    cash_scene = res("cash_pad", "PackedScene", "scenes/market/cash_pad.tscn")
    for (name, x, z, key) in CASH_PADS:
        node(name, "World/Orders", inst=cash_scene, props={"transform": xform(x, z), "pad_key": '"%s"' % key})
    bay_scene = res("vehicle_bay", "PackedScene", "scenes/orders/vehicle_bay.tscn")
    for (name, vid, x, z, yaw, offset, spacing, pad, extra) in BAYS:
        props = {"transform": xform(x, z, yaw), "data": res("vehicle_" + vid, "Resource", "worlds/green_valley/data/vehicles/%s.tres" % vid),
                 "slot_offset": num(float(offset)), "slot_spacing": num(float(spacing)), "cash_pad_path": 'NodePath("../%s")' % pad}
        props.update(extra)
        node(name, "World/Orders", inst=bay_scene, props=props)
    node("OrdersBoard", "World/Orders", inst=res("orders_board", "PackedScene", "scenes/orders/orders_board.tscn"),
         props={"transform": xform(ORDERS_BOARD[0], ORDERS_BOARD[1])})

    node("Bins", "World", ntype="Node3D")
    bin_scene = res("compost_bin", "PackedScene", "scenes/world/compost_bin.tscn")
    for b in BINS:
        props = {"transform": xform(b[1], b[2], b[3]), "walk_side": num(float(b[5]))}
        if b[0] in BIN_UNTIL:
            props["until"] = '&"%s"' % BIN_UNTIL[b[0]]
        node(b[0], "World/Bins", inst=bin_scene, props=props)

    node("Engagement", ".", ntype="Node", props={"script": res("engagement", "Script", "scripts/world/engagement.gd")})
    node("StandBuilding", "World", ntype="Node3D", props={"script": res("stage_building", "Script", "scripts/world/stage_building.gd"),
         "transform": xform(STAND[0], STAND[1]), "group": '&"stand"'})
    node("FarmhouseStages", "World", ntype="Node3D", props={"script": res("stage_building", "Script", "scripts/world/stage_building.gd"),
         "transform": xform(HOUSE_E, FRONT_DOOR_Z, 90), "group": '&"farmhouse"'})
    node("Landmarks", "World", ntype="Node3D", props={"script": res("landmarks", "Script", "scripts/world/landmarks.gd"),
         "rail_z": num(float(RAIL_Z)), "river_x": num(float(RIVERS[0][0] + RIVERS[0][2] / 2.0)), "river_width": num(float(RIVERS[0][2]))})
    node("Travel", ".", ntype="Node3D", props={"script": res("travel", "Script", "scripts/world/travel.gd")})
    node("TouristTrains", ".", ntype="Node", props={"script": res("tourist_trains", "Script", "scripts/world/tourist_trains.gd")})
    node("ChainTracker", ".", ntype="Node", props={"script": res("chain_tracker", "Script", "scripts/world/chain_tracker.gd")})
    node("FarmDirector", ".", ntype="Node", props={"script": res("farm_director", "Script", "scripts/world/farm_director.gd")})


    node("Helpers", "World", ntype="Node3D")
    helper_scene = res("helper", "PackedScene", "scenes/helpers/helper.tscn")
    for name, (job, src, dst, item, variant, x, z) in HELPERS.items():
        props = {"transform": xform(x, z), "job": job}
        if src:
            props["source_path"] = rel("World/Helpers", src)
        if dst:
            props["dest_path"] = rel("World/Helpers", dst)
        if item:
            props["item_id"] = '&"%s"' % item
        node(name, "World/Helpers", inst=helper_scene, props=props)

    node("Pads", "World", ntype="Node3D")
    pad_scene = res("unlock_pad", "PackedScene", "scenes/unlock/unlock_pad.tscn")
    site_scene = res("build_site", "PackedScene", "scenes/unlock/build_site.tscn")
    for u in U:
        # (play-test 21: workers are hired on a pad beside their work again;
        # play-tests 3 to 20 hired them at the Workers Hut)
        if u["pad"] is None:
            continue
        pad_props = {
            "transform": xform(u["pad"][0], u["pad"][1]), "unlock_id": '&"%s"' % u["id"],
            "footprint": "Vector2(%s, %s)" % (num(float(u["fp"][0])), num(float(u["fp"][1])))}
        if u.get("tile_scale"):
            pad_props["tile_scale"] = num(float(u["tile_scale"]))
        node("Pad_" + u["id"], "World/Pads", inst=site_scene if u["mats"] else pad_scene, props=pad_props)

    # The upgrade stations (a marker on each building that sells upgrades).
    node("Stations", "World", ntype="Node3D")
    station_scene = res("upgrade_station", "PackedScene", "scenes/world/upgrade_station.tscn")
    for (name, building_path, (x, z), height, tabs, title, requires, tap, door) in STATIONS:
        props = {"transform": xform(x, z), "tabs": "PackedStringArray(%s)" % ", ".join('"%s"' % t for t in tabs),
                 "title": '"%s"' % title, "building_path": rel("World/Stations", building_path), "marker_height": num(float(height))}
        if door:
            props["door"] = "Vector3(%s, 0, %s)" % (num(float(door[0])), num(float(door[1])))
        if requires:
            props["requires"] = '&"%s"' % requires
        if name == "WorkersHut":
            props["hires"] = "true"
        if tap:
            props["tap_size"] = "Vector3(%s, %s, %s)" % tuple(num(float(c)) for c in tap)
        node(name, "World/Stations", inst=station_scene, props=props)
    # Play-test 19: upgrade pads (see UPGRADE_PADS).
    upgrade_pad_scene = res("upgrade_pad", "PackedScene", "scenes/unlock/upgrade_pad.tscn")
    for (pname, st_name, uid, (x, z)) in UPGRADE_PADS:
        props = {"transform": xform(x, z), "station_path": rel("World/Pads", "World/Stations/" + st_name)}
        if uid:
            props["upgrade_id"] = '&"%s"' % uid
        node(pname, "World/Pads", inst=upgrade_pad_scene, props=props)

    node("Player", ".", inst=res("player", "PackedScene", "scenes/player/player.tscn"),
         props={"transform": xform(PLAYER_START[0], PLAYER_START[1])})
    node("CameraRig", ".", inst=res("camera_rig", "PackedScene", "scenes/player/camera_rig.tscn"),
         props={"home_rect": rect(ZONES["home"]), "extra_rects": "Array[Rect2]([%s, %s])" % (rect(HARBOUR_YARD), rect(ZONES["station"])),
                # (the harbour is reached along the road past the threshing yard, the station from the hut's field)
                "extra_land": 'Array[StringName]([&"eira", &"chousa"])'})
    node("HUD", ".", inst=res("hud", "PackedScene", "scenes/ui/hud.tscn"))

    text = "[gd_scene load_steps=%d format=3]\n\n" % (len(order) + 1)
    text += "\n".join(ext[k] for k in order) + "\n\n" + "\n\n".join(nodes) + "\n"
    write("worlds/green_valley/map.tscn", text)


# ============================================================ worlds (v3)
# Play-test 22: "in galicia grass is darker green, with darker more humid
# dirt": deep green meadow and damp brown earth (it was lime grass and sand).
WORLD_PALETTE = {"ground": "6fa848", "ground_2": "5a943a", "border": "467f33", "path": "ad8658", "road": "97744c",
                 "water": "59b7e8", "sky": "467f33"}


def palette_text(pal):
    def col(h):
        return "Color(%s, 1)" % ", ".join("%.4g" % (int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4))
    return "{" + ", ".join('"%s": %s' % (k, col(v)) for k, v in pal.items()) + "}"


def gen_worlds():
    ext = ['[ext_resource type="Script" path="res://scripts/data/world_data.gd" id="1"]']
    counter = [1]

    def ref(kind, path):
        counter[0] += 1
        ext.append('[ext_resource type="%s" path="res://%s" id="%d"]' % (kind, path, counter[0]))
        return 'ExtResource("%d")' % counter[0]

    def listing(cls, paths):
        return "Array[%s]([%s])" % (cls, ", ".join(ref("Resource", p) for p in paths))

    d = "worlds/green_valley/data/"
    body = ['id = &"green_valley"', 'display_name = "Green Valley"',
            'description = "Rolling fields, an old barn and a river: the farm where it all starts."']
    for key in ("icon", "preview"):
        rel = "worlds/green_valley/%s.png" % key
        if exists(rel) and exists(rel + ".import"):
            body.append('%s = %s' % ("icon" if key == "icon" else "preview_image", ref("Texture2D", rel)))
    body += [
        'map_scene = "res://worlds/green_valley/map.tscn"',
        'showcase_scene = "res://worlds/green_valley/showcase.tscn"',
        "crops = " + listing("CROPDATA", [d + "crops/%s.tres" % c[0] for c in CROPS]),
        "animals = " + listing("ANIMALDATA", [d + "animals/%s.tres" % a[0] for a in ANIMALS]),
        "recipes = " + listing("RECIPEDATA", [d + "recipes/%s.tres" % r[0] for r in RECIPES]),
        "resource_nodes = " + listing("RESOURCENODEDATA", [d + "resource_nodes/%s.tres" % r[0] for r in RESOURCE_NODES]),
        "restorations = " + listing("RESTORATIONDATA", [d + "restorations/%02d_%s.tres" % (i, r[0]) for i, r in enumerate(RESTORATIONS)]),
        "vehicles = " + listing("VEHICLEDATA", [d + "vehicles/%s.tres" % v[0] for v in VEHICLES]),
        "upgrades = " + listing("UPGRADEDATA", [d + "upgrades/%s.tres" % u[0] for u in UPGRADES]),
        "goals = " + listing("GOALDATA", [d + "goals/%02d_%s_%s.tres" % (i, g[0], g[1]) for i, g in enumerate(GOALS)]),
        "unlock_table = " + listing("UNLOCKDATA", [d + "unlocks/%02d_%s.tres" % (i, u["id"]) for i, u in enumerate(U)]),
        "carriers = " + listing("CARRIERDATA", [d + "carriers/%d_%s.tres" % (i, c[0]) for i, c in enumerate(CARRIERS)]),
        "chains = " + listing("CHAINDATA", [d + "chains/%02d_%s.tres" % (i, c[0]) for i, c in enumerate(CHAINS)]),
        "achievements = " + listing("ACHIEVEMENTDATA", [d + "achievements/%02d_%s.tres" % (i, a[1]) for i, a in enumerate(ACHIEVEMENTS)]),
        "removed_unlocks = " + gdict(REMOVED_UNLOCKS),
        "removed_restorations = " + names(REMOVED_RESTORATIONS),
        "removed_vehicles = " + names(REMOVED_VEHICLES),
        "renamed_upgrades = " + gdict(RENAMED_UPGRADES),
        "removed_upgrades = " + gdict(REMOVED_UPGRADES),
        "starting_money = %d" % BLOCK1_PRICE,     # play-test 8: exactly the first block's price
        "music = " + ref("AudioStream", "audio/music.ogg"),
        "palette = " + palette_text(WORLD_PALETTE)]
    # Typed arrays need their element script: one extra reference per class.
    for tag, script in (("CROPDATA", "crop_data.gd"), ("ANIMALDATA", "animal_data.gd"), ("RECIPEDATA", "recipe_data.gd"),
                        ("RESOURCENODEDATA", "resource_node_data.gd"), ("RESTORATIONDATA", "restoration_data.gd"),
                        ("VEHICLEDATA", "vehicle_data.gd"), ("UPGRADEDATA", "upgrade_data.gd"),
                        ("GOALDATA", "goal_data.gd"), ("UNLOCKDATA", "unlock_data.gd"), ("CARRIERDATA", "carrier_data.gd"),
                        ("CHAINDATA", "chain_data.gd"), ("ACHIEVEMENTDATA", "achievement_data.gd")):
        r = ref("Script", "scripts/data/" + script)
        body = [b.replace("Array[%s]" % tag, "Array[%s]" % r) for b in body]
    write("worlds/green_valley/world.tres",
          '[gd_resource type="Resource" script_class="WorldData" load_steps=%d format=3]\n\n%s\n\n[resource]\nscript = ExtResource("1")\n%s\n'
          % (len(ext) + 1, "\n".join(ext), "\n".join(body)))
    write("worlds/green_valley/showcase.tscn", """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/world/showcase.gd" id="1"]

[node name="Showcase" type="Node3D"]
script = ExtResource("1")
crop_models = PackedStringArray("crop_carrot", "crop_corn", "crop_potato")
building_models = PackedStringArray("farmhouse", "horreo")
animal_models = PackedStringArray("animal_cow")
animal_styles = PackedStringArray("cow")
animals_each = 4
helper_jobs = PackedStringArray("harvester", "carrier")
""")


# ============================================================ characters (v3)
PROPS = ["sickle", "bag", "pencil", "bucket", "axe", "pickaxe", "hammer", "dolly", "crate", "hoe"]
# job id: (name, hat, hat colour, top, top colour, shirt colour, bottom, bottom colour, boots, boots colour,
#          accessories, accent, prop, slot, prop position, prop rotation, action, carry prop, signature colour)
OUTFITS = {
    "harvester": ("Harvester", "straw_wide", "e9c46a", "overalls", "4f7fbf", "fbfbf5", "jeans", "45709f", "work", "6b4a2e",
                  [], "d2a679", "sickle", "belt", (0.03, 0.02, 0), (0, 90, 180), "swipe", "", "4f7fbf"),
    "carrier": ("Runner", "flat_cap", "a67c52", "vest", "8a5a2b", "f4ecd8", "work_trousers", "6f5a45", "work", "4a3a30",
                ["gloves"], "d9b27c", "bag", "belt", (0.07, -0.06, -0.06), (0, 90, 0), "", "crate", "b08a5a"),
    "cashier": ("Cashier", "paper_cap", "fbf3df", "striped_apron", "5cb85a", "fbfbf5", "jeans", "4a4f5a", "sneakers", "f1ede4",
                ["name_badge"], "d2a679", "pencil", "ear", (0.01, 0.02, 0), (12, 0, 0), "", "", "5cb85a"),
    "feeder": ("Feeder", "beanie", "3f8f5a", "rubber_apron", "3f8f5a", "f4ecd8", "work_trousers", "6f6a5a", "rubber_tall", "2f6b45",
               [], "d2a679", "bucket", "hand", (0, -0.03, 0), (0, 0, 0), "pour", "", "3f8f5a"),
    "lumberjack": ("Lumberjack", "pompom", "c0392b", "flannel_check", "c0392b", "fbfbf5", "jeans", "3b5aa8", "work", "6b4a2e",
                   [], "d2a679", "axe", "back", (-0.1, -0.22, 0), (0, 90, 35), "chop", "", "c0392b"),
    "quarry_worker": ("Quarry worker", "miner_helmet", "f2c94c", "work_suit", "7d8792", "fbfbf5", "work_trousers", "6b7480", "work", "3a3a3f",
                      ["knee_pads"], "d2a679", "pickaxe", "back", (0.1, -0.22, 0), (0, 90, -35), "mine", "", "7d8792"),
    "builder": ("Builder", "hard_hat", "f7d038", "hivis", "f28c28", "fbfbf5", "jeans", "3b5aa8", "work", "6b4a2e",
                ["tool_belt"], "d2a679", "hammer", "belt", (0.06, -0.3, 0), (0, 90, 0), "hammer", "", "f28c28"),
    # Play-test 4: digs, composts and replants the farm blocks.
    "gardener": ("Gardener", "straw_wide", "d9b26a", "overalls", "6a8f3a", "fbfbf5", "work_trousers", "5a6b3a", "rubber_tall", "4a5a2a",
                 [], "d2a679", "bucket", "hand", (0, -0.03, 0), (0, 0, 0), "pour", "", "6a8f3a"),
    "loader": ("Loader", "cap_back", "2c3e66", "coverall", "2c3e66", "fbfbf5", "jeans", "2c3e66", "work", "3a3a3f",
               [], "d2a679", "dolly", "front", (0, 0, -0.62), (0, 0, 0), "", "", "2c3e66"),
}


def hexcol(h):
    return "Color(%s, 1)" % ", ".join("%.4g" % (int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4))


def gen_characters():
    for prop in PROPS:
        model_scene("characters/props/prop_%s.tscn" % prop, "Prop" + camel(prop), "prop_" + prop)
    for job, (name, hat, hat_c, top, top_c, shirt_c, bottom, bottom_c, boots, boots_c, acc, accent, prop, slot, pos, rot, action, carry, sig) in OUTFITS.items():
        ext = ['[ext_resource type="Script" path="res://characters/outfit_data.gd" id="1"]',
               '[ext_resource type="PackedScene" path="res://characters/props/prop_%s.tscn" id="2"]' % prop]
        body = ['script = ExtResource("1")', 'job_id = &"%s"' % job, 'display_name = "%s"' % name, 'hat = "%s"' % hat, "hat_color = " + hexcol(hat_c),
                'top = "%s"' % top, "top_color = " + hexcol(top_c), "top2_color = " + hexcol(shirt_c), 'bottom = "%s"' % bottom,
                "bottom_color = " + hexcol(bottom_c), 'boots = "%s"' % boots, "boots_color = " + hexcol(boots_c),
                "accessories = Array[String]([%s])" % ", ".join('"%s"' % a for a in acc), "accent_color = " + hexcol(accent),
                'prop_scene = ExtResource("2")', 'prop_slot = "%s"' % slot, "prop_position = Vector3(%s, %s, %s)" % tuple(num(float(v)) for v in pos),
                "prop_rotation = Vector3(%s, %s, %s)" % tuple(num(float(v)) for v in rot), 'action = &"%s"' % action]
        n = 3
        if carry:
            ext.append('[ext_resource type="PackedScene" path="res://characters/props/prop_%s.tscn" id="%d"]' % (carry, n))
            body.append('carry_scene = ExtResource("%d")' % n)
            n += 1
        icon = "art/icons/job_%s.png" % job
        if exists(icon) and exists(icon + ".import"):
            ext.append('[ext_resource type="Texture2D" path="res://%s" id="%d"]' % (icon, n))
            body.append('badge_icon = ExtResource("%d")' % n)
        body.append("signature_color = " + hexcol(sig))
        write("characters/outfits/%s.tres" % job,
              '[gd_resource type="Resource" script_class="OutfitData" load_steps=%d format=3]\n\n%s\n\n[resource]\n%s\n'
              % (len(ext) + 1, "\n".join(ext), "\n".join(body)))


def check():
    ids = {u["id"] for u in U}
    known = ids | {"restore_" + r[0] for r in RESTORATIONS}
    targets = set()
    for u in U:
        for p in u["prereqs"]:
            assert p in known, "unknown prerequisite %s" % p
        if u["target"]:
            assert u["target"] not in targets, "duplicate target " + u["target"]
            targets.add(u["target"])
    all_objects = {F + b[0] for b in BLOCKS} | {B + b[0] for b in BUILDINGS} | {S + camel(i) for i in SHELF_ORDER} \
        | {H + h for h in HELPERS} | {G + g[0] for g in GATES} | {P + p[0] for p in PENS} \
        | {O + b[0] for b in BAYS} | {"World/Storage/Horreo%d" % (k + 1) for k in range(len(HORREO_POS))}
    ids |= {"restore_" + r[0] for r in RESTORATIONS}
    for r in RESTORATIONS:
        for p in r[3]:
            assert p in ids, "unknown restoration prerequisite %s" % p
    for k, v in GATED.items():
        for one in v.split(","):
            assert one in ids, "unknown gate id %s" % one
        assert k not in targets, "gated node is also an unlock target: " + k
    for g in GOALS:
        if g[0] == "unlock":
            assert g[1] in ids, "unknown goal target %s" % g[1]
        assert g[0] != "tiles", "play-test 4: there are no field tiles"
    for r in REMOVED_UNLOCKS:
        assert r not in ids, "removed unlock is back: %s" % r
    missing = all_objects - targets - PREPLACED_TARGETS - set(GATED)
    assert not missing, "objects without an unlock: %s" % missing
    # Play-test 3: an upgrade comes up only once the building that sells it
    # stands (what it waits for needs that building first).
    needs = {u["id"]: u["prereqs"] for u in U}
    needs.update({"restore_" + r[0]: r[3] for r in RESTORATIONS})

    def leads_to(uid, goal, seen=None):
        seen = seen if seen is not None else set()
        if uid == goal:
            return True
        seen.add(uid)
        return any(leads_to(p, goal, seen) for p in needs.get(uid, []) if p not in seen)
    for st in STATIONS:
        if not st[6]:
            continue
        for up in UPGRADES:
            if up[1] in st[4]:
                req = pacing_plan.UPGRADE_REQUIRES.get(up[0], "")
                assert req and leads_to(req, st[6]), "upgrade %s is sold at the %s but comes before it" % (up[0], st[5])


if __name__ == "__main__":
    check()
    gen_data()
    gen_data_v2()
    gen_carriers()
    gen_chains()
    gen_achievements()
    gen_scenes()
    gen_main()
    gen_worlds()
    gen_characters()
    print("generated %d items, %d crops, %d recipes, %d unlocks, %d upgrades, %d helpers, %d restorations, %d goals" % (
        len(ITEMS), len(CROPS), len(RECIPES), len(U), len(UPGRADES), len(HELPERS), len(RESTORATIONS), len(GOALS)))

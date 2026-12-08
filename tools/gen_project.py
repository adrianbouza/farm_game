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
    ("wheat", "Wheat", 0.18, 3),
    ("tomato", "Tomato", 0.3, 6),
    ("pumpkin", "Pumpkin", 0.36, 11),
    ("strawberry", "Strawberry", 0.26, 14),
    ("flour", "Flour", 0.2, 12),
    ("sauce", "Tomato Sauce", 0.28, 24),
    ("bread", "Carrot Bread", 0.24, 36),
    ("pie", "Pumpkin Pie", 0.14, 54),
    ("jam", "Strawberry Jam", 0.25, 66),
    # ---- v2 (appended, so v1 files keep their names)
    ("log", "Log", 0.22, 2), ("plank", "Plank", 0.15, 4), ("stone", "Stone", 0.26, 2), ("brick", "Brick", 0.24, 6),
    ("water", "Water", 0.34, 0), ("hay", "Hay Bale", 0.31, 10), ("scraps", "Scraps", 0.24, 0),
    ("egg", "Egg", 0.25, 7), ("milk", "Milk", 0.44, 14), ("truffle", "Truffle", 0.24, 48), ("wool", "Wool", 0.3, 18),
    ("carton", "Egg Carton", 0.22, 54), ("cheese", "Cheese", 0.19, 48), ("cake", "Cake", 0.3, 96), ("cloth", "Cloth", 0.27, 72),
]
# id -> (category, sellable, description)
ITEM_META = {
    "carrot": ("crop", True, "The first crop of the farm. Sells cheap, grows fast."),
    "wheat": ("crop", True, "Golden grain. Mill it into flour or bale it into hay."),
    "tomato": ("crop", True, "Juicy and red. The Sauce Kitchen loves them."),
    "pumpkin": ("crop", True, "Big, slow and valuable. Goes into pies."),
    "strawberry": ("crop", True, "The best-selling raw crop. Makes jam."),
    "flour": ("processed", True, "Ground wheat. Sold as it is or baked."),
    "sauce": ("processed", True, "Three tomatoes in a jar."),
    "bread": ("processed", True, "Carrot bread, fresh from the Bakery."),
    "pie": ("processed", True, "Pumpkin pie. Customers queue for it."),
    "jam": ("processed", True, "Strawberry jam, the pride of Berry Hill."),
    "log": ("material", True, "Chopped in the Woodlot. Saw it into planks."),
    "plank": ("material", True, "Building material for coops, barns and repairs."),
    "stone": ("material", True, "Mined in the Quarry. Used for foundations and bricks."),
    "brick": ("material", True, "Fired in the Kiln from stone and a log."),
    "water": ("material", False, "Drawn from the Well. Animals need it. It cannot be sold."),
    "hay": ("processed", True, "Three wheat pressed into a bale. Cows and sheep eat it."),
    "scraps": ("material", False, "Made by Compost Bins from dumped items. Pig feed. It cannot be sold."),
    "egg": ("animal", True, "Laid by happy chickens."),
    "milk": ("animal", True, "Fresh from the cow."),
    "truffle": ("animal", True, "Sniffed out by pigs. Very valuable."),
    "wool": ("animal", True, "Sheared from the sheep of the meadow."),
    "carton": ("processed", True, "Six eggs, safely packed."),
    "cheese": ("processed", True, "Two milk turned into a wheel of cheese."),
    "cake": ("processed", True, "Flour, an egg and milk. The best thing the Bakery makes."),
    "cloth": ("processed", True, "Three wool woven on the Loom."),
}
CROP_TEXT = {
    "carrot": "Carrots regrow quickly. Walk over ripe plants to harvest them.",
    "wheat": "Wheat feeds the Stone Mill and the Hay Baler.",
    "tomato": "Tomatoes take a little longer and sell for more.",
    "pumpkin": "Pumpkins are slow to grow and worth the wait.",
    "strawberry": "Strawberries are the most valuable crop.",
}
# id, grow time, start tiles, max tiles, first extra tile cost, milestone tiles {tile number: {item: count}}
TILE_GROWTH = 1.22
# Play-test 3: a farm starts with $0; the first extra carrot tile is free, so the
# first goal ("Buy a carrot tile") can be met before the first sale.
FREE_TILES = {"carrot": 1}
# Play-test 3: crops whose seedling has its own look (the others share crop_sprout).
SPROUT_MODELS = {"tomato": "crop_sprout_tomato", "strawberry": "crop_sprout_strawberry"}
# v5 (2.2): small, slower fields. More output comes from upgrades and new crops.
CROPS = [
    ("carrot", 12.0, 3, 9, 15, {6: {"carrot": 4}, 9: {"carrot": 8}}),
    ("wheat", 15.0, 3, 9, 40, {6: {"carrot": 6}, 9: {"flour": 6}}),
    ("tomato", 18.0, 2, 6, 150, {4: {"flour": 6}, 6: {"flour": 10}}),
    ("pumpkin", 25.0, 2, 4, 500, {4: {"sauce": 6}}),
    ("strawberry", 20.0, 2, 6, 1500, {4: {"bread": 6}, 6: {"bread": 10}}),
]
# id, inputs, output, cycle time, input cap, output cap
RECIPES = [
    ("flour", {"wheat": 2}, "flour", 3.0, 8, 12),
    ("sauce", {"tomato": 3}, "sauce", 4.0, 9, 12),
    ("bread", {"flour": 1, "carrot": 1}, "bread", 5.0, 8, 12),
    ("pie", {"pumpkin": 1, "flour": 1}, "pie", 6.0, 8, 12),
    ("jam", {"strawberry": 3}, "jam", 5.0, 9, 12),
    # ---- v2
    ("plank", {"log": 1}, "plank", 3.0, 12, 16),
    ("brick", {"stone": 2, "log": 1}, "brick", 5.0, 12, 15),
    ("water", {}, "water", 1.5, 8, 20),
    ("hay", {"wheat": 3}, "hay", 4.0, 12, 12),
    ("carton", {"egg": 6}, "carton", 4.0, 12, 12),
    ("cheese", {"milk": 2}, "cheese", 6.0, 8, 12),
    ("cake", {"flour": 1, "egg": 1, "milk": 1}, "cake", 7.0, 8, 12),
    ("cloth", {"wool": 3}, "cloth", 6.0, 9, 12),
]
RECIPE_COUNT = {"plank": 2, "brick": 3}
RECIPE_TEXT = {
    "flour": "Grinds wheat into flour.", "sauce": "Cooks tomatoes into sauce.", "bread": "Bakes carrot bread.",
    "pie": "Bakes pumpkin pie.", "jam": "Boils strawberries into jam.", "plank": "Saws every log into two planks.",
    "brick": "Fires stone into bricks, burning one log per batch.", "water": "Fills buckets of water all day long.",
    "hay": "Presses wheat into hay bales for cows and sheep.", "carton": "Packs six eggs into a carton.",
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
    ("quick_hands", "Player", "Quick Hands", "up_hands", 10, 120, 1.6, "pickup_interval", -0.006, {}, "Pick-up every {from} to {to} s", [15, 40, 90]),
    # Play-test 3: the Workers Hut has room for 3 workers; every level adds 3 more.
    ("bigger_hut", "Helpers", "Bigger Hut", "up_hut", 6, 300, 2.7, "worker_slots", 3.0, {}, "Workers {from} to {to}", [60, 120, 300]),
    ("team_spirit", "Helpers", "Team Spirit", "up_coffee", 5, 1000, 1.8, "helper_speed_mult", 0.05, {}, "Helper speed {from%} to {to%}", [150, 300, 600]),
    ("fertiliser", "Fields", "Fertiliser", "up_fertiliser", 10, 150, 1.65, "grow_time_mult", -0.05, {}, "Grow time {from%} to {to%}", [25, 60, 120]),
    ("wide_shelves", "Farm Stand", "Wide Shelves", "shelf", 6, 300, 1.8, "shelf_capacity", 6.0, {}, "Shelf capacity {from} to {to}", [30, 70, 150]),
    ("stand_level", "Farm Stand", "Stand Level", "up_sign", 8, 500, 1.7, "stand_level", 1.0, {"spawn_interval": -0.3, "max_customers": 1.0},
     "Stand level {from} to {to}", [10, 25, 90]),
    ("premium_labels", "Farm Stand", "Premium Labels", "up_labels", 10, 1000, 1.75, "price_mult", 0.1, {}, "Sale prices {from%} to {to%}", [60, 140, 320]),
    ("piggy_bank", "Farm Stand", "Piggy Bank", "up_piggy", 5, 400, 2.2, "piggy_level", 1.0, {}, "Cash flies to you from further away, level {from} to {to}", [20, 60, 200]),
    ("night_shift", "Farm", "Night Shift", "up_night", 6, 2000, 1.9, "offline_cap_hours", 1.0, {}, "Offline cap {from} to {to} h", [300, 700, 1500]),
    # ---- v2
    ("wide_scythe", "Player", "Wide Scythe", "up_scythe", 6, 2000, 1.8, "scythe_level", 1.0, {}, "Harvest in a circle, level {from} to {to}", [250, 600, 1400]),
    ("sharp_tools", "Player", "Sharp Tools", "up_tools", 5, 1500, 1.7, "gather_speed_mult", 0.15, {}, "Chop and mine speed {from%} to {to%}", [200, 450, 1000]),
    ("wheelbarrow", "Player", "Wheelbarrow", "wheelbarrow", 1, 20000, 1.0, "wheelbarrow", 1.0, {"player_capacity": 40.0}, "Carry 40 more items", []),
    ("golden_crops", "Fields", "Golden Crops", "up_golden", 6, 5000, 1.9, "golden_chance", 0.005, {}, "Golden crop chance {from%1} to {to%1}", [800, 1800, 4000]),
    ("big_troughs", "Animals", "Big Troughs", "trough_feed", 4, 3000, 1.8, "trough_capacity", 10.0, {}, "Trough capacity {from} to {to}", [600, 1300, 2800]),
    ("water_pump", "Animals", "Water Pump", "up_pump", 1, 15000, 1.0, "water_pump", 1.0, {}, "Water troughs fill themselves", []),
    ("better_deals", "Orders", "Better Deals", "up_deals", 8, 4000, 1.8, "order_reward_mult", 0.1, {}, "Order bonus {from%} to {to%}", [700, 1600, 3500]),
]
# What customers carry (v4, Section 6): id, name, items (min, max), product types (min, max), stand level, share at level 8, prop model, pile
CARRIERS = [
    ("hands", "Hands", (1, 2), (1, 1), 0, 10, "", False),
    ("basket", "Wicker basket", (3, 5), (1, 2), 2, 20, "carrier_basket", False),
    ("trolley", "Shopping trolley", (6, 10), (2, 3), 4, 30, "carrier_trolley", True),
    ("cart", "Wooden hand cart", (12, 18), (2, 4), 6, 25, "carrier_cart", True),
    ("bike", "Cargo bike", (20, 30), (3, 4), 8, 15, "carrier_bike", True),
]
# v3 upgrade ids that became another upgrade (levels carry over on migration).
RENAMED_UPGRADES = {"bigger_sign": "stand_level", "coffee_machine": "team_spirit"}
UPGRADE_MATS = {"wheelbarrow": {"plank": 30}, "water_pump": {"brick": 20}}
UPGRADE_TEXT = {
    "bigger_basket": "Carry a taller stack.", "running_shoes": "Walk faster.", "quick_hands": "Pick up and drop items faster.",
    "bigger_hut": "Bunks for three more workers. The hut grows with every level.",
    "team_spirit": "A happy team works faster.", "fertiliser": "Crops regrow sooner.",
    "wide_shelves": "Shelves hold more stock.",
    "stand_level": "More customers, more often. Higher levels bring customers with baskets, trolleys, hand carts and cargo bikes.",
    "premium_labels": "Everything sells for more.", "piggy_bank": "Cash on the pad flies to you from further and further away.",
    "night_shift": "Earn for longer while away.",
    "wide_scythe": "Harvest every ripe plant around you at once.", "sharp_tools": "Trees and rocks give up their items faster.",
    "wheelbarrow": "Push a wheelbarrow: a much bigger load.", "golden_crops": "Now and then a crop grows golden, worth ten times as much.",
    "big_troughs": "Feed and water troughs hold more.", "water_pump": "Pipes water straight to every pen.",
    "better_deals": "Vehicle orders pay a bigger bonus.",
}

# ============================================================ map layout (play-test 3: one big farmland)
# North is -Z. From the road (south edge) northwards:
#   south row     Farmhouse, the market hall (Farm Stand, the hub), Loading Bay, Workers Hut, the hórreos
#   lane L1
#   farmland      one fenced block of five plots side by side: Pumpkin, Wheat, Carrot, Tomato,
#                 Strawberry. The Carrot plot (open from the start) is in the middle, straight north
#                 of the hall's till; the farm grows outwards from it (Wheat, Tomato, Pumpkin,
#                 Strawberry). The Barnyard lies to the west, the Seed Shed and the path to the
#                 footbridge to the east.
#   lane L3
#   workshop row  Bakery, Stone Mill, Old Windmill, Sauce Kitchen, Jam Cottage, each behind its plot
#                 (the input trays face the farmland, the products come out at the back)
#   lane L4
#   north row     Woodlot + Sawmill | Quarry + Brick Kiln, Train Station, then the railway
# The river runs north to south along the east side; the Sheep Meadow and the
# Loom are on its east bank, the harbour yard at its mouth.
WEST, EAST, NORTH = -42.0, 40.5, -28.0
SX = 3.0                       # x of the market hall and of the farmland's middle plot
PLOT_PITCH = 5.4
# Plot centres by crop (carrot, wheat, tomato, pumpkin, strawberry). The carrot plot is
# the middle one: the first minutes are a loop between it, its shelf and the till, so
# it sits right above the till (a west-to-east row put it 17 m away, and the pacing bot
# spent its first minutes walking).
PLOT_X = [SX + k * PLOT_PITCH for k in (0, -1, 1, -2, 2)]
BED = 4.2                      # every plot is a 4.2 m square bed; the tiles start 0.6 m in from its south edge
BED_S, BED_N = 1.3, -2.9       # south (hall) and north (workshop) edge of the beds
FARMLAND = (-11.7, -4.1, 29.4, 8.5)   # the fenced block (x, z, w, d): a farm track around and between the beds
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
OLD_BARN = (-28.0, BARNYARD_N + 1.9)   # its back wall closes the Barnyard's north fence


def plot_rect(k):
    """The fence (and veil) around plot k while it is locked: its bed and 0.2 m."""
    return (PLOT_X[k] - BED / 2 - 0.2, BED_N - 0.2, BED + 0.4, BED + 0.4)


ZONES = {  # name: (x, z, w, d)
    "home": (WEST, NORTH_ROW, EAST - WEST, 19.0 - NORTH_ROW),
    "golden_acres": plot_rect(1),
    "red_rows": plot_rect(2),
    "pumpkin_hollow": plot_rect(3),
    "berry_hill": plot_rect(4),
    "woodlot": (WEST, NORTH, LANE_A[0] - WEST, NORTH_ROW - NORTH),
    "barnyard": (WEST, BARNYARD_N, LANE_A[0] - WEST, L1[0] - BARNYARD_N),
    "quarry": (LANE_A[0], NORTH, EAST - LANE_A[0], NORTH_ROW - NORTH),
    "sheep_meadow": (47.5, -12.0, 19.0, 18.5),
    # Play-test 2: the harbour yard south of the road, at the river mouth.
    "harbour": (30.5, 24.0, 10.5, 14.0),
}
# Play-test 3: the plots' beds (drawn on the farmland's tracks).
BEDS = [(x - BED / 2, BED_N, BED, BED) for x in sorted(PLOT_X)]
RIVERS = [(41, -110, 6, 260)]
STONE_BRIDGE = (44, 21.5)
# Camera/veil rectangles of zones that differ from the painted ground (the meadow includes the river).
GATE_RECTS = {"sheep_meadow": (40.5, -12.0, 26.0, 18.5)}
# Camera rectangle of a zone when it is larger than its veil (lanes that open with it).
CAMERA_RECTS = {}
# The road runs far past anything the camera can show (see SpawnPlanner).
ROAD = (-130, 19, 280, 5)
WALK = (WEST - 0.5, NORTH - 0.5, 67.0 - (WEST - 0.5), 66.0)   # down to the harbour yard (fences keep the rest out)
FARM_RECT = (WEST - 0.5, NORTH - 0.5, 67.0 - (WEST - 0.5), 53.0)   # the farm without the harbour yard (scenery stays out)
HARBOUR_YARD = (30.5, 24.0, 10.5, 14.0)
HARBOUR_GAP_X = 34.0                                  # the opening in the south fence
# The farmer cannot follow the road over the stone bridge (customers can).
PLAYER_WALLS = [(EAST, 18.5, 1.0, 6.5)]
FARMHOUSE = (-27.0, 12.0)
PATHS = [
    (WEST, L1[0], EAST - WEST, L1[1] - L1[0]),            # L1, along the hall's farm side
    (-14.5, L1[1], 31.9, 19.0 - L1[1]),                  # the yard around the market hall
    (16.0, 15.0, 15.5, 4.0),                             # Loading Bay apron
    (LANE_A[0], NORTH_ROW, LANE_A[1] - LANE_A[0], L1[0] - NORTH_ROW),
    (LANE_E[0], NORTH_ROW, LANE_E[1] - LANE_E[0], L1[0] - NORTH_ROW),
    (WEST, L4[0], EAST - WEST, L4[1] - L4[0]),           # L4, behind the workshops
    (LANE_A[1], L3[0], LANE_E[0] - LANE_A[1], L3[1] - L3[0]),   # L3, between the farmland and the workshops
    (FARMHOUSE[0] + 2.9, L1[1], 2.4, 11.5),              # Farmhouse: from L1 down its east side ...
    (FARMHOUSE[0] - 2.4, FARMHOUSE[1] + 3.3, 7.0, 2.4),  # ... to the front steps
    (LANE_E[1], -1.0, 47.0 - LANE_E[1], 2.2),            # to the footbridge ...
    (47.0, -1.0, 8.0, 2.2),                              # ... and across it
    (HARBOUR_GAP_X - 1.4, 24.0, 2.8, 4.6),               # into the harbour yard
    (31.5, 28.6, 9.0, 9.0),                              # the harbour quay
]
QUARRY_GATE_X = -5.0   # east of the Bakery's pads in lane L4
# name, zone display name, x, z, yaw, zone key
GATES = [
    ("GateGoldenAcres", "Golden Acres", PLOT_X[1], BED_S + 0.2, 0, "golden_acres"),
    ("GateRedRows", "Red Rows", PLOT_X[2], BED_S + 0.2, 0, "red_rows"),
    ("GatePumpkinHollow", "Pumpkin Hollow", PLOT_X[3], BED_S + 0.2, 0, "pumpkin_hollow"),
    ("GateBerryHill", "Berry Hill", PLOT_X[4], BED_S + 0.2, 0, "berry_hill"),
    ("GateWoodlot", "Woodlot", -22.5, NORTH_ROW, 0, "woodlot"),
    ("GateQuarry", "Quarry", QUARRY_GATE_X, NORTH_ROW, 0, "quarry"),
    ("GateBarnyard", "Barnyard", LANE_A[0], -0.5, 90, "barnyard"),
    ("GateSheepMeadow", "Sheep Meadow", EAST, 0.1, 90, "sheep_meadow"),
]
GAP = 1.75  # half width of a gate opening (the gate's posts stand on the fence's line at +-GAP)


def opening(centre, half=1.2):
    """A gap in a fence with no gate in it (a farm track goes through)."""
    return (centre, half)


# The farmland's gaps line up with the hall's north doors (south side). On the
# north side there is one behind every plot, straight across lane L3 to its
# workshop's trays: crops go from the bed to the trays without a detour round
# the beds (gaps between the beds made the walk 2 m longer each way).
FARM_DOORS_X = [SX - 8.1, SX, SX + 8.1]
FARM_BACK_X = sorted(PLOT_X)
# fences: (axis, fixed coordinate, from, to, [gate centres or opening(centre, half)])
FENCES = [
    # the edge of the farm
    ("z", WEST, NORTH, 19, []), ("x", NORTH, WEST, EAST, []), ("z", EAST, NORTH, 19, [0.1]),
    ("x", 19, WEST, -13.0, []), ("x", 19, 31.0, EAST, []), ("x", 24, WEST, 41.0, [HARBOUR_GAP_X]), ("x", 24, 41.0, 47.0, []),
    # the harbour yard (the river side is the quay: the ship's slots are on it)
    ("z", 30.5, 24.0, 38.0, []), ("x", 38.0, 30.5, 41.0, []), ("z", 41.0, 24.0, 38.0, []),
    # the north row: Woodlot | Quarry
    ("x", NORTH_ROW, WEST, EAST, [-22.5, QUARRY_GATE_X]), ("z", LANE_A[0], NORTH, NORTH_ROW, []),
    # the Barnyard (the Old Barn's back wall closes the north side between its corners)
    ("x", BARNYARD_N, WEST, OLD_BARN[0] - 2.6, []), ("x", BARNYARD_N, OLD_BARN[0] + 2.6, LANE_A[0], []),
    ("z", LANE_A[0], BARNYARD_N, L1[0], [-0.5]), ("x", L1[0], WEST, LANE_A[0], []),
    # the farmland: one fenced block with gaps to the hall, the workshops and the side lanes
    ("x", FL_Z1, FL_X0, FL_X1, [opening(x) for x in FARM_DOORS_X]),
    ("x", FL_Z0, FL_X0, FL_X1, [opening(x, 1.0) for x in FARM_BACK_X]),
    ("z", FL_X0, FL_Z0, FL_Z1, [opening(0.15)]), ("z", FL_X1, FL_Z0, FL_Z1, [opening(0.15)]),
    # the footbridge and the Sheep Meadow
    ("x", -1.65, EAST, 47.5, []), ("x", 1.85, EAST, 47.5, []),
    ("z", 47.5, -12.0, 6.5, [opening(0.1, GAP)]), ("x", -12.0, 47.5, 66.5, []), ("x", 6.5, 47.5, 66.5, []), ("z", 66.5, -12.0, 6.5, []),
]


def plot_fence(k):
    x0, z0, w, d = plot_rect(k)
    return [("x", z0 + d, x0, x0 + w, [PLOT_X[k]]), ("z", x0, z0, z0 + d, []), ("z", x0 + w, z0, z0 + d, []), ("x", z0, x0, x0 + w, [])]


# Fences that are taken away when a gate opens (same format): the locked plot
# becomes open ground inside the farmland.
PLOT_FENCES = {
    "GateGoldenAcres": plot_fence(1),
    "GateRedRows": plot_fence(2),
    "GatePumpkinHollow": plot_fence(3),
    "GateBerryHill": plot_fence(4),
}
# name, crop, cols, rows, x, z, corner nearest the path (sign of x, sign of z).
# The tiles of every plot line up 0.6 m inside its bed's south edge.
GRID_S = BED_S - 0.6
FIELDS = [
    ("CarrotField1", "carrot", 3, 3, PLOT_X[0], GRID_S - 1.5, (1, 1)),
    ("WheatField1", "wheat", 3, 3, PLOT_X[1], GRID_S - 1.5, (-1, 1)),
    ("TomatoField1", "tomato", 3, 2, PLOT_X[2], GRID_S - 1.0, (1, 1)),
    ("PumpkinField1", "pumpkin", 2, 2, PLOT_X[3], GRID_S - 1.0, (1, 1)),
    ("StrawberryField1", "strawberry", 3, 2, PLOT_X[4], GRID_S - 1.0, (-1, 1)),
]
FIELD_POS = {f[0]: f for f in FIELDS}
# name, scene, x, z, yaw. Trays are on a building's local -X side and output
# pads on +X: yaw 90 puts the trays south (towards the farmland) and the outputs north.
BUILDINGS = [
    ("HelperHut", "helper_hut", 22.5, 10.5, 0),
    ("StoneMill", "stone_mill", PLOT_X[1], WORKSHOP_Z, 90),
    ("SauceKitchen", "sauce_kitchen", PLOT_X[2], WORKSHOP_Z, 90),
    ("Bakery", "bakery", PLOT_X[3], WORKSHOP_Z - 2.0, 90),
    ("JamCottage", "jam_cottage", PLOT_X[4], WORKSHOP_Z, 90),
    ("Sawmill", "sawmill", -19.0, -24.3, 0), ("Kiln", "kiln", 16.5, -24.0, 0), ("Well", "well", -39.5, -11.0, 0),
    ("HayBaler", "hay_baler", -20.0, -11.0, 0), ("EggPacker", "egg_packer", -35.5, 1.8, 0), ("Dairy", "dairy", -25.0, 1.8, 0),
    ("Loom", "loom", 57.0, 2.6, 180),
]
BUILDING_POS = {b[0]: b for b in BUILDINGS}
# Play-test 3: a bigger market hall (24.8 x 12.1 m) with room between the
# displays. Three rows of six face the south door (customers browse on a row's
# south side, the farmer restocks from its north side). The north row, next to
# the farmland's doors, holds the crops and flour under their plots; carrots and
# flour flank the middle aisle, which runs from the middle north door (straight
# down from the carrot plot) to the south door, with the checkout at its north end.
# The middle row has the Bakery's goods on the west (the Bakery is west) and the
# Sauce Kitchen's and Jam Cottage's on the east. Displays are 3.4 m apart (1.5 m
# between their ends) and the aisles between the rows are 2.4 m wide.
STAND = (SX, 12.5)
ROWS_Z = (-3.4, 0.0, 3.4)
COLS_X = (-9.7, -6.3, -2.9, 2.9, 6.3, 9.7)
SHELVES = {}
for _items, _z in ((["pumpkin", "wheat", "flour", "carrot", "tomato", "strawberry"], ROWS_Z[0]),
                   (["bread", "pie", "cake", "sauce", "jam", "truffle"], ROWS_Z[1]),
                   (["wool", "cloth", "egg", "carton", "milk", "cheese"], ROWS_Z[2])):
    for _x, _item in zip(COLS_X, _items):
        SHELVES[_item] = (_x, _z, 0)
ROW_Z = ROWS_Z[1]
SHELF_ORDER = list(SHELVES)
STALL_ITEMS = ["egg", "milk", "truffle", "wool", "carton", "cheese", "cake", "cloth"]
# The till is pulled 1.2 m north of the middle row, towards the farm doors: the
# farmer serves there until a Cashier is hired. The queue runs south down the aisle.
CHECKOUT = (0, ROWS_Z[1] - 1.2)
CASH_PAD = (0, CHECKOUT[1] - 2.75)     # the cash table, just behind the counter
# Far ends of the road; SpawnPlanner picks the points customers really use.
ROAD_ENDS = [(-125, 20.2), (145, 20.2)]
# In the hall, in the aisle between the north and middle rows: near the till but
# out of the cash table's reach (standing on it would pick the cash up at once).
PLAYER_START = (SX - 4.6, STAND[1] - 1.7)
# Play-test 3: the Seed Shed (Fields upgrades station, about 4.5 x 4 m) stands at the
# farmland's east edge, its door (local +Z) facing the east lane with a 2 x 2 m mat in front.
SEED_SHED = (22.2, -3.4, -90)  # play-test 3: Fields upgrades station (built by the upgrades code)
# Ground kept free for the upgrade stations (x, z, w, d): the Seed Shed's footprint
# and 2.5 m in front of the doors that get a 2 x 2 m mat.
RESERVED = {
    "SeedShed": (SEED_SHED[0] - 2.0, SEED_SHED[1] - 2.25, 4.0, 4.5),
    "SeedShedMat": (SEED_SHED[0] - 4.0 - 0.25, SEED_SHED[1] - 1.25, 2.5, 2.5),
    "FarmhouseDoor": (FARMHOUSE[0] - 0.9 - 1.25, FARMHOUSE[1] + 3.3, 2.5, 2.5),
    "HelperHutDoor": (22.5 - 1.25, 10.5 + 1.15, 2.5, 2.5),   # clear of the hut's collider (it ends at +1.0)
    "OldBarnDoor": (OLD_BARN[0] - 1.25, OLD_BARN[1] + 2.3, 2.5, 2.5),
    "LoadingBaySpot": (31.0, 15.0, 2.5, 2.5),
}
# Play-test 3: the hórreos (Galician granaries) replace the Storage Shed and the
# Warehouse. They stand east of the Workers Hut, turned 45 degrees so that their long
# side runs north-east to south-west, across the camera's view: both end pads stay in
# sight (a north or west pad would hide behind the building). The push pad is at the
# east end, the pull pad at the west end. Six fit in two columns of three: 6 m apart
# along their length (0.8 m between the pads in the middle), rows 3.3 m apart towards
# the camera. Numbered row by row from the back (north) row.
HORREO_YAW = -45.0   # Godot yaw: local +z (the pull end) points south-west


def _horreo_pos(row, col, base=(30.3, 6.0)):
    u, w = (col - 0.5) * 6.0, row * 3.3          # along the length (north-east), towards the camera (south-east)
    r = math.sqrt(0.5)
    return (round(base[0] + (u + w) * r, 2), round(base[1] + (w - u) * r, 2))


HORREO_POS = [_horreo_pos(r, c) for r in range(3) for c in range(2)]
# id, money, materials, extra prerequisites (each also needs the one before it)
HORREOS = [
    ("horreo_1", 800, {}, ["gate_woodlot"]),
    ("horreo_2", 1500, {}, []),
    ("horreo_3", 3000, {"stone": 20}, ["gate_quarry"]),
    ("horreo_4", 6000, {"stone": 30, "plank": 30}, ["restore_old_barn"]),
    ("horreo_5", 10000, {"stone": 40, "brick": 30}, []),
    ("horreo_6", 15000, {"stone": 50, "plank": 40, "brick": 40}, []),
]

F = "World/Fields/"
B = "World/Buildings/"
S = "World/FarmStand/Shelf"
H = "World/Helpers/"
G = "World/Zones/"

# Helpers: name -> (job, source, dest, item, colour variant, home x, home z)
HELPERS = {}


def harvester(name, field, x, z, variant=0):
    HELPERS[name] = (0, F + field, "", "", variant, x, z)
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


def field(name):
    f = FIELD_POS[name]
    return dict(target=F + name, pad=(f[4], f[5]), fp=(f[2] + 0.5, f[3] + 0.5))


def shelf(item):
    x, z, _yaw = SHELVES[item]
    return dict(target=S + camel(item), pad=(x + STAND[0], z + STAND[1]), fp=(2.0, 1.2) if _yaw in (0, 180) else (1.2, 2.0))


def building(name):
    b = BUILDING_POS[name]
    return dict(target=B + name, pad=(b[2], b[3]), fp=(3.0, 3.0) if b[4] in (0, 180) else (2.6, 3.0))


def worker(path):
    h = HELPERS[path.split("/")[-1]]
    return dict(target=path, pad=(h[5], h[6]), fp=(1.7, 1.7))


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


def hire_harvester(uid, name, cost, prereqs, node, fieldname, x, z, variant=0):
    unlock(uid, name, "worker", cost, {}, prereqs + ["helper_hut"], worker(harvester(node, fieldname, x, z, variant)),
           text="Harvests the field and carries each load to its shelf, a workshop that uses it, or a hórreo.")


def hire_runner(uid, name, cost, prereqs, node, src, x, z, variant=0, track="main"):
    unlock(uid, name, "worker", cost, {}, prereqs + ["helper_hut"], worker(runner(node, src, x, z, variant)), track=track,
           text="Carries what the workshop makes to its shelf, to a workshop that uses it, or to a hórreo.")


# Play-test 3: where pads go. Gate pads on the farm track in front of each plot, hiring
# pads for the harvesters in lane L1 (between the hall's doors), runners behind their workshop.
PLOT_PAD_Z = BED_S + 0.2 + 1.45
HIRE_Z = (L1[0] + L1[1]) / 2
RUN_Z = -17.5
# Costs are solved by tools/pacing_plan.py and checked by the pacing bot (docs/pacing).
unlock("start", "Home Field", "preplaced", 0, {}, [], dict(target="", pad=None, fp=None))
# ---- Zone 2: Golden Acres (the carrot field grows tile by tile before it)
unlock("gate_golden_acres", "Golden Acres", "expansion", 60, {}, [], gate("GateGoldenAcres", PLOT_X[1], PLOT_PAD_Z))
unlock("wheat_field_1", "Wheat Field", "field", 25, {}, ["gate_golden_acres"], field("WheatField1"))
unlock("wheat_shelf", "Wheat Shelf", "shelf", 25, {}, ["wheat_field_1"], shelf("wheat"))
unlock("helper_hut", "Workers Hut", "building", 40, {}, ["wheat_field_1"], building("HelperHut"),
       text="Workers are hired here. Stand on its door mat to hire, train and make room for more.")
hire_harvester("harvester_carrot_1", "Carrot Harvester", 120, ["gate_golden_acres"], "HarvesterCarrot1", "CarrotField1", PLOT_X[0] + 2.7, HIRE_Z)
unlock("cashier", "Cashier", "worker", 80, {}, ["wheat_shelf", "helper_hut"], worker(cashier("Cashier", 17.6, 8.6)),
       text="Serves the checkout so you never have to stand there.")
unlock("stone_mill", "Stone Mill", "building", 250, {}, ["wheat_field_1"], building("StoneMill"))
unlock("flour_shelf", "Flour Shelf", "shelf", 80, {}, ["stone_mill"], shelf("flour"))
hire_harvester("harvester_wheat_1", "Wheat Harvester", 250, ["stone_mill"], "HarvesterWheat1", "WheatField1", PLOT_X[1], HIRE_Z, 1)
hire_runner("carrier_flour_shelf", "Runner: Stone Mill", 350, ["harvester_wheat_1", "flour_shelf"], "RunnerStoneMill", B + "StoneMill", PLOT_X[1], RUN_Z, 1)
# ---- Zone 3: Red Rows
unlock("gate_red_rows", "Red Rows", "expansion", 700, {}, ["flour_shelf"], gate("GateRedRows", PLOT_X[2], PLOT_PAD_Z))
unlock("tomato_field_1", "Tomato Field", "field", 200, {}, ["gate_red_rows"], field("TomatoField1"))
unlock("tomato_shelf", "Tomato Shelf", "shelf", 200, {}, ["tomato_field_1"], shelf("tomato"))
unlock("sauce_kitchen", "Sauce Kitchen", "building", 1200, {}, ["tomato_field_1"], building("SauceKitchen"))
unlock("sauce_shelf", "Sauce Shelf", "shelf", 400, {}, ["sauce_kitchen"], shelf("sauce"))
hire_harvester("harvester_tomato_1", "Tomato Harvester", 900, ["sauce_kitchen"], "HarvesterTomato1", "TomatoField1", PLOT_X[2], HIRE_Z)
hire_runner("carrier_sauce_shelf", "Runner: Sauce Kitchen", 1100, ["harvester_tomato_1", "sauce_shelf"], "RunnerSauceKitchen", B + "SauceKitchen", PLOT_X[2] + 0.6, RUN_Z, 1)
# ---- Zone 4: Pumpkin Hollow
unlock("gate_pumpkin_hollow", "Pumpkin Hollow", "expansion", 5000, {}, ["sauce_kitchen", "gate_quarry"], gate("GatePumpkinHollow", PLOT_X[3], PLOT_PAD_Z))
unlock("pumpkin_field_1", "Pumpkin Patch", "field", 1200, {}, ["gate_pumpkin_hollow"], field("PumpkinField1"))
unlock("pumpkin_shelf", "Pumpkin Shelf", "shelf", 1200, {}, ["pumpkin_field_1"], shelf("pumpkin"))
unlock("bakery", "Bakery", "building", 6000, {}, ["pumpkin_field_1"], building("Bakery"))
unlock("bread_shelf", "Bread Shelf", "shelf", 2500, {}, ["bakery"], shelf("bread"))
unlock("bakery_pie", "Bakery: Pie Recipe", "recipe_slot", 3500, {}, ["bakery"], dict(target="", pad=(PLOT_X[3] - 4.8, RUN_Z), fp=(1.8, 1.8)))
unlock("pie_shelf", "Pie Shelf", "shelf", 2500, {}, ["bakery_pie"], shelf("pie"))
hire_harvester("harvester_pumpkin_1", "Pumpkin Harvester", 4000, ["bakery"], "HarvesterPumpkin1", "PumpkinField1", PLOT_X[3], HIRE_Z, 1)
hire_runner("carrier_bread_shelf", "Runner: Bakery", 5000, ["bread_shelf"], "RunnerBakery", B + "Bakery", PLOT_X[3] - 0.8, RUN_Z)
# ---- Zone 5: Berry Hill
unlock("gate_berry_hill", "Berry Hill", "expansion", 40000, {}, ["bakery"], gate("GateBerryHill", PLOT_X[4], PLOT_PAD_Z))
unlock("strawberry_field_1", "Strawberry Rows", "field", 9600, {}, ["gate_berry_hill"], field("StrawberryField1"))
unlock("strawberry_shelf", "Strawberry Shelf", "shelf", 11000, {}, ["strawberry_field_1"], shelf("strawberry"))
unlock("jam_cottage", "Jam Cottage", "building", 50000, {}, ["strawberry_field_1"], building("JamCottage"))
unlock("jam_shelf", "Jam Shelf", "shelf", 24000, {}, ["jam_cottage"], shelf("jam"))
hire_harvester("harvester_strawberry_1", "Strawberry Harvester", 12000, ["jam_cottage"], "HarvesterStrawberry1", "StrawberryField1", PLOT_X[4], HIRE_Z)
hire_runner("carrier_jam_shelf", "Runner: Jam Cottage", 10000, ["harvester_strawberry_1", "jam_shelf"], "RunnerJamCottage", B + "JamCottage", PLOT_X[4] + 2.8, RUN_Z, 1)


# ---- v5 (8.3): the Farm Stand grows into a store. Cash for the Stall and the
# Shop comes from the pacing plan; the Stall has no planks in it because the
# Woodlot only opens at minute 15 and the Stall is due around minute 6.
STAND_PAD = (-12.0, 9.2)    # west of the hall, clear of its doors
stage("stand_stall", "Farm Stall", "stand", 400, {}, [], STAND_PAD, requires={"stand_level": 3},
      text="A wooden stall with a striped awning. Room for 6 shelves, a queue of 6, customers with baskets, +5% on every sale.",
      effects={"shelf_slots": 4.0, "queue_max": 2.0, "carrier_tier_max": 1.0, "price_mult": 0.05})
stage("stand_shop", "Farm Shop", "stand", pacing_plan.stage_money("stand_shop", 6000), {"plank": 40, "brick": 30}, ["stand_stall"], STAND_PAD,
      requires={"stand_level": 5},
      text="An open-fronted shop with a second till. Room for 10 shelves, customers with trolleys, +10% on every sale.",
      effects={"shelf_slots": 4.0, "queue_max": 2.0, "tills": 1.0, "carrier_tier_max": 1.0, "price_mult": 0.05})
stage("stand_store", "Country Store", "stand", 40000, {"brick": 80, "plank": 60, "cloth": 10}, ["stand_shop"], STAND_PAD, hearts=8,
      requires={"stand_level": 7},
      text="A brick-and-timber store with a third till. Room for every shelf, hand carts and cargo bikes, 4 more customers, +15% on every sale.",
      effects={"shelf_slots": 8.0, "queue_max": 2.0, "tills": 1.0, "carrier_tier_max": 2.0, "max_customers": 4.0, "price_mult": 0.05})
# ---- v5 (8.4): the Farmhouse grows after its restoration.
HOUSE_PAD = (FARMHOUSE[0] + 3.9, FARMHOUSE[1] + 3.6)
stage("farmhouse_porch", "Porch and Garden", "farmhouse", 5000, {"plank": 30}, ["restore_farmhouse"], HOUSE_PAD, hearts=5,
      text="A porch with a rocking chair and a kitchen garden. Change the farmer's outfit at the porch; Welcome Back earnings x1.25.",
      effects={"offline_mult": 0.25})
stage("farmhouse_kitchen", "Kitchen Extension", "farmhouse", 20000, {"plank": 50, "brick": 40}, ["farmhouse_porch"], HOUSE_PAD, hearts=8,
      text="A big farmhouse kitchen and a herb patch. Family recipes: +5% on everything the workshops make.",
      effects={"processed_price_mult": 0.05})
stage("farmhouse_grand", "Grand Farmhouse", "farmhouse", 60000, {"brick": 80, "plank": 60, "cloth": 15}, ["farmhouse_kitchen"], HOUSE_PAD, hearts=15,
      text="A second floor, a balcony and a flag. A trophy wall shows the product stars; +5% on every sale.",
      effects={"price_mult": 0.05})


def _solve_prices():
    crops = [dict(id=c[0], start=c[2], max=c[3], first=c[4], milestones=c[5]) for c in CROPS]
    ups = [dict(id=u[0], max=u[4], base=u[5], growth=u[6], mats=UPGRADE_MATS.get(u[0], {}), early=pacing_plan.early_costs(u[0], u[11]),
                requires=pacing_plan.UPGRADE_REQUIRES.get(u[0], "")) for u in UPGRADES]
    return pacing_plan.solve(U, crops, ups, TILE_GROWTH)


# Purchases that no longer exist, with the price a save paid for them (it is paid back once).
# v4 removed the "Field 2" pads (fields grow tile by tile).
REMOVED_UNLOCKS = {"carrot_field_2": 40, "wheat_field_2": 400, "tomato_field_2": 2000, "pumpkin_field_2": 8000, "strawberry_field_2": 12000}
# v5 (11.2): helpers carry whole jobs, so the carriers that only moved field
# baskets, the second harvesters and two long conveyors are gone (v4 prices).
REMOVED_UNLOCKS.update({
    "carrier_carrot_shelf": 25, "carrier_wheat_mill": 25, "carrier_tomato_kitchen": 65, "harvester_carrot_2": 90,
    "carrier_wheat_shelf": 100, "carrier_pumpkin_bakery": 350, "carrier_flour_bakery": 350, "carrier_carrot_bakery": 400,
    "carrier_pie_shelf": 500, "harvester_wheat_2": 550, "harvester_tomato_2": 650, "carrier_tomato_shelf": 750,
    "carrier_strawberry_jam": 1300, "harvester_pumpkin_2": 2200, "carrier_pumpkin_shelf": 2600, "harvester_strawberry_2": 5700,
    "carrier_strawberry_shelf": 450, "carrier_log_sawmill": 500, "carrier_stone_kiln": 4500, "belt_planks": 8000,
    "carrier_egg_shelf": 4000, "carrier_wheat_baler": 4000, "carrier_milk_shelf": 6000,
    # v5 follow-up: conveyors and output chutes are gone, the helpers do that work.
    "belt_eggs": 5000, "belt_hay": 6000, "chute_sauce": 3000,
})
# Upgrades that no longer exist -> what a save paid in total for each level (index = level - 1).
REMOVED_UPGRADES = {"faster_belts": [1000, 3400, 8400, 17400]}
# Play-test 2: every helper levels up on its own (tap the helper), so the
# farm-wide Helper Boots and Helper Bags are gone (v5 prices, levels 1-10).
REMOVED_UPGRADES.update({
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
    ("ChickenPen", "chicken", -37.0, -5.5, 8, 4),
    ("CowPen", "cow", -28.5, -5.5, 8, 4),
    ("PigPen", "pig", -20.0, -5.5, 8, 4),
    ("SheepPen", "sheep", 56.5, -5.5, 8, 4),
]
PEN_POS = {p[0]: p for p in PENS}
# id, name, feed, product, cycle, start, max, pen cost, extra cost, sound, text
ANIMALS = [
    ("chicken", "Chicken", ["wheat"], "egg", 8.0, 3, 8, 2000, 300, "cluck", "Chickens eat wheat and lay eggs."),
    ("cow", "Cow", ["hay"], "milk", 12.0, 1, 4, 8000, 1500, "moo", "Cows eat hay and give milk."),
    ("pig", "Pig", ["scraps", "carrot"], "truffle", 20.0, 1, 4, 15000, 3000, "oink", "Pigs eat scraps or carrots and dig up truffles."),
    ("sheep", "Sheep", ["hay"], "wool", 15.0, 2, 6, 25000, 2500, "baa", "Sheep eat hay and grow wool."),
]
# id, name, item, yield, interval, regrow, model, depleted model, sound, text
RESOURCE_NODES = [
    ("tree", "Tree", "log", 4, 0.35, 30.0, "wood_tree", "wood_stump", "chop", "Stand next to a tree to chop it. It grows back."),
    ("rock", "Rock", "stone", 4, 0.45, 40.0, "rock", "rock_rubble", "mine", "Stand next to a rock to mine it. It comes back."),
]
# node, area name, node id, points, signpost
GATHER = [
    ("Woodlot", "Woodlot", "tree", [(x, z) for z in (-26.0, -23.4, -20.8) for x in (-39.0, -35.5, -32.0, -28.5)], (-25.0, -18.4)),
    ("Quarry", "Quarry", "rock", [(x, z) for z in (-25.6, -22.0) for x in (1.0, 4.3, 7.6, 10.9)], (QUARRY_GATE_X - 2.3, -18.4)),
]
# id, name, stages, prerequisites, effect text, stat effects, model, replaced, (x, z, yaw), pad offset, pad size, solid, text
RESTORATIONS = [
    ("sawmill", "Sawmill Shack", [dict(materials={"log": 12}, piece_count=10), dict(money=pacing_plan.restoration_money("sawmill", 1500), piece_count=8)],
     ["gate_woodlot"], "Opens the Sawmill (1 log makes 2 planks).", {}, "sawmill", True,
     (-19.0, -24.3, 0), (0, 0, 3.3), (3.0, 2.2), True, "Grandpa's old sawmill. The blade still turns."),
    ("kiln", "Brick Kiln", [dict(materials={"stone": 30}, piece_count=10), dict(materials={"plank": 20}, piece_count=8)],
     ["gate_quarry"], "Opens the Brick Kiln (2 stone and 1 log make 3 bricks).", {}, "kiln", True,
     (16.5, -24.0, 0), (0, 0, 3.2), (3.0, 2.2), True, "A crumbling kiln at the edge of the quarry."),
    ("old_barn", "Old Barn", [dict(materials={"stone": 30}, piece_count=8), dict(materials={"plank": 40}, piece_count=12),
                              dict(materials={"plank": 60, "brick": 30}, hearts=4, piece_count=14)],
     ["restore_sawmill"], "Opens the Barnyard: chickens, cows and pigs.", {}, "old_barn", False,
     (OLD_BARN[0], OLD_BARN[1], 0), (0, 0, -3.1), (3.0, 2.2), True, "The heart of the old family farm."),
    ("river_bridge", "Old Footbridge", [dict(materials={"log": 20}, piece_count=8), dict(materials={"plank": 40, "stone": 30}, piece_count=14)],
     ["restore_old_barn", "gate_pumpkin_hollow"], "Opens the Sheep Meadow across the river.", {}, "bridge", False,
     # The pad is on the farm side of the river (local +Z is world -X at yaw -90).
     (44, 0.1, -90), (0, 0, 4.7), (2.2, 2.0), False, "Washed away years ago. The meadow lies beyond."),
    ("windmill", "Old Windmill", [dict(materials={"brick": 30}, piece_count=8), dict(materials={"plank": 40, "wheat": 30}, piece_count=10),
                                  dict(materials={"cloth": 10}, hearts=8, piece_count=8)],
     ["restore_old_barn", "stone_mill"], "The Stone Mill works twice as fast.",
     {"mill_speed_mult": 1.0}, "windmill", False,
     (PLOT_X[0], WORKSHOP_Z, 0), (0, 0, 3.3), (2.2, 3.0), True, "Its sails need new cloth."),
    ("farmhouse", "Farmhouse", [dict(materials={"stone": 40}, piece_count=8), dict(materials={"plank": 80}, piece_count=14),
                                dict(materials={"brick": 60}, hearts=10, piece_count=12)],
     ["restore_river_bridge"], "Offline cap +2 h and every price +10%.", {"offline_cap_hours": 2.0, "price_mult": 0.1}, "farmhouse", False,
     (FARMHOUSE[0], FARMHOUSE[1], 0), (3.9, 0, 0), (2.2, 3.0), True, "Home. It deserves a new roof."),
    # Play-test 2: the harbour can be built again; cargo ships then call at its quay.
    ("harbour", "Harbour", [dict(materials={"plank": 80}, piece_count=10), dict(materials={"stone": 60, "brick": 50}, piece_count=12),
                            dict(hearts=12, piece_count=8)],
     ["horreo_3", "restore_old_barn"], "Cargo ships call at the quay for big orders.", {}, "dock", False,
     # On the river bank (yaw 90: local -Z is west, towards the gate).
     (37.8, 26.6, 90), (0, 0, -4.0), (2.0, 3.0), True, "An old quay where the river meets the sea."),
    # v5: the last project of Green Valley (the finale, Section 8.1).
    ("train_station", "Train Station", [dict(materials={"plank": 80}, piece_count=10), dict(materials={"brick": 60, "stone": 50}, piece_count=14),
                                        dict(hearts=15, piece_count=8)],
     ["restore_farmhouse", "restore_windmill"], "The Grand Opening: tourist trains bring visitors to the store.", {}, "station", False,
     (35.5, -24.6, 0), (-4.4, 0, 0), (2.2, 3.0), True, "The branch line still runs past the farm."),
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
    ("PickupBay", "pickup", 19.5, 20.3, 180, 2.9, 1.7, "BayCashPad", {"drive_distance": "133.0"}),
    ("VanBay", "van", 25.5, 20.3, 180, 2.9, 1.7, "BayCashPad", {"drive_distance": "127.0"}),
    # On the river, sailing in from the sea (south) and back; the slots are on the west quay.
    ("ShipBay", "cargo_ship", 44.0, 33.3, 90, -4.3, 2.2, "ShipCashPad", {"return_same_way": "true", "drive_distance": "106.0"}),
]
BAY_POS = {b[0]: b for b in BAYS}
CASH_PADS = [("BayCashPad", 22.5, 16.9, "loading_bay"), ("ShipCashPad", 34.0, 35.4, "cargo_ship")]
ORDERS_BOARD = (29.2, 16.2)
GIFT_CRATE = (-15.0, 15.6)
# node, x, z, yaw, gate unlock id ("" = always there). The drop pad is on the
# bin's local +Z side. v5 (2.4): one at the start, one more in every area.
BINS = [
    # play-test 3: on the farm track between the plots' pads, in the lanes either side of
    # the farmland, and behind the workshops (at least 5 m from any other bin)
    ("BinHome", PLOT_X[0] + 2.7, BED_S + 2.3, 180, ""),
    ("BinGoldenAcres", PLOT_X[1] + 2.7, BED_S + 2.3, 180, "gate_golden_acres"), ("BinRedRows", PLOT_X[4] - 0.9, RUN_Z - 0.4, 0, "gate_red_rows"),
    ("BinPumpkinHollow", LANE_A[0] + 1.1, L3[0] - 0.1, 0, "gate_pumpkin_hollow"),   # lane A, by the Bakery's row ("BinBerryHill", LANE_E[0] + 1.25, BED_S + 1.5, 0, "gate_berry_hill"),
    ("BinStoneMill", PLOT_X[1] + 2.2, RUN_Z - 0.4, 0, "gate_golden_acres"),
    ("BinWoodlot", -33.75, -24.7, 0, "gate_woodlot"), ("BinSawmill", -16.2, -20.9, 180, "restore_sawmill"),
    ("BinQuarry", 5.95, -20.6, 180, "gate_quarry"), ("BinKiln", 22.2, -21.6, 180, "restore_kiln"),
    ("BinBarnyard", -17.0, 2.9, 180, "restore_old_barn"), ("BinBarnyardWest", -30.0, 3.3, 180, "restore_old_barn"),
    ("BinSheepMeadow", 51.0, -3.2, 0, "restore_river_bridge"), ("BinWell", -33.6, -11.4, 0, "restore_old_barn"),
    ("BinHayBaler", -17.5, -14.3, 0, "restore_old_barn"),
]
# Nodes that appear with an unlock id without being the single target of an UnlockData.
GATED = {
    G + "GateBarnyard": "restore_old_barn", G + "GateSheepMeadow": "restore_river_bridge",
    B + "Sawmill": "restore_sawmill", B + "Kiln": "restore_kiln", B + "Well": "restore_old_barn",
    O + "BayCashPad": "loading_bay", O + "OrdersBoard": "loading_bay",
    O + "ShipBay": "restore_harbour", O + "ShipCashPad": "restore_harbour",
}
for (_n, _x, _z, _yaw, _gate) in BINS:
    if _gate:
        GATED["World/Bins/" + _n] = _gate

# ============================================================ play-test 3: upgrade stations
# There is no upgrades menu: every upgrade category is sold at one building.
# A station is a door mat in front of it; stand on it (or tap the building)
# to open that building's upgrades. The Seed Shed is new: it sells the field
# upgrades. Its spot is provisional (the farmland layout reserves the final one
# under this name): the free yard between the Farmhouse and the Farm Stand.
# name, building (path under Main), where the building stands (x, z, yaw), mat offset
# in the building's frame (x, z), categories, title, unlock that builds it ("" = there
# from the start), tap box over the building (None = it has its own card, which
# gets an Upgrades button).
STATIONS = [
    ("Farmhouse", "World/Sites/SiteFarmhouse", SITE_POS["farmhouse"][8], (-0.9, 4.55), ["Player", "Farm"], "Farmhouse", "", None),
    ("WorkersHut", B + "HelperHut", BUILDING_POS["HelperHut"][2:5], (0.0, 2.4), ["Helpers"], "Workers Hut", "helper_hut", (2.4, 2.4, 2.2)),
    ("SeedShed", B + "SeedShed", SEED_SHED, (0.0, 3.0), ["Fields"], "Seed Shed", "", (2.2, 2.2, 1.8)),
    ("OldBarn", "World/Sites/SiteOldBarn", SITE_POS["old_barn"][8], (0.0, 3.55), ["Animals"], "Old Barn", "restore_old_barn", None),
    ("Counter", "World/FarmStand/Checkout", (STAND[0] + CHECKOUT[0], STAND[1] + CHECKOUT[1], 0), (13.8, 2.5), ["Farm Stand"], "Farm Stand",
     "", None),
    ("LoadingBay", O + "OrdersBoard", (ORDERS_BOARD[0], ORDERS_BOARD[1], 0), (3.05, 0.05), ["Orders"], "Loading Bay", "loading_bay", None),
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
    return dict(target=P + name, pad=(p[2], p[3]), fp=(5.0, 3.0))


def extras(animal, pen_name, noun, start, maximum, cost, prereq):
    """One chained pad per extra animal, inside the pen."""
    p = PEN_POS[pen_name]
    last = prereq
    for i in range(1, maximum - start + 1):
        uid = "%s_extra_%d" % (animal, i)
        unlock(uid, "Another %s" % noun, "animal", cost, {}, [last], dict(target="", pad=(p[2] - 2.6, p[3] + 0.2), fp=(1.8, 1.8)),
               track="side", text="Adds one more %s to the pen." % noun.lower())
        last = uid


V2 = dict(track="v2")
unlock("gate_woodlot", "Woodlot", "expansion", 1500, {}, ["helper_hut"], gate("GateWoodlot", -22.5, NORTH_ROW + 1.75),
       text="Twelve trees to chop for logs, and grandpa's old sawmill.", **V2)
unlock("loading_bay", "Loading Bay", "building", 1000, {}, ["helper_hut"], place(O + "PickupBay", 19.5, 17.4, 3.4, 2.2),
       text="Vehicles park here with orders. Fill one in time for bonus cash and hearts.", **V2)


def horreo(k):
    """Hórreo k (0-based): the first is on the guided path, the rest are a side track."""
    hid, cost, mats, req = HORREOS[k]
    unlock(hid, "Hórreo", "build_site" if mats else "building", cost, mats, ([HORREOS[k - 1][0]] if k > 0 else []) + req,
           place("World/Storage/Horreo%d" % (k + 1), HORREO_POS[k][0], HORREO_POS[k][1], 1.6, 1.6),
           text="A Galician granary for one kind of item, up to 80. Push items in at the east end, pull them out at the west end.",
           track="v2" if k == 0 else "side")


horreo(0)
unlock("gate_quarry", "Quarry", "expansion", 4000, {}, ["gate_golden_acres", "gate_woodlot"], gate("GateQuarry", QUARRY_GATE_X, NORTH_ROW + 1.75),
       text="Eight rocks to mine for stone, and a kiln to repair.", **V2)
unlock("lumberjack", "Lumberjack", "worker", 3000, {}, ["restore_sawmill", "helper_hut"], worker(gatherer("Lumberjack", "Woodlot", -16.4, -26.6)),
       text="Chops the Woodlot and carries the logs to the Sawmill, the Kiln or a building site.", **V2)
unlock("delivery_van", "Delivery Van", "build_site", 6000, {"plank": 20}, ["loading_bay", "restore_sawmill"], place(O + "VanBay", 25.5, 17.4, 3.4, 2.2),
       text="A second parking spot, for bigger mixed orders.", **V2)
unlock("builder", "Builder", "worker", 5000, {}, ["restore_sawmill", "helper_hut"], worker(builder("Builder", -12.85, -12.8)), hearts=2,
       text="Carries materials to the restoration site you are working on.", **V2)
unlock("quarry_worker", "Quarry Worker", "worker", 4000, {}, ["restore_kiln", "helper_hut"], worker(gatherer("QuarryWorker", "Quarry", 13.6, -20.7, 1)),
       text="Mines the Quarry and carries the stone to the Kiln or a building site.", **V2)
unlock("loader", "Loader", "worker", 6000, {}, ["delivery_van", "helper_hut"], worker(loader("Loader", 29.0, 18.0)), hearts=3,
       text="Carries stock to waiting vehicles.", **V2)
# ---- Barnyard (opened by the Old Barn)
unlock("chicken_pen", "Chicken Coop", "build_site", 2000, {"plank": 15}, ["restore_old_barn"], pen("ChickenPen"),
       text="Three chickens. Give them wheat and water, collect eggs.", **V2)
unlock("egg_shelf", "Egg Shelf", "shelf", 1500, {}, ["chicken_pen"], shelf("egg"), **V2)
extras("chicken", "ChickenPen", "Chicken", 3, 8, 300, "chicken_pen")
unlock("hay_baler", "Hay Baler", "build_site", 3000, {"plank": 15}, ["restore_old_barn"], building("HayBaler"),
       text="Presses 3 wheat into a hay bale.", **V2)
unlock("feeder_chicken", "Feeder: Chickens", "worker", 2500, {}, ["chicken_pen", "helper_hut"], worker(feeder("FeederChicken", "ChickenPen", -39.9, -0.4)),
       text="Keeps the chickens' troughs full and takes the eggs to their shelf or the Egg Packer.", **V2)
unlock("egg_packer", "Egg Packer", "build_site", 4000, {"plank": 15}, ["chicken_pen"], building("EggPacker"),
       text="Packs 6 eggs into a carton.", **V2)
unlock("carton_shelf", "Egg Carton Shelf", "shelf", 3000, {}, ["egg_packer"], shelf("carton"), **V2)
hire_runner("runner_egg_packer", "Runner: Egg Packer", 4000, ["carton_shelf", "feeder_chicken"], "RunnerEggPacker", B + "EggPacker", -34.4, -0.4, 0, "v2")
unlock("cow_pen", "Cow Barn", "build_site", 8000, {"plank": 30}, ["hay_baler"], pen("CowPen"),
       text="One cow. Give her hay and water, collect milk.", **V2)
unlock("milk_shelf", "Milk Shelf", "shelf", 4000, {}, ["cow_pen"], shelf("milk"), **V2)
extras("cow", "CowPen", "Cow", 1, 4, 1500, "cow_pen")
unlock("feeder_cow", "Feeder: Cows", "worker", 2500, {}, ["cow_pen", "helper_hut"], worker(feeder("FeederCow", "CowPen", -28.5, -0.4, 1)),
       text="Keeps the cows' troughs full and takes the milk to its shelf or the Dairy.", **V2)
unlock("dairy", "Dairy", "build_site", 12000, {"brick": 30}, ["cow_pen"], building("Dairy"),
       text="Turns 2 milk into cheese.", **V2)
unlock("cheese_shelf", "Cheese Shelf", "shelf", 8000, {}, ["dairy"], shelf("cheese"), **V2)
hire_runner("runner_dairy", "Runner: Dairy", 6000, ["cheese_shelf", "feeder_cow"], "RunnerDairy", B + "Dairy", -18.4, 0.2, 1, "v2")
unlock("bakery_cake", "Bakery: Cake Recipe", "recipe_slot", 10000, {}, ["bakery", "cow_pen", "chicken_pen"],
       dict(target="", pad=(PLOT_X[3] - 2.8, RUN_Z), fp=(1.8, 1.8)), hearts=3, text="Flour, an egg and milk make a cake.", **V2)
unlock("cake_shelf", "Cake Shelf", "shelf", 12000, {}, ["bakery_cake"], shelf("cake"), **V2)
unlock("pig_pen", "Pig Sty", "build_site", 15000, {"brick": 30}, ["cow_pen"], pen("PigPen"),
       text="One pig. Feed it scraps or carrots, collect truffles. Compost Bins start making scraps.", **V2)
unlock("truffle_shelf", "Truffle Shelf", "shelf", 10000, {}, ["pig_pen"], shelf("truffle"), **V2)
extras("pig", "PigPen", "Pig", 1, 4, 3000, "pig_pen")
unlock("feeder_pig", "Feeder: Pigs", "worker", 2500, {}, ["pig_pen", "helper_hut"], worker(feeder("FeederPig", "PigPen", -15.2, -0.2)),
       text="Keeps the pigs' troughs full and takes the truffles to their shelf.", **V2)
# ---- Sheep Meadow (opened by the Old Footbridge)
unlock("sheep_pen", "Sheep Fold", "build_site", 25000, {"plank": 30}, ["restore_river_bridge"], pen("SheepPen"), hearts=5,
       text="Two sheep. Give them hay and water, collect wool.", **V2)
unlock("wool_shelf", "Wool Shelf", "shelf", 12000, {}, ["sheep_pen"], shelf("wool"), **V2)
extras("sheep", "SheepPen", "Sheep", 2, 6, 2500, "sheep_pen")
unlock("feeder_sheep", "Feeder: Sheep", "worker", 2500, {}, ["sheep_pen", "helper_hut"], worker(feeder("FeederSheep", "SheepPen", 50.6, -7.6, 1)),
       text="Keeps the sheep's troughs full and takes the wool to the Loom or its shelf.", **V2)
unlock("loom", "Loom", "build_site", 30000, {"plank": 40}, ["sheep_pen"], building("Loom"),
       text="Weaves 3 wool into cloth.", **V2)
unlock("cloth_shelf", "Cloth Shelf", "shelf", 15000, {}, ["loom"], shelf("cloth"), **V2)
hire_runner("runner_loom", "Runner: Loom", 12000, ["cloth_shelf", "feeder_sheep"], "RunnerLoom", B + "Loom", 51.6, 4.9, 0, "v2")
# Play-test 3: more hórreos (listed last so the other unlock files keep their numbers).
for _k in range(1, len(HORREOS)):
    horreo(_k)

# The Farm Journal: kind, target, count, reward, text
GOALS = [
    ("tiles", "CarrotField1", 4, 5, "Buy a carrot tile"),
    ("tiles", "CarrotField1", 6, 15, "Grow the carrot field to 6 tiles"),
    ("unlock", "gate_golden_acres", 1, 25, "Open Golden Acres"),
    ("unlock", "wheat_shelf", 1, 30, "Set up the wheat shelf"),
    ("unlock", "harvester_carrot_1", 1, 40, "Hire a carrot harvester at the Workers Hut"),
    ("unlock", "cashier", 1, 40, "Hire a cashier at the Workers Hut"),
    ("upgrade", "stand_level", 3, 30, "Raise the Farm Stand to level 3"),
    ("unlock", "stand_stall", 1, 60, "Build the Farm Stall"),
    ("unlock", "stone_mill", 1, 60, "Build the Stone Mill"),
    ("unlock", "gate_red_rows", 1, 150, "Open Red Rows"),
    ("unlock", "sauce_kitchen", 1, 250, "Build the Sauce Kitchen"),
    ("unlock", "gate_woodlot", 1, 300, "Open the Woodlot"),
    ("produce", "log", 12, 150, "Chop logs"),
    ("restore", "sawmill", 1, 300, "Restore the Sawmill shack"),
    ("produce", "plank", 20, 200, "Saw planks"),
    ("unlock", "loading_bay", 1, 200, "Build the Loading Bay"),
    ("order", "pickup", 1, 300, "Fill a pickup order"),
    ("unlock", "horreo_1", 1, 150, "Build a hórreo"),
    ("unlock", "gate_quarry", 1, 300, "Open the Quarry"),
    ("restore", "kiln", 1, 500, "Restore the Brick Kiln"),
    ("produce", "brick", 15, 400, "Fire bricks"),
    ("unlock", "gate_pumpkin_hollow", 1, 1500, "Open Pumpkin Hollow"),
    ("unlock", "bakery", 1, 2000, "Build the Bakery"),
    ("restore", "old_barn", 1, 1000, "Restore the Old Barn"),
    ("unlock", "chicken_pen", 1, 500, "Build the Chicken Coop"),
    ("produce", "egg", 20, 500, "Collect eggs"),
    ("unlock", "hay_baler", 1, 500, "Build the Hay Baler"),
    ("unlock", "cow_pen", 1, 1000, "Build the Cow Barn"),
    ("produce", "milk", 15, 800, "Collect milk"),
    ("order", "van", 2, 1500, "Fill delivery van orders"),
    ("restore", "river_bridge", 1, 2000, "Rebuild the Old Footbridge"),
    ("unlock", "pig_pen", 1, 2000, "Build the Pig Sty"),
    ("produce", "truffle", 5, 2000, "Find truffles"),
    ("unlock", "sheep_pen", 1, 3000, "Build the Sheep Fold"),
    ("unlock", "loom", 1, 3000, "Build the Loom"),
    ("produce", "cloth", 10, 3000, "Weave cloth"),
    ("restore", "windmill", 1, 4000, "Restore the Windmill"),
    ("unlock", "bakery_cake", 1, 3000, "Learn the cake recipe"),
    ("unlock", "gate_berry_hill", 1, 4000, "Open Berry Hill"),
    ("unlock", "jam_cottage", 1, 5000, "Build the Jam Cottage"),
    ("restore", "farmhouse", 1, 6000, "Restore the Farmhouse"),
    ("restore", "train_station", 1, 10000, "Restore the Train Station"),
]
BUILDING_INFO = {
    "stone_mill": ("Stone Mill", "mill_speed_mult"), "sauce_kitchen": ("Sauce Kitchen", ""), "bakery": ("Bakery", ""),
    "jam_cottage": ("Jam Cottage", ""), "sawmill": ("Sawmill", ""), "kiln": ("Brick Kiln", ""), "well": ("Well", ""),
    "hay_baler": ("Hay Baler", ""), "egg_packer": ("Egg Packer", ""), "dairy": ("Dairy", ""), "loom": ("Loom", ""),
}

# v5 (7.1): production chains. id, name, products, requires, steps [(name, cover ids)], nodes, place.
# A step is covered by any one of its ids (an unlock, or "upgrade:<id>").
WATER = ("Water", ["upgrade:water_pump"])
CHAINS = [
    ("carrot", "Carrots", ["carrot"], "", [("Harvest and deliver", ["harvester_carrot_1"])],
     [F + "CarrotField1", S + "Carrot"], F + "CarrotField1"),
    ("wheat", "Wheat and flour", ["wheat", "flour"], "wheat_field_1",
     [("Harvest and deliver", ["harvester_wheat_1"]), ("Flour to the shelf", ["carrier_flour_shelf"])],
     [F + "WheatField1", S + "Wheat", B + "StoneMill", S + "Flour"], F + "WheatField1"),
    ("tomato", "Tomatoes and sauce", ["tomato", "sauce"], "tomato_field_1",
     [("Harvest and deliver", ["harvester_tomato_1"]), ("Sauce to the shelf", ["carrier_sauce_shelf"])],
     [F + "TomatoField1", S + "Tomato", B + "SauceKitchen", S + "Sauce"], F + "TomatoField1"),
    ("pumpkin", "Pumpkins and the Bakery", ["pumpkin", "bread", "pie"], "pumpkin_field_1",
     [("Harvest and deliver", ["harvester_pumpkin_1"]), ("Baking to the shelves", ["carrier_bread_shelf"])],
     [F + "PumpkinField1", S + "Pumpkin", B + "Bakery", S + "Bread", S + "Pie", S + "Cake"], F + "PumpkinField1"),
    ("strawberry", "Strawberries and jam", ["strawberry", "jam"], "strawberry_field_1",
     [("Harvest and deliver", ["harvester_strawberry_1"]), ("Jam to the shelf", ["carrier_jam_shelf"])],
     [F + "StrawberryField1", S + "Strawberry", B + "JamCottage", S + "Jam"], F + "StrawberryField1"),
    ("wood", "Logs and planks", ["log", "plank"], "gate_woodlot", [("Chop and deliver", ["lumberjack"])],
     ["World/Gather/Woodlot", B + "Sawmill"], B + "Sawmill"),
    ("stone", "Stone and bricks", ["stone", "brick"], "gate_quarry", [("Mine and deliver", ["quarry_worker"])],
     ["World/Gather/Quarry", B + "Kiln"], B + "Kiln"),
    ("egg", "Eggs and cartons", ["egg", "carton"], "chicken_pen",
     [("Feed and collect", ["feeder_chicken"]), WATER, ("Cartons to the shelf", ["runner_egg_packer"])],
     [P + "ChickenPen", S + "Egg", B + "EggPacker", S + "Carton"], P + "ChickenPen"),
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
    ("First steps", "green_thumb", "Green Thumb", "Buy your first field tile", "counter", "tiles_bought", 1, "cash", "leaf"),
    ("First steps", "helping_hands", "Helping Hands", "Hire your first helper", "helpers", "", 1, ("hearts", 1), "heart"),
    ("First steps", "tidy_farmer", "Tidy Farmer", "Use a Compost Bin", "counter", "binned", 1, "cash", "leaf"),
    ("Growing", "golden_acres", "Golden Acres", "Open Zone 2", "unlock", "gate_golden_acres", 1, "cash", "wheat"),
    ("Growing", "five_crops", "Five Crops", "Unlock all 5 crops", "crops", "", 5, ("hearts", 2), "heart"),
    ("Growing", "full_field", "Full Field", "Buy every tile of one field", "fields_full", "", 1, "cash", "leaf"),
    ("Growing", "every_tile", "Every Tile", "Buy every tile of every field", "fields_full", "", 0, ("cosmetic", "flower_straw", "Straw hat with a flower"), "star"),
    ("Growing", "lucky_find", "Lucky Find", "Harvest a golden crop", "counter", "golden", 1, "cash", "star"),
    ("Growing", "in_the_flow", "In the Flow", "Reach a 50 harvest combo", "counter", "combo_best", 50, "cash", "star"),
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
    ("Builders", "wind_in_the_sails", "Wind in the Sails", "Restore the Windmill", "unlock", "restore_windmill", 1, "cash", "coin"),
    ("Builders", "home_sweet_home", "Home Sweet Home", "Restore the Farmhouse", "unlock", "restore_farmhouse", 1, ("cosmetic", "welcome_mat", "Welcome mat decoration"), "star"),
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
PREPLACED_TARGETS = {F + "CarrotField1", S + "Carrot"}
# The areas of the master map (Section 8.2) with a point in each, used by the
# layout test: areas must keep their west-east and north-south order.
# name: (x, z, column west-to-east, row north-to-south); 0 = not compared on that axis.
MAP_AREAS = {
    "woodlot": (-33.75, -23.4, 1, 1), "sawmill": (-19.0, -24.3, 2, 1), "quarry": (5.95, -23.8, 3, 1), "kiln": (16.5, -24.0, 4, 1),
    "train_station": (35.5, -24.6, 5, 0),
    "barnyard": (-28.5, -5.5, 1, 2), "bakery": (PLOT_X[3], WORKSHOP_Z - 2.0, 2, 2), "stone_mill": (PLOT_X[1], WORKSHOP_Z, 3, 2),
    "windmill": (PLOT_X[0], WORKSHOP_Z, 4, 2), "sauce_kitchen": (PLOT_X[2], WORKSHOP_Z, 5, 2), "jam_cottage": (PLOT_X[4], WORKSHOP_Z, 6, 2),
    "sheep_meadow": (56.5, -5.5, 7, 2),
    "pumpkin_hollow": (PLOT_X[3], -0.3, 1, 3), "golden_acres": (PLOT_X[1], -0.8, 2, 3), "home_field": (PLOT_X[0], -0.8, 3, 3),
    "red_rows": (PLOT_X[2], -0.3, 4, 3), "berry_hill": (PLOT_X[4], -0.3, 5, 3), "horreos": (HORREO_POS[0][0], HORREO_POS[0][1], 6, 3),
    "farmhouse": (FARMHOUSE[0], FARMHOUSE[1], 1, 4), "farm_stand": (STAND[0], STAND[1], 2, 4), "loading_bay": (19.5, 20.3, 3, 4),
}
DECOR_V2 = [
    # east of the farmland: an orchard corner behind the Seed Shed
    ("tree", 27.0, -8.0, 0, 1.0), ("tree", 31.0, -5.8, 0, 1.1), ("tree", 35.0, -9.0, 0, 0.9), ("tree", 29.0, -13.0, 0, 1.1),
    ("tree", 33.2, -14.6, 0, 1.0), ("tree", 37.6, -13.0, 0, 0.9), ("bush", 26.0, -3.6, 0, 0.9), ("bush", 38.5, -4.5, 0, 1.0),
    ("flowers", 31.0, -10.6, 0, 1.2), ("hay_bale", 25.6, -16.0, 15, 1.0),
    # north row
    ("pine", -25.6, -26.6, 0, 1.1), ("bush", -40.6, -19.9, 0, 0.9), ("pine", -12.4, -26.6, 0, 1.0), ("bush", -12.0, -21.6, 0, 0.9),
    ("pine", 24.5, -26.5, 0, 1.1), ("bush", 26.0, -21.2, 0, 1.0), ("flowers", 38.6, -21.0, 0, 1.2), ("barrel", 20.8, -26.8, 15, 1.0),
    ("bush", 38.8, -26.0, 0, 0.9),
    # barnyard and home
    ("flowers", -23.6, -14.6, 0, 1.2), ("hay_bale", -33.0, -14.4, -10, 1.0),
    ("flowers", -17.6, 9.6, 0, 1.1), ("flowers", -33.0, 17.6, 0, 1.2), ("bush", -33.5, 9.0, 0, 0.9), ("tree", -16.2, 17.2, 0, 1.0),
    ("flower_pot", -30.4, 15.8, 0, 1.0), ("flower_pot", -31.4, 15.8, 0, 1.0),
    ("tree", 38.6, 16.8, 0, 1.0), ("bush", 36.0, 16.6, 0, 0.9), ("barrel", 26.0, 14.6, 0, 1.0), ("hay_bale", 38.6, 14.2, 20, 1.0),
    ("flowers", 39.4, 2.6, 0, 1.1),
    # the far bank of the river: sheep can be seen long before the bridge is rebuilt
    ("sheep_far", 52.0, -8.5, 20, 1.0), ("sheep_far", 60.5, -9.5, -40, 1.0), ("sheep_far", 63.0, -1.0, 70, 1.0),
    ("sheep_far", 50.5, 4.6, 10, 1.0), ("sheep_far", 64.0, 4.0, 120, 1.0),
    ("tree", 64.6, -10.4, 0, 1.2), ("tree", 49.2, -10.6, 0, 1.1), ("flowers", 62.4, 5.2, 0, 1.3), ("bush", 65.2, -4.6, 0, 1.0),
    # where the road leaves the farm
    ("bollard", WEST - 0.3, 19.3, 0, 1.0), ("bollard", WEST - 0.3, 23.7, 0, 1.0),
    ("stone_bridge", STONE_BRIDGE[0], STONE_BRIDGE[1], 0, 1.0),
]

# decor: model, x, z, yaw, scale
DECOR = [
    ("flower_pot", STAND[0] - 13.0, L1[1] + 0.6, 0, 1.0), ("flower_pot", STAND[0] + 13.0, L1[1] + 0.6, 0, 1.0),
    ("sign", -10.4, 17.4, 0, 1.0), ("barrel", -12.6, 17.8, 10, 1.0),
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
""" % (out, rid, gdict(inputs), RECIPE_COUNT.get(rid, 1), num(cycle), icap, ocap, RECIPE_TEXT[rid]))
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
                 'description = "%s"' % UPGRADE_TEXT[uid],
                 "early_costs = PackedInt32Array(%s)" % ", ".join(str(c) for c in pacing_plan.early_costs(uid, early)),
                 'requires = &"%s"' % pacing_plan.UPGRADE_REQUIRES.get(uid, "")]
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
        resource("worlds/green_valley/data/resource_nodes/%s.tres" % nid, "ResourceNodeData", "resource_node_data.gd", [("Resource", "data/items/%s.tres" % item)], [
            'id = &"%s"' % nid, 'display_name = "%s"' % name, 'description = "%s"' % text, 'item = ExtResource("2")',
            "yield_count = %d" % count, "interval_s = %s" % num(interval), "regrow_s = %s" % num(regrow),
            'model = "%s"' % model, 'depleted_model = "%s"' % depleted, 'sound = "%s"' % sound])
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
    for i, (kind, target, count, reward, text) in enumerate(GOALS):
        resource("worlds/green_valley/data/goals/%02d_%s_%s.tres" % (i, kind, target), "GoalData", "goal_data.gd", [], [
            'id = &"%s_%s%s"' % (kind, target, "_%d" % count if kind == "tiles" else ""), "order = %d" % i, 'text = "%s"' % text, 'kind = &"%s"' % kind,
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


def building_scene(rel, name, model, recipes, unlock_ids=None, grind=False, collider=None):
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
    if collider:
        body.append("collider_size = Vector3(%s, %s, %s)" % tuple(num(float(c)) for c in collider))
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
    script_scene("scenes/market/shelf.tscn", "Shelf", "Node3D", "scripts/market/shelf.gd")
    script_scene("scenes/market/checkout.tscn", "Checkout", "Node3D", "scripts/market/checkout.gd")
    script_scene("scenes/market/cash_pad.tscn", "CashPad", "Node3D", "scripts/market/cash_pad.gd")
    script_scene("scenes/unlock/unlock_pad.tscn", "UnlockPad", "Node3D", "scripts/unlock/unlock_pad.gd")
    script_scene("scenes/unlock/build_site.tscn", "BuildSite", "Node3D", "scripts/unlock/unlock_pad.gd", {"site_style": "true"})
    script_scene("scenes/unlock/zone_gate.tscn", "ZoneGate", "Node3D", "scripts/unlock/zone_gate.gd")
    script_scene("scenes/world/ground.tscn", "Ground", "Node3D", "scripts/world/ground.gd")
    script_scene("scenes/world/fence.tscn", "Fence", "Node3D", "scripts/world/fence.gd")
    script_scene("scenes/world/scenery.tscn", "Scenery", "Node3D", "scripts/world/scenery.gd")
    script_scene("scenes/buildings/helper_hut.tscn", "HelperHut", "Node3D", "scripts/world/workers_hut.gd",
                 {"model_id": '"helper_hut"', "collider_size": "Vector3(2.2, 2, 2)"})
    script_scene("scenes/buildings/seed_shed.tscn", "SeedShed", "Node3D", "scripts/world/prop.gd",
                 {"model_id": '"seed_shed"', "collider_size": "Vector3(2.1, 2, 1.7)"})
    script_scene("scenes/world/upgrade_station.tscn", "UpgradeStation", "Node3D", "scripts/world/upgrade_station.gd")
    script_scene("scenes/ui/hud.tscn", "HUD", "CanvasLayer", "scripts/ui/hud.gd")
    script_scene("scenes/ui/joystick.tscn", "Joystick", "Control", "scripts/ui/joystick.gd")
    script_scene("scenes/ui/upgrade_panel.tscn", "UpgradePanel", "Control", "scripts/ui/upgrade_panel.gd")
    script_scene("scenes/ui/welcome_back.tscn", "WelcomeBack", "Control", "scripts/ui/welcome_back.gd")
    building_scene("scenes/buildings/stone_mill.tscn", "StoneMill", "mill", ["flour"], grind=True)
    building_scene("scenes/buildings/sauce_kitchen.tscn", "SauceKitchen", "kitchen", ["sauce"])
    building_scene("scenes/buildings/bakery.tscn", "Bakery", "bakery", ["bread", "pie", "cake"], ["", "bakery_pie", "bakery_cake"])
    building_scene("scenes/buildings/sawmill.tscn", "Sawmill", "sawmill", ["plank"])
    building_scene("scenes/buildings/kiln.tscn", "Kiln", "kiln", ["brick"], collider=(2.4, 2.0, 2.4))
    building_scene("scenes/buildings/well.tscn", "Well", "well", ["water"], collider=(1.9, 1.6, 1.9))
    building_scene("scenes/buildings/hay_baler.tscn", "HayBaler", "baler", ["hay"], collider=(2.5, 1.8, 2.0))
    building_scene("scenes/buildings/egg_packer.tscn", "EggPacker", "packer", ["carton"], collider=(2.5, 2.0, 2.1))
    building_scene("scenes/buildings/dairy.tscn", "Dairy", "dairy", ["cheese"], collider=(2.7, 2.0, 2.2))
    building_scene("scenes/buildings/loom.tscn", "Loom", "loom", ["cloth"], collider=(2.6, 2.0, 2.1))
    script_scene("scenes/farm/animal_pen.tscn", "AnimalPen", "Node3D", "scripts/farm/animal_pen.gd")
    script_scene("scenes/farm/gather_area.tscn", "GatherArea", "Node3D", "scripts/farm/gather_area.gd")
    script_scene("scenes/unlock/restoration_site.tscn", "RestorationSite", "Node3D", "scripts/unlock/restoration_site.gd")
    script_scene("scenes/orders/vehicle_bay.tscn", "VehicleBay", "Node3D", "scripts/orders/vehicle_bay.gd")
    script_scene("scenes/orders/orders_board.tscn", "OrdersBoard", "Node3D", "scripts/orders/orders_board.gd")
    script_scene("scenes/buildings/horreo.tscn", "Horreo", "Node3D", "scripts/components/horreo.gd")
    script_scene("scenes/world/compost_bin.tscn", "CompostBin", "Node3D", "scripts/components/disposal_bin.gd")
    script_scene("scenes/world/gift_crate.tscn", "GiftCrate", "Node3D", "scripts/world/gift_crate.gd")
    building_scene("scenes/buildings/jam_cottage.tscn", "JamCottage", "jam", ["jam"])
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
            node("Fence%02d" % count[0], parent, inst=fence, props=props)

    fences("World/Fences", FENCES, seen)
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
        node(name, "World/Zones", inst=gate_scene, props=props)

    node("Fields", "World", ntype="Node3D")
    field_scene = res("field", "PackedScene", "scenes/farm/field.tscn")
    for (name, crop, cols, rows, x, z, corner) in FIELDS:
        node(name, "World/Fields", inst=field_scene, props={
            "transform": xform(x, z), "crop": res("crop_" + crop, "Resource", "worlds/green_valley/data/crops/%s.tres" % crop),
            "cols": cols, "rows": rows, "path_corner": "Vector2i(%d, %d)" % corner})

    node("Buildings", "World", ntype="Node3D")
    for (name, scene, x, z, yaw) in BUILDINGS:
        node(name, "World/Buildings", inst=res("b_" + scene, "PackedScene", "scenes/buildings/%s.tscn" % scene),
             props={"transform": xform(x, z, yaw)})
    node("SeedShed", "World/Buildings", inst=res("b_seed_shed", "PackedScene", "scenes/buildings/seed_shed.tscn"),
         props={"transform": xform(SEED_SHED[0], SEED_SHED[1], SEED_SHED[2])})

    node("FarmStand", "World", inst=res("farm_stand", "PackedScene", "scenes/market/farm_stand.tscn"), props={
        "transform": xform(STAND[0], STAND[1]),
        "road_ends": "Array[Vector3]([%s])" % ", ".join("Vector3(%s, 0, %s)" % (num(float(x)), num(float(z))) for x, z in ROAD_ENDS)})
    shelf_scene = res("shelf", "PackedScene", "scenes/market/shelf.tscn")
    for item in SHELF_ORDER:
        node("Shelf" + camel(item), "World/FarmStand", inst=shelf_scene, props={
            "transform": xform(*SHELVES[item]), "item": res("item_" + item, "Resource", "data/items/%s.tres" % item)})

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
            "sign_position": vec3(signpost[0], 0, signpost[1]),
            "gate_id": '&"gate_%s"' % name.lower()})

    node("Pens", "World", ntype="Node3D")
    pen_scene = res("animal_pen", "PackedScene", "scenes/farm/animal_pen.tscn")
    for (name, animal, x, z, w, d) in PENS:
        node(name, "World/Pens", inst=pen_scene, props={
            "transform": xform(x, z), "data": res("animal_" + animal, "Resource", "worlds/green_valley/data/animals/%s.tres" % animal),
            "size": "Vector2(%s, %s)" % (num(float(w)), num(float(d)))})

    node("Sites", "World", ntype="Node3D")
    site_res = res("restoration_site", "PackedScene", "scenes/unlock/restoration_site.tscn")
    for i, (rid, _name, _st, _pre, _eff, _stats, _model, _repl, pos, off, size, solid, _text) in enumerate(RESTORATIONS):
        props = {"transform": xform(pos[0], pos[1], pos[2]),
                 "data": res("restore_" + rid, "Resource", "worlds/green_valley/data/restorations/%02d_%s.tres" % (i, rid)),
                 "pad_size": "Vector2(%s, %s)" % (num(float(size[0])), num(float(size[1]))), "pad_offset": vec3(*off)}
        if not solid:
            props["solid"] = "false"
        if rid == "farmhouse":
            props["start_model"] = '"cottage"'   # play-test 3: a lived-in cottage, not a ruin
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
    for (name, x, z, yaw, _gate) in BINS:
        node(name, "World/Bins", inst=bin_scene, props={"transform": xform(x, z, yaw)})

    node("Engagement", ".", ntype="Node", props={"script": res("engagement", "Script", "scripts/world/engagement.gd")})
    node("StandBuilding", "World", ntype="Node3D", props={"script": res("stage_building", "Script", "scripts/world/stage_building.gd"),
         "transform": xform(STAND[0], STAND[1]), "group": '&"stand"'})
    node("FarmhouseStages", "World", ntype="Node3D", props={"script": res("stage_building", "Script", "scripts/world/stage_building.gd"),
         "transform": xform(SITE_POS["farmhouse"][8][0], SITE_POS["farmhouse"][8][1]), "group": '&"farmhouse"'})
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
        # Play-test 3: workers are hired at the Workers Hut, not on pads.
        if u["pad"] is None or u["kind"] == "worker":
            continue
        node("Pad_" + u["id"], "World/Pads", inst=site_scene if u["mats"] else pad_scene, props={
            "transform": xform(u["pad"][0], u["pad"][1]), "unlock_id": '&"%s"' % u["id"],
            "footprint": "Vector2(%s, %s)" % (num(float(u["fp"][0])), num(float(u["fp"][1])))})

    # Play-test 3: the upgrade stations (door mats in front of the buildings).
    node("Stations", "World", ntype="Node3D")
    station_scene = res("upgrade_station", "PackedScene", "scenes/world/upgrade_station.tscn")
    for (name, building_path, (sx, sz, syaw), (ox, oz), tabs, title, requires, tap) in STATIONS:
        x, z = station_at((sx, sz, syaw), (ox, oz))
        props = {"transform": xform(x, z, syaw), "tabs": "PackedStringArray(%s)" % ", ".join('"%s"' % t for t in tabs),
                 "title": '"%s"' % title, "building_path": rel("World/Stations", building_path)}
        if requires:
            props["requires"] = '&"%s"' % requires
        if name == "WorkersHut":
            props["hires"] = "true"
        if tap:
            props["tap_size"] = "Vector3(%s, %s, %s)" % tuple(num(float(c)) for c in tap)
        node(name, "World/Stations", inst=station_scene, props=props)

    node("Player", ".", inst=res("player", "PackedScene", "scenes/player/player.tscn"),
         props={"transform": xform(PLAYER_START[0], PLAYER_START[1])})
    node("CameraRig", ".", inst=res("camera_rig", "PackedScene", "scenes/player/camera_rig.tscn"),
         props={"home_rect": rect(ZONES["home"]), "extra_rects": "Array[Rect2]([%s])" % rect(HARBOUR_YARD)})
    node("HUD", ".", inst=res("hud", "PackedScene", "scenes/ui/hud.tscn"))

    text = "[gd_scene load_steps=%d format=3]\n\n" % (len(order) + 1)
    text += "\n".join(ext[k] for k in order) + "\n\n" + "\n\n".join(nodes) + "\n"
    write("worlds/green_valley/map.tscn", text)


# ============================================================ worlds (v3)
WORLD_PALETTE = {"ground": "a8dc6a", "ground_2": "8ccb55", "border": "6fb043", "path": "f6c77e", "road": "e9b566",
                 "water": "59b7e8", "sky": "6fb043"}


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
            'description = "Rolling fields, a red barn and a river: the farm where it all starts."']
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
        "starting_money = 0",           # play-test 3: a new farm starts with $0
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
crop_models = PackedStringArray("crop_carrot", "crop_wheat", "crop_pumpkin", "crop_tomato")
building_models = PackedStringArray("old_barn_done", "windmill", "helper_hut", "farmhouse")
animal_models = PackedStringArray("animal_chicken", "animal_cow", "animal_sheep")
animal_styles = PackedStringArray("chicken", "cow", "sheep")
helper_jobs = PackedStringArray("harvester", "carrier", "builder", "feeder", "lumberjack")
""")


# ============================================================ characters (v3)
PROPS = ["sickle", "bag", "pencil", "bucket", "axe", "pickaxe", "hammer", "dolly", "crate"]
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
    all_objects = {F + f[0] for f in FIELDS} | {B + b[0] for b in BUILDINGS} | {S + camel(i) for i in SHELF_ORDER} \
        | {H + h for h in HELPERS} | {G + g[0] for g in GATES} | {P + p[0] for p in PENS} \
        | {O + b[0] for b in BAYS} | {"World/Storage/Horreo%d" % (k + 1) for k in range(len(HORREO_POS))}
    ids |= {"restore_" + r[0] for r in RESTORATIONS}
    for r in RESTORATIONS:
        for p in r[3]:
            assert p in ids, "unknown restoration prerequisite %s" % p
    for k, v in GATED.items():
        assert v in ids, "unknown gate id %s" % v
        assert k not in targets, "gated node is also an unlock target: " + k
    for g in GOALS:
        if g[0] == "unlock":
            assert g[1] in ids, "unknown goal target %s" % g[1]
        if g[0] == "tiles":
            assert g[1] in FIELD_POS, "unknown goal field %s" % g[1]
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

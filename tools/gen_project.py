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
ITEMS = [
    ("carrot", "Carrot", 0.2, 2),
    ("wheat", "Wheat", 0.18, 3),
    ("tomato", "Tomato", 0.3, 5),
    ("pumpkin", "Pumpkin", 0.36, 9),
    ("strawberry", "Strawberry", 0.26, 12),
    ("flour", "Flour", 0.2, 10),
    ("sauce", "Tomato Sauce", 0.28, 20),
    ("bread", "Carrot Bread", 0.24, 30),
    ("pie", "Pumpkin Pie", 0.14, 45),
    ("jam", "Strawberry Jam", 0.25, 55),
    # ---- v2 (appended, so v1 files keep their names)
    ("log", "Log", 0.22, 2), ("plank", "Plank", 0.15, 4), ("stone", "Stone", 0.26, 2), ("brick", "Brick", 0.24, 5),
    ("water", "Water", 0.34, 0), ("hay", "Hay Bale", 0.31, 8), ("scraps", "Scraps", 0.24, 0),
    ("egg", "Egg", 0.25, 6), ("milk", "Milk", 0.44, 12), ("truffle", "Truffle", 0.24, 40), ("wool", "Wool", 0.3, 15),
    ("carton", "Egg Carton", 0.22, 45), ("cheese", "Cheese", 0.19, 40), ("cake", "Cake", 0.3, 80), ("cloth", "Cloth", 0.27, 60),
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
# id, grow time
CROPS = [("carrot", 5.0), ("wheat", 7.0), ("tomato", 9.0), ("pumpkin", 12.0), ("strawberry", 10.0)]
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
# id, tab, name, icon model, max level, base cost, growth, stat, effect, extra effects, text
UPGRADES = [
    ("bigger_basket", "Player", "Bigger Basket", "up_basket", 17, 50, 1.55, "player_capacity", 2.0, {}, "Capacity {from} to {to}"),
    ("running_shoes", "Player", "Running Shoes", "up_shoes", 10, 80, 1.6, "player_speed", 0.25, {}, "Speed {from} to {to} m/s"),
    ("quick_hands", "Player", "Quick Hands", "up_hands", 10, 120, 1.6, "pickup_interval", -0.006, {}, "Pick-up every {from} to {to} s"),
    ("helper_boots", "Helpers", "Helper Boots", "up_boots", 10, 400, 1.6, "helper_speed", 0.2, {}, "Helper speed {from} to {to} m/s"),
    ("helper_bags", "Helpers", "Helper Bags", "up_bags", 6, 600, 1.7, "helper_carry_bonus", 1.0, {}, "Helper carry +{from} to +{to}"),
    ("coffee_machine", "Helpers", "Coffee Machine", "up_coffee", 5, 1000, 1.8, "doze_chance", -0.2, {}, "Doze chance {from%} to {to%}"),
    ("fertiliser", "Fields", "Fertiliser", "up_fertiliser", 10, 150, 1.65, "grow_time_mult", -0.05, {}, "Grow time {from%} to {to%}"),
    ("wide_shelves", "Farm Stand", "Wide Shelves", "shelf", 4, 300, 1.8, "shelf_capacity", 4.0, {}, "Shelf capacity {from} to {to}"),
    ("bigger_sign", "Farm Stand", "Bigger Sign", "up_sign", 8, 500, 1.7, "spawn_interval", -0.4, {"max_customers": 1.0}, "A customer every {from} to {to} s"),
    ("premium_labels", "Farm Stand", "Premium Labels", "up_labels", 10, 1000, 1.75, "price_mult", 0.1, {}, "Sale prices {from%} to {to%}"),
    ("night_shift", "Farm", "Night Shift", "up_night", 6, 2000, 1.9, "offline_cap_hours", 1.0, {}, "Offline cap {from} to {to} h"),
    # ---- v2
    ("wide_scythe", "Player", "Wide Scythe", "up_scythe", 6, 2000, 1.8, "scythe_level", 1.0, {}, "Harvest in a circle, level {from} to {to}"),
    ("sharp_tools", "Player", "Sharp Tools", "up_tools", 5, 1500, 1.7, "gather_speed_mult", 0.15, {}, "Chop and mine speed {from%} to {to%}"),
    ("wheelbarrow", "Player", "Wheelbarrow", "wheelbarrow", 1, 20000, 1.0, "wheelbarrow", 1.0, {"player_capacity": 40.0}, "Carry 40 more items"),
    ("golden_crops", "Fields", "Golden Crops", "up_golden", 6, 5000, 1.9, "golden_chance", 0.005, {}, "Golden crop chance {from%1} to {to%1}"),
    ("big_troughs", "Animals", "Big Troughs", "trough_feed", 4, 3000, 1.8, "trough_capacity", 10.0, {}, "Trough capacity {from} to {to}"),
    ("water_pump", "Animals", "Water Pump", "up_pump", 1, 15000, 1.0, "water_pump", 1.0, {}, "Water troughs fill themselves"),
    ("better_deals", "Orders", "Better Deals", "up_deals", 8, 4000, 1.8, "order_reward_mult", 0.1, {}, "Order bonus {from%} to {to%}"),
    ("faster_belts", "Orders", "Faster Belts", "up_belt", 4, 6000, 1.8, "conveyor_interval", -0.25, {}, "Conveyors move an item every {from} to {to} s"),
]
UPGRADE_MATS = {"wheelbarrow": {"plank": 30}, "water_pump": {"brick": 20}}
UPGRADE_TEXT = {
    "bigger_basket": "Carry a taller stack.", "running_shoes": "Walk faster.", "quick_hands": "Pick up and drop items faster.",
    "helper_boots": "Every helper walks faster.", "helper_bags": "Every helper carries more.",
    "coffee_machine": "Helpers fall asleep less often.", "fertiliser": "Crops regrow sooner.",
    "wide_shelves": "Shelves hold more stock.", "bigger_sign": "More customers, more often.",
    "premium_labels": "Everything sells for more.", "night_shift": "Earn for longer while away.",
    "wide_scythe": "Harvest every ripe plant around you at once.", "sharp_tools": "Trees and rocks give up their items faster.",
    "wheelbarrow": "Push a wheelbarrow: a much bigger load.", "golden_crops": "Now and then a crop grows golden, worth ten times as much.",
    "big_troughs": "Feed and water troughs hold more.", "water_pump": "Pipes water straight to every pen.",
    "better_deals": "Vehicle orders pay a bigger bonus.", "faster_belts": "Conveyor belts run faster.",
}

# ============================================================ map layout
ZONES = {  # name: (x, z, w, d)
    "home": (-14, -4, 28, 22.5),
    "golden_acres": (-38, -4, 24, 20),
    "red_rows": (14, -4, 24, 20),
    "pumpkin_hollow": (-26, -26, 26, 22),
    "berry_hill": (0, -26, 26, 22),
    # ---- v2: south of the road
    "commons": (-38, 24, 76, 7),
    "woodlot": (-38, 31, 20, 20),
    "barnyard": (-18, 31, 36, 20),
    "quarry": (18, 31, 20, 20),
    "sheep_meadow": (-18, 57, 36, 14),
}
RIVER = (-62, 51, 124, 6)
COMMONS_VIEW = (-38, 16, 76, 15)
# Camera/veil rectangles of the gated v2 zones (the meadow includes the river).
GATE_RECTS = {"sheep_meadow": (-18, 51, 36, 20)}
ROAD = (-48, 19, 96, 5)
WALK = (-38, -26, 76, 97)
PATHS = [
    (-36, 8.75, 72, 2.5),
    (-9.25, -24, 2.5, 32.75),
    (6.75, -24, 2.5, 32.75),
    (-14, 14.4, 28, 4.6),
    (-1.25, 24, 2.5, 27), (-29.25, 24, 2.5, 8), (26.75, 24, 2.5, 8), (-1.25, 57, 2.5, 5),
]
# name, zone display name, x, z, yaw, zone key
GATES = [
    ("GateGoldenAcres", "Golden Acres", -14, 10, 90, "golden_acres"),
    ("GateRedRows", "Red Rows", 14, 10, 90, "red_rows"),
    ("GatePumpkinHollow", "Pumpkin Hollow", -8, -4, 0, "pumpkin_hollow"),
    ("GateBerryHill", "Berry Hill", 8, -4, 0, "berry_hill"),
    ("GateWoodlot", "Woodlot", -28, 31, 0, "woodlot"),
    ("GateQuarry", "Quarry", 28, 31, 0, "quarry"),
    ("GateBarnyard", "Barnyard", 0, 31, 0, "barnyard"),
    ("GateSheepMeadow", "Sheep Meadow", 0, 51, 0, "sheep_meadow"),
]
GAP = 1.75  # half width of a gate opening
# fences: (axis, fixed coordinate, from, to, [gate centres])
FENCES = [
    ("z", -14, -4, 16, [10]), ("z", 14, -4, 16, [10]), ("x", -4, -14, 14, [-8, 8]),
    ("x", -4, -38, -14, []), ("z", -38, -4, 16, []), ("x", 16, -38, -14, []),
    ("x", -4, 14, 38, []), ("z", 38, -4, 16, []), ("x", 16, 14, 38, []),
    ("z", -26, -26, -4, []), ("x", -26, -26, 0, []), ("z", 0, -26, -4, []),
    ("x", -26, 0, 26, []), ("z", 26, -26, -4, []),
    # ---- v2
    ("x", 31, -38, 38, [-28, 0, 28]), ("z", -38, 31, 51, []), ("z", -18, 31, 51, []), ("z", 18, 31, 51, []),
    ("z", 38, 31, 51, []), ("x", 51, -38, 38, [0]), ("z", -1.75, 51, 57, []), ("z", 1.75, 51, 57, []),
    ("x", 57, -18, 18, [0]), ("z", -18, 57, 71, []), ("z", 18, 57, 71, []), ("x", 71, -18, 18, []),
]
# name, crop, cols, rows, x, z
FIELDS = [
    ("CarrotField1", "carrot", 4, 4, -3, 4),
    ("CarrotField2", "carrot", 4, 4, 3.5, 4),
    ("WheatField1", "wheat", 4, 4, -20, 4),
    ("WheatField2", "wheat", 4, 4, -27.5, 4),
    ("TomatoField1", "tomato", 4, 3, 20, 4.5),
    ("TomatoField2", "tomato", 4, 3, 28, 4.5),
    ("PumpkinField1", "pumpkin", 3, 3, -4, -9),
    ("PumpkinField2", "pumpkin", 3, 3, -4, -15),
    ("StrawberryField1", "strawberry", 4, 3, 3.5, -9),
    ("StrawberryField2", "strawberry", 4, 3, 3.5, -15),
]
FIELD_POS = {f[0]: f for f in FIELDS}
# name, scene, x, z
BUILDINGS = [
    ("HelperHut", "helper_hut", 11.5, 1.5),
    ("StoneMill", "stone_mill", -25, 13.2),
    ("SauceKitchen", "sauce_kitchen", 25, 13.2),
    ("Bakery", "bakery", -17, -13),
    ("JamCottage", "jam_cottage", 17, -13),
    # ---- v2
    ("Sawmill", "sawmill", -24, 35.5), ("Kiln", "kiln", 24, 35.3), ("Well", "well", 4.5, 34),
    ("HayBaler", "hay_baler", 13, 34), ("EggPacker", "egg_packer", -4.2, 41), ("Dairy", "dairy", 10.5, 47.5),
    ("Loom", "loom", 9, 62),
]
BUILDING_POS = {b[0]: b for b in BUILDINGS}
STAND = (0, 13.2)
SHELF_ORDER = ["jam", "strawberry", "pie", "bread", "pumpkin", "sauce", "tomato", "flour", "wheat", "carrot"]
SHELF_X = {item: -12.7 + i * 2.05 for i, item in enumerate(SHELF_ORDER)}
CHECKOUT_X = 11.8
CASH_PAD = (8.75, -0.2)
ROAD_ENDS = [(-30, 20.2), (34, 20.2)]
PLAYER_START = (0, 9.9)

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


def carrier(name, src, dst, item, x, z, variant=0):
    HELPERS[name] = (1, src, dst, item, variant, x, z)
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
    return dict(target=S + camel(item), pad=(SHELF_X[item] + STAND[0], STAND[1]), fp=(2.0, 1.2))


def building(name):
    b = BUILDING_POS[name]
    return dict(target=B + name, pad=(b[2], b[3]), fp=(3.2, 3.0))


def worker(path):
    h = HELPERS[path.split("/")[-1]]
    return dict(target=path, pad=(h[5], h[6]), fp=(1.7, 1.7))


def gate(name, px, pz):
    return dict(target=G + name, pad=(px, pz), fp=(2.6, 2.6))


# The guided unlock sequence: id, name, kind, money, materials, prerequisites, placement
U = []


def unlock(uid, name, kind, cost, mats, prereqs, place, hearts=0, track="main", text=""):
    U.append(dict(id=uid, name=name, kind=kind, cost=cost, mats=mats, prereqs=prereqs, hearts=hearts, track=track,
                  text=text, **place))


unlock("start", "Home Field", "preplaced", 0, {}, [], dict(target="", pad=None, fp=None))
# ---- Zone 1: Home Field
unlock("carrot_field_2", "Carrot Field", "field", 40, {}, [], field("CarrotField2"))
unlock("helper_hut", "Helper Hut", "building", 150, {}, ["carrot_field_2"], building("HelperHut"))
unlock("harvester_carrot_1", "Carrot Harvester", "worker", 200, {}, ["helper_hut"], worker(harvester("HarvesterCarrot1", "CarrotField1", -6.0, 7.2)))
unlock("gate_golden_acres", "Golden Acres", "expansion", 500, {}, ["carrot_field_2"], gate("GateGoldenAcres", -12.0, 10.0))
# ---- Zone 2: Golden Acres
unlock("wheat_field_1", "Wheat Field", "field", 100, {}, ["gate_golden_acres"], field("WheatField1"))
unlock("wheat_shelf", "Wheat Shelf", "shelf", 120, {}, ["wheat_field_1"], shelf("wheat"))
unlock("stone_mill", "Stone Mill", "building", 800, {}, ["wheat_field_1"], building("StoneMill"))
unlock("flour_shelf", "Flour Shelf", "shelf", 300, {}, ["stone_mill"], shelf("flour"))
unlock("cashier", "Cashier", "worker", 1000, {}, ["flour_shelf", "helper_hut"], worker(cashier("Cashier", 9.3, 10.6)))
unlock("wheat_field_2", "Wheat Field", "build_site", 400, {"carrot": 10}, ["stone_mill"], field("WheatField2"))
unlock("carrier_wheat_mill", "Carrier: Wheat to Mill", "worker", 1200, {}, ["stone_mill", "helper_hut"], worker(carrier("CarrierWheatMill", F + "WheatField1", B + "StoneMill", "wheat", -20.0, 7.6)))
unlock("carrier_flour_shelf", "Carrier: Flour to Shelf", "worker", 1500, {}, ["carrier_wheat_mill", "flour_shelf"], worker(carrier("CarrierFlourShelf", B + "StoneMill", S + "Flour", "flour", -19.6, 13.2, 1)))
unlock("gate_red_rows", "Red Rows", "expansion", 3000, {}, ["flour_shelf"], gate("GateRedRows", 12.2, 9.6))
# ---- Zone 3: Red Rows
unlock("tomato_field_1", "Tomato Field", "field", 600, {}, ["gate_red_rows"], field("TomatoField1"))
unlock("tomato_shelf", "Tomato Shelf", "shelf", 700, {}, ["tomato_field_1"], shelf("tomato"))
unlock("sauce_kitchen", "Sauce Kitchen", "building", 4000, {}, ["tomato_field_1"], building("SauceKitchen"))
unlock("sauce_shelf", "Sauce Shelf", "shelf", 1500, {}, ["sauce_kitchen"], shelf("sauce"))
unlock("harvester_wheat_1", "Wheat Harvester", "worker", 2500, {}, ["gate_red_rows", "helper_hut"], worker(harvester("HarvesterWheat1", "WheatField1", -23.7, 4.0, 1)))
unlock("tomato_field_2", "Tomato Field", "build_site", 2000, {"flour": 12}, ["sauce_kitchen"], field("TomatoField2"))
# ---- Zone 4: Pumpkin Hollow (zone 3 pattern, costs about x4)
unlock("gate_pumpkin_hollow", "Pumpkin Hollow", "expansion", 12000, {}, ["sauce_kitchen"], gate("GatePumpkinHollow", -8.0, -1.9))
unlock("pumpkin_field_1", "Pumpkin Patch", "field", 2400, {}, ["gate_pumpkin_hollow"], field("PumpkinField1"))
unlock("pumpkin_shelf", "Pumpkin Shelf", "shelf", 2800, {}, ["pumpkin_field_1"], shelf("pumpkin"))
unlock("bakery", "Bakery", "building", 15000, {}, ["pumpkin_field_1"], building("Bakery"))
unlock("bread_shelf", "Bread Shelf", "shelf", 6000, {}, ["bakery"], shelf("bread"))
unlock("bakery_pie", "Bakery: Pie Recipe", "recipe_slot", 8000, {}, ["bakery"], dict(target="", pad=(-17.0, -9.3), fp=(2.4, 2.4)))
unlock("pie_shelf", "Pie Shelf", "shelf", 6000, {}, ["bakery_pie"], shelf("pie"))
unlock("harvester_tomato_1", "Tomato Harvester", "worker", 10000, {}, ["gate_pumpkin_hollow", "helper_hut"], worker(harvester("HarvesterTomato1", "TomatoField1", 16.6, 4.5)))
unlock("carrier_tomato_kitchen", "Carrier: Tomato to Kitchen", "worker", 5000, {}, ["gate_pumpkin_hollow", "sauce_kitchen", "helper_hut"], worker(carrier("CarrierTomatoKitchen", F + "TomatoField1", B + "SauceKitchen", "tomato", 24.5, 7.4)))
unlock("carrier_sauce_shelf", "Carrier: Sauce to Shelf", "worker", 6000, {}, ["carrier_tomato_kitchen", "sauce_shelf"], worker(carrier("CarrierSauceShelf", B + "SauceKitchen", S + "Sauce", "sauce", 30.3, 13.2, 1)))
unlock("harvester_pumpkin_1", "Pumpkin Harvester", "worker", 10000, {}, ["bakery", "helper_hut"], worker(harvester("HarvesterPumpkin1", "PumpkinField1", -6.2, -11.6, 1)))
unlock("pumpkin_field_2", "Pumpkin Patch", "build_site", 8000, {"sauce": 12}, ["bakery"], field("PumpkinField2"))
unlock("carrier_carrot_shelf", "Carrier: Carrot to Shelf", "worker", 4000, {}, ["gate_pumpkin_hollow", "helper_hut"], worker(carrier("CarrierCarrotShelf", F + "CarrotField1", S + "Carrot", "carrot", 1.2, 7.6)))
# ---- Zone 5: Berry Hill
unlock("gate_berry_hill", "Berry Hill", "expansion", 40000, {}, ["bakery"], gate("GateBerryHill", 8.0, -1.9))
unlock("strawberry_field_1", "Strawberry Rows", "field", 9600, {}, ["gate_berry_hill"], field("StrawberryField1"))
unlock("strawberry_shelf", "Strawberry Shelf", "shelf", 11000, {}, ["strawberry_field_1"], shelf("strawberry"))
unlock("jam_cottage", "Jam Cottage", "building", 50000, {}, ["strawberry_field_1"], building("JamCottage"))
unlock("jam_shelf", "Jam Shelf", "shelf", 24000, {}, ["jam_cottage"], shelf("jam"))
unlock("harvester_strawberry_1", "Strawberry Harvester", "worker", 12000, {}, ["jam_cottage", "helper_hut"], worker(harvester("HarvesterStrawberry1", "StrawberryField1", 3.5, -6.3)))
unlock("carrier_strawberry_jam", "Carrier: Berries to Cottage", "worker", 8000, {}, ["jam_cottage", "helper_hut"], worker(carrier("CarrierStrawberryJam", F + "StrawberryField1", B + "JamCottage", "strawberry", 7.9, -6.2)))
unlock("carrier_jam_shelf", "Carrier: Jam to Shelf", "worker", 10000, {}, ["carrier_strawberry_jam", "jam_shelf"], worker(carrier("CarrierJamShelf", B + "JamCottage", S + "Jam", "jam", 22.6, -13.0, 1)))
unlock("strawberry_field_2", "Strawberry Rows", "build_site", 12000, {"bread": 12}, ["jam_cottage", "bread_shelf"], field("StrawberryField2"))
unlock("carrier_pumpkin_bakery", "Carrier: Pumpkin to Bakery", "worker", 8000, {}, ["gate_berry_hill", "bakery_pie", "helper_hut"], worker(carrier("CarrierPumpkinBakery", F + "PumpkinField1", B + "Bakery", "pumpkin", -3.2, -6.3)))
unlock("carrier_flour_bakery", "Carrier: Flour to Bakery", "worker", 8000, {}, ["gate_berry_hill", "carrier_flour_shelf"], worker(carrier("CarrierFlourBakery", B + "StoneMill", B + "Bakery", "flour", -21.9, 15.1)))
unlock("carrier_carrot_bakery", "Carrier: Carrot to Bakery", "worker", 8000, {}, ["gate_berry_hill", "helper_hut"], worker(carrier("CarrierCarrotBakery", F + "CarrotField2", B + "Bakery", "carrot", 5.0, 7.6, 1)))
unlock("carrier_bread_shelf", "Carrier: Bread to Shelf", "worker", 9000, {}, ["gate_berry_hill", "bread_shelf", "helper_hut"], worker(carrier("CarrierBreadShelf", B + "Bakery", S + "Bread", "bread", -11.8, -14.6)))
unlock("carrier_pie_shelf", "Carrier: Pie to Shelf", "worker", 9000, {}, ["gate_berry_hill", "pie_shelf", "helper_hut"], worker(carrier("CarrierPieShelf", B + "Bakery", S + "Pie", "pie", -11.8, -11.4, 1)))
unlock("harvester_carrot_2", "Carrot Harvester", "worker", 6000, {}, ["gate_berry_hill", "helper_hut"], worker(harvester("HarvesterCarrot2", "CarrotField2", 0.5, 2.4, 1)))
# ---- Late game: second fields run themselves and feed the raw shelves
unlock("harvester_wheat_2", "Wheat Harvester", "worker", 10000, {}, ["jam_cottage", "wheat_field_2", "helper_hut"], worker(harvester("HarvesterWheat2", "WheatField2", -30.8, 4.0)))
unlock("carrier_wheat_shelf", "Carrier: Wheat to Shelf", "worker", 10000, {}, ["harvester_wheat_2", "wheat_shelf"], worker(carrier("CarrierWheatShelf", F + "WheatField2", S + "Wheat", "wheat", -24.6, 7.6, 1)))
unlock("harvester_tomato_2", "Tomato Harvester", "worker", 12000, {}, ["jam_cottage", "tomato_field_2", "helper_hut"], worker(harvester("HarvesterTomato2", "TomatoField2", 24.6, 4.5, 1)))
unlock("carrier_tomato_shelf", "Carrier: Tomato to Shelf", "worker", 12000, {}, ["harvester_tomato_2", "tomato_shelf"], worker(carrier("CarrierTomatoShelf", F + "TomatoField2", S + "Tomato", "tomato", 32.4, 7.4)))
unlock("harvester_pumpkin_2", "Pumpkin Harvester", "worker", 14000, {}, ["jam_cottage", "pumpkin_field_2", "helper_hut"], worker(harvester("HarvesterPumpkin2", "PumpkinField2", -6.2, -15.0)))
unlock("carrier_pumpkin_shelf", "Carrier: Pumpkin to Shelf", "worker", 14000, {}, ["harvester_pumpkin_2", "pumpkin_shelf"], worker(carrier("CarrierPumpkinShelf", F + "PumpkinField2", S + "Pumpkin", "pumpkin", -3.2, -12.3, 1)))
unlock("harvester_strawberry_2", "Strawberry Harvester", "worker", 16000, {}, ["strawberry_field_2", "helper_hut"], worker(harvester("HarvesterStrawberry2", "StrawberryField2", 3.5, -12.3, 1)))
unlock("carrier_strawberry_shelf", "Carrier: Berries to Shelf", "worker", 16000, {}, ["harvester_strawberry_2", "strawberry_shelf"], worker(carrier("CarrierStrawberryShelf", F + "StrawberryField2", S + "Strawberry", "strawberry", 7.9, -12.3)))


# ============================================================ v2: restore the old family farm
P = "World/Pens/"
O = "World/Orders/"
STALL_ITEMS = ["egg", "milk", "truffle", "wool", "carton", "cheese", "cake", "cloth"]
STALL_Z = 26.6
STALL_X = {item: 3.5 + i * 2.0 for i, item in enumerate(STALL_ITEMS)}
# name, animal, x, z, w, d
PENS = [
    ("ChickenPen", "chicken", -11, 34.8, 9, 4),
    ("CowPen", "cow", 10.5, 41, 9, 4),
    ("PigPen", "pig", -11, 45, 9, 4),
    ("SheepPen", "sheep", -9, 62, 9, 4),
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
# node, area name, node id, points, crate
GATHER = [
    ("Woodlot", "Woodlot", "tree", [(x, z) for z in (41.5, 44.5, 47.5) for x in (-30.5, -27.5, -24.5, -21.5)], (-29.8, 38.4)),
    ("Quarry", "Quarry", "rock", [(x, z) for z in (41, 45) for x in (24, 27.5, 31, 34.5)], (30, 36.8)),
]
# id, name, stages, prerequisites, effect text, stat effects, model, replaced, (x, z, yaw), pad offset, pad size, solid, text
RESTORATIONS = [
    ("sawmill", "Sawmill Shack", [dict(materials={"log": 20}, piece_count=10), dict(money=1500, piece_count=8)],
     ["gate_woodlot"], "Opens the Sawmill (1 log makes 2 planks). Lumber trucks start to visit.", {}, "sawmill", True,
     (-24, 35.5, 0), (0, 0, 3.3), (3.0, 2.2), True, "Grandpa's old sawmill. The blade still turns."),
    ("kiln", "Brick Kiln", [dict(materials={"stone": 30}, piece_count=10), dict(materials={"plank": 20}, piece_count=8)],
     ["gate_quarry"], "Opens the Brick Kiln (2 stone and 1 log make 3 bricks).", {}, "kiln", True,
     (24, 35.3, 0), (0, 0, 3.2), (3.0, 2.2), True, "A crumbling kiln at the edge of the quarry."),
    ("old_barn", "Old Barn", [dict(materials={"stone": 30}, piece_count=8), dict(materials={"plank": 40}, piece_count=12),
                              dict(materials={"plank": 60, "brick": 30}, hearts=4, piece_count=14)],
     ["restore_sawmill"], "Opens the Barnyard: chickens, cows and pigs.", {}, "old_barn", False,
     (-6.8, 27.8, 0), (4.0, 0, 0), (2.2, 3.0), True, "The heart of the old family farm."),
    ("river_bridge", "River Bridge", [dict(materials={"log": 20}, piece_count=8), dict(materials={"plank": 40, "stone": 30}, piece_count=14)],
     ["restore_old_barn"], "Opens the Sheep Meadow across the river.", {}, "bridge", False,
     (0, 54, 0), (0, 0, -4.7), (3.0, 2.0), False, "Washed away years ago. The meadow lies beyond."),
    ("windmill", "Broken Windmill", [dict(materials={"brick": 30}, piece_count=8), dict(materials={"plank": 40, "wheat": 30}, piece_count=10),
                                     dict(materials={"cloth": 10}, hearts=8, piece_count=8)],
     ["restore_old_barn", "stone_mill"], "The Stone Mill works twice as fast and a conveyor carries flour to the Bakery.",
     {"mill_speed_mult": 1.0}, "windmill", False,
     (-21.5, 27.5, 0), (3.1, 0, 0), (2.2, 3.0), True, "Its sails need new cloth."),
    ("farmhouse", "Farmhouse", [dict(materials={"stone": 40}, piece_count=8), dict(materials={"plank": 80}, piece_count=14),
                                dict(materials={"brick": 60}, hearts=10, piece_count=12)],
     ["restore_river_bridge"], "Offline cap +2 h and every price +10%.", {"offline_cap_hours": 2.0, "price_mult": 0.1}, "farmhouse", False,
     (-34.5, 27.2, 0), (3.7, 0, 0), (2.2, 3.0), True, "Home. It deserves a new roof."),
    ("train_station", "Train Station", [dict(materials={"plank": 80}, piece_count=10), dict(materials={"brick": 60, "stone": 50}, piece_count=14),
                                        dict(hearts=15, piece_count=8)],
     ["restore_farmhouse"], "Freight trains stop for big wagon orders.", {}, "station", False,
     (-35.3, 34.3, 90), (0, 0, 3.0), (3.0, 2.2), True, "The branch line still runs past the Woodlot."),
    ("warehouse", "Warehouse", [dict(materials={"plank": 60}, piece_count=10), dict(materials={"brick": 40}, money=10000, piece_count=12)],
     ["storage_shed", "restore_train_station"], "The Storage Shed becomes a Warehouse: 12 item types, 100 of each.",
     {"storage_tier": 1.0}, "warehouse", True,
     (-12.2, 27.3, 0), (0, 0, 2.6), (3.0, 1.6), True, "Room for everything the farm makes."),
    ("harbour_dock", "Harbour Dock", [dict(materials={"plank": 150}, piece_count=10), dict(materials={"stone": 100, "brick": 80}, piece_count=12),
                                      dict(hearts=20, piece_count=8)],
     ["restore_warehouse"], "Cargo ships call for the biggest orders of all.", {}, "dock", False,
     (20.3, 53.4, 0), (0, 0, -3.8), (3.0, 2.0), False, "Where the river meets the sea."),
]
SITE_POS = {r[0]: r for r in RESTORATIONS}
# id, name, slots (min, max), items (min, max), per slot, categories, items, time, cooldown, multiplier, hearts, model, text
VEHICLES = [
    ("pickup", "Pickup Truck", (1, 2), (10, 30), False, ["crop", "processed", "animal"], [], 240, 30, 1.5, 1, "veh_pickup",
     "A neighbour with a small order."),
    ("van", "Delivery Van", (2, 3), (30, 70), False, ["crop", "processed", "animal"], [], 360, 60, 2.0, 2, "veh_van",
     "The grocer's van takes a mixed load."),
    ("lumber", "Lumber Truck", (1, 3), (20, 60), False, [], ["log", "plank", "brick"], 300, 90, 1.5, 1, "veh_lumber",
     "Buys building materials."),
    ("train", "Freight Train", (4, 4), (25, 60), True, ["crop", "processed", "animal"], [], 480, 720, 2.5, 6, "veh_train",
     "Four wagons, one product each."),
    ("ship", "Cargo Ship", (6, 6), (60, 150), True, ["processed"], [], 900, 1500, 3.0, 12, "veh_ship",
     "Six containers of processed goods."),
]
# node, vehicle, x, z, yaw, slot offset, slot spacing, cash pad, extra props
BAYS = [
    ("PickupBay", "pickup", 22, 22.7, 0, 2.9, 1.7, "BayCashPad", {}),
    ("VanBay", "van", 28, 22.7, 0, 2.9, 1.7, "BayCashPad", {}),
    ("LumberBay", "lumber", 34, 22.7, 0, 2.9, 1.7, "BayCashPad", {}),
    ("TrainBay", "train", -40.5, 43, 90, 3.6, 2.6, "TrainCashPad", {"rail_track": "true", "drive_distance": "90.0"}),
    ("ShipBay", "ship", 29.5, 54.2, 180, 4.1, 2.2, "ShipCashPad", {"return_same_way": "true", "drive_distance": "60.0"}),
]
BAY_POS = {b[0]: b for b in BAYS}
CASH_PADS = [("BayCashPad", 25, 28.4, "loading_bay"), ("TrainCashPad", -34.6, 48.6, "train"), ("ShipCashPad", 20.6, 46.6, "ship")]
ORDERS_BOARD = (32.6, 29.4)
STORAGE = (-15.5, 27.4)
GIFT_CRATE = (0.0, 25.6)
# node, x, z, yaw, gate unlock id ("" = always there)
BINS = [
    ("BinHome", -9.8, 3.0, 0, ""), ("BinGoldenAcres", -35.5, 10.2, 0, "gate_golden_acres"), ("BinRedRows", 35.8, 10.3, 0, "gate_red_rows"),
    ("BinPumpkinHollow", -22.5, -21.5, 0, "gate_pumpkin_hollow"), ("BinBerryHill", 22.5, -21.5, 0, "gate_berry_hill"),
    ("BinWoodlot", -20.2, 49.0, 0, "gate_woodlot"), ("BinQuarry", 20.4, 39.5, 0, "gate_quarry"),
    ("BinBarnyard", 2.6, 47.6, 0, "restore_old_barn"), ("BinSheepMeadow", 3.0, 68.0, 0, "restore_river_bridge"),
]
# id, name, from, to, item, unlock ("" = comes with `gate`), gate, text
CONVEYORS = [
    ("belt_flour", "Flour Conveyor", B + "StoneMill", B + "Bakery", "flour", "", "restore_windmill", "Carries flour from the Stone Mill to the Bakery."),
    ("belt_eggs", "Egg Conveyor", P + "ChickenPen", B + "EggPacker", "egg", "belt_eggs", "", "Carries eggs from the nest to the Egg Packer."),
    ("belt_hay", "Hay Conveyor", B + "HayBaler", P + "CowPen", "hay", "belt_hay", "", "Carries hay from the Baler to the cows' feed trough."),
    ("belt_planks", "Plank Conveyor", B + "Sawmill", "World/Storage/StorageShed", "plank", "belt_planks", "", "Carries planks from the Sawmill to the Storage Shed."),
]
# Nodes that appear with an unlock id without being the single target of an UnlockData.
GATED = {
    G + "GateBarnyard": "restore_old_barn", G + "GateSheepMeadow": "restore_river_bridge",
    B + "Sawmill": "restore_sawmill", B + "Kiln": "restore_kiln", B + "Well": "restore_old_barn",
    O + "LumberBay": "restore_sawmill", O + "TrainBay": "restore_train_station", O + "TrainCashPad": "restore_train_station",
    O + "ShipBay": "restore_harbour_dock", O + "ShipCashPad": "restore_harbour_dock",
    O + "BayCashPad": "loading_bay", O + "OrdersBoard": "loading_bay",
    "World/Conveyors/BeltFlour": "restore_windmill",
}
for (_n, _x, _z, _yaw, _gate) in BINS:
    if _gate:
        GATED["World/Bins/" + _n] = _gate


def place(target, x, z, w, d):
    return dict(target=target, pad=(x, z), fp=(w, d))


def stall(item):
    return dict(target="World/BarnStall/Shelf" + camel(item), pad=(STALL_X[item], STALL_Z), fp=(1.9, 1.2))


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
unlock("gate_woodlot", "Woodlot", "expansion", 1500, {}, ["helper_hut"], gate("GateWoodlot", -28.0, 28.4),
       text="Twelve trees to chop for logs, and grandpa's old sawmill.", **V2)
unlock("loading_bay", "Loading Bay", "building", 1000, {}, ["helper_hut"], place(O + "PickupBay", 22.0, 26.0, 3.4, 2.2),
       text="Vehicles park here with orders. Fill one in time for bonus cash and hearts.", **V2)
unlock("storage_shed", "Storage Shed", "building", 800, {}, ["gate_woodlot"], place("World/Storage/StorageShed", STORAGE[0], STORAGE[1], 3.0, 2.4),
       text="Stores 30 each of 6 item types. Tap it to take items back out.", **V2)
unlock("gate_quarry", "Quarry", "expansion", 4000, {}, ["gate_golden_acres", "gate_woodlot"], gate("GateQuarry", 28.0, 28.4),
       text="Eight rocks to mine for stone, and a kiln to repair.", **V2)
unlock("lumberjack", "Lumberjack", "worker", 3000, {}, ["restore_sawmill", "helper_hut"], worker(gatherer("Lumberjack", "Woodlot", -33.0, 39.6)),
       text="Chops the Woodlot and fills its crate.", **V2)
unlock("carrier_log_sawmill", "Carrier: Logs to Sawmill", "worker", 3500, {}, ["restore_sawmill", "helper_hut"],
       worker(carrier("CarrierLogSawmill", "World/Gather/Woodlot", B + "Sawmill", "log", -27.4, 39.3)), **V2)
unlock("delivery_van", "Delivery Van", "build_site", 6000, {"plank": 20}, ["loading_bay", "restore_sawmill"], place(O + "VanBay", 28.0, 26.0, 3.4, 2.2),
       text="A second parking spot, for bigger mixed orders.", **V2)
unlock("builder", "Builder", "worker", 5000, {}, ["restore_sawmill", "helper_hut"], worker(builder("Builder", 1.9, 29.4)), hearts=2,
       text="Carries materials to the restoration site you are working on.", **V2)
unlock("quarry_worker", "Quarry Worker", "worker", 4000, {}, ["restore_kiln", "helper_hut"], worker(gatherer("QuarryWorker", "Quarry", 34.6, 38.4, 1)),
       text="Mines the Quarry and fills its crate.", **V2)
unlock("carrier_stone_kiln", "Carrier: Stone to Kiln", "worker", 4500, {}, ["restore_kiln", "helper_hut"],
       worker(carrier("CarrierStoneKiln", "World/Gather/Quarry", B + "Kiln", "stone", 26.6, 38.6, 1)), **V2)
unlock("belt_planks", "Plank Conveyor", "conveyor", 8000, {}, ["storage_shed", "restore_sawmill"], place("World/Conveyors/BeltPlanks", -21.0, 32.6, 1.8, 1.8),
       track="side", text="Carries planks from the Sawmill to the Storage Shed.")
unlock("loader", "Loader", "worker", 6000, {}, ["delivery_van", "helper_hut"], worker(loader("Loader", 19.4, 27.6)), hearts=3,
       text="Carries stock to waiting vehicles.", **V2)
# ---- Barnyard (opened by the Old Barn)
unlock("chicken_pen", "Chicken Coop", "build_site", 2000, {"plank": 15}, ["restore_old_barn"], pen("ChickenPen"),
       text="Three chickens. Give them wheat and water, collect eggs.", **V2)
unlock("egg_shelf", "Egg Shelf", "shelf", 1500, {}, ["chicken_pen"], stall("egg"), **V2)
extras("chicken", "ChickenPen", "Chicken", 3, 8, 300, "chicken_pen")
unlock("hay_baler", "Hay Baler", "build_site", 3000, {"plank": 15}, ["restore_old_barn"], building("HayBaler"),
       text="Presses 3 wheat into a hay bale.", **V2)
unlock("feeder_chicken", "Feeder: Chickens", "worker", 2500, {}, ["chicken_pen", "helper_hut"], worker(feeder("FeederChicken", "ChickenPen", -16.4, 38.6)),
       text="Keeps the chickens' troughs full.", **V2)
unlock("egg_packer", "Egg Packer", "build_site", 4000, {"plank": 15}, ["chicken_pen"], building("EggPacker"),
       text="Packs 6 eggs into a carton.", **V2)
unlock("carton_shelf", "Egg Carton Shelf", "shelf", 3000, {}, ["egg_packer"], stall("carton"), **V2)
unlock("belt_eggs", "Egg Conveyor", "conveyor", 5000, {}, ["egg_packer"], place("World/Conveyors/BeltEggs", -8.6, 38.9, 1.8, 1.8),
       track="side", text="Carries eggs from the nest to the Egg Packer.")
unlock("carrier_egg_shelf", "Carrier: Eggs to Shelf", "worker", 4000, {}, ["egg_shelf", "feeder_chicken"],
       worker(carrier("CarrierEggShelf", P + "ChickenPen", "World/BarnStall/ShelfEgg", "egg", -4.6, 37.6)), **V2)
unlock("cow_pen", "Cow Barn", "build_site", 8000, {"plank": 30}, ["hay_baler"], pen("CowPen"),
       text="One cow. Give her hay and water, collect milk.", **V2)
unlock("milk_shelf", "Milk Shelf", "shelf", 4000, {}, ["cow_pen"], stall("milk"), **V2)
extras("cow", "CowPen", "Cow", 1, 4, 1500, "cow_pen")
unlock("carrier_wheat_baler", "Carrier: Wheat to Baler", "worker", 4000, {}, ["hay_baler", "wheat_field_2", "helper_hut"],
       worker(carrier("CarrierWheatBaler", F + "WheatField2", B + "HayBaler", "wheat", 9.2, 36.6)), **V2)
unlock("feeder_cow", "Feeder: Cows", "worker", 2500, {}, ["cow_pen", "helper_hut"], worker(feeder("FeederCow", "CowPen", 4.6, 44.4, 1)),
       text="Keeps the cows' troughs full.", **V2)
unlock("belt_hay", "Hay Conveyor", "conveyor", 6000, {}, ["cow_pen"], place("World/Conveyors/BeltHay", 16.4, 37.6, 1.8, 1.8),
       track="side", text="Carries hay from the Baler to the cows' feed trough.")
unlock("dairy", "Dairy", "build_site", 12000, {"brick": 30}, ["cow_pen"], building("Dairy"),
       text="Turns 2 milk into cheese.", **V2)
unlock("cheese_shelf", "Cheese Shelf", "shelf", 8000, {}, ["dairy"], stall("cheese"), **V2)
unlock("carrier_milk_shelf", "Carrier: Milk to Shelf", "worker", 6000, {}, ["milk_shelf", "feeder_cow"],
       worker(carrier("CarrierMilkShelf", P + "CowPen", "World/BarnStall/ShelfMilk", "milk", 16.6, 44.6, 1)), **V2)
unlock("bakery_cake", "Bakery: Cake Recipe", "recipe_slot", 10000, {}, ["bakery", "cow_pen", "chicken_pen"],
       dict(target="", pad=(-17.0, -16.6), fp=(2.4, 2.4)), hearts=3, text="Flour, an egg and milk make a cake.", **V2)
unlock("cake_shelf", "Cake Shelf", "shelf", 12000, {}, ["bakery_cake"], stall("cake"), **V2)
unlock("pig_pen", "Pig Sty", "build_site", 15000, {"brick": 30}, ["cow_pen"], pen("PigPen"),
       text="One pig. Feed it scraps or carrots, collect truffles. Compost Bins start making scraps.", **V2)
unlock("truffle_shelf", "Truffle Shelf", "shelf", 10000, {}, ["pig_pen"], stall("truffle"), **V2)
extras("pig", "PigPen", "Pig", 1, 4, 3000, "pig_pen")
unlock("feeder_pig", "Feeder: Pigs", "worker", 2500, {}, ["pig_pen", "helper_hut"], worker(feeder("FeederPig", "PigPen", -16.4, 48.8)),
       text="Keeps the pigs' troughs full.", **V2)
# ---- Sheep Meadow (opened by the River Bridge)
unlock("sheep_pen", "Sheep Fold", "build_site", 25000, {"plank": 30}, ["restore_river_bridge"], pen("SheepPen"), hearts=5,
       text="Two sheep. Give them hay and water, collect wool.", **V2)
unlock("wool_shelf", "Wool Shelf", "shelf", 12000, {}, ["sheep_pen"], stall("wool"), **V2)
extras("sheep", "SheepPen", "Sheep", 2, 6, 2500, "sheep_pen")
unlock("feeder_sheep", "Feeder: Sheep", "worker", 2500, {}, ["sheep_pen", "helper_hut"], worker(feeder("FeederSheep", "SheepPen", -14.6, 66.0, 1)),
       text="Keeps the sheep's troughs full.", **V2)
unlock("loom", "Loom", "build_site", 30000, {"plank": 40}, ["sheep_pen"], building("Loom"),
       text="Weaves 3 wool into cloth.", **V2)
unlock("cloth_shelf", "Cloth Shelf", "shelf", 15000, {}, ["loom"], stall("cloth"), **V2)

# The Farm Journal: kind, target, count, reward, text
GOALS = [
    ("unlock", "carrot_field_2", 1, 20, "Buy a second carrot field"),
    ("unlock", "helper_hut", 1, 50, "Build the Helper Hut"),
    ("unlock", "harvester_carrot_1", 1, 50, "Hire a carrot harvester"),
    ("unlock", "gate_golden_acres", 1, 100, "Open Golden Acres"),
    ("unlock", "stone_mill", 1, 150, "Build the Stone Mill"),
    ("unlock", "gate_woodlot", 1, 150, "Open the Woodlot"),
    ("produce", "log", 20, 100, "Chop logs"),
    ("restore", "sawmill", 1, 300, "Restore the Sawmill shack"),
    ("produce", "plank", 20, 200, "Saw planks"),
    ("unlock", "loading_bay", 1, 200, "Build the Loading Bay"),
    ("order", "pickup", 1, 300, "Fill a pickup order"),
    ("unlock", "storage_shed", 1, 150, "Build the Storage Shed"),
    ("unlock", "gate_red_rows", 1, 300, "Open Red Rows"),
    ("unlock", "gate_quarry", 1, 300, "Open the Quarry"),
    ("restore", "kiln", 1, 500, "Restore the Brick Kiln"),
    ("produce", "brick", 15, 400, "Fire bricks"),
    ("restore", "old_barn", 1, 1000, "Restore the Old Barn"),
    ("unlock", "chicken_pen", 1, 500, "Build the Chicken Coop"),
    ("produce", "egg", 20, 500, "Collect eggs"),
    ("unlock", "sauce_kitchen", 1, 500, "Build the Sauce Kitchen"),
    ("unlock", "hay_baler", 1, 500, "Build the Hay Baler"),
    ("unlock", "cow_pen", 1, 1000, "Build the Cow Barn"),
    ("produce", "milk", 15, 800, "Collect milk"),
    ("order", "van", 2, 1500, "Fill delivery van orders"),
    ("unlock", "gate_pumpkin_hollow", 1, 1500, "Open Pumpkin Hollow"),
    ("restore", "river_bridge", 1, 2000, "Rebuild the River Bridge"),
    ("unlock", "bakery", 1, 2000, "Build the Bakery"),
    ("unlock", "pig_pen", 1, 2000, "Build the Pig Sty"),
    ("produce", "truffle", 5, 2000, "Find truffles"),
    ("unlock", "sheep_pen", 1, 3000, "Build the Sheep Fold"),
    ("unlock", "loom", 1, 3000, "Build the Loom"),
    ("produce", "cloth", 10, 3000, "Weave cloth"),
    ("restore", "windmill", 1, 4000, "Restore the Windmill"),
    ("unlock", "bakery_cake", 1, 3000, "Learn the cake recipe"),
    ("unlock", "gate_berry_hill", 1, 4000, "Open Berry Hill"),
    ("restore", "farmhouse", 1, 6000, "Restore the Farmhouse"),
    ("restore", "train_station", 1, 8000, "Restore the Train Station"),
    ("order", "train", 1, 10000, "Load a freight train"),
    ("restore", "warehouse", 1, 8000, "Build the Warehouse"),
    ("restore", "harbour_dock", 1, 15000, "Restore the Harbour Dock"),
    ("order", "ship", 1, 30000, "Load a cargo ship"),
]
BUILDING_INFO = {
    "stone_mill": ("Stone Mill", "mill_speed_mult"), "sauce_kitchen": ("Sauce Kitchen", ""), "bakery": ("Bakery", ""),
    "jam_cottage": ("Jam Cottage", ""), "sawmill": ("Sawmill", ""), "kiln": ("Brick Kiln", ""), "well": ("Well", ""),
    "hay_baler": ("Hay Baler", ""), "egg_packer": ("Egg Packer", ""), "dairy": ("Dairy", ""), "loom": ("Loom", ""),
}

# Objects owned from the start (no unlock id).
PREPLACED_TARGETS = {F + "CarrotField1", S + "Carrot"}
DECOR_V2 = [
    ("tree", -36.6, 49.4, 0, 1.1), ("pine", -19.4, 33.0, 0, 1.0), ("bush", -36.4, 37.6, 0, 1.0), ("bush", -19.6, 44.6, 0, 0.9),
    ("pine", 36.6, 33.2, 0, 1.1), ("bush", 36.4, 47.6, 0, 1.0), ("flowers", 19.6, 33.0, 0, 1.2), ("crate", 36.2, 40.0, 15, 1.0),
    ("tree", 16.2, 49.2, 0, 1.0), ("flowers", -16.6, 41.6, 0, 1.2), ("bush", -1.6, 49.6, 0, 0.8), ("flowers", 2.4, 32.6, 0, 1.2),
    ("crate", 16.6, 38.2, -10, 1.0), ("bush", 0.6, 44.2, 30, 0.8),
    ("tree", -16.2, 69.2, 0, 1.2), ("tree", 16.2, 69.0, 0, 1.1), ("flowers", -3.4, 60.4, 0, 1.3), ("flowers", 4.6, 66.0, 0, 1.3),
    ("bush", 15.8, 58.6, 0, 1.0), ("flowers", -15.6, 58.6, 0, 1.2), ("bush", -2.6, 69.4, 0, 1.0),
    ("flowers", -26.0, 25.4, 0, 1.1), ("bush", -37.0, 30.0, 0, 0.9), ("flowers", 37.0, 29.6, 0, 1.1), ("bush", 19.6, 25.0, 0, 0.8),
    ("tree", -44.0, 58.0, 0, 1.3), ("pine", -30.0, 60.0, 0, 1.4), ("tree", 30.0, 61.0, 0, 1.3), ("pine", 44.0, 40.0, 0, 1.4),
    ("pine", -24.0, 68.0, 0, 1.3), ("tree", 24.0, 70.0, 0, 1.4), ("pine", 0.0, 75.0, 0, 1.4), ("tree", -46.0, 30.0, 0, 1.3),
]

# decor: model, x, z, yaw, scale
DECOR = [
    ("tree", -12.5, -2.5, 0, 1.1), ("bush", -11.2, 1.2, 30, 1.0), ("flowers", -12.4, 6.6, 0, 1.2),
    ("bush", 12.6, 5.6, 80, 0.9), ("flowers", 4.6, -2.6, 40, 1.2), ("tree", -1.0, -2.6, 0, 0.9),
    ("crate", -12.6, 3.6, 12, 1.0), ("sign", -11.6, 11.9, 25, 1.0), ("flowers", 12.8, -2.6, 0, 1.2),
    ("crate", 13.0, 3.9, -8, 0.9), ("bush", -3.4, -2.8, 0, 0.8),
    ("tree", -36.5, -2.4, 0, 1.2), ("pine", -34.0, 14.2, 0, 1.1), ("bush", -31.0, -2.6, 0, 1.0),
    ("flowers", -33.0, 7.0, 0, 1.3), ("bush", -15.6, -2.6, 50, 0.9), ("crate", -36.4, 6.6, 20, 1.0),
    ("tree", 36.4, -2.2, 0, 1.1), ("pine", 36.0, 14.0, 0, 1.2), ("bush", 31.0, -2.6, 0, 1.0),
    ("flowers", 34.0, 7.2, 0, 1.3), ("bush", 16.0, -2.6, 20, 0.9), ("crate", 35.6, 3.0, -15, 1.0),
    ("pine", -24.2, -24.0, 0, 1.2), ("tree", -22.0, -6.0, 0, 1.0), ("bush", -12.0, -24.4, 0, 1.1),
    ("flowers", -12.6, -6.4, 0, 1.3), ("bush", -24.0, -18.6, 60, 1.0), ("crate", -1.4, -24.2, 10, 1.0),
    ("pine", 24.2, -24.0, 0, 1.2), ("tree", 22.4, -6.2, 0, 1.0), ("bush", 12.0, -24.4, 0, 1.1),
    ("flowers", 12.4, -6.6, 0, 1.3), ("bush", 24.0, -19.0, 0, 1.0), ("flowers", 1.6, -24.2, 0, 1.2),
    # outside the fences
    ("tree", -41.0, 2.0, 0, 1.3), ("pine", -42.0, 10.0, 0, 1.4), ("tree", 41.0, 0.0, 0, 1.3),
    ("pine", 42.0, 9.0, 0, 1.3), ("tree", -30.0, -9.0, 0, 1.3), ("pine", -33.0, -15.0, 0, 1.4),
    ("tree", 30.0, -10.0, 0, 1.3), ("pine", 33.0, -17.0, 0, 1.4), ("tree", -10.0, -29.5, 0, 1.3),
    ("pine", 6.0, -30.0, 0, 1.4), ("bush", -20.0, 17.6, 0, 1.2), ("bush", 21.0, 17.6, 0, 1.2),
]

# ============================================================ writers
def gdict(d):
    return "{" + ", ".join('"%s": %s' % (k, gval(v)) for k, v in d.items()) + "}"


def gval(v):
    if isinstance(v, dict):
        return gdict(v)
    if isinstance(v, str):
        return '"%s"' % v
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


def gen_data():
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
    for (cid, grow) in CROPS:
        write("worlds/green_valley/data/crops/%s.tres" % cid, """[gd_resource type="Resource" script_class="CropData" load_steps=5 format=3]

[ext_resource type="Script" path="res://scripts/data/crop_data.gd" id="1"]
[ext_resource type="Resource" path="res://data/items/%s.tres" id="2"]
[ext_resource type="PackedScene" path="res://scenes/farm/crops/crop_%s.tscn" id="3"]
[ext_resource type="PackedScene" path="res://scenes/farm/crops/crop_sprout.tscn" id="4"]

[resource]
script = ExtResource("1")
id = &"%s"
item = ExtResource("2")
grow_time_s = %s
ripe_scene = ExtResource("3")
sprout_scene = ExtResource("4")
description = "%s"
""" % (cid, cid, cid, num(grow), CROP_TEXT[cid]))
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
""" % (u["id"], u["name"], u["kind"], i, u["cost"], gdict(u["mats"]), prereqs, u["target"], u["hearts"], u["track"], u["text"]))
    for i, (uid, tab, name, icon_model, max_level, base, growth, stat, effect, extra, text) in enumerate(UPGRADES):
        icon = "art/icons/%s.png" % icon_model
        ext = ['[ext_resource type="Script" path="res://scripts/data/upgrade_data.gd" id="1"]']
        body = ['script = ExtResource("1")', 'id = &"%s"' % uid, 'tab = "%s"' % tab, 'display_name = "%s"' % name]
        if exists(icon):
            ext.append('[ext_resource type="Texture2D" path="res://%s" id="2"]' % icon)
            body.append('icon = ExtResource("2")')
        body += ["order = %d" % i, "max_level = %d" % max_level, "base_cost = %d" % base, "growth = %s" % num(growth),
                 'stat_key = "%s"' % stat, "effect_per_level = %s" % num(effect), "extra_effects = %s" % gdict(extra),
                 'effect_text = "%s"' % text, "material_costs = %s" % gdict(UPGRADE_MATS.get(uid, {})),
                 'description = "%s"' % UPGRADE_TEXT[uid]]
        write("worlds/green_valley/data/upgrades/%s.tres" % uid,
              '[gd_resource type="Resource" script_class="UpgradeData" load_steps=%d format=3]\n\n%s\n\n[resource]\n%s\n'
              % (len(ext) + 1, "\n".join(ext), "\n".join(body)))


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
            'id = &"%s_%s"' % (kind, target), "order = %d" % i, 'text = "%s"' % text, 'kind = &"%s"' % kind,
            'target = &"%s"' % target, "count = %d" % count, "reward_money = %d" % reward])
    for (cid, name, src, dst, item, _unlock, _gate, text) in CONVEYORS:
        resource("worlds/green_valley/data/conveyors/%s.tres" % cid, "ConveyorData", "conveyor_data.gd", [], [
            'id = &"%s"' % cid, 'display_name = "%s"' % name, 'description = "%s"' % text,
            'from_node = NodePath("%s")' % src, 'to_node = NodePath("%s")' % dst, 'item_id = &"%s"' % item, "base_interval_s = 1.5"])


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
    for (cid, _g) in CROPS:
        model_scene("scenes/farm/crops/crop_%s.tscn" % cid, "Crop" + camel(cid), "crop_" + cid)
    model_scene("scenes/farm/crops/crop_sprout.tscn", "CropSprout", "crop_sprout")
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
    script_scene("scenes/buildings/helper_hut.tscn", "HelperHut", "Node3D", "scripts/world/prop.gd",
                 {"model_id": '"helper_hut"', "collider_size": "Vector3(2.2, 2, 2)"})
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
    script_scene("scenes/buildings/conveyor.tscn", "Conveyor", "Node3D", "scripts/buildings/conveyor.gd")
    script_scene("scenes/buildings/storage_shed.tscn", "StorageShed", "Node3D", "scripts/components/storage_container.gd")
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
""" % (xform(CHECKOUT_X, 0), xform(CASH_PAD[0], CASH_PAD[1])))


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
        "road_rect": rect(ROAD), "walk_rect": rect(WALK), "water_rects": "Array[Rect2]([%s])" % rect(RIVER)})

    node("Fences", "World", ntype="Node3D")
    fence = res("fence", "PackedScene", "scenes/world/fence.tscn")
    n = 0
    for (axis, fixed, a, b, gates) in FENCES:
        cuts = [a]
        for g in sorted(gates):
            cuts += [g - GAP, g + GAP]
        cuts.append(b)
        for i in range(0, len(cuts), 2):
            start, end = cuts[i], cuts[i + 1]
            if end - start < 0.2:
                continue
            n += 1
            t = xform(start, fixed) if axis == "x" else xform(fixed, start, -90)
            node("Fence%02d" % n, "World/Fences", inst=fence, props={"transform": t, "length": num(float(end - start))})

    node("Decor", "World", ntype="Node3D")
    decor = res("decor", "PackedScene", "scenes/world/decor.tscn")
    for i, (model, x, z, yaw, sc) in enumerate(DECOR + DECOR_V2):
        node("%s%02d" % (camel(model), i), "World/Decor", inst=decor,
             props={"transform": xform(x, z, yaw, sc), "model_id": '"%s"' % model})

    node("Zones", "World", ntype="Node3D")
    gate_scene = res("zone_gate", "PackedScene", "scenes/unlock/zone_gate.tscn")
    for (name, title, x, z, yaw, zone) in GATES:
        node(name, "World/Zones", inst=gate_scene, props={
            "transform": xform(x, z, yaw), "zone_name": '"%s"' % title, "zone_rect": rect(GATE_RECTS.get(zone, ZONES[zone]))})

    node("Fields", "World", ntype="Node3D")
    field_scene = res("field", "PackedScene", "scenes/farm/field.tscn")
    for (name, crop, cols, rows, x, z) in FIELDS:
        node(name, "World/Fields", inst=field_scene, props={
            "transform": xform(x, z), "crop": res("crop_" + crop, "Resource", "worlds/green_valley/data/crops/%s.tres" % crop),
            "cols": cols, "rows": rows})

    node("Buildings", "World", ntype="Node3D")
    for (name, scene, x, z) in BUILDINGS:
        node(name, "World/Buildings", inst=res("b_" + scene, "PackedScene", "scenes/buildings/%s.tscn" % scene),
             props={"transform": xform(x, z)})

    node("FarmStand", "World", inst=res("farm_stand", "PackedScene", "scenes/market/farm_stand.tscn"), props={
        "transform": xform(STAND[0], STAND[1]),
        "road_ends": "Array[Vector3]([%s])" % ", ".join("Vector3(%s, 0, %s)" % (num(float(x)), num(float(z))) for x, z in ROAD_ENDS)})
    shelf_scene = res("shelf", "PackedScene", "scenes/market/shelf.tscn")
    for item in SHELF_ORDER:
        node("Shelf" + camel(item), "World/FarmStand", inst=shelf_scene, props={
            "transform": xform(SHELF_X[item], 0), "item": res("item_" + item, "Resource", "data/items/%s.tres" % item)})

    # ---- v2 objects
    def item_res(item):
        return res("item_" + item, "Resource", "data/items/%s.tres" % item)

    def vec3(x, y, z):
        return "Vector3(%s, %s, %s)" % (num(float(x)), num(float(y)), num(float(z)))

    node("BarnStall", "World", ntype="Node3D")
    for item in STALL_ITEMS:
        node("Shelf" + camel(item), "World/BarnStall", inst=shelf_scene, props={
            "transform": xform(STALL_X[item], STALL_Z, 180), "item": item_res(item)})

    node("Gather", "World", ntype="Node3D")
    gather_scene = res("gather_area", "PackedScene", "scenes/farm/gather_area.tscn")
    for (name, title, nid, points, crate) in GATHER:
        node(name, "World/Gather", inst=gather_scene, props={
            "node_data": res("rn_" + nid, "Resource", "worlds/green_valley/data/resource_nodes/%s.tres" % nid), "area_name": '"%s"' % title,
            "points": "PackedVector2Array(%s)" % ", ".join("%s, %s" % (num(float(x)), num(float(z))) for x, z in points),
            "crate_position": vec3(crate[0], 0, crate[1])})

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
        node("Site" + camel(rid), "World/Sites", inst=site_res, props=props)

    node("Storage", "World", ntype="Node3D")
    node("StorageShed", "World/Storage", inst=res("storage_shed", "PackedScene", "scenes/buildings/storage_shed.tscn"),
         props={"transform": xform(STORAGE[0], STORAGE[1])})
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

    node("Conveyors", "World", ntype="Node3D")
    belt_scene = res("conveyor", "PackedScene", "scenes/buildings/conveyor.tscn")
    for (cid, _name, _src, _dst, _item, _unlock, _gate, _text) in CONVEYORS:
        node(camel(cid), "World/Conveyors", inst=belt_scene,
             props={"data": res("conv_" + cid, "Resource", "worlds/green_valley/data/conveyors/%s.tres" % cid)})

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
        if u["pad"] is None:
            continue
        node("Pad_" + u["id"], "World/Pads", inst=site_scene if u["mats"] else pad_scene, props={
            "transform": xform(u["pad"][0], u["pad"][1]), "unlock_id": '&"%s"' % u["id"],
            "footprint": "Vector2(%s, %s)" % (num(float(u["fp"][0])), num(float(u["fp"][1])))})

    node("Player", ".", inst=res("player", "PackedScene", "scenes/player/player.tscn"),
         props={"transform": xform(PLAYER_START[0], PLAYER_START[1])})
    node("CameraRig", ".", inst=res("camera_rig", "PackedScene", "scenes/player/camera_rig.tscn"),
         props={"home_rect": rect(ZONES["home"]), "extra_rects": "Array[Rect2]([%s])" % rect(COMMONS_VIEW)})
    node("HUD", ".", inst=res("hud", "PackedScene", "scenes/ui/hud.tscn"))

    text = "[gd_scene load_steps=%d format=3]\n\n" % (len(order) + 1)
    text += "\n".join(ext[k] for k in order) + "\n\n" + "\n\n".join(nodes) + "\n"
    write("worlds/green_valley/map.tscn", text)


# ============================================================ worlds (v3)
WORLD_PALETTE = {"ground": "a8dc6a", "ground_2": "8ccb55", "border": "6fb043", "path": "f6c77e", "road": "e9b566",
                 "water": "59b7e8", "sky": "6fb043"}
PLACEHOLDER_WORLDS = [
    # folder/id, name, order, description, requirement, palette
    ("desert_oasis", "Desert Oasis", 1, "Date palms, camels and a market under the sun.", "finish:green_valley",
     {"ground": "f0d58a", "ground_2": "e6c574", "border": "d9a95a", "path": "fbe9b8", "road": "e2b877", "water": "4fc3d9", "sky": "d9a95a"}),
    ("snowy_peaks", "Snowy Peaks", 2, "A mountain farm with reindeer, pine and warm cocoa.", "finish:desert_oasis",
     {"ground": "eef5fb", "ground_2": "dde9f3", "border": "b9cfe0", "path": "cfdbe6", "road": "b7c5d2", "water": "8fd0f0", "sky": "b9cfe0"}),
]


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
            'description = "Rolling fields, a red barn and a river: the farm where it all starts."', "order = 0"]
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
        "conveyors = " + listing("CONVEYORDATA", [d + "conveyors/%s.tres" % c[0] for c in CONVEYORS]),
        "upgrades = " + listing("UPGRADEDATA", [d + "upgrades/%s.tres" % u[0] for u in UPGRADES]),
        "goals = " + listing("GOALDATA", [d + "goals/%02d_%s_%s.tres" % (i, g[0], g[1]) for i, g in enumerate(GOALS)]),
        "unlock_table = " + listing("UNLOCKDATA", [d + "unlocks/%02d_%s.tres" % (i, u["id"]) for i, u in enumerate(U)]),
        "starting_money = 100",
        "music = " + ref("AudioStream", "audio/music.wav"),
        "palette = " + palette_text(WORLD_PALETTE),
        'unlock_requirement = "always"', "coming_soon = false"]
    # Typed arrays need their element script: one extra reference per class.
    for tag, script in (("CROPDATA", "crop_data.gd"), ("ANIMALDATA", "animal_data.gd"), ("RECIPEDATA", "recipe_data.gd"),
                        ("RESOURCENODEDATA", "resource_node_data.gd"), ("RESTORATIONDATA", "restoration_data.gd"),
                        ("VEHICLEDATA", "vehicle_data.gd"), ("CONVEYORDATA", "conveyor_data.gd"), ("UPGRADEDATA", "upgrade_data.gd"),
                        ("GOALDATA", "goal_data.gd"), ("UNLOCKDATA", "unlock_data.gd")):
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
    for (wid, name, order, text, req, pal) in PLACEHOLDER_WORLDS:
        write("worlds/%s/world.tres" % wid, """[gd_resource type="Resource" script_class="WorldData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/data/world_data.gd" id="1"]

[resource]
script = ExtResource("1")
id = &"%s"
display_name = "%s"
description = "%s"
order = %d
palette = %s
unlock_requirement = "%s"
coming_soon = true
""" % (wid, name, text, order, palette_text(pal), req))


# ============================================================ characters (v3)
PROPS = ["sickle", "bag", "pencil", "bucket", "axe", "pickaxe", "hammer", "dolly", "crate"]
# job id: (name, hat, hat colour, top, top colour, shirt colour, bottom, bottom colour, boots, boots colour,
#          accessories, accent, prop, slot, prop position, prop rotation, action, carry prop, signature colour)
OUTFITS = {
    "harvester": ("Harvester", "straw_wide", "e9c46a", "overalls", "4f7fbf", "fbfbf5", "jeans", "45709f", "work", "6b4a2e",
                  [], "d2a679", "sickle", "belt", (0.03, 0.02, 0), (0, 90, 180), "swipe", "", "4f7fbf"),
    "carrier": ("Carrier", "flat_cap", "a67c52", "vest", "8a5a2b", "f4ecd8", "work_trousers", "6f5a45", "work", "4a3a30",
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
        | {"World/BarnStall/Shelf" + camel(i) for i in STALL_ITEMS} | {O + b[0] for b in BAYS} \
        | {"World/Conveyors/" + camel(c[0]) for c in CONVEYORS} | {"World/Storage/StorageShed"}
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
    missing = all_objects - targets - PREPLACED_TARGETS - set(GATED)
    assert not missing, "objects without an unlock: %s" % missing


if __name__ == "__main__":
    check()
    gen_data()
    gen_data_v2()
    gen_scenes()
    gen_main()
    gen_worlds()
    gen_characters()
    print("generated %d items, %d crops, %d recipes, %d unlocks, %d upgrades, %d helpers, %d restorations, %d goals" % (
        len(ITEMS), len(CROPS), len(RECIPES), len(U), len(UPGRADES), len(HELPERS), len(RESTORATIONS), len(GOALS)))

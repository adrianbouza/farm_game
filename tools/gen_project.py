#!/usr/bin/env python3
"""Generates the data .tres files, the small asset scenes and scenes/main.tscn.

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
]
# id, grow time
CROPS = [("carrot", 5.0), ("wheat", 7.0), ("tomato", 9.0), ("pumpkin", 12.0), ("strawberry", 10.0)]
# id, inputs, output, cycle time, input cap, output cap
RECIPES = [
    ("flour", {"wheat": 2}, "flour", 3.0, 8, 12),
    ("sauce", {"tomato": 3}, "sauce", 4.0, 9, 12),
    ("bread", {"flour": 1, "carrot": 1}, "bread", 5.0, 8, 12),
    ("pie", {"pumpkin": 1, "flour": 1}, "pie", 6.0, 8, 12),
    ("jam", {"strawberry": 3}, "jam", 5.0, 9, 12),
]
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
]

# ============================================================ map layout
ZONES = {  # name: (x, z, w, d)
    "home": (-14, -4, 28, 22.5),
    "golden_acres": (-38, -4, 24, 20),
    "red_rows": (14, -4, 24, 20),
    "pumpkin_hollow": (-26, -26, 26, 22),
    "berry_hill": (0, -26, 26, 22),
}
ROAD = (-48, 19, 96, 5)
WALK = (-38, -26, 76, 44.3)
PATHS = [
    (-36, 8.75, 72, 2.5),
    (-9.25, -24, 2.5, 32.75),
    (6.75, -24, 2.5, 32.75),
    (-14, 14.4, 28, 4.6),
]
# name, zone display name, x, z, yaw, zone key
GATES = [
    ("GateGoldenAcres", "Golden Acres", -14, 10, 90, "golden_acres"),
    ("GateRedRows", "Red Rows", 14, 10, 90, "red_rows"),
    ("GatePumpkinHollow", "Pumpkin Hollow", -8, -4, 0, "pumpkin_hollow"),
    ("GateBerryHill", "Berry Hill", 8, -4, 0, "berry_hill"),
]
GAP = 1.75  # half width of a gate opening
# fences: (axis, fixed coordinate, from, to, [gate centres])
FENCES = [
    ("z", -14, -4, 16, [10]), ("z", 14, -4, 16, [10]), ("x", -4, -14, 14, [-8, 8]),
    ("x", -4, -38, -14, []), ("z", -38, -4, 16, []), ("x", 16, -38, -14, []),
    ("x", -4, 14, 38, []), ("z", 38, -4, 16, []), ("x", 16, 14, 38, []),
    ("z", -26, -26, -4, []), ("x", -26, -26, 0, []), ("z", 0, -26, -4, []),
    ("x", -26, 0, 26, []), ("z", 26, -26, -4, []),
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
]
BUILDING_POS = {b[0]: b for b in BUILDINGS}
STAND = (0, 13.2)
SHELF_ORDER = ["jam", "strawberry", "pie", "bread", "pumpkin", "sauce", "tomato", "flour", "wheat", "carrot"]
SHELF_X = {item: -12.7 + i * 2.05 for i, item in enumerate(SHELF_ORDER)}
CHECKOUT_X = 11.8
CASH_PAD = (8.75, -0.2)
ROAD_ENDS = [(-30, 21.5), (34, 21.5)]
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


def unlock(uid, name, kind, cost, mats, prereqs, place):
    U.append(dict(id=uid, name=name, kind=kind, cost=cost, mats=mats, prereqs=prereqs, **place))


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

# Objects owned from the start (no unlock id).
PREPLACED_TARGETS = {F + "CarrotField1", S + "Carrot"}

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
    ("tree", -30.0, 27.0, 0, 1.3), ("pine", -12.0, 27.5, 0, 1.3), ("tree", 9.0, 27.0, 0, 1.4),
    ("pine", 28.0, 27.5, 0, 1.3), ("bush", 0.0, 26.0, 0, 1.2), ("bush", -40.0, 26.0, 0, 1.2),
]

# ============================================================ writers
def gdict(d):
    return "{" + ", ".join('"%s": %s' % (k, num(v)) for k, v in d.items()) + "}"


def gen_data():
    for (iid, name, h, price) in ITEMS:
        icon = "art/icons/%s.png" % iid
        ext = ['[ext_resource type="Script" path="res://scripts/data/item_data.gd" id="1"]',
               '[ext_resource type="PackedScene" path="res://scenes/items/item_%s.tscn" id="2"]' % iid]
        body = ['script = ExtResource("1")', 'id = &"%s"' % iid, 'display_name = "%s"' % name]
        if exists(icon):
            ext.append('[ext_resource type="Texture2D" path="res://%s" id="3"]' % icon)
            body.append('icon = ExtResource("3")')
        body += ['scene = ExtResource("2")', "stack_height = %s" % num(h), "base_price = %d" % price]
        write("data/items/%s.tres" % iid,
              '[gd_resource type="Resource" script_class="ItemData" load_steps=%d format=3]\n\n%s\n\n[resource]\n%s\n'
              % (len(ext) + 1, "\n".join(ext), "\n".join(body)))
    for (cid, grow) in CROPS:
        write("data/crops/%s.tres" % cid, """[gd_resource type="Resource" script_class="CropData" load_steps=5 format=3]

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
""" % (cid, cid, cid, num(grow)))
    for (rid, inputs, out, cycle, icap, ocap) in RECIPES:
        write("data/recipes/%s.tres" % rid, """[gd_resource type="Resource" script_class="RecipeData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/data/recipe_data.gd" id="1"]
[ext_resource type="Resource" path="res://data/items/%s.tres" id="2"]

[resource]
script = ExtResource("1")
id = &"%s"
inputs = %s
output = ExtResource("2")
output_count = 1
cycle_time_s = %s
input_cap = %d
output_cap = %d
""" % (out, rid, gdict(inputs), num(cycle), icap, ocap))
    for i, u in enumerate(U):
        prereqs = ", ".join('&"%s"' % p for p in u["prereqs"])
        write("data/unlocks/%02d_%s.tres" % (i, u["id"]), """[gd_resource type="Resource" script_class="UnlockData" load_steps=2 format=3]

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
""" % (u["id"], u["name"], u["kind"], i, u["cost"], gdict(u["mats"]), prereqs, u["target"]))
    for i, (uid, tab, name, icon_model, max_level, base, growth, stat, effect, extra, text) in enumerate(UPGRADES):
        icon = "art/icons/%s.png" % icon_model
        ext = ['[ext_resource type="Script" path="res://scripts/data/upgrade_data.gd" id="1"]']
        body = ['script = ExtResource("1")', 'id = &"%s"' % uid, 'tab = "%s"' % tab, 'display_name = "%s"' % name]
        if exists(icon):
            ext.append('[ext_resource type="Texture2D" path="res://%s" id="2"]' % icon)
            body.append('icon = ExtResource("2")')
        body += ["order = %d" % i, "max_level = %d" % max_level, "base_cost = %d" % base, "growth = %s" % num(growth),
                 'stat_key = "%s"' % stat, "effect_per_level = %s" % num(effect), "extra_effects = %s" % gdict(extra),
                 'effect_text = "%s"' % text]
        write("data/upgrades/%s.tres" % uid,
              '[gd_resource type="Resource" script_class="UpgradeData" load_steps=%d format=3]\n\n%s\n\n[resource]\n%s\n'
              % (len(ext) + 1, "\n".join(ext), "\n".join(body)))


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


def building_scene(rel, name, model, recipes, unlock_ids=None, grind=False):
    ext = ['[ext_resource type="Script" path="res://scripts/buildings/processing_building.gd" id="1"]',
           '[ext_resource type="Script" path="res://scripts/data/recipe_data.gd" id="2"]']
    refs = []
    for i, r in enumerate(recipes):
        ext.append('[ext_resource type="Resource" path="res://data/recipes/%s.tres" id="r%d"]' % (r, i))
        refs.append('ExtResource("r%d")' % i)
    body = ['[node name="%s" type="Node3D"]' % name, 'script = ExtResource("1")', 'model_id = "%s"' % model,
            'recipes = Array[ExtResource("2")]([%s])' % ", ".join(refs)]
    if unlock_ids:
        body.append("recipe_unlock_ids = Array[StringName]([%s])" % ", ".join('&"%s"' % x for x in unlock_ids))
    if grind:
        body.append("grind_sound = true")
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
    script_scene("scenes/ui/settings.tscn", "Settings", "Control", "scripts/ui/settings_panel.gd")
    script_scene("scenes/ui/welcome_back.tscn", "WelcomeBack", "Control", "scripts/ui/welcome_back.gd")
    building_scene("scenes/buildings/stone_mill.tscn", "StoneMill", "mill", ["flour"], grind=True)
    building_scene("scenes/buildings/sauce_kitchen.tscn", "SauceKitchen", "kitchen", ["sauce"])
    building_scene("scenes/buildings/bakery.tscn", "Bakery", "bakery", ["bread", "pie"], ["", "bakery_pie"])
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

    node("Main", None, ntype="Node3D", props={"script": res("main", "Script", "scripts/world/main.gd")}, groups=["main"])
    node("World", ".", ntype="NavigationRegion3D")
    node("Ground", "World", inst=res("ground", "PackedScene", "scenes/world/ground.tscn"), props={
        "zone_rects": "Array[Rect2]([%s])" % ", ".join(rect(z) for z in ZONES.values()),
        "path_rects": "Array[Rect2]([%s])" % ", ".join(rect(p) for p in PATHS),
        "road_rect": rect(ROAD), "walk_rect": rect(WALK)})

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
    for i, (model, x, z, yaw, sc) in enumerate(DECOR):
        node("%s%02d" % (camel(model), i), "World/Decor", inst=decor,
             props={"transform": xform(x, z, yaw, sc), "model_id": '"%s"' % model})

    node("Zones", "World", ntype="Node3D")
    gate_scene = res("zone_gate", "PackedScene", "scenes/unlock/zone_gate.tscn")
    for (name, title, x, z, yaw, zone) in GATES:
        node(name, "World/Zones", inst=gate_scene, props={
            "transform": xform(x, z, yaw), "zone_name": '"%s"' % title, "zone_rect": rect(ZONES[zone])})

    node("Fields", "World", ntype="Node3D")
    field_scene = res("field", "PackedScene", "scenes/farm/field.tscn")
    for (name, crop, cols, rows, x, z) in FIELDS:
        node(name, "World/Fields", inst=field_scene, props={
            "transform": xform(x, z), "crop": res("crop_" + crop, "Resource", "data/crops/%s.tres" % crop),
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

    node("Helpers", "World", ntype="Node3D")
    helper_scene = res("helper", "PackedScene", "scenes/helpers/helper.tscn")
    for name, (job, src, dst, item, variant, x, z) in HELPERS.items():
        props = {"transform": xform(x, z), "job": job, "source_path": rel("World/Helpers", src), "color_variant": variant}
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
         props={"home_rect": rect(ZONES["home"])})
    node("HUD", ".", inst=res("hud", "PackedScene", "scenes/ui/hud.tscn"))

    text = "[gd_scene load_steps=%d format=3]\n\n" % (len(order) + 1)
    text += "\n".join(ext[k] for k in order) + "\n\n" + "\n\n".join(nodes) + "\n"
    write("scenes/main.tscn", text)


def check():
    ids = {u["id"] for u in U}
    targets = set()
    for u in U:
        for p in u["prereqs"]:
            assert p in ids, "unknown prerequisite %s" % p
        if u["target"]:
            assert u["target"] not in targets, "duplicate target " + u["target"]
            targets.add(u["target"])
    all_objects = {F + f[0] for f in FIELDS} | {B + b[0] for b in BUILDINGS} | {S + camel(i) for i in SHELF_ORDER} \
        | {H + h for h in HELPERS} | {G + g[0] for g in GATES}
    missing = all_objects - targets - PREPLACED_TARGETS
    assert not missing, "objects without an unlock: %s" % missing


if __name__ == "__main__":
    check()
    gen_data()
    gen_scenes()
    gen_main()
    print("generated %d items, %d crops, %d recipes, %d unlocks, %d upgrades, %d helpers" % (
        len(ITEMS), len(CROPS), len(RECIPES), len(U), len(UPGRADES), len(HELPERS)))

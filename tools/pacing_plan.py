"""Pacing plan (v4, Section 4.3).

Prices are not set by hand. Each purchase gets a planned moment and a price

    cost = income per second at that moment x seconds the player saves for it

rounded to a friendly number. INCOME is what the pacing bot measured on its
last run (docs/pacing/pacing_summary.txt, "money per minute"); after a balance
change, run the bot, paste the new curve here, regenerate and run it again.
"""

# (game second, dollars per second) measured by the pacing bot.
INCOME = [
    (0, 0.75), (60, 0.9), (120, 1.2), (180, 1.8), (240, 2.6), (300, 3.6), (420, 6.0), (600, 11.0),
    (780, 18.0), (960, 28.0), (1200, 45.0), (1500, 70.0), (1800, 100.0), (2400, 160.0), (3600, 260.0),
]

# A fitted curve from the last bot run replaces the first guess above
# (written by tools/pacing_fit.py).
def _load_income():
    import json
    import os
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pacing_income.json")
    if not os.path.exists(path):
        return INCOME
    with open(path) as f:
        return [tuple(p) for p in json.load(f)["income"]]


INCOME = _load_income()

# Share of the income that goes into the guided pads; the rest buys tiles and
# upgrade levels in between (that is what keeps the gaps short).
PAD_SHARE = 0.5

# Planned moment (game seconds) of every purchase on the guided path up to
# Zone 5. Anything not listed keeps its v3 price (content after Zone 5).
PLAN = [
    # Play-test 4: farm blocks replace field tiles; seeds replace the crop zones.
    # Play-test 8: every block grows its own crop, so a crop's first block
    # comes right after its seeds.
    ("block_2", 75),
    ("seeds_wheat", 150),                # wheat at 2:30
    # Play-test 12: buildings take logs and stone from the start, so the Woodlot
    # and the Quarry open early (they were at 15:00 and 17:00).
    ("gate_woodlot", 170),
    ("gate_quarry", 215),
    ("seed_hut", 250),                   # built round the seed counters: 4 logs and 4 stones
    ("block_3", 195),                    # ... and the wheat block
    ("wheat_shelf", 235),
    ("helper_hut", 270),
    ("harvester_carrot_1", 300),         # first helper at 5:00
    ("cashier", 345),
    ("stand_stall", 365),                # v5 (8.3): the Farm Stall, before the third shelf
    ("stone_mill", 390),                 # 6:30
    ("flour_shelf", 430),
    ("harvester_wheat_1", 480),
    ("carrier_flour_shelf", 540),        # Runner: Stone Mill
    ("seeds_tomato", 640),               # tomatoes at 10:40
    ("block_4", 690),                    # ... and their block
    ("tomato_shelf", 745),
    ("house_kitchen", 775),              # play-test 6: the Farmhouse Kitchen, then its range
    ("sauce_kitchen", 800),
    ("sauce_shelf", 850),
    ("harvester_tomato_1", 960),
    ("loading_bay", 1090),
    ("carrier_sauce_shelf", 1150),       # Runner: Sauce Kitchen
    ("horreo_1", 1230),
    ("lumberjack", 1310),
    ("builder", 1400),
    ("block_5", 1060),
    ("block_6", 1460),
    ("seeds_pumpkin", 1530),             # pumpkins at 25:30
    ("block_7", 1580),                   # ... and their block
    ("pumpkin_shelf", 1630),
    ("house_bakehouse", 1680),           # play-test 6: the Bakehouse, then its oven
    ("bakery", 1720),
    ("bread_shelf", 1800),
    # After 30 minutes: a purchase every 60 to 150 s.
    ("pie_shelf", 2000),
    ("harvester_pumpkin_1", 2110),
    ("carrier_bread_shelf", 2230),       # Runner: Bakery
    ("seeds_strawberry", 3040),          # strawberries at 50:40
    ("block_8", 3110),                   # ... and their block
    ("strawberry_shelf", 3190),
    ("house_jam_room", 3250),            # play-test 7: the Jam Room, then its stove
    ("jam_cottage", 3300), ("jam_shelf", 3410), ("harvester_strawberry_1", 3530), ("carrier_jam_shelf", 3650),
]

# The Sawmill's money stage, planned like a pad (its 20 logs are the real cost).
RESTORATION_MONEY = {"sawmill": (930, 8)}   # id: (moment, seconds of income)

# Upgrades appear in the shop once this is unlocked ("" = from the start), so
# there are always a few cheap levels to choose from, but never twenty.
UPGRADE_REQUIRES = {
    "bigger_basket": "", "running_shoes": "", "quick_hands": "", "stand_level": "",
    "fertiliser": "seeds_wheat", "wide_shelves": "wheat_shelf", "piggy_bank": "helper_hut",
    "team_spirit": "harvester_wheat_1",
    "premium_labels": "stone_mill", "night_shift": "flour_shelf",
    "golden_crops": "seeds_tomato", "wide_scythe": "seeds_tomato", "sharp_tools": "gate_woodlot", "wheelbarrow": "gate_woodlot", "bicycle": "restore_sawmill",
    "big_troughs": "chicken_pen", "water_pump": "chicken_pen", "better_deals": "loading_bay",
    # Play-test 3: sold at the Workers Hut once it stands.
    "bigger_hut": "helper_hut",
    # Play-test 4: the Seed Shed's own upgrades.
    "hardy_seeds": "block_3", "seed_deals": "seeds_wheat",
    # Play-test 19: the Seed Hut's own stages, once it stands.
    "seed_hut_build": "seed_hut",
    # Play-test 5: the hórreos' own upgrade.
    "horreo_capacity": "horreo_1",
    # Play-test 6: the Bakery's recipes.
    "pie_recipe": "bakery", "cake_recipe": "bakery",
}
# Play-test 3: upgrades whose first levels are priced by hand. Bigger Hut makes
# room for 3 more workers; its first levels are cheap next to what the farm
# earns when the 4th, 7th and 10th worker are due (minutes 8, 14 and 32), so a
# full hut never holds a worker back for long.
HAND_PRICED = {"bigger_hut": [60, 120, 300], "seed_hut_build": [90, 500, 3000]}
# Workers the Workers Hut has room for: base + per Bigger Hut level (Config.BASE_STATS "worker_slots").
WORKER_SLOTS = (3, 3)
# Seconds of income the first three levels of an upgrade cost (4.3: gaps of 15 to 30 s).
EARLY_LEVEL_SECONDS = (14, 20, 28)
# The four upgrades on offer from the first second are priced by hand: there
# is no income yet to measure them against.
# v5: all cost more than the $20 a farm started with, so the first paid purchase is the $15 carrot tile.
START_UPGRADES = {"bigger_basket": [24, 40, 65], "running_shoes": [28, 48, 80], "quick_hands": [38, 55, 90], "stand_level": [26, 45, 75]}

_TIMES = dict(PLAN)


def income(t):
    """Dollars per second at game second t (linear between measured points)."""
    if t <= INCOME[0][0]:
        return INCOME[0][1]
    for (t0, v0), (t1, v1) in zip(INCOME, INCOME[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * (t - t0) / float(t1 - t0)
    return INCOME[-1][1]


def friendly(v):
    """Rounds to a number that reads well on a price tag."""
    if v < 20:
        return max(1, int(round(v)))
    if v < 100:
        return int(round(v / 5.0)) * 5
    step = 10 ** (len(str(int(v))) - 2)
    if v < 1000:
        step = 10 if v < 300 else 50
    return int(round(v / float(step))) * step


def pad_cost(uid, fallback):
    """First guess for a guided pad (the solver below replaces it)."""
    if uid not in _TIMES:
        return fallback
    i = [p[0] for p in PLAN].index(uid)
    t = PLAN[i][1]
    prev = PLAN[i - 1][1] if i > 0 else 60
    return friendly(income(t) * (t - prev) * PAD_SHARE)


# ---------------------------------------------------------------- solver
# The pacing bot buys the cheapest thing on offer as soon as it can pay for it
# (4.4). So when a pad is bought depends on its price AND on every cheaper tile
# and upgrade level on offer at that moment. The solver replays that rule
# against the measured income and picks, for each pad in turn, the price that
# makes it the cheapest thing left at its planned moment:
#
#     price = income saved up by then - everything cheaper bought before it
#
# which is the "income x gap" rule of 4.3 with the gap worked out, not guessed.
# v5: a new farm starts with this much (2.1). Play-test 3: $0, and the first
# extra carrot tile is free (gen_project.FREE_TILES). Kept out of the solver's
# cache key on purpose: the prices it solved with $20 stay as they are.
START_MONEY = 0
FREE_TILES = {"carrot": 1}
TRACK_CAP = 3
STEP = 0.5
SOLVER_VERSION = "pt12"     # play-test 12: planned pads with materials are bought too


def _upgrade_price(up, level, growth):
    early = up["early"]
    if not early:
        return up["base"] * (growth ** level)
    if level < len(early):
        return early[level]
    return early[-1] * (growth ** (level - len(early) + 1))


def simulate(pads, crops, upgrades, tile_growth, until, watch=None):
    """Replays cheapest-first. Returns {id: second bought} (pads, and "tile:crop:n")."""
    owned = {"start"}
    bought_at = {}
    tiles = {c["id"]: 0 for c in crops}
    levels = {u["id"]: 0 for u in upgrades}
    makeable = {"carrot"}
    money = float(START_MONEY)
    t = 0.0
    while t < until:
        money += income(t) * STEP
        t += STEP
        for uid, at in OWNED_AT.items():
            if t >= at:
                owned.add(uid)
        while True:
            offers = []
            shown = {}
            slots = 2 + sum(n for uid, n in SHELF_SLOTS.items() if uid in owned)
            shelves = 1 + sum(1 for p in pads if p["kind"] == "shelf" and p["id"] in owned)
            hut_room = WORKER_SLOTS[0] + WORKER_SLOTS[1] * levels.get("bigger_hut", 0)
            hired = sum(1 for p in pads if p["kind"] == "worker" and p["id"] in owned)
            for p in pads:
                if p["id"] in owned or p["kind"] == "preplaced":
                    continue
                if any(q not in owned for q in p["prereqs"]):
                    continue
                if any(levels.get(k, 0) < v for k, v in p.get("requires_upgrade", {}).items()):
                    continue
                if p["kind"] == "shelf" and shelves >= slots:
                    continue
                # Play-test 3: workers are hired at the Workers Hut (no pad, no
                # track slot), while it has room.
                if p["kind"] == "worker":
                    if hired >= hut_room or p["mats"] or p["hearts"]:
                        continue
                    offers.append((p["cost"], "pad", p["id"]))
                    continue
                n = shown.get(p["track"], 0)
                if n >= TRACK_CAP:
                    continue
                shown[p["track"]] = n + 1
                # (play-test 12: the planned buildings take a few logs and stones,
                # gathered on the way; other material pads are side builds)
                if (p["mats"] and p["id"] not in _TIMES) or p["hearts"]:
                    continue
                offers.append((p["cost"], "pad", p["id"]))
            for c in crops:
                have = c["id"] == "carrot" or (c["id"] + "_field_1") in owned
                done = tiles[c["id"]]
                if not have or done >= c["max"] - c["start"]:
                    continue
                need = c["milestones"].get(c["start"] + done + 1, {})
                if any(m not in makeable for m in need):
                    continue
                free = FREE_TILES.get(c["id"], 0)
                price = 0 if done < free else round(c["first"] * (tile_growth ** (done - free)))
                offers.append((price, "tile", c["id"]))
            waiting = hired >= hut_room and any(
                p["kind"] == "worker" and p["id"] not in owned and not p["mats"] and not p["hearts"]
                and all(q in owned for q in p["prereqs"]) for p in pads)
            for u in upgrades:
                if levels[u["id"]] >= u["max"] or u["mats"]:
                    continue
                # A bigger Workers Hut only when a worker is waiting for room.
                if u["id"] == "bigger_hut" and not waiting:
                    continue
                if u["requires"] and u["requires"] not in owned:
                    continue
                offers.append((_upgrade_price(u, levels[u["id"]], u["growth"]), "upgrade", u["id"]))
            if not offers:
                break
            offers.sort()
            cost, kind, oid = offers[0]
            if cost > money:
                break
            money -= cost
            if kind == "pad":
                owned.add(oid)
                bought_at[oid] = t
                for item, src in (("wheat", "seeds_wheat"), ("flour", "stone_mill"), ("tomato", "seeds_tomato"), ("sauce", "sauce_kitchen"),
                                  ("pumpkin", "seeds_pumpkin"), ("bread", "bakery"), ("pie", "pie_shelf"), ("strawberry", "seeds_strawberry")):
                    if src in owned:
                        makeable.add(item)
            elif kind == "tile":
                tiles[oid] += 1
                bought_at["tile:%s:%d" % (oid, tiles[oid])] = t
            else:
                levels[oid] += 1
        if watch and watch in bought_at:
            return bought_at
    return bought_at


def solve(pads, crops, upgrades, tile_growth):
    """Sets the price of every planned pad so cheapest-first buys it at its moment.

    Solving takes about a minute, so the answer is kept in pacing_prices.json
    next to this file and reused until the plan, the income or the ladders change.
    """
    import hashlib
    import json
    import os
    by_id = {p["id"]: p for p in pads}
    # (SOLVER_VERSION: bumped when simulate() changes, so the cache is solved again)
    key = hashlib.sha1(json.dumps([SOLVER_VERSION, INCOME, PLAN, TRACK_CAP, tile_growth, crops, upgrades,
                                   [(p["id"], p["prereqs"], p["track"], bool(p["mats"]), p["hearts"], p["kind"], p.get("requires_upgrade")) for p in pads],
                                   OWNED_AT, SHELF_SLOTS, STAGE_MONEY, WORKER_SLOTS],
                                  sort_keys=True, default=str).encode()).hexdigest()
    cache_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pacing_prices.json")
    if os.path.exists(cache_path):
        with open(cache_path) as f:
            cached = json.load(f)
        if cached.get("key") == key:
            for uid, cost in cached["prices"].items():
                if uid in by_id:
                    by_id[uid]["cost"] = cost
            _level(by_id)
            _bias(by_id)
            return cached["moments"]
    moments = _solve(pads, crops, upgrades, tile_growth)
    with open(cache_path, "w") as f:
        json.dump({"key": key, "prices": {uid: by_id[uid]["cost"] for uid, _t in PLAN if uid in by_id}, "moments": moments}, f, indent=1, sort_keys=True)
    _level(by_id)
    _bias(by_id)
    return moments


def _level(by_id):
    """A kind's price never falls along the plan (review of December 2026).

    The solver prices a pad by the money saved since the last purchase, so a pad
    planned shortly after a dear one came out cheap: a $110 Bakery after a $400
    Bakehouse, a $120 pie shelf after a $400 bread shelf. Within each kind
    (blocks, seeds, shelves, buildings, workers) neighbours that fall are given
    their average, which keeps the money the kind costs in total and, to a few
    seconds, the moment each is bought.
    """
    kinds = {}
    for uid, _t in PLAN:
        if uid in by_id:
            kinds.setdefault(by_id[uid]["kind"], []).append(by_id[uid])
    for seq in kinds.values():
        pools = []          # [sum, pads]
        for p in seq:
            pools.append([float(p["cost"]), [p]])
            while len(pools) > 1 and pools[-2][0] / len(pools[-2][1]) > pools[-1][0] / len(pools[-1][1]):
                last = pools.pop()
                pools[-1][0] += last[0]
                pools[-1][1] += last[1]
        for total, members in pools:
            if len(members) > 1:
                for p in members:
                    p["cost"] = friendly(total / len(members))


# Hand corrections on top of the solved prices, where the pacing bot keeps
# arriving early or late (the first minutes earn a little more than the
# fitted curve says, because the farm starts with $20 and three ripe tiles).
PRICE_BIAS = {"seeds_wheat": 0.9}


def _bias(by_id):
    for uid, k in PRICE_BIAS.items():
        if uid in by_id:
            by_id[uid]["cost"] = friendly(by_id[uid]["cost"] * k)


def _solve(pads, crops, upgrades, tile_growth):
    by_id = {p["id"]: p for p in pads}
    for uid, _t in PLAN:
        if uid in by_id:
            by_id[uid]["cost"] = 10 ** 9
    floor = 1
    for uid, t_want in PLAN:
        p = by_id.get(uid)
        if p is None:
            continue
        lo, hi = floor, max(50.0, income(t_want) * t_want * 2.0)
        for _i in range(22):
            mid = (lo + hi) / 2.0
            p["cost"] = mid
            got = simulate(pads, crops, upgrades, tile_growth, t_want + STEP, uid)
            if uid in got and got[uid] <= t_want:
                lo = mid
            else:
                hi = mid
        p["cost"] = friendly(max(lo, income(t_want) * 6.0))
    return simulate(pads, crops, upgrades, tile_growth, PLAN[-1][1] + 120)


def moment(uid):
    return _TIMES.get(uid)


def early_costs(uid, fallback):
    """The three cheap first levels of an upgrade."""
    if uid in START_UPGRADES:
        return START_UPGRADES[uid]
    if uid in HAND_PRICED:
        return HAND_PRICED[uid]
    req = UPGRADE_REQUIRES.get(uid, "")
    if not fallback or req not in _TIMES:
        return fallback
    rate = income(_TIMES[req] + 20)
    return [friendly(rate * s) for s in EARLY_LEVEL_SECONDS]


# v5 (8.3): stand stages with materials. (moment, seconds of income)
STAGE_MONEY = {"stand_shop": (1680, 40)}
# Pads with materials the plan cannot buy, and when a player has them.
# (play-test 12: the Bakehouse waits for the Sawmill's planks, the Jam Room for
# the Kiln's bricks)
# Review of December 2026: the Farmhouse too. The Jam Room waits for its
# restoration, which the plan never owned, so the whole jam line fell to the
# solver's floor price ($130 each, after $1,100 strawberry seeds).
OWNED_AT = {"stand_shop": 1700, "stand_store": 3700, "restore_sawmill": 960, "restore_kiln": 2400, "restore_farmhouse": 3200}
SHELF_SLOTS = {"stand_stall": 4, "stand_shop": 4, "stand_store": 8}


def stage_money(uid, fallback):
    if uid not in STAGE_MONEY:
        return fallback
    t, seconds = STAGE_MONEY[uid]
    return friendly(income(t) * seconds)


def restoration_money(rid, fallback):
    """Money stage of a restoration: so many seconds of income at its moment."""
    if rid not in RESTORATION_MONEY:
        return fallback
    t, seconds = RESTORATION_MONEY[rid]
    return friendly(income(t) * seconds)

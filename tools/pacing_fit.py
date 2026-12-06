#!/usr/bin/env python3
"""Feeds a pacing-bot run back into the price plan.

    python3 tools/pacing_fit.py [folder with pacing_log.csv and pacing_summary.txt]

Income depends on what the farm owns, not on the clock, so each measured
minute is moved to the moment the plan wanted the farm to be in that state
(the bot bought pad X at 9:57, the plan says 7:00: income seen around 9:57 is
the income to expect around 7:00). The result is written to
tools/pacing_income.json, which tools/pacing_plan.py uses instead of its
built-in first guess. Then: gen_project.py, run the bot again, repeat until
the milestones stop moving.
"""
import ast
import csv
import json
import os
import sys

import pacing_plan

HERE = os.path.dirname(os.path.abspath(__file__))


def isotonic(values):
    """Closest never-falling curve (pool adjacent violators)."""
    blocks = []
    for v in values:
        blocks.append([v, 1])
        while len(blocks) > 1 and blocks[-2][0] > blocks[-1][0]:
            v2, n2 = blocks.pop()
            v1, n1 = blocks.pop()
            blocks.append([(v1 * n1 + v2 * n2) / (n1 + n2), n1 + n2])
    out = []
    for v, n in blocks:
        out += [v] * n
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    folder = args[0] if args else os.path.join(os.path.dirname(HERE), "docs", "pacing")
    measured = None
    with open(os.path.join(folder, "pacing_summary.txt")) as f:
        for line in f:
            if line.startswith("INCOME = "):
                measured = ast.literal_eval(line[len("INCOME = "):].strip())
    if not measured:
        sys.exit("no INCOME line in pacing_summary.txt")
    bought = {}
    with open(os.path.join(folder, "pacing_log.csv")) as f:
        for row in csv.DictReader(f):
            if row["kind"] in ("unlock", "helper"):
                bought.setdefault(row["id"], float(row["time_s"]))
    knots = [(0.0, 0.0)]
    for uid, planned in pacing_plan.PLAN:
        if uid in bought and bought[uid] > knots[-1][0]:
            knots.append((bought[uid], float(planned)))

    def to_plan(t):
        for (a0, p0), (a1, p1) in zip(knots, knots[1:]):
            if t <= a1:
                return p0 + (p1 - p0) * (t - a0) / (a1 - a0)
        return knots[-1][1] + (t - knots[-1][0])

    pts = sorted((to_plan(t), v) for t, v in measured)
    smooth = isotonic([v for _t, v in pts])
    # Runs differ (customers are random): move half-way from the last curve.
    old = pacing_plan.INCOME if os.path.exists(os.path.join(HERE, "pacing_income.json")) and "--fresh" not in sys.argv else None
    curve = []
    last_t = -1.0
    for (t, _v), v in zip(pts, smooth):
        if t <= last_t:
            continue
        last_t = t
        if old is not None:
            v = (v + pacing_plan.income(t)) / 2.0
        curve.append((round(t, 1), round(max(v, 0.3), 2)))
    with open(os.path.join(HERE, "pacing_income.json"), "w") as f:
        json.dump({"income": curve}, f, indent=1)
    print("income curve written (%d points, $%.2f/s at the start, $%.2f/s at %d:%02d)" % (
        len(curve), curve[0][1], curve[-1][1], int(curve[-1][0]) // 60, int(curve[-1][0]) % 60))


if __name__ == "__main__":
    main()

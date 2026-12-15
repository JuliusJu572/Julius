"""Compare matched Julius counter attempts without treating input as randomized.

Usage: python3 scripts/counter_review.py sample.csv /tmp/boss
The trace links in sample.csv are relative to its parent directory.
"""
import argparse
from collections import Counter
import csv
import json
from pathlib import Path
from statistics import mean, median


def read_pair(source, traces, level):
    grouped = {}
    for row in csv.DictReader(source.open(encoding="utf-8-sig")):
        if int(row["level"]) != level:
            continue
        name = row["trace"]
        trace = traces[Path(name).name] if traces else json.loads((source.parent / name).read_text())
        grouped.setdefault(int(row["seed"]), {})[row["strategy"]] = (row, trace)
    if len(grouped) != 64 or any(set(x) != {"default", "cues"} for x in grouped.values()):
        raise ValueError(f"Missing paired traces for {level}")
    return grouped


def pickups(trace, end):
    return [event for event in trace["events"] if event[2] == "pickup" and event[1] <= end+1.e-4
            and 0 <= int(event[3]) < 54 and int(event[3]) != 24]


def summarize(source, dest, traces):
    dest.mkdir(exist_ok=True, parents=True)
    rows = []
    for level in (5,10,115):
        paired = read_pair(source, traces, level)
        reasons = Counter()
        collisions = 0
        matches = []
        for seed, pair in sorted(paired.items()):
            (base,a), (cues,b) = pair["default"], pair["cues"]
            for win in b["windows"]:
                reasons[win["reason"] or "open"] += 1
                if win["reason"] == "interrupted" and any(
                        abs(win["closed"]-pickup[1]) < .035 for pickup in pickups(b,100)):
                    collisions += 1
            if not base["defeat"] or not cues["defeat"]:
                continue
            ta,tb = float(base["defeat"]),float(cues["defeat"])
            end = min(ta,tb)
            delta = len(pickups(b,end))-len(pickups(a,end))
            bonus = float(cues["bonus_damage"])-float(base["bonus_damage"])
            matches.append(dict(level=level, seed=seed, delta_seconds=round(tb-ta,5),
                delta_bonus=round(bonus,5), delta_ordinary_pickups_at_first_defeat=delta,
                delta_pickup_base_potential=round(3.2*delta,5),
                default_defeat=ta, cues_defeat=tb, cues_counters=int(cues["successes"]),
                default_counters=int(base["successes"])))
        print(level, "cues windows",dict(reasons),"interrupts near pickup",collisions)
        for title, group in [("paired defeats",matches),
                ("more bonus",[m for m in matches if m['delta_bonus']>0]),
                ("no extra bonus",[m for m in matches if m['delta_bonus']<=0]),
                ("more bonus and no fewer pickups",[m for m in matches if m['delta_bonus']>0 and m['delta_ordinary_pickups_at_first_defeat']>=0])]:
            if not group: continue
            print(f"{title}: n={len(group)}, median time delta {median(m['delta_seconds'] for m in group):+.3f} s,"
                  f" faster {sum(m['delta_seconds']<0 for m in group)},"
                  f" mean bonus delta {mean(m['delta_bonus'] for m in group):+.3f},"
                  f" mean ordinary pickup potential delta {mean(m['delta_pickup_base_potential'] for m in group):+.3f}")
        rows.extend(matches)
    with (dest / "matched-counter-deltas.csv").open("w",newline="") as result:
        writer=csv.DictWriter(result,fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("sample",type=Path)
    parser.add_argument("dest",type=Path)
    parser.add_argument("--archive",type=Path)
    args=parser.parse_args()
    summarize(args.sample,args.dest,json.loads(args.archive.read_text()) if args.archive else {})

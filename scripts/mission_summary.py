"""Aggregate offline chapter CSVs without modifying any trial or game data.

Usage: python3 scripts/mission_summary.py OUT
OUT/screen contains the ordinary or all-room sweep. OUT/sample optionally
contains the two policies on the seven hand-tested bosses. Additional
seed ranges belong in OUT/extras, with no duplicate trials in a group.
"""
import argparse
import csv
import json
import statistics
from collections import defaultdict
from pathlib import Path


OUTCOMES = ("exit", "flight", "undefeated", "waiting", "after_gate", "timeout")


def write(file, rows):
    if not rows:
        return
    with file.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.DictWriter(f, rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)


def load(root, name):
    rows = []
    seen = set()
    for file in sorted((root / name).glob("ch*/*.csv")):
        with file.open(encoding="utf-8-sig") as stream:
            for row in csv.DictReader(stream):
                if row["status"] not in OUTCOMES or row.get("trace") is None:
                    raise ValueError(f"Incomplete trial: {file}")
                trace = file.parent / row["trace"]
                if not trace.is_file():
                    raise FileNotFoundError(trace)
                # The first development sweep used a generic label in the CSV.
                # Keep its real recorded source, including deaths after opening.
                if row["cause"] == "classified":
                    row["cause"] = json.loads(trace.read_text())["final"]["hit"]["cause"]
                row["trace"] = str(trace.relative_to(root))
                row["level"] = int(row["level"])
                row["seed"] = int(row["seed"])
                key = row["level"], row["seed"], row["strategy"]
                if key in seen:
                    raise ValueError(f"Duplicate trial in {name}: {key}")
                seen.add(key)
                rows.append(row)
    rows.sort(key=lambda r: (r["level"], r["seed"], r["strategy"]))
    write(root / f"{name}.csv", rows)
    return rows


def median(values):
    return round(statistics.median(values), 4) if values else ""


def summary(rows):
    result = {"n": len(rows)}
    for label in OUTCOMES:
        result[label] = sum(r["status"] == label for r in rows)
    for name in ("pairs", "near", "far", "passed_pairs", "met", "post_attack"):
        result[name] = sum(int(r[name]) for r in rows)
    result["stars3"] = sum(r["stars"] == "7" for r in rows)
    result["peak"] = max(int(r["peak"]) for r in rows)
    waits = [float(r["gate"]) - float(r["defeat"]) for r in rows if r["gate"] and r["defeat"]]
    result["max_wait"] = round(max(waits), 5) if waits else ""
    return result


def compare(rows):
    results = []
    if not rows:
        return results
    for title, start in [("7101-7132", 7101), ("8101-8132", 8101), ("combined", 0)]:
        for level in sorted({r["level"] for r in rows}):
            groups = defaultdict(dict)
            for r in rows:
                if r["level"] == level and (not start or start <= r["seed"] < start + 32):
                    groups[r["strategy"]][r["seed"]] = r
            pilot, cues = groups["default"], groups["cues"]
            paired = [
                float(cues[s]["defeat"]) - float(pilot[s]["defeat"])
                for s in pilot.keys() & cues.keys()
                if pilot[s]["defeat"] and cues[s]["defeat"]
            ]
            for strategy, samples in groups.items():
                group = list(samples.values())
                if not group:
                    continue
                results.append(dict(
                    series=title, level=level, strategy=strategy, **summary(group),
                    windows=sum(int(r["window_count"]) for r in group),
                    counters=sum(int(r["successes"]) for r in group),
                    active_runs=sum(int(r["successes"]) > 0 for r in group),
                    median_defeat=median([float(r["defeat"]) for r in group if r["defeat"]]),
                    paired_defeats=len(paired), paired_cues_minus_default=median(paired),
                    counter_and_exit=next((r["trace"] for r in group
                                           if int(r["successes"]) and r["status"] == "exit"), ""),
                ))
    return results


def run(root):
    baseline = load(root, "screen")
    extras = load(root, "extras")
    samples = load(root, "sample")
    choices = load(root, "choice")
    if choices:
        print(f"Choice policy: {summary(choices)}")
    if not baseline and not samples and not choices:
        raise ValueError("No trials. Supply a screen/ or sample/ subdirectory.")
    comparison = compare(samples)
    write(root / "comparison.csv", comparison)
    for strategy in ("default", "cues"):
        rows = [r for r in samples if r["strategy"] == strategy]
        if rows:
            print(f"Sample {strategy}: {summary(rows)} counters={sum(int(r['successes']) for r in rows)}")
    if not baseline:
        return
    chapters, levels = defaultdict(list), defaultdict(list)
    for r in baseline:
        chapters[(r["level"] - 1) // 15 + 1].append(r)
        levels[r["level"]].append(r)
    report = [dict(chapter=c, **summary(t)) for c, t in sorted(chapters.items())]
    write(root / "chapters.csv", report)
    print(f"Screen: {summary(baseline)}")
    print(f"Chapter exits: {[row['exit'] for row in report]}")
    detail = []
    for level, initial in sorted(levels.items()):
        rows = initial + [r for r in extras if r["level"] == level]
        if len(rows) != len({(r["seed"], r["strategy"]) for r in rows}):
            raise ValueError(f"Overlapping seed ranges for level {level}")
        wins = [r for r in rows if r["status"] == "exit"]
        best = min(wins, key=lambda r: (-int(r["stars"]), float(r["elapsed"]))) if wins else None
        detail.append(dict(
            level=level, base_n=len(initial), base_exit=sum(r["status"] == "exit" for r in initial),
            **summary(rows), pass_trace=best["trace"] if best else "",
            loss_trace=next((r["trace"] for r in rows if r["status"] != "exit"), ""),
        ))
    print(f"No observed exits: {[row['level'] for row in detail if not row['exit']]}")
    write(root / "levels.csv", detail)
    if not set(r["level"] for r in extras) <= set(levels):
        raise ValueError("An extra sample has no initial group.")
    combined = baseline + extras
    print(f"All screened seeds: {summary(combined)}")
    misses = []
    for row in combined:
        if row["status"] != "exit" or row["planned"] == row["visible"]:
            continue
        path = root / row["trace"]
        for event in json.loads(path.read_text(encoding="utf-8"))["waves"]:
            if event["visible"]:
                continue
            misses.append(dict(level=row["level"], seed=row["seed"], at=event["at"],
                               motif=event["motif"], spawned=event["spawned"],
                               near=event["suppressed"].count("near"),
                               cap=event["suppressed"].count("cap"), trace=row["trace"]))
    write(root / "hidden_events.csv", misses)
    print(f"Events with no active sample in completed flights: {len(misses)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    run(parser.parse_args().root)

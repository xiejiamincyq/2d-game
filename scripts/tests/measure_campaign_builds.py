"""Measure first-chapter AI play in an imported Godot project (Python 3.10+).

    python scripts/tests/measure_campaign_builds.py --dry-run
    python scripts/tests/measure_campaign_builds.py --seeds 23017 --families ballistics --routes supply

Default: 18 build/route runs plus 6 ordinary-card controls. No retries or
selection on outcome. Each process gets a fresh profile and campaign journal.
The AI compares two legal final choices and buys no extra cards at that shop.
It reads game state, so these numbers do not represent human performance or FPS.
Game seconds can vary even on the same map: hit stop consults the wall clock.
Defeats are valid outcomes. Invalid runs and timeouts make the command fail
after all requested cases have been attempted. See summary.json and segments.csv.
"""
import argparse
import csv
import hashlib
import itertools
import json
import os
import re
import shutil
import subprocess
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
from typing import NamedTuple

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "build/diagnostics/campaign-builds"
SCRIPT = "res://scripts/art/MeasureCampaignBuilds.gd"
EVOLUTIONS = {"ballistics": "orbital_storm", "mobility": "rift_overdrive", "automation": "thunder_matrix"}
FORBIDDEN = re.compile(r"SCRIPT ERROR|ERROR:|TEST FAIL:|ObjectDB instances were leaked|RID.+leaked|resources still in use")
FLAGS = ["--headless", "--path", ".", "--audio-driver", "Dummy", "--fixed-fps", "60",
         "--script", SCRIPT, "--quit-after", "60000"]


class Case(NamedTuple):
    seed: int
    family: str
    route: str
    arm: str

    @property
    def name(self):
        return "_".join(map(str, self))


def engine_path(requested):
    if requested:
        candidates = [Path(shutil.which(requested) or requested)]
    else:
        candidates = [Path(path) for cmd in ("godot4", "godot") if (path := shutil.which(cmd))]
        if os.name == "nt":
            packages = Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages"
            candidates.extend(sorted(packages.glob("GodotEngine.GodotEngine_*/Godot*_win64.exe"), reverse=True))
    for path in candidates:
        if path.is_file():
            path = path.resolve()
            # Target the engine directly, so a timeout never leaves a launcher's child running.
            if path.name.endswith("_console.exe"):
                engine = path.with_name(path.name.removesuffix("_console.exe") + ".exe")
                if engine.is_file():
                    return engine
            return path
    raise FileNotFoundError("Pass --godot with the path to the Godot 4 executable")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def source_hash():
    files = [ROOT / "project.godot", Path(__file__).resolve()]
    files.extend(p for p in (ROOT / "scripts").rglob("*.gd") if "tests" not in p.relative_to(ROOT).parts)
    files.extend((ROOT / "scenes").rglob("*.tscn"))
    files.extend((ROOT / "themes").rglob("*.tres"))
    rows = [p.relative_to(ROOT).as_posix() + " " + digest(p.read_bytes()) for p in sorted(files)]
    return digest("\n".join(rows).encode())


def validate(case, data, log):
    if FORBIDDEN.search(log):
        raise ValueError("engine diagnostics in log")
    if not data["valid"] or data["schema"] != 1 or Case(*(data[k] for k in Case._fields)) != case:
        raise ValueError("invalid report or mismatched case")
    outcome = data["outcome"]
    marker = f"BUILD MEASURED: {outcome} {data['checks']}"
    if [line for line in log.splitlines() if line.startswith("BUILD MEASURED:")] != [marker]:
        raise ValueError("missing, inconsistent or duplicate completion marker")
    if outcome not in ("cleared", "defeated", "timeout") or (outcome == "cleared") != data["pending_clear"]:
        raise ValueError("inconsistent outcome or pending clear")
    if data["physics_hz"] != 60 or not re.fullmatch(r"[0-9a-f]{64}", data["layout_sha256"]):
        raise ValueError("unexpected simulation rate or missing layout")
    if data["aim"] != "auto_nearest" or data["nearest_shots"] != data["shots"] or data["shots_with_fire_input"] != 0:
        raise ValueError("invalid automatic targeting or manual fire")
    if data["terrain_witnesses"] or data["pointer_error"] >= 0.001 or data["max_post_hit_immunity_s"] > 0.35001:
        raise ValueError("terrain, input or immunity check failed")
    if outcome == "defeated" and (data["hp"] > 0 or data["end_state"] != "FAILED"):
        raise ValueError("unconfirmed player death")
    if outcome == "cleared":
        count = 2 if case.route == "supply" else 3
        stages = [f"encounter_{i + 1}" for i in range(count)] + ["boss"]
        if data["actual_route"] != case.route or [s["stage"] for s in data["segments"]] != stages:
            raise ValueError("wrong route or missing combat segment")
        if len(data["shops"]) != count + 1 or data["shops"][-1]["stage"] != "boss_prep":
            raise ValueError("missing shop")
        finale = data["shops"][-1]
        if len(finale["picks"]) != 1 or finale["picks"][0]["paid"]:
            raise ValueError("unexpected final-shop purchases")
        expected = EVOLUTIONS[case.family] if case.arm == "evolve" else ""
        if not expected or expected in [offer[0] for offer in finale["offers"]]:
            if data["evolution"] != expected:
                raise ValueError("equipped evolution disagrees with choice")
        if not data["immunity_checked_frames"] or not data["segments"][-1]["boss_damage"]:
            raise ValueError("missing frame checks or boss damage")


def measure(case, base, engine, timeout):
    started = time.monotonic()
    result = {"id": case.name, **case._asdict(), "outcome": "invalid", "exit": None}
    try:
        profile = base / ".profiles" / case.name
        profile.mkdir(parents=True)
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME"):
            env[key] = str(profile)
        log_path = base / (case.name + ".log")
        command = [str(engine), *FLAGS, "--", base.name, *map(str, case)]
        with log_path.open("xb") as stream:
            run = subprocess.run(command, cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                 timeout=timeout, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        result["exit"] = run.returncode
        log = log_path.read_bytes()
        result["log_sha256"] = digest(log)
        if run.returncode:
            raise ValueError(f"engine exited with code {run.returncode}")
        raw = (base / case.name / "report.json").read_bytes()
        result["report_sha256"] = digest(raw)
        data = json.loads(raw)
        validate(case, data, log.decode("utf-8", errors="replace"))
        result.update(outcome=data["outcome"], report=data)
    except subprocess.TimeoutExpired:
        result["error"] = f"process timeout after {timeout}s"
    except (OSError, ValueError, TypeError, KeyError, IndexError) as error:
        result["error"] = str(error)
    result["wall_s"] = round(time.monotonic() - started, 3)
    print(case.name, result["outcome"], result.get("error", ""), flush=True)
    return result


def compare(left, right):
    """Pair by request. Never replace a lost fight or suppress an economy difference."""
    result = {"evolve": left["id"], "ordinary": right["id"], "matched_shops_and_start_map": False,
              "same_boss_entry_layout": None, "reasons": [], "boss_seconds": {}}
    reasons = result["reasons"]
    for item in (left, right):
        if item["outcome"] != "cleared":
            reasons.append(item["arm"] + "_" + item["outcome"])
        for segment in item.get("report", {}).get("segments", []):
            if segment["stage"] == "boss":
                result["boss_seconds"][item["arm"]] = segment["combat_s"]
    if "report" not in left or "report" not in right:
        return result
    a, b = left["report"], right["report"]
    for key in ("actual_map_seed", "layout_sha256", "actual_route", "engine"):
        if a[key] != b[key]:
            reasons.append(key)
    if len(a["shops"]) != len(b["shops"]):
        reasons.append("shop_count")
    for index, (x, y) in enumerate(zip(a["shops"], b["shops"]), 1):
        keys = ["stage", "offers", "before", "level", "balance", "hp", "shield"]
        # Final choice and the price of its cheapest remaining alternative must be allowed to differ.
        if x["stage"] != "boss_prep":
            keys.append("picks")
        reasons.extend(f"shop_{index}_{key}" for key in keys if x[key] != y[key])
    if a["evolution"] != "orbital_storm" or not a["grenades"] or b["evolution"] or b["grenades"]:
        reasons.append("missing_grenade_contrast")
    if len(result["boss_seconds"]) == 2:
        x, y = a["segments"][-1], b["segments"][-1]
        result["same_boss_entry_layout"] = x["layout_sha256"] == y["layout_sha256"]
        result["boss_entry_charge"] = [x["overdrive_charge_start"], y["overdrive_charge_start"]]
        result["final_choices"] = [d["shops"][-1]["picks"][0]["id"] for d in (a, b)]
    result["matched_shops_and_start_map"] = not reasons
    return result


def summarize(runs):
    maps = {}
    pairs = []
    by_id = {run["id"]: run for run in runs}
    for run in runs:
        data = run.get("report")
        if data:
            maps.setdefault(run["seed"], set()).add((data["actual_map_seed"], data["layout_sha256"]))
        if run["arm"] == "ordinary":
            other = Case(run["seed"], "ballistics", run["route"], "evolve")
            pairs.append(compare(by_id[other.name], run))
    return {"counts": dict(Counter(run["outcome"] for run in runs)), "pairs": pairs,
            "mismatched_map_seeds": [key for key, values in maps.items() if len(values) != 1], "runs": runs}


def write_tables(base, runs):
    rows, segments = [], []
    for run in runs:
        row = {key: value for key, value in run.items() if key != "report"}
        rows.append(row)
        if "report" not in run:
            continue
        d = run["report"]
        row.update({key: d[key] for key in ("actual_map_seed", "actual_route", "evolution", "elapsed_s", "hp",
                                          "shield", "coins", "kills", "shots", "grenades", "explosions", "failure_reason")})
        costs = [p["paid"] for shop in d["shops"] for p in shop["picks"] if p["paid"]]
        row.update(purchases=len(costs), spent=sum(costs))
        if d["shops"]:
            row.update(first_coins=d["shops"][0]["balance"], first_shortfall=d["shops"][0].get("shortfall"))
        for key in ("combat_s", "collect_s", "hp_lost", "shield_lost", "hurt_frames", "walls_broken",
                    "distance_px", "overdrive_starts", "overdrive_s", "overdrive_with_targets_s"):
            row[key] = sum(s[key] for s in d["segments"])
        for segment in d["segments"]:
            segments.append({"id": run["id"], "outcome": run["outcome"], **segment})
            if segment["stage"] == "boss":
                row["boss_s"] = segment["combat_s"]
    for filename, records in (("runs.csv", rows), ("segments.csv", segments)):
        fields = dict.fromkeys(key for record in records for key in record)
        with (base / filename).open("w", encoding="utf-8-sig", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=list(fields) or ["id"])
            writer.writeheader()
            for record in records:
                writer.writerow({k: json.dumps(v) if isinstance(v, dict) else v for k, v in record.items()})


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN"))
    parser.add_argument("--batch", default=datetime.now(timezone.utc).strftime("builds_%Y%m%dT%H%M%S_%f"))
    parser.add_argument("--seeds", nargs="+", type=int, default=[23017, 23018, 23019])
    parser.add_argument("--families", nargs="+", choices=list(EVOLUTIONS), default=list(EVOLUTIONS))
    parser.add_argument("--routes", nargs="+", choices=["supply", "risk"], default=["supply", "risk"])
    parser.add_argument("--jobs", type=int, choices=range(1, 5), default=1)
    parser.add_argument("--timeout", type=int, default=180, help="wall seconds per engine process")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]{0,79}", args.batch):
        parser.error("invalid batch name")
    if args.timeout <= 0 or any(not 0 <= seed <= 2147483647 for seed in args.seeds):
        parser.error("invalid timeout or seed")
    cases = []
    for seed, family, route in itertools.product(args.seeds, args.families, args.routes):
        cases.append(Case(seed, family, route, "evolve"))
        if family == "ballistics":
            cases.append(Case(seed, family, route, "ordinary"))
    if len(set(cases)) != len(cases):
        parser.error("duplicate cases")
    if args.dry_run:
        print(f"{len(cases)} planned cases", *(case.name for case in cases), sep="\n")
        return 0
    try:
        engine = engine_path(args.godot)
        base = OUTPUT / args.batch
        base.mkdir(parents=True, exist_ok=False)
        (base / ".gdignore").touch()
    except OSError as error:
        parser.error(str(error))
    manifest = {"schema": 1, "batch": args.batch, "jobs": args.jobs, "timeout": args.timeout, "flags": FLAGS,
                "cases": [case.name for case in cases], "code_scenes_themes_sha256": source_hash()}
    (base / "plan.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(base, flush=True)
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        runs = list(pool.map(lambda case: measure(case, base, engine, args.timeout), cases))
    summary = summarize(runs)
    summary["plan"] = manifest
    summary["source_changed"] = source_hash() != manifest["code_scenes_themes_sha256"]
    (base / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    write_tables(base, runs)
    print(summary["counts"], "map mismatch:", summary["mismatched_map_seeds"], "source changed:", summary["source_changed"])
    return int(bool(summary["mismatched_map_seeds"] or summary["source_changed"] or
                    any(r["outcome"] in ("invalid", "timeout") for r in runs)))


if __name__ == "__main__":
    raise SystemExit(main())

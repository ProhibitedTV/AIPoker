"""Summarize native viewer timing JSONL; not an OBS/GPU qualification."""
import argparse
import json
from collections import Counter
from pathlib import Path


def _count(row, key):
    v = row.get(key)
    if type(v) is not int or v < 0:
        raise ValueError(f"Invalid {key}")
    return v


def summarize(path, min_seconds=1800):
    elapsed = frames = slow = max_frame = stale = stale_us = intervals = 0
    shots = Counter()
    with Path(path).open(encoding="utf-8") as stream:
        header = json.loads(next(stream, "{}"))
        if not isinstance(header, dict) or header.get("type") != "header" or header.get("schema") != 1:
            raise ValueError("Missing telemetry header")
        target = _count(header, "target_fps")
        if not 1 <= target <= 1000:
            raise ValueError("Invalid target FPS")
        for line in stream:
            row = json.loads(line)
            if not isinstance(row, dict) or row.get("type") != "sample":
                raise ValueError("Unexpected telemetry record")
            e, n, s, m, st, su = (_count(row, key) for key in (
                "elapsed_us", "frames", "slow_frames", "max_frame_us", "stale_frames", "stale_us"))
            by_shot = row.get("shots")
            if (e < 1000000 or not 0 < n <= e or not 0 < m <= e or s > n or st > n or su > e
                    or not isinstance(by_shot, dict) or not all(type(v) is int and v > 0 for v in by_shot.values())
                    or sum(by_shot.values()) != n):
                raise ValueError("Inconsistent telemetry sample")
            elapsed += e
            frames += n
            slow += s
            max_frame = max(max_frame, m)
            stale += st
            stale_us += su
            intervals += 1
            shots.update(by_shot)
    seconds = elapsed / 1e6
    return {"seconds": round(seconds, 3), "samples": intervals, "target_fps": target,
            "process_fps": round(frames / seconds, 3) if seconds else None,
            "slow_frame_percent": round(100 * slow / frames, 3) if frames else None,
            "worst_frame_ms": round(max_frame / 1000, 3),
            "stale_seconds": round(stale_us / 1e6, 3), "stale_frames": stale,
            "camera_frames": dict(sorted(shots.items())),
            "duration_sufficient": seconds >= min_seconds,
            "scope": "Godot process intervals only; OBS recording and GPU evidence are separate"}


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("log", type=Path)
    p.add_argument("--min-seconds", type=int, default=1800)
    args = p.parse_args(argv)
    if args.min_seconds <= 0:
        p.error("--min-seconds must be positive")
    try:
        report = summarize(args.log, args.min_seconds)
    except (OSError, ValueError) as exc:
        p.exit(2, f"Invalid telemetry: {exc}\n")
    print(json.dumps(report, indent=2))
    return 0 if report["duration_sufficient"] else 1


if __name__ == "__main__":
    raise SystemExit(main())

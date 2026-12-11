"""Check a completed local OBS recording for black frames and sustained freezes."""
import argparse
from fractions import Fraction
import json
from pathlib import Path
import re
import shutil
import subprocess


def _tool_on_path(name):
    executable = shutil.which(name)
    if not executable:
        raise ValueError(f"{name} not found on PATH")
    # On Windows, a bare executable name can resolve next to Python instead.
    return str(Path(executable).resolve())


def _run(command):
    result = subprocess.run(command, capture_output=True, encoding="utf-8", errors="replace")
    if result.returncode:
        raise ValueError(f"{command[0]} failed: {result.stderr.strip()[-500:]}")
    return result


def picture_events(log, duration):
    events = []
    frozen = None
    for line in log.splitlines():
        if line.startswith("[Parsed_blackdetect_"):
            hit = re.search(r"black_start:([\d.e+-]+) black_end:([\d.e+-]+)", line)
            if hit:
                events.append(("black", float(hit[1]), float(hit[2])))
        elif line.startswith("[Parsed_freezedetect_"):
            hit = re.search(r"freeze_(start|end):\s*([\d.e+-]+)", line)
            if hit and hit[1] == "start":
                frozen = float(hit[2])
            elif hit and frozen is not None:
                events.append(("freeze", frozen, float(hit[2])))
                frozen = None
    # FFmpeg emits no freeze_end when the last image stays frozen through EOF.
    if frozen is not None:
        events.append(("freeze", frozen, duration))
    return [{"kind": kind, "start_s": start, "end_s": end}
            for kind, start, end in sorted(events, key=lambda event: event[1])]


def obs_counters(log, path):
    """Match a completed, single-file local OBS recording without reporting paths."""
    matches = []
    for session in re.split(r"==== Recording Start =+", log)[1:]:
        block, stop, _ = session.partition("==== Recording Stop")
        files = re.findall(r"\[ffmpeg muxer: '([^']+)'\] Writing file '(.+)'\.\.\.", block)
        if not any(Path(name) == path for _, name in files):
            continue
        if not stop or len(files) != 1:
            raise ValueError("Expected a completed, unsplit OBS recording")
        output, name = files[0]
        if f"[ffmpeg muxer: '{output}'] Output of file '{name}' stopped" not in block:
            raise ValueError("Missing OBS file stop")
        prefix = re.escape(f"Output '{output}': ")
        drawn = re.search(prefix + r"Total drawn frames: (\d+)(?: \((\d+) attempted\))?[ \t]*$", block, re.M)
        encoded = re.search(prefix + r"Total frames output: (\d+)[ \t]*$", block, re.M)
        if not drawn or not encoded or not int(encoded[1]) or not int(drawn[1]):
            raise ValueError("Missing OBS frame totals")
        # OBS omits zero-loss lines. Attempted minus drawn also counts render misses.
        missed = int(drawn[2] or drawn[1]) - int(drawn[1])
        lag = re.search(prefix + r"Number of lagged frames due to rendering lag/stalls: (\d+)", block)
        if (missed < 0 or (lag and int(lag[1]) != missed)
                or block.count("Number of lagged frames") != int(bool(lag))):
            raise ValueError("Inconsistent OBS rendering totals")
        skips = re.findall(r"Video stopped, number of skipped frames due to encoding lag: (\d+)/(\d+)", block)
        if (block.count("number of skipped frames") != len(skips) or len(skips) > 1
                or (skips and int(skips[0][0]) > int(skips[0][1]))):
            raise ValueError("Ambiguous OBS encoding totals")
        matches.append({"frames_output": int(encoded[1]), "render_misses": missed,
                        "encoding_skips": int(skips[0][0]) if skips else 0})
    if len(matches) != 1:
        raise ValueError("Expected exactly one OBS recording matching this video path")
    return matches[0]


def check(path, min_seconds=60, fps=30, *, obs_log=None):
    path = Path(path).resolve(strict=True)
    if not path.is_file():
        raise ValueError("Expected a local video file")
    counters = obs_counters(obs_log.read_text(encoding="utf-8-sig"), path) if obs_log else None
    probe = _run([_tool_on_path("ffprobe"), "-v", "error", "-protocol_whitelist", "file",
                  "-select_streams", "v:0", "-show_entries", "stream=width,height,avg_frame_rate",
                  "-of", "json", str(path)])
    streams = json.loads(probe.stdout).get("streams")
    if not streams:
        raise ValueError("Missing video stream")
    video = streams[0]
    rate = Fraction(video["avg_frame_rate"])
    scan = _run([_tool_on_path("ffmpeg"), "-nostdin", "-hide_banner", "-nostats", "-loglevel", "info",
                 "-xerror", "-protocol_whitelist", "file", "-i", str(path), "-map", "0:v:0",
                 "-vf", "blackdetect=d=0.5:pic_th=0.99:pix_th=0.04,freezedetect=n=-60dB:d=2",
                 "-an", "-fps_mode", "passthrough", "-progress", "pipe:1", "-f", "null", "-"])
    progress = dict(line.split("=", 1) for line in scan.stdout.splitlines() if "=" in line)
    duration = int(progress.get("out_time_us", "0")) / 1e6
    frames = int(progress.get("frame", "0"))
    if progress.get("progress") != "end" or duration <= 0 or frames <= 0:
        raise ValueError("Video did not decode to completion")
    issues = []
    if counters and (counters["render_misses"] or counters["encoding_skips"]):
        issues.append("OBS reported rendering or encoding lag")
    if counters and abs(counters["frames_output"] - frames) > max(2, frames * 0.01):
        issues.append("OBS output count differs from decoded video by more than two frames and 1%")
    if (video["width"], video["height"]) != (1920, 1080):
        issues.append("Expected 1920x1080 video")
    if abs(float(rate) - fps) > 0.1:
        issues.append(f"Expected {fps} FPS")
    if frames + 1 < float(rate) * duration * 0.99:
        issues.append("Decoded frame count falls more than 1% below the declared rate")
    if duration < min_seconds:
        issues.append(f"Recording shorter than {min_seconds} seconds")
    events = picture_events(scan.stderr, duration)
    return {"video": video, "decoded_frames": frames, "seconds": duration,
            "obs": counters, "issues": issues, "picture_events": events, "review_needed": bool(issues or events)}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("recording", type=Path)
    parser.add_argument("--obs-log", type=Path, help="Check OBS counters for this original recording path")
    parser.add_argument("--min-seconds", type=int, default=60)
    parser.add_argument("--fps", type=int, choices=(30, 60), default=30)
    args = parser.parse_args(argv)
    if args.min_seconds < 1:
        parser.error("--min-seconds must be positive")
    try:
        report = check(args.recording, args.min_seconds, args.fps, obs_log=args.obs_log)
    except (OSError, ValueError, KeyError, ZeroDivisionError) as exc:
        parser.exit(2, f"Could not inspect recording: {exc}\n")
    print(json.dumps(report, indent=2))
    return int(report["review_needed"])


if __name__ == "__main__":
    raise SystemExit(main())

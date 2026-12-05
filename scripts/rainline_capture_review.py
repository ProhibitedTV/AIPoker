"""Native 1080p review packs for Rainline's 3D-only presentation.

No live server, OBS, Ollama, or streaming. Pillow is optional for contact sheets.
Run with a real display (or a software-rendered virtual display for CI); this
checks capture evidence, not artistic quality or target-GPU frame rate.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from physical_dice import GodotDiceRoller

SHOTS = ("wide", "pocket0", "cast0", "cast1", "cast2", "cast3", "bar", "service1")
SIDE_GAMES = (
    ("side_blackjack", "side_blackjack", ()),
    ("blackjack-reveal", "side_blackjack", ("--blackjack-reveal",)),
    ("side_baccarat", "side_baccarat", ()),
    ("baccarat-third", "side_baccarat", ("--baccarat-third",)),
    ("side_slots", "side_slots", ()),
    ("orbit-lock", "side_slots", ("--orbit-lock",)),
    ("orbit-spin", "side_slots", ("--orbit-spin",)),
    ("side_roulette", "side_roulette", ()),
    ("roulette-spin", "side_roulette", ("--roulette-spin",)),
    ("side_craps", "side_craps", ()),
    ("craps-roll", "side_craps", ("--dice-pit-roll",)),
    ("side_sic_bo", "side_sic_bo", ()),
    ("sic-bo-roll", "side_sic_bo", ("--dice-pit-roll",)),
    ("side_liars_dice", "side_liars_dice", ()),
    ("dice-call", "side_liars_dice", ("--dice-call",)),
)
EXTRA = (
    ("wide-leds-off", "wide", ("--cast-leds-off",)),
    ("service-in-flight", "service1", ("--service-in-flight",)),
)
VENUE = tuple((key, key, ()) for key in ("venue_concourse", "venue_pit", "venue_arcade", "venue_ghost")) + (
    ("orbit_walk", "orbit_walk", ()), ("orbit_walk_entry", "orbit_walk", ("--orbit-walk-entry",)),
    ("orbit_control", "orbit_control", ()),
    ("vega_walk", "orbit_walk", ("--vega-walk",)), ("vega_walk_entry", "orbit_walk", ("--vega-walk", "--orbit-walk-entry")),
    ("nova_walk", "orbit_walk", ("--nova-walk",)), ("nova_walk_entry", "orbit_walk", ("--nova-walk", "--orbit-walk-entry")),
    ("echo_walk", "orbit_walk", ("--echo-walk",)), ("echo_walk_entry", "orbit_walk", ("--echo-walk", "--orbit-walk-entry")),
)
ALL_EXTRA = ("pocket1", "pocket2", "pocket3", "board", "showdown",
             "grip0", "grip1", "grip2", "grip3", "service0", "service2",
             "service3", "servicewide", "casino", "east", "lounge",
             "felt_blackjack", "felt_baccarat")


def plan(suite, extras=False):
    base = tuple((shot, shot, ()) for shot in SHOTS)
    if suite == "classic":
        selected = base
    elif suite == "side-games":
        selected = SIDE_GAMES
    elif suite == "venue":
        selected = VENUE
    elif suite == "collection":
        selected = tuple((f"art_{key}", f"art_{key}", ()) for key in ("hall", "salon", "switchyard", "vault", "house", "court"))
    elif suite == "masterplan":
        selected = tuple((f"plan_{key}", f"plan_{key}", ()) for key in ("spine", "salon", "switchyard", "vault", "house", "court"))
    elif suite == "gallery":
        selected = tuple((name, name, ()) for name in ("gallery_pit", "gallery_arcade", "gallery_ghost"))
    elif suite == "cast-fit":
        selected = tuple((f"cast{i}", f"cast{i}", ()) for i in range(4)) + (("orbit_walk", "orbit_walk", ()),)
    elif suite == "lighting":
        selected = (VENUE[1], ("side_craps", "side_craps", ()), VENUE[2], VENUE[3],
                    ("plan_spine", "plan_spine", ()), ("art_salon", "art_salon", ()))
    elif suite == "all":
        selected = base + tuple((shot, shot, ()) for shot in ALL_EXTRA) + SIDE_GAMES + VENUE
    else:
        raise ValueError(f"Unknown suite: {suite}")
    return selected + (EXTRA if extras else ())


def png_evidence(path):
    # Check actual newly-created file, not just a Godot stdout message.
    data = path.read_bytes()
    if len(data) < 45 or data[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR":
        raise RuntimeError(f"Invalid PNG header: {path.name}")
    if struct.unpack(">II", data[16:24]) != (1920, 1080):
        raise RuntimeError(f"Not a 1920x1080 native frame: {path.name}")
    if data[-12:] != b"\x00\x00\x00\x00IEND\xaeB\x60\x82":
        raise RuntimeError(f"Incomplete PNG: {path.name}")
    return {"width": 1920, "height": 1080, "bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest()}


def capture(godot, project, output, shot, *, rtx=False):
    name, angle, flags = shot
    motion_hash = None
    # A new temp directory prevents yesterday's file satisfying today's gate.
    with TemporaryDirectory(prefix=".capture-", dir=output) as scratch:
        fresh = Path(scratch) / (name + ".png")
        command = [godot, "--audio-driver", "Dummy", "--path", str(project.resolve()), "--resolution",
                   "1920x1080", "--fullscreen"]
        if rtx:
            command += ["--rendering-method", "forward_plus", "--rendering-driver", "vulkan"]
        command += ["--", f"--capture={angle}:{fresh.resolve().as_posix()}", *flags]
        if "--dice-pit-roll" in flags:
            roller = GodotDiceRoller(godot, project=project)
            motion = roller("craps" if angle == "side_craps" else "sic_bo", 717)
            # Only release poses are passed into this in-flight visual fixture.
            path = Path(scratch) / "throw.json"
            payload = json.dumps({"frames": motion["frames"], "step_ms": motion["step_ms"]})
            path.write_text(payload, encoding="utf-8")
            motion_hash = hashlib.sha256(payload.encode()).hexdigest()
            command.append(f"--dice-motion-file={path.resolve().as_posix()}")
        if rtx:
            command.extend(("--rtx-effects", "--require-venue-bake"))
        result = subprocess.run(command, capture_output=True, text=True, timeout=120 if rtx else 60)
        print(result.stdout, end="")
        combined = result.stdout + "\n" + result.stderr
        marker = re.search(r"^CAPTURE\s+" + re.escape(angle) +
                           r"\s+1920x1080\s+error=\s*0\s*$", result.stdout, re.MULTILINE)
        if (result.returncode or not marker or re.search(
                r"SCRIPT ERROR|Assertion failed|^ERROR:", combined, re.MULTILINE)):
            raise RuntimeError(f"{name}: {combined}")
        if rtx and "RAINLINE RENDER: Forward+ cinematic effects active" not in result.stdout:
            raise RuntimeError(f"{name}: Forward+ cinematic profile did not activate")
        if rtx and not re.search(r"^RAINLINE BAKE ACTIVE: [1-9][0-9]* mapped static receivers",
                                 result.stdout, re.MULTILINE):
            raise RuntimeError(f"{name}: bundled architectural light bake did not activate")
        if not fresh.is_file():
            raise RuntimeError(f"{name}: Godot reported success but produced no new PNG")
        evidence = png_evidence(fresh)
        fresh.replace(output / (name + ".png"))
    return {"name": name, "angle": angle, "flags": list(flags),
            "file": name + ".png", **evidence,
            **({"physics_replay_sha256": motion_hash} if motion_hash else {})}


def git_identity(project):
    try:
        def git(*args):
            return subprocess.check_output(["git", "-C", str(project), *args],
                                           text=True, stderr=subprocess.DEVNULL, timeout=10).strip()
        return {"commit": git("rev-parse", "HEAD"),
                "working_tree_dirty": bool(git("status", "--porcelain"))}
    except (OSError, subprocess.SubprocessError):
        return {"commit": None, "working_tree_dirty": None}


def contact_sheet(output, shots, destination, phases=None):
    from PIL import Image, ImageDraw
    columns = 2 if phases else 3
    rows = len(shots) if phases else (len(shots) + columns - 1) // columns
    canvas = Image.new("RGB", (320 * columns, rows * 202), "#101725")
    draw = ImageDraw.Draw(canvas)
    entries = [(row, col, f"{phase} / {shot[0]}", output / phase / (shot[0] + ".png"))
               for row, shot in enumerate(shots) for col, phase in enumerate(phases)] if phases else [
                   (i // columns, i % columns, shot[0], output / (shot[0] + ".png"))
                   for i, shot in enumerate(shots)]
    for row, col, label, path in entries:
        with Image.open(path) as frame:
            if frame.size != (1920, 1080):
                raise RuntimeError(f"{path}: expected 1920x1080, got {frame.size}")
            canvas.paste(frame.convert("RGB").resize((320, 180), Image.Resampling.LANCZOS),
                         (col * 320, row * 202 + 22))
        draw.text((col * 320 + 8, row * 202 + 5), label, fill="white")
    canvas.save(destination, quality=92)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--suite", choices=("classic", "side-games", "venue", "cast-fit", "gallery", "masterplan", "collection", "lighting", "all"), default="classic")
    parser.add_argument("--extras", action="store_true")
    parser.add_argument("--rtx-effects", action="store_true", help="Require the Forward+ cinematic profile")
    parser.add_argument("--contact-sheet", action="store_true",
                        help="Make a stream-size overview of this capture run (requires Pillow)")
    parser.add_argument("--sheet", type=Path, help="Review directory containing before and after")
    args = parser.parse_args(argv)
    identity = git_identity(args.project)
    args.output.mkdir(parents=True, exist_ok=True)
    manifest = args.output / "capture-manifest.json"
    manifest.unlink(missing_ok=True)
    version = subprocess.check_output([args.godot, "--version"], text=True, timeout=10).strip()
    shots = plan(args.suite, args.extras)
    frames = [capture(args.godot, args.project, args.output, shot, rtx=args.rtx_effects) for shot in shots]
    if args.contact_sheet:
        contact_sheet(args.output, shots, args.output / "contact-sheet.jpg")
    if args.sheet:
        # Historically --extras did not alter the matched sheet's shot list.
        contact_sheet(args.sheet, plan(args.suite), args.sheet / "thumbnails.jpg",
                      phases=("before", "after"))
    manifest.write_text(json.dumps({"schema": 1, "suite": args.suite, "godot_version": version,
                                    **identity, "fixture_only": True, "rtx_effects": args.rtx_effects, "frames": frames}, indent=2)
                        + "\n", encoding="utf-8")
    print(f"CAPTURE PACK PASS: {len(frames)} native frames; {manifest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

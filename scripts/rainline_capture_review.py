"""Matched native scene captures, plus stream-size contact sheet. No models or OBS.

Run separately for baseline and revised project directories with the same Godot.
Pillow is needed only to assemble the thumbnail sheet.
"""
import argparse
from pathlib import Path
import subprocess

SHOTS = ("wide", "pocket0", "cast0", "cast1", "cast2", "cast3", "bar", "service1")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--extras", action="store_true")
    parser.add_argument("--sheet", type=Path, help="Review directory containing before and after")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    shots = [(shot, shot, []) for shot in SHOTS]
    if args.extras:
        shots += [("wide-leds-off", "wide", ["--cast-leds-off"]),
                  ("service-in-flight", "service1", ["--service-in-flight"])]
    for name, shot, extra in shots:
        result = subprocess.run([args.godot, "--path", str(args.project.resolve()),
            "--resolution", "1920x1080", "--fullscreen", "--",
            f"--capture={shot}:{(args.output / (name + '.png')).resolve().as_posix()}", *extra],
            capture_output=True, text=True, timeout=60)
        print(result.stdout, end="")
        if result.returncode or "1920x1080 error=0" not in result.stdout or "SCRIPT ERROR" in result.stderr:
            raise RuntimeError(result.stderr or result.stdout)
    if args.sheet:
        from PIL import Image, ImageDraw
        canvas = Image.new("RGB", (640, len(SHOTS)*202), "#101725")
        draw = ImageDraw.Draw(canvas)
        for row, shot in enumerate(SHOTS):
            for col, phase in enumerate(("before", "after")):
                with Image.open(args.sheet / phase / (shot + ".png")) as frame:
                    assert frame.size == (1920,1080), (phase, shot, frame.size)
                    canvas.paste(frame.resize((320,180), Image.Resampling.LANCZOS),(col*320,row*202+22))
                draw.text((col*320+8,row*202+5),f"{phase} / {shot}",fill="white")
        canvas.save(args.sheet / "thumbnails.jpg", quality=92)


if __name__ == "__main__":
    main()

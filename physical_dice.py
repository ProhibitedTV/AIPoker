"""Run a local Godot rigid-body throw and validate the replay payload."""
import json
import math
from pathlib import Path
import os
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent
MAX_FRAMES = 152


def validate_throw(obj, count):
    if not isinstance(obj, dict) or obj.get("status") not in ("settled", "no_roll"):
        raise ValueError("Unexpected dice physics result")
    frames, step = obj.get("frames"), obj.get("step_ms")
    if (not isinstance(frames, list) or not 2 <= len(frames) <= MAX_FRAMES
            or type(step) not in (int, float) or not math.isfinite(step) or abs(step - 1000 / 30) > 0.01):
        raise ValueError("Invalid dice physics replay timing")
    for frame in frames:
        if not isinstance(frame, list) or len(frame) != count:
            raise ValueError("Invalid dice physics replay width")
        for pose in frame:
            if (not isinstance(pose, list) or len(pose) != 7
                    or any(type(v) not in (int, float) or not math.isfinite(v) or abs(v) > 10 for v in pose)
                    or abs(sum(v*v for v in pose[3:]) - 1) >= 0.005):
                raise ValueError("Invalid dice pose")
    faces = obj.get("faces")
    if obj["status"] == "settled":
        if (not isinstance(faces, list) or len(faces) != count
                or any(type(face) is not int or not 1 <= face <= 6 for face in faces)):
            raise ValueError("Missing settled dice faces")
        for pose, face in zip(frames[-1], faces):
            x, y, z, w = pose[3:]
            # Projection of each local face normal onto world up.
            right, up, back = 2*(x*y+w*z), 1-2*(x*x+z*z), 2*(y*z-w*x)
            alignment = (up, right, back, -back, -right, -up)
            if alignment[face-1] < 0.95 or abs(pose[1] - 0.9985) > 0.019:
                raise ValueError("Reported dice face does not match the resting rotation")
    elif faces is not None:
        raise ValueError("An invalid throw cannot have a result")
    return obj


class GodotDiceRoller:
    def __init__(self, executable=None, project=None):
        self.executable = executable
        self.project = Path(project).resolve() if project is not None else ROOT / "godot-broadcast"

    def __call__(self, game, seed):
        godot = (self.executable or shutil.which(os.environ.get("RAINLINE_GODOT_BIN", "godot"))
                 or shutil.which("godot4"))
        if not godot:
            raise RuntimeError("Godot is required for physical dice throws")
        # The Windows GUI build need not attach to the parent process console.
        # Return the result in a private file and keep child logs out of the
        # running viewer’s default log directory.
        with TemporaryDirectory(prefix="rainline-dice-") as scratch:
            result = Path(scratch) / "throw.json"
            log = Path(scratch) / "godot.log"
            subprocess.run(
                [godot, "--headless", "--fixed-fps", "120", "--path", str(self.project),
                 "--log-file", str(log), "--script", "res://physical_dice_throw.gd",
                 "--", game, str(seed), str(result)],
                capture_output=True, timeout=12, check=True,
                creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0,
            )
            if not result.is_file() or result.stat().st_size > 100_000:
                raise ValueError("Missing or oversized dice replay")
            return validate_throw(json.loads(result.read_text(encoding="utf-8")), 2 if game == "craps" else 3)

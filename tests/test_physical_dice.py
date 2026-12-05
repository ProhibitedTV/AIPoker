import copy
import hashlib
import json
import os
import random
import shutil

import pytest

from dice_games import craps_beats, sic_bo_beats
from physical_dice import GodotDiceRoller, validate_throw


def test_validate_checks_faces_against_physics_pose():
    poses = [[-0.38, 0.9985, 0.2, 0, 0, 0, 1], [0.38, 0.9985, -0.2, 0, 0, 0, 1]]
    frame = {"status": "settled", "faces": [1, 1], "frames": [poses, poses],
             "step_ms": 1000 / 30}
    assert validate_throw(frame, 2) is frame
    for mutate in (
        lambda t: t["faces"].__setitem__(1, 6),
        lambda t: t.__setitem__("status", "no_roll"),
        lambda t: t.__setitem__("step_ms", 0),
        lambda t: t.__setitem__("step_ms", float("nan")),
        lambda t: t["frames"][0][0].__setitem__(1, float("nan")),
        lambda t: t["frames"][-1][0].__setitem__(1, 1.12),
    ):
        invalid = copy.deepcopy(frame)
        mutate(invalid)
        with pytest.raises(ValueError):
            validate_throw(invalid, 2)


@pytest.mark.parametrize("game,count", [("craps", 2), ("sic_bo", 3)])
def test_real_godot_launch_and_resting_faces(game, count, monkeypatch, tmp_path):
    if not (shutil.which(os.environ.get("RAINLINE_GODOT_BIN", "godot")) or shutil.which("godot4")):
        pytest.skip("native Godot installation required")
    for loc in ("XDG_CACHE_HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME"):
        monkeypatch.setenv(loc, str(tmp_path))
    roller = GodotDiceRoller()
    samples = [roller(game, seed) for seed in (3, 7, 19, 106, 311, 717)]
    settled = [sample for sample in samples if sample["status"] == "settled"]
    assert len(settled) >= 3
    assert len({hashlib.sha256(json.dumps(record["frames"]).encode()).digest() for record in samples}) == len(samples)
    # Start airborne, reach the table, and actually rotate in the sampled run.
    for result in settled:
        frames = result["frames"]
        assert len(result["faces"]) == count and len(frames) >= 30
        for i, first in enumerate(frames[0]):
            last = frames[-1][i]
            assert first[1] > last[1] + 0.18
            assert any(sum((frame[i][k]-first[k])**2 for k in range(3)) > 0.18**2 for frame in frames)
            assert any(abs(sum(x*y for x, y in zip(frame[i][3:], first[3:]))) < 0.8 for frame in frames)
    if game == "craps":
        assert all(max(frame[i][0] for frame in result["frames"]) > 0.80
                   for result in settled for i in range(count))
    gen = craps_beats if game == "craps" else sic_bo_beats
    bets = "pass_line" if game == "craps" else "big"
    beats = list(gen(random.Random(23), bets, roller=roller))
    assert any("motion" in frame for frame in beats)
    assert all("dice" not in frame and "delta" not in frame for frame in beats if "motion" in frame)
    assert beats[-1]["settled"] and "resting_poses" in beats[-1]
    assert sum(beats[-1]["dice"]) == beats[-1]["total"]

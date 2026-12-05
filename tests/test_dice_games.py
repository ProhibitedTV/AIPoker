import random

import pytest
from dice_games import craps_beats, sic_bo_beats
from game import PokerGame
from settings import default_profiles
from side_tables import run_side_table


class Fixed:
    def __init__(self, values):
        self.values = iter(values)

    def randint(self, lo, hi):
        value = next(self.values)
        assert lo <= value <= hi
        return value


@pytest.mark.parametrize("values,notes,delta", [
    ([3,4], ["win"], 10), ([1,1], ["loss"], -10),
    ([3,3,2,2,3,3], ["point","continue","win"], 10),
    ([2,2,3,4], ["point","loss"], -10),
    ([3,3] + [2,2]*9 + [3,3], ["point"]+["continue"]*9+["win"], 10),
])
def test_craps_point_runs_to_a_real_result(values, notes, delta):
    beats = list(craps_beats(Fixed(values), "pass_line"))
    revealed = [b for b in beats if "dice" in b]
    assert [b["note"] for b in revealed] == notes
    assert beats[-1]["delta"] == delta and beats[-1]["settled"]
    assert all("delta" not in b for b in beats[:-1])
    assert all("dice" not in b for b in beats if b["note"] == "roll")


@pytest.mark.parametrize("pick,values,delta", [
    ("small",[1,2,3],10), ("big",[4,5,6],10), ("big",[4,4,4],-10),
    ("even",[2,4,6],10), ("odd",[1,3,5],10), ("odd",[3,3,3],-10),
    ("small",[4,5,6],-10), ("big",[1,2,3],-10),
])
def test_sic_bo_picks_and_triples(pick, values, delta):
    beats = list(sic_bo_beats(Fixed(values), pick))
    assert all("dice" not in b and "delta" not in b for b in beats[:-1])
    assert beats[-1]["dice"] == values and beats[-1]["total"] == sum(values)
    assert beats[-1]["delta"] == delta


@pytest.mark.parametrize("key,pick", [("craps","pass_line"), ("sic_bo","big"), ("craps","leave"), ("sic_bo",None)])
def test_dice_rounds_are_independent_of_poker(key,pick):
    game = PokerGame(4, profiles=default_profiles(), rng_seed=19, analysis_depth="off", casino_program_enabled=False)
    try:
        game.hand_number = 1
        game.stage = "Showdown"
        frames = []
        before = [p.chips for p in game.players]
        def decide(_model, _persona, phase, context, options):
            if phase == "choose_table":
                assert key in options
                return key
            if phase == "table_vote":
                return "move"
            assert context == {"fictional_stake": 10}
            return pick
        assert run_side_table(game, frames.append, lambda _: None, decide) == (pick not in ("leave",None))
        if pick not in ("leave", None):
            assert frames[-1] is None and frames[-2]["settled"]
        else:
            assert [f["game"] if f else None for f in frames] == ["vote", None]
        assert [p.chips for p in game.players] == before
        assert not run_side_table(game, frames.append, lambda _: None, decide)
    finally:
        game.close()


def test_physical_craps_uses_resting_faces_and_retries_without_advancing():
    frames = [[[0, 1, 0, 0, 0, 0, 1]] * 2] * 2
    outcomes = iter([None, [3, 3], [4, 3]])
    def roller(game, seed):
        assert game == "craps" and 0 <= seed < 2**62
        faces = next(outcomes)
        return {"status": "settled" if faces else "no_roll", "faces": faces,
                "frames": frames, "step_ms": 1000/30}
    beats = list(craps_beats(random.Random(7), "pass_line", roller=roller))
    assert [(b["roll_index"], b["attempt"]) for b in beats if b["note"] == "roll"] == [(1, 1), (1, 2), (2, 1)]
    assert all("dice" not in b and "delta" not in b for b in beats if b["note"] in ("roll", "no_roll"))
    assert beats[-1]["dice"] == [4, 3] and beats[-1]["note"] == "loss"
    assert beats[-1]["resting_poses"] == frames[-1]


def test_physics_failure_cannot_invent_a_payout():
    def roller(game, seed):
        return {"status": "no_roll", "frames": [[], []], "step_ms": 1000/30}
    beats = list(sic_bo_beats(random.Random(8), "big", roller=roller))
    assert [b["note"] for b in beats] == ["pick", "roll", "no_roll", "roll", "no_roll", "roll", "no_roll", "aborted"]
    assert beats[-1]["delta"] == 0 and "dice" not in beats[-1]


def test_native_dice_pit_checks_rules_before_showing_payout(tmp_path):
    import os
    from pathlib import Path
    import shutil
    import subprocess

    godot = shutil.which("godot") or shutil.which("godot4")
    if not godot:
        pytest.skip("requires native Godot")
    from itertools import product
    import json
    repo = Path(__file__).resolve().parents[1]
    sic_bo = [{"game": "sic_bo", **beat}
              for dice in product(range(1, 7), repeat=3)
              for pick in ("small", "big", "odd", "even")
              for beat in sic_bo_beats(Fixed(dice), pick) if "dice" in beat]
    craps = []
    for a, b in product(range(1, 7), repeat=2):
        rolls = [a, b] + ([3, 4] if a + b in (4, 5, 6, 8, 9, 10) else [])
        craps.extend({"game": "craps", **beat}
                     for beat in craps_beats(Fixed(rolls), "pass_line") if "dice" in beat)
    fixture = tmp_path / "dice-rules.json"
    fixture.write_text(json.dumps(sic_bo + craps), encoding="utf-8")
    output = subprocess.run(
        [godot, "--headless", "--path", str(repo / "godot-broadcast"),
         "--script", str(repo / "tests/rainline_dice_payout.gd"), "--", str(fixture)],
        text=True, capture_output=True, timeout=15, check=True,
        env={**os.environ, **dict.fromkeys(("XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"), str(tmp_path))},
    )
    assert f"DICE PAYOUT WIRE PASS: {len(sic_bo + craps)} engine outcomes matched" in output.stdout

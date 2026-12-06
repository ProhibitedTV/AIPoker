import random

import pytest

from roulette import PICKS, WHEEL, RED, pocket_color, roulette_beats, settle
from side_tables import run_side_table
from game import PokerGame
from settings import default_profiles


def test_wheel_distribution_and_zero():
    assert len(WHEEL) == 37 and set(WHEEL) == set(range(37))
    assert len(RED) == 18
    assert sum(pocket_color(n) == "black" for n in WHEEL) == 18
    assert pocket_color(0) == "green"
    for pick in ("red", "black", "even", "odd"):
        assert settle(pick, 0) == -10
        assert sum(settle(pick, n) > 0 for n in WHEEL) == 18
    for n in WHEEL:
        assert settle(f"number_{n}", n) == 350
        assert sum(settle(f"number_{n}", other) > 0 for other in WHEEL) == 1
    with pytest.raises(ValueError):
        settle("leave", 0)


def test_replay_reveals_only_on_settlement():
    a = list(roulette_beats(random.Random(42), "red"))
    assert a == list(roulette_beats(random.Random(42), "red"))
    assert [b["note"] for b in a[:2]] == ["pick", "spin"]
    assert all(not b["settled"] and "number" not in b and "delta" not in b for b in a[:2])
    assert a[-1]["settled"] and a[-1]["delta"] == settle("red", a[-1]["number"])
    assert list(roulette_beats(random.Random(0), "leave")) == []


@pytest.mark.parametrize("choice", ["number_0", "leave", None, "invalid"])
def test_side_offer_respects_model_and_poker_stacks(choice):
    game = PokerGame(4, profiles=default_profiles(), rng_seed=17,
                     analysis_depth="off", casino_program_enabled=False)
    try:
        game.hand_number = 1
        game.stage = "Showdown"
        before = [p.chips for p in game.players]
        frames = []
        def provider(_model, _persona, phase, context, allowed):
            if phase == "choose_table":
                assert "roulette" in allowed
                return "roulette"
            if phase == "table_vote":
                return "move"
            assert phase == "roulette" and tuple(allowed) == PICKS
            assert context == {"fictional_stake": 10, "wheel": "single_zero"}
            return choice
        played = run_side_table(game, frames.append, lambda _: None, provider)
        assert played == (choice == "number_0")
        if played:
            assert [f["seq"] for f in frames[2:-1]] == [1, 2, 3]
            assert frames[-1] is None and frames[-2]["settled"]
            spin = frames[3]
            assert spin["note"] == "spin" and type(spin["spin_started_ms"]) is int
            assert spin["spin_started_ms"] > 0 and "number" not in spin and "delta" not in spin
            assert all("spin_started_ms" not in b for b in frames[2:-1] if b is not spin)
        else:
            assert [f["game"] if f else None for f in frames] == ["vote", None]
        assert not run_side_table(game, frames.append, lambda _: None, provider)
        assert [p.chips for p in game.players] == before
    finally:
        game.close()


def test_native_roulette_resumes_motion_from_engine_start(tmp_path):
    import os
    from pathlib import Path
    import shutil
    import subprocess

    godot = shutil.which("godot") or shutil.which("godot4")
    if not godot:
        pytest.skip("requires native Godot")
    repo = Path(__file__).resolve().parents[1]
    output = subprocess.run(
        [godot, "--headless", "--path", str(repo / "godot-broadcast"),
         "--script", str(repo / "tests/rainline_roulette_clock.gd")],
        text=True, capture_output=True, timeout=15, check=True,
        env={**os.environ, **dict.fromkeys(("XDG_CACHE_HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME"), str(tmp_path))},
    )
    assert "ROULETTE CLOCK PASS" in output.stdout

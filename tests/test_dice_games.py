import random

import pytest
from dice_games import craps_beats, sic_bo_beats, MAX_CRAPS_ROLLS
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
    ([3,3] + [2,2]*(MAX_CRAPS_ROLLS-1), ["point"]+["continue"]*(MAX_CRAPS_ROLLS-2)+["void"], 0),
])
def test_craps_point_and_bounded_void(values, notes, delta):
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

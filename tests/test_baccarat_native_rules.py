from types import SimpleNamespace

import pytest

from casino_program import _banker_draws, play_baccarat_round
from side_tables import beats_for


PLAYER = SimpleNamespace(name="Atlas", id="atlas")


def deal(ranks, pick="banker", unit=100):
    deck = list(zip(ranks, ("clubs", "diamonds", "hearts", "spades", "spades", "hearts")))
    return play_baccarat_round([PLAYER], {"atlas": 500}, deck=deck, unit=unit,
                               choose=lambda *_: pick, punto_banco=True)


def test_native_baccarat_deals_one_card_per_side_in_turn():
    result = deal([4, 14, 4, 8])
    frames = list(beats_for(result))
    assert [b["note"] for b in frames] == [
        "banker", "left_card", "right_card", "left_card", "right_card", "win",
    ]
    assert [(len(b["left"]), len(b["right"])) for b in frames[:5]] == [
        (0, 0), (1, 0), (1, 1), (2, 1), (2, 2),
    ]
    assert frames[2]["banker_total"] == 1
    assert all("delta" not in b and "winning_side" not in b for b in frames[:-1])
    assert frames[-1]["banker_total"] == 9 and frames[-1]["delta"] == 95
    assert result["participants"][0]["bankroll"] == 595 and result["house_delta"] == -95


@pytest.mark.parametrize("ranks,pick,expected", [
    ([4, 14, 4, 8], "player", -100),
    ([14, 4, 8, 4], "player", 100),
    ([14, 4, 8, 5], "banker", 0),
    ([14, 4, 8, 5], "player", 0),
    ([14, 4, 8, 5], "tie", 800),
    ([4, 14, 4, 8], "tie", -100),
])
def test_native_baccarat_full_paytable(ranks, pick, expected):
    outcome = deal(ranks, pick)
    assert outcome["deltas"] == {"atlas": expected}
    assert outcome["house_delta"] == -expected


def test_banker_commission_is_exact_for_integer_chips():
    assert deal([4, 14, 4, 8], unit=20)["deltas"] == {"atlas": 19}
    with pytest.raises(ValueError):
        deal([4, 14, 4, 8], unit=99)


@pytest.mark.parametrize("total,draw_values", [
    (0, set(range(10))), (1, set(range(10))), (2, set(range(10))),
    (3, set(range(10)) - {8}), (4, {2, 3, 4, 5, 6, 7}),
    (5, {4, 5, 6, 7}), (6, {6, 7}), (7, set()),
])
def test_banker_third_card_chart(total, draw_values):
    assert _banker_draws(total, None, standard_aces=True) == (total <= 5)
    ranks = [10, 14, *range(2, 10)]
    assert {value for value, rank in enumerate(ranks)
            if _banker_draws(total, (rank, "clubs"), standard_aces=True)} == draw_values

from collections import deque

from game import PokerGame
from liars_dice import MAX_BIDS, dice_beats, legal_actions
from side_tables import run_side_table


class DieFixture:
    def __init__(self):
        self.dice = iter([1, 2, 3, 4, 2, 6])

    def randint(self, start, stop):
        assert (start, stop) == (1, 6)
        return next(self.dice)


def test_calls_have_one_winner_and_no_early_rolls():
    for bid, winner in (("bid_2_2", 0), ("bid_3_2", 2), ("bid_2_1", 2)):
        choices = deque([bid, "call"])
        contexts = []
        def choose(seat, context, legal):
            contexts.append((seat, context))
            action = choices.popleft()
            assert action in legal
            return action
        frames = list(dice_beats(DieFixture(), (0, 2), choose))
        assert all("rolls" not in x for x in frames[:-1])
        assert frames[-2]["note"] == "called"
        assert frames[-1]["winner"] == winner and frames[-1]["settled"]
        assert [x[1]["own_dice"] for x in contexts] == [[1, 2, 3], [4, 2, 6]]
        assert all(set(x[1]) == {"own_dice", "total_dice", "bid", "bids_made"} for x in contexts)


def test_raises_strict_and_fall_back_without_disclosing_rolls():
    assert "call" not in legal_actions(None, 0)
    legal = legal_actions((2, 5), 1)
    assert {"call", "bid_2_6", "bid_3_1"} <= set(legal)
    assert not {"bid_2_4", "bid_2_5", "bid_1_6"} & set(legal)
    assert legal_actions((1, 6), MAX_BIDS) == ("call",)
    assert legal_actions((6, 6), 1) == ("call",)
    choices = iter(("bid_2_2", "bid_2_2"))
    frames = list(dice_beats(DieFixture(), (0, 2), lambda *_: next(choices)))
    assert frames[-1]["note"] == "forfeit"
    assert frames[-1]["winner"] == 0 and frames[-1]["source"] == "offline_fallback"
    assert all("rolls" not in x for x in frames)


def test_dice_invite_is_required_and_win_never_changes_holdem_stacks():
    game = PokerGame(4, auto_restore=False, decision_provider=lambda _: "fold", rng_seed=15)
    try:
        game.play_hand()
        chips = [p.chips for p in game.players]
        frames = []
        def decline(_model, _persona, phase, context, _allowed):
            if phase == "table_vote":
                return "move"
            assert context == {}
            return "liars_dice" if phase == "choose_table" else "pass"
        assert not run_side_table(game, frames.append, lambda _: None, decline)
        assert [f["game"] if f else None for f in frames] == ["vote", None]
        frames.clear()
        game.play_hand()
        chips = [p.chips for p in game.players]
        actions = iter(("bid_2_2", "call"))
        def join(_model, _persona, phase, context, _allowed):
            if phase == "table_vote":
                return "move"
            if phase == "dice":
                return next(actions)
            assert context == {}
            return "liars_dice" if phase == "choose_table" else "join"
        assert run_side_table(game, frames.append, lambda _: None, join)
        assert frames[-2]["note"] == "reveal" and frames[-1] is None
        assert frames[2]["seat"] != frames[2]["opponent"]
        assert [p.chips for p in game.players] == chips
        assert not run_side_table(game, frames.append, lambda _: None, join)
    finally:
        game.close()


def test_broadcast_challenge_precedes_and_lingers_less_than_reveal():
    from side_tables import beat_seconds
    challenge = beat_seconds("liars_dice", {"note": "called", "settled": False})
    reveal = beat_seconds("liars_dice", {"note": "reveal", "settled": True})
    assert 2 <= challenge < reveal
    assert reveal >= 4
    assert beat_seconds("slots", {"note": "spin", "settled": False}) == 1.15


def test_dice_model_budget_excludes_broadcast_pauses(monkeypatch):
    import side_tables

    clock = [0.0]
    monkeypatch.setattr(side_tables, "monotonic", lambda: clock[0])
    game = PokerGame(4, auto_restore=False, rng_seed=15)
    try:
        game.hand_number, game.stage = 1, "Showdown"
        actions = iter(["bid_1_1", "bid_1_2", "bid_1_3", "bid_1_4", "bid_1_5", "bid_1_6", "call"])
        frames = []
        def choose(_model, _persona, phase, _context, allowed):
            if phase == "dice":
                clock[0] += 2
                answer = next(actions)
                assert answer in allowed
                return answer
            return {"choose_table": "liars_dice", "table_vote": "move", "dice_invite": "join"}[phase]
        def wait(seconds):
            clock[0] += seconds
        assert run_side_table(game, frames.append, wait, choose)
        assert sum(bool(f) and f.get("note") == "bid" for f in frames) == MAX_BIDS
        assert frames[-2]["note"] == "reveal"
        assert "rolls" in frames[-2]
    finally:
        game.close()


def test_dice_model_budget_still_rejects_late_answer_and_keeps_cups_hidden(monkeypatch):
    import side_tables

    clock = [0.0]
    monkeypatch.setattr(side_tables, "monotonic", lambda: clock[0])
    game = PokerGame(4, auto_restore=False, rng_seed=15)
    try:
        game.hand_number, game.stage = 1, "Showdown"
        actions = iter(["bid_1_1", "bid_1_2", "call"])
        frames = []
        def choose(_model, _persona, phase, _context, _allowed):
            if phase == "dice":
                clock[0] += 6
                return next(actions)
            return {"choose_table": "liars_dice", "table_vote": "move", "dice_invite": "join"}[phase]
        assert run_side_table(game, frames.append, lambda _: None, choose)
        assert frames[-2]["note"] == "forfeit"
        assert frames[-2]["source"] == "offline_fallback"
        assert all("rolls" not in f for f in frames if f)
    finally:
        game.close()

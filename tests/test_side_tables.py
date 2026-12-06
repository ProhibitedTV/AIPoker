from casino_program import play_baccarat_round, play_blackjack_round
from game import PokerGame
from settings import default_profiles
from side_tables import beats_for, run_side_table


def cast():
    return PokerGame(4, profiles=default_profiles(), analysis_depth="off", casino_program_enabled=False)


def test_blackjack_model_can_hit_without_seeing_dealer_hole_card():
    game = cast()
    contexts = []
    answers = iter(["hit", "stand"])

    def choose(_id, context, actions):
        contexts.append(context)
        assert actions == ("hit", "stand")
        return next(answers)

    deck = [(5,"hearts"), (6,"clubs"), (7,"spades"), (10,"hearts"), (9,"clubs")]
    result = play_blackjack_round(game.players[:1], {}, deck=deck, choose=choose)
    beats = list(beats_for(result))
    assert [beat["note"] for beat in beats] == [
        "left_card", "left_card", "right_card", "hit", "left_card", "stand", "right_card", "win",
    ]
    assert contexts[0] == {"cards": [{"rank":5,"suit":"hearts"},{"rank":6,"suit":"clubs"}],
                           "dealer_upcard": {"rank":7,"suit":"spades"}, "total":11}
    assert [len(b["right"]) for b in beats if b["source"] == "model"] == [1,1]
    assert beats[-1]["delta"] == 100 and beats[-1]["settled"]
    game.close()


def test_baccarat_side_precedes_draw_and_offline_agent_does_not_play():
    game = cast()
    def pick(_id, data, actions):
        assert data == {} and actions == ("player", "banker", "tie")
        return "player"

    deck = [(2,"hearts"), (3,"clubs"), (4,"diamonds"), (2,"spades"), (4,"hearts")]
    result = play_baccarat_round(game.players[:1], {}, deck=deck, choose=pick)
    assert result["winning_side"] == "player"
    beats = list(beats_for(result))
    assert beats[0] == {"left":[], "right":[], "note":"player", "source":"model", "settled":False,
                        "pick":"player", "player_total":None, "banker_total":None}
    assert beats[-1]["delta"] == 100
    assert play_baccarat_round(game.players[:1], {}, deck=deck, choose=lambda *_:None) is None
    game.close()


def test_invalid_blackjack_choice_is_an_explicit_stand_fallback():
    game = cast()
    deck = [(5,"hearts"), (6,"clubs"), (7,"spades"), (10,"hearts")]
    result = play_blackjack_round(game.players[:1], {}, deck=deck, choose=lambda *_:"illegal")
    assert any(b["source"]=="offline_fallback" and b["note"]=="stand" for b in beats_for(result))
    game.close()


def test_side_table_never_interrupts_or_changes_poker_chips_and_plays_once():
    game = cast()
    frames = []
    def choose(_model, _persona, phase, data, _options):
        if phase == "table_vote":
            assert data == {"current": "holdem", "proposed": "baccarat"}
            return "move"
        assert data == {}
        return {"choose_table":"baccarat", "baccarat":"banker"}[phase]
    assert not run_side_table(game, frames.append, lambda _:None, choose)
    game.hand_number = 1
    game.stage = "Showdown"
    game.hand_in_progress = True
    assert not run_side_table(game, frames.append, lambda _:None, choose)
    game.hand_in_progress = False
    chips = [p.chips for p in game.players]
    assert run_side_table(game, frames.append, lambda _:None, choose)
    assert frames[0]["game"] == "vote" and frames[0]["move"] == 4
    assert frames[2]["game"] == "baccarat" and frames[2]["seat"] == 0
    assert frames[-1] is None and frames[-2]["settled"]
    assert not run_side_table(game, frames.append, lambda _:None, choose)
    assert [p.chips for p in game.players] == chips
    game.close()


def test_combined_headless_runner_finishes_drink_before_side_game(monkeypatch):
    from types import SimpleNamespace
    from unittest.mock import Mock

    import pytest

    import main
    import side_tables

    events = []
    game = Mock()
    game.players = [SimpleNamespace(is_active=True, folded=False)]
    game.model_lounge_orders = True
    game.tournament_complete = False
    game.play_pre_flop.side_effect = [None, KeyboardInterrupt]
    game.determine_winner.side_effect = lambda: events.append("settle")
    game.run_rail_choice.side_effect = lambda: events.append("order") or True
    settings = SimpleNamespace(continuous_play=True, side_tables_3d=True, table_size=4,
                               stage_delay_ms=0, between_hands_delay_ms=100)
    monkeypatch.setattr(main, "_sleep_ms", lambda ms: events.append(ms))
    monkeypatch.setattr(side_tables, "run_side_table", lambda *_, **__: events.append("side"))
    with pytest.raises(KeyboardInterrupt):
        main.run_headless(game, settings)
    assert events == [0, "settle", "order", 4100, "side", 100]


def test_orbit_reveals_only_stopped_reels_and_settles_once():
    from side_tables import slot_beats

    class FixedReels:
        def __init__(self, reels):
            self.reels = iter(reels)

        def choice(self, symbols):
            reel = next(self.reels)
            assert reel in symbols
            return reel

    for reels, note, delta in (
        (["star", "star", "star"], "win", 60),
        (["star", "diamond", "star"], "push", 0),
        (["star", "diamond", "prism"], "loss", -10),
    ):
        beats = list(slot_beats(FixedReels(reels)))
        assert [b["reels"] for b in beats] == [[], reels[:1], reels[:2], reels]
        assert [b["settled"] for b in beats] == [False, False, False, True]
        assert all("delta" not in b for b in beats[:-1])
        assert (beats[-1]["note"], beats[-1]["delta"]) == (note, delta)


def test_orbit_respects_leave_and_offline_without_a_spin():
    for reply in ("leave", None, "invalid"):
        game = cast()
        game.hand_number = 1
        game.stage = "Showdown"
        frames = []

        def choose(_model, _persona, phase, context, options):
            if phase == "choose_table":
                assert "slots" in options
                return "slots"
            if phase == "table_vote":
                return "move"
            assert context == {"fictional_stake": 10, "spins": 1}
            assert options == ("spin", "leave")
            return reply

        try:
            assert not run_side_table(game, frames.append, lambda _: None, choose)
            assert [f["game"] if f else None for f in frames] == ["vote", None]
        finally:
            game.close()


def test_orbit_spin_does_not_touch_poker_stacks_and_clears_after_result():
    game = cast()
    game.hand_number = 2
    game.stage = "Showdown"
    before = [p.chips for p in game.players]
    frames = []

    def choose(_model, _persona, phase, _context, _options):
        return {"choose_table":"slots", "table_vote":"move", "slots":"spin"}[phase]

    try:
        assert run_side_table(game, frames.append, lambda _: None, choose)
        assert [b["seq"] for b in frames[2:-1]] == [1, 2, 3, 4]
        assert all(b["game"] == "slots" and b["seat"] == 1 for b in frames[2:-1])
        assert frames[-2]["settled"] and frames[-1] is None
        assert not run_side_table(game, frames.append, lambda _: None, choose)
        assert [p.chips for p in game.players] == before
    finally:
        game.close()


def test_blackjack_visible_totals_never_include_the_hole_card():
    game = cast()
    try:
        decisions = iter(("hit", "stand"))
        deck = [(14, "hearts"), (6, "clubs"), (7, "spades"), (10, "hearts"), (9, "clubs")]
        beats = list(beats_for(play_blackjack_round(
            game.players[:1], {}, deck=deck, choose=lambda *_: next(decisions))))
        up = beats[2]
        assert up["player_total"] == {"value": 17, "soft": True}
        assert up["dealer_hole_hidden"] and up["dealer_total"] is None
        assert up["dealer_up_total"] == {"value": 7, "soft": False}
        for beat in beats[2:6]:
            assert beat["right"] == [{"rank": 7, "suit": "spades"}]
            assert beat["dealer_total"] is None and beat["dealer_hole_hidden"]
        assert beats[4]["player_total"] == {"value": 16, "soft": False}
        assert not beats[6]["dealer_hole_hidden"]
        assert beats[6]["right"][1] == {"rank": 10, "suit": "hearts"}
        assert beats[6]["dealer_total"] == {"value": 17, "soft": False}
    finally:
        game.close()


def test_3d_baccarat_draw_and_result_use_only_public_cards_and_count_an_ace():
    game = cast()
    try:
        deck = [(14, "hearts"), (7, "clubs"), (4, "spades"), (3, "clubs"), (2, "hearts")]
        result = play_baccarat_round(game.players[:1], {}, deck=deck, standard_aces=True,
                                     choose=lambda *_: "banker")
        beats = list(beats_for(result))
        assert len(beats) == 6      # an 8 makes this a natural; no third cards
        assert beats[1]["player_total"] == 1 and beats[2]["player_total"] == 8
        assert beats[0]["pick"] == "banker" and not beats[0]["left"]
        assert all("winning_side" not in beat and "delta" not in beat for beat in beats[:-1])
        assert beats[-1]["pick"] == "banker" and beats[-1]["winning_side"] == "player"
        assert beats[-1]["delta"] == -100

        legacy = play_baccarat_round(game.players[:1], {}, deck=deck, choose=lambda *_: "banker")
        assert legacy["player_total"] == 7 and legacy["winning_side"] == "tie"

        third = [(2, "hearts"), (3, "clubs"), (4, "spades"), (2, "clubs"), (14, "diamonds")]
        beats = list(beats_for(play_baccarat_round(
            game.players[:1], {}, deck=third, choose=lambda *_: "tie", standard_aces=True)))
        assert beats[-3]["player_total"] == 5
        assert len(beats[-2]["left"]) == 3 and beats[-2]["player_total"] == 6
        assert beats[-2]["banker_total"] == 6 and "winning_side" not in beats[-2]
        assert beats[-1]["winning_side"] == "tie"
    finally:
        game.close()


def test_orbit_presentation_holds_reel_stops_without_altering_round_rules():
    from side_tables import beat_seconds
    spin = beat_seconds("slots", {"note": "spin", "settled": False})
    stop = beat_seconds("slots", {"note": "reel_stop", "settled": False})
    result = beat_seconds("slots", {"note": "win", "settled": True})
    assert spin == 1.15
    assert stop >= 0.9
    assert result >= 4 * stop


def test_strict_majority_required_even_when_two_models_abstain():
    game = cast()
    try:
        game.hand_number, game.stage = 1, "Showdown"
        frames, picks = [], iter(("move", "move", None, "invalid"))
        def decide(_model, _persona, phase, data, allowed):
            if phase == "choose_table":
                return "slots"
            assert phase == "table_vote" and allowed == ("move", "stay")
            assert data == {"current": "holdem", "proposed": "slots"}
            return next(picks)
        assert not run_side_table(game, frames.append, lambda _: None, decide)
        assert frames == [{"game":"vote", "hand":1, "target":"slots", "move":2,
                           "stay":0, "abstain":2, "eligible":4, "passed":False}, None]
    finally:
        game.close()


def test_three_approvals_move_atlas_only_after_the_model_accepts_a_spin():
    game = cast()
    try:
        game.hand_number, game.stage = 1, "Showdown"
        frames, waits, picks = [], [], iter(("move", "move", "stay", "move"))
        def decide(_model, _persona, phase, _data, _allowed):
            return next(picks) if phase == "table_vote" else ("slots" if phase == "choose_table" else "spin")
        assert run_side_table(game, frames.append, waits.append, decide)
        assert frames[0]["passed"] and frames[0]["move"] == 3
        assert [f["note"] for f in frames[2:-1]][:3] == ["walk_out", "activate", "spin"]
        assert frames[3]["activate_ms"] == 2400 and 2.4 in waits
        assert "reels" not in frames[3] and "delta" not in frames[3]
        assert frames[-3]["settled"] and frames[-2]["note"] == "walk_back"
        assert len([t for t in waits if t == 14.0]) == 2
        assert frames[-1] is None
    finally:
        game.close()


def test_side_game_stops_if_hand_changes_during_model_vote():
    game = cast()
    try:
        game.hand_number, game.stage = 1, "Showdown"
        frames, phases = [], []
        def choose(_model, _persona, phase, _context, _options):
            phases.append(phase)
            if phase == "choose_table":
                return "slots"
            game.stage = "Pre-Flop"
            return "move"
        assert not run_side_table(game, frames.append, lambda _: None, choose)
        assert phases == ["choose_table", "table_vote"]
        assert not frames
    finally:
        game.close()


def test_side_game_stops_when_settled_context_changes_during_choice():
    game = cast()
    try:
        game.hand_number, game.stage = 1, "Showdown"
        frames = []
        def choose(_model, _persona, phase, _context, _options):
            if phase == "choose_table":
                return "slots"
            if phase == "table_vote":
                return "move"
            game.players[0].eliminated = True
            return "spin"
        assert not run_side_table(game, frames.append, lambda _: None, choose)
        assert [f["game"] if f else None for f in frames] == ["vote", None]
    finally:
        game.close()


def test_optional_side_game_failure_clears_feed_and_keeps_poker_running(monkeypatch):
    from types import SimpleNamespace
    from unittest.mock import Mock
    import pytest
    import main
    import side_tables

    game = Mock()
    game.players = [SimpleNamespace(is_active=True, folded=False)]
    game.model_lounge_orders = False
    game.tournament_complete = False
    game.play_pre_flop.side_effect = [None, KeyboardInterrupt]
    settings = SimpleNamespace(continuous_play=True, side_tables_3d=True, table_size=4,
                               stage_delay_ms=0, between_hands_delay_ms=0)
    monkeypatch.setattr(main, "_sleep_ms", lambda _: None)
    def fail(_game, publish, _wait, **_options):
        publish({"game": "slots"})
        raise RuntimeError("fixture")
    monkeypatch.setattr(side_tables, "run_side_table", fail)
    with pytest.raises(KeyboardInterrupt):
        main.run_headless(game, settings)
    assert game.side_table is None
    assert game.play_pre_flop.call_count == 2
    game.recover_from_error.assert_not_called()


def test_late_vote_cannot_create_majority(monkeypatch):
    import side_tables
    game = cast()
    clock = [0.0]
    monkeypatch.setattr(side_tables, "monotonic", lambda: clock[0])
    try:
        game.hand_number, game.stage = 2, "Showdown"
        frames, voters = [], []
        def provider(model, _persona, phase, _context, _options):
            if phase == "choose_table":
                return "slots"
            assert phase == "table_vote"
            voters.append(model)
            if len(voters) == 3:
                clock[0] = 36.0
            return "move"
        assert not run_side_table(game, frames.append, lambda _: None, provider)
        assert len(voters) == 3
        assert frames == [{"game": "vote", "hand": 2, "target": "slots", "move": 2,
                           "stay": 0, "abstain": 2, "eligible": 4, "passed": False}, None]
    finally:
        game.close()


def test_late_side_game_choice_is_rejected(monkeypatch):
    import side_tables
    game = cast()
    clock = [0.0]
    monkeypatch.setattr(side_tables, "monotonic", lambda: clock[0])
    try:
        game.hand_number, game.stage = 2, "Showdown"
        frames = []
        def provider(_model, _persona, phase, _context, _options):
            if phase == "choose_table":
                return "slots"
            if phase == "table_vote":
                return "move"
            clock[0] = 18.0
            return "spin"
        assert not run_side_table(game, frames.append, lambda _: None, provider)
        assert [f["game"] if f else None for f in frames] == ["vote", None]
    finally:
        game.close()


def test_late_dice_invite_does_not_start_round(monkeypatch):
    import side_tables
    game = cast()
    clock = [0.0]
    monkeypatch.setattr(side_tables, "monotonic", lambda: clock[0])
    try:
        game.hand_number, game.stage = 2, "Showdown"
        frames = []
        def provider(_model, _persona, phase, _context, _options):
            if phase == "choose_table":
                return "liars_dice"
            if phase == "table_vote":
                return "move"
            assert phase == "dice_invite"
            clock[0] = 19.0
            return "join"
        assert not run_side_table(game, frames.append, lambda _: None, provider)
        assert [f["game"] if f else None for f in frames] == ["vote", None]
    finally:
        game.close()


def test_vega_blackjack_round_walks_and_returns_without_touching_poker():
    game = cast()
    try:
        game.hand_number, game.stage = 2, "Showdown"
        before = [p.chips for p in game.players]
        frames, waits = [], []
        def decide(_model, _persona, phase, _context, _allowed):
            return {"choose_table": "blackjack", "table_vote": "move", "blackjack": "stand"}[phase]
        assert run_side_table(game, frames.append, waits.append, decide)
        assert frames[2]["note"] == "walk_out" and frames[2]["seat"] == 1
        assert all(f["game"] == "blackjack" and f["blackjack_travel"] for f in frames[2:-1])
        assert frames[-3]["settled"] and frames[-2]["note"] == "walk_back"
        assert waits.count(14.0) == 2 and frames[-1] is None
        assert [p.chips for p in game.players] == before
    finally:
        game.close()


def test_rear_seats_have_independent_measured_travel_and_preserve_poker():
    for seat, table, flag, seconds, choice in (
        (2, "baccarat", "baccarat_travel", 21.0, "player"),
        (3, "roulette", "roulette_travel", 24.0, "red"),
    ):
        game = cast()
        try:
            game.hand_number, game.stage = seat + 1, "Showdown"
            before = [p.chips for p in game.players]
            frames, waits = [], []
            def decide(_model, _persona, phase, _context, _allowed):
                return {"choose_table": table, "table_vote": "move", table: choice}[phase]
            assert run_side_table(game, frames.append, waits.append, decide)
            assert frames[2]["note"] == "walk_out" and frames[2]["seat"] == seat
            assert all(f["game"] == table and f[flag] for f in frames[2:-1])
            assert frames[2]["walk_ms"] == round(seconds*1000)
            assert frames[-3]["settled"] and frames[-2]["note"] == "walk_back"
            assert waits.count(seconds) == 2 and frames[-1] is None
            assert [p.chips for p in game.players] == before
        finally:
            game.close()


def test_atlas_activation_aborts_before_reels_if_context_changes():
    game = cast()
    try:
        game.hand_number, game.stage = 1, "Showdown"
        frames = []
        def decide(_model, _persona, phase, _context, _allowed):
            return {"choose_table":"slots", "table_vote":"move", "slots":"spin"}[phase]
        def wait(seconds):
            if seconds == 2.4:
                game.stage = "Pre-Flop"
        assert not run_side_table(game, frames.append, wait, decide)
        assert [f.get("note") for f in frames if f and f["game"] == "slots"] == ["walk_out", "activate"]
        assert frames[-1] is None
    finally:
        game.close()


def test_blackjack_dealer_natural_reveals_without_an_ai_turn():
    game = cast()
    try:
        for up, hole in ((14, 13), (10, 14)):
            deck = [(5, "hearts"), (6, "clubs"), (up, "spades"), (hole, "clubs")]
            def must_not_act(*_):
                raise AssertionError("Dealer blackjack ends player action")
            beats = list(beats_for(play_blackjack_round(
                game.players[:1], {}, deck=deck, choose=must_not_act)))
            assert [b["note"] for b in beats] == [
                "left_card", "left_card", "right_card", "right_card", "dealer_blackjack"]
            assert beats[2]["dealer_hole_hidden"] and beats[2]["dealer_total"] is None
            assert len(beats[2]["right"]) == 1
            assert beats[3]["right"][-1]["rank"] == hole
            assert beats[-1]["delta"] == -100
    finally:
        game.close()


def test_blackjack_no_extra_dealer_draw_for_natural_or_bust():
    game = cast()
    try:
        natural = [(14, "hearts"), (13, "clubs"), (6, "spades"), (7, "clubs")]
        bust = [(10, "hearts"), (7, "diamonds"), (6, "spades"), (7, "clubs"), (8, "hearts")]
        for deck, outcome, delta in ((natural, "blackjack", 150), (bust, "bust", -100)):
            beats = list(beats_for(play_blackjack_round(
                game.players[:1], {}, deck=deck, choose=lambda *_: "hit")))
            # The deck has no cards left; an unnecessary dealer hit would exhaust it.
            assert len(beats[-1]["right"]) == 2
            assert (beats[-1]["note"], beats[-1]["delta"]) == (outcome, delta)
    finally:
        game.close()


def test_blackjack_stands_on_soft_17_and_matching_naturals_push():
    game = cast()
    try:
        player_18 = [(10, "hearts"), (8, "clubs"), (14, "spades"), (6, "clubs")]
        both_natural = [(10, "hearts"), (14, "clubs"), (14, "spades"), (13, "clubs")]
        for deck, outcome, delta in ((player_18, "win", 100), (both_natural, "push", 0)):
            result = play_blackjack_round(game.players[:1], {}, deck=deck, choose=lambda *_: "stand")
            beats = list(beats_for(result))
            assert len(beats[-1]["right"]) == 2
            assert (beats[-1]["note"], beats[-1]["delta"]) == (outcome, delta)
            if outcome == "push":
                assert "push" in result["outcome"]["headline"]
            else:
                assert beats[-1]["dealer_total"] == {"value": 17, "soft": True}
    finally:
        game.close()


def test_bust_out_seats_neither_propose_nor_vote(monkeypatch):
    import side_tables

    game = cast()
    try:
        game.hand_number, game.stage = 1, "Showdown"
        game.players[0].eliminated = True
        frames, requests = [], []
        # Use the fixture seat as a recognizable model identifier.
        monkeypatch.setattr(side_tables, "_player_model", lambda player: player.seat)
        def decide(seat, _persona, phase, _context, _allowed):
            requests.append((phase, seat))
            return {"choose_table": "slots", "table_vote": "move", "slots": "spin"}[phase]
        assert run_side_table(game, frames.append, lambda _: None, decide)
        assert requests == [("choose_table", 1), ("table_vote", 1),
                            ("table_vote", 2), ("table_vote", 3), ("slots", 1)]
        assert frames[0]["eligible"] == frames[0]["move"] == 3
        assert all(frame["seat"] == 1 for frame in frames[2:-1])
    finally:
        game.close()


def test_offer_rotates_remaining_seats_and_stays_quiet_if_none_remain(monkeypatch):
    import side_tables

    game = cast()
    try:
        game.stage = "Showdown"
        game.players[0].eliminated = game.players[2].eliminated = True
        presenters = []
        monkeypatch.setattr(side_tables, "_player_model", lambda player: player.seat)
        def decline(seat, _persona, phase, _context, _allowed):
            assert phase == "choose_table"
            presenters.append(seat)
            return "poker_break"
        for n in range(1, 5):
            game.hand_number = n
            assert not run_side_table(game, lambda _: None, lambda _: None, decline)
        assert presenters == [1, 3, 1, 3]
        game.players[1].eliminated = game.players[3].eliminated = True
        game.hand_number += 1
        assert not run_side_table(game, lambda _: None, lambda _: None, decline)
        assert presenters == [1, 3, 1, 3]
    finally:
        game.close()

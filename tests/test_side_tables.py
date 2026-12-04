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
    assert beats[0] == {"left":[], "right":[], "note":"player", "source":"model", "settled":False}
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
    assert frames[0]["game"] == "baccarat" and frames[0]["seat"] == 0
    assert frames[-1] is None and frames[-2]["settled"]
    assert not run_side_table(game, frames.append, lambda _:None, choose)
    assert [p.chips for p in game.players] == chips
    game.close()

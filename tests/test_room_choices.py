import pytest

from room_choices import RoomChoice, RoomChoiceWindow


def window():
    return RoomChoiceWindow(11, {"atlas": {"sit_in", "sit_out", "order_drink"},
                                 "nova": {"sit_in", "sit_out"}})


@pytest.mark.parametrize("raw", [
    '{"action":"blackjack"}', '{"action":["sit_out"]}', '[["action","sit_out"]]',
    '{"action":"sit_out","action":"sit_in"}', '{"action":"sit_out","reason":"private"}',
    'not JSON', ' ' * 257, None,
])
def test_invalid_response_does_not_consume_option(raw):
    choices = window()
    assert choices.accept(11, "atlas", raw) is None
    assert choices.accept(11, "atlas", '{"action":"sit_in"}').source == "model"


def test_distinct_choices_are_consumed_once_and_bound_to_window():
    choices = window()
    assert choices.accept(10, "atlas", '{"action":"order_drink"}') is None
    assert choices.accept(11, "nova", '{"action":"order_drink"}') is None
    assert choices.accept(11, "atlas", '{"action":"order_drink"}') == RoomChoice(11, "atlas", "order_drink", "model")
    assert choices.accept(11, "atlas", '{"action":"sit_in"}') is None
    assert choices.accept(11, "nova", '{"action":"sit_in"}') == RoomChoice(11, "nova", "sit_in", "model")


def test_timeout_and_closed_window_cannot_replay():
    choices = window()
    assert choices.fall_back(11, "nova") == RoomChoice(11, "nova", "sit_out", "offline_fallback")
    assert choices.accept(11, "nova", '{"action":"sit_in"}') is None
    choices.close()
    assert choices.accept(11, "atlas", '{"action":"sit_in"}') is None
    assert choices.fall_back(11, "atlas") is None


def test_settled_engine_exports_actual_order_without_card_context():
    from game import PokerGame

    game = PokerGame(model_lounge_orders=True, num_players=4,
                     decision_provider=lambda ctx: {"action": "fold"}, analysis_depth="off")
    calls = []

    def provider(model, persona, options):
        calls.append((model, persona, options))
        assert options == ("order_drink", "pass")
        return '{"action":"order_drink"}'

    assert not game.run_rail_choice(provider)
    game.play_pre_flop()
    assert not game.run_rail_choice(provider)
    game.determine_winner()
    assert game.run_rail_choice(provider)
    assert not game.run_rail_choice(provider)
    assert len(calls) == 1
    snap = game.state_snapshot()["lounge"]
    assert snap["model_orders"]
    assert snap["rail_choice"] == {"hand": 1, "seat": game.players[0].id,
                                   "action": "order_drink", "source": "model"}
    game.play_pre_flop()
    assert game.state_snapshot()["lounge"]["rail_choice"] is None
    game.determine_winner()
    assert not game.run_rail_choice(lambda *_: None)
    assert game.state_snapshot()["lounge"]["rail_choice"]["source"] == "offline_fallback"


def test_room_provider_uses_only_loopback_and_never_thinking(monkeypatch):
    import requests
    from ollama_integration import request_rail_choice

    class Session:
        trust_env = True

        def __enter__(self):
            return self

        def __exit__(self, *_):
            pass

        def post(self, url, *, json, timeout, allow_redirects):
            assert url == "http://127.0.0.1:11434/api/chat"
            assert not self.trust_env and not allow_redirects
            assert timeout == (2, 7)
            assert json["model"] == "example-local"
            assert json["think"] is False
            assert "card" not in json["messages"][1]["content"]
            return self

        status_code = 200

        def json(self):
            return {"message": {"thinking": '{"action":"order_drink"}', "content": ""}}

    monkeypatch.setattr(requests, "Session", Session)
    assert request_rail_choice("example-local", "patient", ("order_drink", "pass")) == ""

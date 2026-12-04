"""Opt-in, locally directed blackjack and baccarat for the 3D spectator feed."""
import json
import random
from time import monotonic

from casino_program import play_baccarat_round, play_blackjack_round


def _single_action(pairs):
    if len(pairs) != 1 or pairs[0][0] != "action":
        raise ValueError("unexpected or duplicate action")
    return dict(pairs)


def request_choice(model, persona, phase, information, allowed):
    """Send only the permitted local context; do not route through a proxy."""
    if not model or model == "auto":
        return None
    import requests
    payload = {
        "model": model, "stream": False, "think": False,
        "format": {"type": "object", "required": ["action"], "additionalProperties": False,
                   "properties": {"action": {"type": "string", "enum": list(allowed)}}},
        "options": {"num_predict": 32, "temperature": 0.5},
        "messages": [
            {"role": "system", "content": (
                "You are a character in a fictional casino show. Consider your persona. "
                "Make one choice using only the allowed options. For baccarat choose a side before the draw. "
                "For blackjack choose hit or stand based on your own cards and the dealer upcard. "
                "Return only JSON with the key action."
            )},
            {"role": "user", "content": json.dumps(
                {"persona": persona[:160], "phase": phase, "information": information, "allowed": allowed}
            )},
        ],
    }
    try:
        with requests.Session() as client:
            client.trust_env = False
            result = client.post("http://127.0.0.1:11434/api/chat", json=payload,
                                 allow_redirects=False, timeout=(2, 7))
            if result.status_code != 200:
                return None
            raw = result.json()["message"]["content"]
            if len(raw) <= 256:
                action = json.loads(raw, object_pairs_hook=_single_action).get("action")
                if isinstance(action, str) and action in allowed:
                    return action
    except (requests.RequestException, ValueError, TypeError, KeyError, AttributeError):
        return None
    return None


def beats_for(result):
    """Produce bounded public snapshots, not the final result ahead of its reveal."""
    cards = {"left": [], "right": []}
    for event in result["events"]:
        if event["type"] == "casino_card":
            lane = "left" if event["role"] in ("participant", "player") else "right"
            cards[lane].append(dict(event["card"]))
            note = lane + "_card"
        elif event["type"] == "casino_decision":
            note = event["decision"]
        else:
            continue
        yield {"note": note, "source": event.get("source", ""), "settled": False,
               **{lane: list(visible) for lane, visible in cards.items()}}
    participant = result["participants"][0]
    yield {"note": participant["outcome"], "source": "rules", "settled": True,
           "delta": participant["delta"],
           **{lane: list(visible) for lane, visible in cards.items()}}


def run_side_table(game, publish, wait, provider=request_choice):
    """Offer one seat per settled Hold'em hand; keep side chips separate."""
    if game.hand_in_progress or game.stage != "Showdown" or game.next_to_act is not None or game.hand_number <= 0:
        return False
    hand = game.hand_number
    if game.side_table_attempted_hand == hand:
        return False
    game.side_table_attempted_hand = hand
    deadline = monotonic() + 18.0
    player = game.players[(hand - 1) % len(game.players)]
    if player.eliminated:
        return False
    model = player.resolved_model
    if not model or model == "auto":
        model = player.profile.model
    game_name = provider(model, player.profile.persona, "choose_table", {},
                         ("poker_break", "blackjack", "baccarat"))
    if game_name not in ("blackjack", "baccarat"):
        return False

    def choose(_player_id, context, actions):
        if monotonic() >= deadline:
            return None
        return provider(model, player.profile.persona, game_name, context, actions)

    rng = random.Random(f"{game.rng_seed}:rainline-side-table:{hand}:{game_name}")
    if game_name == "blackjack":
        result = play_blackjack_round([player], {}, rng=rng, unit=100, choose=choose)
    else:
        result = play_baccarat_round([player], {}, rng=rng, unit=100, choose=choose)
    if not result or game.hand_in_progress or game.hand_number != hand:
        return False
    try:
        for seq, beat in enumerate(beats_for(result), 1):
            publish({"hand": hand, "seq": seq, "game": game_name, "seat": player.seat, **beat})
            wait(3.3 if beat["settled"] else 0.79)
    finally:
        publish(None)
    return True

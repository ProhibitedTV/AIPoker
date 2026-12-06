"""Opt-in, locally directed side games for the 3D spectator feed."""
import json
import random
from time import monotonic, time_ns

from casino_program import baccarat_value, blackjack_value, play_baccarat_round, play_blackjack_round
from liars_dice import dice_beats
from roulette import PICKS as ROULETTE_PICKS, STAKE as ROULETTE_STAKE, roulette_beats
from dice_games import CRAPS_PICKS, SIC_BO_PICKS, STAKE as DICE_STAKE, craps_beats, sic_bo_beats


ORBIT_TRAVEL_SECONDS = 14.0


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
                "Make one choice using only the allowed options. For table_vote, move switches to the proposed table and stay keeps Hold’em. For baccarat choose a side before the draw. "
                "For blackjack choose hit or stand based on your own cards and the dealer upcard. "
                "For dice_invite choose join or pass; for dice, bid_N_F claims N dice of face F "
                "across both cups; call challenges the last bid. Ones are not wild. "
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
            if isinstance(raw, str) and len(raw) <= 256:
                action = json.loads(raw, object_pairs_hook=_single_action).get("action")
                if isinstance(action, str) and action in allowed:
                    return action
    except (requests.RequestException, ValueError, TypeError, KeyError, AttributeError, RecursionError):
        return None
    return None


def _blackjack_public(cards):
    def total(visible):
        if not visible:
            return None
        ranks = [card["rank"] for card in visible]
        value = blackjack_value([(rank, "") for rank in ranks])
        low = sum(1 if rank == 14 else min(rank, 10) for rank in ranks)
        return {"value": value, "soft": value == low + 10}

    left, right = cards["left"], cards["right"]
    return {"player_total": total(left), "dealer_total": total(right) if len(right) >= 2 else None,
            "dealer_up_total": total(right[:1]), "dealer_hole_hidden": len(right) == 1}


def _baccarat_public(cards, pick, standard_aces):
    def total(visible):
        return baccarat_value([(card["rank"], "") for card in visible], standard_aces=standard_aces) if visible else None

    return {"pick": pick, "player_total": total(cards["left"]), "banker_total": total(cards["right"])}


def beats_for(result):
    """Produce bounded public snapshots, not the final result ahead of its reveal."""
    cards = {"left": [], "right": []}
    is_blackjack = result.get("game") == "blackjack"
    is_baccarat = result.get("game") == "baccarat"
    chosen_side = None
    standard_aces = result.get("standard_aces", False)
    for event in result["events"]:
        if event["type"] == "casino_card":
            lane = "left" if event["role"] in ("participant", "player") else "right"
            cards[lane].append(dict(event["card"]))
            note = lane + "_card"
        elif event["type"] == "casino_decision":
            note = event["decision"]
            if is_baccarat:
                chosen_side = note
        else:
            continue
        yield {"note": note, "source": event.get("source", ""), "settled": False,
               **{lane: list(visible) for lane, visible in cards.items()},
               **(_blackjack_public(cards) if is_blackjack else {}),
               **(_baccarat_public(cards, chosen_side, standard_aces) if is_baccarat else {})}
    participant = result["participants"][0]
    yield {"note": participant["outcome"], "source": "rules", "settled": True,
           "delta": participant["delta"],
           **{lane: list(visible) for lane, visible in cards.items()},
           **(_blackjack_public(cards) if is_blackjack else {}),
           **({**_baccarat_public(cards, chosen_side, standard_aces), "winning_side": result["winning_side"]}
              if is_baccarat else {})}


SLOT_SYMBOLS = ("diamond", "circuit", "star", "prism")
SLOT_STAKE = 10


def slot_beats(rng):
    """One independent three-reel spin; reveal the result only as reels stop."""
    reels = [rng.choice(SLOT_SYMBOLS) for _ in range(3)]
    yield {"note": "spin", "source": "model", "reels": [], "settled": False}
    for stopped in (1, 2):
        yield {"note": "reel_stop", "source": "rules", "reels": reels[:stopped], "settled": False}
    # Three matches pay 7x gross, two matches pay 1x, a miss pays nothing.
    matches = len(set(reels))
    delta = {1: 6, 2: 0, 3: -1}[matches] * SLOT_STAKE
    yield {"note": {1: "win", 2: "push", 3: "loss"}[matches], "source": "rules",
           "reels": reels, "settled": True, "delta": delta}


def beat_seconds(game_name, beat):
    if game_name in ("craps", "sic_bo"):
        if "motion" in beat:
            motion = beat["motion"]
            return (len(motion["frames"]) - 1) * motion["step_ms"] / 1000 + 0.55
        return 3.6 if beat["settled"] else (1.25 if beat["note"] == "roll" else 1.0)
    if game_name == "roulette":
        return 4.5 if beat["settled"] else (6.65 if beat["note"] == "spin" else 1.4)
    if game_name == "slots":
        if beat["settled"]:
            return 4.0
        if beat["note"] == "reel_stop":
            return 0.98
    if game_name == "baccarat":
        if beat["settled"]:
            return 4.3
        if beat["note"] in ("player", "banker", "tie"):
            return 1.45
        lane = "left" if beat["note"] == "left_card" else "right"
        if len(beat.get(lane, [])) == 3:
            return 1.6
    if game_name == "blackjack":
        if beat["settled"]:
            return 4.2
        if beat["note"] in ("hit", "stand"):
            return 1.2
        if beat["note"] == "right_card" and len(beat.get("right", [])) == 2:
            return 1.6
    if game_name == "liars_dice":
        if beat["settled"]:
            return 4.6
        return {"called": 2.2, "bid": 1.2}.get(beat["note"], 0.55)
    return 3.3 if beat["settled"] else (1.15 if beat["note"] == "spin" else 0.79)


def _player_model(player):
    model = player.resolved_model
    return player.profile.model if not model or model == "auto" else model


def _table_vote(players, target, provider):
    """An offline/invalid vote abstains but does not lower the quorum."""
    eligible = [player for player in players if not player.eliminated]
    votes = {"move": 0, "stay": 0, "abstain": 0}
    deadline = monotonic() + 36.0
    for player in eligible:
        vote = provider(_player_model(player), player.profile.persona, "table_vote",
                        {"current": "holdem", "proposed": target}, ("move", "stay")) if monotonic() < deadline else None
        if monotonic() >= deadline:
            vote = None
        votes[vote if vote in ("move", "stay") else "abstain"] += 1
    return dict(votes, eligible=len(eligible), passed=votes["move"] * 2 > len(eligible))


def run_side_table(game, publish, wait, provider=request_choice, *, dice_roller=None):
    """Offer one seat per settled Hold'em hand; keep side chips separate."""
    if game.hand_in_progress or game.stage != "Showdown" or game.next_to_act is not None or game.hand_number <= 0:
        return False
    hand = game.hand_number
    if game.side_table_attempted_hand == hand:
        return False
    game.side_table_attempted_hand = hand
    # Rotate the offer among the surviving cast. A busted seat cannot
    # propose a game, but it should not consume the others' intermission.
    eligible = [player for player in game.players if not player.eliminated]
    if not eligible:
        return False
    player = eligible[(hand - 1) % len(eligible)]

    def still_settled():
        return (not game.hand_in_progress and game.hand_number == hand
                and game.stage == "Showdown" and game.next_to_act is None
                and not player.eliminated and any(p is player for p in game.players))

    def guarded_provider(*args, deadline=None):
        if not still_settled() or (deadline is not None and monotonic() >= deadline):
            return None
        reply = provider(*args)
        if not still_settled() or (deadline is not None and monotonic() >= deadline):
            return None
        return reply
    model = _player_model(player)
    opponent = next((p for p in game.players if p.seat != player.seat and not p.eliminated), None)
    tables = ("blackjack", "baccarat", "slots", "roulette", "craps", "sic_bo") + (("liars_dice",) if opponent is not None else ())
    game_name = guarded_provider(model, player.profile.persona, "choose_table", {}, ("poker_break", *tables))
    if game_name not in tables:
        return False

    totals = _table_vote(game.players, game_name, guarded_provider)
    if not still_settled():
        return False
    try:
        publish({"game": "vote", "hand": hand, "target": game_name, **totals})
        wait(1.8)
    finally:
        publish(None)
    if not totals["passed"] or not still_settled():
        return False
    model_seconds = 18.0
    deadline = monotonic() + model_seconds

    def choose(_player_id, context, actions):
        if monotonic() >= deadline:
            return None
        return guarded_provider(model, player.profile.persona, game_name, context, actions, deadline=deadline)

    rng = (random.Random() if game.rng_seed is None
           else random.Random(f"{game.rng_seed}:rainline-side-table:{hand}:{game_name}"))
    seats = None
    if game_name == "liars_dice":
        rival_model = opponent.resolved_model
        if not rival_model or rival_model == "auto":
            rival_model = opponent.profile.model
        def opponent_available():
            return not opponent.eliminated and any(p is opponent for p in game.players)

        def dice_request(model, persona, phase, context, allowed):
            # This generator alternates requests with staged broadcast holds.
            # Charge time only while waiting on a model, not while showing a bid.
            nonlocal model_seconds
            if model_seconds <= 0 or not opponent_available():
                return None
            started = monotonic()
            reply = guarded_provider(model, persona, phase, context, allowed,
                                     deadline=started + model_seconds)
            model_seconds -= monotonic() - started
            return reply if model_seconds > 0 and opponent_available() else None

        if dice_request(rival_model, opponent.profile.persona, "dice_invite", {}, ("join", "pass")) != "join":
            return False
        seats = (player.seat, opponent.seat)

        def choose_dice(seat, context, actions):
            ready_model, persona = ((model, player.profile.persona) if seat == player.seat
                                    else (rival_model, opponent.profile.persona))
            return dice_request(ready_model, persona, "dice", context, actions)

        beats = dice_beats(rng, seats, choose_dice)
    elif game_name == "slots":
        if choose(player.seat, {"fictional_stake": SLOT_STAKE, "spins": 1}, ("spin", "leave")) != "spin":
            return False
        beats = slot_beats(rng)
    elif game_name in ("craps", "sic_bo"):
        allowed = CRAPS_PICKS if game_name == "craps" else SIC_BO_PICKS
        pick = choose(player.seat, {"fictional_stake": DICE_STAKE}, allowed)
        if pick not in allowed or pick == "leave":
            return False
        beats = (craps_beats if game_name == "craps" else sic_bo_beats)(rng, pick, roller=dice_roller)
    elif game_name == "roulette":
        pick = choose(player.seat, {"fictional_stake": ROULETTE_STAKE, "wheel": "single_zero"}, ROULETTE_PICKS)
        if pick not in ROULETTE_PICKS or pick == "leave":
            return False
        beats = roulette_beats(rng, pick)
    elif game_name == "blackjack":
        beats = beats_for(play_blackjack_round([player], {}, rng=rng, unit=100, choose=choose))
    else:
        result = play_baccarat_round([player], {}, rng=rng, unit=100, choose=choose, punto_banco=True)
        if not result:
            return False
        beats = beats_for(result)
    if not still_settled():
        return False
    # Only measured seat/destination pairs use physical travel.
    trip = {("slots", 0): ("orbit_travel", 14.0),
            ("blackjack", 1): ("blackjack_travel", 14.0),
            ("baccarat", 2): ("baccarat_travel", 21.0),
            ("roulette", 3): ("roulette_travel", 24.0)}.get((game_name, player.seat)) if len(game.players) == 4 else None
    travel = trip is not None
    travel_flag, travel_seconds = trip if travel else (None, 0.0)

    def walk(note):
        publish({"hand": hand, "game": game_name, "seat": player.seat, "note": note,
                 travel_flag: True, "walk_started_ms": time_ns() // 1_000_000,
                 "walk_ms": round(travel_seconds * 1000)})
        wait(travel_seconds)

    try:
        if travel:
            walk("walk_out")
            if not still_settled():
                return False
            if game_name == "slots":
                # Present the accepted action before revealing any reel motion.
                publish({"hand": hand, "game": game_name, "seat": player.seat,
                         "note": "activate", "orbit_travel": True,
                         "activate_started_ms": time_ns() // 1_000_000, "activate_ms": 2400})
                wait(2.4)
        for seq, beat in enumerate(beats, 1):
            if not still_settled():
                return False
            frame = {"hand": hand, "seq": seq, "game": game_name, "seat": player.seat, **beat}
            if "motion" in beat:
                frame["roll_started_ms"] = time_ns() // 1_000_000
            if game_name == "roulette" and beat["note"] == "spin":
                frame["spin_started_ms"] = time_ns() // 1_000_000
            if seats is not None:
                frame["opponent"] = seats[1]
            if travel:
                frame[travel_flag] = True
            publish(frame)
            wait(beat_seconds(game_name, beat))
        if not still_settled():
            return False
        if travel:
            walk("walk_back")
            if not still_settled():
                return False
    finally:
        publish(None)
    return True

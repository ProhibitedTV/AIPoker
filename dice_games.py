"""Rules for the pass-line and four Sic Bo outside bets."""
import subprocess

STAKE = 10
CRAPS_POINTS = (4, 5, 6, 8, 9, 10)
CRAPS_PICKS = ("pass_line", "leave")
SIC_BO_PICKS = ("small", "big", "odd", "even", "leave")
MAX_INVALID_THROWS = 3


def roll(rng, count):
    return [rng.randint(1, 6) for _ in range(count)]


def _throw(rng, game, base, roller):
    if roller is None:
        # A rules-only backend for pure tests and nonvisual rehearsals.
        yield {**base, "note": "roll", "settled": False}
        return roll(rng, 2 if game == "craps" else 3), None
    for attempt in range(1, MAX_INVALID_THROWS + 1):
        try:
            result = roller(game, rng.getrandbits(62))
        except (OSError, RuntimeError, ValueError, subprocess.SubprocessError):
            # A broken physics process is not a roll. Retry without changing
            # the point or fabricating either poses or dice.
            yield {**base, "note": "no_roll", "settled": False, "attempt": attempt}
            continue
        frames = result["frames"]
        step = result["step_ms"]
        motion = {"frames": frames, "step_ms": step}
        yield {**base, "note": "roll", "settled": False, "attempt": attempt, "motion": motion}
        if result["status"] == "settled":
            return result["faces"], frames[-1]
        yield {**base, "note": "no_roll", "settled": False, "resting_poses": frames[-1]}
    return None, None


def craps_beats(rng, pick, roller=None):
    """Set a point, then play it to its repeat or a seven-out."""
    if pick != "pass_line":
        return
    point = None
    yield {"note": "pick", "pick": pick, "point": point, "settled": False, "source": "model"}
    index = 1
    while True:
        base = {"pick": pick, "point": point, "roll_index": index, "source": "rules"}
        dice, poses = yield from _throw(rng, "craps", base, roller)
        if dice is None:
            yield {**base, "note": "aborted", "settled": True, "delta": 0}
            return
        total = sum(dice)
        note = "continue"
        if point is None:
            if total in (7, 11):
                note = "win"
            elif total in (2, 3, 12):
                note = "loss"
            elif total in CRAPS_POINTS:
                point, note = total, "point"
        elif total == point:
            note = "win"
        elif total == 7:
            note = "loss"
        settled = note in ("win", "loss")
        beat = {**base, "note": note, "point": point, "dice": dice, "total": total, "settled": settled}
        if poses is not None:
            beat["resting_poses"] = poses
        if settled:
            beat["delta"] = STAKE if note == "win" else -STAKE
        yield beat
        if settled:
            return
        index += 1


def sic_bo_beats(rng, pick, roller=None):
    """Three dice; big/small and odd/even lose on any triple."""
    if pick not in SIC_BO_PICKS or pick == "leave":
        return
    yield {"note": "pick", "pick": pick, "settled": False, "source": "model"}
    base = {"pick": pick, "roll_index": 1, "source": "rules"}
    dice, poses = yield from _throw(rng, "sic_bo", base, roller)
    if dice is None:
        yield {**base, "note": "aborted", "settled": True, "delta": 0}
        return
    total = sum(dice)
    triple = len(set(dice)) == 1
    wins = not triple and ((pick == "small" and 4 <= total <= 10)
                           or (pick == "big" and 11 <= total <= 17)
                           or pick == ("even" if total % 2 == 0 else "odd"))
    beat = {**base, "note": "win" if wins else "loss", "dice": dice, "total": total,
            "triple": triple, "settled": True, "delta": STAKE if wins else -STAKE}
    if poses is not None:
        beat["resting_poses"] = poses
    yield beat

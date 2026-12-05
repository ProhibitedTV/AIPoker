"""Bounded, engine-owned dice rounds for the fictional Rainline casino."""
STAKE = 10
MAX_CRAPS_ROLLS = 8
CRAPS_PICKS = ("pass_line", "leave")
SIC_BO_PICKS = ("small", "big", "odd", "even", "leave")


def roll(rng, count):
    return [rng.randint(1, 6) for _ in range(count)]


def craps_beats(rng, pick):
    """One pass-line decision. An unresolved cap voids, never invents a winner."""
    if pick != "pass_line":
        return
    point = None
    yield {"note": "pick", "pick": pick, "point": point, "settled": False, "source": "model"}
    for index in range(1, MAX_CRAPS_ROLLS + 1):
        yield {"note": "roll", "pick": pick, "point": point, "roll_index": index,
               "settled": False, "source": "rules"}
        dice = roll(rng, 2)
        total = sum(dice)
        note = "continue"
        if point is None:
            if total in (7, 11):
                note = "win"
            elif total in (2, 3, 12):
                note = "loss"
            else:
                point, note = total, "point"
        elif total == point:
            note = "win"
        elif total == 7:
            note = "loss"
        if index == MAX_CRAPS_ROLLS and note not in ("win", "loss"):
            note = "void"
        settled = note in ("win", "loss", "void")
        beat = {"note": note, "pick": pick, "point": point, "roll_index": index,
                "dice": dice, "total": total, "settled": settled, "source": "rules"}
        if settled:
            beat["delta"] = {"win": STAKE, "loss": -STAKE, "void": 0}[note]
        yield beat
        if settled:
            return


def sic_bo_beats(rng, pick):
    """Three dice; big/small and odd/even lose on any triple."""
    if pick not in SIC_BO_PICKS or pick == "leave":
        return
    yield {"note": "pick", "pick": pick, "settled": False, "source": "model"}
    yield {"note": "roll", "pick": pick, "roll_index": 1, "settled": False, "source": "rules"}
    dice = roll(rng, 3)
    total = sum(dice)
    triple = len(set(dice)) == 1
    wins = not triple and pick in ("small" if total <= 10 else "big",
                                    "even" if total % 2 == 0 else "odd")
    yield {"note": "win" if wins else "loss", "pick": pick, "roll_index": 1,
           "dice": dice, "total": total, "triple": triple, "settled": True,
           "delta": STAKE if wins else -STAKE, "source": "rules"}

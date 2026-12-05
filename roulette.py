"""Single-zero roulette for a fictional AI-only side game.

The RNG selects a pocket, never the presentation physics. No persistent bankroll
or external wager, and no result in public frames before the settlement beat.
"""
WHEEL = (0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26)
RED = frozenset((1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36))
PICKS = ("red", "black", "even", "odd", *(f"number_{n}" for n in range(37)), "leave")
STAKE = 10


def pocket_color(number):
    if type(number) is not int or number not in WHEEL:
        raise ValueError("invalid pocket")
    return "green" if number == 0 else "red" if number in RED else "black"


def settle(pick, number):
    color = pocket_color(number)
    if pick not in PICKS or pick == "leave":
        raise ValueError("invalid pick")
    if pick.startswith("number_"):
        return 35 * STAKE if pick == f"number_{number}" else -STAKE
    win = (number != 0 and (pick == color or
                           pick == ("even" if number % 2 == 0 else "odd")))
    return STAKE if win else -STAKE


def roulette_beats(rng, pick):
    if pick not in PICKS or pick == "leave":
        return
    yield {"note": "pick", "pick": pick, "source": "model", "settled": False}
    yield {"note": "spin", "pick": pick, "source": "rules", "settled": False}
    number = rng.choice(WHEEL)
    delta = settle(pick, number)
    yield {"note": "win" if delta > 0 else "loss", "pick": pick,
           "number": number, "color": pocket_color(number), "delta": delta,
           "source": "rules", "settled": True}

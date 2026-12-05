"""A bounded two-seat, six-die round. Ones are not wild."""

DICE_PER_SEAT = 3
MAX_BIDS = 6


def legal_actions(bid, count):
    """Order bids by quantity first and face second; a call needs a bid."""
    if count >= MAX_BIDS:
        return ("call",)
    bids = tuple(
        f"bid_{quantity}_{face}"
        for quantity in range(1, DICE_PER_SEAT * 2 + 1)
        for face in range(1, 7)
        if bid is None or (quantity, face) > bid
    )
    return (("call",) + bids) if bid is not None else bids


def dice_beats(rng, seats, choose):
    """Yield public beats. Private rolls go only to the seat that owns them."""
    rolls = [tuple(rng.randint(1, 6) for _ in range(DICE_PER_SEAT)) for _ in seats]
    bid = None
    bidder = None
    turn = 0
    count = 0
    while True:
        options = legal_actions(bid, count)
        yield {"note": "turn", "actor": seats[turn], "bid": bid,
               "bidder": bidder, "settled": False}
        choice = choose(seats[turn], {"own_dice": list(rolls[turn]), "total_dice": 6,
                                    "bid": bid, "bids_made": count}, options)
        if choice not in options:
            yield {"note": "pass" if bid is None else "forfeit", "actor": seats[turn],
                   "bid": bid, "bidder": bidder, "winner": seats[1 - turn] if bid else None,
                   "source": "offline_fallback", "settled": True}
            return
        if choice == "call":
            quantity, face = bid
            found = sum(roll.count(face) for roll in rolls)
            yield {"note": "called", "actor": seats[turn], "bid": bid,
                   "bidder": bidder, "source": "model", "settled": False}
            yield {"note": "reveal", "actor": seats[turn], "bid": bid, "bidder": bidder,
                   "found": found, "winner": bidder if found >= quantity else seats[turn],
                   "rolls": [list(roll) for roll in rolls], "source": "rules", "settled": True}
            return
        _, quantity, face = choice.split("_")
        bid = int(quantity), int(face)
        bidder = seats[turn]
        count += 1
        yield {"note": "bid", "actor": bidder, "bid": bid, "bidder": bidder,
               "source": "model", "settled": False}
        turn = 1 - turn

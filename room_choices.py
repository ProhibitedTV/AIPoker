"""Engine-owned validation for optional simulated between-hand decisions."""
from dataclasses import dataclass
import json


@dataclass(frozen=True)
class RoomChoice:
    hand: int
    seat: str
    action: str
    source: str


class RoomChoiceWindow:
    """Bind validated replies to one hand and consume each seat's choice once."""

    def __init__(self, hand, options_by_seat):
        self.hand = hand
        self._remaining = {seat: frozenset(options) for seat, options in options_by_seat.items()}
        self._closed = False

    def accept(self, hand, seat, raw):
        options = self._options(hand, seat)
        if not options or not isinstance(raw, str) or len(raw) > 256:
            return None
        try:
            pairs = json.loads(raw, object_pairs_hook=list)
        except (ValueError, RecursionError):
            return None
        if not isinstance(pairs, list) or len(pairs) != 1:
            return None
        entry = pairs[0]
        if not isinstance(entry, tuple) or len(entry) != 2:
            return None
        key, action = entry
        if key != "action" or not isinstance(action, str) or action not in options:
            return None
        return self._finish(seat, action, "model")

    def fall_back(self, hand, seat, action="sit_out"):
        """Explicit idle after the caller's local inference deadline."""
        if action not in self._options(hand, seat):
            return None
        return self._finish(seat, action, "offline_fallback")

    def close(self):
        self._closed = True
        self._remaining.clear()

    def _options(self, hand, seat):
        if self._closed or hand != self.hand:
            return frozenset()
        return self._remaining.get(seat, frozenset())

    def _finish(self, seat, action, source):
        del self._remaining[seat]
        return RoomChoice(self.hand, seat, action, source)

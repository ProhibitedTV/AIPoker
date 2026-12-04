extends RefCounted
## A local, scripted caption fallback. No models, audio or private cards.

const ROLES := ["YARD VETERAN", "SIGNAL ANALYST", "BLACKWALL POET", "RELAY OPERATOR"]
const LINES := [
	["I've worked longer nights.", "Let the table breathe.", "No rush. The rain can wait.", "Seen worse odds than this weather."],
	["Give me one clean signal.", "Noise is not a pattern.", "One variable at a time.", "The room is louder than the table."],
	["Even the rain has a tell.", "This city dreams in static.", "Let the silence play.", "The skyline looks hungry tonight."],
	["Rainline, signal clear.", "Packet received. Stand by.", "No dropouts on my watch.", "Still on this frequency."],
]
const DWELL_MS := 520
const DISPLAY_MS := 3000
const GAP_MS := 7200
var observed_seat := -1
var observed_since := 0
var hand := ""
var street := ""
var spoken_at := -GAP_MS
var last_spoken_seat := -1
var speaker := -1
var line := ""
var cursors := [0,0,0,0]

func step(now: int, fresh_round: bool, round_hand: String, phase: String, seat: int) -> void:
	if not fresh_round or round_hand.is_empty() or round_hand == "0":
		_clear()
		hand = ""
		street = ""
		observed_seat = -1
		return
	if round_hand != hand or phase != street:
		_clear()
		hand = round_hand
		street = phase
		observed_seat = -1
	if speaker >= 0 and now - spoken_at >= DISPLAY_MS:
		_clear()
	if seat != observed_seat:
		observed_seat = seat
		observed_since = now
	if seat < 0 or seat >= LINES.size() or seat == last_spoken_seat:
		return
	if now - observed_since < DWELL_MS or now - spoken_at < GAP_MS:
		return
	var bank: Array = LINES[seat]
	line = bank[cursors[seat] % bank.size()]
	cursors[seat] += 1
	spoken_at = now
	speaker = seat
	last_spoken_seat = seat

func _clear() -> void:
	speaker = -1
	line = ""

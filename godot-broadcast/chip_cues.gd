extends RefCounted
## Presentation-only. First snapshot, reconnects and hand changes are baselines,
## not reasons to replay wagers that are already in the rolling history.
const WAGERS := ["call", "bet", "raise", "all_in", "small_blind", "big_blind"]
var session := ""
var last_hand := -1
var last_sequence := -1
var previous: Array[String] = []
var wager_amount := 0
var wager_verb := ""
var action_seat := -1
var action_verb := ""
var action_total := -1

func reset() -> void:
	session = ""
	last_hand = -1
	last_sequence = -1
	previous.clear()
	wager_amount = 0
	wager_verb = ""
	action_seat = -1
	action_verb = ""
	action_total = -1

func observe(snapshot: Dictionary) -> int:
	wager_amount = 0
	wager_verb = ""
	action_seat = -1
	action_verb = ""
	action_total = -1
	var hand := _whole(snapshot.get("hand_number"))
	var sequence := _whole(snapshot.get("event_sequence"))
	var epoch := str(snapshot.get("spectator_session", ""))
	var history: Variant = snapshot.get("action_history")
	if hand < 1 or sequence < 0 or not history is Array:
		reset()
		return -1
	var keys: Array[String] = []
	var last_valid := -1
	var last_amount := 0
	var last_verb := ""
	var last_target := -1
	var last_seat := -1
	for entry in history.slice(maxi(0,history.size()-20)):
		if not entry is Dictionary:
			last_valid = -1
			last_seat = -1
			keys.append("")
			continue
		var seat := _whole(entry.get("seat"))
		var amount := _whole(entry.get("amount"))
		var verb := str(entry.get("action", ""))
		last_target = _whole(entry.get("target"))
		keys.append("%d:%s:%d:%d" % [seat,verb,amount,last_target])
		last_seat = seat
		last_amount = amount
		last_verb = verb
		last_valid = seat if seat >= 0 and seat < 4 and amount > 0 and verb in WAGERS else -1
	var result := -1
	if epoch == session and hand == last_hand and sequence > last_sequence and keys != previous:
		# First action after a fresh hand may be the first entry. Otherwise
		# require overlap so reconnects and gaps never replay a burst.
		var advanced := previous.is_empty() and keys.size() == 1
		for count in range(mini(previous.size(),keys.size()-1),0,-1):
			if previous.slice(previous.size()-count) == keys.slice(0,count):
				advanced = true
				break
		if advanced:
			result = last_valid
			if last_seat >= 0 and last_seat < 4 and (last_valid >= 0 or last_verb in ["check", "fold"]):
				action_seat = last_seat
				action_verb = last_verb
				action_total = last_target if last_verb in ["raise", "all_in"] and last_target > 0 else last_amount
	if result >= 0:
		wager_amount = last_amount
		wager_verb = last_verb
	session = epoch
	last_hand = hand
	last_sequence = sequence
	previous = keys
	return result

func _whole(raw: Variant) -> int:
	if not (raw is int or raw is float) or not is_finite(float(raw)):
		return -1
	if raw < 0 or raw > 9007199254740991 or float(raw) != floor(float(raw)):
		return -1
	return int(raw)

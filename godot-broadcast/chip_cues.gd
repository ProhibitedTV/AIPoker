extends RefCounted
## Presentation-only. First snapshot, reconnects and hand changes are baselines,
## not reasons to replay wagers that are already in the rolling history.
const WAGERS := ["call", "bet", "raise", "all_in"]
var session := ""
var last_hand := -1
var last_sequence := -1
var previous: Array[String] = []
var wager_amount := 0
var wager_verb := ""

func reset() -> void:
	session = ""
	last_hand = -1
	last_sequence = -1
	previous.clear()
	wager_amount = 0
	wager_verb = ""

func observe(snapshot: Dictionary) -> int:
	wager_amount = 0
	wager_verb = ""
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
	for entry in history.slice(maxi(0,history.size()-20)):
		if not entry is Dictionary:
			last_valid = -1
			keys.append("")
			continue
		var seat := _whole(entry.get("seat"))
		var amount := _whole(entry.get("amount"))
		var verb := str(entry.get("action", ""))
		keys.append("%d:%s:%d:%d" % [seat,verb,amount,_whole(entry.get("target"))])
		last_amount = amount
		last_verb = verb
		last_valid = seat if seat >= 0 and seat < 4 and amount > 0 and verb in WAGERS else -1
	var result := -1
	if epoch == session and hand == last_hand and sequence > last_sequence and not previous.is_empty() and keys != previous:
		# Require overlap with the previous suffix so gaps/reconnects never replay a burst.
		for count in range(mini(previous.size(),keys.size()-1),0,-1):
			if previous.slice(previous.size()-count) == keys.slice(0,count):
				result = last_valid
				break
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

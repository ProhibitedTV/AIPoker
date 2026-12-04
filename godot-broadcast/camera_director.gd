extends RefCounted
## Camera decisions are display-only, independent of the game rules.

const DWELL := 2400
const AFTER_WAGER_WIDE := 1250
const LIVE_STAGES := ["pre-flop", "flop", "turn", "river"]
var shot := "wide"
var last_cut := -DWELL
var last_hand := -1
var wager_barrier_ms := -1

func choose(state: Dictionary, now: int, fresh: bool = true) -> String:
	var hand := int(state.get("hand_number", 0))
	var stage := str(state.get("stage", "")).to_lower()
	var players: Variant = state.get("players")
	if not fresh or hand < 1 or not players is Array or players.size() != 4:
		last_hand = -1
		return cut("wide", now)
	if hand != last_hand:
		last_hand = hand
		last_cut = now
		return cut("wide", now)
	var desired := "wide"
	if stage == "showdown":
		desired = "showdown"
	elif stage in LIVE_STAGES:
		var actor: Variant = state.get("next_to_act")
		var seat := int(actor) if actor is int or actor is float else -1
		if seat >= 0 and seat < 4 and actor == seat and players[seat] is Dictionary:
			var player: Dictionary = players[seat]
			var cards: Variant = player.get("hole_cards")
			if not player.get("folded", false) and not player.get("eliminated", false) and cards is Array and cards.size() == 2:
				desired = "pocket%d" % seat
		elif stage != "pre-flop":
			var community: Variant = state.get("community_cards")
			if community is Array and community.size() >= 3:
				desired = "board"
	# Never hold a card-revealing shot when its actor or phase has changed.
	# Return to wide during the existing cooldown, rather than showing the wrong seat.
	if (shot.begins_with("pocket") or shot == "showdown") and shot != desired and now - last_cut < DWELL:
		shot = "wide"
		return shot
	if now - last_cut < DWELL:
		return shot
	return cut(desired, now)

func can_start_wager(now: int, reserved_ms: int) -> bool:
	if now < wager_barrier_ms:
		return false
	wager_barrier_ms = now + reserved_ms + AFTER_WAGER_WIDE
	return true

func after_wager(now: int) -> String:
	shot = "wide"
	wager_barrier_ms = maxi(wager_barrier_ms, now + AFTER_WAGER_WIDE)
	last_cut = now - DWELL + AFTER_WAGER_WIDE
	return shot

func cut(next: String, now: int) -> String:
	if next != shot:
		shot = next
		last_cut = now
	return shot

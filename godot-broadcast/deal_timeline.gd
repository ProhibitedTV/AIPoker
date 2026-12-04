extends RefCounted
## Visual choreography only. The feed remains the source of all cards and timing.

const POCKET_STEP := 67
const POCKET_FLIGHT := 360
const BOARD_STEP := 120
const BOARD_FLIGHT := 440
const BOARD_COUNTS := {"flop": 3, "turn": 4, "river": 5}
const TABLE_ORDER := [0, 1, 3, 2]
var pocket_at := -1
var board_at := -1
var first_board := 0
var board_count := 0
var pocket_order: Array[int] = []
var _session: Variant
var _hand: Variant
var _board_keys: Array[String] = []
var _known := false
var _resync := false
var _pocket_pending := false

func clear() -> void:
	pocket_at = -1
	board_at = -1
	pocket_order.clear()
	_pocket_pending = false
	_resync = _known
	_board_keys.clear()

func observe(snapshot: Dictionary, now: int) -> void:
	var players: Array = snapshot.get("players", [])
	var community: Array = snapshot.get("community_cards", [])
	var phase := str(snapshot.get("stage","")).to_lower()
	var keys: Array[String] = []
	for value in community.slice(0, 5):
		keys.append(str(value.get("rank")) + ":" + str(value.get("suit")) if value is Dictionary else "")
	var new_session: bool = _resync or not _known or snapshot.get("spectator_session") != _session
	var new_hand: bool = snapshot.get("hand_number") != _hand
	if new_session or new_hand:
		pocket_at = -1
		board_at = -1
		pocket_order.clear()
		# A mid-hand connection snaps to the current state, never replays it.
		_pocket_pending = not _resync and phase == "pre-flop" and keys.is_empty()
	elif phase != "pre-flop":
		pocket_at = -1
		_pocket_pending = false
		if phase not in BOARD_COUNTS:
			board_at = -1
		elif keys != _board_keys:
			board_at = -1
			var expected_prior := 0 if phase == "flop" else int(BOARD_COUNTS[phase]) - 1
			if keys.size() == BOARD_COUNTS[phase] and _board_keys.size() == expected_prior and keys.slice(0, expected_prior) == _board_keys and not keys.has(""):
				first_board = expected_prior
				board_count = keys.size() - expected_prior
				board_at = now
	if _pocket_pending and players.size() == 4:
		var ready_seats: Array[int] = []
		var waiting := false
		for seat in TABLE_ORDER:
			var player: Variant = players[seat]
			if player is Dictionary and not player.get("folded", false) and not player.get("eliminated", false):
				var cards: Variant = player.get("hole_cards")
				if cards is Array and cards.size() == 2:
					ready_seats.append(seat)
				else:
					waiting = true
		# A presentation delay can publish several partial deals before all
		# hands are ready. Do not let those early snapshots consume the cue.
		if not waiting or snapshot.get("next_to_act") != null:
			_pocket_pending = false
			pocket_order = ready_seats
			if not pocket_order.is_empty():
				pocket_at = now
	_session = snapshot.get("spectator_session")
	_hand = snapshot.get("hand_number")
	_board_keys = keys
	_known = true
	_resync = false

func pocket_progress(seat: int, card: int, now: int) -> float:
	if _pocket_pending:
		return -1.0
	var ordinal := pocket_order.find(seat)
	if pocket_at < 0 or ordinal < 0:
		return 1.0
	var slot := ordinal + card * pocket_order.size()
	return minf(1.0, float(now - pocket_at - slot * POCKET_STEP) / POCKET_FLIGHT)

func board_progress(card: int, now: int) -> float:
	if board_at < 0 or card < first_board or card >= first_board + board_count:
		return 1.0
	return minf(1.0, float(now - board_at - (card - first_board) * BOARD_STEP) / BOARD_FLIGHT)

func board_active(now: int) -> bool:
	return board_at >= 0 and board_progress(first_board + board_count - 1, now) < 1.0

func motion(now: int) -> float:
	var elapsed := 0
	var step := POCKET_STEP
	if board_active(now):
		elapsed = now - board_at
		step = BOARD_STEP
	elif pocket_at >= 0 and not pocket_order.is_empty() and now < pocket_at + (pocket_order.size() * 2 - 1) * POCKET_STEP + POCKET_FLIGHT:
		elapsed = now - pocket_at
	else:
		return 0.0
	return sin(clampf(float(elapsed % step) / step, 0.0, 1.0) * PI) * 0.75 + 0.25

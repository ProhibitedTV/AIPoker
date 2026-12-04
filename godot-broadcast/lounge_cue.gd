extends RefCounted
## Observe the existing lounge simulation. No card data or writes to the engine.

const MAX_MS := 3600
const FAMILIES := {
	"focus":["Chrome Old Fashioned","#74f7ff"], "pressure":["Redline Highball","#ff4f87"],
	"balance":["Blue Shift Spritz","#62ffb7"], "deception":["Violet Smoke Martini","#c35cff"],
	"position":["Green Circuit Mojito","#52f6a8"], "counter":["Black Ice Negroni","#d2a4ff"],
	"adaptive":["Neon Null Tonic","#a0edff"],
}
var session := ""
var hand := -1
var service := -1
var pending := false
var served_at := -1
var seat := -1
var drink := ""
var tint := Color.WHITE
var stats := ""

func reset() -> void:
	session = ""
	hand = -1
	service = -1
	pending = false
	served_at = -1
	seat = -1

func observe(snapshot: Dictionary, now: int) -> void:
	var lounge: Variant = snapshot.get("lounge")
	var next_hand := _integer(snapshot.get("hand_number"), 0, 1_000_000_000)
	var epoch: Variant = snapshot.get("spectator_session", "")
	if not (lounge is Dictionary and lounge.get("enabled") == true and lounge.get("schema_version") == 1 and epoch is String and next_hand >= 0):
		reset()
		return
	var next_service := _integer(lounge.get("service_round"), 1, 1_000_000)
	if next_service < 1 or _integer(lounge.get("hand"), 0, 1_000_000_000) != next_hand:
		return
	if hand < 0 or session != epoch or next_hand < hand:
		reset()
		session = epoch
		hand = next_hand
		service = next_service
		return
	if next_hand != hand:
		pending = next_service != service
		served_at = -1
		seat = -1
		hand = next_hand
		service = next_service
	if str(snapshot.get("stage", "")).to_lower() != "showdown" or snapshot.get("next_to_act") != null:
		served_at = -1
		return
	if not pending:
		return
	var players: Variant = snapshot.get("players")
	var effects: Variant = lounge.get("players")
	if not (players is Array and players.size() == 4 and effects is Dictionary):
		return
	var top := -1
	for i in range(4):
		var player: Variant = players[i]
		if not player is Dictionary or player.get("eliminated",false) or not player.get("id") is String:
			continue
		var effect: Variant = effects.get(player["id"])
		if not effect is Dictionary or effect.get("enabled") != true:
			continue
		var family: Variant = effect.get("family")
		var charge := _integer(effect.get("charge"), 0, 100)
		var risk := _integer(effect.get("risk_delta"), -100, 100)
		var bluff := _integer(effect.get("bluff_delta"), -100, 100)
		var focus := _integer(effect.get("focus_delta"), -100, 100)
		if not family is String or not FAMILIES.has(family) or charge <= top or mini(risk, mini(focus, bluff)) <= -101:
			continue
		top = charge
		seat = i
		drink = FAMILIES[family][0]
		tint = Color(FAMILIES[family][1])
		stats = "LOAD %d%%    RISK %+d    BLUFF %+d    FOCUS %+d" % [charge, risk, bluff, focus]
	if seat >= 0:
		pending = false
		served_at = now

func visible(now: int) -> bool:
	return served_at >= 0 and now - served_at < MAX_MS

func _integer(value: Variant, low: int, high: int) -> int:
	if (value is float or value is int) and is_finite(float(value)) and value >= low and value <= high and floor(float(value)) == value:
		return int(value)
	return low - 1

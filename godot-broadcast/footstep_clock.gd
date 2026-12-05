extends RefCounted
## Gait contact clock. One cue per new half-cycle; never catch up old sounds.
const STRIDE_METRES := 1.15
const STEP_METRES := STRIDE_METRES*0.5
const MAX_GAP_MS := 250
var key := ""
var highest := -1
var last_ms := -1
var armed := false

func disarm() -> void:
	armed = false

func contact(leg_key: String, distance: float, moving: float, now: int) -> int:
	if leg_key.is_empty() or not is_finite(distance) or distance < 0.0:
		disarm()
		return 0
	var index := floori(distance/STEP_METRES+0.000001)
	if key != leg_key:
		key = leg_key
		highest = index
		last_ms = now
		armed = moving > 0.12
		return 0
	var previous := highest
	highest = maxi(highest,index)
	var contiguous := last_ms >= 0 and now >= last_ms and now-last_ms <= MAX_GAP_MS
	last_ms = now
	var play := armed and contiguous and moving > 0.12 and index == previous+1
	armed = moving > 0.12
	if not play:
		return 0
	# Right foot starts its stance at the half cycle; left at the full cycle.
	return 1 if index%2 == 1 else -1

static func smoke() -> void:
	var c = load("res://footstep_clock.gd").new()
	assert(c.contact("out",0.40,1.0,100)==0)
	assert(c.contact("out",0.58,1.0,150)==1)
	assert(c.contact("out",0.58,1.0,160)==0)
	assert(c.contact("out",1.16,1.0,200)==-1)
	assert(c.contact("out",0.58,1.0,220)==0)
	assert(c.contact("out",1.16,1.0,230)==0)
	assert(c.contact("out",2.90,1.0,240)==0)
	assert(c.contact("out",3.46,1.0,800)==0)
	c.disarm()
	assert(c.contact("out",4.03,1.0,850)==0)
	assert(c.contact("out",4.61,1.0,900)==-1)
	assert(c.contact("out",5.19,0.0,950)==0)
	assert(c.contact("return",4.0,1.0,1000)==0)
	assert(c.contact("return",4.03,1.0,1040)==1)
	print("FOOTSTEP CLOCK SMOKE PASS: alternating contacts, no duplicate or catch-up sounds")

extends Node3D
## Side-room set and Orbit cabinet. Hold’em stays independent.

const Shell = preload("res://machined_shell.gd")
const SideFelt = preload("res://side_felt.gdshader")
const BLACKJACK := Vector3(4.85,0,11.0)
const BACCARAT := Vector3(5.85,0,14.8)
const ORBIT_GLYPHS := ["◇", "◈", "✦", "◆"]
const ORBIT_SYMBOLS := ["diamond", "circuit", "star", "prism"]
const SLOT_Z := 10.4
const SLOT_X := [-7.7, -6.45, -5.2, -3.95]
const PLAYER_ROW_Z := 0.115
const HOUSE_ROW_Z := -0.105
const AISLE := Rect2(3.12,-0.46,0.37,4.57)
var solids: Array[Rect2] = []
var tables: Array[Node3D] = []
var cabinets: Array[Node3D] = []
var orbit_control_button: MeshInstance3D
const ORBIT_CONTROL_LOCAL := Vector3(-0.45,1.151,0.66)
const ORBIT_CONTROL_TRAVEL := 0.009
var lighting: Array[OmniLight3D] = []
var iron: StandardMaterial3D
var coal: StandardMaterial3D
var brass: StandardMaterial3D
var honey: StandardMaterial3D
var teal: StandardMaterial3D
var wine: StandardMaterial3D
var indigo: StandardMaterial3D

func _ready() -> void:
	iron = _mat("#393947",0.53,0.44)
	coal = _mat("#141b2a",0.16,0.70)
	brass = _mat("#b3855d",0.62,0.39)
	honey = _mat("#ffc58d",0.15,0.48,0.62)
	teal = _mat("#65dfd7",0.15,0.52,0.59)
	wine = _mat("#ad527b",0.19,0.48,0.62)
	indigo = _mat("#515a88",0.19,0.73)
	_architecture()
	_foyer()
	_table("BLACKJACK", BLACKJACK, "#2d5c55", teal, false)
	_table("BACCARAT", BACCARAT, "#593c57", honey, true)
	_slot_gallery()
	_bar_extension()
	_fixture(Vector3(4.90,2.93,11.15),3.0,teal,Color("#c6f1dc"),1.55)
	_fixture(Vector3(5.90,2.94,14.9),3.13,honey,Color("#ffe1b8"),1.65)
	_fixture(Vector3(-4.52,2.83,-0.62),2.80,honey,Color("#ffd3ac"),1.00)

func _architecture() -> void:
	var wall := _mat("#222634",0.1,0.64)
	var wall_insert := _mat("#2d293d",0.16,0.59)
	var rubber := _mat("#292d38",0.08,0.84)
	var carpet := _mat("#302c46",0.0,0.91)
	_box(self,Vector3(0,-0.12,1.30),Vector3(20.0,0.22,20.0),rubber)
	_box(self,Vector3(6.00,0.008,1.02),Vector3(4.71,0.014,7.48),carpet)
	_box(self,Vector3(AISLE.get_center().x,0.005,1.85),Vector3(AISLE.size.x,0.009,5.45),iron)
	for z in range(8):
		_box(self,Vector3(3.305,0.014,-0.45+0.65*z),Vector3(0.19,0.007,0.036),honey)
	for z in [2.45,4.70]:
		_box(self,Vector3(6.15,0.020,z),Vector3(4.18,0.014,0.035),brass)
	for x in [-9.15, 9.25]:
		_box(self,Vector3(x,2.17,0.78),Vector3(0.22,4.34,9.2),wall)
		for k in range(6):
			# The final west reception bay has a framed focal point instead
			# of a repeating acoustic insert and cyan strip behind the frame.
			if x < 0 and k == 5:
				continue
			var z: float = -3.05+k*1.39
			var inset: float = x-signf(x)*0.14
			_box(self,Vector3(inset,1.48,z),Vector3(0.08,2.10,1.13),wall_insert)
			_box(self,Vector3(inset-signf(x)*0.055,2.49,z),Vector3(0.024,0.025,0.98),wine if x>0 else teal)
		_box(self,Vector3(x-signf(x)*0.18,3.94,0.77),Vector3(0.22,0.11,8.94),iron)
		_box(self,Vector3(x-signf(x)*0.29,3.83,0.77),Vector3(0.031,0.025,8.86),honey)
	for x in [-8.07,8.10]:
		_box(self,Vector3(x,2.21,-3.76),Vector3(2.15,4.42,0.23),wall)
		for k in range(6):
			_box(self,Vector3(x-0.80+k*0.32,1.66,-3.58),Vector3(0.065,2.25,0.11),iron)
	_box(self,Vector3(6.84,2.95,-3.53),Vector3(4.05,0.43,0.16),iron,0.035)
	_label(self,"TABLE GAMES   /   VIA CONCOURSE",Vector3(6.84,2.96,-3.431),0.0032,Color("#ffc5df"))
	_box(self,Vector3(6.84,2.70,-3.423),Vector3(3.90,0.021,0.019),wine)
	_box(self,Vector3(-7.78,1.83,-3.53),Vector3(1.47,0.76,0.10),iron,0.025)
	_label(self,"LOUNGE",Vector3(-7.78,1.87,-3.465),0.0031,Color("#acd8dc"))
	_label(self,"BAR  /  CARD ROOM",Vector3(-7.78,1.62,-3.465),0.0018,Color("#efc690"))

func _foyer() -> void:
	var acoustic := _mat("#242736",0.08,0.83)
	var runner := _mat("#343047",0.03,0.82)
	var border := _mat("#78576f",0.20,0.69)
	# Lower perimeter soffits and a coffer frame the existing skyline sightline.
	for x in [-7.05,7.05]:
		_box(self,Vector3(x,4.29,0.65),Vector3(4.07,0.20,8.81),acoustic)
		for z in [-2.2,-0.58,1.1,2.77,4.1]:
			_box(self,Vector3(x,4.16,z),Vector3(4.06,0.10,0.12),iron)
	for x in [-2.43,2.43]:
		_box(self,Vector3(x,4.05,0.43),Vector3(0.19,0.23,3.62),iron,0.025)
		_box(self,Vector3(x,3.925,0.43),Vector3(0.056,0.025,3.57),honey)
	for z in [-1.33,2.19]:
		_box(self,Vector3(0,4.05,z),Vector3(4.83,0.23,0.17),iron,0.027)
		_box(self,Vector3(0,3.925,z),Vector3(4.75,0.025,0.056),honey)
	# A runner and a low waiting banquette define the front entrance without crowding the table.
	_box(self,Vector3(-0.09,0.005,5.40),Vector3(2.17,0.009,3.93),runner)
	for x in [-1.15,0.97]:
		_box(self,Vector3(x,0.014,5.40),Vector3(0.046,0.007,3.90),border)
	for z in [3.52,7.28]:
		_box(self,Vector3(-0.09,0.014,z),Vector3(2.13,0.007,0.033),brass)
	var sofa := Vector3(-7.57,0,2.38)
	_box(self,sofa+Vector3(0,0.229,0),Vector3(2.18,0.43,0.81),iron,0.045)
	_box(self,sofa+Vector3(0,0.67,-0.37),Vector3(2.19,0.68,0.20),iron,0.055)
	for index in range(3):
		var x := (index-1)*0.65
		_box(self,sofa+Vector3(x,0.477,0.039),Vector3(0.615,0.121,0.65),indigo,0.036)
		_box(self,sofa+Vector3(x,0.72,-0.24),Vector3(0.615,0.42,0.10),indigo,0.031)
	_box(self,sofa+Vector3(0,0.092,0.417),Vector3(2.01,0.014,0.023),wine)
	_box(self,Vector3(-7.57,1.24,1.91),Vector3(2.06,0.26,0.10),coal,0.015)
	_label(self,"WAITING LOUNGE",Vector3(-7.57,1.24,1.972),0.0028,Color("#f9c6de"))


func _table(title: String, position_on_floor: Vector3, felt_hex: String, trim: Material, long_table: bool) -> void:
	var root := Node3D.new()
	root.position = position_on_floor
	root.name = title.capitalize()
	add_child(root)
	tables.append(root)
	var sx := 1.51 if long_table else 1.24
	var sz := 0.64 if long_table else 0.62
	solids.append(Rect2(Vector2(position_on_floor.x-sx,position_on_floor.z-sz),Vector2(sx*2,sz*2)))
	for x in [-0.58,0.58]:
		_box(root,Vector3(x,0.36,0),Vector3(0.26,0.70,0.32),iron,0.045)
		_box(root,Vector3(x,0.041,0),Vector3(0.49,0.082,0.53),coal,0.028)
	_disk(root,Vector3(0,0.78,0),Vector3(sx,1,sz),0.16,iron)
	_disk(root,Vector3(0,0.818,0),Vector3(sx+0.009,1,sz+0.009),0.019,trim)
	var textile := ShaderMaterial.new()
	textile.shader = SideFelt
	textile.set_shader_parameter("cloth", Color(felt_hex))
	textile.set_shader_parameter("felt_span", Vector2(sx * 0.91, sz * 0.87))
	textile.set_shader_parameter("baccarat", long_table)
	_disk(root,Vector3(0,0.86,0),Vector3(sx*0.91,1,sz*0.87),0.027,textile)
	_box(root,Vector3(0.80,0.901,-0.245),Vector3(0.29,0.056,0.15),coal,0.018) # shoe
	_box(root,Vector3(-0.78,0.908,-0.23),Vector3(0.35,0.068,0.13),iron,0.018)
	for i in range(5):
		_box(root,Vector3(-0.893+0.056*i,0.946,-0.226),Vector3(0.036,0.018,0.057),trim)
	_felt_text(root, "RAINLINE  /  " + title, 0.0, -0.36, 0.00112)
	_felt_text(root, "BANKER" if long_table else "DEALER", -0.493, HOUSE_ROW_Z, 0.00087)
	_felt_text(root, "PLAYER", -0.493, PLAYER_ROW_Z, 0.00087)
	if long_table:
		for i in range(3):
			_felt_text(root, ["PLAYER", "TIE", "BANKER"][i], (i-1)*0.49, 0.32, 0.00102)
	else:
		_felt_text(root, "BLACKJACK 3:2  •  DEALER STANDS ON 17", 0.0, -0.284, 0.00077)
		for i in range(4):
			_felt_text(root, "0%d" % (i+1), (i-1.5)*0.46, 0.295 if i in [0,3] else 0.363, 0.00091)
	for i in range(4):
		var x := (i-1.5)*(0.62 if long_table else 0.51)
		var z := 0.79 if i in [0,3] else 0.98
		_stool(root,Vector3(x,0,z+0.22),long_table)
		solids.append(Rect2(Vector2(position_on_floor.x+x-0.21,position_on_floor.z+z+0.01),Vector2(0.42,0.42)))

func _felt_text(parent: Node3D, text: String, x: float, z: float, scale: float) -> void:
	var ink := _label(parent, text, Vector3(x,0.878,z), scale, Color("#fff0cb"))
	ink.name = "FeltInk"
	ink.rotation_degrees.x = -90.0
	ink.outline_size = 3


var orbit_reels: Array[Label3D] = []
var orbit_status: Label3D
var orbit_award: Label3D
var orbit_glow: StandardMaterial3D
var orbit_spill: OmniLight3D
var orbit_seen_win := ""
var orbit_flash_since := -10000
var orbit_pulse := 0.0
var orbit_lock_lamps: Array[StandardMaterial3D] = []
var orbit_locks := 0
var orbit_chase: Array[StandardMaterial3D] = []
const ORBIT_IDLE := Color("#24798a")
const ORBIT_CYAN := Color("#48dfff")
const ORBIT_VIOLET := Color("#c45bff")
const ORBIT_GOLD := Color("#ffc66b")

func _slot_gallery() -> void:
	var screen := _mat("#243049",0.14,0.47,0.22)
	var gasket := _mat("#0e1523",0.08,0.42)
	var anodized := _mat("#58617b",0.65,0.31)
	var frost := _mat("#95efff",0.15,0.32,0.75)
	orbit_glow = _mat("#65dfd7",0.18,0.36,0.45)
	for i in range(SLOT_X.size()):
		var x: float = SLOT_X[i]
		var cab := Node3D.new()
		cab.name = "OrbitCabinet" if i == 0 else "DecorativeSlot%d" % (i+1)
		cab.position = Vector3(x,0,SLOT_Z)
		add_child(cab)
		cabinets.append(cab)
		var accent := [teal,wine,honey,wine][i] as StandardMaterial3D
		_box(cab,Vector3(0,0.724,0),Vector3(0.77,1.45,0.60),iron,0.068)
		_box(cab,Vector3(0,1.59,-0.08),Vector3(0.75,0.89,0.44),coal,0.063)
		_box(cab,Vector3(0,1.63,0.145),Vector3(0.64,0.62,0.047),anodized,0.028)
		_box(cab,Vector3(0,1.63,0.163),Vector3(0.60,0.58,0.037),gasket,0.023)
		_box(cab,Vector3(0,1.63,0.179),Vector3(0.56,0.54,0.016),screen,0.019)
		_box(cab,Vector3(0,0.737,0.297),Vector3(0.59,0.30,0.028),coal,0.024)
		_box(cab,Vector3(0,0.737,0.315),Vector3(0.53,0.23,0.013),anodized,0.016)
		for slat in range(5):
			_box(cab,Vector3(0,0.675+slat*0.024,0.325),Vector3(0.42,0.008,0.007),gasket)
		_box(cab,Vector3(0,0.527,0.305),Vector3(0.47,0.018,0.016),accent,0.006)
		_box(cab,Vector3(0,0.99,0.291),Vector3(0.73,0.11,0.33),iron,0.021)
		_box(cab,Vector3(0,2.0,0.151),Vector3(0.68,0.135,0.055),gasket,0.023)
		_box(cab,Vector3(0,2.0,0.179),Vector3(0.62,0.097,0.026),orbit_glow if i == 0 else accent,0.013)
		for side in [-1.0,1.0]:
			_box(cab,Vector3(side*0.359,1.59,0.174),Vector3(0.027,0.66,0.019),orbit_glow if i == 0 else accent)
			for y in [1.31,1.89]:
				_box(cab,Vector3(side*0.302,y,0.178),Vector3(0.017,0.017,0.007),anodized,0.003)
		if i == 0:
			_build_orbit_crest(cab, anodized, gasket)
			_build_orbit_lights(cab, anodized, gasket)
			_build_orbit_access_control(cab,frost,gasket,anodized)
		for reel in range(3):
			var pos := -0.16+reel*0.16
			_box(cab,Vector3(pos,1.64,0.187),Vector3(0.142,0.225,0.011),gasket,0.011)
			_box(cab,Vector3(pos,1.64,0.194),Vector3(0.119,0.202,0.011),indigo,0.009)
			for y in [1.548,1.732]:
				_box(cab,Vector3(pos,y,0.201),Vector3(0.102,0.007,0.004),anodized)
			var glyph := _label(cab,ORBIT_GLYPHS[(i+reel)%4],Vector3(pos,1.64,0.204),0.0018,Color("#f2d7e9"))
			if i == 0:
				orbit_reels.append(glyph)
				var lamp := _mat("#357581",0.20,0.44,0.08)
				orbit_lock_lamps.append(lamp)
				_box(cab,Vector3(pos,1.537,0.207),Vector3(0.051,0.010,0.011),lamp,0.004)
				_label(cab, "%02d" % (reel + 1), Vector3(pos,1.769,0.199), 0.00054, Color("#a3c2ca"))
			_box(cab,Vector3(pos,1.055,0.315),Vector3(0.124,0.026,0.084),gasket,0.013)
			_box(cab,Vector3(pos,1.072,0.315),Vector3(0.104,0.026,0.067),frost if i == 0 and reel == 1 else accent,0.009)
			var control := _label(cab,["INFO","SPIN","EXIT"][reel],Vector3(pos,1.088,0.315),0.00037,Color("#eefbff"))
			control.rotation_degrees.x = -90.0
		_label(cab, ["ORBIT","GLASS","NOVA","PRISM"][i],Vector3(0,1.87,0.198),0.00142,Color("#fff1dc"))
		var status := _label(cab,"DISPLAY ONLY",Vector3(0,1.484,0.198),0.00084,Color("#d4ebee"))
		if i == 0:
			orbit_status = status
			orbit_award = _label(cab, "OR-01   •   RAINLINE", Vector3(0,2.0,0.197), 0.00078, Color("#081827"))
			orbit_spill = OmniLight3D.new()
			orbit_spill.position = cab.position + Vector3(0,1.93,0.56)
			orbit_spill.light_color = Color("#95efff")
			orbit_spill.light_energy = 0.19
			orbit_spill.omni_range = 1.6
			orbit_spill.shadow_enabled = false
			add_child(orbit_spill)
			lighting.append(orbit_spill)
		_stool(cab,Vector3(0,0,0.74),true)
		solids.append(Rect2(Vector2(x-0.39,SLOT_Z-0.32),Vector2(0.78,1.27)))
	_local_light(Vector3(-5.8,2.63,11.36),Color("#f2b3de"),1.20,3.1)

func _build_orbit_access_control(cab: Node3D, frost: Material, gasket: Material, metal: Material) -> void:
	# Side-mounted auxiliary spin switch: accessible without walking through
	# the fixed front stool. These are cabinet-local props, not bake receivers.
	_box(cab,Vector3(-0.39,1.043,0.41),Vector3(0.16,0.12,0.48),metal,0.018)
	_box(cab,Vector3(-0.45,1.10,0.64),Vector3(0.20,0.076,0.24),gasket,0.014)
	orbit_control_button = _mesh(cab,Shell.chamfered(Vector3(0.104,0.026,0.084),0.009),
		ORBIT_CONTROL_LOCAL,frost)
	var caption := _label(cab,"SPIN",Vector3(-0.45,1.144,0.57),0.00044,Color("#eefbff"))
	caption.rotation_degrees.x = -90.0
	solids.append(Rect2(-8.25,10.57,0.24,0.59))

func set_orbit_control(pressure: float) -> void:
	orbit_control_button.position.y = ORBIT_CONTROL_LOCAL.y-ORBIT_CONTROL_TRAVEL*clampf(pressure,0.0,1.0)

func orbit_control_surface() -> Vector3:
	return orbit_control_button.to_global(Vector3(0,0.013,0))

func _build_orbit_crest(cab: Node3D, bezel: Material, dark: Material) -> void:
	var orbit := TorusMesh.new()
	orbit.inner_radius = 0.022
	orbit.outer_radius = 0.027
	orbit.rings = 20
	orbit.ring_segments = 8
	_box(cab,Vector3(0,1.87,0.185),Vector3(0.56,0.094,0.021),dark,0.016)
	for side in [-1.0,1.0]:
		var badge := _mesh(cab,orbit,Vector3(side*0.229,1.866,0.206),bezel)
		badge.rotation_degrees = Vector3(90,0,24*side)
		badge.scale = Vector3(1.15,1,0.70)
		_box(cab,Vector3(side*0.229,1.866,0.210),Vector3(0.011,0.011,0.009),orbit_glow,0.002)
		# Segmented decorative ticks, separate from the three result lamps.
		for tick in range(3):
			_box(cab,Vector3(side*(0.25+0.018*tick),1.492,0.206),Vector3(0.009,0.017,0.007),bezel,0.002)

func _build_orbit_lights(cab: Node3D, bezel: Material, dark: Material) -> void:
	# Recessed outer rails and segmented lenses stay outside the reel and award plates.
	for side in [-1.0, 1.0]:
		_box(cab, Vector3(side*0.377, 1.55, 0.191), Vector3(0.061, 0.78, 0.038), bezel, 0.013)
		_box(cab, Vector3(side*0.377, 1.55, 0.213), Vector3(0.047, 0.74, 0.019), dark, 0.009)
	_box(cab, Vector3(0, 2.104, 0.174), Vector3(0.68, 0.092, 0.055), bezel, 0.024)
	_box(cab, Vector3(0, 2.109, 0.197), Vector3(0.59, 0.062, 0.022), dark, 0.011)
	for zone in range(9):
		var lens := _mat("#384c61", 0.10, 0.34, 0.15)
		orbit_chase.append(lens)
		if zone < 6:
			for side in [-1.0, 1.0]:
				_box(cab, Vector3(side*0.377, 1.25+zone*0.12, 0.227), Vector3(0.034, 0.090, 0.014), lens, 0.006)
		else:
			for side in [-1.0, 1.0]:
				_box(cab, Vector3(side*(0.244-(zone-6)*0.096), 2.109, 0.213), Vector3(0.078, 0.030, 0.011), lens, 0.006)

func _paint_orbit_lights(spinning: bool, won: bool, now: int, elapsed: int) -> void:
	# Move a broad light band up both rails and inward across the crown.
	# No timers, per-frame allocations, or extra dynamic lights.
	var count := orbit_chase.size()
	var travel := fposmod(float(now) / 155.0, float(count))
	var win_travel := clampf(float(elapsed) / 1440.0, 0.0, 1.0) * float(count - 1)
	for zone in range(count):
		var lens := orbit_chase[zone]
		var color := ORBIT_IDLE
		var energy := 0.14
		if spinning:
			var distance := absf(float(zone) - travel)
			distance = minf(distance, float(count) - distance)
			var band := (1.0 - smoothstep(0.0, 2.5, distance))
			color = ORBIT_CYAN.lerp(ORBIT_VIOLET, band * 0.85)
			energy = 0.32 + band * 1.23
		elif won:
			var band := (1.0 - smoothstep(0.0, 3.0, absf(float(zone) - win_travel)))
			color = ORBIT_GOLD.lerp(Color("#fff2c4"), band * orbit_pulse * 0.7)
			energy = 0.52 + orbit_pulse * (0.48 + band * 1.55)
		lens.emission = color
		lens.emission_energy_multiplier = energy

func orbit_result(reels: Array, note: Variant, delta: Variant) -> String:
	if reels.size() != 3 or not (delta is int or delta is float):
		return ""
	if not is_finite(float(delta)) or absf(float(delta)) > 99999 or delta != floor(float(delta)):
		return ""
	var distinct := {}
	for reel in reels:
		if reel not in ORBIT_SYMBOLS:
			return ""
		distinct[reel] = true
	var expected: String = ["", "win", "push", "loss"][distinct.size()]
	# The engine owns payout amounts, not this cabinet. Reject only
	# category/sign conflicts rather than reimplementing its pay table.
	var direction: int = [0, 1, 0, -1][distinct.size()]
	return expected if note == expected and signi(int(delta)) == direction else ""

func show_orbit(active: bool, reels: Array, settled: bool, now: int, win_key := "", award := 0, verified := true) -> void:
	var won := active and settled and verified and not win_key.is_empty() and award > 0
	var spinning := active and not settled
	if won and orbit_seen_win != win_key:
		orbit_seen_win = win_key
		orbit_flash_since = now
	if not active:
		orbit_flash_since = -10000
	var elapsed := now - orbit_flash_since
	# Two soft pulses, 720 ms apart. No full-screen effect or rapid strobe.
	orbit_pulse = pow(sin(PI * float(elapsed % 720) / 720.0), 2.0) if won and elapsed >= 0 and elapsed < 1440 else 0.0
	_paint_orbit_lights(spinning, won, now, elapsed)
	orbit_glow.emission = ORBIT_GOLD if won else (ORBIT_VIOLET if spinning else ORBIT_CYAN)
	orbit_glow.emission_energy_multiplier = (0.55 if won else 0.36) + orbit_pulse * 0.82
	orbit_spill.light_color = ORBIT_GOLD if won else (ORBIT_VIOLET if spinning else ORBIT_CYAN)
	orbit_spill.light_energy = (0.29 if spinning else 0.19) + orbit_pulse * 0.51
	var plate := "OR-01   •   RAINLINE"
	if active and settled and verified:
		plate = "BREAK EVEN" if award == 0 else "%+d CHIPS" % award
	if orbit_award.text != plate:
		orbit_award.text = plate
	var status := ("PAYOUT" if won else ("RESULT" if verified else "CHECK RESULT")) if settled else "REELS LIVE"
	if not active:
		status = "STANDBY"
	if orbit_status.text != status:
		orbit_status.text = status
	orbit_locks = 0
	for i in range(orbit_reels.size()):
		var locked: bool = active and i < reels.size() and reels[i] in ORBIT_SYMBOLS
		orbit_locks += int(locked)
		var lamp := orbit_lock_lamps[i]
		lamp.emission = Color("#ffd394") if won and locked else Color("#9fffe6")
		lamp.emission_energy_multiplier = 0.84 if locked else 0.08
		orbit_reels[i].modulate = Color("#fff1ce") if locked else Color("#a6c9da")
		var glyph: String = ORBIT_GLYPHS[i]
		if active:
			var index := -1
			if i < reels.size() and reels[i] is String:
				index = ORBIT_SYMBOLS.find(reels[i])
			elif not settled:
				index = posmod(floori(float(now + i * 39) / 95.0) + i, ORBIT_GLYPHS.size())
			glyph = ORBIT_GLYPHS[index] if index >= 0 else "?"
		# Scroll only the live strips; stopped symbols stay fixed on the payline.
		var moving := active and not settled and i >= reels.size()
		var phase := fposmod(float(now + i * 39) / 95.0, 1.0)
		orbit_reels[i].position.y = 1.64 + (lerpf(0.031, -0.031, phase) if moving else 0.0)
		if orbit_reels[i].text != glyph:
			orbit_reels[i].text = glyph

func _bar_extension() -> void:
	var o := Vector3(-4.21,0,-2.96)
	_box(self,o+Vector3(0,1.54,0),Vector3(1.40,0.13,0.29),iron,0.028)
	_box(self,o+Vector3(0,1.64,-0.131),Vector3(1.37,0.31,0.04),coal)
	_box(self,o+Vector3(0,1.59,0.153),Vector3(1.34,0.017,0.015),honey)
	for i in range(7):
		var x := -0.58+0.177*i
		_box(self,o+Vector3(x,1.73,0),Vector3(0.066,0.23+0.025*(i%3),0.074),teal if i%2==0 else wine,0.018)
		_box(self,o+Vector3(x,1.75,0.045),Vector3(0.044,0.046,0.017),honey,0.006)
	for x in [-4.63,-3.95,-3.28]:
		_stool(self,Vector3(x,0,-1.46),false,0.65)

func _fixture(at: Vector3, width: float, trim: Material, tint: Color, power: float) -> void:
	_box(self,at,Vector3(width,0.13,0.43),iron,0.035)
	for x in [-width*0.36,width*0.36]:
		_box(self,at+Vector3(x,0.60,0),Vector3(0.031,1.17,0.034),brass)
	for z in [-0.145,0.145]:
		_box(self,at+Vector3(0,-0.077,z),Vector3(width*0.93,0.025,0.081),trim)
	_local_light(at-Vector3(0,0.19,0),tint,power,3.1)

func _local_light(at: Vector3, color: Color, power: float, spread: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = power
	light.omni_range = spread
	light.shadow_enabled = false
	add_child(light)
	lighting.append(light)

func _stool(parent: Node3D, pos: Vector3, backed: bool, height := 0.50) -> void:
	_disk(parent,pos+Vector3(0,0.039,0),Vector3(0.20,1,0.20),0.072,iron)
	_disk(parent,pos+Vector3(0,height*0.5,0),Vector3(0.051,1,0.051),height,brass)
	_disk(parent,pos+Vector3(0,height*0.56,0),Vector3(0.129,1,0.129),0.029,iron)
	_disk(parent,pos+Vector3(0,height,0),Vector3(0.20,1,0.187),0.105,indigo)
	if backed:
		_box(parent,pos+Vector3(0,height+0.169,0.15),Vector3(0.35,0.31,0.075),iron,0.029)
		_box(parent,pos+Vector3(0,height+0.20,0.108),Vector3(0.29,0.22,0.035),indigo,0.017)

func _mat(color: String, metal: float, rough: float, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.metallic = metal
	m.roughness = rough
	m.emission_enabled = emission > 0.0
	m.emission = Color(color)
	m.emission_energy_multiplier = emission
	return m

func _disk(parent: Node3D, pos: Vector3, stretch: Vector3, height: float, mat: Material) -> void:
	var m := CylinderMesh.new()
	m.top_radius = 1.0
	m.bottom_radius = 1.0
	m.height = height
	m.radial_segments = 40 if stretch.x > 1.0 else 16
	_mesh(parent,m,pos,mat).scale = stretch

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, bevel := 0.0) -> void:
	if bevel > 0.0:
		_mesh(parent,Shell.chamfered(size,bevel),pos,mat)
	else:
		var b := BoxMesh.new()
		b.size = size
		_mesh(parent,b,pos,mat)

func _mesh(parent: Node3D, shape: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	item.position = pos
	return item

func _label(parent: Node3D, title: String, pos: Vector3, pixel_size: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.position = pos
	label.font_size = 56
	label.pixel_size = pixel_size
	label.modulate = tint
	label.outline_size = 2
	parent.add_child(label)
	return label

func smoke() -> void:
	assert(tables.size() == 2 and cabinets.size() == 4 and lighting.size() == 5)
	for light in lighting:
		assert(not light.shadow_enabled and light.omni_range <= 3.1)
	for rect in solids:
		assert(not rect.intersects(AISLE))
		assert(rect.position.y > 8.6 and rect.end.y < 23.0)
		assert((rect.position.x > 1.6 and rect.end.x < 9.0) or (rect.position.x > -9.0 and rect.end.x < -1.6))
	print("CASINO FLOOR SMOKE PASS: 2 side tables and 4 cabinets in separate rooms, clear central aisle, and 5 bounded lights")

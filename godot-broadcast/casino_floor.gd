extends Node3D
## The outer floor is scenery only. The live Hold'em table and its director stay independent.

const Shell = preload("res://machined_shell.gd")
const SideFelt = preload("res://side_felt.gdshader")
const BLACKJACK := Vector3(4.85,0,0.15)
const BACCARAT := Vector3(5.85,0,3.37)
const SLOT_Z := -2.58
const SLOT_X := [5.37, 6.38, 7.39, 8.40]
const PLAYER_ROW_Z := 0.115
const HOUSE_ROW_Z := -0.105
const AISLE := Rect2(3.12,-0.46,0.37,4.57)
var solids: Array[Rect2] = []
var tables: Array[Node3D] = []
var cabinets: Array[Node3D] = []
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
	_fixture(Vector3(4.90,2.93,0.30),3.0,teal,Color("#c6f1dc"),1.55)
	_fixture(Vector3(5.90,2.94,3.47),3.13,honey,Color("#ffe1b8"),1.65)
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
	_label(self,"NEON ARCADE   /   SIMULATION",Vector3(6.84,2.96,-3.431),0.0032,Color("#ffc5df"))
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


func _slot_gallery() -> void:
	var screen := _mat("#243049",0.14,0.47,0.22)
	for i in range(SLOT_X.size()):
		var x: float = SLOT_X[i]
		var cab := Node3D.new()
		cab.name = "DecorativeSlot%d" % (i+1)
		cab.position = Vector3(x,0,SLOT_Z)
		add_child(cab)
		cabinets.append(cab)
		var accent := [teal,wine,honey,wine][i] as StandardMaterial3D
		_box(cab,Vector3(0,0.724,0),Vector3(0.77,1.45,0.60),iron,0.068)
		_box(cab,Vector3(0,1.59,-0.08),Vector3(0.75,0.89,0.44),coal,0.063)
		_box(cab,Vector3(0,1.63,0.158),Vector3(0.57,0.54,0.035),screen,0.019)
		_box(cab,Vector3(0,0.99,0.291),Vector3(0.73,0.11,0.33),iron,0.021)
		_box(cab,Vector3(0,2.00,0.155),Vector3(0.64,0.12,0.045),accent,0.019)
		for side in [-1.0,1.0]:
			_box(cab,Vector3(side*0.359,1.59,0.174),Vector3(0.027,0.66,0.019),accent)
		for reel in range(3):
			var pos := -0.16+reel*0.16
			_box(cab,Vector3(pos,1.64,0.181),Vector3(0.126,0.212,0.012),indigo,0.009)
			_label(cab,["◇","◈","✦","◆"][(i+reel)%4],Vector3(pos,1.64,0.195),0.0018,Color("#f2d7e9"))
			_box(cab,Vector3(pos,1.056,0.315),Vector3(0.079,0.023,0.065),accent,0.007)
		_label(cab, ["ORBIT","GLASS","NOVA","PRISM"][i],Vector3(0,1.87,0.187),0.00142,Color("#fff1dc"))
		_label(cab,"DISPLAY ONLY",Vector3(0,1.434,0.187),0.00097,Color("#d4ebee"))
		_stool(cab,Vector3(0,0,0.74),true)
		solids.append(Rect2(Vector2(x-0.39,SLOT_Z-0.32),Vector2(0.78,1.27)))
	_local_light(Vector3(7.0,2.63,-1.62),Color("#f2b3de"),1.20,3.1)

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
	assert(tables.size() == 2 and cabinets.size() == 4 and lighting.size() == 4)
	for light in lighting:
		assert(not light.shadow_enabled and light.omni_range <= 3.1)
	for rect in solids:
		assert(not rect.intersects(AISLE))
		assert(rect.position.x > 3.48 and rect.end.x < 9.0)
	print("CASINO FLOOR SMOKE PASS: 2 side tables, 4 scenic cabinets, clear central aisle, and 4 bounded lights")

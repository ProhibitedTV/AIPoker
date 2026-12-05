extends Node3D
## Three static translight prints; no dynamic lights, collision or runtime downloads.
const PRINTS := [
	["gilded-wheel","The Gilded Wheel",Vector3(8.98,1.935,17.02),-90.0,2.16,"#b58d59"],
	["orbit-after-dark","Orbit After Dark",Vector3(-8.97,1.66,11.91),90.0,2.30,"#4e818e"],
	["ghost-frequency","Ghost Frequency",Vector3(-7.10,1.49,15.64),0.0,1.93,"#947593"],
]
var prints: Array = PRINTS
var panels: Array[MeshInstance3D] = []

func _ready() -> void:
	for spec in prints:
		_install(spec)

func _load_print(stem: String) -> Texture2D:
	var path := "res://art/%s.webp" % stem
	# Use normal imported textures in the editor/export; standalone project
	# runs also work before a clean checkout has an import cache.
	if ResourceLoader.exists(path, "Texture2D"):
		var imported := load(path) as Texture2D
		if imported != null:
			return imported
	var pixels := Image.load_from_file(path)
	if pixels == null or pixels.is_empty():
		push_error("Missing Rainline wall art: " + path)
		return null
	pixels.generate_mipmaps()
	return ImageTexture.create_from_image(pixels)

func _install(spec: Array) -> void:
	var image := _load_print(spec[0])
	if image == null:
		return
	var height: float = spec[4]
	var width := height * float(image.get_width()) / float(image.get_height())
	var mount := Node3D.new()
	mount.name = spec[0]
	mount.position = spec[2]
	mount.rotation_degrees.y = spec[3]
	add_child(mount)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(spec[5])
	metal.metallic = 0.69
	metal.roughness = 0.41
	var rebate := StandardMaterial3D.new()
	rebate.albedo_color = Color("#111623")
	rebate.roughness = 0.82
	_box(mount, Vector3(0,0,0.017), Vector3(width+0.094,height+0.094,0.041), metal)
	_box(mount, Vector3(0,0,0.044), Vector3(width+0.036,height+0.036,0.014), rebate)
	var art := StandardMaterial3D.new()
	art.albedo_texture = image
	art.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	art.roughness = 0.81
	# Independent of the room-light budget, but not a HUD or an unlit billboard.
	art.emission_enabled = true
	art.emission = Color.BLACK
	art.emission_texture = image
	art.emission_energy_multiplier = float(spec[6]) if spec.size() > 6 else 0.58
	var plane := QuadMesh.new()
	plane.size = Vector2(width,height)
	var panel := _model(mount, plane, Vector3(0,0,0.054), art)
	panel.name = "MountedPrint"
	panels.append(panel)
	var nameplate := _box(mount, Vector3(0,-height*0.5-0.115,0.027), Vector3(width*0.84,0.105,0.035), rebate)
	var label := Label3D.new()
	label.position.z = 0.021
	label.text = spec[1].to_upper()
	label.modulate = Color("#ebdcce")
	label.font_size = 42
	label.pixel_size = 0.00105
	label.outline_size = 2
	nameplate.add_child(label)

func _box(root: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _model(root,mesh,at,material)

func _model(root: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = at
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(item)
	return item

# Include the backing and plaque, not just the visible picture, in the
# measured exhibit. The local front offset is 54 mm and never enters an aisle.
const AIR_GAP := 0.085
const BASE_TRIM_TOP := 0.21
const GHOST_SIGN_BOTTOM := 2.59

func smoke(sconces: Array[Vector3]) -> void:
	assert(panels.size() == PRINTS.size())
	for i in range(panels.size()):
		var panel := panels[i]
		var art := panel.material_override as StandardMaterial3D
		var mount := panel.get_parent() as Node3D
		var print_size: Vector2 = panel.mesh.size
		assert(art.albedo_texture.get_size() == Vector2(512,1024))
		assert(is_equal_approx(print_size.x/print_size.y,0.5))
		assert(mount.position.is_equal_approx(PRINTS[i][2]) and mount.get_child_count() == 4)
		var side_wall := i < 2
		var axis := mount.position.z if side_wall else mount.position.x
		var half_w := (print_size.x+0.094)*0.5
		var bottom := mount.position.y-print_size.y*0.5-0.1675
		var top := mount.position.y+(print_size.y+0.094)*0.5
		var outline := Rect2(axis-half_w,bottom,half_w*2.0,top-bottom)
		assert(bottom >= BASE_TRIM_TOP + AIR_GAP)
		if side_wall:
			for sconce in sconces:
				if signf(sconce.x) != signf(mount.position.x):
					continue
				var fixture := Rect2(sconce.z-0.42,sconce.y-0.66,0.84,1.32)
				assert(not outline.grow(AIR_GAP).intersects(fixture), "Art overlaps the sconce keep-out")
		else:
			assert(top + AIR_GAP <= GHOST_SIGN_BOTTOM, "Ghost print crowds the wall lettering")
	assert(find_children("*","Light3D",true,false).is_empty())
	print("GALLERY SMOKE PASS: three fitted prints, clear trim/signs/sconces, no extra lights")

func verify_furniture_clearance(solids: Array[Rect2]) -> void:
	for i in range(panels.size()):
		var mount := panels[i].get_parent() as Node3D
		var width: float = panels[i].mesh.size.x+0.094
		var at := mount.position
		var clearance := Rect2(at.x-0.16,at.z-width*0.5,0.32,width) if i < 2 else Rect2(at.x-width*0.5,at.z-0.16,width,0.32)
		for obstacle in solids:
			assert(not clearance.intersects(obstacle), "Room furniture enters a print's wall clearance")

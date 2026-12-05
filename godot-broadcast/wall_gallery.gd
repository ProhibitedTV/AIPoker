extends Node3D
## Three static translight prints; no dynamic lights, collision or runtime downloads.
const PRINTS := [
	["gilded-wheel","The Gilded Wheel",Vector3(8.98,1.63,16.45),-90.0,2.36,"#b58d59"],
	["orbit-after-dark","Orbit After Dark",Vector3(-8.97,1.66,11.91),90.0,2.30,"#4e818e"],
	["ghost-frequency","Ghost Frequency",Vector3(-6.51,1.56,15.64),0.0,2.12,"#947593"],
]
var panels: Array[MeshInstance3D] = []

func _ready() -> void:
	for spec in PRINTS:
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
	art.emission_energy_multiplier = 0.58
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

func smoke() -> void:
	assert(panels.size() == PRINTS.size())
	for i in range(panels.size()):
		var panel := panels[i]
		var art := panel.material_override as StandardMaterial3D
		assert(art.albedo_texture.get_size() == Vector2(512,1024))
		assert(is_equal_approx(panel.mesh.size.x/panel.mesh.size.y,0.5))
		assert(panel.get_parent().position.is_equal_approx(PRINTS[i][2]))
		assert(panel.get_parent().get_child_count() == 4)
	assert(find_children("*","Light3D",true,false).is_empty())
	print("GALLERY SMOKE PASS: three original prints on fitted mounts; no extra lights")

extends RefCounted
## Offline architectural lighting with a bounded, Forward+ runtime path.
const SHIPPED_DATA := "res://lighting/rainline.res"
const SET_NAME := "BakedArchitecture"
const LIGHTS := [
	[Vector3(-7.0,3.18,3.68),"#fed1a2",2.9,4.5],
	[Vector3(0.15,3.8,2.6),"#b8cee9",1.8,5.5],
	[Vector3(0,3.12,13),"#d6defa",1.9,5.0],
	[Vector3(0,3.12,20.0),"#e5c7ef",1.7,5.0],
	[Vector3(5.50,2.95,16.25),"#eec595",2.45,5.0],
	[Vector3(-6.55,2.92,11.55),"#9ad9df",1.8,4.4],
	[Vector3(-6.65,2.89,16.86),"#d9b7db",1.9,4.6],
	[Vector3(0,3.08,27.0),"#aecaed",1.75,4.8],
	[Vector3(0,3.06,37.7),"#e4c9ef",1.9,4.8],
	[Vector3(6.15,2.82,29.83),"#ffd3a0",2.65,5.1],
	[Vector3(-6.37,2.83,25.13),"#95dad5",2.45,5.1],
	[Vector3(6.36,2.77,33.82),"#dfa4ab",2.35,4.9],
	[Vector3(-6.28,2.74,38.73),"#bbc8f0",2.2,4.8],
	[Vector3(4.52,2.86,43.14),"#a7deed",2.45,4.65],
	[Vector3(-5.97,2.83,43.2),"#9bcbd6",1.5,4.4],
	# Dedicated floor washes follow the ceiling rhythm; they are not live lamps.
	[Vector3(0,2.45,24.0),Color(0.77,0.85,1.0),1.25,5.8],
	[Vector3(0,2.45,28.2),Color(0.79,0.88,1.0),1.17,5.8],
	[Vector3(0,2.45,32.0),Color(0.83,0.87,1.0),1.14,5.8],
	[Vector3(0,2.45,36.1),Color(0.85,0.83,0.99),1.14,5.8],
	[Vector3(0,2.45,39.8),Color(0.81,0.88,1.0),1.22,5.8],
]

static func candidates(roots: Array) -> Array[MeshInstance3D]:
	var selected: Array[MeshInstance3D] = []
	for root: Node in roots:
		for child in root.get_children():
			var node := child as MeshInstance3D
			if not node or not node.mesh is BoxMesh or not node.material_override is StandardMaterial3D:
				continue
			var size: Vector3 = node.mesh.size
			# Exclude illuminated trim, paint lines, electronics and movable props.
			if node.material_override.emission_enabled or node.material_override.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var horizontal := size.x >= 1.8 and size.z >= 1.8 and (node.position.y < 0.08 or node.position.y > 3.46)
			var vertical := size.y >= 1.25 and maxf(size.x,size.z) >= 1.15 and minf(size.x,size.z) <= 0.60
			if horizontal or vertical:
				selected.append(node)
	return selected

static func signature(nodes: Array[MeshInstance3D]) -> String:
	var info: PackedStringArray = []
	for node in nodes:
		info.append(str(node.global_transform) + str(node.mesh.size) + str(node.material_override.albedo_color))
	return "|".join(info).sha256_text()

static func receiver_name(index: int) -> String:
	return "Receiver%03d" % index

static func receiver_mesh(original: BoxMesh) -> ArrayMesh:
	var mesh := original.duplicate() as BoxMesh
	mesh.add_uv2 = true
	var packed := ArrayMesh.new()
	packed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.get_mesh_arrays())
	packed.lightmap_size_hint = mesh.lightmap_size_hint
	return packed

static func author(scene: Node3D, nodes: Array[MeshInstance3D], filename: String) -> int:
	var staged := Node3D.new()
	staged.name = SET_NAME
	scene.add_child(staged)
	for i in range(nodes.size()):
		var src := nodes[i]
		var receiver := MeshInstance3D.new()
		receiver.name = receiver_name(i)
		receiver.mesh = receiver_mesh(src.mesh)
		receiver.material_override = src.material_override
		receiver.transform = src.global_transform
		receiver.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		staged.add_child(receiver)
		receiver.owner = staged
	for i in range(LIGHTS.size()):
		var spec: Array = LIGHTS[i]
		var lamp := OmniLight3D.new()
		lamp.name = "ArchitecturalWash%02d" % i
		lamp.position = spec[0]
		lamp.light_color = spec[1] if spec[1] is Color else Color(spec[1])
		lamp.light_energy = spec[2]
		lamp.omni_range = spec[3]
		lamp.light_bake_mode = Light3D.BAKE_STATIC
		staged.add_child(lamp)
		lamp.owner = staged
	var gi := LightmapGI.new()
	gi.name = "LightmapGI"
	gi.quality = LightmapGI.BAKE_QUALITY_MEDIUM
	gi.bounces = 2
	gi.use_denoiser = true
	gi.denoiser_strength = 0.18
	gi.max_texture_size = 2048
	gi.generate_probes_subdiv = LightmapGI.GENERATE_PROBES_DISABLED
	gi.environment_mode = LightmapGI.ENVIRONMENT_MODE_CUSTOM_COLOR
	gi.environment_custom_color = Color("#a7bddc")
	gi.environment_custom_energy = 0.66
	staged.add_child(gi)
	gi.owner = staged
	var pack := PackedScene.new()
	var result := pack.pack(staged)
	if result == OK:
		result = ResourceSaver.save(pack,filename)
	if result == OK:
		var index := FileAccess.open(filename.get_basename()+".sha256",FileAccess.WRITE)
		if not index:
			return ERR_CANT_CREATE
		index.store_line(signature(nodes))
	staged.queue_free()
	print("RAINLINE BAKE STAGE: ",nodes.size()," static receivers; ",LIGHTS.size()," authored lights; ",result)
	return result

static func activate(scene: Node3D, nodes: Array[MeshInstance3D], filename: String) -> int:
	if filename.is_empty() or not ResourceLoader.exists(filename):
		return ERR_FILE_NOT_FOUND
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return ERR_UNAVAILABLE
	var witness := filename.get_basename()+".sha256"
	if not FileAccess.file_exists(witness) or FileAccess.get_file_as_string(witness).strip_edges() != signature(nodes):
		return ERR_INVALID_DATA
	var data := load(filename) as LightmapGIData
	if not data or data.get_user_count() != nodes.size() or data.lightmap_textures.is_empty():
		return ERR_INVALID_DATA
	# LightmapGIData stores receiver paths relative to the GI node, not
	# the containing scene. Compare the complete set regardless of order.
	for texture in data.lightmap_textures:
		if not texture or texture.get_width() <= 0 or texture.get_height() <= 0 or texture.get_layers() <= 0:
			return ERR_INVALID_DATA
	var expected: Dictionary = {}
	for i in range(nodes.size()):
		expected[NodePath("../"+receiver_name(i))] = true
	for i in range(data.get_user_count()):
		if not expected.erase(data.get_user_path(i)):
			return ERR_INVALID_DATA
	var parent := Node3D.new()
	parent.name = SET_NAME
	scene.add_child(parent)
	for i in range(nodes.size()):
		var node := nodes[i]
		node.reparent(parent)
		node.name = receiver_name(i)
		node.mesh = receiver_mesh(node.mesh)
		node.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	var gi := LightmapGI.new()
	gi.name = "LightmapGI"
	gi.light_data = data
	parent.add_child(gi)
	print("RAINLINE BAKE ACTIVE: ",data.get_user_count()," mapped static receivers")
	return OK

extends RefCounted
## Each profile runs from the underside to the top in metres.
## A color per band keeps the trim and body in one mesh surface.

static var tumbler: ArrayMesh

static func glass(parent: Node3D, base: Vector3) -> MeshInstance3D:
	if not tumbler:
		var crystal := Color("#879cab")
		var lip := Color("#e5d8be")
		# Black bands receive the order's tint, including the recessed liquid.
		tumbler = _turn([
			Vector2.ZERO, Vector2(0.034,0), Vector2(0.039,0.005),
			Vector2(0.039,0.014), Vector2(0.040,0.017), Vector2(0.049,0.092),
			Vector2(0.051,0.108), Vector2(0.051,0.116), Vector2(0.046,0.116),
			Vector2(0.045,0.098), Vector2(0,0.098)
		], [crystal, lip, crystal, lip, Color.BLACK, crystal, lip, lip, crystal, Color.BLACK], 16)
	var material := ShaderMaterial.new()
	material.shader = preload("res://service_glass.gdshader")
	var item := MeshInstance3D.new()
	item.mesh = tumbler
	item.material_override = material
	item.position = base
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

static func stand() -> ArrayMesh:
	var graphite := Color("#393745")
	var brass := Color("#a57c5a")
	var pad := Color("#211f2d")
	return _turn([
		Vector2.ZERO, Vector2(0.121,0), Vector2(0.121,0.018), Vector2(0.109,0.031),
		Vector2(0.058,0.039), Vector2(0.046,0.055), Vector2(0.046,0.069),
		Vector2(0.034,0.076), Vector2(0.034,0.691), Vector2(0.052,0.707),
		Vector2(0.052,0.724), Vector2(0.117,0.746), Vector2(0.130,0.757),
		Vector2(0.130,0.772), Vector2(0.119,0.784), Vector2(0.104,0.784),
		Vector2(0.098,0.789), Vector2(0,0.789)
	], [pad, pad, graphite, graphite, graphite, brass, graphite, graphite, graphite,
		brass, graphite, graphite, brass, graphite, graphite, brass, pad], 32)

static func _turn(profile: Array, bands: Array, sides: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(sides):
		var angle := TAU * i / sides
		var next := TAU * (i + 1) / sides
		var left := Vector3(cos(angle), 0, sin(angle))
		var right := Vector3(cos(next), 0, sin(next))
		for j in range(bands.size()):
			var a: Vector2 = profile[j]
			var b: Vector2 = profile[j + 1]
			var lower := left * a.x + Vector3.UP * a.y
			var upper := right * b.x + Vector3.UP * b.y
			surface.set_color(bands[j])
			if a.x > 0:
				surface.add_vertex(lower)
				surface.add_vertex(right * a.x + Vector3.UP * a.y)
				surface.add_vertex(upper)
			if b.x > 0:
				surface.add_vertex(lower)
				surface.add_vertex(upper)
				surface.add_vertex(left * b.x + Vector3.UP * b.y)
	surface.generate_normals()
	surface.index()
	return surface.commit()

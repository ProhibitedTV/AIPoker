extends RefCounted
## Small closed hard-surface parts with true chamfers instead of painted highlights.
static func chamfered(size: Vector3, bevel: float) -> ArrayMesh:
	var half := size * 0.5
	var cut := minf(bevel, minf(minf(half.x, half.y), half.z) * 0.75)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = [
		_ring(half, -half.z, cut, cut*0.55),
		_ring(half, -half.z + cut, 0.0, cut),
		_ring(half, half.z - cut, 0.0, cut),
		_ring(half, half.z, cut, cut*0.55),
	]
	for r in range(rings.size()-1):
		for i in range(8):
			var j := (i+1)%8
			var a := rings[r][i]
			var b := rings[r][j]
			var c := rings[r+1][j]
			var d := rings[r+1][i]
			var facing := (a+b+c+d)*0.25
			_face(tool,a,b,c,facing)
			_face(tool,a,c,d,facing)
	for side in [0,3]:
		var normal := Vector3.BACK if side==3 else Vector3.FORWARD
		var ring := rings[side]
		for i in range(1,7):
			_face(tool,ring[0],ring[i],ring[i+1],normal)
	return tool.commit()

static func _ring(half: Vector3, z: float, inset: float, corner: float) -> PackedVector3Array:
	var x := half.x-inset
	var y := half.y-inset
	var c := minf(minf(x,y)*0.45,corner)
	return PackedVector3Array([
		Vector3(-x+c,-y,z),Vector3(x-c,-y,z),Vector3(x,-y+c,z),Vector3(x,y-c,z),
		Vector3(x-c,y,z),Vector3(-x+c,y,z),Vector3(-x,y-c,z),Vector3(-x,-y+c,z),
	])

static func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	var clockwise := n.dot(outward) < 0.0
	if clockwise:
		n = -n
	tool.set_normal(n)
	tool.add_vertex(a)
	tool.set_normal(n)
	tool.add_vertex(b if clockwise else c)
	tool.set_normal(n)
	tool.add_vertex(c if clockwise else b)

extends RefCounted
## Closed body panels with hard seams, using existing pose rigs and cached materials.
const Machined = preload("res://machined_shell.gd")
const CONTOUR := [Vector2(-0.70,-1.0),Vector2(0.70,-1.0),Vector2(1.0,-0.58),Vector2(1.0,0.60),
	Vector2(0.72,1.0),Vector2(-0.72,1.0),Vector2(-1.0,0.60),Vector2(-1.0,-0.58)]

static func torso(profile: int, width: float) -> ArrayMesh:
	# Five fitted cross sections run from the hip articulation to the collar.
	var chest: float = [0.252,0.231,0.233,0.244][profile]
	var depth: float = [0.155,0.129,0.148,0.143][profile]
	var waist: float = [0.158,0.143,0.151,0.166][profile]
	var levels := [Vector3(waist,0.024,0.103),Vector3(waist+0.008,0.105,0.113),
		Vector3(chest-0.046,0.244,depth-0.015),Vector3(chest,0.398,depth),
		Vector3(chest-0.026,0.472,depth-0.022),Vector3(0.108,0.522,0.089)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(levels.size()-1):
		for j in range(CONTOUR.size()):
			var k := (j+1)%CONTOUR.size()
			var a := _point(levels[i],CONTOUR[j],width)
			var b := _point(levels[i],CONTOUR[k],width)
			var c := _point(levels[i+1],CONTOUR[k],width)
			var d := _point(levels[i+1],CONTOUR[j],width)
			var out := Vector3((a+b+c+d).x,0,(a+b+c+d).z)
			Machined._face(tool,a,b,c,out)
			Machined._face(tool,a,c,d,out)
	for i in [0,levels.size()-1]:
		var section: Vector3 = levels[i]
		var out := Vector3.DOWN if i == 0 else Vector3.UP
		for j in range(CONTOUR.size()):
			Machined._face(tool,Vector3(0,section.y,0),_point(section,CONTOUR[j],width),
				_point(section,CONTOUR[(j+1)%CONTOUR.size()],width),out)
	return tool.commit()

static func _point(section: Vector3, corner: Vector2, width: float) -> Vector3:
	return Vector3(corner.x*section.x*width,section.y,corner.y*section.z)

static func plates(specs: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spec in specs:
		var spin := Basis.from_euler(spec[3]) if spec.size() == 4 else Basis.IDENTITY
		tool.append_from(Machined.chamfered(spec[1],spec[2]),0,Transform3D(spin,spec[0]))
	return tool.commit()

static func armor(profile: int, broad: float) -> ArrayMesh:
	var trim := []
	for side in [-1.0,1.0]:
		match profile:
			0: # Atlas: industrial sandwich plate and bolted lower guards.
				trim.append([Vector3(side*0.114,0.413,-0.151),Vector3(0.192,0.120,0.069),0.017,Vector3(-0.16,side*0.24,side*0.08)])
				trim.append([Vector3(side*0.112,0.260,-0.110),Vector3(0.134,0.135,0.049),0.013,Vector3(-0.28,side*0.34,side*0.15)])
				trim.append([Vector3(side*0.138,0.377,0.133),Vector3(0.123,0.212,0.055),0.014,Vector3(0.02,side*-0.24,side*0.13)])
			1: # Vega: narrow aerodynamic cheek panels rising into the collar.
				trim.append([Vector3(side*0.106,0.385,-0.121),Vector3(0.132,0.218,0.052),0.019,Vector3(0.36,side*0.47,side*-0.28)])
				trim.append([Vector3(side*0.102,0.349,0.126),Vector3(0.054,0.258,0.047),0.012,Vector3(0.19,0,side*0.32)])
			2: # Nova: overlapping collar fins and a narrow flexible waist.
				trim.append([Vector3(side*0.080,0.431,-0.133),Vector3(0.139,0.155,0.058),0.015,Vector3(-0.12,side*0.38,side*-0.52)])
				trim.append([Vector3(side*0.109,0.241,-0.109),Vector3(0.095,0.102,0.049),0.015,Vector3(-0.12,side*0.45,side*0.27)])
				trim.append([Vector3(side*0.106,0.386,0.146),Vector3(0.102,0.192,0.041),0.014,Vector3(0.0,side*-0.31,side*0.30)])
			3: # Echo: asymmetric modular bay on one side and a protected cable riser.
				var wide: bool = side < 0
				trim.append([Vector3(side*0.122,0.383,-0.125),Vector3(0.151 if wide else 0.105,0.197 if wide else 0.134,0.057),0.017,Vector3(-0.15,side*0.36,side*0.11)])
				trim.append([Vector3(side*0.104,0.345,0.139),Vector3(0.118 if wide else 0.068,0.225,0.071),0.016,Vector3(0.06,0,side*0.13)])
	# Floating spine cover; keep separate from hip and shoulder joints.
	trim.append([Vector3(0,0.319,0.146),Vector3(0.075*broad,0.280,0.038),0.009])
	return plates(trim)

static func fasteners(profile: int) -> ArrayMesh:
	var hardware := []
	var rear: float = [0.168,0.143,0.172,0.183][profile]
	for side in [-1.0,1.0]:
		for j in range(3):
			hardware.append([Vector3(side*0.116,0.318+j*0.034,rear),Vector3(0.042,0.011,0.015),0.003])
		hardware.append([Vector3(side*0.073,0.464,-0.159),Vector3(0.017,0.015,0.012),0.004])
	for j in range(3):
		hardware.append([Vector3(0,0.217+j*0.041,-0.133),Vector3(0.061,0.017,0.024),0.005])
	return plates(hardware)

static func boot(profile: int, side: float) -> ArrayMesh:
	var width: float = [0.151,0.127,0.132,0.145][profile]
	return plates([
		[Vector3(0,-0.041,-0.011),Vector3(width,0.052,0.249),0.016],
		[Vector3(0,0.007,-0.012),Vector3(width*0.94,0.090,0.225),0.025,Vector3(-0.10,side*0.055,0)],
	])

static func limb(span: float, near: float, far: float, profile: int, outer_side: float) -> ArrayMesh:
	# A closed asymmetric casing: narrow just at the joint, with a load-bearing
	# outer flank and relief on the inner elbow/knee. Not a scaled cylinder.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels := [-0.50,-0.408,-0.275,0.085,0.315,0.431,0.50]
	var bulge := [0.50,0.70,0.97,1.0,0.91,0.73,0.50]
	var rings: Array[PackedVector3Array] = []
	var oval: float = [0.82,0.65,0.73,0.83][profile]
	for r in range(levels.size()):
		var u: float = levels[r]+0.50
		var radius: float = lerpf(near,far,u)*bulge[r]
		var bend: float = outer_side*sin(u*PI)*radius*0.13
		var ring := PackedVector3Array()
		for j in range(18):
			var a := TAU*(j+0.5)/18.0
			var edge := 1.0 - 0.045*absf(sin(a))
			ring.append(Vector3(cos(a)*radius*edge+bend,levels[r]*span,sin(a)*radius*oval))
		rings.append(ring)
	_join_rings(tool,rings)
	return tool.commit()

static func shoulder(profile: int, side: float) -> ArrayMesh:
	# Scapula-height plates broad at the socket, rolling down toward the arm.
	var width: float = [0.146,0.101,0.113,0.122][profile]
	var depth: float = [0.142,0.135,0.124,0.127][profile]
	var heights := [-0.046,-0.025,0.014,0.055,0.071]
	var extents := [0.61,0.95,1.0,0.86,0.67]
	var rings: Array[PackedVector3Array] = []
	for i in range(heights.size()):
		var ring := PackedVector3Array()
		for j in range(18):
			var angle := TAU*(j+0.5)/18.0
			var across: float = cos(angle)*width*extents[i]
			var direction := sin(angle)
			var y: float = heights[i]-side*across*(0.18 if profile == 0 else 0.34)
			var z: float = direction*depth*extents[i]+across*side*([0.04,0.26,0.18,0.14][profile] as float)
			ring.append(Vector3(across,y,z))
		rings.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_join_rings(tool,rings)
	return tool.commit()

static func _join_rings(tool: SurfaceTool, rings: Array[PackedVector3Array]) -> void:
	var count := rings[0].size()
	for r in range(rings.size()-1):
		for j in range(count):
			var k := (j+1)%count
			var a := rings[r][j]
			var b := rings[r][k]
			var c := rings[r+1][k]
			var d := rings[r+1][j]
			var out := Vector3(a.x+b.x+c.x+d.x,0,a.z+b.z+c.z+d.z)
			_cast_face(tool,a,b,c,out)
			_cast_face(tool,a,c,d,out)
	for r in [0,rings.size()-1]:
		var ring := rings[r]
		var center := Vector3.ZERO
		for vertex in ring:
			center += vertex
		center /= float(count)
		var out := Vector3.DOWN if r == 0 else Vector3.UP
		for j in range(count):
			Machined._face(tool,center,ring[j],ring[(j+1)%count],out)

static func _cast_face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	# Shared radial normals across a curved casting, flat caps at real panel seams.
	var normal := (b-a).cross(c-a).normalized()
	var clockwise := normal.dot(out) < 0.0
	if clockwise:
		normal = -normal
	for vertex in [a,b,c] if clockwise else [a,c,b]:
		var radial := Vector3(vertex.x, 0, vertex.z).normalized()
		if radial.dot(normal) > 0.25:
			tool.set_normal(normal.lerp(radial,0.73).normalized())
		else:
			tool.set_normal(normal)
		tool.add_vertex(vertex)

static func edge_wear(profile: int, width: float) -> ArrayMesh:
	# Broken, non-luminous edge marks, concentrated on service-contact corners.
	var chips := []
	var side := -1.0 if profile in [0,3] else 1.0
	for i in range(4):
		var shift := float(i)
		var length: float = [0.031,0.018,0.026,0.012][i]
		chips.append([Vector3(side*(0.090+shift*0.016)*width,0.409+shift*0.006,-0.192+shift*0.004),
			Vector3(length,0.0035,0.0028),0.0009,Vector3(0.0,side*0.22,0.29+shift*0.04)])
	for i in range(3):
		chips.append([Vector3(-side*(0.06+float(i)*0.018),0.319-float(i)*0.017,0.170),
			Vector3(0.014+float(i)*0.008,0.003,0.003),0.001,Vector3(0,0,-0.42)])
	return plates(chips)

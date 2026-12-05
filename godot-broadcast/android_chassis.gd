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

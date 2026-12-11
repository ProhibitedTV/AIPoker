extends RefCounted
## Measured presentation paths, not a general navigation system.
const DEPARTURE := [Vector3(-2.50,0,2.23), Vector3(-2.50,0,3.10), Vector3(0,0,4.30)]
const PARK := Vector3(-8.48,0,11.49)
var road := PackedVector3Array()
var lengths := PackedFloat32Array()
var length := 0.0

func build(home: Vector3, concourse: PackedVector3Array, departure: Array = DEPARTURE, park: Vector3 = PARK) -> void:
	road.clear()
	lengths.clear()
	length = 0.0
	road.append(home)
	for point: Vector3 in departure:
		_append(point)
	for point: Vector3 in concourse:
		_append(point)
	_append(park)
	lengths.append(0.0)
	for i in range(1,road.size()):
		length += road[i-1].distance_to(road[i])
		lengths.append(length)

func _append(next: Vector3) -> void:
	if not road[-1].is_equal_approx(next):
		road.append(next)

func point(distance: float) -> Vector3:
	var d := clampf(distance,0,length)
	for i in range(1,lengths.size()):
		if d <= lengths[i]:
			return road[i-1].lerp(road[i], inverse_lerp(lengths[i-1],lengths[i],d))
	return road[-1]

func heading(distance: float, returning: bool) -> Vector3:
	var tangent := point(distance+0.60)-point(distance-0.60)
	return tangent.normalized() * (-1.0 if returning else 1.0)

func camera_position(distance: float) -> Vector3:
	# Stay on the poker side in both directions. A tangent extended behind
	# the returning player starts inside the cabinet and cuts across walls.
	const OFFSET := 2.05
	var anchor := point(distance-OFFSET)
	if distance < OFFSET:
		anchor -= heading(0.0,false)*(OFFSET-distance)
	var sight := (point(distance)-anchor).normalized()
	return anchor + sight.cross(Vector3.UP)*0.16 + Vector3.UP*2.08

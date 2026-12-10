extends RefCounted
## One indexed surface for all twelve upholstered panels and their perimeter welt.

const PANELS := 12
# Cross-section from the felt to the outside fascia (horizontal offset, elevation).
const PROFILE := [
	Vector2(-0.012, 0.875), Vector2(-0.004, 0.905), Vector2(0.014, 0.917),
	Vector2(0.040, 0.923), Vector2(0.102, 0.924), Vector2(0.138, 0.917),
	Vector2(0.151, 0.909), Vector2(0.156, 0.910), Vector2(0.161, 0.906),
	Vector2(0.161, 0.902), Vector2(0.158, 0.899), Vector2(0.172, 0.888),
	Vector2(0.180, 0.869), Vector2(0.180, 0.842)
]
# Keep the tuck narrow while giving the long, curved portions enough subdivisions.
const STATIONS := [0.0, 0.006, 0.014, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 0.986, 0.994]

static func build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := PROFILE.size()
	var columns := PANELS * STATIONS.size()
	for panel in range(PANELS):
		for station: float in STATIONS:
			var angle := TAU * (panel + station) / PANELS
			var tuck := 1.0 - smoothstep(0.0, 0.014, minf(station, 1.0 - station))
			for row in range(stride):
				var point: Vector2 = PROFILE[row]
				var slope: Vector2 = PROFILE[mini(row + 1, stride - 1)] - PROFILE[maxi(row - 1, 0)]
				var rx := 2.62 + point.x
				var rz := 1.345 + point.x
				var radial := Vector2(cos(angle) / rx, sin(angle) / rz).normalized()
				var color := Color("#90725d") if row >= 7 and row <= 9 else Color("#443947")
				surface.set_color(color.darkened(0.28 * tuck))
				surface.set_normal(Vector3(-slope.y * radial.x, slope.x, -slope.y * radial.y).normalized())
				surface.add_vertex(Vector3(rx * cos(angle), point.y - 0.005 * tuck, rz * sin(angle)))
	for column in range(columns):
		var a := column * stride
		var b := ((column + 1) % columns) * stride
		for row in range(stride - 1):
			for index: int in [a + row, a + row + 1, b + row, b + row, a + row + 1, b + row + 1]:
				surface.add_index(index)
	return surface.commit()

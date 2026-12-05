extends Node3D
## One focal work per assigned room, deliberately no prints at table edges or
## in the directional spine. The original Pit/Orbit/Ghost gallery stays intact.
const WallGallery = preload("res://wall_gallery.gd")
const Masterplan = preload("res://venue_masterplan.gd")
const ART := [
	["night-dealer","The Night Dealer",Vector3(-8.89,1.75,4.066),90.0,1.72,"#a58762"],
	["amber-hand","Amber Hand",Vector3(6.08,1.79,31.68),180.0,1.79,"#b69261"],
	["signal-exchange","Signal Exchange",Vector3(-6.36,1.76,23.24),0.0,1.68,"#57858b"],
	["vault-iris","Vault Iris",Vector3(6.27,1.82,31.94),0.0,1.75,"#966871",0.73],
	["night-shift","Night Shift",Vector3(-6.28,1.67,40.67),180.0,1.43,"#879bb5"],
	["skyline-nocturne","Skyline Nocturne",Vector3(4.48,1.88,45.038),180.0,1.86,"#60858f"],
]
const ROOMS := ["hall","salon","switchyard","vault","house","court"]
const SHOTS := {
	"art_hall":[Vector3(-5.01,1.98,4.82),Vector3(-8.88,1.63,4.065),52.0],
	"art_salon":[Vector3(3.64,2.03,26.84),Vector3(6.74,1.57,31.58),57.0],
	"art_switchyard":[Vector3(-3.47,2.08,28.47),Vector3(-6.35,1.54,23.33),56.0],
	"art_vault":[Vector3(3.42,2.13,36.47),Vector3(6.34,1.64,32.02),53.0],
	"art_house":[Vector3(-3.76,2.03,36.94),Vector3(-6.3,1.52,40.54),57.0],
	"art_court":[Vector3(0.29,2.07,41.52),Vector3(3.14,1.63,44.97),67.0],
}
var exhibits: Node3D

func _ready() -> void:
	exhibits = WallGallery.new()
	exhibits.prints = ART
	exhibits.name = "CuratedCollection"
	add_child(exhibits)

func smoke(used_footprints: Array[Rect2], master_furniture: Array[Rect2]) -> void:
	var panels: Array[MeshInstance3D] = exhibits.panels
	var obstructions := used_footprints.duplicate()
	obstructions.append_array(master_furniture)
	assert(panels.size() == ART.size() and SHOTS.size() == ART.size())
	for i in range(panels.size()):
		var panel := panels[i]
		var mount := panel.get_parent() as Node3D
		var art := panel.material_override as StandardMaterial3D
		var size: Vector2 = panel.mesh.size
		assert(size.is_equal_approx(Vector2.ONE*float(ART[i][4])))
		assert(art.albedo_texture.get_size() == Vector2(512,512))
		assert(panel.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert(mount.position.is_equal_approx(ART[i][2]))
		var half := (size.x+0.094)*0.5
		var bottom := mount.position.y-size.y*0.5-0.168
		var top := mount.position.y+(size.y+0.094)*0.5
		assert(bottom >= 0.48 and top <= 2.91)
		var x := mount.position.x
		var z := mount.position.z
		# The original foyer uses the side wall. The other five works use
		# end walls, intentionally different from their room names/features.
		var keep_out := Rect2(x-0.14,z-half,0.28,half*2) if i == 0 else Rect2(x-half,z-0.14,half*2,0.28)
		for furniture in obstructions:
			assert(not keep_out.intersects(furniture), "Furniture blocks curated art: "+str(ART[i][1]))
		if i == 0:
			assert(z+half < 5.38 and z-half > 3.15)
		else:
			var room: Rect2 = Masterplan.NEW_ROOMS[ROOMS[i]]
			assert(x-half >= room.position.x+0.40 and x+half <= room.end.x-0.40)
			assert(not keep_out.intersects(Masterplan.GRAND_SPINE))
		if ROOMS[i] == "court":
			assert(x-half > 2.90, "Skyline Nocturne crowds the central court feature")
	assert(find_children("*","Light3D",true,false).is_empty())
	print("CURATED ART SMOKE PASS: six focal walls, clear hierarchy, no art in door or game footprints")

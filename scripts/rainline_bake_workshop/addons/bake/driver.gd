@tool
extends EditorPlugin
func _enter_tree() -> void:
	print("BAKE DRIVER ENTER")
	call_deferred("_run")
func _run() -> void:
	var found: Node
	for i in range(160):
		var scene := EditorInterface.get_edited_scene_root()
		if scene:
			found = scene.get_node_or_null("LightmapGI")
			if found:
				break
		await get_tree().process_frame
	if not found:
		push_error("No edited LightmapGI")
		get_tree().quit(2)
		return
	print("LIGHTMAP_TARGET: ",found)
	EditorInterface.set_main_screen_editor("3D")
	EditorInterface.edit_node(found)
	for i in range(3):
		await get_tree().process_frame
	var base := EditorInterface.get_base_control()
	var submitted := false
	for node in base.find_children("*","Button",true,false):
		var b := node as Button
		if b.text == "Bake Lightmaps" and b.is_visible_in_tree():
			for child in b.get_children(true):
				print("LIGHTMAP_TOOL_CHILD: ",child.get_class())
				if child.has_signal("file_selected"):
					var dialog := child as Window
					dialog.hide()
					dialog.emit_signal("file_selected","res://venue.lmbake")
					submitted = true
					break
	if not submitted:
		push_error("The editor bake tool was not found")
		get_tree().quit(2)
		return
	for i in range(1000):
		if found.light_data != null:
			print("LIGHTMAP_DATA_READY")
			var data: LightmapGIData = found.light_data.duplicate()
			var inline_textures: Array[TextureLayered] = []
			for texture: TextureLayered in data.lightmap_textures:
				var layers: Array[Image] = []
				for layer in range(texture.get_layers()):
					layers.append(texture.get_layer_data(layer))
				var baked_texture := Texture2DArray.new()
				baked_texture.create_from_images(layers)
				inline_textures.append(baked_texture)
			data.lightmap_textures = inline_textures
			var saved := ResourceSaver.save(data,"res://venue.res")
			print("LIGHTMAP_BUNDLE: ",saved," receivers=",data.get_user_count())
			get_tree().quit(0 if saved == OK else 4)
			return
		await get_tree().create_timer(0.1).timeout
	push_error("No baked data")
	for d in base.find_children("*","AcceptDialog",true,false):
		if d.visible:
			print("DIALOG: ",d.title," ",d.dialog_text)
	get_tree().quit(3)

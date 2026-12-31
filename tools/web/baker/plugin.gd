@tool
extends EditorPlugin
## Step 2 of the browser build. Godot can only bake lightmaps from its editor,
## so this opens the scene there and presses the button.

const SCENES: PackedStringArray = ["res://scenes/web/hall_web.scn", "res://scenes/web/office_web.scn"]


func _ready() -> void:
	while EditorInterface.get_resource_filesystem().is_scanning():
		await get_tree().create_timer(0.5).timeout
	for scene: String in SCENES:
		if not OS.get_environment("ONLY").is_empty() and not scene.contains(OS.get_environment("ONLY")):
			continue
		await get_tree().create_timer(1.0).timeout
		await _bake(scene)
	get_tree().quit()


func _bake(scene: String) -> void:
	EditorInterface.open_scene_from_path(scene)
	await get_tree().create_timer(1.0).timeout
	var root: Node = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(root.get_node("BakedLight"))
	await get_tree().process_frame
	# otherwise the editor redraws its whole 3D view at every step of the bake
	EditorInterface.set_main_screen_editor("Script")
	await get_tree().create_timer(0.5).timeout
	for node: Node in EditorInterface.get_base_control().find_children("*", "Button", true, false):
		if (node as Button).text == "Bake Lightmaps" and (node as Button).is_visible_in_tree():
			print("baking ", scene)
			(node as Button).pressed.emit()
	# The room's lamps are in the textures now. Browsers give area lights no
	# shadows, so left on they would shine through the walls onto the lot.
	for node: Node in root.find_children("*", "Light3D", true, false):
		if (node as Light3D).light_bake_mode == Light3D.BAKE_STATIC and not root.get_path_to(node).get_concatenated_names().begins_with("Exterior"):
			(node as Light3D).visible = false
	print("save: %s" % error_string(EditorInterface.save_scene()))

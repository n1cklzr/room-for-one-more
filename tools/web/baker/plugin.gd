@tool
extends EditorPlugin
## Step 2 of the browser build. Godot can only bake lightmaps from its editor,
## so this opens the scene there and presses the button.

const SCENE: String = "res://scenes/web/office_web.scn"


func _ready() -> void:
	while EditorInterface.get_resource_filesystem().is_scanning():
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(1.0).timeout
	EditorInterface.open_scene_from_path(SCENE)
	await get_tree().create_timer(1.0).timeout
	var root: Node = EditorInterface.get_edited_scene_root()
	var bake: Node = root.get_node("BakedLight")
	EditorInterface.edit_node(bake)
	await get_tree().process_frame
	# otherwise the editor redraws its whole 3D view at every step of the bake
	EditorInterface.set_main_screen_editor("Script")
	await get_tree().create_timer(0.5).timeout
	for node: Node in EditorInterface.get_base_control().find_children("*", "Button", true, false):
		if (node as Button).text == "Bake Lightmaps":
			print("baking")
			(node as Button).pressed.emit()
	# The room's lamps are in the textures now. Browsers give area lights no
	# shadows, so left on they would shine through the walls onto the lot.
	for node: Node in root.get_node("Interior").find_children("*", "Light3D", true, false):
		(node as Light3D).light_cull_mask = 1 << 9
	print("save: %s" % error_string(EditorInterface.save_scene()))
	get_tree().quit()

class_name Zones
extends Node
## Office and hall are never both on screen while the door between them is
## shut, so only the one that can be seen is drawn.

const OFFICE_PARTS: PackedStringArray = ["Interior", "Exterior", "Wear", "BounceLight", "ProbeLobby", "ProbeDesk"]
## The office's outer wall.
const BORDER: float = 2.2

var office: Office
var hall: Hall
var door: SwingDoor
var cctv: Cctv
var office_on: bool = true
var hall_on: bool = true


func _ready() -> void:
	door = office.get_node("Interior/HallDoor/Swing") as SwingDoor
	cctv = office.get_node("Cctv") as Cctv


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var in_hall: bool = camera.global_position.x > BORDER
	var open: bool = door.amount > 0.0
	show_zones(open or not in_hall, open or in_hall or cctv.shows_hall())


func show_zones(want_office: bool, want_hall: bool) -> void:
	if want_office == office_on and want_hall == hall_on:
		return
	office_on = want_office
	hall_on = want_hall
	for part: String in OFFICE_PARTS:
		var node := office.get_node_or_null(part) as Node3D
		if node != null:
			node.visible = want_office
	hall.visible = want_hall
	Quality.limit_shadows(get_tree())

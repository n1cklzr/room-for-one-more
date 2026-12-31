class_name SaveGame
extends RefCounted
## What carries over between nights, as readable JSON.

const PATH: String = "user://save.json"
const VERSION: int = 1

var clerk_name: String = ""
var night: int = 1
var cash: int = 0
var seed_number: int = 0
var sealed_rooms: Array[int] = []
var dead_guests: Array[StringName] = []
var monsters_housed: int = 0
var opened_room_12: bool = false


func save(path: String = PATH) -> Error:
	# write next to the old file first, so a crash never leaves half a save
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({
		"version": VERSION, "clerk_name": clerk_name, "night": night, "cash": cash, "seed": seed_number, "sealed_rooms": sealed_rooms,
		"dead_guests": dead_guests, "monsters_housed": monsters_housed, "opened_room_12": opened_room_12,
	}, "\t"))
	file.close()
	return DirAccess.rename_absolute(path + ".new", path)


## Null if there is no save, or if it is damaged.
static func load_from(path: String = PATH) -> SaveGame:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return null
	var data: Dictionary = json.data
	if int(data.get("version", 0)) != VERSION:
		return null
	var game := SaveGame.new()
	game.clerk_name = str(data.get("clerk_name", ""))
	game.night = clampi(int(data.get("night", 1)), 1, 7)
	game.cash = maxi(int(data.get("cash", 0)), 0)
	game.seed_number = int(data.get("seed", 0))
	for room: Variant in data.get("sealed_rooms", []):
		game.sealed_rooms.append(int(room))
	for guest: Variant in data.get("dead_guests", []):
		game.dead_guests.append(StringName(str(guest)))
	game.monsters_housed = int(data.get("monsters_housed", 0))
	game.opened_room_12 = bool(data.get("opened_room_12", false))
	return game

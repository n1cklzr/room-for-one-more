class_name GuestProfile
extends Resource
## Everything about one guest that isn't a picture: papers, answers, habits.

## Folder below assets/rocketbox.
@export var look: StringName
@export var full_name: String
## How subtitles name them before you have seen an ID.
@export var stranger: String = "Man"
@export var human: bool = true
@export_range(0.0, 1.0) var wetness: float = 0.5
@export var blink_length: float = 0.18
## Movements while waiting, talking and handing over papers.
@export var idle: StringName = &"m_idle_neutral_01"
@export var talk: StringName = &"m_gestic_talk_neutral_01"

@export_group("ID card")
@export var id_name: String
@export var born: String
@export var id_address: String
@export var id_number: String
@export var expires: String

@export_group("Registration card")
@export var card_name: String
@export var card_address: String
@export var card_car: String
@export var plate: String
## Empty = the line stays blank although they signed it.
@export var signature: String

@export_group("At the desk")
@export var greeting: PackedStringArray = []
@export var answers: Dictionary[StringName, String] = {}
@export var on_key: String
@export var on_refuse: String
## Said when patience runs out.
@export var on_leave: String
## Answering the phone in their room, and through their door.
@export var on_call: String
@export var on_knock: String
## Questions they put up with before it costs patience.
@export_range(1, 6) var questions: int = 3
## In-game minutes they wait at the glass before leaving.
@export_range(10, 120) var patience: int = 70
@export var tip: int = 0

@export_group("Tells")
@export var soft_tells: Array[StringName] = []
@export var hard_tells: Array[StringName] = []

const TOPICS: Dictionary[StringName, String] = {
	&"from": "Where are you coming from?",
	&"stay": "How long are you staying?",
	&"alone": "Just you tonight?",
	&"why": "What brings you out here?",
}
const SOFT: Array[StringName] = [&"no_eye_contact", &"no_luggage", &"cash", &"long_pauses", &"asks_empty_rooms", &"expired_id",
	&"wrong_plate", &"gloves", &"laughs_late", &"wont_say_where", &"watches_lot"]
const HARD: Array[StringName] = [&"no_breath", &"slow_blink", &"late_reflection", &"no_weight_shift", &"dry_clothes",
	&"moves_when_ringing", &"blank_signature", &"address_is_motel", &"names_missing_room", &"mirrored", &"freezes_on_camera"]


## Everything wrong with this guest's data. Empty when it is fair and complete.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	for field: String in ["look", "full_name", "id_name", "born", "id_address", "id_number", "expires", "card_name", "card_address", "on_key", "on_refuse", "on_leave", "on_call", "on_knock"]:
		if String(get(field)).is_empty():
			found.append("%s has no %s" % [full_name, field])
	if greeting.is_empty():
		found.append(full_name + " says nothing on arrival")
	for topic: StringName in TOPICS:
		if answers.get(topic, "") == "":
			found.append("%s has no answer to '%s'" % [full_name, topic])
	for tell: StringName in soft_tells:
		if not SOFT.has(tell):
			found.append("%s has unknown soft tell %s" % [full_name, tell])
	for tell: StringName in hard_tells:
		if not HARD.has(tell):
			found.append("%s has unknown hard tell %s" % [full_name, tell])
	if human and not hard_tells.is_empty():
		found.append(full_name + " is human but shows a hard tell")
	if human and soft_tells.size() > 3:
		found.append(full_name + " is human with more than 3 soft tells")
	if human and signature.is_empty():
		found.append(full_name + " is human but didn't sign")
	if human and (blink_length < 0.10 or blink_length > 0.25):
		found.append(full_name + " is human but doesn't blink like one")
	if not human and hard_tells.size() < 2:
		found.append(full_name + " isn't human but shows fewer than 2 hard tells")
	return found

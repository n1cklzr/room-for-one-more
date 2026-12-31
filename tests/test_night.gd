class_name TestNight
extends RefCounted
## Night rules without a scene: clock, rooms, money, guests, script, saving.

var _check: Callable


func _init(check: Callable) -> void:
	_check = check


func run() -> void:
	_clock()
	_rooms()
	_money()
	_profiles()
	_night_one()
	_random_nights()
	_saving()


func _clock() -> void:
	_check.call(NightClock.text_at(0) == "11:00 PM", "the night starts at 11:00 PM")
	_check.call(NightClock.text_at(60) == "12:00 AM", "midnight reads 12:00 AM")
	_check.call(NightClock.text_at(420) == "6:00 AM", "the night ends at 6:00 AM")
	var round_trip: bool = true
	for minute: int in NightClock.LENGTH + 1:
		round_trip = round_trip and NightClock.minute_of(NightClock.text_at(minute)) == minute
	_check.call(round_trip, "every minute survives being written and read")
	_check.call(NightClock.minute_of("7:00 AM") == -1 and NightClock.minute_of("soon") == -1, "times outside the night are refused")
	var clock := NightClock.new()
	var seen: Array[int] = []
	clock.minute_passed.connect(func(minute: int) -> void: seen.append(minute))
	clock.advance(30.0)
	clock.advance(1000.0)
	_check.call(seen == range(1, 421) and clock.is_over(), "no minute is skipped or repeated when time jumps")
	var real := NightClock.new()
	real.advance(8.0 * 60.0 - 0.5)
	_check.call(not real.is_over(), "a night lasts eight real minutes")


func _rooms() -> void:
	var board := RoomBoard.new(6)
	_check.call(board.take(3, &"a") and not board.take(3, &"b"), "a room can't be given out twice")
	_check.call(not board.take(7, &"b"), "room 7 doesn't exist on night 1")
	board.seal(4)
	_check.call(not board.take(4, &"b"), "a sealed room can't be given out")
	_check.call(board.free_rooms() == [1, 2, 5, 6] and board.room_of(&"a") == 3 and board.guest_in(3) == &"a", "the board knows who is where")


func _money() -> void:
	var ledger := Ledger.new(0, 144)
	ledger.earn(48, "Room 1")
	ledger.earn(48, "Room 3")
	_check.call(ledger.short_by() == 48 and not ledger.pay_rent() and ledger.cash == 96, "a short drawer can't pay and keeps its cash")
	ledger.earn(48, "Room 4")
	_check.call(ledger.pay_rent() and ledger.cash == 0, "three rooms pay the rent of night 1")
	_check.call(ledger.lines.size() == 4, "every dollar is on the list")


func _profiles() -> void:
	for file: String in DirAccess.get_files_at("res://data/guests"):
		var guest := load("res://data/guests/" + file.trim_suffix(".remap")) as GuestProfile
		_check.call(guest != null and guest.problems().is_empty(), "%s: %s" % [file, ", ".join(guest.problems()) if guest != null else "won't load"])
	var fake := GuestProfile.new()
	fake.full_name = "Test"
	fake.hard_tells = [&"no_breath"]
	_check.call("\n".join(fake.problems()).contains("human but shows a hard tell"), "a human with a hard tell is caught")
	fake.human = false
	_check.call("\n".join(fake.problems()).contains("fewer than 2 hard tells"), "a monster with one hard tell is caught")


func _night_one() -> void:
	var plan := load("res://data/nights/night_1.tres") as NightPlan
	_check.call(plan.problems(48).is_empty(), "night 1: " + ", ".join(plan.problems(48)))
	_check.call(plan.arrivals().size() == 5 and plan.arrivals().all(func(g: GuestProfile) -> bool: return g.human), "night 1 has five guests, all human")
	# admit everyone who fits
	var night := Night.new(plan)
	var heard: Array[NightEvent] = []
	night.event_started.connect(func(event: NightEvent) -> void: heard.append(event))
	night.guest_arrived.connect(func(_guest: GuestProfile) -> void:
		if not night.board.free_rooms().is_empty():
			night.give_key(night.board.free_rooms()[0])
		else:
			night.refuse())
	night.advance(481.0)
	_check.call(night.outcome == Night.Outcome.SURVIVED and night.board.free_rooms().is_empty(), "night 1 is won by housing four guests")
	_check.call(night.refused.size() == 1 and night.refused[0].full_name == "Irene Voss", "Irene finds the motel full")
	_check.call(night.ledger.cash == 4 * 48 + 5 - 144, "the money adds up, tips included")
	_check.call(heard.size() == 6, "every other event of night 1 happens")
	_finish(night)
	# refuse everyone
	night = Night.new(plan)
	night.guest_arrived.connect(func(_guest: GuestProfile) -> void: night.refuse())
	night.advance(481.0)
	_check.call(night.outcome == Night.Outcome.FIRED, "refusing everyone gets you fired")
	_finish(night)
	# ignore everyone
	night = Night.new(plan)
	night.advance(481.0)
	_check.call(night.outcome == Night.Outcome.FIRED and night.walked_out.size() == 5, "ignored guests leave, and it costs the job")
	# questions
	night = Night.new(plan)
	night.clock.jump_to(NightClock.minute_of("11:50 PM"))
	night.refuse()
	night.advance(3.0)
	_check.call(night.at_glass != null and night.at_glass.full_name == "Tessa Quill", "the next guest steps up when the glass is free")
	var before: float = night.patience_left()
	_check.call(night.ask(&"from") != "" and night.ask(&"why") != "" and is_equal_approx(night.patience_left(), before), "two questions are free with Tessa")
	night.ask(&"alone")
	_check.call(night.patience_left() < before - 0.1, "a third one costs patience")
	_check.call(night.ask(&"alone") == "", "nobody answers the same question twice")
	_check.call(not night.give_key(2) and night.at_glass != null, "a taken room can't be handed over")


## Lambdas that mention the night would keep it alive forever.
func _finish(night: Night) -> void:
	for source: Signal in [night.guest_arrived, night.event_started, night.ended]:
		for link: Dictionary in source.get_connections():
			source.disconnect(link["callable"] as Callable)


## Whatever the clerk does, the rules hold.
func _random_nights() -> void:
	var plan := load("res://data/nights/night_1.tres") as NightPlan
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var broken: int = 0
	var fired: int = 0
	for run_number: int in 2000:
		var night := Night.new(plan)
		var endings: Array[Night.Outcome] = []
		night.ended.connect(func(how: Night.Outcome) -> void: endings.append(how))
		while night.outcome == Night.Outcome.RUNNING:
			night.advance(rng.randf_range(1.0, 25.0))
			if night.at_glass == null:
				continue
			match rng.randi_range(0, 3):
				0: night.give_key(rng.randi_range(0, 8))
				1: night.ask(GuestProfile.TOPICS.keys()[rng.randi_range(0, 3)])
				2: night.refuse()
		var housed: int = 4 - night.board.free_rooms().size()
		var tips: int = 0
		for line: Array in night.ledger.lines:
			tips += line[1] if line[0] == "Tip" else 0
		var income: int = housed * 48 + tips
		var gone: int = night.refused.size() + night.walked_out.size() + housed
		var fair: bool = (night.outcome == Night.Outcome.SURVIVED) == (income >= 144)
		fired += int(night.outcome == Night.Outcome.FIRED)
		if endings.size() != 1 or not fair or gone > 5 or night.ledger.cash != income - (144 if income >= 144 else 0):
			broken += 1
		_finish(night)
	_check.call(broken == 0, "%d of 2000 random nights broke a rule" % broken)
	_check.call(fired > 100 and fired < 1990, "random clerks both win and lose (%d of 2000 fired)" % fired)


func _saving() -> void:
	var path: String = "user://test_save.json"
	var game := SaveGame.new()
	game.clerk_name = "R. \"Bo\" Ünal"
	game.night = 4
	game.cash = 53
	game.sealed_rooms = [3, 6]
	game.dead_guests = [&"ray"]
	_check.call(game.save(path) == OK, "the game saves")
	var back: SaveGame = SaveGame.load_from(path)
	_check.call(back != null and back.clerk_name == game.clerk_name and back.night == 4 and back.cash == 53
			and back.sealed_rooms == game.sealed_rooms and back.dead_guests == game.dead_guests, "a save comes back the same")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ \"version\": 1, \"night\":")
	file.close()
	_check.call(SaveGame.load_from(path) == null, "a damaged save is refused, not half loaded")
	DirAccess.remove_absolute(path)
	_check.call(SaveGame.load_from(path) == null, "no save is no problem")

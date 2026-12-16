extends SceneTree
## godot --headless --path . --script tests/test_medals.gd
const Medals := preload("res://game/medals.gd")
const Profile := preload("res://game/profile.gd")
var failures := 0


func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)


func flight(level: int, hits: int, collected: int, elapsed := 61.0) -> Dictionary:
	return {
		"level": level, "pilot": 0, "elapsed": elapsed, "hits": hits,
		"picked_count": collected, "stage": {"time": 60.0},
		"coins": 0, "kills": 0, "chain_best": 0
	}


func test_thresholds() -> void:
	var profile := Profile.new()
	profile.volatile_mode = true
	var data: Dictionary = profile.data
	var fresh := Medals.list_for(data)
	check(fresh.size() == 30 and Medals.total(data) == 0, "start empty")
	var names := {}
	for medal in fresh:
		check(not names.has(medal.name), "unique name")
		names[medal.name] = true
		check(medal.name.length() <= 6 and medal.desc.length() <= 17, medal.name)
		check(not medal.earned, "nothing earned at launch")
	check(fresh[29].desc == "？？？", "last award is hidden")
	profile.reward(flight(1, 1, 12), false)
	check(Medals.rating(data, 1) == 0, "failed flight gives no stars")
	profile.reward(flight(1, 1, 1), true)
	check(Medals.mask_for(data, 1) == Medals.FINISH, "finish only")
	profile.reward(flight(1, 1, 2), true)
	check(Medals.mask_for(data, 1) == 5, "collection independent of hit")
	profile.reward(flight(1, 0, 0), false)
	check(Medals.mask_for(data, 1) == 5, "no clean star on failure")
	var new := profile.reward(flight(1, 0, 0), true)
	check(Medals.rating(data, 1) == 3 and "三星入手" in new, "replay earns clean star")
	check(profile.reward(flight(1, 1, 1), true).is_empty(), "no repeat awards")
	check(Medals.rating(data, 1) == 3, "cannot lose stars")
	check(Medals.rating(data, 0) == 0 and Medals.rating(data, 256) == 0, "bounds")
	profile.reward(flight(5, 0, 1, 25.01), true)
	check(Medals.mask_for(data, 5) == 3, "boss pickup lower bound")
	check(not Medals.list_for(data)[22].earned, "missed time goal")
	profile.reward(flight(5, 0, 2, 25), true)
	check(Medals.rating(data, 5) == 3 and Medals.list_for(data)[22].earned, "boss goals")
	var outside := profile.reward(flight(0, 1, 0, 299.9), false)
	check("2016" not in outside and "只靠翅膀" in outside, "endless goals")
	check("2016" in profile.reward(flight(0, 1, 1, 300), false), "five minute mark")


func test_catalogue() -> void:
	var profile := Profile.new()
	profile.volatile_mode = true
	check(Medals.TOTAL_ITEMS==61 and Medals.COMPLETE_CATALOG==(1<<61)-1, "all 61 stable pickup bits")
	for missing in [0,53,59,60]:
		profile.data.items = Medals.COMPLETE_CATALOG ^ (1 << missing)
		check("全都试过" not in profile.reward(flight(0,1,1,9.),false), "missing item %d"%missing)
		check(not Medals.list_for(profile.data)[25].earned,"new profile still collecting")
	profile.data.items |= 1 << 60
	check("全都试过" in profile.reward(flight(0,1,1,9.),false), "pick up item 60 last")
	check("全都试过" not in profile.reward(flight(0,1,1,9.),false), "award once only")
	for pilot in 8:
		var run := flight(0, 1, 10, 305)
		run.pilot = pilot
		run.coins = 42
		run.chain_best = 26
		run.kills = 130
		profile.reward(run, false)
	profile.reward(flight(0, 1, 0, 45), false)
	profile.reward(flight(1, 1, 0), true)
	for level in range(1, 256):
		if level == 5: profile.reward(flight(5, 0, 0, 20), true)
		profile.reward(flight(level, 0, Medals.target(level)), true)
		check(Medals.total(profile.data) == 3 * level, "total at %d" % level)
		if level == 14: check(not Medals.list_for(profile.data)[28].earned, "chapter incomplete")
		if level == 15: check(Medals.list_for(profile.data)[28].earned, "chapter complete")
		if level == 254: check(not Medals.list_for(profile.data)[29].earned, "last room remains")
	check(Medals.total(profile.data) == 765, "every star")
	for award in Medals.list_for(profile.data):
		check(award.earned and award.desc != "？？？", award.name + " reachable")
	var loaded := Profile.new()
	loaded.data = JSON.parse_string(JSON.stringify(profile.data))
	loaded._normalise()
	check(Medals.total(loaded.data) == 765, "persistent stamps")
	check(loaded.data.medals == profile.data.medals, "persistent achievements")
	loaded.data.room_stars = {"1": "x", "0": 7, "99": 17, "21": 5.0}
	loaded._normalise()
	check(loaded.data.room_stars == {"21": 5}, "ignore malformed star entries")
	check(Medals.rating(loaded.data, 2) == 1, "legacy progress gets credit")


func _initialize() -> void:
	test_thresholds()
	test_catalogue()
	print("Medals: 30 achievements and 765 room stars. %d errors." % failures)
	quit(1 if failures > 0 else 0)

extends SceneTree
## godot --headless --path . --script tests/test_profile.gd
## Keep all writes in a dedicated file separate from the player's progress.

const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
var _errors := 0
var _path := "user://test-flight-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_errors += 1
		push_error(reason)


func _fresh() -> Profile:
	var profile := Profile.new()
	profile.path = _path
	profile.load_disk()
	return profile


func _set_primary(contents: String) -> void:
	var file := FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(contents)
	file.close()


func _initialize() -> void:
	var profile := _fresh()
	var arena := Arena.new()
	arena.setup(1, 1, {"seed": 4294967279}, profile.data)
	arena.elapsed = 60.25
	arena.coins = 7
	arena.kills = 9
	arena.chain_best = 5
	profile.data.pilot = 1
	profile.data.music = false
	profile.reward(arena, true)
	var readback := _fresh()
	_check(readback.data.pilot == 1 and not readback.data.music, "pilot and music settings")
	_check(readback.data.coins == 19 and readback.data.max_level == 2, "clear reward and progress")
	_check(readback.data.kills == 9 and readback.data.chain == 5, "kills and largest chain")
	arena.free()
	var resumed := Arena.new()
	resumed.setup(readback.data.max_level, readback.data.pilot, {}, readback.data)
	_check(resumed.level == 2 and resumed.pilot == 1, "resume with selected plane")
	readback.reward(resumed, false)
	_check(_fresh().data.max_level == 2 and _fresh().data.cleared == 1, "retry from room entrance")
	resumed.free()

	arena = Arena.new()
	arena.setup(0, 0, {}, readback.data)
	for seconds in [16.75, 122.125, 3.25, 8.0, 6.125, 55.5]:
		arena.elapsed = seconds
		readback.reward(arena, false)
	arena.free()
	readback = _fresh()
	_check(readback.data.best == 122.125 and readback.data.best_by[0] == 122.125, "best times")
	_check(readback.data.recent == [55.5, 6.125, 8.0, 3.25, 122.125], "last five runs")
	_check(readback.data.max_level == 2 and readback.data.cleared == 1, "endless does not erase adventure checkpoint")
	_check(not FileAccess.file_exists(_path + ".tmp"), "successful save leaves no temporary file")
	var backup := FileAccess.get_file_as_string(_path + ".bak")
	_set_primary('{"max_level":')
	readback = _fresh()
	_check(readback.data.best == 122.125 and readback.data.max_level == 2 and readback.data.cleared == 1, "recover interrupted write")
	readback.save()
	_check(FileAccess.get_file_as_string(_path + ".bak") == backup, "preserve known-good backup")
	_check(_fresh().data.best == 122.125, "replace corrupt primary")
	_set_primary('{"pilot":999,"best_by":["abc"],"recent":[null],"unknown":{"ignored":true}}')
	readback = _fresh()
	_check(readback.data.pilot == 7 and readback.data.best_by.size() == 8, "range and array guards")
	_check(not readback.data.has("unknown") and readback.data.recent.is_empty(), "reject malformed checkpoint")

	for mask in [(1<<48)-1, (1<<53)|1, (1<<54)-1, (1<<60)-1, (1<<60)|1, (1<<61)-1]:
		var catalog:=_fresh()
		catalog.data.items=mask
		catalog.save()
		var restored:=_fresh()
		_check(restored.data.items==mask and catalog.data.items is int,"catalog round trip %d"%mask)
		_check(restored.data.catalog_version==61,"catalog version")
		if mask>=(1<<53):
			var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(_path))
			_check(raw.items is String and raw.items==str(mask),"exact decimal mask")
	for invalid in [-1, "-1", "1.25", 1.25, [], null]:
		_set_primary(JSON.stringify({"catalog_version":60,"items":invalid}))
		var rejected:=_fresh()
		_check(rejected.data.items==0 and not Profile.Medals.list_for(rejected.data)[25].earned,"invalid collection cannot grant a medal")
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(_path + suffix):
			_check(DirAccess.remove_absolute(_path + suffix) == OK, "clean up temporary profile")
	print("Profile: isolated save, reload, checkpoint and backup. %d errors." % _errors)
	quit(0 if _errors == 0 else 1)

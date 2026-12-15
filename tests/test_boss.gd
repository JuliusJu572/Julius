extends SceneTree
# godot --headless --path . -s tests/test_boss.gd
# Optional visual inspection (windowed): append -- --sheet=/tmp/julius-faces.png

const Boss := preload("res://game/boss.gd")
const FIELD := Rect2(0.0, 0.0, 400.0, 620.0)

var failures := 0
var shots := 0
var player := Vector2.ZERO
var index := 0
var kinds := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	if failures < 12:
		push_error("Boss %d: %s" % [index, message])
	failures += 1


func _check_orb(pos: Vector2, velocity: Vector2, kind: int) -> void:
	_check(FIELD.has_point(pos), "spawn outside arena")
	_check(pos.distance_squared_to(player) >= 28.0 * 28.0, "spawn on player")
	_check(velocity.is_finite() and velocity.length() > 40.0 and velocity.length() < 180.0, "speed")
	_check(kind in [0, 1, 2], "unknown enemy kind")
	kinds[kind] = true
	shots += 1


func _run() -> void:
	var names := {}
	var boss := Boss.new()
	root.add_child(boss)
	boss.orb.connect(_check_orb)
	_check(Boss.Atlas.FACES.size() == 51, "expected 51 faces")
	for k in range(1, 52):
		index = k
		var who := Boss.title(index)
		_check(not who.is_empty() and not names.has(who), "missing or duplicate title")
		names[who] = true
		_check(not Boss.hint(index).is_empty(), "missing hint")
		boss.setup(index, 60.0)
		_check(boss.hp == boss.max_hp and boss.hp == 60.0, "reset")
		var start := shots
		var signatures := 0
		var last_pos := boss.position
		const FPS := 60
		for tick in 45 * FPS:
			var t := tick / float(FPS)
			player = Vector2(200 + 186 * sin(t * 1.85), 310 + 296 * cos(t * 1.25))
			if tick == FPS * 15 or tick == FPS * 30:
				boss.hit(21.0)
			boss.step(1.0 / FPS, player)
			_check(FIELD.grow(-boss.radius).has_point(boss.position), "position")
			_check(last_pos.distance_to(boss.position) < 16.0, "teleport")
			if not boss._dashes.is_empty():
				signatures += 1
			if tick == FPS * 3 / 2:
				_check(shots == start, "insufficient warning")
			last_pos = boss.position
		_check(shots > start or signatures > 0, "no attacks")
		_check(shots - start <= 320, "excessive rate")
		_check(boss.hp == 18.0, "incorrect damage")
		boss.hit(400.0)
		var before := shots
		boss.step(1.0, player)
		_check(boss.hp == 0.0 and shots == before and boss.position == last_pos, "death")
	boss.free()
	_check(kinds.size() == 3, "missing attack kind")
	if failures == 0:
		print("Bosses OK: %d unique names, 45 seconds each, %d safe orbs" % [names.size(), shots])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):
			await _sheet(arg.trim_prefix("--sheet="))
	quit(1 if failures > 0 else 0)


func _sheet(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		_check(false, "contact sheet requires a renderer")
		return
	var view := SubViewport.new()
	view.size = Vector2i(1152, 792)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		view.msaa_2d = Viewport.MSAA_4X
	root.add_child(view)
	for j in 51:
		var stamp := Boss.new()
		stamp.setup(j + 1, 3.0)
		stamp.position = Vector2(64 + (j % 9) * 128, 67 + floori(j / 9.0) * 132)
		stamp.scale = Vector2.ONE * 1.14
		view.add_child(stamp)
	await RenderingServer.frame_post_draw
	var result := view.get_texture().get_image().save_png(path)
	_check(result == OK, "could not save sheet")
	view.free()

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


# Strip out absolute field position, raw shot speed, health, radius, name,
# texture and encounter number. Compare the timing and geometry of a turn.
func _score(boss: Boss) -> Array:
	var out := []
	for dash in boss._dashes:
		_check(dash.at >= Boss.NOTICE and dash.duration >= .35,"dash before tell")
		out.append(["dash",roundi((dash.at-Boss.NOTICE)*100),roundi((dash.b-dash.a).length())])
	for pulse in boss._pulses:
		_check(pulse.at >= Boss.NOTICE, "orb before tell")
		out.append([pulse.kind,roundi((pulse.at-Boss.NOTICE)*100),
			roundi(rad_to_deg(pulse.velocity.angle())),roundi(pulse.point.distance_to(boss.position))])
	return out


func _check_rehearsal(boss: Boss, plays: Dictionary, poses: Dictionary) -> void:
	# Equalize starting pose, radius, HP, target and history. Compare gameplay
	# with motion on and off, including the moment an attack is locked.
	var pose := []
	var score := []
	for reduced in [false,true]:
		boss.setup(index, 60)
		boss.reduced_motion = reduced
		boss.radius = 34
		boss._new_round = .01
		player = Vector2(249,343)
		boss.step(1.0/60,player)
		var plan := _score(boss)
		_check(not plan.is_empty(), "empty opening")
		if reduced:
			_check(plan == score,"reduced motion changed attack")
		else:
			score = plan
			_check(not plays.has(plan), "duplicate attack with %s"%plays.get(plan))
			plays[plan] = index
		boss.hit(47)
		for j in 45:
			player += Vector2(-.5,1)
			boss.step(1.0/60,player)
			var sample := boss._pose()
			if reduced:
				_check(sample == Vector4(0,1,1,0),"motion leaked")
			elif j % 7 == 0:
				pose.append(sample)
		_check(_score(boss) == plan,"retargeted during warning")
	_check(not poses.has(pose), "duplicate anticipation with %s"%poses.get(pose))
	poses[pose] = index
	boss.reduced_motion = false


func _run() -> void:
	var names := {}
	var plays := {}
	var poses := {}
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
		_check_rehearsal(boss,plays,poses)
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
			if tick % 6 == 0:
				var pose := boss._pose()
				_check(pose.is_finite() and pose.y >= .74 and pose.y <= 1.26 and pose.z >= .74 and pose.z <= 1.26 and absf(pose.w) <= 7.0, "pose exceeded bounds")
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
		print("Bosses OK: %d names, %d attack plans, %d poses, 45 seconds each, %d safe orbs" % [names.size(), plays.size(), poses.size(), shots])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):
			await _sheet(arg.trim_prefix("--sheet="))
		if arg.begins_with("--warnings="):
			await _warnings(arg.trim_prefix("--warnings="))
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


func _warnings(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		_check(false,"attack sheet requires a renderer")
		return
	var view := SubViewport.new()
	view.size = Vector2i(1600,1860)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for row in 3:
		for col in 4:
			var field := ColorRect.new()
			field.position = Vector2(400*col,620*row)
			field.size = Vector2(398,618)
			field.clip_contents = true
			view.add_child(field)
			var stamp := Boss.new()
			field.add_child(stamp)
			stamp.setup([1,3,5,7,14,16,24,31,36,42,48,51][row*4+col],60)
			if row == 2 and col == 3: stamp.hit(51)
			for j in 106:
				stamp.step(1.0/60, Vector2(151+sin(j*.06)*80,425))
	await RenderingServer.frame_post_draw
	_check(view.get_texture().get_image().save_png(path) == OK,"could not save warning sheet")
	view.free()

extends SceneTree
## Seven controlled takes, not a score run. Disable other spawns and give the
## emitter a centered starting mark. Arena still owns all launch timings,
## motion, contacts, the pickup, stains and HUD. No protection or damage cheats.
## Godot 4.8 Movie Maker uses the project window overrides for the AVI size.
## In a temporary copy set width_override to 540 and height_override to 1170.
## godot --resolution 540x1170 --fixed-fps 30 --write-movie /tmp/sources.avi --script scripts/emitter_replay.gd
## ffmpeg -i /tmp/sources.avi -vf scale=in_range=pc:out_range=tv -color_range tv -c:v libx264 -crf 15 -pix_fmt yuv420p -movflags +faststart -an builds/Sources.mp4

const DEST := "res://builds/Sources"
const STEP := 1.0 / 60.0
const FRAMES := [127, 144, 128, 163, 111, 65, 125]
const NAMES := ["ring", "star", "surf", "pulse", "spiral", "cross", "stop"]
const LAUNCHES := [5, 5, 5, 7, 90, 21, 1]
const INITIAL := [14, 20, 15, 10, 1, 12, 14]
const ACTION := 6
const CENTER := Vector2(200, 255)
var game
var take := 0
var frame := 0
var was_fired := 0
var impact := -1
var saved := 0
var failed := false
var before: Image
var witnesses := []
var at_impact := PackedVector2Array()
var finger := Vector2.ZERO
var planned := Vector2.ZERO


func _initialize() -> void:
	seed(141125)
	game = preload("res://main.tscn").instantiate()
	game.profile.volatile_mode = true
	root.add_child.call_deferred(game)
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST)) == OK,
		"Could not create the PNG directory")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error("Take %s frame %d. %s" % [NAMES[take], frame, why])


func _start() -> void:
	game.preview = true
	game.data.vibrate = false
	game.audio.configure(false, false)
	game.play(0, {"seed": 500 + take})
	game.change("play")
	var a = game.arena
	a.dots.clear()
	a.items.clear()
	a.spawn_cd = 60
	a.wave_cd = 60
	a.emitter.live = false
	a.item_cd = 60
	a.safe = 0
	# Skip the live scheduling lottery and the triangle in this close-up.
	# All charges and volleys run on their real timers from here.
	a.emitter.next_at = STEP
	a.emitter.issued = 0 if take == ACTION else take
	planned = _path(0)
	a.player = planned
	a.target = a.player
	a.emitter._plan(a)
	a.emitter.marker=Vector2(200,121) if take in [2,4,5] else CENTER
	a.emitter._down=1.
	a.step(STEP)
	_check(not a.emitter.source.is_empty(), "Emitter missing")
	if failed: return
	if take == ACTION: a._spawn_item(14, CENTER + Vector2.DOWN * 16)
	for i in 26: a.step(STEP)
	_check(a.relative and a.sensitivity > 0, "Expected relative drag controls")
	finger = planned
	a.begin_drag(finger)
	was_fired = 0


func _path(t: float) -> Vector2:
	if take == ACTION:
		# Cross the gap between the bottom two dots, collect the spinner
		# inside the ring and fly through the fixed source.
		return Vector2(200 + 70*smoothstep(2.34,3.51,t), 486 - 291*smoothstep(1.26,2.06,t))
	if take==1:return Vector2(21,568)
	if take==2:return Vector2(186,590)
	if take in [4,5]:return Vector2(68,578)
	if take == 3:
		return Vector2(217, 570+9*sin(t*1.7))
	var y := 560 if take == 2 else 531
	return Vector2(200+57*sin(t*1.34)*smoothstep(.2,1.9,t)*(1-smoothstep(3,4.1,t)), y-14*sin(t*1.9))


func _save(image: Image, name: String) -> void:
	_check(image != null and image.save_png(DEST + "/" + name + ".png") == OK, "PNG " + name)
	saved += 1


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	_save(root.get_texture().get_image(), name)


func _remember() -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	before = root.get_texture().get_image()


func _contact(a) -> void:
	if impact < 0 and a.kills == 0:
		if a.player.distance_to(CENTER) < 95: _remember()
		return
	if impact < 0:
		impact = frame
		_check(a.buffs.has(14) and a.picked_count == 1, "The real spinner must be collected")
		_check(a.emitter.source.is_empty() and a.kills == 1, "Only the source should be hit")
		_check(witnesses.size() == 14 and a.dots.size() == 14, "All fourteen dots must survive")
		for shot in witnesses:
			_check(a.dots.has(shot), "Missing original dot")
			at_impact.append(shot.p)
		print("Contact at frame %d. Kills %d, surviving dots %d." % [frame, a.kills, a.dots.size()])
		if DisplayServer.get_name() != "headless": _save(before, "stop-before")
		_capture("stop-after")
	if frame == impact + 18:
		for i in witnesses.size():
			var shot = witnesses[i]
			_check(a.dots.has(shot) and shot.p.distance_to(at_impact[i]) > 50, "A launched dot stopped")
		_check(a.hits == 0 and a.kills == 1 and a.dots.size() == 14, "Unexpected contact after 0.6s")
		print("0.6 s later. All 14 remain live, first dot travelled %.2f px." %
			witnesses[0].p.distance_to(at_impact[0]))
		_capture("stop-plus-600ms")


func _process(_dt: float) -> bool:
	if not game.is_node_ready(): return false
	if frame == 0: _start()
	if failed:
		quit(1)
		return false
	var a = game.arena
	for sub in 2:
		var point := _path(a.elapsed)
		# Send a physical finger delta, independent of the plane's current
		# position. Let the flight controller spend it over its usual ticks.
		var delta: Vector2 = (point - planned) / a.sensitivity
		planned = point
		finger += delta
		a.drag_to(finger, delta)
		a.step(STEP)
		_check(a.target.distance_to(planned) < .01, "Relative path drift")
	_check(not a.done and a.hits == 0, "Unexpected crash")
	var count: int = a.emitter.fired
	if count >= 1 and was_fired == 0:
		_check(a.dots.size() == INITIAL[take]+1, "First volley size")
		_capture(NAMES[take] + "-first")
		if take == ACTION:
			witnesses = a.dots.filter(func(d): return d.has("volley"))
	was_fired = count
	if frame == 10: _capture(NAMES[take] + "-warning")
	if frame == [56, 59, 75, 64, 80, 60, 51][take]: _capture(NAMES[take] + "-mid")
	if take == ACTION: _contact(a)
	frame += 1
	if frame < FRAMES[take]: return false
	print("%s. Launches %d, kills %d, hits %d." % [NAMES[take], count, a.kills, a.hits])
	_check(count == LAUNCHES[take], "Unexpected number of launches")
	if take == ACTION:
		_check(impact >= 0 and frame > impact + 18, "No full contact sequence")
		_check(a.kills == 1 and a.emitter.source.is_empty(), "Source should never launch again")
		if DisplayServer.get_name() != "headless": _check(saved == 24, "Missing PNG")
		print("End of replay. Saved %d images. Success %s." % [saved, not failed])
		quit(1 if failed else 0)
		return false
	take += 1
	frame = 0
	return false

extends SceneTree
## Compare rendering paths using the *same* stage and fixed inputs. Run sequentially.
## godot --resolution 540x1080 --always-on-top --disable-vsync --max-fps 0 --rendering-method gl_compatibility --rendering-driver opengl3 -s scripts/bench_renderer.gd
## godot --resolution 540x1080 --always-on-top --disable-vsync --max-fps 0 --rendering-method mobile --rendering-driver metal -s scripts/bench_renderer.gd
## Measure whole frame submission cadence, including simulation and driver waits.
## No screen readback, per-frame printing, save files or OS-level adjustments.

const WARM := 120
const SAMPLES := 300
const STEP := 1.0/60
const FIELD_SEED := 7265
var game
var counts := 0
var focused := 0
var peak := 0
var calls := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Renderer benchmark requires a foreground window")
		quit(2)
		return
	game = preload("res://main.tscn").instantiate()
	game.profile.volatile_mode = true
	root.add_child(game)
	game.preview = true
	game.audio.configure(false,false)
	game.data.vibrate = false
	game.data.motion = true
	var wait := 0
	while not root.has_focus() and wait < 180:
		await process_frame
		wait += 1
	if not root.has_focus():
		printerr("No foreground focus. Stop and retry.")
		quit(2)
		return
	print("Bench %s / %s, %s size %s, vsync=%d, cap=%d, Godot %s" % [
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), DisplayServer.window_get_vsync_mode(),
		Engine.max_fps, Engine.get_version_info().string])
	for name in ["flight","boss"]:
		_prepare(name)
		var samples := PackedFloat64Array()
		var previous := 0
		counts = 0
		peak = 0
		calls = 0
		focused = 0
		for frame in WARM+SAMPLES:
			_tick(frame,name)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if frame >= WARM:
				samples.append((now - previous)/1000.0)
				counts += game.arena.dots.size()
				calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				peak = maxi(peak,game.arena.dots.size())
				focused += int(root.has_focus())
			previous = now
		if focused != SAMPLES or game.arena.done or game.scene != "play":
			printerr("INVALID %s focused=%d/%d, scene=%s" % [name, focused, SAMPLES, game.scene])
			quit(2)
			return
		_report(name,samples)
	quit()


func _prepare(name: String) -> void:
	seed(FIELD_SEED)
	game.play(165 if name=="boss" else 0,{"seed":FIELD_SEED})
	game.change("play")
	var a = game.arena
	a.safe = 999
	a.item_cd = 999
	a.items.clear()
	a.dots.clear()
	a.begin_drag(Vector2(200,300))
	var total := 126 if name=="boss" else 45
	for j in total:
		var p := Vector2(12+fmod(137*j,376), 14+fmod(89*j,591))
		a.add_dot(p,Vector2.from_angle(j*2.31)*31,2 if j%2 else 1,5.7)
		a.paint.stain(p,5.6,a.COLORS[j%10],j)


func _tick(frame: int, name: String) -> void:
	var a = game.arena
	var t := frame*STEP
	var dest := Vector2(200+127*sin(2.23*t),342+124*cos(2.67*t))
	a.drag_to(Vector2(200,300),(dest-a.target)/a.sensitivity)
	if name=="boss":
		if frame == 90: a.pickup(6,a.player)
		if frame == 270: a.pickup(0,a.player)
		if frame == 320: a.pickup(24,a.player)
		if a.dots.size() < 121:
			for j in mini(4,121-a.dots.size()):
				var p := Vector2(12+fmod(83*frame+137*j,376), 14+fmod(97*frame+89*j,591))
				a.add_dot(p,p.direction_to(a.player)*41,1,5.7)
	a.step(STEP)


func _report(name: String, samples: PackedFloat64Array) -> void:
	samples.sort()
	var total := 0.0
	var slow := 0
	for ms in samples:
		total += ms
		if ms > 1000.0/60: slow += 1
	print("RESULT ",JSON.stringify({"case":name, "focused":focused,"frames":samples.size(),
		"p50_ms":samples[SAMPLES/2],"p95_ms":samples[int(SAMPLES*.95)],"p99_ms":samples[int(SAMPLES*.99)],
		"over_60hz":slow,"mean_ms":snappedf(total/SAMPLES,.001),"mean_dots":snappedf(float(counts)/SAMPLES,.01),
		"peak_dots":peak,"kills":game.arena.kills,"calls":snappedf(float(calls)/SAMPLES,.1)}))

extends "res://game/art.gd"
## Keep the homepage, arena, emoji atlas and mixer out of this dependency graph.
const Brand = preload("res://game/wordmark.gd")
const Trace = preload("res://game/launch_trace.gd")
const Playlist = preload("res://game/playlist.gd")
const HOME := "res://main.tscn"
const SLOW_MS := 10000
const ACTION := Rect2(112,596,176,48)
var pending: Array[String] = []
var held: Array[Resource] = []
var total := 0
var batch_failed := false
var started_ms := 0
var elapsed_ms := 0
var failed := false
var details := false
var done := false
var attempts := 0
var paused_at := -1

func _ready():
	Trace.start()
	prepare_art()
	get_viewport().size_changed.connect(_fit)
	_fit()
	_begin()

func _fit():
	var size := get_viewport_rect().size
	# Reserve space for recovery controls even on short tablet viewports.
	var zoom := minf(size.x/400.0, size.y/680.0)
	if zoom>0:
		transform = Transform2D(0,Vector2.ONE*zoom,0,size*.5-Vector2(200,400)*zoom)
		queue_redraw()

func _begin():
	attempts += 1
	started_ms = Time.get_ticks_msec()
	elapsed_ms = 0
	failed = false
	details = false
	set_process(true)
	queue_redraw()
	Trace.mark("loading_%d"%attempts)
	batch_failed = false
	held.clear()
	for path in _asset_paths():
		if ResourceLoader.load_threaded_request(path)==OK:
			pending.append(path)
		else:
			batch_failed = true
	total = pending.size()
	if pending.is_empty(): _start_scene()

# Submit imported assets directly. Resolving 157 nested preload() calls
# inside a threaded GDScript load leaks temporary objects on Godot 4.8.
func _asset_paths() -> Array[String]:
	var paths: Array[String] = []
	var deferred_music := []
	for group in Playlist.TRACKS.values():
		deferred_music.append_array(group)
	deferred_music.erase(Playlist.TRACKS.menu[0])
	for file in ResourceLoader.list_directory("res://audio/"):
		if file.ends_with(".wav") and file.get_basename() not in deferred_music:
			paths.append("res://audio/"+file)
	for file in ResourceLoader.list_directory("res://emoji/"):
		if file.ends_with(".png"):paths.append("res://emoji/"+file)
	return paths

func _load_assets():
	# Drain every successfully submitted request, including after a failure.
	for i in range(pending.size()-1,-1,-1):
		var path := pending[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var item := ResourceLoader.load_threaded_get(path) if status!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else null
		if item:held.append(item)
		else:batch_failed = true
		pending.remove_at(i)
	if pending.is_empty():_start_scene()

func _start_scene():
	Trace.mark("assets")
	if batch_failed or _request()!=OK:_fail()

func _request() -> Error:
	return ResourceLoader.load_threaded_request(HOME, "PackedScene", false)

func _process(_delta):
	if paused_at>=0 or failed or done:return
	elapsed_ms = Time.get_ticks_msec()-started_ms
	if not pending.is_empty():
		_load_assets()
		if elapsed_ms>=250:queue_redraw()
		return
	_poll(ResourceLoader.load_threaded_get_status(HOME),elapsed_ms)

func _poll(status:int, elapsed:int):
	elapsed_ms = elapsed
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if elapsed_ms>=250:queue_redraw()
		ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(HOME) as PackedScene
			Trace.mark("resources")
			if not packed or not packed.can_instantiate() or _open(packed)!=OK:
				_fail()
				return
			done = true
			set_process(false)
		ResourceLoader.THREAD_LOAD_FAILED:
			# Balance the request before offering a fresh load of the same path.
			ResourceLoader.load_threaded_get(HOME)
			_fail()
		_:
			_fail()

func _open(packed:PackedScene) -> Error:
	return get_tree().change_scene_to_packed(packed)

func _fail():
	failed = true
	set_process(false)
	Trace.mark("failed")
	queue_redraw()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and paused_at<0:
		paused_at = Time.get_ticks_msec()
	elif what==NOTIFICATION_APPLICATION_RESUMED and paused_at>=0:
		started_ms += Time.get_ticks_msec()-paused_at
		paused_at = -1

func _input(event):
	if done or (not failed and elapsed_ms<SLOW_MS):return
	if (event is InputEventScreenTouch and event.pressed) or (
			event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed):
		if not ACTION.has_point(to_local(event.position)):return
		get_viewport().set_input_as_handled()
		if failed:
			_begin()
		else:
			# No cancellation API. A slow request must never be double-issued.
			details = not details
			queue_redraw()

func _draw():
	plane(Vector2(200,330),20,-PI/2,0)
	Brand.draw_on(self)
	if not failed and elapsed_ms<250:return
	if not failed:
		for i in 5:
			var lift := maxf(0,sin(elapsed_ms*.006-i*.85))
			disk(Vector2(168+i*16,512-lift*8),3.7,Brand.CONFETTI[i])
	var secs := int(elapsed_ms*.001)
	var stage := "正在准备首页" if pending.is_empty() else "正在加载  %d / %d"%[held.size(),total]
	if failed:
		label("首页加载失败",200,536,18)
		label("请重试。飞行记录会保留",200,565,14,MUTED)
	elif elapsed_ms>=SLOW_MS:
		label("%s  ·  已用 %d 秒"%[stage,secs],200,548,16)
		label("加载完成后会自动进入",200,574,14,MUTED)
		if details:
			label("若长时间没有变化，请关闭游戏后重新打开",200,679,14,MUTED)
			label("无需卸载游戏",200,703,14,MUTED)
	elif secs>=2:
		label("%s  ·  已用 %d 秒"%[stage,secs],200,551,15,MUTED)
	if failed or elapsed_ms>=SLOW_MS:
		var style := StyleBoxFlat.new()
		style.bg_color = INK
		style.set_corner_radius_all(24)
		draw_style_box(style,ACTION)
		label("重新加载" if failed else ("收起" if details else "等待太久？"),200,620,16,PAPER)

extends SceneTree
## godot --headless --script tests/test_launch.gd
## For screenshots run with a display and append -- --shots=res://builds/Launch
const Launch = preload("res://game/launch.gd")
const Busy = ResourceLoader.THREAD_LOAD_IN_PROGRESS
var failures := 0
var shots := ""

class Delayed extends Launch:
	func _asset_paths() -> Array[String]:
		return []
	func _request() -> Error:
		return ERR_CANT_OPEN if attempts==1 else OK

class Real extends Launch:
	var menu: Node
	func _open(scene:PackedScene) -> Error:
		menu = scene.instantiate()
		menu.profile.volatile_mode = true
		get_parent().add_child(menu)
		visible = false
		return OK

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	run.call_deferred()

func check(ok:bool, why:String):
	if ok:return
	failures+=1
	push_error(why)

func shot(file:String):
	if shots.is_empty():return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(file+".png"))==OK,"save "+file)

func tap(page, pos:Vector2):
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = page.to_global(pos)
	page._input(e)

func run():
	check(ProjectSettings.get_setting("application/run/main_scene")=="res://game/launch/launch.tscn","startup path")
	check(ProjectSettings.get_setting("application/boot_splash/minimum_display_time")==0,"no artificial delay")
	check(not ResourceLoader.has_cached(Launch.HOME),"boot has no menu dependency")
	for factor in [2,3]:
		var image := Image.new()
		var bytes := FileAccess.get_file_as_bytes("res://game/launch/splash%dx.png"%factor)
		check(image.load_png_from_buffer(bytes)==OK,"PNG data")
		check(image!=null and image.get_size()==Vector2i(400,400)*factor, "splash size")
		check(image.get_pixel(0,0)==Color.WHITE and image.get_pixel(200*factor,130*factor).v<.55,"paper and plane")
	var test := Delayed.new()
	root.add_child(test)
	check(test.failed and not test.is_processing(),"a failed load stops polling")
	await shot("Failed")
	tap(test,Vector2.ZERO)
	check(test.attempts==1,"outside tap")
	tap(test,Launch.ACTION.get_center())
	test.set_process(false)
	check(not test.failed and test.attempts==2 and test.elapsed_ms==0,"retry on touch")
	await shot("Launch")
	test._poll(Busy,2650)
	await shot("Loading")
	test._poll(Busy,Launch.SLOW_MS-1)
	tap(test,Launch.ACTION.get_center())
	check(not test.details,"no premature slow warning")
	test._poll(Busy,Launch.SLOW_MS)
	tap(test,Launch.ACTION.get_center())
	check(test.details and test.attempts==2,"a slow request is not duplicated")
	await shot("Slow")
	test._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	test.paused_at-=25
	var prev := test.started_ms
	test._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(test.started_ms-prev>=25,"exclude time in background")
	test._poll(ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,12000)
	check(test.failed,"invalid handle is recoverable")
	test.free()

	var actual := Real.new()
	root.add_child(actual)
	check(actual.total==157,"only first menu loop, short sounds and emoji")
	check(not actual.pending.has("res://audio/run.wav"),"defer other music")
	var limit := Time.get_ticks_msec()+20000
	while not actual.done and not actual.failed and Time.get_ticks_msec()<limit:
		await process_frame
	check(actual.done and actual.menu!=null and actual.menu.scene=="home","real load to home")
	check(actual.held.size()==157 and actual.pending.is_empty(),"all assets accounted for")
	if actual.menu:
		await shot("Home")
		actual.menu.free()
	actual.free()
	await process_frame
	print("Launch checks, failures = ",failures)
	quit(1 if failures else 0)

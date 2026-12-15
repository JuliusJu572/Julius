extends SceneTree
## godot --headless -s tests/test_web.gd
## godot --resolution 540x1080 --fixed-fps 30 -s tests/test_web.gd -- --capture
const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const DT := 1.0/60
var checks := 0
var errors := 0


func _initialize():
	_run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	errors += 1
	push_error(why)


func fresh(level := 0) -> Arena:
	var a := Arena.new()
	root.add_child(a)
	a.setup(level,0,{"seed":1413},Profile.new().data)
	a.dots.clear()
	a.items.clear()
	a.spawn_cd = INF
	a.item_cd = INF
	a.wave_cd = INF
	return a


func advance(a: Arena, count: int):
	for i in count: a.step(DT)


func _check_effect(level: int, motion: bool):
	var a := fresh(level)
	a.view_motion = motion
	var v := Vector2(60,0)
	a.add_dot(Vector2(34,58),v,0,5)
	var existing: Dictionary = a.dots.back()
	var pigment: Color = existing.col
	a.pickup(13,a.player)
	check(a.buffs[13] == (4 if level==0 else 5),"duration by mode")
	a.add_dot(Vector2(34,136),v,0,5)
	var fresh_dot: Dictionary = a.dots.back()
	a.add_dot(Vector2(156,100),Vector2.ZERO,0,9.6)
	var source: Dictionary = a.dots.back()
	source.source = 41
	var fixed_color: Color = source.col
	a.add_dot(Vector2(34,208),v,0,5,9,.8)
	var seedling: Dictionary = a.dots.back()
	a.add_dot(Vector2(318,94),Vector2.ZERO,0,5)
	var still: Dictionary = a.dots.back()
	advance(a,30)
	check(existing.webbed and is_equal_approx(existing.p.x,34+30*.37*a.pressure),
		"existing dot travels at 37%")
	check(not fresh_dot.get("webbed",false) and is_equal_approx(fresh_dot.p.x,34+30*a.pressure),
		"new arrival travels at full speed for half a second")
	check(not source.has("webbed") and source.p == Vector2(156,100) and source.col==fixed_color,
		"fixed emitter is outside the web")
	check(not still.get("webbed",false),"stationary object retains all its color")
	advance(a,3)
	var x: float = fresh_dot.p.x
	a.step(DT)
	check(fresh_dot.webbed and absf(fresh_dot.p.x-x-.37*a.pressure)<.0001,
		"the same step slows and shades the new dot")
	check(seedling.warm>0 and not seedling.get("webbed",false), "warning dots stay unchanged")
	advance(a,18)
	check(seedling.warm==0 and seedling.webbed, "seedling slows after its warning")
	check(existing.col == pigment, "web preserves the gameplay color")
	a.destroy(a.dots.find(existing))
	check(not motion or a.wet.back()[1] == pigment, "wet ink uses its original pigment")
	var ink = a.paint
	check(ink._sheet != null and ink._dirty, "dry ink was painted")
	if ink._sheet != null:
		var sample: Color = ink._sheet.get_pixelv(Vector2i((existing.p*ink.SCALE).round()))
		# Transparent SVG stamps can round individual RGB channels by a byte.
		var diff := Vector3(sample.r-pigment.r,sample.g-pigment.g,sample.b-pigment.b).abs()
		check(sample.a>.1 and diff[diff.max_axis_index()]<1.1/255.0,"dry ink preserves color")
	advance(a, 256 if level else 196)
	check(not a.buffs.has(13), "web expires")
	x = fresh_dot.p.x
	a.step(DT)
	check(absf(fresh_dot.p.x-x-a.pressure)<.0001 and not fresh_dot.get("webbed",false),
		"full motion and full color return together")
	a.free()


func _check_hold():
	var a := fresh()
	a.add_dot(Vector2(70,109),Vector2.DOWN*83,0,5)
	var d: Dictionary = a.dots.back()
	d.volley = 7
	d.rhythm = a.emitter.Rhythm.Kind.HOLD
	d.phase = 0.0
	a.pickup(13,a.player)
	advance(a,58)
	check(d.webbed,"moving volley slows")
	advance(a,8)
	var held: Vector2 = d.p
	advance(a,10)
	check(d.p==held and not d.webbed,"a volley stopped by its own timer is not shaded")
	advance(a,20)
	check(d.p.y>held.y and d.webbed,"resuming volley slows again")
	a.free()


func _capture():
	if DisplayServer.get_name()=="headless":
		check(false,"capture needs a renderer")
		return
	seed(1413)
	var game = preload("res://main.tscn").instantiate()
	game.profile.volatile_mode = true
	root.add_child(game)
	game.preview = true
	game.audio.configure(false,false)
	game.play(0,{"practice_item":13,"seed":1413})
	game.change("play")
	var a: Arena = game.arena
	a.begin_drag(a.player)
	for i in 142:
		var delta := Vector2(.26*cos(i*.06),.66)
		a.drag_to(Vector2(200,388),delta)
		a.step(DT)
	check(not a.done and a.buffs.has(13),"live practice frame")
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://builds")
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder+"/Web.png")==OK,"save Web.png")
	game.free()


func _run():
	for level in [0,1]:
		for motion in [false,true]:
			_check_effect(level,motion)
	_check_hold()
	if "--capture" in OS.get_cmdline_user_args(): await _capture()
	print("Spider web: %d checks, %d errors." % [checks,errors])
	quit(1 if errors else 0)

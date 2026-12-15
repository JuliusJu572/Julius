extends SceneTree
## godot --headless --script tests/test_layout.gd
## With a display, add -- --shots=res://builds/Layout for the GPU and input pass.
const Layout = preload("res://game/layout.gd")
const Game = preload("res://main.tscn")
# Screens are pixel sizes. All insets are synthetic, deliberately independent
# of any particular OS version, display zoom, or status bar setting.
const CASES := [
	["16", 1179, 2556, 177, 102],
	["16 Plus", 1290, 2796, 177, 102],
	["16 Pro", 1206, 2622, 186, 102],
	["16 Pro Max", 1320, 2868, 186, 102],
	["17", 1206, 2622, 186, 102],
	["17 Pro", 1206, 2622, 186, 102],
	["17 Pro Max", 1320, 2868, 186, 102],
	["18 Pro", 1206, 2622, 177, 102],
	["18 Pro Max", 1320, 2868, 177, 102],
	["Notch", 1170, 2532, 141, 102],
	["Air", 1260, 2736, 186, 102],
]
var errors := 0
var cases := 0


func check(ok: bool, why: String):
	if ok: return
	errors += 1
	if errors <= 10: push_error(why)


func expanded(px: Vector2i) -> Vector2:
	if px.y >= 2 * px.x: return Vector2(400, floorf(px.y * 400.0 / px.x))
	return Vector2(floorf(px.x * 800.0 / px.y), 800)


func geometry(px: Vector2i, area: Rect2i, native := false) -> Rect2:
	var view := expanded(px)
	var safe := Layout.safe_rect(view, px, area)
	var placement := Layout.fit(safe)
	var zoom := placement.get_scale()
	check(zoom.x == zoom.y and zoom.x > 0, "invalid scale")
	var flight := Layout.fit(safe,true)
	check(safe.grow(.02).encloses(flight * Layout.FLIGHT), "unsafe flight bounds")
	check(flight.get_scale().x == flight.get_scale().y, "stretched flight")
	if native: check(zoom == Vector2.ONE, "unnecessary shrink on %s" % px)
	var os_bounds := Rect2(area).grow(.01)
	var actual := placement * Layout.CONTENT
	var ratio := Vector2(px) / view
	var projected := Rect2(actual.position * ratio, actual.size * ratio)
	check(os_bounds.encloses(projected), "unsafe controls on %s" % px)
	check(projected.get_center().distance_to(os_bounds.get_center()) < .01, "asymmetric placement")
	cases += 1
	return safe


func touch(game, p: Vector2, kind: int):
	var event
	if kind == 1: event = InputEventScreenDrag.new()
	else:
		event = InputEventScreenTouch.new()
		event.pressed = kind == 0
	event.position = p
	event.index = 0
	game._input(event)


func drag(game, safe: Rect2):
	game._place_canvas(safe)
	game.play(0, {"seed": 173})
	check(game.field.size == Vector2(400, 620), "physics bounds changed")
	var start: Vector2 = game.transform * Vector2(100, 510)
	var move := Vector2(29, -61)
	var before: Vector2 = game.arena.player
	touch(game, start, 0)
	touch(game, start + move, 1)
	touch(game, start + move, 2)
	for tick in 3: game.arena.step(1./60)
	var actual: Vector2 = game.transform.basis_xform(game.arena.player - before)
	check(actual.distance_to(move*1.4) < .001, "drag speed changed: %s" % actual)
	game.arena.relative = false
	var goal := Vector2(145, 397)
	touch(game, game.transform * (game.field.position + goal + Vector2(0, game.arena.offset)), 0)
	check(game.arena.target.distance_to(goal) < .001, "offset input moved")
	game._place_canvas(safe.grow(-30))
	check(game.finger == -2 and not game.arena.touch, "gesture spans resize")
	game.home()


func frame(view: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func render(px: Vector2i, safe: Rect2, directory: String):
	var view := SubViewport.new()
	view.size = px
	view.size_2d_override = Vector2i(expanded(px))
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var game = Game.instantiate()
	game.profile.volatile_mode = true
	view.add_child(game)
	game.set_physics_process(false)
	game.data.motion = false
	game.home_face = 3
	game._place_canvas(safe)
	var home := await frame(view)
	check(home.get_size() == px, "output pixel size")
	var prefix := directory.path_join("%dx%d-" % [px.x, px.y])
	check(home.save_png(prefix+"home.png") == OK, "save home screenshot")
	for button in game.buttons:
		check(safe.grow(.01).encloses(game.transform * button[0]), "unsafe home button")
	var p: Vector2 = game.transform * Vector2(118, 528)
	touch(game, p, 0)
	touch(game, p, 2)
	check(game.scene == "ready", "mode button missed")
	if game.scene == "ready":
		game.play(15, {"seed": 55})
		game.change("play")
		game.arena.safe = 4
		for i in 160: game.arena.step(1./60)
		game.arena.safe = 0
		var hud := await frame(view)
		check(hud.save_png(prefix+"hud.png") == OK, "save HUD screenshot")
		for button in game.buttons:
			check(safe.grow(.01).encloses(game.transform * button[0]), "unsafe pause button")
		game.arena.add_dot(game.arena.player + Vector2(0, 4), Vector2(0, -35), 0, 6)
		game.arena.step(1./60)
		check(game.scene == "impact", "missing impact")
		var hit := await frame(view)
		while game.scene == "impact": await process_frame
		game.act("album")
		await frame(view)
		p = game.transform * Vector2(200, 300)
		touch(game, p, 0)
		touch(game, p, 2)
		var photo := await frame(view)
		check(game.scene == "photo" and hit.get_data() == photo.get_data(), "album pixel drift on %s" % px)
	view.queue_free()
	await process_frame


func _initialize():
	run.call_deferred()


func run():
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			output = arg.trim_prefix("--shots=")
	if output != "":
		if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(output)!=OK:
			push_error("Screenshots require a display and a writable directory")
			quit(1)
			return
	var game = Game.instantiate()
	game.profile.volatile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	var rendered := {}
	for spec in CASES:
		var px := Vector2i(spec[1], spec[2])
		var safe := geometry(px, Rect2i(0, spec[3], px.x, px.y - spec[3] - spec[4]), true)
		geometry(Vector2i(px.y, px.x), Rect2i(spec[3], 0, px.y - 2*spec[3], px.x - spec[4]))
		if spec[0] == "16": drag(game, safe)
		# Some screens share a resolution but have a different test inset.
		if output != "" and safe not in rendered.get(px, []):
			var dst := output.path_join("inset-%d" % spec[3]) if rendered.has(px) else output
			check(DirAccess.make_dir_recursive_absolute(dst) == OK, "make render folder")
			await render(px, safe, dst)
			rendered.get_or_add(px, []).append(safe)
	# Include unknown screen ratios, unbalanced side insets and unusually
	# deep top cutouts. No runtime device-name table is needed.
	for height in range(1200, 2980, 23):
		geometry(Vector2i(1200, height), Rect2i(17, 233, 1159, height - 347))
	var tight := geometry(Vector2i(1080, 1920), Rect2i(13, 168, 1040, 1644))
	drag(game, tight)
	if output != "": await render(Vector2i(1080, 1920), tight, output)
	var view := Vector2(400, 867)
	check(Layout.safe_rect(view, Vector2i.ZERO, Rect2i()) == Rect2(Vector2.ZERO, view), "empty display fallback")
	check(Layout.safe_rect(view, Vector2i(1200,2600), Rect2i(-1,-1,1202,2602)) == Rect2(Vector2.ZERO, view), "overscan clipping")
	game.queue_free()
	await process_frame
	print("Layout: %d projections, touch mapping, %d errors." % [cases, errors])
	quit(int(errors > 0))

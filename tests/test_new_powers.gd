extends SceneTree
## godot --headless --script tests/test_new_powers.gd
## With a real renderer add -- --sheet=/tmp/tools.png for a 4 × 3 gameplay proof.
const Arena := preload("res://game/arena.gd")
const Extra := preload("res://game/new_powers.gd")
const Profile := preload("res://game/profile.gd")
const DT := 1.0 / 60.0
const ORIGIN := Vector2(200,388)
var errors := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(reason)


func fresh() -> Arena:
	var a := Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":8234},Profile.new().data)
	a.items.clear()
	a.dots.clear()
	a.spawn_cd = 60
	a.wave_cd = 60
	a.item_cd = 60
	a.view_motion = false
	a.paint.enabled = false
	a.safe = 0.0
	return a


func dot(a: Arena, p: Vector2, swatch := 0) -> void:
	a.add_dot(p,Vector2.ZERO,0,5)
	a.dots.back().col = a.COLORS[swatch]


func advance(a: Arena, frames: int) -> void:
	for i in frames: a.step(DT)


func geometry() -> void:
	var a := fresh()
	dot(a,Vector2(200,208))
	dot(a,Vector2(327,378))
	dot(a,Vector2(60,140))
	a.pickup(36,ORIGIN)
	advance(a,31)
	check(a.kills == 1, "boomerang outward leg")
	a.player = Vector2(337,396)
	a.target = a.player
	advance(a,42)
	check(a.kills == 2 and a.extra.boomerang.is_equal_approx(a.player), "return follows the new position")
	a.free()
	a = fresh()
	dot(a,Vector2(200,333),2)
	dot(a,Vector2(38,50),2)
	dot(a,Vector2(200,148),1)
	a.pickup(37,ORIGIN)
	check(a.kills == 2 and a.dots.front().col == a.COLORS[1], "eyedropper only removes matching ink")
	a.free()
	a = fresh()
	for p in [Vector2(222,565),Vector2(200,37),Vector2(244,190)]: dot(a,p)
	a.pickup(38,ORIGIN)
	advance(a,12)
	check(a.kills == 1 and a.extra.zipped, "zipper starts from bottom")
	advance(a,55)
	check(a.kills == 2 and not a.extra.zipped, "zipper corridor and end")
	a.free()
	a = fresh()
	a.pickup(39,ORIGIN)
	advance(a,20)
	for p in [Vector2(200,345),Vector2(200,222),Vector2(225,272),Vector2(247,270)]: dot(a,p)
	a.begin_drag(Vector2.ZERO)
	a.drag_to(Vector2.ZERO,Vector2.UP*210/a.sensitivity)
	advance(a,3)
	check(a.kills == 3 and not a.done and a.hits == 0 and a.player.y < 180,
		"eraser catches points even during a fast stroke")
	a.free()
	a = fresh()
	for i in 6: dot(a,Vector2(200,337-i*48))
	a.pickup(40,ORIGIN)
	advance(a,9)
	check(a.kills == 1, "first flower spares the next")
	advance(a,72)
	check(a.kills == 5 and a.extra.petals.is_empty(), "flowers stop at five")
	a.free()
	a = fresh()
	for p in [Vector2(246,408),Vector2(246,117),Vector2(112,220)]: dot(a,p)
	a.pickup(41,ORIGIN)
	advance(a,1)
	check(a.kills == 2 and a.extra.bolt == Vector2(246,408), "thunder strikes a single column")
	advance(a,57)
	check(a.kills == 3, "thunder retargets on the second strike")
	a.free()
	a = fresh()
	dot(a,Vector2(200,312))
	dot(a,Vector2(229,291))
	a.pickup(42,ORIGIN)
	advance(a,27)
	check(a.kills == 2 and a.extra.bubbles.size() == 2, "bubble pops and clears a nearby dot")
	advance(a,190)
	check(a.extra.bubbles.is_empty(), "unused bubbles pop")
	a.free()
	a = fresh()
	dot(a,Vector2(4,8))
	dot(a,Vector2(192,118))
	dot(a,Vector2(202,117))
	a.pickup(43,Vector2(16,10))
	check(a.kills == 2 and a.extra.frame == Rect2(0,0,200,120), "camera frame stays on the paper")
	a.free()
	a = fresh()
	dot(a,Vector2(166,344))
	dot(a,Vector2(234,344))
	dot(a,Vector2(200,344))
	a.pickup(44,ORIGIN)
	advance(a,12)
	check(a.kills == 2 and a.dots.front().p.x == 200, "both helix rails and the gap between")
	advance(a,64)
	check(a.extra.twist < 0, "helix travels out of play")
	a.free()
	a = fresh()
	a.pickup(45,ORIGIN)
	for i in 7:
		a.player = Vector2(115 if i%2 else 185,345-i*35)
		a.target = a.player
		advance(a,1)
	check(a.extra.pins.size() == 5, "pin cap")
	var near: Vector2 = a.extra.pins.front()
	dot(a,near+Vector2.LEFT*18)
	dot(a,near+Vector2.LEFT*51)
	advance(a,1)
	check(a.kills == 2 and a.extra.pins.size() == 4, "one approaching dot triggers a single pin")
	a.free()
	a = fresh()
	a.player = Vector2(324,462)
	a.target = a.player
	for p in [Vector2(200,370),Vector2(249,463),Vector2(249,387)]: dot(a,p)
	a.pickup(46,a.player)
	advance(a,1)
	check(a.kills == 2 and a.dots.front().p == Vector2(249,387), "square follows the two legs only")
	a.free()
	a = fresh()
	for p in [Vector2(331,338),Vector2(72,298),Vector2(156,187),Vector2(356,87)]: dot(a,p)
	a.pickup(47,ORIGIN)
	advance(a,22)
	check(a.kills == 0 and a.extra.comets == 3, "comet waits for arrival")
	advance(a,55)
	check(a.kills == 3 and a.extra.comets == 0, "three comets retarget in order")
	a.free()


func lifecycle() -> void:
	check(Arena.ITEMS.size() == 48 and Extra.ITEMS.size() == 12, "item count")
	var names := {}
	for id in range(36,48):
		var a := fresh()
		var desc: Array = Arena.ITEMS[id]
		check(desc == Extra.ITEMS[id-36] and not names.has(desc[0]), "consistency %d"%id)
		names[desc[0]] = true
		a.pickup(21,ORIGIN)
		a.pickup(id,ORIGIN)
		check(a.picked_count == 2 and a.coins == 2, "shared pickup rewards %d"%id)
		if id in Extra.DURATION:
			var seconds: float = Extra.DURATION[id]*1.35
			check(not a.buffs.has(21) and is_equal_approx(a.buffs[id],seconds), "copy extension %d"%id)
			advance(a, ceili(seconds*60)+2)
			check(not a.buffs.has(id) and a.extra.pins.is_empty(), "effect expires %d"%id)
		else:
			check(a.buffs.has(21) and not a.buffs.has(id), "one shot keeps copy %d"%id)
		a.free()
	var all := fresh()
	for j in 155: dot(all,Vector2(18+30*(j%13),20+48*(j/13)), j%10)
	for i in 3:
		for id in range(36,48): all.pickup(id,ORIGIN)
	advance(all,420)
	check(not all.done and all.kills+all.dots.size() == 155, "dense overlapping tools count each point once")
	check(all.extra.pins.is_empty() and all.extra.bubbles.is_empty() and all.extra.petals.is_empty()
		and all.buffs.is_empty(), "all timed tools retired")
	all.free()


func sheet(file: String) -> void:
	if DisplayServer.get_name()=="headless":
		check(false,"sheet needs a renderer")
		return
	var view := SubViewport.new()
	view.size = Vector2i(400,620)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var proof := Image.create(1600,1860,false,Image.FORMAT_RGBA8)
	for index in 12:
		var a := fresh()
		a.reparent(view)
		a.paint.enabled = true
		a.view_motion = true
		for j in 54:
			var p := Vector2(12+(j*121)%377,16+(j*43)%590)
			if p.distance_to(a.player) > 45: dot(a,p,j%10)
		a.player = Vector2(285,444) if index==10 else ORIGIN
		a.target = a.player
		a.pickup(36+index,a.player)
		if index == 9:
			for j in 3:
				a.player += Vector2(-52,-44)
				a.target = a.player
				a.step(DT)
		advance(a,[16,12,27,14,19,7,17,9,31,20,22,17][index])
		a.queue_redraw()
		await RenderingServer.frame_post_draw
		var page := view.get_texture().get_image()
		if page.get_format()!=proof.get_format(): page.convert(proof.get_format())
		proof.blit_rect(page,Rect2i(0,0,400,620),Vector2i(400*(index%4),620*(index/4)))
		a.free()
	check(proof.save_png(file)==OK,"save proof")
	view.free()


func run() -> void:
	geometry()
	lifecycle()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="): await sheet(arg.trim_prefix("--sheet="))
	print("New powers: %d checks, %d errors."%[checks,errors])
	quit(int(errors>0 or checks<60))

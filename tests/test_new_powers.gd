extends SceneTree
## godot --headless --script tests/test_new_powers.gd
## With a real renderer add -- --sheet=/tmp/tools.png for a 6 × 3 gameplay proof.
const Arena := preload("res://game/arena.gd")
const Extra := preload("res://game/new_powers.gd")
const Drafting := preload("res://game/drafting.gd")
const Routes := preload("res://game/routes.gd")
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
	check(a.kills == 1 and a.extra.cloud.bolt == Vector2(246,408), "thunder picks the nearest active dot and spares the column")
	advance(a,57)
	check(a.kills == 1 and a.extra.cloud.chains==0, "staying still cannot chain lightning")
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


func paper_toys() -> void:
	for side in [-1.,1.]:
		var a:=fresh()
		a.pickup(48,a.player)
		advance(a,20)
		var delta:=Vector2(side*120,-150)
		var across:=delta.normalized().orthogonal()
		dot(a,ORIGIN+delta*.55+across*14.)
		dot(a,ORIGIN+delta*.55+across*31.)
		a.begin_drag(ORIGIN)
		a.drag_to(ORIGIN+delta,delta/a.sensitivity)
		a.end_drag()
		advance(a,3)
		check(a.kills==1 and a.extra.convoy.cars.size()==5,"train follows a diagonal flick")
		dot(a,ORIGIN+delta*.55)
		advance(a,1)
		check(a.kills==2,"a delayed pursuer meets a carriage")
		a.buffs[48]=.01
		advance(a,1)
		check(a.extra.convoy.leaving and a.extra.train>=0,"exit keeps the moving consist")
		advance(a,190)
		check(a.extra.train<0 and a.kills==2,"tail clears the field without a second award")
		a.free()
	var a := fresh()
	for i in 10: dot(a,ORIGIN+Vector2(0,-40-22*i))
	dot(a,ORIGIN+Vector2(31,-267))
	dot(a,ORIGIN+Vector2(53,-279))
	a.pickup(49,ORIGIN)
	advance(a,18)
	check(a.kills>=2 and a.extra.snow>12 and a.extra.roll==Vector2.UP,"snowball gathers mass")
	advance(a,55)
	check(a.kills==11 and a.extra.snow==37,"a wider snowball reaches a point outside the starting path")
	advance(a,40)
	check(a.extra.snow==0,"snowball leaves the sheet")
	a.free()
	a = fresh()
	for offset in [Vector2(-34,-74),Vector2(22,74),Vector2(44,0),Vector2(81,0)]:
		dot(a,ORIGIN+offset)
	a.pickup(50,ORIGIN)
	advance(a,28)
	check(a.kills==2,"both slices sweep toward the middle")
	advance(a,36)
	check(a.kills==3 and a.extra.squeeze==0,"sandwich closes without catching a distant dot")
	a.free()
	a = fresh()
	for side in [-1,1]:
		dot(a,ORIGIN+Vector2(92*side,-90))
		dot(a,ORIGIN+Vector2(68*side,66))
	dot(a,ORIGIN+Vector2.UP*74)
	a.pickup(51,ORIGIN)
	advance(a,34)
	check(a.kills==2,"paired upper wings")
	advance(a,78)
	check(a.kills==4 and a.extra.flight<0,"lower wings close without a filled center")
	a.free()
	a = fresh()
	var start := Vector2(60,388)
	a.add_dot(start,Vector2.RIGHT*30,1,5)
	var chaser: Dictionary = a.dots.back()
	a.add_dot(Vector2(336,388),Vector2.LEFT*30,5,5)
	var free: Dictionary = a.dots.back()
	free.formation = true
	a.pickup(52,ORIGIN)
	advance(a,42)
	check(chaser.p==start and free.p.x<320,"red stops pursuit but leaves a formation moving")
	a.add_dot(Vector2(200,188),Vector2.DOWN*25,5,5,10,.08)
	var new_dot: Dictionary = a.dots.back()
	advance(a,10)
	check(new_dot.warm==0 and new_dot.p.y==188 and new_dot.speed==0,"newly armed pursuit stops too")
	advance(a,18)
	check(chaser.p.x>62 and new_dot.p.y>190 and chaser.speed==30,"green restores both speeds")
	advance(a,35)
	check(a.extra.stopped and chaser.speed==0,"second stop")
	a.buffs.erase(52)
	a.step(DT)
	check(not a.extra.stopped and chaser.speed==30 and not new_dot.has("halted"),"unfreeze on expiry")
	a.free()
	a = fresh()
	a.pickup(53,ORIGIN)
	advance(a,22)
	a.add_dot(ORIGIN+Vector2(12,-23),Vector2.DOWN*110,0,5)
	dot(a,ORIGIN+Vector2(43,0))
	advance(a,28)
	check(a.grazes==1 and a.coins==2 and a.kills==2 and not a.done,"a near miss earns a coin and clears the chase")
	advance(a,45)
	check(a.coins==2,"one payout per graze")
	a.free()


func pools() -> void:
	var a := fresh()
	var seen := {}
	for i in 3600: seen[Arena.Tempo.choose_power(a)]=true
	for id in range(48,61):
		check(seen.has(id),"power %d obtainable in endless"%id)
		check((id in Arena.Tempo.BOSS_POOL)==(id<52),"boss pool %d"%id)
	for id in range(54,61):
		var room: Dictionary = Routes.ROOMS[Routes.TOOLS[id].first]
		check(room.forced.has(id),"introduced in the intended room %d"%id)
	var data: Dictionary = Profile.new().data
	var medals := Profile.Medals
	data.items=(1<<48)-1
	medals.normalise(data)
	check((int(data.medals)&(1<<25))==0,"old catalog alone cannot award the new completion")
	data.medals|=1<<25
	medals.normalise(data)
	check((int(data.medals)&(1<<25))!=0,"keep an existing full-catalog medal")
	data.medals=0
	data.items=(1<<54)-1
	medals.normalise(data)
	check((int(data.medals)&(1<<25))==0,"new profile cannot claim the old 54 threshold")
	data.items=(1<<60)-1
	medals.normalise(data)
	check((int(data.medals)&(1<<25))==0,"new catalog requires all 61")
	data.items|=1<<60
	medals.normalise(data)
	check((int(data.medals)&(1<<25))!=0,"complete 61-item catalog")
	a.free()
	var path := "user://catalog_test_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	var legacy := Profile.new()
	legacy.path = path
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"items":str((1<<54)-1),"medals":0}))
	file.close()
	legacy.load_disk()
	check(legacy.data.catalog_version==61 and (legacy.data.medals & (1<<25))!=0,"legacy 54 credit on load")
	legacy.data.items |= (1<<59)
	legacy.save()
	var current := Profile.new()
	current.path = path
	current.load_disk()
	check(current.data.items==legacy.data.items and (current.data.medals & (1<<25))!=0,"old collection with 59")
	current.data.items=1|(1<<18)|(1<<46)|(1<<53)|(1<<54)|(1<<59)|(1<<60)
	current.data.medals=0
	current.save()
	var sparse := Profile.new()
	sparse.path = path
	sparse.load_disk()
	check(JSON.parse_string(FileAccess.get_file_as_string(path)).items is String,"high bits saved as a decimal string")
	check(sparse.data.items==(1|(1<<18)|(1<<46)|(1<<53)|(1<<54)|(1<<59)|(1<<60)),"sparse 61-bit set in a new instance")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))


func lifecycle() -> void:
	check(Arena.ITEMS.size() == 61 and Routes.TOOLS.size() == 61, "item count")
	var names := {}
	for id in range(36,61):
		var a := fresh()
		var desc: Array = Arena.ITEMS[id]
		var spec:Dictionary=Routes.TOOLS[id]
		check(spec.id==id and desc == [spec.name,spec.tip] and not names.has(desc[0]), "consistency %d"%id)
		names[desc[0]] = true
		a.pickup(21,ORIGIN)
		a.pickup(id,ORIGIN)
		check(a.picked_count == 2 and a.coins == 2, "shared pickup rewards %d"%id)
		var timers:Dictionary=Extra.DURATION if id<54 else Drafting.DURATION
		check(timers.has(id)==spec.copy,"registration of timed pickup %d"%id)
		if id in timers:
			var seconds: float = timers[id]*1.35
			check(not a.buffs.has(21) and is_equal_approx(a.buffs[id],seconds), "copy extension %d"%id)
			advance(a, ceili(seconds*60)+2)
			check(not a.buffs.has(id) and a.extra.pins.is_empty(), "effect expires %d"%id)
		else:
			check(a.buffs.has(21) and not a.buffs.has(id), "one shot keeps copy %d"%id)
		a.free()
	var all := fresh()
	for j in 155: dot(all,Vector2(18+30*(j%13),20+48*(j/13)), j%10)
	for i in 3:
		for id in range(36,61): all.pickup(id,ORIGIN)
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
	var proof := Image.create(2400,1860,false,Image.FORMAT_RGBA8)
	for index in 18:
		var a := fresh()
		a.reparent(view)
		a.paint.enabled = true
		a.view_motion = true
		for j in 54:
			var p := Vector2(12+(j*121)%377,16+(j*43)%590)
			if p.distance_to(a.player) > 45: dot(a,p,j%10)
		a.player = Vector2(285,444) if index==10 else ORIGIN
		a.target = a.player
		if index==13:
			for k in 8: dot(a,ORIGIN-Vector2(0,36+19*k),k)
		a.pickup(36+index,a.player)
		if index == 12:
			a.begin_drag(ORIGIN)
			for j in 48:
				var q:=Vector2(200+103*sin(.069*j),279+109*cos(.069*j))
				a.drag_to(q,(q-a.target)/a.sensitivity)
				a.step(DT)
			a.end_drag()
		if index == 9:
			for j in 3:
				a.player += Vector2(-52,-44)
				a.target = a.player
				a.step(DT)
		advance(a,[16,12,27,14,19,7,17,9,31,20,22,17,47,39,29,70,23,19][index])
		a.queue_redraw()
		await RenderingServer.frame_post_draw
		var page := view.get_texture().get_image()
		if page.get_format()!=proof.get_format(): page.convert(proof.get_format())
		proof.blit_rect(page,Rect2i(0,0,400,620),Vector2i(400*(index%6),620*(index/6)))
		a.free()
	check(proof.save_png(file)==OK,"save proof")
	view.free()


func run() -> void:
	geometry()
	paper_toys()
	pools()
	lifecycle()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="): await sheet(arg.trim_prefix("--sheet="))
	print("New powers: %d checks, %d errors."%[checks,errors])
	quit(int(errors>0 or checks<120))

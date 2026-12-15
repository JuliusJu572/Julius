extends "res://tests/test_control_fields.gd"
## Run normally under --headless, or add -- --sheet=/tmp/drafting.png with
## a real renderer for six views from the same seeded practice flight.
const Drafting:=preload("res://game/drafting.gd")


func compass():
	var a:=fresh(C+Vector2(156,0))
	dot(a,C+Vector2.from_angle(.4)*156.)
	dot(a,C+Vector2.from_angle(.6)*156.)
	dot(a,C-Vector2.RIGHT*156)
	dot(a,C+Vector2.from_angle(.4)*54)
	a.pickup(54,a.player)
	check(a.kills==2,"active arc and round cap, no complete circle")
	fly(a,Vector2.LEFT*156)
	check(a.kills==3 and a.tools.draft.radius==54,"shrink to small arc")
	check(absf(angle_difference(a.tools.draft.heading,0))<.001,"last heading at pivot")
	a._relocate(C+Vector2(-106,3))
	dot(a,C+Vector2(106,0))
	fly(a,Vector2.UP*6)
	check(a.kills==3,"short turn across angular seam")
	a._relocate(C+Vector2(0,-244))
	a.step(DT)
	check(a.tools.draft.radius==166,"outer cap")
	a.free()


func elastic():
	var a:=fresh(C)
	a.pickup(55,C)
	fly(a,Vector2.RIGHT*134.)
	fly(a,Vector2.LEFT*32.)
	check(a.tools.draft.shots==0,"under threshold")
	fly(a,Vector2.RIGHT*38.)
	fly(a,Vector2.LEFT*23.)
	check(a.tools.draft.shots==0,"charged but not released")
	dot(a,C+Vector2(92,57))
	dot(a,C+Vector2(80,75))
	fly(a,Vector2.LEFT)
	advance(a,17)
	check(a.tools.draft.shots==1 and a.kills==1,"retract 24 releases a 116-wide stripe")
	fly(a,Vector2.RIGHT*65)
	check(a.tools.draft.shots==1,"must reset within 100")
	fly(a,Vector2.LEFT*181)
	fly(a,Vector2.UP*187)
	check(a.tools.draft.shots==2,"second 185 auto release")
	fly(a,Vector2.DOWN*187)
	fly(a,Vector2.UP*187)
	check(a.tools.draft.shots==2,"two charges only")
	a.free()
	a=fresh(C)
	a.pickup(55,C)
	fly(a,Vector2.RIGHT*90)
	dot(a,C+Vector2.RIGHT*147,Vector2.ZERO,0)
	dot(a,C+Vector2.RIGHT*173,Vector2.ZERO,0)
	a.buffs[55]=.02
	advance(a,35)
	check(a.kills==1 and a.tools.draft.bands.is_empty(),"short fallback travels 160 only")
	a.free()


func scissors():
	for mult in [1.,1.35]:
		var a:=fresh(C+Vector2(172,0))
		if mult>1:a.pickup(21,a.player)
		a.pickup(56,a.player)
		dot(a,C+Vector2.from_angle(.60)*181)
		dot(a,C+Vector2.from_angle(.64)*169)
		dot(a,C+Vector2(-44,0))
		dot(a,C+Vector2(184,0))
		advance(a,55)
		fly(a,Vector2(-172,-141))
		advance(a,13)
		check(a.kills==0,"lock at .89, no early cut")
		a.step(DT)
		check(a.kills==1,"radius, sector and handle boundaries")
		dot(a,C+Vector2.UP*113)
		advance(a,ceili((1.35*mult)*60.))
		check(a.kills==2,"second beat follows new heading")
		dot(a,C+Vector2.UP*79)
		advance(a,ceili((1.35*mult)*60.))
		check(a.kills==3,"third beat")
		dot(a,C+Vector2.UP*100)
		advance(a,100)
		check(a.kills==3 and not a.buffs.has(56),"copy adds no fourth cut")
		a.free()


func tape():
	var a:=fresh(C)
	a.pickup(57,C)
	fly(a,Vector2.RIGHT*150)
	check(a.tools.draft.samples.size()==26,"sample every six units")
	for j in 13:dot(a,C+Vector2(8+j*10,7))
	dot(a,C+Vector2(33,-2)).formation=true
	dot(a,C+Vector2(44,6),Vector2.ZERO,0)
	a.step(DT)
	check(a.kills==12 and a.dots.size()==3 and a.tools.draft.trapped.size()==12,"12 free pursuit captured immediately")
	var reward:int=a.coins
	a._relocate(C+Vector2(-93,180))
	check(a.tools.draft.samples.size()==1,"new start after relocation")
	advance(a,146)
	check(a.coins==reward and a.kills==12 and a.tools.draft.trapped.is_empty(),"rip has no payout")
	for j in 3:
		fly(a,Vector2(245,0))
		fly(a,Vector2(-245,0))
	check(a.tools.draft.samples.size()==90,"path cap")
	advance(a,170)
	check(not a.buffs.has(57) and a.tools.draft.samples.is_empty(),"final rip")
	a.free()


func punch():
	var a:=fresh(C)
	a.pickup(58,C)
	for y in [61,129,197]:dot(a,C+Vector2(0,-y))
	dot(a,C+Vector2(32,-197))
	advance(a,19)
	check(a.kills==0,"warning period")
	a.step(DT)
	check(a.kills==1,"first punch")
	dot(a,C+Vector2(0,-61))
	advance(a,10)
	check(a.kills==2,"second punch, first hole no longer active")
	advance(a,11)
	check(a.kills==3,"third punch, radius 31")
	fly(a,Vector2.LEFT*85)
	dot(a,a.player+Vector2.LEFT*81)
	advance(a,84)
	check(a.kills==4,"second group follows new pose")
	advance(a,120)
	check(a.kills==4 and not a.buffs.has(58),"two groups")
	a.free()
	a=fresh(Vector2(200,9))
	a.pickup(58,a.player)
	check(a.tools.draft.correction and a.tools.draft.fallback!=Vector2.ZERO,"outward correction shown")
	fly(a,Vector2.DOWN*25)
	check(not a.tools.draft.correction and a.tools.draft.locks[0].y>60,"manual redirect during .3 seconds")
	a.free()
	a=fresh(Vector2(17,9))
	a.pickup(58,a.player)
	advance(a,18)
	check(not a.tools.draft.correction and Drafting.FIELD.has_point(a.tools.draft.locks[0]),"fallback direction yields a visible hole")
	a.free()


func kaleidoscope():
	var a:=fresh(C+Vector2.UP*140)
	a.pickup(59,a.player)
	var east:=C+Vector2.UP.rotated(TAU/3)*140
	var west:=C+Vector2.UP.rotated(-TAU/3)*140
	dot(a,east+Vector2.RIGHT*23)
	dot(a,west+Vector2.RIGHT*38)
	a.step(DT)
	check(a.kills==0,"must trigger at 22")
	dot(a,east)
	dot(a,a.player+Vector2(37,0))
	a.step(DT)
	check(a.kills==4,"all three radii clear together")
	dot(a,east)
	advance(a,28)
	check(a.kills==4,"cooldown")
	a.step(DT)
	check(a.kills==5,"rearmed")
	dot(a,a.player)
	a.step(DT)
	check(a.done and a.hits==1,"no immunity in cooldown")
	a.free()
	a=fresh(C)
	a.pickup(59,C)
	dot(a,C+Vector2.UP*21)
	a.step(DT)
	check(a.kills==1,"overlapping stamps pay once")
	a.free()
	a=fresh(Vector2(200,7))
	a.pickup(59,a.player)
	dot(a,Vector2(398,462))
	a.step(DT)
	check(a.kills==0,"no clamped offscreen trigger")
	a.free()


func contracts():
	for id in range(54,60):
		for motion in [false,true]:
			var a:=fresh(Vector2(17,15))
			a.view_motion=motion
			a.pickup(21,a.player)
			a.pickup(id,a.player)
			check(is_equal_approx(a.buffs[id],1.35*Drafting.DURATION[id]) and not a.buffs.has(21),"copy %d"%id)
			a.pickup(id,a.player)
			check(is_equal_approx(a.buffs[id],Drafting.DURATION[id]) and a.tools.draft.id==id,"fresh duration %d"%id)
			a._relocate(C)
			for p in [C+Vector2(0,-54),C+Vector2(12,0),C+Vector2(129,0)]:
				dot(a,p).source=100
				dot(a,p,Vector2.ZERO,0).owner_boss_id=2
				dot(a,p,Vector2.ZERO,0).unclearable=true
			advance(a,ceili(60.*Drafting.DURATION[id])+4)
			check(a.kills==0 and not a.done and a.tools.draft.id<0,"no special targets %d"%id)
			check(not a.buffs.has(id) and not a.durations.has(id),"no stale timers %d"%id)
			a.free()
	var a:=fresh()
	for id in range(54,60):
		a.pickup(id,a.player)
		check(a.buffs.size()==1 and a.buffs.has(id),"single drawing tool")
	a.free()


func cross_effects():
	for id in range(54,60):
		var a:=fresh(Vector2(21,19))
		a.start_boss(1,100)
		a.items.clear()
		a.dots.clear()
		dot(a,a.player+Vector2.RIGHT*11)
		a.pickup(id,a.player)
		a.burst(a.player,37,a.VIOLET)
		check(a.kills==1 and a.boss.hp==100,"same-frame clear and boss exclusion %d"%id)
		a.boss.hit(100.)
		a.step(DT)
		check(not a.boss and not a.done and a.kills==1,"no replay of bonus on death %d"%id)
		a.free()
		a=fresh(Vector2(20,20),4)
		dot(a,Vector2(36,21))
		a.pickup(id,a.player)
		a.step(DT)
		check(a.kills==1 and a.coins==1,"Echo clears once and leaves a single pickup reward %d"%id)
		a.free()


func trial_cycles():
	for id in range(54,60):
		var a:=Arena.new()
		root.add_child(a)
		a.setup(0,0,{"seed":177,"practice_item":id},Profile.new().data)
		a.dots.clear()
		a.items.clear()
		a.spawn_cd=INF
		a.wave_cd=INF
		a.item_cd=INF
		a.paint.enabled=false
		check(a.tools.draft.cycles==3 and is_equal_approx(a.buffs[id],3.*Drafting.DURATION[id]),"trial cycles %d"%id)
		check(a.coins==0 and a.picked_count==0,"practice has no counted pickup %d"%id)
		if id==55:
			for j in 3:
				fly(a,Vector2.UP*188)
				fly(a,Vector2.DOWN*188)
			check(a.tools.draft.shots==3,"third band in a trial only")
		advance(a,ceili(2.*60.*Drafting.DURATION[id])+1)
		check(a.buffs.has(id) and a.tools.draft.id==id,"third trial demonstration %d"%id)
		if id==56:check(a.tools.draft.group==6,"two scissor cycles in trial")
		if id==57:check(a.tools.draft.group==4,"two tape cycles in trial")
		if id==58:check(a.tools.draft.group==4,"two punch cycles in trial")
		advance(a,ceili(Drafting.DURATION[id]*60.)+2)
		check(not a.buffs.has(id) and a.tools.draft.id<0,"practice ends without another pickup %d"%id)
		a.free()
		for level in [0,122]:
			a=fresh()
			a.level=level
			a.pickup(id,a.player)
			check(a.tools.draft.cycles==1 and is_equal_approx(a.buffs[id],Drafting.DURATION[id]),"no extension in mode %d id %d"%[level,id])
			a.free()


func sheet(path:String):
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(400,620)
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var proof:=Image.create(1200,1240,false,Image.FORMAT_RGBA8)
	for i in 6:
		var a:=fresh(C+Vector2(0,130))
		a.reparent(viewport)
		a.view_motion=true
		a.paint.enabled=true
		a.safe=10.
		for j in 48:
			var p:=Vector2(18+j*149%362,16+j*83%582)
			if p.distance_to(a.player)>38:dot(a,p,p.direction_to(a.player)*24.)
		a.pickup(54+i,a.player)
		match i:
			0:
				fly(a,Vector2(135,-232))
				advance(a,49)
			1:
				fly(a,Vector2(67,-129))
				advance(a,50)
			2:
				fly(a,Vector2(-83,-253))
				advance(a,53)
			3:
				fly(a,Vector2(-141,-110))
				fly(a,Vector2(204,-137))
				fly(a,Vector2(53,104))
				advance(a,59)
			4:advance(a,26)
			5:
				fly(a,Vector2(97,-20))
				advance(a,42)
		a.queue_redraw()
		await RenderingServer.frame_post_draw
		var page:=viewport.get_texture().get_image()
		if page.get_format()!=proof.get_format():page.convert(proof.get_format())
		proof.blit_rect(page,Rect2i(0,0,400,620),Vector2i(400*(i%3),620*(i/3)))
		a.free()
	check(proof.save_png(path)==OK,"save drafting sheet")
	viewport.free()


func run():
	compass()
	elastic()
	scissors()
	tape()
	punch()
	kaleidoscope()
	contracts()
	trial_cycles()
	cross_effects()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):await sheet(arg.trim_prefix("--sheet="))
	print("Drafting: %d checks, %d errors."%[checks,errors])
	quit(int(errors>0 or checks<90))

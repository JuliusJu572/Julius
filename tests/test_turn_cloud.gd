extends "res://tests/test_control_fields.gd"
## godot --headless --script tests/test_turn_cloud.gd
## Real pickups, drag queue, stroke samples, hit stop and timers.

func guidance():
	var a:=fresh(C)
	var guide:=C+Vector2(46,20)
	dot(a,guide)
	dot(a,guide+Vector2.UP*180)
	dot(a,C+Vector2.LEFT*82)
	var warm:=dot(a,C+Vector2(20,0),Vector2.ZERO,0,4.)
	a.pickup(41,C)
	var cloud=a.extra.cloud
	check(a.kills==1 and cloud.bolt==guide and a.dots.has(warm),"single nearby live guide")
	check(cloud.links.size()==2 and cloud.chains==0,"guide does not use a turn")
	advance(a,57)
	check(a.kills==1 and cloud.links.is_empty(),"no standing strikes or lingering column")
	advance(a,174)
	check(not a.buffs.has(41) and a.kills==1,"timeout is not a free strike")
	a.free()


func geometry():
	for events in [1,6]:
		var a:=fresh(C)
		a.pickup(41,C)
		var cloud=a.extra.cloud
		var pivot:=C+Vector2.RIGHT*48
		var relay:=[Vector2(282,310),Vector2(345,310),Vector2(345,234),
			Vector2(345,158),Vector2(306,104),Vector2(306,64)]
		for p in relay:dot(a,p)
		var cold:=dot(a,pivot+Vector2.DOWN*19,Vector2.ZERO,0,4.)
		var guarded:=dot(a,pivot+Vector2.DOWN*24)
		guarded.unclearable=true
		fly(a,Vector2.RIGHT*36,events)
		check(cloud.ready and a.kills==0,"charged after 36")
		fly(a,Vector2.RIGHT*12,events)
		fly(a,Vector2.UP*6)
		check(a.kills==0 and cloud.ready,"short wobble did not spend the turn")
		fly(a,Vector2.UP*6)
		check(cloud.chains==1 and a.kills==5 and a.coins==2,"one chain, five real kills and one combo coin")
		check(cloud.links.size()==6 and cloud.links[0].is_equal_approx(pivot),"actual pivot")
		for j in range(1,cloud.links.size()):
			check(cloud.links[j]==relay[j-1] and cloud.links[j].distance_to(cloud.links[j-1])<=92,"nearest relay %d"%j)
		check(a.dots.has(cold) and a.dots.has(guarded) and a.dots.size()==3,"do not spend on warm dots or an extra hop")
		advance(a,5)
		fly(a,Vector2.LEFT*42)
		fly(a,Vector2.DOWN*12)
		check(cloud.chains==1 and a.kills==5,"turn during cooldown")
		a.free()
	var a:=fresh(C)
	a.pickup(41,C)
	dot(a,C+Vector2(51,-32))
	dot(a,C+Vector2(51,-125))
	# The entire elbow can be submitted before the next physics tick.
	a.begin_drag(C)
	a.drag_to(C+Vector2(48,0),Vector2.RIGHT*48/a.sensitivity)
	a.drag_to(C+Vector2(48,12),Vector2.DOWN*12/a.sensitivity)
	advance(a,3)
	check(a.extra.cloud.chains==1 and a.kills==1,"93-unit gap interrupts a same-tick turn")
	a.free()


func steering():
	for degrees in [64,69,70,71,90,150,180]:
		var a:=fresh(C)
		a.pickup(41,C)
		for i in 4:
			fly(a,Vector2.UP*5.)
			fly(a,Vector2.DOWN*5.)
		check(not a.extra.cloud.ready,"jitter cannot build charge")
		fly(a,Vector2.RIGHT*42)
		fly(a,Vector2.from_angle(deg_to_rad(degrees))*18.)
		check(a.extra.cloud.chains==int(degrees>=70),"turn threshold %d"%degrees)
		a.free()
	var a:=fresh(C)
	a.pickup(41,C)
	fly(a,Vector2.RIGHT*42)
	for degrees in [25,48,75]:
		fly(a,Vector2.from_angle(deg_to_rad(degrees))*12.)
	check(a.extra.cloud.chains==1,"a rounded turn also counts")
	a.free()


func discontinuities():
	var a:=fresh(C)
	a.pickup(41,C)
	fly(a,Vector2.RIGHT*42)
	var cloud=a.extra.cloud
	a._relocate(Vector2(90,109))
	check(not cloud.ready and cloud.charge==0,"rewind clears pending turn")
	fly(a,Vector2.UP*14)
	check(cloud.chains==0,"landing does not launch a chain")
	fly(a,Vector2.UP*30)
	a.pickup(24,a.player)
	fly(a,Vector2.RIGHT*82)
	check(cloud.chains==0 and not cloud.ready,"post steering is not flight")
	a.buffs[24]=DT
	advance(a,2)
	fly(a,Vector2.LEFT*22)
	check(cloud.chains==0 and not cloud.ready,"no charge carried off station")
	a.free()
	a=fresh(C)
	a.pickup(27,C)
	a.pickup(41,C)
	advance(a,15)
	fly(a,Vector2.RIGHT*60)
	check(a.tricks.armed and a.extra.cloud.ready,"leave portal and arm cloud")
	# Enter the second gate by flying straight. The teleport itself
	# contributes neither a chord across the field nor a turn.
	a.tricks.portals[1]=a.player+Vector2.RIGHT*56
	fly(a,Vector2.RIGHT*62)
	check(a.player==C and a.extra.cloud.chains==0 and not a.extra.cloud.ready,"portal breaks the route")
	a.free()
	a=fresh(Vector2(100,335))
	a.pickup(41,a.player)
	fly(a,Vector2.RIGHT*44)
	check(a.extra.cloud.ready,"charged before launch")
	a.pickup(60,a.player)
	advance(a,60)
	check(a.jet.bursts==1 and not a.extra.cloud.ready,"scripted rush does not carry a corner")
	fly(a,Vector2.UP*12)
	check(a.extra.cloud.chains==0 and not a.extra.cloud.ready,"no stored movement on landing")
	a.free()


func budgets():
	for copy in [false,true]:
		var a:=fresh(C)
		a.start_boss(1,40.)
		a.director.eta=20.
		a.boss.position=C+Vector2(38,91)
		a.boss._new_round=INF
		a.boss._active_until=INF
		a.shot_cd=INF
		if copy:a.pickup(21,C)
		var hp:float=a.boss.hp
		a.pickup(41,C)
		check(is_equal_approx(a.buffs[41],3.8*(1.35 if copy else 1.)) and not a.buffs.has(21),"buff duration and copy")
		check(is_equal_approx(hp-a.boss.hp,3.2),"standard pickup only")
		var cloud=a.extra.cloud
		for i in 5:
			fly(a,Vector2.RIGHT*42*(1 if i%2==0 else -1))
			fly(a,Vector2.DOWN*12*(1 if i%2==0 else -1))
			advance(a,35)
		check(cloud.chains==(4 if copy else 3),"finite discharge budget")
		check(cloud.boss_damage==3 and is_equal_approx(hp-a.boss.hp,6.2),"bounded damage independent of copy")
		advance(a,117)
		check(not a.buffs.has(41) and not cloud.ready and cloud.links.is_empty(),"cloud and remnant expire")
		a.free()


func _proof(folder:String):
	if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"need an absolute capture directory")
		return
	var game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child(game)
	game.preview=true
	game.data.vibrate=false
	game.audio.configure(false,false)
	var captured:=false
	for trial in range(7101,7121):
		game.play(0,{"practice_item":41,"seed":trial})
		game.change("play")
		var a:Arena=game.arena
		# Let the normal practice protection and initial warnings finish.
		advance(a,101)
		if a.done:continue
		a.begin_drag(a.player)
		a.drag_to(a.player+Vector2.RIGHT*72,Vector2.RIGHT*72/a.sensitivity)
		advance(a,3)
		if a.done or not a.extra.cloud.ready or a.safe>0:continue
		game.queue_redraw()
		await RenderingServer.frame_post_draw
		var charged:=root.get_texture().get_image()
		var before:int=a.kills
		a.drag_to(a.player+Vector2.UP*30,Vector2.UP*30/a.sensitivity)
		advance(a,3)
		if a.done or a.extra.cloud.chains!=1 or a.kills-before!=5:continue
		game.queue_redraw()
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		check(charged.save_png(folder.path_join("charged.png"))==OK,"save charge")
		check(image.save_png(folder.path_join("strike.png"))==OK,"save chain")
		print("Practice seed=",trial," t=",a.elapsed," 5 previous dots cleared, links=",a.extra.cloud.links)
		advance(a,22)
		game.queue_redraw()
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder.path_join("ink.png"))==OK,"save ink")
		captured=true
		break
	check(captured,"found five linked dots in a live practice field")
	game.free()


func run():
	guidance()
	geometry()
	steering()
	discontinuities()
	budgets()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):await _proof(arg.trim_prefix("--captures="))
	print("Turn cloud: %d checks, %d errors."%[checks,errors])
	quit(int(errors>0 or checks<45))

extends "res://tests/test_duel.gd"
## Window lifetime, cancellation and reward boundaries. No disk profile.
const Path=preload("res://game/duel_path.gd")

func _advance(a,frames:int):
	for i in frames:
		if a.done:break
		a.step(DT)

func _awards():
	context="counter ledger"
	var a=fresh(6)
	var b=a.boss
	var c=b.duel
	c.selected=true
	var max_hp:float=b.max_hp
	var ids:=[]
	for i in 10:
		a.add_dot(Vector2(200+(10-i),388),Vector2.ZERO,1,4.)
		ids.append(a.dots.back().entity_id)
	a.add_dot(Vector2(200,388),Vector2.ZERO,1,4.)
	a.dots.back().formation=true
	c.offer([],1.,"test","C")
	check(c.win(a.player) and a.kills==8 and a.coins==2 and a.dots.size()==3,"nearest eight ordinary pursuers only")
	check(a.dots[0].entity_id==ids[0] and a.dots[1].entity_id==ids[1],"clear order")
	c.offer([],1.,"test","S")
	check(not c.win(a.player),"three-second cooldown")
	c.elapsed=3.
	c.offer([],1.,"test","P")
	check(c.win(a.player) and c.reserve==3,"reserve three")
	c.elapsed=6.
	b.auto_hit(1.)
	check(is_equal_approx(c.extra_damage,.05*max_hp),"expired follow-up")
	for i in 4:
		c.elapsed+=3.
		c.offer([],1.,"test","D")
		check(c.win(a.player),"new award window")
	check(is_equal_approx(c.extra_damage,.30*max_hp) and absf(b.hp-(max_hp*.7-1.))<.001,"clip final bonus to 30%")
	c.elapsed+=3.
	b._shot(b.position,0.,100.)
	b._shot(b.position,.5,100.)
	b._pulses.back().secondary=true
	c.offer([],1.,"test","P")
	check(c.win(a.player) and b._pulses.size()==1 and not b._pulses.front().secondary,"cap cancels only pending group")
	c.elapsed+=3.
	c.offer([],1.,"test","S")
	var next:float=b._new_round
	check(c.win(a.player) and is_equal_approx(b._new_round,next+.80) and c.stun>0,"stagger retained at cap")
	c.elapsed+=3.
	c.offer([],1.,"test","W")
	c.elapsed+=1.
	check(not c.win(a.player),"open interval ends exactly on time")
	b.hit(1e3)
	check(b._dashes.is_empty() and b._pulses.is_empty() and c.reserve==0,"death clears pending work")
	a.free()

func _phase():
	context="final phase"
	for next in [1,2]:
		var a=fresh(51,0,false)
		var b=a.boss
		var c=b.duel
		_advance(a,77)
		var old:Vector2=b._pulses[0].point
		b.hit((.36 if next==1 else .72)*b.max_hp)
		_advance(a,30)
		check(b._phase==0 and not b._pulses.is_empty() and b._pulses.front().point==old,"attack remains locked")
		a.player=Vector2(38,545)
		a.target=a.player
		var change_ticks:=0
		for j in 290:
			a.step(DT)
			if c.intro>0:change_ticks+=1
			if c.turn==2:break
		check(b._phase==next and change_ticks>=41,"one hit can skip a phase, full reading pause")
		b.hit(b.hp)
		check(not c.active() and b._dashes.is_empty() and b._pulses.is_empty(),"no pending last attack")
		a.free()
	context="lethal crease"
	var a=fresh(1)
	var b=a.boss
	var c=b.duel
	for j in 290:
		if c.active() and not c.aiming and b.hp>b.max_hp*.05:b.hit(b.hp-b.max_hp*.03)
		var delta:Vector2=a.target.move_toward(steer(a,c,"valid"),6.)-a.target
		a.drag_to(Vector2(200,398),delta/a.sensitivity)
		a.step(DT)
		if not a.boss or a.done:break
	check(c.wins==1 and a.counters==1 and a.defeat_at>=0 and not a.boss,"lethal counter retires body immediately")
	check(a.items.filter(func(it):return it.id==a.COIN_ID).size()==9,"reward drop only once")
	a.free()

func _participants():
	context="moving intersection"
	var left={"boss_prev":Vector2(100,212),"p":Vector2(154,212)}
	var right={"boss_prev":Vector2(128,215),"p":Vector2(128,281)}
	check(not Path.meet(left,right,22),"geometric intersection at different times")
	right.boss_prev.y=184
	right.p.y=240
	check(Path.meet(left,right,22),"simultaneous crossing")
	for id in [2,3,15]:
		var a=fresh(id)
		for i in 167:
			a.step(DT)
			var c=a.boss.duel
			if (id==2 and c.actors.has("bubble_b")) or (id!=2 and c.state.has("gate")):
				var who:String={2:"bubble_a",3:"tear0",15:"iris0"}[id]
				var d=c.actor(who)
				check(not d.is_empty() and d.entity_id in c.window.participants,"registered actor %d"%id)
				c.erase(d)
				a.safe=.28
				# A same-substep pickup can pop the endpoint during a drag.
				c.stroke(a.player,a.player+Vector2.UP)
				check(not c.active() and c.hint()=="","immediate withdrawal %d"%id)
				a.step(DT)
				check(c.wins==0 and not c.active() and c.hint()=="","lost end invalidates opportunity %d"%id)
				break
		check(a.boss.duel.window.get("reason","")=="lost_actor","explicit endpoint loss %d"%id)
		a.free()
	for scenario in ["single","lost","foreign"]:
		var a=fresh(23)
		while a.dots.size()>1:a.dots.pop_back()
		for j in 280:
			var c=a.boss.duel
			var delta:Vector2=a.target.move_toward(steer(a,c,"valid"),6.)-a.target
			a.drag_to(Vector2(200,398),delta/a.sensitivity)
			a.step(DT)
			if scenario=="foreign" and j==132:
				a.add_dot(Vector2(154,301),Vector2.ZERO,1,5.)
			if scenario=="lost" and j==132:a.dots.clear()
			if a.done:break
		check(a.counters==0,"late or missing pursuer cannot count twice "+scenario)
		a.free()
	context="magnet custody"
	var a=fresh(13)
	for j in 155:
		var c=a.boss.duel
		if not c.actor("iron0").is_empty():c.actor("iron0").no_counter=true
		var delta:Vector2=a.target.move_toward(steer(a,c,"valid"),6.)-a.target
		a.drag_to(Vector2(200,398),delta/a.sensitivity)
		a.step(DT)
		if a.done:break
	check(a.counters==0 and a.dots[0].p==Vector2(109,196),"captured dot is not a magnet candidate")
	a.free()

func _window_checks():
	for id in range(1,52):
		context="adventure %03d"%(5*id)
		var a=fresh(id,0,false)
		var b=a.boss
		var c=b.duel
		check(c.Book.ROWS[id].name==Boss.title(id),"original catalog identity")
		a.pressure=1.12
		for i in 108:
			a.step(DT)
		check(c.turn==1 and not c.active(),"first warning has no counter requirement")
		check(not a.dots.any(func(d):return d.has("owner_boss_id")),"no early shots under pressure")
		for i in 125:
			if a.done:break
			a.step(DT)
		check(c.offered==0,"counter starts at four seconds or later")
		a.free()
	var empty=Arena.new()
	root.add_child(empty)
	empty.setup(0,0,{"seed":7101},Profile.new().data)
	empty.start_boss(1,25)
	empty.boss.enable_adventure(empty)
	check(not empty.boss.duel,"endless is always the legacy score")
	empty.free()

func _limits():
	context="bubble route"
	for phase in [0,1]:
		for x in [12,39,158,200,303,384]:
			for speed in [.8,1.12]:
				var a=fresh(2,phase)
				a.pressure=speed
				a.player=Vector2(x,398)
				a.target=a.player
				_advance(a,7)
				var c=a.boss.duel
				check(c.active() and c.marks.size()==4,"feasible pair")
				var pts:Array=c.marks
				var shift:float=absf(pts[1].x-pts[3].x)
				var slow:float=pts[0].distance_to(pts[1])/c.state.span
				var fast:float=c.Plan._bubble_speed(pts[2],pts[3],shift,c.state.span,c.state.delay*speed)
				check(slow>=60 and slow<fast and fast<=160 and absf(x-pts[3].x)>=42,"projected A/B and speed range")
				a.free()
	for early in [false,true]:
		context="paired collision priority " + str(early)
		var a=fresh(2)
		_advance(a,111)
		var c=a.boss.duel
		var one=c.actor("bubble_a")
		var two=c.actor("bubble_b")
		c.state.accept=true
		a.dots.assign([one,two])
		a.shield=0
		var core:float=one.core+a.hit_radius
		# Both move two pixels. The pair meets halfway through the frame.
		# A starting offset lets one hit the pilot at 1/4 or 3/4 instead.
		var ax:float=a.player.x-(.5 if early else 1.5)-core
		one.p=Vector2(ax,a.player.y)
		two.p=one.p+Vector2(24,0)
		one.boss_prev=one.p
		two.boss_prev=two.p
		one.v=Vector2(120,0)
		two.v=Vector2(-120,0)
		a._move_dots(DT)
		check(not a.done and c.deferred_hits.size()==1,"wait for both movements")
		c.resolve()
		check(a.done==early and c.wins==int(not early),"earlier contact decides")
		a.free()
	context="reversal"
	var a=fresh(15)
	_advance(a,97)
	var c=a.boss.duel
	check(c.state.has("gate"),"iris opening")
	a.tools.fields.reverse=true
	c.stroke(a.player,a.player+Vector2.RIGHT)
	check(not c.active() and c.window.reason=="reverse" and c.wins==0,"no reverse crossing")
	a.free()
	context="alternate final direction"
	a=fresh(51,2)
	c=a.boss.duel
	c.phase_turn=1
	c._last_phase=2
	_advance(a,12)
	check(c.state.order and c.marks[0].y>500 and c.marks[1].y<100,"lower gate first")
	check(a.boss._pulses[0].velocity.y<0,"physical shot direction")
	a.free()

func _clear_after_success():
	context="magnet still active"
	var a=fresh(13)
	a.dots.clear()
	a.add_dot(Vector2(114,166),Vector2.ZERO,1,5.)
	a.add_dot(Vector2(114,199),Vector2.ZERO,1,5.)
	var c=a.boss.duel
	for i in 146:
		var delta:Vector2=a.target.move_toward(steer(a,c,"valid"),6.)-a.target
		a.drag_to(Vector2(200,398),delta/a.sensitivity)
		a.step(DT)
		if a.done:break
	check(c.wins==1 and a.kills==2,"second absorption gives no more counter damage")
	a.free()
	context="first train keeps sweeping"
	a=fresh(23)
	c=a.boss.duel
	for i in 260:
		var delta:Vector2=a.target.move_toward(steer(a,c,"valid"),6.)-a.target
		a.drag_to(Vector2(200,398),delta/a.sensitivity)
		a.step(DT)
		if a.done:break
	check(c.wins==1 and c.state.cleared==3,"three clears, one award")
	check(not c.actors.has("tail0"),"no second marked train at full health")
	a.free()

func _withdrawals():
	for id in [5,9,11,12,14,16,18,20,22,25,27,29,31,32,33,36,38,39,41,45,46,50]:
		context="projectile removed %03d"%(id*5)
		var a=fresh(id)
		var c=a.boss.duel
		var tested:=false
		for i in 307:
			var delta:Vector2=a.target.move_toward(steer(a,c,"valid"),6.)-a.target
			a.drag_to(Vector2(200,398),delta/a.sensitivity)
			a.step(DT)
			if a.done or c.wins>0:break
			if not c.active() or not c.state.has("required"):continue
			for tag in c.state.required:
				var actor=c.actor(tag)
				if actor.is_empty():continue
				c.erase(actor)
				c.stroke(a.player,a.player+Vector2.DOWN)
				check(c.wins==0 and not c.active() and c.hint()=="","withdraw on same substep")
				tested=true
				break
			if tested:break
		check(tested,"mandatory shot observed")
		a.free()

func _run():
	_limits()
	_clear_after_success()
	_withdrawals()
	_awards()
	_phase()
	_participants()
	_window_checks()
	print("Counter windows: %d checks, %d failures."%[checks,errors])
	quit(int(errors>0))

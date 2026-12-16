extends SceneTree
## godot --headless --script tests/test_pattern_paths.gd
## Independent geometric and live-contact checks, with the normal hit radius.
const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const RingTrials := preload("res://scripts/ring_trials.gd")
const E := preload("res://game/emitter.gd")
const Book := preload("res://game/pattern_book.gd")
const DT := 1./60
const CENTER := Vector2(200,264)
const EXPECT := [[14,61.01694915,10,122,1.18,4],[18,39.45205479,15,140,1.08,5],[20,33.10344828,18,152,.98,6]]
var checks := 0
var errors := 0
var context := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok:bool, reason:String) -> void:
	checks+=1
	if ok:return
	errors+=1
	if errors<=12: push_error(context+" "+reason)


func trial(id:int, density:=1, mode:=0, site:=CENTER) -> Arena:
	var a:=Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":9820,"practice_pattern":id,"density":density,"rhythm":mode},Profile.new().data)
	a.paint.enabled=false
	a.emitter._plan(a)
	a.emitter.marker=site
	a.begin_drag(Vector2(200,375))
	for i in 121:a.step(DT)
	check(a.emitter.issued==1 and a.emitter.source.p==site and not a.done,"source at announced position")
	return a


func crossing(density:int, mode:int, radius:float) -> void:
	context="gap %d/%d r%d"%[density,mode,radius]
	var a:=trial(6,density,mode)
	var e=a.emitter
	var spec:Array=EXPECT[density]
	var width:=deg_to_rad(spec[1])
	var turn:=deg_to_rad(spec[2])
	var heading:float = PI*.5+.14
	var passed := {}
	var launches := {}
	var minimum := INF
	var valid := true
	var lock := true
	var axis := heading
	var swept := {}
	for frame in 548:
		# Fly towards the centre of the nearest front. Deliberately use the
		# relative drag API, normal three-tick damping and real collisions.
		var nearest := INF
		for d in a.dots:
			if not d.has("volley"):continue
			var delta:=absf(CENTER.distance_to(d.p)-radius)
			if delta<nearest:
				nearest=delta
				axis=heading+d.wave_id*turn
		var target:=CENTER+Vector2.from_angle(axis)*radius
		a.drag_to(Vector2.ZERO,(target-a.target)/a.sensitivity)
		var before:int=e.fired
		a.step(DT)
		if a.done:break
		lock=lock and absf(e.previous_gap-heading)<.00001
		if e.fired>before:
			var current:=a.dots.filter(func(d):return d.get("wave_id",-1)==before)
			var gap:=heading+before*turn
			var eta:float=1.05+before*spec[4]
			valid=valid and absf(a.elapsed-e._born-eta)<=DT+.0001 and current.size()==spec[0]
			for i in current.size():
				var expected:float = gap+width*.5+(TAU-width)*i/(spec[0]-1)
				valid=valid and current[i].v.distance_to(Vector2.from_angle(expected)*spec[3])<.001
			launches[before]=current
		for k in launches:
			if passed.has(k):continue
			var dots:Array=launches[k]
			if dots.size()<2:continue
			var r:=CENTER.distance_to(dots.front().p)
			if r<radius:continue
			var chord:float = dots.front().p.distance_to(dots.back().p)*radius/r
			var clearance:float = chord-2.*(a.hit_radius+7.4*.468)
			minimum=minf(minimum,clearance)
			valid=valid and absf(chord-2*radius*sin(width*.5))<.015 and clearance>0
			valid=valid and absf(CENTER.distance_to(a.player)-radius)<.2
			passed[k]=true
			for d in dots:
				if d.p.distance_to(a.player)<=d.core+a.hit_radius:swept[k]=true
		if passed.size()==spec[5]:break
	check(not a.done and a.hits==0 and a.kills==0 and a.safe<=0,"unassisted safe flight")
	check(launches.size()==spec[5] and e.skipped==0 and lock,"fixed angle and complete launches")
	check(valid and swept.is_empty() and passed.size()==spec[5],"open chord at each real crossing")
	if mode==0:print(context," clean chord ",snappedf(minimum,.1),", ",passed.size()," swept crossings")
	a.free()


func body_passes() -> void:
	var passed:=0
	var hit:=0
	for spacing in 3:
		var pitch:=RingTrials.pitch(spacing)
		check(pitch<deg_to_rad(EXPECT[spacing][1])*.6,"primary opening stays distinct")
		check(2.*90*sin(.5*pitch)-2.*(2.641+7.4*.468)>14.,"body clearance at r90")
		for mode in 6:
			for radius in [90.,110.,150.]:
				for lane in [1,2,3]:
					for drift in [-6.,0.,6.,INF]:
						context="body %d/%d r%d side %d shift %s"%[spacing,mode,radius,lane,drift]
						var a:=trial(6,spacing,mode)
						var collision:=not is_finite(drift)
						var result:=RingTrials.pass_front(a,spacing,mode,radius,lane,0. if collision else drift,collision)
						check(result.authentic and result.count==EXPECT[spacing][0],"unassisted, original hit cores")
						if collision:
							check(result.hit and not result.passed,"aiming into the adjoining bead must be fatal")
							hit+=result.hit
						else:
							check(result.passed and not result.hit and result.clearance>1.,
								"cross from outside to inside at the requested radius")
							passed+=result.passed
						a.free()
	print("Body lanes ",passed," clean passes, ",hit," intentional hits.")


func edge() -> void:
	context="edge"
	var cases := 0
	var reversals := 0
	var rejected := 0
	var valid := true
	var e:=E.new()
	for density in 3:
		e.density=density
		for site in [Vector2(48,52),Vector2(352,52),Vector2(48,568),Vector2(352,568),Vector2(200,52),Vector2(48,310),Vector2(352,310),Vector2(200,568)]:
			for x in range(12,395,31):
				for y in range(16,613,51):
					var pilot:=Vector2(x,y)
					if pilot.distance_to(site)<145:continue
					cases+=1
					var sign:=e._turn_for(site,pilot)
					if sign==0:
						rejected+=1
						continue
					if sign<0:reversals+=1
					for k in EXPECT[density][5]:
						var heading:float=site.angle_to_point(pilot)+.14+sign*k*deg_to_rad(EXPECT[density][2])
						var fits:=false
						var half:=deg_to_rad(EXPECT[density][1])*.5-.12
						for sample in 81:
							var ray:=Vector2.from_angle(heading+half*(sample/40.-1.))
							if Rect2(9,9,382,602).has_point(site+ray*150):
								fits=true
								break
						valid=valid and fits
	check(cases>2500 and reversals>0 and rejected<cases*.1 and valid,"no locked main opening entirely clipped")
	print("Edges ",cases,", reversed ",reversals,", rejected before lock ",rejected)


func placements() -> void:
	# The narrower opening may reject an edge candidate. Exercise the real
	# planner as well, including all retries, without preselecting a site.
	context="placement"
	var a:=trial(6)
	a.dots.clear()
	var placed:=0
	for spacing in 3:
		for x in [12.,200.,388.]:
			for y in [14.,310.,606.]:
				a.player=Vector2(x,y)
				for value in range(9820,9852):
					var e:=E.new()
					e.schedule_live(value)
					e.live=false
					e.practice=E.Shape.GAP
					e.density=spacing
					e._plan(a)
					var valid:=e.marker.is_finite() and e.marker.distance_to(a.player)>=145 and e._turn_for(e.marker,a.player)!=0
					check(valid,"safe announced site %d/%d at %s"%[spacing,value,a.player])
					placed+=int(valid)
	print("Placement ",placed,"/864, edge, corner and centre pilots")
	a.free()


func interruptions() -> void:
	for id in [6,30,33,40,44,46,47,49]:
		context="cap %d"%id
		var a:=trial(id)
		for i in 269:a.add_dot(Vector2(15,15),Vector2.ZERO,0,5.8,20.,0.,true)
		for tick in 70:a.step(DT)
		check(a.dots.size()==270 and a.emitter.fired==1 and a.emitter.skipped==1 and a.emitter.last_skip.reason=="capacity",
			"whole batch skipped at capacity")
		check(a.emitter._reserved()==0 and not a.dots.any(func(d):return d.has("volley")),"no hidden partial wave")
		a.free()
	var a:=trial(6)
	for i in 86:a.step(DT)
	var d:Dictionary=a.dots[1]
	var p:Vector2=d.p
	a.destroy(a.dots.find(a.emitter.source))
	for i in 80:a.step(DT)
	check(a.emitter.source.is_empty() and a.emitter.fired==1 and a.dots.has(d) and p!=d.p,"clear cancels ring preview only")
	a.free()


func sweep() -> void:
	context="queue"
	var d:={"previous_pos":Vector2(-10,0),"sweep":PackedVector2Array([Vector2(0,8),Vector2(10,0)]),"p":Vector2(10,0)}
	check(E.swept_distance(d,Vector2(0,8))<.01 and E.swept_distance(d,Vector2.ZERO)>6,
		"sample the bend, not a long chord")
	check(E.swept_distance(d,Vector2(-10,8),Vector2(10,8))<.01,"moving probe and bead intersect")
	d.sweep=PackedVector2Array([Vector2(10,0)])
	check(E.swept_distance(d,Vector2.ZERO)<.01 and E.swept_distance(d,Vector2(0,7))>6,
		"fast straight traversal and genuine near miss")
	for n in [18,22,26]:
		for wave in 3:
			var empty:=Vector2(200+166*.31*cos(wave*PI),0)
			var nearest:=INF
			var alternate:=INF
			for i in E.Paths.indices(45,n,wave):
				var p:=E.Paths.position(45,n,wave,i,2.)
				nearest=minf(nearest,absf(p.x-empty.x))
				alternate=minf(alternate,absf(p.x-400+empty.x))
			check(nearest>=24.89 and alternate<12,"arch opening really changes sides after mirroring")
	for id in range(40,50):
		var a:=trial(id,1,2)
		for j in 124:a.step(DT)
		var before:=a.dots.filter(func(dot):return dot.has("formation_id"))
		if before.is_empty():
			check(false,"visible wave %d"%id)
			a.free()
			continue
		var probe:Dictionary=before[0]
		var pos:Vector2=probe.p
		var age:float=probe.age_eff
		a.punch=.2
		for j in 10:a.step(DT)
		check(probe.p==pos and age==probe.age_eff and not a.done,"paused edge wave %d"%id)
		a.buffs[13]=5.
		for j in 10:a.step(DT)
		var t:float=probe.age_eff
		var members:=a.dots.filter(func(dot):return dot.has("formation_id"))
		check(members.all(func(dot):return absf(dot.age_eff-t)<.0001) and (t-age)<.16 and t>age,"shared web clock %d"%id)
		a.free()


func live() -> void:
	context="intro"
	var a:=trial(6)
	for tier in [46.,86.,117.,136.,220.]:
		a.elapsed=tier
		for value in 32:
			var e:=E.new()
			e.schedule_live(value)
			e.pattern=E.Shape.GAP
			e.next_at=tier
			e._plan(a)
			check(e.rhythm==0 and e.density==0 and e.holds_wall(),"initial ring is always loose and native")
			e._spawn(a)
			e.fired=1
			check(e.holds_wall(),"second warning protected")
			e.fired=3
			check(not e.holds_wall(),"ordinary waves resume")
			e._retire(a)
			e._plan(a)
			if tier<120:check(e.density<2,"no early dense variant")
	a.free()


func run() -> void:
	check(Book.WORD_PAGE==5 and E.TITLES.size()==50,"five ten-entry pages before letters")
	for density in 3:
		for mode in 6:
			for radius in [60.,90.,150.]:
				crossing(density,mode,radius)
	body_passes()
	edge()
	placements()
	interruptions()
	sweep()
	live()
	print("Pattern paths: %d checks, %d errors."%[checks,errors])
	quit(int(errors>0))

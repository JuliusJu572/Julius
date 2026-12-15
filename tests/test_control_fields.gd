extends SceneTree
## Real arena movement, explicit seeds and no profile writes.
const Arena:=preload("res://game/arena.gd")
const Profile:=preload("res://game/profile.gd")
const C:=Vector2(200,310)
const DT:=1./60
var errors:=0
var checks:=0


func _initialize():
	run.call_deferred()


func check(ok:bool,why:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(why)


func fresh(p:=Vector2(200,573),pilot:=0)->Arena:
	var a:=Arena.new()
	root.add_child(a)
	a.setup(0,pilot,{"seed":177},Profile.new().data)
	a.items.clear()
	a.dots.clear()
	a.spawn_cd=60
	a.item_cd=60
	a.wave_cd=60
	a.safe=0
	a.view_motion=false
	a.paint.enabled=false
	a.player=p
	a.target=p
	a.last_pos=p
	return a


func dot(a:Arena,p:Vector2,v:=Vector2.ZERO,kind:=1,warm:=0.)->Dictionary:
	a.add_dot(p,v,kind,5.,12.,warm)
	return a.dots.back()


func advance(a:Arena,n:int,dt:=DT):
	for j in n:a.step(dt)


func fly(a:Arena,v:Vector2,steps:=1):
	a.begin_drag(a.player)
	for j in steps:a.drag_to(a.player+v*(j+1.)/steps,v/steps/a.sensitivity)
	a.end_drag()
	advance(a,3)


func black_hole():
	for hz in [30,60,120]:
		var dt:float=1./hz
		var a:=fresh()
		dot(a,C)
		var source:=dot(a,C,Vector2.ZERO,0)
		source.source=80
		var warm:=dot(a,C+Vector2.UP*15,Vector2.ZERO,1,3.)
		a.pickup(18,C)
		check(a.kills==1 and a.tools.fields.swallowed==1,"coincident core at pickup")
		advance(a,ceili(hz*.25),dt)
		check(is_equal_approx(a.tools.fields.radius,200.) and a.kills==1 and warm.warm>0,"radius and preview")
		var inside:=dot(a,C+Vector2.UP*199)
		var outside:=dot(a,C+Vector2.DOWN*201)
		var outgoing:=dot(a,C+Vector2.LEFT*160,Vector2.LEFT*160)
		var wall:=dot(a,C+Vector2.RIGHT*80)
		wall.formation=true
		var shot:=dot(a,C+Vector2.RIGHT*113,Vector2.ZERO,5)
		shot.volley=true
		var boss_shot:=dot(a,C+Vector2.RIGHT*146)
		boss_shot.owner_boss_id=5
		a.step(dt)
		check(inside.has("vortex") and not outside.has("vortex"),"R-1 / R+1")
		check(outgoing.has("vortex") and outgoing.no_counter,"capture revokes polarity counter")
		advance(a,2*hz,dt)
		check(a.kills==3 and source.p==C,"outward 160 and edge captured once at %d Hz"%hz)
		check(wall.p==C+Vector2.RIGHT*80 and shot.p==C+Vector2.RIGHT*113 and boss_shot.p==C+Vector2.RIGHT*146,"formation, volley and boss motion preserved")
		var fast:=dot(a,C+Vector2(-80,0),Vector2.RIGHT*hz*160,0)
		fast.formation=true
		a.step(dt)
		check(a.kills==4 and fast.p==C,"swept crossing, original colour at centre")
		a.free()
	var a:=fresh()
	a.pickup(21,C)
	a.pickup(18,C)
	check(is_equal_approx(a.buffs[18],6.075) and not a.buffs.has(21),"copy duration")
	advance(a,18)
	var far:=dot(a,C+Vector2.UP*173)
	dot(a,C+Vector2.RIGHT*60)
	a.step(DT)
	a.pickup(18,Vector2(13,13))
	check(a.kills==1 and far.has("depart") and not far.has("vortex"),"old hole contracts, outer pursuer keeps tangent")
	dot(a,Vector2(6,7))
	a.step(DT)
	check(a.kills==2 and a.tools.fields.center==Vector2(13,13),"corner core")
	advance(a,35)
	check(not far.has("depart"),"smooth return to pursuit")
	a.buffs[18]=.44
	var late:=dot(a,Vector2(71,71))
	a.step(DT)
	check(not late.has("vortex"),"closing stops new capture")
	a.free()
	a=fresh(Vector2(200,580),6)
	a.pickup(18,C)
	advance(a,16)
	check(is_equal_approx(a.tools.fields.radius,220.),"Nova only extends outer radius")
	var held:=dot(a,C+Vector2.UP*201)
	a.pickup(52,a.player)
	advance(a,32)
	check(not held.has("vortex") and held.p==C+Vector2.UP*201,"red light takes precedence")
	advance(a,39)
	check(held.has("vortex") and held.p.y>109,"green resumes capture")
	a.free()
	for web in [false,true]:
		a=fresh()
		a.pickup(18,C)
		advance(a,17)
		var d:=dot(a,C+Vector2.UP*119)
		a.pickup(20,a.player)
		if web:a.pickup(13,a.player)
		advance(a,16)
		var before:Vector2=d.p
		a.step(DT)
		var expected:=DT*(a.Web.RATE if web else 1.)
		check(d.p.distance_to(C)<before.distance_to(C) and absf(d.p.distance_to(before)-d.v.length()*expected)<.001,"no second integration or reversed vortex")
		a.free()
	a=fresh(C+Vector2(0,-73))
	var v:=dot(a,C+Vector2(0,-82),Vector2.UP*41)
	var safe_turn:Vector2=a.tools.fields._safe_turn(a,v,Vector2.DOWN*210,DT)
	check(safe_turn.y<=0,"a new collision steers away")
	a.free()


func movement():
	var a:=fresh(C)
	a.pickup(7,C)
	fly(a,Vector2.DOWN*81)
	fly(a,Vector2.UP*81)
	check(not a.tools.lit,"lamp ignores tremor")
	fly(a,Vector2.DOWN*94)
	dot(a,C+Vector2.LEFT*79)
	fly(a,Vector2.UP*93)
	check(a.kills==1 and a.tools.lit,"lamp return")
	dot(a,C+Vector2.LEFT*79)
	fly(a,Vector2.DOWN*100)
	fly(a,Vector2.UP*100)
	check(a.kills==1,"lamp only once")
	a.free()
	for fire in [false,true]:
		a=fresh(C)
		a.pickup(8,C)
		if fire:a.pickup(6,C)
		fly(a,Vector2.UP*180)
		advance(a,44)
		check(not a.tools.ghost.is_finite(),"no early playback")
		advance(a,1)
		check(a.tools.ghost==C,"exact .80 second delay with or without fire")
		advance(a,3)
		check(a.tools.ghost.is_equal_approx(a.player),"ordered shadow catches up")
		a._relocate(Vector2(74,526))
		check(not a.tools.ghost.is_finite(),"break ghost on relocation")
		a.free()
	a=fresh(C)
	a.pickup(8,C)
	fly(a,Vector2.UP*180)
	advance(a,42)
	dot(a,C+Vector2.UP*88)
	advance(a,8)
	check(a.kills==1,"shadow sweeps between samples")
	a.free()
	for pieces in [1,3,40,72]:
		a=fresh(C)
		a.pickup(45,C)
		fly(a,Vector2.RIGHT*180,pieces)
		check(a.extra.pins.size()==4,"all pins in a flick")
		for i in range(1,4):
			check(a.extra.pins[i].distance_to(C+Vector2.RIGHT*(54*i))<.002,"pin location %d inputs"%pieces)
		fly(a,Vector2.UP*36)
		check(a.extra.pins.back().distance_to(C+Vector2(180,-36))<.002,"carry through corner")
		a._relocate(Vector2(45,50))
		fly(a,Vector2.DOWN*28)
		check(a.extra.pins.back().y>260,"no teleport bridge")
		a.free()
	a=fresh(C+Vector2(120,90))
	a.pickup(46,a.player)
	dot(a,C+Vector2(57,60))
	dot(a,C+Vector2(-30,60))
	fly(a,Vector2.UP*180)
	check(a.kills==1 and a.dots[0].p.x<200,"ruler sweep follows only the actual L")
	dot(a,C+Vector2(58,-35))
	a._relocate(C+Vector2(-74,165))
	advance(a,2)
	check(a.kills==1,"ruler never sweeps on relocation")
	a._relocate(Vector2(300,310))
	dot(a,Vector2(310.95,312))
	dot(a,Vector2(311.05,312),Vector2.ZERO,0)
	a._stroke_to(Vector2(300,314))
	check(a.kills==2,"intermediate tip and exact 6+radius edge")
	check(not a.extra._ruler_touches(Vector2(310,235),Vector2(330,140),Vector2(87,460),11),"cross-axis sweep excludes triangle exterior")
	a.free()


func control():
	var a:=fresh()
	a.pool(C,22,1.15,9)
	a.pool(C,22,1.15,9)
	var d:=dot(a,C,Vector2.RIGHT*100,0)
	a.step(DT)
	check(absf(d.p.x-200.-.18*100*DT)<.001,"overlapping frost runs once")
	d.p.x+=30
	var initial:Vector2=d.p
	a.step(DT)
	check(d.p.x-initial.x<.4,"gradual frost thaw")
	advance(a,14)
	check(not d.has("thaw"),".22 second thaw")
	a.free()
	a=fresh()
	a.pickup(15,C)
	for i in 14:dot(a,C+Vector2.from_angle(i*TAU/14)*100)
	a.step(DT)
	check(a.tools.fields.attracted==10,"decoy cap")
	a.dots.clear()
	for i in 4:dot(a,C+Vector2.from_angle(i*PI/2)*24)
	a.step(DT)
	check(a.dots.is_empty() and a.kills==0 and a.tools.fields.caught.size()==4,"trapped are harmless, not yet paid")
	dot(a,C)
	dot(a,C+Vector2.UP*65,Vector2.ZERO,0)
	dot(a,C+Vector2.UP*80,Vector2.ZERO,0)
	a.step(DT)
	check(a.kills==6 and a.dots.size()==1 and not a.buffs.has(15),"fifth trap bursts once")
	a.free()
	a=fresh()
	a.pickup(15,C)
	a.buffs[15]=.04
	dot(a,C+Vector2.UP*61,Vector2.ZERO,0)
	advance(a,6)
	check(a.kills==0 and a.coins==1,"empty trap earns no extra reward")
	a.free()
	a=fresh(C)
	a.pickup(16,C)
	d=dot(a,C+Vector2.UP*43)
	var event:=dot(a,C+Vector2.RIGHT*42)
	event.formation=true
	a.step(DT)
	check(d.p.y<267 and d.p.x!=200 and event.p==C+Vector2.RIGHT*42,"wind slides only pursuit")
	a.free()
	a=fresh()
	d=dot(a,C,Vector2.RIGHT*60,0)
	event=dot(a,C+Vector2.UP*44,Vector2.RIGHT*60,0)
	event.formation=true
	a.pickup(20,C)
	advance(a,9)
	check(d.p.x==209,"reverse telegraph")
	advance(a,12)
	check(d.p.x<209 and event.p.x==221,"only eligible shots reverse")
	a.free()
	a=fresh(C)
	a.pickup(22,C)
	for id in [0,9,24,27,0,-1]:
		a._spawn_item(id,C+Vector2.RIGHT*185,id==9)
	a.items[4].side="near"
	a.step(DT)
	for i in a.items.size():
		check(a.items[i].p.x==(380.5 if i in [0,5] else 385.),"magnet filters slot %d"%i)
	a.free()
	a=fresh()
	a.pickup(21,C)
	a.pickup(28,C)
	a.step(DT)
	check(a.tricks.outline<220 and a.tricks.outline>218,"copy does not enlarge outer ring")
	a.buffs[28]=.01
	dot(a,C+Vector2.RIGHT*39)
	dot(a,C+Vector2.RIGHT*41)
	a.step(DT)
	check(a.kills==1 and not a.buffs.has(28),"final radius 40")
	a.step(DT)
	check(a.kills==1,"no lingering ring")
	a.free()
	a=fresh()
	dot(a,C+Vector2.UP*19,Vector2.ZERO,0,.2).col=Color.GREEN
	dot(a,C+Vector2.UP*8,Vector2.ZERO,0).exiting=true
	dot(a,C+Vector2.UP*25).col=Color.RED
	d=dot(a,C+Vector2.UP*110)
	d.col=Color.BLUE
	d.logical_color=Color.RED
	a.pickup(37,C)
	check(a.kills==2 and a.extra.sampled==2 and a.extra.dye==Color.RED,"logical swatch and sample count")
	a.free()


func run():
	black_hole()
	movement()
	control()
	print("Control fields: %d checks, %d errors."%[checks,errors])
	quit(int(errors>0 or checks<70))

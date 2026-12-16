extends SceneTree
## godot --headless --script tests/test_paper_train.gd
## Exercise the actual movement, contact and expiry paths without a profile file.
const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const Train := preload("res://game/paper_train.gd")
const DT := 1./60.
var checks:=0
var errors:=0


func _initialize():
	run.call_deferred()


func check(ok:bool,name:String):
	checks+=1
	if not ok:
		push_error(name)
		errors+=1


func make(p:=Vector2(80,400),heading:=0.)->Arena:
	var a:=Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":3048},Profile.new().data)
	a.dots.clear()
	a.items.clear()
	a.player=p
	a.target=p
	a.last_pos=p
	a.angle=heading
	a.safe=0.
	a.paint.enabled=false
	a.spawn_cd=INF
	a.item_cd=INF
	a.wave_cd=INF
	a.relative=false
	a.offset=0.
	return a


func dot(a:Arena,p:Vector2):
	a.add_dot(p,Vector2.ZERO,0,5.)


func stroke(a:Arena,points:Array):
	a.begin_drag(a.player)
	for q in points:a.drag_to(q,Vector2.ZERO)
	a.end_drag()
	a.step(DT)


func turn_and_heat():
	var a:=make()
	a.pickup(48,a.player)
	var c:Train=a.extra.convoy
	check(c.cars.size()==1 and c.head==Vector2(45,400),"short engine at pickup")
	dot(a,Vector2(195,414))
	dot(a,Vector2(254,337))
	dot(a,Vector2(210,291))
	dot(a,Vector2(192,347))
	stroke(a,[Vector2(240,400),Vector2(240,305),Vector2(155,305),Vector2(155,325)])
	check(a.kills==3 and a.dots[0].p==Vector2(192,347),"multiple same-tick bends never cut the corner")
	check(c.cars.size()==5 and c.cars[0].distance_to(Vector2(170,305))<.02,"head follows the measured path, not a chord")
	check(c.axes[0].x<-.95 and c.axes[3].y<-.95 and c.heading==Vector2.DOWN,"individual poses on a turn")
	check(c.cars[3].distance_to(Vector2(240,337))<.02,"rear carriage follows the old vertical section")
	dot(a,Vector2(218,400))
	dot(a,Vector2(92,400))
	dot(a,c.cars[2])
	a.step(DT)
	check(a.kills==5 and a.dots.size()==2,"hot track and body both clear late arrivals, not unlimited trail")
	for i in 59:a.step(DT)
	dot(a,Vector2(218,400))
	a.step(DT)
	check(a.kills==5 and c._cinders.is_empty(),"cooling stops damage")
	a.free()


func hairpin():
	for direction in [-1.,1.]:
		var a:=make(Vector2(200,336),PI if direction<0 else 0.)
		a.pickup(48,a.player)
		var out:Vector2=Vector2.RIGHT*direction
		var start:Vector2=a.player
		stroke(a,[start+out*151.,start+out*89.])
		var c:Train=a.extra.convoy
		check(c.head.distance_to(start+out*124.)<.02,"hairpin head follows the return")
		check(c.heading.dot(out)<-.99 and c.axes[3].dot(out)>.99,"tail has not turned around too early")
		a.free()
	var a:=make()
	a.pickup(48,a.player)
	a.safe=0.
	dot(a,a.player+Vector2.RIGHT*66)
	stroke(a,[a.player+Vector2.RIGHT*139])
	check(a.done and a.hits==1,"no hidden immunity ahead of locomotive")
	a.free()


func exit_flight():
	for hz in [30.,60.,120.]:
		var a:=make()
		a.pickup(21,a.player)
		a.pickup(48,a.player)
		check(is_equal_approx(a.buffs[48],5.4*1.35) and not a.buffs.has(21),"one copy extension")
		a.pickup(48,a.player)
		check(is_equal_approx(a.buffs[48],5.4),"refresh normal time")
		stroke(a,[Vector2(240,400),Vector2(240,305),Vector2(250,305)])
		var c:Train=a.extra.convoy
		# The last 10 units point right while the engine is still on the
		# previous vertical segment. Detach at its position along the last input.
		var start:Vector2=c.head
		for i in ceili((5.4-DT)*hz)-1:a.step(1./hz)
		check(not c.leaving,"no early departure at %d Hz"%hz)
		for i in 2:a.step(1./hz)
		check(c.leaving and c.active and not a.buffs.has(48),"physical expiry at %d Hz"%hz)
		check(c.head.x>start.x and absf(c.head.y-start.y)<.01,"last real tangent retained during idle")
		var p:Vector2=c.head
		dot(a,p+Vector2(55,0))
		dot(a,p+Vector2(64,32))
		a._relocate(Vector2(69,87))
		a.step(.26)
		check(a.kills==1 and a.dots.size()==1,"long exit step uses swept collision")
		check(c.head.distance_to(p+Vector2.RIGHT*Train.EXIT_SPEED*.26)<.02,"pilot no longer steers detached train")
		for i in 10:a.step(.03)
		check(c.head.x>400 and c.active and c.cars[-1].x<400,"tail survives beyond head exit")
		dot(a,c.cars[-1])
		a.step(1./hz)
		check(a.kills==2,"last carriage can still clear")
		for i in int(2.*hz):a.step(1./hz)
		check(not c.active and c.cars.is_empty() and c._path.is_empty() and c._cinders.is_empty(),"no trail or buffers after departure")
		a.free()


func parked():
	var a:=make(Vector2(200,430),-PI/2)
	a.pickup(48,a.player)
	var c:Train=a.extra.convoy
	dot(a,Vector2(200,294))
	for j in 320:a.step(DT)
	check(a.kills==0 and c.cars.size()==1 and c.head.distance_to(Vector2(200,465))<.01,"waiting engine does not manufacture a track")
	for j in 57:a.step(DT)
	check(a.kills==1 and c.leaving and c.active and absf(c.head.x-200.)<.01,"standstill fallback uses pickup heading")
	for j in 130:a.step(DT)
	check(not c.active and c.cars.is_empty(),"vertical tail leaves screen")
	a.free()


func broken_track():
	var a:=make(Vector2(40,400))
	a.pickup(48,a.player)
	stroke(a,[Vector2(149,400)])
	var c:Train=a.extra.convoy
	dot(a,Vector2(206,300))
	a._relocate(Vector2(303,177))
	a.step(DT)
	check(a.kills==0 and c.cars.size()==1 and c._cinders.is_empty(),"no cross-portal connection")
	stroke(a,[Vector2(373,177)])
	check(c.head.distance_to(Vector2(338,177))<.01 and a.kills==0,"new track starts after relocation")
	a.buffs[48]=.01
	a.step(DT)
	a.pickup(48,a.player)
	check(c.active and not c.leaving and c.cars.size()==1,"restart while leaving replaces the old train")
	for j in 470:
		var tangent:=Vector2.from_angle(j*1.19)
		c.stroke(a)
		a.player+=tangent*.22
	a.target=a.player
	a.buffs[48]=.01
	a.step(DT)
	check(c.active and c.head.is_finite() and c._path.size()<=Train.MAX_KNOTS,"very short strokes stay bounded")
	a.free()


func curve(motion:bool)->Array:
	var a:=make(Vector2(200,455),0.)
	a.view_motion=motion
	a._spawn_item(48,a.player)
	a.step(DT)
	for j in 39:dot(a,Vector2(200,345)+Vector2.from_angle(j*TAU/39.)*124.)
	for i in 180:
		var q:=Vector2(200,345)+Vector2.from_angle(PI/2-i*.029)*110.
		stroke(a,[q])
	var c:Train=a.extra.convoy
	for p in c.cars:check(absf(p.distance_to(Vector2(200,345))-110.)<.1,"car stays on curved guide")
	check(not a.done and a.kills>20 and a.picked_count==1,"real pickup and curved sweep")
	var snapshot:=[a.player,c.cars.duplicate(),c.axes.duplicate(),a.kills,a.coins]
	a.free()
	return snapshot


func dense():
	var a:=make(Vector2(200,455),0.)
	a.safe=99.
	a.pickup(48,a.player)
	var c:Train=a.extra.convoy
	var times:=PackedFloat64Array()
	for i in 304:
		for j in range(a.dots.size(),272):
			var k:int=i*31+j
			var p:=Vector2(12+137*k%376,14+89*k%591)
			a.add_dot(p,Vector2.from_angle(k*2.31)*71.,2,5.7,12.,0.,true)
		if i==0:check(a.dots.size()==272,"peak density reached")
		var q:=Vector2(200+155*sin(i*.048),345+110*cos(i*.06))
		var t:=Time.get_ticks_usec()
		stroke(a,[q])
		if i>=4:times.append((Time.get_ticks_usec()-t)/1000.)
		check(c._path.size()<=Train.MAX_KNOTS and c._cinders.size()<=Train.MAX_CINDERS and c.cars.size()<=Train.CARS,"bounded train data")
	times.sort()
	check(c.active and not c.leaving and c.cars.size()==Train.CARS,"full train throughout stress pass")
	print("272-dot train, 300 full arena steps, CPU ms p50=%.3f p95=%.3f max=%.3f, kills=%d"%[times[149],times[284],times[299],a.kills])
	a.free()


func run():
	turn_and_heat()
	hairpin()
	exit_flight()
	parked()
	broken_track()
	check(curve(false)==curve(true),"motion toggle preserves train geometry, rewards and contacts")
	dense()
	print("Paper train: %d checks, %d errors."%[checks,errors])
	quit(int(errors!=0 or checks<350))

extends SceneTree
const Arena=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const DT=1./60.
var errors:=0
func _initialize():run.call_deferred()
func check(ok,reason):
	if not ok:
		errors+=1
		print("FAIL ",reason)

func clean():
	var a=Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":7132},Profile.new().data)
	a.items.clear()
	a.dots.clear()
	a.spawn_cd=INF
	a.item_cd=INF
	a.paint.enabled=false
	a.safe=0
	return a

func event(m,p,drag=false,down=false,index=0):
	var e=InputEventScreenDrag.new() if drag else InputEventScreenTouch.new()
	e.position=m.transform*p
	e.index=index
	if not drag:e.pressed=down
	m._input(e)

func run():
	for rel in [true,false]:
		for body in [true,false]:
			var a=clean()
			a.relative=rel
			a.target=Vector2(80,388)
			a.player=a.target
			a.history=[Vector2(32,320)]
			a.pickup(17,a.player)
			a.safe=0
			if body:
				a.start_boss(1,400)
				a.boss.position=Vector2(165,388)
			else:a.add_dot(Vector2(134,388),Vector2.ZERO,0,5)
			a._spawn_item(-1,Vector2(250,388))
			var origin=a.player+Vector2.DOWN*a.offset
			a.begin_drag(origin)
			a.drag_to(origin+Vector2.RIGHT*180,Vector2.RIGHT*180)
			a.drag_to(origin+Vector2.RIGHT*160,Vector2.LEFT*20)
			for tick in 5:
				a.step(DT)
				check(a.player==Vector2(32,320) and a.flight.path.is_empty() and a.coins==1,"F01 %s %s %s %s"%[rel,body,tick,a.player])
			check(a.hits==1 and not a.buffs.has(17),"F01 consume")
			a.free()
	for motion in [true,false]:
		var a=clean()
		a.view_motion=motion
		a.kills=5
		a._impact(0)
		for i in 6:a.step(DT)
		check(is_equal_approx(a.elapsed,.075),"F02 "+str(a.elapsed))
		a.free()
	for ttl in [.025,.1,DT,.01]:
		var a=clean()
		a.pickup(53,a.player)
		a.buffs[53]=ttl
		a.safe=0
		for x in [19,19]:
			a.add_dot(a.player+Vector2(x,0),Vector2(144,0),0,5)
			a.dots.back().close=true
		a.step(DT)
		check(a.grazes==1 and a.coins==(2 if ttl>DT else 1),"F03 ttl=%s coins=%s"%[ttl,a.coins])
		a.free()
	for earlier in [-1.,0.,1.]:
		var a=clean()
		var start=a.player
		a.add_dot(start+Vector2(2.+a.hit_radius+2.34,0),Vector2.ZERO,0,5.)
		a._spawn_item(12,start+Vector2(2.+a.catch_radius+earlier,0))
		a._stroke_to(start+Vector2(4.,0))
		check(a.done==(earlier>0),"substep order %s"%earlier)
		a.free()
	var m=load("res://main.tscn").instantiate()
	m.profile.volatile_mode=true
	root.add_child(m)
	m.set_physics_process(false)
	m.act("hangar")
	m.choose_pilot(1)
	check(m.data.pilot==0,"F06 preview")
	m.home()
	m.play(1,{"seed":31})
	for dist in [0.,3.9,4.,4.1]:
		m.change("ready")
		var origin=Vector2(70,390)
		event(m,origin,false,true)
		check(m.scene=="ready","F07 down")
		event(m,origin+Vector2(dist,0))
		check(m.scene==("ready" if dist<4 else "play"),"F07 up "+str(dist))
	m.results={"won":true,"best":false}
	m.change("end")
	var k=InputEventKey.new()
	k.keycode=KEY_ENTER
	k.pressed=true
	m._input(k)
	check(m.arena.level==2 and m.scene=="ready","F04 next")
	check("感应爆破" in str(Arena.ITEMS[33]),"F05 shield")
	m.free()
	print("Flight contract ",errors," discrepancies")
	quit(int(errors>0))

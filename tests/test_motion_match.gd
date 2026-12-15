extends SceneTree
## Same input, per-tick comparison of cannon rows, actual hits and clocks.
const Arena=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const DT=1./60
func _initialize():run.call_deferred()

func run():
	var errors:=0
	var ticks:=0
	for mode in [0,1]:
		var flights=[]
		for i in 2:
			var a=Arena.new()
			root.add_child(a)
			a.setup(5,0,{"seed":7131},Profile.new().data)
			a.paint.enabled=false
			a.view_motion=i==0
			a.pickup(24,a.player)
			a.begin_drag(Vector2(200,300))
			flights.append(a)
		var finger:=Vector2(200,300)
		for frame in 380:
			var delta=Vector2.ZERO
			if frame%60==0:delta=Vector2.UP*50.
			elif frame%60==15:delta=Vector2.DOWN*55.
			elif frame%60==33:delta=Vector2.UP*5.
			finger+=delta
			for a in flights:
				if mode and frame%37==0:a.view_motion=not a.view_motion
				if delta!=Vector2.ZERO:a.drag_to(finger,delta)
				if frame in [72,136,255]:
					for j in 8:a.add_dot(a.player+Vector2.from_angle(j*TAU/8.)*64,Vector2.ZERO,0,6)
					a._impact(a.kills-5)
				a.step(DT)
			var r=flights[0]
			var s=flights[1]
			ticks+=1
			if (r.tricks.bearing!=s.tricks.bearing or r.tricks.rounds!=s.tricks.rounds or
					r.elapsed!=s.elapsed or r.kills!=s.kills or r.punch!=s.punch or
					r.player!=s.player or r.hits!=s.hits or r.dots!=s.dots or r.done!=s.done or
					(r.boss.hp if r.boss else 0.)!=(s.boss.hp if s.boss else 0.)):
				push_error("F02 seed=7131 plane=0 room=5 mode=%s frame=%s"%[mode,frame])
				errors+=1
				break
			if r.done:break
		for a in flights:a.free()
	if ticks<600:errors+=1
	print("Motion pairs ",ticks," ticks, ",errors," errors")
	quit(int(errors>0))

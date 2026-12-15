extends SceneTree
const Main=preload("res://main.tscn")
var faults:=0
func check(ok,why):
	if not ok:
		faults+=1
		push_error(why)
func _initialize():run.call_deferred()
func run():
	var m=Main.instantiate()
	m.profile.volatile_mode=true
	root.add_child(m)
	m.set_physics_process(false)
	for ticks in [23,198]:
		m.play(0,{"seed":621})
		m.change("play")
		var a=m.arena
		a.dots.clear()
		a.safe=0
		a.spawn_cd=100
		a.wave_cd=100
		a.item_cd=100
		for i in ticks:
			a.target=Vector2(120+i,390+20*sin(i*.1))
			if i in [88,160]:a._relocate(Vector2(60,82))
			a.step(1./60)
		a.add_dot(a.player,Vector2.ZERO,1,5)
		var id=a.dots.back().entity_id
		a.step(1./60)
		while m.scene=="impact":await process_frame
		check(a.last_hit.source_id==id and a.last_hit.cause=="追兵","identity")
		check(m.scene=="end" and a.review.frames.back().t==a.elapsed,"fatal snapshot")
		check(a.review.frames.size()<=61 and a.elapsed-a.review.frames.front().t<=2.00001,"bounded snapshots")
		var before=m.data.duplicate(true)
		var rng=a.rng.state
		m.act("review")
		for k in 50:
			a.review.seek(50 if k%2==0 else 350)
			check(a.review.focus==(0 if k%2==0 else a.review.frames.size()-1),"scrub")
		m.back()
		m._end(false)
		check(m.scene=="end" and m.data==before and rng==a.rng.state,"read-only result")
		m.act("again")
		check(m.arena.review.frames.size()==1 and m.arena!=a,"no stale review")
		m.home()
	m.play(0,{"seed":27})
	var a=m.arena
	a.dots.clear()
	for k in 272:a.add_dot(Vector2(55,35),Vector2.ZERO,0,5,30.,0.,true)
	for k in 126:
		a.elapsed+=1./60
		a.review.sample(a)
	check(a.review.bytes()<2*1024*1024 and a.review.frames.size()==61,"packed replay")
	print("Full 272-dot review ",a.review.bytes()," bytes, errors ",faults)
	m.free()
	quit(int(faults>0))

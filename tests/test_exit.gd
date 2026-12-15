extends SceneTree
const A=preload("res://game/arena.gd")
const P=preload("res://game/profile.gd")
var errors=0
func check(ok,what):
	if not ok:
		push_error(what)
		errors+=1
func arena():
	var a=A.new()
	root.add_child(a)
	a.setup(255,0,{"seed":7123},P.new().data)
	a.dots.clear()
	a.items.clear()
	a.safe=0.
	return a
func _initialize():run.call_deferred()
func run():
	for t in [10.,58.,75.]:
		var a=arena()
		a.elapsed=t
		a.pickup(24,a.player)
		a._spawn_item(24,Vector2(100,500))
		a.boss.hit(1000.)
		a.step(1./60)
		check(a.defeat_at==t and a.boss==null and not a.buffs.has(24) and a.safe>0,"leave mount")
		check(a.items.filter(func(e):return e.id==-1).size()==9,"coins once")
		check(a.dots.is_empty() and a.shots.is_empty(),"no last salvo")
		while not a.exit_open and a.elapsed<t+5:a.step(1./60)
		check(a.exit_open and a.elapsed<=maxf(t,minf(60,t+4))+.017,"bounded gate %s"%t)
		check(a.items.all(func(e):return e.id==-1 or (e.id==24 and e.ready==INF)), "dormant mount")
		for extra in 10:a.step(1./60)
		check(a.items.size()==9 and a.dots.is_empty() and not a.done,"no post-kill wave")
		a.free()
	var game=arena()
	game.elapsed=71
	game.step(1./60)
	check(not game.exit_open,"living boss")
	game.boss.hit(200)
	game.player=Vector2(game.gate_x,12)
	game.target=game.player
	game.add_dot(game.player,Vector2.ZERO,0,6)
	var events=[]
	game.finished.connect(func(w):events.append(w))
	game.step(1./60)
	game.step(1./60)
	check(events==[false] and game.defeat_at>0,"lethal before exit")
	game.free()
	print("Departure errors ",errors)
	quit(int(errors!=0))

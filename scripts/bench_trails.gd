extends SceneTree
## Fixed workload, no live profile. Reports median CPU time, not graphics FPS.
const Arena=preload("res://game/arena.gd")
func _initialize():run.call_deferred()

func run():
	var a=Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":117},preload("res://game/profile.gd").new().data)
	a.paint.enabled=false
	a.dots.clear()
	a.safe=500
	a.player=Vector2(200,580)
	for i in 155:a.add_dot(Vector2(10+19*(i%20),10+29*(i/20)),Vector2.ZERO,0,5.8)
	for n in [0,16,72]:
		a.pools.clear()
		for i in n:a.pool(Vector2(15+fmod(29*i,370),315+fmod(47*i,205)),20,4,9 if i%5==0 else 6)
		var times=[]
		for block in 7:
			var start=Time.get_ticks_usec()
			for i in 60:a._move_dots(0.00001)
			times.append(float(Time.get_ticks_usec()-start)/60)
		times.sort()
		print("155 dots, %d trails, median %.1f us/step, survivors %d"%[n,times[3],a.dots.size()])
	a.free()
	quit()

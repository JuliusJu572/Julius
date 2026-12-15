extends SceneTree
## godot --headless --script tests/test_separation.gd
const Separation := preload("res://game/separation.gd")
const STEP := 1.0 / 60.0
var errors := 0
var checks := 0


func check(ok: bool, why: String):
	checks += 1
	if ok: return
	errors += 1
	if errors <= 10: push_error(why)


func chaser(p: Vector2, kind := 1) -> Dictionary:
	return {"kind":kind, "p":p, "v":Vector2(56,-18), "r":10.0 if kind == 5 else 6.0, "ttl":5.0}


func center(dots: Array) -> Vector2:
	var sum := Vector2.ZERO
	for d in dots: sum += d.p
	return sum / dots.size()


func benchmark():
	var sim := Separation.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1012
	for counts in [[36, 6], [60, 16], [155, 35]]:
		var dots := []
		for i in counts[0]:
			var p := Vector2(rng.randf()*400, rng.randf()*620)
			dots.append(chaser(p, 1 if i < counts[1] else 0))
		var start := Time.get_ticks_usec()
		for i in 5000:
			sim.apply(dots, STEP, Vector2(200, 388))
		print("%d dots, %d chasers: %.2f us/tick" % [counts[0],counts[1],(Time.get_ticks_usec()-start)/5000.0])


func _initialize():
	var separation := Separation.new()
	var player := Vector2(200, 388)
	var at := Vector2(104, 156)
	var pair := [chaser(at), chaser(at, 5)]
	separation.apply(pair, STEP)
	check(pair[0].p.distance_to(pair[1].p) > .5, "a perfect overlap must open")
	check(center(pair).distance_to(at) < .001, "pair drift")
	for key in ["warm", "source", "formation", "volley", "ttl"]:
		var mixed := [chaser(at), chaser(at)]
		mixed[1][key] = .01 if key == "ttl" else 1
		var before := mixed.duplicate(true)
		separation.apply(mixed, STEP, player)
		check(mixed == before, "excluded dot "+key)
	for kind in [0, 2, 3, 4, 6, 7]:
		var mixed := [chaser(at), chaser(at, kind)]
		separation.apply(mixed, STEP, player)
		check(mixed[0].p == at and mixed[1].p == at, "non-pursuit kind %d" % kind)
	var far := [chaser(at), chaser(at + Vector2(20,0))]
	var copy := far.duplicate(true)
	separation.apply(far, STEP)
	check(copy == far, "no correction at range")
	# Cross a grid boundary in every direction, including radial alignment.
	for i in 32:
		var offset := Vector2.from_angle(i * TAU / 32) * 2.0
		var points := [chaser(at-offset), chaser(at+offset, 5)]
		var before := points.duplicate(true)
		separation.apply(points, .2, player)
		check(center(points).distance_to(at) < .001, "boundary pair drift")
		check(points[0].p.distance_to(points[1].p) > 4, "missed pair across cells")
		for j in 2:
			check(points[j].p.distance_to(before[j].p) <= .4001, "displacement cap")
			check(points[j].p.distance_to(player) + .0001 >= before[j].p.distance_to(player), "pushed toward plane")
			check(points[j].v == before[j].v, "changed speed")
	var crowd := []
	for i in 155: crowd.append(chaser(at, 5 if i%5 == 0 else 1))
	var replay := crowd.duplicate(true)
	var reference := Separation.new()
	var peak := 0.0
	var first := Time.get_ticks_usec()
	for step in 120:
		var prior := PackedVector2Array()
		for d in crowd: prior.append(d.p)
		separation.apply(crowd, STEP, player)
		reference.apply(replay, STEP, player)
		for j in crowd.size():
			peak = maxf(peak, prior[j].distance_to(crowd[j].p))
			check(crowd[j].p.distance_to(player)+.0001 >= prior[j].distance_to(player), "crowd moved inward")
	var elapsed := Time.get_ticks_usec()-first
	check(crowd == replay, "replay divergence")
	check(peak <= .4001, "stack exceeded cap")
	check(center(crowd).distance_to(at) < .002, "crowd centroid drift")
	var distinct := {}
	for d in crowd: distinct[d.p] = true
	check(distinct.size() > 100, "stack failed to separate")
	if "--bench" in OS.get_cmdline_user_args(): benchmark()
	print("Separation: %d checks, %d distinct positions, peak %.3f, paired stress %d ms, %d errors." % [checks,distinct.size(),peak,elapsed/1000,errors])
	quit(int(errors > 0))

extends SceneTree
## godot --headless -s tests/test_drop_site.gd
const Drop := preload("res://game/drop_site.gd")
const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		if errors <= 8: push_error(reason)


func _board() -> Arena:
	var a := Arena.new()
	root.add_child(a)
	a.setup(0, 0, {"seed": 107}, Profile.new().data)
	a.dots.clear()
	a.items.clear()
	return a


func _clear(a: Arena, p: Vector2) -> bool:
	if not p.is_finite(): return false
	if p.x < 48 or p.x > 352 or p.y < 64 or p.y > 556: return false
	if absf(p.x-200) + absf(p.y-310) > 344.001: return false
	if p.distance_to(a.player) < 150 or p.distance_to(a.player) > 340: return false
	for d in a.dots:
		if p.distance_to(d.p) < 22 + d.r: return false
	for item in a.items:
		if p.distance_to(item.p) < 59: return false
	return not a.boss or p.distance_to(a.boss.position) >= a.boss.radius + 30


func _test_rng() -> void:
	var a := _board()
	var reference := RandomNumberGenerator.new()
	reference.seed = 403
	a.rng.seed = 403
	var first := Drop.choose(a)
	reference.randf()
	reference.randf()
	check(reference.state == a.rng.state, "exactly two random coordinates per drop")
	a.rng.seed = 403
	a.target = Vector2(14, 28)
	a.strokes.append(Vector2(212, 290))
	check(Drop.choose(a) == first, "queued movement must not change the drop")
	a.add_dot(first, Vector2.ZERO, 0, 10)
	a.rng.seed = 403
	var replacement := Drop.choose(a)
	check(_clear(a,replacement), "dot occupying the original spot forces a clear site")
	check(a.rng.state == reference.state, "crowding must not change the draw count")
	check(a.dots.size() == 1 and a.dots[0].p == first, "the chooser must not move enemies")
	a.free()


func _test_lanes() -> void:
	var a := _board()
	a.player = Vector2(200, 520)
	var p := Vector2(200, 283)
	var empty := Drop._score(a, p)
	a.add_dot(a.player + Vector2.UP * 5, Vector2.ZERO, 0, 6)
	a.add_dot(p + Vector2.UP * 44, Vector2.ZERO, 0, 6)
	check(Drop._score(a, p) == empty, "ignore the starting finger and dots beyond the pickup")
	for i in 4:
		a.add_dot(a.player + Vector2.UP * (55 + i*37), Vector2.ZERO, 0, 6)
		var score := Drop._score(a, p)
		check(score > empty if i < 3 else score < empty, "prefer one to three blockers over empty or crowded lanes")
	a._spawn_item(9, p)
	check(Drop._score(a, p) == -INF, "another pickup reserves the destination")
	a.items.clear()
	a.start_boss(1, 20)
	a.boss.position = p
	check(Drop._score(a, p) == -INF, "the boss reserves its occupied area")
	a.boss.radius = 800
	check(Drop.choose(a) == Vector2.INF, "defer a fully obstructed drop")
	a.free()


func _test_sweep() -> void:
	var a := _board()
	a.start_boss(3, 50)
	a.boss.position = Vector2(180, 213)
	a._spawn_item(7, Vector2(249, 364))
	a._spawn_item(3, Vector2(122, 411))
	var layout := RandomNumberGenerator.new()
	layout.seed = 1927
	var total := 0
	var retries := 0
	var preferred := 0
	var distance_sum := 0.0
	for count in [0, 32, 75, 155]:
		for trial in 120:
			a.dots.clear()
			for j in count:
				a.add_dot(Vector2(layout.randf()*400, layout.randf()*620),Vector2.ZERO,0,layout.randf_range(4,10))
			a.player = [Vector2(9,7), Vector2(391,7), Vector2(9,610), Vector2(391,610),
				Vector2(200,310), Vector2(125,465)][trial%6]
			var p := Drop.choose(a)
			if not p.is_finite():
				retries += 1
				check(count >= 75, "sparse boards have enough open sites")
				continue
			check(_clear(a,p), "all clearances hold from center and edges, trial %d/%d" % [count,trial])
			if count == 0: continue
			total += 1
			distance_sum += a.player.distance_to(p)
			var blockers := 0
			for d in a.dots:
				var nearest := Geometry2D.get_closest_point_to_segment(d.p, a.player, p)
				if nearest.distance_to(a.player) > 24 and nearest.distance_to(p) > 26 and nearest.distance_to(d.p) < d.r+8:
					blockers += 1
			if blockers >= 1 and blockers <= 3: preferred += 1
	check(total > 330 and preferred >= total * .65, "keep most populated lanes challenging and reachable")
	print("Drop sites: 480 boards, %d deferrals, %d/%d preferred populated lanes, mean %.1f px." %
		[retries, preferred, total, distance_sum/maxi(1,total)])
	a.free()


func _run() -> void:
	_test_rng()
	_test_lanes()
	_test_sweep()
	print("Drop site errors: %d." % errors)
	quit(1 if errors else 0)

extends SceneTree
## godot --headless --script tests/test_rules.gd
## Compare live arena decisions. No art readbacks or player save data needed.
const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const P := Vector2(200,310)
const STEP := 1.0/60.0
var checks := 0
var errors := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	errors += 1
	if errors <= 10: push_error(why)


func fresh(room := 0) -> Arena:
	var a := Arena.new()
	root.add_child(a)
	a.setup(room,0,{"seed":57},Profile.new().data)
	a.dots.clear()
	a.items.clear()
	a.spawn_cd = 60
	a.item_cd = 60
	a.wave_cd = 60
	a.player = P
	a.target = P
	a.view_motion = false
	a.paint.enabled = false
	a.safe = 0
	return a


func advance(a: Arena, count: int) -> void:
	for i in count: a.step(STEP)


func depart(a: Arena) -> void:
	var delta: Vector2 = Vector2.RIGHT*130/a.sensitivity
	a.begin_drag(P)
	a.drag_to(P+delta,delta)
	a.end_drag()
	advance(a,3)
	check(a.player.is_equal_approx(P+Vector2.RIGHT*130),"relative departure")


func test_fixed_cloud() -> void:
	for room in [0,1]:
		for id in [12,33]:
			var a := fresh(room)
			var where := "room %d guard %d"%[room,id]
			a.pickup(id,P)
			advance(a,20)
			# The rim reacts to the incoming core, before the hull touches it.
			var radius := 18.36 if room==0 else 22.71
			a.add_dot(P,Vector2.ZERO,0,5)
			var visitor: Dictionary = a.dots.back()
			visitor.p = P+Vector2.LEFT*(radius+visitor.core+.2)
			a.step(STEP)
			check(a.pools.is_empty() and a.kills==0,"outside "+where)
			visitor.p.x += .4
			a.step(STEP)
			check(a.kills==1 and a.pools.size()==1 and not a.done,"trigger "+where)
			if a.pools.is_empty():
				a.free()
				continue
			var cloud: Dictionary = a.pools.front()
			check(cloud.kind==33 and cloud.p==P and is_equal_approx(cloud.t,2.4),"lifetime "+where)
			depart(a)
			a.add_dot(P+Vector2.UP*121,Vector2.DOWN*91,0,5)
			a.add_dot(a.player+Vector2.DOWN*34,Vector2.ZERO,0,5)
			var beside: Dictionary = a.dots.back()
			advance(a,64)
			check(a.pools.has(cloud) and cloud.p==P and a.kills==2,"moving arrival "+where)
			check(a.dots.size()==1 and a.dots.has(beside),"cloud detached from aircraft "+where)
			# The last clear and the following miss narrowly straddle 2.4 s.
			advance(a,75)
			a.add_dot(P,Vector2.ZERO,0,5)
			a.step(STEP)
			check(a.kills==3 and cloud.t>0 and cloud.t<.034,"still active at tick 143 "+where)
			advance(a,2)
			a.add_dot(P,Vector2.ZERO,0,5)
			advance(a,2)
			check(a.kills==3 and a.pools.is_empty() and a.dots.size()==2,"expired at tick 145 "+where)
			a.free()


func test_single_red() -> void:
	# Exercise the pickup path and an actual crossing during the later pulses.
	# The generic burst's impact pause and static arrivals live in test_tempo.
	var a := fresh()
	a.add_dot(P+Vector2.LEFT*53,Vector2.ZERO,0,5)
	a.add_dot(P+Vector2.UP*113,Vector2.DOWN*80,0,5)
	var later: Dictionary = a.dots.back()
	a.pickup(0,P)
	depart(a)
	advance(a,82)
	check(a.kills==1 and not a.blasts.is_empty() and a.pools.is_empty(),"red art does not make a pool")
	check(a.dots.has(later) and later.p.distance_to(P)<2,"later dot crosses the red center")
	advance(a,65)
	check(a.kills==1 and a.dots.has(later) and later.p.y>P.y+84,"later dot emerges intact")
	a.free()


func test_panic(id: int) -> void:
	var a := fresh()
	a.pickup(id,P)
	var tag := "power %d"%id
	var regular := []
	var special := []
	for j in 7:
		var pos := P+Vector2.from_angle(j*TAU/7)*128
		var kind: int = [1,5,1,5,1,0,2][j]
		a.add_dot(pos,pos.direction_to(P)*36,kind,5)
		var d: Dictionary = a.dots.back()
		if j<2:
			regular.append(d)
		else:
			if j==2: d.formation = true
			if j==3: d.volley = 1
			if j==4: d.source = 1
			special.append(d)
	a.step(STEP)
	for d in regular:
		check(d.p.distance_to(P)>128 and is_equal_approx(d.v.length(),36),"free chaser flees "+tag)
	for d in special:
		check(d.p.distance_to(P)<128 and d.v.dot(P-d.p)>0,"pattern retains direction "+tag)
	# Preserve the slowdown, but don't reverse fleeing dots back into the player.
	a.pickup(13,P)
	a.pickup(20,P)
	var was: float = regular[0].p.distance_to(P)
	a.step(STEP)
	var gain: float = regular[0].p.distance_to(P)-was
	check(absf(gain-36*STEP*.37)<.001,"web and rewind during flight "+tag)
	a.free()

	# Trigger one real guided spawn during the buff. Keep the turret facing
	# away so an unrelated shot cannot obscure a direction assertion.
	a = fresh()
	a.pickup(id,P)
	a.spawn_cd = STEP
	a.step(STEP)
	a.spawn_cd = 60
	check(a.dots.size()==1 and a.dots[0].warm>0,"live newborn "+tag)
	if a.dots.is_empty():
		a.free()
		return
	var new_dot: Dictionary = a.dots.front()
	var start: Vector2 = new_dot.p
	if id==24:
		var swipe := start.direction_to(P)*22
		a.begin_drag(P)
		a.drag_to(P+swipe,swipe)
		a.end_drag()
	advance(a,55)
	check(new_dot.p==start and new_dot.warm>0,"warning stationary "+tag)
	advance(a,8)
	check(a.dots.has(new_dot) and new_dot.warm==0 and new_dot.p.distance_to(P)>start.distance_to(P),
		"first active movement points away "+tag)
	a.free()

	# A near-expiry guided arrival sees both states on consecutive ticks.
	a = fresh()
	a.pickup(id,P)
	var ticks := roundi(a.buffs[id]*60)
	advance(a,ticks-4)
	a.add_dot(P+Vector2.RIGHT*113,Vector2.LEFT*36,1,5)
	var chaser: Dictionary = a.dots.back()
	chaser.notice = a.Tempo.WARNING
	advance(a,2)
	check(chaser.v.x>0 and a.buffs.has(id),"flee until expiration "+tag)
	advance(a,5)
	check(a.dots.has(chaser) and not a.buffs.has(id) and chaser.v.x<0,"pursuit resumes "+tag)
	a.free()


# Same narrow phase as Arena, with only the spatial query replaced by a scan.
class AllPatches extends RefCounted:
	var all: Array
	var has_frost := false

	func prepare(pools: Array) -> void:
		all = pools
		has_frost = pools.any(func(area): return area.kind==9)

	func around(_p: Vector2) -> Array:
		return all


func _samples(pools: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	# Include both sides of grid seams and legal negative/off-page margins.
	for x in [-23.9,-.01,0,31.99,32,32.01,191.99,192,383.99,384,399.9,423.9]:
		for y in [-23.9,-.01,0,31.99,32,32.01,288,607.99,608,619.9,643.9]:
			points.append(Vector2(x,y))
	for area in pools.slice(0,12):
		for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			for delta in [-.01,0,.01,2.9,6.9,11.9]:
				points.append(area.p+dir*(area.r+delta))
	return points


func test_trails() -> void:
	var indexed := fresh()
	var linear := fresh()
	linear.trails = AllPatches.new()
	var layout := [
		[4,Vector2(-19,310),21], [6,Vector2(64,32),32],
		[9,Vector2(192,288),22], [7,Vector2(383,601),61],
		[33,Vector2(323,128),81], [6,Vector2(8,606),19],
		[9,Vector2(399,489),22], [7,Vector2(118,185),21],
		[6,Vector2(222,454),19]]
	var checked := 0
	var reduced := false
	# Reuse the same bins while passing both ways through the cutoff. The
	# changing wiper column must cover every row and leave no stale bins.
	for count in [8,9,32,150,1,0,9]:
		var pools := []
		for j in count:
			var spec: Array = layout[j%layout.size()]
			var pos: Vector2 = spec[1]
			if j==0: pos.x += count*2.5
			if j>=layout.size(): pos = Vector2((j*79)%400,(j*153)%620)
			pools.append({"kind":spec[0],"r":float(spec[2]),"p":pos,"t":1.6})
		var pts := _samples(pools)
		indexed.pools = pools
		linear.pools = pools
		for start in range(0,pts.size(),120):
			for a in [indexed,linear]:
				a.dots.clear()
				for i in range(start,mini(start+120,pts.size())):
					a.add_dot(pts[i],Vector2(19,-22),0,5+(i%7))
					a.dots.back().sample = i
				a._move_dots(STEP)
			check(indexed.trails.indexed==(count>8),"cutoff %d"%count)
			check(indexed.trails.has_frost==linear.trails.has_frost,"frost flag %d"%count)
			check(indexed.dots.size()==linear.dots.size() and indexed.kills==linear.kills,"clear count %d"%count)
			for j in mini(indexed.dots.size(),linear.dots.size()):
				var hit: Dictionary = indexed.dots[j]
				var ref: Dictionary = linear.dots[j]
				check(hit.sample==ref.sample and hit.p.is_equal_approx(ref.p),
					"surviving sample or frost speed differs at %s"%pts[ref.sample])
			checked += mini(start+120,pts.size())-start
			if count>8 and indexed.trails.around(P).size()<count: reduced = true
	check(reduced and checked>1800,"exercise filtered queries and edge probes")
	print("Trail comparison: %d points through both broad phases."%checked)
	indexed.free()
	linear.free()


func run() -> void:
	test_fixed_cloud()
	test_single_red()
	for id in [14,24]: test_panic(id)
	test_trails()
	print("Field rules: %d checks, %d errors."%[checks,errors])
	quit(int(errors>0 or checks<1000))

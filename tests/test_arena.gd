extends SceneTree
## godot --headless --path . --script tests/test_arena.gd
## The long campaign sweep checks progression and safety bounds, not human difficulty.
## It protects the pilot during the sweep. Collision cases below use real damage.

const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const Stages := preload("res://game/stages.gd")
const TICK := 1.0 / 60.0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_failures += 1
		if _failures <= 12:
			push_error(reason)


func _fresh(level := 0, pilot := 0, seed_value := 1184) -> Arena:
	var arena := Arena.new()
	root.add_child(arena)
	arena.setup(level, pilot, {"seed": seed_value}, Profile.new().data)
	return arena


func _empty() -> Arena:
	var arena := _fresh()
	arena.safe = 0.0
	arena.dots.clear()
	arena.items.clear()
	return arena


func _test_pickups() -> void:
	_check(Arena.ITEMS.size() == 61, "item catalog")
	for id in Arena.ITEMS.size():
		var arena := _empty()
		var found := []
		arena.found.connect(func(item: int): found.append(item))
		arena.add_dot(arena.player + Vector2.RIGHT * 52, Vector2.ZERO, 0, 5.5)
		arena._spawn_item(id, arena.player)
		arena.step(TICK)
		_check(arena.message_t<=0, "no pickup caption %d" % id)
		_check(found == [id] and arena.items.is_empty(), "missing or double pickup %d" % id)
		_check(arena.coins == (12 if id == 32 else 1), "pickup reward %d" % id)
		match id:
			0, 1, 2, 5:
				_check(arena.kills == 1, "instant clearing item %d" % id)
			30: _check(arena.paper.charge > 0, "forward crest")
			31, 34: _check(not arena.paper.waves.is_empty(), "travelling waves")
			32: _check(arena.paper.bonus_t > 0, "coin shower")
			4, 7:
				_check(arena.pools.size() == 1, "zone item %d" % id)
			12:
				_check(arena.shield == 1, "shield")
			23:
				_check(arena.kills > 0 or not arena.buffs.is_empty() or not arena.pools.is_empty(), "surprise")
			60:
				_check(arena.jet.charging and not arena.jet.rushing and arena.jet.bursts==0, "dash starts in aim phase")
				_check(is_equal_approx(arena.jet.left(arena),.7) and arena.kills==0, "no dash damage at pickup")
			48:
				_check(arena.picked_id==id and arena.picked_time>0, "train pickup feedback")
				_check(arena.extra.convoy.active and arena.buffs.has(48), "guided train starts following")
			36,37,38,40,42,43,44,47,49,50,51:
				_check(arena.picked_id==id and arena.picked_time>0, "pickup feedback")
			_:
				_check(arena.buffs.has(id), "timed item %d" % id)
		for frame in 15:
			arena.step(TICK)
		arena.free()
	var extended := _empty()
	extended.pickup(21, extended.player)
	extended.pickup(13, extended.player)
	_check(not extended.buffs.has(21), "copy consumed")
	_check(is_equal_approx(extended.buffs[13], 4.0 * 1.35), "copy extends next timed effect")
	extended.pickup(13, extended.player)
	_check(is_equal_approx(extended.buffs[13], 4.0), "no extra copy")
	extended.free()


func _test_collisions() -> void:
	var arena := _empty()
	var events := []
	arena.finished.connect(func(won: bool): events.append(won))
	arena.add_dot(arena.player + Vector2.RIGHT * 15, Vector2.ZERO, 0, 5.0)
	arena.step(TICK)
	arena.step(TICK)
	_check(arena.dots.size() == 1 and not arena.done, "near miss leaves both actors intact")
	arena.dots.clear()
	arena.spawn_cd = 10.0 # Keep the 2.4 s shield test free of unrelated spawns.
	arena.shield = 1
	var center: Vector2 = arena.player
	arena.add_dot(arena.player, Vector2.ZERO, 0, 5.0)
	arena.step(TICK)
	_check(arena.shield == 0 and arena.safe > 0.0 and not arena.done and arena.hits == 1,
		"shield broken")
	_check(arena.pools.size() == 1 and arena.pools[0].kind == 33 and arena.pools[0].p == center,
		"breaking a shield leaves a fixed clearing zone")
	# Check the pilot's own immunity outside the green zone.
	arena.target = center + Vector2(120, 0)
	arena.step(TICK)
	_check(arena.player == arena.target and arena.safe > 0.0, "leave the zone while protected")
	arena.add_dot(arena.player, Vector2.ZERO, 0, 5.0)
	arena.step(TICK)
	_check(not arena.done and arena.dots.is_empty() and arena.hits == 1, "post-hit protection")
	arena.target = center
	for frame in 135: arena.step(TICK)
	_check(arena.player == center and arena.safe <= 0 and not arena.pools.is_empty(),
		"the clearing zone outlasts the pilot's own immunity")
	arena.add_dot(center, Vector2.ZERO, 0, 5.0)
	arena.step(TICK)
	_check(not arena.done and arena.dots.is_empty() and events.is_empty(),
		"a new dot inside the active zone is cleared")
	for frame in 9: arena.step(TICK)
	_check(arena.pools.is_empty() and arena.safe <= 0, "shield zone expires after 2.4s")
	arena.add_dot(arena.player, Vector2.ZERO, 0, 5.0)
	arena.step(TICK)
	var frozen: float = arena.elapsed
	arena.step(TICK)
	_check(arena.done and arena.hits == 2 and events == [false] and arena.elapsed == frozen,
		"one death, then frozen")
	arena.free()

	arena = _empty()
	arena.step(TICK)
	arena.pickup(17, arena.player)
	arena.safe = 0.0
	arena.player += Vector2(130, 0)
	arena._hurt()
	_check(not arena.done and not arena.buffs.has(17) and arena.player == arena.history[0], "rewind")
	arena.free()


func _test_drag() -> void:
	var arena := _empty()
	_check(arena.relative and arena.sensitivity == 1.4, "default 1.4 relative control")
	var start: Vector2 = arena.player
	var finger := Vector2(82, 460)
	arena.begin_drag(finger)
	arena.step(TICK)
	_check(arena.player == start, "pressing away from plane must not teleport")
	for delta in [Vector2(2, 3), Vector2(76, -42), Vector2(-31, 19)]:
		finger += delta
		arena.drag_to(finger, delta)
		for tick in range(1,4):
			arena.step(TICK)
			_check(arena.player.distance_to(start+delta*(1.4*tick/3.0))<.001, "three equal increments without a speed cap")
		start += delta*1.4
	arena.end_drag()
	arena.step(TICK)
	_check(arena.player.is_equal_approx(start), "stop as soon as drag ends")
	arena.relative = false
	arena.begin_drag(Vector2(115, 255))
	arena.step(TICK)
	_check(arena.player == Vector2(115, 255 - arena.offset), "absolute offset")
	arena.end_drag()
	arena.free()


func _test_flick() -> void:
	# A touch can start and end between two simulation ticks.
	var delta := Vector2.UP * 240
	var finger := Vector2(103, 490)
	for scenario in ["clear", "dot", "pickup"]:
		var arena := _empty()
		var start: Vector2 = arena.player
		if scenario == "dot":
			arena.add_dot(start + delta * .5, Vector2.ZERO, 0, 5.0)
		elif scenario == "pickup":
			arena._spawn_item(12, start + delta * .5)
		arena.begin_drag(finger)
		arena.drag_to(finger + delta/1.4, delta/1.4)
		arena.end_drag()
		for tick in 3: arena.step(TICK)
		if scenario == "dot":
			_check(arena.done, "flick through an enemy must hit it")
		else:
			_check(arena.player.is_equal_approx(start + delta), "preserve last movement event on release")
			arena.step(TICK)
			_check(arena.player.is_equal_approx(start + delta), "no coasting on release")
			if scenario == "pickup":
				_check(arena.shield == 1 and arena.items.is_empty(), "flick must collect crossed item")
		arena.free()

	# Several events can arrive during one tick. Keep the turn instead of
	# testing a straight line between the first and last samples.
	var corner := _empty()
	var origin: Vector2 = corner.player
	corner.add_dot(origin + Vector2(60, -60), Vector2.ZERO, 0, 5.0)
	corner._spawn_item(12, origin + Vector2(0, -120))
	corner.sensitivity=1.0
	corner.begin_drag(finger)
	corner.drag_to(finger + Vector2(0, -120), Vector2(0, -120))
	corner.drag_to(finger + Vector2(120, -120), Vector2(120, 0))
	corner.end_drag()
	for tick in 3: corner.step(TICK)
	_check(not corner.done and corner.shield == 1 and corner.dots.size() == 1, "preserve curved path")
	corner.free()

	# A shield beyond the hazard cannot protect a pilot retrospectively.
	for shield_first in [true, false]:
		var ordered := _empty()
		var first: Vector2 = ordered.player + delta * .25
		var second: Vector2 = ordered.player + delta * .75
		ordered.add_dot(second if shield_first else first, Vector2.ZERO, 0, 5.0)
		ordered._spawn_item(12, first if shield_first else second)
		ordered.begin_drag(finger)
		ordered.drag_to(finger + delta, delta)
		ordered.end_drag()
		for tick in 3: ordered.step(TICK)
		_check(ordered.done != shield_first, "collect and collide in traversal order")
		ordered.free()


func _test_endless() -> void:
	var arena := _empty()
	arena.previous_best = 1.2
	arena.view_motion = false
	var paused := 0.
	arena.safe = 500.0
	for frame in 310 * 15:
		paused+=minf(arena.punch,1.0/15)
		arena.step(1.0 / 15)
	_check(absf(arena.elapsed + paused - 310.0) < TICK, "continuous real-time play")
	_check(arena.record and not arena.done and not arena.exit_open, "endless high score")
	_check(arena.dots.size() <= arena.emitter.DENSE_LIMIT and arena.director.visits>=3 and arena.director.victories>0, "bounded persistence")
	arena.free()


func _test_campaign() -> void:
	var profile := Profile.new()
	profile.volatile_mode = true
	var bosses := 0
	var furthest := 0
	var first_seen := {}
	for level in range(1, Stages.ROOMS + 1):
		_check(profile.data.max_level == level, "continue to room %d" % level)
		var pilot := ((level - 1) / 5) % 8
		var arena := _fresh(level, pilot, 101 + level)
		var events := []
		arena.finished.connect(func(won: bool): events.append(won))
		var fighting := level % 5 == 0
		_check(fighting == (arena.boss != null), "boss placement %d" % level)
		if fighting:
			bosses += 1
		else:
			first_seen[arena.stage.chapter] = true
		arena.safe = 180.0
		for frame in 100 * 15:
			if frame % 6 == 0:
				arena.target = Vector2(200 + 140 * sin(frame * .074), 420 + 120 * cos(frame * .053))
			arena.step(1.0 / 15)
			if arena.exit_open or arena.done:
				break
		_check(arena.exit_open and not arena.done, "manual exit %d" % level)
		_check(arena.elapsed>=arena.gate_at and (not fighting or (arena.defeat_at>=0 and arena.gate_at-arena.defeat_at<=4.067)), "gate timer %d" % level)
		if fighting:
			_check(arena.boss == null, "boss defeated before leaving %d" % level)
		else:
			_check(arena.elapsed >= arena.stage.time and arena.wave_number > 0, "timer and waves %d" % level)
		# The station consumes drag samples for aiming and discards queued
		# flight on dismount. Issue a fresh stroke once free to travel. A
		# portal can also interrupt a stroke before it reaches the gate.
		var free_ticks := 0
		var mounted_ticks := 0
		var portal_ticks := 0
		while free_ticks < 120 and mounted_ticks < 540:
			if arena.buffs.has(24):
				mounted_ticks += 1
			else:
				if free_ticks % 3 == 0:
					var delta: Vector2 = (Vector2(arena.gate_x, 9) - arena.target) / arena.sensitivity
					arena.begin_drag(arena.player)
					arena.drag_to(arena.player + delta, delta)
					arena.end_drag()
				free_ticks += 1
			arena.step(TICK)
			if arena.warped: portal_ticks += 1
			if arena.done:
				break
		if mounted_ticks or portal_ticks:
			print("Gate %d: %d mounted, %d redirects, %d flight ticks" % [level, mounted_ticks, portal_ticks, free_ticks])
		_check(arena.done and events == [true], "gate %d" % level)
		profile.reward(arena, true)
		furthest = profile.data.cleared
		arena.free()
	_check(first_seen.size() == 17 and bosses == 51 and furthest == 255, "chapter count")
	_check(profile.data.max_level == 255, "final checkpoint")
	print("Campaign: %d rooms, %d bosses (protected progression sweep)." % [furthest, bosses])


func _run() -> void:
	_test_pickups()
	_test_collisions()
	_test_drag()
	_test_flick()
	_test_endless()
	_test_campaign()
	print("Arena: %d errors" % _failures)
	quit(0 if _failures == 0 else 1)

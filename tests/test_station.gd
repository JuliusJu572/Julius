extends SceneTree
## godot --headless -s tests/test_station.gd
## Isolate pickups from ambient waves. Travel, timers and damage use Arena.step.

const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const STEP := 1.0 / 60.0
const ORIGIN := Vector2(200, 310)
var errors := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(reason)


func fresh() -> Arena:
	var a := Arena.new()
	root.add_child(a)
	a.setup(1, 0, {"seed": 928}, Profile.new().data)
	a.paint.enabled = false
	a.items.clear()
	a.dots.clear()
	a.player = ORIGIN
	a.target = ORIGIN
	a.safe = 0
	a.spawn_cd = 60
	a.item_cd = 60
	a.wave_cd = 60
	return a


func advance(a: Arena, frames: int) -> void:
	for i in frames:
		a.step(STEP)


func drag(a: Arena, dest: Vector2) -> void:
	# Test positions are in arena units. Send the corresponding finger travel
	# and let the full relative stroke settle, even when released immediately.
	var delta: Vector2 = (dest - a.target) / a.sensitivity
	a.begin_drag(a.player)
	a.drag_to(a.player + delta, delta)
	a.end_drag()
	advance(a, 3)


func dot(a: Arena, pos: Vector2) -> void:
	a.add_dot(pos, Vector2.ZERO, 0, 5)


func test_relative_stroke() -> void:
	var a := fresh()
	check(a.relative and is_equal_approx(a.sensitivity, 1.4), "default drag uses 1.4 gain")
	a.begin_drag(ORIGIN)
	a.drag_to(ORIGIN + Vector2(60, -30), Vector2(60, -30))
	a.end_drag()
	for tick in range(1, 4):
		a.step(STEP)
		check(a.player.is_equal_approx(ORIGIN + Vector2(28, -14) * tick), "drag sample %d/3" % tick)
	a.step(STEP)
	check(a.player.is_equal_approx(ORIGIN + Vector2(84, -42)) and a.flight.path.is_empty(),
		"no residual travel after the third tick")
	a.free()


func test_station() -> void:
	var a := fresh()
	a.pickup(24, ORIGIN)
	a.safe = 0 # Exclude the shared pickup grace period from every protection check.
	var post = a.tricks
	check(post.protected(a, ORIGIN), "the station protects its center")
	check(post.protected(a, ORIGIN + Vector2.RIGHT * post.PROTECTED), "the painted edge is inclusive")
	check(not post.protected(a, ORIGIN + Vector2.RIGHT * (post.PROTECTED + 1)), "outside the gold circle is exposed")
	a._hurt()
	dot(a, ORIGIN)
	a.step(STEP)
	check(not a.done and a.hits == 0 and a.kills == 1, "block direct damage and an overlapping dot")
	advance(a, 46)
	check(post.rounds.is_empty() and post.protected(a, ORIGIN), "protected throughout the 0.8s warmup")
	advance(a, 2)
	check(post.rounds.size() == 1, "first sweep starts at 0.8s within one tick")
	if not post.rounds.is_empty():
		var start: Vector2 = post.rounds[0][0]
		var direction: Vector2 = post.rounds[0][1]
		var first_angle: float = post.bearing
		drag(a, ORIGIN + Vector2(100, 0))
		advance(a, 5)
		check(post.post == ORIGIN and post.post == a.player and a.target==ORIGIN, "drag steers the seated pilot")
		check(absf(post.bearing) < .001 and absf(first_angle) > .2 and post.rounds.size() > 1, "right swipe sets the bearing")
		if not post.rounds.is_empty():
			var row = post.rounds[0]
			var delta: Vector2 = row[0] - start
			check(row[1].is_equal_approx(direction), "turning cannot change the old row's direction")
			check(delta.dot(direction) > 50 and absf(delta.cross(direction)) < .01,
				"the earlier row continues along its original line")
			dot(a, row[0] + direction * 8 + direction.orthogonal() * 13)
			a.step(STEP)
			check(a.kills == 2, "a visible outer square clears a dot beyond the shelter")
	dot(a, a.player)
	a.step(STEP)
	check(not a.done and a.hits==0,"a swipe never moves the pilot outside")
	advance(a,24)
	check(absf(post.bearing)<.001,"release holds the last direction")
	a.begin_drag(Vector2(40,60))
	a.drag_to(Vector2(40,80),Vector2(0,20))
	advance(a,12)
	check(absf(post.bearing-PI/2)<.001,"aim relative to a new finger anywhere")
	advance(a,270)
	check(a.player==ORIGIN and not a.buffs.has(24) and a.target==ORIGIN,"no ejection on expiry")
	a.drag_to(Vector2(50,80),Vector2(10,0))
	advance(a,3)
	check(a.player.is_equal_approx(ORIGIN+Vector2(14,0)),"same touch resumes flight after dismount")
	a.free()

	a=fresh()
	a._spawn_item(24,ORIGIN+Vector2(0,-56))
	drag(a,ORIGIN+Vector2(0,-200))
	check(a.player==ORIGIN+Vector2(0,-56) and a.target==a.player and a.flight.path.is_empty(),"mount cancels the rest of a flick")
	a.free()

	a = fresh()
	a.pickup(24, ORIGIN)
	advance(a, 350)
	check(a.tricks.protected(a, ORIGIN), "the station is active shortly before expiry")
	advance(a, 20)
	check(not a.tricks.protected(a, ORIGIN) and not a.buffs.has(24), "expiry removes protection")
	advance(a, 90)
	check(a.tricks.rounds.is_empty(), "all remaining rows leave the page after expiry")
	dot(a, ORIGIN)
	a.step(STEP)
	check(a.done, "the empty station location is dangerous again")
	a.free()


func test_portal() -> void:
	var a := fresh()
	a.pickup(11, ORIGIN)
	a.pickup(27, ORIGIN)
	var other: Vector2 = a.tricks.portals[1]
	advance(a, 40)
	check(a.player == ORIGIN and not a.tricks.armed, "standing on a newly spawned gate cannot warp")
	drag(a, ORIGIN + Vector2(95, 0))
	check(a.tricks.armed, "leaving both gates arms the pair")
	# Cross the first gate in a single flick followed by another queued event.
	var delta: Vector2 = Vector2(-185, 0) / a.sensitivity
	var follow: Vector2 = Vector2(90, 0) / a.sensitivity
	a.begin_drag(a.player)
	a.drag_to(a.player + delta, delta)
	a.drag_to(a.player + delta + follow, follow)
	a.end_drag()
	a.step(STEP)
	check(a.player == other and a.target == other and a.strokes.is_empty() and a.flight.path.is_empty(),
		"warp cancels both queued input and remaining stroke travel")
	check(a.loop == [other] and a.safe > 0, "warp restarts the trace and protects the arrival")
	advance(a, 42)
	check(a.player == other and not a.tricks.armed, "no automatic return after cooldown")
	drag(a, other + Vector2(0, 65))
	drag(a, other)
	check(a.player == ORIGIN and not a.tricks.armed, "leaving and re-entering enables a return trip")
	advance(a, 310)
	drag(a, ORIGIN + Vector2(90, 0))
	drag(a, ORIGIN)
	check(a.player == ORIGIN and not a.buffs.has(27), "expired gates cannot reactivate")
	a.free()


func test_loop() -> void:
	var a := fresh()
	a.pickup(11, ORIGIN)
	dot(a, ORIGIN + Vector2(65, 65))
	dot(a, ORIGIN + Vector2(-65, 65))
	drag(a, ORIGIN + Vector2(130, 0))
	drag(a, ORIGIN)
	check(a.loop_flash.is_empty() and a.kills == 0, "retracing a straight line encloses nothing")
	drag(a, ORIGIN + Vector2(0, 130))
	drag(a, ORIGIN + Vector2(130, 130))
	check(a.kills == 0, "no clearing while the loop stays open")
	drag(a, ORIGIN + Vector2(130, 0))
	drag(a, ORIGIN)
	check(a.kills == 1 and a.dots.size() == 1 and a.dots[0].p.x < ORIGIN.x,
		"closing a loop clears only the enclosed dot")
	check(not a.loop_flash.is_empty() and a.loop_time > 0, "a completed trace flashes the captured polygon")
	a.free()


func test_waves() -> void:
	var a := fresh()
	a.pickup(30, ORIGIN)
	advance(a, 42)
	drag(a, ORIGIN + Vector2(30, 0))
	dot(a, a.player + Vector2(65, 36))
	dot(a, a.player + Vector2(65, 90))
	advance(a, 2)
	check(a.paper.charge > 0 and a.paper.waves.is_empty(), "blue crest waits through tick 47")
	advance(a, 2)
	check(a.paper.waves.size() == 1 and a.paper.waves[0].v.is_equal_approx(Vector2.RIGHT),
		"the charged crest uses the heading at release")
	if not a.paper.waves.is_empty():
		check(a.paper.waves[0].p.x >= a.player.x, "release starts from the current plane, not the pickup")
	a.step(.15)
	check(a.kills == 1 and a.dots.size() == 1, "a long frame clears the swept lane but spares its flank")
	advance(a, 90)
	check(a.paper.waves.is_empty(), "no blue crest after leaving the page")
	a.free()

	a = fresh()
	a.angle=.87
	a.pickup(31, ORIGIN)
	check(a.paper.waves.size() == 3, "three red crests launch immediately")
	for i in 3:
		var direction=Vector2.UP.rotated(i * TAU / 3)
		check(a.paper.waves[i].v.is_equal_approx(direction),"world-space triad independent of heading")
		dot(a, ORIGIN + direction * 106 + direction.orthogonal()*45)
	dot(a, ORIGIN + Vector2.DOWN * 106)
	advance(a, 20)
	check(a.kills == 3 and a.dots.size() == 1, "three separate lanes with gaps at 120 degrees")
	a.free()


func test_vault_and_guard() -> void:
	var a := fresh()
	a._spawn_item(32, ORIGIN, true)
	advance(a, 35)
	check(a.coins == 0 and a.picked_count == 0 and a.items.size() == 1,
		"an overlapping vault cannot be picked up during growth")
	advance(a, 2)
	check(a.coins == 12 and a.picked_count == 1 and a.items.is_empty(),
		"vault is picked up after 0.6s within one tick")
	advance(a, 65)
	check(a.coins == 12 and a.picked_count == 1 and a.paper.bonus_t <= 0, "vault pays exactly twelve once")
	a.pickup(33, ORIGIN)
	advance(a, 30)
	dot(a, ORIGIN + Vector2(70, 0))
	a.step(STEP)
	check(a.buffs.has(33) and a.kills == 0, "a distant dot leaves the proximity guard armed")
	dot(a, ORIGIN + Vector2(24, 0))
	a.step(STEP)
	check(not a.buffs.has(33) and a.kills == 2 and a.safe > 0,
		"one close dot consumes the guard and clears nearby dots")
	advance(a, 65)
	dot(a, ORIGIN+Vector2(44,0))
	a.step(STEP)
	check(a.kills==3 and a.dots.is_empty(),"a late dot enters the lingering green cloud")
	advance(a, 82)
	dot(a, ORIGIN)
	a.step(STEP)
	check(a.done, "the consumed guard does not trigger twice")
	a.free()

	a = fresh()
	a.pickup(33, ORIGIN)
	advance(a, 25)
	dot(a, ORIGIN + Vector2(75, 0))
	drag(a, ORIGIN + Vector2(150, 0))
	check(not a.done and a.kills == 1 and not a.buffs.has(33),
		"guard reacts in the middle of a flick even when both endpoints are clear")
	a.free()


func test_split_and_fans() -> void:
	var a := fresh()
	dot(a, ORIGIN + Vector2(80, 0))
	dot(a, ORIGIN + Vector2(80, -94))
	dot(a, ORIGIN + Vector2(80, 94))
	a.pickup(34, ORIGIN)
	check(a.paper.waves.size() == 1 and a.paper.waves[0].v.is_equal_approx(Vector2.RIGHT),
		"the ink bolt follows the nearest dot")
	advance(a, 9)
	check(a.kills == 1 and a.paper.waves.size() == 2, "contact replaces the original wave with two branches")
	advance(a, 12)
	check(a.kills == 3, "the branches travel to opposite sides of the contact")
	a.free()

	a = fresh()
	a.pickup(34, ORIGIN)
	advance(a, 18)
	check(a.paper.waves.size() == 2, "a missed ink bolt splits on timeout")
	advance(a, 72)
	check(a.paper.waves.is_empty(), "neither branch splits indefinitely")
	a.free()

	a = fresh()
	a.pickup(21, ORIGIN)
	a.pickup(35, ORIGIN)
	check(not a.buffs.has(21) and is_equal_approx(a.buffs[35], 3.2 * 1.35), "copy extends the fan pair once")
	drag(a, ORIGIN + Vector2(-150, 0))
	var fans = a.paper.fans
	check(fans.size() == 2 and a.paper.fan_center == ORIGIN, "the fans stay at their pickup point")
	if fans.size() == 2:
		var first: Vector2 = fans[0] - ORIGIN
		check((fans[1] - ORIGIN).is_equal_approx(-first), "the fan pair is opposed")
		dot(a, ORIGIN + first * .66)
		dot(a, ORIGIN - first * .66)
		dot(a, ORIGIN + Vector2.UP * 176)
		advance(a, 9)
		check(a.kills == 2 and a.dots.size() == 1, "both fans clear dots within reach")
		check(not fans[0].is_equal_approx(ORIGIN + first), "the fan pair rotates")
	advance(a, 306)
	check(not a.buffs.has(35) and a.paper.fans.is_empty(), "both fans vanish at expiry")
	a.free()


func _run() -> void:
	test_relative_stroke()
	test_station()
	test_portal()
	test_loop()
	test_waves()
	test_vault_and_guard()
	test_split_and_fans()
	print("Station, portals, loop and paper skills: %d checks, %d errors." % [checks, errors])
	quit(1 if errors else 0)

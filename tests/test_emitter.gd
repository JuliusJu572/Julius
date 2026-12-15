extends SceneTree
## godot --headless -s tests/test_emitter.gd
## Exercise ordinary Arena contacts and clears, including life after the source.

const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const Emitter := preload("res://game/emitter.gd")
const DT := 1.0 / 60
var errors := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(reason)


func fresh(level := 0, live := false, run_seed := 177) -> Arena:
	var a := Arena.new()
	root.add_child(a)
	a.setup(level, 0, {"seed": run_seed}, Profile.new().data)
	a.dots.clear()
	a.items.clear()
	a.paint.enabled = false
	a.spawn_cd = 200
	if not live:
		a.emitter.live = false
		a.emitter.next_at = Emitter.FIRST
		a.elapsed = 13.98
	a.wave_cd = 200
	a.item_cd = 200
	a.safe = 100
	a.director.next_visit = 200
	return a


func advance(a: Arena, frames: int) -> void:
	for i in frames:
		a.step(DT)


func children_of(a: Arena, owner: int) -> Array:
	return a.dots.filter(func(d): return d.get("volley", 0) == owner)


func test_schedule() -> void:
	var a := fresh()
	a.step(DT)
	check(a.emitter.source.is_empty(), "no source before 14 seconds")
	for index in 4:
		advance(a, 2)
		var e = a.emitter
		check(not e.source.is_empty() and e.pattern == index, "cycle enters shape %d" % index)
		if e.source.is_empty(): break
		check(e.source.p.distance_to(a.player) >= 145, "a new source leaves a safe approach")
		check(e.source.v == Vector2.ZERO, "the special dot holds its ground")
		advance(a, 59)
		check(e.fired == 0 and a.dots.size() == 1, "notice before the first burst")
		advance(a, 16)
		var shots := children_of(a, e.source.source)
		check(shots.size() == [14, 20, 15, 10][index], "complete first motif %d" % index)
		match index:
			Emitter.Shape.RING:
				check(shots.all(func(d): return absf(d.v.length()-168.35) < .01), "uniform radial speed")
			Emitter.Shape.STAR:
				check(shots.filter(func(d): return d.v.length() > 165).size() == 5,
					"five distinct tips expand faster than the inset corners")
				check(shots.filter(func(d): return d.v.length() < 85).size() == 5, "five star valleys")
			Emitter.Shape.SURF:
				check(shots.all(func(d): return d.v.y*e._down > 0), "the wave faces into the playfield")
				check(absf(shots[1].v.y) > absf(shots[5].v.y) and absf(shots[9].v.y) > absf(shots[13].v.y),
					"two successive swells on one front")
			Emitter.Shape.PULSE:
				var speed: float = shots[0].v.length()
				advance(a, 27)
				check(shots[0].v.length() < speed * .6, "the pulse expands in alternating fast and slow phases")
		advance(a, 325)
		check(e.fired == [7, 6, 7, 8][index], "bounded repeated bursts %d" % index)
		check(a.dots.filter(func(d): return d.has("source")).size() == 1, "at most one live source")
		advance(a, 110)
		check(e.source.is_empty() and not a.dots.any(func(d): return d.has("source")),
			"the source times out before nine seconds")
		advance(a, maxi(0, floori((e.next_at - a.elapsed) / DT) - 1))
		check(e.issued == index + 1, "no premature repetition")
		if a.done: break
	check(a.emitter.issued == 4, "all four shapes appeared in sequence")
	a.free()


func test_destroyed_source() -> void:
	var a := fresh()
	advance(a, 110)
	var e = a.emitter
	if e.source.is_empty():
		check(false, "source required for cancellation test")
		a.free()
		return
	var owner: int = e.source.source
	var children := children_of(a, owner)
	var survivor: Dictionary = children[0]
	var before: Vector2 = survivor.p
	# An ordinary area attack catches the source while missing the expanded ring.
	a.burst(e.source.p, 32, a.MINT)
	check(e.source.is_empty() and a.kills == 1, "only the source is destroyed and credited")
	check(children_of(a, owner).size() == children.size(), "emitted dots survive their source")
	advance(a, 6)
	check(a.dots.has(survivor) and survivor.p.distance_to(before) > 8, "a surviving shot keeps moving")
	a.burst(survivor.p, 3, a.SKY)
	check(not a.dots.has(survivor) and a.kills == 2, "one surviving shot can be cleared independently")
	advance(a, 260)
	check(e.fired == 1 and e.source.is_empty(), "no second or third burst after destruction")
	check(children_of(a, owner).all(func(d): return d.age > 4.0), "no new young shots in the old wave")
	a.free()

	a = fresh()
	advance(a, 110)
	var shot: Dictionary = children_of(a, a.emitter.source.source)[0]
	a.burst(a.emitter.source.p, 32, a.MINT)
	a.safe = 0
	a.player = shot.p + shot.v.normalized() * 28
	a.target = a.player
	advance(a, 20)
	check(a.done and a.hits == 1 and a.impact_pos == shot.p, "a shot still kills after its source is gone")
	a.free()

	a = fresh()
	a.emitter.issued = Emitter.Shape.PULSE
	a.emitter._plan(a)
	a.emitter.marker=Vector2(200,132)
	advance(a, 82)
	var pulse: Dictionary = children_of(a, a.emitter.source.source)[0]
	var speed: float = pulse.v.length()
	a.burst(a.emitter.source.p, 6, a.MINT)
	advance(a, 28)
	check(a.emitter.source.is_empty() and a.dots.has(pulse) and pulse.v.length() < speed * .6,
		"surviving pulses retain their own speed cycle")
	a.free()

	a = fresh()
	advance(a, 112)
	var left := a.dots.size() - 1
	a.pickup(0, a.emitter.source.p)
	check(left > 0 and a.dots.size() == left and a.emitter.source.is_empty(),
		"a real blast pickup leaves the portion of the ring beyond its radius in play")
	advance(a, 50)
	check(a.emitter.fired == 1, "a pickup can interrupt the next telegraphed burst")
	a.free()


func test_exclusions() -> void:
	for mode in ["adventure", "practice", "boss", "warning"]:
		var a := fresh(1 if mode == "adventure" else 0)
		match mode:
			"practice": a.practice_item = 24
			"boss":
				a.start_boss(3, 80)
				a.director.eta = 10
			"warning": a.director.next_visit = 16
		advance(a, 30)
		check(a.emitter.source.is_empty() and a.emitter.issued == 0, "no emitter during " + mode)
		a.free()
	var arena := fresh()
	arena.emitter._plan(arena)
	arena.emitter.marker=Vector2(200,132)
	advance(arena, 110)
	var owner: int = arena.emitter.source.source
	arena.director.next_visit = arena.elapsed + 2.4
	arena.step(DT)
	check(arena.emitter.source.is_empty() and children_of(arena, owner).size() == 14,
		"boss warning retires just the source")
	arena.free()


func test_limit() -> void:
	var a := fresh()
	advance(a, 5)
	for i in 154:
		a.add_dot(Vector2(38, 41), Vector2.ZERO, 0, 5)
	var ordinary: Dictionary = a.dots.back()
	advance(a, 75)
	check(a.dots.size() == 155 and not ordinary.has("volley"), "full board never relabels an unrelated dot")
	check(a.dots.filter(func(d): return d.has("source")).size() == 1, "no duplicate source at capacity")
	a.free()


func test_warning() -> void:
	for camp in [false, true]:
		var a := fresh()
		var e = a.emitter
		a.elapsed = e.next_at - 1.84
		advance(a, 2)
		check(not e.marker.is_finite(), "early warning")
		advance(a, 1)
		var location: Vector2 = e.marker
		check(location.is_finite() and e.source.is_empty(), "1.8 s advance warning")
		a.player = location if camp else Vector2(37, 429)
		a.target = a.player
		advance(a, 100)
		check(e.marker == location and a.dots.is_empty(), "warning moved or became lethal")
		advance(a, 10)
		check(not e.marker.is_finite(), "lingering triangle")
		if camp:
			check(e.source.is_empty() and e.next_at > a.elapsed + 1.8, "camped warning was not cancelled")
		else:
			check(e.source.p == location and e.source.v == Vector2.ZERO, "source missed its marker")
			var initial: Color = e.source.col
			advance(a, 12)
			check(e.source.p == location and e.source.col != initial, "fixed source changes fill")
		a.free()


func test_streams() -> void:
	for shape in [Emitter.Shape.SPIRAL, Emitter.Shape.CROSS]:
		var a := fresh()
		a.elapsed = 0
		var e = a.emitter
		e.next_at = DT
		e.issued = shape
		advance(a, 1)
		check(e.pattern == shape and not e.source.is_empty(), "direct trial start")
		var owner: int = e.source.source
		var origin: Vector2 = e.source.p
		var colors := {}
		var radii := {}
		var peak := 0
		var emitted := 0
		var correct := true
		var speed := 10.0 * 60 * 400 / 1242
		for i in 240:
			var previous: int = e.fired
			advance(a, 1)
			peak = maxi(peak, a.dots.size())
			if e.fired == previous: continue
			for shot in children_of(a, owner):
				if shot.age > DT + .001: continue
				emitted += 1
				correct = correct and absf(shot.v.length() - speed) < .01 and shot.col in a.COLORS
				colors[shot.col] = true
				radii[shot.r] = true
			if e.fired == 1:
				var next: PackedVector2Array = e._velocities()
				if shape == Emitter.Shape.CROSS:
					check(next.size() == 8 and absf(rad_to_deg(next[0].angle())-5.4) < .01
						and absf(rad_to_deg(next[1].angle())+3.6) < .01, "counter-rotating arms")
				else:
					check(absf(rad_to_deg(next[0].angle())-21.6) < .01, "spiral pitch at half sampling rate")
		check(correct and colors.size() >= 5, "ordinary palette and calibrated speed")
		check(radii.size() == 2 and radii.has(5.8) and radii.has(7.4), "two dot diameters")
		check(peak <= (140 if shape==Emitter.Shape.SPIRAL else Emitter.DENSE_LIMIT) and e.source.is_empty(), "reserve and timeout")
		check(e.fired == (90 if shape == Emitter.Shape.SPIRAL else 36), "stream timing")
		check(not children_of(a, owner).is_empty(), "expiry swallowed live dots")
		print("Stream %d at %s: %d dots released, peak %d, %d colors." % [shape, origin, emitted, peak, colors.size()])
		a.free()

	var busy := fresh()
	busy.emitter.issued = Emitter.Shape.CROSS
	advance(busy, 2)
	for i in Emitter.DENSE_LIMIT-5: busy.add_dot(Vector2(8, 20), Vector2.ZERO, 0, 5, 10., 0., true)
	advance(busy, 55)
	check(busy.emitter.fired == 1 and busy.dots.size() == Emitter.DENSE_LIMIT-4, "dense board received a partial cross")
	busy.free()


func test_live_schedule() -> void:
	# Isolate one five-second draw at each difficulty boundary. These are
	# opportunity rates with a clear field, not observed spawns in a run.
	var board := fresh(0, true)
	var first_seed := -1
	const SAMPLES := 4096
	for tier in [[20, 4, 22], [100, 3, 20], [150, 2, 18], [200, 2, 16]]:
		board.elapsed = tier[0]
		var hits := 0
		var seen := {}
		var groups := [0,0,0]
		var on_beat := true
		for value in SAMPLES:
			var e := Emitter.new()
			e.schedule_live(value)
			e.clock = tier[0]
			e.step(board, DT)
			on_beat = on_beat and e.clock == board.elapsed + 5.0
			if not is_finite(e.next_at): continue
			if first_seed < 0 and tier[0] == 20: first_seed = value
			hits += 1
			seen[e.pattern] = true
			groups[0 if e.pattern<30 else (1 if e.pattern<40 else 2)] += 1
			on_beat = on_beat and e.next_at == board.elapsed + 2.0 and not e.marker.is_finite()
		var expected: float = (tier[2] - 1.0) / tier[2] / tier[1]
		print("Live %ds: %d/%d draws, %.2f%% expected." % [tier[0], hits, SAMPLES, 100*expected])
		check(absf(float(hits)/SAMPLES - expected) < .025, "tier odds at %d" % tier[0])
		var eligible := 36 if tier[0]<60 else (46 if tier[0]<120 else 50)
		check(seen.size() == eligible and on_beat, "shape coverage and warning lead")
		for id in range(30,50):
			check(seen.has(id)==(tier[0]>=120 or id in [30,38,40,41,44,47] or
				(tier[0]>=60 and id not in [34,35,37,49])), "content eligibility %d"%id)
		for pool in 3:
			check(absf(float(groups[pool])/hits-[.60,.20,.20][pool])<.05,"content pool %d"%pool)
	board.free()
	check(first_seed >= 0, "no live opportunity at 20 seconds")
	if first_seed < 0: return

	# Exercise real arena setup, including the separate item and enemy RNG.
	var locked := Vector2.INF
	var selected := -1
	for mode in ["normal", "replay", "camp", "visitor"]:
		var a := fresh(0, true, first_seed)
		var e = a.emitter
		if mode == "replay":
			for i in 81: a.rng.randi()
		advance(a, 1199)
		check(e.live and e.clock == 20 and e.issued == 0 and not is_finite(e.next_at), "no early opportunity")
		advance(a, 3)
		check(e.clock == 25 and absf(e.next_at - 22) < .02, "first live decision")
		advance(a, 14)
		if mode == "normal":
			locked = e.marker
			selected = e.pattern
		check(locked.is_finite() and e.marker == locked and e.pattern == selected, "stable live marker and shape")
		if not locked.is_finite():
			a.free()
			return
		check(Rect2(48,52,304.01,516.01).has_point(locked), "live warning bounds")
		if mode == "camp":
			a.player = locked
			a.target = locked
		elif mode == "visitor":
			a.director.next_visit = a.elapsed + 2.4
		advance(a, 108)
		if mode in ["normal", "replay"]:
			check(e.issued == 1 and e.source.get("p") == locked and e.fired == 0, "live source at announced site")
		else:
			check(e.issued == 0 and e.source.is_empty() and not e.marker.is_finite(), "live cancellation "+mode)
		if mode == "visitor":
			check(not is_finite(e.next_at), "visitor discards the previous live decision")
			# Cross several five-second slots with the arena reserved, then
			# ensure leaving the encounter cannot replay the skipped draws.
			a.elapsed = 42.3
			a.director.pending = 0
			a.director.breathe = .6
			e.step(a, DT)
			a.director.breathe = 0.0
			var before: int = e.schedule.state
			e.step(a, DT)
			check(e.clock == 45 and e.schedule.state == before and not is_finite(e.next_at),
				"no burst of missed decisions after a visitor")
			a.elapsed = 45.0
			e.step(a, DT)
			check(e.clock == 50 and e.schedule.state != before, "normal draw resumes on the next beat")
		a.free()


func trial(shape: int, phrase := 0) -> Arena:
	var a := Arena.new()
	root.add_child(a)
	a.setup(0, 0, {"seed":177,"practice_pattern":shape,"phrase":phrase}, Profile.new().data)
	a.paint.enabled = false
	a.safe = 300
	# Freeze only these geometric controls. Real placement has its own seed sweep.
	a.emitter._plan(a)
	a.emitter.marker=Vector2(200,132)
	a.emitter._down=1.
	return a


func test_catalog() -> void:
	var names := {}
	var sizes := [14,20,15,10,1,12,36,51,42,36,32,24,20,26,60,51,44,55,54,30,7,14,28,44,25,36,19,42,30,21]
	var counts := [9,8,9,10,90,36,5,6,8,9,9,12,10,9,7,8,8,8,7,10,22,13,9,8,9,8,11,7,8,12]
	for column in [Emitter.TITLES, Emitter.PACE, Emitter.RATINGS, Emitter.CADENCE]:
		check(column.size() == 50, "catalog covers every formation")
	check(Emitter.Shape.size() == 50, "fifty distinct enum values")
	for shape in 50:
		var title: String = Emitter.TITLES[shape]
		check(not title.is_empty() and not names.has(title), "unique shape name %s" % title)
		names[title] = true
		check(Emitter.RATINGS[shape] in [1,2,3] and Emitter.PACE[shape].length() in [2,3,4],
			"catalog rating and pace for %s" % title)
		# The full path and edge-admission assertions live in test_variants.
		if shape>=30: continue
		var a := trial(shape)
		var e = a.emitter
		advance(a, 40)
		check(e.marker == Vector2(200,132) and a.dots.is_empty(), "advance notice for %s" % title)
		advance(a, 110)
		check(e.issued == 1 and e.fired == 0 and e.pattern == shape and a.dots.size() == 1,
			"practice selection and minimum charge for %s" % title)
		var peak := 0
		var beats := 0
		var complete := true
		var point_source := true
		for frame in 474:
			a.step(DT)
			peak = maxi(peak, a.dots.size())
			if e.fired == beats: continue
			beats += 1
			var children := a.dots.filter(func(d): return d.has("volley") and d.age < DT+.0001)
			if beats == 1 or (shape >= Emitter.Shape.GAP and shape != Emitter.Shape.WORDS):
				complete = complete and children.size() == sizes[shape]
			if shape >= Emitter.Shape.GAP:
				for d in children:
					var from: Vector2 = d.p - d.v * DT * a.pressure
					point_source = point_source and from.distance_to(e.source.p) < .001
		check(complete and beats == counts[shape], "whole volleys on schedule for %s" % title)
		check(point_source, "no offset from shared point for %s" % title)
		check(peak <= Emitter.DENSE_LIMIT and e.source.is_empty() and e.issued == 1,
			"bounded population and expiry for %s" % title)
		a.free()


func test_gap_and_words() -> void:
	var gap := trial(Emitter.Shape.GAP)
	var e = gap.emitter
	advance(gap, 122)
	for beat in 3:
		var rays: PackedVector2Array = e._velocities()
		var axis := Vector2.from_angle(e.previous_gap+beat*deg_to_rad(15))
		check(rays.size() == 36 and Array(rays).all(func(v): return absf(v.length()-140)<.01),
			"one regular 36-dot front")
		var clear := true
		for v in rays:
			if absf(axis.angle_to(v)) < deg_to_rad(42.99): clear = false
		check(clear and absf(axis.angle_to(rays[0])-deg_to_rad(43))<.001, "real traversable opening shifts by 15 degrees")
		advance(gap, 63 if beat == 0 else 65)
	check(e.fired == 3 and e.featured & 1, "three rotating gap fronts")
	gap.free()

	var interrupted := trial(Emitter.Shape.WORDS)
	advance(interrupted, 205)
	var first_count := children_of(interrupted,1).size()
	interrupted.burst(interrupted.emitter.source.p, 2, interrupted.MINT)
	check(interrupted.emitter.source.is_empty() and interrupted.dots.size() == first_count,
		"the first line survives a direct source hit")
	advance(interrupted, 75)
	check(interrupted.emitter.fired == 1, "no second word after interruption")
	interrupted.free()

	for phrase in Emitter.Letters.PHRASES.size():
		var a := trial(Emitter.Shape.WORDS, phrase)
		advance(a, 173)
		var words: Array = Emitter.Letters.PHRASES[phrase]
		var owner: int = a.emitter.source.source
		var formation := children_of(a,owner)
		check(a.emitter.last_word == words[1] and formation.size() == Emitter.Letters.pixels(words[1]).size(),
			"bottom line %s" % words[1])
		var palette:={}
		var pixels:=Emitter.Letters.pixels(words[1])
		var consistent:=true
		for i in formation.size():
			var column:=int((pixels[i].x+2*words[1].length()-1)/4)
			consistent=consistent and palette.get_or_add(column,formation[i].col)==formation[i].col
		check(consistent and palette.size()==words[1].length(),"each letter has one ink color")
		advance(a, 53)
		var pair:=children_of(a,owner)
		check(pair.size()>formation.size() and pair.all(func(d):return d.has("unfold")),
			"the second line starts opening before the first finishes")
		advance(a, 33)
		var next := children_of(a,owner).filter(func(d): return d.has("unfold"))
		check(a.emitter.last_word == words[0] and next.size() == Emitter.Letters.pixels(words[0]).size(),
			"top line %s" % words[0])
		check(formation.all(func(d): return d.v == Vector2(0,150) and not d.has("unfold")),
			"first line has finished opening and drifts vertically")
		advance(a, 22)
		a.burst(a.emitter.source.p, 3, a.MINT)
		advance(a, 65)
		var top_y:float=next.map(func(d):return d.p.y).max()
		var bottom_y:float=formation.map(func(d):return d.p.y).min()
		check(top_y+10<bottom_y,"both lines readable top to bottom for %s"%words[0])
		check(next.all(func(d): return a.dots.has(d) and d.v == Vector2(0,150) and not d.has("unfold")),
			"the second line opens after its source is gone")
		a.free()


func test_changing_pace() -> void:
	for shape in range(Emitter.Shape.ROSE, Emitter.Shape.METEOR+1):
		var a := trial(shape)
		var e = a.emitter
		advance(a, 182)
		var owner: int = e.source.source
		var first := children_of(a, owner)
		var shot: Dictionary = first[0]
		if shape == Emitter.Shape.ROSE:
			# Use the outermost point of the downward petal.
			shot = first[7]
		var base: Vector2 = shot.pulse
		check(first.all(func(d): return d.motif == shape and d.volley == owner), "individual clocks for %d"%shape)
		a.destroy(a.dots.find(e.source))
		check(e.source.is_empty() and a.dots.size() == first.size(), "targeting only the source for %d"%shape)
		var trace := []
		var positions := []
		var start: float = shot.age
		for frame in 105:
			a.step(DT)
			trace.append(shot.v.length()/base.length())
			positions.append(shot.p)
		check(a.dots.has(shot) and e.fired == 1, "surviving timed shot with no new volley %d"%shape)
		match shape:
			Emitter.Shape.ROSE:
				check(trace[63] == 0 and trace[75] == 0 and positions[63] == positions[75] and trace[85]>1.6,
					"the rose halts, then bursts outward")
			Emitter.Shape.CLOVER:
				check(trace[0]>1.5 and trace[53]<trace[0] and trace[104]>1.2, "burst, brief brake, then brisk cruise")
			Emitter.Shape.BUTTERFLY:
				check(trace[2]>1.2 and trace[14]<.6 and trace[25]>1.14 and trace[51]<.6,
					"distinct flapping double beat")
			Emitter.Shape.PLUM:
				check(trace[0]<.5 and trace[61]>.9 and trace[104]>1.35, "smooth acceleration")
			Emitter.Shape.LOTUS:
				check(trace[0]>1.2 and trace[41]<.6 and trace[58]>1.4 and trace[69]<.6,
					"alternating long and short expansion")
				check(first[27].lane == 1 and first[0].lane == 0,"two interleaved timers")
			Emitter.Shape.METEOR:
				check(trace[0]<.8 and trace[90]>1.06 and Emitter._pace(shape,1.0,3)>1.46,
					"each shower starts its sprint earlier")
		check(start < .16, "traced from the initial expansion")
		a.free()

	# Stopping affects velocity only. A frozen bead is still dangerous.
	var stopped := trial(Emitter.Shape.ROSE)
	advance(stopped, 182)
	var target: Dictionary = children_of(stopped,1)[7]
	stopped.destroy(stopped.dots.find(stopped.emitter.source))
	advance(stopped, 66)
	stopped.safe = 0
	stopped.player = target.p
	stopped.target = target.p
	stopped.step(DT)
	check(target.v == Vector2.ZERO and stopped.done and stopped.hits == 1, "stationary petals can still kill")
	stopped.free()


func test_source_positions() -> void:
	var a:=fresh(0,true)
	a.player=Vector2(200,310)
	for practice_mode in [true,false]:
		for shape in Emitter.Shape.size():
			var quadrants:={}
			var valid:=true
			for value in 64:
				var e:=Emitter.new()
				e.schedule_live(value)
				e.pattern=shape
				if practice_mode:
					e.live=false
					e.practice=shape
				e._plan(a)
				var p:=e.marker
				valid=valid and Rect2(48,52,304.01,516.01).has_point(p) and p.distance_to(a.player)>=145
				valid=valid and e._down*(310-p.y)>=0
				quadrants[Vector2i(int(p.x>=200),int(p.y>=310))]=true
				if shape>=40 and shape!=46:
					valid=valid and p.y<=94
				elif shape==46: valid=valid and (p.x<=80 or p.x>=320)
			var expected := 2 if shape>=40 and shape!=46 else 4
			check(valid and quadrants.size()==expected,"visible sites across eligible sectors, shape %d"%shape)
	# Both lines must be upright regardless of the launch hemisphere.
	for y in [132.,488.]:
		var letters:=trial(Emitter.Shape.WORDS)
		letters.player=Vector2(24,575)
		letters.target=letters.player
		letters.emitter.marker=Vector2(216,y)
		letters.emitter._down=1.0 if y<310 else -1.
		advance(letters,186)
		var first:=children_of(letters,1)
		advance(letters,117)
		var second:=children_of(letters,1).filter(func(d):return d.age<1.35)
		var top:=first if y>310 else second
		var bottom:=second if y>310 else first
		check(top.size()==47 and bottom.size()==51,"HELLO above WORLD")
		if not top.is_empty() and not bottom.is_empty():
			check(top[0].p.y+65<bottom[0].p.y and top[0].p.y<top[8].p.y,"readable vertical order")
		letters.free()
	a.free()


func _run() -> void:
	test_source_positions()
	test_schedule()
	test_destroyed_source()
	test_exclusions()
	test_limit()
	test_warning()
	test_streams()
	test_live_schedule()
	test_catalog()
	test_gap_and_words()
	test_changing_pace()
	print("Endless emitter: %d checks, %d errors." % [checks, errors])
	quit(1 if errors or checks < 337 else 0)

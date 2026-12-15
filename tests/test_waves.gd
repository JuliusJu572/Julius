extends SceneTree

const Stages := preload("res://game/stages.gd")
const BOUNDS := Rect2(6, 6, 388, 608)
const CENTER := Vector2(200, 310)
var failures := 0
var inspected := 0


func check(ok: bool, reason: String):
	if ok: return
	failures += 1
	if failures < 8: push_error(reason)


func _check_wave(id: int, n: int, target: Vector2, density: float):
	var wave := Stages.wave(id, n, target, density)
	check(wave.size() >= 2 and wave.size() <= 11, "dot count %d motif %d" % [wave.size(), id])
	var origins := PackedVector2Array()
	for spec: Array in wave:
		var point: Vector2 = spec[0]
		var velocity: Vector2 = spec[1]
		check(BOUNDS.has_point(point), "unsafe start %s" % point)
		check(velocity.is_finite() and velocity.length() > 39 and velocity.length() <= 215, "velocity %s" % velocity)
		check(spec[2] in [0, 1, 2, 3, 4, 5], "unknown dot")
		for p: Vector2 in origins:
			check(p.distance_to(point) >= 20.0, "overlapping warning")
		origins.append(point)
	if id % Stages.GROUP in [1, 9, 14]:
		# One contiguous gap, measured at the centerline, before allowing
		# for each dot's diameter and the player's hit radius.
		var lanes := PackedFloat32Array()
		for spec: Array in wave:
			var p: Vector2 = spec[0]
			var v: Vector2 = spec[1]
			if id % Stages.GROUP == 9:
				lanes.append(p.y)
			else:
				lanes.append(p.x + (310 - p.y) * v.x / v.y)
		lanes.sort()
		var best := 0.0
		for j in range(1, lanes.size()):
			best = maxf(best, lanes[j] - lanes[j-1])
		check(best > 90, "small gate %f" % best)
	inspected += 1


func _initialize():
	var signatures := {}
	var stages := 0
	var bosses := 0
	var scheduled := 0
	for level in range(1, Stages.ROOMS + 1):
		var stage := Stages.legacy_info(level)
		check(stage.boss == (level % 5 == 0), "boss placement")
		check(stage.time == mini(60,20+level/2) and stage.period == maxf(2.0,7-.5*(level/20)), "timer")
		if stage.boss:
			bosses += 1
			continue
		stages += 1
		var motifs := {}
		var route := PackedInt32Array()
		var breaths := 0
		var peaks := 0
		for n in range(1, stage.count + 1):
			var id := Stages.pattern_for(stage, n)
			var motif := id % Stages.GROUP
			var weight := (id / Stages.GROUP) % 5
			motifs[motif] = true
			route.append(motif)
			check(motif in [stage.pattern, stage.accent], "unexpected theme")
			if n in [1, stage.count]:
				check(weight == Stages.LIGHT, "missing soft opening or exit")
			if weight == Stages.BREATH: breaths += 1
			if weight == Stages.PEAK: peaks += 1
			_check_wave(id, n, CENTER, stage.difficulty)
			_check_wave(id, n, Vector2(8, 610), stage.difficulty)
			check(Stages.wave(id, n, CENTER, stage.difficulty) == Stages.wave(id, n, CENTER, stage.difficulty), "unstable replay")
			scheduled += 1
		check(motifs.size() == 2, "two motifs")
		check(breaths == 1 and peaks >= 1, "missing rest or peak")
		check(not signatures.has(str(route)), "repeated route %s" % route)
		signatures[str(route)] = true
		# The motif cycle now wraps in late rooms and can end mid-cycle.
		check(Stages.pattern_for(stage,stage.count+1)==Stages.pattern_for(stage,1),"cycle restart")
		var rush: float = stage.time - floorf(stage.time/3)
		check(stage.period+.95 < rush and stage.period-.5 >= 1.5, "first notice and final rush")
	# All motifs must also work on their own in long endless runs.
	for motif in Stages.PATTERNS.size():
		for i in range(1, 31):
			for density in [0.0, 1.65]:
				_check_wave(motif, i, Vector2(120, 40), density)
	check(signatures.size() == 204 and stages == 204 and bosses == 51, "adventure count")
	print("Waves: %d distinct rooms, %d schedules, %d inspections, %d failures" % [stages, scheduled, inspected, failures])
	quit(1 if failures else 0)

extends RefCounted
## Offline benchmark. Observe moving dots, real pickup positions and visible
## dash markers only. All movement goes through the normal relative drag API.
const Arena = preload("res://game/arena.gd")
const Profile = preload("res://game/profile.gd")
const FPS := 60
const STEP := 1.0 / FPS
const REACTION := 10
const SPEED := 327.0
const ACCELERATION := 2750.0
const LOOK := 0.22
const MIN_POINT := Vector2(15, 11)
const MAX_POINT := Vector2(385, 605)
const EXIT := Vector2(200, 10)
const HOME := Vector2(200, 353)

var velocity := Vector2.ZERO
var wish := Vector2.ZERO
var won := false
var directions: Array[Vector2] = [Vector2.ZERO]


func _init() -> void:
	for i in 12:
		directions.append(Vector2.from_angle(TAU * i / 12.0) * SPEED)


func _choose(a: Arena) -> Vector2:
	var start: Vector2 = a.player
	if a.buffs.has(24):
		var aim:Vector2=a.boss.position if a.boss else a.nearest(start)
		return start.direction_to(aim)*SPEED
	var goal := EXIT if a.exit_open else HOME
	var nearest := INF
	if not a.exit_open:
		for item in a.items:
			var distance := start.distance_squared_to(item.p)
			if distance < nearest:
				nearest = distance
				goal = item.p

	var dangers := PackedVector2Array()
	var arriving := PackedVector2Array()
	var margins := PackedFloat32Array()
	if a.safe < LOOK and not a.buffs.has(14):
		for dot in a.dots:
			if dot.warm>LOOK: continue
			var p: Vector2 = dot.p
			if start.distance_squared_to(p) > 180.0 * 180.0:
				continue
			dangers.append(p)
			var motion: Vector2 = dot.v * LOOK * a.pressure
			if a.buffs.has(20): motion *= -1.0
			if a.buffs.has(13): motion *= .45
			arriving.append(p + motion)
			margins.append(a.hit_radius + dot.core)
	var cue := false
	var dash_from := Vector2.ZERO
	var dash_to := Vector2.ZERO
	if a.boss and not a.boss._dashes.is_empty():
		var dash = a.boss._dashes.front()
		var until: float = dash.at - a.boss._round_time
		# Match the dashed line's own timing. Do not query later attack plans.
		if until <= a.boss.NOTICE:
			cue = true
			dash_from = a.boss.position
			dash_to = dash.b

	var best := -INF
	var selected := Vector2.ZERO
	for v in directions:
		var predicted := (start + velocity * .065 + v * (LOOK - .065)).clamp(MIN_POINT, MAX_POINT)
		var score := -.45 * predicted.distance_to(goal)
		score -= .016 * v.distance_to(velocity)
		if not a.exit_open:
			var margin := minf(minf(predicted.x, 400-predicted.x), minf(predicted.y, 620-predicted.y))
			score -= .55 * maxf(0.0, 50.0 - margin)
		if a.boss:
			var limit: float = a.boss.radius + 53
			score -= maxf(0.0, limit - predicted.distance_to(a.boss.position)) * 4
			if cue:
				var d := Geometry2D.get_closest_point_to_segment(predicted, dash_from, dash_to)
				score -= maxf(0.0, limit - d.distance_to(predicted)) * 4.5
		for i in dangers.size():
			var end := predicted.distance_to(arriving[i]) - margins[i]
			var path := predicted - start - (arriving[i] - dangers[i])
			var from := start - dangers[i]
			var part := clampf(-from.dot(path)/maxf(.001,path.length_squared()),.1,1.0)
			var mid := (from + path * part).length() - margins[i]
			score -= maxf(0.0, 34 - end) * 1.7
			score -= maxf(0.0, 14 - mid) * 4.2
			score -= maxf(0.0, 6 - minf(mid, end)) * 9.0
			if score < best: break
		if score > best:
			best = score
			selected = v
	return selected


func _finish(result: bool) -> void:
	won = result


func fly(parent: Node, level: int, seed_value: int, factor: float, endless_seconds := 180, reaction := REACTION) -> Dictionary:
	var game := Arena.new()
	parent.add_child(game)
	game.setup(level, 0, {"seed": seed_value}, Profile.new().data)
	game.paint.enabled = false
	game.pressure = factor if level else 1.0
	game.finished.connect(_finish)
	won = false
	velocity = Vector2.ZERO
	wish = Vector2.ZERO
	var finger := HOME
	game.begin_drag(finger)
	var peak := 0
	var seconds := endless_seconds if not level else 82
	for tick in range(FPS * seconds):
		if tick % maxi(1,reaction) == 0:
			wish = _choose(game)
		velocity = velocity.move_toward(wish, ACCELERATION * STEP)
		var delta: Vector2 = velocity * STEP / game.sensitivity
		if not Rect2(0, 0, 400, 620).has_point(finger + delta):
			game.end_drag()
			finger = HOME
			game.begin_drag(finger)
		finger += delta
		game.drag_to(finger, delta)
		game.step(STEP)
		peak = maxi(peak, game.dots.size())
		if game.done: break
	game.end_drag()
	var result := {
		"seed": seed_value, "won": won, "seconds": snappedf(game.elapsed, .01),
		"picked": game.picked_count, "peak": peak, "kills": game.kills,
		"timeout": not game.done, "hit": game.hits > 0,
	}
	game.free()
	return result

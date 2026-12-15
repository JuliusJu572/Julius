extends RefCounted
## Evaluate a dozen lanes using only the visible state at drop time.
## One random phase per axis keeps later gameplay RNG independent of crowding.

const MIN_RANGE := 150.0
const MAX_RANGE := 340.0
const ITEM_GAP := 59.0
const DOT_GAP := 22.0
const BOSS_GAP := 30.0


static func _inside(p: Vector2) -> Vector2:
	# Keep the ends of the field accessible but trim the four dead corners.
	var y := clampf(p.y, 64, 556)
	var margin := 48.0 + maxf(0, absf(y - 310) - 192)
	return Vector2(clampf(p.x, margin, 400 - margin), y)


static func _separate(p: Vector2, center: Vector2, gap: float) -> Vector2:
	var diff := p - center
	if diff.length_squared() >= gap*gap: return p
	if diff == Vector2.ZERO: diff = Vector2.RIGHT
	return _inside(center + diff.normalized() * (gap + 2))


static func _score(a, p: Vector2) -> float:
	var ray: Vector2 = p - a.player
	var distance := ray.length()
	if distance < MIN_RANGE or distance > MAX_RANGE: return -INF
	for item in a.items:
		if p.distance_squared_to(item.p) < ITEM_GAP*ITEM_GAP: return -INF
	if a.boss and p.distance_to(a.boss.position) < a.boss.radius + BOSS_GAP: return -INF
	# Do not reward a dot on the starting finger or on the icon itself.
	var axis := ray / distance
	var blockers := 0
	for dot in a.dots:
		var gap: float = DOT_GAP + dot.r
		if p.distance_squared_to(dot.p) < gap*gap: return -INF
		var offset: Vector2 = dot.p - a.player
		var along := offset.dot(axis)
		if along > 24 and along < distance - 26 and absf(offset.cross(axis)) < 8 + dot.r:
			blockers += 1
	var cost := absf(distance - 237.0) * .10
	if blockers == 0: cost += 18
	elif blockers > 3: cost += 21 + 5 * (blockers - 4)
	# Prefer a detour around a few dots to one through the whole boss.
	if a.boss:
		var nearest := Geometry2D.get_closest_point_to_segment(a.boss.position, a.player, p)
		if nearest.distance_to(a.boss.position) < a.boss.radius + 12: cost += 26
	return -cost


## Returns Vector2.INF to defer this drop if every candidate is obstructed.
static func choose(a) -> Vector2:
	var phase_x: float = a.rng.randf()
	var phase_y: float = a.rng.randf()
	var best := Vector2.INF
	var score := -INF
	for i in 12:
		# Three columns and four rows, with independent offsets in each cell.
		var u := fposmod(phase_x + .618034*i, 1)
		var v := fposmod(phase_y + .414214*i, 1)
		var p := _inside(Vector2(48 + (i%3 + u) * (304.0/3), 64 + (floori(i/3.0) + v) * 123))
		var lane: Vector2 = p - a.player
		if lane.length_squared() > MAX_RANGE*MAX_RANGE:
			p = _inside(a.player + lane.normalized() * (215 + u * 103))
		if p.distance_squared_to(a.player) < MIN_RANGE*MIN_RANGE: continue
		# Nudge a covered center clear of the obstacle. Never assume this
		# succeeded, since it can meet a different dot on a crowded board.
		for item in a.items: p = _separate(p, item.p, ITEM_GAP)
		if a.boss: p = _separate(p, a.boss.position, a.boss.radius + BOSS_GAP)
		for dot in a.dots:
			var gap: float = DOT_GAP + dot.r
			if p.distance_squared_to(dot.p) < gap*gap:
				p = _separate(p, dot.p, gap)
		var value := _score(a,p)
		if value > score:
			score = value
			best = p
	return best

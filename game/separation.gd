extends RefCounted
## A small positional correction between overlapping pursuit dots only.
## All pairs see the same starting positions. No velocity or RNG changes.
const CELL := 26.0
# The 400 x 620 arena plus its spawn margins and an empty cell on each side.
const WIDTH := 22
const HEIGHT := 30
const NEIGHBORS := [0, -1, 1, -WIDTH, WIDTH, -WIDTH-1, -WIDTH+1, WIDTH-1, WIDTH+1]
const PER_CELL := 5
const RATE := 22.0
const MAX_STEP := .4
var _heads := PackedInt32Array()
var _rows := PackedInt32Array()
var _links := PackedInt32Array()
var _push := PackedVector2Array()
var _active := PackedInt32Array()


func _init() -> void:
	_heads.resize(WIDTH * HEIGHT)
	_rows.resize(HEIGHT)
	_reserve(155)


func _reserve(count: int) -> void:
	_links.resize(count)
	_push.resize(count)
	_active.resize(count)


func apply(dots: Array, dt: float, player := Vector2.INF) -> void:
	var count := dots.size()
	if count < 2 or dt <= 0: return
	if count > _links.size(): _reserve(count)
	_heads.fill(-1)
	_rows.fill(0)
	var active := 0
	var changed := false
	var guard := player.is_finite()
	for i in count:
		var dot: Dictionary = dots[i]
		var kind: int = dot.kind
		if kind != 1 and kind != 5: continue
		if dot.has("formation") or dot.has("volley") or dot.has("source"): continue
		if dot.get("warm", 0.0) > 0 or dot.get("ttl", 1.0) <= dt: continue
		var p: Vector2 = dot.p
		var x := floori(p.x / CELL) + 2
		var y := floori(p.y / CELL) + 2
		if x < 1 or x >= WIDTH-1 or y < 1 or y >= HEIGHT-1: continue
		var cell := x + WIDTH*y
		_links[i] = _heads[cell]
		_heads[cell] = i
		_active[active] = i
		active += 1
		# Most chasers are isolated. A bit per cell avoids nine lookups.
		var rows := _rows[y-1] | _rows[y] | _rows[y+1]
		_rows[y] |= 1 << x
		if (rows & (7 << (x-1))) == 0:
			_push[i] = Vector2.ZERO
			continue
		var push := Vector2.ZERO
		# Start after ourselves. Each unordered pair is visited at most once.
		for offset: int in NEIGHBORS:
			var j := _links[i] if offset == 0 else _heads[cell + offset]
			var left := PER_CELL
			while j >= 0 and left > 0:
				var other: Dictionary = dots[j]
				var delta: Vector2 = p - other.p
				var d2 := delta.length_squared()
				var reach := minf(CELL, (float(dot.r) + float(other.r)) * 1.17 + 1.0)
				if d2 < reach * reach:
					var axis := delta
					if guard:
						# Tangent to the pair's midpoint around the player. Each
						# signed displacement then points sideways or outward.
						var tangent := (p - delta * .5 - player).orthogonal()
						if not tangent.is_zero_approx():
							axis = -tangent if tangent.dot(delta) < 0 else tangent
					if axis.is_zero_approx():
						axis = Vector2.RIGHT if (i + j) % 2 else Vector2.DOWN
					var weight := 1.0 - sqrt(d2) / reach
					if d2 < .000001:
						# Prevent identical middle neighbors in an exact stack
						# from cancelling forever. Apply the same weight to both.
						weight *= .8 + .2 * (((i+1)*(j+3)*719) % 257) / 256.0
					var force := axis.normalized() * weight
					push += force
					_push[j] -= force
					changed = true
				left -= 1
				j = _links[j]
		_push[i] = push
	if not changed: return
	# Use one cap for both ends of all pairs to conserve the cluster center.
	var peak := 1.0
	for k in active:
		peak = maxf(peak, _push[_active[k]].length_squared())
	var gain := minf(MAX_STEP, RATE * dt) / sqrt(peak)
	for k in active:
		var i := _active[k]
		if _push[i] != Vector2.ZERO:
			dots[i].p += _push[i] * gain

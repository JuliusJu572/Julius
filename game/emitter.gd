extends RefCounted
## One fixed, breakable source. Every child is an ordinary arena dot.
enum Shape { RING, STAR, SURF, PULSE, SPIRAL, CROSS }

const FIRST := 14.0
const PERIOD := 22.0
const LIFE := 8.25
const WARNING := 1.8
const TIMES := [
	[1.2, 3.35, 5.5],
	[1.2, 4.2],
	[1.2, 3.15, 5.10],
	[1.2, 2.02, 4.40, 5.22]
]
const LIMIT := 155
const RED := Color("ee4936")
const CHARGE := .88
const SPIRAL_COUNT := 90
# Keep four beads in a row, then leave four beats open for a crossing.
const CROSS_BEATS := [0,1,2,3, 8,9,10,11, 16,17,18,19, 24,25,26,27, 32,33,34,35]

var live := false
var clock := 20.0
var schedule := RandomNumberGenerator.new()

func schedule_live(value: int):
	live=true
	next_at=INF
	schedule.seed=value^0x77b11


func _opportunity(a):
	if a.elapsed<clock: return
	var t := floori(clock)
	clock+=5
	if not source.is_empty() or next_at<INF: return
	var odds := 4 if t<100 else (3 if t<150 else 2)
	if schedule.randi_range(1,odds)!=1: return
	var pool := 22 if t<100 else (20 if t<150 else (18 if t<200 else 16))
	var draw := schedule.randi_range(0,pool-1)
	if draw==13: return
	pattern = [Shape.SPIRAL,Shape.RING,Shape.SURF,Shape.CROSS,Shape.STAR,Shape.PULSE][draw%6]
	next_at=a.elapsed+2.0

var next_at := FIRST
var source: Dictionary = {}
var marker := Vector2.INF
var pattern := Shape.RING
var issued := 0
var fired := 0
var _born := 0.0
var _pulse_until := 0.0
var _down := 1.0


func step(a, dt: float) -> void:
	# Pulse timing belongs to each dot and survives removal of the source.
	if a.elapsed < _pulse_until:
		for d in a.dots:
			if d.has("pulse"):
				d.v = d.pulse * (1.0 + .57 * cos(d.age * TAU / 1.18))
	if a.level != 0 or a.practice_item >= 0 or a.boss or a.director.pending or a.director.breathe > 0:
		if not source.is_empty(): _retire(a)
		marker = Vector2.INF
		if live:
			# A visitor replaces these beats. Don't replay missed rolls on exit.
			clock=maxf(clock,5*(floorf(a.elapsed/5)+1))
			next_at=INF
		else:next_at = maxf(next_at, a.elapsed + 2.5)
		return
	if live: _opportunity(a)
	if source.is_empty():
		if a.elapsed < next_at - WARNING: return
		if not marker.is_finite(): _plan(a)
		if a.elapsed >= next_at:
			if a.dots.size() < LIMIT - 20 and marker.distance_to(a.player) >= 90:
				_spawn(a)
			else:
				# Never teleport the hazard away from a camped warning.
				next_at = INF if live else a.elapsed + 2.5
			marker = Vector2.INF
		return
	var age: float = a.elapsed - _born
	var stream := pattern == Shape.SPIRAL or pattern == Shape.CROSS
	if age >= (CHARGE + 3.0 if stream else LIFE) or source.ttl <= dt or not a.dots.has(source):
		_retire(a)
		return
	var palette_index := issued + (floori(age * 6) if a.view_motion else 0)
	source.col = a.COLORS[palette_index % a.COLORS.size()]
	if age + .00001 >= _next_shot():
		_emit(a)
		fired += 1


func _next_shot() -> float:
	if pattern == Shape.SPIRAL:
		return CHARGE + fired / 30.0 if fired < SPIRAL_COUNT else INF
	if pattern == Shape.CROSS:
		return CHARGE + CROSS_BEATS[fired] / 12.0 if fired < CROSS_BEATS.size() else INF
	return TIMES[pattern][fired] if fired < TIMES[pattern].size() else INF


func _plan(a) -> void:
	if not live: pattern = issued % Shape.size()
	_down = 1.0 if a.player.y >= 310 else -1.0
	var side := 1.0 if a.player.x < 200 else -1.0
	var x := 200.0 + side * (32.0 if pattern == Shape.SURF else 77.0)
	var y := 310.0 - _down * (193.0 if pattern == Shape.SURF else 148.0)
	marker = Vector2(schedule.randf_range(114,275),schedule.randf_range(62,159)) if live else Vector2(x,y)


func _spawn(a) -> void:
	issued += 1
	a.add_dot(marker, Vector2.ZERO, 0, 9.6, LIFE + 1.0)
	source = a.dots.back()
	source.source = issued
	source.col = a.COLORS[issued % a.COLORS.size()]
	fired = 0
	_born = a.elapsed
	next_at = INF if live else _born + PERIOD


func _velocities() -> PackedVector2Array:
	var points := PackedVector2Array()
	match pattern:
		Shape.RING:
			for i in 14:
				points.append(Vector2.from_angle(i * TAU / 14 + fired * .21) * 91)
		Shape.STAR:
			for i in 10:
				var angle := -PI / 2 + i * TAU / 10 + fired * PI / 5
				var p := Vector2.from_angle(angle) * (51 if i%2 else 111)
				var q := Vector2.from_angle(angle + TAU / 10) * (111 if i%2 else 51)
				points.append(p)
				points.append((p + q) * .5)
		Shape.SURF:
			for i in range(-7, 8):
				var height := 94.0 + 17.0 * sin(i * PI / 4 + fired * PI)
				points.append(Vector2(i * 12, height * _down))
		Shape.PULSE:
			for i in 10:
				points.append(Vector2.from_angle(i * TAU / 10 + (fired%2) * PI / 10) * 92)
		Shape.SPIRAL:
			# About 1.35 turns at radius 165. The outer beads separate naturally.
			points.append(Vector2.from_angle(fired * TAU * .06) * 193.24)
		Shape.CROSS:
			var beat: int = CROSS_BEATS[fired]
			# Two counter-rotating crosses coincide every tenth beat.
			for arm in 4:
				var angle := arm * PI / 2
				points.append(Vector2.from_angle(angle + deg_to_rad(beat * 5.4)) * 193.24)
				if beat % 10 != 0:
					points.append(Vector2.from_angle(angle - deg_to_rad(beat * 3.6)) * 193.24)
			# Sample the finer ten-way spray only on the alternate group heads.
			if beat % 16 == 0:
				for i in 10:
					var v := Vector2.from_angle(i * TAU / 10 + deg_to_rad(beat * 3.6)) * 193.24
					var clear := true
					for other in points:
						if v.distance_squared_to(other) < 32 * 32: clear = false
					if clear: points.append(v)
	return points


func _emit(a) -> void:
	var points := _velocities()
	var stream := pattern == Shape.SPIRAL or pattern == Shape.CROSS
	# Drop a whole beat under pressure. Leave room for ordinary spawns.
	if a.dots.size() + points.size() > LIMIT - (15 if stream else 0): return
	if stream and source.p.distance_squared_to(a.player) < 36 * 36: return
	for i in points.size():
		var v := points[i]
		var p: Vector2 = source.p if stream else source.p + v * .19
		if p.distance_squared_to(a.player) < 32 * 32: continue
		# Arena supplies a fresh color from the full palette on each add.
		a.add_dot(p, v, 0, 7.4 if (fired + i) % 4 == 1 else 5.8, 5.2)
		var child: Dictionary = a.dots.back()
		child.volley = source.source
		if pattern == Shape.PULSE:
			child.pulse = v
			_pulse_until = a.elapsed + child.ttl


func cancel(owner: int) -> void:
	if not source.is_empty() and source.source == owner:
		source = {}


func _retire(a) -> void:
	a.dots.erase(source)
	source = {}


func draw(a) -> void:
	if marker.is_finite():
		var phase := fposmod(a.elapsed - next_at + WARNING, .4)
		if not a.view_motion or phase < .2:
			var top := marker + Vector2(0, -18)
			var left := marker + Vector2(-19, 15)
			var right := marker + Vector2(19, 15)
			a.poly([top, right, left], Color.WHITE)
			a.path([top, right, left, top], RED, 3.2)
			a.line(marker + Vector2(0, -6), marker + Vector2(0, 4), RED, 3.5)
			a.disk(marker + Vector2(0, 9), 2, RED)
	if source.is_empty(): return
	var p: Vector2 = source.p
	a.disk(p, 10.4, RED)
	a.disk(p, 8.1, Color.WHITE)
	a.disk(p, 6.5, source.col)

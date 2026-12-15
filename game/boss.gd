extends Node2D

## The arena owns collisions and combat time. Animations use this same clock.
signal orb(pos: Vector2, velocity: Vector2, kind: int)

const Atlas := preload("res://game/boss_data.gd")
const HOT := Color("#ff4937")
const CENTER := Vector2(200, 310)
const NOTICE := 0.84
const GENTLE := 1
const BOUNCE := 2

class Pulse:
	var point: Vector2
	var velocity: Vector2
	var kind: int
	var at: float

class Dash:
	var a: Vector2
	var b: Vector2
	var at: float
	var duration: float

var hp := 1.0
var max_hp := 1.0
var radius := 30.0
var _index := 1
var _turn := 0
var _clock := 0.0
var _round_time := 0.0
var _active_until := -1.0
var _new_round := 0.0
var _blink := 0.0
var _pulses: Array[Pulse] = []
var _dashes: Array[Dash] = []
var _last_target := Vector2(200, 435)
var _history := PackedVector2Array()
var _sample := 0.0
var reduced_motion := false
var _charge := 0.0
var _texture:Texture2D


static func title(index: int) -> String:
	return Atlas.FACES[clampi(index, 1, 51) - 1][0]


static func hint(index: int) -> String:
	return Atlas.FACES[clampi(index, 1, 51) - 1][1]


func setup(index: int, hp_value: float) -> void:
	_index = clampi(index, 1, 51)
	_texture = Atlas.FACES[_index-1][2]
	max_hp = maxf(1.0, hp_value)
	hp = max_hp
	radius = 43.0 if _index == 51 else 34.0 + 2.0 * ((_index - 1) % 3)
	position = Vector2(200, 132)
	_pulses.clear()
	_dashes.clear()
	_history.clear()
	_last_target = Vector2(200, 435)
	_round_time = 0.0
	_new_round = 1.15
	_active_until = -1.0
	_clock = 0.0
	_blink = 0.0
	_charge = 0.0
	_sample = 0.0
	_turn = 0
	queue_redraw()


func hit(amount: float) -> void:
	if amount > 0.0 and hp > 0.0:
		hp = maxf(0.0, hp - amount)
		_blink = 0.12
		queue_redraw()


func step(dt: float, player: Vector2) -> void:
	if hp <= 0.0 or dt <= 0.0:
		return
	_clock += dt
	_round_time += dt
	_blink = maxf(0.0, _blink - dt)
	_sample -= dt
	if _sample <= 0.0:
		_sample += 0.48
		if _history.size() == 5:
			_history.remove_at(0)
		_history.append(player)

	if _round_time >= _new_round:
		_round_time = 0.0
		_active_until = NOTICE
		_turn += 1
		_compose(player)
		_last_target = player
		var rest := lerpf(1.6, 0.96, _index / 51.0)
		_new_round = _active_until + rest * (0.78 if hp < max_hp * 0.5 else 1.0)

	var charging := _round_time < NOTICE and _turn > 0
	_charge = _round_time / NOTICE if charging else 0.0
	if _round_time > _active_until:
		var t := _clock * (1.0 + _index % 4 * 0.15)
		var target := Vector2(200 + 123 * sin(t), 146 + 51 * sin(1.5 * t))
		if _index == 21:
			target.x = clampf(400 - player.x, 55, 345)
		elif _index == 51:
			target = _inside(_history[0].lerp(CENTER, 0.25))
		position = position.move_toward(target, dt * (73.0 + _index))
	while not _dashes.is_empty() and _round_time >= _dashes[0].at:
		var dash := _dashes[0]
		var k := minf(1.0, (_round_time - dash.at) / dash.duration)
		position = dash.a.lerp(dash.b, smoothstep(0.0, 1.0, k))
		if k < 1.0:
			break
		_dashes.pop_front()
	for j in range(_pulses.size() - 1, -1, -1):
		var shot := _pulses[j]
		if _round_time >= shot.at:
			_pulses.remove_at(j)
			# The player can smother a muzzle with a close pass. Never spawn
			# an enemy touching the player, even for history-based patterns.
			if shot.point.distance_squared_to(player) >= 28.0 * 28.0:
				orb.emit(shot.point, shot.velocity, shot.kind)
	queue_redraw()


func _inside(p: Vector2) -> Vector2:
	return p.clamp(Vector2(52, 55), Vector2(348, 565))


func _shot(p: Vector2, angle: float, speed: float, kind := 0, delay := 0.0) -> void:
	var shot := Pulse.new()
	shot.point = p.clamp(Vector2(9, 9), Vector2(391, 611))
	shot.velocity = Vector2.from_angle(angle) * speed
	shot.kind = kind
	shot.at = NOTICE + delay
	_pulses.append(shot)
	_active_until = maxf(_active_until, shot.at)


func _fan(p: Vector2, center: float, n: int, spread: float, speed: float,
		kind := 0, delay := 0.0) -> void:
	for j in n:
		_shot(p, center + (float(j) / (n - 1) - 0.5) * spread, speed, kind, delay)


func _ring(p: Vector2, start: float, n: int, speed: float, kind := 0, delay := 0.0) -> void:
	for j in n:
		_shot(p, start + TAU * j / n, speed, kind, delay)


func _dash(a: Vector2, b: Vector2, delay := 0.0) -> float:
	var dash := Dash.new()
	dash.a = a
	dash.b = _inside(b)
	dash.at = NOTICE + delay
	dash.duration = clampf(a.distance_to(dash.b) / 485.0, 0.35, 1.08)
	_dashes.append(dash)
	_active_until = maxf(_active_until, dash.at + dash.duration)
	return delay + dash.duration


func _wall(bottom: bool, opening: int, speed: float, delay: float) -> void:
	for j in 9:
		if absi(j - opening) > 1:
			_shot(Vector2(24 + j * 44, 607 if bottom else 13),
				-PI / 2 if bottom else PI / 2, speed, 0, delay)


func _compose(player: Vector2) -> void:
	var a := position.angle_to_point(player)
	var p := position + Vector2.from_angle(a) * (radius + 1.0)
	var s := 86.0 + _index * 0.9 + (13.0 if hp < max_hp * 0.5 else 0.0)
	var sign_x := 1.0 if _turn % 2 == 1 else -1.0
	var l := Vector2(55, 120)
	var r := Vector2(345, 120)
	var impact := _inside(player + Vector2.from_angle(a) * 118.0)
	var memory: Vector2 = _history[0]
	var past := _inside(_last_target)
	var mirrored := Vector2(400 - position.x, 620 - position.y)
	var opening := (_turn * 3) % 7 + 1
	match _index:
		1:
			_dash(position, impact)
		2:
			_ring(position, _turn * 0.38, 9, s)
		3:
			# Four short laughs. Tears start at each eye and fall in parabolic arcs.
			for j in 4:
				for side in [-1.0, 1.0]:
					var eye = position + Vector2(side * .66, -.09) * radius
					_shot(eye, PI/2 - side * (1.38 - j*.28), s - 8, 0, j*.16)
		4:
			var dt := _dash(position, impact)
			_dash(impact, position, dt + 0.32)
		5:
			var dt := _dash(position, impact)
			for side in [-1.0, 1.0]:
				_fan(impact, a + side * PI / 2, 3, 0.9, s, 0, dt)
		6:
			_fan(p, p.angle_to_point(player + (player - memory) * 0.75), 5, 0.7, s + 36)
		7:
			for j in 4:
				_ring(position, a + j * 0.25 * sign_x, 3, s, 0, j * 0.15)
		8:
			_ring(position, a, 8, s)
			_ring(position, a + TAU / 16, 8, s, 0, 0.54)
		9:
			_fan(p, a, 5, 1.6, s)
			for side in [-1.0, 1.0]:
				_shot(p, a + 1.23 * side, s + 22, BOUNCE)
		10:
			for source in [l, r]:
				_fan(source, (player - source).angle(), 3, 0.66, s)
		11:
			_ring(l, a, 7, s)
			_ring(r, -a, 7, s, 0, 0.55)
		12:
			_fan(p, a, 5, 1.5, s)
			_fan(_inside(p + Vector2(84 * sign_x, 72)), a, 5, 1.5, s, 0, 0.6)
		13:
			for src in [l, r]:
				_fan(src, (CENTER - src).angle(), 3, 0.78, s, GENTLE)
		14:
			for j in 5:
				_shot(Vector2(11, 92 + j * 90), 0.2, s + 15, 0, j * 0.09)
				_shot(Vector2(389, 520 - j * 90), PI + 0.2, s + 15, 0, j * 0.09)
		15:
			for j in 10:
				var t := 0.35 * _turn + TAU * j / 10
				var src := CENTER + Vector2.from_angle(t) * Vector2(184, 282)
				_shot(src, src.angle_to_point(CENTER), src.distance_to(CENTER) / 1.95)
		16:
			for j in 6:
				for side in [-1.0,1.0]:
					var eye=position+Vector2(side*.42,.03)*radius
					_shot(eye, PI/2-side*(.08+.11*j),s+22,0,j*.13)
		17:
			for j in 3:
				var x := clampf(player.x, 104, 296) + (j - 1) * 87
				for i in 3:
					_shot(Vector2(x, 14), PI / 2, s + 43, 0, i * 0.17)
		18:
			for j in 9:
				_shot(Vector2(24 + 44 * j, 14), PI / 2 + sign_x * 0.33, s, 0, 0.17 * (j % 3))
		19:
			_fan(l, 0.91, 5, 1.47, s)
			_fan(r, PI - 0.91, 5, 1.47, s)
		20:
			_fan(l, l.angle_to_point(player), 4, 1.1, s, 0, 0.54 if sign_x < 0 else 0.0)
			_fan(r, r.angle_to_point(player), 4, 1.1, s, 0, 0.54 if sign_x > 0 else 0.0)
		21:
			_fan(p, a, 4, 1.58, s)
			_fan(mirrored, mirrored.angle_to_point(player), 4, 1.58, s)
		22:
			for j in 10:
				var right := (j + _turn) % 2 == 0
				_shot(Vector2(388 if right else 12, 40 + j * 60), PI if right else 0.0,
					s + 18, 0, 0.47 if right else 0.0)
		23:
			for j in 6:
				_shot(l, l.angle_to_point(player), s, 0, 0.17 * j)
				_shot(r, r.angle_to_point(player), s, 0, 0.17 * j)
		24:
			_wall(false, opening, s, 0.0)
			_wall(true, opening, s, 0.0)
		25:
			_fan(p, a, 7, 3.38, s + 7, BOUNCE)
		26:
			for j in 5:
				_ring(position, TAU / 12 * (_turn * 5 + j), 2, s + 16, 0, j * 0.2)
		27:
			_fan(p, a, 5, 1.35, s * 0.68)
			_fan(p, a, 5, 1.35, s + 31, 0, 0.57)
		28:
			_wall(false, opening, s, 0.0)
			_wall(true, 8 - opening, s, 0.82)
		29:
			var src := l if sign_x > 0 else r
			_fan(src, src.angle_to_point(CENTER), 7, 1.47, s)
			src = 2 * CENTER - src
			_fan(src, src.angle_to_point(CENTER), 7, 1.47, s, 0, 0.62)
		30:
			for j in 10:
				if absi(j - opening) > 1:
					_shot(Vector2(12, 35 + 61 * j), 0.0, s)
					_shot(Vector2(388, 35 + 61 * j), PI, s)
		31:
			_fan(p, a, 3, 1.08, s, GENTLE)
			_fan(p, a, 3, 0.65, s, GENTLE, 0.34 if hp < max_hp * 0.5 else 0.75)
		32:
			for source in [l, r]:
				_ring(source, a, 5, s, BOUNCE)
		33:
			_fan(p, a - 1.0, 5, 0.96, s)
			_fan(p, a + 1.0, 5, 0.96, s)
			_fan(p, a, 3, 0.44, s + 19, 0, 0.6)
		34:
			# Keep the moving opening and give the smaller gaps room at half HP.
			_fan(position, a + 0.92 * sign_x + PI, 12, 4.86, s)
		35:
			_fan(_inside(memory), (player - memory).angle(), 5, 1.47, s)
			_fan(p, a, 4, 1.18, s + 15, 0, 0.45)
		36:
			_ring(mirrored, a, 4, s, GENTLE)
			_fan(p, a, 5, 2.45, s)
		37:
			_fan(l, l.angle_to_point(player), 4, 1.57, s)
			_fan(p, a, 3, 1.34, s, GENTLE, 0.34)
			_fan(r, r.angle_to_point(player), 4, 1.57, s, BOUNCE, 0.68)
		38:
			for j in 13:
				_shot(p, a + sin(0.56 * j) * 0.86, s, 0, j * 0.085)
		39:
			var dt := _dash(position, impact)
			_fan(impact, a + PI, 4, 1.92, s, GENTLE, dt + 0.26)
		40:
			_ring(past, a, 9, s)
			_fan(p, a, 3, 0.9, s, 0, 0.36)
		41:
			for j in 3:
				_ring(_inside(_history[mini(j * 2, _history.size() - 1)]), a + j, 5, s, 0, 0.39 * j)
		42:
			var dt := _dash(position, impact)
			_dash(impact, past, dt + 0.5)
		43:
			_wall(false, opening, s, 0.0)
			_wall(false, opening + int(sign_x), s, 0.57)
		44:
			for source in [l, r, 2 * CENTER - l, 2 * CENTER - r]:
				_shot(source, (CENTER - source).angle(), s * 0.84, GENTLE)
			_ring(CENTER, a, 10, s + 18, 0, 0.77)
		45:
			for j in 5:
				_ring(position, a + sign_x * absf(j - 2) * 0.41, 3, s, 0, 0.17 * j)
		46:
			_ring(l, a, 6, s)
			_ring(r, a, 6, s)
			_fan(p, a, 3, 0.94, s, GENTLE, 0.32)
		47:
			_fan(p, a, 4, 1.71, s, GENTLE)
			_dash(position, impact, 0.62)
		48:
			_fan(p, a, 5, 2.53, s, BOUNCE)
			_fan(p, a, 4, 1.9, s + 6, BOUNCE, 0.55)
		49:
			var dt := _dash(position, impact)
			_ring(position, a, 9, s, 0, dt)
		50:
			for j in 7:
				var t := a + TAU * j / 7.0
				_shot(CENTER + Vector2.from_angle(t) * 176, t + PI, s)
			_ring(CENTER, a + PI / 7, 9, s, 0, 1.0)
		51:
			# A quiet opening, a replay of the player's own flight, then a
			# final set of moving gaps. No higher health required per phase.
			if hp > max_hp * 0.67:
				_ring(_inside(memory), a, 10, s)
				_fan(p, a, 4, 1.36, s, 0, 0.48)
			elif hp > max_hp * 0.33:
				var dt := _dash(position, _inside(memory))
				_dash(_inside(memory), impact, dt + 0.44)
				_ring(past, a, 6, s, 0, dt + 0.22)
			else:
				_wall(_turn % 2 == 1, opening, s, 0.0)
				_ring(past, a, 7, s, 0, 0.48)
				_fan(p, a, 3, 0.91, s, GENTLE, 0.83)


# Draw the prediction in arena space before applying the stamp's local squash.
func _preview() -> void:
	for dash in _dashes:
		var wait := dash.at - _round_time
		if wait < 0.0 or wait > NOTICE:
			continue
		var src := dash.a - position
		var dst := dash.b - position

		draw_dashed_line(src, dst, Color(HOT, 0.85), 2.0, 7.0)

		draw_arc(dst, 12, -PI / 2, TAU * (1.0 - wait / NOTICE) - PI / 2, 24, HOT, 3.5, true)
	if _index in [3,16,2,31]: return
	for shot in _pulses:
		var wait := shot.at - _round_time
		if wait > 0.68:
			continue
		var v := shot.velocity.normalized()
		var src := shot.point - position
		var tip := src + v * (maxf(0.0, radius + 8.0 - src.length()) + 13.0)
		var alert := Color(HOT, 0.92 - wait * 0.8)
		if src.length() > radius + 5.0:
			draw_arc(src, 4.0 + wait * 6, 0.0, TAU, 14, alert, 1.25, true)
		draw_line(tip - v * 9, tip, alert, 1.7, true)
		draw_colored_polygon(PackedVector2Array([tip + v * 3, tip - v * 2 + v.orthogonal() * 3,
			tip - v * 2 - v.orthogonal() * 3]), alert)


# Each family telegraphs the same motion that sends out its dots. Keep the
# texture intact. The hit circle stays fixed during the short anticipation.
func _draw() -> void:
	if hp<=0 or not _texture: return
	_preview()
	var lean=0.0
	var stretch=Vector2.ONE
	var lift=0.0
	var cycle=_round_time-NOTICE
	var breathing=sin(_clock*3.2)
	var wobble=sin(_clock*7.5)
	var active=_turn>0 and cycle>=0 and cycle<.70
	var charge=ease(_charge,1.7)
	var release=exp(-maxf(0,cycle)*8) if active else 0.0
	var impulse=charge-.45*release
	match _index:
		1,5,17,47,48:
			stretch*=1.0+.28*impulse
			lean=.072*sin(_clock*55)*charge
		2,34,46,50:
			var breath=.07*breathing+.23*impulse
			stretch=Vector2(1-.4*breath,1+breath)
			lean=.13*sin(_clock*2.2)
			lift=-breath*radius*.4
		3,16:
			var laugh=absf(sin(cycle*PI/.16)) if active else charge*.5
			stretch=Vector2(1.0+.16*laugh,1.0-.14*laugh)
			lift=-7* laugh
			lean=sin(_clock*18)*.1 if active else wobble*.045
		4,10,11,28,33,41:
			lift=-absf(wobble)*6.0+5*impulse
			stretch=Vector2(1+.15*impulse,1-.2*impulse)
		7,15,26,38,44:
			lean=_clock*(.8 if _index!=26 else 0.0)+TAU*clampf(_round_time/1.9,0,1)
			stretch*=1.0-.15*impulse
		9,19,20,21,29,35,42:
			lean=PI*.12*breathing+.5*impulse
			stretch=Vector2(1-.12*charge,1+.1*charge)
		31,32,49:
			var beat=exp(-pow((cycle-.04)*11,2))+exp(-pow((cycle-(.34 if hp<max_hp*.5 else .75))*11,2))
			stretch*=1+beat*.21
		18,25,27,43,45:
			lean=.045*sin(_clock*37)*(.3+charge)
			stretch*=1.0+.09*impulse
		36,40,51:
			stretch*=1.0+.06*breathing-.16*impulse
			lift=4*breathing
		_:
			lean=.08*breathing
			stretch=Vector2(1+.13*impulse,1-.1*impulse)
	if reduced_motion:
		lean=0
		lift=0
		stretch=Vector2.ONE
	var edge=radius*2.39
	draw_set_transform(Vector2(0,lift),lean,stretch)
	draw_texture_rect(_texture,Rect2(Vector2.ONE*(-edge*.5),Vector2.ONE*edge),false,Color(1,1,1,1.0-_blink*2.25))
	draw_set_transform(Vector2.ZERO)

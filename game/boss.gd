extends Node2D

## The arena owns collisions and combat time. Animations use this same clock.
signal orb(pos: Vector2, velocity: Vector2, kind: int)
signal countered(event: Dictionary)

const Duel := preload("res://game/duel.gd")
var duel
var id: int:
	get: return _index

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
	var role := ""
	var curve := {}
	var secondary := false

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
var _beat := 0.0
var _phase := 0
var _hand := 1.0
var _face_angle := PI / 2
var _focus := Vector2.ZERO


static func title(index: int) -> String:
	return Atlas.FACES[clampi(index, 1, 51) - 1][0]


static func hint(index: int) -> String:
	return Atlas.FACES[clampi(index, 1, 51) - 1][1]


func setup(index: int, hp_value: float) -> void:
	duel = null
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
	_beat = 0.0
	_phase = 0
	_hand = 1.0
	_face_angle = PI / 2
	_focus = CENTER
	_sample = 0.0
	_turn = 0
	queue_redraw()


func enable_adventure(arena) -> void:
	if arena.level>0 and duel==null:
		duel = Duel.new(self,arena)


static func move_curve(dot: Dictionary, travel: float) -> bool:
	return Duel.move_curve(dot,travel)


func auto_hit(amount: float) -> void:
	hit(amount)
	if duel and hp>0: duel.boost()


func hit(amount: float) -> void:
	if amount > 0.0 and hp > 0.0:
		hp = maxf(0.0, hp - amount)
		_blink = 0.12
		if duel and hp<=0: duel.finish()
		queue_redraw()


func step(dt: float, player: Vector2) -> void:
	if hp <= 0.0 or dt <= 0.0:
		return
	if duel:
		duel.advance(dt,player)
		return
	_clock += dt
	_round_time += dt
	_blink = maxf(0.0, _blink - dt)
	_beat = maxf(0.0, _beat - dt * 6.0)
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
		# Take a snapshot. Damage during a warning cannot replace the attack.
		_phase = (0 if hp > max_hp * .67 else (1 if hp > max_hp * .33 else 2)) if _index == 51 else int(hp < max_hp * .5)
		_hand = 1.0 if _turn % 2 == 1 else -1.0
		_face_angle = position.angle_to_point(player)
		_focus = player
		_compose(player)
		_last_target = player
		var rest := lerpf(1.6, 0.96, _index / 51.0)
		_new_round = _active_until + rest * (0.78 if hp < max_hp * 0.5 else 1.0)

	var charging := _round_time < NOTICE and _turn > 0
	_charge = _round_time / NOTICE if charging else 0.0
	if _round_time > _active_until and _dashes.is_empty():
		position = position.move_toward(_patrol(player), dt * (73.0 + _index))
	while not _dashes.is_empty() and _round_time >= _dashes[0].at:
		var dash := _dashes[0]
		var k := minf(1.0, (_round_time - dash.at) / dash.duration)
		position = dash.a.lerp(dash.b, smoothstep(0.0, 1.0, k))
		if k < 1.0:
			break
		_beat = 1.0
		_dashes.pop_front()
	for j in range(_pulses.size() - 1, -1, -1):
		var shot := _pulses[j]
		if _round_time >= shot.at:
			_pulses.remove_at(j)
			_beat = 1.0
			# The player can smother a muzzle with a close pass. Never spawn
			# an enemy touching the player, even for history-based patterns.
			if shot.point.distance_squared_to(player) >= 28.0 * 28.0:
				orb.emit(shot.point, shot.velocity, shot.kind)
	queue_redraw()


# Resting movement has a strict speed limit. Freeze it during all telegraphs.
func _patrol(player: Vector2) -> Vector2:
	var t := _clock * (1.0 + _index % 4 * .15)
	match _index:
		2, 16, 40, 46, 50:
			return Vector2(200 + 96 * sin(.69*t), 129 + 31 * cos(1.38*t))
		4, 10, 11, 12, 33, 41:
			return Vector2(200 + 129*sin(t), 191 - 87*absf(cos(2*t)))
		7, 8, 15, 26, 34, 38, 44, 45:
			return Vector2(200, 170) + Vector2.from_angle(t) * Vector2(98, 83)
		6, 17, 35:
			return Vector2(clampf(player.x, 74, 326), 110 + 38 * sin(t))
		14, 18, 22, 23, 24, 28, 30, 43:
			return Vector2(200 + 134*asin(sin(t)) / (PI/2), 98 + 44 * (_turn % 3))
		21:
			return Vector2(clampf(400 - player.x, 55, 345), 123 + 55 * sin(t))
		36, 42, 51:
			return _inside(_history[0].lerp(CENTER, .43 if _index != 51 else .25))
	return Vector2(200 + 123 * sin(t), 146 + 51 * sin(1.5 * t))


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
	var sign_x := _hand
	var quick := _phase > 0
	var lag := .78 if quick else 1.0
	var l := Vector2(55, 120)
	var r := Vector2(345, 120)
	var impact := _inside(player + Vector2.from_angle(a) * 118.0)
	var memory: Vector2 = _history[0]
	var past := _inside(_last_target)
	var mirrored := Vector2(400 - position.x, 620 - position.y)
	var opening := (_turn * 3) % 7 + 1
	match _index:
		1:
			# At half health the long charge carries it farther past the pilot.
			_dash(position, _inside(player + Vector2.from_angle(a)*(160 if quick else 96)))
		2:
			# Long and short breaths alternate. The rear of the bubble opens last.
			for j in 9:
				var angle := a + PI/9*sign_x + TAU*j/9
				_shot(position, angle, s*(.85 if j%2 else 1.0), 0, .28*lag if j%2 else 0.0)
		3:
			# Four short laughs. Tears start at each eye and fall in parabolic arcs.
			for j in 4:
				for side in [-1.0, 1.0]:
					var eye = position + Vector2(side * .66, -.09) * radius
					var spread := (1.38 - j*.28) if sign_x > 0 else (.54 + j*.28)
					_shot(eye, PI/2 - side * spread, s - 8, 0, j*.16*lag)
		4:
			var dt := _dash(position, impact)
			_dash(impact, position, dt + (.31 if quick else .5))
		5:
			var dt := _dash(position, impact)
			for side in [-1.0, 1.0]:
				_fan(impact, a + side * PI / 2, 3, 0.9, s, 0, dt + (.22*lag if side != sign_x else 0.0))
		6:
			_focus = _inside(player + (player - memory).limit_length(128) * (.95 if quick else .68))
			_fan(p, p.angle_to_point(_focus), 5, .7, s + 36)
		7:
			for j in 4:
				_ring(position, a + j * .29 * sign_x, 3, s, 0, [0.0,.22,.38,.49][j] * lag)
		8:
			_ring(position, a, 8, .82*s)
			_ring(position, a + TAU / 16, 8, s+9, 0, .64*lag)
		9:
			_fan(p, a, 5, 1.6, s, 0, .25*lag)
			for side in [-1.0, 1.0]:
				_shot(p, a + 1.23 * side, s + 22, BOUNCE)
		10:
			for side in [-1.0, 1.0]:
				var source := Vector2(200 + side * (117 if quick else 145), 120 + side*sign_x*47)
				_fan(source, (player - source).angle(), 3, 0.66, s)
		11:
			_ring(l if sign_x>0 else r, a, 7, s, 0)
			_ring(r if sign_x>0 else l, -a, 7, s+8, 0, .64*lag)
		12:
			_fan(p, a, 5, 1.5, s)
			_focus = _inside(Vector2(400-p.x, p.y+86))
			_fan(_focus, a, 5, 1.5, s, 0, .6*lag)
		13:
			for j in 3:
				for side in [-1.0,1.0]:
					var src := Vector2(200+side*174,310 + (j-1)*102)
					_shot(src, src.angle_to_point(CENTER), s, GENTLE, absf(j-1)*.34*lag)
		14:
			for j in 5:
				_shot(Vector2(11, 92 + j * 90), .2*sign_x, s + 15, 0, j * .11*lag)
				_shot(Vector2(389, 520 - j * 90), PI + .2*sign_x, s + 15, 0, j * .11*lag)
		15:
			for j in 10:
				var t := 0.35 * _turn + TAU * j / 10
				var src := CENTER + Vector2.from_angle(t) * Vector2(184, 282)
				_shot(src, src.angle_to_point(CENTER), src.distance_to(CENTER) / (1.72 if quick else 2.06))
		16:
			for j in 6:
				for side in [-1.0,1.0]:
					var eye=position+Vector2(side*.42,.03)*radius
					_shot(eye, PI/2-side*(.07+.11*j),s+22,0,(j*.13+(.22 if side==sign_x else 0.0))*lag)
		17:
			for j in 3:
				var x := clampf(player.x, 104, 296) + (j - 1) * 87
				for i in 3:
					_shot(Vector2(x, 14), PI / 2, s + 43, 0, (i * .17 + (.25 if j!=1 else 0.0))*lag)
		18:
			for j in 9:
				_shot(Vector2(24 + 44 * j, 14), PI / 2 + sign_x * .33, s*(.72+.12*(j%3)), 0, .22 * (j % 3))
		19:
			for j in 5:
				var angle := .91 + (j-2)*.36*sign_x
				_shot(l, angle, s, 0, j*.1*lag)
				_shot(r, PI-angle, s, 0, j*.1*lag)
		20:
			_fan(l, l.angle_to_point(player), 4, 1.1, s, 0, .61*lag if sign_x < 0 else 0.0)
			_fan(r, r.angle_to_point(player), 4, 1.1, s, 0, .61*lag if sign_x > 0 else 0.0)
		21:
			_fan(p, a, 4, 1.58, s)
			_focus = mirrored
			_fan(mirrored, mirrored.angle_to_point(player), 4, 1.58, s, 0, .32*lag)
		22:
			for j in 10:
				var right := (j + _turn) % 2 == 0
				_shot(Vector2(388 if right else 12, 40 + j * 60), PI if right else 0.0,
					s + (18 if right else 0), 0, .53*lag if right else 0.0)
		23:
			for j in 6:
				var carriage := .15*j + (.4*lag if j>=3 else 0.0)
				_shot(l, l.angle_to_point(player), s, 0, carriage)
				_shot(r, r.angle_to_point(player), s, 0, carriage)
		24:
			_wall(false, opening, s+12*sign_x, 0.0)
			_wall(true, opening, s-12*sign_x, 0.0)
		25:
			for j in 7:
				_shot(p, a+(j-3)*.56, s+7, BOUNCE, absf(3-j)*.11*lag)
		26:
			for j in 5:
				_ring(position, TAU / 12 * (_turn * 5 + j), 2, s + 16, 0, j * .21*lag)
		27:
			_fan(p, a, 5, 1.35, s * 0.68)
			_fan(p, a, 5, 1.35, s + 31, 0, .74*lag)
		28:
			_wall(false, opening, s, 0.0)
			_wall(true, 8 - opening if opening != 4 else 6, s, .87*lag)
		29:
			var src := l if sign_x > 0 else r
			_fan(src, src.angle_to_point(CENTER), 7, 1.47, s)
			src = 2 * CENTER - src
			_fan(src, src.angle_to_point(CENTER), 7, 1.47, s+11, 0, .7*lag)
		30:
			for j in 10:
				if absi(j - opening) > 1:
					var fold := absf(j - opening)*.066*lag
					_shot(Vector2(12, 35 + 61 * j), 0.0, s, 0, fold)
					_shot(Vector2(388, 35 + 61 * j), PI, s, 0, fold)
		31:
			for side in [-1.0,1.0]:
				var eye := position + Vector2(side*.41,-.14)*radius
				var second: bool = side == sign_x
				_fan(eye, eye.angle_to_point(player), 3, .65 if second else 1.08, s,
					GENTLE, (.34 if quick else .75) if second else 0.0)
		32:
			for j in 5:
				var spoke := a + j * TAU * 2 / 5.0
				_shot(l, spoke, s, BOUNCE, j*.11*lag)
				_shot(r, PI - spoke, s, BOUNCE, j*.11*lag)
		33:
			for j in 5:
				for side in [-1,1]:
					_shot(p, a + side*(.52 + j*.24), s, 0, j*.075)
			_fan(p, a, 3, 0.44, s + 19, 0, .71*lag)
		34:
			_focus = position + Vector2.from_angle(a + .92*sign_x) * 80
			_fan(position, a + .92 * sign_x + PI, 12, 4.6 if quick else 4.98, s)
		35:
			_focus = _inside(memory)
			_fan(_focus, (player - memory).angle(), 5, 1.47, s)
			_fan(p, a, 4, 1.18, s + 15, 0, .53*lag)
		36:
			_focus = mirrored
			_ring(mirrored, a, 4, .79*s, GENTLE)
			_fan(p, a, 5, 2.45, s, 0, .42*lag)
		37:
			var first := l if sign_x>0 else r
			var third := r if sign_x>0 else l
			_fan(first, first.angle_to_point(player), 4, 1.57, s)
			_fan(p, a, 3, 1.34, s, GENTLE, .38*lag)
			_fan(third, third.angle_to_point(player), 4, 1.57, s, BOUNCE, .76*lag)
		38:
			for j in 13:
				_shot(p, a + sin(.56*j)*.86*sign_x, s, 0, j*.095*lag)
		39:
			var dt := _dash(position, impact)
			_fan(impact, a + PI, 4, 1.92, s, GENTLE, dt + .34*lag)
		40:
			_focus = past
			_ring(past, a, 9, s)
			_fan(p, a, 3, 0.9, s+9, 0, .48*lag)
		41:
			for j in 3:
				var key := roundi((_history.size()-1) * .5 * (2-j if quick else j))
				_ring(_inside(_history[key]), a + j, 5, s, 0, .43 * j * lag)
		42:
			var dt := _dash(position, impact)
			_dash(impact, past, dt + .62*lag)
		43:
			_wall(false, opening, s, 0.0)
			var next_gap := opening + int(sign_x)*(2 if quick else 1)
			if next_gap < 1 or next_gap > 7: next_gap = 2*opening - next_gap
			_wall(false, next_gap, s+9, .72*lag)
		44:
			for source in [l, r, 2 * CENTER - l, 2 * CENTER - r]:
				_shot(source, (CENTER - source).angle(), s * 0.84, GENTLE)
			_ring(CENTER, a, 10, s + 18, 0, .94*lag)
		45:
			for j in 5:
				_ring(position, a + sign_x * absf(j - 2) * .41, 3, s, 0, [.0,.15,.3,.67,.82][j]*lag)
		46:
			_ring(l, a, 6, .77*s)
			_ring(r, PI-a, 6, .77*s)
			_fan(p, a, 3, .94, s, GENTLE, .57*lag)
		47:
			_fan(p, a, 4, 1.71, s, GENTLE)
			_dash(position, impact, .8*lag)
		48:
			for j in 5:
				_shot(p, a+(j-2)*.63, s+12 if j%2==0 else s-12, BOUNCE)
			_fan(p, a, 4, 1.9, s + 6, BOUNCE, .68*lag)
		49:
			var dt := _dash(position, impact)
			_focus = position
			_ring(position, a, 9, s, 0, dt+.19*lag)
		50:
			for j in 7:
				var t := a + TAU * j / 7.0
				_shot(CENTER + Vector2.from_angle(t) * 176, t + PI, s)
			_ring(CENTER, a + PI / 7, 9, s, 0, 176.0/s)
		51:
			# A quiet opening, a replay of the player's own flight, then a
			# final set of moving gaps. No higher health required per phase.
			_focus = _inside(memory)
			if _phase == 0:
				_ring(_inside(memory), a, 10, s)
				_fan(p, a, 4, 1.36, s, 0, 0.48)
			elif _phase == 1:
				var dt := _dash(position, _inside(memory))
				_dash(_inside(memory), impact, dt + .53)
				_ring(past, a, 6, s, 0, dt + 0.22)
			else:
				_focus = past
				_wall(_turn % 2 == 1, opening, s, 0.0)
				_ring(past, a, 7, s, 0, 0.48)
				_fan(p, a, 3, 0.91, s, GENTLE, 0.83)


# Warnings use the same world positions as the emitters. A pale stamp is an
# echo, never another hitbox. The hollow marks remain in reduced motion.
func _preview() -> void:
	var notice: float = duel.notice if duel else NOTICE
	for dash in _dashes:
		var wait := dash.at - _round_time
		if wait > notice: continue
		var src := (position if wait < 0.0 else dash.a) - position
		var dst := dash.b - position
		var direction := src.direction_to(dst)
		if src.distance_to(dst) < 2: continue
		var progress := 1.0 if reduced_motion else clampf(1.0-wait/notice, 0, 1)
		draw_dashed_line(src, dst, Color(HOT, .7), 2.4, 7.0)
		var head := src.lerp(dst, .72 if reduced_motion else .26 + .54 * progress)
		_chevron(head, direction, HOT, 5.5)
		draw_arc(dst, radius*.85, 0, TAU, 40, Color(HOT,.23), 1.5, true)
		if progress > 0:
			draw_arc(dst, radius*.85, -PI/2, TAU*progress-PI/2, 40, HOT, 2.0, true)
	if _pulses.is_empty(): return
	var earliest := {}
	var tint := HOT
	match _index:
		2, 3, 16, 18, 25, 27: tint = Color("1681ce")
		31: tint = Color("f04b80")
	if _index in [12,21,36,40,49,51] and _focus.distance_to(position) > radius+26:
		var q := _focus - position
		var size := radius * 1.19
		draw_texture_rect(_texture, Rect2(q-Vector2.ONE*size*.5,Vector2.ONE*size), false, Color(1,1,1,.28))
	if _index in [6,35]:
		var q := _focus - position
		for j in 4:
			draw_arc(q, 12, j*PI*.5-.47, j*PI*.5+.47, 8, HOT, 2.0, true)
	# Repeated spawns at one muzzle show the next volley only. This keeps
	# stacked trains and rotating spirals readable without a forest of arrows.
	for shot in _pulses:
		var when := shot.at - _round_time
		if when > (notice if duel else .70): continue
		if not earliest.has(shot.point) or when < earliest[shot.point]:
			earliest[shot.point] = when
	for source: Vector2 in earliest:
		var q := source-position
		if q.length() <= radius + 6.0: continue
		var wait: float = earliest[source]
		var r := 5.0 if reduced_motion else 4.5 + 6.0*wait
		draw_arc(q,r,0,TAU,18,Color(tint,.84-wait*.54),1.6,true)
	for shot in _pulses:
		if not earliest.has(shot.point): continue
		var wait := shot.at - _round_time
		if wait > earliest[shot.point] + .005: continue
		var origin := shot.point-position
		var velocity := shot.velocity
		if _index == 3: velocity.y -= 64
		var v := velocity.normalized()
		var length := 16.0
		if origin.length() < radius+6.0:
			# Solve for the actual exit point of oblique rays (tears, hearts).
			var along := origin.dot(v)
			var edge := radius+8.0
			length = sqrt(maxf(0,edge*edge-origin.length_squared()+along*along))-along+12
		var tip := origin+v*length
		var c := Color(tint,.95-wait*.64)
		if _index in [3,16]:
			# A short, tapered droplet shows which eye sheds the next tear.
			draw_line(tip-v*9.0,tip,c,2.5,true)
			draw_circle(tip,3.2,c,true,-1,true)
		else:
			_chevron(tip, v, c, 3.3)
			if shot.kind == BOUNCE: _chevron(tip-v*5, v, c, 2.6)


func _chevron(tip: Vector2, v: Vector2, color: Color, width: float) -> void:
	var rear := tip-v*width*1.38
	var side := v.orthogonal()*width
	draw_polyline(PackedVector2Array([rear-side,tip,rear+side]),color,2.1,true)


# x = roll, y/z = squash, w = lift. Recoil is clocked by actual attacks,
# including the second volley and each landing. Drawing never advances time.
func _pose() -> Vector4:
	if reduced_motion or _clock <= 0: return Vector4(0,1,1,0)
	var b := _beat*_beat
	var c := _charge*_charge
	var t := maxf(0, _round_time-NOTICE)
	var sway := sin(_clock*3.2)
	var kick := c-.58*b
	var side := _hand
	var lean := cos(_face_angle)
	var hop := absf(sin(_clock*4.5))
	var active := 1.0 if _turn and _round_time <= _active_until else 0.0
	match _index:
		1: return Vector4(.055*sin(44*_clock)*c, 1+.13*c, 1-.13*kick, 4*kick)
		2: return Vector4(.18*sway,1+.10*kick,1+.17*kick,-5*kick)
		3: return Vector4(.09*sin(19*_clock)*active,1+.17*b,1-.15*b,-5*b)
		4: return Vector4(.17*lean*c,1+.16*c-.1*b,1-.19*c+.14*b,6*c-5*hop)
		5: return Vector4(.10*sway-.12*b,1+.16*b,1+.25*b- .09*c,-6*b)
		6: return Vector4(.16*lean-.08*side*kick,1-.05*c,1+.06*b,4*c-2*b)
		7: return Vector4(side*TAU*smoothstep(0,.84,_round_time)*float(_turn>0),1-.09*kick,1-.09*kick,0)
		8: return Vector4(_clock*.38,1+.17*b,1+.17*b,0)
		9: return Vector4(.18*sway+.25*side*kick,1-.08*c,1+.14*c,0)
		10: return Vector4(.17*side*kick,1+.10*c,1-.18*c+.16*b,6*c-4*b)
		11: return Vector4(.28*side*(c-b),1+.14*b,1-.14*b,-6*b)
		12: return Vector4(.10*side*sway,1-.07*hop,1+.12*hop,4*b-5*hop)
		13: return Vector4(.43*side*kick,1-.14*c,1+.12*c,2*b)
		14: return Vector4(.05*side*b,1+.14*c-.12*b,1-.12*c+.09*b,3*c)
		15: return Vector4(-_clock*1.35-TAU*c,1-.2*kick,1-.2*kick,0)
		16: return Vector4(.05*sway,1-.09*b,1+.14*b,4*b-3*c)
		17: return Vector4(.24*side*b,1-.09*c,1+.19*b,-6*c+5*b)
		18: return Vector4(.21*side*(c-b),1+.11*b,1-.1*b,3*sway)
		19: return Vector4(.065*sway,1+.09*c,1-.06*b,-4*c)
		20: return Vector4(.22*side*(b-c),1+.12*b,1-.13*b,2*b)
		21: return Vector4(.24*side*sway,1+.11*kick,1-.10* kick,-4*sway)
		22: return Vector4(0,1-.12*b,1+.13*b,4*b-4*floorf(_charge*3)*.5)
		23: return Vector4(-.12*side*kick,1+.08*b,1-.13*b,-4*b+3*c)
		24: return Vector4(.025*sin(33*_clock)*c,1-.12*c+.15*b,1+.09*c-.16*b,0)
		25: return Vector4(side*PI*.5*sin(PI*clampf(_round_time/1.6,0,1))*float(_turn>0),1+.08*b,1+.08*b,0)
		26: return Vector4(sin(41*_clock)*.15*b+.11*c,1+.08*b,1+.06*b,-3*b)
		27: return Vector4(.056*sin(48*_clock)*c,1-.08*kick,1+.13*b,3*kick)
		28: return Vector4(.1*side*b,1+.18*c,1-.15*c+.09*b,5*b)
		29: return Vector4(.31*side*(c-b),1-.09*c,1+.12*c,3*b)
		30: return Vector4(.07*side*c,1-.20*c+.12*b,1+.14*c-.10*b,3*b)
		31: return Vector4(.14*side*kick,1+.18*b,1+.18*b,-3*b)
		32: return Vector4(.19*sway+.07*side*b,1+.12*b,1+.12*b,-5*b)
		33: return Vector4(.09*sway,1-.24*c+.12*b,1+.08*c,-6*hop)
		34: return Vector4(-.25*side*kick,1-.14*c,1-.14*c,2*sway)
		35: return Vector4(.08*lean,1+.06*b,1-.25*c,0)
		36: return Vector4(.22*sway,1-.13*kick,1+.14*kick,6*sway)
		37: return Vector4(.36*side*sin(8*t)*active-.24*side*c,1+.09*b,1-.12*b,-3*b)
		38: return Vector4(side*.35*sin(t*6.2)*active,1+.06*c,1-.09*c,2*b)
		39: return Vector4(-.17*lean*c,1+.18*c,1-.17*c,4*c-4*b)
		40: return Vector4(.16*sway,1-.08*b,1+.1*kick,-4*sway)
		41: return Vector4(.19*side*kick,1+.1*b,1-.15*b,5*b-4*hop)
		42: return Vector4(.28*lean*c,1-.07*kick,1+.06*kick,4*c)
		43: return Vector4(.14*side*float(b>.2),1,1+.10*b,-3*c)
		44: return Vector4(.04*sway,1-.18*c+.14*b,1+.16*b,-3*b)
		45: return Vector4(.17*side*signf(.46-t)*active,1+.08*b,1-.08*b,3*b)
		46: return Vector4(.18*side*sway,1-.08*c,1+.19*c,5*sway)
		47: return Vector4(-.16*side*kick,1+.14*c,1+.07*kick,-3*c)
		48: return Vector4(.21*side*(b-c),1+.11*b,1-.12*b,-4*hop)
		49: return Vector4(.23*lean*kick,1-.12*c+.15*b,1+.13*c-.11*b,-6*b)
		50: return Vector4(.10*side*sway,1-.17*kick,1-.17*kick,4*hop)
		51:
			match _phase:
				0: return Vector4(.13*sway,1-.10*c,1-.10*c,-4*sway)
				1: return Vector4(.21*lean*kick,1+.13*c,1-.12*c,4*c-5*b)
				_: return Vector4(.17*side*b,1+.11*b,1+.11*b,-4*b)
	return Vector4(0,1,1,0)


func _draw() -> void:
	if hp <= 0 or not _texture: return
	_preview()
	if duel: duel.draw()
	var pose := _pose()
	var edge := radius*2.39
	draw_set_transform(Vector2(0,pose.w),pose.x,Vector2(pose.y,pose.z))
	draw_texture_rect(_texture,Rect2(Vector2.ONE*(-edge*.5),Vector2.ONE*edge),false,Color(1,1,1,1.0-_blink*2.25))
	draw_set_transform(Vector2.ZERO)

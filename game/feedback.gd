extends RefCounted
## Short accent animations only. Contacts, protection and lasting effects all
## belong to the arena. These vectors never share the dots' circular silhouette.

const LIFE := 0.46
const MAX_ACTIVE := 4
const RED := Color("ff5137")
const AMBER := Color("ffb400")
const BLUE := Color("296aff")
const GREEN := Color("05b88e")
const INK := Color("202738")
const VIOLET := Color("8c4aea")
const PINK := Color("f83d87")
const ICE := Color("15bce5")
const HUES := [
	RED, BLUE, AMBER, VIOLET, BLUE, RED, RED, RED, VIOLET, ICE,
	VIOLET, GREEN, GREEN, BLUE, BLUE, AMBER, ICE, VIOLET, VIOLET, AMBER,
	VIOLET, BLUE, BLUE, PINK, AMBER, VIOLET, BLUE, VIOLET, PINK, AMBER,
	BLUE, RED, AMBER, GREEN, INK, AMBER,
	AMBER, PINK, BLUE, PINK, GREEN, AMBER, ICE, INK, VIOLET, RED, BLUE, RED,
	BLUE, ICE, AMBER, VIOLET, GREEN, AMBER,
	BLUE,RED,ICE,AMBER,VIOLET,PINK,
]

class Accent:
	var kind: int
	var center: Vector2
	var heading: float
	var age := 0.0

var _active: Array[Accent] = []


func activate(id: int, p: Vector2, angle: float) -> void:
	if id < 0 or id >= HUES.size(): return
	if _active.size() == MAX_ACTIVE: _active.pop_front()
	var strike := Accent.new()
	strike.kind = id
	strike.center = p
	strike.heading = angle
	_active.append(strike)


func step(dt: float) -> void:
	for i in range(_active.size() - 1, -1, -1):
		_active[i].age += dt
		if _active[i].age >= LIFE: _active.remove_at(i)


func draw(canvas: Node2D) -> void:
	for strike in _active:
		_draw_one(canvas, strike.kind, strike.center, strike.heading, strike.age / LIFE)


# Broad base, sharp fold, and a small counter-coloured face.
static func _blade(c: Node2D, p: Vector2, v: Vector2, span: float, w: float, color: Color) -> void:
	if color.a < .015 or w < .12 or span < .3: return
	var tip := p + v * span
	var wing := v.orthogonal() * w * 1.16
	var notch := p + v * span * .21
	var edge := PackedVector2Array([p + wing, tip, p - wing, notch, p + wing])
	c.draw_polyline(edge, Color(Color.WHITE, color.a * .83), 1.8, true)
	c.draw_colored_polygon(PackedVector2Array([p + wing, tip, notch]), color)
	c.draw_colored_polygon(PackedVector2Array([p - wing, tip, notch]), color.darkened(.24))


static func _glint(c: Node2D, p: Vector2, rotation: float, height: float, color: Color) -> void:
	if height < .4 or color.a < .015: return
	var pts := PackedVector2Array()
	for i in 8:
		var scale := .24 if i % 2 else (.72 if i % 4 else 1.0)
		pts.append(p + Vector2.from_angle(rotation + i * PI / 4) * height * scale)
	c.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	c.draw_polyline(pts, Color(color, color.a * .6), .84, true)


# Taper a curved stroke toward the tail so a sweep has a readable direction.
static func _curl(c: Node2D, p: Vector2, head: float, length: float,
		r: float, width: float, color: Color) -> void:
	if width < .18 or color.a < .02: return
	var pts := PackedVector2Array()
	var steps := maxi(5, ceili(absf(length) * 9))
	for i in range(steps + 1):
		var t := float(i) / steps
		pts.append(p + Vector2.from_angle(head - length * t) * r)
	for i in range(steps - 1, -1, -1):
		var t := float(i) / steps
		pts.append(p + Vector2.from_angle(head - length * t) * (r - width * (1.0 - t)))
	c.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	c.draw_polyline(pts, Color(color, color.a * .64), .80, true)


static func _chevron(c: Node2D, p: Vector2, v: Vector2, height: float, color: Color) -> void:
	if height < 1.0: return
	var w := v.orthogonal() * height
	var advance := v * height * .9
	var pts := PackedVector2Array([p - w, p + advance, p + w])
	c.draw_polyline(pts, Color(Color.WHITE, color.a), height * .42 + 1.4, true)
	c.draw_polyline(pts, color, height * .42, true)


static func _draw_one(c: Node2D, id: int, p: Vector2, a: float, t: float) -> void:
	if t >= .94: return
	var launch := 1.0 - pow(1.0 - t, 3)
	var dissolve := 1.0 - smoothstep(.25, 1.0, t)
	var weight := 1.0 - smoothstep(.22, .94, t)
	var color := Color(HUES[id], dissolve)
	var u := Vector2.from_angle(a)
	var n := u.orthogonal()
	# First four frames at 60 Hz. A paper-white incision shows over painted areas.
	if t < .18:
		var size := 17.0 * (1.0 - t / .18)
		_glint(c, p, a + .55, size + 1.2, Color(Color.WHITE, .94))
		_glint(c, p, a + .55, size, color)
	match id:
		0, 5, 23, 29, 32, 35, 40: # Burst, firework, surprise, bouncing star.
			var count := 8 if id == 5 else 6
			if id == 40: count = 5
			for i in count:
				var rad := a + i * TAU / count + .36
				var v := Vector2.from_angle(rad)
				var dist := (45.0 if i % 2 else 61.0) * launch
				var shade := color
				if id == 23: shade = Color([RED, BLUE, AMBER, GREEN, VIOLET, PINK][i], dissolve)
				elif id == 40: shade = Color(PINK, dissolve)
				elif i % 2: shade = Color(AMBER if id != 29 else RED, dissolve)
				if i % 2 or id == 29:
					_glint(c, p + v * (7 + dist), rad + 1.9 * t, (8 + i % 3) * weight, shade)
				else:
					_blade(c, p + v * (4 + dist * .69), v, 21 * weight, 4 * weight, shade)
		1, 26, 30, 31, 34: # Prism facets splitting off the moving light.
			var count := 4 if id == 1 else 3
			for i in count:
				var rad := i * PI / 2 + .23 if id == 1 else a + (i - 1) * .54
				if id == 31: rad = -PI/2 + i*TAU/3
				var v := Vector2.from_angle(rad)
				var shade := Color([RED, BLUE, GREEN, AMBER][i], dissolve) if id == 26 else color
				_blade(c, p + v * (10 + 43 * launch), v, 25 * weight, 3.8 * weight, shade)
				_glint(c, p + v * (16 + 65 * launch), rad, 6.5 * weight, shade)
		2, 41: # Thin, jagged accents break away from the actual chain.
			for i in 3:
				var v := Vector2.from_angle(a + i * TAU / 3)
				var q := p + v * (10 + 22 * launch)
				var d := v.orthogonal() * weight
				var z := PackedVector2Array([q, q + v * 14 + d * 5,
					q + v * 13 - d * 3, q + v * 30])
				c.draw_polyline(z, Color(INK, dissolve * .7), 4 * weight + .4, true)
				c.draw_polyline(z, color, 2.6 * weight + .25, true)
		3, 11, 18, 28, 37:
			var inward := id in [18, 28, 37]
			var r := lerpf(59, 10, launch) if inward else lerpf(17, 52, launch)
			var count := 2 if id == 11 else 3
			for i in count:
				var head := a + TAU * i / count + (-1.0 if inward else 1.0) * (launch * 2.1 + t)
				var arc := 1.8 if id == 11 else 1.18
				_curl(c, p, head, -arc if inward else arc, r, 5 * weight, color)
				if id == 3 or id == 18:
					_glint(c, p + Vector2.from_angle(head) * r, head, 5.8 * weight, color)
		16:
			for i in 3:
				var head := a + TAU * i / 3 - .42
				_curl(c, p, head, 1.04, 20 + launch * 31, 4 * weight, color)
				_curl(c, p, head - .27, .58, 23 + launch * 35, 2 * weight, color)
		4, 6, 9: # A hand fan sweeps up, or falls behind the flight path.
			if id == 4: a = 0.0
			else: a += PI
			for i in range(-2, 3):
				var v := Vector2.from_angle(a + i * (.35 if id == 9 else .29))
				var r := (48 - 9 * absi(i)) * launch
				var shade := Color(AMBER, dissolve) if id == 6 and i % 2 != 0 else color
				if id == 9:
					_glint(c, p + v * (r + 16), v.angle(), 10 * weight, shade)
				else:
					_blade(c, p + v * (r + 9), v, (28 - abs(i) * 6) * weight, 4 * weight, shade)
		7, 21, 43: # Letterpress corners closing onto a sheet.
			for i in 4:
				var v := Vector2.from_angle(PI * .25 + i * PI / 2)
				var q := p + v * (49 - 21 * launch)
				var edge := v.rotated(PI * .25) * 10 * weight
				var strip := PackedVector2Array([q - edge, q, q - v.rotated(-PI * .25) * 10 * weight])
				c.draw_polyline(strip, color, 2.5 * weight + .25, true)
				if id == 21:
					var offset := Vector2(6,6)
					var copy := PackedVector2Array([strip[0] + offset, strip[1] + offset, strip[2] + offset])
					c.draw_polyline(copy, Color(BLUE, dissolve * .52), 1.8, true)
		8, 14, 20, 38, 39: # Forward thrust, delayed wake and reverse.
			var v := u if id in [14, 39] else -u
			if id == 20: v = Vector2.LEFT
			if id == 38: v = Vector2.UP
			for i in 2:
				var q := p + v * (7 + launch * 31 + 12 * i)
				var tint := Color(color, dissolve * .56) if i == 0 else color
				_chevron(c, q, v, (10 + 3 * i) * weight, tint)
		17, 36: # A single sweep back against the clock.
			var head := -3.7 * launch
			var r := 18 + 16 * launch
			_curl(c, p, head, -2.95, r, 5 * weight, color)
			var v := Vector2.from_angle(head)
			_chevron(c, p + v * (r - 2 * weight), v.orthogonal(), 7 * weight, color)
		27: # Fold both edges inward, the next gate opens in a mirrored hue.
			for side: float in [-1.0, 1.0]:
				var v := Vector2(side, 0)
				var q := p + v * (47 - 22 * launch)
				var tint := Color(BLUE, dissolve) if side > 0 else color
				_chevron(c, q, -v, 9 * weight, tint)
				c.draw_line(q + Vector2(7 * side, -10 * weight),
					q + Vector2(7 * side, 10 * weight), tint, 3 * weight + .2, true)
		10, 15, 19, 25: # Two opposing paper folds.
			if id == 25: n = Vector2.RIGHT
			for side in [-1.0, 1.0]:
				var v: Vector2 = n * side
				var q := p + v * (9 + 28 * launch)
				var shade := Color(BLUE, dissolve) if side > 0 and id == 25 else color
				if id == 10:
					c.draw_line(p, q, Color(shade, dissolve * .7), 1.6, true)
					_glint(c, q, a, 9 * weight, shade)
				else:
					var angle: float = -.45 * side if id == 19 else .3 * side * (launch - 1)
					_blade(c, q, v.rotated(angle), 21 * weight, 7.1 * weight, shade)
					_blade(c, q - v * 11, v.rotated(angle), 9 * weight, 4 * weight, Color(shade, dissolve * .64))
		12, 24, 33: # Shield plates lock in. Articulate the base without covering the plane.
			var count := 4 if id == 24 else 6
			var r := 50.0 - launch * 25.0
			for i in count:
				var head := a + TAU * i / count + (1.0 - launch) * .63
				_curl(c, p, head, 1.02 if id == 24 else .76, r, 5.5 * weight, color)
				if id == 24:
					_curl(c, p, head + .08, .23, r + 3, 4.0 * weight, Color(INK, dissolve))
		13: # A clock dial decelerating to rest.
			for i in 12:
				var v := Vector2.from_angle(i * TAU / 12 + launch * 1.5)
				var q := p + v * (19 + 17 * launch)
				c.draw_line(q - v * (8 if i % 3 == 0 else 3) * weight, q, color, 2.4 if i%3 == 0 else 1.3, true)
		22: # The pointed end is always aimed toward the pickup.
			for i in 5:
				var v := Vector2.from_angle(i * TAU / 5 + a)
				_blade(c, p + v * (69 - launch * 42), -v, 18 * weight, 5.5 * weight, color)
		42:
			for i in range(-1, 2):
				var q := p + Vector2(25*i*launch, -(48-13*absi(i))*launch)
				c.draw_arc(q, 3+8*t, -.8, TAU-1.1, 20, color, 2*weight+.2, true)
		44:
			for i in [-1,1]:
				var q: Vector2 = p + u*(10+58*launch) + n*i*22*sin(t*TAU)
				_glint(c, q, a, 11*weight, color if i<0 else Color(ICE,dissolve))
		45:
			for i in 4:
				var v := Vector2.from_angle(PI*.25 + i*PI/2)
				var q := p + v*(15+31*(1-launch))
				_blade(c,q,-v,12*weight,4*weight,color)
		46:
			var end := p + Vector2(1,-1)*launch*35
			c.draw_polyline(PackedVector2Array([p, Vector2(end.x,p.y), end]), color, 4*weight+.2, true)
			_glint(c,end,0,8*weight,Color(AMBER,dissolve))
		47:
			for i in range(-1,2):
				var v := Vector2.from_angle(2.2+i*.24)
				_blade(c,p-v*(28+46*(1-launch)),v,21*weight,5*weight,color)
		48:
			var dir := Vector2.RIGHT if p.x<=200 else Vector2.LEFT
			for j in 3:
				_chevron(c,p+dir*(12*j-28+58*launch),dir,7*weight,color)
		49:
			for j in 6:
				var v := Vector2.from_angle(a+j*PI/3)
				_glint(c,p+v*(14+launch*24),a,7*weight,color)
		50:
			for dir in [Vector2.UP,Vector2.DOWN]:
				_chevron(c,p+dir*(54-31*launch),-dir,13*weight,color)
		51:
			for side in [-1,1]:
				var q := p+Vector2(side*32,-15)*launch
				_curl(c,q,.24+side*launch,side*3.2,16,4*weight,color)
		52:
			for side in [-1,1]:
				var q := p+Vector2(side*(12+launch*23),0)
				c.draw_line(q+Vector2.UP*11*weight,q+Vector2.DOWN*11*weight,
					Color(RED,dissolve),4*weight+.3,true)
		53:
			for i in range(-2,3):
				var v := Vector2.UP.rotated(.4*i)
				_glint(c,p+v*(19+40*launch),.09,weight*(10-2*absi(i)),color)

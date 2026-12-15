extends RefCounted
## Impact graphics use the same center, extent and lifetime as Arena.
## Keep the collision plane above this layer. Tiny flecks describe the edge.

const VERMILION := Color("f23831")
const SHELL := Color("ffeda9")
const ULTRA := Color("1348e2")
const ARC := Color("00caff")
const LEMON := Color("ffde44")


# Cut a clean circular print off at the horizontal playfield edges. A burst
# near the gate should never paint over the clock or the pause button.
static func _disc(c: Node2D, p: Vector2, r: float, color: Color) -> void:
	if r <= .3: return
	if p.y >= r and p.y + r <= 620:
		c.draw_circle(p, r, color, true, -1.0, true)
		return
	var start := asin(clampf(-p.y / r, -1.0, 1.0))
	var end := asin(clampf((620.0 - p.y) / r, -1.0, 1.0))
	var pts := PackedVector2Array()
	for i in 65:
		pts.append(p + Vector2.from_angle(lerpf(start, end, i / 64.0)) * r)
	# At each unclipped pole the two arcs already meet.
	for i in range(1 if end >= PI/2 else 0, 64 if start <= -PI/2 else 65):
		pts.append(p + Vector2.from_angle(PI - lerpf(end, start, i / 64.0)) * r)
	c.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	c.draw_polyline(pts, color, .95, true)


static func _curve(path: PackedVector2Array, b: Vector2, c: Vector2, d: Vector2) -> void:
	var a := path[-1]
	for i in range(1, 13): path.append(a.bezier_interpolate(b, c, d, i / 12.0))


static func _emblem(c: Node2D, p: Vector2, size: float, lean: float, tint: Color) -> void:
	if size < .1 or tint.a < .02: return
	c.draw_set_transform(p, lean, Vector2.ONE * size)
	# Round crown, high cheeks and a clipped jaw. Leave the face open so
	# collisions at the pickup point retain a clear, solid-color backdrop.
	var shape := PackedVector2Array([Vector2(-21, 29), Vector2(-21, 16)])
	_curve(shape, Vector2(-21, 10), Vector2(-39, 11), Vector2(-39,-13))
	_curve(shape, Vector2(-39,-36), Vector2(-22,-50), Vector2(0,-50))
	_curve(shape, Vector2(22,-50), Vector2(39,-36), Vector2(39,-13))
	_curve(shape, Vector2(39, 11), Vector2(21, 10), Vector2(21, 16))
	shape.append_array(PackedVector2Array([Vector2(21,29), Vector2(-24.5,29)]))
	c.draw_polyline(shape, tint, 7, true)
	# The notches and the cut-out bridge keep the jaw readable in thumbnail.
	for x in [-7, 7]: c.draw_line(Vector2(x,21), Vector2(x,27), tint, 4, true)
	c.draw_circle(Vector2(-15,-15), 10.2, tint, true, -1, true)
	for flip in [-1,1]:
		c.draw_line(Vector2(14 - 7*flip,-22),Vector2(14 + 7*flip,-8),tint,6.7,true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-7,9),Vector2(0,-2),Vector2(7,9)]),tint)
	# Offset wings leave a fine negative fold on either side of the knot.
	for side in [-1,1]:
		c.draw_colored_polygon(PackedVector2Array([Vector2(side*5,43),Vector2(side*22,35),
			Vector2(side*19,54),Vector2(side*5,47)]),tint)
	c.draw_rect(Rect2(-3,41,6,8),tint)
	c.draw_set_transform(Vector2.ZERO)


static func blast(canvas: Node2D, center: Vector2, extent: float, elapsed: float) -> void:
	var t := clampf(elapsed / .40, 0.0, 1.0)
	if t >= .99 or extent <= 0.0: return
	# Gather into a small mark, open rapidly, and let the paint underneath
	# come through while the symbol hangs for a few more frames.
	var open := 1.0 - pow(1.0 - clampf((t-.075)/.57,0,1), 3)
	var r := extent * (.17 - .055 * smoothstep(0,.08,t) + .885 * open)
	var hold := 1.0 - smoothstep(.46,.97,t)
	var scarlet := Color(VERMILION, hold * .93)
	_disc(canvas, center, r, scarlet)
	if t > .08:
		for i in 13:
			var v := Vector2.from_angle(i * TAU/13.0 + .135 * sin(i*4.7))
			var across := v.orthogonal()
			var span := (9.0 + i%4 * 3.5) * (1.0 - smoothstep(.31,.77,t))
			if span < .6: break
			var base := center + v * (r + 4 + i%3 * 3.0)
			if base.y < span+4 or base.y > 616-span:continue
			var tint := Color(VERMILION if i%3 else Color("ffa527"),hold)
			canvas.draw_colored_polygon(PackedVector2Array([
				base - across * span * .14, base + v * span + across * 3, base + across * span * .14
			]),tint)
	# A small overshoot makes the tangential tip-in feel like a rubber stamp.
	var snap := sin(clampf((t-.14)/.48,0,1)*PI)
	var size := extent * (.0021 + .0068 * open) * (1 + .12 * snap)
	var pos := center
	pos.x = clampf(pos.x, 47 * size, 400 - 47 * size)
	pos.y = clampf(pos.y, 58 * size, 620 - 58 * size)
	_emblem(canvas,pos,size,-.24*(1-open)+.052*snap,Color(SHELL,1-smoothstep(.53,.97,t)))


# Each ray runs from edge to edge. Two layers slide in opposite directions,
# leaving pale negative notches between the saturated rails and the core.
static func ray(canvas: Node2D, a: Vector2, b: Vector2, radius: float, remaining: float) -> void:
	var t := clampf(1.0 - remaining/.32, 0.0, 1.0)
	if t >= .98 or radius <= 0.0 or a == b: return
	var u := a.direction_to(b)
	var n := u.orthogonal()
	var length := a.distance_to(b)
	var fade := 1.0 - smoothstep(.48,.99,t)
	var open := .19 + .81 * (1.0 - pow(1.0 - clampf(t/.24,0,1),3))
	var r := radius * open * (1.0 - .95*smoothstep(.31,1.0,t))
	canvas.draw_line(a,b,Color(ULTRA,.94*fade),r*2,true)
	canvas.draw_line(a,b,Color(ARC,.97*fade),r*1.45,true)
	canvas.draw_line(a,b,Color(Color.WHITE,fade),r*.97,true)
	canvas.draw_line(a,b,Color(LEMON,fade),r*.48,true)
	for side in [-1,1]:
		var v: Vector2 = side * n
		var origin: Vector2 = a if side > 0 else b
		var travel: Vector2 = u * side
		var x := fposmod(t*285.0 + 27*side, 82.0)-35.0
		while x < length:
			var edge := clampf(x,0,length)
			var tip := clampf(x+30,0,length)
			if tip-edge > 5.0:
				var p := origin + travel * edge
				var q := origin + travel * tip
				canvas.draw_colored_polygon(PackedVector2Array([p+v*r*.71,
					p+v*r, q+v*r*.71]),Color(Color.WHITE,fade*.82))
				canvas.draw_line(p+v*(r+4),q+v*(r+4),Color(ULTRA,fade),2,true)
			x+=82

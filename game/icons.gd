extends RefCounted
## Pickup marks in Arena.ITEMS order. Geometry fits an 11-unit disc.
## The caller supplies the badge or catalogue background.
const INK := Color("202537")
const RED := Color("ed4031")
const SKY := Color("3065f2")
const SUN := Color("f6a00b")
const MINT := Color("00976d")
const VIOLET := Color("8645de")
const PINK := Color("e32c70")
const WHITE := Color.WHITE

static func _points(scale: float, xy: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i+1]) * scale)
	return points


static func _fill(c: Node2D, scale: float, ink: Color, xy: Array) -> void:
	var pts := _points(scale, xy)
	c.draw_colored_polygon(pts, ink)
	pts.append(pts[0])
	c.draw_polyline(pts, ink, 0.48, true)


static func _path(c: Node2D, scale: float, ink: Color, width: float, xy: Array) -> void:
	c.draw_polyline(_points(scale, xy), ink, width * scale, true)


static func _dot(c: Node2D, scale: float, ink: Color, r: float, x := 0.0, y := 0.0) -> void:
	c.draw_circle(Vector2(x, y) * scale, r * scale, ink, true, -1.0, true)


static func _arc(c: Node2D, scale: float, ink: Color, r: float, w: float, a: float, b: float, x := 0.0, y := 0.0) -> void:
	c.draw_arc(Vector2(x, y) * scale, r * scale, deg_to_rad(a), deg_to_rad(b), 40, ink, w * scale, true)


static func draw(canvas: Node2D, id: int, p: Vector2, radius: float) -> void:
	var c := canvas
	var scale := radius / 11.0
	c.draw_set_transform(p)
	match id:
		0: # Ink burst
			var points := PackedVector2Array()
			for i in 16:
				points.append(Vector2.from_angle(i*PI/8) * scale * (10.7 if i%2 == 0 else 5.4))
			c.draw_colored_polygon(points, RED)
			_fill(c, scale, WHITE, [-3,0, 0,-3.4, 3,0, 0,3.4])
		1: # Split beam
			_fill(c, scale, SKY, [-10.5,0, -3,-2, 0,-10.5, 3,-2, 10.5,0, 3,2, 0,10.5, -3,2])
		2: # Chain lightning
			_fill(c, scale, INK, [0,-9, 6,-9, 2,-1.4, 7,-1.4, -3,10, -1,2, -5,2])
			_fill(c, scale, SUN, [-1,-9, 4,-9, 0,-1.4, 5,-1.4, -4,8.6, -2,1.3, -7,1.3])
		3: # Satellites
			_arc(c, scale, MINT, 7.7, 1.65, 0, 360)
			_dot(c, scale, INK, 3.25)
			for i in 3:
				var pt := Vector2.from_angle(i*TAU/3-PI/2)*7.7
				_dot(c, scale, MINT, 2.7, pt.x, pt.y)
		4: # Paintbrush
			_fill(c, scale, VIOLET, [-6,-6, 6,-6, 6,-1, 2,1, 1.6,8, -1.6,8, -2,1, -6,-1])
			_dot(c, scale, VIOLET, 1.84, 0, 8.2)
			_fill(c, scale, VIOLET, [-7,-7.4, -2,-7.4, -1,-5, 0,-7.4, 7,-7.4, 7,-2.6, -7,-2.6])
		5: # Radial scatter
			for i in 8:
				var dir := Vector2.from_angle(i*PI/4)
				c.draw_line(dir*4.6*scale, dir*10.3*scale, PINK, 2.7*scale, true)
			_dot(c, scale, PINK, 2.5)
		6: # Embers
			_fill(c, scale, RED, [-7,0, -5,-5, -4,-1, -1,-5, 0,-10, 4,-6, 7,0, 6,5, 3,8, -3,8, -6,5])
			_fill(c, scale, SUN, [-3,5, -2,2, 1,-1, 3,5, 2,8, -2,8])
		7: # Rubber stamp
			_dot(c, scale, SKY, 4.2, 0, -5.5)
			_fill(c, scale, SKY, [-2.5,-4, 2.5,-4, 2,0, 7.7,2, 7.7,4.5, -7.7,4.5, -7.7,2, -2,0])
			_path(c, scale, SKY, 2.6, [-6,7.4, 6,7.4])
		8: # Echo
			_fill(c, scale, INK, [-10,1, -1,-8, -3,4, -5,1])
			_fill(c, scale, SUN, [-4,5, 6,-7, 5,8, 2,4])
		9: # Frost
			for i in 6:
				var dir := Vector2.from_angle(i*PI/3+PI/6) * scale
				c.draw_line(dir, dir*10, SKY, 2.4*scale, true)
				c.draw_line(dir*5, dir*7+dir.orthogonal()*2.9, SKY, 1.9*scale, true)
				c.draw_line(dir*5, dir*7-dir.orthogonal()*2.9, SKY, 1.9*scale, true)
			_dot(c, scale, SKY, 2)
		10: # Tether
			_path(c, scale, VIOLET, 3.2, [-5,5, 5,-5])
			_dot(c, scale, VIOLET, 3.6, -5, 5)
			_dot(c, scale, VIOLET, 3.6, 5, -5)
		11: # Loop
			_arc(c, scale, MINT, 7, 2.7, 32, 347)
			_fill(c, scale, MINT, [2,-3.5, 10,-4.8, 8,2.6])
			_dot(c, scale, MINT, 2.3)
		12: # Shield
			_fill(c, scale, SKY, [0,-9.8, 8,-6, 7,3, 4,7, 0,10, -4,7, -7,3, -8,-6])
			_fill(c, scale, WHITE, [0,-6.3, 4.8,-4.4, 4,2, 0,6])
		13: # Hourglass
			_fill(c, scale, SUN, [-5,-7, 5,-7, 4,-4, 1,0, 5,5, 5,7, -5,7, -5,5, -1,0, -4,-4])
			for y in [-7.5,7.5]:
				_path(c, scale, SUN, 2.5, [-6,y, 6,y])
		14: # Pierce
			_fill(c, scale, PINK, [-7,6, 0,-2, -3,-5, 7,-7, 5,3, 2,0, -6,7])
			_path(c, scale, PINK, 2, [-8,-1, -3,-6])
			_path(c, scale, PINK, 2, [1,8, 6,3])
		15: # Decoy
			_arc(c, scale, RED, 8.5, 2.4, 0, 360)
			_dot(c, scale, RED, 5.1)
			_dot(c, scale, WHITE, 1.9)
		16: # Gust
			_arc(c, scale, MINT, 3.1, 2.5, -150, 90, 3, -5)
			_arc(c, scale, MINT, 3.1, 2.5, -90, 150, 5, 5)
			_path(c, scale, MINT, 2.5, [-9,-1.9, 3,-1.9])
			_path(c, scale, MINT, 2.5, [-9,1.9, 5,1.9])
		17: # Recall
			_arc(c, scale, VIOLET, 7, 3.1, -91, 134, 0, 1)
			_fill(c, scale, VIOLET, [-9,-5.3, 0,-10, 0,-.5])
		18: # Gravity well
			var pts := PackedVector2Array()
			for i in 41:
				var f := i/40.0
				pts.append(Vector2.from_angle(f*TAU*1.32-1.75)*(9.2-f*6.7)*scale)
			c.draw_polyline(pts, VIOLET, 2.8*scale, true)
			_dot(c, scale, INK, 3.4)
		19: # Origami crane
			_fill(c, scale, INK, [-10,-2, -6,-5, 0,3, -2,6, -6,-1])
			_fill(c, scale, RED, [-2,6, 1,-9, 5,3, 9,-4, 6,4])
			_fill(c, scale, INK, [-2,6, 4,-2, 10,-4, 5,5])
		20: # Rewind
			for x in [-9.5, 0.0]:
				_fill(c, scale, SKY, [x,0, x+8,-6.7, x+8,6.7])
		21: # Duplicate
			_path(c, scale, PINK, 2.5, [-7,-4, -7,6.6, 2,6.6])
			_fill(c, scale, PINK, [-3.5,-8.5, 4,-8.5, 7,-5.5, 7,3.5, -3.5,3.5])
		22: # Magnet
			_arc(c, scale, RED, 5.3, 4, 0, 180, 0, 2)
			for x in [-5.3,5.3]:
				_path(c, scale, RED, 4, [x,2, x,-4])
				_path(c, scale, INK, 4, [x,-5, x,-8])
		23: # Surprise egg
			var pts := PackedVector2Array()
			for i in 32:
				var v := Vector2.from_angle(i*TAU/32)
				pts.append(Vector2(v.x*(7.3+v.y*1.45),v.y*9.6)*scale)
			c.draw_colored_polygon(pts,SUN)
			_path(c, scale, WHITE, 2.3, [-7,1, -3,-1.7, 0,1.7, 3,-1.7, 7,1])
			_dot(c, scale, WHITE, 1.6, 1.5, 5.5)
		24: # Lighthouse
			_fill(c, scale, INK, [-5,0, -1,0, 1,8, -7,8])
			_fill(c, scale, INK, [-7,-6, -3,-10, 1,-6])
			_fill(c, scale, SUN, [-5,-5, -1,-5, -1,-1, -5,-1])
			_fill(c, scale, SUN, [0,-4, 8,-7, 10,1, 0,-2])
		25: # Mirror fold
			for side in [-1,1]:
				_fill(c, scale, VIOLET, [side*10,-3, side*1,0, side*2,9])
				_fill(c, scale, INK, [side*10,-3, side*1,-7, side*1,-2])
		26: # Prism
			_fill(c, scale, INK, [-10,4, -4,-7, 1,4])
			_path(c, scale, RED, 2.8, [1,-3, 8,-6])
			_path(c, scale, MINT, 2.8, [2,0, 10,0])
			_path(c, scale, SKY, 2.8, [1,3, 8,6])
		27: # Portal pair
			for side in [-1,1]:
				var pts := PackedVector2Array()
				for i in 33:
					var dir := Vector2.from_angle(i*TAU/32)
					pts.append(Vector2(5.8*side+dir.x*3,dir.y*7.2)*scale)
				c.draw_polyline(pts, SKY if side<0 else PINK, 2.7*scale, true)
		28: # Closing iris
			for i in 6:
				var a := i*TAU/6
				var pts := PackedVector2Array()
				pts.append(Vector2.from_angle(a+.54)*3.35*scale)
				pts.append(Vector2.from_angle(a+1.04)*4.45*scale)
				for j in 8:
					pts.append(Vector2.from_angle(a+.91-j*.124)*9.8*scale)
				c.draw_colored_polygon(pts,MINT)
		29: # Bouncing star
			_path(c, scale, INK, 2.4, [-9,0, -4,7, 0,2])
			var pts := PackedVector2Array()
			for i in 10:
				var v := Vector2.from_angle(i*PI/5-PI/2)
				pts.append((Vector2(2.9,-3)+v*(7 if i%2==0 else 3.4))*scale)
			c.draw_colored_polygon(pts, SUN)
	c.draw_set_transform(Vector2.ZERO)

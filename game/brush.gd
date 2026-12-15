extends RefCounted
## Persistent pickup illustrations. All animation is derived from game time.
## Never advance a simulation timer or draw from the gameplay random stream.

const INK := Color("1c263a")
const MINT := Color("00b787")
const HOT := Color("f44334")
const GOLD := Color("ffcf37")
const BLUE := Color("2765f3")
const CYAN := Color("00c7e5")
const WHITE := Color.WHITE
const ZERO := Vector2.ZERO


static func pool(a, area) -> void:
	var clock: float = a.elapsed if a.view_motion else 0.0
	match area.kind:
		4: _roller(a, area.p.x, area.r, clock)
		6: _fire(a, area.p, area.r, area.t, clock)
		7: _bulb(a, area.p, area.r, area.t, clock)


static func draw(a) -> void:
	var clock: float = a.elapsed if a.view_motion else 0.0
	if a.buffs.has(13): _web(a, clock, smoothstep(0, .33, a.buffs[13]))
	if a.buffs.has(14): _spinner(a, a.player, clock)
	if a.buffs.has(19):
		var face: float = a.hunter.angle_to_point(a.nearest(a.hunter))
		_fish(a, a.hunter, face, clock)


static func _fold(a, vertices: Array, tint: Color) -> void:
	var path := PackedVector2Array(vertices)
	a.draw_colored_polygon(path,tint)
	path.append(path[0])
	a.draw_polyline(path,Color(tint,.68*tint.a),.85,true)


# A full-height rubber roller. The cylinder and its leading edge coincide
# with the active band. The ragged brush strokes behind it are translucent.
static func _roller(a, x: float, r: float, t: float) -> void:
	var edge := x - r
	for i in 13:
		var span := 26.0 + 19.0 * sin(37.1 * i + t * 2)
		var y := i * 620.0 / 13.0
		a.draw_rect(Rect2(edge-span, y, span, 620.0/13.0), Color(MINT,.13))
	a.path([Vector2(edge+1,268),Vector2(edge-15,268),Vector2(edge-15,310),
		Vector2(edge-42,310)], INK, 4)
	a.line(Vector2(edge-38,310),Vector2(edge-74,310),INK,13)
	a.disk(Vector2(edge-74,310),6.5,INK)
	a.disk(Vector2(edge-74,310),2.4,WHITE)
	a.draw_rect(Rect2(edge,0,2*r,620), MINT)
	a.draw_rect(Rect2(edge,0,r*.37,620), Color("008563"))
	a.draw_rect(Rect2(x+r*.35,0,r*.22,620), Color("71f7cf"))
	for end in [0,611]:
		a.draw_rect(Rect2(edge,end,2*r,9), INK)
	for i in 8:
		var y := 49.0 + i*74
		var offset := x + sin(t*10.0+i)*r*.2
		a.path([Vector2(offset-4,y-7),Vector2(offset+3,y),Vector2(offset-4,y+7)], WHITE, 2.7)


# The older samples taper off. The flame is a single shape at rest even if
# many samples overlap. A short hot core keeps its direction legible.
static func _fire(a, p: Vector2, radius: float, left: float, t: float) -> void:
	var heat := smoothstep(0, .9, left)
	var size := radius * (.59 + heat*.41)
	var scale := size / 18.0
	var wave := sin(t * 14 + p.x * .1 + p.y * .07)
	var tilt := 4 * wave
	var alpha := .42 + .58 * smoothstep(0,.26,left)
	a.draw_set_transform(p, 0, Vector2.ONE * scale)
	_fold(a,[Vector2(-6,14),Vector2(-13,8),Vector2(-15,-2),Vector2(-11,-13),
		Vector2(-7,-6),Vector2(-3,-12),Vector2(-2+tilt,-24+wave*3),Vector2(7,-15),
		Vector2(9,-6),Vector2(13,-10),Vector2(15,2),Vector2(11,11),Vector2(4,15)],Color(HOT,alpha))
	_fold(a,[Vector2(-6,14),Vector2(-10,6),Vector2(-9,-3),Vector2(-4,1),
		Vector2(3+tilt*.5,-12),Vector2(10,4),Vector2(7,13),Vector2(3,15)],Color(Color("ff9f0a"),alpha))
	a.poly([Vector2(-4,14),Vector2(-4,8),Vector2(1,2),Vector2(5,11),
		Vector2(3,15)],Color(Color("ffed73"),alpha))
	a.draw_set_transform(ZERO)


static func _bulb(a, p: Vector2, r: float, left: float, t: float) -> void:
	var fade := .32 + .68*smoothstep(0, .48, left)
	# The pilot's much smaller ink footprints also use pool type 7.
	if r < 34:
		a.disk(p,r,Color(INK,fade*.24))
		a.ring(p,r,Color(INK,fade*.54),1.4)
		return
	var warm := .5 + .5*sin(t*6)
	a.disk(p,r,Color(HOT, (.14+.05*warm)*fade))
	a.ring(p,r-1.5,Color(HOT,fade),3)
	a.draw_set_transform(p,0,Vector2.ONE * r/69)
	var lamp := Color(HOT,fade)
	# A wire filament inside the glass, a ribbed socket, then five warm rays.
	var glass := PackedVector2Array([Vector2(-9,17),Vector2(-9,14)])
	for i in 33:
		glass.append(Vector2(0,-5)+Vector2.from_angle(2.38+4.665*i/32.0)*20)
	glass.append_array(PackedVector2Array([Vector2(9,14),Vector2(9,17),Vector2(-9,17)]))
	a.draw_colored_polygon(glass,lamp)
	a.draw_polyline(glass,lamp,3.4,true)
	a.path([Vector2(-3,15),Vector2(-9,-8),Vector2(-4,-5),Vector2(0,-11),
		Vector2(4,-5),Vector2(9,-8),Vector2(3,15)],Color(Color("fff19c"),fade),3.0)
	a.line(Vector2(-10,23),Vector2(10,23),Color(INK,fade),4.5)
	a.line(Vector2(-7,29),Vector2(7,29),Color(INK,fade),3.5)
	for i in range(-2,3):
		var v := Vector2.from_angle(-PI/2+i*.72)
		var start := Vector2(0,-5)+v*28
		a.line(start,start+v*(7+warm*6),lamp,3)
	a.draw_set_transform(ZERO)


# A very light six-spoke net stretched to the arena, with a small spider
# traveling down one silk thread. Keep the contrast well below live dots.
static func _web(a, t: float, alpha: float) -> void:
	var center := Vector2(200,302)
	var corners := [Vector2(200,0),Vector2(400,70),Vector2(400,506),
		Vector2(200,620),Vector2(0,565),Vector2(0,106)]
	var thread := Color(BLUE,.17 * alpha)
	for i in corners.size():
		var v: Vector2 = corners[i]-center
		var n: Vector2 = corners[(i+1)%corners.size()]-center
		a.line(center,corners[i],thread,1.1)
		for k in 4:
			var width := .28 + .21*k + .012*sin(t*3+k)
			var arc := PackedVector2Array()
			for j in 11:
				var u := j/10.0
				arc.append(center+v.lerp(n,u)*width*(1.0-.52*u*(1-u)))
			a.draw_polyline(arc,thread,1.15,true)
	var p := Vector2(200,72+12*sin(t*2.3))
	var tint := Color(INK,alpha*.81)
	a.line(Vector2(200,0),p,Color(INK,.47*alpha),1.4)
	for side in [-1,1]:
		for i in 4:
			var y := -8.0 + i*5
			a.path([p+Vector2(3*side,y*.52),p+Vector2((10+2*(i%2))*side,y),
				p+Vector2(15*side,y*1.43+1.7*sin(t*8+i*PI))], tint, 1.8)
	a.disk(p+Vector2(0,-3),7.5,tint)
	a.disk(p+Vector2(0,5),5.2,tint)
	for sign_x in [-1,1]:
		a.disk(p+Vector2(sign_x*2,6),1.3,Color(WHITE,alpha))


static func _spinner(a, p: Vector2, t: float) -> void:
	for i in 4:
		a.draw_set_transform(p, t*6.4+i*PI/2)
		_fold(a,[Vector2(-14,-7),Vector2(-18,-17),Vector2(-14,-25),Vector2(0,-32),
			Vector2(2,-23),Vector2(11,-14),Vector2(8,-8)], BLUE)
		_fold(a,[Vector2(0,-32),Vector2(2,-23),Vector2(11,-14),
			Vector2(1,-16),Vector2(-5,-21)], CYAN)
	a.draw_set_transform(ZERO)
	a.disk(p,18,INK)
	a.disk(p,15.8,WHITE)


# Folded paper fish. Mirror the local vertical rather than making the eye
# flip underneath the body when tracking a dot on the left.
static func _fish(a, p: Vector2, heading: float, t: float) -> void:
	a.draw_set_transform(p,heading,Vector2(1,-1 if cos(heading)<0 else 1))
	var tail := sin(t * 13) * 4
	var bite := .5 + .5 * sin(t * 17)
	var mouth := 1.0 + bite * 14
	var lip := 28.0 - 4 * bite
	var joint := Vector2(2,0)
	var back := Vector2(-18,0)
	var fin := Vector2(-5,-21)
	var chin := Vector2(-5,21)
	_fold(a,[Vector2(-29,-14+tail),Vector2(-10,0),Vector2(-29,14+tail),Vector2(-25,tail)], INK)
	_fold(a,[back,fin,Vector2(lip,-mouth),joint], GOLD)
	_fold(a,[back,joint,chin],Color("ffaf08"))
	_fold(a,[chin,joint,Vector2(lip,mouth)],Color("ee8306"))
	_fold(a,[fin,back,Vector2(-9,0)],Color("ffb009"))
	a.disk(Vector2(0,-10),4.2,INK)
	a.disk(Vector2(1,-11),1.15,WHITE)
	a.draw_set_transform(ZERO)

extends RefCounted
## Persistent pickup illustrations. All animation is derived from game time.
## Never advance a simulation timer or draw from the gameplay random stream.

const INK := Color("1c263a")
const SPINE := Color("559efd")
const GRIP := Color("3470ec")
const HOT := Color("f44334")
const GOLD := Color("ffcf37")
const BLUE := Color("2765f3")
const NAVY := Color("153754")
const SILVER := Color("a6b3bf")
const WHITE := Color.WHITE
const ZERO := Vector2.ZERO


static func pool(a, area) -> void:
	var clock: float = a.elapsed if a.view_motion else 0.0
	match area.kind:
		4: _wiper(a, area.p.x, area.r)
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


# A slight bend in the blue spine gives the grip a point of leverage.
# The yellow edge stays straight on the actual front of the moving band.
static func _wiper(a, x: float, r: float) -> void:
	var front := x+r
	var heel := x-r
	var middle := 310.0
	if a.view_motion:
		# One smear per freshly cleared dot. Undo the particles' drag to
		# estimate the impact point, so the streak stays on the same row.
		for index in range(0, a.flakes.size(), 4):
			var f = a.flakes[index]
			var age: float = .35-f.life
			var origin: Vector2 = f.p - f.v * (.2*(exp(5*age)-1.0))
			if absf(origin.x+220*age-front)>24: continue
			origin.x -= 37 * smoothstep(0,.17,age)
			var length := minf(66, maxf(0, heel-origin.x+10))
			if length < 3: continue
			var h := 4.7*smoothstep(0,.14,f.life)
			if h < .3: continue
			var color := Color(f.c, .66*smoothstep(0,.17,f.life))
			a.disk(origin,h,color)
			a.poly([origin+Vector2(0,-h), origin+Vector2(length+8,-h*.56),
				origin+Vector2(length*.52,.5),origin+Vector2(length,h*.85),
				origin+Vector2(0,h)],color)
	# Retract the handle as the lip leaves the right edge of the page.
	var reach := 1.0 - smoothstep(315,420,x)
	if reach > .01:
		a.draw_set_transform(Vector2(heel,middle),0,Vector2(reach,1))
		a.draw_rect(Rect2(-300,-10,310,20),SPINE)
		a.box(Rect2(-342,-14,122,28),GRIP,5)
		a.draw_set_transform(ZERO)
	_fold(a,[Vector2(heel+10,1),Vector2(x+4,1),Vector2(x+4,619),
		Vector2(heel+10,619),Vector2(heel,310)],SPINE)
	a.box(Rect2(x-1,0,r+1,620),Color("ffe255"),3)
	a.draw_rect(Rect2(front-8,5,5,610),Color("ffbc15"))


# Build one rounded footprint for each tongue. Cache the curves so a long
# trail does not allocate a new polygon for every stamp on every frame.
static func _tongue(inner: bool) -> PackedVector2Array:
	var path := PackedVector2Array()
	var points := [Vector2(0,-18),Vector2(7,-10),Vector2(6,-4),Vector2(11,-8)]
	if inner: points = [Vector2(0,-12),Vector2(5,-5),Vector2(4,-1),Vector2(7,-4)]
	path.append_array(points)
	var r := 7.0 if inner else 11.0
	for i in 17:
		path.append(Vector2(0,4) + Vector2.from_angle(i*PI/16)*r)
	path.append(Vector2(-r,-7 if inner else -11))
	path.append(Vector2(-r*.54,-2 if inner else -5))
	return path


static var _outer := _tongue(false)
static var _inner := _tongue(true)


static func _fire(a, p: Vector2, radius: float, left: float, t: float) -> void:
	# A small spark grows off the tail, burns upright, then shrinks in place.
	var heat := smoothstep(0,.36,left) * (1-smoothstep(4.29,4.5,left))
	var size := radius/19.0 * (.29 + .71*heat)
	var flick := sin(t*13 + p.x*.053 + p.y*.065)
	var alpha := smoothstep(0,.14,left)
	var scarlet := Color(Color("fa4829"),alpha)
	a.draw_set_transform(p, flick*.09, Vector2(size,size*(1+.05*flick)))
	a.draw_colored_polygon(_outer,scarlet)
	a.draw_polyline(_outer,scarlet,1.0,true)
	a.draw_colored_polygon(_inner,Color(Color("ffcd4f"),alpha))
	a.draw_polyline(_inner,Color(Color("ffce54"),alpha*.68),.8,true)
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


# Two folded, counter-rotating paper pinwheels. The four gold tabs turn
# with the upper layer while the white center stays clear for the plane.
static func _spinner(a, p: Vector2, t: float) -> void:
	for layer in 2:
		var phase := t * 8.1 if layer else .78 - t * 5.4
		var scale := 1.0 if layer else .96
		var paper := NAVY if layer else SILVER
		for i in 4:
			a.draw_set_transform(p, phase+i*PI/2, Vector2.ONE*scale)
			_fold(a,[Vector2(-13,-9),Vector2(-11,-18),Vector2(-6,-26),
				Vector2(1,-32),Vector2(7,-35),Vector2(4,-26),Vector2(5,-20),
				Vector2(11,-12),Vector2(-2,-9)],paper)
	a.draw_set_transform(ZERO)
	a.disk(p,18.5,Color("54af51"))
	a.disk(p,15.8,WHITE)
	for i in 4:
		a.draw_set_transform(p, t*8.1+i*PI/2)
		_fold(a,[Vector2(-6,-17),Vector2(3,-18),Vector2(0,-12)], GOLD)
	a.draw_set_transform(ZERO)


# Broad golden head, a fork of folded paper at the tail and a red throat
# that narrows as the mouth shuts. The eye stays above the midline.
static func _fish(a, p: Vector2, heading: float, t: float) -> void:
	a.draw_set_transform(p,heading,Vector2(1,-1 if cos(heading)<0 else 1))
	var tail := sin(t*13)*3
	var bite := .5+.5*sin(t*18)
	var jaw := .04+.67*smoothstep(.05,.94,bite)
	var top := Vector2.from_angle(-jaw)*26
	var bottom := Vector2.from_angle(jaw)*26
	_fold(a,[Vector2(-32,-13+tail),Vector2(-14,0),Vector2(-32,13+tail),
		Vector2(-28,tail)],Color("f7a600"))
	var profile := [Vector2(1,0)]
	for i in 39:
		var side := Vector2.from_angle(lerpf(jaw,TAU-jaw,i/38.0))
		profile.append(side*Vector2(26,24))
	_fold(a,profile,Color("ffd014"))
	_fold(a,[Vector2(1,0),top*.89,Vector2(14,0),bottom*.89],Color("ed671b"))
	a.disk(Vector2(-2,-11),3.1,INK)
	a.disk(Vector2(-1,-12),.95,WHITE)
	a.draw_set_transform(ZERO)

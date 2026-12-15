extends RefCounted
## Travelling crests, proximity guard and folding fans. Positions in arena units.
## Resolve each crest over its swept segment so low frame rates cannot skip dots.
const BLUE=Color("2356db")
const ICE=Color("48d3ff")
const RED=Color("f0373b")
const ORANGE=Color("ff8426")
const GOLD=Color("ffc21b")
const INK=Color("222339")
const GREEN=Color("09be88")
var charge=0.0
var waves=[]
var fans=[]
var bonus_p:Vector2
var bonus_t=0.0
var fan_center:Vector2
var fan_hit=0.0

func activate(a,id:int,p:Vector2,heading:float):
	match id:
		30:
			charge=.8
		31:
			for i in 3:_send(p,-PI/2+i*TAU/3,31)
		32:
			a.coins+=11 # +1 from the shared pickup reward
			bonus_p=p
			bonus_t=1.0
		33:a.buffs[33]=999.0
		34:
			var q:Vector2=a.nearest(p)
			_send(p,heading if q==p else p.angle_to_point(q),34)
		35:
			fan_center=p
			a.buffs[35]=3.2*(1.35 if a.buffs.has(21) else 1.0)
			a.buffs.erase(21)

func _send(p:Vector2,angle:float,id:int):
	waves.append({"p":p,"v":Vector2.from_angle(angle),"kind":id,"age":0.0,"hit":false})

const Shell=preload("res://game/shell.gd")
var shell_age=0.0
var clouds_until=-1.0

func guard(a):
	if (a.shield<=0 and not a.buffs.has(33)) or a.buffs.has(14) or a.buffs.has(24) or a.safe>0:return
	var radius=18.36 if a.level==0 else 22.71
	if a.boss and a.boss.position.distance_squared_to(a.player)<pow(radius+a.boss.radius,2):
		_absorb(a)
		return
	for dot in a.dots:
		if dot.warm<=0 and a.player.distance_squared_to(dot.p)<pow(radius+dot.core,2):
			_absorb(a)
			return

func _absorb(a):
	if a.buffs.has(33):
		a.buffs.erase(33)
		break_shell(a)
	else:
		a._hurt()

func break_shell(a):
	var radius=81.0 if a.level==0 else 81.32
	a.safe=maxf(a.safe,.5 if a.level==0 else 1.)
	a.burst(a.player,radius,GREEN)
	a.pool(a.player,radius,2.4,33)
	clouds_until=a.elapsed+2.4
	a.sound.emit("shell_pop")

func clear_path(a):
	if clouds_until<=a.elapsed:return
	for area in a.pools:
		if area.kind!=33 or a.player.distance_squared_to(area.p)>pow(area.r+16,2):continue
		for i in range(a.dots.size()-1,-1,-1):
			var d=a.dots[i]
			if d.p.distance_squared_to(area.p)<pow(area.r+d.core,2):a.destroy(i)

func step(a,dt:float):
	bonus_t-=dt
	shell_age+=dt
	if charge>0:
		charge-=dt
		if charge<=0:
			_send(a.player,a.angle,30)
			a.sound.emit("pickup")
	for i in range(waves.size()-1,-1,-1):
		var w=waves[i]
		var v:Vector2=w.v
		var side=v.orthogonal()
		var start:Vector2=w.p
		var width=_width(w.kind)
		var speed=430 if w.kind==31 else 580
		w.age+=dt
		w.p+=v*speed*dt
		var split=false
		for j in range(a.dots.size()-1,-1,-1):
			var d=a.dots[j]
			var rel:Vector2=d.p-start
			if absf(rel.dot(side))>width+d.r:continue
			var depth=rel.dot(v)
			if depth < -d.r-6 or depth>speed*dt+6+d.r:continue
			a.destroy(j)
			split=true
		if a.boss and not w.hit:
			var r:Vector2=a.boss.position-w.p
			if absf(r.dot(side))<=width+a.boss.radius and absf(r.dot(v))<a.boss.radius+8:
				a.boss.hit(3)
				w.hit=true
				split=true
		if w.kind==34 and (split or w.age>=.27):
			_send(w.p,side.angle(),36)
			_send(w.p,-PI+side.angle(),36)
			a.burst(w.p,38,INK)
			waves.remove_at(i)
		elif not Rect2(-85,-85,570,790).has_point(w.p):
			waves.remove_at(i)
	fans.clear()
	if not a.buffs.has(35):return
	fan_hit-=dt
	for i in 2:
		var end=fan_center+Vector2.from_angle(-4.0*a.buffs[35]+PI*i)*129
		fans.append(end)
		for j in range(a.dots.size()-1,-1,-1):
			var dot=a.dots[j]
			var q=Geometry2D.get_closest_point_to_segment(dot.p,fan_center,end)
			if dot.p.distance_to(q)<dot.r+9:a.destroy(j)
		if a.boss and fan_hit<=0:
			var q=Geometry2D.get_closest_point_to_segment(a.boss.position,fan_center,end)
			if a.boss.position.distance_to(q)<a.boss.radius+9:
				a.boss.hit(1.7)
				fan_hit=.3

func _width(id:int)->float:
	return 62.0 if id==30 else (47.0 if id==31 else 10.0)

func draw(a):
	if charge>0:
		var dir=Vector2.from_angle(a.angle)
		var t=1-charge/.8
		a.draw_arc(a.player,31,-PI/2,-PI/2+maxf(.001,t)*TAU,60,BLUE,3,true)
		for i in 3:
			var q=a.player+dir*(39+14*i-9*t)
			var v=dir.orthogonal()*(11-2*i)
			a.path([q+v,q+dir*8,q-v],Color(BLUE,1-i*.25),4)
	for w in waves:
		var h=_width(w.kind)
		var p:Vector2=w.p
		var v:Vector2=w.v
		var side=v.orthogonal()*h
		if w.kind>=34:
			a.line(p,p-v*52,Color(INK,.16),16)
			a.line(p,p-v*35,INK,9)
			a.poly([p+v*11,p+side,p-v*6,p-side],INK)
			a.disk(p,3,GOLD)
			if w.kind==34:
				for sign_x in [-1,1]:
					var tip:Vector2=p+side*sign_x*2.7
					a.path([tip-side*sign_x+v*6,tip,tip-side*sign_x-v*6],INK,2.)
			continue
		_draw_crest(a, p, v, h, w.kind == 30, w.age)
	if bonus_t>0:
		for i in 7:
			var t=1-bonus_t
			var q=bonus_p+Vector2.from_angle(-PI*.8+i*PI*.1)*sin(t*PI)*64+Vector2.DOWN*t*t*85
			if bonus_t>.18:a.glyph("coin",q,.76)
		a.label("+12",bonus_p.x,bonus_p.y-40-24*(1-bonus_t),21,Color(INK,minf(1,4*bonus_t)),0,true)
	for tip in fans:
		var v=fan_center.direction_to(tip)
		for j in range(4,-1,-1):
			var p=fan_center+v.rotated(-.115*j)*(129-5*j)
			var n=fan_center.direction_to(p).orthogonal()*10
			a.poly([fan_center,p+n,p+v*5,p-n],Color(ORANGE if j%2==0 else GOLD,1-j*.15))
		a.line(fan_center,tip,INK,3)
		a.disk(tip,8.5,GOLD)
		a.ring(tip,9,INK,1.6)
	if not fans.is_empty():
		a.disk(fan_center,13,INK)
		a.disk(fan_center,7,GOLD)


# Local negative Y is the travel direction. The smooth leading edge is
# fixed at the contact line. Only the tail stretches out behind the wave.
static func _draw_crest(a, p: Vector2, v: Vector2, half: float, cold: bool, age: float) -> void:
	var length := clampf(age * (4.7 if cold else 3.65), .10, 1.0)
	var flutter := sin(age * 23) * 4 if a.view_motion else 0.0
	var size := Vector2(half, length)
	a.draw_set_transform(p, v.angle()+PI/2)
	if cold:
		# A rounded cap over offset ice teeth and a pale central cutout.
		_crest_layer(a, size, Color("1377ed"), 1.0, -8, 54, true, [
			Vector2(.91,81), Vector2(.76,65), Vector2(.64,99), Vector2(.49,84),
			Vector2(.31,115+flutter), Vector2(.15,99), Vector2(0,127-flutter),
			Vector2(-.19,101), Vector2(-.32,113), Vector2(-.53,81),
			Vector2(-.64,97-flutter), Vector2(-.78,63), Vector2(-.93,78)])
		_crest_layer(a, size, Color("48befc"), .93, -3, 50, true, [
			Vector2(.86,68), Vector2(.72,53), Vector2(.58,86), Vector2(.42,70),
			Vector2(.27,100), Vector2(.11,82), Vector2(-.04,109-flutter),
			Vector2(-.21,88), Vector2(-.29,98), Vector2(-.52,68),
			Vector2(-.61,81), Vector2(-.78,53), Vector2(-.88,64)])
		_crest_layer(a, size, Color("edfcff"), .83, 0, 49, true, [
			Vector2(.70,42), Vector2(.54,68), Vector2(.39,56),
			Vector2(.19,83), Vector2(.10,70), Vector2(-.05,93-flutter),
			Vector2(-.24,74), Vector2(-.28,81), Vector2(-.52,55),
			Vector2(-.59,64), Vector2(-.70,43)])
	else:
		# Three warm prongs converge toward the point of release.
		_crest_layer(a, size, Color("d64030"), 1.0, -7, 44, false, [
			Vector2(.73,36), Vector2(.51,84-flutter), Vector2(.29,65),
			Vector2(0,122+flutter), Vector2(-.29,65), Vector2(-.51,84+flutter),
			Vector2(-.73,36)])
		_crest_layer(a, size, Color("ff8926"), .88, -2, 42, false, [
			Vector2(.70,34), Vector2(.52,77-flutter), Vector2(.28,53),
			Vector2(0,96+flutter), Vector2(-.28,53), Vector2(-.52,77+flutter),
			Vector2(-.70,34)])
		_crest_layer(a, size, Color("ffe7ab"), .67, 7, 39, false, [
			Vector2(.53,35), Vector2(.43,56), Vector2(.26,44),
			Vector2(0,78+flutter), Vector2(-.26,44), Vector2(-.43,56),
			Vector2(-.53,35)])
	a.draw_set_transform(Vector2.ZERO)


static func _crest_layer(a, size: Vector2, color: Color, width: float, top: float, shoulder: float,
		round_cap: bool, tail: Array) -> void:
	var points := PackedVector2Array()
	var side := Vector2(-width, shoulder)
	var crown := Vector2(0, top)
	var c1 := Vector2(-width, lerpf(top, shoulder, .41 if round_cap else .71))
	var c2 := Vector2(-width * (.59 if round_cap else .24), top)
	for i in 13:
		points.append(side.bezier_interpolate(c1, c2, crown, i/12.0))
	for i in range(11, -1, -1):
		points.append(Vector2(-points[i].x, points[i].y))
	points.append_array(tail)
	for i in points.size(): points[i] *= size
	a.draw_colored_polygon(points, color)
	points.append(points[0])
	a.draw_polyline(points,Color(color,.65),.86,true)

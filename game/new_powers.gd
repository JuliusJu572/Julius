extends RefCounted
## Additional paper tools. Arena owns the buff clock, ink, pickup rewards and contact.
## Each tool has one slot. Repeated pickups restart it without accumulating emitters.
const DURATION := {39: 4.4, 41: 3.8, 45: 6.4, 46: 4.3, 52: 4.8, 53: 5.8}
const F := preload("res://game/feedback.gd")
const CENTER := Vector2(200, 310)
const PHOTO := Vector2(100, 60)
const CLOCK := .39
const REACH := 28.0
const HALF := 24.0
var boomerang := Vector2.ZERO
var pivot := Vector2.ZERO
var tip := Vector2.ZERO
var turn := 0.0
var return_time := 0.0
var drop := Vector2.ZERO
var dye := Color.WHITE
var drop_age := 0.0
var zipper := Vector2.ZERO
var zipped := false
var seed := Vector2.ZERO
var petals: Array = []
var blooms := 0
var sprout := 0.0
var thunder := 0.0
var bolt := Vector2.ZERO
var bubbles: Array = []
var shutter := 0.0
var frame := Rect2()
var twist := -1.0
var spool := Vector2.ZERO
var axis := Vector2.ZERO
var pins: Array[Vector2] = []
var previous := Vector2.ZERO
var remainder := 0.0
var ruler_tip := CENTER
var sampled := 0
var comets := 0
var target := Vector2.ZERO
var start := Vector2.ZERO
var fall := 0.0
var hit_cd := 0.0
var station := Vector2.ZERO
var train := -1.0
var ball := Vector2.ZERO
var roll := Vector2.ZERO
var snow := 0.0
var toast := Vector2.ZERO
var squeeze := 0.0
var garden := Vector2.ZERO
var flight := -1.0
var signal_time := 0.0
var stopped := false
var prize := 0.0
var earned_at := Vector2.ZERO


func activate(a, id: int, p: Vector2, scale_t: float) -> void:
	if DURATION.has(id):
		a.buffs.erase(21)
		a.buffs[id] = DURATION[id] * scale_t
	match id:
		36:
			boomerang = p
			pivot = p
			tip = (p + Vector2.from_angle(a.angle) * 186).clamp(Vector2(12,12),Vector2(388,608))
			turn = .50
			return_time = .62
		37:
			drop = p
			drop_age = .68
			sampled = 0
			var closest := INF
			for d in a.dots:
				if not _sample(d): continue
				var distance := p.distance_squared_to(d.p)
				if distance < closest:
					closest = distance
					dye = d.get("logical_color",d.col)
			if is_inf(closest):
				drop_age = 0.
				return
			for j in range(a.dots.size()-1, -1, -1):
				var d = a.dots[j]
				if _sample(d) and d.get("logical_color",d.col) == dye:
					sampled += 1
					a.destroy(j)
		38:
			zipper = Vector2(clampf(p.x, 12, 388), 620)
			zipped = true
		40:
			petals.clear()
			seed = p
			blooms = 5
			sprout = 0.0
		41:
			thunder = 0.0
		42:
			bubbles.clear()
			var x := clampf(p.x, 52, 348)
			for i in range(-1, 2):
				var q := Vector2(x + 38*i, clampf(p.y + 25*absi(i), 84, 600))
				bubbles.append({"p":q, "phase":i * 2.1, "age":0.0})
		43:
			shutter = .44
			frame = Rect2(p.clamp(PHOTO, 2*CENTER - PHOTO) - PHOTO, 2*PHOTO)
			for j in range(a.dots.size()-1, -1, -1):
				if frame.has_point(a.dots[j].p): a.destroy(j)
			if a.boss and frame.has_point(a.boss.position): a.boss.hit(2)
		44:
			twist = 0.0
			spool = p
			axis = Vector2.from_angle(a.angle)
		45:
			pins.assign([p])
			previous = a.player
			remainder = 0.
		46:ruler_tip = a.player
		47:
			comets = 3
			_aim(a)
		48:
			station = p
			train = 0.0
		49:
			ball = p
			snow = 12.0
			roll = p.direction_to(a.nearest(p))
			if roll == Vector2.ZERO: roll = Vector2.from_angle(a.angle)
		50:
			toast = p.clamp(Vector2(60,119),Vector2(340,501))
			squeeze = 1.0
		51:
			garden = p.clamp(Vector2(96,109),Vector2(304,539))
			flight = 0.0
		52:
			signal_time = 0.0
		53:
			prize = 0.0


static func _sample(d:Dictionary)->bool:
	return d.warm<=0 and d.ttl>0 and not d.has("source") and not d.get("exiting",false) \
			and not d.get("unclearable",false) and Rect2(0,0,400,620).has_point(d.p)


func break_path(a):
	ruler_tip = a.player
	previous = a.player
	remainder = 0.
	if return_time>0 and turn<=0:
		# Do not bridge a portal with a damaging return stroke.
		return_time = 0.


# Resolve the same 4-unit samples that the aircraft contacts use. Residual
# arclength belongs to the path, not the frame or input event that sent it.
func stroke(a):
	if a.buffs.has(45):
		var delta:Vector2=a.player-previous
		var length:=delta.length()
		var along:=54.-remainder
		while along<=length+.0001:
			if pins.size() == 5:pins.pop_front()
			pins.append(previous+delta.normalized()*along)
			along+=54.
		remainder=maxf(0.,length+54.-along)
		previous=a.player
	if a.buffs.has(46):
		var half_width:float=6.*a.area_factor
		for i in range(a.dots.size()-1,-1,-1):
			var d=a.dots[i]
			if _ruler_touches(d.p,ruler_tip,a.player,half_width+d.r):a.destroy(i)
		if a.boss and hit_cd<=0 and _ruler_touches(a.boss.position,ruler_tip,a.player,half_width+a.boss.radius):
			a.boss.hit(1.6)
			hit_cd=.32
		ruler_tip=a.player


# The short arm sweeps a trapezoid (two triangles when crossing the axis).
# The long arm stays on x=200. Include round caps at intermediate tip positions.
static func _ruler_touches(p:Vector2,u:Vector2,v:Vector2,r:float)->bool:
	var lo:=minf(CENTER.y,minf(u.y,v.y))
	var hi:=maxf(CENTER.y,maxf(u.y,v.y))
	if p.y<lo-r or p.y>hi+r or p.x<minf(CENTER.x,minf(u.x,v.x))-r or p.x>maxf(CENTER.x,maxf(u.x,v.x))+r:return false
	if p.distance_squared_to(Vector2(CENTER.x,clampf(p.y,lo,hi)))<=r*r:return true
	if u.y!=v.y:
		var fraction:=(p.y-u.y)/(v.y-u.y)
		if fraction>=0. and fraction<=1. and (p.x-CENTER.x)*(p.x-lerpf(u.x,v.x,fraction))<=0:return true
	if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,Vector2(CENTER.x,v.y),v))<=r*r:return true
	if u==v:return false
	if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,Vector2(CENTER.x,u.y),u))<=r*r:return true
	return p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,u,v))<=r*r


# Collision and art share the same two endpoints. The arena calls erase_ahead
# on intermediate touch samples too, before the aircraft catches up to the tool.
func erase_ahead(a) -> void:
	var v := Vector2.from_angle(a.angle)
	var c: Vector2 = a.player + v*REACH
	var n := v.orthogonal()*HALF
	_sweep(a, c-n, c+n, 8.0)


func _sweep(a, u: Vector2, v: Vector2, width: float) -> void:
	var path := v-u
	var den := maxf(.0001, path.length_squared())
	var w: float = width*a.area_factor
	for j in range(a.dots.size()-1, -1, -1):
		var d = a.dots[j]
		var offset: Vector2 = d.p-u
		var r: float = w+d.r
		if (offset - path * clampf(offset.dot(path)/den, 0, 1)).length_squared() < r*r:
			a.destroy(j)
	if a.boss and hit_cd <= 0:
		var offset: Vector2 = a.boss.position-u
		if (offset - path * clampf(offset.dot(path)/den, 0, 1)).length() < w + a.boss.radius:
			a.boss.hit(1.6)
			hit_cd = .32


func _touch(a, p: Vector2, r: float) -> bool:
	if a.boss and a.boss.position.distance_to(p) <= a.boss.radius + r: return true
	for d in a.dots:
		var size: float = d.r+r
		if p.distance_squared_to(d.p) < size*size: return true
	return false


static func nearest(a,p:Vector2)->Vector2:
	var best:=Vector2.INF
	var distance:=INF
	for d in a.dots:
		if not _sample(d):continue
		var r:=p.distance_squared_to(d.p)
		if r<distance:
			best=d.p
			distance=r
	return best


func _aim(a) -> void:
	target = a.nearest(a.player)
	start = target + Vector2(148 if target.x < 200 else -148, -212)
	fall = CLOCK


func _helix(at: float, side: float) -> Vector2:
	return spool + axis*at + axis.orthogonal() * (side*34*sin(at*.036))


# Three cars share a rail through the actual pickup. The nearest edge is
# the entrance. A later car can catch an arrival missed by the locomotive.
func _rail(x: float) -> Vector2:
	return Vector2(x,clampf(station.y+34*sin((x-station.x)*PI/137),11,609))


func _car(at: float, i: int) -> Vector2:
	var x := at-20-34*i
	return _rail(x if station.x<=200 else 400-x)


func _bread(u: float) -> float:
	return 8+99*(1-smoothstep(0,.86,1-u))


func _wing(t: float, side: float) -> Vector2:
	var upper := t<.5
	var bend := sin(TAU*t)
	var width := (92 if upper else 68)*absf(bend)
	var height := (-90 if upper else 66)*sin(PI*t*2)*sin(PI*t*2)
	# A loop needs two different paths between wing root and wing tip.
	return garden+Vector2(width*side,height+25*sin(2*TAU*t))


func _lights(a, dt: float) -> void:
	var red: bool = a.buffs.has(52) and fposmod(signal_time,1.6)<1.0
	signal_time += dt
	if not red and not stopped: return
	stopped = red
	for d in a.dots:
		if red:
			if d.kind not in [1,5] or d.has("formation") or d.has("source") or d.has("volley"): continue
			if d.has("halted") or d.warm>0 or d.has("formation_id") or d.get("owner_boss_id",0): continue
			d.halted = d.v
			d.cruise = d.speed
			d.speed = 0.0
		elif d.has("halted"):
			d.v = d.halted
			d.speed = d.cruise
			d.erase("halted")


func step(a, dt: float) -> void:
	hit_cd -= dt
	drop_age -= dt
	shutter -= dt
	if return_time > 0:
		var old := boomerang
		if turn > 0:
			turn = maxf(0, turn-dt)
			var t := 1.0-turn*2.0
			boomerang = pivot.lerp(tip, sin(t*PI/2)) + pivot.direction_to(tip).orthogonal()*sin(t*PI)*24
		else:
			# The return leg ends at the current finger position, even after a turn.
			boomerang = boomerang.lerp(a.player, minf(1, dt/return_time))
			return_time -= dt
		_sweep(a, old, boomerang, 16)
	if zipped:
		var last := zipper
		zipper.y -= 620*dt
		_sweep(a, last, zipper, 28)
		zipped = zipper.y > -12
	if a.buffs.has(39): erase_ahead(a)
	for i in range(petals.size()-1, -1, -1):
		petals[i].age += dt
		if petals[i].age > .4: petals.remove_at(i)
	if blooms > 0:
		sprout -= dt
		if sprout <= 0:
			sprout += .21
			var q: Vector2 = nearest(a,seed)
			if q.is_finite():
				petals.append({"p":q, "age":0.0, "from":seed})
				a.burst(q, 30, F.GREEN)
				seed = q
				blooms -= 1
			else: blooms=0
	if a.buffs.has(41):
		thunder -= dt
		if thunder <= 0:
			thunder += .90
			bolt = a.nearest(a.player)
			_sweep(a, Vector2(bolt.x, 0), bolt, 6)
			a.burst(bolt, 28, F.AMBER)
	for i in range(bubbles.size()-1, -1, -1):
		var bubble = bubbles[i]
		bubble.age += dt
		bubble.p += Vector2(42*cos(bubble.age*5 + bubble.phase), -143)*dt
		if _touch(a, bubble.p, 16) or bubble.p.y <= 15 or bubble.age >= 3.2:
			a.burst(bubble.p, 49, F.ICE)
			bubbles.remove_at(i)
	if twist >= 0:
		var old := twist
		twist += 390*dt
		for side in [-1.0, 1.0]:
			_sweep(a, _helix(old, side), _helix(twist, side), 11)
		if not Rect2(-50,-50,500,720).has_point(spool + axis*twist): twist = -1
	if a.buffs.has(45) or a.buffs.has(46):stroke(a)
	if a.buffs.has(45):
		for i in range(pins.size()-1, -1, -1):
			if _touch(a, pins[i], 19):
				a.burst(pins[i], 54, F.RED)
				pins.remove_at(i)
	elif not pins.is_empty():
		pins.clear()
	if comets > 0:
		fall -= dt
		if fall <= 0:
			a.burst(target, 63, F.RED)
			comets -= 1
			if comets > 0: _aim(a)
	if train>=0:
		var previous_train := train
		train += 261*dt
		for i in 3: _sweep(a,_car(previous_train,i),_car(train,i),12)
		if train>508: train = -1
	if snow>0:
		var from := ball
		var before: int = a.kills
		ball += roll*244*dt
		_sweep(a,from,ball,snow)
		snow = minf(37,snow+2.5*(a.kills-before))
		if not Rect2(-38,-38,476,696).has_point(ball): snow = 0
	if squeeze>0:
		var before := _bread(squeeze)
		squeeze = maxf(0,squeeze-dt)
		var after := _bread(squeeze)
		var edge := Vector2(51,0)
		for side in [-1,1]:
			var p := toast + Vector2(0,side*(before+after)*.5)
			_sweep(a,p-edge,p+edge,9+(before-after)*.5)
	if flight>=0:
		var end := minf(1,flight+dt/1.8)
		# Subdivide the curved path when a long frame crosses a turn.
		while flight<end:
			var next := minf(end,flight+.02)
			for side in [-1,1]: _sweep(a,_wing(flight,side),_wing(next,side),12)
			flight = next
		if flight>=1: flight = -1
	if a.buffs.has(52) or stopped: _lights(a,dt)
	prize -= dt

func crown(a, at:Vector2):
	earned_at=at
	prize=.45
	a.coins+=1
	a.burst(earned_at,52,F.AMBER)


func draw(a) -> void:
	if return_time > 0:
		var v := Vector2.from_angle(a.elapsed * 18 if a.view_motion else -.7)
		var n := v.orthogonal()
		var q := boomerang - v*7
		var edge := [q + n*17, boomerang + v*8, q - n*17]
		a.path(edge, Color.WHITE, 10)
		a.path(edge, F.INK, 7)
		a.path(edge, F.AMBER, 4)
		for s in [-1,1]: a.line(q+n*17*s, q+n*12*s+v*4.5, F.RED, 6)
	if drop_age > 0:
		var t := minf(1.,drop_age/.52)
		var q := (drop + Vector2.UP * (47-30*t)).clamp(Vector2(16,20),Vector2(351,602))
		a.disk(q, 13, Color(Color.WHITE, t))
		a.disk(q, 10, Color(dye, t))
		a.poly([q+Vector2(-8,-5), q+Vector2(0,-17), q+Vector2(8,-5)], Color(dye, t))
		a.disk(q+Vector2(-3,-3), 2.6, Color(Color.WHITE, t))
		a.label("×"+str(sampled),q.x+28,q.y,14,Color(F.INK,t),0,true)
	if zipped:
		for side in [-1,1]:
			var rail := zipper + Vector2(side*22, 53)
			a.line(zipper, rail, F.BLUE, 4)
			a.line(rail, rail+Vector2.DOWN*22, Color(F.BLUE,.38), 4)
			for j in 5:
				var q := zipper + Vector2(0, -12-10*j-(4 if side < 0 else 0))
				a.line(q, q+Vector2(7*side,0), F.INK, 3)
		a.box(Rect2(zipper - Vector2(8,12),Vector2(16,25)), F.BLUE, 4, 2, Color.WHITE)
		a.line(zipper, zipper+Vector2.DOWN*12, Color.WHITE, 4)
	if a.buffs.has(39):
		var v := Vector2.from_angle(a.angle)
		a.draw_set_transform(a.player + v*REACH, a.angle+PI/2)
		a.box(Rect2(-HALF-4,-8,2*HALF+8,16), F.PINK, 5, 1.8, F.INK)
		a.draw_rect(Rect2(-12,-7,24,14), Color.WHITE)
		a.draw_rect(Rect2(-8,-7,16,14), F.INK)
		a.draw_set_transform(Vector2.ZERO)
	for flower in petals:
		var t: float = flower.age/.4
		var p: Vector2 = flower.p
		a.line(flower.from,p,Color(F.GREEN, .74*(1-t)), 2)
		for i in 5:
			var v := Vector2.from_angle(i*TAU/5 + t*.6)
			a.disk(p+v*(6+16*t), 6, Color(F.PINK, 1-t))
		a.disk(p,5,Color(F.AMBER,1-t))
	if a.buffs.has(41) and thunder > .53:
		var c := clampf((thunder-.53)*4,0,1)
		var path := [Vector2(bolt.x,0)]
		for i in range(1,6): path.append(Vector2(bolt.x+(-5 if i%2 else 5), bolt.y*i/6.0))
		path.append(bolt)
		a.path(path, Color(F.INK,c), 6)
		a.path(path, Color(F.AMBER,c), 3.2)
		a.sparkle(bolt, 17, Color(F.AMBER,c))
		var cloud := Vector2(bolt.x,clampf(bolt.y-67,20,598))
		for offset in [Vector2(-10,1),Vector2(0,-4),Vector2(11,1)]:
			a.disk(cloud+offset,9,Color(F.INK,c))
		a.poly([cloud+Vector2(-6,0),cloud+Vector2(7,-4),cloud+Vector2(-3,14)],Color(F.AMBER,c))
	for b in bubbles:
		a.draw_rect(Rect2(b.p+Vector2(-3,15),Vector2(6,6)),F.ICE)
		a.disk(b.p, 16, Color(F.ICE, .11))
		a.ring(b.p, 16, Color.WHITE, 4.8)
		a.ring(b.p, 16, F.ICE, 2.6)
		a.draw_arc(b.p, 11, -2.7, -1.7, 10, F.BLUE, 2.1, true)
	if shutter > 0:
		var f := minf(1, shutter*5)
		a.draw_rect(frame,Color(F.INK, .065*f))
		for i in 4:
			var s := Vector2(-1 if i%2 else 1, -1 if i<2 else 1)
			var q := frame.get_center()+s*PHOTO
			var path := [q-Vector2(s.x*22,0), q, q-Vector2(0,s.y*22)]
			a.path(path, Color(Color.WHITE,f),6)
			a.path(path, Color(F.INK,f),3.4)
	if twist >= 0:
		for side in [-1.0,1.0]:
			var ink := F.VIOLET if side<0 else F.ICE
			for i in 10:
				var at := twist - i*8
				if at <= 0: break
				var c := 1.0-i*.092
				a.line(_helix(at,side), _helix(maxf(0, at-8),side), Color(ink,c), 6*c)
			var p := _helix(twist,side)
			a.disk(p,10,Color.WHITE)
			a.disk(p,8,ink)
			a.sparkle(p,6,Color.WHITE)
	for pin in pins:
		a.ring(pin,19,Color(F.RED,.35),1.3)
		a.line(pin, pin+Vector2(8,-10), F.INK, 3)
		a.disk(pin+Vector2(8,-10),7,Color.WHITE)
		a.disk(pin+Vector2(8,-10),5.7,F.RED)
		a.disk(pin+Vector2(7,-12),1.9,Color.WHITE)
	if a.buffs.has(46):
		var corner := Vector2(CENTER.x, a.player.y)
		for end in [CENTER, a.player]:
			if end == corner: continue
			var dir := corner.direction_to(end)
			a.line(corner,end,Color(F.BLUE,.22),12*a.area_factor)
			a.line(corner,end,F.BLUE,8)
			for i in range(10, int(corner.distance_to(end)), 12):
				var q := corner + dir*i
				a.line(q,q+dir.orthogonal()*3,Color.WHITE,1.5)
		for k in [CENTER,corner]:
			a.disk(k, 7, F.INK)
			a.disk(k, 3.5, F.AMBER)
	if comets > 0:
		var dir := start.direction_to(target)
		var p := start.lerp(target, 1.0-fall/CLOCK)
		var n := dir.orthogonal()*10
		a.sparkle(target, 10+15*fall/CLOCK,F.AMBER)
		a.sparkle(target, 5+6*fall/CLOCK,F.INK)
		a.poly([p+n,p-n,p-dir*82], F.RED)
		a.disk(p, 10, F.RED)
		a.poly([p+n*.62,p-n*.62,p-dir*39], F.AMBER)
		a.disk(p, 6, F.AMBER)
	if train>=0: _draw_train(a)
	if snow>0:
		var tilt: float = 2*PI*a.elapsed if a.view_motion else -.3
		a.draw_set_transform(ball,tilt,Vector2.ONE*snow)
		a.disk(Vector2.ZERO,1.03,Color.WHITE)
		a.ring(Vector2.ZERO,.96,F.ICE,2.4/snow)
		a.draw_arc(Vector2.ZERO,.74,.25,2.45,18,Color("a5e4ff"),2.8/snow,true)
		for side in [-1,1]: a.disk(Vector2(.32*side,-.23),.105,F.INK)
		a.poly([Vector2(-.16,-.05),Vector2(.49,.08),Vector2(-.16,.21)],F.AMBER)
		a.draw_set_transform(Vector2.ZERO)
	if squeeze>0:
		for side in [-1,1]:
			var at := toast+Vector2(0,side*_bread(squeeze))
			a.box(Rect2(at-Vector2(55,10),Vector2(110,20)), Color("ffd47f"),9,2,Color("d87522"))
			var inside := at-Vector2(0,7*side)
			a.line(inside-Vector2(49,0),inside+Vector2(49,0),F.GREEN if side<0 else F.RED,4)
			for i in range(-2,3):
				var q := at+Vector2(i*19,i%2*3)
				a.line(q-Vector2(2,1),q+Vector2(2,1),Color.WHITE,2)
	if flight>=0:
		for side in [-1,1]:
			var tint := F.VIOLET if side<0 else F.PINK
			var q := _wing(flight,side)
			if flight>.001:
				var path := []
				for j in range(ceilf(flight*62)): path.append(_wing(j/62.,side))
				path.append(q)
				a.path(path,Color(tint,.35),2.5)
			var heading := (_wing(minf(1,flight+.01),side)-_wing(maxf(0,flight-.01),side)).angle()
			var flap := .85+.15*cos(flight*48) if a.view_motion else 1.0
			a.draw_set_transform(q,heading,Vector2(1,flap))
			for sign_y in [-1,1]:
				var y: int = sign_y*12
				a.poly([Vector2(0,0),Vector2(9,y),Vector2(-2,y*.82),Vector2(-8,y*.5)],tint)
				a.poly([Vector2(0,0),Vector2(-2,y*.82),Vector2(-8,y*.5)],tint.darkened(.28))
			a.line(Vector2(-6,0),Vector2(5,0),F.INK,2.4)
			a.draw_set_transform(Vector2.ZERO)
	if a.buffs.has(52):
		var light: Vector2 = a.player+Vector2(27 if a.player.x<42 else -27,0)
		a.box(Rect2(light-Vector2(7,14),Vector2(14,28)),F.INK,5,1.2,Color.WHITE)
		a.disk(light-Vector2(0,6),4.3,F.RED if stopped else Color("5d4857"))
		a.disk(light+Vector2(0,6),4.3,Color("475464") if stopped else F.GREEN)
	if a.buffs.has(53):
		var at: Vector2 = a.player+Vector2(0,24 if a.player.y<36 else -24)
		a.draw_set_transform(at,0)
		var crown := [Vector2(-12,-5),Vector2(-5,0),Vector2(0,-9),
			Vector2(5,0),Vector2(12,-5),Vector2(8,6),Vector2(-8,6)]
		a.poly(crown,F.AMBER)
		crown.append(crown.front())
		a.path(crown,F.INK,1.5)
		a.disk(Vector2(0,1),2.3,F.RED)
		a.draw_set_transform(Vector2.ZERO)
	if prize>0 and a.view_motion:
		a.glyph("coin",earned_at+Vector2(0,-42-(.45-prize)*66),.8)


func _draw_train(a) -> void:
	var forward := 1.0 if station.x<=200 else -1.0
	for j in 20:
		var q := _rail(20*j)
		var end := _rail(20*j+9)
		a.line(q,end,Color(F.BLUE,.42),1.8)
	for i in range(2,-1,-1):
		var q := _car(train,i)
		if q.x < -20 or q.x > 420: continue
		var heading := q.angle_to_point(_rail(q.x+6))
		a.draw_set_transform(q,heading,Vector2(forward,1))
		a.box(Rect2(-15,-9,30,17),F.BLUE if i==0 else F.ICE,4,1.5,F.INK)
		a.poly([Vector2(-11,-5),Vector2(8,0),Vector2(-11,4),Vector2(-6,0)],Color.WHITE)
		if i==0:
			a.box(Rect2(-14,-17,15,15),F.BLUE,3,1.5,F.INK)
			a.box(Rect2(-11,-14,9,8),Color.WHITE,2)
			a.line(Vector2(9,-9),Vector2(9,-15),F.INK,5)
			a.line(Vector2(5,-15),Vector2(13,-15),F.INK,3)
			a.disk(Vector2(12,-2),3,F.AMBER)
		for x in [-8,8]:
			if i>0: a.box(Rect2(x-4,-5,8,7),Color.WHITE,1)
			a.disk(Vector2(x,8),4.8,F.INK)
			a.disk(Vector2(x,8),2,F.AMBER)
		a.draw_set_transform(Vector2.ZERO)

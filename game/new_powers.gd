extends RefCounted
## Additional paper tools. Arena owns the buff clock, ink, pickup rewards and contact.
## Each tool has one slot. Repeated pickups restart it without accumulating emitters.
const ITEMS := [
	["回旋镖", "朝机头飞出，再追着你回来"],
	["滴管", "吸走最近彩点和全场同色点"],
	["拉链", "沿拾取位置从下往上拉开通道"],
	["橡皮", "用机头前的橡皮擦出一条路"],
	["花种", "从最近的彩点开始，接力开五朵花"],
	["雷云", "连续落雷，劈向离你最近的彩点"],
	["泡泡", "三颗气泡向上飘，碰到彩点就爆开"],
	["快照", "按下快门，清空取景框内的彩点"],
	["双螺旋", "两条交织的彩带沿机头飞出"],
	["图钉", "沿途钉下图钉，彩点靠近就爆开"],
	["折尺", "拖动飞机，用连到纸心的折尺清场"],
	["彗星", "三颗彗星依次砸向附近彩点"]
]
const DURATION := {39: 4.4, 41: 3.8, 45: 6.4, 46: 4.3}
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
var comets := 0
var target := Vector2.ZERO
var start := Vector2.ZERO
var fall := 0.0
var hit_cd := 0.0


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
			drop_age = .48
			dye = F.PINK
			if a.dots.is_empty(): return
			var q: Vector2 = a.nearest(p)
			for d in a.dots:
				if d.p == q:
					dye = d.col
					break
			for j in range(a.dots.size()-1, -1, -1):
				if a.dots[j].col == dye: a.destroy(j)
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
			previous = p
		47:
			comets = 3
			_aim(a)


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


func _aim(a) -> void:
	target = a.nearest(a.player)
	start = target + Vector2(148 if target.x < 200 else -148, -212)
	fall = CLOCK


func _helix(at: float, side: float) -> Vector2:
	return spool + axis*at + axis.orthogonal() * (side*34*sin(at*.036))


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
			var q: Vector2 = a.nearest(seed)
			petals.append({"p":q, "age":0.0, "from":seed})
			a.burst(q, 30, F.GREEN)
			seed = q
			blooms -= 1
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
	if a.buffs.has(45):
		if previous.distance_to(a.player) >= 54:
			if pins.size() == 5: pins.pop_front()
			pins.append(a.player)
			previous = a.player
		for i in range(pins.size()-1, -1, -1):
			if _touch(a, pins[i], 19):
				a.burst(pins[i], 54, F.RED)
				pins.remove_at(i)
	elif not pins.is_empty():
		pins.clear()
	if a.buffs.has(46):
		var corner := Vector2(CENTER.x, a.player.y)
		_sweep(a, CENTER, corner, 6)
		_sweep(a, corner, a.player, 6)
	if comets > 0:
		fall -= dt
		if fall <= 0:
			a.burst(target, 63, F.RED)
			comets -= 1
			if comets > 0: _aim(a)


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
		var t := drop_age/.48
		var q := drop + Vector2.UP * (47-30*t)
		a.disk(q, 13, Color(Color.WHITE, t))
		a.disk(q, 10, Color(dye, t))
		a.poly([q+Vector2(-8,-5), q+Vector2(0,-17), q+Vector2(8,-5)], Color(dye, t))
		a.disk(q+Vector2(-3,-3), 2.6, Color(Color.WHITE, t))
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
	for b in bubbles:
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
			a.line(corner,end,Color.WHITE,11)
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
		a.ring(target, 10+22*fall/CLOCK, F.RED, 1.6)
		a.poly([p+n,p-n,p-dir*82], F.RED)
		a.disk(p, 10, F.RED)
		a.poly([p+n*.62,p-n*.62,p-dir*39], F.AMBER)
		a.disk(p, 6, F.AMBER)

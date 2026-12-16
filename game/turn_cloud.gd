extends RefCounted
## The first spark points to a nearby dot. Subsequent flashes come from
## steering a real corner. All contacts happen once, before the ink fades.
const F := preload("res://game/feedback.gd")
const FIELD := Rect2(0,0,400,620)
const RUN := 36.
const TURN := 70. * PI / 180.
const OUTBOUND := 8.
const RECOVERY := .56
const RANGE := 92.
const MAX_HOPS := 5
const BOSS_CAP := 3.
const FADE := .28
const OFFSETS := [Vector2(-23,-24),Vector2(23,-24),Vector2(-23,24),Vector2(23,24)]

var bolt := Vector2.INF
var links := PackedVector2Array()
var chains := 0
var ready := false
var charge := 0.
var cooldown := 0.
var boss_damage := 0.
var _budget := 3
var _start := Vector2.ZERO
var _corner := Vector2.ZERO
var _incoming := Vector2.UP
var _last := Vector2.ZERO
var _slot := 0
var _epoch := -1
var _flash := 0.


func start(a):
	chains=0
	boss_damage=0.
	_budget=4 if a.buffs[41]>3.81 else 3
	cooldown=0.
	break_path(a)
	_fire(a,a.player,true)


func break_path(a):
	_start=a.player
	_last=a.player
	_corner=a.player
	_epoch=a.motion_epoch
	ready=false
	charge=0.


func stroke(a):
	if not a.buffs.has(41) or chains>=_budget:return
	if _epoch!=a.motion_epoch or a.warped or a.buffs.has(24) or cooldown>0:
		break_path(a)
		return
	var p:Vector2=a.player
	_last=p
	if not ready:
		# Net progress, not cumulative jitter. A retraced stroke cannot
		# accumulate 36 units by wobbling over the same two pixels.
		charge=minf(RUN,_start.distance_to(p))
		if charge+.0001<RUN:return
		_incoming=_start.direction_to(p)
		_corner=p
		ready=true
		return
	var leg:=p-_corner
	if leg.is_zero_approx():return
	if absf(_incoming.angle_to(leg))+.00001<TURN:
		_corner=p
		return
	# Keep the bend at the original corner until the outbound leg is
	# long enough to distinguish it from an accidental finger tremor.
	if leg.length_squared()+.0001<OUTBOUND*OUTBOUND:return
	_fire(a,_corner,false)
	chains+=1
	cooldown=RECOVERY
	break_path(a)


static func _nearest(a,p:Vector2,reach:float)->int:
	var best:=-1
	var dist:=reach*reach
	for i in a.dots.size():
		var d:Dictionary=a.dots[i]
		if d.warm>0 or d.ttl<=0 or d.has("source") or d.get("unclearable",false) or d.get("exiting",false):continue
		var sq:=p.distance_squared_to(d.p)
		if sq>dist or not FIELD.has_point(d.p):continue
		if sq==dist and best>=0 and d.entity_id>a.dots[best].entity_id:continue
		dist=sq
		best=i
	return best


func _fire(a,origin:Vector2,guide:bool):
	links=PackedVector2Array([origin])
	bolt=Vector2.INF
	var before:int=a.kills
	var p:=origin
	var body:=false
	for i in (1 if guide else MAX_HOPS):
		var index:=_nearest(a,p,96. if guide else RANGE)
		if index<0:break
		bolt=a.dots[index].p
		links.append(bolt)
		if not guide and a.boss and not body:
			var near:=Geometry2D.get_closest_point_to_segment(a.boss.position,p,bolt)
			body=near.distance_to(a.boss.position)<=a.boss.radius+2.
		p=bolt
		a.destroy(index)
	# One boss contact per genuine turn, however many links cross the
	# body. The initial pointer cannot deal a second pickup reward.
	if not guide and a.boss and a.boss.hp>0 and boss_damage<BOSS_CAP:
		if not body and links.size()<=MAX_HOPS:
			var edge:Vector2=a.boss.position.move_toward(p,a.boss.radius)
			if p.distance_to(edge)<=RANGE:
				links.append(edge)
				body=true
		if body:
			boss_damage+=1.
			a.boss.hit(1.)
	a._impact(before)
	_flash=FADE if links.size()>1 or not guide else 0.


func step(a,dt:float):
	cooldown=maxf(0.,cooldown-dt)
	_flash=maxf(0.,_flash-dt)
	if _flash<=0 and not links.is_empty():links.clear()
	if _epoch>=0 and not a.buffs.has(41):
		break_path(a)
		_epoch=-1
	elif _epoch>=0 and a.player!=_last:
		# Scripted travel (including a charged rush) bypasses stroke().
		# Never count that gap on the next real finger movement.
		break_path(a)


func _site(a)->Vector2:
	# Stick to the same corner until an actual hazard occupies it.
	for j in OFFSETS.size():
		var slot:=(_slot+j)%OFFSETS.size()
		var p:Vector2=a.player+OFFSETS[slot]
		if not Rect2(15,13,370,594).has_point(p):continue
		if a.boss and p.distance_to(a.boss.position)<a.boss.radius+18:continue
		var open:=true
		for d in a.dots:
			if p.distance_squared_to(d.p)<22*22:
				open=false
				break
		if not open:continue
		for item in a.items:
			if p.distance_squared_to(item.p)<33*33:
				open=false
				break
		if not open:continue
		_slot=slot
		return p
	return Vector2.INF


func _cloud(a):
	if ready:
		# Keep the two turn cues even when all four corners are occupied.
		for side in [-1.,1.]:
			var d:Vector2=_incoming.orthogonal()*side
			var bend:Vector2=a.player+d*18.
			a.path([bend-d*4-_incoming*3,bend,bend-d*4+_incoming*3],F.AMBER,2.)
	var p:=_site(a)
	if not p.is_finite():return
	var fill:=F.AMBER if ready else F.INK
	var ink:=F.INK if ready else Color.WHITE
	for size in [1.6,0.]:
		var col:Color=Color.WHITE if size>0 else fill
		a.disk(p+Vector2(-7,1),5.+size,col)
		a.disk(p+Vector2(-1,-2),7.+size,col)
		a.disk(p+Vector2(7,1),5.+size,col)
		a.line(p+Vector2(-7,3),p+Vector2(7,3),col,6.+2.*size)
	a.poly([p+Vector2(1,-7),p+Vector2(-5,1),p+Vector2(-1,1),p+Vector2(-2,6),
			p+Vector2(5,-2),p+Vector2(1,-2)],ink)
	if not ready and cooldown<=0 and charge>0:
		a.line(p+Vector2(-8,9),p+Vector2(8,9),Color(F.INK,.23),2.)
		a.line(p+Vector2(-8,9),p+Vector2(-8+16*charge/RUN,9),F.AMBER,2.)


func draw(a):
	if a.buffs.has(41) and chains<_budget and not a.buffs.has(24):_cloud(a)
	if _flash<=0 or links.is_empty():return
	var alpha:=smoothstep(0.,.16,_flash)
	for i in range(1,links.size()):
		var p:=links[i-1]
		var q:=links[i]
		if p.distance_squared_to(q)<4.:continue
		var offset:=p.direction_to(q).orthogonal()*minf(6.,p.distance_to(q)*.12)*(1. if i%2 else -1.)
		var shape:=[p,p.lerp(q,.48)+offset,p.lerp(q,.43)-offset,q]
		a.path(shape,Color(Color.WHITE,alpha),6.)
		a.path(shape,Color(F.INK,alpha),4.)
		a.path(shape,Color(F.AMBER,alpha),2.)
		if a.view_motion:a.sparkle(q,4.+4.*alpha,Color(F.AMBER,alpha))
	a.sparkle(links[0],8.,Color(F.AMBER,alpha))

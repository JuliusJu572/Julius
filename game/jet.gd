extends RefCounted
## A single launch. The charge follows the *flown* heading, never the touch
## position. The exact same clipped destination drives the marker and motion.
const WIND := .70
const RANGE := 196.
const SPEED := 980.
const WIDTH := 13.
const RADIUS := 82.5
const RECOVER := .12
const ORANGE := Color("ed601a")
const GOLD := Color("ffba05")
const INK := Color("25304b")
const LO := Vector2(9,7)
const HI := Vector2(391,610)
var charging := false
var rushing := false
var release := 0.
var start := Vector2.ZERO
var end := Vector2.ZERO
var nose := Vector2.UP
var flashed := -10.
var impact := Vector2.ZERO
var impact_r := 0.
var struck := false
var before := 0
var bursts := 0

func busy()->bool:
	return charging or rushing

func left(a)->float:
	return clampf(release-a.elapsed,0.,WIND)

func aim(a)->Vector2:
	var dir:=Vector2.from_angle(a.angle)
	var dist:=RANGE
	for i in 2:
		if absf(dir[i])>.00001:
			var bound:=HI[i] if dir[i]>0 else LO[i]
			dist=minf(dist,(bound-a.player[i])/dir[i])
	return (a.player+dir*maxf(0.,dist)).clamp(LO,HI)

func practice(a):
	# Keep the regular 24 practice targets, eight per approach. They
	# drift slightly towards the glider and use full collision radii.
	for angle in [-.61,0.,.61]:
		var v:=Vector2.UP.rotated(angle)
		for k in 3:
			a.add_dot(a.player+v*(91.+31.*k),-v*12.,0,6.)
		for k in 5:
			var offset:=Vector2.from_angle(k*TAU/5.+angle)*34.
			a.add_dot(a.player+v*231.+offset,-v*12.,0,6.)

func arm(a):
	if busy() or a.buffs.has(24):return
	charging=true
	release=a.elapsed+WIND

func cancel():
	charging=false
	rushing=false

func launch(a):
	if not charging or a.elapsed+.000001<release:return
	start=a.player
	end=aim(a)
	nose=Vector2.from_angle(a.angle)
	charging=false
	rushing=true
	struck=false
	before=a.kills
	a.safe=maxf(a.safe,start.distance_to(end)/SPEED+RECOVER)
	# Throw away only the remainder of the old stroke. The held finger
	# stays bound and its very next delta after impact is usable.
	a.target=start
	a.strokes.clear()
	a.flight.reset()
	if a.buffs.has(41):a.extra.cloud.break_path(a)
	if a.boss and a.boss.duel:a.boss.duel.interrupt()
	a.sound.emit("warp")
	if start.distance_squared_to(end)<.0001:land(a)

func advance(a,dt:float):
	var next:Vector2=a.player.move_toward(end,dt*SPEED)
	a._stroke_to(next)
	if not rushing or a.done:return
	a.target=a.player
	if a.player.is_equal_approx(end):land(a)

func _hit(a,origin:Vector2,dest:Vector2,radius:float):
	for i in range(a.dots.size()-1,-1,-1):
		var d:Dictionary=a.dots[i]
		if d.warm>0 or d.get("unclearable",false) or d.get("exiting",false):continue
		var q:=dest if origin==dest else Geometry2D.get_closest_point_to_segment(d.p,origin,dest)
		if q.distance_squared_to(d.p)<pow(radius+d.core,2):a.destroy(i)
	if not struck and a.boss and a.boss.hp>0:
		var p:Vector2=a.boss.position
		var q:=dest if origin==dest else Geometry2D.get_closest_point_to_segment(p,origin,dest)
		if q.distance_squared_to(p)<pow(radius+a.boss.radius,2):
			struck=true
			a.boss.hit(2.0)
			a._check_defeat()

func sweep(a,prev:Vector2):
	_hit(a,prev,a.player,WIDTH*a.area_factor)

func land(a):
	if not rushing:return
	rushing=false
	flashed=a.elapsed
	impact=a.player
	impact_r=RADIUS*a.area_factor
	bursts+=1
	a.target=impact
	if a.buffs.has(41):a.extra.cloud.break_path(a)
	a.safe=maxf(a.safe,RECOVER)
	_hit(a,impact,impact,impact_r)
	a._impact(before)
	a.sound.emit("shell_pop")

func draw(a):
	if charging:
		var p:Vector2=a.player
		var q:=aim(a)
		var dir:=Vector2.from_angle(a.angle)
		var side:=dir.orthogonal()
		var u:=1.-left(a)/WIND
		var alpha:=.82 if not a.view_motion else .55+u*.45
		if p.distance_to(q)>38:
			a.draw_dashed_line(p+dir*23,q-dir*12,Color(ORANGE,.64),1.45,6.,true,true)
			for j in 2:
				var k:=p.lerp(q,.44+.13*j)
				a.path([k-dir*4+side*4,k,k-dir*4-side*4],Color(ORANGE,alpha),2.)
		for k in 4:
			a.draw_arc(q,10.,k*PI/2+.18,k*PI/2+1.22,10,Color(ORANGE,alpha),2.15,true)
		a.disk(q,2.,ORANGE)
		a.ring(p,19.,Color(ORANGE,.18),2.)
		if u>.001:a.draw_arc(p,19.,a.angle-PI*u,a.angle+PI*u,40,ORANGE,2.6,true)
	if rushing:
		var w:float=WIDTH*a.area_factor
		var p:Vector2=a.player
		var back:=p.move_toward(start,104.)
		var normal:=nose.orthogonal()
		if p.distance_to(back)>1.:
			a.poly([back,p+normal*w,p-normal*w],Color(GOLD,.26))
			for s in [-1.,1.]:
				var v:Vector2=normal*w*s
				a.line(back+v*.25,p+v,ORANGE,2.2)
				a.line(back.lerp(p,.38),p+v*.58,GOLD,2.)
		a.path([p-normal*w,p+nose*12,p+normal*w],ORANGE,2.8)
		a.path([p-normal*w*.63,p+nose*7,p+normal*w*.63],GOLD,2.1)
	var t:float=(a.elapsed-flashed)/.36
	if t<0. or t>=1.:return
	# The faint full-width stamp marks the exact one-frame contact disc.
	# Its broken rim and folded rays distinguish it from a lasting field.
	var fade:=1.-t
	var r:=impact_r
	a.disk(impact,r,Color(GOLD,.16*fade))
	if not a.view_motion:
		a.ring(impact,r,Color(ORANGE,fade),2.5)
		return
	var spread:=1.-pow(1.-t,4)
	for i in 8:
		var phi:=nose.angle()+i*PI/4
		var v:=Vector2.from_angle(phi)
		var outer:=impact+v*(r*(.8+.2*spread))
		var inner:=impact+v*(r*(.26+.55*spread))
		var cross:=v.orthogonal()*(7.-4.*t)
		a.poly([inner,outer+cross,outer],Color(ORANGE,fade))
		a.poly([inner,outer,outer-cross*.62],Color(GOLD,fade))
		a.draw_arc(impact,r,phi+.09,phi+.62,13,Color(ORANGE,fade),2.6*fade+.3,true)
	a.ring(impact,r*(.4+.58*spread),Color(GOLD,fade),3.*fade+.4)

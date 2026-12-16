extends RefCounted
## The pilot lays a centreline in world space. Each car follows a different
## distance along the same line. Rendering never interpolates a shortcut.
const F := preload("res://game/feedback.gd")
const LIFE := 5.4
const LEAD := 35.
const PITCH := 34.
const CARS := 5
const BODY := 12.
const EXIT_SPEED := 345.
const CINDER_STEP := 8.
const CINDER_LIFE := .94
const MAX_CINDERS := 16
const MAX_KNOTS := 320
const TRIM := Rect2(-36,-36,472,692)
const PAINT := [F.BLUE,Color("0dbab7"),Color("ffbf29"),Color("f65b49"),Color("8359e7")]
var active:=false
var leaving:=false
var age:=0.
var heading:=Vector2.UP
var head:=Vector2.ZERO
var cars:=PackedVector2Array()
var axes:=PackedVector2Array()
var _path:Array[Vector2]=[]
var _s:Array[float]=[]
var _front:=0.
var _cinders:Array[Vector2]=[]
var _next_cinder:=0.
var _ink:=PackedVector2Array()
var _bounds:=Rect2()
var _radius:=BODY
var _faces:=[1.,1.,1.,1.,1.]
var _wheels:=0.


func start(a):
	active=true
	leaving=false
	age=0.
	_radius=BODY*a.area_factor
	heading=Vector2.from_angle(a.angle)
	reset_at(a.player)


func reset_at(p:Vector2):
	if not active or leaving:return
	# A jump cuts the track at both ends. No long invisible segment can
	# appear between two gates, and an already departed train is independent.
	_path.clear()
	_s.clear()
	_cinders.clear()
	_next_cinder=0.
	_front=0.
	_path.append(p-heading*LEAD)
	_path.append(p)
	_s.assign([0.,LEAD])
	_build()


func _point(s:float)->Vector2:
	if s<=_s[0]:return _path[0]
	if s>=_s.back():return _path.back()
	var j:=_s.bsearch(s)
	return _path[j-1].lerp(_path[j],(s-_s[j-1])/(_s[j]-_s[j-1]))


func _axis(s:float)->Vector2:
	var v:=_point(s+7.)-_point(s-7.)
	if v.length_squared()<1.:
		# At a hairpin the symmetric chord can vanish.
		v=_point(s+1.)-_point(s)
	return heading if v.is_zero_approx() else v.normalized()


func _track(p:Vector2,length:float):
	var s:float=_s.back()+length
	if _path.size()>1:
		var u:=_path[-1]-_path[-2]
		var v:=p-_path[-1]
		# Collapse only forward collinear input. Opposing strokes may share
		# all their pixels while still representing different rail distances.
		if u.dot(v)>0 and absf(u.cross(v))<.00001*maxf(1.,u.length()*length):
			_path[-1]=p
			_s[-1]=s
			return
	_path.append(p)
	_s.append(s)


func stroke(a):
	if not active or leaving:return
	var movement:Vector2=a.player-_path.back()
	var length:=movement.length()
	if length<.18:return
	heading=movement/length
	_track(a.player,length)
	_advance(a,_s.back()-LEAD)


func _advance(a,end:float):
	# Sweep only the newly traversed rail. Following cars occupy the swept
	# track until its tail passes, so stacking carriages cannot stack damage.
	var j:=_s.bsearch(_front,false)
	var u:=_point(_front)
	while j<_s.size() and _s[j]<end:
		_sweep(a,u,_path[j])
		u=_path[j]
		j+=1
	var v:=_point(end)
	_sweep(a,u,v)
	_wheels+=end-_front
	_front=end
	head=v
	var tail:=maxf(_s[0],_front-(CARS-1)*PITCH)
	while _next_cinder<tail:
		if _cinders.size()>=MAX_CINDERS:_cinders.pop_front()
		_cinders.append(Vector2(_next_cinder,age+CINDER_LIFE))
		_next_cinder+=CINDER_STEP
	var keep:=tail-PITCH if _cinders.is_empty() else _cinders[0].x-PITCH
	while _s.size()>2 and (_s[1]<keep or _s.size()>MAX_KNOTS):
		_path.pop_front()
		_s.pop_front()
	_next_cinder=maxf(_next_cinder,_s[0])
	while not _cinders.is_empty() and _cinders[0].x<_s[0]:_cinders.pop_front()


func _sweep(a,u:Vector2,v:Vector2):
	var reach:=u.distance_to(v)+_radius+22.
	for i in range(a.dots.size()-1,-1,-1):
		var d=a.dots[i]
		if d.p.distance_squared_to(v)>reach*reach or d.warm>0 or d.get("unclearable",false):continue
		var r:float=_radius+d.r
		if d.p.distance_squared_to(Geometry2D.get_closest_point_to_segment(d.p,u,v))<=r*r:a.destroy(i)
	if a.boss and a.extra.hit_cd<=0:
		var q:=Geometry2D.get_closest_point_to_segment(a.boss.position,u,v)
		if q.distance_to(a.boss.position)<=_radius+a.boss.radius:
			a.boss.hit(1.6)
			a.extra.hit_cd=.32


func _depart():
	# Lift the untraveled guide between locomotive and finger. Continue
	# straight from the engine, even if the player just rounded a corner.
	leaving=true
	while _s.back()>_front:
		_s.pop_back()
		_path.pop_back()
	if _front>_s.back():_track(head,_front-_s.back())


func step(a,dt:float):
	if not active:return
	age+=dt
	while not _cinders.is_empty() and _cinders[0].y<=age:_cinders.pop_front()
	if not leaving:
		if a.buffs.has(48):stroke(a)
		else:_depart()
	if leaving:
		var distance:=dt*EXIT_SPEED
		_track(head+heading*distance,distance)
		_advance(a,_s.back())
	_build()
	if a.boss and a.extra.hit_cd<=0:
		for p in cars:
			if p.distance_to(a.boss.position)<=_radius+a.boss.radius:
				a.boss.hit(1.6)
				a.extra.hit_cd=.32
				break
	if leaving and not TRIM.intersects(_bounds,true):
		active=false
		_s.clear()
		_path.clear()
		_ink.clear()
		_cinders.clear()
		cars.clear()
		axes.clear()


func _build():
	head=_point(_front)
	cars.clear()
	axes.clear()
	for i in CARS:
		var s:=_front-i*PITCH
		if s<_s[0]-.0001:break
		cars.append(_point(s))
		var axis:=_axis(s)
		axes.append(axis)
		if absf(axis.x)>.19:_faces[i]=signf(axis.x)
	var rear:=maxf(_s[0],_front-(CARS-1)*PITCH)
	var start:=rear if _cinders.is_empty() else minf(rear,_cinders[0].x)
	_bounds=Rect2(head,Vector2.ZERO)
	_ink.clear()
	_ink.append(_point(start))
	for j in range(_s.bsearch(start,false),_s.size()):
		if _s[j]>=_front:break
		_ink.append(_path[j])
	if _ink[-1]!=head:_ink.append(head)
	for p in _ink:_bounds=_bounds.expand(p)


func clears(d:Dictionary)->bool:
	if not active or d.warm>0 or d.get("unclearable",false):return false
	var p:Vector2=d.p
	var r:float=_radius+d.r
	if not _bounds.grow(r+.001).has_point(p):return false
	if head.distance_squared_to(p)<=r*r:return true
	for i in range(1,_ink.size()):
		var u:=_ink[i-1]
		var v:=_ink[i]
		if p.x<minf(u.x,v.x)-r or p.x>maxf(u.x,v.x)+r or p.y<minf(u.y,v.y)-r or p.y>maxf(u.y,v.y)+r:continue
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,u,v))<=r*r:return true
	return false


func draw(a):
	if not active:return
	_rails(a)
	_ash(a)
	for i in range(cars.size()-1,-1,-1):
		var p:=cars[i]
		if not TRIM.has_point(p):continue
		if i>0:
			var q:=_point(_front-(i-.5)*PITCH)
			a.disk(q,3.4,F.INK)
			a.disk(q,1.7,F.AMBER)
		a.draw_set_transform(p,axes[i].angle(),Vector2(1,_faces[i]))
		if i==0:_engine(a)
		else:_wagon(a,i)
		_wheel(a,-8,i)
		_wheel(a,8,i)
		a.draw_set_transform(Vector2.ZERO)


func _rails(a):
	var lo:=maxf(_s[0],_front-(CARS-1)*PITCH-12.)
	if not _cinders.is_empty():lo=minf(lo,_cinders[0].x)
	var hi:=_front if leaving else _front+LEAD-11.
	if hi<=lo+.01:return
	var left:=PackedVector2Array()
	var right:=PackedVector2Array()
	var count:=ceili((hi-lo)/6.)
	for j in count+1:
		var s:=lerpf(lo,hi,float(j)/count)
		var p:=_point(s)
		var n:=_axis(s).orthogonal()
		left.append(p+n*5.5)
		right.append(p-n*5.5)
		if j%2==0:a.line(p+n*8,p-n*8,Color("a6afbd"),2.3)
	for rail in [left,right]:a.draw_polyline(rail,Color("687488"),1.6,true)


func _ash(a):
	# Each ember stays at the original tie as a train advances. Its shape
	# tapers at the cold end of the track. Stable phases avoid popping when
	# the next ember replaces the oldest one in the bounded trail.
	for j in _cinders.size():
		var coal:=_cinders[j]
		var heat:=clampf((coal.y-age)/CINDER_LIFE,0.,1.)
		var p:=_point(coal.x)
		var v:=_axis(coal.x)
		var k:=roundi(coal.x/CINDER_STEP)
		var n:=v.orthogonal()*(1. if k%2==0 else -1.)
		var flicker:=sin(age*17.+k*2.3) if a.view_motion else 0.
		var h:=heat*(.32+.68*minf(1.,j/7.))
		var w:=3.+h*6.
		var base:=p+n*(2.+flicker*.7)
		var tip:=base-v*(8.+12.*h+2.*flicker)+n*(4.+flicker)
		var c:=Color(F.RED,.28+.70*h)
		a.poly([base+v*7.,base+n*w,tip,base-v*6.+n,base-v*9.-n*w,base+v*3.-n*w*.8],c)
		if j%2==0:
			var hot:=Color(F.AMBER,.35+.65*h)
			a.poly([base+v*6.,base+n*w*.61,base-v*(9.+h*8.)+n,base-n*w*.6],hot)
			if h>.46:a.sparkle(p+n*(13.+flicker*2.),3.1,hot)


func _engine(a):
	if a.view_motion:
		for j in 3:
			var t:=fposmod(age*2.6+j/3.,1.)
			var p:=Vector2(9.-t*23.,-17.-14.*t)
			var c:=Color(F.INK,.25*(1.-t))
			a.disk(p,2.+t*3.,c)
			a.disk(p+Vector2(3,-1),1.6+t,c)
	a.line(Vector2(8,-6),Vector2(8,-15),F.INK,5)
	a.line(Vector2(3,-15),Vector2(13,-15),F.INK,3.5)
	a.box(Rect2(-15,-15,15,21),F.BLUE,3,2,F.INK)
	a.line(Vector2(-17,-15),Vector2(1,-15),F.INK,3.4)
	a.box(Rect2(-12,-12,8,8),Color.WHITE,1)
	a.box(Rect2(-2,-9,17,15),F.BLUE,4,2,F.INK)
	a.line(Vector2(1,-5),Vector2(1,2),F.ICE,2)
	a.disk(Vector2(13,-3),3.8,F.INK)
	a.disk(Vector2(13,-3),2.4,F.AMBER)
	a.poly([Vector2(12,3),Vector2(15,3),Vector2(19,9),Vector2(12,9)],F.RED)
	a.line(Vector2(-15,5),Vector2(14,5),F.INK,3.5)


func _wagon(a,i:int):
	a.box(Rect2(-14,-10,28,16),PAINT[i],4,2,F.INK)
	a.line(Vector2(-12,5),Vector2(12,5),F.INK,3.)
	for x in [-9,-2,5]:a.box(Rect2(x,-6,4.7,6),Color.WHITE,1)
	if i==CARS-1:a.disk(Vector2(-14,0),2.6,F.RED)


func _wheel(a,x:float,i:int):
	var p:=Vector2(x,8.)
	a.disk(p,4.4,F.INK)
	a.disk(p,2.35,F.AMBER if i==0 else Color.WHITE)
	if i==0 and a.view_motion:
		a.disk(p+Vector2.from_angle(_wheels/5.*_faces[i])*1.15,.95,F.INK)

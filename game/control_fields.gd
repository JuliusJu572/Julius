extends RefCounted
## Spatial fields operate on velocity before the arena's single integration.
## Decorations never feed back into steering, targeting or rewards.
const F := preload("res://game/feedback.gd")
const D := preload("res://game/drafting.gd")
const CORE := 28.
const INNER := 64.
const EXIT_SECONDS := .30
var center := Vector2.ZERO
var radius := 55.
var age := 0.
var swallowed := 0
var pulse := 0.
var attracted := 0
var caught := []
var lure := Vector2.ZERO
var wind_age := 0.
var slow_expiry := 0.
var trail_end := 0.
var reverse_age := 0.
var reverse := false
var enabled := false


func activate(a,id:int,p:Vector2):
	match id:
		15:
			_release_lure(a)
			lure=p
			attracted=0
		16:wind_age=0
		18:
			_release(a)
			center=p
			age=0.
			radius=55.*a.area_factor
			swallowed=0
			pulse=0.
			# Immediate core. A point exactly at H has no well-defined direction.
			for i in range(a.dots.size()-1,-1,-1):
				var d=a.dots[i]
				if _edible(d) and center.distance_squared_to(d.p)<=CORE*CORE:
					_swallow(d)
					a.destroy(i)
		20:
			reverse_age=0.
			reverse=false
		_:return
	enabled=true


func expire(a,id:int):
	match id:
		15:_release_lure(a)
		18:_release(a)
		20:reverse=false


func update(a,dt:float):
	enabled=a.buffs.has(15) or a.buffs.has(16) or a.buffs.has(18) or a.buffs.has(20) or a.elapsed<=trail_end
	if not enabled:return
	attracted=caught.size()
	wind_age+=dt
	if a.buffs.has(18):
		age+=dt
		pulse=maxf(0,pulse-dt)
		radius=lerpf(55.,200.,minf(1,age/.25))*a.area_factor
	if a.buffs.has(20):
		reverse_age+=dt
		reverse=reverse_age>=.18


func _release_lure(a):
	for d in a.dots:d.erase("lured")
	if caught.is_empty():return
	# Suspended dots have no hit box. Return them only long enough to use
	# Arena.destroy once, preserving their colours and the four-dot reward.
	for d in caught:
		a.dots.append(d)
		a.destroy(a.dots.size()-1)
	caught.clear()
	_pulse(a,lure,72,F.AMBER)


static func _pulse(a,where:Vector2,r:float,col:Color):
	a.blasts.append({"p":where,"r":r,"t":0.,"col":col})
	for i in range(a.dots.size()-1,-1,-1):
		var d=a.dots[i]
		if D.active(d) and where.distance_squared_to(d.p)<r*r:a.destroy(i)


func _release(a):
	for i in range(a.dots.size()-1,-1,-1):
		var d=a.dots[i]
		if not d.has("vortex"):continue
		d.erase("vortex")
		if center.distance_squared_to(d.p)<=INNER*INNER:
			_swallow(d)
			a.destroy(i)
		else:
			d.depart=EXIT_SECONDS
			d.leave_axis=d.p.direction_to(center).orthogonal()
			trail_end=a.elapsed+EXIT_SECONDS+.2


static func _edible(d:Dictionary)->bool:
	return d.warm<=0 and d.ttl>0 and not d.has("source") and not d.get("unclearable",false)


func _swallow(d:Dictionary):
	d.p=center
	d.no_counter=true
	swallowed+=1
	if swallowed%5==0:pulse=.19


static func _near(p:Vector2,v:Vector2,target:Vector2)->float:
	return target.distance_squared_to(Geometry2D.get_closest_point_to_segment(target,p,p+v))


static func _safe_turn(a,d:Dictionary,v:Vector2,dt:float)->Vector2:
	var horizon:=maxf(dt,.075)
	var target:Vector2=a.player
	var guard:=pow(d.core+a.hit_radius+1,2)
	if _near(d.p,v*horizon,target)>guard or _near(d.p,d.v*horizon,target)<=guard:return v
	var away:Vector2=target.direction_to(d.p)
	var tangent:=away.orthogonal()
	if tangent.dot(v)<0:tangent=-tangent
	var alt:=(tangent+away*.36).normalized()*v.length()
	return alt if _near(d.p,alt*horizon,target)>guard else d.v


# Returning true skips ordinary turning. Red lights have first refusal even
# over an already bound pursuer. Web and frost scale travel separately, once.
func guide(a,d:Dictionary,dt:float)->bool:
	if not D.pursuit(d):return false
	if d.has("halted"):return true
	if d.has("depart"):
		var tangent:Vector2=d.leave_axis
		var t:=smoothstep(0.,.15,-d.depart)
		var goal:Vector2=d.p.direction_to(a.player)*d.speed
		d.v=_safe_turn(a,d,(tangent*maxf(50,d.speed)).lerp(goal,t),dt)
		d.depart-=dt
		if d.depart<=-.15:d.erase("depart")
		return true
	if a.buffs.has(18):
		var offset:Vector2=center-d.p
		var distance:=offset.length()
		if not d.has("vortex") and a.buffs[18]>.45 and distance<=radius:
			d.vortex=0.
			d.no_counter=true
			d.enter_v=d.v
			d.erase("lured")
		if d.has("vortex"):
			if distance<=CORE:
				d.v=Vector2.ZERO
				return true
			var n:=offset/distance
			var q:=clampf(1-distance/radius,0.,1.)
			var pull:=n*(85.+185.*q)+n.orthogonal()*(75.*(1.-q))
			d.vortex+=dt
			d.v=_safe_turn(a,d,d.enter_v.lerp(pull,smoothstep(0,.12,d.vortex)),dt)
			return true
	if a.buffs.has(15):
		if attracted<10 and d.p.distance_squared_to(lure)<=175*175:
			attracted+=1
			d.lured=true
		else:d.erase("lured")
	return false


func contact(a,d:Dictionary,old:Vector2)->int:
	if a.buffs.has(18) and _edible(d):
		var hit:bool
		if d.has("formation_id") and d.has("sweep"):hit=a.emitter.swept_distance(d,center)<=CORE
		else:hit=_near(old,d.p-old,center)<=CORE*CORE
		if hit:
			_swallow(d)
			return 1
	if a.buffs.has(15) and d.has("lured") and caught.size()<5 and _near(old,d.p-old,lure)<=36*36:
		caught.append(d)
		return -1
	return 0


func settle(a):
	if caught.size()>=5:
		_release_lure(a)
		a.buffs.erase(15)
		a.durations.erase(15)


static func frost(a,d:Dictionary,dt:float)->float:
	if a.trails.has_frost:
		for area in a.trails.around(d.p):
			if area.kind==9 and area.p.distance_squared_to(d.p)<area.r*area.r:
				d.thaw=.22
				return .18
	if not d.has("thaw"):return 1.
	d.thaw-=dt
	if d.thaw<=.00001:
		d.erase("thaw")
		return 1.
	return lerpf(1.,.18,smoothstep(0,.22,d.thaw))


static func reversible(d:Dictionary)->bool:
	return not d.has("formation") and not d.has("formation_id") and not d.has("source") \
			and not d.has("boss_curve") and not d.has("unfold") and not d.has("rhythm") \
			and not d.has("vortex") and not d.has("depart") and not d.has("halted") \
			and not d.get("owner_boss_id",0)


func push(a,d:Dictionary)->Vector2:
	if d.has("vortex") or d.has("halted") or not D.pursuit(d):return Vector2.ZERO
	var v:Vector2=d.p-a.player
	var distance:=v.length()
	if distance>85:return Vector2.ZERO
	var u:=v/maxf(distance,.01)
	var strength:=minf(1.,1.-distance/85.+.6*maxf(0.,1.-wind_age/.24))
	return (u+u.orthogonal()*.42).normalized()*(188.*strength)


static func magnetic(a,item:Dictionary)->bool:
	return a.elapsed>=item.ready and item.get("side","")=="" and item.id not in [24,27] \
			and item.p.distance_squared_to(a.player)<=210*210


static func attract(a,dt:float):
	for item in a.items:
		if magnetic(a,item):item.p=item.p.move_toward(a.player,270.*dt)


func draw(a):
	if a.buffs.has(15):
		a.ring(lure,175,Color(F.AMBER,.23),1.4)
		a.ring(lure,36,F.AMBER,2)
		for i in 5:
			var v:=Vector2.from_angle(-PI/2+TAU*i/5)
			var q:=lure+v*27
			if i<caught.size():
				a.ring(q,5.4,caught[i].col,2.5)
			else:a.ring(q,3.7,Color(F.AMBER,.65),1.5)
		a.disk(lure,14,Color.WHITE)
		a.label(str(caught.size())+"/5",lure.x,lure.y,13,F.INK,0,true)
	if a.buffs.has(16):
		for i in 6:
			var theta:=i*PI/3.+(wind_age*.65 if a.view_motion else 0.)
			a.draw_arc(a.player,85,theta,theta+.82,17,Color(F.ICE,.69),2.2,true)
			var q:Vector2=a.player+Vector2.from_angle(theta)*85
			var v:=Vector2.from_angle(theta-.82)
			a.poly([q+v*7,q+v.orthogonal()*4,q-v.orthogonal()*4],F.ICE)
	if a.buffs.has(18):
		var t:=age if a.view_motion else 0.
		var left:float=a.buffs[18]
		var r:=lerpf(CORE,radius,clampf(left/.45,0,1))
		a.ring(center,r,Color(F.VIOLET,.33),1.4)
		if left>.45:
			for i in 3:
				var theta:=TAU*i/3.+t*.46
				var path:=[]
				for j in 15:
					var f:=j/14.
					path.append(center+Vector2.from_angle(theta+.68*f)*lerpf(r,CORE+7,f))
				a.path(path,Color(F.VIOLET,.16),1.8)
		a.disk(center,CORE,F.INK)
		a.ring(center,CORE,F.VIOLET,2.6)
		var squeeze:=6.*sin(pulse*PI/.19) if a.view_motion else 0.
		for i in 3:
			var theta:=TAU*i/3.+3.*t
			a.draw_arc(center,20.-squeeze,theta,theta+1.48,20,F.VIOLET,3,true)
		a.disk(center,10.-squeeze*.5,Color("101522"))
	if a.buffs.has(22):
		for item in a.items:
			if magnetic(a,item):a.draw_dashed_line(a.player,item.p,Color(F.BLUE,.6),1.4,5,true,true)
	if a.buffs.has(20) or a.extra.stopped or a.trails.has_frost or a.elapsed<=slow_expiry:
		for dot in a.dots:
			if dot.warm>0:continue
			var v:Vector2
			if dot.has("thaw"):
				for i in 3:
					var axis:=Vector2.from_angle(-.8+TAU*i/3.)
					var rad:float=dot.r*a.DOT_SCALE
					a.line(dot.p+axis*(rad+1),dot.p+axis*(rad+5),F.ICE,1.8)
			if dot.has("halted") and fposmod(a.extra.signal_time,1.6)>=.75:
				v=dot.halted.normalized()
			elif a.buffs.has(20) and reversible(dot) and (not reverse or a.buffs[20]<=.25):
				v=dot.v.normalized()*(1 if reverse else -1)
			else:continue
			if v.is_zero_approx():continue
			var tip:Vector2=dot.p+v*(dot.r+11.)
			a.path([tip-v*5+v.orthogonal()*4,tip,tip-v*5-v.orthogonal()*4],F.GREEN if dot.has("halted") else F.VIOLET,2)

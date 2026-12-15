extends RefCounted
## Mission timelines are in integral simulation ticks. Once a warning is
## visible its points, velocities and targets are never regenerated.
const Stages=preload("res://game/stages.gd")
const Tempo=preload("res://game/tempo.gd")
const Supply=preload("res://game/supply.gd")
var supplies=Supply.new()
var cursor:=0
var plan:Dictionary
var events:Array[Dictionary]=[]
var geometry:=RandomNumberGenerator.new()
var spawns:=RandomNumberGenerator.new()
var active:=false
var relief:=0.
var exposed:=0
var first_turn:=Vector2.ZERO
var suppressed:=0

func setup(a):
	plan=a.stage.plan
	active=true
	geometry.seed=(a.run_seed+a.stage.seed)^0x101
	spawns.seed=(a.run_seed+a.stage.seed)^0x102
	supplies.setup(a)
	if a.stage.boss:return
	for e in plan.events:
		events.append({"at":e[0]/60.,"motif":e[1],"planned":true,"warned":-1.,"spawned":0,"visible":0,"suppressed":[]})
	a.spawn_cd=3.6 if a.level==1 else _interval(a)

func _interval(a)->float:
	if a.stage.boss:return .65
	var mult:=1.12
	match plan.pressure:
		"低":mult=1.35
		"交替":mult=1.30 if cursor%2 else 1.
		"短峰":mult=.95 if a.elapsed<relief else 1.2
	return maxf(.1,maxf(10./60.,Tempo.interval(a.level,a.elapsed))*mult)

func open_field(a):
	if a.level==1:
		for pt in [Vector2(75,195),Vector2(101,236),Vector2(65,283)]:
			a.add_dot(pt,pt.direction_to(a.player)*Tempo.HOMING_SPEED,1,Tempo.SMALL/a.DOT_SCALE)
	else:
		# Keep the centre and the initial teaching lane readable.
		var amount:=3 if a.level<=5 else (5 if a.stage.boss else 6)
		for i in amount:
			var pt:=Vector2(spawns.randf_range(22,378),spawns.randf_range(42,554))
			if pt.distance_to(a.player)<144:pt.y=120-i*12
			if a.boss and pt.distance_to(a.boss.position)<105:pt.y+=152
			a.add_dot(pt,pt.direction_to(a.player)*Tempo.HOMING_SPEED,1,Tempo.SMALL/a.DOT_SCALE)

func _screen(a,pt:Vector2)->bool:
	if a.player.distance_squared_to(pt)<56*56:return false
	for item in a.items:
		if item.p.distance_squared_to(pt)<46*46:return false
	for spec in a.formation:
		if spec[0].distance_squared_to(pt)<36*36:return false
	if a.boss and a.boss.duel:
		for mark in a.boss.duel.targets():
			if pt.distance_to(mark)<70:return false
	return _lane_open(a,pt)

# Cheap occupancy samples at two possible entry distances. A chaser only
# becomes solid at t=1, so check both its first contact and a later step.
# This filters optional spawns only. A telegraphed wave never moves.
func _lane_open(a,pt:Vector2)->bool:
	if a.formation.is_empty() and a.items.is_empty() and not a.boss:return true
	var future:=pt+pt.direction_to(a.player)*Tempo.HOMING_SPEED*(1.2-Tempo.WARNING)
	for i in 8:
		var u:=Vector2.from_angle(i*TAU/8.)
		var entry:Vector2=a.player+u*68.
		var end:Vector2=a.player+u*82.
		if not Rect2(10,10,380,600).has_point(end):continue
		if pt.distance_squared_to(entry)<324 or future.distance_squared_to(end)<324:continue
		var clear:=true
		for d in a.dots:
			if d.warm>1.2:continue
			if (d.warm<=1. and entry.distance_squared_to(d.p+d.v*(1.-d.warm))<196
			or end.distance_squared_to(d.p+d.v*(1.2-d.warm))<196):
				clear=false
				break
		if not clear:continue
		for spec in a.formation:
			var t:float=a.warning+(spec[4] if spec.size()>4 else 0.)
			if (t<=1. and entry.distance_squared_to(spec[0]+spec[1]*(1.-t))<196
			or t<=1.2 and end.distance_squared_to(spec[0]+spec[1]*(1.2-t))<196):
				clear=false
				break
		if clear:return true
	return false

func _ambient(a):
	var reach:=129. if a.level>15 else 170.
	for i in 6:
		var pt:Vector2=(a.player+Vector2(spawns.randf_range(-reach,reach),spawns.randf_range(-reach,reach))).clamp(Vector2(10,12),Vector2(390,608))
		if a.level==1 and a.elapsed<6.:pt=Vector2(75,200)
		if _screen(a,pt):
			a.add_dot(pt,pt.direction_to(a.player)*Tempo.HOMING_SPEED,1,Tempo.SMALL/a.DOT_SCALE,13.5,Tempo.WARNING)
			return
	suppressed+=1

func _design(a,n:int)->Array:
	var id:int=events[n].motif
	var target:Vector2=a.history.front() if id==13 and not a.history.is_empty() else a.player
	var tag=Stages.pattern_for(a.stage,n+1)
	var wave=Stages.wave(tag,n+1,target,a.density)
	var swing:=1 if (n+a.stage.room)%2==0 else -1
	var leg:int=a.stage.leg
	var room:int=a.stage.room
	var chapter:int=a.stage.chapter
	if a.level<=5 and id==0:
		var x:=9. if (n==0 or n==2 and a.level!=1) else 391.
		var y:=clampf(target.y-106.+n*28,72,540)
		wave=[]
		for i in 3:
			var pt:=Vector2(x,y+i*28)
			wave.append([pt,pt.direction_to(target)*float(51+i*5),0])
	elif id==5 and a.level<=4:
		wave=[]
		var lane:=4 if n==1 else 5
		if a.level==4:lane=2 if n==0 else 5
		for i in 8:
			if i==lane or i==lane+1 or (a.level==3 and i>3):continue
			wave.append([Vector2(25+i*50,14+i%3*23),Vector2(swing*4,72+i%3*6),0])
	else:
		# Pivot each group around a different lane, wait, or crossing. The
		# fourth element is reserved for legacy colour, the fifth for delay.
		var lane:=posmod(room+leg+swing+n,3)
		for i in wave.size():
			var spec:Array=wave[i]
			var p:Vector2=spec[0]
			var v:Vector2=spec[1]
			var lag:=0.
			match id:
				0:
					if a.level==6 or leg>0:
						if i%2:
							p.x=400-p.x
							lag=.45
						v=p.direction_to(target)*v.length()
				1:
					if leg==1:lag=.8 if i%2==1 else .0
					v.x=(lane-1)*8
				2:
					var spin:=1 if leg==0 or (n/2)%2==0 else -1
					v=p.direction_to(Stages.CENTER).rotated(spin*.94)*v.length()
				3:
					v.y=(1 if room%2==0 else -1)*v.length()*.29
					if leg==1 and (p.x>200)==(n%2==0):lag=.5
					if leg==2 and i%2==1:lag=.28
				4:
					p=Stages.CENTER+(p-Stages.CENTER)*Vector2(.96,.87+.055*lane)
					v=p.direction_to(Stages.CENTER+Vector2(swing*18,0))*v.length()
				5:
					lag=(i%3)*.12
					if chapter==8:lag+=.65
					v.x=swing*(5+3*room)
				6:
					if leg>0 and i%2==0:lag=.36
					if chapter==6:v.y*=.85
				7:
					if (i+room)%2==0:lag=.18+.14*leg
					if a.level==12 and n>0:lag+=.34
				8:
					lag=.12*(i%3)
				9:
					p.y=clampf(p.y+(lane-1)*23,12,608)
				10:
					var center:=Vector2(200+64*swing,260+48*(lane-1))
					if chapter==4:center.x=120 if target.x<200 else 280
					p=center+v.normalized()*44
				11:
					if (n+room)%2==1:
						p.x=400-p.x
						v.x=-v.x
				12:
					if leg==1 and i%2==1:lag=.55
				13:
					v=p.direction_to(target)*v.length()
				14:
					if v.y>0:lag=.25+.14*leg
				15:
					if i%2==1:lag=.15+.12*leg
				16:
					if leg==2:
						v.x=signf(p.x-200)*16
						if n==events.size()-1 and absf(p.x-200)<36: v.x=42*swing
			spec[0]=p.clamp(Vector2(8,10),Vector2(392,610))
			spec[1]=v
			spec.append(null)
			spec.append(lag)
	return wave

func _warn(a,n):
	var event=events[n]
	event.warned=a.elapsed
	a.wave_number=n+1
	a.formation=_design(a,n)
	event.direction=a.formation[0][1] if not a.formation.is_empty() else Vector2.ZERO
	a.warning=.95
	if n==events.size()-2:relief=a.elapsed+2.5

func _release(a,n):
	var event=events[n]
	for spec in a.formation:
		if spec[0].distance_to(a.player)<=72 or a.dots.size()>=155:
			event.suppressed.append("cap" if a.dots.size()>=155 else "near")
			continue
		a.add_dot(spec[0],spec[1],spec[2],6.,8.,spec[4] if spec.size()>4 else 0.)
		var d:Dictionary=a.dots.back()
		d.formation=true
		d.event=n
		event.spawned+=1
	a.formation.clear()
	a.warning=0.
	exposed=n+1

func observe(a):
	if not exposed:return
	var entry=events[exposed-1]
	if entry.visible or not entry.spawned:return
	for dot in a.dots:
		if dot.get("event",-1)==exposed-1 and dot.warm<=0 and Rect2(0,0,400,620).has_point(dot.p):
			entry.visible+=1
			entry.first_visible=a.elapsed

func step(a,dt:float):
	if not a.stage.boss:
		while cursor<events.size() and events[cursor].at<=a.elapsed+.000001:
			if a.warning>0:_release(a,cursor-1)
			_warn(a,cursor)
			cursor+=1
		if a.warning>0:
			a.warning=maxf(.000001,events[cursor-1].at+.95-a.elapsed)
			if a.warning<=.00001:_release(a,cursor-1)
	supplies.step(a)
	a.spawn_cd-=dt*a.pressure
	if a.spawn_cd<=0:
		_ambient(a)
		a.spawn_cd+=_interval(a)

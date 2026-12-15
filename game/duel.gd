extends RefCounted
## Adventure only. Time is in simulation seconds. The boss and arena own
## the objects. We only retain current-round references to selected actors.
const Book:=preload("res://game/duel_book.gd")
const Marks:=preload("res://game/duel_marks.gd")
const Plan:=preload("res://game/duel_plan.gd")
const MID:=Vector2(200,310)
const EPS:=.000001
var b
var delta:=1./60
var a
var id:int
var key:int
var notice:=.84
var quick:=false
var turn:=0
var hand:=1.
var window:Dictionary={}
var records:Array=[]
var wins:=0
var offered:=0
var enabled:=true
var extra_damage:=0.
var reserve:=0
var reserve_end:=0.
var cooldown:=0.
var stun:=0.
var aiming:=false
var aiming_time:=0.
var intro:=0.
var first:=Vector2.ZERO
var lock:=Vector2.ZERO
var motion:=Vector2.ZERO
var moved:=0.
var aim_move:=Vector2.ZERO
var last_pos:=Vector2.ZERO
var origin:=Vector2.ZERO
var destination:=Vector2.ZERO
var marks:Array[Vector2]=[]
var actors:Dictionary={}
var state:Dictionary={}
var _emission
var _epoch:int
var _hits:int
var _change:=false
var _last_phase:=-1
var phase_turn:=0
var success_until:=0.
var success:=""
var elapsed:=0.
var selected:=false
var memory:=Vector2.INF
var deferred_hits:Array[Dictionary]=[]

func _init(boss,arena):
	b=boss
	a=arena
	id=b.id
	key=id
	_epoch=a.motion_epoch
	_hits=a.hits
	last_pos=b.position

func active()->bool:
	return not window.is_empty() and not window.resolved and b.hp>0 and elapsed+EPS>=window.start and elapsed+EPS<window.end

func sweeping()->bool:
	# Only the reward closes on first success. A train keeps sweeping
	# and the engaged magnet keeps pulling until this wave ends.
	return id in [13,23] and window.get("success",false) and b.hp>0 and elapsed+EPS<window.end

func busy()->bool:
	return active() or aiming or (turn>0 and b._round_time<b._active_until)

func targets()->Array:
	if not active(): return []
	return marks.duplicate()

func hint()->String:
	if elapsed<success_until:return success
	if active():return window.cue
	if id==1 and busy():return "红线定住，再横移"
	if id==51 and intro>0:return ["把脚印留在折痕上","引它撞上折角","连穿两道闸门"][0 if b.hp>b.max_hp*.67 else (1 if b.hp>b.max_hp*.33 else 2)]
	return ""

func offer(points:Array,seconds:float,cue:="",reward:=""):
	if not selected:return
	offered+=1
	marks.assign(points)
	var row:Dictionary=Book.ROWS[id]
	window={"run_id":a.run_id,"boss_instance_id":b.get_instance_id(),"boss_id":id,
		"round_id":turn,"window_id":offered,"start":elapsed,"end":elapsed+seconds,
		"participants":[],"resolved":false,"success":false,"reason":"",
		"cue":row.cue if cue=="" else cue,"reward":row.reward if reward=="" else reward}
	records.append(window)
	if a.buffs.has(24) or a.buffs.has(14):cancel("unavailable")

func cancel(reason:String):
	if window.is_empty() or window.resolved:return
	window.reason=reason
	window.resolved=true
	window.closed=elapsed

func interrupt():
	cancel("interrupted")
	motion=Vector2.ZERO
	aim_move=Vector2.ZERO
	moved=0.
	_epoch=a.motion_epoch
	_hits=a.hits

func controllable()->bool:
	return not a.done and a.safe<=0 and not a.warped and not a.buffs.has(14) and not a.buffs.has(24)

func watch(shot,tag:String):
	# Only watch roles whose entire purpose is to define a live opening
	# or beat. Completed gates release their own actors independently.
	shot.role=tag
	if not state.has("required"):state.required={}
	state.required[tag]=shot.at

func valid()->bool:
	if _epoch!=a.motion_epoch or _hits!=a.hits:
		interrupt()
	if not active():return false
	if id==15 and a.tools.fields.reverse:
		cancel("reverse")
		return false
	if state.has("required"):
		for role in state.required:
			if actors.has(role) and actor(role).is_empty():
				cancel("lost_actor")
				return false
	# Pickups are processed before stroke(). If an endpoint was cleared
	# in this same substep, do not cross a stale bracket.
	if state.has("endpoints"):
		for dot in state.endpoints:
			if dot.get("no_counter",false) or not a.dots.has(dot) or dot.get("boss_curve",{}).get("rewound",false):
				cancel("lost_actor")
				return false
	if not controllable():
		# An ordinary pickup grants 0.28s grace. Skip its movement without
		# cancelling a multi-second objective for collecting the pickup.
		if a.buffs.has(24) or a.buffs.has(14) or a.warped or a.done:interrupt()
		elif state.has("gate"):state.gate.progress=0.
		return false
	return true

func finish():
	cancel("defeat")
	reserve=0
	b._pulses.clear()
	b._dashes.clear()
	actors.clear()
	aiming=false

func _bonus(part:float)->float:
	var amount:=maxf(0,minf(minf(b.max_hp*part,b.hp),b.max_hp*.30-extra_damage))
	if amount>0:
		extra_damage+=amount
		b.hit(amount)
	return amount

func boost():
	if reserve>0 and elapsed+EPS<reserve_end:
		reserve-=1
		_bonus(.03)

static func ordinary(d:Dictionary)->bool:
	return not d.get("no_counter",false) and d.kind in [1,5] and d.warm<=0 and not d.has("formation") and not d.has("source") and not d.has("volley") and d.get("owner_boss_id",0)==0

func erase(d:Dictionary)->bool:
	var at:int=a.dots.find(d)
	if at<0:return false
	a.destroy(at)
	return true

func clear(p:Vector2):
	var list:=[]
	for d in a.dots:
		if ordinary(d) and d.p.distance_squared_to(p)<=62*62:list.append(d)
	list.sort_custom(func(l,r):
		var dl:float=l.p.distance_squared_to(p)
		var dr:float=r.p.distance_squared_to(p)
		return dl<dr if dl!=dr else l.entity_id<r.entity_id)
	for i in mini(8,list.size()):erase(list[i])

func suppress()->bool:
	var removed:=false
	for shot in b._pulses.duplicate():
		if shot.secondary:
			b._pulses.erase(shot)
			removed=true
	return removed

func win(p:Vector2)->bool:
	if not enabled or not valid() or elapsed+EPS<cooldown:return false
	var reward:String=window.reward
	var amount:=0.
	window.success=true
	cancel("success")
	wins+=1
	cooldown=elapsed+3.
	success_until=elapsed+.7
	var capped:bool=extra_damage+EPS>=b.max_hp*.30
	success="反制成功"
	match reward:
		"S":
			b._new_round+=.80
			stun=.8
			success="撞晕" if key==1 else "首领眩晕"
			amount=_bonus(.05)
		"D":
			amount=_bonus(.08)
		"P":
			if capped:
				if not suppress():clear(p)
			else:
				success="穿过泪帘 · 追击加强" if id==3 else "追击加强"
				reserve=3
				reserve_end=elapsed+3.
		"C":
			clear(p)
			amount=_bonus(.05)
		"W":
			if suppress():success="打断追击"
			amount=_bonus(.06)
	var event:=window.duplicate(true)
	event.merge({"position":p,"tick":a.tick,"t":elapsed,"damage":amount,"message":success})
	b.countered.emit(event)
	return true

func stroke(p:Vector2,q:Vector2):
	if sweeping() and id==13 and controllable() and p!=q:
		moved+=p.distance_to(q)
		Plan.stroke(self,p,q)
		return
	if not valid() or p==q:return
	motion+=q-p
	moved+=p.distance_to(q)
	if aiming:aim_move+=q-p
	if key!=1:Plan.stroke(self,p,q)

func projection(p:Vector2)->Vector2:
	if key!=1:
		if key in Plan.Other.AIM and state.has("vane"):return Plan.Other._aim(self,p)
		return p
	return b._inside(p+b.position.direction_to(p)*(160 if quick else 96))

static func distance(p:Vector2,l:Vector2,r:Vector2)->float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p,l,r))

func _crease():
	if not selected:return
	var dir:Vector2=b.position.direction_to(first)
	var straight:=projection(first)
	for side in ([1.,-1.] if (turn/2+int(quick))%2 else [-1.,1.]):
		var normal:Vector2=Vector2(-dir.y,dir.x)*side
		for off in [52.,44.,62.]:
			var corner:Vector2=b._inside(first+dir*56+normal*off).clamp(Vector2(55,55),Vector2(345,565))
			if corner.distance_to(b.position)<115 or distance(corner,b.position,straight)<32:continue
			var align:Vector2=b.position+b.position.direction_to(corner)*b.position.distance_to(first)
			if first.distance_to(align)<26 or not Rect2(9,8,382,604).has_point(align):continue
			for shift in [36.,46.,56.,64.,76.]:
				var target:Vector2=(first+normal*shift).clamp(Vector2(14,14),Vector2(386,606))
				if target.distance_to(first)<30 or distance(corner,b.position,projection(target))>18:continue
				offer([corner],aiming_time+notice+1.5,"引它撞上折角","S")
				return
	state.retry=true

func _begin(player:Vector2):
	cancel("next_round")
	window={}
	actors={}
	var retry:bool=state.get("retry",false)
	state={}
	marks.clear()
	first=player
	origin=b.position
	move_reset()
	aim_move=Vector2.ZERO
	key=id
	turn+=1
	b._turn=turn
	hand=1. if turn%2 else -1.
	b._hand=hand
	var phase:int=(0 if b.hp>b.max_hp*.67 else (1 if b.hp>b.max_hp*.33 else 2)) if id==51 else int(b.hp<b.max_hp*.5)
	phase_turn=phase_turn+1 if phase==_last_phase else 1
	_last_phase=phase
	b._phase=phase
	quick=phase>0
	selected=turn%2==0 or retry or (id==51 and phase>0)
	notice=1.05 if id<=3 else .86
	aiming_time=1.1 if id==1 else 0.
	if id==1:_crease()
	else:aiming_time=Plan.prepare(self)
	b._round_time=-aiming_time
	b._active_until=notice
	b._new_round=INF
	aiming=aiming_time>0
	if not aiming:_lock(player)

func move_reset():
	motion=Vector2.ZERO
	moved=0.

func _lock(player:Vector2):
	aiming=false
	lock=player
	move_reset()
	origin=b.position
	destination=projection(lock)
	b._face_angle=origin.angle_to_point(player)
	b._focus=player
	b._pulses.clear()
	b._dashes.clear()
	b._active_until=notice
	if key==1:
		b._dash(origin,destination)
		var line=b._dashes[0]
		line.at=notice
		line.duration=maxf(.35,origin.distance_to(destination)/485.)
		b._active_until=line.at+line.duration
		if active() and (aim_move.length()<24 or distance(marks[0],origin,destination)>23):
			cancel("missed_aim")
	else:
		b._compose(player)
		for shot in b._pulses:shot.at+=notice-b.NOTICE
		for line in b._dashes:line.at+=notice-b.NOTICE
		Plan.lock(self)
		for shot in b._pulses:b._active_until=maxf(b._active_until,shot.at)
		for line in b._dashes:b._active_until=maxf(b._active_until,line.at+line.duration)
	b._last_target=player
	b._new_round=b._active_until+(1.32 if id<=3 else (1.07 if quick else 1.33))
	if turn==1:b._new_round=maxf(b._new_round,4.-elapsed)
	if active():b._new_round=maxf(b._new_round,window.end-elapsed+.15)

func attach(dot:Dictionary):
	if _emission==null:return
	dot.warm=0.
	dot.notice=0.
	dot.boss_round=turn
	if _emission.role!="":
		actors[_emission.role]=dot
		dot.boss_role=_emission.role
		dot.boss_prev=dot.p
		if active():window.participants.append(dot.entity_id)
	if not _emission.curve.is_empty():dot.boss_curve=_emission.curve

func actor(name:String)->Dictionary:
	var d:Dictionary=actors.get(name,{})
	if d.is_empty() or d.get("no_counter",false):return {}
	return d if a.dots.has(d) else {}

func advance(dt:float,player:Vector2):
	var left:=dt
	while left>EPS and b.hp>0:
		var ds:=minf(1./60,left)
		_step(ds,player)
		left-=ds
	b.queue_redraw()

func _step(dt:float,player:Vector2):
	delta=dt
	elapsed+=dt
	b._clock+=dt
	b._round_time+=dt
	b._blink=maxf(0.,b._blink-dt)
	b._beat=maxf(0.,b._beat-dt*6)
	stun=maxf(0.,stun-dt)
	intro=maxf(0.,intro-dt)
	b._sample-=dt
	if b._sample<=0:
		b._sample+=.48
		if b._history.size()==5:b._history.remove_at(0)
		b._history.append(player)
	if reserve>0 and elapsed+EPS>=reserve_end:reserve=0
	if not window.is_empty() and not window.resolved and elapsed+EPS>=window.end:cancel("timeout")
	valid()
	if b._round_time+EPS>=b._new_round:
		var phase:=0 if b.hp>b.max_hp*.67 else (1 if b.hp>b.max_hp*.33 else 2)
		if id==51 and turn and phase!=_last_phase and not _change:
			_change=true
			intro=.70
			b._new_round+=.70
		else:
			_change=false
			_begin(player)
	if aiming and b._round_time+EPS>=0:_lock(player)
	if not aiming and turn>0:Plan.update(self)
	if b.hp<=0:return
	b._charge=clampf(b._round_time/notice,0.,1.) if b._round_time<notice and turn else 0.
	if b._round_time>b._active_until and b._dashes.is_empty() and not active() and stun<=0 and not aiming and intro<=0:
		var target:Vector2=b._patrol(player)
		if id==1 and turn>0:target=Vector2(200,136)
		# The old imprint is a real destination next turn. Leave a clear
		# approach so it cannot be covered by the face during the read.
		if id==51 and memory.is_finite() and _last_phase==0:
			target=Vector2(292 if memory.x<200 else 108,134 if memory.y>225 else 305)
		b.position=b.position.move_toward(target,dt*(164 if id==1 else 73+id))
	last_pos=b.position
	while not b._dashes.is_empty() and b._round_time+EPS>=b._dashes[0].at:
		var dash=b._dashes[0]
		var k:=clampf((b._round_time-dash.at)/dash.duration,0,1)
		b.position=dash.a.lerp(dash.b,k if key==1 else smoothstep(0,1,k))
		if key==1 and valid() and distance(marks[0],last_pos,b.position)<=23:
			var away:bool=distance(player,origin,destination)>b.radius+a.hit_radius+8
			if away and motion.length()>=32 and enabled:
				b._dashes.clear()
				b._active_until=b._round_time
				b._new_round=b._round_time+1.32
				win(b.position)
				return
			cancel("unsafe_side")
		if k<1:break
		b._beat=1.
		b._dashes.pop_front()
		if key==1:cancel("missed_crease")
	for j in range(b._pulses.size()-1,-1,-1):
		var shot=b._pulses[j]
		if b._round_time+EPS<shot.at:continue
		b._pulses.remove_at(j)
		b._beat=1.
		if shot.point.distance_squared_to(player)<28*28:
			if state.has("required") and state.required.has(shot.role):cancel("lost_actor")
			continue
		_emission=shot
		b.orb.emit(shot.point,shot.velocity,shot.kind)
		if state.has("required") and state.required.has(shot.role) and not actors.has(shot.role):cancel("lost_actor")
		_emission=null

func defer_hit(dot:Dictionary)->bool:
	# At most two impacts can be deferred, during this one movement pass.
	# Both final positions are needed to sort pair contact vs pilot contact.
	if id!=2 or not active() or not state.get("accept",false):return false
	var role:String=dot.get("boss_role","")
	if role not in ["bubble_a","bubble_b"] or dot.get("boss_round",-1)!=turn:return false
	if dot!=actor(role) or actor("bubble_a").is_empty() or actor("bubble_b").is_empty():return false
	deferred_hits.append(dot)
	return true

func resolve():
	if b.hp<=0 or a.done:return
	if not deferred_hits.is_empty():
		Plan.resolve_bubbles(self,deferred_hits)
		deferred_hits.clear()
	elif valid() or sweeping():Plan.resolve(self)
	for d in actors.values():d.boss_prev=d.p

func draw():
	Marks.draw(self)

static func move_curve(d:Dictionary,dt:float)->bool:
	return Plan.Path.travel(d,dt)

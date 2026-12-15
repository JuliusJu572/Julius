extends SceneTree
## godot --headless -s tests/test_duel.gd
## Isolate a counter turn by removing unrelated waves. The controller below
## still sends real ordered drags through Arena and uses live collisions.
const Arena=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const Boss=preload("res://game/boss.gd")
const DT=1./60.
var errors:=0
var checks:=0
var context:=""
var probe:=false
var counted:=0
func _initialize():
	_run.call_deferred()

func check(ok:bool,reason:String):
	checks+=1
	if ok:return
	errors+=1
	if errors<24:push_error(context+" "+reason)

func fresh(id:int,phase:=0,isolated:=true):
	var a=Arena.new()
	root.add_child(a)
	a.setup(id*5,0,{"seed":7101,"practice_boss":id},Profile.new().data)
	a.dots.clear()
	a.items.clear()
	a.spawn_cd=INF
	a.wave_cd=INF
	a.item_cd=INF
	a.shot_cd=INF
	a.safe=0.
	a.paint.enabled=false
	var b=a.boss
	var c=b.duel
	if isolated:
		b._turn=1
		c.turn=1
		b._new_round=.1
	if phase:b.hit(b.max_hp*(.75 if phase==2 else .54))
	if id==51 and isolated:c.memory=Vector2(247,404)
	if id==23:
		for i in 3:
			var p:=Vector2(55,120).lerp(Vector2(200,388),.30+i*.19)
			a.add_dot(p,Vector2.ZERO,1,5.)
	if id==44:a.player=Vector2(242,420)
	if id==13:
		a.add_dot(Vector2(109,196),Vector2.ZERO,1,5.)
	a.target=a.player
	a.begin_drag(a.player)
	return a

func steer(a,c,action:String)->Vector2:
	var p:Vector2=a.player
	if action=="still":return p
	if c.key==1:
		if c.active() and c.aiming:
			if action=="early":return c.first+Vector2(-112,0)
			return c.origin+c.origin.direction_to(c.marks[0])*c.origin.distance_to(c.first)
		if c.turn and not c.aiming and c.b._round_time>=0 and action!="hit":
			return c.lock+Vector2(108 if c.lock.x<244 else -108,0)
	if c.id==51 and c.key==51 and c.b._phase==1:return Vector2(281,215)
	if not c.active():return p
	var s:Dictionary=c.state
	var t:float=c.b._round_time
	if c.id in c.Plan.Other.AIM:
		if c.aiming:return s.vane
		if c.id==6:return c.first-Vector2(31,0)
		if c.id in [31,36,46] and t<(c.notice if c.id==36 else s.release)+.37:
			return c.lock
		if c.id==39:return s.target+(s.target-c.b._dashes[0].b).normalized()*90 if not c.b._dashes.is_empty() else s.target+Vector2(73,-60)
		if c.id==44 and t<c.notice+1.73:return Vector2(213,318)
		if c.id==47:return Vector2(188,412) if t>1.46 else Vector2(254,431)
		return c.lock+Vector2(-117 if c.lock.x>=200 else 117,59)
	if c.id in [4,10,26,34,37,41]:
		if s.step==2:return s.mid+s.n*88
		var v:Vector2=c.marks[s.step]
		if t<s.opens:
			if c.id==4:return c.marks[0]-s.n*95
			if c.id==41:return c.marks[0]+Vector2(-42,0)
			return v+Vector2(0,59)
		if c.id==10 and s.step==1 and p.x<267:return Vector2(286,221)
		return v
	if c.id==7:
		if t<c.notice:return c.marks[0]
		return c.marks[1]
	if c.id==20:return c.marks[0]+Vector2(0,44 if t<c.notice else 0)
	if c.id==27:
		if not s.passed:return Vector2(84,388)
		return Vector2(272,396)
	if c.id in [8,14,16,18,19,22,24,28,30,33,38,43,45,48,50]:
		if c.id==33 and s.step==1:return c.marks[0]+Vector2(72,41)
		if c.id==16 and s.step==1:return c.marks[1]+Vector2(43,50)
		if s.has("gate"):
			var point:Vector2=(s.gate.l+s.gate.r)*.5
			if c.id==48 and point.y>580:return Vector2(202,610)
			return point+s.gate.n*38.
		if c.id==18:return c.marks[0]+Vector2(30,30)
		if c.id==48:return Vector2(202,610)
		if c.id==8:return c.marks[0]+Vector2(0,42)
		if c.id==30:return c.marks[0]-s.n*47
		if c.id==33:return c.marks[0]-s.n*37.
		if c.id in [24,28,43]:return Vector2(s.x,332)
		if c.id in [14,16,33,38,45,50]:return c.marks[s.step]-s.n*49
		return p
	match c.id:
		2:return Vector2(200-c.state.dir*64,416)
		3:
			if c.state.has("gate"):
				var gate=c.state.gate
				return (gate.l+gate.r)*.5-Vector2(0,48)
		13:
			if c.state.passed:return Vector2(365,305)
			return c.marks[0]+Vector2(61,35)
		15,51:
			if c.id==51 and c.b._phase==0:
				return c.marks[0] if c.aiming else c.marks[0]+Vector2(-99,0)
			if c.state.has("gate"):
				var g=c.state.gate
				return (g.l+g.r)*.5+g.n*36
			if c.id==15 and c.state.get("exit",false):return p
		23:
			if not c.aiming:return Vector2(327,406)
	return p

func trial(id:int,action:String,expect:bool,phase:=0,isolated:=true):
	context="boss %03d %s phase=%d"%( [id*5,action,phase] )
	var a=fresh(id,phase,isolated)
	var b=a.boss
	var c=b.duel
	var live=false
	var tick=0
	for i in 600:
		var goal:=steer(a,c,action)
		if action=="hit" and c.active():a.shield=1
		if action=="warp" and c.state.has("gate"):a.motion_epoch+=1
		var delta:Vector2=a.target.move_toward(goal,6.)-a.target
		a.drag_to(Vector2(200,390),delta/a.sensitivity)
		a.step(DT)
		if c.active():live=true
		tick=i
		if probe and i%10==0:
			print(context," ",i," ",a.player," ",b.position," ",c.state.get("step",0)," ",c.marks," ",c.state.get("gate",{})," ",c.actors.values().map(func(d):return d.p)," ",c.state.get("hits",{}))
		if a.done or c.wins>0 or (live and not c.active()) or (c.turn>=3 and not c.active()):break
	var succeeded:bool=c.wins==1 and a.counters==1
	check(succeeded==expect,"tick %d player=%s dead=%s offered=%d wins=%d reason=%s"%[tick,a.player,a.done,c.offered,c.wins,c.window.get("reason","none")])
	if expect and succeeded:
		counted+=1
		var hp:float=b.hp
		check(c.window.success and not c.win(a.player) and hp==b.hp,"idempotent counter")
		if c.window.reward=="P":
			for j in 4:b.auto_hit(1.)
			check(absf(hp-b.hp-4-.09*b.max_hp)<.001,"three successful followups")
	a.free()

func _run():
	var args=OS.get_cmdline_user_args()
	probe="--probe" in args
	for id in range(1,52):
		if probe and str(id) not in args:continue
		trial(id,"valid",true)
		if not probe:trial(id,"still",false)
		if id==51:
			trial(id,"valid",true,1)
			trial(id,"valid",true,2)
	if not probe:
		trial(1,"valid",true,0,false)
		trial(1,"early",false)
		trial(1,"hit",false)
		trial(3,"warp",false)
	print("Counter trials: %d successful paths, %d checks, %d failures."%[counted,checks,errors])
	quit(1 if errors else 0)

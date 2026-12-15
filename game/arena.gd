extends "res://game/art.gd"

signal finished(won:bool)

signal sound(name:String)
signal found(id:int)

const Feedback=preload("res://game/feedback.gd")
var feedback=Feedback.new()
const Brush=preload("res://game/brush.gd")
const Burst=preload("res://game/burst.gd")
var paper=preload("res://game/paper_skills.gd").new()
const Balance=preload("res://game/balance.gd")
const Endless=preload("res://game/endless.gd")
var director=Endless.new()
var boss_id=0
const Tricks = preload("res://game/tricks.gd")
var tricks=Tricks.new()
const COIN_ID = -1
const Icons = preload("res://game/icons.gd")
const Boss = preload("res://game/boss.gd")
const Stages = preload("res://game/stages.gd")
const ITEMS = [
	["爆墨","在原地炸开彩点"],["折光","十字贯穿"],["雷链","连接最近的敌人"],["卫星","用环绕的卫星撞开彩点"],["滚刷","从左向右扫过整张纸"],["花火","八方向散射"],
	["余烬","沿途留下火焰"],["灯罩","留在红灯下，消除靠近的彩点"],["复影","影子沿旧路线追击"],["霜迹","冰冻航迹附近的敌人"],["牵线","拉出一根清场线"],["闭环","沿绿线绕回起点，消除圈内彩点"],
	["纸盾","抵挡一次碰撞"],["蛛网","全场减速，新球半秒后入网"],["飞镖","旋转五秒，冲进彩点群"],["诱饵","吸引追踪球"],["风墙","推开附近敌人"],["回卷","受击时退回旧位置"],
	["引力","牵引并吞没敌人"],["纸鲨","跟着小鲨鱼吞掉彩点"],["倒带","敌人短暂反向"],["复印","延长下一件时效道具"],["磁铁","吸引附近道具"],["彩蛋","随机发动两件基础道具"],
	["炮台","原地扫射，金圈内安全"],["镜翼","沿中线镜像飞行，替你清路"],["棱镜","随朝向折射三道光"],
	["传送门","离开后再进圈，传到另一端"],["收束","从远处向拾取点收拢"],["弹星","五角星撞墙后继续弹跳"],
	["潮头","蓄力一秒，沿机头方向冲出"],["三浪","从拾取点向三面推开红浪"],["金库","一次获得 12 枚金币"],
	["感应盾","敌人靠近时自动震开一圈"],["分岔","击中彩点后向左右分裂"],["折扇","两把扇子原地转动清场"]
]
const COLORS = [RED,SKY,SUN,MINT,VIOLET,PINK,Color("00b3e6"),Color("ff8728"),Color("bc285e"),Color("72ca37")]
var level:int
var pressure=1.0
var pilot:int
var run_seed:int
var stage:Dictionary
var rng = RandomNumberGenerator.new()
# Relative strokes are recorded in order, even if several touch events arrive
# within one physics tick. We replay them in small spatial steps, with no speed cap.
var strokes:Array[Vector2]=[]
var hit_radius=5.3
var size_factor=1.0
var catch_radius=31.0
var area_factor=1.0
var ink_timer=0.0
var shot_period=.54
var player = Vector2(200,388)
var target = player
var angle = -PI/2
var elapsed = 0.0
var shield = 0
var safe = 1.6
var kills = 0
var hits = 0
var picked_count = 0
var chain = 0
var chain_best = 0
var combo = 0.0
var cheers=0.0
var cheer_face=0
var coins = 0
var exit_open = false
var gate_age=0.0
var previous_best = 0.0
var record = false
var boss
var dots = []
var blasts = []
var flakes = []
var paint=preload("res://game/paint.gd").new()
var items = []
var pools = []
var shots = []
var lines = []
var buffs = {}
var buff_total={}
var history = []
var loop = []
var loop_flash=PackedVector2Array()
var loop_time=0.0
var item_tip=-1
var impact_pos=Vector2.ZERO
var impact_color=RED
var warped=false
const Skywriting=preload("res://game/skywriting.gd")
var next_figure=25.0
var figure_index=0
var support_cd=1.2
var support_side=0
var decoy:Vector2
var anchor:Vector2
var hunter:Vector2
var hole:Vector2
var spawn_cd = 0.4
var wave_cd = 8.0
var item_cd = 1.0
var ink_cd = 0.0
var shot_cd = 0.0
var echo_cd = 0.0
var warning = 0.0
var formation = []
var wave_number = 0
var message = ""
var message_t = 0.0
var done = false
var touch = false
var density = 0.0
var relative = true
var sensitivity = 1.0
var offset = 0.0
var practice_item=-1
var gate_x = 200.0
var view_motion = true

func setup(at:int, id:int, snapshot:Dictionary, prefs:Dictionary):
	prepare_art()
	z_index=2
	paint.z_index=-1
	add_child(paint)
	level=at
	pressure=Balance.factor(level)
	pilot=id
	stage=Stages.info(level)
	run_seed=int(snapshot.get("seed",randi()))
	rng.seed=run_seed+stage.seed
	director.setup(run_seed)
	# Fixed plane traits only. Julius is the neutral baseline.
	match pilot:
		1:
			size_factor=.81
			hit_radius=4.3
		2:catch_radius=41
		3:ink_timer=3.8
		4:shot_period=.46
		5:
			shield=1
			size_factor=1.12
			hit_radius=6.0
		6:area_factor=1.1
	previous_best=prefs.best
	view_motion=prefs.motion
	relative=prefs.relative
	sensitivity=prefs.sensitivity
	offset=prefs.offset
	wave_cd=stage.period
	if stage.boss:start_boss(level/5,48.0+level*.23)
	# First set of dots telegraphs the goal while the arena waits for a drag.
	for i in (12 if stage.boss else (24 if not level else 18)):
		var p = Vector2(22+rng.randf()*356,30+rng.randf()*540)
		if p.distance_to(player)<136:
			p.x=18+rng.randf()*57 if i%2 else 325+rng.randf()*57
		if p.distance_to(Vector2(255,268))<60:p.y-=65
		add_dot(p,p.direction_to(player).rotated(rng.randf_range(-.54,.54))*rng.randf_range(37,65),1,5.8)
	practice_item=snapshot.get("practice_item",-1)
	if practice_item>=0:
		pickup(practice_item,player)
		safe=1.6
		coins=0
		# Show the spatial effects at the same scale as an actual run.
		for i in 24:_spawn()
	else:
		_spawn_item(24 if level in [0,1] else rng.randi_range(0,ITEMS.size()-1),Vector2(255,268))
	item_cd=2.6 if boss else 3.4

func begin_drag(p:Vector2):
	touch=true
	if not relative: drag_to(p,Vector2.ZERO)

func drag_to(p:Vector2,delta:Vector2):
	if not touch:return
	target=(target+delta*sensitivity if relative else p-Vector2(0,offset)).clamp(Vector2(9,7),Vector2(391,610))
	if strokes.is_empty() or target!=strokes.back():strokes.append(target)

func end_drag():
	touch=false

func cancel_drag():
	end_drag()
	strokes.clear()
	target=player

func _collect():
	for i in range(items.size()-1,-1,-1):
		var item=items[i]
		if player.distance_to(item.p)>=catch_radius:continue
		items.remove_at(i)
		if item.id==COIN_ID:
			coins+=4
			sound.emit("pickup")
		else:pickup(item.id,item.p)

func _stroke_to(dest:Vector2):
	if dest==player:return
	angle=player.angle_to_point(dest)
	var origin=player
	var steps=ceili(origin.distance_to(dest)/4.0)
	for j in steps:
		player=origin.lerp(dest,float(j+1)/steps)
		_collect()
		if buffs.has(11):_trace_loop()
		if buffs.has(33):paper.guard(self)
		if tricks.warp(self):
			warped=true
			return
		if boss and boss.position.distance_to(player)<boss.radius+hit_radius:
			_hurt()
			if done:return
		for i in range(dots.size()-1,-1,-1):
			var d=dots[i]
			if d.p.distance_squared_to(player)>pow(hit_radius+d.r,2): continue
			if safe>0 or buffs.has(14) or tricks.protected(self,player):destroy(i)
			else:
				_hurt(d.p,d.col)
				if done or target==player:return
				break
		if exit_open and absf(player.x-gate_x)<52 and player.y<23:
			done=true
			finished.emit(true)
			return

func announce(s:String,seconds:=1.5):
	message=s
	item_tip=-1
	message_t=seconds

func start_boss(idx:int,hp:float):
	boss_id=idx
	boss=Boss.new()
	boss.reduced_motion=not view_motion
	add_child(boss)
	boss.orb.connect(_boss_orb)
	boss.setup(idx,hp)

func dismiss_visitor(won:bool):
	var center=boss.position
	boss.queue_free()
	boss=null
	boss_id=0
	shots.clear()
	director.end_visit(elapsed,won)
	wave_cd=5.5
	spawn_cd=.85
	if won:
		coins+=10
		burst(center,136,SUN)
		announce("击退首领   +10",1.6)
		sound.emit("clear")
	else:
		announce("首领离开",1.25)

func _boss_orb(p:Vector2,v:Vector2,kind:int):
	if exit_open or done or dots.size()>=155:return
	add_dot(p,v,kind,5.6,7.8)
	var d=dots.back()
	match boss_id:
		3,16:
			d.col=Color("28affb")
			d.kind=6
			d.v.y-=64 if boss_id==3 else 0
		2:
			d.col=Color("779fe9")
			d.kind=7
		31:
			d.col=PINK
			d.shape="heart"
		18,25,27:d.col=Color("42b5f5")

func add_dot(p:Vector2,v:Vector2,kind:int,r:float,ttl:=14.0):
	if dots.size()>=155: return
	dots.append({"p":p,"v":v,"r":r,"kind":kind,"col":COLORS[rng.randi_range(0,COLORS.size()-1)],
		"web_delay":.5 if buffs.has(13) else 0.0,"ttl":ttl,"age":0.0,"speed":v.length()})

func _spawn():
	var p:Vector2
	var edge = rng.randi_range(0,3)
	var a = rng.randf()
	match edge:
		0:p=Vector2(-7,620*a)
		1:p=Vector2(407,620*a)
		2:p=Vector2(400*a,-7)
		_:p=Vector2(400*a,627)
	if p.distance_to(player)<130: p=Vector2(400,620)-p
	var kind = 1
	if rng.randf()<.16+density*.33:
		kind = [0,0,2,3,4,5][rng.randi_range(0,clampi(int(2+density*5),1,5))]
	var speed = rng.randf_range(53,80)+density*52
	var aim = player
	if kind==3:
		aim=player+player.direction_to(target)*55
		speed*=1.38
	add_dot(p,p.direction_to(aim).rotated(rng.randf_range(-.35,.35))*speed,kind,10.0 if kind==5 else rng.randf_range(4.7,7.3))

func _spawn_item(id:int,p:Vector2):
	items.append({"id":id,"p":p,"ttl":9.0})

func pickup(id:int,p:Vector2,bonus:=false):
	if not bonus:
		if practice_item<0: picked_count+=1
		found.emit(id)
		coins+=1
		announce(ITEMS[id][0]+"   "+ITEMS[id][1],2.1)
		item_tip=id
		if view_motion: feedback.activate(id,p if id in [0,1,2,4,5,7,10,15,18,24,27,28] else player,0 if id==4 else angle)
		if pilot==4: burst(p,37,VIOLET)
		safe=maxf(safe,.28)
	var scale_t = (1.35 if buffs.has(21) else 1.0)
	if id>=30:
		paper.activate(self,id,p,angle)
	elif id>=24:
		buffs.erase(21)
		buffs[id]=Tricks.DURATION[id-24]*scale_t
		tricks.activate(id,p,angle)
		if id==24:tricks.post_duration=buffs[id]
	if id in [3,6,8,9,10,11,13,14,15,16,18,19,20,22]:
		buffs.erase(21)
		buffs[id]=[0,0,0,4.2,0,0,4.8,0,5,6,4.5,6.5,0,4,5,5,4,0,4.5,5,2.2,0,8][id]*scale_t
	match id:
		0:burst(p,168,RED)
		1:
			beam(Vector2(p.x,0),Vector2(p.x,620),26)
			beam(Vector2(0,p.y),Vector2(400,p.y),26)
		2:
			var start = p
			for i in 9:
				if dots.is_empty(): break
				var dest = nearest(start)
				beam(start,dest,9)
				start=dest
		4:pools.append({"p":Vector2(-20,310),"r":21.0,"kind":4,"t":2.0})
		5:
			for i in 8: beam(p,p+Vector2.from_angle(i*PI/4)*214,10)
		7:pool(p,69,3.0,7)
		10:anchor=p
		11:loop=[player]
		12:shield=mini(2,shield+1)
		15:decoy=p
		17:buffs[17]=999.0
		18:hole=p
		19:hunter=p
		21:buffs[21]=999.0
		23:
			pickup(rng.randi_range(0,5),p,true)
			pickup(rng.randi_range(6,16),p,true)
	if buffs.has(id):buff_total[id]=buffs[id]
	if boss and not bonus: boss.hit(3.2)

func nearest(p:Vector2)->Vector2:
	var best = player
	var dist = INF
	for d in dots:
		var dd = p.distance_squared_to(d.p)
		if dd<dist:
			best=d.p
			dist=dd
	return best

func pool(p:Vector2,r:float,t:float,id:int):
	if pools.size()<42: pools.append({"p":p,"r":r*area_factor,"kind":id,"t":t})

func burst(p:Vector2,r:float,col:Color):
	var extent = r*area_factor
	blasts.append({"p":p,"r":extent,"t":0.0,"col":col})
	for i in range(dots.size()-1,-1,-1):
		if p.distance_to(dots[i].p)<extent+dots[i].r: destroy(i)
	if boss and p.distance_to(boss.position)<extent+boss.radius: boss.hit(2)

func beam(a:Vector2,b:Vector2,r:float):
	lines.append({"a":a,"b":b,"r":r*area_factor,"t":.32})
	for i in range(dots.size()-1,-1,-1):
		var p = dots[i].p
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<r*area_factor+dots[i].r: destroy(i)

func destroy(i:int):
	var d = dots[i]
	dots.remove_at(i)
	paint.stain(d.p,d.r*1.36,d.col,kills+level*17)
	if flakes.size()<130:
		for k in (4 if view_motion else 1):
			flakes.append({"p":d.p,"v":Vector2.from_angle(randf()*TAU)*randf_range(55,170),"c":d.col,"life":.35})
	if combo<=0: chain=0
	combo=.85
	chain+=1
	if chain in [8,20,40,80] and view_motion:
		cheers=.71
		cheer_face=5 if chain<20 else (30 if chain<40 else 10)
	chain_best=maxi(chain,chain_best)
	kills+=1
	# Preserve every stamp on the original sheet. Calm only its display layer.
	if paint.enabled:paint.self_modulate.a=lerpf(1,.40,smoothstep(55,320,kills))
	if not exit_open:
		if kills%4==0: coins+=1
	if echo_cd<=0:
		sound.emit("pop")
		echo_cd=.06

func _hurt(contact:Vector2=Vector2.INF,tint:Color=RED):
	if safe>0 or buffs.has(14) or tricks.protected(self,player): return
	hits+=1
	if shield>0 or buffs.has(17):
		if shield>0: shield-=1
		else:
			buffs.erase(17)
			player=history[0] if history.size()>0 else Vector2(200,390)
			target=player
		safe=1.75
		sound.emit("hit")
		burst(player,75,SKY)
	else:
		impact_pos=contact if contact.is_finite() else player
		impact_color=tint
		done=true
		queue_redraw()
		finished.emit(false)

func _trace_loop():
	if loop.is_empty():loop=[player]
	if loop.back().distance_to(player)<7.0:return
	loop.append(player)
	if loop.size()>180:loop.pop_front()
	# Only close a real circuit, never trigger by trembling in place.
	if loop.size()<10:return
	for j in range(loop.size()-9):
		if player.distance_to(loop[j])>16:continue
		var shape=PackedVector2Array(loop.slice(j))
		var area:=0.0
		for k in shape.size():area+=shape[k].cross(shape[(k+1)%shape.size()])
		if absf(area)<1500:continue
		for i in range(dots.size()-1,-1,-1):
			if Geometry2D.is_point_in_polygon(dots[i].p,shape):destroy(i)
		loop_flash=shape
		loop_time=.38
		loop=[player]
		burst(player,40,MINT)
		announce("闭环   区域清除",.8)
		break

func _status(dt:float):
	feedback.step(dt)
	loop_time-=dt
	for k in buffs.keys():
		buffs[k]-=dt
		if buffs[k]<=0: buffs.erase(k)
	for arr in [lines,pools,flakes,blasts,items]:
		for i in range(arr.size()-1,-1,-1):
			var e = arr[i]
			if e.has("ttl"):
				e.ttl-=dt
				if e.ttl<=0: arr.remove_at(i)
			elif e.has("life"):
				e.life-=dt
				e.p+=e.v*dt
				e.v*=exp(-5*dt)
				if e.life<=0: arr.remove_at(i)
			elif e.has("col"):
				e.t+=dt
				if e.t>.4: arr.remove_at(i)
			else:
				e.t-=dt
				if e.get("kind",-1)==4: e.p.x+=220*dt
				if e.t<=0: arr.remove_at(i)
	ink_cd-=dt
	if ink_cd<=0:
		ink_cd=.075
		history.append(player)
		if history.size()>24: history.pop_front()
		if buffs.has(6): pool(player,19,1.25,6)
		if buffs.has(9): pool(player,22,1.15,9)
	if pilot==3:
		ink_timer-=dt
		if ink_timer<=0 and history.size()>=4 and player.distance_to(history[-4])>=16:
			ink_timer=3.8
			pool(player,21,1.8,7)
	if buffs.has(19): hunter=hunter.move_toward(nearest(hunter),dt*318)

func _in_effect(d,dt:float)->bool:
	var p:Vector2=d.p
	if tricks.clears(self,p,d.r):return true
	if buffs.has(3):
		for j in 3:
			if p.distance_to(satellite(j))<16: return true
	if buffs.has(8) and not history.is_empty() and p.distance_to(history[history.size()/2])<22: return true
	if buffs.has(10) and p.distance_to(Geometry2D.get_closest_point_to_segment(p,anchor,player))<9: return true
	if buffs.has(16) and p.distance_to(player)<85: d.p+=player.direction_to(p)*dt*188
	if buffs.has(18):
		d.p=d.p.move_toward(hole,dt*145)
		if p.distance_to(hole)<28:return true
	if buffs.has(19) and hunter.distance_to(p)<29+d.r:return true
	if buffs.has(14) and player.distance_to(p)<32+d.r:return true
	for area in pools:
		if area.kind==4:
			if absf(area.p.x-p.x)<area.r+d.r: return true
		elif area.p.distance_squared_to(p)<area.r*area.r:
			if area.kind==9: continue
			else: return true
	return false

func satellite(i:int)->Vector2:
	return player+Vector2.from_angle(elapsed*5+TAU*i/3)*46*area_factor

func _move_dots(dt:float):
	for i in range(dots.size()-1,-1,-1):
		var d = dots[i]
		var t = dt*(.37 if buffs.has(13) and d.age>=d.get("web_delay",0.0) else 1.0)
		if pilot==7 and d.p.distance_squared_to(player)<8100: t*=.9
		d.ttl-=dt
		d.age+=dt
		if d.ttl<=0 or not Rect2(-24,-24,448,668).has_point(d.p):
			dots.remove_at(i)
			continue
		if d.kind==6:d.v.y=minf(244,d.v.y+t*165)
		if d.kind==1 or d.kind==5:
			var aim = decoy if buffs.has(15) else player
			var a = d.v.angle()
			var turn = (1.6 if d.kind==1 else 1.2)+density*.58
			d.v=Vector2.from_angle(rotate_toward(a,d.p.angle_to_point(aim),t*turn))*d.speed
		if d.kind==2:
			if (d.p.x<4 and d.v.x<0) or (d.p.x>396 and d.v.x>0): d.v.x*=-1
			if (d.p.y<4 and d.v.y<0) or (d.p.y>616 and d.v.y>0): d.v.y*=-1
		if not pools.is_empty():
			for area in pools:
				if area.kind==9 and area.p.distance_squared_to(d.p)<area.r*area.r:
					t*=.18
					break
		if d.kind==4 and fmod(d.age,2.5)<.8: t*=.16
		d.p+=d.v*pressure*t*(-1 if buffs.has(20) else 1)
		if _in_effect(d,t):
			destroy(i)
			continue
		var dist = player.distance_to(d.p)-d.r-hit_radius
		if dist<0:
			if safe<=0 and not buffs.has(14) and not tricks.protected(self,player):
				_hurt(d.p,d.col)
				break
			destroy(i)

func _advance_boss(dt:float):
	boss.step(dt*pressure,player)
	shot_cd-=dt
	if shot_cd<=0:
		shots.append(player)
		shot_cd=shot_period
	for i in range(shots.size()-1,-1,-1):
		shots[i]=shots[i].move_toward(boss.position,dt*430)
		if shots[i].distance_to(boss.position)<=boss.radius:
			boss.hit(1.0)
			shots.remove_at(i)
	if boss.hp<=0:
		if level==0:
			dismiss_visitor(true)
			return
		for i in 9:
			var pt=(boss.position+Vector2.from_angle(i*TAU/9)*64).clamp(Vector2(22,25),Vector2(378,590))
			_spawn_item(COIN_ID,pt)
		boss.queue_free()
		boss=null
		shots.clear()
		open_gate()
	elif boss.position.distance_to(player)<boss.radius+hit_radius: _hurt()

func open_gate():
	exit_open=true
	announce("出口开启  ·  飞向上方",3)
	sound.emit("clear")

func step(dt:float):
	if done: return
	elapsed+=dt
	if exit_open:gate_age+=dt
	safe-=dt
	combo-=dt
	cheers-=dt
	echo_cd-=dt
	message_t-=dt
	density=stage.difficulty if level else minf(1.65,elapsed/215)
	if level==0 and previous_best>1 and not record and elapsed>previous_best:
		record=true
		announce("刷新最佳纪录")
		sound.emit("record")
	warped=false
	if strokes.is_empty():
		if target!=player: _stroke_to(target)
	else:
		for dest in strokes:
			_stroke_to(dest)
			if done or warped:break
		strokes.clear()
	if done:return
	_status(dt)
	if level==0 and practice_item<0:director.update(self,dt)
	if not exit_open:
		if level and not stage.boss and elapsed>=stage.time: open_gate()
		spawn_cd-=dt*pressure
		if spawn_cd<=0 and not director.pending:
			_spawn()
			spawn_cd=(.65 if boss else maxf(.10,.51-density*.33-minf(elapsed*.002,.12)))
		if director.breathe>0:spawn_cd=1.15
		item_cd-=dt
		if item_cd<=0:
			var item=rng.randi_range(0,ITEMS.size()-1)
			if boss and rng.randf()<.45: item=rng.randi_range(0,6)
			_spawn_item(item if practice_item<0 else practice_item,Vector2(rng.randf_range(39,361),rng.randf_range(70,544)))
			item_cd=rng.randf_range(3.1,5.0)
		if not boss and not director.pending: _waves(dt)
		if not director.pending and director.breathe<=0 and practice_item<0:_refill(dt)
	if buffs.has(22):
		for item in items:
			if item.p.distance_to(player)<160:item.p=item.p.move_toward(player,dt*230)
	_collect()
	if boss: _advance_boss(dt)
	if done:return
	tricks.step(self,dt)
	paper.step(self,dt)
	if buffs.has(33):paper.guard(self)
	_move_dots(dt)
	if done:return
	if exit_open and absf(player.x-gate_x)<52 and player.y<23:
		done=true
		finished.emit(true)

	queue_redraw()

func _refill(dt:float):
	# Independent, wide fans enter from the edges. These are slower than
	# pursuit dots. Replenishment is bounded and leaves an exit in the fan.
	support_cd-=dt*pressure
	if support_cd>0:return
	var cap=60 if boss else (int(36+minf(elapsed*.50,50)) if not level else int(33+density*27))
	var count=4 if boss else (4 if not level else 3)
	support_cd=1.12 if boss else (maxf(.61,1.04-density*.52) if not level else 1.26)
	# A particularly effective sweep can empty the opening in a second.
	# Stream fresh targets from the perimeter without spawning on a finger.
	if not level and not boss and dots.size()<24:
		count=6
		support_cd=.48
	count=mini(count,cap-dots.size())
	if count<=0:return
	support_side=(support_side+1)%4
	var center=Vector2(200,310)
	for i in count:
		var u=fposmod((i+.5)/count+elapsed*.092,1.0)
		var p:Vector2
		match support_side:
			0:p=Vector2(400*u,-6)
			1:p=Vector2(406,620*u)
			2:p=Vector2(400*u,626)
			_:p=Vector2(-6,620*u)
		if player.distance_to(p)<145:p=2*center-p
		var dest=center.lerp(player,.53)+Vector2.from_angle(elapsed+i*2.4)*113
		var v=p.direction_to(dest)*(50.0+18*sin(i+elapsed)+density*22)
		add_dot(p,v,0,4.6+i*.46,11.0)

func _waves(dt:float):
	wave_cd-=dt
	if warning>0:
		warning-=dt
		if warning<=0:
			for spec in formation:
				if spec[0].distance_to(player)<=72 or dots.size()>=155:continue
				add_dot(spec[0],spec[1],spec[2],6.0,8)
				if spec.size()>3:dots.back().col=spec[3]
			formation.clear()
	if wave_cd<=0:
		wave_number+=1
		var pat = Stages.pattern_for(stage,wave_number) if level else director.next_pattern(elapsed,wave_number)
		if not level and practice_item<0 and elapsed>=next_figure and dots.size()<=62:
			formation=Skywriting.wave(figure_index)
			figure_index+=1
			next_figure=elapsed+26
		else:
			formation=Stages.wave(pat,wave_number,history.front() if history.size()>0 else player,density)
		warning=.95
		wave_cd=stage.period if level else maxf(3.7,10-density*4.8)

func _gate():
	var open=smoothstep(0,.27,gate_age) if view_motion else float(exit_open)
	var edge=MINT if exit_open else Color("bfc8d0")
	for side in [-1,1]:
		var q=Vector2(gate_x+side*52,3)
		line(q,Vector2(gate_x+side*200,3),edge,4)
		disk(q,4.5,edge)
		line(Vector2(gate_x+side*197,2),Vector2(gate_x+side*197,19),edge,4)
		var x=gate_x+side*(26+52*open)
		draw_rect(Rect2(x-26,0,52,10),INK)
		for i in 4:
			var base=Vector2(x-26+i*13,0)
			poly([base,base+Vector2(7,0),base+Vector2(13,10),base+Vector2(6,10)],SUN)
		line(Vector2(side*200+gate_x,618),Vector2(side*179+gate_x,618),RULE,3)
		line(Vector2(side*198+gate_x,618),Vector2(side*198+gate_x,601),RULE,3)
	if exit_open:
		var f=fmod(elapsed*27,14) if view_motion else 4
		for i in 3:glyph("up",Vector2(gate_x,52-f-13*i),1,Color(MINT,.98-.28*i))

func _draw():
	if level>0:
		_gate()
	for spec in formation:
		var p = spec[0]
		if spec.size()>3:
			ring(p,7+warning*2,Color(spec[3],.88),1.85)
			continue
		ring(p,7+warning*6,Color(RED,.74),1.35)
		line(p,p+spec[1].normalized()*25,Color(RED,.58),1.6)
	for effect in blasts:
		if view_motion and effect.col==RED and effect.r>=160:
			Burst.blast(self,effect.p,effect.r,effect.t)
			continue
		var fade = maxf(0,1.0-effect.t/.4)
		var r = (1.0-fade*fade)*effect.r
		if r>.5:
			disk(effect.p,r,Color(effect.col,.15*fade))
			ring(effect.p,r,Color(effect.col,fade),6*fade+.2)
			for i in 6:
				var start=i*PI/3+.3*fade
				draw_arc(effect.p,r*.86,start,start+.65,18,Color(effect.col,fade*.72),2.4,true)
	for l in lines:
		if view_motion and l.r>=25:
			Burst.ray(self,l.a,l.b,l.r,l.t)
			continue
		var f=clampf(l.t/.32,0,1)
		var v=l.a.direction_to(l.b)
		var off=v.orthogonal()*l.r*.82*sqrt(f)
		line(l.a,l.b,Color(SKY,f*.20),2*l.r*sqrt(f))
		line(l.a+off,l.b+off,Color(SKY,f*.96),2.1)
		line(l.a-off,l.b-off,Color(SKY,f*.96),2.1)
		line(l.a,l.b,Color(SUN,f),l.r*.57*sqrt(f))
		line(l.a,l.b,Color.WHITE,1.6*f)
	for area in pools:
		if area.kind in [4,6,7]:
			Brush.pool(self,area)
			continue
		var col=SKY
		var a = minf(1,area.t*3)
		disk(area.p,area.r,Color(col,.18*a))
		ring(area.p,area.r,Color(col,.63*a),1.25)
		disk(area.p,area.r*.36,Color(col,.24*a))
	if buffs.has(3):
		ring(player,46*area_factor,Color(VIOLET,.35),1)
		for j in 3: disk(satellite(j),9,VIOLET)
	if buffs.has(8) and not history.is_empty(): plane(history[history.size()/2],12,angle,4)
	if buffs.has(10):
		line(anchor,player,VIOLET,4)
		ring(anchor,7,VIOLET)
	if loop_time>0 and loop_flash.size()>=3:
		var alpha=loop_time/.38
		var mesh=Geometry2D.triangulate_polygon(loop_flash)
		for k in range(0,mesh.size(),3):
			poly([loop_flash[mesh[k]],loop_flash[mesh[k+1]],loop_flash[mesh[k+2]]],Color(MINT,.29*alpha))
		draw_polyline(loop_flash,Color(MINT,.8*alpha),4,true)
	if buffs.has(11) and not loop.is_empty():
		if loop.size()>1:
			path(loop,Color(MINT,.19),7)
			path(loop,MINT,2.4)
		var first=loop.front()
		ring(first,12+2*sin(elapsed*7),MINT,2)
		sparkle(first,7,MINT)
		if loop.size()>10 and player.distance_to(first)>30:
			draw_dashed_line(player,first,Color(MINT,.6),1.4,6.0,true,true)
			var v=player.direction_to(first)
			var tip=first-v*22
			poly([tip,tip-v*9+v.orthogonal()*4,tip-v*9-v.orthogonal()*4],MINT)
	if buffs.has(15): plane(decoy,14,elapsed,2)
	if buffs.has(16): ring(player,83,Color(SKY,.5),2.0)
	if buffs.has(18):
		disk(hole,21,INK)
		for i in 3: draw_arc(hole,28,5*elapsed+2*i,5*elapsed+2*i+1.35,14,VIOLET,4,true)
	Brush.draw(self)
	paper.draw(self)
	tricks.draw(self)
	if view_motion:feedback.draw(self)
	for shot in shots:
		disk(shot,4.5,INK)
		disk(shot,3.0,SUN)
	for item in items:
		var p = item.p
		if item.id==COIN_ID:
			glyph("coin",p,.8)
			continue
		if item.ttl<1.8 and fmod(item.ttl,.24)<.08: continue
		draw_set_transform(p,0)
		var hue=Feedback.HUES[item.id]
		var span=27.0
		draw_polygon(regular(6,span+2.8),PackedColorArray([Color.WHITE]))
		draw_polygon(regular(6,span+1.0),PackedColorArray([INK]))
		draw_polygon(regular(6,span-.85),PackedColorArray([Color.WHITE]))
		poly([Vector2(-6,-24.8),Vector2(0,-27.9),Vector2(6,-24.8),Vector2(0,-21.9)],hue)
		draw_set_transform(Vector2.ZERO)
		Icons.draw(self,item.id,p,18.6)
	for d in dots:
		var p = d.p
		var c = d.col
		var radius=d.r*1.38
		if d.kind==6:
			var v=d.v.normalized()
			var side=v.orthogonal()*radius*.92
			poly([p-side,p-v*17,p+side],c)
		elif d.kind==7:
			ring(p,radius+1,c,1.7)
			disk(p-Vector2(2,2),1.7,c)
			continue
		elif d.get("shape","")=="heart":
			for k in [-1,1]: disk(p+Vector2(4.4*k,-3),5.9,c)
			poly([p+Vector2(-9.5,-.4),p+Vector2(9.5,-.4),p+Vector2(0,11)],c)
			continue
		elif d.kind==3: line(p,p-d.v.normalized()*16,Color(c,.48),3)
		if kills>=65:disk(p,radius+1.15,Color(1,1,1,.86))
		disk(p,radius,c)
		if d.kind==2 or d.kind==5: disk(p,radius*.42,PAPER)
		if d.kind==4: line(p-Vector2(3,0),p+Vector2(3,0),PAPER,2)
	for flake in flakes:
		disk(flake.p,2.7*flake.life/.35,flake.c)
	if cheers>0 and not done and view_motion:
		var zoom=smoothstep(0,.11,cheers)*(1-smoothstep(.57,.71,cheers))
		var offset=Vector2(33,-38-5*(.71-cheers))
		if player.x>340:offset.x=-33
		if player.y<62:offset.y=38
		var q=player+offset
		disk(q,16*zoom,Color(INK,.22))
		disk(q,15*zoom,Color.WHITE)
		disk(player+offset*.63,3*zoom,Color.WHITE)
		draw_texture_rect(Boss.Atlas.FACES[cheer_face][2],Rect2(q-Vector2.ONE*12*zoom,Vector2.ONE*24*zoom),false)
	if safe>0 and elapsed>0 and not (combo>.45 and chain>=7) and not buffs.has(14) and not tricks.protected(self,player):
		ring(player,29+sin(elapsed*8),Color(SKY,minf(.86,4*safe)),1.6)
	for i in shield: ring(player,31+i*4,Color(MINT,.94),2.1)
	if buffs.has(17): ring(player,27,VIOLET,1.5)
	plane(player,21.5*size_factor,angle,pilot)
	if done and not (exit_open and player.y<23 and absf(player.x-gate_x)<52):
		# This is rendered before the one-frame readback used by the gallery.
		for i in 8:
			var v=Vector2.from_angle(i*PI/4+.22)
			var q=impact_pos+v*13
			poly([q+v.orthogonal()*2,q+v*(10 if i%2 else 17),q-v.orthogonal()*2],impact_color)
		disk(impact_pos,5,impact_color)
		disk(impact_pos,2.5,PAPER)

extends "res://game/art.gd"

signal finished(won:bool)

signal sound(name:String)
signal found(id:int)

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
	["爆墨","扩散清场"],["折光","十字贯穿"],["雷链","连接最近的敌人"],["卫星","环绕清除"],["刷子","向上扫过场地"],["花火","八方向散射"],
	["余烬","沿途留下火焰"],["印章","原地布下墨池"],["复影","影子沿旧路线追击"],["霜迹","冰冻航迹附近的敌人"],["牵线","拉出一根清场线"],["闭环","绕圈消除圈内敌人"],
	["纸盾","抵挡一次碰撞"],["慢镜","放慢全部敌人"],["穿透","短时间无敌"],["诱饵","吸引追踪球"],["风墙","推开附近敌人"],["回卷","受击时退回旧位置"],
	["引力","牵引并吞没敌人"],["纸鹤","自动追击敌人"],["倒带","敌人短暂反向"],["复印","延长下一件时效道具"],["磁铁","吸引附近道具"],["彩蛋","随机发动两件基础道具"],
	["灯塔","旋转的金色方格扫过敌群"],["镜翼","沿中线镜像飞行，替你清路"],["棱镜","随朝向折射三道光"],
	["对折","飞离后再进圈，从另一头跃出"],["收束","从远处向拾取点收拢"],["弹星","五角星撞墙后继续弹跳"]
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
var catch_radius=26.0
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
var coins = 0
var exit_open = false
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
var history = []
var loop = []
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
		2:catch_radius=34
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
	for i in (3 if stage.boss else 7):
		var p = Vector2(22+rng.randf()*356,30+rng.randf()*540)
		if p.distance_to(player)<155: p.y=80+i*14
		add_dot(p,p.direction_to(player)*39,1,6.0)
	practice_item=snapshot.get("practice_item",-1)
	if practice_item>=0:
		pickup(practice_item,player)
		safe=1.6
		coins=0
		# Show the spatial effects at the same scale as an actual run.
		for i in 24:_spawn()
	else:
		_spawn_item(24 if level in [0,1] else rng.randi_range(0,ITEMS.size()-1),Vector2(255,268))
	item_cd=2.6 if boss else 5.0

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
		if boss and boss.position.distance_to(player)<boss.radius+hit_radius:
			_hurt()
			if done:return
		for i in range(dots.size()-1,-1,-1):
			var d=dots[i]
			if d.p.distance_squared_to(player)>pow(hit_radius+d.r,2): continue
			if safe>0 or buffs.has(14):destroy(i)
			else:
				_hurt()
				if done or target==player:return
				break
		if exit_open and absf(player.x-gate_x)<52 and player.y<23:
			done=true
			finished.emit(true)
			return

func announce(s:String,seconds:=1.5):
	message=s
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
		"ttl":ttl,"age":0.0,"speed":v.length()})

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
		sound.emit("pickup")
		found.emit(id)
		coins+=1
		announce(ITEMS[id][0],.75)
		if pilot==4: burst(p,37,VIOLET)
		safe=maxf(safe,.28)
	var scale_t = (1.35 if buffs.has(21) else 1.0)
	if id>=24:
		buffs.erase(21)
		buffs[id]=Tricks.DURATION[id-24]*scale_t
		tricks.activate(id,p,angle)
	if id in [3,6,8,9,10,11,13,14,15,16,18,19,20,22]:
		buffs.erase(21)
		buffs[id]=[0,0,0,4.2,0,0,4.8,0,5,6,4.5,6.5,0,4,2.6,5,4,0,4.5,5,2.2,0,8][id]*scale_t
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
		4:pools.append({"p":Vector2(200,626),"r":16.0,"kind":4,"t":2.2})
		5:
			for i in 8: beam(p,p+Vector2.from_angle(i*PI/4)*214,10)
		7:pool(p,46,4.5,7)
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
	paint.stain(d.p,d.r,d.col,kills+level*17)
	if flakes.size()<130:
		for k in (4 if view_motion else 1):
			flakes.append({"p":d.p,"v":Vector2.from_angle(randf()*TAU)*randf_range(55,170),"c":d.col,"life":.35})
	if combo<=0: chain=0
	combo=.85
	chain+=1
	chain_best=maxi(chain,chain_best)
	kills+=1
	if not exit_open:
		if kills%4==0: coins+=1
	if echo_cd<=0:
		sound.emit("pop")
		echo_cd=.06

func _hurt():
	if safe>0 or buffs.has(14): return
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
		done=true
		finished.emit(false)

func _status(dt:float):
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
				if e.get("kind",-1)==4: e.p.y-=310*dt
				if e.t<=0: arr.remove_at(i)
	ink_cd-=dt
	if ink_cd<=0:
		ink_cd=.075
		history.append(player)
		if history.size()>24: history.pop_front()
		if buffs.has(6): pool(player,13,1.0,6)
		if buffs.has(9): pool(player,22,1.15,9)
		if buffs.has(11) and (loop.is_empty() or player.distance_to(loop[-1])>6):
			loop.append(player)
			for j in range(loop.size()-8):
				if player.distance_to(loop[j])<24:
					var pts=PackedVector2Array(loop.slice(j))
					for i in range(dots.size()-1,-1,-1):
						if Geometry2D.is_point_in_polygon(dots[i].p,pts): destroy(i)
					burst(player,40,MINT)
					loop=[player]
					break
	if pilot==3:
		ink_timer-=dt
		if ink_timer<=0 and history.size()>=4 and player.distance_to(history[-4])>=16:
			ink_timer=3.8
			pool(player,21,1.8,7)
	if buffs.has(19): hunter=hunter.move_toward(nearest(hunter),dt*265)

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
	if buffs.has(19) and hunter.distance_to(p)<22:return true
	for area in pools:
		if area.kind==4:
			if absf(area.p.y-p.y)<area.r: return true
		elif area.p.distance_squared_to(p)<area.r*area.r:
			if area.kind==9: continue
			else: return true
	return false

func satellite(i:int)->Vector2:
	return player+Vector2.from_angle(elapsed*5+TAU*i/3)*46*area_factor

func _move_dots(dt:float):
	for i in range(dots.size()-1,-1,-1):
		var d = dots[i]
		var t = dt*(.45 if buffs.has(13) else 1.0)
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
			if safe<=0 and not buffs.has(14):
				_hurt()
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
	safe-=dt
	combo-=dt
	echo_cd-=dt
	message_t-=dt
	density=stage.difficulty if level else minf(1.65,elapsed/215)
	if level==0 and previous_best>1 and not record and elapsed>previous_best:
		record=true
		announce("刷新最佳纪录")
		sound.emit("record")
	if strokes.is_empty():
		if target!=player: _stroke_to(target)
	else:
		for dest in strokes:
			_stroke_to(dest)
			if done:break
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
	if buffs.has(22):
		for item in items:
			if item.p.distance_to(player)<160:item.p=item.p.move_toward(player,dt*230)
	_collect()
	if boss: _advance_boss(dt)
	if done:return
	tricks.step(self,dt)
	_move_dots(dt)
	if done:return
	if exit_open and absf(player.x-gate_x)<52 and player.y<23:
		done=true
		finished.emit(true)

	queue_redraw()

func _waves(dt:float):
	wave_cd-=dt
	if warning>0:
		warning-=dt
		if warning<=0:
			for spec in formation:
				if spec[0].distance_to(player)>72: add_dot(spec[0],spec[1],spec[2],6.0,8)
			formation.clear()
	if wave_cd<=0:
		wave_number+=1
		var pat = Stages.pattern_for(stage,wave_number) if level else director.next_pattern(elapsed,wave_number)
		formation=Stages.wave(pat,wave_number,history.front() if history.size()>0 else player,density)
		warning=.95
		wave_cd=stage.period if level else maxf(3.7,10-density*4.8)

func _draw():
	if level>0:
		var edge = MINT if exit_open else RULE
		for x in [0,252]:
			line(Vector2(x,2),Vector2(x+148,2),edge,3)
		if exit_open:
			var f = fmod(elapsed*28,16)
			for i in 3: glyph("up",Vector2(200,42-f-12*i),1,Color(MINT,.96-.24*i))
		else:
			for i in 9:
				line(Vector2(152+i*11,7),Vector2(159+i*11,0),SUN,4)
	for spec in formation:
		var p = spec[0]
		ring(p,7+warning*6,Color(RED,.74),1.35)
		line(p,p+spec[1].normalized()*25,Color(RED,.58),1.6)
	for effect in blasts:
		var fade = maxf(0,1.0-effect.t/.4)
		var r = (1.0-fade*fade)*effect.r
		if r>.5:
			disk(effect.p,r,Color(effect.col,.15*fade))
			ring(effect.p,r,Color(effect.col,fade),4*fade+.2)
	for l in lines:
		line(l.a,l.b,Color(SKY,l.t*1.1),2*l.r)
		line(l.a,l.b,Color(SUN,l.t*3.0),l.r*.68)
	for area in pools:
		if area.kind==4:
			line(Vector2(0,area.p.y),Vector2(400,area.p.y),Color(MINT,.58),32)
			continue
		var col = {6:RED,7:INK,9:SKY}[area.kind]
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
	if buffs.has(11) and loop.size()>1:
		path(loop,MINT,3)
		ring(loop.front(),12,MINT)
	if buffs.has(15): plane(decoy,14,elapsed,2)
	if buffs.has(16): ring(player,83,Color(SKY,.5),2.0)
	if buffs.has(18):
		disk(hole,21,INK)
		for i in 3: draw_arc(hole,28,5*elapsed+2*i,5*elapsed+2*i+1.35,14,VIOLET,4,true)
	if buffs.has(19): plane(hunter,14,hunter.angle_to_point(nearest(hunter)),1)
	tricks.draw(self)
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
		draw_polygon(regular(6,17),PackedColorArray([INK]))
		draw_polygon(regular(6,15.25),PackedColorArray([Color.WHITE]))
		draw_set_transform(Vector2.ZERO)
		Icons.draw(self,item.id,p,11.0)
	for d in dots:
		var p = d.p
		var c = d.col
		if d.kind==6:
			var v=d.v.normalized()
			var side=v.orthogonal()*d.r*.92
			poly([p-side,p-v*13,p+side],c)
		elif d.kind==7:
			ring(p,d.r+1,c,1.7)
			disk(p-Vector2(2,2),1.7,c)
			continue
		elif d.get("shape","")=="heart":
			for k in [-1,1]: disk(p+Vector2(3*k,-2),4,c)
			poly([p+Vector2(-6.5,-.4),p+Vector2(6.5,-.4),p+Vector2(0,7)],c)
			continue
		elif d.kind==3: line(p,p-d.v.normalized()*16,Color(c,.48),3)
		if kills>=65:disk(p,d.r+1.15,Color(1,1,1,.86))
		disk(p,d.r,c)
		if d.kind==2 or d.kind==5: disk(p,d.r*.42,PAPER)
		if d.kind==4: line(p-Vector2(3,0),p+Vector2(3,0),PAPER,2)
	for flake in flakes:
		disk(flake.p,2.7*flake.life/.35,flake.c)
	if combo>.20 and chain>=7 and view_motion:
		var offset=Vector2(17,-35) if player.x<352 else Vector2(-36,-35)
		if player.y<40:offset.y=16
		draw_texture_rect(Boss.Atlas.FACES[5 if chain<15 else 30][2],Rect2(player+offset,Vector2(21,21)),false)
	if history.size()>1 and view_motion and touch:
		for i in mini(history.size(),3):
			disk(history[-i-1],3.7-i*.58,Color(INK,.24-i*.038))
	if (safe>0 and elapsed>0) or buffs.has(14):
		ring(player,22+sin(elapsed*8),SKY,1.6)
	for i in shield: ring(player,25+i*4,Color(MINT,.94),2.1)
	if buffs.has(17): ring(player,19,VIOLET,1.5)
	plane(player,14.8*size_factor,angle,pilot)

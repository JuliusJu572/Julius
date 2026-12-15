extends "res://game/art.gd"
## Screen transitions always end the current pointer gesture. Gameplay is ticked
## only in flight, including when the application loses and regains foreground.
const Arena = preload("res://game/arena.gd")
const Stages = preload("res://game/stages.gd")
const Medals = preload("res://game/medals.gd")
const Icons = preload("res://game/icons.gd")
const Boss = preload("res://game/boss.gd")
const Profile = preload("res://game/profile.gd")
const Audio = preload("res://game/audio.gd")
const COST = [0,0,50,85,120,160,200,260]
const PILOTS = ["Julius","Pico","Flash","Ember","Echo","Atlas","Nova","Void"]
const TRAITS = ["标准机型","小巧灵活","远距离拾取","飞行时偶尔留墨","拾取时震荡","带一层护盾","扩大道具范围","近身彩点减速"]
var profile=Profile.new()
var data=profile.data
var audio=Audio.new()
var arena
var scene="home"
var seconds=0.0
var age=0.0
var selected=0
var start_snapshot={}
var results={}
var buttons=[]
var finger=-2
var pressed=""
var down_point:Vector2
var last_point:Vector2
var chapter=0
var selected_level=1
var detail=0
var panel=0
var notify_text=""
var notify_t=0.0
var from_pause=false
var boss_preview=[]
var preview=false
var practice=false

func _ready():
	prepare_art()
	preview="--preview" in OS.get_cmdline_user_args()
	profile.volatile_mode=profile.volatile_mode or preview or DisplayServer.get_name()=="headless"
	profile.load_disk()
	selected=data.pilot
	add_child(audio)
	audio.configure(data.music and not profile.volatile_mode,data.sound and not profile.volatile_mode)
	audio.music("menu")
	_fit()
	get_viewport().size_changed.connect(_fit)
	if preview: _capture_series.call_deferred()

func _fit():
	var sz=get_viewport_rect().size
	position=(sz-Vector2(400,800))*.5

func change(next:String):
	if arena: arena.cancel_drag()
	finger=-2
	pressed=""
	buttons.clear()
	scene=next
	age=0.0
	if scene in ["ready","play"]:
		audio.music("boss" if arena.boss else "run")
	elif scene in ["end","pause"] or from_pause: audio.music("off")
	else: audio.music("menu")
	if arena: arena.visible=scene in ["ready","play"]
	for node in boss_preview: node.queue_free()
	boss_preview.clear()
	if scene=="map" or (scene=="book" and panel==0): _add_faces()
	queue_redraw()

func _add_faces():
	var is_map=scene=="map"
	var count=3 if is_map else mini(12,51-12*detail)
	for i in count:
		var idx = chapter*3+i+1 if is_map else detail*12+i+1
		if not is_map and data.cleared<idx*5: continue
		var face=Boss.new()
		add_child(face)
		face.setup(idx,1)
		face.scale=Vector2.ONE*(.55 if is_map else .62)
		face.position=Vector2(336,237+i*96) if is_map else Vector2(68+88*(i%4),242+(i/4)*108)
		boss_preview.append(face)

func unlocked()->bool:
	return bool(int(data.unlocked)&(1<<selected))

func choose_pilot(id:int):
	selected=posmod(id,8)
	if unlocked():
		data.pilot=selected
		profile.save()
	queue_redraw()

func home():
	practice=false
	if arena:
		arena.queue_free()
		arena=null
	from_pause=false
	select_current()
	change("home")

func select_current():
	selected=data.pilot
	selected_level=data.max_level
	chapter=(selected_level-1)/15

func play(at:int,snapshot:Dictionary={}):
	practice=snapshot.has("practice_item") or snapshot.has("practice_boss")
	if arena: arena.queue_free()
	arena=Arena.new()
	arena.position=Vector2(0,90)
	add_child(arena)
	start_snapshot=snapshot.duplicate(true)
	if not start_snapshot.has("seed"): start_snapshot.seed=randi()
	arena.setup(at,selected,start_snapshot,data)
	arena.finished.connect(_end)
	arena.sound.connect(_effect)
	if not practice:arena.found.connect(func(id): data.items=int(data.items)|(1<<id))
	change("ready")


func _effect(key):
	audio.sfx(key)
	if data.vibrate and key in ["pickup","die","hit","record","choose"]:
		Input.vibrate_handheld(40 if key in ["die","hit"] else 12)

func _end(won:bool):
	results={"won":won,"best":arena.level==0 and arena.elapsed>data.best}
	if not practice:results.earned=profile.reward(arena,won)
	else:results.best=false
	if won and arena.level%5==0: results.title=Boss.title(arena.level/5)
	change("end")
	_effect("clear" if won else ("record" if results.best else "die"))

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if is_node_ready() and not preview:
			if scene=="play": change("pause")
			profile.save()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready(): back()

func back():
	match scene:
		"play","ready":change("pause")
		"pause":change("ready")
		"settings":
			if from_pause:
				from_pause=false
				change("pause")
			else:home()
		"home":pass
		_:home()

func _process(dt):
	seconds+=dt
	age+=dt
	notify_t-=dt
	if scene in ["home","ready","play","end","pause"] or age<.4 or notify_t>-.1:
		queue_redraw()

func _physics_process(dt):
	if scene!="play" or preview:return
	var axis=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if axis.length()>0: arena.target=(arena.player+axis*9).clamp(Vector2(9,7),Vector2(391,610))
	arena.step(dt)

func _at(p:Vector2)->String:
	for item in buttons:
		if item[0].has_point(p):return item[1]
	return ""

func _input(e):
	if preview:return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_P:back()
			KEY_ENTER,KEY_SPACE:
				if scene=="home" and unlocked():play(0)
				elif scene in ["pause","ready"]:change("play")
				elif scene=="end":act("again")

			KEY_LEFT,KEY_RIGHT:
				if scene=="hangar": choose_pilot(selected+(-1 if e.keycode==KEY_LEFT else 1))
		return
	var id=-1
	var p:Vector2
	var tap=false
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		id=e.index
		tap=e is InputEventScreenTouch
	elif e is InputEventMouseButton:
		if e.button_index!=MOUSE_BUTTON_LEFT:return
		tap=true
	elif not e is InputEventMouseMotion:return
	p=e.position-position
	if tap and e.pressed:
		if finger!=-2:return
		pressed=_at(p)
		if scene=="ready" and pressed=="":change("play")
		finger=id
		down_point=p
		last_point=p
		if scene=="play" and pressed=="":arena.begin_drag(p-arena.position)
	elif id==finger:
		if tap:
			if scene=="play":
				if pressed=="" and p!=last_point:arena.drag_to(p-arena.position,p-last_point)
				arena.end_drag()
			var cmd=pressed
			finger=-2
			pressed=""
			if scene=="hangar" and absf(p.x-down_point.x)>46 and down_point.y<475:
				choose_pilot(selected+(1 if down_point.x>p.x else -1))
			elif cmd!="" and cmd==_at(p) and down_point.distance_to(p)<28:
				act(cmd)
		elif scene=="play" and pressed=="":
			arena.drag_to(p-arena.position,p-last_point)
		last_point=p
	queue_redraw()

func note(s):
	notify_text=s
	notify_t=1.8

func act(cmd:String):
	audio.sfx("tap")
	match cmd:
		"back":back()
		"home":home()
		"left","right":choose_pilot(selected+(1 if cmd=="right" else -1))
		"unlock":
			if data.coins<COST[selected]:
				note("还需 %d 枚金币  ·  清除彩点可获得"%(COST[selected]-data.coins))
			else:
				data.coins-=COST[selected]
				data.unlocked=int(data.unlocked)|(1<<selected)
				choose_pilot(selected)
				_effect("record")
				note("新飞机已入库")
		"settings":
			from_pause=scene=="pause"
			change("settings")
		"log":change("log")
		"hangar":change("hangar")
		"book":
			panel=0
			detail=0
			change("book")
		"items","bosses","medals":
			panel=["bosses","items","medals"].find(cmd)
			detail=0
			change("book")
		"prev","more":
			detail+=1 if cmd=="more" else -1
			change("book")
		"endless":play(0)
		"map":
			selected_level=data.max_level
			chapter=(selected_level-1)/15
			change("map")
		"prev_ch","next_ch":
			chapter+=1 if cmd=="next_ch" else -1
			selected_level=mini(data.max_level,chapter*15+15)
			change("map")
		"launch":play(selected_level)
		"pause":change("pause")
		"resume":change("ready")
		"again":
			if arena.level>0 or practice:play(arena.level,start_snapshot)
			else:play(0)
		"next":
			var next=arena.level+1
			play(next)
		"music","sound","vibrate","motion","relative":
			data[cmd]=not data[cmd]
			audio.configure(data.music,data.sound)
			if cmd=="vibrate" and data.vibrate: _effect("choose")
			if arena:
				arena.relative=data.relative
				arena.view_motion=data.motion
				if arena.boss:arena.boss.reduced_motion=not data.motion
			profile.save()
		"less","plus":
			var signum=1 if cmd=="plus" else -1
			if data.relative:data.sensitivity=clampf(data.sensitivity+.1*signum,.65,1.95)
			else:data.offset=clampi(data.offset+8*signum,4,100)
			if arena:
				arena.sensitivity=data.sensitivity
				arena.offset=data.offset
			profile.save()
		_:
			if cmd=="laugh":
				play(15,{"practice_boss":true})
			elif cmd.begins_with("face"):
				play(int(cmd.trim_prefix("face"))*5,{"practice_boss":true})
			elif cmd.begins_with("try"):
				play(0,{"practice_item":int(cmd.trim_prefix("try"))})
			elif cmd.begins_with("level"):
				selected_level=int(cmd.trim_prefix("level"))

	queue_redraw()

func _draw():
	buttons.clear()
	var full=get_viewport_rect()
	draw_rect(Rect2(-position,full.size),PAPER)

	match scene:
		"home":_home_ui()
		"hangar":_hangar()
		"ready","play":_hud()
		"pause","end":_result_ui()
		"map":_map_ui()
		"settings":_settings_ui()
		"log":_log_ui()
		"book":_book_ui()
	if notify_t>0:
		box(Rect2(46,714,308,41),INK,21)
		label(notify_text,200,734,13,PAPER)

func hit(r,key):buttons.append([r,key])

func round_btn(x,y,icon,key,fill:=Color.WHITE,ink:=INK,r:=21.0):
	var p=Vector2(x,y)
	glyph(icon,p,.95,SKY if pressed==key else ink)
	hit(Rect2(x-r-2,y-r-2,2*r+4,2*r+4),key)

func action_btn(y,title,key,fill:=INK,ink:=PAPER,icon:="next"):
	box(Rect2(60,y,280,57),fill.lightened(.12) if pressed==key else fill,29)
	label(title,200,y+28,18,ink,0,true)
	hit(Rect2(28,y,344,62),key)

func _header(title:String,tag:String):
	round_btn(47,57,"back","back")
	label(tag,356,55,13,MUTED,1,true)
	label(title,28,125,31,INK,-1,true)
	line(Vector2(28,163),Vector2(372,163),INK,2)

const LOGO = [
	"00111 10001 10000 111 10001 01111",
	"00010 10001 10000 010 10001 10000",
	"00010 10001 10000 010 10001 10000",
	"00010 10001 10000 010 10001 01110",
	"00010 10001 10000 010 10001 00001",
	"10010 10001 10000 010 10001 00001",
	"01100 01110 11111 111 01110 11110"
]
const CONFETTI=[Color("ef2856"),Color("277be3"),Color("13b777"),Color("ffb708"),Color("935ee5"),Color("ff6d22"),Color("283963")]

func _home_ui():
	var t=seconds if data.motion else 0.0
	glyph("coin",Vector2(38,51),.88)
	label(str(data.coins),53,51,16,INK,-1)
	round_btn(357,51,"settings","settings")
	for i in 29:
		var x=fposmod(i*157.97+sin(t*.51+i)*12,388)+6
		var y=78+fposmod(i*73.3+i*i*.97+sin(t*.8+i)*12,215)
		if x>128 and x<272 and y>125:continue
		disk(Vector2(x,y),4+(i*3)%6,CONFETTI[(i*5)%7])
	# A single face floats above the flight path.
	var cy=199+sin(2*t)*6
	for i in 16:
		var f=fposmod(i*.618+ t*.2,1)
		var p=Vector2(200+sin(41*f)*24*f,cy+22+f*112)
		splat(p,3.4+f*2.2,Color(CONFETTI[i%7],.54*(1-f*.8)),i)
	draw_texture_rect(Boss.Atlas.FACES[2][2],Rect2(145,cy-55,110,110),false)
	hit(Rect2(145,cy-55,110,110),"laugh")
	plane(Vector2(200,330+sin(t*2)*3),16,-PI/2,selected)
	hit(Rect2(115,246,170,115),"hangar")
	for row in LOGO.size():
		for j in LOGO[row].length():
			if LOGO[row][j]!="1":continue
			disk(Vector2(200+(j-16)*9.4,384+row*9.4),4.13,CONFETTI[(j*13+row*29+j*row*3)%7])
	for i in 2:
		var x=118+i*164
		var key="endless" if i==0 else "map"
		var color=SKY if key==pressed else INK
		glyph("endless" if i==0 else "flag",Vector2(x,539),1.52,color)
		label(["无尽","冒险"][i],x,585,18,color)
		label(clock_text(data.best) if i==0 else "%03d / 255"%data.max_level,x,619,15,MUTED)
		hit(Rect2(x-78,495,156,163),key)
	round_btn(98,733,"log","log",PAPER,MUTED)
	plane(Vector2(200,734),13,-.95,selected)
	hit(Rect2(167,705,66,56),"hangar")
	round_btn(302,733,"grid","book",PAPER,MUTED)

func _hangar():
	_header("机库","%d   /   8"%(selected+1))
	plane(Vector2(200,292),59,-1.0,selected)
	round_btn(48,289,"back","left")
	round_btn(352,289,"next","right")
	label(PILOTS[selected],200,414,35,INK,0,true)
	label(TRAITS[selected],200,462,16,MUTED)
	for i in 8:disk(Vector2(130+i*20,524),4 if i==selected else 2.4,LIVERY[i] if selected==i else RULE)
	if unlocked():
		var mastery=mini(10,1+int(data.mastery[selected]/180.0))
		label("Lv. %d    ·    最佳  "%mastery+clock_text(float(data.best_by[selected])),200,590,16,MUTED)
		action_btn(654,"选用","home")
	else:
		label("持有 %d 枚金币"%data.coins,200,591,16,MUTED)
		action_btn(654,"解锁   %d  金币"%COST[selected],"unlock",SUN,INK)

func _hud():
	var a=arena
	round_btn(37,51,"pause","pause")
	if a.level==0:label(str(floori(a.elapsed)),200,51,27,INK)
	elif a.boss:
		label("%03d"%a.level,200,37,20,INK)
		box(Rect2(135,61,130,4),RULE,2)
		box(Rect2(135,61,130*maxf(.01,a.boss.hp/a.boss.max_hp),4),RED,2)
	else:label("↑" if a.exit_open else "%02d"%ceili(maxf(0,a.stage.time-a.elapsed)),200,51,26,INK)
	glyph("coin",Vector2(326,52),.81)
	label(str(a.coins),374,51,16,INK,1)
	if scene=="ready":
		var msg="按住拖动" if a.elapsed==0 else "拖动继续"
		if a.boss and a.elapsed==0:msg=Boss.hint(a.level/5)
		if practice:
			if a.practice_item>=0:msg=Arena.ITEMS[a.practice_item][1]
			msg="试飞   "+msg
		label(msg,200,749,14,MUTED)
	elif a.exit_open:label("飞向顶部出口",200,749,14,MINT)
	elif a.message_t>0:label(a.message,200,749,14,MUTED)

func _result_ui():
	var pause=scene=="pause"
	var won=not pause and results.won
	var a=arena
	var title="暂停" if pause else ("过关" if won else ("新纪录" if results.best else "飞行结束"))
	if won and a.level==255:title="谢谢你飞到这里"
	label(title,200,157,28,INK,0,true)
	var face=2 if won or results.get("best",false) else 15
	if pause:plane(Vector2(200,264),36,-1.0,a.pilot)
	else:draw_texture_rect(Boss.Atlas.FACES[face][2],Rect2(157,221,86,86),false)
	label(clock_text(a.elapsed),200,379,43,INK,0,true)
	label("试飞    ·    不计成绩" if practice else "消除  %d       金币  +%d"%[a.kills,a.coins+(12 if won else 0)],200,448,16,MUTED)
	if not practice and not pause:
		var earned=results.get("earned",[])
		if won: _stars(200,491,Medals.mask_for(data,a.level),9)
		if not earned.is_empty():
			label("达成   "+"  ·  ".join(earned),200,522,13,MUTED,0,false,338)
	if pause:action_btn(553,"继续飞行","resume")
	elif practice:action_btn(553,"再次试飞","again")
	elif won and a.level<255:action_btn(553,"下一关","next")
	elif won:action_btn(553,"返回主页","home")
	else:action_btn(553,"再来一次","again")
	if pause:
		round_btn(149,701,"home","home")
		round_btn(251,701,"settings","settings")
	else:round_btn(200,701,"grid" if won and a.level==255 else "home","book" if won and a.level==255 else "home")


func _stars(x:float,y:float,mask:int,r:float):
	for i in 3:
		var p=Vector2(x+(i-1)*r*2.7,y)
		var pts=[]
		for j in 10:
			pts.append(p+Vector2.from_angle(-PI/2+j*PI/5)*r*(1 if j%2==0 else .49))
		poly(pts,SUN if mask&(1<<i) else RULE)

func _map_ui():
	_header("冒险模式","ADVENTURE    /    255")
	for i in 15:
		var n=chapter*15+i+1
		var x=64+i%5*68
		var y=237+i/5*96
		var active=n==selected_level
		var unlocked_level=n<=data.max_level
		var cleared=n<=data.cleared
		var fill=SUN if active else PAPER
		if i%5!=4:line(Vector2(x+20,y),Vector2(x+50,y),RULE,2)
		if active:disk(Vector2(x,y),27,fill)
		if n%5!=0:label("%02d"%n,x,y,17,INK if unlocked_level else Color("a6aab1"),0,true)
		elif not cleared:label("%03d"%n,x,y+35,11,MUTED)
		if cleared:_stars(x,y+34,Medals.mask_for(data,n),5)
		if unlocked_level:hit(Rect2(x-30,y-33,60,66),"level"+str(n))
	if chapter>0:round_btn(51,523,"back","prev_ch")
	if chapter<16:round_btn(349,523,"next","next_ch")
	label("%02d   /   %s"%[chapter+1,Stages.NAMES[chapter]],200,520,20,INK,0,true)
	if chapter*15+1>data.max_level:
		glyph("lock",Vector2(200,636),1.6)
		label("完成上一章即可解锁",200,690,15,MUTED)
	else:
		var s=Stages.info(selected_level)
		label("首领  ·  "+Boss.title(selected_level/5) if s.boss else "生存 60 秒  ·  "+s.wave,200,608,17,INK)
		var desc=Boss.hint(selected_level/5) if s.boss else "时间到后，从顶部飞出"
		label(desc,200,642,14,MUTED)
		label("通关    ·    无伤    ·    拾取 %d 个道具"%Medals.target(selected_level),200,670,12,MUTED)
		action_btn(704,"进入第 %03d 关"%selected_level,"launch",SUN,INK)

func _settings_ui():
	_header("飞行设置","SETTINGS")
	for i in 5:
		var y=214+i*69
		var key=["music","sound","vibrate","motion","relative"][i]
		label(["音乐","音效","触感反馈","动态特效","操作方式"][i],33,y,17,INK,-1)
		if i==4:
			label("手速同步" if data.relative else "跟随手指",331,y,16,SKY,1)
			glyph("next",Vector2(352,y),.8,SKY)
		else:
			box(Rect2(312,y-15,54,30),INK if data[key] else RULE,15)
			disk(Vector2(351 if data[key] else 327,y),11,PAPER)
		hit(Rect2(27,y-29,346,58),key)
		line(Vector2(29,y+33),Vector2(371,y+33),RULE,1)
	label("滑动灵敏度" if data.relative else "触点上移",32,569,17,INK,-1)
	round_btn(202,570,"back","less",PAPER)
	label("%d%%"%roundi(data.sensitivity*100) if data.relative else "%d"%data.offset,271,569,17)
	round_btn(343,570,"next","plus",PAPER)
	label("滑得越快，飞得越快。停手即停。" if data.relative else "飞机朝手指上方的目标飞行",200,643,14,MUTED)
	action_btn(694,"完成","back",INK,PAPER,"tick")

func _log_ui():
	_header("飞行记录","FLIGHT LOG")
	label("无尽最佳",200,206,14,MUTED)
	label(clock_text(data.best),200,251,42,INK,0,true)
	for i in 8:
		var x=34+(i%2)*178
		var y=322+i/2*53
		disk(Vector2(x+3,y),5,LIVERY[i])
		label(PILOTS[i],x+16,y,15,INK,-1,true)
		label(clock_text(float(data.best_by[i])),x+152,y,13,MUTED,1)
	line(Vector2(28,531),Vector2(372,531),RULE,1.5)
	for i in 6:
		var x=82+(i%3)*118
		var y=580+(i/3)*88
		label(["飞行次数","总消除","最长连消","金币","首领","飞行分钟"][i],x,y,13,MUTED)
		label(str([data.plays,data.kills,data.chain,data.coins,data.cleared/5,int(data.seconds/60)][i]),x,y+31,23,INK,0,true)

	label("冒险收集    %d / 765    ★"%Medals.total(data),200,755,15,MUTED)

func _book_ui():
	var medals=Medals.list_for(data)
	var count=medals.filter(func(m):return m.earned).size()
	_header(["首领图鉴","道具图鉴","成就"][panel],["已击败 %d / 51"%(data.cleared/5),"点按道具试飞","%d / 30"%count][panel])
	var all=51 if panel==0 else Arena.ITEMS.size()
	var step=12 if panel==0 else 6
	var pages=ceili(float(all)/step)
	if panel==2:
		for i in 6:
			var m=medals[detail*6+i]
			var y=219+i*63
			label("★",42,y,19,SUN if m.earned else RULE)
			label(m.name,66,y,15,INK,-1,false,105)
			label(m.desc,370,y,13,MUTED,1,false,198)
			line(Vector2(28,y+31),Vector2(372,y+31),RULE,1)
	elif panel==1:
		for i in 6:
			var y=219+i*63
			var id=detail*6+i
			hit(Rect2(26,y-30,348,60),"try"+str(id))
			Icons.draw(self,id,Vector2(47,y),13)
			glyph("next",Vector2(359,y),.58,MUTED)
			label(Arena.ITEMS[id][0],80,y,16,INK,-1)
			label(Arena.ITEMS[id][1],149,y,13,MUTED,-1,false,220)
			line(Vector2(28,y+31),Vector2(372,y+31),RULE,1)
	else:
		for i in mini(12,all-detail*step):
			var id=detail*step+i+1
			var x=68+i%4*88
			var y=242+i/4*108
			if id*5>data.cleared:glyph("lock",Vector2(x,y),1.15,MUTED)
			else:hit(Rect2(x-40,y-39,80,87),"face"+str(id))
			label(Boss.title(id) if id*5<=data.cleared else "%03d"%[id*5],x,y+39,13,MUTED)
	if detail>0:round_btn(59,616,"back","prev")
	label("%02d  /  %02d"%[detail+1,pages],200,616,17)
	if detail+1<pages:round_btn(341,616,"next","more")
	for i in 3:
		var x=87+113*i
		if panel==i:box(Rect2(x-49,685,98,47),INK,23)
		label(["首领","道具","成就"][i],x,708,16,PAPER if panel==i else MUTED)
		hit(Rect2(x-55,682,110,53),["bosses","items","medals"][i])

func _capture_series():
	await _snap("home")
	act("map")
	await _snap("map")
	act("launch")
	await _snap("ready")
	change("play")
	for i in 210:arena.step(1.0/60)
	await _snap("play")
	change("pause")
	await _snap("pause")
	home()
	for k in [5,15,255]:
		play(k,{"seed":55})
		change("play")
		for i in (115 if k==5 else 174):arena.step(1.0/60)
		await _snap("boss%d"%k)
		home()
	act("hangar")
	await _snap("hangar")
	home()
	act("book")
	act("items")
	for j in 4:act("more")
	await _snap("items")
	act("medals")
	await _snap("medals")
	home()
	play(0,{"seed":227})
	change("play")
	arena.safe=10.0
	for i in 178:arena.step(1./60.)
	arena.begin_drag(Vector2.ZERO)
	arena.drag_to(Vector2.ZERO,Vector2(55,-120))
	for i in 178:arena.step(1./60.)
	await _snap("light")
	home()
	act("settings")
	await _snap("settings")
	get_tree().quit()

func _snap(file):
	age=1.0
	queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://builds/"+file+".png"))

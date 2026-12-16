extends "res://game/art.gd"
## Screen transitions always end the current pointer gesture. Gameplay is ticked
## only in flight, including when the application loses and regains foreground.
const LaunchTrace = preload("res://game/launch_trace.gd")
const Arena = preload("res://game/arena.gd")
const Layout = preload("res://game/layout.gd")
const Patterns=preload("res://game/pattern_book.gd")
const Stages = preload("res://game/stages.gd")
const Badges=preload("res://game/badges.gd")
var album=preload("res://game/album.gd").new()
var return_scene=""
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
var field=Control.new()
var safe_area_cd=0.0
var paper_safe=Rect2()
var scene="home"
var seconds=0.0
var age=0.0
var selected=0
var start_snapshot={}
var trial_rhythm:=0
var trial_density:=1
var results={}
const Review=preload("res://game/flight_review.gd")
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
var practice=false
var preview=false
var preview_directory="res://builds"
var home_rng=RandomNumberGenerator.new()
var home_face=0
var face_age=0.0
var face_deck=[]
var logo_curve=PackedVector2Array()

func _next_face():
	if face_deck.is_empty():
		face_deck=[1,2,3,4,5,6,7,8,11,14,16,21,31,36,37,40,42,44,49,50,51]
	var i=home_rng.randi_range(0,face_deck.size()-1)
	if face_deck[i]==home_face:i=(i+1)%face_deck.size()
	home_face=face_deck.pop_at(i)
	face_age=0.0

func _logo_points():
	# Equal spacing along the first loop. Reflect at the shared centre bead.
	var curve=Curve2D.new()
	for i in 65:
		var t=PI*i/64.0
		curve.add_point(Vector2(36*sin(t),17*sin(2*t)))
	for i in range(1,13):
		logo_curve.append(curve.sample_baked(curve.get_baked_length()*i/13.0,true))

func _ready():
	LaunchTrace.mark("home_enter")
	prepare_art()
	home_rng.randomize()
	_next_face()
	_logo_points()
	preview="--preview" in OS.get_cmdline_user_args()
	profile.volatile_mode=profile.volatile_mode or preview or DisplayServer.get_name()=="headless"
	profile.load_disk()
	album.load_saved(data)
	selected=data.pilot
	field.position=Vector2(0,90)
	field.size=Vector2(400,620)
	field.mouse_filter=Control.MOUSE_FILTER_IGNORE
	field.clip_contents=true
	add_child(field)
	add_child(audio)
	audio.configure(data.music and not profile.volatile_mode,data.sound and not profile.volatile_mode)
	audio.music("menu")
	_fit()
	get_viewport().size_changed.connect(_fit)
	if LaunchTrace.active:
		LaunchTrace.mark("home_ready")
		if DisplayServer.get_name()=="headless":
			LaunchTrace.active=false
		else:
			RenderingServer.frame_post_draw.connect(LaunchTrace.finish,CONNECT_ONE_SHOT)
	if preview: _capture_series.call_deferred()

func _fit():
	var view=get_viewport_rect().size
	if view.x<=0 or view.y<=0:return
	var safe=Rect2(Vector2.ZERO,view)
	if OS.has_feature("mobile"):
		safe=Layout.safe_rect(view,DisplayServer.screen_get_size(),DisplayServer.get_display_safe_area())
	_place_canvas(safe)

func _place_canvas(safe:Rect2):
	paper_safe=safe
	var placement=Layout.fit(safe,scene in ["ready","play","impact"])
	if transform.is_equal_approx(placement):return
	# Do not mix points from opposite sides of a rotation in one stroke.
	if arena:arena.cancel_drag()
	finger=-2
	pressed=""
	transform=placement
	queue_redraw()

func change(next:String):
	prime.clear()
	if arena: arena.cancel_drag()
	finger=-2
	pressed=""
	buttons.clear()
	scene=next
	if paper_safe.has_area():_place_canvas(paper_safe)
	# With expand stretching a fractional viewport unit rounds to the next row.
	# A same-device screenshot should sample each pixel once on the way back.
	texture_filter=TEXTURE_FILTER_NEAREST if next=="photo" else TEXTURE_FILTER_PARENT_NODE
	age=0.0
	if scene=="home":_next_face()
	if scene=="pause" or (from_pause and scene=="settings") or (scene=="ready" and arena.elapsed>0):
		audio.music("pause")
	elif scene in ["ready","play"]:
		audio.music("boss" if arena.boss else "run")
	elif scene in ["impact","end"]: audio.music("off")
	else: audio.music("menu")
	if arena: arena.visible=scene in ["ready","play","impact"]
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
	practice=snapshot.has("practice_item") or snapshot.has("practice_boss") or snapshot.has("practice_pattern")
	if snapshot.has("practice_pattern"):
		snapshot=snapshot.duplicate()
		snapshot.get_or_add("rhythm",trial_rhythm)
		snapshot.get_or_add("density",trial_density)
	if arena: arena.queue_free()
	arena=Arena.new()
	field.add_child(arena)
	start_snapshot=snapshot.duplicate(true)
	if not start_snapshot.has("seed"): start_snapshot.seed=randi()
	selected=data.pilot
	arena.setup(at,selected,start_snapshot,data)
	if Arena.Rules.REVIEW and not practice:
		arena.review=Review.new()
		arena.review.sample(arena)
	arena.finished.connect(_end)
	arena.sound.connect(_effect)
	arena.found.connect(_power)
	if not practice:arena.found.connect(func(id): data.items=int(data.items)|(1<<id))
	change("ready")


func _power(id:int):
	audio.power(Arena.Routes.TOOLS[id].sound)
	if data.vibrate and not profile.volatile_mode:Input.vibrate_handheld(12)

func _effect(key):
	audio.sfx(key,arena.chain) if key=="pop" and arena else audio.sfx(key)
	if data.vibrate and not profile.volatile_mode and key in ["pickup","warp","die","hit","record","choose"]:
		Input.vibrate_handheld(40 if key in ["die","hit"] else 12)

func _end(won:bool):
	if arena.reward_done or scene=="pause":return
	arena.reward_done=true
	var old=Medals.mask_for(data,arena.level)
	var before=int(data.coins)
	var run_mask=0
	if won and arena.level and not practice:
		run_mask=1|(2 if not arena.hits else 0)|(4 if arena.picked_count>=Medals.target(arena.level) else 0)
	results={"won":won,"best":not practice and arena.level==0 and arena.elapsed>data.best,
		"level":arena.level,"pilot":arena.pilot,"elapsed":arena.elapsed,"defeat_at":arena.defeat_at,
		"gate_at":arena.gate_at,"hits":arena.hits,"picked":arena.picked_count,"kills":arena.kills,
		"cause":arena.last_hit.duplicate(true),"phase_at_end":arena.last_hit.get("stage_phase",arena.phase),
		"practice":practice,"old_mask":old,"run_mask":run_mask,"counters":arena.counters,
		"boss_hp":arena.boss.hp/arena.boss.max_hp if arena.boss else 0.,
		"primary_action":("again" if practice or not won else ("home" if arena.level==255 else "next"))}
	if not practice:results.earned=profile.reward(arena,won)
	results.coins_delta=int(data.coins)-before
	results.mask=Medals.mask_for(data,arena.level)
	results.new_bits=results.mask&~old
	if won and arena.level%5==0: results.title=Boss.title(arena.level/5)
	_effect("clear" if won else ("record" if results.best else "die"))
	if not won and not practice and DisplayServer.get_name()!="headless":
		# Keep both layers visible through the first draw after the fatal tick.
		# No further arena steps run while the impact is on screen.
		var flight=arena
		change("impact")
		arena.queue_redraw()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if scene!="impact" or arena!=flight:return
		var frame=get_viewport().get_texture().get_image()
		results.captured=album.record(arena,frame,data,profile.volatile_mode)
		if results.captured:profile.save()
		await get_tree().create_timer(.16).timeout
		if scene!="impact" or arena!=flight:return
	change("end")

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if is_node_ready() and not preview:
			if scene=="play": change("pause")
			elif scene=="ready": change("ready")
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
		"award":
			detail=focus_medal/6
			change("book")
		"review":change("end")
		"album":change(return_scene)
		"photo":change("album")
		"home","impact":pass
		_:home()

func _process(dt):
	if scene=="impact":return
	# Insets can settle after startup or change without a window resize.
	if OS.has_feature("mobile"):
		safe_area_cd-=dt
		if safe_area_cd<=0:
			safe_area_cd=.5
			_fit()
	seconds+=dt
	if scene=="home" and data.motion and finger==-2:
		face_age+=dt
		if face_age>=6.0:_next_face()
	age+=dt
	notify_t-=dt
	if scene in ["home","ready","play","end","pause"] or age<.4 or notify_t>-.1:
		queue_redraw()

func _physics_process(dt):
	if scene!="play" or preview:return
	var axis=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if axis.length()>0:
		if arena.buffs.has(24):
			arena.tricks.aim_stick=Vector2.ZERO
			arena.tricks.steer(axis*12)
		else:arena.target=(arena.player+axis*9).clamp(Vector2(9,7),Vector2(391,610))
	var fought=arena.boss!=null
	arena.step(dt)
	if scene=="play" and fought!=(arena.boss!=null):audio.music("boss" if arena.boss else "run")

func _at(p:Vector2)->String:
	for item in buttons:
		if item[0].has_point(p):return item[1]
	return ""

var prime: Array[Vector2] = []
var primary_frame := -1

func _primary()->Array:
	if scene=="pause":return ["继续飞行","resume"]
	if practice:return ["再次试飞","again"]
	if results.get("won",false):
		return ["返回主页","home"] if arena.level==255 else ["下一关","next"]
	return ["再来一次","again"]

func _start_drag(id:int,p:Vector2,release:bool):
	prime.append(p)
	if down_point.distance_squared_to(p)<16.0 and not is_equal_approx(down_point.distance_squared_to(p),16.0):
		if release:
			finger=-2
			prime.clear()
		return
	var samples=prime.duplicate()
	var start=down_point
	change("play")
	finger=id
	down_point=start
	last_point=start
	arena.begin_drag(start-field.position)
	for point in samples:
		if point!=last_point:arena.drag_to(point-field.position,point-last_point)
		last_point=point
	if release:
		arena.end_drag()
		finger=-2

func _input(e):
	if preview or scene=="impact":return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_P:back()
			KEY_ENTER,KEY_SPACE:
				if primary_frame==Engine.get_process_frames():return
				if scene=="home" and unlocked():
					primary_frame=Engine.get_process_frames()
					play(0)
				elif scene=="ready":
					primary_frame=Engine.get_process_frames()
					change("play")
				elif scene in ["pause","end"]:
					primary_frame=Engine.get_process_frames()
					act(_primary()[1])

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
	# Events are already in viewport units. Undo our placement exactly once,
	# for both button hits and the endpoints of relative drag segments.
	p=make_canvas_position_local(e.position)
	if tap and e.pressed:
		if finger!=-2:return
		pressed=_at(p)
		if scene=="review" and pressed=="scrub":arena.review.seek(p.x)
		prime.clear()
		finger=id
		down_point=p
		last_point=p
		if scene=="play" and pressed=="":arena.begin_drag(p-field.position)
	elif id==finger and finger!=-2:
		if tap and e.canceled:
			finger=-2
			pressed=""
			prime.clear()
			if arena:arena.cancel_drag()
			return
		if scene=="review" and pressed=="scrub":
			arena.review.seek(p.x)
			if tap:
				finger=-2
				pressed=""
			queue_redraw()
			return
		if scene=="ready" and pressed=="":
			_start_drag(id,p,tap)
			return
		if tap:
			if scene=="play":
				if pressed=="" and p!=last_point:arena.drag_to(p-field.position,p-last_point)
				arena.end_drag()
			var cmd=pressed
			finger=-2
			pressed=""
			if scene=="hangar" and absf(p.x-down_point.x)>46 and down_point.y<475:
				choose_pilot(selected+(1 if down_point.x>p.x else -1))
			elif scene in ["album","photo","award","book"] and absf(p.x-down_point.x)>52:
				var forward=p.x<down_point.x
				if scene=="award":act("newer" if forward else "older")
				elif scene in ["album","photo"]:act("next_pic" if forward else "prev_pic")
				elif (forward and detail<(_last_page())) or (not forward and detail>0):act("more" if forward else "prev")
			elif cmd!="" and cmd==_at(p) and down_point.distance_to(p)<28:
				if scene in ["end","pause"] and cmd==_primary()[1]:
					if primary_frame==Engine.get_process_frames():return
					primary_frame=Engine.get_process_frames()
				act(cmd)
		elif scene=="play" and pressed=="":
			arena.drag_to(p-field.position,p-last_point)
		last_point=p
	queue_redraw()

func note(s):
	notify_text=s
	notify_t=1.8

func act(cmd:String):
	if scene=="impact":return
	audio.sfx("tap")
	match cmd:
		"back":back()
		"boss_return":
			detail=(arena.boss_id-1)/12
			panel=0
			arena.queue_free()
			arena=null
			practice=false
			change("book")
		"book_return":
			if arena.practice_pattern>=0:
				detail=Patterns.WORD_PAGE if start_snapshot.has("phrase") else arena.practice_pattern/10
				panel=3
			else:
				detail=start_snapshot.get("book_page",arena.practice_item/6)
				panel=1
			arena.queue_free()
			arena=null
			practice=false
			change("book")
		"trial_rhythm","trial_density":
			if scene!="ready" or arena.practice_pattern<0 or arena.elapsed>0:return
			if cmd=="trial_rhythm":
				trial_rhythm=(arena.emitter.rhythm+1)%Patterns.E.Rhythm.LABELS.size()
				arena.emitter.rhythm=trial_rhythm
				start_snapshot.rhythm=trial_rhythm
			else:
				trial_density=(arena.emitter.density+1)%Patterns.E.Rhythm.SPACING.size()
				arena.emitter.density=trial_density
				start_snapshot.density=trial_density
		"next_pattern":
			if start_snapshot.has("phrase"):act("phrase"+str((start_snapshot.phrase+1)%Patterns.Words.PHRASES.size()))
			else:play(0,{"practice_pattern":(arena.practice_pattern+1)%Patterns.E.TITLES.size()})
		"next_item":
			play(0,{"practice_item":(arena.practice_item+1)%Arena.ITEMS.size()})
		"home":home()
		"left","right":choose_pilot(selected+(1 if cmd=="right" else -1))
		"equip":
			if scene=="hangar" and unlocked():
				data.pilot=selected
				profile.save()
				home()
		"unlock":
			if scene!="hangar" or unlocked():return
			if data.coins<COST[selected]:
				note("还需 %d 枚金币  ·  清除彩点可获得"%(COST[selected]-data.coins))
			else:
				data.coins-=COST[selected]
				data.unlocked=int(data.unlocked)|(1<<selected)
				profile.save()
				_effect("record")
				note("新飞机已入库")
		"settings":
			from_pause=scene=="pause"
			change("settings")
		"log":change("log")
		"hangar":
			selected=data.pilot
			change("hangar")
		"book":
			panel=2
			detail=0
			change("book")
		"route_trials":
			if scene=="book" and panel==1:
				detail=10
				change("book")
		"items","bosses","medals","patterns":
			panel=["bosses","items","medals","patterns"].find(cmd)
			detail=0
			change("book")
		"review":
			if scene=="end" and arena.review:
				arena.review.seek(350)
				change("review")
		"album":
			if album.cards.is_empty():return
			return_scene=scene
			album.flip(-album.index)
			change("album")
		"photo":change("photo")
		"prev_pic","next_pic":album.flip(1 if cmd=="next_pic" else -1)
		"older","newer":focus_medal=posmod(focus_medal+(1 if cmd=="newer" else -1),30)
		"prev","more":
			detail=clampi(detail+(1 if cmd=="more" else -1),0,_last_page())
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
			if cmd.begins_with("pilot"):choose_pilot(int(cmd.trim_prefix("pilot")))
			elif cmd.begins_with("award"):
				focus_medal=int(cmd.trim_prefix("award"))
				change("award")
			elif cmd.begins_with("face"):
				play(int(cmd.trim_prefix("face"))*5,{"practice_boss":true,"from_book":scene=="book"})
			elif cmd.begins_with("pattern"):
				play(0,{"practice_pattern":int(cmd.trim_prefix("pattern"))})
			elif cmd.begins_with("phrase"):
				play(0,{"practice_pattern":Patterns.E.Shape.WORDS,"phrase":int(cmd.trim_prefix("phrase"))})
			elif cmd.begins_with("try"):
				var id=int(cmd.trim_prefix("try"))
				var selected_trial={"practice_item":id}
				if panel==1 and detail==10 and id in [41,48,60]:selected_trial.book_page=10
				play(0,selected_trial)
			elif cmd.begins_with("level"):
				selected_level=int(cmd.trim_prefix("level"))

	queue_redraw()

func _draw():
	buttons.clear()
	var full=transform.affine_inverse()*get_viewport_rect()
	if scene in ["ready","play","impact"]:
		draw_rect(full,Color("f7f4ef"))
		box(Rect2(-1,87,402,626),PAPER,10)
	else:draw_rect(full,PAPER)

	match scene:
		"home":_home_ui()
		"hangar":_hangar()
		"ready","play","impact":_hud()
		"pause","end":_result_ui()
		"review":arena.review.draw(self,arena)
		"map":_map_ui()
		"settings":_settings_ui()
		"log":_log_ui()
		"book":_book_ui()
		"album":_album_ui()
		"photo":
			# The stored pixels already include the safe-area whitespace.
			if album.image:
				var size=album.image.get_size()
				var bounds=full if size==get_viewport().get_texture().get_size() else album.fit(size,full)
				draw_texture_rect(album.image,bounds,false)
			hit(full,"back")
		"award":_award_detail()
	if notify_t>0 and scene not in ["impact","photo"]:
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

const Brand = preload("res://game/wordmark.gd")
const CONFETTI = Brand.CONFETTI

func _mode_logo(i:int,p:Vector2,held:bool):
	var scale_factor=.91 if held else 1.0
	var r=3.55*scale_factor
	if i==0:
		disk(p,r,INK)
		for side in [-1,1]:
			for j in logo_curve.size():
				disk(p+logo_curve[j]*Vector2(side,1)*scale_factor,r,CONFETTI[(j*3+side+7)%7])
	else:
		# The dots on the cloth follow one gentle fold.
		for j in 7:
			disk(p+Vector2(-17,-21+j*7.55)*scale_factor,r,CONFETTI[(j*2+1)%7])
		for x in range(1,6):
			for y in (3 if x<5 else 2):
				var q=Vector2(-17+7.55*x,-20.0+y*7.55+2.1*sin(x*1.05))
				disk(p+q*scale_factor,r,CONFETTI[(2*x+3*y+5)%7])

const SCATTER=[
	Vector2(16,107),Vector2(54,137),Vector2(68,92),Vector2(100,113),
	Vector2(127,81),Vector2(161,99),Vector2(215,89),Vector2(241,109),
	Vector2(288,89),Vector2(321,114),Vector2(373,96),Vector2(26,160),
	Vector2(86,172),Vector2(112,141),Vector2(17,211),Vector2(61,201),
	Vector2(99,219),Vector2(37,249),Vector2(92,277),Vector2(43,300),
	Vector2(290,139),Vector2(331,160),Vector2(378,139),Vector2(302,194),
	Vector2(366,194),Vector2(338,225),Vector2(287,244),Vector2(379,252),
	Vector2(321,271),Vector2(358,299),Vector2(268,288),Vector2(129,251)
]

func _home_ui():
	var t=seconds if data.motion else 0.0
	glyph("coin",Vector2(38,51),.88)
	label(str(data.coins),53,51,16,INK,-1)
	round_btn(357,51,"settings","settings")
	# Fixed scatter keeps the silhouette clear as the face changes.
	for i in SCATTER.size():
		var point:Vector2=SCATTER[i]+Vector2(sin(t*.51+i)*4,sin(t*.8+i)*5)
		disk(point,6.1+fmod(i*3.7,3.8),CONFETTI[(i*5)%7])
	var cy=197+sin(2*t)*4
	for i in 14:
		var f=fposmod(i*.618+t*.2,1)
		var p=Vector2(200+sin(41*f)*27*f,cy+47+f*91)
		splat(p,5.2+f*2,Color(CONFETTI[i%7],.67*(1-f*.73)),i)
	var zoom=1.0
	if data.motion:
		zoom+=.08*sin(minf(1,face_age/.34)*PI)
		zoom-=.16*smoothstep(5.86,6.0,face_age)
	var side=130*zoom
	draw_texture_rect(Boss.Atlas.FACES[home_face-1][2],Rect2(200-side*.5,cy-side*.5,side,side),false)
	hit(Rect2(128,cy-68,144,136),"face"+str(home_face))
	plane(Vector2(200,330+sin(t*2)*3),20,-PI/2,selected)
	hit(Rect2(115,263,170,101),"hangar")
	Brand.draw_on(self)
	for i in 2:
		var x=118+i*164
		var key="endless" if i==0 else "map"
		var color=SKY if key==pressed else INK
		_mode_logo(i,Vector2(x,528),pressed==key)
		label(["无尽","冒险"][i],x,581,18,color)
		label(clock_text(data.best) if i==0 else "%03d / 255"%data.max_level,x,612,15,MUTED)
		hit(Rect2(x-78,478,156,169),key)
	round_btn(98,733,"log","log",PAPER,MUTED)
	plane(Vector2(200,734),13,-.95,selected)
	hit(Rect2(167,705,66,56),"hangar")
	mark("trophy",Vector2(302,733),.92,Color("e49a06"))
	hit(Rect2(274,704,56,56),"book")

func _hangar():
	_header("机库","%d   /   8"%(selected+1))
	plane(Vector2(200,292),59,-1.0,selected)
	round_btn(48,289,"back","left")
	round_btn(352,289,"next","right")
	label(PILOTS[selected],200,414,35,INK,0,true)
	label(TRAITS[selected],200,462,16,MUTED)
	for i in 8:
		var pos=Vector2(53+i*42,524)
		if selected==i:disk(pos,19,Color(LIVERY[i],.12))
		plane(pos,12 if i==selected else 10,-PI/2,i)
		if selected==i:disk(pos+Vector2(0,25),2.7,LIVERY[i])
		hit(Rect2(pos-Vector2(21,24),Vector2(42,48)),"pilot"+str(i))
	if unlocked():
		var mastery=mini(10,1+int(data.mastery[selected]/180.0))
		label("Lv. %d    ·    最佳  "%mastery+clock_text(float(data.best_by[selected])),200,590,16,MUTED)
		action_btn(654,"使用中" if data.pilot==selected else "选用","equip")
	else:
		label("持有 %d 枚金币"%data.coins,200,591,16,MUTED)
		action_btn(654,"解锁   %d  金币"%COST[selected],"unlock",SUN,INK)

func _numeral(number:String,x:float,y:float,sz:int,col:Color):
	var width=light.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	draw_string(light,Vector2(x-width*.5,y+(light.get_ascent(sz)-light.get_descent(sz))*.5),number,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func _hud():
	var a=arena
	var hue=Color("85667e") if pressed!="pause" else SKY
	var digits=Color("675963")
	for x in [27,38]:box(Rect2(x,39,6,25),hue,1)
	hit(Rect2(6,25,60,55),"pause")
	if a.level==0:
		_numeral(str(floori(a.elapsed)),200,50,31,digits)
		if a.boss:
			box(Rect2(138,73,124,3),RULE,2)
			box(Rect2(138,73,124*maxf(.01,a.boss.hp/a.boss.max_hp),3),RED,2)
			label("%d s"%ceili(a.director.eta),286,73,11,MUTED)
	elif a.boss:
		label(Boss.title(a.boss_id),200,40,18,INK,0,true,185)
		box(Rect2(135,61,130,4),RULE,2)
		box(Rect2(135,61,130*maxf(.01,a.boss.hp/a.boss.max_hp),4),RED,2)
		for step in ([.33,.67] if a.boss_id==51 else [.5]):
			line(Vector2(135+130*step,59),Vector2(135+130*step,67),PAPER,1.6)
	elif a.exit_open:label("向上飞出",200,50,20,MINT,0,true)
	elif a.defeat_at>=0:label("已击退  ·  %d"%maxi(1,ceili(a.gate_at-a.elapsed-.000001)),200,50,19,INK)
	else:_numeral("%02d"%ceili(maxf(0,a.stage.time-a.elapsed)),200,50,30,digits)
	var n=str(a.coins)
	var w=light.get_string_size(n,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var cp=Vector2(371-w-12,51)
	ring(cp,9,Color("f8b703"),2.2)
	_numeral("$",cp.x,51,15,Color("db9412"))
	_numeral(n,379-w*.5,51,21,Color("b17809"))
	if scene=="ready":
		var msg="任意位置滑动，手速就是飞行速度" if a.elapsed==0 else "拖动继续"
		if a.level and a.elapsed==0:
			msg=a.objective()
			if a.level==1:msg="拖动飞机，躲开彩点"
			elif a.level==5:msg="红线定住，再横移"
			elif a.level==8:msg="进金圈后，滑动瞄准"
		if practice:
			if a.practice_item>=0:
				msg=Arena.ITEMS[a.practice_item][1]
				round_btn(50,748,"back","book_return")
				round_btn(350,748,"next","next_item")
			if a.practice_pattern>=0:
				if a.elapsed==0:Patterns.options(self,a.emitter)
				msg=Patterns.E.TITLES[a.practice_pattern]
				if start_snapshot.has("phrase"):msg=" ".join(Patterns.Words.PHRASES[start_snapshot.phrase])
				round_btn(50,748,"back","book_return")
				round_btn(350,748,"next","next_pattern")
			msg="试飞   "+msg
		label(msg,200,749,14,MUTED,0,false,256 if practice else 340)
	else:
		var msg=a.bottom_hint()
		label(msg,200,728,13,INK,0,false,340)
		Arena.Badge.rail(self,a,756)
		if a.level and not practice:
			var goal=Medals.target(a.level)
			var count=mini(goal,a.picked_count)
			for k in goal:
				disk(Vector2(200+(k-(goal-1)*.5)*8,80),2.4,MINT if k<count else RULE)
		if a.picked_time>0 and not Arena.Badge.site(a).is_finite():
			Icons.draw(self,a.picked_id,Vector2(25,749),10)

func _outcome(a,pause:bool)->Array:
	if pause:return ["暂停",a.objective()]
	var info=results.cause.get("cause","中弹")
	if practice:return ["试飞  ·  不计成绩","已击退  ·  安全飞出" if results.won else info]
	if a.level==0:return ["新纪录" if results.best else "飞行结束",info]
	if results.won:
		if a.boss_id:
			return ["谢谢你飞到这里" if a.level==255 else "已击退  ·  安全飞出","%.2f 秒击退    ·    反制 %d 次"%[results.defeat_at,results.counters]]
		return ["第 %03d 关  ·  过关"%a.level,"已从顶部飞出"]
	if a.boss_id:
		if results.defeat_at>=0:return ["已击退  ·  撤离中弹",("出口已开" if a.exit_open else "开门前")+"  ·  "+info]
		return [Boss.title(a.boss_id)+"  ·  未击退","剩余 %d%%  ·  "%ceili(100*results.boss_hp)+info]
	if a.exit_open:return ["出口已开  ·  中弹",info]
	return ["第 %03d 关  ·  中弹"%a.level,"距离开门还差 %.1f 秒  ·  "%maxf(0,a.stage.time-a.elapsed)+info]

func _result_ui():
	var pause=scene=="pause"
	var a=arena
	var words=_outcome(a,pause)
	label(words[0],200,125,25,INK,0,true,346)
	if pause or not a.boss_id:plane(Vector2(200,219),32,-1.22,a.pilot)
	else:draw_texture_rect(Boss.Atlas.FACES[a.boss_id-1][2],Rect2(163,182,74,74),false)
	label(clock_text(a.elapsed),200,331,43,INK,0,true)
	label(words[1],200,388,15,MUTED,0,false,350)
	if not pause:
		label("消除  %d"%a.kills if practice else "消除  %d      金币  +%d"%[a.kills,results.coins_delta],200,426,16,INK)
		if not practice:
			if a.level>0:
				_stars(200,462,results.mask,9)
				var names=[]
				for i in 3:
					if results.new_bits&(1<<i):
						var x=200+(i-1)*24.3
						line(Vector2(x-7,476),Vector2(x+7,476),SUN,2.)
						names.append(["通关","无伤","收集"][i])
				var change_text=("新获"+"、".join(names)+"星") if names else ""
				if a.hits and results.old_mask&2:
					change_text+=("    " if names else "")+"无伤已在此前获得"
				elif a.hits and not change_text:change_text="本局受击 · 无伤星未获得"
				label(change_text,200,494,13,MUTED,0,false,350)
			elif a.director.visits:label("击退首领   %d / %d"%[a.director.victories,a.director.visits],200,463,14,INK)
			var earned=results.get("earned",[])
			if not earned.is_empty():
				label(("达成 ×%d    "%earned.size() if earned.size()>1 else "达成    ")+earned[0],200,521,13,SKY,0,false,338)
	var primary=_primary()
	action_btn(553,primary[0],primary[1])
	var actions=[["home","主页"]]
	if pause:actions.append(["settings","设置"])
	elif practice:
		if a.practice_item>=0 or a.practice_pattern>=0:
			var item=a.practice_item>=0
			actions.append(["book_return","道具图鉴" if item else "弹幕图鉴"])
			actions.append(["next_item" if item else "next_pattern","下一件" if item else "下一组"])
		elif start_snapshot.get("from_book",false):actions.append(["boss_return","首领图鉴"])
	elif not results.won:
		if a.review and not a.review.frames.is_empty():actions.append(["review","最后两秒"])
		if results.get("captured",false):actions.append(["album","中弹瞬间"])
	elif a.level==255:actions.clear()
	for j in actions.size():
		var x=200+(j-(actions.size()-1)*.5)*124
		var cmd=actions[j][0]
		var q=Vector2(x,694)
		if cmd=="review":
			ring(q,12,SKY,1.8)
			path([q+Vector2(0,-7),q,q+Vector2(5,3)],SKY,1.8)
			line(q+Vector2(-4,-16),q+Vector2(4,-16),SKY,2.)
		elif cmd=="album":mark("picture",q,.95,INK)
		elif cmd=="book_return":
			if a.practice_item>=0:Icons.draw(self,a.practice_item,q,15)
			else:Patterns.stamp(self,a.practice_pattern,q,14)
		elif cmd=="boss_return":draw_texture_rect(Boss.Atlas.FACES[a.boss_id-1][2],Rect2(q-Vector2(14,14),Vector2(28,28)),false)
		else:glyph("next" if cmd.begins_with("next") else cmd,q,1.,INK)
		label(actions[j][1],x,730,13,SKY if cmd=="review" else MUTED)
		hit(Rect2(x-50,664,100,86),cmd)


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
		label("首领  ·  "+Boss.title(selected_level/5) if s.boss else "生存 %d 秒  ·  "%int(s.time)+s.wave,200,608,17,INK)
		var desc=s.plan.action if s.has("plan") else (Boss.hint(selected_level/5) if s.boss else "时间到后，从顶部飞出")
		label(desc,200,642,15,INK)
		var mask=Medals.mask_for(data,selected_level)
		var goals=[]
		for j in 3:
			if not (mask&(1<<j)):goals.append(["通关","无伤","拾取 %d 件"%Medals.target(selected_level)][j])
		label("三星已齐" if goals.is_empty() else "还差   "+"   ·   ".join(goals),200,670,12,MUTED)
		action_btn(704,"进入第 %03d 关"%selected_level,"launch",SUN,INK)

func _settings_ui():
	_header("飞行设置","SETTINGS")
	for i in 5:
		var y=214+i*69
		var key=["music","sound","vibrate","motion","relative"][i]
		var hue=[SKY,RED,VIOLET,MINT,Color("e39b0b")][i]
		disk(Vector2(51,y),18,Color(hue,.11))
		mark(["music","sound","vibrate","motion","touch"][i],Vector2(51,y),.94,hue)
		label(["音乐","音效","触感反馈","动态特效","操作方式"][i],84,y,16,INK,-1)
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
	label("滑得越快，飞得越快。轻滑可微调。" if data.relative else "飞机朝手指上方的目标飞行",200,643,14,MUTED)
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

	label("冒险   %d / 765    ★"%Medals.total(data),30,757,14,MUTED,-1)
	if not album.cards.is_empty():
		mark("picture",Vector2(271,757),.78,SKY)
		label("飞行画册",331,757,14,SKY)
		hit(Rect2(234,732,145,49),"album")

const SECTIONS=["续航","破局","冒险","身法","收藏"]
const TONES=[SKY,RED,MINT,VIOLET,Color("c58400")]
var focus_medal=-1

func _last_page()->int:
	return [4,ceili(Arena.ITEMS.size()/6.)-1,4,Patterns.WORD_PAGE][panel]

func _pager(pages):
	if detail>0:round_btn(56,616,"back","prev")
	if detail+1<pages:round_btn(344,616,"next","more")
	for i in pages:
		var p=Vector2(200+(i-(pages-1)*.5)*17,616)
		if i==detail:box(Rect2(p.x-6,p.y-3,12,6),INK,3)
		else:disk(p,3,RULE)

func _awards():
	var medals=Medals.list_for(data)
	var count=medals.filter(func(m):return m.earned).size()
	var tone=TONES[detail]
	round_btn(41,49,"back","back")
	mark("trophy",Vector2(323,49),.77,Color("d49406"))
	label("%d / 30"%count,380,49,15,INK,1)
	label("奖杯收藏",25,108,29,INK,-1,true)
	label("0%d   %s"%[detail+1,SECTIONS[detail]],370,110,15,tone,1)
	for i in 30:
		var col=TONES[i/6] if medals[i].earned else Color("eaebef")
		box(Rect2(26+i*11.7,146,8.8,5),col,2)
	for i in 6:
		var id=detail*6+i
		var medal=medals[id]
		var x=81+119*(i%3)
		var y=257+i/3*195
		var key="award"+str(id)
		Badges.draw(self,id,Vector2(x,y),43 if key==pressed else 49,medal.earned)
		label(medal.name,x,y+73,15,INK,0,true,113)
		if medal.earned:
			glyph("tick",Vector2(x,y+101),.69,tone)
		else:
			mark_or_lock(x,y+101)
		hit(Rect2(x-55,y-63,110,176),key)
	_pager(5)

func mark_or_lock(x,y):
	glyph("lock",Vector2(x,y),.55,Color("b1b7c0"))

func _award_detail():
	var id=focus_medal
	var m=Medals.list_for(data)[id]
	var tone=TONES[id/6]
	round_btn(41,50,"back","back")
	label("第 %02d 枚  /  %s"%[id+1,SECTIONS[id/6]],367,50,14,MUTED,1)
	for i in 14:
		var v=Vector2.from_angle(i*TAU/14)
		disk(Vector2(200,278)+v*(121+17*sin(i*1.2)),1.9+i%3,Color(tone,.33))
	Badges.draw(self,id,Vector2(200,278),101,m.earned)
	label(m.name,200,458,30,INK,0,true)
	label(m.desc,200,511,16,MUTED,0,false,348)
	if m.earned:glyph("tick",Vector2(164,591),.9,tone)
	else:glyph("lock",Vector2(164,591),.88,MUTED)
	label("已获得" if m.earned else "待解锁",219,591,16,tone if m.earned else MUTED)
	round_btn(111,704,"back","older")
	label("%02d / 30"%(id+1),200,704,16)
	round_btn(289,704,"next","newer")

# The last six-slot catalogue page has one new item. Use the remaining
# space to demonstrate the three ways a flight path now activates a tool.
func _route_trials():
	var orange:=Color("e76621")
	for i in 3:
		var id:int=[60,48,41][i]
		var y:float=229+i*135
		hit(Rect2(26,y-62,348,124),"try"+str(id))
		Arena.Badge.tile(self,id,Vector2(52,y),20,1.)
		label(Arena.ITEMS[id][0],88,y-15,19,INK,-1,true)
		label(["蓄力瞄准，冲到终点爆开","画条弯路，车尾留下火星","直飞蓄电，转弯连锁放电"][i],88,y+15,13,MUTED,-1,false,158)
		glyph("next",Vector2(360,y),.52,MUTED)
		line(Vector2(28,y+67),Vector2(372,y+67),RULE)
		match id:
			60:
				var q:=Vector2(314,y-10)
				draw_dashed_line(q+Vector2(-49,22),q,orange,1.4,4.)
				plane(q+Vector2(-49,22),8,-.42,0)
				for j in 8:
					var v:=Vector2.from_angle(j*PI/4)
					var t:=q+v*(21 if j%2 else 18)
					poly([q+v*7,t,t+v.orthogonal()*5.],orange if j%2 else SUN)
			48:
				var q:=Vector2(290,y+11)
				var colors:=[VIOLET,RED,SUN,MINT,SKY]
				for j in 5:
					var phi:=PI+.47*j
					var p:=q+Vector2.from_angle(phi)*30
					draw_set_transform(p,phi+PI*.5)
					box(Rect2(-6,-4,12,8),colors[j],2,1,INK)
					for x in [-3,2]:box(Rect2(x,-2,2,3),Color.WHITE,1)
					draw_set_transform(Vector2.ZERO)
				plane(Vector2(318,y-6),8,.66,0)
			41:
				var p:=Vector2(267,y+17)
				path([p,p+Vector2(26,0),p+Vector2(26,-29)],INK,1.55)
				plane(p+Vector2(26,-35),7,-PI*.5,0)
				var v:=[p+Vector2(26,0),p+Vector2(45,5),p+Vector2(40,-15),p+Vector2(64,-23)]
				path(v,Color("f0a900"),2.2)
				for j in 3:disk(v[j+1],3.8,[SKY,RED,MINT][j])


func _book_ui():
	if panel==3:Patterns.page(self,detail)
	elif panel==2:
		_awards()
	else:
		_header("首领图鉴" if panel==0 else "道具图鉴","已击败 %d / 51"%(data.cleared/5) if panel==0 else "点按道具试飞")
		if panel==1 and detail==10:
			label("航迹试飞",366,127,15,SKY,1,true)
			_route_trials()
		elif panel==1:
			box(Rect2(236,106,135,37),Color("edf4ff"),18)
			Icons.draw(self,60,Vector2(257,124),11.)
			label("航迹试飞",312,124,14,SKY,0,true)
			hit(Rect2(231,97,145,56),"route_trials")
			for i in 6:
				var y=215+i*63
				var id=detail*6+i
				if id>=Arena.ITEMS.size():break
				hit(Rect2(26,y-30,348,60),"try"+str(id))
				Arena.Badge.tile(self,id,Vector2(49,y),21.0,1.0)
				glyph("next",Vector2(359,y),.58,MUTED)
				label(Arena.ITEMS[id][0],80,y,16,INK,-1)
				label(Arena.ITEMS[id][1],146,y,13,MUTED,-1,false,198)
				line(Vector2(28,y+31),Vector2(372,y+31),RULE,1)
		else:
			for i in mini(12,51-detail*12):
				var id=detail*12+i+1
				var x=68+i%4*88
				var y=242+i/4*108
				if id*5>data.cleared:
					disk(Vector2(x,y),23,Color("f4f5f8"))
					glyph("lock",Vector2(x,y),.9,Color("b0b7c5"))
				else:hit(Rect2(x-40,y-39,80,87),"face"+str(id))
				label(Boss.title(id) if id*5<=data.cleared else "%03d"%[id*5],x,y+39,13,MUTED)
		_pager(ceili(Arena.ITEMS.size()/6.) if panel==1 else 5)
	for i in 4:
		var x=59+94*i
		var col=INK if panel==i else MUTED
		if i==0:draw_texture_rect(Boss.Atlas.FACES[2][2],Rect2(x-13,674,26,26),false)
		elif i==1:Icons.draw(self,29,Vector2(x,687),13)
		elif i==2:mark("trophy",Vector2(x,687),.89,Color("e39505"))
		else:Patterns.stamp(self,6,Vector2(x,687),12)
		label(["首领","道具","成就","弹幕"][i],x,722,15,col)
		if panel==i:box(Rect2(x-10,742,20,3),INK,2)
		hit(Rect2(x-47,658,94,93),["bosses","items","medals","patterns"][i])


func _album_ui():
	if album.cards.is_empty():return
	var card=album.cards[album.index]
	round_btn(47,52,"back","back")
	label("飞行画册",200,52,18,INK,0,true)
	label("%d / %d"%[album.index+1,album.cards.size()],366,52,14,MUTED,1)
	box(Rect2(40,100,326,566),Color("f3f4f7"),8)
	box(Rect2(37,96,326,566),PAPER,8,1,RULE)
	if album.image:
		var bounds=Rect2(41,100,318,490)
		draw_texture_rect(album.image,album.fit(album.image.get_size(),bounds),false)
		hit(Rect2(37,96,326,566),"photo")
	line(Vector2(53,590),Vector2(347,590),RULE,1)
	plane(Vector2(68,626),12,-1,int(card.pilot))
	label("中弹瞬间" if card.get("impact",false) else "本局画纸",91,614,16,INK,-1,true)
	label("点按放大",91,638,12,SKY,-1)
	label(clock_text(card.time),340,614,17,INK,1,true)
	label(("无尽" if card.level==0 else "第 %d 关"%card.level)+"  /  %d 点"%card.kills,340,638,12,MUTED,1)
	if album.cards.size()>1:
		round_btn(58,718,"back","prev_pic")
		round_btn(342,718,"next","next_pic")
	label("自动保留最近四张",200,718,14,MUTED)

func _capture_series():
	if DisplayServer.get_name()=="headless":
		push_error("Preview screenshots require a rendering display")
		get_tree().quit(1)
		return
	# Exported packs are read-only, including when run with the editor binary.
	if FileAccess.file_exists("res://project.binary") or not FileAccess.file_exists("res://project.godot"):
		preview_directory="user://previews"
	if DirAccess.make_dir_recursive_absolute(preview_directory)!=OK:
		push_error("Could not create screenshot directory")
		get_tree().quit(1)
		return
	print("Preview folder: ",ProjectSettings.globalize_path(preview_directory))
	home_face=6
	await _snap("home")
	act("map")
	await _snap("map")
	play(1,{"seed":376})
	await _snap("ready")
	change("play")
	arena.safe=4.0
	for i in 210:arena.step(1.0/60)
	arena.safe=0
	await _snap("play")
	change("pause")
	await _snap("pause")
	home()
	for k in [5,15,255]:
		play(k,{"seed":55})
		change("play")
		arena.safe=4.0
		for i in (115 if k==5 else 174):arena.step(1.0/60)
		arena.safe=0
		await _snap("boss%d"%k)
		home()
	act("hangar")
	await _snap("hangar")
	home()
	act("book")
	act("items")
	for j in 4:act("more")
	await _snap("items")
	act("more")
	await _snap("items6")
	act("medals")
	await _snap("medals")
	act("award7")
	await _snap("trophy")
	home()
	play(0,{"seed":227})
	arena._spawn_item(24,Vector2(255,268))
	change("play")
	arena.safe=10.0
	for i in 178:arena.step(1./60.)
	arena.begin_drag(Vector2.ZERO)
	arena.drag_to(Vector2.ZERO,Vector2(55,-120)/arena.sensitivity)
	for i in 178:
		arena.drag_to(Vector2.ZERO,Vector2.from_angle(-2+i*.011)*4)
		arena.step(1./60.)
	await _snap("light")
	arena.end_drag()
	arena.safe=0
	# Let a real dot hit once the sweeper's protection expires.
	for i in 1200:
		arena.step(1./60.)
		if arena.done:break
	if scene!="impact":
		push_error("Preview did not reach a fatal collision")
		get_tree().quit(1)
		return
	var hit_frame=await _snap("hit")
	while scene=="impact":await get_tree().process_frame
	await _snap("end")
	act("album")
	await _snap("album")
	act(_at(Vector2(200,300)))
	var full_frame=await _snap("full")
	if scene!="photo" or hit_frame.get_data()!=full_frame.get_data():
		push_error("Full album photo differs from impact frame")
		get_tree().quit(1)
		return
	print("Album: impact and full photo match pixel for pixel.")
	home()
	act("settings")
	await _snap("settings")
	get_tree().quit()

func _snap(file):
	if scene!="impact":age=1.0
	queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame=get_viewport().get_texture().get_image()
	if frame.save_png(ProjectSettings.globalize_path(preview_directory.path_join(file+".png")))!=OK:
		push_error("Failed to save preview: "+file)
		get_tree().quit(1)
	return frame

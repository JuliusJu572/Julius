extends SceneTree
## Render at 30 fps with --always-on-top to avoid skipped macOS frames. Skill close-ups use choreographed practice inputs and real
## pickups. Record attempts use the benchmark pilot without shields or cheats.
const Pilot=preload("res://scripts/pilot.gd")
var pilot=Pilot.new()
var game
var frame=0
var tick=0
var finger=Pilot.HOME
var sound=true
var failed=false
var scene_start=0
var example=-1
const CUTS={48:24,187:0,238:1,290:6,375:11,461:27,554:19,622:4}

func _initialize():
	seed(570)
	game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child.call_deferred(game)
	sound=DisplayServer.get_name()!="headless"

func _begin(id:int):
	example=id
	scene_start=frame
	game.play(0,{"seed":{6:140,19:150,24:161,27:168}.get(id,130+id)})
	game.practice=true
	var a=game.arena
	# This is a demonstration, with the target near the centre and a repeatable
	# starting layout. Particles and splashes are produced by live collisions.
	a.practice_item=id
	a.items.clear()
	a.item_cd=8
	a._spawn_item(id,Vector2(200,299))
	for j in 27:
		var pos=Vector2(200,270)+Vector2.from_angle(j*2.4)*Vector2(155,241)*(.52+(j%6)*.08)
		if pos.distance_to(a.player)>50 and (id!=27 or absf(pos.y-299)>45):a.add_dot(pos,Vector2.DOWN*14,0,5.8)
	if id==11:
		# Arrange a group inside and leave a clear path for the loop demonstration.
		a.dots.clear()
		a.spawn_cd=4
		for j in 17:
			var center=Vector2(200,411)+Vector2.from_angle(j*2.4)*(.25+j*.04)*Vector2(89,54)
			a.add_dot(center,Vector2.DOWN*7,0,5.8)
		for j in 21:
			var edge=Vector2(18+fmod(j*154.0,364),42+fmod(j*97.0,186))
			a.add_dot(edge,Vector2.RIGHT.rotated(j*2.)*24,0,5.8)
	game.change("play")
	a.begin_drag(Pilot.HOME)

func _demonstrate():
	var a=game.arena
	for sub in 2:
		var t=(frame-scene_start)/30.0+sub/60.0
		var dest=Vector2(200,lerpf(388,297,smoothstep(0,.82,t)))
		if t>.82:
			var u=t-.82
			match example:
				6:
					dest+=Vector2(-127*sin(3.9*u),113*(1-cos(u*3.6)))
				11:
					var phase=TAU*clampf(u/1.32,0,1)
					dest=Vector2(200+108*sin(phase),328+80*(1-cos(phase)))
				27:
					if a.tricks.portal_flash>0 or a.player.y>490:dest=Vector2(200,530)
					else:dest+=Vector2(103*sin(PI*minf(1,u/1.39)),0)
				_:
					dest+=Vector2(-66*sin(3*u),sin(2*u)*87)
		if a.done:break
		if example==24 and a.buffs.has(24):
			a.drag_to(Pilot.HOME,Vector2.UP.rotated(lerpf(-.9,4.1,smoothstep(.68,4.25,t)))*7)
		else:a.drag_to(Pilot.HOME,(dest-a.target)/a.sensitivity)
		a.step(Pilot.STEP)
	if a.done and not failed:
		failed=true
		push_error("Practice flight cut short %d"%example)
	if example==11 and frame==443 and a.loop_time<=0:push_error("missed loop")
	if example==27 and frame==528 and a.tricks.portal_flash<=0:push_error("missed warp")

func _start_run(rs:int):
	example=-1
	game.play(0,{"seed":rs})
	game.change("play")
	pilot=Pilot.new()
	tick=0
	finger=Pilot.HOME
	game.arena.begin_drag(finger)

func _fly():
	var a=game.arena
	if a.done:return
	if tick%Pilot.REACTION==0:pilot.wish=pilot._choose(a)
	pilot.velocity=pilot.velocity.move_toward(pilot.wish,Pilot.ACCELERATION*Pilot.STEP)
	var delta=pilot.velocity*Pilot.STEP/a.sensitivity
	if not Rect2(0,0,400,620).has_point(finger+delta):
		a.end_drag()
		finger=Pilot.HOME
		a.begin_drag(finger)
	finger+=delta
	a.drag_to(finger,delta)
	var boss_before=a.boss!=null
	a.step(Pilot.STEP)
	tick+=1
	if a.done:print("Flight lasted %.2f s, %d dots and %d visitors."%[a.elapsed,a.kills,a.director.visits])
	elif boss_before!=(a.boss!=null):game.audio.music("boss" if a.boss else "run")

func _skip(seconds:float):
	game.audio.configure(sound,false)
	while tick<60*seconds and not game.arena.done:_fly()
	if game.arena.done:
		failed=true
		push_error("Flight ended before requested edit.")
	game.audio.configure(sound,sound)

func capture(name):
	if not sound:return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://builds/"+name+".png")

func _process(_dt):
	if not is_instance_valid(game):return true
	if not game.is_node_ready():return false
	if frame==0:
		game.preview=true
		game.home_face=6
		game.face_age=4.91
		game.audio.configure(sound,sound)
		game.data.vibrate=false
	if frame in CUTS:_begin(CUTS[frame])
	if frame==692:
		_start_run(944)
		_skip(29.4)
	if frame==805:_skip(73.7)
	if frame==978:
		_start_run(127)
		_skip(21.5)
	if frame>=48 and frame<692:_demonstrate()
	elif frame>=692 and game.arena and not failed:
		_fly()
		_fly()
	if failed:
		quit(1)
		return false
	var snaps={106:"station",113:"sweep",207:"burst",258:"ray",353:"fire",429:"loop",
		504:"gates",596:"fish",667:"roller",747:"heart",806:"late",901:"visitor",1066:"recap",1119:"paper",1172:"awards"}
	if frame in snaps:capture(snaps[frame])
	if frame==1090 and sound:game.act("album")
	if frame==1152:
		game.home()
		game.act("book")
	if frame==1208:game.home()
	if frame==1248:
		game.audio.configure(false,false)
		game.audio.music("off")
	if frame==1270:game.queue_free()
	frame+=1
	return frame>1271

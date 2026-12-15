extends SceneTree
## Record a short, deterministic gameplay sampler using the actual arenas.
## Run from the project with --write-movie builds/demo.avi --fixed-fps 30.
var game
var frame=0

func _initialize():
	seed(570)
	game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child.call_deferred(game)

func _process(_dt):
	if not game.is_node_ready():return false
	if frame==0:
		game.profile.volatile_mode=true
		game.preview=true
		if DisplayServer.get_name()!="headless": game.audio.configure(true,true)
		game.audio.music("menu")
		game.selected=0
		game.data.motion=true
		game.data.relative=true
		game.data.sensitivity=1.0
		game.data.vibrate=false
	if frame==50:begin(0,227)
	if frame==238:begin(15,55)
	if frame==342:begin(0,255,26)
	if frame==442:begin(0,912,29)
	if frame==505:begin(5,155)
	if frame>=50 and frame<605:
		var a=game.arena
		for i in 2:
			var t=a.elapsed
			var p=a.player
			if frame<238:
				if t<1.55:p=Vector2(200,388).lerp(Vector2(255,268),t/1.55)
				else:p=Vector2(191+93*cos((t-1.55)*1.7),295+100*sin((t-1.55)*2.6))
			elif frame<342:
				p=Vector2(200+124*sin(t*1.45),430+79*sin(t*2.7))
			elif frame<442:
				p=Vector2(200+117*sin(t*2),290+123*cos(t*1.8))
			elif frame<505:
				p=Vector2(200+102*sin(t*2.1),401+98*sin(t*2.7))
			else:
				p=Vector2(200+138*sin(t*1.64),410+76*sin(t*2.9))
			a.drag_to(p,p-a.player)
			a.step(1.0/60.0)
			if a.done:
				print("Collision at ",frame)
				return true
	if frame==605:game.home()
	if frame==607:game.audio.configure(false,false)
	frame+=1
	return frame>636

func begin(at:int,run_seed:int,item:=-1):
	game.play(at,{"seed":run_seed,"practice_item":item})
	game.change("play")
	game.arena.begin_drag(Vector2.ZERO)

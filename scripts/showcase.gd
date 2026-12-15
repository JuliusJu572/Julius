extends SceneTree
## Film a real run without touching any player files. The edit skips the middle
## of the flight, but all input and collisions still run at the physics rate.
const Pilot=preload("res://scripts/pilot.gd")
var pilot=Pilot.new()
var game
var frame=0
var tick=0
var finger=Pilot.HOME
var finish=-1
var sound=true

func _initialize():
	seed(570)
	game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child.call_deferred(game)
	sound=DisplayServer.get_name()!="headless"

func fly():
	var a=game.arena
	if a.done:return
	if tick%Pilot.REACTION==0:pilot.wish=pilot._choose(a)
	pilot.velocity=pilot.velocity.move_toward(pilot.wish,Pilot.ACCELERATION*Pilot.STEP)
	var delta=pilot.velocity*Pilot.STEP
	if not Rect2(0,0,400,620).has_point(finger+delta):
		a.end_drag()
		finger=Pilot.HOME
		a.begin_drag(finger)
	finger+=delta
	a.drag_to(finger,delta)
	var boss_before=a.boss!=null
	a.step(Pilot.STEP)
	tick+=1
	if a.done:
		finish=frame
		print("Flight lasted %.2f s; %d dots and %d visitors."%[a.elapsed,a.kills,a.director.visits])
	elif boss_before!=(a.boss!=null):game.audio.music("boss" if a.boss else "run")

func capture(name):
	if not sound:return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://builds/"+name+".png")

func _process(_dt):
	if not is_instance_valid(game): return true
	if not game.is_node_ready():return false
	if frame==0:
		game.preview=true
		game.audio.configure(sound,sound)
		game.data.vibrate=false
	if frame==48:
		game.play(0,{"seed":127})
		game.change("play")
		game.arena.begin_drag(finger)
	if frame==249:
		game.audio.configure(sound,false)
		while tick<60*70 and finish<0:fly()
		game.audio.configure(sound,sound)
	if frame>=48 and finish<0:
		fly()
		fly()
	if frame==251:capture("late")
	if frame==479:capture("visitor")
	if finish>=0:
		var dt=frame-finish
		if dt==21:capture("recap")
		if dt==48:game.act("album")
		if dt==71:capture("paper")
		if dt==118:
			game.home()
			game.act("book")
		if dt==131:capture("awards")
		if dt==170:game.act("award1")
		if dt==218:game.home()
		if dt==236:
			game.audio.configure(false,false)
			game.audio.music("off")
		if dt==266:
			game.queue_free()
		if dt==270:return true
	frame+=1
	return frame>1400

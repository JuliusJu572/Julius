extends "res://scripts/showcase.gd"
## A single, uncut flight with normal collision and rewards isolated in memory.
var tail=0
func _process(_dt):
	if tail>0:
		tail-=1
		if tail==1:game.queue_free()
		return tail==0
	if not is_instance_valid(game):return true
	if not game.is_node_ready():return false
	if frame==0:
		game.preview=true
		game.audio.configure(sound,sound)
		game.data.vibrate=false
		_start_run(911)
		game.change("ready")
	if frame==45:
		game.change("play")
		game.arena.begin_drag(finger)
	if frame>=45 and game.arena and not game.arena.done:
		_fly()
		_fly()
	if game.arena and game.arena.done:
		if game.scene=="end" and game.age>2.0:
			if sound: game.act("album")
			else: tail=3
		if game.scene=="album" and game.age>1.4:
			game.audio.configure(false,false)
			game.home()
			tail=18
	frame+=1
	return frame>5500

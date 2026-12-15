extends "res://scripts/showcase.gd"
## One uninterrupted run of the last room. In-memory save and standard pilot.
## godot --fixed-fps 30 --write-movie builds/finale.avi -s scripts/finale_replay.gd
var tail=0

func _process(_dt):
	if tail>0:
		tail-=1
		if tail==1:game.queue_free()
		return tail==0
	if not game.is_node_ready():return false
	if frame==0:
		game.preview=true
		game.audio.configure(sound,sound)
		game.data.vibrate=false
		game.play(255,{"seed":7102})
	if frame==45:
		game.change("play")
		game.arena.begin_drag(finger)
	if frame>=45:
		_fly()
		_fly()
		if game.arena.done:
			if not game.results.won:
				push_error("Final room did not clear")
				quit(1)
				return false
			print("Gate cleared. Time %.2f. Collected %d. Hits %d."%[game.arena.elapsed,game.arena.picked_count,game.arena.hits])
			tail=74
	frame+=1
	if frame>2550:
		push_error("Gate timeout")
		quit(1)
	return false

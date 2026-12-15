extends SceneTree
## Real practice rooms. Each cut shortens only the lead-in to the first warning.
## godot --always-on-top --fixed-fps 30 --write-movie /tmp/patterns.avi -s scripts/pattern_replay.gd
const DIR := "res://builds/Patterns"
const E := preload("res://game/emitter.gd")
# Shape, rhythm, density, file stem, key frame, duration, optional phrase.
const SHOTS := [
	[6,1,0,"open",86,115],[6,3,2,"rush",79,102],[6,4,1,"brake",102,122],
	[6,5,1,"gap",89,111],[14,0,1,"rose",70,108],[15,0,1,"clover",60,96],
	[16,0,1,"butterfly",82,100],[17,0,1,"plum",78,102],[18,0,1,"lotus",76,108],
	[19,0,1,"meteor",68,95],[0,1,0,"ring",95,120],[1,3,2,"star",75,100],
	[2,4,0,"wave",98,120],[3,0,1,"pulse",86,107],[4,5,1,"spiral",86,108],
	[5,3,2,"cross",74,93],[8,5,2,"bloom",79,98],[9,1,1,"heart",93,124],
	[10,2,0,"diamond",59,88],[11,0,2,"pinwheel",77,101],[12,4,1,"gate",85,106],
	[13,3,0,"hourglass",74,102],[20,0,1,"relay",80,117],[21,2,1,"fan",76,103],[22,0,1,"moon",67,92],
	[23,0,1,"eight",69,98],[24,0,0,"crown",60,109],[25,0,1,"snow",65,110],
	[26,3,2,"bolt",82,104],[27,0,1,"links",68,100],[28,0,1,"goldfish",62,108],
	[29,4,0,"arrows",72,110],[7,0,1,"hello",93,136,0],
	[7,4,0,"julius",94,148,1],[7,0,1,"respect",93,142,2]
]
var game
var time:=0
var take:=0
var frame:=0
var rendered:=false
var saved:=0

func _initialize():
	seed(2016)
	rendered=DisplayServer.get_name()!="headless"
	game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child.call_deferred(game)
	if rendered:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))

func capture(stem:String):
	if not rendered:return
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(DIR+"/"+stem+".png")==OK:saved+=1

func _process(_dt):
	if not is_instance_valid(game):return true
	if not game.is_node_ready():return false
	time+=1
	if time==1:
		game.preview=true
		game.data.vibrate=false
		game.act("patterns")
		game.audio.configure(rendered,rendered)
	if time in [46,91,136]:game.act("more")
	if time in [14,59,105,149]:capture("page"+str(game.detail))
	if time==181:game.play(0,{"practice_pattern":6,"rhythm":3,"density":2})
	if time==194:capture("choose")
	if time<233:return false
	if take==SHOTS.size():
		print("Recorded %d shots, %d stills."%[take,saved])
		if rendered and saved!=SHOTS.size()+5:push_error("Missing pattern shots")
		game.queue_free()
		return false
	var cut:Array=SHOTS[take]
	if frame==0:
		var options={"practice_pattern":cut[0],"rhythm":cut[1],"density":cut[2],"seed":641+cut[0]}
		if cut.size()>6:options.phrase=cut[6]
		game.play(0,options)
		game.change("play")
		var a=game.arena
		# Compare shapes from a common site. The random-site reel uses the regular lottery.
		a.emitter.next_at=1./60
		a.emitter._plan(a)
		a.emitter.marker=Vector2(200,152)
		a.emitter._down=1.
		a.player=Vector2(11 if cut[0]==E.Shape.WORDS else 24,588)
		a.target=a.player
		a.message="%s    ·    %s    ·    %s"%[E.TITLES[cut[0]],E.Rhythm.LABELS[cut[1]],E.Rhythm.SPACING[cut[2]]]
		a.message_t=8.0
	for i in 2:game.arena.step(1./60)
	if game.arena.done or (frame==cut[4] and game.arena.emitter.fired==0):
		push_error("Missed shot %s frame %d"%[cut[3],frame])
		quit(1)
	if frame==cut[4]:capture(cut[3])
	frame+=1
	if frame==cut[5]:
		if take==SHOTS.size()-1:game.audio.configure(false,false)
		frame=0
		take+=1
	return false

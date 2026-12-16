extends "res://scripts/desk_replay.gd"
## Reproducible captures of the real route trials. The dash and cloud use
## their playable practice openers, the train uses the desk obstacle course.
## godot --resolution 540x1080 --fixed-fps 30 --audio-driver Dummy -s scripts/route_replay.gd -- ABSOLUTE_DIR
var output:String
var index:=0
var log_file:FileAccess
var unit:=0

func _initialize():record.call_deferred()

func _process(_dt:float)->bool:return false

func snapshot(stem:String):
	game.queue_redraw()
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	if stem!="":check(im.save_png(output.path_join(stem+".png"))==OK,"write "+stem)
	if unit==0:return
	check(im.save_png(output.path_join("frames/%04d.png"%index))==OK,"frame %d"%index)
	var a=game.arena
	var car=a.extra.convoy
	log_file.store_csv_line(PackedStringArray([str(index),str(unit),str(a.elapsed),str(a.player.x),
		str(a.player.y),str(a.kills),str(a.hits),str(a.jet.charging),str(a.jet.rushing),
		str(a.jet.bursts),str(car.leaving),str(a.extra.cloud.chains)]))
	index+=1

func drag(a,v:Vector2):
	var d:Vector2=v/a.sensitivity
	finger+=d
	a.drag_to(finger,d)
	a.step(STEP)

func jet_flight(side:int):
	unit=60
	game.play(0,{"practice_item":60,"seed":7144})
	if side==1:await snapshot("aim-start")
	game.change("play")
	var a=game.arena
	finger=Vector2(200,420)
	a.begin_drag(finger)
	var aim:=Vector2.UP.rotated(side*.61)
	var on_path:=0
	var target:=Vector2.ZERO
	for j in 62:
		for sub in 2:
			var k:=2*j+sub
			var v:=aim*(1.25 if k<28 else 0.)
			if k>=77:v=Vector2(-side*.4,-.8)
			if k==40:target=a.jet.aim(a)
			drag(a,v)
			if a.jet.rushing:on_path=a.kills
		var still=""
		if side==1:still={15:"aim",25:"rush",28:"impact",41:"ink"}.get(j,"")
		await snapshot(still)
	check(not a.done and a.jet.bursts==1 and a.jet.impact.distance_to(target)<.1,"reached marker")
	check(a.kills>on_path and on_path>=3,"swept lane and struck a separate cluster")
	print("Dash side=",side," endpoint=",a.jet.impact," lane=",on_path," total=",a.kills)
	a.end_drag()

func cloud_flight():
	unit=41
	game.play(0,{"practice_item":41,"seed":7102})
	game.change("play")
	var a=game.arena
	finger=a.player
	a.begin_drag(finger)
	for j in 67:
		for sub in 2:
			var k:=2*j+sub
			var v:=Vector2.RIGHT*72 if k==101 else Vector2.UP*30 if k==104 else Vector2.ZERO
			drag(a,v)
		await snapshot("chain" if j==53 else "")
	check(a.extra.cloud.chains==1,"one corner discharge")
	print("Cloud kills=",a.kills," chains=",a.extra.cloud.chains," hits=",a.hits)

func record():
	var args=OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path() or DisplayServer.get_name()=="headless":
		printerr("This capture needs a rendered window and an absolute directory")
		quit(2)
		return
	output=args[0]
	DirAccess.make_dir_recursive_absolute(output.path_join("frames"))
	log_file=FileAccess.open(output.path_join("frames.csv"),FileAccess.WRITE)
	log_file.store_line("frame,item,time,x,y,kills,hits,aiming,rushing,bursts,departing,chains")
	seed(131405)
	game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child(game)
	game.preview=true
	game.audio.configure(false,false)
	game.data.vibrate=false
	game.act("book")
	game.act("items")
	await snapshot("catalogue")
	game.act("route_trials")
	await snapshot("trials")
	var before=game.data.duplicate(true)
	await jet_flight(1)
	await jet_flight(-1)
	unit=48
	take=1
	seed(131405)
	start_take()
	var a=game.arena
	for j in CUTS[take][2]:
		frame=j
		for sub in 2:fly(a,(j*2+sub+1)*STEP)
		await snapshot({94:"curve",194:"depart"}.get(j,""))
	finish(a)
	await cloud_flight()
	check(game.data==before,"unchanged profile")
	game.free()
	log_file.close()
	print("Recorded ",index," frames. Errors ",int(failed))
	quit(int(failed))

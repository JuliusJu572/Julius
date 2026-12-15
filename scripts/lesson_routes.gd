extends SceneTree
## Reproducible one-finger demonstrations. No writes, immunity, target
## relocation or clicks on a pickup. Inputs are sent through begin/drag/end.
const Main=preload("res://main.tscn")
const Pilot=preload("res://scripts/pilot.gd")
const Cues=preload("res://scripts/mission_pilot.gd")
const DT:=1./60
var game
var dest:String
var gpu:bool
var failed:=0
var visited:={}
func _initialize():main.call_deferred()

func shot(file):
	if not gpu:return
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	if image.save_png(dest+"/"+file+".png")!=OK:failed+=1

func show(file):
	if visited.has(file):return
	visited[file]=true
	await shot(file)

func trial(level:int,route:String,value:int):
	game.play(level,{"seed":value})
	game.change("play")
	var a=game.arena
	var pilot=Cues.new() if route=="lure" else Pilot.new()
	var finger=Pilot.HOME
	a.begin_drag(finger)
	var heading=Vector2.ZERO
	var log:=PackedStringArray(["frame,dx,dy,repress,x,y,clock,kills,picked"])
	var last=0
	var first_kills=0
	var success=false
	var frame_id=0
	var collected=[]
	a.found.connect(func(id):collected.append(id))
	for f in 4920:
		if f%6==0:
			pilot.wish=pilot._choose(a)
			if a.exit_open:pass
			elif level==1 and route!="skip" and a.elapsed<5.05:
				var pull=Vector2(309,395) if route=="right" else Vector2(198,531)
				pilot.wish=((pull-a.player)*6).limit_length(264)
			elif route=="skip" or route=="avoid":
				# Follow the right margin and choose the clearest short move.
				var v=Vector2(322+40*cos(a.elapsed*1.6),370+180*sin(a.elapsed*1.6))
				var best=-INF
				for speed in pilot.directions:
					var dest=(a.player+speed*.19+pilot.velocity*.05).clamp(Pilot.MIN_POINT,Pilot.MAX_POINT)
					var score=-dest.distance_to(v)
					for d in a.dots:
						var gap=Geometry2D.get_closest_point_to_segment(d.p,a.player,dest-d.v*.24).distance_to(d.p)
						score-=maxf(0,30-gap)*10
					for item in a.items:
						var gap=Geometry2D.get_closest_point_to_segment(item.p,a.player,dest).distance_to(item.p)
						score-=maxf(0,45-gap)*20
					if score>best:
						best=score
						pilot.wish=speed
			elif level==4 and a.picked_count==0:
				for it in a.items:
					if it.get("side","")==route:
						pilot.wish=((it.p-a.player)*5).limit_length(Pilot.SPEED)
		pilot.velocity=pilot.velocity.move_toward(pilot.wish,DT*Pilot.ACCELERATION)
		var delta=pilot.velocity*DT/a.sensitivity
		var reset=not Rect2(0,0,400,620).has_point(finger+delta)
		if reset:
			a.end_drag()
			finger=Pilot.HOME
			a.begin_drag(finger)
		finger+=delta
		a.drag_to(finger,delta)
		var was=a.kills
		a.step(DT)
		log.append("%s,%.9f,%.9f,%s,%.5f,%.5f,%.6f,%s,%s"%[f,delta.x,delta.y,int(reset),a.player.x,a.player.y,a.elapsed,a.kills,a.picked_count])
		if a.done:break
		if last!=a.picked_count:
			if not last:first_kills=a.kills-was
			last=a.picked_count
		if gpu:
			if level==1 and a.elapsed>5.56 and a.picked_count==0:await show("001-turn")
			if level==4 and a.elapsed>5.16 and a.items.size()==2:await show("004-choice")
			if level==5 and a.boss and a.boss.duel.active() and not a.boss.duel.aiming:await show("005-lock")
			if level==5 and a.counters>0 and a.counter_until>a.elapsed:await show("005-counter")
			if level==8 and a.buffs.has(24) and a.buffs[24]<.84:await show("008-release")
			if level==255 and a.defeat_at>=0 and not a.exit_open and a.elapsed>a.defeat_at+.35:await show("255-withdraw")
			if a.exit_open:await show("%03d-open"%level)
	if a.exit_at>=0:
		success=true
		if level==1:
			success=(a.picked_count>=2 and first_kills>=2) if route!="skip" else not a.picked_count
		if level==4:success=collected.size()>=2 and collected[0]==(33 if route=="near" else 38)
		if level==5:success=(a.counters>0 if route=="lure" else a.counters==0)
		if level==8:success=24 in collected
	if success:
		var file=FileAccess.open(dest+"/%03d-%s-%s.csv"%[level,route,value],FileAccess.WRITE)
		file.store_string("\n".join(log))
		file.close()
		print("L%03d %s seed %s exit %.3f selected %s first clear %d counters %d"%[level,route,value,a.exit_at,collected,first_kills,a.counters])
		await show("%03d-result"%level)
	game.home()
	await process_frame
	return success

func main():
	dest=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dest)
	gpu=DisplayServer.get_name()!="headless"
	game=Main.instantiate()
	game.profile.volatile_mode=true
	root.add_child(game)
	game.preview=true
	game.set_physics_process(false)
	for spec in [[1,"right"],[1,"down"],[1,"skip"],[2,"rain"],[3,"pin"],[4,"near"],[4,"far"],[5,"normal"],[5,"lure"],[8,"post"],[255,"final"]]:
		var won=false
		for value in range(7101,7133):
			if await trial(spec[0],spec[1],value):
				won=true
				break
		if not won:
			print("unresolved ",spec)
			failed+=1
	game.play(4,{"seed":7101})
	game.change("play")
	var a=game.arena
	var finger:=Pilot.HOME
	a.begin_drag(finger)
	for k in 1050:
		var delta=Vector2(.93*cos(k*.035),.89*sin(k*.035))
		finger+=delta
		a.drag_to(finger,delta)
		a.step(DT)
		if a.done:break
	if a.done and gpu:
		while game.scene=="impact":await process_frame
		await shot("loss")
		game.act("review")
		await shot("review")
		a.review.seek(162)
		await shot("rewind")
		game.back()
	game.home()
	game.free()
	print("routes unresolved ",failed)
	quit(int(failed!=0))

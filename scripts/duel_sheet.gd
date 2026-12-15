extends SceneTree
## Continuous real practice flights. Save one visible cue per boss.
## godot --resolution 540x1080 --fixed-fps 30 --audio-driver Dummy --script scripts/duel_sheet.gd -- --dir=/tmp/julius-09/boss/after
const Pilot=preload("res://scripts/pilot.gd")
var folder:=""
var game
var successes:=0
var capture:=false

func _initialize():
	for flag in OS.get_cmdline_user_args():
		if flag.begins_with("--dir="):folder=flag.trim_prefix("--dir=")
	capture=DisplayServer.get_name()!="headless"
	if capture and (not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK):
		push_error("--dir requires an absolute output path")
		quit(1)
		return
	_run.call_deferred()

func ready_to_save(c)->bool:
	if not c.active():return false
	var t:float=c.b._round_time
	if c.id==1:return not c.aiming and t>.38
	if c.id==2:return t>.43
	if c.id==3:return c.state.has("gate")
	if c.id==13:return t>.4
	if c.id==15:return c.state.has("gate") and t>1.64
	if c.id==23:return t>1.2
	if c.id==51:return c.aiming and t>-.66 or c.state.has("gate")
	if c.id in [8,14,16,18,19,22,24,28,30,33,38,43,45,48,50]:return c.state.has("gate")
	if c.id in [11,31,36,46]:return t>c.state.get("release",INF)+.19
	if c.id in [6,17,21,35,40,42,49]:return c.aiming and t>-.47
	return t>.54

func _run():
	seed(7101)
	game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child(game)
	game.preview=true
	game.audio.configure(false,false)
	game.data.vibrate=false
	for idx in range(1,52):
		for attempt in 12:
			game.play(idx*5,{"seed":7101+attempt,"practice_boss":true})
			game.change("play")
			var a=game.arena
			var pilot=Pilot.new()
			var finger:=Vector2(200,353)
			a.begin_drag(finger)
			var found:=false
			for tick in 900:
				if tick%6==0:pilot.wish=pilot._choose(a)
				var active=a.boss.duel
				if idx==1 and active.aiming and active.active():
					var v:Vector2=active.origin+active.origin.direction_to(active.marks[0])*active.origin.distance_to(active.first)
					pilot.wish=(v-a.player).limit_length(52.)*5.5
				pilot.velocity=pilot.velocity.move_toward(pilot.wish,pilot.ACCELERATION/60.)
				var delta:Vector2=pilot.velocity/60./a.sensitivity
				if not Rect2(0,0,400,620).has_point(finger+delta):
					a.end_drag()
					finger=Vector2(200,353)
					a.begin_drag(finger)
				finger+=delta
				a.drag_to(finger,delta)
				a.step(1./60)
				if a.done or not a.boss:break
				var c=a.boss.duel
				if not ready_to_save(c) and not (attempt>=9 and c.active()):continue
				print("%03d seed=%d frame=%d t=%.3f round=%d phase=%d marks=%s %s"%[idx*5,7101+attempt,tick+1,a.elapsed,c.turn,c.b._phase,c.marks,c.hint()])
				game.queue_redraw()
				if capture:
					await RenderingServer.frame_post_draw
					if root.get_texture().get_image().save_png(folder.path_join("%03d.png"%(idx*5)))!=OK:
						push_error("Could not save boss %d"%idx)
						quit(1)
						return
				found=true
				successes+=1
				break
			if found:break
			if attempt==11:push_error("No counter visible %03d"%(idx*5))
			await process_frame
	game.free()
	print("Live counter cues: %d of 51, rendered=%s"%[successes,capture])
	quit(int(successes!=51))

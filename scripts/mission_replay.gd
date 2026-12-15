extends SceneTree
## Reapply recorded controls, skipping AI and all disk profiles. A meaningful
## replay must reproduce the route and the final result, not just the seed.
## godot --headless -s scripts/mission_replay.gd -- /path/to/ch01/*.json
const A=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const Pilot=preload("res://scripts/pilot.gd")


func _initialize():
	run.call_deferred()


func replay(a:A, trace:Dictionary) -> bool:
	var profile:=Profile.new()
	profile.volatile_mode=true
	a.setup(int(trace.level),0,{"seed":int(trace.seed)},profile.data)
	a.paint.enabled=false
	if trace.version!=a.rules_version or trace.reaction!=Pilot.REACTION or trace.hz!=Pilot.FPS:return false
	var finger:=Pilot.HOME
	var velocity:=Vector2.ZERO
	var pos:=0
	var frames:=int(trace.frames)
	a.begin_drag(finger)
	for frame in frames:
		var w:Array=trace.wish[frame/Pilot.REACTION]
		velocity=velocity.move_toward(Vector2(w[0],w[1]),Pilot.ACCELERATION*Pilot.STEP)
		var delta:Vector2=velocity*Pilot.STEP/a.sensitivity
		if not Rect2(0,0,400,620).has_point(finger+delta):
			a.end_drag()
			finger=Pilot.HOME
			a.begin_drag(finger)
		finger+=delta
		a.drag_to(finger,delta)
		a.step(Pilot.STEP)
		if a.done and frame!=frames-1:return false
		if frame%6==0 or a.done:
			if pos>=trace.trajectory.size():return false
			var row:Array=trace.trajectory[pos]
			if row[0]!=frame or absf(row[1]-a.elapsed)>.00001 or a.player.distance_to(Vector2(row[2],row[3]))>.001:return false
			if row[4]!=a.dots.size() or row[5]!=a.picked_count or row[6]!=a.counters:return false
			pos+=1
	a.end_drag()
	if pos!=trace.trajectory.size():return false
	if a.exit_at>=0:return trace.outcome=="exit"
	if not a.done:return trace.outcome=="timeout"
	if a.exit_open:return trace.outcome=="after_gate"
	if a.defeat_at>=0:return trace.outcome=="waiting"
	return trace.outcome==("undefeated" if a.level%5==0 else "flight")


func run():
	var errors:=0
	var count:=0
	for file in OS.get_cmdline_user_args():
		var trace=JSON.parse_string(FileAccess.get_file_as_string(file))
		if not trace is Dictionary or not trace.has_all(["frames","trajectory","wish","version","outcome"]):
			errors+=1
			push_error("Missing trace fields "+file)
			continue
		var a:=A.new()
		root.add_child(a)
		if not replay(a,trace):
			errors+=1
			push_error("Replay mismatch at tick %d, %s"%[a.tick,file])
		a.free()
		count+=1
		if count%8==0:await process_frame
	print("%d mission replays, %d errors"%[count,errors])
	quit(int(errors>0 or count==0))

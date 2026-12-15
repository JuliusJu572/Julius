extends SceneTree
## Search for a complete flight with counter rewards disabled, then replay
## the same seed with them enabled. This is a reachability witness, never a
## win-rate estimate. Uses only visible cues, no protection or world edits.
## godot --headless -s scripts/duel_routes.gd -- /tmp/test.csv 1 51
const Pilot=preload("res://scripts/pilot.gd")
const Arena=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const DT=1./60.

func _initialize():
	run.call_deferred()

func fly(level:int,run_seed:int,enabled:bool,frequency:int)->Array:
	var a=Arena.new()
	root.add_child(a)
	a.setup(level,0,{"seed":run_seed,"counter_rewards":enabled},Profile.new().data)
	a.paint.enabled=false
	var p=Pilot.new()
	var finger:=Pilot.HOME
	a.begin_drag(finger)
	for tick in 4920:
		if tick%frequency==0:p.wish=p._choose(a)
		p.velocity=p.velocity.move_toward(p.wish,Pilot.ACCELERATION*DT)
		var delta:Vector2=p.velocity*DT/a.sensitivity
		if not Rect2(0,0,400,620).has_point(finger+delta):
			a.end_drag()
			finger=Pilot.HOME
			a.begin_drag(finger)
		finger+=delta
		a.drag_to(finger,delta)
		a.step(DT)
		if a.done:break
	var row:=[level,run_seed,enabled,frequency,a.defeat_at,a.gate_at,a.exit_at,a.counters,
		a.bonus_damage,a.hits,a.picked_count,a.elapsed,a.exit_at>=0]
	a.free()
	return row

func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=3 or not args[0].is_absolute_path():
		push_error("Pass output CSV path, first and last boss IDs")
		quit(1)
		return
	var file=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_line("level,seed,rewards,reaction,defeat_at,gate_at,exit_at,counters,extra_damage,hits,pickups,elapsed,won")
	var unresolved:=[]
	for idx in range(int(args[1]),int(args[2])+1):
		var won:=false
		for j in 16:
			var freq:=10 if j<5 else (6 if j<11 else 4)
			var row:=fly(idx*5,7101+j,false,freq)
			file.store_csv_line(PackedStringArray(row))
			if row[7]!=0 or row[8]>0:
				push_error("reward leak at %d"%idx)
				quit(1)
				return
			if not row.back():continue
			var paired:=fly(idx*5,7101+j,true,freq)
			file.store_csv_line(PackedStringArray(paired))
			if paired.back():
				won=true
				print("%03d passes both, seed=%d, reaction=%d, no-reward exit=%.2f"%[idx*5,7101+j,freq,row[6]])
				break
		if not won:unresolved.append(idx*5)
		file.flush()
	file.close()
	print("Not witnessed: ",unresolved)
	quit(int(not unresolved.is_empty()))

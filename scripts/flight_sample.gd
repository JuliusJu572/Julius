extends SceneTree
## Deterministic diagnosis, no disk profile, no added protection or rewards.
const A=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const Pilot=preload("res://scripts/pilot.gd")
func _initialize():run.call_deferred()
func run():
	var dest=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dest)
	for name in ["new","mid","legacy"]:
		var p=Profile.new()
		if name!="new":
			p.data.merge({"cleared":255 if name=="legacy" else 37,"pilot":3,"coins":998,"best":113.4,"unlocked":255 if name=="legacy" else 11,"max_level":255 if name=="legacy" else 38,"room_stars":{"1":7,"19":3},"items":str((1<<54)-1 if name=="legacy" else 3081)},true)
		FileAccess.open(dest+"/"+name+".json",FileAccess.WRITE).store_string(JSON.stringify(p.data))
	for level in [0,1,4,5,255]:
		var a=A.new()
		root.add_child(a)
		a.setup(level,0,{"seed":7101},Profile.new().data)
		var pilot=Pilot.new()
		var finger=Vector2(200,390)
		a.begin_drag(finger)
		var file=FileAccess.open(dest+"/input-%03d.csv"%level,FileAccess.WRITE)
		file.store_line("frame,dx,dy,repress,elapsed,x,y,alive,kills,graze,hits,picked,coins,boss_hp,gate,done")
		for k in 4920:
			if k%10==0: pilot.wish=pilot._choose(a)
			pilot.velocity=pilot.velocity.move_toward(pilot.wish,Pilot.ACCELERATION/60.)
			var delta=pilot.velocity/60./a.sensitivity
			var reset=not Rect2(0,0,400,620).has_point(finger+delta)
			if reset:
				a.end_drag()
				finger=Vector2(200,390)
				a.begin_drag(finger)
			finger+=delta
			a.drag_to(finger,delta)
			a.step(1./60)
			file.store_line("%s,%.9f,%.9f,%s,%.6f,%.6f,%.6f,%s,%s,%s,%s,%s,%s,%s,%s,%s"%[k,delta.x,delta.y,int(reset),a.elapsed,a.player.x,a.player.y,a.dots.size(),a.kills,a.grazes,a.hits,a.picked_count,a.coins,a.boss.hp if a.boss else -1,int(a.exit_open),int(a.done)])
			if a.done:break
		file.close()
		a.free()
	quit()

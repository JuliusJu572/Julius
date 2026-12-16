extends SceneTree
## godot --headless -s scripts/ring_trials.gd -- OUT
## godot --headless -s scripts/ring_trials.gd -- OUT --survival
## godot --resolution 320x500 --audio-driver Dummy -s scripts/ring_trials.gd -- OUT
## Run this same file by absolute path against the previous project too.
## No automatic alignment to live beads: both builds receive the same strokes.
const A=preload("res://game/arena.gd")
const Pilot=preload("res://scripts/pilot.gd")
const Profile=preload("res://game/profile.gd")
const Tempo=preload("res://game/pattern_tempo.gd")
const DT:=1./60
const CENTER:=Vector2(200,310)
const FIELD:=Rect2(0,0,400,620)
const EXPECT_N:=[14,18,20]
const EXPECT_WIDTH:=[61.01694915,39.45205479,33.10344828]
const SPEED:=[122.,140.,152.]
const LANES:=["primary","left","opposite","right"]


func _initialize() -> void:
	run.call_deferred()


static func pitch(spacing:int) -> float:
	return deg_to_rad(360.-EXPECT_WIDTH[spacing])/(EXPECT_N[spacing]-1)


# Fixed probe design: the seam nearest each cardinal direction, modest
# lateral deviations, and a control deliberately centred on the next dot.
static func heading(spacing:int,lane:int,radius:float,shift:float,contact:bool) -> float:
	var axis:=PI*.5+.14
	if lane==0:return axis
	var half:=deg_to_rad(EXPECT_WIDTH[spacing]*.5)
	var step:=pitch(spacing)
	var slot:=roundi((lane*PI*.5-half)/step-.5)
	return axis+half+(slot+.5)*step+(step*.5 if contact else asin(shift/radius))


# Plan the whole input before stepping the game. An early death cannot
# change the remaining controls or their digest in a paired comparison.
static func strokes(origin:Vector2,start:Vector2,sensitivity:float,spacing:int,mode:int,radius:float,theta:float) -> PackedVector2Array:
	var start_radius:=origin.distance_to(start)
	var spoke:=0.
	var input:=PackedVector2Array()
	var previous:=start
	for frame in 230:
		var now:=(frame+2)*DT
		var movement_ticks:=frame+2-63+1
		if movement_ticks>=1:spoke+=SPEED[spacing]*DT*Tempo.rate(mode,movement_ticks*DT)
		var r:=lerpf(start_radius,radius+clampf((radius-spoke)*.54,-23.,23.),smoothstep(0.,.24,now))
		var turn:=lerp_angle(PI*.5,theta,smoothstep(.24,.95,now))
		var dest:=origin+Vector2.from_angle(turn)*r
		input.append((dest-previous)/sensitivity)
		previous=dest
		if spoke>radius+28.:break
	return input


# Move towards the front from outside, then continue inward. The only
# reference clock is the documented 60 Hz movement score. The live
# collision radii, shield and velocities are never altered by the probe.
# A practice trial starts this path exactly one tick after source lock.
static func pass_front(a:A,spacing:int,mode:int,radius:float,lane:int,shift:float,contact:bool,photo:=false,angle:=INF) -> Dictionary:
	var origin:Vector2=a.emitter.source.p
	var theta:=heading(spacing,lane,radius,shift,contact) if not is_finite(angle) else angle
	var input:=strokes(origin,a.player,a.sensitivity,spacing,mode,radius,theta)
	var finger:=Vector2(200,375)
	var actual_radius:=0.
	var outside:=false
	var inside:=false
	var crossing:=INF
	var clearance:=INF
	var sample_count:=0
	var cores:=true
	for delta in input:
		if not FIELD.has_point(finger+delta):
			a.end_drag()
			finger=Vector2(200,375)
			a.begin_drag(finger)
		finger+=delta
		a.drag_to(finger,delta)
		a.step(DT)
		var n:=0
		for d in a.dots:
			if d.get("wave_id",-1)!=0:continue
			var expected:=7.4 if n%4==1 else 5.8
			cores=cores and d.r==expected and absf(d.core-expected*.468)<.00001 and d.warm==0.
			n+=1
			actual_radius=origin.distance_to(d.p)
			clearance=minf(clearance,d.p.distance_to(a.player)-d.core-a.hit_radius)
		sample_count=maxi(sample_count,n)
		if a.done:break
		var player_r:=origin.distance_to(a.player)
		if n>0 and player_r>actual_radius+12.:outside=true
		if n>0 and player_r<=actual_radius and not is_finite(crossing):crossing=player_r
		if n>0 and player_r<actual_radius-12.:inside=true
		if inside or (photo and actual_radius>=radius):break
	var unassisted:bool=a.safe<=0. and a.shield==0 and a.kills==0 and a.picked_count==0
	var hit:bool=a.done and a.hits==1 and a.last_hit.get("cause","")=="特殊弹幕"
	var passed:bool=not a.done and outside and inside and absf(crossing-radius)<3.
	return {"lane":LANES[lane],"radius":radius,"count":sample_count,"spacing":spacing,"rhythm":mode,
		"deg":rad_to_deg(theta),"shift":shift,"control":int(contact),"passed":int(passed),
		"hit":int(hit),"authentic":int(unassisted and cores),"front":actual_radius,
		"player_r":origin.distance_to(a.player),"clearance":clearance,"frame":a.tick,
		"elapsed":a.elapsed,"input":input}


func trial(parent:Node,spacing:int,mode:int) -> A:
	var a:=A.new()
	parent.add_child(a)
	var profile:=Profile.new()
	profile.volatile_mode=true
	a.setup(0,0,{"seed":9820,"practice_pattern":6,"density":spacing,"rhythm":mode},profile.data)
	a.paint.enabled=false
	a.emitter._plan(a)
	a.emitter.marker=CENTER
	a.begin_drag(Vector2(200,375))
	for i in 121:a.step(DT)
	return a


func photo(out:String,spacing:int,lane:int,radius:float,shift:float,name:String) -> void:
	var v:=SubViewport.new()
	v.size=Vector2i(800,1240)
	root.add_child(v)
	v.canvas_transform=Transform2D(0.,Vector2(2,2),0.,Vector2.ZERO)
	v.render_target_update_mode=SubViewport.UPDATE_ONCE
	var a:=trial(v,spacing,0)
	var result:=pass_front(a,spacing,0,radius,lane,shift,false,true)
	await RenderingServer.frame_post_draw
	var image:=v.get_texture().get_image()
	if image.save_png(out.path_join(name+".png"))!=OK:push_error("Image write failed "+name)
	print(name," front ",result.front," hit ",result.hit)
	v.free()


func _record(file:FileAccess,columns:PackedStringArray,row:Dictionary) -> int:
	row.input_hash=hash(row.input)
	var fields:=PackedStringArray()
	for key in columns:fields.append(str(row[key]))
	file.store_csv_line(fields)
	return int(not row.authentic or row.hit+row.passed!=1)


# This independent cohort tests the interaction with normal chasers.
# The policy and seeds match between builds, the pilot reacts to live dots.
func survival(dest:String) -> void:
	var file:=FileAccess.open(dest.path_join("survival.csv"),FileAccess.WRITE)
	file.store_line("spacing,seed,chase,survived,elapsed,peak,issued,fired,direction")
	for spacing in 3:
		var totals:=[0,0]
		for value in range(9820,9852):
			for chase in 2:
				var a:=A.new()
				root.add_child(a)
				a.setup(0,0,{"seed":value,"practice_pattern":6,"density":spacing,"rhythm":0},Profile.new().data)
				if chase:a.spawn_cd=1.
				a.paint.enabled=false
				var pilot:=Pilot.new()
				var peak:=0
				a.begin_drag(Vector2(200,375))
				for tick in 720:
					if tick%Pilot.REACTION==0:pilot.wish=pilot._choose(a)
					pilot.velocity=pilot.velocity.move_toward(pilot.wish,Pilot.ACCELERATION*DT)
					a.drag_to(Vector2.ZERO,pilot.velocity*DT/a.sensitivity)
					a.step(DT)
					peak=maxi(peak,a.dots.size())
					if a.done:break
				totals[chase]+=int(not a.done)
				file.store_line("%d,%d,%d,%d,%.6f,%d,%d,%d,%d"%[spacing,value,chase,int(not a.done),
					a.elapsed,peak,a.emitter.issued,a.emitter.fired,a.emitter._gap_sign])
				a.free()
		print("Spacing %d, independent %d/32, with chasers %d/32"%[spacing,totals[0],totals[1]])
	file.close()


func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0])!=OK:
		push_error("Provide an output directory after --")
		quit(2)
		return
	var dest:=args[0]
	if "--survival" in args:
		survival(dest)
		quit()
		return
	if DisplayServer.get_name()!="headless":
		RenderingServer.set_default_clear_color(Color.WHITE)
		for radius in [90,110,150]:
			await photo(dest,1,2,radius,0.,"opposite-%d"%radius)
			await photo(dest,1,1,radius,6.,"wing-%d"%radius)
		for spacing in [0,2]:await photo(dest,spacing,2,110,0.,"density-%d"%spacing)
		quit()
		return
	var file:=FileAccess.open(dest.path_join("crossings.csv"),FileAccess.WRITE)
	var columns:=PackedStringArray(["spacing","rhythm","radius","lane","shift","control","deg","count",
		"passed","hit","authentic","front","player_r","clearance","frame","elapsed","input_hash"])
	file.store_csv_line(columns)
	var total:=0
	var issues:=0
	for spacing in 3:
		for mode in 6:
			for radius in [90.,110.,150.]:
				for lane in 4:
					for shift in ([0.] if lane==0 else [-6.,0.,6.,INF]):
						var a:=trial(root,spacing,mode)
						var hit:=not is_finite(shift)
						var row:=pass_front(a,spacing,mode,radius,lane,0. if hit else shift,hit)
						issues+=_record(file,columns,row)
						total+=1
						a.free()
	file.close()
	# Uniform directions independent of either build's bead positions.
	# Exclude both versions' primary openings plus a margin on each side.
	file=FileAccess.open(dest.path_join("directions.csv"),FileAccess.WRITE)
	file.store_csv_line(columns)
	for spacing in 3:
		for radius in [90.,110.,150.]:
			for degrees in range(60,301,3):
				var a:=trial(root,spacing,0)
				var row:=pass_front(a,spacing,0,radius,0,0.,false,false,PI*.5+.14+deg_to_rad(degrees))
				row.lane="sweep"
				issues+=_record(file,columns,row)
				total+=1
				a.free()
	file.close()
	print("Ring crossings: %d trials, %d invalid."%[total,issues])
	quit(int(issues>0 or total!=1431))

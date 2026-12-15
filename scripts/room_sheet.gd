extends SceneTree
## godot --resolution 320x500 --audio-driver Dummy -s scripts/room_sheet.gd -- OUT/levels.csv DEST [FIRST LAST]
## With --headless the same script verifies the traces and visibility only.
## The regular Arena draws the actual paper, using a single readback per room.
const A=preload("res://game/arena.gd")
const Pilot=preload("res://scripts/pilot.gd")
const Profile=preload("res://game/profile.gd")
const FIELD=Rect2(0,0,400,620)
var dest:String
var base:String
var gpu:bool
var spare:={}
var log_file:FileAccess
var issues:=0


func _initialize():
	run.call_deferred()


func read(file:String) -> Array:
	var result:=[]
	if not FileAccess.file_exists(file):return result
	var f:=FileAccess.open(file,FileAccess.READ)
	var header:=f.get_csv_line()
	header[0]=header[0].trim_prefix("\ufeff")
	while not f.eof_reached():
		var fields:=f.get_csv_line()
		if fields.size()!=header.size():continue
		var record:={}
		for i in fields.size():record[header[i]]=fields[i]
		result.append(record)
	return result


func camera() -> SubViewport:
	var v:=SubViewport.new()
	v.size=Vector2i(800,1240)
	v.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(v)
	v.canvas_transform=Transform2D(0.,Vector2(2,2),0.,Vector2.ZERO)
	return v


func active(a:A, index:int) -> int:
	var count:=0
	for dot in a.dots:
		if dot.get("event",-1)==index and dot.warm<=0 and dot.ttl>0 and FIELD.has_point(dot.p):count+=1
	return count


func attempt(level:int, name:String, origin:String, value:int=0) -> Dictionary:
	var trace:Dictionary={}
	if not name.is_empty():
		var loaded=JSON.parse_string(FileAccess.get_file_as_string(base.path_join(name)))
		if not loaded is Dictionary or int(loaded.level)!=level or loaded.outcome!="exit":return {}
		trace=loaded
		value=int(trace.seed)
		if level!=1 and (trace.waves.size()<2 or trace.waves[1].visible==0):return {}
	var v:=camera()
	var a:=A.new()
	v.add_child(a)
	var profile:=Profile.new()
	profile.volatile_mode=true
	a.setup(level,0,{"seed":value},profile.data)
	a.paint.enabled=gpu
	var pilot:=Pilot.new()
	var finger:=Pilot.HOME
	var max_safe:float=a.safe
	var frames:=4920 if trace.is_empty() else int(trace.frames)
	var cursor:=0
	var matches:=true
	var moment:Image
	var snapshot:={}
	var first:=-1.
	var events:Array=a.encounter.events
	var decisions:=[]
	var trajectory:=[]
	var index:=0 if level==1 else 1
	a.begin_drag(finger)
	for tick in frames:
		if tick%Pilot.REACTION==0:
			if trace.is_empty():
				pilot.wish=pilot._choose(a)
				decisions.append([pilot.wish.x,pilot.wish.y])
			else:
				var w:Array=trace.wish[tick/Pilot.REACTION]
				pilot.wish=Vector2(w[0],w[1])
		pilot.velocity=pilot.velocity.move_toward(pilot.wish,Pilot.ACCELERATION*Pilot.STEP)
		var delta:Vector2=pilot.velocity*Pilot.STEP/a.sensitivity
		if not FIELD.has_point(finger+delta):
			a.end_drag()
			finger=Pilot.HOME
			a.begin_drag(finger)
		finger+=delta
		a.drag_to(finger,delta)
		a.step(Pilot.STEP)
		max_safe=maxf(max_safe,a.safe)
		if tick%6==0 or a.done:
			if trace.is_empty():
				trajectory.append([tick,a.elapsed,a.player.x,a.player.y,a.dots.size(),a.picked_count,a.counters])
			elif cursor>=trace.trajectory.size():
				matches=false
			else:
				var t:Array=trace.trajectory[cursor]
				matches=t[0]==tick and absf(t[1]-a.elapsed)<.00001 and a.player.distance_to(Vector2(t[2],t[3]))<.001
				matches=matches and t[4]==a.dots.size() and t[5]==a.picked_count and t[6]==a.counters
			cursor+=1
		if not matches:break
		if snapshot.is_empty() and events.size()>index:
			var visible:=active(a,index)
			var event:Dictionary=events[index]
			var burst:=level==1 and a.picked_count>0 and not a.blasts.is_empty()
			if first<0 and (burst if level==1 else visible>0):first=a.elapsed
			# Give staggered members a moment to enter; the image must still
			# contain actual live members (or the visible ink impact in 001).
			if first>=0 and a.elapsed-first>=(.10 if level==1 else .18) and (burst if level==1 else visible>0):
				snapshot={"level":level,"seed":value,"origin":origin,"trace":name,"frame":tick,
					"time":a.elapsed,"event":index+1,"motif":event.motif,"first_visible":event.get("first_visible",-1),
					"active":visible,"spawned":event.spawned,"impact":int(burst),"safe":maxf(0.,a.safe)}
				if gpu:
					a.queue_redraw()
					v.render_target_update_mode=SubViewport.UPDATE_ONCE
					await RenderingServer.frame_post_draw
					moment=v.get_texture().get_image()
		if a.done:
			frames=tick+1
			break
	a.end_drag()
	var won:bool=a.done and a.exit_at>=0 and max_safe<3.
	if not trace.is_empty():
		matches=matches and frames==int(trace.frames) and cursor==trace.trajectory.size()
	if won and matches and not snapshot.is_empty():
		if trace.is_empty():
			name="independent-%03d-%d.json"%[level,value]
			snapshot.trace=name
			var out:=FileAccess.open(dest.path_join(name),FileAccess.WRITE)
			out.store_string(JSON.stringify({"version":a.rules_version,"reaction":Pilot.REACTION,
				"level":level,"seed":value,"wish":decisions,"frames":frames,"trajectory":trajectory,
				"outcome":"exit","waves":events},"",false,true))
			out.close()
		snapshot.max_safe=max_safe
		snapshot.exit=a.exit_at
		snapshot.hits=a.hits
		snapshot.file=""
		if gpu:
			snapshot.file="%03d.png"%level
			if moment==null or moment.is_empty() or moment.save_png(dest.path_join(snapshot.file))!=OK:
				push_error("Screenshot failed %03d"%level)
				snapshot.clear()
	else:snapshot.clear()
	v.free()
	return snapshot


func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2:
		push_error("Expected levels.csv and image output directory")
		quit(2)
		return
	base=args[0].get_base_dir()
	dest=args[1]
	var lower:=int(args[2]) if args.size()>2 else 1
	var upper:=int(args[3]) if args.size()>3 else 255
	gpu=DisplayServer.get_name()!="headless"
	if gpu:RenderingServer.set_default_clear_color(Color.WHITE)
	if DirAccess.make_dir_recursive_absolute(dest)!=OK:
		quit(2)
		return
	var levels:=read(args[0])
	for file in ["screen.csv","extras.csv"]:
		for row in read(base.path_join(file)):
			if row.status!="exit":continue
			var id:=int(row.level)
			if not spare.has(id):spare[id]=[]
			spare[id].append(row.trace)
	log_file=FileAccess.open(dest.path_join("rooms-%03d-%03d.csv"%[lower,upper]),FileAccess.WRITE)
	var columns:=PackedStringArray(["level","seed","origin","trace","frame","time","event","motif","first_visible",
		"active","spawned","impact","safe","max_safe","exit","hits","file"])
	log_file.store_csv_line(columns)
	var count:=0
	var alternate:=0
	var generated:=0
	print("Room sheet ",RenderingServer.get_video_adapter_name() if gpu else "headless")
	for row in levels:
		var level:=int(row.level)
		if level<lower or level>upper or level%5==0:continue
		var info:Dictionary={}
		if not row.pass_trace.is_empty():info=await attempt(level,row.pass_trace,"pass_trace")
		if info.is_empty():
			for path in spare.get(level,[]):
				if path==row.pass_trace:continue
				info=await attempt(level,path,"alternate")
				if not info.is_empty():
					alternate+=1
					break
		if info.is_empty():
			for value in range(9101,9133):
				info=await attempt(level,"","independent",value)
				if not info.is_empty():
					generated+=1
					break
		if info.is_empty():
			issues+=1
			push_error("No verified flight with a visible wave %03d"%level)
			continue
		var cells:=PackedStringArray()
		for col in columns: cells.append(str(info[col]))
		log_file.store_csv_line(cells)
		log_file.flush()
		count+=1
		if count%12==0:print("Verified ",count," rooms through ",level)
	log_file.close()
	var expected:=0
	for i in range(lower,upper+1):expected+=int(i%5!=0)
	print("%d/%d room snapshots, %d alternate and %d independent, %d errors"%[count,expected,alternate,generated,issues])
	quit(int(count!=expected or issues>0))

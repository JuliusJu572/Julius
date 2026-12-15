extends SceneTree
## A staged flight reel, not a score run. Fixed input samples and incoming
## formations, live arena collisions, pickup sounds and game music.
## godot --headless --fixed-fps 30 --script scripts/field_replay.gd
## godot --always-on-top --fixed-fps 30 --write-movie /tmp/Field.avi --script scripts/field_replay.gd
const DEST := "res://builds/Field"
const DT := 1.0/60
const P := Vector2(200,330)
# Item, file stem, duration in frames, key frame.
const CUTS := [
	[24,"station",149,76], [31,"fire",49,22], [33,"guard",117,54],
	[0,"burst",104,31], [14,"dart",84,44], [36,"return",56,38],
	[38,"zip",55,29], [42,"bubbles",56,22], [43,"camera",44,18],
	[44,"helix",52,42], [47,"comets",64,41]]
var game
var take := 0
var frame := 0
var total := 0
var rendered := false
var failed := false
var planned := Vector2.ZERO
var finger := Vector2.ZERO
var first := -1
var shell_kills := -1
var saved := 0
var id := 0
var late
var reversed := false
var turned := false


func _initialize() -> void:
	seed(40307)
	rendered = DisplayServer.get_name()!="headless"
	game = preload("res://main.tscn").instantiate()
	game.profile.volatile_mode = true
	root.add_child.call_deferred(game)
	if rendered:
		check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))==OK,"output folder")


func check(ok: bool, why: String) -> void:
	if not ok and not failed:
		push_error("%s f%d: %s"%[CUTS[take][1],frame,why])
		failed = true


func point(a, p: Vector2, v := Vector2.ZERO, kind := 0) -> void:
	a.add_dot(p,v,kind,5.9)


func _populate(a) -> void:
	# Sparse drifting paper margins leave room for the approach and exit.
	for j in 29:
		var x := 17.0+fmod(83.0*j+take*37,361)
		var y := 24.0+fmod(j*99.0+take*19,557)
		if y<200 or y>480 or x<66 or x>334:
			point(a,Vector2(x,y),Vector2(3,8).rotated(j))
	match id:
		24:
			for j in 73:
				var v := Vector2.from_angle(j*2.40)
				var q := P+v*Vector2(182,273)*sqrt(.15+.85*j/73.0)
				if absf(q.x-200)>39 or q.y<300: point(a,q,-v*11)
		31:
			for side in 3:
				var v := Vector2.from_angle(-PI/2+side*TAU/3)
				for j in 16:
					var q := P+v*(76+8*j)+v.orthogonal()*sin(j*2.15)*37
					if q.distance_to(planned)>35:point(a,q,-v*13)
		33:
			point(a,P+Vector2(-111,0),Vector2(90,0))
			for j in 32:
				var v := Vector2.from_angle(-PI/2+(j%8-3.5)*.24)
				point(a,P+v*(131+(j/8)*37),-v*54)
		0,43:
			for j in 32:
				var q := P+Vector2.from_angle(j*2.4)*Vector2(86,63)*sqrt(.17+.83*j/32)
				if q.y<330 or absf(q.x-200)>31:point(a,q,Vector2(0,6))
			point(a,P+Vector2(-161,0),Vector2(70,0))
			late = a.dots.back()
		14:
			for j in 49:
				var v := Vector2.from_angle(2.4*j)
				var q := P+v*(75+fmod(7*j,95))
				if q.y<320 or absf(q.x-200)>45:point(a,q,-v*49,1)
		36,44:
			for j in 23:
				var x := -24.0*sin(j*.16) if id==36 else 34.0*sin((54+10*j)*.036)*(-1 if j%2 else 1)
				point(a,P+Vector2(x,-54-10*j),Vector2.DOWN*3)
			if id==36:
				for j in 8:point(a,Vector2(221+j*10,196+j*18))
		38:
			for j in 36:
				if j in range(18,27):continue
				point(a,Vector2(200+24*sin(j*1.5),18+j*16),Vector2(0,3))
		42:
			for j in 34:
				point(a,Vector2(110+(j*41)%180,82+(j*29)%161),Vector2.DOWN*8)
		47:
			for j in 21:
				var q: Vector2 = [Vector2(112,301),Vector2(260,223),Vector2(111,153)][j/7]
				point(a,q+Vector2.from_angle(j*2.4)*(14+j%7*3),Vector2.DOWN*9)


func _path(t: float) -> Vector2:
	var from := Vector2(127,437) if id==31 else Vector2(200,438)
	var q := from.lerp(P,smoothstep(.04,.58,t))
	var u := maxf(0,t-.6)
	match id:
		33: q+=Vector2(111,74)*smoothstep(.76,1.44,u)+Vector2(-33,34)*smoothstep(1.4,2.9,u)
		0: q+=Vector2(94,61)*smoothstep(.0,.88,u)
		14: q+=Vector2(123*sin(3.45*u),-135*sin(2.5*u))
		36: q+=Vector2(109,22)*smoothstep(.1,.77,u)
		38: q.y-=155*smoothstep(.54,1.28,u)
		42: q+=Vector2(42*sin(u*3),-51*u)
		43: q+=Vector2(67,-34)*smoothstep(.16,.78,u)
		44: q+=Vector2(-38,28)*smoothstep(.13,.98,u)
		47: q+=Vector2(63,37)*smoothstep(.04,1.32,u)
	return q


func _start() -> void:
	id = CUTS[take][0]
	first = -1
	game.play(0,{"seed":807+take})
	game.practice = true
	game.change("play")
	var a = game.arena
	a.practice_item = id
	a.items.clear()
	a.dots.clear()
	a.spawn_cd = 30
	a.wave_cd = 30
	a.item_cd = 30
	a.safe = 0.0
	planned = _path(0)
	a.player = planned
	a.target = planned
	_populate(a)
	a._spawn_item(id,P)
	a.announce("试飞   ·   "+a.ITEMS[id][0]+("     滑动瞄准" if id==24 else ""),10)
	finger = Vector2(200,480)
	a.begin_drag(finger)


func _fly(a, t: float) -> void:
	var next := _path(t)
	var delta: Vector2 = (next-planned)/a.sensitivity
	if a.buffs.has(24):
		var bearing := -2.44 + 1.97*smoothstep(1.31,2.66,t) + 2.40*smoothstep(2.78,4.69,t)
		next = P+Vector2.from_angle(bearing)*14
		delta = next-P-a.tricks.aim_stick
		if a.tricks.bearing>.8:turned=true
	planned = next
	finger += delta
	a.drag_to(finger,delta)
	a.step(DT)
	if a.picked_id==id and first<0:
		first=frame
		if id==31:
			check(a.paper.waves.size()==3 and absf(a.angle+PI/2)>.32,"diagonal pickup")
			for i in a.paper.waves.size():
				check(a.paper.waves[i].v.distance_to(Vector2.from_angle(-PI/2+i*TAU/3))<.001,"fixed direction")
	if id==33 and not a.pools.is_empty() and shell_kills<0: shell_kills=a.kills
	if id==14 and not reversed and a.buffs.has(14):
		var away := 0
		for d in a.dots:
			if d.kind==1 and d.v.dot(d.p-a.player)>0: away+=1
		reversed = away>20
	check(not a.done and a.hits==0,"unexpected contact %s"%a.player)


func _capture(stem: String) -> void:
	if not rendered:return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(DEST+"/"+stem+".png")==OK,"save "+stem)
	saved+=1


func _finish(a) -> void:
	print("%s: pickup=%d kills=%d hits=%d"%[CUTS[take][1],first,a.kills,a.hits])
	check(first>=0 and a.kills>0,"expected pickup and live clear")
	match id:
		24:check(turned and a.tricks.rounds_fired>48 and a.player==P,"manual aim")
		33:
			print("Cloud: first %d, then %d more"%[shell_kills,a.kills-shell_kills])
			check(shell_kills>=0 and a.kills-shell_kills>7 and a.player.distance_to(P)>90 and a.pools.is_empty(),"persistent shell")
		0: check(a.dots.has(late) and late.p.distance_to(P)<a.BLAST_R,"burst should only clear once")
		14:check(reversed,"pursuit did not reverse")
		47:check(a.extra.comets==0,"three landings")


func _process(_dt: float) -> bool:
	if not is_instance_valid(game):return true
	if not game.is_node_ready():return false
	if not total:
		game.preview = true
		game.data.vibrate = false
		game.audio.configure(rendered,rendered)
	if frame==0:_start()
	var a=game.arena
	for sub in 2:
		_fly(a,(frame*2+sub+1)*DT)
		if failed:break
	if frame==CUTS[take][3]:_capture(CUTS[take][1])
	if id==33 and frame==24:_capture("guard-ready")
	if id==33 and frame==87:_capture("guard-late")
	if id==24 and frame==119:_capture("station-turn")
	if id==0 and frame==64:_capture("burst-late")
	frame+=1
	total+=1
	if frame==CUTS[take][2]:_finish(a)
	if not failed and frame<CUTS[take][2]:return false
	if not failed and take+1<CUTS.size():
		take+=1
		frame=0
		return false
	if rendered:check(saved==CUTS.size()+4,"missing stills")
	print("Field reel: %d frames, %.2f seconds, %d stills, success %s."%[total,total/30.0,saved,not failed])
	game.audio.configure(false,false)
	game.queue_free()
	if failed:quit(1)
	return false

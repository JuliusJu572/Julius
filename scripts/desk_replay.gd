extends SceneTree
## Seven choreographed practice flights. Run at 30 fps, two real physics steps
## per output frame. No added shields, forced kills, simulated sounds or UI overlays.
## godot --headless --fixed-fps 30 --script scripts/desk_replay.gd
## godot --always-on-top --fixed-fps 30 --write-movie /tmp/Desk.avi --script scripts/desk_replay.gd
const DEST := "res://builds/Desk"
const STEP := 1.0/60
const P := Vector2(200,350)
const SECOND := Vector2(200,150)
# Tool, still name, cut length, key frame, detail frame.
const CUTS := [
	[13,"web",148,31,57], [48,"train",255,94,194], [49,"snowball",96,43,56],
	[50,"sandwich",90,28,74], [51,"butterfly",104,47,59],
	[52,"lights",140,33,57], [53,"crown",132,44,91]]
var game
var rendered := false
var take := 0
var frame := 0
var total := 0
var id := 0
var pickups := 0
var saved := 0
var failed := false
var finger := Vector2.ZERO
var planned := Vector2.ZERO
var late: Dictionary
var saw_delay := false
var saw_net := false
var changed := 0
var was_red := false
var max_snow := 0.0


func _initialize() -> void:
	seed(131405)
	rendered = DisplayServer.get_name()!="headless"
	game = preload("res://main.tscn").instantiate()
	game.profile.volatile_mode = true
	root.add_child.call_deferred(game)
	if rendered: check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))==OK,"stills directory")


func check(ok: bool, reason: String) -> void:
	if ok or failed:return
	failed = true
	push_error("Desk %s, frame %d: %s"%[CUTS[take][1],frame,reason])


func dot(a, p: Vector2, v := Vector2.ZERO, kind := 0) -> void:
	a.add_dot(p,v,kind,5.85)


func populate(a) -> void:
	# Drift at the page edges gives a visible reference for a halted pursuit.
	for i in 28:
		var x := 19+fmod(i*87+take*29,357)
		var y := 18+fmod(i*113+take*37,573)
		if y<86 or y>(553 if id==48 else 487) or x<54 or x>365: dot(a,Vector2(x,y),Vector2.DOWN.rotated(i*2.4)*9)
	match id:
		13:
			for i in 52:
				var p := Vector2(13+fmod(77*i,371),16+fmod(43*i,194))
				dot(a,p,Vector2(16*sin(i),32+8*cos(i)))
			for side in [-1,1]:
				for j in 13: dot(a,Vector2(200+side*(112+(j*7)%49),572-20*j),Vector2(0,-49))
		48:
			# Leave a flyable centre lane. The offset row is within reach of
			# the train, beyond the glider's own collision circle.
			for i in range(3,36):
				var theta:=TAU*i/38.
				var q:=Vector2(200+124*sin(theta),244+120*cos(theta))
				dot(a,q)
			for i in range(3,17):
				var theta:=PI*i/17.
				dot(a,Vector2(200+134*sin(theta),423-87*cos(theta)))
			for i in 7:dot(a,Vector2(35+14*i,546-4*i))
		49:
			dot(a,P+Vector2.UP*39)
			for i in 19:
				var span := minf(31,7+2*i)
				dot(a,P+Vector2(sin(i*2.45)*span,-58-i*15))
				if i%3==2:dot(a,P+Vector2(span,-52-i*15))
		50:
			for center in [P,SECOND]:
				for side in [-1,1]:
					for j in 12:dot(a,center+Vector2(side*(24+21*(j%2)),j*15-82))
			a._spawn_item(50,SECOND)
		51:
			for side in [-1,1]:
				for j in range(1,25):
					var t := j/25.0
					var w := (92 if t<.5 else 68)*absf(sin(TAU*t))
					var y := (-90 if t<.5 else 66)*pow(sin(TAU*t),2)+25*sin(2*TAU*t)
					if w>24:dot(a,P+Vector2(w*side,y))
		52:
			for i in 58:
				var n := Vector2.from_angle(i*2.4)
				var p := P+n*Vector2(175,240)*(.76+.04*(i%6))
				dot(a,p,-n*(30+i%9),1)
		53:
			# Leave a grazing lane beside each small group. The crown is
			# triggered by the same near-miss detector as an ordinary game.
			for cluster in [[Vector2(255,337),Vector2.UP],[Vector2(328,263),Vector2.RIGHT],
					[Vector2(223,217),Vector2.DOWN],[Vector2(113,156),Vector2.LEFT]]:
				var pos: Vector2 = cluster[0]
				var n: Vector2 = cluster[1]
				dot(a,pos)
				for j in 5:
					var v := n.rotated((j-2)*.57)
					dot(a,pos+v*(18+4*(j%2)))


func _path(t: float) -> Vector2:
	var q := Vector2(200,455).lerp(P,smoothstep(.07,.68,t))
	var u := maxf(0,t-.68)
	match id:
		13:q+=Vector2(57*sin(2.0*u),-44*sin(1.71*u))
		48:
			if u<=0:return q
			var theta:=u*1.70
			if theta<=TAU:q=Vector2(200+110*sin(theta),244+106*cos(theta))
			else:
				var w:=minf(theta-TAU,3.8)
				q=Vector2(200+120*sin(w),423-73*cos(w))
				q+=Vector2(120,-101)*smoothstep(5.48,6.54,u)
		49:q+=Vector2(19*sin(3*u),-187*smoothstep(.28,2.12,u))
		50:q=q.lerp(SECOND,smoothstep(.99,1.57,u))
		51:q.y+=92*smoothstep(.18,1.51,u)
		52:q+=Vector2(30*sin(u*2.34),36*sin(u*2))
		53:
			q.x+=115*smoothstep(.18,1.02,u)-189*smoothstep(1.84,2.83,u)
			q.y-=146*smoothstep(1.03,1.84,u)+118*smoothstep(2.85,3.65,u)
	return q


func start_take() -> void:
	id = CUTS[take][0]
	pickups = 0
	# Register as a trial before connecting signals, with no automatic
	# opening pickup. The course spawns the real icon below.
	game.play(0,{"seed":3000+id,"practice_item":-1})
	game.change("play")
	var a=game.arena
	a.practice_item=id
	a.found.connect(func(tool: int):
		if tool==id: pickups+=1)
	a.items.clear()
	a.dots.clear()
	a.spawn_cd = 60
	a.wave_cd = 60
	a.item_cd = 60
	a.safe = 0.0
	planned = _path(0)
	a.player = planned
	a.target = planned
	populate(a)
	a._spawn_item(id,P)
	var item: Array = a.ITEMS[id]
	a.announce("试飞  ·  "+item[0]+"    "+item[1],10)
	finger = Vector2(200,467)
	a.begin_drag(finger)


func fly(a, t: float) -> void:
	var next := _path(t)
	var delta: Vector2 = (next-planned)/a.sensitivity
	finger += delta
	planned = next
	a.drag_to(finger,delta)
	a.step(STEP)
	check(not a.done and a.hits==0,"unexpected hit at "+str(a.player))
	match id:
		13:
			if not late.is_empty():
				if late.age>.1 and late.age<.46 and not late.get("webbed",false): saw_delay=true
				if late.age>.56 and late.get("webbed",false):saw_net=true
		49:max_snow=maxf(max_snow,a.extra.snow)
		52:
			if was_red!=a.extra.stopped:
				changed+=1
				was_red=a.extra.stopped


func capture(stem: String) -> void:
	if not rendered:return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(DEST+"/"+stem+".png")==OK,"save "+stem)
	saved+=1


func finish(a) -> void:
	print("%s: pickups=%d kills=%d hits=%d grazes=%d"%[CUTS[take][1],pickups,a.kills,a.hits,a.grazes])
	check(pickups==(2 if id==50 else 1),"real pickup")
	match id:
		13:check(saw_delay and saw_net and not a.buffs.has(13),"delayed catch and release")
		48:check(a.kills>=45 and a.extra.train<0,"guided train and autonomous exit")
		49:check(max_snow==37 and a.kills>15,"rolling growth")
		50:check(a.kills>=32,"two presses")
		51:check(a.kills>=22 and a.extra.flight<0,"wing pattern")
		52:check(changed>=5,"red and green transitions")
		53:check(a.grazes>=3 and a.kills>=10 and a.coins>=a.grazes+1,"crown rewards")


func _process(_dt: float) -> bool:
	if not is_instance_valid(game):return true
	if not game.is_node_ready():return false
	if not total:
		game.preview=true
		game.data.vibrate=false
		game.audio.configure(rendered,rendered)
	if frame==0:start_take()
	var a=game.arena
	if id==13 and frame==47:
		for i in 9: dot(a,Vector2(71+i*30,52),Vector2.DOWN*111)
		late=a.dots.back()
	for sub in 2: fly(a,(frame*2+sub+1)*STEP)
	var stem: String = CUTS[take][1]
	if frame==CUTS[take][3]:capture(stem)
	if frame==CUTS[take][4]:capture(stem+"-detail")
	if id==13 and frame==71:capture("web-slow")
	if id==13 and frame==142:capture("web-release")
	frame+=1
	total+=1
	if frame==CUTS[take][2]:finish(a)
	if not failed and frame<CUTS[take][2]:return false
	if not failed and take+1<CUTS.size():
		take+=1
		frame=0
		return false
	if rendered:check(saved==CUTS.size()*2+2,"missing stills")
	print("Desk reel: %d frames, %.2f seconds, %d stills, success %s."%[total,total/30.0,saved,not failed])
	game.audio.configure(false,false)
	game.queue_free()
	if failed:quit(1)
	return false

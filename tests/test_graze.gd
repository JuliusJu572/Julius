extends SceneTree
const Arena=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const DT=1.0/60
var errors=0
var sounds=[]

func _initialize():run.call_deferred()

func check(ok:bool,why:String):
	if not ok:
		push_error(why)
		errors+=1

func fixture():
	var a=Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":294},Profile.new().data)
	a.dots.clear()
	a.items.clear()
	a.spawn_cd=8
	a.item_cd=8
	a.safe=0
	a.paint.enabled=false
	a.sound.connect(func(k):sounds.append(k))
	sounds.clear()
	return a

func pass_by(a,dy:float):
	a.add_dot(a.player+Vector2(51,dy),Vector2.ZERO,0,5.8)
	a.begin_drag(a.player)
	a.drag_to(a.player+Vector2(88,0),Vector2(88,0))
	a.end_drag()
	for i in 3:a.step(DT)

func run():
	var a=fixture()
	a.angle=deg_to_rad(-178)
	a.display_angle=deg_to_rad(178)
	a.flight.turn_to=a.display_angle
	a._settle_heading(.04)
	check(absf(rad_to_deg(angle_difference(deg_to_rad(178),a.display_angle)))<2,"take the short arc across north")
	var trial=[]
	for fps in [30,60,120]:
		a.display_angle=0
		a.flight=preload("res://game/flight.gd").new()
		a.flight.turn_to=0
		a.angle=PI/2
		for i in int(fps*.1):a._settle_heading(1./fps)
		trial.append(a.display_angle)
	check(is_equal_approx(trial[0],trial[1]) and is_equal_approx(trial[0],trial[2]),"time based damping")
	a.view_motion=false
	a._settle_heading(DT)
	check(a.display_angle==a.angle,"reduce motion snaps to aim")
	a.view_motion=true
	a.paint.enabled=true
	for i in 120:
		a.add_dot(Vector2(34,35),Vector2.ZERO,0,5.8)
		a.destroy(0)
	check(a.wet.size()==a.WET_LIMIT,"temporary pigment is bounded")
	for i in 110:a.step(DT)
	check(a.wet.is_empty() and a.paint.image_copy().get_pixel(68,70).a>0,"dry pigment persists")
	a.free()
	a=fixture()
	pass_by(a,14.0)
	check(not a.done and a.grazes==1 and sounds==["graze"],"fast near miss must signal once")
	pass_by(a,14.0)
	check(a.grazes==1,"no extra sound during cooldown")
	a.free()
	a=fixture()
	a.view_motion=false
	a.add_dot(a.player+Vector2(-23,14),Vector2(60,0),0,5.8)
	for i in 23:a.step(DT)
	check(a.grazes==0,"entering the margin is not enough")
	for i in 17:a.step(DT)
	check(a.grazes==1 and a.graze_age<.36 and sounds==["graze"],"moving dot clears plane")
	for i in 30:a.step(DT)
	check(a.grazes==1 and a.graze_age>.36,"reaction expires")
	a.free()
	a=fixture()
	pass_by(a,8)
	check(not a.done and a.grazes==1,"wing overlap is a graze")
	a.free()
	a=fixture()
	pass_by(a,4)
	check(a.done and a.grazes==0 and not sounds.has("graze"),"no cue on a direct hit")
	a.free()
	a=fixture()
	pass_by(a,19)
	check(a.grazes==0,"distant miss")
	a.safe=1
	pass_by(a,14)
	check(a.grazes==0,"protected crossing")
	a.free()
	var shape=PackedVector2Array([Vector2(10,10),Vector2(12,10),Vector2(25,10),Vector2(31,10),Vector2(31,40),Vector2(10,40)])
	var tris=Arena._loop_fill(shape)
	var total=0.0
	for t in tris:
		var area=absf((t[1]-t[0]).cross(t[2]-t[0]))*.5
		check(area>.1,"never submit a zero-area face")
		total+=area
	check(is_equal_approx(total,630.0),"collinear samples preserve filled area")
	print("Graze: flicks, moving dots, cooldown, safety and collinear closure. %d errors."%errors)
	quit(int(errors>0))

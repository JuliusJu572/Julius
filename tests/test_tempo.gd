extends SceneTree

const Arena=preload("res://game/arena.gd")
const Tempo=preload("res://game/tempo.gd")
const Profile=preload("res://game/profile.gd")
const Medals=preload("res://game/medals.gd")
const Step=1./60.
var errors=0
var checks=0
var cues=[]

func _initialize():run.call_deferred()

func check(ok:bool,reason:String):
	checks+=1
	if ok:return
	errors+=1
	if errors<10:push_error(reason)

func fresh(level:=0):
	var a=Arena.new()
	root.add_child(a)
	a.setup(level,0,{"seed":172},Profile.new().data)
	a.sound.connect(func(k):cues.append(k))
	a.safe=0
	a.items.clear()
	a.dots.clear()
	a.spawn_cd=200
	a.item_cd=200
	a.paint.enabled=false
	cues.clear()
	return a

func run():
	var a=fresh()
	a._spawn()
	var d=a.dots[0]
	var p=d.p
	check(is_equal_approx(d.core,8.8*Tempo.UNIT) and is_equal_approx(a.hit_radius,8.2*Tempo.UNIT),"two small contact radii")
	for i in 59:a.step(Step)
	check(d.p==p and d.warm>0,"no early travel")
	a.player=p
	a.target=p
	for i in 15:a.step(Step)
	check(d.warm>0 and not a.done and a.grazes==0,"no harm at materialisation under a finger")
	a.begin_drag(Vector2.ZERO)
	a.drag_to(Vector2.ZERO,p.direction_to(a.get_viewport_rect().get_center()+Vector2(200,310))*28)
	a.end_drag()
	for i in 4:a.step(Step)
	check(d.warm==0 and d.p!=p and not a.done,"clearance arms the dot")
	a.free()
	a=fresh()
	for sample in [[2,10],[5,11],[25,10],[45,9],[70,8],[100,7],[130,6],[170,5],[210,4],[265,3],[325,2],[900,2]]:
		check(is_equal_approx(60*Tempo.interval(0,sample[0]),float(sample[1])),"cadence at %d"%sample[0])
	for i in 3:a._spawn_item(2,Vector2(22,20+i*50))
	a._drop()
	check(a.items.size()==3,"three-item limit")
	for i in 720:a.step(Step)
	check(a.items.size()==3,"uncollected powers remain for three attempts")
	for i in 121:a.step(Step)
	check(a.items.is_empty(),"a neglected tile frees its slot after fourteen seconds")
	a.free()
	a=fresh()
	a.pickup(19,a.player)
	a.pickup(13,a.player)
	check(a.buffs[19]==8 and a.buffs[13]==4,"independent effects")
	for i in 151:a.step(Step)
	check(cues.count("expire")==1 and a.buffs.has(13),"warning at 1.5 seconds")
	for i in 91:a.step(Step)
	check(cues.count("expire")==1 and a.buffs.has(19) and not a.buffs.has(13),"no repeated cue or lost effect")
	a.free()
	for motion in [true,false]:
		a=fresh()
		a.view_motion=motion
		for i in 5:a.add_dot(a.player+Vector2.RIGHT*(i+10),Vector2.ZERO,0,5.8)
		a.burst(a.player,84,a.RED)
		a.begin_drag(Vector2.ZERO)
		a.drag_to(Vector2.ZERO,Vector2(30,0))
		a.end_drag()
		for i in 6:a.step(Step)
		check(is_equal_approx(a.elapsed,.075),"bounded impact pause")
		check(a.player.is_equal_approx(Vector2(242,388)) and a.position==Vector2.ZERO,"retain movement and recenter")
		a.add_dot(a.player+Vector2.UP*25,Vector2.ZERO,0,5.8)
		for i in 10:a.step(Step)
		check(a.kills==5 and a.dots.size()==1,"pulsing art cannot cause a second hit")
		for i in 140:a.step(Step)
		check(a.kills==5 and a.dots.size()==1,"new arrivals survive all later pulses")
		a.free()
	for room in range(1,256):
		var stage=Arena.Stages.info(room)
		check(stage.time==(mini(60,20+room/2) if stage.boss else stage.plan.duration),"room clock")
		check(Medals.target(room)==(2 if stage.boss else stage.plan.slots.size()-1),"reachable collection")
		if room%5==0:check(Tempo.BOSS_PERIOD[room/5-1]>=1.5,"encounter supply")
	a=fresh(5)
	a.safe=99
	a.boss.hit(a.boss.hp)
	a.step(Step)
	check(not a.exit_open and not a.boss,"early boss defeat")
	a.elapsed=a.stage.time-Step
	a.step(Step)
	check(a.exit_open,"time and clear")
	a.free()
	a=fresh(5)
	a.safe=99
	a.elapsed=a.stage.time
	a.step(Step)
	check(not a.exit_open,"living boss blocks the gate")
	a.boss.hit(a.boss.hp)
	a.step(Step)
	check(a.exit_open,"late boss defeat")
	a.free()
	print("Tempo: %d checks, %d errors."%[checks,errors])
	quit(1 if errors else 0)

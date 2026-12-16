extends "res://tests/test_control_fields.gd"
## Godot 4.8. Real input, damage and travel, isolated from random waves.
const Jet=preload("res://game/jet.gd")
const Start:=Vector2(92,310)
const Finish:=Start+Vector2.RIGHT*Jet.RANGE

func corridor(hz:int,motion:bool):
	var a=fresh(Start)
	a.view_motion=motion
	a.angle=0.
	var label="seed=177, %d Hz, motion=%s "%[hz,motion]
	var dt:=1./hz
	var margin:float=Jet.WIDTH+5.*a.DOT_SCALE*.4
	var fringe:float=Jet.RADIUS+5.*a.DOT_SCALE*.4
	var inside=dot(a,Start+Vector2(44.,margin-.04),Vector2.ZERO,0)
	var spared=dot(a,Start+Vector2(44.,margin+.04),Vector2.ZERO,0)
	var warm=dot(a,Start+Vector2(68.,0),Vector2.ZERO,0,2.)
	var forward=dot(a,Finish+Vector2(0,fringe-.04),Vector2.ZERO,0)
	var outside=dot(a,Finish+Vector2(0,fringe+.04),Vector2.ZERO,0)
	dot(a,Start+Vector2(85,0),Vector2.ZERO,0)
	a._spawn_item(60,Start)
	a._spawn_item(a.COIN_ID,Start+Vector2(85,0))
	a.step(dt)
	check(a.jet.charging and a.picked_count==1 and a.coins==1,label+"registered on contact")
	check(a.jet.aim(a)==Finish,label+"predicted endpoint")
	advance(a,roundi(Jet.WIND*hz)-1,dt)
	check(a.player==Start and a.jet.charging and a.safe<=0. and not a.kills,label+"not invulnerable while winding up")
	a.step(dt)
	check(a.jet.rushing and a.player==Start and a.jet.bursts==0,label+"release")
	advance(a,roundi(hz*.1),dt)
	check(a.jet.rushing and not a.dots.has(inside) and a.dots.has(spared) and a.dots.has(forward),label+"only crossed lane is hot")
	check(a.kills==2 and a.hits==0 and a.coins==5,label+"swept item and ink")
	advance(a,roundi(hz*.1),dt)
	check(not a.jet.busy() and a.jet.bursts==1 and a.player.is_equal_approx(Finish),label+"precise stop %s"%a.player)
	check(a.dots.has(outside) and not a.dots.has(forward) and a.dots.has(warm) and a.kills==3,label+"one endpoint disc")
	var late=dot(a,Finish+Vector2(0,32),Vector2.ZERO,0)
	advance(a,ceili(.22*hz),dt)
	check(a.dots.has(late) and a.safe<=0 and a.jet.bursts==1 and a.hits==0,label+"late arrivals survive")
	dot(a,a.player,Vector2.ZERO,0)
	a.step(dt)
	check(a.done,label+"post-impact danger")
	a.free()

func steering():
	var a=fresh(Start)
	a.pickup(60,Start)
	fly(a,Vector2(28,0))
	check(a.player.is_equal_approx(Start+Vector2(28,0)),"windup keeps 1:1 stroke after sensitivity")
	advance(a,30)
	fly(a,Vector2(0,24))
	var lock=a.jet.aim(a)
	check(lock.is_equal_approx(Start+Vector2(28.,220.)),"late turn changes preview")
	advance(a,6)
	a.begin_drag(Vector2(50,50))
	a.drag_to(Vector2(145,170),Vector2(95,120))
	advance(a,13)
	check(a.player.is_equal_approx(lock) and a.flight.path.is_empty(),"no queued dash input")
	a.drag_to(Vector2(155,170),Vector2(10,0))
	advance(a,3)
	check(a.player.is_equal_approx(lock+Vector2.RIGHT*a.sensitivity*10.),"held finger resumes on first delta")
	a.free()
	a=fresh(C)
	a.pickup(60,C)
	advance(a,23)
	dot(a,a.player,Vector2.ZERO,0)
	a.step(DT)
	check(a.done and a.jet.bursts==0,"windup can be interrupted by real collision")
	a.free()

func edges():
	for heading in [0.,PI/2.,PI,PI*1.5,.78,2.45,3.87,5.6]:
		var p:=C+Vector2.from_angle(heading)*175.
		var a=fresh(p)
		a.angle=heading
		a.pickup(60,a.player)
		var expected=a.jet.aim(a)
		advance(a,64)
		check(a.jet.bursts==1 and a.player.is_equal_approx(expected) and a.player==a.player.clamp(Jet.LO,Jet.HI),"paper boundary %s"%heading)
		a.free()
	var at=fresh(Vector2(391.,310))
	at.angle=0.
	at.pickup(60,at.player)
	advance(at,46)
	check(at.jet.bursts==1 and not at.jet.busy() and at.player==Vector2(391,310),"against edge")
	at.free()

func interactions():
	for k in [16,44]:
		var a=fresh(Start)
		a.angle=0.
		a.pickup(60,Start)
		advance(a,k)
		var far=Vector2(116,497)
		var dot_far=dot(a,far+Vector2(50,0),Vector2.ZERO,0)
		a._relocate(far)
		advance(a,40)
		check(a.player==far and a.jet.bursts==0 and a.dots.has(dot_far),"interrupt without cross-paper blast %d"%k)
		a.free()
	var a=fresh(Start)
	a.angle=0.
	a.pickup(60,Start)
	a.pickup(33,Start)
	advance(a,42)
	dot(a,a.player+Vector2(60,0),Vector2.ZERO,0)
	advance(a,14)
	check(a.buffs.has(33) and a.hits==0,"dash does not consume preexisting shell")
	a.free()
	a=fresh(Start)
	a.pickup(24,Start)
	a._spawn_item(60,Start)
	a.step(DT)
	check(not a.jet.busy() and a.items.size()==1 and a.buffs.has(24),"no launch from a turret")
	a.free()
	a=fresh(Start)
	a.pickup(60,Start)
	check(not Arena.Tempo.available(a,60) and not Arena.Tempo.available(a,24) and not Arena.Tempo.available(a,27),"no stacked control drop")
	a.free()
	for pilot in 8:
		a=fresh(Start,pilot)
		a.angle=0.
		a.pickup(60,Start)
		advance(a,55)
		check(a.jet.impact_r>81.32*a.area_factor and a.jet.impact_r<a.BLAST_R*a.area_factor,"green < dash < red, pilot=%d"%pilot)
		a.free()

class Target extends "res://game/boss.gd":
	func step(_dt:float,_player:Vector2):pass

func boss_contact():
	var a=fresh(Start)
	a.practice_item=60 # Isolate target from timed endless visitor despawn.
	a.boss=Target.new()
	a.add_child(a.boss)
	a.boss.setup(1,100.)
	a.boss.position=Finish-Vector2(44.,0)
	a.shot_cd=99.
	a.angle=0.
	a.pickup(60,Start)
	advance(a,62)
	check(a.jet.struck and is_equal_approx(a.boss.max_hp-a.boss.hp,2.) and not a.done,"boss in both path and burst only hit once")
	a.free()

func run():
	for hz in [30,60,90,120]:
		for motion in [true,false]:corridor(hz,motion)
	steering()
	edges()
	interactions()
	boss_contact()
	print("Jet ",checks," checks, ",errors," errors")
	quit(int(errors!=0))

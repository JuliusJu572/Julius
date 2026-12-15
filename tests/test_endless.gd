extends SceneTree
const Arena=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const Director=preload("res://game/endless.gd")
var errors=0

func check(ok:bool,s:String):
	if not ok:
		errors+=1
		push_error(s)

func _initialize():
	test.call_deferred()

func test():
	var d=Director.new()
	d.setup(127)
	var faces={}
	for id in d.deck:faces[id]=true
	check(faces.size()==51 and not faces.has(0),"boss rotation")
	var seen={}
	var previous=-1
	for n in range(1,151):
		var pat=d.next_pattern(n*8.0,n)
		check(pat!=previous and pat>=0 and pat<17,"avoid repeated formations")
		seen[pat]=true
		previous=pat
	check(seen.size()==17,"all formations reachable")
	var a=Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":416},Profile.new().data)
	a.safe=600
	a.paint.enabled=false
	a.dots.clear()
	a.elapsed=28
	a.wave_cd=0
	a._waves(.01)
	check(a.formation.size()==22 and a.dots.is_empty(),"heart is telegraphed before contact")
	a._waves(.96)
	check(a.dots.size()==22 and a.dots[0].col==a.PINK,"heart preserves pigment")
	a.elapsed=72.48
	a.step(.01)
	check(a.director.pending==0 and not a.boss,"before warning")
	a.step(.02)
	check(a.director.pending==3 and not a.boss,"pre-announce")
	a.elapsed=74.995
	a.step(.01)
	check(a.boss and a.boss_id==3 and a.director.visits==1,"first visitor")
	check(a.boss.position.distance_to(a.player)>=148,"safe entrance")
	var coins=a.coins
	a.boss.hit(a.boss.hp)
	a.step(.0167)
	check(a.coins>=coins+10 and not a.exit_open and not a.boss,"visitor reward without adventure exit")
	check(a.director.victories==1 and a.director.breathe>0,"pause new enemies briefly")
	a.elapsed=a.director.next_visit+.01
	a.step(.0167)
	check(a.boss_id==1 and a.boss and a.director.visits==2,"second visitor")
	a.director.eta=.01
	a.step(.0167)
	check(not a.done and not a.boss and not a.exit_open and a.director.victories==1,"timeout always returns to play")
	a.free()
	print("Endless: 17 formations, 51 visitors, warnings, exit and rewards. %d errors."%errors)
	quit(1 if errors else 0)

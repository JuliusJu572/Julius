extends SceneTree

var failures=0
var menu

func check(value:bool, why:String):
	if not value:
		push_error(why)
		failures+=1

func _initialize():
	run.call_deferred()

func input(p:Vector2,kind:int,idx:=0):
	var event
	if kind==1:
		event=InputEventScreenDrag.new()
	else:
		event=InputEventScreenTouch.new()
		event.pressed=kind==0
	event.index=idx
	event.position=menu.transform*p
	menu._input(event)

func run():
	menu=load("res://main.tscn").instantiate()
	root.add_child(menu)
	menu.set_physics_process(false)
	check(menu.scene=="home","start on menu")
	menu.act("book")
	check(menu.panel==2,"trophy button opens collection")
	menu.act("more")
	menu.act("award7")
	check(menu.scene=="award" and menu.focus_medal==7,"medal opens")
	menu.act("newer")
	menu.back()
	check(menu.detail==1 and menu.scene=="book","return to same collection page")
	menu.home()
	menu.act("endless")
	menu.arena._spawn_item(24,Vector2(255,268))
	input(Vector2(35,550),0)
	input(Vector2(85,410),1)
	input(Vector2(240,610),0,1)
	input(Vector2(240,580),1,1)
	input(Vector2(240,580),2,1)
	input(Vector2(85,410),2)
	for tick in 3: menu.arena.step(1.0/60)
	check(menu.scene=="play" and menu.arena.player.is_equal_approx(Vector2(255,268)),"relative drag mounts the station and ignores other fingers")
	check(menu.arena.buffs.has(24),"station activates while moving")
	menu.act("pause")
	menu.act("settings")
	menu.act("plus")
	check(is_equal_approx(menu.arena.sensitivity,1.5),"settings applied live")
	menu.back()
	menu.act("resume")
	check(menu.scene=="ready","safe pause")
	menu.change("play")
	menu.arena.safe=0
	menu.arena.player=Vector2(64,420)
	menu.arena._hurt()
	check(menu.scene=="end" and menu.data.best>0,"death and best time")
	menu.act("again")
	check(menu.arena.buffs.is_empty() and menu.arena.elapsed==0,"fresh run")
	menu.home()
	menu.act("map")
	menu.act("launch")
	menu.arena.elapsed=60
	menu.arena.target=Vector2(200,9)
	menu.arena.step(1.0/60)
	check(menu.scene=="end" and menu.data.max_level==2,"finish adventure")
	menu.act("next")
	check(menu.arena.level==2,"next room")
	menu.home()
	var before=menu.data.duplicate(true)
	var initial=menu.home_face
	menu._next_face()
	check(initial!=menu.home_face,"home rotation")
	var last=menu.home_face
	menu.data.motion=false
	menu._process(9)
	check(menu.home_face==last,"reduced motion does not cycle the face")
	menu.data.motion=true
	menu._process(7)
	check(menu.home_face!=last,"timed face change")
	menu.act("face"+str(menu.home_face))
	check(menu.arena.level==menu.home_face*5 and menu.practice,"displayed boss shortcut")
	menu.home()
	menu.act("face3")
	check(menu.arena.level==15 and menu.practice,"smiling face shortcut")
	menu.arena.safe=60
	for i in 200:menu.arena.step(.01667)
	check(menu.arena.dots.any(func(d):return d.kind==6),"laugh makes tears")
	menu.arena.boss.hit(1000)
	menu.arena.step(.01667)
	check(not menu.arena.exit_open and menu.arena.boss==null,"early win waits for timer")
	menu.arena.elapsed=menu.arena.stage.time
	menu.arena.target=Vector2(200,9)
	menu.arena.step(.01667)
	check(menu.scene=="end" and menu.data==before,"preview cannot unlock future levels")
	menu.home()
	menu.act("patterns")
	menu.act("more")
	menu.act("pattern17")
	check(menu.arena.practice_pattern==17 and menu.scene=="ready","pattern trial")
	for i in 3:menu.act("trial_rhythm")
	menu.act("trial_density")
	check(menu.arena.emitter.rhythm==3 and menu.arena.emitter.density==2,"cycle both pattern controls")
	menu.act("next_pattern")
	check(menu.arena.practice_pattern==18 and menu.arena.emitter.rhythm==3,"trial pace carries over")
	menu.act("book_return")
	check(menu.panel==3 and menu.detail==1,"return to pattern page")
	menu.act("more")
	menu.act("pattern29")
	check(menu.arena.practice_pattern==29,"last new formation")
	menu.act("book_return")
	check(menu.detail==2,"return to third page")
	menu.act("more")
	check(menu.detail==3,"fourth pattern page")
	menu.act("phrase2")
	menu.change("play")
	for tick in 204:menu.arena.step(1./60.)
	check(menu.arena.emitter.last_word==("CHARLES" if menu.arena.emitter._down>0 else "RESPECT"),"phrase launches from real source")
	menu.act("pause")
	menu.act("again")
	check(menu.arena.emitter.density==2 and menu.start_snapshot.phrase==2,"retry exact variant")
	menu.act("next_pattern")
	check(menu.start_snapshot.phrase==3,"next letter pair")
	menu.act("book_return")
	check(menu.panel==3 and menu.detail==3 and menu.data==before,"no progress for letter practice")
	menu.act("items")
	for i in 5:menu.act("more")
	check(menu.detail==5,"sixth item page")
	menu.act("try35")
	menu.act("next_item")
	check(menu.arena.practice_item==36,"reach the new paper tools")
	menu.act("book_return")
	check(menu.detail==6,"return to the new tool page")
	menu.act("more")
	check(menu.detail==7,"eighth page")
	menu.act("try47")
	menu.act("next_item")
	check(menu.arena.practice_item==48,"first new pickup")
	menu.act("book_return")
	check(menu.detail==8,"return to ninth item page")
	menu.act("try53")
	menu.act("next_item")
	check(menu.practice and menu.arena.practice_item==0,"cycle trial without leaving the practice room")
	menu.act("book_return")
	check(not menu.practice and menu.panel==1 and menu.detail==0,"return to item page")
	for id in 54:
		menu.act("try"+str(id))
		var a=menu.arena
		check(menu.practice and a.practice_item==id,"item trial %d"%id)
		for i in 100:a.step(.01667)
		menu.home()
		await process_frame
	check(menu.data==before,"trial does not earn coins")
	menu.queue_free()
	await process_frame
	print("UI: play, controls, retry, unlock, practice and 54 items. %d errors."%failures)
	quit(1 if failures else 0)

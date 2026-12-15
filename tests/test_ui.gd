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
	event.position=p+menu.position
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
	input(Vector2(35,550),0)
	input(Vector2(85,410),1)
	input(Vector2(240,610),0,1)
	input(Vector2(240,580),1,1)
	input(Vector2(240,580),2,1)
	input(Vector2(85,410),2)
	menu.arena.step(1.0/60)
	check(menu.scene=="play" and menu.arena.player==Vector2(250,248),"drag relative and ignore other fingers")
	check(menu.arena.buffs.has(24),"lighthouse activates while moving")
	menu.act("pause")
	menu.act("settings")
	menu.act("plus")
	check(is_equal_approx(menu.arena.sensitivity,1.1),"settings applied live")
	menu.back()
	menu.act("resume")
	check(menu.scene=="ready","safe pause")
	menu.change("play")
	menu.arena.safe=0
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
	menu.act("laugh")
	check(menu.arena.level==15 and menu.practice,"smiling face shortcut")
	menu.arena.safe=60
	for i in 200:menu.arena.step(.01667)
	check(menu.arena.dots.any(func(d):return d.kind==6),"laugh makes tears")
	menu.arena.boss.hit(1000)
	menu.arena.step(.01667)
	menu.arena.target=Vector2(200,9)
	menu.arena.step(.01667)
	check(menu.scene=="end" and menu.data==before,"preview cannot unlock future levels")
	menu.home()
	for id in 30:
		menu.act("try"+str(id))
		var a=menu.arena
		check(menu.practice and a.practice_item==id,"item trial %d"%id)
		for i in 100:a.step(.01667)
		menu.home()
		await process_frame
	check(menu.data==before,"trial does not earn coins")
	menu.queue_free()
	await process_frame
	print("UI: play, controls, retry, unlock, practice and 30 items. %d errors."%failures)
	quit(1 if failures else 0)

extends SceneTree
## Top-level input, including actual button hit testing, with an isolated save.
const Profile=preload("res://game/profile.gd")
var errors:=0
var checks:=0
var m
var tmp="user://action-suite-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]

func _initialize():run.call_deferred()

func expect(ok:bool,why:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(why)

func tap(pt:Vector2,down:bool,idx:=0,cancel:=false):
	var e=InputEventScreenTouch.new()
	e.position=m.transform*pt
	e.index=idx
	e.pressed=down
	e.canceled=cancel
	m._input(e)

func press(code,repeat:=false):
	var k=InputEventKey.new()
	k.keycode=code
	k.pressed=true
	k.echo=repeat
	m._input(k)

func saved():
	var p=Profile.new()
	p.path=tmp
	p.load_disk()
	return p.data

func run():
	m=load("res://main.tscn").instantiate()
	m.profile.volatile_mode=true
	root.add_child(m)
	m.set_physics_process(false)
	for code in [KEY_SPACE,KEY_ENTER,0]:
		for test in [[1,true,"next"],[255,true,"home"],[24,false,"again"],[5,true,"again"],[4,false,"resume"]]:
			await process_frame
			var snap={"seed":927}
			if test[0]==5:snap.practice_boss=1
			m.play(test[0],snap)
			m.results={"won":test[1]}
			m.change("pause" if test[2]=="resume" else "end")
			var origin=m.scene
			var before=m.arena
			expect(m._primary()[1]==test[2],"F04 action "+str(test))
			press(KEY_SPACE,true)
			expect(m.scene==origin,"F04 echo")
			if code:press(code)
			else:
				m.hit(Rect2(42,500,310,75),test[2])
				tap(Vector2(150,520),true)
				tap(Vector2(150,520),false)
			press(KEY_ENTER)
			if test[2]=="home":
				expect(m.scene=="home" and not m.arena,"F04 finale double press")
			else:
				expect(m.scene=="ready" and m.arena.level==(2 if test[2]=="next" else test[0]),"F04 ready "+str(test))
				if test[2]=="again":expect(m.start_snapshot==snap and m.practice==(test[0]==5),"F04 retry")
				if test[2]=="resume":expect(before==m.arena,"F04 resume")
	m.home()
	m.play(1,{"seed":468})
	m.hit(Rect2(0,0,55,55),"pause")
	tap(Vector2(29,29),true)
	tap(Vector2(122,260),false)
	expect(m.scene=="ready" and m.finger==-2,"F07 captured button")
	tap(Vector2(120,250),true)
	tap(Vector2(160,250),true,1)
	tap(Vector2(190,250),false,1)
	tap(Vector2(180,250),false,0,true)
	expect(m.scene=="ready" and m.finger==-2 and m.arena.elapsed==0,"F07 cancelled touch")
	m.home()
	m.profile.path=tmp
	m.profile.volatile_mode=false
	m.act("hangar")
	m.choose_pilot(3)
	m.act("unlock")
	expect(not m.unlocked() and m.data.coins==0,"F06 funds")
	m.data.coins=3*m.COST[3]
	m.act("unlock")
	m.act("unlock")
	m.back()
	expect(saved().pilot==0 and saved().coins==2*m.COST[3],"F06 buy once, unequipped after restart")
	m.act("hangar")
	m.choose_pilot(3)
	m.act("equip")
	expect(saved().pilot==3 and m.scene=="home","F06 durable selection")
	m.free()
	for ext in ["",".bak",".tmp"]:
		if FileAccess.file_exists(tmp+ext):DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp+ext))
	print("Primary actions and isolated hangar ",checks," checks, ",errors," failures")
	quit(int(errors!=0))

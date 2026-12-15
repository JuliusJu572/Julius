extends SceneTree
const A=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const Medals=preload("res://game/medals.gd")
const T=1./60.
var errors:=0
var checks:=0
func check(ok,reason):
	checks+=1
	if ok:return
	errors+=1
	if errors<=15:push_error(reason)
func spawn(level:int,id:=0):
	var a=A.new()
	root.add_child(a)
	a.setup(level,id,{"seed":7101},Profile.new().data)
	a.paint.enabled=false
	return a
func _initialize():run.call_deferred()
func run():
	var tags:={}
	var total:=0
	var pairs:=0
	for i in range(1,256):
		var a=spawn(i)
		var plan=a.stage.plan
		check(plan.level==i and plan.goal==Medals.target(i),"identity %d"%i)
		check(a.items.is_empty(),"no random opening %d"%i)
		if a.stage.boss:
			check(plan.boss_id==i/5 and not plan.has("duration"),"boss clock %d"%i)
		else:
			var last:=-1.
			var names:=[]
			check(plan.slots.size()==plan.goal+1,"extra opportunity %d"%i)
			check(plan.goal==maxi(2,floori(plan.duration/10.)),"goal %d"%i)
			for n in plan.events.size():
				var e=plan.events[n]
				check(e[0]>last and e[0]+57<plan.duration*60,"readable warning %d"%i)
				last=e[0]
				var title=A.Stages.PATTERNS[e[1]]
				if title not in names:names.append(title)
				var variant=A.Stages.pattern_for(a.stage,n+1)
				check(variant%32==e[1],"schedule mismatch")
				var weight=variant/32%5
				if n==0 or n==plan.events.size()-1:check(weight==A.Stages.LIGHT,"weight")
				var wave=a.encounter._design(a,n)
				for point in wave:
					check(point[0].is_finite() and point[1].is_finite() and Rect2(0,0,400,620).has_point(point[0]),"invalid origin %d"%i)
				total+=1
			check(a.stage.wave==" · ".join(names),"real names %d"%i)
			tags[[a.stage.wave,plan.events,plan.action]]=true
			if plan.choice>=0:pairs+=1
			for id in plan.forced+plan.pair:
				if id>=0:check(A.Routes.TOOLS[id].first<=i,"early tool %s"%i)
		a.free()
	check(tags.size()==204,"distinct level goals")
	for level in [1,2,3,4,5]:
		var a=spawn(level)
		# Seek the scheduler directly for placement assertions. Full runs
		# with actual hazards and input are separate (mission_trials).
		a.dots.clear()
		a.elapsed=a.encounter.supplies.due
		a.encounter.supplies.step(a)
		var ids=a.items.map(func(e):return e.id)
		check(ids==[[0],[33],[45],[33,38],[0]][level-1],"lesson %d %s"%[level,ids])
		if level==5:
			a.elapsed+=2.5
			a.encounter.supplies.step(a)
			check(a.items.back().id==33,"second boss slot")
		a.free()
	for id in [0,2,4]:
		for direction in [-1,1]:
			var a=spawn(4,id)
			a.dots.clear()
			a.items.clear()
			a.elapsed=5.
			a.encounter.supplies.step(a)
			var target=a.items[0 if direction>0 else 1]
			var p=target.p
			a.pickup(22,a.player)
			a.step(.25)
			check(target.p==p,"magnet ignores pair")
			a.elapsed=5.61
			a.player=a.items[1 if direction>0 else 0].p
			a._collect(p)
			check(a.picked_count==2 and a.items.is_empty() and a.coins==2 and a.picked_id==target.id,"atomic pair %d"%id)
			a.free()
	var a=spawn(1)
	a.items.clear()
	a._spawn_item(12,a.player)
	a.items[0].expires=a.elapsed
	a._collect()
	check(not a.shield,"expiry half open")
	a.free()
	print("Plans ",checks," checks ",total," waves ",pairs," choices errors ",errors)
	quit(int(errors!=0))

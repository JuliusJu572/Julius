extends SceneTree
## Offline trials. Each seed produces independent, chapter-scoped CSVs.
## godot --headless -s scripts/mission_trials.gd -- OUT ordinary 7101 4 default 1 255
## godot --headless -s scripts/mission_trials.gd -- OUT sample 7101 32 both
const Arena=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
const Pilot=preload("res://scripts/pilot.gd")
const Cues=preload("res://scripts/mission_pilot.gd")
const SAMPLE=[5,10,15,65,75,115,255]
const HEAD="rules,device,mode,level,seed,pilot,input,strategy,first_move,pickup,counter,defeat,gate,exit,status,death,elapsed,ticks,phase,cause,window_count,successes,bonus_damage,other_damage,pairs,near,far,passed_pairs,collection,target,met,kills,hits,peak,coins,stars,planned,warned,spawned,visible,post_attack,trace"
const STEP=1./60
var dest:String
var errors:=0


func _initialize():
	run.call_deferred()


func _stamp(t:float) -> String:
	return "%.5f"%t if is_finite(t) and t>=0 else ""


func _cause(a:Arena) -> String:
	if a.done and a.exit_at<0:
		if not a.last_hit.is_empty():return str(a.last_hit.get("cause",a.last_hit.get("kind","classified")))
		for d in a.dots:
			if d.p.distance_squared_to(a.impact_pos)<.01:
				if d.has("event"):return "wave_%d"%d.event
				if d.has("owner_boss_id"):return "boss_dot"
				return "dot_%d"%d.kind
		return "body_or_effect"
	return ""


func _snapshot(a:Arena) -> Dictionary:
	var field:=[]
	for d in a.dots:
		field.append([d.p.x,d.p.y,d.v.x,d.v.y,d.core,d.kind,d.warm,d.get("event",-1)])
	return {"player":a.player,"angle":a.angle,"dots":field,"items":a.items,"gate":a.exit_open,
		"boss":a.boss.position if a.boss else null,"impact":a.impact_pos if a.done and a.exit_at<0 else null,
		"hit":a.last_hit,"warning":a.formation,"elapsed":a.elapsed}


func _fly(level:int, value:int, strategy:String, mode:String, dir:String) -> Array:
	var a:=Arena.new()
	root.add_child(a)
	var profile:=Profile.new()
	profile.volatile_mode=true
	a.setup(level,0,{"seed":value},profile.data)
	a.paint.enabled=false
	var pilot:Pilot=Cues.new() if strategy=="cues" else Pilot.new()
	var finger:=Pilot.HOME
	a.begin_drag(finger)
	var first:=-1.
	var pickup:=-1.
	var counter:=-1.
	var peak:=0
	var frames:=0
	var damage:=0.
	var offered:=0
	var bonus:=0.
	var post_attack:=false
	var decisions:=[]
	var events:=[]
	var path:=[]
	var hits:=0
	var max_id:=-1
	var trace_name:="%03d-%d-%s.json"%[level,value,strategy]
	var initial_hp:float=a.boss.max_hp if a.boss else 0.
	var last_hp:=initial_hp
	var duel=a.boss.duel if a.boss else null
	a.found.connect(func(id):events.append([a.tick,a.elapsed,"pickup",id,a.player]))
	for frame in 4920:
		if frame%Pilot.REACTION==0:
			pilot.wish=pilot._choose(a)
			decisions.append([pilot.wish.x,pilot.wish.y])
		pilot.velocity=pilot.velocity.move_toward(pilot.wish,Pilot.ACCELERATION*STEP)
		var delta:Vector2=pilot.velocity*STEP/a.sensitivity
		if not Rect2(0,0,400,620).has_point(finger+delta):
			a.end_drag()
			finger=Pilot.HOME
			a.begin_drag(finger)
		finger+=delta
		var start:Vector2=a.player
		a.drag_to(finger,delta)
		a.step(STEP)
		frames=frame+1
		if first<0 and a.player!=start:first=a.elapsed
		if pickup<0 and a.picked_count:pickup=a.elapsed
		if counter<0 and a.counters:counter=a.elapsed
		if a.hits!=hits:
			hits=a.hits
			events.append([frame,a.elapsed,"contact",hits,a.player])
		if duel:
			offered=duel.offered
			bonus=duel.extra_damage
			var now:float=a.boss.hp if a.boss else 0.
			if now!=last_hp:
				damage+=last_hp-now
				events.append([frame,a.elapsed,"damage",last_hp-now,now,bonus])
				last_hp=now
			if a.defeat_at>=0:
				if max_id<0:max_id=a.next_entity
				if max_id<a.next_entity and not a.dots.is_empty():
					for dot in a.dots:
						if dot.get("entity_id",-1)>max_id: post_attack=true
		peak=maxi(peak,a.dots.size())
		if frame%6==0 or a.done:
			path.append([frame,a.elapsed,a.player.x,a.player.y,a.dots.size(),a.picked_count,a.counters])
		if a.done:break
	a.end_drag()
	var won:bool=a.exit_at>=0
	var status:="exit" if won else ("timeout" if not a.done else ("after_gate" if a.exit_open else ("waiting" if a.defeat_at>=0 else ("undefeated" if level%5==0 else "flight"))))
	var offers:Array=a.encounter.supplies.offers
	var pairs:=0
	var near:=0
	var far:=0
	for offer in offers:
		if offer.sides.size()!=2:continue
		pairs+=1
		near+=int(offer.selected=="near")
		far+=int(offer.selected=="far")
	var warned:=0
	var spawned:=0
	var visible:=0
	for event in a.encounter.events:
		warned+=int(event.warned>=0)
		spawned+=int(event.spawned>0)
		visible+=int(event.visible>0)
	var goal:int=Profile.Medals.target(level)
	profile.reward(a,won)
	var stars:int=Profile.Medals.mask_for(profile.data,level)
	var trace={"level":level,"seed":value,"strategy":strategy,"version":a.rules_version,"outcome":status,
		"hz":60,"reaction":Pilot.REACTION,"wish":decisions,"frames":frames,"trajectory":path,
		"events":events,"waves":a.encounter.events,"offers":offers,"windows":duel.records if duel else [],
		"final":_snapshot(a)}
	var file:=FileAccess.open(dir+"/"+trace_name,FileAccess.WRITE)
	file.store_string(JSON.stringify(trace,"",false,true))
	file.close()
	var block:bool=post_attack or (a.defeat_at>=0 and a.exit_open and a.gate_at-a.defeat_at>4.+STEP+.00001)
	if block:
		errors+=1
		push_error("post-defeat violation %03d/%d"%[level,value])
	var row:=[a.rules_version,OS.get_name(),mode,level,value,0,"relative",strategy,_stamp(first),_stamp(pickup),
		_stamp(counter),_stamp(a.defeat_at),_stamp(a.gate_at) if a.exit_open else "",_stamp(a.exit_at),status,
		_stamp(a.elapsed) if a.done and not won else "",_stamp(a.elapsed),frames,a.phase,_cause(a),offered,a.counters,
		bonus,damage-bonus,pairs,near,far,pairs-near-far,a.picked_count,goal,int(a.picked_count>=goal),
		a.kills,a.hits,peak,profile.data.coins,stars,a.encounter.events.size(),warned,spawned,visible,int(post_attack),trace_name]
	a.free()
	return row


func run():
	var args=OS.get_cmdline_user_args()
	if args.size()<5:
		print("OUT ordinary|boss|all|sample|choice FIRST_SEED COUNT default|cues|both [FIRST_ROOM LAST_ROOM]")
		quit(2)
		return
	dest=args[0]
	var mode:String=args[1]
	var lower:=int(args[5]) if args.size()>5 else 1
	var upper:=int(args[6]) if args.size()>6 else 255
	var strategies:=["default","cues"] if args[4]=="both" else [args[4]]
	for chapter in range((lower-1)/15,(upper-1)/15+1):
		var levels:=[]
		for id in range(maxi(chapter*15+1,lower),mini(chapter*15+15,upper)+1):
			if mode=="sample" and id not in SAMPLE:continue
			if mode=="choice" and (id%5==0 or Arena.Routes.ROOMS[id].choice<0):continue
			if (mode=="ordinary" and id%5==0) or (mode=="boss" and id%5!=0):continue
			levels.append(id)
		if levels.is_empty():continue
		var folder:=dest+"/ch%02d"%(chapter+1)
		DirAccess.make_dir_recursive_absolute(folder)
		var file:=FileAccess.open(folder+"/%s-%s-%s-%s.csv"%[mode,args[2],args[3],args[4]],FileAccess.WRITE)
		file.store_line(HEAD)
		var wins:=0
		var n:=0
		for id in levels:
			for seed_id in range(int(args[2]),int(args[2])+int(args[3])):
				for strategy in strategies:
					var row:=_fly(id,seed_id,strategy,mode,folder)
					wins+=int(row[14]=="exit")
					n+=1
					file.store_csv_line(PackedStringArray(row.map(func(x):return str(x))))
					file.flush()
			await process_frame
		file.close()
		print("%s chapter %02d   %d/%d  runs %s"%[mode,chapter+1,wins,n,args[2]])
	quit(int(errors>0))

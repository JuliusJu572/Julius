extends "res://tests/test_control_fields.gd"
## Optional local diagnostic over identical seeded fields, never player telemetry.
## godot --headless --script tests/test_tool_routes.gd -- --csv=/tmp/pickups.csv
const IDS:=[0,7,8,9,12,15,16,18,20,22,28,37,45,46,54,55,56,57,58,59]
const NAMES:=["站定","直穿","绕回"]
const START:=Vector2(200,415)
const WINDOW:=3.1


func _path(a:Arena,index:int,frame:int):
	if index==0:return
	# Both moving routes share exactly the same first leg.
	var end:=START+Vector2.UP*180
	var point:=end
	if frame<=24:point=START.lerp(end,frame/24.)
	elif index==2:
		var corner:=end+Vector2.RIGHT*105
		if frame<=40:point=end.lerp(corner,(frame-24.)/16.)
		else:point=corner.lerp(START,minf(1.,(frame-40.)/28.))
	var delta:Vector2=point-a.target
	if delta!=Vector2.ZERO:a.drag_to(point,delta/a.sensitivity)


func _case(id:int,index:int,sample:int)->Array:
	var a:=fresh(START)
	var rng:=RandomNumberGenerator.new()
	rng.seed=777+sample
	# Sample zero has no target. Sample one loses its targets to an earlier
	# clear. Keep these controls separate from the 14 populated examples.
	var contested:=sample==1 and id!=22
	if sample>0:
		for i in 12:
			var p:=C+Vector2.from_angle(TAU*(i+rng.randf_range(-.23,.23))/12.)*rng.randf_range(44,134)
			if p.distance_to(START)<44:p.y-=60
			dot(a,p,p.direction_to(START)*rng.randf_range(23,39))
		if id==22:a._spawn_item(a.COIN_ID,START+Vector2.RIGHT*130)
	if contested:a.burst(C,233,a.MINT)
	a.punch=0.
	var base:int=a.kills
	a.pickup(id,START)
	var first:=0. if a.kills>base else -1.
	var last:Vector2=a.player
	var flown:=0.
	var affected:={}
	var danger:=0
	var effect:=false
	var near_time:=0.
	var open_time:=0.
	a.begin_drag(a.player)
	for i in ceili(WINDOW/DT):
		if i>=21:_path(a,index,i-21)
		var before:float=a.elapsed
		a.step(DT)
		flown+=last.distance_to(a.player)
		last=a.player
		var closest:=INF
		for d in a.dots:
			var distance:float=a.player.distance_to(d.p)
			closest=minf(closest,distance)
			var key:int=d.entity_id
			if d.has("lured") or d.has("thaw") or d.has("vortex"):affected[key]=true
			if id==16 and distance<85:affected[key]=true
			if id==20 and a.tools.fields.reverse and a.tools.fields.reversible(d):affected[key]=true
			if distance<24:danger+=1
		if closest<24:near_time+=a.elapsed-before
		else:open_time+=a.elapsed-before
		effect=a.kills>base or not affected.is_empty()
		if id==12:effect=a.hits>0 and a.shield==0
		if id==22:effect=a.coins>1
		if effect and first<0:first=a.elapsed
		if a.done or a.elapsed>=WINDOW-.00001:break
	a.end_drag()
	var outcome:="正常生效" if first>=0 else ("未用到" if id==12 and danger==0 else "空放")
	if contested:outcome="被其他效果抢先清除"
	var row:=[id,Arena.ITEMS[id][0],777+sample,NAMES[index],outcome,snappedf(first,.001),a.kills-base,affected.size(),
			snappedf(near_time,.001),snappedf(open_time,.001),snappedf(flown,.1),a.hits,a.coins-1,a.done]
	a.free()
	return row


func run():
	var output:FileAccess
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--csv="):
			output=FileAccess.open(arg.trim_prefix("--csv="),FileAccess.WRITE)
			check(output!=null,"diagnostic output path")
	if output:output.store_csv_line(["id","道具","种子","路线","观察","首次生效秒","消除","控场触及","危险近距秒","附近无球秒","路程","受击","额外金币","中弹结束"])
	var total:=0
	for id in (IDS if output else [46]):
		var results:={}
		var clears:=[0,0,0]
		for index in 3:
			for sample in 16:
				var row:=_case(id,index,sample)
				total+=1
				var key:String=row[4]
				results[key]=results.get(key,0)+1
				clears[index]+=row[6]
				if sample==0:check(row[6]==0 and row[7]==0,"no target means no reward")
				if sample==1 and id!=22:check(key=="被其他效果抢先清除","competing effect is not an empty cast")
				if output:output.store_csv_line(PackedStringArray(row.map(func(x):return str(x))))
		print(id," ",Arena.ITEMS[id][0]," ",results,"   ",clears)
		if id==46:check(clears[2]>clears[0],"hand-driven ruler gains contacts on a return path")
	if output:output.close()
	print("Tool routes: %d cases, %d errors."%[total,errors])
	quit(int(errors>0 or total<48))

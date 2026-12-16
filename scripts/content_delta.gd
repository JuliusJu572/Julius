extends SceneTree
## Run the same file against two already-imported trees, from the newer root.
## godot --headless --path "$M0_DIR" --script "$PWD/scripts/content_delta.gd" -- /tmp/julius-delta
## godot --headless --script scripts/content_delta.gd -- /tmp/julius-delta
## Reads static game tables only. No scene, pilot, profile or save is loaded.
const Stages := preload("res://game/stages.gd")
const Arena := preload("res://game/arena.gd")
const Atlas := preload("res://game/boss_data.gd")
const Tempo := preload("res://game/tempo.gd")
const Medals := preload("res://game/medals.gd")
const LEGACY := "0.6.1"
const SNAPSHOT := "baseline-0.6.1.json"
var folder := ""
var errors := 0
var summary := {}


func check(ok: bool, message: String):
	if not ok:
		errors += 1
		push_error(message)


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or args[0].begins_with("user://"):
		printerr("Pass one absolute output directory after --")
		quit(2)
		return
	folder=args[0]
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		printerr("Cannot create output directory")
		quit(2)
		return
	var version:String=ProjectSettings.get_setting("application/config/version","")
	if version==LEGACY:
		_snapshot()
	else:
		_compare(version)
	print("Content delta ",version,"  ",summary,"  errors=",errors)
	quit(int(errors!=0))


func _json(name:String,payload:Dictionary):
	var file:=FileAccess.open(folder.path_join(name),FileAccess.WRITE)
	check(file!=null,"write "+name)
	if file:
		check(file.store_string(JSON.stringify(payload,"  ",true,true)+"\n"),"serialize "+name)
		file.close()


func _csv(name:String,headers:Array,rows:Array):
	var dest:=folder.path_join(name+".csv")
	var file:=FileAccess.open(dest,FileAccess.WRITE)
	check(file!=null,"write "+name)
	if not file:return
	file.store_string("\uFEFF")
	file.store_csv_line(PackedStringArray(headers))
	for row in rows:
		check(row.size()==headers.size(),name+" column count")
		file.store_csv_line(PackedStringArray(row.map(func(cell):return str(cell))))
	file.close()
	summary[name+"_rows"]=rows.size()
	summary[name+"_sha256"]=FileAccess.get_sha256(dest)


func _snapshot():
	var rooms:={}
	var bosses:={}
	var tools:={}
	for level in range(1,Stages.ROOMS+1):
		var s:=Stages.info(level)
		var pattern_ids:=[]
		if not s.boss:
			for n in range(1,s.count+1):pattern_ids.append(Stages.pattern_for(s,n)%Stages.GROUP)
		rooms[str(level)]={"name":s.name,"boss":s.boss,"time":s.time,"goal":Medals.target(level),
				"period":s.period,"cycle":pattern_ids,"item_period":Tempo.BOSS_PERIOD[level/5-1] if s.boss else Tempo.item_period(level)}
	for i in Atlas.FACES.size():
		var face=Atlas.FACES[i]
		bosses[str(i+1)]={"name":face[0],"hint":face[1],"glyph":face[2].resource_path.get_file()}
	for id in Arena.ITEMS.size():
		var entry=Arena.ITEMS[id]
		tools[str(id)]={"name":entry[0],"hint":entry[1],"boss":id in Tempo.BOSS_POOL}
	check(rooms.size()==255 and bosses.size()==51 and tools.size()==54,"expected 0.6.1 catalog")
	summary={"version":LEGACY,"rooms":rooms.size(),"bosses":bosses.size(),"pickups":tools.size()}
	if errors==0:_json(SNAPSHOT,{"version":LEGACY,"rooms":rooms,"bosses":bosses,"pickups":tools})


func _compare(version:String):
	var source:=folder.path_join(SNAPSHOT)
	if not FileAccess.file_exists(source):
		check(false,"Run the script using the 0.6.1 checkout first")
		return
	var old=JSON.parse_string(FileAccess.get_file_as_string(source))
	if not old is Dictionary or old.get("version","")!=LEGACY or old.get("rooms",{}).size()!=255 \
			or old.get("bosses",{}).size()!=51 or old.get("pickups",{}).size()!=54:
		check(false,"Invalid baseline snapshot")
		return
	var routes=load("res://game/routes.gd")
	var duels=load("res://game/duel_book.gd")
	var rules=load("res://game/rules.gd")
	check(routes.ROOMS.size()==256 and routes.TOOLS.size()==61 and duels.ROWS.size()==51,"current tables")
	check(rules.ROOMS and rules.WITHDRAW and rules.ART_TOOLS and rules.DUELS,"expected the new design to be enabled")
	if errors:return
	summary={"before":LEGACY,"after":version,"baseline_sha256":FileAccess.get_sha256(source),
			"room_duration_changed":0,"room_goal_changed":0,"choice_rooms":0,"boss_name_changed":0,
			"boss_glyph_changed":0,"pickup_renamed":[],"pickup_added":[],"pickup_tip_changed":0,"boss_pool_changes":[],
			"notes":["旧版普通关列出名义循环及基础间隔，实际触发还受倒计时和末段冲刺影响。",
				"首领关的参考秒数用于开门规则，击败时刻记为 t。无尽来访不适用冒险反制。",
				"新版预告与补给使用编译表的计划时刻。实际补给受位置、重复和剩余时间限制。",
				"道具处置与建议来自内容表。可玩效果与运行证据由专项测试另行验证。"]}
	_rooms(old.rooms,routes,rules.WAIT)
	_bosses(old.bosses,duels.ROWS)
	_pickups(old.pickups,routes.TOOLS)
	if errors==0:_json("summary.json",summary)


func _rooms(before:Dictionary,routes,wait:float):
	var rows:=[]
	for level in range(1,256):
		var old:Dictionary=before[str(level)]
		var plan:Dictionary=routes.ROOMS[level]
		var stage:=Stages.info(level)
		check(level==plan.level and stage.boss==old.boss,"room identity %d"%level)
		var events:=[]
		var drops:=[]
		var pair:=""
		var gate:=""
		var difference=""
		if stage.boss:
			check(plan.boss_id*5==level,"boss placement %d"%level)
			gate="max(t, min(%s, t + %s))"%[stage.time,wait]
		else:
			for event in plan.events:events.append("%s@%s"%[event[0]/60.,event[1]])
			for i in plan.slots.size():
				var kind="抽取" if plan.forced[i]<0 else str(plan.forced[i])
				if plan.choice==i:
					pair="%d@%d/%d"%[i+1,plan.pair[0],plan.pair[1]]
					kind="二选一"
					summary.choice_rooms+=1
				drops.append("%s@%s"%[plan.slots[i]/60.,kind])
			difference=stage.time-old.time
			summary.room_duration_changed+=int(difference!=0)
		summary.room_goal_changed+=int(old.goal!=plan.goal)
		rows.append([level,old.name,stage.name,plan.lesson,plan.get("boss_id",""),old.time,stage.time,difference,
				"max(t, %s)"%old.time if old.boss else "",gate,int(old.goal),plan.goal,
				"" if old.boss else old.period,"|".join(old.cycle.map(func(n):return str(int(n)))),
				"|".join(events),old.item_period,"|".join(drops),pair,plan.get("pressure",""),plan.action])
	_csv("rooms",["level","旧章名","新章名","新类型","boss_id","旧参考秒","新参考秒","普通关秒数变化",
			"旧首领开门秒","新首领开门秒","旧收集目标","新收集目标","旧基础波次间隔秒","旧名义循环阵型ID",
			"新预告秒@阵型ID","旧补给基础间隔秒","新普通补给秒@指定ID","新二选一槽序@近ID/远ID","新追兵档","新动作"],rows)


func _bosses(before:Dictionary,book:Dictionary):
	var rows:=[]
	for id in range(1,52):
		var old:Dictionary=before[str(id)]
		var role:Dictionary=book[id]
		var face=Atlas.FACES[id-1]
		var glyph:String=face[2].resource_path.get_file()
		check(role.name==face[0],"boss atlas and duel identity %d"%id)
		summary.boss_name_changed+=int(old.name!=role.name)
		summary.boss_glyph_changed+=int(old.glyph!=glyph)
		rows.append([id,5*id,old.name,role.name,old.glyph,glyph,old.hint,role.action,role.cue,role.object,
				role.test,role.later,role.escape,role.reward])
	_csv("bosses",["boss_id","level","旧名","新名","旧Emoji文件","新Emoji文件","旧躲避提示","新反制动作",
			"新预告","利用对象","首测成功条件","后段变化","保守退路","奖励类型"],rows)


func _pickups(before:Dictionary,tools:Array):
	var labels:={}
	var sheet:=FileAccess.open("res://docs/data/pickups.csv",FileAccess.READ)
	if not sheet:
		check(false,"missing docs/data/pickups.csv")
		return
	var header:=sheet.get_csv_line()
	var action:=header.find("处置")
	var advice:=header.find("动作建议")
	if action<0 or advice<0:
		check(false,"missing pickup action columns")
		return
	while sheet.get_position()<sheet.get_length():
		var cells:=sheet.get_csv_line()
		if cells.size()==1 and cells[0].is_empty():continue
		if cells.size()!=header.size() or not cells[0].is_valid_int():
			check(false,"invalid pickup sheet row")
			return
		var id:=cells[0].to_int()
		check(not labels.has(id),"duplicate pickup ID")
		labels[id]=[cells[action],cells[advice]]
	sheet.close()
	check(labels.size()==tools.size(),"pickup source coverage")
	var rows:=[]
	for t in tools:
		var id:int=t.id
		var old:Dictionary=before.get(str(id),{})
		check(labels.has(id) and (old.is_empty()==(id>=54)),"pickup identity %d"%id)
		if not labels.has(id):continue
		if old.is_empty():summary.pickup_added.append(id)
		else:
			if t.name!=old.name:summary.pickup_renamed.append(id)
			if t.boss!=old.boss:summary.boss_pool_changes.append(id)
			summary.pickup_tip_changed+=int(t.tip!=old.hint)
		rows.append([id,old.get("name",""),t.name,labels[id][0],old.get("hint",""),t.tip,
				"" if old.is_empty() else int(old.boss),int(t.boss),t.first,t.role,t.side,t.lifetime,int(t.copy),t.effect,t.sound,labels[id][1]])
	_csv("pickups",["id","旧名","新名","表内处置","旧提示","新提示","旧首领池","新首领池","新最早关","用途","选择位置",
			"时长或条件","可消耗复印","效果入口","音效索引","表内动作建议"],rows)

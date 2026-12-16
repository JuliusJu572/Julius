extends RefCounted
## Only adventure calls this scheduler. The ordinary drop clock and visitor
## pools belong to Tempo. Selection and placement never advance spawn RNG.
const Book=preload("res://game/routes.gd")
const Policy=preload("res://game/rules.gd")
const Tempo=preload("res://game/tempo.gd")
const Site=preload("res://game/drop_site.gd")
const Roles=["清场","路线","防护","控场","增益","操作","收益"]
const Weight=[30,28,15,12,7,3,5]
var roll:=RandomNumberGenerator.new()
var site:=RandomNumberGenerator.new()
var slot:=0
var due:=1.
var retries:=0
var recent:=[]
var history:=[]
var offers:Array[Dictionary]=[]
var plan:Dictionary
var hints:={}
var post:=Vector2.INF
var eta:=0.

func setup(a):
	plan=a.stage.plan
	roll.seed=(a.run_seed+a.stage.seed)^0x103
	site.seed=(a.run_seed+a.stage.seed)^0x104
	if not a.stage.boss:due=plan.slots[0]/60.
	if a.level==8:post=Vector2(286,212)

func _legal(a,id:int,scripted:=false)->bool:
	if id<0:return false
	var spec=Book.TOOLS[id]
	if a.level<spec.first or (a.stage.boss and not spec.boss):return false
	if id==12 and a.shield>=2:return false
	if a.buffs.has(id):return false
	for it in a.items:
		if it.id==id and (a.stage.boss or not scripted):return false
	if spec.control and a.jet.busy():return false
	if id==60 and (a.buffs.has(24) or a.buffs.has(27) or a.stage.time-a.elapsed<1.6):return false
	if id>=54 and id<=59:
		if not Policy.ART_TOOLS:return false
		for active in a.buffs:
			if active>=54:return false
	if id==24:
		if a.level<=15 and not scripted:return false
		if a.stage.boss:
			if not a.boss or slot==0 or a.boss.hp<.55*a.boss.max_hp:return false
			if a.boss.duel and (a.boss.duel.busy() or a.boss.duel.turn>=1):return false
		elif a.stage.time-a.elapsed<8.6+2.1*int(a.buffs.has(21)):return false
	if id in [21,22]:
		if a.stage.boss:return false
		var next=slot+1
		if next==plan.choice:next+=1
		if next>=plan.slots.size():return false
		if id==22 and plan.slots[next]/60.-a.elapsed>9.2:return false
		if id==21 and plan.forced[next]>=0 and not Book.TOOLS[plan.forced[next]].copy:return false
	if id==15 and not scripted and not a.dots.any(func(d):return d.kind in [1,5] and not d.has("formation")):return false
	if id==4 and a.pools.any(func(r):return r.kind==4):return false
	return true

func _choose(a)->int:
	var pool:=[]
	var copying:bool=a.buffs.has(21)
	for t in Book.TOOLS:
		if _legal(a,t.id) and (not copying or t.copy):pool.append(t)
	if pool.is_empty():return 0
	var filtered=pool.filter(func(t):return t.id not in recent and not (history.size()==2 and history[0]==t.role and history[1]==t.role))
	if not filtered.is_empty():pool=filtered
	var total:=0
	var entries:=[]
	for i in Roles.size():
		var set_of=pool.filter(func(t):return t.role==Roles[i])
		if set_of.is_empty():continue
		total+=Weight[i]
		entries.append([total,set_of])
	var r=roll.randi_range(0,total-1)
	for group in entries:
		if r<group[0]:return group[1][roll.randi_range(0,group[1].size()-1)].id
	return 0

func _positions(a,id:int,side:String)->Array:
	var near:=side=="near"
	var pair:=not side.is_empty()
	var output:=[]
	var lesson:bool=a.level==1
	var origin:Vector2=a.player
	var phase:=site.randf()*TAU
	var lo:=100. if lesson else (120. if near else (210. if pair else 136.))
	var hi:=185. if lesson else (215. if near else (330. if pair else 308.))
	var radius:=147. if lesson else (174. if near else (262. if pair else 200.))
	var busy: Array=a.boss.duel.targets() if a.boss and a.boss.duel else []
	for k in 12:
		var angle:=phase+2.39996*k
		var distance:=radius+sin(k*1.82)*(.23*radius)
		var pt:Vector2=Site._inside(origin+Vector2.from_angle(angle)*distance)
		if lesson and k==0:pt=Vector2(167,276)
		elif lesson and k==1 and a.history.size():pt=Site._inside(a.history.front())
		elif a.level==8 and slot==0 and k==0:pt=post
		elif pair and k<4:
			var sign_x:=(-1 if near else 1)*(1 if k<2 else -1)
			pt=Site._inside(origin+Vector2(sign_x*(138 if near else 143),(-95 if near else -211)*(1 if k%2==0 else -1)))
		var ray:=pt-origin
		var dist:=ray.length()
		if dist<lo or dist>hi or (pt.y<96 and absf(pt.x-a.gate_x)<64):continue
		if id==27 and absf(pt.x-a.gate_x)<50:continue
		if a.boss and pt.distance_to(a.boss.position)<a.boss.radius+36:continue
		if busy.any(func(p):return p.distance_to(pt)<46):continue
		if a.items.any(func(it):return it.p.distance_to(pt)<58):continue
		var blockers:=0
		var targets:=0
		var viable:=true
		var options:=7
		var hues:={}
		var axis:=ray/dist
		var end_time:=.6+dist/327.
		for dot in a.dots:
			var diff:Vector2=dot.p-origin
			var along:=diff.dot(axis)
			var offset:=diff.cross(axis)
			var d_sq:=pt.distance_squared_to(dot.p)
			if d_sq<pow(22.+dot.r,2):
				viable=false
				break
			if along>24 and along<dist-26 and absf(offset)<8.+dot.r and not dot.has("formation"):blockers+=1
			var vel:Vector2=dot.v
			var dest:Vector2=dot.p+vel*maxf(0.,end_time-dot.warm)
			if id in [0,5,35,40,43] and dest.distance_squared_to(pt)<84*84:targets+=1
			elif id==38 and absf(dest.x-pt.x)<23:targets+=1
			elif id==1 and minf(absf(dest.x-pt.x),absf(dest.y-pt.y))<25:targets+=1
			elif id==37:hues[dot.col]=hues.get(dot.col,0)+1
			if not pair:continue
			if (dot.p+vel*maxf(.0,.6-dot.warm)).distance_to(pt)<dot.core+a.hit_radius+1 or dest.distance_to(pt)<dot.core+a.hit_radius+1:
				viable=false
				break
			if along<=0 or along>=dist:continue
			var t:=along/dist
			var ball:Vector2=dot.p+vel*maxf(.0,.6+t*(end_time-.6)-dot.warm)
			var segment:=origin+ray*t
			for j in 3:
				if (options&(1<<j))==0:continue
				var bend:=segment+axis.orthogonal()*((j-1)*55.*(1.-absf(2*t-1)))
				if bend.distance_squared_to(ball)<pow(dot.core+a.hit_radius+1,2):options&=~(1<<j)
		if not viable or not options:continue
		var cost:float=absf(radius-dist)*.12+8*abs(blockers-(0 if near else 1))
		if near and blockers>1:continue
		if pair and not near and blockers>3:continue
		if id==37 and not hues.is_empty():targets=mini(3,hues.values().max())
		cost-=minf(5,targets)*6.
		if pair and k<4:cost-=12. if k<2 else 5.
		if k==0 and ((lesson and origin.distance_to(Vector2(200,388))<4.) or (a.level==8 and slot==0)):cost-=50.
		if a.level==4 and not near and pt.y>origin.y:cost+=19.
		output.append({"p":pt,"distance":dist,"blockers":blockers,"cost":cost})
	output.sort_custom(func(l,r):return l.cost<r.cost)
	return output

func _pair(a)->Array:
	var ids=plan.pair.duplicate()
	for i in 2:
		if _legal(a,ids[i],true):continue
		ids[i]=-1
		for option in ([33,12,13] if i==0 else [38,0,45]):
			if _legal(a,option,true):
				ids[i]=option
				break
		if ids[i]<0:return []
	var near=_positions(a,ids[0],"near")
	var far=_positions(a,ids[1],"far")
	var best:=[]
	var best_score:=INF
	for relaxed in [false,true]:
		for left in near:
			for right in far:
				if not relaxed and (left.distance<150 or left.distance>210 or right.distance<225 or right.distance>320):continue
				if right.distance-left.distance<40 or left.p.distance_to(right.p)<110:continue
				if absf((left.p-a.player).angle_to(right.p-a.player))<PI/4.:continue
				var score:float=left.cost+right.cost
				if a.level==4:
					var dx1:float=left.p.x-a.player.x
					var dx2:float=right.p.x-a.player.x
					if dx1*dx2>=0:score+=150.
					if dx1>0:score+=60.
					if right.p.y>=a.player.y:score+=46.
				if score<best_score:
					best_score=score
					best=[[ids[0],left,"near"],[ids[1],right,"far"]]
		if not best.is_empty():return best
	return best

func _offer(a,second_try:=false)->bool:
	var pair:bool=not a.stage.boss and slot==plan.choice and Policy.CHOICES
	var list:=_pair(a) if pair and not second_try else []
	if pair and list.is_empty() and not second_try:return false
	if list.is_empty():
		var id:int=(0 if slot==0 else (33 if slot==1 else -1)) if a.level==5 else (-1 if a.stage.boss else plan.forced[slot])
		if not _legal(a,id,true):id=_choose(a)
		var sites=_positions(a,id,"")
		if sites.is_empty():return false
		list.append([id,sites[0],""])
	var end:float=a.elapsed+.6+14.
	if not a.stage.boss:
		if slot+1<plan.slots.size():end=minf(end,plan.slots[slot+1]/60.+.6)
		else:end=minf(end,a.stage.time)
	var entry={"slot":slot+1,"at":a.elapsed,"sides":list,"selected":"","fallback":"congestion" if second_try else ""}
	offers.append(entry)
	recent=[]
	for pick in list:
		var id:int=pick[0]
		var point:Vector2=pick[1].p
		var ttl:float=minf(end,a.stage.time-8.-2.1*int(a.buffs.has(21))) if id==24 and not a.boss else end
		a._spawn_item(id,point,true)
		var obj:Dictionary=a.items.back()
		obj.merge({"side":pick[2],"group_id":slot+1,"expires":ttl,"resolved":false})
		obj.ttl=ttl-a.elapsed
		obj.life_max=maxf(.01,obj.ttl-.6)
		recent.append(id)
	history.append(Book.TOOLS[list[0][0]].role)
	if history.size()>2:history.pop_front()
	if list.size()==2 and not hints.has("pair"):
		hints.pair=true
		a.announce("选一个，另一个会消失",2.6)
	elif slot==0:
		var lesson={1:"回头拿六边形",6:"让追兵跟着尾迹走",8:"进金圈后，滑动瞄准",9:"挡伤一次，失去本局无伤",11:"入网的彩点仍然危险",64:"出圈再回来，传到另一端"}
		if lesson.has(a.level):a.announce(lesson[a.level],2.6)
	if list[0][0]>=54:a.announce(Book.ITEMS[list[0][0]][1],2.5)
	return true

func step(a):
	if a.elapsed+.000001<due:return
	if a.stage.boss:
		if a.items.size()<3:
			if not _offer(a) and retries<4:
				due+=.3
				retries+=1
				return
		retries=0
		slot+=1
		due+=Tempo.BOSS_PERIOD[a.boss_id-1]
		return
	while slot<plan.slots.size() and a.elapsed+.000001>=due:
		if not _offer(a):
			if retries<4 and (slot+1>=plan.slots.size() or due+1.0<plan.slots[slot+1]/60.):
				retries+=1
				due+=.3
				return
			if not _offer(a,true):offers.append({"slot":slot+1,"at":a.elapsed,"sides":[],"selected":"","fallback":"blocked"})
		slot+=1
		retries=0
		due=plan.slots[slot]/60. if slot<plan.slots.size() else INF

func collected(a,item):
	for offer in offers:
		if offer.slot==item.get("group_id",-1):
			offer.selected=item.get("side","") if item.get("side","")!="" else "single"
			offer.time=a.elapsed-offer.at
			offer.hits=a.hits
			break
	if a.level==3 and item.id==45 and not hints.has("pin"):
		hints.pin=true
		a.announce("把追兵引回图钉",2.4)
	if item.id==22 and not a.stage.boss and slot<plan.slots.size() and plan.choice!=slot:
		due=maxf(a.elapsed+.1,due-1.2)

extends "res://scripts/pilot.gd"
## A second, deliberately simple reader of current on-paper cues. See
## duel_marks.gd for what is drawn. No lookahead into pending boss shots,
## room timelines, RNG, future drops, or the counter success predicates.
const CENTER := Vector2(200,310)


func _rail(a:Arena, source:Vector2) -> Vector2:
	# Send the carriage through the largest visible group in arm's reach.
	var best := -INF
	var target:Vector2 = a.player
	for d in a.dots:
		if d.warm>0 or d.kind not in [1,5] or d.has("formation"):continue
		var direction:=source.direction_to(d.p)
		var p:Vector2=(source+direction*source.distance_to(a.player)).clamp(MIN_POINT,MAX_POINT)
		var score:float=-a.player.distance_to(p)*.01
		for q in a.dots:
			if q.warm>0 or q.kind not in [1,5]:continue
			var candidate:Vector2=q.p+q.v*.3
			var along:=Geometry2D.get_closest_point_to_segment(candidate,source,source+direction*600)
			if along.distance_to(candidate)<24:score+=1.
		if score>best:
			target=p
			best=score
	return target


# Compare only the two already visible icons, with a short look at the
# crossing traffic. Value a clearing route when surrounded or shielded.
func _choice(a:Arena)->Vector2:
	var chosen:=Vector2.INF
	var best:=-INF
	for item in a.items:
		if item.get("side","") not in ["near","far"]:continue
		var dist:float=a.player.distance_to(item.p)
		var merit:float=-dist*.32
		var close:=0
		for d in a.dots:
			if d.warm>.38:continue
			var q:Vector2=d.p+d.v*.22
			var nearest:=Geometry2D.get_closest_point_to_segment(q,a.player,item.p)
			merit-=maxf(0.,18.+d.core-q.distance_to(nearest))*1.8
			if q.distance_squared_to(a.player)<110*110:close+=1
		if item.side=="far" and (close>=5 or a.buffs.has(33) or a.shield>0):merit+=53.
		if merit>best:
			best=merit
			chosen=item.p
	return chosen

func _goal(a:Arena) -> Vector2:
	if not a.boss and a.level>0 and a.level%5!=0:return _choice(a)
	if not a.boss or not a.boss.duel:return Vector2.INF
	var c=a.boss.duel
	if not c.active():return Vector2.INF
	var pts:Array=c.targets()
	var p:Vector2=a.player
	var face:Vector2=a.boss.position
	if c.state.has("gate"):
		# The two endpoints and arrow of the currently visible opening.
		var g:Dictionary=c.state.gate
		var mid:Vector2=(g.l+g.r)*.5
		var along:Vector2=g.n
		var depth:=along.dot(p-mid)
		var error:=absf((p-mid).cross(along))
		if error>maxf(18.,g.l.distance_to(g.r)*.35):return mid-along*41.
		if depth>0:return mid-along*44.
		return mid+along*54.
	if pts.is_empty():
		if c.id==3:return face+Vector2(0,145)
		return Vector2.INF
	var mark:Vector2=pts[0]
	if c.key==1 and c.aiming:
		# Slide into the dashed line, then use the base pilot's dash dodge.
		var dir:=face.direction_to(mark)
		return face+dir*maxf(92.,face.distance_to(mark)-45.)
	match c.id:
		2:
			# Cross to the opposite bubble target while the chevron is lit.
			if pts.size()==4 and not c.state.cross:return Vector2(pts[3].x,p.y)
		13:
			var side:float=signf(mark.x-face.x)
			return mark+Vector2(side*24,40)
		15:
			if pts.size()<2:return Vector2.INF
			var center:Vector2=(mark+pts[1])*.5
			var away:=CENTER.direction_to(center)
			return center+away*(55. if c.state.exit else -50.)
		23:
			if c.aiming:return _rail(a,mark)
			if pts.size()<2:return Vector2.INF
			var dir:=mark.direction_to(pts[1])
			var side:=signf((p-mark).dot(dir.orthogonal()))
			return p+dir.orthogonal()*(1. if side==0 else side)*62.
		51:
			if pts.size()==1 and c.aiming:return mark
			if pts.size()==1:return mark+mark.direction_to(CENTER)*86.
			if pts.size()==2:return Vector2(mark.x,340)
	return Vector2.INF


func _choose(a:Arena) -> Vector2:
	if a.buffs.has(24):return super._choose(a)
	if a.exit_open:return super._choose(a)
	var goal:=_goal(a)
	if not goal.is_finite():return super._choose(a)
	goal=goal.clamp(MIN_POINT,MAX_POINT)
	var p:Vector2=a.player
	var desired:=((goal-p-velocity*.046)/.15).limit_length(SPEED)
	var choices:=directions.duplicate()
	choices.append(desired)
	choices.append(super._choose(a))
	var best:=-INF
	var selected:=Vector2.ZERO
	for v in choices:
		var next:Vector2=(p+.06*velocity+v*.14).clamp(MIN_POINT,MAX_POINT)
		var score:float=-next.distance_to(goal)-.016*v.distance_to(velocity)
		if a.boss:score-=maxf(0.,a.boss.radius+a.hit_radius+21.-a.boss.position.distance_to(next))*8.
		for d in a.dots:
			if d.warm>.20 or p.distance_squared_to(d.p)>160.*160.:continue
			var e:Vector2=next-d.p-d.v*.20*a.pressure
			var from:Vector2=p-d.p
			var closest:=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,from,e)
			var gap:float=closest.length()-a.hit_radius-d.core
			score-=maxf(0.,20.-gap)*1.35 +maxf(0.,9.-gap)*6.+maxf(0.,4.-gap)*30.
			if score<best:break
		if score>best:
			best=score
			selected=v
	return selected

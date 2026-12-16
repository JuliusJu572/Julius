extends RefCounted
## One arena-local instance. The arena drives the clocks and submits actual
## input substeps. A scripted relocation starts a fresh stroke for all tools.
const Drafting := preload("res://game/drafting.gd")
const Fields := preload("res://game/control_fields.gd")
const F := preload("res://game/feedback.gd")
const DURATION := Drafting.DURATION
var fields := Fields.new()
var draft := Drafting.new()
var ghost := Vector2.INF
var ghost_angle := -PI/2
var ghost_track := []
var lamp := {}
var lit := false
var lamp_ready := false
var flame := Vector2.INF
var ice := Vector2.INF


func activate(a,id:int,p:Vector2,scale_t:float):
	if DURATION.has(id):
		draft.start(a,id,p,scale_t)
		return
	fields.activate(a,id,p)
	match id:
		6:flame=Vector2.INF
		7:
			if not a.pools.is_empty() and a.pools.back().kind==7:
				lamp=a.pools.back()
				lamp_ready=false
				lit=false
		8:_reset_ghost(a)
		9:ice=Vector2.INF
		29:a.tricks.aim_star(a)


func _reset_ghost(a):
	ghost_track.clear()
	ghost=Vector2.INF
	ghost_track.append([a.elapsed,a.player,a.angle])


func break_path(a):
	a.extra.break_path(a)
	if a.buffs.has(8):_reset_ghost(a)
	flame=Vector2.INF
	ice=Vector2.INF
	draft.reset_stroke(a)


func stroke(a):
	if draft.id>=0:draft.stroke(a)
	if a.buffs.has(45) or a.buffs.has(46):a.extra.stroke(a)
	if a.buffs.has(8):ghost_track.append([a.elapsed,a.player,a.angle])
	if a.buffs.has(10):
		for i in range(a.dots.size()-1,-1,-1):
			var d=a.dots[i]
			var q:=Geometry2D.get_closest_point_to_segment(d.p,a.anchor,a.player)
			if q.distance_squared_to(d.p)<81:a.destroy(i)
	if a.buffs.has(6) and (not flame.is_finite() or flame.distance_squared_to(a.player)>15*15):
		a.pool(a.player,19,4.5,6)
		flame=a.player
	if a.buffs.has(9) and (not ice.is_finite() or ice.distance_squared_to(a.player)>16*16):
		a.pool(a.player,22,1.15,9)
		ice=a.player
	if not lamp.is_empty():_lamp(a)


func _lamp(a):
	if lamp.t<=0:
		lamp={}
		return
	if lit:return
	var dist:float=lamp.p.distance_squared_to(a.player)
	if dist>82*82:lamp_ready=true
	if lamp_ready and dist<=48*48:
		lit=true
		Fields._pulse(a,lamp.p,92,F.AMBER)


func expire(a,id:int):
	if id==draft.id:draft.finish(a)
	if id==8:
		ghost_track.clear()
		ghost=Vector2.INF
	if id==28:a.tricks.close_ring(a)
	fields.expire(a,id)


func _ghost(a):
	# Keep corners and multiple samples sharing a timestamp in order. The
	# elapsed clock already excludes pause and hit stop.
	if ghost_track.is_empty() or ghost_track.back()[0]<a.elapsed:
		ghost_track.append([a.elapsed,a.player,a.angle])
	while not ghost_track.is_empty() and ghost_track.front()[0]<=a.elapsed-.80+.000001:
		var sample=ghost_track.pop_front()
		var start:Vector2=ghost if ghost.is_finite() else sample[1]
		ghost=sample[1]
		ghost_angle=sample[2]
		if start==ghost:continue
		for i in range(a.dots.size()-1,-1,-1):
			var d=a.dots[i]
			var near:=Geometry2D.get_closest_point_to_segment(d.p,start,ghost)
			if d.p.distance_squared_to(near)<=22*22:a.destroy(i)


func step(a,dt:float):
	fields.update(a,dt)
	if a.trails.has_frost:fields.slow_expiry=a.elapsed+.22
	if not lamp.is_empty():_lamp(a)
	if a.buffs.has(8):_ghost(a)
	if draft.id>=0 or draft.flash>0 or not draft.bands.is_empty():draft.step(a,dt)
	if a.buffs.has(19):
		var q:Vector2=a.extra.nearest(a,a.hunter)
		if not q.is_finite():
			q=(a.player+Vector2.from_angle(a.elapsed*2.)*53).clamp(Vector2(12,12),Vector2(388,608))
			if q.distance_squared_to(a.player)<32*32:q=a.player.move_toward(Vector2(200,310),53)
		a.hunter=a.hunter.move_toward(q,dt*318)


func draw(a):
	fields.draw(a)
	draft.draw(a)
	if not lamp.is_empty() and not lit:
		a.ring(lamp.p,92,Color(F.AMBER,.78 if lamp_ready else .3),1.65)
		if lamp_ready:
			for i in 6:
				var v:=Vector2.from_angle(i*PI/3.)
				var tip:Vector2=lamp.p+v*48
				a.path([tip+v*6+v.orthogonal()*4,tip,tip+v*6-v.orthogonal()*4],F.AMBER,2)
	if ghost.is_finite():
		a.draw_set_transform(ghost,ghost_angle)
		var pts:=[Vector2(14,0),Vector2(-11,-10),Vector2(-6,0),Vector2(-11,10),Vector2(14,0)]
		for i in 4:a.draw_dashed_line(pts[i],pts[i+1],F.VIOLET,2.4,4.,true,true)
		a.draw_set_transform(Vector2.ZERO)
	if a.buffs.has(17):
		var q:Vector2=a.history.front() if not a.history.is_empty() else Vector2(200,390)
		a.ring(q,10,Color(F.VIOLET,.55),1.6)
		a.draw_arc(q,15,-PI/2,PI/2,15,F.VIOLET,2,true)
		a.poly([q+Vector2(-6,15),q+Vector2(2,10),q+Vector2(2,20)],F.VIOLET)
	if a.buffs.has(21):
		var p:Vector2=a.player+Vector2(22 if a.player.x<350 else -22,19 if a.player.y<580 else -19)
		for i in 2:a.box(Rect2(p+Vector2(i*4,i*4)-Vector2(7,9),Vector2(11,14)),Color.WHITE,2,2,F.BLUE)
	for item in a.items:
		var p:Vector2=item.p
		if item.id<0:continue
		if a.buffs.has(21) and preload("res://game/routes.gd").TOOLS[item.id].copy:a.ring(p,21,F.BLUE,1.9)
		match item.id:
			1:
				for i in 4:
					var v:=Vector2.from_angle(PI/2*i)
					a.line(p+v*20,p+v*33,Color(F.BLUE,.66),2.1)
			38:a.draw_dashed_line(p,Vector2(p.x,620),Color(F.BLUE,.38),1.6,7,true,true)
			44:
				var v:=Vector2.from_angle(a.angle)
				for side in [-1.,1.]:
					var tip:Vector2=p+v*34+v.orthogonal()*side*5.
					a.poly([tip+v*5,tip-v*5+v.orthogonal()*3,tip-v*5-v.orthogonal()*3],F.VIOLET if side<0 else F.ICE)

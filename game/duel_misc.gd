extends RefCounted
## Reflections, projected echoes and linked projectile pairs.
const Rhythm:=preload("res://game/duel_rhythm.gd")
const Path:=preload("res://game/duel_path.gd")
const MID:=Vector2(200,310)
const AIM:=[5,6,9,11,12,17,21,25,29,31,32,35,36,39,40,42,44,46,47,49]
const PAIRED:=[11,31,36,46]

static func _aim(c,p:Vector2)->Vector2:
	var s=c.state
	var dir:Vector2=c.origin.direction_to(p)
	match c.id:
		5:
			var impact:Vector2=c.b._inside(p+dir*118.)
			return impact+dir.rotated(-PI*.5-.45)*66.
		6:return c.b._inside(p+(p-c.first).limit_length(128)*(.95 if c.quick else .68))
		9,25,32:return s.edge+Vector2.DOWN*(p.y-s.vane.y)
		12:return p
		17:return Vector2(clampf(p.x,104,296),s.vane.y)
		21:return 2*MID-p
		29:return p
		42:return c.b._inside(p+dir*118.)
		49:return c.origin+dir*(119. if c.quick else 153.)
	return p

static func prepare(c)->float:
	if c.id not in AIM:return 0.
	var s=c.state
	var p:Vector2=c.first
	var side:float=1. if p.x<=210 else -1.
	if c.quick and p.x>100 and p.x<300:side=-side
	var v:Vector2=(p+Vector2(66*side,0)).clamp(Vector2(57,75),Vector2(343,543))
	var target:=v
	var dt:=1.10
	var timeout:=3.75
	s.side=side
	s.vane=v
	s.accept=false
	s.ready=false
	match c.id:
		5:
			s.vane=Vector2(200+side*46,298)
			target=_aim(c,s.vane).clamp(Vector2(29,29),Vector2(371,591))
		6:target=_aim(c,v)
		9,25,32:
			var x:=396. if c.origin.x>200 else 4.
			if c.quick:x=400-x
			s.vane=Vector2(p.x,p.y+(-62 if p.y>310 else 62))
			s.edge=Vector2(x,clampf(c.origin.y+10.,55.,533.))
			target=s.edge
			timeout=6.95
		11,31,36,46:
			# Meet at the moving contour, not at the drawn crossing of two rays.
			var bias:float=-1. if c.quick else 1.
			s.vane=Vector2(200+side*44,327)
			target=s.vane
			if c.id==36:target=Vector2(200+side*38,307)
			if c.id==31:target=c.b._inside(c.origin+Vector2(35*bias,146))
			if c.id==46:target=Vector2(163 if c.quick else 237,256)
			s.vane=target
			timeout=5.68
		12:
			var prior:Vector2=c.b._last_target
			target=c.b._inside(prior+Vector2(54 if prior.x<210 else -54,-51))
			s.vane=target
		17:
			s.vane=Vector2(200+side*(91 if c.quick else 56),clampf(p.y,160.,458.))
			target=s.vane
		21:target=2*MID-v
		29:
			# The first line locks immediately. The opposing anchor remains
			# live until the second line captures the player's new position.
			side=1. if p.x<=200 else -1.
			s.side=side
			s.crossed=false
			s.vane=Vector2(200+side*69,310+side*(72 if c.quick else -72))
			s.source=Vector2(345,120) if not c.quick else Vector2(55,120)
			s.initial=c.first
			s.anchor=2*MID-s.vane
			target=s.vane
		35:
			target=c.b._inside(c.origin+Vector2(87 if c.origin.x<200 else -87,19 if c.quick else 95))
			s.vane=target
			dt=1.5
		39:
			s.vane=Vector2(200+side*31,275)
			target=c.b._inside(_aim(c,s.vane)+c.origin.direction_to(s.vane)*118.)+Vector2(64*side,-57)
			timeout=4.8
		40:
			target=c.b._inside(c.b._last_target+Vector2(57*side,54 if c.quick else -54))
			s.vane=target
			dt=1.55
		42:
			target=_aim(c,v).lerp(c.b._inside(c.b._last_target),.72 if c.quick else .46)
			timeout=5.15
		44:
			target=MID
			s.vane=MID
			timeout=5.48
		47:
			s.vane=c.b._inside(Vector2(200+54*side,381))
			target=s.vane
			timeout=4.2
		49:
			target=_aim(c,v)
			timeout=3.9
	s.target=target
	c.offer([target] if c.id!=29 else [target,s.anchor],timeout)
	return dt

static func _pair(c):
	var b=c.b
	var s=c.state
	var prior:Vector2=s.target
	var follow:Vector2=c.lock
	var j:int={11:7,31:4,36:6,46:13}[c.id]
	var i:int={11:0,31:1,36:0,46:0 if c.quick else 6}[c.id]
	var l=b._pulses[i]
	var r=b._pulses[j]
	if c.id==31 and l.at>r.at:
		var hold=l
		l=r
		r=hold
	if c.id==11 and c.quick:
		var hold=l
		l=r
		r=hold
	if c.id==31:
		l.point=c.origin+Vector2(-16,-5)
		r.point=c.origin+Vector2(16,-5)
	if c.id==46:r.point=c.origin
	var delta:=.54
	if c.id==31:delta=.31 if c.quick else .65
	if c.id==36:delta=.42
	var duration:=maxf(1.46,maxf(prior.distance_to(l.point)/126.,follow.distance_to(r.point)/155.+delta))
	var span:float=duration*c.a.pressure
	if c.id==46:
		var sibling=b._pulses[6 if c.quick else 0]
		sibling.role="other_bubble"
		sibling.at=c.notice
		sibling.velocity=sibling.point.direction_to(Vector2(400-prior.x,prior.y))*l.velocity.length()
		l.role="agent"
	else:c.watch(l,"agent")
	c.watch(r,"reply")
	l.at=c.notice
	r.at=c.notice+delta
	l.velocity=(prior-l.point)/span
	r.velocity=(follow-r.point)/(span-delta*c.a.pressure)
	l.kind=0
	r.kind=0
	if c.id==36 or c.id==31 or c.id==46:
		# Retain Arena's real homing, then let go. No correction to the
		# position or velocity at release. Players can still pull it wide.
		var chaser=l if c.id==36 else r
		chaser.kind=1
		chaser.curve={"type":"release","duration":.22 if c.quick else .35,"clock":0.}
	s.release=c.notice+delta
	s.accept=c.aim_move.length()>=18.
	c.window.end=maxf(c.window.end,c.elapsed+c.notice+duration+.34)

static func lock(c):
	if c.id not in AIM:
		Rhythm.lock(c)
		return
	var b=c.b
	var s=c.state
	var t:float=c.notice
	var aim:Vector2=_aim(c,c.lock)
	var l:Vector2=c.lock
	var heading:Vector2=c.origin.direction_to(l)
	s.accept=c.aim_move.length()>=18.
	s.aim=aim
	s.lead=t
	s.hits={}
	s.bounced=false
	match c.id:
		5:
			var shot=b._pulses[0]
			c.watch(shot,"spark")
			for i in range(3,6):
				b._pulses[i].secondary=true
				b._pulses[i].at+=.91
		6:
			var line:Vector2=b._pulses[2].point
			var angle:float=b._focus.angle_to_point(line)-aim.angle_to_point(line)
			b._focus=aim
			for shot in b._pulses:shot.velocity=shot.velocity.rotated(-angle)
			s.accept=s.accept and aim.distance_to(s.target)<=26.
		9,25,32:
			var shot=b._pulses[{9:5,25:3,32:0}[c.id]]
			shot.point=c.origin
			shot.at=t
			shot.kind=2
			c.watch(shot,"refract")
			shot.velocity=c.origin.direction_to(aim)*161.
			s.start=shot.velocity
			if c.id==25:
				# A reflected path returns to a mark 60 units from the wall.
				s.target=Vector2(64 if s.edge.x<200 else 336,s.edge.y+4.)
				c.marks.append(s.target)
				for j in [0,6]:
					b._pulses[j].at=t+2.83
					b._pulses[j].secondary=true
			if c.id==9:c.marks.append(c.origin)
		11,31,36,46:_pair(c)
		12:
			var shot=b._pulses[7]
			c.watch(shot,"shadow")
			var pivot:Vector2=shot.point
			var delta:float=shot.velocity.angle_to(pivot.direction_to(l))
			for i in range(5,10):
				b._pulses[i].velocity=b._pulses[i].velocity.rotated(delta)
				if i!=7:
					b._pulses[i].secondary=true
					b._pulses[i].at+=1.97
			c.window.end=maxf(c.window.end,c.elapsed+t+4.15)
		17:
			s.accept=s.accept and absf(s.target.x-aim.x)<18.
			for i in [0,1,2,6,7,8]:b._pulses[i].secondary=true
		21:
			s.accept=s.accept and aim.distance_to(s.target)<24.
			for j in range(4,8):
				var shot=b._pulses[j]
				shot.velocity=shot.velocity.rotated(shot.point.direction_to(c.lock).angle_to(shot.point.direction_to(aim)))
		29:
			s.accept=s.accept and s.crossed and (l.x-200)*s.side>0
			var dir:float=s.source.angle_to_point(s.initial)
			for i in 7:
				b._pulses[i].point=s.source
				b._pulses[i].velocity=Vector2.from_angle(dir+(i-3)*.245)*b._pulses[i].velocity.length()
			for i in range(7,14):b._pulses[i].point=2*MID-s.source
			var origin:Vector2=b._pulses[7].point
			var delta:float=b._pulses[10].velocity.angle_to(origin.direction_to(l))
			for i in range(7,14):
				b._pulses[i].velocity=b._pulses[i].velocity.rotated(delta)
				if i!=10:
					b._pulses[i].secondary=true
					b._pulses[i].at+=2.31
			c.watch(b._pulses[10],"shadow")
			c.window.end=c.elapsed+5.65
		35,40:
			b._focus=l
			for j in b._pulses.size():
				if j<(5 if c.id==35 else 9):b._pulses[j].point=l
				else:b._pulses[j].secondary=true
			s.accept=s.accept and l.distance_to(s.target)<=(20 if c.id==35 else 24)
		39:
			var shot=b._pulses[1]
			c.watch(shot,"kite")
			shot.velocity=shot.point.direction_to(s.target).rotated(.48*s.side)*119.
		42:
			var ret=b._dashes[1]
			s.line=ret.a
			s.end=ret.b
			s.lead=ret.at
		44:
			for i in 4:
				var shot=b._pulses[i]
				shot.role="corner"+str(i)
				shot.at=t+(.25 if (i%2==0)!=c.quick else 0.)
				shot.velocity=shot.point.direction_to(l)*112.
			for j in range(4,14):b._pulses[j].at=t+2.43
		47:
			for i in 4:
				var shot=b._pulses[i]
				shot.role="horde"+str(i)
				shot.velocity=heading.rotated((i-1.5)*.19)*117.
				if i==0 or i==3:
					shot.secondary=true
					shot.at=b._dashes[0].at+.69
			b._dashes[0].at=t+.93
			s.lead=b._dashes[0].at
		49:
			var dash=b._dashes[0]
			dash.b=b._inside(aim)
			dash.duration=maxf(.35,dash.a.distance_to(dash.b)/485.)
			s.lead=t+dash.duration
			s.land=dash.b
			for shot in b._pulses:
				shot.at=s.lead+.19
				if c.quick:
					shot.point=b._inside(c.origin+shot.velocity.normalized()*119)
					shot.velocity=-shot.velocity

static func update(c):
	if not c.active() or c.aiming or c.id not in AIM:return
	var s=c.state
	var t:float=c.b._round_time
	if t+.000001<s.lead:return
	var away:bool=c.motion.length()>=32 and c.a.player.distance_to(c.lock)>=32
	if c.id in [6,17,21,35,40]:
		if c.id==6:away=away and c.motion.dot(c.aim_move)<0
		if c.id==17:away=away and absf(c.motion.x)>=32.
		if c.id==40:away=away and c.a.player.distance_to(c.b._focus)>59.
		if s.accept and away:c.win(s.target)
		else:c.cancel("missed_lock")
	if c.id==49 and s.accept and away and s.land.distance_to(s.target)<=22:c.win(s.land)

static func stroke(c,p:Vector2,q:Vector2):
	if c.id not in AIM:
		if not c.aiming:Rhythm.stroke(c,p,q)
	elif c.id==29 and c.aiming and (p.x-200)*c.state.side<=0 and (q.x-200)*c.state.side>0:
		c.state.crossed=true

static func resolve(c):
	if c.id not in AIM:
		Rhythm.resolve(c)
		return
	var s=c.state
	var t:float=c.b._round_time
	if t<s.lead:return
	var away:bool=c.motion.length()>=32 and c.a.player.distance_to(c.lock)>=32
	if c.id in PAIRED:
		var l:Dictionary=c.actor("agent")
		var r:Dictionary=c.actor("reply")
		var alt:Dictionary=c.actor("other_bubble") if c.id==46 else {}
		if l.is_empty() and alt.is_empty() or (r.is_empty() and t+.000001>=s.release):
			c.cancel("lost_actor")
		elif s.accept and not r.is_empty():
			for counterpart in [l,alt]:
				if not counterpart.is_empty() and Path.meet(counterpart,r,18.):
					c.win((counterpart.p+r.p)*.5)
					break
	elif c.id in [9,25,32]:
		var beam:Dictionary=c.actor("refract")
		if beam.is_empty():
			c.cancel("lost_reflection")
			return
		if not s.bounced and beam.v.y*s.start.y<0:
			c.cancel("wrong_wall")
			return
		if not s.bounced and beam.v.x*s.start.x<0:
			s.bounced=true
			s.touch=beam.p
		if not s.bounced or not s.accept:return
		if c.id==32 and s.touch.distance_to(s.target)<=25 and absf(c.a.player.x-s.edge.x)>=52 and away:
			c.win(s.target)
		elif c.id==9 and c.distance(c.origin,beam.boss_prev,beam.p)<=52:c.win(beam.p)
		elif c.id==25 and c.distance(s.target,beam.boss_prev,beam.p)<=22:c.win(beam.p)
	elif c.id in [5,12,29,39]:
		var tag: String={5:"spark",12:"shadow",29:"shadow",39:"kite"}[c.id]
		var d:Dictionary=c.actor(tag)
		if d.is_empty():
			if c.b._pulses.all(func(pulse):return pulse.role!=tag):c.cancel("lost_actor")
			return
		if s.accept and away and c.distance(s.target,d.boss_prev,d.p)<=(18 if c.id==39 else 20):
			c.win(s.target)
	elif c.id==42:
		if s.accept and away and c.distance(c.a.player,s.line,s.end)>=c.b.radius+10 and c.distance(s.target,c.last_pos,c.b.position)<=23:
			c.win(s.target)
	elif c.id==44:
		for i in 4:
			var d:Dictionary=c.actor("corner"+str(i))
			if d.is_empty():continue
			if c.distance(MID,d.boss_prev,d.p)<=34:s.hits[d.entity_id]=true
		if s.hits.size()>=2 and away and c.a.player.distance_to(MID)>65 and s.accept:c.win(MID)
	elif c.id==47:
		for i in [1,2]:
			var d:Dictionary=c.actor("horde"+str(i))
			if d.is_empty():continue
			if Path.meet(d,{"boss_prev":c.last_pos,"p":c.b.position},c.b.radius+d.core):
				s.hits[d.entity_id]=true
				c.erase(d)
		if s.hits.size()>=2 and away and s.accept:c.win(c.b.position)

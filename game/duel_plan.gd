extends RefCounted
## Seven teaching encounters. Every special projectile replaces a shot.
const Path=preload("res://game/duel_path.gd")
const Other=preload("res://game/duel_misc.gd")
const MID:=Vector2(200,310)

static func prepare(c)->float:
	if c.id==51:
		match c.b._phase:
			0:
				if c.memory.is_finite():
					c.offer([c.memory],3.25,"把脚印留在折痕上","C")
					return 1.15
			1: c.notice=1.05
			2: c.notice=1.05
		return 0.
	if c.id==15:c.notice=1.
	if not c.selected:return 0.
	match c.id:
		2:
			c.notice=.9
		23:
			c.notice=.95
			var side:float=-1. if c.quick else 1.
			var entrance:=Vector2(200-145*side,120)
			if c.a.dots.any(c.ordinary):
				c.offer([entrance,c.first],5.4)
				return .95
		3,13,15:pass
		_:return Other.prepare(c)
	return 0.

static func shoot(c,src:Vector2,v:Vector2,delay:float,role:String,kind:=0):
	c.b._shot(src,v.angle(),v.length(),kind,delay)
	var shot=c.b._pulses.back()
	shot.at=c.notice+delay
	shot.role=role
	return shot

static func _bubble_speed(r:Vector2,x:Vector2,dx:float,span:float,delay:float)->float:
	var k:=160./(160+maxf(0,dx))
	return x.distance_to(r)*k/maxf(.2,span*k-delay)

static func _bubble_route(c,dir:float)->Array:
	# Sample one reachable B before offering. For projected locks A and B
	# both rays meet at fraction 160/(160+|A-B|) of the vertical depth.
	var ax:=clampf(c.lock.x,30.,370.)
	var delay:float=c.state.delay*c.a.pressure
	for shift in [64.,54.,43.]:
		var bx:float=ax-shift*dir
		if bx<30. or bx>370. or absf(c.lock.x-bx)<42:continue
		var center:=Vector2(clampf((ax+bx)*.5,92,308),clampf(c.origin.y+17.,90.,225.))
		var l:=center-Vector2.RIGHT*80*dir
		var r:=center+Vector2.RIGHT*80*dir
		var a:=Vector2(ax,center.y+156.)
		var b:=Vector2(bx,a.y)
		for span in [2.55,2.69,2.77,2.85,2.95,3.07]:
			var slow:float=a.distance_to(l)/span
			var fast:=_bubble_speed(r,b,shift,span,delay)
			if slow>=60. and fast>slow and fast<=160.:
				c.state.span=span
				c.state.dir=dir
				return [l,a,r,b]
	return []

static func _bubbles(c):
	c.state.delay=.60 if c.quick else .75
	var dir:= -1. if c.quick else 1.
	var route:=_bubble_route(c,dir)
	if route.is_empty():route=_bubble_route(c,-dir)
	if route.is_empty():
		c.state.retry=true
		return
	c.offer(route,4.1)
	c.state.accept=false
	c.state.cross=false
	for n in 2:c.b._pulses.pop_back()
	shoot(c,route[0],(route[1]-route[0])/c.state.span,0.,"bubble_a")

static func _second_bubble(c):
	if not c.state.has("cross") or c.state.cross or c.b._round_time+.000001<c.state.delay:return
	c.state.cross=true
	var r:Vector2=c.marks[2]
	var x:=Vector2(clampf(c.a.player.x,30,370),c.marks[1].y)
	c.marks[3]=x
	var dx:float=(c.marks[1].x-x.x)*c.state.dir
	var speed:=_bubble_speed(r,x,dx,c.state.span,c.state.delay*c.a.pressure)
	shoot(c,r,r.direction_to(x)*clampf(speed,60,160),c.state.delay,"bubble_b")
	c.state.accept=(c.lock.x-c.a.player.x)*c.state.dir>=42 and absf(c.motion.x)>=42

static func resolve_bubbles(c,hits:Array):
	var pair:Array=[]
	if c.valid():pair=_paired(c,"bubble_a","bubble_b",c.notice+c.state.delay)
	var pilot_time:=INF
	var first_hit:Dictionary={}
	for d in hits:
		if not c.a.dots.has(d):continue
		var f:float=c.a._entry(d.boss_prev,d.p,c.a.player,c.a.hit_radius+d.core)
		if f<pilot_time:
			pilot_time=f
			first_hit=d
	if c.enabled and not pair.is_empty() and c.state.accept and Path.meet(pair[0],pair[1],22):
		var moment:float=c.a._entry(pair[0].boss_prev-pair[1].boss_prev,pair[0].p-pair[1].p,Vector2.ZERO,22.)
		if moment+.000001<pilot_time:
			var center:Vector2=(pair[0].boss_prev+pair[1].boss_prev).lerp(pair[0].p+pair[1].p,moment)*.5
			c.state.erase("endpoints")
			c.erase(pair[0])
			c.erase(pair[1])
			c.win(center)
			return
	if not first_hit.is_empty():
		c.a._hurt(first_hit.p,first_hit.col,first_hit)

static func _tears(c):
	var n:=2 if c.quick else 1
	c.offer([],4.1)
	for j in 4:
		for side in 2:
			var shot=c.b._pulses[2*j+side]
			var direction:=1. if side else -1.
			var outward:=((3-j) if c.quick else j)
			shot.velocity=Vector2(direction*(13. if j==n else 32.+outward*16),87.+j*2.)
			if j==n:
				shot.role="tear"+str(side)
				c.state.last_tear=shot.at
	c.state.gate_until=INF

static func _iris(c):
	c.b._pulses.clear()
	var angle:=PI*.5+(.94 if c.quick else -.40)*(-1. if c.turn%4==0 else 1.)
	var skipped:=2 if c.quick else 1
	var half:float=TAU/10*(1+skipped)*.5
	for j in 10-skipped:
		var r:=Vector2.from_angle(angle+half+TAU*j/10)*Vector2(184,282)
		var shot=shoot(c,MID+r,-r*.56/1.45,0.,"iris"+str(j))
		shot.curve={"type":"iris","radius":r,"t":0.}
	c.state.exit=false
	c.state.rim="iris"+str(9-skipped)
	var pts:=[c.b._pulses[0].point,c.b._pulses.back().point]
	c.offer(pts,4.34,"从缺口出去，再原路回来","S")
	c.b._active_until=c.notice+2.87

static func _magnet(c):
	var sign_x:=1. if c.origin.x<=200 else -1.
	var p:Vector2=c.origin+Vector2.RIGHT*(c.b.radius+58)*sign_x
	if p.y<77:p.y=77
	var pool:Array=c.a.dots.filter(c.ordinary)
	pool.sort_custom(func(l,r):
		var dl:float=l.p.distance_squared_to(p)
		var dr:float=r.p.distance_squared_to(p)
		return dl<dr if dl!=dr else l.entity_id<r.entity_id)
	c.offer([p],4.6 if c.quick else 2.30)
	c.state.pole=0
	c.state.passed=false
	c.state.pulled=false
	c.state.touched=false
	c.state.timer=c.elapsed
	if pool.is_empty():
		for j in 2:
			var s=c.b._pulses[j]
			s.point=p+Vector2(42*(-1 if j==0 else 1),84)
			s.velocity=s.point.direction_to(p)*70
			s.at=c.notice
			s.role="iron"+str(j)
	else:
		for j in mini(3,pool.size()):
			var d:Dictionary=pool[j]
			c.actors["iron"+str(j)]=d
			c.window.participants.append(d.entity_id)
			d.boss_prev=d.p

static func _pull(c):
	var t:float=c.elapsed-c.state.timer
	var p:Vector2=c.marks[0]
	if t>=1.4 and t<2.3 and c.state.passed:
		for i in 3:
			var d:Dictionary=c.actor("iron"+str(i))
			if d.is_empty() or d.p.distance_to(p)>76:continue
			d.p=d.p.move_toward(p,72.*c.delta)
			c.state.pulled=true
			if d.p.distance_to(p)<=18:
				c.erase(d)
				if not c.state.touched and c.active():
					c.state.touched=true
					c.win(p)
	elif c.quick and t>=2.3 and c.state.pole==0:
		var other:Vector2=2*c.origin-p
		if other.x<46 or other.x>354:other=p
		c.marks[0]=other
		c.state.pole=1
		c.moved=0.
		c.state.timer=c.elapsed
		c.state.passed=false

static func _train(c):
	if not c.state.has("train"):
		c.state.train=[]
		c.state.cleared=0
		c.state.ready=false
	c.b._pulses.clear()
	var src:Vector2=c.marks[0]
	c.marks[1]=src+src.direction_to(c.lock)*750.
	for j in 3:
		shoot(c,src,src.direction_to(c.lock)*164.,.17*j,"car"+str(j))
		var side:=Vector2(400-src.x,src.y)
		shoot(c,side,side.direction_to(c.lock)*129.,1.17+.17*j,("tail"+str(j)) if c.quick else "")
	c.state.delay=1.17

static func _board(c):
	if c.state.ready or c.b._round_time+.00001<c.notice:return
	c.state.ready=true
	for d in c.a.dots:
		if c.ordinary(d):
			c.state.train.append(d)
			c.window.participants.append(d.entity_id)
			d.boss_prev=d.p

static func _cars(c):
	for j in (6 if c.quick else 3):
		var car:Dictionary=c.actor(("car" if j<3 else "tail")+str(j%3))
		if car.is_empty():continue
		for d in c.state.train.duplicate():
			if c.state.cleared>=8:break
			if not c.a.dots.has(d) or not c.ordinary(d):
				c.state.train.erase(d)
				continue
			if Path.meet(car,d,d.core+car.core+6):
				c.erase(d)
				c.state.train.erase(d)
				c.state.cleared+=1
	for d in c.state.train:d.boss_prev=d.p
	var clear:bool=c.distance(c.a.player,c.marks[0],c.marks[1])>=32
	if c.quick and c.b._round_time>=c.notice+c.state.delay:
		var src:=Vector2(400-c.marks[0].x,c.marks[0].y)
		clear=clear and c.distance(c.a.player,src,src+src.direction_to(c.lock)*750.)>=32
	if c.active() and c.state.cleared>=2 and c.motion.length()>=32 and clear:
		c.win(c.a.player)

static func _final(c):
	var b=c.b
	match b._phase:
		0:
			var past:Vector2=c.lock if c.active() else b._inside(b._history[0])
			b._focus=past
			for j in 10:b._pulses[j].point=past
			c.memory=past.clamp(Vector2(55,55),Vector2(345,565))
		1:
			b._pulses.clear()
			b._dashes.resize(1)
			c.state.turnover=b._dashes[0].at+b._dashes[0].duration
		2:
			b._pulses.clear()
			var x1:=98. if c.phase_turn%2 else 302.
			var x2:=400.-x1
			c.state.order=c.phase_turn%2==0
			for i in 2:
				var x:=x1 if i==0 else x2
				var down:bool=(i==0)!=c.state.order
				var y:=25. if down else 595.
				var dy:=128. if down else -126.
				var gap:=52. if c.phase_turn==1 else 42.
				for sign_x in [-1,1]:
					for j in 4:
						var px:float=x+sign_x*(gap+43*j)
						if px<10 or px>390:continue
						shoot(c,Vector2(px,y),Vector2(0,dy),i*.9,"pass%d_%d"%[i,sign_x] if j==0 else "")
			c.offer([Vector2(x1,592 if c.state.order else 28),Vector2(x2,28 if c.state.order else 592)],5.7,"连穿两道闸门","P")
			c.state.step=0
			var past:Vector2=b._inside(b._history[0])
			for i in 5:shoot(c,past,Vector2.from_angle(TAU*i/5)*101.,1.76,"")

static func lock(c):
	if c.id==51:
		_final(c)
		return
	if c.id==15:
		_iris(c)
		return
	if not c.selected:return
	match c.id:
		2:_bubbles(c)
		3:_tears(c)
		13:_magnet(c)
		23:
			if c.active():_train(c)
		_:Other.lock(c)

static func update(c):
	if c.id==51:
		if c.key==1:return
		if c.b._phase==0 and c.active() and c.b._round_time>=c.notice:
			if c.lock.distance_to(c.marks[0])<=26 and c.motion.length()>=40 and c.a.player.distance_to(c.lock)>=40:
				c.win(c.lock)
			else:c.cancel("missed_print")
		elif c.b._phase==1 and c.b._round_time>=c.state.turnover and c.b._dashes.is_empty():
			c.key=1
			c.first=c.a.player
			c.aim_move=Vector2.ZERO
			c.origin=c.b.position
			c.aiming_time=1.10
			c._crease()
			c.b._round_time=-c.aiming_time
			c.b._new_round=INF
			c.aiming=true
		return
	if c.id==2:_second_bubble(c)
	elif c.id==23 and c.state.has("train"):_board(c)
	elif c.id!=1:Other.update(c)

static func stroke(c,p:Vector2,q:Vector2):
	match c.id:
		3:
			if Path.pass_gate(c,p,q):c.win(q)
		13:
			if c.elapsed-c.state.timer<1.4 and c.moved>=14 and c.distance(c.marks[0],p,q)<=76:
				c.state.passed=true
		15:
			if Path.pass_gate(c,p,q):
				if c.state.exit:c.win(q)
				else:c.state.exit=true
		51:
			if c.b._phase==2 and Path.pass_gate(c,p,q):
				if c.state.step==1:c.win(q)
				else:c.state.step=1
		_:Other.stroke(c,p,q)

static func _paired(c,left:String,right:String,when:float)->Array:
	var l:Dictionary=c.actor(left)
	var r:Dictionary=c.actor(right)
	if l.is_empty() or r.is_empty():
		# The first bubble can already have been popped before its partner
		# leaves. A missing actor never gets a grace frame over a marked gap.
		if c.b._round_time+.000001>=when or (l.is_empty() and c.actors.has(left)) or (r.is_empty() and c.actors.has(right)):
			c.cancel("lost_actor")
		return []
	c.state.endpoints=[l,r]
	return [l,r]

static func resolve(c):
	if c.aiming or c.key==1:return
	match c.id:
		2:resolve_bubbles(c,[])
		3:
			var pair:=_paired(c,"tear0","tear1",c.state.last_tear)
			if pair.is_empty():return
			var l=pair[0]
			var r=pair[1]
			if minf(l.v.y,r.v.y)<=0 or minf(l.p.distance_to(c.origin),r.p.distance_to(c.origin))<=c.b.radius+32:return
			var pad:Vector2=Vector2.RIGHT*(c.a.hit_radius+l.core+1.)
			if Path.open(c,l.p+pad,r.p-pad,Vector2.UP,42,104):
				if c.state.gate_until==INF:c.state.gate_until=c.elapsed+.85
			if c.elapsed>=c.state.gate_until:c.cancel("gate_closed")
		13:_pull(c)
		15:
			var ends:=_paired(c,"iris0",c.state.rim,c.notice)
			if ends.is_empty():return
			var age:float=ends[0].boss_curve.t
			if absf(age-ends[1].boss_curve.t)>.05 or age>=2.32:
				c.cancel("gate_closed")
				return
			var l:Vector2=ends[0].p
			var r:Vector2=ends[1].p
			var n:Vector2=l.direction_to(r).orthogonal()
			if n.dot((l+r)*.5-MID)<0:n=-n
			var pad:Vector2=l.direction_to(r)*(ends[0].core+c.a.hit_radius+2.)
			if c.state.exit!=(age>=1.45):
				c.state.erase("gate")
				if age>=1.45:c.cancel("missed_exit")
			else:Path.open(c,l+pad,r-pad,-n if c.state.exit else n)
		23:_cars(c)
		51:
			if c.b._phase!=2:return
			var i:int=c.state.step
			var pair:=_paired(c,"pass%d_-1"%i,"pass%d_1"%i,c.notice+i*.9)
			if pair.size()==2:
				Path.open(c,pair[0].p+Vector2(8,0),pair[1].p-Vector2(8,0),Vector2.UP if (i==0)!=c.state.order else Vector2.DOWN)
		_:Other.resolve(c)

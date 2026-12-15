extends RefCounted
## Passage and beat mechanics. A bracket always references an opening on
## this turn, never a corresponding index in a later wave.
const Path=preload("res://game/duel_path.gd")
const MID:=Vector2(200,310)

static func _bar(c,m:Vector2,n:Vector2,width:float):
	var r:=n.orthogonal()*width*.5
	var anchors:Array=c.marks.duplicate()
	Path.open(c,m-r,m+r,n)
	c.marks.assign(anchors)

static func _twins(c,p:Vector2,q:Vector2,at:float,duration:float=1.6):
	c.state.opens=at
	c.state.step=0
	c.state.n=Vector2.UP
	c.offer([p,q],at+duration+.03)

static func _paired(c,point:Vector2,normal:Vector2,width:float,delay:float,speed:float,tag:String):
	for side in [-1.,1.]:
		c.b._shot(point+normal.orthogonal()*width*.5*side,normal.angle(),speed,0,delay)
		var shot=c.b._pulses.back()
		shot.at=c.notice+delay
		shot.role=tag+("L" if side<0 else "R")

static func _split_wave(c,angle:float,delay:float,speed:float,name:String):
	for j in range(1,8):
		c.b._shot(c.origin,angle+j*TAU/8,speed,0,delay)
		var shot=c.b._pulses.back()
		shot.at=c.notice+delay
		if j==1:shot.role=name+"L"
		if j==7:shot.role=name+"R"

static func lock(c):
	var b=c.b
	var p:Vector2=c.origin
	var side:float=-1. if c.quick else 1.
	var t:float=c.notice
	var dir:Vector2=p.direction_to(c.lock)
	c.state.step=0
	c.state.opens=t
	c.state.n=Vector2.UP
	match c.id:
		4:
			var out=b._dashes[0]
			var back=b._dashes[1]
			var normal:Vector2=out.a.direction_to(out.b).orthogonal()
			var center:Vector2=out.a.lerp(out.b,.50)
			if c.quick:
				# A vertical return runs through the marked ear pair.
				center.x=out.b.x
				back.b=Vector2(out.b.x,clampf(out.a.y,55.,565.))
				normal=Vector2.RIGHT
			c.state.mid=center
			c.state.n=normal
			back.at=out.at+out.duration+(1.18 if c.quick else 1.52)
			_twins(c,center-normal*24,center+normal*24,out.at+out.duration,back.at-out.at-out.duration)
			c.state.n=normal
		7:
			var angle:float=dir.angle()+.80*c.hand
			for i in b._pulses.size():
				b._pulses[i].at=t+.48*floori(i/3.)
			c.state.start=angle
			c.state.sign=c.hand
			c.state.angle=0.
			c.offer([p+Vector2.from_angle(angle)*122,p+Vector2.from_angle(angle+c.hand*.62)*122],t+1.44)
		8:
			b._pulses.clear()
			var angle:float=clampf(dir.angle(),.9,2.2)
			c.state.next=angle+.47*side
			_split_wave(c,angle,0.,97.,"outer")
			_split_wave(c,c.state.next,.83,104.,"inner")
			c.offer([p+Vector2.from_angle(angle)*122],t+3.4)
		10:
			var v1:Vector2=b._pulses[0].point
			var v2:Vector2=b._pulses[3].point
			if v1.y<v2.y:
				var old:=v1
				v1=v2
				v2=old
			c.state.muzzles=[v1,v2]
			v1+=Vector2(signf(200-v1.x)*39,41)
			v2+=Vector2(signf(200-v2.x)*39,41)
			_twins(c,v2 if c.quick else v1,v1 if c.quick else v2,t+.25)
		14:
			# A mirrored second gust crosses a horizontal cut at the side vent.
			for j in b._pulses.size():
				var second:bool=(j%2==1)!=c.quick
				b._pulses[j].at=t+(1.05 if second else 0.)+.08*floori(j/2.)
			c.watch(b._pulses[0 if c.quick else 1],"vent")
			c.state.opens=t+1.05
			c.state.n=Vector2.UP*side
			c.offer([Vector2(200+70*side,336)],t+1.50)
		16:
			# The leading and trailing tears are real gravity-driven shots.
			# Preview one second ahead, follow the live tails after opening.
			for j in b._pulses.size():
				b._pulses[j].at=t+floori(j*.5)*.13+(.22 if (j%2==1)!=c.quick else .0)
			c.state.offsets=[Vector2(-24*side,79),Vector2(24*side,102)]
			var tips:=[]
			for i in 2:
				var tear=b._pulses[i if not c.quick else 1-i]
				c.watch(tear,"tip"+str(i))
				var dt:float=(1.0-.22*i)*c.a.pressure
				tips.append(tear.point+tear.velocity*dt+Vector2(0.,79.*dt*dt)+c.state.offsets[i])
			_twins(c,tips[0],tips[1],t+1.)
			c.state.n=Vector2(.55*side,-1).normalized()
		18,27:
			# Choose a real slow / fast pair, and wait for the measured change
			# of longitudinal order. A slowdown moves the cue with the balls.
			var a=b._pulses[0]
			var f=b._pulses[1 if c.id==18 else 5]
			var start:=Vector2(200+side*71,33) if c.id==18 else p
			var heading:=Vector2.DOWN if c.id==18 else dir.rotated(.23*side)
			a.point=start
			f.point=start
			c.watch(a,"slow")
			c.watch(f,"fast")
			a.velocity=heading*78.
			f.velocity=heading*156.
			a.at=t
			f.at=t+.76
			c.state.forward=heading
			c.state.passed=false
			c.state.ready=false
			c.offer([start+heading*96],t+3.6)
		19:
			var gap:=Vector2(200+51*int(c.quick),285)
			for j in 2:
				var beam=b._pulses[j]
				beam.role="cross"+str(j)
				var aim:Vector2=gap+Vector2((j*2-1)*45,0)
				beam.velocity=(aim-beam.point)/2.1
			c.offer([gap],t+2.48)
		20:
			var fast:bool=b._pulses[0].at<b._pulses[4].at
			var nose:Vector2=b._pulses[0 if fast else 4].point
			c.watch(b._pulses[0 if fast else 4],"wink")
			c.state.opens=t
			c.offer([nose+Vector2(25 if fast else -25,-28)],t+.65)
			if c.quick:
				var i:int=6 if fast else 2
				b._pulses[i].at=t+.87
		22:
			var fast=b._pulses[5]
			var slow=b._pulses[4]
			fast.point=Vector2(200-188*side,328)
			slow.point=Vector2(200+188*side,268)
			fast.velocity=Vector2.RIGHT*side*168
			slow.velocity=Vector2.LEFT*side*87
			fast.at=t
			slow.at=t+.17
			c.watch(fast,"fast")
			c.watch(slow,"slow")
			c.state.side=side
			c.offer([Vector2(200,327),Vector2(200,266)],t+3.)
		24,28,43:
			var x:=155. if c.hand<0 else 245.
			var x2:=x
			if c.id==28:x2=x+side*84
			if c.id==43:x2=x+(88 if c.quick else 44)*(1 if x<200 else -1)
			c.state.x=x
			c.state.x2=x2
			var up:bool=c.id!=43
			b._pulses.clear()
			for i in 2:
				var back:bool=i==1 and up
				var v:=Vector2.UP if back else Vector2.DOWN
				var gap:=x if i==0 else x2
				var delay:=0. if i==0 else (.83 if c.id!=43 else .69)
				var speed:=135.+((1 if i else -1)*side*12 if c.id==24 else 0.)
				var center:=Vector2(gap,601 if back else 19)
				_paired(c,center,v,86.,delay,speed,str(i))
				for j in [-3,-2,2,3]:
					var pp:=center+Vector2(j*43,0.)
					if pp.x>14 and pp.x<386:
						b._shot(pp,v.angle(),speed,0,delay+t-b.NOTICE)
			c.offer([Vector2(x,145),Vector2(x2,474 if up else 55)],t+4.4)
		26:
			var start:float=clampf(dir.angle(),.92,2.22)
			var arc:float=side*PI/3.
			_twins(c,p+Vector2.from_angle(start)*105,p+Vector2.from_angle(start+arc)*105,t+.25)
		30:
			var cy:=235. if c.quick else 377.
			b._pulses.clear()
			for j in 2:
				for k in 8:
					var row:float=cy+(k-3.5)*57
					if row<18 or row>600:continue
					var pt:=Vector2(12 if j==0 else 388,row)
					b._shot(pt,0 if j==0 else PI,111.,0,t-b.NOTICE)
					if k==3:b._pulses.back().role="press"+str(j)
			c.state.n=Vector2.LEFT if c.lock.x>=200 else Vector2.RIGHT
			c.offer([Vector2(200,cy)],t+1.94)
		33:
			for shot in b._pulses:
				if shot.at>t+.62:
					shot.secondary=true
					shot.at=t+1.35
				elif c.quick and shot.velocity.x>0:shot.velocity*=1.18
			c.watch(b._pulses[0],"wing0")
			c.watch(b._pulses[1],"wing1")
			c.state.n=dir
			c.offer([p+dir*112],t+1.35)
		34:
			var angle:float=dir.angle()-.92*side
			var d:float=.5*side
			for shot in b._pulses:shot.velocity=shot.velocity.rotated(angle-(dir.angle()+.92*c.hand))
			_twins(c,p+Vector2.from_angle(angle-d)*113,p+Vector2.from_angle(angle+d)*113,t)
		37:
			var src:Vector2=b._pulses[0].point
			var dst:Vector2=b._pulses[8].point
			if c.quick:
				for i in 4:
					b._pulses[i].at=t+.66
					b._pulses[7+i].at=t
				var old:=src
				src=dst
				dst=old
			_twins(c,src+Vector2(0,122),dst+Vector2(0,122),t+.36)
		38:
			var peak:int=8 if c.quick else 3
			var tail=b._pulses[peak]
			var swing=b._pulses[peak+1]
			c.watch(tail,"crest")
			c.watch(swing,"turn")
			c.state.opens=swing.at
			c.state.n=Vector2.RIGHT*side
			c.state.offset=tail.velocity.normalized()*82.
			c.offer([tail.point+c.state.offset],c.state.opens+.45)
		41:
			var l:Vector2=b._pulses[0].point
			var r:Vector2=b._pulses[5].point
			if l.distance_to(r)<44:
				r=b._inside(l+Vector2(-69 if l.x>200 else 69,38))
				for j in range(5,10):b._pulses[j].point=r
			c.watch(b._pulses[0],"heel0")
			c.watch(b._pulses[5],"heel1")
			c.state.future=b._pulses[10].point
			if minf(c.state.future.distance_to(l),c.state.future.distance_to(r))<44:
				c.state.future=b._inside(l+Vector2(0,-99 if l.y>310 else 99))
				for j in range(10,15):b._pulses[j].point=c.state.future
			c.state.future_at=b._pulses[10].at
			_twins(c,l,r,b._pulses[5].at+.35)
		45:
			var tip=b._pulses[6]
			c.watch(tip,"pause")
			c.state.opens=tip.at
			c.state.offset=tip.velocity.normalized()*109.
			c.state.n=Vector2.RIGHT*side
			for i in range(9,15):b._pulses[i].at=t+(.79 if i<12 else .99)
			c.offer([tip.point+c.state.offset],t+.79)
		48:
			var x:=202. if not c.quick else 137.
			for j in 2:
				var tooth=b._pulses[j]
				tooth.role="tooth"+str(j)
				tooth.point=Vector2(x+(-1 if j==0 else 1)*(29 if c.quick else 42),514)
				tooth.velocity=Vector2.DOWN*(145. if j==0 else 120.)
				tooth.kind=2
			c.offer([Vector2(x,566)],t+3.1)
		50:
			var angle:float=(c.turn/2)*TAU/7+(.44 if c.quick else 0.)
			for j in 7:
				var ray:Vector2=Vector2.from_angle(angle+(j+.5)*TAU/7)
				b._pulses[j].point=MID+ray*176.
				b._pulses[j].velocity=-ray*120.
			for j in range(7,16):
				b._pulses[j].at=t+1.48
				b._pulses[j].velocity=Vector2.from_angle(angle+(j-6.5)*TAU/9)*131.
			c.watch(b._pulses[0],"close0")
			c.watch(b._pulses[6],"close1")
			c.watch(b._pulses[7],"spoke0")
			c.watch(b._pulses[15],"spoke1")
			c.state.opens=t+1.48
			c.state.n=Vector2.from_angle(angle)
			c.offer([MID+c.state.n*107.],c.state.opens+.60)

static func resolve(c):
	var s:Dictionary=c.state
	var t:float=c.b._round_time
	match c.id:
		14,16,33,38,45,50:
			if t+.000001<s.opens or s.step>=c.marks.size():return
			var center:Vector2=c.marks[s.step]
			if c.id==16:
				var tip:Dictionary=c.actor("tip"+str(s.step))
				if tip.is_empty() or tip.v.y<=0:
					c.cancel("lost_actor")
					return
				center=tip.p+s.offsets[s.step]
				c.marks[s.step]=center
				if center.y>600:
					c.cancel("late_handoff")
					return
			if c.id in [38,45]:
				var actor:Dictionary=c.actor("crest" if c.id==38 else "pause")
				if actor.is_empty():
					c.cancel("lost_actor")
					return
				center=actor.p+s.offset
				c.marks[0]=center
			if c.id==50:
				var closing:Dictionary=c.actor("close0")
				if closing.is_empty() or (closing.p-MID).dot(closing.v)<0:return
			_bar(c,center,s.n,48. if c.id!=33 else 54.)
		8,19,24,28,30,43,48:
			var i:int=s.step
			var tag:=""
			var at:float=c.notice
			var n:=Vector2.UP
			match c.id:
				8:
					tag="outer" if i==0 else "inner"
					at+=.83*i
				19:tag="cross"
				24,28,43:
					tag=str(i)
					at+=(.69 if c.id==43 else .83)*i
					if c.id!=43 and i:n=Vector2.DOWN
				30:tag="press"
				48:tag="tooth"
			var named:bool=c.id in [8,24,28,43]
			var l:Dictionary=c.actor(tag+("L" if named else "0"))
			var r:Dictionary=c.actor(tag+("R" if named else "1"))
			if l.is_empty() or r.is_empty():
				if t+.000001>=at:c.cancel("lost_endpoint")
				return
			s.endpoints=[l,r]
			var span:float=l.p.distance_to(r.p)
			if c.id==30:
				if r.p.x-l.p.x>=40 and r.p.x-l.p.x<=100:
					_bar(c,c.marks[0],s.n,41.)
				else:s.erase("gate")
				return
			if c.id==48:
				if l.v.y>=0 or r.v.y>=0:return
				n=c.b.position.direction_to((l.p+r.p)*.5)*-1.
			elif c.id==19 and (span>126. or span<58.):
				s.erase("gate")
				return
			elif c.id==8:
				n=((l.p+r.p)*.5).direction_to(c.origin)
			if span<56:return
			var along:Vector2=l.p.direction_to(r.p)
			var extra:float=maxf(8.,(span-102)*.5)
			Path.open(c,l.p+along*extra,r.p-along*extra,n)
		18,22,27:
			var f:Dictionary=c.actor("fast")
			var r:Dictionary=c.actor("slow")
			if f.is_empty() or r.is_empty():
				if t>c.notice+.80:c.cancel("lost_pair")
				return
			if c.id==22:
				if (f.p.x-200)*s.side>4 and (r.p.x-200)*s.side>0:
					_bar(c,c.marks[s.step],Vector2.UP,48)
				elif (r.p.x-200)*s.side<=0:c.cancel("too_late")
			elif (f.p-r.p).dot(s.forward)>0 and not s.passed:
				s.passed=true
				s.opens=t
				c.window.end=c.elapsed+.45
				if c.id==18:
					c.marks[0]=r.p-s.forward*37.
					s.n=Vector2.RIGHT if c.a.player.x<c.marks[0].x else Vector2.LEFT
					_bar(c,c.marks[0],s.n,60.)
				else:
					s.reverse=-c.motion.normalized()
					s.from=c.a.player
					c.move_reset()

static func stroke(c,p:Vector2,q:Vector2):
	var s:Dictionary=c.state
	var t:float=c.b._round_time
	if c.id==41 and t<s.future_at and c.distance(s.future,p,q)<=18:
		c.cancel("unreleased_print")
		return
	if c.id==10:
		for point in s.muzzles:
			if c.distance(point,p,q)<=18:
				c.cancel("entered_muzzle")
				return
	if t<s.get("opens",c.notice):return
	match c.id:
		4,10,26,34,37,41:
			if s.step==2:
				if c.id==4 and (q-s.mid).dot(s.n)>c.b.radius+c.a.hit_radius+4:c.win(q)
				return
			if s.step==1:
				if c.elapsed-s.first>=1.6:c.cancel("late_handoff")
				if c.id==26 and absf(q.distance_to(c.origin)-105)>22:c.cancel("off_dial")
				if c.id==34 and q.distance_to(c.origin)<80:c.cancel("cut_arc")
			if not c.active():return
			var point:Vector2=c.marks[s.step]
			if c.distance(point,p,q)>18 or p.distance_to(point)<=18:return
			if c.id==41 and c.actor("heel"+str(s.step)).is_empty():
				c.cancel("lost_print")
				return
			s.step+=1
			if s.step==1:
				s.first=c.elapsed
				if c.id==41:s.required.erase("heel0")
			elif c.id!=4:c.win(point)
		7:
			if minf(p.distance_to(c.origin),q.distance_to(c.origin))<90 or maxf(p.distance_to(c.origin),q.distance_to(c.origin))>155:
				s.angle=0.
				return
			var theta:float=c.state.sign*Vector2.from_angle(s.start).angle_to(q-c.origin)
			if theta<-.12 or theta>.76:
				s.angle=0.
				return
			var beat:=floori((t-c.notice)/.48)
			if s.get("beat",-1)!=beat:
				s.angle=0.
				s.beat=beat
			s.angle+=s.sign*(p-c.origin).angle_to(q-c.origin)
			if s.angle>=deg_to_rad(28.):c.win(q)
		20:
			if p.distance_to(c.marks[0])>19 and c.distance(c.marks[0],p,q)<=19:c.win(q)
		27:
			if s.passed and s.reverse.dot(c.motion)>=36 and q.distance_to(c.origin)>98:c.win(q)
		_:
			if c.id==24 and s.step==1 and absf(q.x-s.x)>40:
				c.cancel("changed_lane")
				return
			if c.id==33 and s.step==1:
				if absf((q-c.origin).cross(s.n))>=44:c.win(q)
				return
			if not Path.pass_gate(c,p,q):return
			if c.id==38 and s.advance<16:return
			if c.id in [8,16,22,24,28,43,33] and s.step==0:
				s.step=1
				s.first_x=q.x
				if c.id==16:
					s.required.erase("tip0")
					s.n=Vector2.RIGHT*signf(c.marks[1].x-c.marks[0].x)
				return
			if c.id in [28,43] and absf(q.x-s.first_x)<18:return
			c.win(q)

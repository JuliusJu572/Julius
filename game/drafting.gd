extends RefCounted
## One tool owns the paper at a time. The arena pays on capture. The rip,
## punch and stamp drawings are receipts, never a second source of damage.
const F := preload("res://game/feedback.gd")
const DURATION := {54:5.0,55:5.5,56:4.05,57:4.8,58:3.6,59:4.8}
const CENTER := Vector2(200,310)
const FIELD := Rect2(0,0,400,620)
const ROTATIONS := [0., TAU/3., -TAU/3.]
const TEETH := [61.,129.,197.]
const REACH := .59
const COLORS := [F.VIOLET,F.PINK,F.BLUE]
var id := -1
var age := 0.0
var period := 0.0
var cycles := 1
var hinge := Vector2.ZERO
var heading := -PI/2
var radius := 54.0
var previous := Vector2.ZERO
var peak := 0.
var loaded := false
var resetting := false
var shots := 0
var bands := []
var group := 0
var flash := 0.
var samples: Array[Vector2] = []
var trapped := []
var torn := []
var carry := 0.
var locks := []
var punches := 0
var correction := false
var fallback := Vector2.ZERO
var cooldown := 0.
var stamps := []


static func active(d: Dictionary) -> bool:
	return d.warm<=0 and d.ttl>0 and not d.has("source") and not d.has("boss_curve") \
			and not d.get("owner_boss_id",0) and not d.get("unclearable",false)


static func pursuit(d: Dictionary) -> bool:
	return d.kind in [1,5] and not d.has("formation") and not d.has("formation_id") \
			and not d.has("volley") and active(d)


func start(a, which:int, p:Vector2, scale_t:float):
	if id>=0:
		a.durations.erase(id)
		a.buffs.erase(id)
	id=which
	a.buffs.erase(21)
	# Only single-item trials repeat whole demonstrations. Copy stretches
	# one cycle without awarding more strokes, punches or scissor cuts.
	cycles=3 if a.practice_item==id else 1
	period=DURATION[id]*scale_t/(3 if id==56 else 2)
	a.buffs[id]=DURATION[id]*scale_t*cycles
	group=0
	shots=0
	age=0
	flash=0
	peak=0
	cooldown=0
	hinge=p
	loaded=false
	resetting=false
	punches=0
	bands.clear()
	trapped.clear()
	torn.clear()
	samples.clear()
	locks.clear()
	stamps.clear()
	heading=a.angle
	reset_stroke(a)
	if id==58:_lock(a)
	stroke(a)


func reset_stroke(a):
	previous=a.player
	match id:
		54,56:
			if id==54 or age-group*period<.89:
				if a.player!=CENTER:heading=CENTER.angle_to_point(a.player)
				radius=clampf(CENTER.distance_to(a.player),54,166)
		55:
			# Landing itself never launches a band.
			peak=0
			loaded=false
			resetting=shots>0
			hinge=a.player if age>0 else hinge
		57:
			carry=0
			samples.clear()
			samples.append(a.player)


func finish(a):
	if id==55 and shots==0 and peak>80:_launch(160./470.)
	if id==57:_rip()
	id=-1


func stroke(a):
	match id:
		54:_compass(a)
		55:_stretch(a)
		56:
			if age-group*period<.89 and a.player!=CENTER:heading=CENTER.angle_to_point(a.player)
		57:_tape(a)
		58:
			if correction and age-group*period<=.30:_lock(a)
		59:_stamps(a)
	previous=a.player


func step(a,dt:float):
	flash=maxf(0,flash-dt)
	if not bands.is_empty():_bands(a,dt)
	if id<0:return
	cooldown=maxf(0,cooldown-dt)
	stroke(a)
	age+=dt
	var beat:=age-group*period
	match id:
		56:
			if group<3*cycles and beat>=1.20-.00001:
				var v:=Vector2.from_angle(heading)
				for i in range(a.dots.size()-1,-1,-1):
					var d=a.dots[i]
					if not active(d):continue
					var q:Vector2=d.p-CENTER
					if q.length_squared()<=183*183 and q.dot(v)>=q.length()*cos(.61):a.destroy(i)
				group+=1
				flash=.15
		57:
			if beat>=period-.00001:
				_rip()
				group+=1
				reset_stroke(a)
		58:
			if beat>=period-.00001 and group<2*cycles-1:
				group+=1
				beat-=period
				_lock(a)
			if correction and beat>=.30-.00001:
				correction=false
				heading=fallback.angle()
				_positions()
			while punches<3 and beat>=.32+.18*punches-.00001:
				var q:Vector2=locks[punches]
				if FIELD.has_point(q):_punch(a,q)
				punches+=1


func _compass(a):
	var offset:Vector2=a.player-CENTER
	var angle:=heading if offset.is_zero_approx() else offset.angle()
	var length:=clampf(offset.length(),54,166)
	var turn:=angle_difference(heading,angle)
	var start:=heading
	var initial:=radius
	# Subdivide only the angular jump near the centre. Wrap at ±π along
	# the short path. A relocation resets both endpoints before sampling.
	var n:=maxi(1,ceili(absf(turn)*length/4))
	for k in n:
		var t:=float(k+1)/n
		heading=start+turn*t
		radius=lerpf(initial,length,t)
		for i in range(a.dots.size()-1,-1,-1):
			var d=a.dots[i]
			var q:Vector2=d.p-CENTER
			if absf(q.length()-radius)>7+d.r or not active(d):continue
			var near:=heading+clampf(angle_difference(heading,q.angle()),-REACH,REACH)
			if q.distance_to(Vector2.from_angle(near)*radius)<=7+d.r:a.destroy(i)


func _stretch(a):
	if shots>=2*cycles:return
	var v:Vector2=a.player-hinge
	var length:=v.length()
	if resetting:
		if length>=100:return
		resetting=false
	if length>peak:
		heading=v.angle()
		peak=length
	if peak>=135:loaded=true
	if loaded and (peak-length>=24-.0001 or length>=185-.0001):_launch(.80)


func _launch(lifetime:float):
	bands.append({"p":hinge,"v":Vector2.from_angle(heading),"time":lifetime})
	shots+=1
	peak=0
	loaded=false
	resetting=true


func _bands(a,dt:float):
	for j in range(bands.size()-1,-1,-1):
		var b=bands[j]
		var travel:=470*minf(dt,b.time)
		for i in range(a.dots.size()-1,-1,-1):
			var d=a.dots[i]
			if not active(d):continue
			var r:Vector2=d.p-b.p
			var x:=r.dot(b.v)
			if x>=-d.r and x<=travel+d.r and absf(r.cross(b.v))<=58+d.r:a.destroy(i)
		b.p+=b.v*travel
		b.time-=dt
		if b.time<.00001:bands.remove_at(j)


func _tape(a):
	var segment:Vector2=a.player-previous
	var length:=segment.length()
	var walked:=6.-carry
	while walked<=length+.00001:
		if samples.size()>=90:samples.pop_front()
		samples.append(previous+segment.normalized()*walked)
		walked+=6.
	carry=maxf(0,6.+length-walked)
	if trapped.size()>=12:return
	# The previous part of the tape was scanned on the last simulation
	# update. While a finger moves only its fresh tip can gain a new contact.
	var first:=maxi(0,samples.size()-2) if length>0 and length<=4.001 else 0
	for i in range(a.dots.size()-1,-1,-1):
		var d=a.dots[i]
		if not pursuit(d):continue
		var limit:=pow(12.+d.r,2)
		var to:Vector2=a.player
		for j in range(samples.size()-1,first-1,-1):
			var q:=samples[j]
			if absf(q.x-d.p.x)<25 and absf(q.y-d.p.y)<25 and \
					d.p.distance_squared_to(Geometry2D.get_closest_point_to_segment(d.p,q,to))<=limit:
				trapped.append(d.p)
				a.destroy(i)
				if trapped.size()>=12:return
				break
			to=q


func _rip():
	torn=trapped.duplicate()
	trapped.clear()
	samples.clear()
	flash=.28


func _lock(a):
	hinge=a.player
	heading=a.angle
	punches=0
	_positions()
	correction=true
	for q in locks:
		if FIELD.has_point(q):
			correction=false
			return
	# Preview the nearest legal ray before committing. The pilot can still
	# replace it with any legal heading during the first .30 seconds.
	for k in range(1,181):
		for side in [-1.,1.]:
			var v:=Vector2.from_angle(heading+deg_to_rad(k*side))
			if FIELD.has_point(hinge+v*TEETH[0]):
				fallback=v
				return


func _positions():
	locks.clear()
	for length in TEETH:locks.append(hinge+Vector2.from_angle(heading)*length)


func _punch(a,q:Vector2):
	for i in range(a.dots.size()-1,-1,-1):
		var d=a.dots[i]
		if d.p.distance_squared_to(q)<=31*31 and active(d):a.destroy(i)


func _stamps(a):
	if cooldown>.00001:return
	var points:=[]
	for rotation in ROTATIONS:
		var p:Vector2=CENTER+(a.player-CENTER).rotated(rotation)
		if FIELD.has_point(p):points.append(p)
	for d in a.dots:
		if not active(d):continue
		for p in points:
			if p.distance_squared_to(d.p)>22*22:continue
			stamps=points
			cooldown=.48
			for i in range(a.dots.size()-1,-1,-1):
				var dot=a.dots[i]
				if not active(dot):continue
				for q in points:
					if q.distance_squared_to(dot.p)<=39*39:
						a.destroy(i)
						break
			return


func draw(a):
	match id:
		54:
			a.ring(CENTER,radius,Color(F.BLUE,.22),1.2)
			a.line(CENTER,CENTER+Vector2.from_angle(heading)*radius,Color(F.BLUE,.38),1.5)
			_hinge(a)
			a.draw_arc(CENTER,radius,heading-REACH,heading+REACH,48,Color(F.BLUE,.23),14,true)
			a.draw_arc(CENTER,radius,heading-REACH,heading+REACH,48,F.BLUE,6,true)
			for side in [-1,1]:
				var tip:=CENTER+Vector2.from_angle(heading+side*REACH)*radius
				a.disk(tip,6,F.BLUE)
				a.disk(tip,2.5,Color.WHITE)
		55:
			if shots<2*cycles:
				var v:=Vector2.from_angle(heading)
				var color:=F.GREEN if loaded else F.RED
				if resetting:
					a.ring(hinge,100,Color(F.RED,.36),1.7)
				else:
					for side in [-1,1]:
						var q:Vector2=hinge+v.orthogonal()*side*6
						a.line(q,a.player,color,2.4)
					if peak>80:
						var tip:=hinge+v*(peak+13)
						a.poly([tip,tip-v*9+v.orthogonal()*5,tip-v*9-v.orthogonal()*5],color)
					a.draw_arc(hinge,135,heading-.18,heading+.18,24,color,2,true)
				a.disk(hinge,8,F.INK)
				a.ring(hinge,5,F.AMBER,3)
				if loaded:
					a.ring(a.player,19,color,2)
					# The back-facing double notch marks a 24-unit return.
					var back:Vector2=a.player.direction_to(hinge)
					for i in 2:
						var q:Vector2=a.player+back*(24+9*i)
						a.path([q-back*7+back.orthogonal()*7,q,q-back*7-back.orthogonal()*7],Color.WHITE,5)
						a.path([q-back*7+back.orthogonal()*7,q,q-back*7-back.orthogonal()*7],F.GREEN,2.8)
		56:_draw_scissors(a)
		57:_draw_tape(a)
		58:_draw_punch(a)
		59:
			for i in 3:
				var p:Vector2=CENTER+(a.player-CENTER).rotated(ROTATIONS[i])
				if not FIELD.has_point(p):continue
				var tint:=Color(COLORS[i],.4 if cooldown>0 else 1.)
				for k in 3:
					var angle:=TAU*k/3.-PI/2
					a.draw_arc(p,22,angle-.79,angle+.79,16,tint,2.3,true)
					a.sparkle(p+Vector2.from_angle(angle)*22,5,tint)
				if i>0:a.sparkle(p,11,tint)
			if cooldown>.16:
				for p in stamps:a.ring(p,39,Color(F.VIOLET,(cooldown-.16)*2),2.8)
	for b in bands:
		var h:Vector2=b.v.orthogonal()*58
		a.line(b.p-h,b.p+h,F.INK,9)
		a.line(b.p-h,b.p+h,F.RED,5)
		for side in [-1,1]:a.disk(b.p+h*side,5,F.AMBER)
	if flash>0 and not torn.is_empty():
		for p in torn:
			var lift:float=16*(1-flash/.28) if a.view_motion else 0
			a.sparkle(p+Vector2.UP*lift,8,Color(F.AMBER,flash/.28))


func _hinge(a):
	a.disk(CENTER,8,F.INK)
	a.disk(CENTER,4,F.AMBER)


func _draw_scissors(a):
	var t:=age-group*period
	var gap:=.61*(1-smoothstep(.89,1.2,t))
	if t<0:gap=.61*(1.-clampf(flash/.15,0,1))
	var red:=F.RED if t>=.89 else F.BLUE
	if group>=3*cycles and flash<=0:return
	a.draw_arc(CENTER,183,heading-.61,heading+.61,38,Color(red,.57),1.7,true)
	for side in [-1.,1.]:
		var v:=Vector2.from_angle(heading+gap*side)
		var w:Vector2=v.orthogonal()*side
		a.line(CENTER-v*35,CENTER,F.INK,5)
		a.ring(CENTER-v*42+w*7,10,red,5)
		a.poly([CENTER,CENTER+v*9+w*8,CENTER+v*173+w*4,CENTER+v*183],F.INK)
		a.line(CENTER+v*18+w*3,CENTER+v*164+w*1.7,Color.WHITE,2.1)
		if t>.89:a.draw_dashed_line(CENTER,CENTER+Vector2.from_angle(heading+.61*side)*183,Color(red,.55),1.7,7,true,true)
	_hinge(a)


func _draw_tape(a):
	if samples.size()>1:
		a.path(samples,Color(F.AMBER,.28),24)
		a.path(samples,Color(F.AMBER,.5),1.3)
		for i in range(1,samples.size(),4):
			var n:=samples[i-1].direction_to(samples[i]).orthogonal()
			for side in [-1,1]:a.line(samples[i]+n*side*8,samples[i]+n*side*12,F.AMBER,1.6)
	for q in trapped:
		a.disk(q,7,Color.WHITE)
		a.ring(q,6.5,Color("9096a1"),1.5)
		for offset in [-3.,0.,3.]:
			var p:Vector2=q+Vector2.ONE*offset*.74
			a.line(p+Vector2(-3.3,3.3),p+Vector2(3.3,-3.3),Color("89919e"),1.4)


func _draw_punch(a):
	if correction:
		var aim:=hinge+fallback*44
		a.line(hinge,aim,F.BLUE,2)
		a.poly([aim+fallback*8,aim+fallback.orthogonal()*5,aim-fallback.orthogonal()*5],F.BLUE)
		return
	for i in 3:
		var p:Vector2=locks[i]
		if not FIELD.has_point(p):continue
		var t:=age-group*period-.32-.18*i
		if i<punches:
			a.disk(p,31,Color(F.INK,.055))
			a.ring(p,31,Color(F.BLUE,.22),1.5)
			if t<.15:a.ring(p,31,Color(F.BLUE,.74),3)
		else:
			a.ring(p,31,Color(F.BLUE,.38),1.5)
			a.draw_arc(p,31,-PI/2,-PI/2+TAU*clampf(1.+t/(.32+.18*i),0,1),40,F.BLUE,3,true)
			a.label(str(i+1),p.x,p.y,15,F.BLUE,0,true)

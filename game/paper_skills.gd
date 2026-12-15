extends RefCounted
## Travelling crests, proximity guard and folding fans. Positions in arena units.
## Resolve each crest over its swept segment so low frame rates cannot skip dots.
const BLUE=Color("2356db")
const ICE=Color("48d3ff")
const RED=Color("f0373b")
const ORANGE=Color("ff8426")
const GOLD=Color("ffc21b")
const INK=Color("222339")
const GREEN=Color("09be88")
var charge=0.0
var waves=[]
var fans=[]
var bonus_p:Vector2
var bonus_t=0.0
var fan_center:Vector2
var fan_hit=0.0
var flash=0.0
var center:Vector2

func activate(a,id:int,p:Vector2,heading:float):
	match id:
		30:
			charge=1.0
		31:
			for i in 3:_send(p,heading+i*TAU/3,31)
		32:
			a.coins+=11 # +1 from the shared pickup reward
			bonus_p=p
			bonus_t=1.0
		33:a.buffs[33]=999.0
		34:
			var q:Vector2=a.nearest(p)
			_send(p,heading if q==p else p.angle_to_point(q),34)
		35:
			fan_center=p
			a.buffs[35]=3.2*(1.35 if a.buffs.has(21) else 1.0)
			a.buffs.erase(21)

func _send(p:Vector2,angle:float,id:int):
	waves.append({"p":p,"v":Vector2.from_angle(angle),"kind":id,"age":0.0,"hit":false})

func guard(a):
	if not a.buffs.has(33):return
	for dot in a.dots:
		if a.player.distance_squared_to(dot.p)<41*41:
			a.buffs.erase(33)
			flash=.48
			center=a.player
			a.safe=maxf(a.safe,.55)
			a.burst(center,86,GREEN)
			a.sound.emit("hit")
			return

func step(a,dt:float):
	bonus_t-=dt
	flash-=dt
	if charge>0:
		charge-=dt
		if charge<=0:
			_send(a.player,a.angle,30)
			a.sound.emit("pickup")
	for i in range(waves.size()-1,-1,-1):
		var w=waves[i]
		var v:Vector2=w.v
		var side=v.orthogonal()
		var start:Vector2=w.p
		var width=_width(w.kind)
		var speed=430 if w.kind==31 else 580
		w.age+=dt
		w.p+=v*speed*dt
		var split=false
		for j in range(a.dots.size()-1,-1,-1):
			var d=a.dots[j]
			var rel:Vector2=d.p-start
			if absf(rel.dot(side))>width+d.r:continue
			var depth=rel.dot(v)
			if depth < -d.r-6 or depth>speed*dt+6+d.r:continue
			a.destroy(j)
			split=true
		if a.boss and not w.hit:
			var r:Vector2=a.boss.position-w.p
			if absf(r.dot(side))<=width+a.boss.radius and absf(r.dot(v))<a.boss.radius+8:
				a.boss.hit(3)
				w.hit=true
				split=true
		if w.kind==34 and (split or w.age>=.27):
			_send(w.p,side.angle(),36)
			_send(w.p,-PI+side.angle(),36)
			a.burst(w.p,38,INK)
			waves.remove_at(i)
		elif not Rect2(-85,-85,570,790).has_point(w.p):
			waves.remove_at(i)
	fans.clear()
	if not a.buffs.has(35):return
	fan_hit-=dt
	for i in 2:
		var end=fan_center+Vector2.from_angle(-4.0*a.buffs[35]+PI*i)*129
		fans.append(end)
		for j in range(a.dots.size()-1,-1,-1):
			var dot=a.dots[j]
			var q=Geometry2D.get_closest_point_to_segment(dot.p,fan_center,end)
			if dot.p.distance_to(q)<dot.r+9:a.destroy(j)
		if a.boss and fan_hit<=0:
			var q=Geometry2D.get_closest_point_to_segment(a.boss.position,fan_center,end)
			if a.boss.position.distance_to(q)<a.boss.radius+9:
				a.boss.hit(1.7)
				fan_hit=.3

func _width(id:int)->float:
	return 62.0 if id==30 else (36.0 if id==31 else 10.0)

func draw(a):
	if charge>0:
		var dir=Vector2.from_angle(a.angle)
		var t=1-charge
		a.draw_arc(a.player,31,-PI/2,-PI/2+maxf(.001,t)*TAU,60,BLUE,3,true)
		for i in 3:
			var q=a.player+dir*(39+14*i-9*t)
			var v=dir.orthogonal()*(11-2*i)
			a.path([q+v,q+dir*8,q-v],Color(BLUE,1-i*.25),4)
	for w in waves:
		var h=_width(w.kind)
		var p:Vector2=w.p
		var v:Vector2=w.v
		var side=v.orthogonal()*h
		if w.kind>=34:
			a.line(p,p-v*52,Color(INK,.16),16)
			a.line(p,p-v*35,INK,9)
			a.poly([p+v*11,p+side,p-v*6,p-side],INK)
			a.disk(p,3,GOLD)
			continue
		var base=BLUE if w.kind==30 else RED
		var rim=ICE if w.kind==30 else GOLD
		for j in range(2,-1,-1):
			var q=p-v*(j*12)
			var wing=side*(1-j*.14)
			var left=q+wing-v*15
			var right=q-wing-v*15
			a.poly([left,q+v*8,right,q-v*6],Color(base,1.0-j*.31))
			a.path([left,q+v*8,right],rim if j==0 else Color.WHITE,3)
		for s in [-1,1]:a.disk(p+side*s-v*15,4,base)
	if bonus_t>0:
		for i in 7:
			var t=1-bonus_t
			var q=bonus_p+Vector2.from_angle(-PI*.8+i*PI*.1)*sin(t*PI)*64+Vector2.DOWN*t*t*85
			if bonus_t>.18:a.glyph("coin",q,.76)
		a.label("+12",bonus_p.x,bonus_p.y-40-24*(1-bonus_t),21,Color(INK,minf(1,4*bonus_t)),0,true)
	if a.buffs.has(33):
		for i in 4:
			var start=i*PI/2+.18
			a.draw_arc(a.player,38,start,start+1.2,18,GREEN,3,true)
			a.disk(a.player+Vector2.from_angle(start+.6)*38,3,GOLD)
	if flash>0:
		var f=flash/.48
		a.disk(center,86,Color(GREEN,.23*f))
		a.draw_arc(center,84,0,TAU,80,Color(GREEN,f),4,true)
	for tip in fans:
		var v=fan_center.direction_to(tip)
		for j in range(4,-1,-1):
			var p=fan_center+v.rotated(-.115*j)*(129-5*j)
			var n=fan_center.direction_to(p).orthogonal()*10
			a.poly([fan_center,p+n,p+v*5,p-n],Color(ORANGE if j%2==0 else GOLD,1-j*.15))
		a.line(fan_center,tip,INK,3)
		a.disk(tip,6,GOLD)
	if not fans.is_empty():
		a.disk(fan_center,13,INK)
		a.disk(fan_center,7,GOLD)

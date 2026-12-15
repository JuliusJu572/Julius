extends RefCounted
## Six timed spatial pickups. The arena owns collision, motion and time.
## Use world-space segments for both rendering and clearing.
const DURATION = [4.6,5.2,3.4,5.0,2.2,5.5]
const GOLD = Color("ffbc04")
var bearing=0.0
var spin_time=0.0
var anchor=Vector2.ZERO
var portals=[]
var star=Vector2.ZERO
var star_velocity=Vector2.ZERO
var segments=[]
var outline=0.0
var cd=0.0
var armed=false

func activate(id:int,p:Vector2,heading:float):
	match id:
		24:bearing=heading
		27:
			cd=.18
			armed=false
			var axis=(Vector2(200,310)-p).normalized()
			if axis.length()<.5:axis=Vector2.UP
			portals=[p,(p+axis*230).clamp(Vector2(30,30),Vector2(370,590))]
		28:anchor=p
		29:
			star=p
			star_velocity=Vector2(270,-334).rotated(heading)
			if absf(star_velocity.x)<100 or absf(star_velocity.y)<100: star_velocity=Vector2(270,-334)

func opposite(p:Vector2)->Vector2:
	return Vector2(400-p.x,p.y)

func step(a,dt:float):
	cd-=dt
	segments.clear()
	spin_time+=dt
	if a.buffs.has(24):
		bearing+=dt*1.95
		var v=Vector2.from_angle(bearing)
		add_segment(a.player,v,15,GOLD)
	if a.buffs.has(26):
		for k in 3:
			var v=Vector2.from_angle(a.angle+(k-1)*.39)
			add_segment(a.player,v,5,[a.RED,a.SKY,a.MINT][k])
	if a.buffs.has(27):
		# Leaving both rings rearms them. Standing on the destination never
		# triggers an immediate return trip.
		if a.player.distance_to(portals[0])>35 and a.player.distance_to(portals[1])>35:
			armed=true
		if armed and cd<=0:
			for i in 2:
				if a.player.distance_to(portals[i])<21:
					a.player=portals[1-i]
					a.target=a.player
					a.safe=maxf(a.safe,.35)
					a.burst(a.player,54,a.VIOLET)
					a.sound.emit("pickup")
					cd=.8
					armed=false
					break
	if a.buffs.has(28):
		outline=a.buffs[28]*100
	if a.buffs.has(29):
		star+=star_velocity*dt
		if star.x<14 or star.x>386: star_velocity.x*=-1
		if star.y<14 or star.y>606: star_velocity.y*=-1
		star=star.clamp(Vector2(14,14),Vector2(386,606))

func add_segment(p:Vector2,v:Vector2,r:float,c:Color):
	var dx = ((400.0-p.x) if v.x>=0 else p.x)/maxf(.00001,absf(v.x))
	var dy = ((620.0-p.y) if v.y>=0 else p.y)/maxf(.00001,absf(v.y))
	segments.append([p,p+v*minf(dx,dy),r,c])

func clears(a,p:Vector2,r:float)->bool:
	if a.buffs.has(25) and p.distance_to(opposite(a.player))<r+16:return true
	if a.buffs.has(28) and absf(p.distance_to(anchor)-outline)<r+8:return true
	if a.buffs.has(29) and star.distance_to(p)<r+16:return true
	for s in segments:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,s[0],s[1]))<s[2]+r:return true
	return false

func draw(a):
	if a.buffs.has(25):a.plane(opposite(a.player),15,PI-a.angle,4)
	if a.buffs.has(27):
		for i in 2:
			var color=a.VIOLET if i==0 else a.SKY
			a.ring(portals[i],21,color,2)
			a.disk(portals[i]+Vector2.from_angle(i*PI+spin_time*5)*21,4,color)
	if a.buffs.has(28) and outline>0:a.ring(anchor,outline,a.PINK,4)
	if a.buffs.has(29):
		var pts=[]
		for i in 10:pts.append(star+Vector2.from_angle(spin_time*6+TAU*i/10)*(8 if i%2 else 18))
		a.poly(pts,GOLD)
	for s in segments:
		var v=s[0].direction_to(s[1])
		if s[3]!=GOLD:
			a.line(s[0],s[1],Color(s[3],.7),4)
			continue
		var offset=fmod(spin_time*155,14.0)
		var length=s[0].distance_to(s[1])
		while offset<length:
			for j in [-1,0,1]:
				var p=s[0]+v*offset+v.orthogonal()*j*10
				a.draw_set_transform(p,bearing)
				a.draw_rect(Rect2(-3.5,-3.5,7,7),GOLD)
			offset+=14
		a.draw_set_transform(Vector2.ZERO)
		a.ring(a.player,22,GOLD,2)
		a.draw_set_transform(a.player,bearing)
		a.draw_rect(Rect2(18,-12,17,24),Color("ffcb28"))
		for i in 3:a.line(Vector2(19+i*5,-12),Vector2(23+i*5,12),a.INK,3)
		a.draw_set_transform(Vector2.ZERO)

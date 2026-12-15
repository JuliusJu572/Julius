extends RefCounted
## Six timed spatial pickups. The arena owns collision, motion and time.
## Use world-space segments for both rendering and clearing.
const DURATION = [6.35,5.2,3.4,5.0,2.2,5.5]
const GOLD = Color("ffbc04")
const PROTECTED=52.0
const AIM_RADIUS := 24.0
const TURN_RATE := TAU * 2.0
const ROW_INTERVAL := 1.0 / 30.0
const ROW_SPEED := 490.0
const BOSS_INTERVAL := .30
const BOSS_DAMAGE := .4
const PULSE_DAMAGE := .2
var post=Vector2.ZERO
var bearing=0.0
var aim_stick=Vector2.ZERO
var aim_goal=0.0
var controlled=false
var cadence=0.0
var rounds=[]
var portal_flash=0.0
var post_duration=6.35
var rounds_fired=0
var finish_pulses=0
var boss_cd=0.0
var spin_time=0.0
var anchor=Vector2.ZERO
var portals=[]
var star=Vector2.ZERO
var star_velocity=Vector2.ZERO
var segments=[]
var outline=0.0
var cd=0.0
var armed=false

# A longer handle damps small lateral corrections. Use raw finger travel
# independently of the pilot's flight sensitivity and touch offset.
func steer(delta:Vector2):
	aim_stick=(aim_stick+delta).limit_length(AIM_RADIUS)
	if aim_stick.length_squared()<9:return
	aim_goal=aim_stick.angle()
	controlled=true

func activate(id:int,p:Vector2,heading:float):
	match id:
		24:
			post=p
			bearing=heading
			aim_goal=heading
			aim_stick=Vector2.ZERO
			controlled=false
			cadence=.8
			rounds_fired=0
			finish_pulses=0
			boss_cd=0
			rounds.clear()
		27:
			cd=.18
			armed=false
			var axis=(Vector2(200,310)-p).normalized()
			if axis.length()<.5:axis=Vector2.UP
			portals=[p,(p+axis*230).clamp(Vector2(30,30),Vector2(370,590))]
		28:
			anchor=p
			outline=220.
		29:
			star=p
			star_velocity=Vector2(270,-334).rotated(heading)
			if absf(star_velocity.x)<100 or absf(star_velocity.y)<100: star_velocity=Vector2(270,-334)

func aim_star(a):
	var target:Vector2=a.extra.nearest(a,star)
	if target.is_finite() and target!=star:
		star_velocity=star.direction_to(target)*star_velocity.length()


func close_ring(a):
	a.blasts.append({"p":anchor,"r":40.,"t":0.,"col":a.PINK})
	for i in range(a.dots.size()-1,-1,-1):
		var d=a.dots[i]
		if a.tools.draft.active(d) and anchor.distance_squared_to(d.p)<=40*40:
			a.destroy(i)


func opposite(p:Vector2)->Vector2:
	return Vector2(400-p.x,p.y)

func step(a,dt:float):
	cd-=dt
	segments.clear()
	spin_time+=dt
	portal_flash=maxf(0.0,portal_flash-dt)
	# Heading is manual. Every visible gold block has its own position
	# and trajectory. Once fired, turning the station cannot bend a row.
	if a.buffs.has(24):
		# Rotation affects gameplay, so the same limit applies in reduced motion.
		var previous: float = bearing
		bearing=rotate_toward(previous,aim_goal,dt*TURN_RATE)
		a.angle=bearing
		a.display_angle=bearing
		cadence-=dt
		boss_cd-=dt
		var tail=1.2 if a.level else 1.3
		# Resolve each row at its own time inside the tick. A longer frame
		# must not collapse multiple rows into the same position or angle.
		while cadence<=.00001 and a.buffs[24]-cadence>=tail-.00001:
			var at := clampf(dt + cadence, 0.0, dt)
			var v := Vector2.from_angle(rotate_toward(previous, aim_goal, at*TURN_RATE))
			# All rows advance a full tick below, including these new ones.
			rounds.append([post + v*(PROTECTED - at*ROW_SPEED), v])
			cadence+=ROW_INTERVAL
			if rounds_fired%10==0:a.sound.emit("volley")
			rounds_fired+=1
		if a.buffs[24]<tail-.00001:
			if finish_pulses<3 and a.buffs[24]<=tail-finish_pulses*.5:
				a.burst(post,76,GOLD,PULSE_DAMAGE)
				finish_pulses+=1
	for i in range(rounds.size()-1,-1,-1):
		var shot=rounds[i]
		shot[0]+=shot[1]*dt*ROW_SPEED
		if not Rect2(-14,-14,428,648).has_point(shot[0]):
			rounds.remove_at(i)
			continue
		# All rows share one damage clock, independent of row density.
		if a.boss and boss_cd<=.00001 and shot[0].distance_to(a.boss.position)<a.boss.radius+11:
			a.boss.hit(BOSS_DAMAGE)
			boss_cd=BOSS_INTERVAL
	# Keep vertices in the physical playfield, including on short phones.
	if a.buffs.has(26):
		for k in 3:
			var v=Vector2.from_angle(a.angle+(k-1)*.39)
			add_segment(a.player,v,5,[a.RED,a.SKY,a.MINT][k])
	if a.buffs.has(27) and not a.buffs.has(24):warp(a)
	if a.buffs.has(28):
		outline=220.*a.buffs[28]/a.durations.get(28,2.2)
	if a.buffs.has(29):
		star+=star_velocity*dt
		if star.x<14 or star.x>386: star_velocity.x*=-1
		if star.y<14 or star.y>606: star_velocity.y*=-1
		star=star.clamp(Vector2(14,14),Vector2(386,606))



func warp(a)->bool:
	if a.buffs.has(24) or portals.size()!=2 or not a.buffs.has(27):return false
	if a.player.distance_to(portals[0])>36 and a.player.distance_to(portals[1])>36:
		armed=true
	if not armed or cd>0:return false
	for i in 2:
		if a.player.distance_to(portals[i])<22:
			a._relocate(portals[1-i])
			a.safe=maxf(a.safe,.4)
			a.burst(a.player,54,a.VIOLET)
			a.sound.emit("warp")
			portal_flash=.32
			cd=.48
			armed=false
			if a.buffs.has(11):a.loop=[a.player]
			return true
	return false

func protected(a,p:Vector2)->bool:
	return a.buffs.has(24) and p.distance_squared_to(post)<=PROTECTED*PROTECTED

func add_segment(p:Vector2,v:Vector2,r:float,c:Color):
	var dx = ((400.0-p.x) if v.x>=0 else p.x)/maxf(.00001,absf(v.x))
	var dy = ((620.0-p.y) if v.y>=0 else p.y)/maxf(.00001,absf(v.y))
	segments.append([p,p+v*minf(dx,dy),r,c])

func clears(a,p:Vector2,r:float)->bool:
	if a.buffs.has(24) and p.distance_to(post)<PROTECTED+r:return true
	for row in rounds:
		if p.distance_squared_to(row[0])>(21+r)*(21+r):continue
		var diff:Vector2=p-row[0]
		if absf(diff.dot(row[1]))<r+5.8 and absf(diff.cross(row[1]))<r+18:return true
	if a.buffs.has(25) and p.distance_to(opposite(a.player))<r+16:return true
	if a.buffs.has(28) and absf(p.distance_to(anchor)-outline)<r+8:return true
	if a.buffs.has(29) and star.distance_to(p)<r+16:return true
	for s in segments:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,s[0],s[1]))<s[2]+r:return true
	return false

func draw(a):
	if a.buffs.has(25):
		var q:=opposite(a.player)
		a.draw_set_transform(q,PI-a.display_angle)
		a.path([Vector2(-9,-8),Vector2(13,0),Vector2(-9,8),Vector2(-4,0),Vector2(-9,-8)],a.VIOLET,2.3)
		a.line(Vector2(-4,0),Vector2(13,0),a.VIOLET,1.4)
		a.draw_set_transform(Vector2.ZERO)
		for y in range(14,620,29):
			a.line(Vector2(200,y),Vector2(200,y+7),Color(a.VIOLET,.41),1.5)
	if a.buffs.has(27):_draw_gates(a)
	if a.buffs.has(24):_draw_post(a)
	for row in rounds:
		a.draw_set_transform(row[0],row[1].angle())
		for j in 3:
			a.draw_rect(Rect2(-6.8,j*11-15.3,13.6,8.6),Color("ffcf09") if j!=1 else GOLD)
	a.draw_set_transform(Vector2.ZERO)
	if a.buffs.has(28) and outline>0:
		a.ring(anchor,outline,Color(a.PINK,.21),16)
		a.ring(anchor,outline,a.PINK,3)
		var size:=12 if a.buffs[28]<.4 else 7
		for i in 4:
			var v:=Vector2.from_angle(i*PI/2)
			a.line(anchor+v*5,anchor+v*(size+5),a.PINK,2.4)
		if a.buffs[28]<.4:a.ring(anchor,40,Color(a.PINK,.54),1.4)
	if a.buffs.has(29):
		var pts=[]
		for i in 10:pts.append(star+Vector2.from_angle(spin_time*6+TAU*i/10)*(8 if i%2 else 18))
		a.poly(pts,GOLD)
	for s in segments:
		a.line(s[0],s[1],Color(s[3],.16),12)
		a.line(s[0],s[1],s[3],4.2)
		a.line(s[0],s[1],Color(1,1,1,.80),1.55)

func _draw_post(a):
	var left:float=a.buffs[24]
	var remaining=clampf(left/post_duration,0,1)
	var pulse=.5+.5*sin(spin_time*8.0) if a.view_motion else .5
	a.disk(post,PROTECTED,Color(GOLD,.045+.035*pulse))
	if cadence>.05:
		a.draw_arc(post,40,-PI/2,TAU*(1-cadence/.80)-PI/2,60,GOLD,2,true)
	a.ring(post,PROTECTED,Color(GOLD,.25),1.4)
	var axis=Vector2.from_angle(bearing)
	var side_axis=axis.orthogonal()
	var pointer=post+axis*(60+2*pulse)
	a.poly([pointer+axis*4,pointer-axis*3+side_axis*4.5,pointer-axis*3-side_axis*4.5],a.INK)
	if not controlled and left>post_duration-1.8:
		for d in [-1,1]:
			var hint=post+axis*55+side_axis*d*15
			a.path([hint+side_axis*d*(-3)-axis*3,hint+side_axis*d*2,hint+side_axis*d*(-3)+axis*3],a.INK,1.5)
	a.draw_arc(post,PROTECTED,-PI/2,TAU*remaining-PI/2,72,GOLD,3.5,true)
	# Fixed feet and a rotating head distinguish the shelter from a carried item.
	for i in 3:
		var v=Vector2.from_angle(PI/2+i*TAU/3)
		var side=v.orthogonal()*8.6
		a.poly([post+v*23-side,post+v*38,post+v*23+side],Color("b93636"))
	a.disk(post,21,Color("5d5960"))
	a.disk(post,18.5,Color("ffda53"))
	a.draw_set_transform(post,bearing,Vector2.ONE*1.29)
	a.draw_rect(Rect2(9,-11,20,22),a.INK)
	a.draw_rect(Rect2(10,-9.5,18,19),Color("c9ced6"))
	a.draw_rect(Rect2(24,-11,10,22),a.INK)
	for i in 3:
		var y=-10+i*7
		a.poly([Vector2(25,y),Vector2(33,y+3),Vector2(33,y+6.8),Vector2(25,y+3.8)],GOLD)
	if cadence>.030 and cadence<=.05:
		for j in [-1,0,1]:
			a.poly([Vector2(34,6*j-2),Vector2(42,6*j),Vector2(34,6*j+2)],GOLD)
	a.draw_set_transform(Vector2.ZERO)
	a.disk(post,13.5,Color.WHITE)

func _draw_gates(a):
	var dir:Vector2=portals[0].direction_to(portals[1])
	var start:Vector2=portals[0]+dir*34
	var length=portals[0].distance_to(portals[1])-68
	for j in 6:
		var f=fmod((spin_time*.75 if a.view_motion else 0.)+j/6.0,1)
		a.disk(start+dir*length*f,1.8,Color(a.VIOLET.lerp(a.SKY,f),.55))
	for i in 2:
		var color=a.VIOLET if i==0 else a.SKY
		var p=portals[i]
		a.disk(p,23,Color(color,.11))
		a.ring(p,22,color,2.6)
		var marker:Vector2=p+Vector2(0,-31 if p.y>55 else 31)
		a.disk(marker,8.5,color)
		a.label("1",marker.x,marker.y,12,Color.WHITE,0,true)
		if portal_flash>0:a.ring(p,22+(1-portal_flash/.32)*23,Color(color,portal_flash*2.4),2)
		for j in 2:
			var ang=spin_time*3+PI*j
			a.draw_arc(p,26,ang,ang+1.75,16,color,2,true)
		a.draw_set_transform(p,dir.angle()+i*PI)
		for j in [-1,1]:
			var x=4*j+sin(spin_time*5.0)*1.5
			a.path([Vector2(x-3,-6),Vector2(x+2.5,0),Vector2(x-3,6)],color,2.8)
		a.draw_set_transform(Vector2.ZERO)

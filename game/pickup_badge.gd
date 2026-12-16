extends RefCounted
## White paper, coloured perimeter, no caption. The same perimeter is used
## on the ground, in the tool rail and in the index.
const Icons=preload("res://game/icons.gd")
const Feedback=preload("res://game/feedback.gd")
const FACES=[
	preload("res://emoji/1f4a5.png"), # 💥
	preload("res://emoji/2728.png"), # ✨
	preload("res://emoji/26a1.png"), # ⚡
	preload("res://emoji/1fa90.png"), # 🪐
	preload("res://emoji/1f9f9.png"), # 🧹
	preload("res://emoji/1f387.png"), # 🎇
	preload("res://emoji/1f525.png"), # 🔥
	preload("res://emoji/1f4a1.png"), # 💡
	preload("res://emoji/1f47b.png"), # 👻
	preload("res://emoji/1f9ca.png"), # 🧊
	preload("res://emoji/1f9f5.png"), # 🧵
	preload("res://emoji/2b55.png"), # ⭕
	preload("res://emoji/1f6e1.png"), # 🛡
	preload("res://emoji/1f578.png"), # 🕸
	preload("res://emoji/1f635.png"), # 😵
	preload("res://emoji/1f41f.png"), # 🐟
	preload("res://emoji/1f4a8.png"), # 💨
	preload("res://emoji/23ea.png"), # ⏪
	preload("res://emoji/1f300.png"), # 🌀
	preload("res://emoji/1f988.png"), # 🦈
	preload("res://emoji/1f504.png"), # 🔄
	preload("res://emoji/270c.png"), # ✌
	preload("res://emoji/1f9f2.png"), # 🧲
	preload("res://emoji/1f95a.png"), # 🥚
	preload("res://emoji/1f3af.png"), # 🎯
	preload("res://emoji/1fa9e.png"), # 🪞
	preload("res://emoji/1f308.png"), # 🌈
	preload("res://emoji/1f6aa.png"), # 🚪
	preload("res://emoji/1f386.png"), # 🎆
	preload("res://emoji/2b50.png"), # ⭐
	preload("res://emoji/1f30a.png"), # 🌊
	preload("res://emoji/1f531.png"), # 🔱
	preload("res://emoji/1f4b0.png"), # 💰
	preload("res://emoji/1fae7.png"), # 🫧
	preload("res://emoji/1f331.png"), # 🌱
	preload("res://emoji/1faad.png"), # 🪭
	preload("res://emoji/1fa83.png"), # 🪃
	preload("res://emoji/1f3a8.png"), # 🎨
	preload("res://emoji/1f910.png"), # 🤐
	preload("res://emoji/1f9fd.png"), # 🧽
	preload("res://emoji/1f338.png"), # 🌸
	preload("res://emoji/26c8.png"), # ⛈
	preload("res://emoji/1f421.png"), # 🐡
	preload("res://emoji/1f4f7.png"), # 📷
	preload("res://emoji/1f9ec.png"), # 🧬
	preload("res://emoji/1f4cc.png"), # 📌
	preload("res://emoji/1f4d0.png"), # 📐
	preload("res://emoji/2604.png"), # ☄
	preload("res://emoji/1f682.png"), # 🚂
	preload("res://emoji/26c4.png"), # ⛄
	preload("res://emoji/1f96a.png"), # 🥪
	preload("res://emoji/1f98b.png"), # 🦋
	preload("res://emoji/1f6a6.png"), # 🚦
	preload("res://emoji/1f451.png"), # 👑
	preload("res://emoji/1f913.png"),
	preload("res://emoji/1f92a.png"),
	preload("res://emoji/1f62c.png"),
	preload("res://emoji/1f60c.png"),
	preload("res://emoji/1f62e.png"),
	preload("res://emoji/1f929.png"),
	preload("res://emoji/1f92f.png"), # 🤯
]
const EDGE=Color("37394a")
const LIFE=.72
static var tints:Array[Color]=[]
static var outline=PackedVector2Array()

static func tint(id:int)->Color:
	if tints.is_empty():
		for i in FACES.size():
			var base:Color=Feedback.HUES[i]
			if i in [12,33]:base=Color("54b947")
			if i in [24,32]:base=Color("ffb100")
			if i==31:base=Color("ff5926")
			# Keep the colour family of the effect and vary the ink by slot.
			var shift=sin(i*2.4)*.024
			tints.append(Color.from_hsv(fposmod(base.h+shift,1.),clampf(base.s-.022*(i%6),.49,1.),clampf(base.v-.012*(i%5),.42,1.)))
	return tints[id]

static func _hex(c:Node2D,center:Vector2,r:float,ratio:float,color:Color,width:float):
	if outline.is_empty():
		for i in 7:outline.append(Vector2.UP.rotated(TAU*i/6.))
	c.draw_set_transform(center,0,Vector2.ONE*r)
	c.draw_colored_polygon(outline.slice(0,6),Color.WHITE)
	c.draw_polyline(outline,Color(color,.21),width/r,true)
	var u=clampf(ratio,0,1)*6
	var n=floori(u)
	var path=outline.slice(0,n+1)
	if n<6 and u-n>.00001:path.append(outline[n].lerp(outline[n+1],u-n))
	if path.size()>1:
		c.draw_polyline(path,color,width/r,true)
		if u<5.97:c.draw_circle(path[-1],width*.64/r,color,true,-1,true)
	c.draw_set_transform(Vector2.ZERO)

static func tile(c:Node2D,id:int,p:Vector2,r:float,ratio:float):
	if r<.5:return
	var hue=tint(id)
	_hex(c,p,r,ratio,hue,maxf(1.1,.148*r))
	Icons.draw(c,id,p,r*.657)

static func site(a,skip:=Vector2.INF)->Vector2:
	var behind:Vector2=-Vector2.from_angle(a.angle)
	var length:=84. if a.buffs.has(24) else 56.
	for offset in [.6,-.6,1.42,-1.42]:
		var q:Vector2=a.player+behind.rotated(offset)*length
		if not Rect2(22,23,356,574).has_point(q) or q.distance_to(skip)<46:continue
		if a.boss and a.boss.position.distance_to(q)<a.boss.radius+32:continue
		if a.boss and a.boss.duel:
			var duel=a.boss.duel
			if duel.targets().any(func(p):return p.distance_to(q)<42):continue
			if duel.busy() and Geometry2D.get_closest_point_to_segment(q,a.boss.position,duel.destination).distance_to(q)<34:continue
		if a.items.any(func(it):return it.p.distance_to(q)<44):continue
		var free:=true
		var rect:=Rect2(q-Vector2(27,26),Vector2(54,52))
		for d in a.dots:
			if rect.has_point(d.p) or Geometry2D.get_closest_point_to_segment(q,d.p,d.p+d.v*.35*a.pressure).distance_squared_to(q)<38*38:
				free=false
				break
		if free:return q
	return Vector2.INF

static func bubble(a):
	var id:int=a.picked_id
	var age:float=LIFE-a.picked_time
	var pulse:=1.0
	if a.view_motion:pulse=(.82+.18*smoothstep(0,.075,age)+.10*sin(PI*clampf(age/.16,0,1)))*(1-.58*smoothstep(.60,LIFE,age))
	var alpha:=1.0-smoothstep(.59,LIFE,age)
	var p=site(a)
	if not p.is_finite():return
	var x=signf(p.x-a.player.x)
	var y=signf(p.y-a.player.y)
	var color=Color(EDGE,alpha)
	a.draw_set_transform(p,0,Vector2.ONE*pulse)
	a.box(Rect2(-17,-16,34,32),Color(Color.WHITE,alpha),7,1,color)
	var tail=Vector2(-15*x,-22*y)
	a.poly([Vector2(-12*x,-14*y),tail,Vector2(-2*x,-14*y)],Color(Color.WHITE,alpha))
	a.path([Vector2(-12*x,-15.5*y),tail,Vector2(-2*x,-15.5*y)],color,1.3)
	a.draw_texture_rect(FACES[id],Rect2(-13,-13,26,26),false,Color(Color.WHITE,alpha))
	a.draw_set_transform(Vector2.ZERO)

static func rail(c,a,center:=756.):
	var slots=[]
	for id in a.durations:
		if a.buffs.has(id):slots.append([id,a.buffs[id]/a.durations[id]])
	if a.jet.charging:slots.append([60,a.jet.left(a)/a.jet.WIND])
	if a.paper.charge>0:slots.append([30,a.paper.charge/.8])
	for area in a.pools:
		if area.kind==4:slots.append([4,area.t/2.])
		if area.kind==7 and area.r>34:slots.append([7,area.t/3.])
	if a.picked_id==23 and a.picked_time>0:
		for id in a.children_ids:
			if not a.durations.has(id):slots.append([id,a.picked_time/.72])
	if slots.is_empty():return
	var spacing=minf(35,330./slots.size())
	for i in slots.size():
		var at=Vector2(200+(i-(slots.size()-1)*.5)*spacing,center)
		tile(c,slots[i][0],at,minf(13,spacing*.44),slots[i][1])

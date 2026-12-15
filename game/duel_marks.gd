extends RefCounted

const INK := Color("234262")
const BLUE := Color("157bb7")
const PAPER := Color.WHITE
const GOLD := Color("ffbe31")

static func crease(b,p:Vector2):
	var t:Vector2=p-b.position
	var face:=PackedVector2Array([t+Vector2(-14,-13),t+Vector2(12,-13),t+Vector2(12,13),t+Vector2(-14,13)])
	b.draw_colored_polygon(face,PAPER)
	b.draw_colored_polygon(PackedVector2Array([face[1],face[2],face[3]]),GOLD)
	b.draw_polyline(PackedVector2Array([face[3],face[0],face[1],face[2],face[3],face[1]]),INK,2.1,true)
	b.draw_line(t+Vector2(-5,10),t+Vector2(9,-4),INK,1.5,true)
	for i in 4:b.draw_arc(t,23,i*PI/2-.20,i*PI/2+.20,8,BLUE,2.,true)

static func _pin(b,point:Vector2,r:float,index:=0,active:=true):
	var p:Vector2=point-b.position
	var color:=BLUE if active else Color(INK,.42)
	for j in 4:
		var y:float=PI*.5*j
		b.draw_arc(p,r,y-.46,y+.46,8,color,2.1,true)
	if index==0:
		b.draw_arc(p,4.,0.,TAU,14,color,1.55,true)
	else:
		for i in index:
			b.draw_line(p+Vector2(i*5.-2.5*(index-1),-4),p+Vector2(i*5.-2.5*(index-1),4),color,2.,true)

static func _gate(b,g:Dictionary):
	var l:Vector2=g.l-b.position
	var r:Vector2=g.r-b.position
	var mid:Vector2=(l+r)*.5
	var n:Vector2=g.n
	var along:=l.direction_to(r)
	for side in [-1,1]:
		var p:Vector2=l if side==-1 else r
		var path:=PackedVector2Array([p-n*6-along*side*6,p-n*6,p+n*6,p+n*6-along*side*6])
		b.draw_polyline(path,Color(PAPER,.87),4.,true)
		b.draw_polyline(path,BLUE,2.1,true)
	b._chevron(mid+n*4,n,BLUE,4.8)
	b._chevron(mid-n*2,n,BLUE,4.8)

static func _track(b,origin:Vector2,end:Vector2):
	var f:=origin.direction_to(end)
	if f.is_zero_approx():return
	var n:=f.orthogonal()
	for i in [-1,1]:
		var offset:Vector2=n*i*7.-b.position
		b.draw_line(origin+offset,end+offset,Color(INK,.32),1.55,true)
	for i in range(18,int(origin.distance_to(end)),26):
		var q:Vector2=origin-b.position+f*i
		b.draw_line(q-n*4-f*2,q+n*4+f*2,Color(INK,.36),1.8,true)

static func _roles(c):
	var b=c.b
	for tag:String in c.actors:
		var actor=c.actor(tag)
		if actor.is_empty():continue
		var p:Vector2=actor.p-b.position
		var r:float=actor.r+3.
		if tag.begins_with("car") or tag.begins_with("tail"):
			var n:Vector2=actor.v.normalized()
			var f:Vector2=n.orthogonal()
			b.draw_line(p+n*4-f*6,p+n*4+f*6,INK,3.,true)
			b.draw_line(p+n*4+f*5,p-n*5+f*5,INK,1.6,true)
			b.draw_line(p+n*4-f*5,p-n*5-f*5,INK,1.6,true)
		elif tag.begins_with("iron") or tag.begins_with("corner") or tag.begins_with("horde"):
			b.draw_arc(p,r,.58,TAU-.58,18,INK,1.85,true)
		elif tag.begins_with("bubble") or tag in ["agent","other_bubble","reply","slow","fast","kite","spark","refract","shadow"]:
			b.draw_arc(p,r+1,0,TAU,20,INK,1.6,true)
			if tag.begins_with("bubble"):
				b.draw_arc(p,r+4,-2.8,-1.39,9,BLUE,1.65,true)
			elif tag=="fast":
				b._chevron(p+actor.v.normalized()*14,actor.v.normalized(),INK,4.)

static func _signs(c):
	var b=c.b
	var s:Dictionary=c.state
	var pts:Array=c.marks
	if c.key==1:
		crease(b,pts[0])
		return
	if s.has("gate"):_gate(b,s.gate)
	match c.id:
		2:
			var second:Vector2=pts[3] if s.cross else Vector2(clampf(c.a.player.x,30,370),pts[3].y)
			for i in 2:
				var src:Vector2=pts[i*2]-b.position
				var target:Vector2=(pts[1] if i==0 else second)-b.position
				var live:bool=i==0 or s.cross
				if b._round_time<c.notice+i*s.delay+.42:
					b.draw_dashed_line(src,target,Color(INK,.58 if live else .32),1.6,5.)
					b.draw_arc(target,7,0,TAU,16,BLUE if live else INK,1.5,true)
			if not s.cross:b._chevron(pts[3]-b.position,Vector2(-s.dir,0),BLUE,7.)
		3:pass
		29:
			_pin(b,pts[1],15,1,false)
			_pin(b,pts[0],20,2,true)
			if c.aiming:
				b.draw_dashed_line(s.source-b.position,s.initial-b.position,Color(INK,.54),1.7,5.)
				b.draw_line(Vector2(200,265)-b.position,Vector2(200,355)-b.position,BLUE,1.4,true)
				b._chevron(Vector2(200,310)-b.position,Vector2.RIGHT*s.side,BLUE,6.)
		13:
			var hub:Vector2=pts[0]-b.position
			for side in 2:
				for n in 2:
					var k:float=side*PI
					b.draw_arc(hub,14+n*6,k-1.07,k+1.07,18,INK if side else BLUE,2.35,true)
			var phase:float=c.elapsed-s.timer
			var hot:bool=phase>=1.4 and s.passed
			for j in 10:
				var angle:=j*TAU/10
				b.draw_arc(hub,76.,angle-.072,angle+.072,6,Color(BLUE,.75 if hot else .42),1.55,true)
			b.draw_line(hub-Vector2(5,0),hub+Vector2(5,0),INK,2.,true)
			if hot:b.draw_line(hub-Vector2(0,5),hub+Vector2(0,5),INK,2.,true)
		15:
			if not s.has("gate") and not s.exit and pts.size()==2:
				for v in pts:_pin(b,v,13.)
			if s.exit and not s.has("gate"):
				for v in pts:b._chevron(v-b.position,v.direction_to(Vector2(200,310)),BLUE,5.)
		23:
			var direction:Vector2=pts[0].direction_to(c.a.player) if c.aiming else pts[0].direction_to(pts[1])
			if b._round_time<c.notice+1.2:_track(b,pts[0],pts[0]+direction*645.)
			if c.quick and not c.aiming and b._round_time>1.0 and b._round_time<2.35:
				var second:=Vector2(400-pts[0].x,pts[0].y)
				_track(b,second,second+second.direction_to(c.lock)*645.)
		4,10,26,34,37,41:
			for i in pts.size():_pin(b,pts[i],18,i+1,s.step==i and b._round_time>=s.opens)
			if c.id==26 or c.id==34:
				var x:float=c.origin.angle_to_point(pts[0])
				var span:float=(pts[0]-c.origin).angle_to(pts[1]-c.origin)
				b.draw_arc(c.origin-b.position,c.origin.distance_to(pts[0]),x,x+span,26,Color(INK,.33),1.4,true)
		7:
			var start:float=c.origin.angle_to_point(pts[0])
			var arc:float=.62*s.sign
			for rad in [90,155]:b.draw_arc(c.origin-b.position,rad,start,start+arc,24,BLUE,1.6,true)
			b._chevron(pts[1]-b.position,(pts[1]-c.origin).normalized().rotated(s.sign*PI*.5),BLUE,6.)
		30,33,38,45,50,8,14,16,18,19,20,22,24,27,28,43,48:
			if not s.has("gate"):
				for point in pts:_pin(b,point,17.,0,false)
		51:
			if b._phase==0:crease(b,pts[0])
			elif not s.has("gate"):
				for point in pts:_pin(b,point,14.,0,false)
		_:
			for point in pts:
				if c.id==42:crease(b,point)
				else:_pin(b,point,22 if c.id!=44 else 34)
			if c.aiming and s.has("vane") and s.vane.distance_to(s.target)>32:
				_pin(b,s.vane,12.,1)
			if c.id in [9,25,32] and not c.aiming:
				b.draw_dashed_line(Vector2.ZERO,s.aim-b.position,Color(INK,.46),1.4,6.)
			if c.id==49 and not c.aiming:
				b.draw_arc(c.origin-b.position,c.origin.distance_to(s.land),c.origin.angle_to_point(s.land)-.36,c.origin.angle_to_point(s.land)+.36,30,BLUE,1.6,true)

static func draw(c):
	var b=c.b
	if c.aiming and c.id!=23:
		var d:Vector2=c.projection(c.a.player)-b.position
		if d.length()>1:
			b.draw_dashed_line(Vector2.ZERO,d,Color(INK,.55),1.4,4.)
			b.draw_arc(d,8.,0,TAU,24,INK,1.7,true)
	if c.active() or c.sweeping():
		_signs(c)
		_roles(c)
	if c.stun>0:
		for i in 3:
			var q:=Vector2(19*(i-1),-b.radius-13+abs(i-1)*5)
			b.draw_line(q-Vector2(0,5),q+Vector2(0,5),GOLD,2.7,true)
			b.draw_line(q-Vector2(4,0),q+Vector2(4,0),GOLD,2.7,true)

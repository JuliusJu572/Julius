extends RefCounted
## Geometry follows the same time consumed by ordinary shots, including
## local frost, web slowdown and reversal. No dependency on a live boss.
const MID:=Vector2(200,310)

static func factor(t:float)->float:
	if t<1.45:return 1.-.56*maxf(0,t)/1.45
	if t<1.67:return .44
	return .44+.56*(t-1.67)/1.20

static func travel(d:Dictionary,dt:float)->bool:
	var state:Dictionary=d.boss_curve
	match state.type:
		"release":
			state.clock+=maxf(0.,dt)
			if state.clock>=state.duration:
				d.kind=0
				d.erase("boss_curve")
			return false
		"iris":
			if dt<0:state.rewound=true
			var t:float=state.t
			state.t=maxf(0.,t+dt)
			var motion:Vector2=state.radius*(factor(state.t)-factor(t))
			d.p+=motion
			if absf(dt)>.000001:d.v=motion/dt
			return true
	return false

static func meet(a:Dictionary,b:Dictionary,limit:float)->bool:
	var p:Vector2=a.boss_prev-b.boss_prev
	var q:Vector2=a.p-b.p
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO,p,q).length_squared()<=limit*limit

static func open(c,l:Vector2,r:Vector2,normal:Vector2,min_width:=40.,max_width:=INF)->bool:
	var span:=l.distance_to(r)
	if span<min_width or span>max_width:
		c.state.erase("gate")
		return false
	var prev:Dictionary=c.state.get("gate",{})
	if prev.is_empty() or prev.n.dot(normal)<.7:
		c.state.gate={"l":l,"r":r,"n":normal,"progress":0.,"side":0.}
	else:
		prev.prior=(prev.l+prev.r)*.5
		prev.l=l
		prev.r=r
		prev.n=normal
	c.marks.assign([l,r])
	return true

static func pass_gate(c,p:Vector2,q:Vector2)->bool:
	if not c.state.has("gate"):return false
	var g:Dictionary=c.state.gate
	var n:Vector2=g.n
	var mid:Vector2=(g.l+g.r)*.5
	var prior:Vector2=g.get("prior",mid)
	g.erase("prior")
	var last:float=n.dot(p-prior)
	var next:float=n.dot(q-mid)
	var advance:float=n.dot(q-p)
	if advance<-.01:
		g.progress=0.
		return false
	if last<=0 and advance>0:g.progress+=advance
	if last>0 or next<=0 or g.progress<14 or advance<.0001:return false
	var f:float=-last/(next-last)
	var hit:=p.lerp(q,f)
	var along:=hit-prior.lerp(mid,f)
	if absf(along.dot(g.l.direction_to(g.r)))>g.l.distance_to(g.r)*.5:return false
	c.state.advance=g.progress
	c.state.erase("endpoints")
	c.state.erase("gate")
	return true

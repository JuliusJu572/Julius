extends RefCounted
## ID 13. Draw over the pigment, never overwrite the color used by the ink,
## the eyedropper or the death frame. Coordinates are in the 400 x 620 field.
const RATE := .37
const DELAY := .5
const HUB := Vector2(174,238)
const THREAD := Color("5577a7")
const DARK := Color("253452")
const PALE := Color("c4c9ce")
const GREY := Color("7a818b")
const CUT := -.31 * PI
const PINS := [Vector2(183,-2),Vector2(402,12),Vector2(402,221),Vector2(402,562),
	Vector2(145,622),Vector2(-2,505),Vector2(-2,205),Vector2(8,-2)]
const LOOPS := [.104,.235,.417,.642,.907]
static var ribs := PackedVector2Array()
static var loops: Array[PackedVector2Array] = []


static func _weave() -> void:
	# Share the same endpoints at every intersection. Pull the middle of
	# each strand inward to give the web scalloped sides instead of polygons.
	for end: Vector2 in PINS:
		ribs.append(HUB)
		ribs.append(end)
	for k in LOOPS.size():
		var silk := PackedVector2Array()
		for i in PINS.size():
			var a := _knot(i,k)
			var b := _knot((i+1)%PINS.size(),k)
			var mid := ((a+b)*.5).lerp(HUB,.24)
			for j in 12:
				var t := float(j)/12
				silk.append(a.lerp(mid,t).lerp(mid.lerp(b,t),t))
		silk.append(silk[0])
		loops.append(silk)


static func _knot(i: int, k: int) -> Vector2:
	return HUB.lerp(PINS[i],LOOPS[k]*(1.0+.037*sin(3.0*i+1.6*k)))


static func draw(a) -> void:
	if loops.is_empty(): _weave()
	var left: float = a.buffs[13]
	var age: float = a.durations.get(13,left)-left
	var t := age if a.view_motion else 0.0
	var alpha := (1.0 if not a.view_motion else .18+.82*smoothstep(0,.3,left))
	a.draw_multiline(ribs,Color(THREAD,.26*alpha),1.1,true)
	for k in loops.size():
		var open := smoothstep(.044*k,.044*k+.15,t) if a.view_motion else 1.0
		if open<=0: continue
		a.draw_polyline(loops[k],Color(THREAD,(.41-.047*k)*alpha*open),1.25,true)
		# A couple of dewdrops catch the light on opposite sides of each loop.
		for side in 2:
			var p := loops[k][12*((3*k+4*side)%8)]
			a.disk(p,2.2,Color(Color.WHITE,alpha*open))
			a.ring(p,1.65,Color(THREAD,.6*alpha*open),1.0)
	var length := 31.0
	if a.view_motion:
		length = 31*smoothstep(0,.38,t)+3.5*sin(t*4.1)
	var spider := HUB+Vector2(2.3*sin(t*2.7),length)
	a.line(HUB,spider,Color(DARK,.69*alpha),1.25)
	a.disk(HUB,3.2,Color(THREAD,.66*alpha))
	a.draw_set_transform(spider,.055*sin(3.8*t))
	# Legs fold in pairs. A gold hourglass makes the tiny silhouette readable.
	var navy := Color(DARK,alpha)
	var white := Color(Color.WHITE,alpha)
	for side in [-1.0,1.0]:
		for i in 4:
			var dy := i*4.0 - 5.6
			var knee := Vector2(side*(11.0-absf(dy)*.42),dy*1.38)
			var tip := Vector2(side*(16-absf(dy)*.68),dy*2.42+sin(7*t+i*PI)*1.2)
			a.path([Vector2(side*3,dy*.60),knee,tip],navy,1.9)
	a.disk(Vector2(0,-4),8.3,white)
	a.disk(Vector2(0,-4),7.1,navy)
	for side in [-1,1]:
		a.poly([Vector2(-3.1,-4+side*3.3),Vector2(3.1,-4+side*3.3),Vector2(0,-4)],Color("ffbd27",alpha))
	a.disk(Vector2(0,5),5.4,navy)
	for side in [-1,1]: a.disk(Vector2(side*2.2,5.5),1.4,white)
	a.draw_set_transform(Vector2.ZERO)


static func shade(a, p: Vector2, radius: float, d: Dictionary) -> void:
	if radius<.5: return
	var c: Color = d.col
	var silver := PALE if c.get_luminance()<.32 else GREY
	if d.kind == 7:
		a.draw_arc(p,radius+1,CUT,CUT+PI,18,silver,1.8,true)
	elif d.get("shape","") == "heart":
		a.disk(p+Vector2(3.8,-2.6),5,silver)
		a.poly([p+Vector2(0,-.4),p+Vector2(8,-.4),p+Vector2(0,11)],silver)
	else:
		# A half-width arc at half-radius covers exactly one semicircle.
		a.draw_arc(p,radius*.5,CUT,CUT+PI,16,silver,radius,true)

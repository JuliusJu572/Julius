extends RefCounted
## A green seal opens into three yellow folds when the guard breaks.
const LEAF := Color("72bd43")
const DEEP := Color("38a459")
const LIME := Color("acd94c")
const GOLD := Color("ffdc18")
const AMBER := Color("ffac12")
const RADIUS := 18.36
const ROOM_RADIUS := 22.71
const LIFE := 2.4
const GRASS := Color("79c456")
const SUN := Color("ffda08")


# Split along a single crease to give a small yellow mark a readable silhouette.
static func _fold(a: Node2D, p: Vector2, v: Vector2, length: float, width: float, alpha: float) -> void:
	var n := v.orthogonal()*width
	var tip := p + v*length
	var heel := p - v*length*.55
	a.draw_colored_polygon(PackedVector2Array([heel,p+n,tip,p-n]),Color(GOLD,alpha))
	a.draw_colored_polygon(PackedVector2Array([heel,p-n,tip]),Color(AMBER,alpha*.64))


static func guard(a, p: Vector2, t: float, layers: int, reactive: bool) -> void:
	if layers < 1 and not reactive: return
	var r := RADIUS if a.level == 0 else ROOM_RADIUS
	# The outer edge of the leaf stroke sits on the trigger radius at rest.
	if a.view_motion and t < .3:
		var x := clampf(t/.3,0,1)-1.0
		r *= 1.0 + .24*x*x*(2.70158*x+1.70158)
	var angle := PI*.25 + (.51*t if a.view_motion else 0.0)
	if reactive:
		# Fade the four sensing arcs out at the trigger edge. No extra orbiters.
		var u := fposmod(t,1.28)/1.28 if a.view_motion else .6
		var alpha := .23+.49*sin(u*PI)
		for i in 4:
			var at := angle + PI*.5*i
			a.draw_arc(p, r+1.8+2.5*u, at-.42, at+.42, 14, Color(DEEP,alpha),1.65,true)
	a.draw_circle(p,r-1.3,Color(LIME,.085),true,-1,true)
	if layers >= 2:
		a.draw_arc(p,r-5.1,0,TAU,52,DEEP,1.55,true)
	a.draw_arc(p,r-1.3,0,TAU,52,Color(Color.WHITE,.94),4.8,true)
	if not reactive:
		for j in 4:a.draw_arc(p,r-1.3,j*PI*.5+.09,(j+1)*PI*.5-.09,14,LEAF,2.6,true)
		return
	a.draw_arc(p,r-1.3,0,TAU,52,LEAF,2.6,true)
	for i in 4:
		var v := Vector2.from_angle(angle+i*PI*.5)
		_fold(a,p+v*(r-3.1),-v,4.6,3.6,1.0)


# The opaque folds breathe inside a fixed clearing radius.
static func pulse(age: float) -> float:
	return 1.0 - .5*pingpong(maxf(0.0,age),.4)


# Asymmetric bends on the upper lip, the right-hand point and the long lower hem.
# Sizes are fractions of the active clearing radius.
static var _ribbons := [
	PackedVector2Array([Vector2(-.84,-.50),Vector2(-.64,-.88),Vector2(-.06,-.94),
		Vector2(.25,-.54),Vector2(-.16,-.76),Vector2(-.6,-.72)]),
	PackedVector2Array([Vector2(.60,-.80),Vector2(.83,-.64),Vector2(1.01,-.26),
		Vector2(.97,-.04),Vector2(.79,-.38),Vector2(.71,-.10),Vector2(.26,.09),Vector2(.51,-.21)]),
	PackedVector2Array([Vector2(-.60,0),Vector2(-.69,.54),Vector2(-.50,.77),
		Vector2(-.03,.80),Vector2(.69,.56),Vector2(.12,.96),Vector2(-.60,.96),Vector2(-.87,.59)])
]


static func cloud(a, p: Vector2, r: float, age: float) -> void:
	if age < 0.0 or age >= LIFE or r <= 0.0: return
	var radius := r*pulse(age) if a.view_motion else r
	if radius < r-.5:
		a.draw_circle(p,r,Color(GRASS,.12),true,-1,true)
		a.draw_arc(p,r,0,TAU,72,Color(LEAF,.44),1.2,true)
	a.draw_circle(p,radius,GRASS,true,-1,true)
	var theta := age*.76 if a.view_motion else 0.0
	var pose := Transform2D(theta,Vector2.ONE*radius,0.0,p)
	for ribbon in _ribbons:
		var fold: PackedVector2Array = pose*ribbon
		a.draw_colored_polygon(fold,SUN)
		fold.append(fold[0])
		a.draw_polyline(fold,SUN,.88,true)
	if not a.view_motion or age >= .5: return
	# Lift only three short wisps off the rim. The disc stays solid beneath them.
	var u := age*2
	var reach := 1.0-(1.0-u)*(1.0-u)
	var fade := 1.0-smoothstep(.18,1,u)
	for i in 3:
		var angle: float = [.32,3.34,5.10][i] + theta
		var v := Vector2.from_angle(angle)
		var at := radius + r*(.055+.21*reach)
		var span := .29-.20*reach
		a.draw_arc(p,at,angle-span,angle+span,12,Color(GRASS,.82*fade),3.7*fade+.4,true)
		if fade > .04:
			_fold(a,p+v*(at+4+7*reach),v,4.8,2.7,fade)

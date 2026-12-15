extends RefCounted
## Geometry and catalog for the new paper formations. The contour samples
## are cached by shape and density only. A source owns its own heading.
const FIRST := 30
const QUEUE := 40
const WINDUP := 1.05
const LIMIT := 7.0
const RADIUS := 5.8
const DENSITY := [1.12,1.,.96]
# title, rating, motion, middle count, half range, interval, turn / stamp age, tip
const ROWS := [
	["方糖",1,"断边",32,4,1.46,0.,"沿圆角绕行，从断边折入"],
	["三尖帆",2,"切角",30,4,1.55,.12,"从凹进的帆边切往另一侧"],
	["七瓣铃",2,"错半瓣",42,4,1.68,PI/7,"在两瓣之间落脚，下一圈会转半瓣"],
	["蜗牛壳",2,"螺线",34,4,1.75,.27,"沿最外侧的螺线飞出去"],
	["织布梭",3,"交织",38,4,1.82,.16,"看准交叉点，先穿较宽的一格"],
	["双螺卷",3,"双臂",36,4,1.88,.31,"从双臂之间绕出，别停在中心"],
	["星芒",2,"尖角",32,4,1.48,.36,"避开尖端，沿内凹边小步移动"],
	["三叶结",3,"绕结",36,4,1.76,.12,"避开交点，跟着下个绳圈走"],
	["波浪邮票",1,"波谷",40,4,1.55,.18,"等边缘拉直，从波谷切入"],
	["扭绳",2,"分叉",32,4,1.66,.05,"先走两股线之间，再从分叉口出去"],
	["彩带长龙",1,"摆尾",18,4,2.52,2.42,"让过前排，跟着尾巴换边"],
	["人字接力",1,"翼列",24,4,2.73,2.1,"让过领队，再向两翼之间靠"],
	["双股编发",2,"交叉",24,4,2.92,2.74,"避开交织点，在展开时换边"],
	["错拍阶梯",2,"错拍",24,4,2.75,2.83,"顺着阶梯，一次只上一阶"],
	["拉开窗帘",1,"开合",20,4,3.05,1.89,"趁两侧拉开时穿过中线"],
	["拱桥",2,"错口",22,4,2.65,2.18,"先到拱顶下方，瞄准断开的那一段"],
	["交错短列",2,"左右穿行",24,4,2.46,1.16,"让过横队尾端，再向上飞"],
	["雨伞",1,"伞柄",24,4,3.02,2.72,"避开伞柄，沿伞面一侧穿过"],
	["拉链分流",2,"分流",24,4,2.55,1.74,"沿拉开的中缝向前飞"],
	["回旋旗队",3,"公转",24,4,3.15,3.38,"从两支小队之间穿过"],
]
static var _arcs := {}


static func column(key:int) -> Array:
	var result := []
	for row in ROWS:
		result.append([WINDUP,row[5]] if key==5 else row[key])
	return result


static func count(id:int, density:int) -> int:
	var row:Array = ROWS[id-FIRST]
	return row[3] + (density-1)*row[4]


static func interval(id:int, density:int) -> float:
	return ROWS[id-FIRST][5]*DENSITY[density]


static func batches(id:int) -> int:
	return 3 if id>=QUEUE else 4


# Expire the oldest generation before a third joins
# that route. Keep the last two generations flying after the beacon ends.
static func lifetime(id:int, density:int, k:int) -> float:
	if k+2 >= batches(id): return LIMIT
	return minf(LIMIT,2.*interval(id,density)-1./60)


static func _sg(v:float) -> float:
	return signf(v)*sqrt(absf(v))


static func curve(id:int, u:float, branch:int) -> Vector2:
	var a := TAU*u
	var c := cos(a)
	var s := sin(a)
	match id:
		30: return Vector2(_sg(c),.82*_sg(s))
		31: return Vector2(2*c+cos(2*a),2*s-sin(2*a))/3.
		32: return Vector2(c,s)*(.79+.21*cos(7*a))
		33: return Vector2.from_angle(1.47*a)*(.29+.71*u)
		34: return Vector2(sin(3*a+.42),.82*sin(2*a))
		35: return Vector2.from_angle(.84*a+branch*PI)*sqrt(.06+.94*u)
		36: return Vector2(c*c*c,s*s*s)
		37: return Vector2(s+2*sin(2*a),c-2*cos(2*a))/3.
		38: return Vector2(c,.73*s)*(.87+.09*cos(8*a))
		39:
			var z := 2*u-1
			return Vector2(z,.39*sin(1.4*PI*z+branch*PI)+(.22 if branch==0 else -.22))
	return Vector2.ZERO


static func _samples(id:int, density:int) -> PackedVector2Array:
	var key := id*3 + density
	if _arcs.has(key): return _arcs[key]
	var branches := 2 if id in [35,39] else 1
	var n := count(id,density)/branches
	var divisions := n-1 if id in [33,35,39] else n
	var samples := PackedVector2Array()
	for branch in branches:
		var arc := PackedFloat64Array([0.])
		var prev := curve(id,0.,branch)
		for j in range(1,513):
			var point := curve(id,j/512.,branch)
			arc.append(arc[j-1]+point.distance_to(prev))
			prev=point
		var j := 1
		for i in n:
			var length := arc[512]*i/divisions
			while j<512 and arc[j]<length: j+=1
			var u := (j-1+inverse_lerp(arc[j-1],arc[j],length))/512.
			samples.append(curve(id,u,branch))
	_arcs[key]=samples
	return samples


static func vectors(id:int, density:int, k:int, heading:float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var turn:float = ROWS[id-FIRST][6]*k
	var axis := Vector2.from_angle(heading+k*.16)
	for point in _samples(id,density):
		if point.length_squared()<.135*.135: continue
		var v := point.rotated(turn)*148.
		if absf(axis.angle_to(v))<.35: continue
		var keep := true
		for other in result:
			if other.distance_squared_to(v)<64:
				keep=false
				break
		if keep: result.append(v)
	return result


static func indices(id:int, n:int, k:int) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in n:
		if id==45:
			# Cut in screen coordinates so the odd-wave reflection does not
			# cancel the deliberate left/right change of the arch opening.
			var w := (2.*i/(n-1)-1.)*(-1. if k%2 else 1.)
			if absf(w-.31*cos(k*PI))<.15: continue
		ids.append(i)
	return ids


# All formations enter from off the paper. Y is strictly increasing except
# for short rows, whose horizontal distance is strictly increasing instead.
static func position(id:int, n:int, k:int, i:int, t:float) -> Vector2:
	var j := i/2
	var h := n/2
	var u := float(j)/(h-1)
	var side := -1. if i%2==0 else 1.
	var y := -16.+138.*t
	var p:Vector2
	match id:
		40: p=Vector2(200+109*sin(2.55*t-.29*i+k),y-13*i)
		41: p=Vector2(200+side*(32+121*u)+18*sin(2*t),y-115*u-52*int(j>=h*.5))
		42: p=Vector2(200+side*113*sin(2.2*t-3.9*u+k),y-228*u)
		43: p=Vector2(42+61*(i%6)+16*cos(2*t),y-64*(i/6)-12*(i%6))
		44: p=Vector2(200+side*(30+47*(1+sin(1.8*t-2*u))),y-155*u)
		45:
			var w := 2.*i/(n-1)-1.
			p=Vector2(200+166*w,y-124*(1.-w*w))
		46:
			var group := i/6
			var x := -16+147*t-18*(i%6)
			p=Vector2(x if group%2==0 else 400-x,91+127*group+23*sin(t+group))
		47:
			y-=136
			if i<n-6:
				var a := i*PI/(n-7)
				p=Vector2(200+141*cos(a),y-94*sin(a))
			else: p=Vector2(200+17*sin(2*t),y+25+18*(i-n+6))
		48: p=Vector2(200+side*(39+52.5*(1+tanh(2.1*t-2.4-2*u))),y-209*u)
		49:
			var f := i/4
			var beta := PI*.5*(i%4)+2*t
			p=Vector2(200+115*sin(1.6*t-1.4*f)+27*cos(beta),y-30+27*sin(beta)-66*f)
	if k%2: p.x=400-p.x
	return p


static func stamp(id:int, density:int) -> PackedVector2Array:
	var n := count(id,density)
	var t:float = ROWS[id-FIRST][6]
	var dots := PackedVector2Array()
	for i in indices(id,n,0): dots.append(position(id,n,0,i,t))
	return dots

extends RefCounted
## 30 enamel pins in Medals.CATALOG order. Each page has a distinct die shape.
## The two encounter medallions use the same Noto Emoji as the actual bosses.
const ANGRY := preload("res://emoji/1f621.png")
const LAUGH := preload("res://emoji/1f602.png")
const NAVY := Color("1d2751")
const BLUE := Color("3977f7")
const ICE := Color("9ee5ff")
const GOLD := Color("ffbe21")
const LEMON := Color("ffec72")
const ORANGE := Color("f3721c")
const RED := Color("f94653")
const MINT := Color("22dfa4")
const TEAL := Color("047d82")
const PINK := Color("ff6fbc")
const PURPLE := Color("8756eb")
const WHITE := Color("fffdf5")
const INK := Color("2c3762")


static func draw(canvas: Node2D, id: int, center: Vector2, radius: float, earned: bool) -> void:
	if id < 0 or id >= 30 or radius <= 0:
		return
	var art := Pin.new(canvas, center, radius, earned)
	art.enamel(id / 6)
	art.motif(id)


class Pin:
	var c: Node2D
	var origin: Vector2
	var scale: float
	var full: bool
	var painting_rim := true

	func _init(canvas: Node2D, center: Vector2, radius: float, earned: bool):
		c = canvas
		origin = center
		scale = radius / 48.0
		full = earned

	func tint(col: Color) -> Color:
		if full: return col
		# Retain enough color and contrast to preview a locked badge.
		var v := col.get_luminance()
		var grey := Color(v, v, v)
		if painting_rim:
			return grey.lerp(col, 0.70).lerp(Color("eef0fa"), 0.24)
		return grey.lerp(col, 0.78).lerp(Color("f2f5fb"), 0.17)

	func point(x: float, y: float) -> Vector2:
		return origin + Vector2(x, y) * scale

	func dot(x: float, y: float, radius: float, col: Color):
		c.draw_circle(point(x, y), radius * scale, tint(col), true, -1.0, true)

	func points(xy: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for j in range(0, xy.size(), 2):
			out.append(point(xy[j], xy[j + 1]))
		return out

	func fill(pts: PackedVector2Array, col: Color):
		var paint := tint(col)
		c.draw_colored_polygon(pts, paint)
		pts.append(pts[0])
		c.draw_polyline(pts, paint, 0.6, true)

	func poly(col: Color, xy: Array):
		fill(points(xy), col)

	func line(col: Color, w: float, xy: Array):
		var pts := points(xy)
		c.draw_polyline(pts, tint(col), w * scale, true)
		for pos in pts:
			c.draw_circle(pos, w * scale * 0.5, tint(col), true, -1, true)

	func arc(col: Color, w: float, x: float, y: float, r: float, a: float, b: float):
		c.draw_arc(point(x, y), r * scale, deg_to_rad(a), deg_to_rad(b), 40, tint(col), w * scale, true)

	func oval(x: float, y: float, xrad: float, yrad: float, col: Color):
		var pts := PackedVector2Array()
		for j in 36:
			pts.append(point(x, y) + Vector2.from_angle(j * TAU / 36) * Vector2(xrad, yrad) * scale)
		fill(pts, col)

	func star(x: float, y: float, r: float, col: Color, n := 5, waist := 0.5, angle := -PI/2):
		var pts := PackedVector2Array()
		for j in n * 2:
			var ray := r * (1.0 if j % 2 == 0 else waist)
			pts.append(point(x, y) + Vector2.from_angle(j * PI / n + angle) * ray * scale)
		fill(pts, col)

	func glint(x: float, y: float, r: float, col := WHITE):
		star(x, y, r, col, 4, 0.29)

	func plane(x: float, y: float, r: float, col: Color, angle: float):
		var f := Vector2.from_angle(angle)
		var side := Vector2(-f.y, f.x)
		var tip := point(x, y) + f * r * scale
		var back := point(x, y) - f * r * .68 * scale
		var spine := point(x, y) - f * r * .27 * scale
		fill(PackedVector2Array([tip, back - side * r * .70 * scale, spine]), col)
		fill(PackedVector2Array([tip, back + side * r * .70 * scale, spine]), col.lerp(NAVY, .25))
		fill(PackedVector2Array([tip, spine, back + side * r * .16 * scale]), NAVY)

	func cloud(x: float, y: float, r: float):
		dot(x-r*.65, y, r*.35, WHITE)
		dot(x, y-.21*r, r*.56, WHITE)
		dot(x+r*.55, y, r*.35, WHITE)
		line(WHITE, r*.65, [x-r*.66, y, x+r*.55, y])

	func seal(family: int, radius: float, depth: float, col: Color):
		var pts := PackedVector2Array()
		match family:
			0:
				dot(0, depth, radius, col)
				return
			1, 4:
				# Scalloped gallery sticker and faceted championship rosette.
				var n := 72 if family == 1 else 20
				for j in n:
					var a := j * TAU / n - PI/2
					var facet := .95 + .05*cos(12*a) if family == 1 else (1.0 if j%2 == 0 else .88)
					pts.append(point(0,depth) + Vector2.from_angle(a) * radius * facet * scale)
			2:
				for j in 6:
					var d := Vector2.from_angle(PI*j/3.0 - PI/2)
					pts.append(point(0,depth) + d * Vector2(1.055,1.0) * radius * scale)
			3:
				for p in [Vector2(0,-.94),Vector2(.88,-.67),Vector2(.83,.20),Vector2(.57,.67),
						Vector2(0,1),Vector2(-.57,.67),Vector2(-.83,.20),Vector2(-.88,-.67)]:
					pts.append(point(0,depth) + p * radius * scale)
		fill(pts, col)

	func enamel(family: int):
		var face: Color = [BLUE, PURPLE, Color("fc604b"), Color("0aa798"), Color("3d358b")][family]
		var rim: Color = [ICE, Color("e0beff"), Color("ffd78b"), Color("a1f4db"), GOLD][family]
		var base: Color = [Color("294dbd"), Color("6730ac"), Color("c53747"), TEAL, Color("cc6124")][family]
		seal(family, 45, 2.3, base)
		seal(family, 45, -1.5, rim)
		if family == 4:
			dot(0, -1, 35, ORANGE)
			dot(0, 0, 33, face)
			arc(LEMON, 2, 0,-1,36,204,287)
		else:
			seal(family, 39, -1, face)
		match family:
			0:
				arc(WHITE, 2.7, 0,-1.5,42,203,263)
				dot(3,-43.3,1.45,WHITE)
			1:
				arc(WHITE, 2.4,-10,-29,11,193,253)
				dot(-2,-44,1.5,WHITE)
			2:
				line(WHITE, 2.6, [-32,-26,-5,-41])
			3:
				line(WHITE, 2.5, [-34,-31,-6,-40])
			4:
				glint(-30,-26,5)
				glint(30,24,4)

	func motif(id: int):
		painting_rim = false
		match id:
			0: # First lift
				cloud(-10,17,18)
				cloud(11,15,12)
				plane(0,-8,23,WHITE,-1.28)
				glint(-20,-14,6,LEMON)
				dot(21,-6,2.5,LEMON)
			1: # Wind
				for j in 3:
					line(ICE, 4, [-27-j%2*5,-9+j*10,-13+j*3,-9+j*10])
				plane(9,0,21,WHITE,-.25)
				poly(GOLD, [-23,21,-7,14,-8,19,7,16,-12,28,-11,22])
			2: # Long distance
				dot(-3,1,23,INK)
				dot(-3,-1,22,ICE)
				poly(TEAL, [-22,-11,-15,-19,-7,-22,-3,-19,-11,-9,-6,-6,-9,2,-20,1])
				poly(TEAL, [1,-17,12,-16,17,-8,10,-3,12,5,4,16,1,9,-5,3,3,-4,-3,-10])
				arc(WHITE,2.3,-3,-1,20,190,248)
				line(GOLD, 3.1, [-31,7,-27,13,-19,14,-6,11,12,2,21,-6])
				plane(21,-11,12,WHITE,-1.0)
				glint(-21,-22,5)
			3: # Pocket console
				poly(NAVY,[-18,-23,18,-23,18,18,9,27,-18,27])
				poly(WHITE,[-17,-24,17,-24,17,15,9,24,-17,24])
				poly(NAVY,[-13,-20,13,-20,13,-2,-13,-2])
				plane(-1,-11,9,LEMON,-.70)
				line(INK,3.5,[-13,10,-4,10])
				line(INK,3.5,[-8.5,5.5,-8.5,14.5])
				dot(6,12,3,RED)
				dot(12,7,3,RED)
				glint(22,-18,6,LEMON)
				glint(-24,-9,4)
			4: # Single wing
				poly(ICE,[-25,14,-19,-8,-6,-17,28,-24,22,-13,9,-6,21,-7,14,4,4,7,11,9,1,18,-18,23])
				poly(WHITE,[-25,14,-18,-7,-5,-15,29,-26,22,-16,-7,-2,-14,12])
				poly(WHITE,[-15,12,21,-9,16,-1,-5,11])
				poly(WHITE,[-10,19,11,7,6,14,-3,18])
				glint(-24,-17,6,LEMON)
				glint(18,15,5)
			5: # Relay
				for j in 3:
					var a := j*TAU/3 - PI/2
					var col: Color = [LEMON,WHITE,MINT][j]
					arc(col, 5,0,0,22,rad_to_deg(a),rad_to_deg(a)+64)
					var tip := Vector2.from_angle(a+1.16)*22
					plane(tip.x,tip.y,11,col,a+PI*.85)
				star(0,0,10,WHITE)
			6: # Rainbow wake
				for j in 4:
					arc([RED,GOLD,MINT,ICE][j],4.5,10,18,39-j*5,179,263)
				plane(9,-10,19,WHITE,-.48)
				glint(7,15,8,LEMON)
				dot(19,9,2.2,WHITE)
			7: # Fireworks
				for center in [Vector2(-7,3), Vector2(16,-15)]:
					var r := 20.0 if center.x < 0 else 11.0
					for j in 8:
						var v := Vector2.from_angle(PI*j/4.0)
						var col: Color = [LEMON,WHITE,PINK,ICE][j%4]
						var a:Vector2 = center+v*r*.4
						var b:Vector2 = center+v*r*.8
						line(col, r*.17, [a.x,a.y,b.x,b.y])
						dot(center.x+v.x*r*1.1,center.y+v.y*r*1.1,r*.08,col)
					glint(center.x,center.y,r*.3)
			8: # Spilled ink
				poly(INK,[-25,9,-22,-3,-10,-20,-4,-29,7,-13,13,0,10,12,-6,16])
				dot(-6,8,16,INK)
				dot(-14,8,10,INK)
				arc(ICE, 3.3,-7,6,12,143,205)
				dot(18,-14,5.7,MINT)
				dot(21,-2,2.7,WHITE)
				line(WHITE, 4.5,[-17,18,-8,16,4,19,17,19,24,14])
				line(ICE,3,[-9,24,3,26,14,25])
			9: # Packed crate
				for j in 3:
					var x := (j-1)*14
					var y := -15.0 if j==1 else -7.0
					star(x,y,10,[MINT,LEMON,PINK][j],6,.87)
					glint(x-2,y-2,4)
				poly(ORANGE,[-21,-4,21,-4,19,20,0,25,-19,20])
				poly(GOLD,[-21,-4,0,2,0,25,-19,20])
				poly(LEMON,[-21,-5,0,0,-7,10,-30,3])
				poly(LEMON,[0,0,21,-5,30,3,7,10])
				glint(17,-21,6)
			10: # Coins
				for j in 3:
					var y := 17-j*9
					oval(-8,y,17,7,ORANGE)
					oval(-8,y-4,17,6,GOLD)
					oval(-8,y-6,15,4,LEMON)
				dot(8,-7,17,ORANGE)
				dot(10,-9,17,GOLD)
				arc(LEMON,3.2,10,-9,14,0,360)
				star(10,-9,9,ORANGE)
				glint(-19,-17,6)
			11: # Gallery
				oval(-2,-2,25,22,WHITE)
				dot(14,14,11,PURPLE)
				dot(2,6,5,PURPLE)
				for j in 5:
					var v := Vector2.from_angle(-3.5+j*.72)*16
					dot(v.x-2,v.y-2,4.6,[PINK,RED,GOLD,MINT,BLUE][j])
				poly(ORANGE,[5,25,25,1,28,2,11,28])
				dot(8,22,4,ICE)
				poly(INK,[0,29,2,23,6,21,9,25,6,29])
			12: # Open door
				poly(INK,[-18,20,-18,-24,17,-24,17,20])
				poly(LEMON,[-13,-19,12,-19,12,15,27,23,-22,23,-13,15])
				poly(WHITE,[-14,-19,5,-13,5,25,-14,19])
				dot(-1,5,2.8,INK)
				glint(18,-12,8)
			13,14: # The same emoji encountered in the arena
				var icon: Texture2D = ANGRY if id==13 else LAUGH
				var r := 27.0
				c.draw_texture_rect(icon,Rect2(point(-r,-r),Vector2.ONE*2*r*scale),
						false,Color.WHITE if full else Color(.95,.96,1,.78))
				if id==13:
					for side in [-1,1]:
						line(WHITE,3.2,[side*21,-14,side*25,-19,side*22,-22])
				else:
					glint(-24,-16,6,LEMON)
					glint(25,-11,4,WHITE)
			15: # Letter
				poly(LEMON,[-24,-14,0,-29,24,-14,24,14,-24,14])
				poly(WHITE,[-24,-14,24,-14,24,17,-24,17])
				poly(ICE,[-24,-14,0,4,24,-14,24,17,-24,17])
				poly(WHITE,[-24,17,0,-1,24,17])
				dot(0,2,8.2,RED)
				star(0,2,5.6,LEMON)
			16: # Last chapter
				poly(INK,[-26,-15,26,-15,26,17,6,17,0,21,-6,17,-26,17])
				poly(WHITE,[-23,-19,-8,-19,0,-15,0,16,-8,12,-23,12])
				poly(LEMON,[0,-15,7,-19,23,-19,23,12,7,12,0,16])
				poly(RED,[8,-20,16,-20,16,4,12,0,8,4])
				for j in 3:
					line(ICE,2.3,[-18,-11+j*7,-7,-10+j*7])
			17: # Sun coming through
				for j in 8:
					var v := Vector2.from_angle(j*TAU/8)
					line(LEMON,4,[v.x*19,-6+v.y*19,v.x*24,-6+v.y*24])
				dot(0,-6,15,LEMON)
				dot(0,-6,11,GOLD)
				cloud(-9,13,16)
				cloud(9,10,20)
				plane(11,7,11,BLUE,-.89)
			18: # Window of time
				line(LEMON,6,[-5,-27,5,-27])
				line(WHITE,4,[14,-16,20,-22])
				dot(0,0,22,NAVY)
				dot(0,0,19,WHITE)
				arc(GOLD, 6,0,0,14,-90,13)
				line(NAVY,3.8,[0,-12,0,0,13,-3])
				dot(0,0,4.4,RED)
				glint(-19,-18,6)
			19: # Mended heart
				dot(-10,-9,13,RED)
				dot(10,-9,13,RED)
				poly(RED,[-23,-9,23,-9,20,1,0,23,-20,1])
				arc(PINK,3.2,-10,-9,9,186,260)
				poly(WHITE,[-4,-14,4,-14,4,-6,12,-6,12,2,4,2,4,10,-4,10,-4,2,-12,2,-12,-6,-4,-6])
				glint(21,-18,5,LEMON)
			20: # Empty glove
				for j in 4:
					var x := -11+j*9
					var h: float = [-15,-22,-18,-12][j]
					line(WHITE,7.7,[x,h,x,6])
				line(WHITE,9.5,[-24,-3,-10,12])
				oval(2,6,18,15,WHITE)
				poly(ICE,[-9,18,12,18,12,24,-9,24])
				glint(2,4,9,TEAL)
				glint(-23,-18,6,LEMON)
			21: # Perfect shield
				poly(WHITE,[0,-25,21,-17,18,5,11,15,0,24,-11,15,-18,5,-21,-17])
				poly(BLUE,[0,-19,16,-13,13,5,0,17,-13,5,-16,-13])
				poly(ICE,[0,-19,0,17,-13,5,-16,-13])
				glint(1,-2,11,WHITE)
				glint(19,-16,9,LEMON)
				glint(-21,4,5)
			22: # Express parcel
				for i in 3:
					line(WHITE,3.2,[-28+i*4,-10+i*8,-9,-10+i*8])
				poly(ORANGE,[-10,-13,7,-20,25,-13,25,9,7,18,-10,9])
				poly(GOLD,[-10,-13,7,-6,7,18,-10,9])
				poly(LEMON,[-10,-13,7,-20,25,-13,7,-6])
				poly(RED,[-5,-15,0,-17,19,-10,19,2,14,4,14,-8])
				line(INK,2.2,[-4,-3,2,0])
			23: # Empty hex slot
				star(0,-2,24,ICE,6,.866)
				star(0,-2,18,TEAL,6,.866)
				star(0,-2,11,WHITE)
				line(LEMON,5.2,[-19,18,20,-21])
			24: # Honeycomb
				for j in 6:
					var v := Vector2.from_angle(PI*j/3)*18
					star(v.x,v.y,9.7,[GOLD,RED,PINK,PURPLE,BLUE,MINT][j],6,.866)
				star(0,0,9.7,WHITE,6,.866)
				glint(0,0,6,GOLD)
			25: # Completed collection
				for j in 10:
					var v := Vector2.from_angle(TAU*j/10 - PI/2)*23
					dot(v.x,v.y,4,[ICE,RED,MINT,GOLD,PINK][j%5])
				line(WHITE,6,[-11,0,-3,8,12,-9])
			26: # Squadron
				plane(0,-11,17,WHITE,-PI/2)
				plane(-15,6,12,ICE,-PI/2)
				plane(15,6,12,ICE,-PI/2)
				for x in [-5,5]:line(GOLD,2.6,[x,6,x,21])
			27: # Three stars
				for side in [-1,1]:star(side*17,9,11,GOLD)
				star(0,-8,17,LEMON)
				poly(GOLD,[0,-8,0,-25,5,-14,16,-13,8,-6,10,6,0,0])
			28: # Constellation
				var chain := [-21,-9,-7,-19,12,-10,21,9,0,17,-14,9,-21,-9]
				line(ICE,2.5,chain)
				for i in 6:
					glint(chain[i*2],chain[i*2+1],5.4,WHITE)
				star(1,-1,10,GOLD)
			29: # The last secret
				if full:
					for side in [-1,1]:
						arc(GOLD,4,side*13,-9,10,0,360)
					line(GOLD,6,[0,2,0,18])
					line(LEMON,6,[-11,20,11,20])
					dot(0,-7,15,GOLD)
					poly(GOLD,[-15,-20,15,-20,15,-7,-15,-7])
					poly(LEMON,[-15,-20,-6,-20,-5,6,-11,2,-15,-7])
					line(LEMON,4,[-16,-20,16,-20])
					star(0,-8,8,ORANGE)
					glint(18,-17,7)
				else:
					dot(0,-6,12,LEMON)
					poly(LEMON,[-4,1,4,1,9,19,-9,19])
					glint(19,3,6)
					glint(-17,-17,5)

extends Node2D
## Shared, resolution-independent paper and ink drawing primitives.

const INK := Color("202537")
const PAPER := Color.WHITE
const MUTED := Color("646b79")
const RULE := Color("dcdedc")
const RED := Color("ff593f")
const SUN := Color("ffbf28")
const SKY := Color("356cff")
const MINT := Color("11b98a")
const VIOLET := Color("965aef")
const PINK := Color("f85291")
const PALETTE := [RED, SKY, MINT, SUN, VIOLET, PINK]
const LIVERY := [Color("d03260"), MINT, SUN, Color("ff763d"), VIOLET, SKY, PINK, Color("5c6285")]
const LATIN := preload("res://fonts/Outfit.ttf")
const CJK := preload("res://fonts/JuliusSC.ttf")
var font: FontVariation
var heavy: FontVariation
var light: FontVariation

func prepare_art():
	font = FontVariation.new()
	font.base_font = LATIN
	font.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): 620.0 }
	font.fallbacks = [CJK]
	light = FontVariation.new()
	light.base_font = LATIN
	light.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): 340.0 }
	heavy = FontVariation.new()
	heavy.base_font = LATIN
	heavy.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): 900.0 }
	heavy.fallbacks = [CJK]

func label(s:String,x:float,y:float,sz:int,col:=INK,align:=0,strong:=false,w:=395.0):
	var f = heavy if strong else font
	var width = f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	while width > w and sz>8:
		sz -= 1
		width = f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	var dx = 0 if align==-1 else (width if align==1 else width/2.0)
	draw_string(f,Vector2(x-dx,y+(f.get_ascent(sz)-f.get_descent(sz))*0.5),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func box(r:Rect2,col:Color,rad:=12,stroke:=0,edge:=INK):
	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(rad)
	sb.set_border_width_all(stroke)
	sb.border_color=edge
	sb.corner_detail=12
	draw_style_box(sb,r)

func line(a:Vector2,b:Vector2,c:=INK,width:=2.0):
	draw_line(a,b,c,width,true)

func disk(p:Vector2,r:float,c:Color):
	draw_circle(p,r,c,true,-1,true)

func ring(p:Vector2,r:float,c:Color,w:=2.0):
	draw_arc(p,r,0,TAU,48,c,w,true)

func path(points:Array,c:Color,w:=2.0):
	draw_polyline(PackedVector2Array(points),c,w,true)

func poly(points:Array,c:Color):
	draw_colored_polygon(PackedVector2Array(points),c)

func regular(n:int,r:float,offset:float = -PI/2)->PackedVector2Array:
	var pts = PackedVector2Array()
	for i in n: pts.append(Vector2.from_angle(offset+i*TAU/n)*r)
	return pts

func sparkle(p:Vector2,r:float,c:Color):
	var pts = []
	for i in 8: pts.append(p+Vector2.from_angle(PI*i/4.0)*r*(0.29 if i%2 else 1.0))
	poly(pts,c)

# The nose points along +X. Keep one unbroken silhouette under the folds,
# so rotating at the smallest size never opens a white seam down the keel.
static var _planes: Dictionary = {}


static func _paper_cut(port: Array, light: Color, shade: Color, folds: Array) -> Dictionary:
	var outline := PackedVector2Array(port)
	var wing := PackedVector2Array([port.front(),port.back()])
	for i in range(port.size()-2,0,-1):
		var point: Vector2 = port[i] * Vector2(1,-1)
		wing.append(point)
		outline.append(point)
	var panels := [[outline,light],[wing,shade]]
	for fold in folds:
		panels.append([PackedVector2Array(fold[0]),fold[1]])
	var rim := outline.duplicate()
	rim.append(outline[0])
	return {"panels":panels, "rim":rim, "edge":Color(light,.8)}


static func _plane_mesh(id:int) -> Dictionary:
	match id:
		1: # Pico. Clipped mint wings on a short kite.
			var nose := Vector2(1.07,0)
			var shoulder := Vector2(-.09,-.84)
			var tip := Vector2(-.62,-.60)
			var keel := Vector2(-.87,0)
			return _paper_cut([nose,shoulder,tip,Vector2(-.47,-.21),keel],
				Color("0ab890"), Color("09585a"), [
				[[nose,shoulder,tip],Color("59d8a7")],
				[[nose,Vector2(-.62,.60),Vector2(-.09,.84)],Color("058879")]])
		2: # Flash. A long golden point and a lightning cut in each wing.
			var nose := Vector2(1.24,0)
			var peak := Vector2(-.14,-.85)
			var root := Vector2(-.22,-.38)
			var tip := Vector2(-.97,-.54)
			return _paper_cut([nose,peak,root,tip,Vector2(-.62,0)],
				Color("ef9204"), Color("764010"), [
				[[nose,peak,root],Color("ffcb14")],
				[[nose,Vector2(-.22,.38),Vector2(-.14,.85)],Color("e27707")],
				[[root,tip,Vector2(-.20,-.18)],Color("ffcd2a")]])
		3: # Ember. A narrow amber flame between two vermilion tails.
			var nose := Vector2(1.12,0)
			var tip := Vector2(-.88,-.78)
			var vent := Vector2(-.38,-.26)
			var tail := Vector2(-1.10,0)
			return _paper_cut([nose,Vector2(.01,-.62),tip,vent,tail],
				Color("ff6433"), Color("a92e25"), [
				[[nose,tip,vent],Color("e73a22")],
				[[nose,vent,tail],Color("ffc228")],
				[[nose,tail,Vector2(-.38,.26)],Color("ff8122")]])
		4: # Echo. The back chevron repeats the outline of the leading one.
			var nose := Vector2(1.14,0)
			var wing := Vector2(-.03,-.94)
			var root := Vector2(-.03,-.46)
			var tip := Vector2(-.86,-.80)
			var ridge := Vector2(.49,0)
			return _paper_cut([nose,wing,root,tip,Vector2(-.48,0)],
				Color("7742d2"), Color("382573"), [
				[[nose,wing,root,ridge],Color("a776ff")],
				[[nose,ridge,Vector2(-.03,.46),Vector2(-.03,.94)],Color("613bd0")],
				[[root,tip,Vector2(-.10,0)],Color("9760ff")]])
		5: # Atlas. Chamfered shield shoulders and two reinforced cuffs.
			var nose := Vector2(1.07,0)
			var joint := Vector2(.30,-.72)
			var tip := Vector2(-.43,-.86)
			var foot := Vector2(-.79,-.53)
			return _paper_cut([nose,joint,tip,foot,Vector2(-.49,0)],
				Color("2864dc"), Color("153775"), [
				[[nose,joint,tip,foot],Color("448fff")],
				[[joint,tip,foot],Color("91cdff")],
				[[Vector2(.30,.72),Vector2(-.79,.53),Vector2(-.43,.86)],Color("246be9")]])
		6: # Nova. A five-point folded star with a long forward ray.
			var nose := Vector2(1.29,0)
			var joint := Vector2(.16,-.32)
			var ray := Vector2(-.09,-1.03)
			var root := Vector2(-.35,-.47)
			var tip := Vector2(-.91,-.66)
			return _paper_cut([nose,joint,ray,root,tip,Vector2(-.53,0)],
				Color("ed397f"), Color("982357"), [
				[[nose,joint,ray,Vector2(-.15,0)],Color("ff76a9")],
				[[Vector2(-.15,0),Vector2(-.09,1.03),Vector2(.16,.32)],Color("e9387c")],
				[[Vector2(-.15,0),root,tip],Color("ba165b")]])
		7: # Void. Swept ink wings with a hollow diamond fold at the center.
			var nose := Vector2(1.13,0)
			var joint := Vector2(.03,-.48)
			var tip := Vector2(-.87,-1.00)
			var cut := Vector2(-.40,-.32)
			return _paper_cut([nose,joint,Vector2(-.37,-.88),tip,cut,Vector2(-.82,0)],
				Color("3e466a"), Color("191c36"), [
				[[joint,Vector2(-.37,-.88),tip,cut],Color("6d74a5")],
				[[Vector2(.40,0),Vector2(-.14,-.19),Vector2(-.48,0),Vector2(-.14,.19)],Color("e0eaff")]])
		_: # Julius. Original two-tone dart and its shallow tail notch.
			return _paper_cut([Vector2(1.13,0),Vector2(-.83,-.78),Vector2(-.48,0)],
				Color("1c5360"),Color("203f51"),[])


func plane(p:Vector2,size:float,angle:float,id:int):
	if size<=0:return
	var key:=clampi(id,0,7)
	if not _planes.has(key): _planes[key]=_plane_mesh(key)
	var craft:Dictionary=_planes[key]
	draw_set_transform(p,angle,Vector2.ONE*size)
	for patch in craft.panels:draw_colored_polygon(patch[0],patch[1])
	draw_polyline(craft.rim,craft.edge,minf(.11,.88/size),true)
	draw_set_transform(Vector2.ZERO)

func glyph(kind:String,p:Vector2,sc:=1.0,c:=INK):
	draw_set_transform(p,0,Vector2.ONE*sc)
	var o = Vector2.ZERO
	match kind:
		"back","next","down","up":
			var a = {"next":0,"back":PI,"down":PI/2,"up":-PI/2}[kind]
			path([Vector2(-4,-7).rotated(a),Vector2(3,0).rotated(a),Vector2(-4,7).rotated(a)],c,2.6)
		"settings":
			for i in 3:
				var y = -8+i*8
				line(Vector2(-10,y),Vector2(10,y),c,2)
				disk(Vector2(4 if i==1 else -4,y),3.6,c)
		"log":
			for i in 3:
				box(Rect2(-10+7*i,[0,-9,-4][i],5,[9,18,13][i]),c,2)
		"coin":
			disk(o,10,SUN)
			ring(o,6.0,Color("e9a10e"),1.45)
		"endless":
			var pts = []
			for i in 65:
				var a = TAU*i/64
				pts.append(Vector2(13*cos(a),7*sin(2*a)))
			path(pts,c,3.4)
		"flag":
			line(Vector2(-8,11),Vector2(-8,-11),c,2.6)
			poly([Vector2(-7,-11),Vector2(12,-6),Vector2(-7,1)],c)
		"pause":
			for x in [-5,2]: box(Rect2(x,-7,3,14),c,1)
		"lock":
			ring(Vector2(0,-3),5,c,2.4)
			box(Rect2(-8,-1,16,10),c,2)
		"grid":
			for i in 4: box(Rect2(-9+(i%2)*11,-9+floori(i/2.0)*11,7,7),c,2)
		"tick":
			path([Vector2(-8,0),Vector2(-2,6),Vector2(9,-7)],c,2.6)
		"retry":
			draw_arc(o,9,-1,PI*1.45,30,c,2.5,true)
			poly([Vector2(-4,-14),Vector2(3,-9),Vector2(-4,-4)],c)
		"home":
			poly([Vector2(0,-11),Vector2(-10,-2),Vector2(-8,-2),Vector2(-8,9),Vector2(8,9),Vector2(8,-2),Vector2(10,-2)],c)
	draw_set_transform(Vector2.ZERO)

static func clock_text(t:float)->String:
	return "%02d:%02d.%02d"%[int(t/60),int(t)%60,int(t*100)%100]

func splat(p:Vector2,r:float,col:Color,seed_value:int):
	var pts=PackedVector2Array()
	for i in 20:
		var extent=r*(.86+sin(i*seed_value*2.7+i*3.9)*.32)
		pts.append(p+Vector2.from_angle(TAU*i/20)*extent)
	draw_colored_polygon(pts,col)
	for i in 4:
		var dir=Vector2.from_angle(4*i+seed_value)
		disk(p+dir*r*(1.46+i*.15),r*(.22-.031*i),col)

func mark(kind:String,p:Vector2,sc:=1.0,c:=INK):
	draw_set_transform(p,0,Vector2.ONE*sc)
	var o=Vector2.ZERO
	match kind:
		"trophy":
			for k in [-1,1]:
				ring(Vector2(9*k,-5),5,c,2.4)
			line(o,Vector2(0,9),c,3)
			box(Rect2(-7,9,14,3),c,1)
			poly([Vector2(-10,-12),Vector2(10,-12),Vector2(8,0),Vector2(3,5),Vector2(-3,5),Vector2(-8,0)],c)
			sparkle(Vector2(0,-5),5,PAPER)
		"music":
			line(Vector2(-5,5),Vector2(-5,-8),c,2.3)
			line(Vector2(8,3),Vector2(8,-10),c,2.3)
			line(Vector2(-6,-7),Vector2(9,-10),c,4)
			disk(Vector2(-8,6),4.1,c)
			disk(Vector2(5,4),4.1,c)
		"sound":
			poly([Vector2(-11,-4),Vector2(-6,-4),Vector2(0,-10),Vector2(0,10),Vector2(-6,4),Vector2(-11,4)],c)
			for r in [6,11]:draw_arc(Vector2(-1,0),r,-.85,.85,14,c,2.2,true)
		"vibrate":
			box(Rect2(-5,-10,10,20),Color.TRANSPARENT,2,2,c)
			disk(Vector2(0,6),1,c)
			for k in [-1,1]:
				path([Vector2(k*9,-6),Vector2(k*11,-2),Vector2(k*9,2),Vector2(k*11,6)],c,1.8)
		"motion":
			sparkle(Vector2(-3,2),11,c)
			sparkle(Vector2(7,-7),5,c)
			sparkle(Vector2(8,8),3,c)
		"touch":
			ring(Vector2(-4,-5),6,c,1.8)
			line(Vector2(-4,-5),Vector2(2,7),c,4.1)
			poly([Vector2(-9,1),Vector2(-1,4),Vector2(6,-2),Vector2(11,6),Vector2(2,11)],c)
		"picture":
			box(Rect2(-12,-10,24,20),Color.TRANSPARENT,4,2,c)
			disk(Vector2(5,-4),2.5,c)
			poly([Vector2(-10,7),Vector2(-3,-4),Vector2(3,3),Vector2(6,0),Vector2(10,7)],c)
		"footprint":
			disk(Vector2(-4,-3),7,c)
			disk(Vector2(-8,6),2.5,c)
			disk(Vector2(5,4),4,c)
			disk(Vector2(8,-7),1.9,c)
	draw_set_transform(Vector2.ZERO)

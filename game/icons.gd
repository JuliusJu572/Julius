extends RefCounted
## The 61 pickup symbols, in Arena.ITEMS order. Hand-drawn paths on a 24 × 24 grid.
## Render the curves at the actual display scale once, then reuse the textures.
const COUNT := 61
# The collection proof displays all marks at three sizes in one draw. Retain
# those texture references until the canvas has submitted its commands.
const CACHE_LIMIT := COUNT * 4
const INK := "#1c263a"
const HOT := "#f44334"
const AMBER := "#ffb310"
const GOLD := "#ffd252"
const CYAN := "#00bddd"
const BLUE := "#2869f4"
const MINT := "#00b787"
const VIOLET := "#8655ed"
const PINK := "#ed3577"
const WHITE := "#fff"
static var _cache: Dictionary = {}


static func _path(ink:String, d:String) -> String:
	return '<path fill="%s" d="%s"/>' % [ink, d]


static func _line(ink:String, width:float, d:String) -> String:
	return '<path fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" d="%s"/>' % [ink, str(width), d]


static func _dot(ink:String, x:float, y:float, r:float) -> String:
	return '<circle fill="%s" cx="%s" cy="%s" r="%s"/>' % [ink, str(x), str(y), str(r)]


static func _rotate(art:String, degrees:float) -> String:
	return '<g transform="rotate(%s 12 12)">%s</g>' % [str(degrees),art]


static func _radial(art:String, n:int) -> String:
	var s := ""
	for i in n: s += _rotate(art, i * 360.0 / n)
	return s


static func _mark(id:int) -> String:
	var s := ""
	match id:
		0: # Red clearance stamp with an asymmetric ivory skull.
			s = _dot(HOT,12,12,11.2)
			s += _path("#fff0ba","M8.2 19.5V16Q4.8 14.5 4.8 10.8C4.8 1.9 19.2 1.9 19.2 10.8Q19.2 14.5 15.8 16V19.5H13.8V17.4H12.6V19.5H11.4V17.4H10.2V19.5Z")
			s += _dot(HOT,8.9,10.5,2.15)
			s += _line(HOT,1.65,"M13.6 9L16.4 11.8M16.4 9L13.6 11.8")
			s += _path(HOT,"M12 12.1L13.5 15H10.5Z")
		1: # Cross beam. Square-ended tracks intersect at a bright core.
			s = _radial(_path(BLUE, "M9.5 1.2H14.5L13.8 10.2H10.2Z"), 4)
			s += _path(INK, "M12 5.6L18.4 12L12 18.4L5.6 12Z")
			s += _path(WHITE, "M12 8.1L13 11L15.9 12L13 13L12 15.9L11 13L8.1 12L11 11Z")
		2: # Lightning jumps from dot to dot.
			s = _path(INK, "M10.8 1.4H19L14.5 9.2H20.4L6.9 22.8L9.2 14H4.2Z")
			s += _path(GOLD, "M11.7 2.7H16L11.5 10.6H16.3L9.6 17.7L11.4 12.4H6.9Z")
			s += _dot(AMBER,4.4,6.6,1.9) + _dot(AMBER,18.4,18.4,1.9)
		3: # Three satellites sweeping a circular track.
			s = _line(INK,2,"M4.1 12a7.9 7.9 0 1 1 15.8 0a7.9 7.9 0 1 1 -15.8 0")
			s += _radial(_dot(WHITE,12,4,4) + _dot(VIOLET,12,4,3.2),3)
			s += _path(INK, "M12 7.4L15.6 15.5L12 14L8.4 15.5Z")
		4: # Flexible blue squeegee with a golden lip.
			s = _rotate(_path(BLUE, "M3 10.5H16V13.5H3ZM14 3H17V21H14Z")
				+ _line(INK,4.3,"M4 12H9")
				+ _path(AMBER,"M17 3H19.3V21H17Z"),-12)
		5: # Firework. Eight head-and-tail streaks and one dark center.
			s = _radial(_path(INK,"M10.6 5.7H13.4L12.9 9H11.1Z") + _dot(HOT,12,3,2),4)
			s += _rotate(_radial(_path(HOT,"M10.55 3L13.45 3L12.9 8H11.1Z"),4),45)
			s += _dot(INK,12,12,2.2)
		6: # Flame with a cutout tongue.
			s = _path(HOT,"M10 1C19 4 14 9 18 9C19 9 19.5 7 19.5 7C24 16 18 22 12 22C4 22 .8 13 6 8C6 10 8.5 11 9 9Q11.3 6 10 1Z")
			s += _path(AMBER,"M9 21Q5.3 17 8.2 13Q10 18 12.7 10Q20.6 18 14 21.7Q11.8 22.5 9 21Z")
			s += _path(WHITE,"M10.4 22Q9.1 19.8 12.5 16Q15 20 13 22Z")
		7: # Fixed light with a cream filament and a dark socket.
			s = _path(HOT,"M8 16Q8 14.2 6.1 12.4C1.7 7.4 5.8 .9 12 .9S22.3 7.4 17.9 12.4Q16 14.2 16 16Z")
			s += _line("#fff0ba",1.9,"M10.7 15L8.4 8.3L10.6 9.5L12 7.5L13.4 9.5L15.6 8.3L13.3 15")
			s += _path(INK,"M8 17.2H16V19.6H8ZM9.3 20.7H14.7Q14.3 22.9 12 22.9Q9.7 22.9 9.3 20.7Z")
		8: # A dark leading plane and its trailing lavender afterimage.
			s = _path(VIOLET,"M10.35 11.6L8 21.45L5.5 17.9L1 16.4Z")
			s += _path(INK,"M20.7 3L16.4 19.9L12.4 12.5L5.4 11.2Z")
			s += _path(BLUE,"M20.7 3L12.4 12.5L16.4 19.9Z")
		9: # Frost crystal. Keep negative space clear at the smallest scale.
			s = _radial(_line(CYAN,2.3,"M12 2V12M9.6 4.2L12 6.3L14.4 4.2"),6)
			s += _dot(BLUE,12,12,3.4) + _dot(WHITE,12,12,1.3)
		10: # A taut thread joining two anchors.
			s = _line(VIOLET,3.6,"M6.8 17.2L17.2 6.8")
			for v in [6.9,17.1]:
				s += _dot(INK,v,24-v,4.1) + _dot(WHITE,v,24-v,1.7)
			s += _path(VIOLET,"M7.8 5L8.5 7.5L11 8.2L8.5 8.9L7.8 11.4L7.1 8.9L4.6 8.2L7.1 7.5Z")
		11: # Loop the loose dots to capture them.
			s = _line(MINT,3.0,"M19.7 16.6A8.7 8.7 0 1 1 19.7 8.1")
			s += _path(MINT,"M13.8 9L22.6 5.9L21.4 14.3Z")
			s += _dot(INK,9.5,11.3,2.1) + _dot(INK,14.4,15,1.6)
		12: # Double-pane shield, with a white bevel.
			s = _path(INK,"M12 .7L21 4.3Q21.2 18 12 23.3Q2.8 18 3 4.3Z")
			s += _path(WHITE,"M12 3.2L18.7 5.9Q18.2 16 12 20.5Q5.8 16 5.3 5.9Z")
			s += _path(MINT,"M12 3.2L18.7 5.9Q18.2 16 12 20.5Z")
		13: # A dark spider on an eight-spoke blue web.
			s = _radial(_line(BLUE,1.45,"M12 .7V12M12 1.9Q14 5.9 19.14 4.86"),8)
			s += _radial(_line(CYAN,1.25,"M12 5.2Q13.4 7.7 16.81 7.19"),8)
			s += _dot(WHITE,12,12,6.05)
			s += _line(INK,1.38,"M11 10.4L9.5 9L9.5 7.6M10.3 11.7L7.7 10.4L7.2 9.7M10.3 12.7L7.6 13L7 13.9M10.6 14L9 15.2L9 16.6M13 10.4L14.5 9L14.5 7.6M13.7 11.7L16.3 10.4L16.8 9.7M13.7 12.7L16.4 13L17 13.9M13.4 14L15 15.2L15 16.6")
			s += _dot(INK,12,10.4,2) + _dot(INK,12,13.8,2.5)
		14: # A four-point spinner with swept blades and a cut-out hub.
			s = _radial(_path(BLUE,"M12 .5Q12 6 16.25 8.2L14.85 13.1L8.5 12Q7.3 5 12 .5Z"),4)
			s += _radial(_path(CYAN,"M12 .5Q12 6 16.25 8.2L12 9.7Z"),4)
			s += _dot(INK,12,12,3.8) + _dot(WHITE,12,12,1.7)
		15: # Decoy target.
			s = _dot(INK,12,12,10.35) + _dot(WHITE,12,12,7.8)
			s += _dot(HOT,12,12,5.7) + _dot(WHITE,12,12,2.1)
			s += _radial(_line(INK,1.9,"M12 1V5"),4)
		16: # Opposing gusts, one rising and one falling.
			s = _line(INK,2.9,"M2.6 9.8H13.4A3.5 3.5 0 1 0 10.3 4.8")
			s += _line(CYAN,3.1,"M5.6 14.4H16.7A2.85 2.85 0 1 1 13.9 18.1")
		17: # Recall the clock to a safe moment.
			s = _line(INK,2.8,"M7.1 5.1A8.5 8.5 0 1 1 3.7 12.5")
			s += _path(INK,"M3.6 9.8L3.7 2.9L9.8 8.5Z")
			s += _line(VIOLET,2.4,"M12 8V12.4L15.4 14.6")
		18: # Attraction. A ring crosses behind, then across the well.
			s = _rotate(_line(VIOLET,2.3,"M1.65 12A10.35 3.65 0 0 1 22.35 12")
				+ _dot(INK,12,12,7.5)
				+ _line(VIOLET,2.3,"M1.65 12A10.35 3.65 0 0 0 22.35 12"),-28)
			s += _dot(VIOLET,5,5,1.5) + _dot(VIOLET,18.6,19.7,1.3)
		19: # Folding gold fish about to chomp a dot.
			s = _path(INK,"M1.8 6.7L10 12L1.8 17.3L3.3 12Z")
			s += _path(AMBER,"M5.7 12L11 4.3L21.9 6.3L13.6 12L21.9 17.7L11 19.7Z")
			s += _path(GOLD,"M5.7 12L11 4.3L21.9 6.3L13.6 12Z")
			s += _path(INK,"M11 19.7L13.6 12L21.9 17.7Z")
			s += _dot(INK,12.6,8.1,1.55) + _dot(HOT,20.3,12,2.2)
		20: # Reverse direction for the whole swarm.
			s = _path(BLUE,"M.5 12L10.2 4.3V19.7Z")
			s += _path(INK,"M10.9 12L20.6 4.3V19.7Z")
		21: # Two stacked sheets and a plus.
			s = _path(INK,"M3.9 6.7H6.6V17.3H17V20H3.9Z")
			s += _path(BLUE,"M8.2 2.7H16.6L20 6V15.8H8.2Z")
			s += _path(WHITE,"M13.1 5.6H15.3V8.1H17.9V10.4H15.3V13H13.1V10.4H10.5V8.1H13.1Z")
		22: # Magnet with contrasting pole tips.
			s = _rotate(_path(HOT,"M3.5 8.7H8.4V13.9A3.6 3.6 0 0 0 15.6 13.9V8.7H20.5V13.9A8.5 8.5 0 0 1 3.5 13.9Z")
				+ _path(INK,"M3.5 4.6H8.4V7.9H3.5ZM15.6 4.6H20.5V7.9H15.6Z"), 24)
		23: # A bright shell cracks open.
			s = _path(INK,"M4 12.7Q5 4 10 2Q12 1 14 2Q19 4 20 12.7L16 10L12 13L8 10Z")
			s += _path(AMBER,"M4 15.1L8 12.4L12 15.4L16 12.4L20 15.1C19.3 24.7 4.7 24.7 4 15.1Z")
			s += _line(WHITE,1.6,"M8.6 7.2L10.4 5.3")
		24: # A fixed, roofed sweep station on a striped plinth.
			s = _path(INK,"M2.1 14C1.8 .7 21.9 .7 21.9 14H18.8C18.8 4.4 5.2 4.4 5.2 14Z")
			s += _dot(WHITE,12,13.8,5.25)
			s += _line(INK,3.7,"M12 13.9L20.1 5.8")
			s += _dot(INK,12,13.8,4.5) + _dot(AMBER,12,13.8,2.4)
			s += _path(INK,"M4 16.9H20L18.4 20.4H5.6Z")
			s += _path(AMBER,"M8.9 16.9H11.8L9.8 20.4H6.9ZM14.4 16.9H17.3L15.3 20.4H12.4Z")
		25: # Two planes reflected across a dashed line.
			s = _path(INK,"M3.9 4.4L9.9 19.9L5.6 17L1.5 17.4Z")
			s += _path(VIOLET,"M20.1 4.4L14.1 19.9L18.4 17L22.5 17.4Z")
			s += _path(INK,"M11 2H13V6.5H11ZM11 9.7H13V14.3H11ZM11 17.5H13V22H11Z")
		26: # Three rays through a cut prism.
			s = _path(INK,"M.95 16.9L7.5 4.2L14.1 16.9Z")
			s += _path(WHITE,"M5 14.6L7.5 9.4L10 14.6Z")
			s += _path(HOT,"M12.6 7.4L19.5 3.6L21.4 6.7L13.4 9.3Z")
			s += _path(MINT,"M14.2 10.7L23 10.1V13.6L15 13Z")
			s += _path(BLUE,"M15.5 14.4L21.7 16.7L19.4 19.7L16.3 16.5Z")
		27: # Paired thresholds crossed by a single visible arrow.
			s = _path(VIOLET,"M3.9 4.6H8.5V19.4H3.9L1.5 16V8Z")
			s += _path(BLUE,"M20.1 4.6H15.5V19.4H20.1L22.5 16V8Z")
			s += _path(WHITE,"M4.7 9.4H12.7V5.3L20 12L12.7 18.7V14.6H4.7Z")
			s += _path(INK,"M5.6 10.7H13.8V8L18.3 12L13.8 16V13.3H5.6Z")
		28: # Four inward-pointing chevrons close in on the dot.
			s = _radial(_path(INK,"M7 2.5L12 5.7L17 2.5V6L12 9L7 6Z"),4)
			s += _dot(PINK,12,12,2.6)
		29: # Star on a rebound arc.
			s = _line(INK,3.2,"M2.4 8.1L8.1 19.1L13.1 13.6")
			s += _path(AMBER,"M14.5 .9L17.3 5.9L22.9 6.9L19 11.2L19.7 16.8L14.5 14.3L9.4 16.8L10.1 11.2L6.2 6.9L11.8 5.9Z")
			s += _path("#f87715","M22.9 6.9L19 11.2L19.7 16.8L14.5 14.3L9.4 16.8Z")
		30: # Charge builds behind a forward blue wave.
			s = _line(BLUE,3.1,"M2.6 9Q12 -2.4 21.4 9")
			s += _line(CYAN,2.6,"M5.6 12.1Q12 4.8 18.4 12.1")
			s += _path(INK,"M12 10.1L17.2 16.7H13.9V22.2H10.1V16.7H6.8Z")
		31: # Three distinct red wavefronts radiate from one point.
			s = _radial(_line(HOT,3.2,"M6.9 4.1Q12 .5 17.1 4.1")
				+ _path(HOT,"M12 5.2L15.6 9.2H8.4Z"),3)
			s += _dot(INK,12,12,2)
		32: # Stacked coins with a separate bright face in front.
			s = _path(INK,"M2.3 6.8C2.3 2.5 16.1 2.5 16.1 6.8V16.6C16.1 21.2 2.3 21.2 2.3 16.6Z")
			s += _path(GOLD,"M3.7 6.7C3.7 4.2 14.7 4.2 14.7 6.7S3.7 9.2 3.7 6.7Z")
			s += _line(AMBER,1.75,"M4.1 10.6Q9 12.7 14 10.6M4.1 14Q9 16.1 14 14")
			s += _dot(WHITE,15.5,14.7,7.35) + _dot(AMBER,15.5,14.7,6.45)
			s += _dot(GOLD,15.5,14.7,4.65)
			s += _path(INK,"M15.5 11.2L17.8 14.7L15.5 18.2L13.2 14.7Z")
		33: # Twin proximity arcs close around the triggered shield.
			s = _line(INK,2.2,"M3.4 5.8Q-.3 12 3.4 18.2M20.6 5.8Q24.3 12 20.6 18.2")
			s += _path(MINT,"M12 2L18.6 5.1V11Q18.6 17.8 12 22Q5.4 17.8 5.4 11V5.1Z")
			s += _path(WHITE,"M12 5.6L13.35 10.1L16.8 11.4L13.35 12.7L12 17.2L10.65 12.7L7.2 11.4L10.65 10.1Z")
		34: # A branching ink bolt, with clear gaps between the forks.
			s = _path(INK,"M.8 8.5L9 2.8L8.3 6H15L15.6 2.4L23 8.5L14.1 12L14.8 9.2H13.2L11.6 13.8H16.1L8.4 22.6L9.8 16.9H6.4L9.6 9.2H7.8L7 12Z")
		35: # Opposing fan sweeps with dark leading edges.
			s = _radial(_path("#f87715","M12 12L6 3.1Q12 -1.1 19.7 4.2Z")
				+ _path(AMBER,"M12 12L2.2 7.4Q4.1 2.7 11.7 1.5Z")
				+ _path(INK,"M12 12L18.4 3.1L21.8 6.8Z"),2)
			s += _dot(WHITE,12,12,3.7) + _dot(INK,12,12,2.6)
		36: # A bent blade with dipped ends and a return arc.
			s = _path(INK,"M2 15L10.1 4.1Q12 1.8 13.9 4.1L22 15Q22.5 18.6 18.7 18.5L12 11.7L5.3 18.5Q1.5 18.6 2 15Z")
			s += _path(AMBER,"M5.1 12.7L10.7 5.3Q12 3.4 13.3 5.3L18.9 12.7L16.6 14.3L12 9.6L7.4 14.3Z")
			s += _line(INK,1.9,"M8.7 20.5Q12.6 22 16.1 19.7")
			s += _path(INK,"M11 17.2L5.8 19L8.7 22.7Z")
		37: # Pipette with a single hanging ink drop.
			s = _path(INK,"M13.6 5.1Q18.2 -.6 21.4 4.6Q22.8 7.5 18.5 10.3L19.5 11.7L17.7 13.6L10.1 6.1L12.1 4Z")
			s += _path(INK,"M10.8 6L17.5 12.7L10 19.1H4.9V13.7Z")
			s += _path(WHITE,"M11.5 8L15.5 12L9.3 17.1H6.9V14.7Z")
			s += _path(PINK,"M10 11.6H15.8L9.7 17.7H6.2V15Z")
			s += _path(PINK,"M15.4 15.2Q9.5 22.7 15.4 22.7Q21.3 22.7 15.4 15.2Z")
		38: # Two halves part beneath a blue zipper pull.
			s = _path(INK,"M6.7 2H10.3V11L5.7 20.4L2.8 17.6L6.7 10.1ZM13.7 2H17.3V10.1L21.2 17.6L18.3 20.4L13.7 11Z")
			s += _line(INK,1.9,"M10 3.3H12.4M12 6H15M10 8.7H13")
			s += _path(WHITE,"M6.9 8H17.1L16 21H8Z")
			s += _path(BLUE,"M7.7 9H16.3L15.4 20Q15 22.8 12 22.8Q9 22.8 8.6 20Z")
			s += _line(WHITE,2.3,"M12 15.4V19")
		39: # Pink beveled eraser in a dark sleeve.
			s = _rotate(_path(PINK,"M4 6H20Q22 6 22 8V16Q22 18 20 18H4Q2 18 2 16V8Q2 6 4 6Z")
				+ _path("#b91a51","M2 14H22V16Q22 18 20 18H4Q2 18 2 16Z")
				+ _path(WHITE,"M9 6H18V18H9Z")
				+ _path(INK,"M10 6H17V18H10Z"),-42)
		40: # Five overlapping petals, outlined center and leaf.
			s = _radial(_dot(PINK,12,5.4,4.6),5)
			s += _dot(INK,12,12,5.8) + _dot(GOLD,12,12,3.4)
			s += _path(MINT,"M13 21.7Q12 14.5 22.8 13.3Q21.9 21.7 13 21.7Z")
		41: # Bolt in negative space below a charcoal cloud.
			s = _path(INK,"M5.4 14.7C0 14.7 .2 7.3 5.6 7.3C6 0 16.8 0 17.8 7Q23 7 22.9 11Q22.6 14.7 18.9 14.7Z")
			s += _path(WHITE,"M9.3 8.6H17.4L14.7 12H19L9 22.4L10.4 16H6Z")
			s += _path(AMBER,"M10.2 9.6H15.5L12.9 13.2H16.8L8.2 23L10.5 16.6H6.8Z")
		42: # Three floating soap bubbles with crescent reflections.
			s = _dot(BLUE,8.1,13.7,7.2) + _dot(CYAN,16.3,6.7,5.2)
			s += _dot(WHITE,8.1,13.7,4.3) + _dot(WHITE,16.3,6.7,2.5)
			s += _dot(CYAN,18.9,16.1,3.3)
			s += _line(WHITE,1.6,"M3.5 12.5Q4.2 10 6.2 9.5")
		43: # Shutter and viewfinder.
			s = _path(INK,"M3.8 6H7.4L9 3.3H15L16.6 6H20Q22.1 6 22.1 8V16.8Q22.1 19.4 19.6 19.4H4.4Q1.9 19.4 1.9 16.8V8Q1.9 6 3.8 6Z")
			s += _dot(WHITE,12,12.4,5.5) + _dot(BLUE,12,12.4,3.7)
			s += _dot(WHITE,10.7,11,1.15) + _dot(HOT,18.9,8.9,1.35)
		44: # Two strands exchange places, woven over and under.
			s = _rotate(_line(INK,1.45,"M7 4.6H17M8 7.4H16M8 16.6H16M7 19.4H17")
				+ _line(CYAN,3.6,"M6.9 4C6.9 13 17.1 11 17.1 20")
				+ _line(WHITE,5.2,"M17.1 4C17.1 13 6.9 11 6.9 20")
				+ _line(VIOLET,3.5,"M17.1 4C17.1 13 6.9 11 6.9 20"),36)
		45: # A thumbtack in profile. Expose the tip below its brim.
			s = _rotate(_path(INK,"M10.2 13H13.8L12.6 22.8L11.4 23Z")
				+ _path(HOT,"M6 2H18V5.8H16V10Q20.2 11.8 20.2 15.4H3.8Q3.8 11.8 8 10V5.8H6Z")
				+ _path("#ab203b","M5.3 12H18.7L20.2 15.4H3.8Z")
				+ _path(WHITE,"M9.4 6H11.4V10H9.4Z"),36)
		46: # A hinged paper ruler with high-contrast ticks.
			s = _rotate(_path(BLUE,"M4 4H20V9.8H9.8V20H4Z")
				+ _path(INK,"M12.4 4H14.1V7H12.4ZM16.4 4H18V7H16.4ZM4 12.4H7V14.1H4ZM4 16.4H7V18H4Z")
				+ _dot(INK,7,7,3.9) + _dot(AMBER,7,7,1.9),-8)
		47: # Asymmetric comet with three flame tongues.
			s = _path(HOT,"M3.4 9.8L13.4 .6L11.7 5.6L20.5 3.5L17.7 10.8L23 9.6L14.8 19.8C8.1 26.2 -1.8 17.3 3.4 9.8Z")
			s += _path(AMBER,"M5.3 12.6L15.9 8.4L12.7 18.8Z")
			s += _dot(INK,9,15,5.3) + _dot(GOLD,9,15,3.1)
		48: # A blue locomotive with a window, smokestack and wheel hubs.
			s = _path(INK,"M3 5H12V7H11V13H3.9V7H3ZM14.5 5.6H19.5L18.9 10.7H15.1Z")
			s += _path(WHITE,"M6 7.5H9V11H6Z")
			s += _path(BLUE,"M2 12H11V9.9H18.7Q21 10 21 12.5V16H2Z")
			s += _path(INK,"M2 15.7H20L21.5 17.9H4Z")
			for x in [8,16]:
				s += _dot(INK,x,18.2,3.2) + _dot(AMBER,x,18.2,1.35)
			s += _dot(CYAN,13.5,3,1.8)
		49: # The snowball wears a tilted cap and a red paper scarf.
			s = _dot(CYAN,12,13.9,9.15) + _dot("#daf9ff",12,13.9,7)
			s += _rotate(_path(INK,"M8 1.4H16V6H19V8.5H5V6H8Z"),-12)
			s += _dot(INK,8.8,12.4,1.35) + _dot(INK,14.9,12.4,1.35)
			s += _path(AMBER,"M11 13L18 14.7L11 16.5Z")
			s += _path(HOT,"M5 16.7Q12 19.8 19 16.7L18.3 19.8Q12 22.6 5.7 19.8Z")
		50: # Two crusts and a zigzag fold of lettuce.
			s = _path(INK,"M2.2 11Q2.2 3.6 7.6 3.6H16.4Q21.8 3.6 21.8 11V15Q21.8 20.4 17.4 20.4H6.6Q2.2 20.4 2.2 15Z")
			s += _path(GOLD,"M3.9 9Q4.2 5.1 7.6 5.1H16.4Q19.8 5.1 20.1 9Z")
			s += _path(MINT,"M1.2 10.4H22.8V12.9L18.2 14.1L15.7 12.5L12 14.1L8.3 12.5L5.8 14.1L1.2 12.9Z")
			s += _line(HOT,1.8,"M5 15.1H19")
			s += _path(AMBER,"M4.4 17H19.6Q19 19.1 16.5 19.1H7.5Q5 19.1 4.4 17Z")
		51: # Two scalloped folded wings with an ink spine.
			var wing := _path(VIOLET,"M11.3 11Q7 3 2.9 4.8Q.6 5.4 2.3 11Q3.2 14 6.6 14C1.8 21 10.6 23.7 11.3 15Z")
			wing += _path(PINK,"M11.1 12.7Q4.3 11.1 3.4 6.8Q7.1 7 11.1 12.7Z")
			s = wing+'<g transform="translate(24 0) scale(-1 1)">'+wing+'</g>'
			s += _line(INK,1.6,"M9.2 4L12 8.6L14.8 4") + _line(INK,2.5,"M12 9V17")
		52: # Vertical light with a clear red and green end.
			s = _path(INK,"M8 2H16Q18 2 18 4V20Q18 22 16 22H8Q6 22 6 20V4Q6 2 8 2Z")
			s += _dot(HOT,12,6.2,2.65)+_dot(GOLD,12,12,2.1)+_dot(MINT,12,17.8,2.65)
			s += _path(INK,"M1.7 8H5V12.5L1.7 10ZM19 8H22.3V10L19 12.5Z")
		53: # A three-point crown with a dark band and ruby.
			s = _path(INK,"M1 6L7.6 10.2L12 2L16.4 10.2L23 6L19.5 18H4.5Z")
			s += _path(GOLD,"M3.7 9.4L8.3 12.6L12 5.1L15.7 12.6L20.3 9.4L18.4 16.5H5.6Z")
			s += _dot(HOT,12,13.1,2)
			s += _line(INK,2.2,"M6.4 20H17.6")
		54: # A hinged drafting compass following a blue arc.
			s = _line(INK,2.9,"M12 2.1V5M5.8 19.8L12 5L18.3 19.8")
			s += _line(BLUE,2.6,"M3.2 15.7Q12 21.8 20.8 15.7")
			s += _dot(INK,12,6.1,4.1)+_dot(GOLD,12,6.1,1.9)
			s += _path(INK,"M4.8 17.8L7.9 19L4.9 21.8ZM16.2 19L19.2 17.8L19.2 21.8Z")
		55: # Double elastic, pulled back between notched posts.
			s = _line(INK,3.9,"M4.6 6L6 13Q12 16 18 13L19.4 6M12 15V21.8")
			s += _line(HOT,2.8,"M4.6 6L12 11L19.4 6")
			s += _dot(AMBER,12,6,3.1)
		56: # Paired loops and shears sharing a brass rivet.
			s = _path(INK,"M6.2 2.1Q4.8 5.2 7.6 9.2L15.4 18.1L17.9 15.7Z")
			s += _path(INK,"M17.8 2.1Q19.2 5.2 16.4 9.2L8.6 18.1L6.1 15.7Z")
			for x in [6.6,17.4]:
				s += _dot(HOT,x,17.2,4.6)+_dot(WHITE,x,17.2,2.)
			s += _dot(AMBER,12,11.2,1.65)
		57: # Tape spool and loose end, with a torn edge.
			s = _path(INK,"M2.1 11A8.9 8.9 0 1 1 19.9 11Q19.9 14.5 17.8 16H22L20.8 18L19.6 17.3L18.5 20H10.8Q2.1 19.3 2.1 11Z")
			s += _dot(AMBER,10.25,10.6,6.9)+_dot(INK,10.25,10.6,3.8)+_dot(WHITE,10.25,10.6,2.2)
			s += _path(GOLD,"M11 16.7H20.5L18.3 19H11Z")
		58: # A desktop hole punch, lever raised above a perforated sheet.
			s = _path(INK,"M2 11L4.1 7.3L18 3Q20.4 3.1 20.5 6L6.5 11V16H21L19.8 19.5H4.2Z")
			s += _path(BLUE,"M7.5 12H22V15.5H7.5Z")
			for x in [10.2,14.7,19.2]:s += _dot(WHITE,x,13.8,1.25)
			s += _dot(AMBER,5,9.3,1.7)
		59: # Three folded stamps, 120 degrees apart.
			for k in 3:
				s += _rotate(_path([VIOLET,PINK,BLUE][k],"M12 0.6L18 5L16 10.1L12 13L7.9 10.1L6 5Z")
					+ _path(WHITE,"M12 3.1L14.8 6.8L12 9.8L9.2 6.8Z"),k*120.)
			s += _dot(INK,12,12,3.1)+_dot(AMBER,12,12,1.35)
		60: # Split orange dart in a charcoal fold, with two ignition streaks.
			s = _line(HOT,2.3,"M3.9 9.2L9.2 6.3M5.9 16.9L2.9 18.5")
			s += _line(AMBER,2.2,"M2 13.8L6.3 11.5")
			s += _path(INK,"M5.9 10.8L20.9 5L16 20.1L12.4 14.3Z")
			s += _path(HOT,"M7.6 10.9L20.9 5L12.9 13.1Z")
			s += _path(AMBER,"M13.4 13.7L20.9 5L16 18.3Z")
			s += _path(WHITE,"M10.1 17.8L12.4 13L18.8 7.3L13.6 14.2Z")
	return s


static func rasterize(id:int, side:int) -> Image:
	if id<0 or id>=COUNT or side<1 or side>256:return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">%s</svg>' % _mark(id)
	var image := Image.new()
	if image.load_svg_from_string(svg,side/12.0)!=OK:return null
	image.resize(side,side,Image.INTERPOLATE_LANCZOS)
	return image


static func draw(canvas:Node2D, id:int, p:Vector2, radius:float) -> void:
	if id<0 or id>=COUNT or radius<=0.0:return
	var diameter := radius * 2.0
	var scale := canvas.get_viewport_transform().get_scale().x
	var side := clampi(ceili(diameter*scale),16,192)
	var key := id*256 + side
	if not _cache.has(key):
		var source := rasterize(id,side)
		if source==null:return
		if _cache.size()>=CACHE_LIMIT:_cache.erase(_cache.keys()[0])
		_cache[key]=ImageTexture.create_from_image(source)
	canvas.draw_texture_rect(_cache[key],Rect2(p-Vector2.ONE*radius, Vector2.ONE*diameter),false)

extends RefCounted
## Build a thumbnail from the same launch vectors as the live dot formation.
const E=preload("res://game/emitter.gd")
const Words=preload("res://game/letters.gd")
static var WORD_PAGE:=E.TITLES.size()/10
static var stamps={}
const COLS=[Color("e94432"),Color("00799b"),Color("2ba968"),Color("f79524"),Color("6257d1")]

static func stamp(c,id:int,p:Vector2,span:float=18,density:=1):
	var key=id+100*density
	if not stamps.has(key):
		var e=E.new()
		e.pattern=id
		e.density=density
		e.previous_gap=PI*.5 if id>=E.Paths.FIRST else PI*.55
		var dots=PackedVector2Array()
		if id>=E.Paths.QUEUE:dots=E.Paths.stamp(id,density)
		elif id==E.Shape.WORDS:dots=Words.pixels("H")
		elif id==E.Shape.SPIRAL:
			var samples=20+density*6
			for i in samples:dots.append(Vector2.from_angle(i*TAU*1.37/samples)*(.15+i*.9/samples))
		elif id==E.Shape.CROSS:
			e.fired=2
			for v in e._velocities():
				for i in range(1,4):dots.append(v*i)
		elif id==E.Shape.SURF or id==E.Shape.GATE:
			for f in 2:
				e.fired=f
				for v in e._velocities():dots.append(v+Vector2(0,f*65))
		else:dots=e._velocities()
		if dots.is_empty():dots.append(Vector2.ZERO)
		var bounds=Rect2(dots[0],Vector2.ZERO)
		for v in dots:bounds=bounds.expand(v)
		for i in dots.size():dots[i]=(dots[i]-bounds.get_center())/maxf(1,bounds.size[bounds.size.max_axis_index()]*.5)
		stamps[key]=dots
	var points:PackedVector2Array=stamps[key]
	var color=COLS[id%COLS.size()]
	var radius=clampf(7./sqrt(points.size()),1.05,2.35)*span/18.
	for i in points.size():
		c.disk(p+points[i]*span,radius,COLS[(i+id)%COLS.size()] if span>30 else color)

static func page(c,index:int):
	var words=index==WORD_PAGE
	c._header("字母来信" if words else "弹幕图鉴","点按词组试飞" if words else "点按阵型试飞")
	if words:
		for i in Words.PHRASES.size():
			var y=194+i*51
			var x=54
			var text=" ".join(Words.PHRASES[i])
			for letter in text:
				if letter!=" ":
					for q in Words.pixels(letter):c.disk(Vector2(x,y)+q*4.2,1.75,COLS[(x/20+i)%5])
				x+=20
			c.glyph("next",Vector2(357,y),.59,c.MUTED)
			c.hit(Rect2(20,y-24,360,48),"phrase"+str(i))
	else:
		for i in 10:
			var id=index*10+i
			var x=28+(i%2)*178
			var y=218+(i/2)*78
			stamp(c,id,Vector2(x+23,y))
			c.label(E.TITLES[id],x+54,y-10,16,c.INK,-1)
			c.label(E.PACE[id],x+54,y+13,12,c.MUTED,-1)
			for j in 3:c.disk(Vector2(x+114+j*9,y+13),2.9,COLS[id%5] if j<E.RATINGS[id] else c.RULE)
			c.hit(Rect2(x-6,y-34,171,70),"pattern"+str(id))
			if i<8:c.line(Vector2(x,y+39),Vector2(x+151,y+39),c.RULE,1)
		c.label("向左滑动，查看更多阵型与字母来信" if index<WORD_PAGE-1 else "向左滑动，选择字母来信",200,578,11,c.MUTED)
	c._pager(WORD_PAGE+1)

# Only on the launch page. All of the paper becomes draggable after takeoff.
static func options(c,e):
	if e.practice==E.Shape.WORDS:
		var lines=Words.PHRASES[e.letter_index%Words.PHRASES.size()]
		for i in 2:
			var word:String=lines[i]
			var step=minf(11,260./(4*word.length()-2))*(1.10-.10*e.density)
			for q in Words.pixels(word):
				var letter=int((q.x+2*word.length()-1)/4)
				c.disk(Vector2(200,263+72*i)+q*step,step*.39,COLS[(i+letter)%COLS.size()])
	else:
		stamp(c,e.practice,Vector2(200,298),67,e.density)
	var hint:=""
	if e.practice==E.Shape.GAP:
		E.gap_mark(c,Vector2(200,298),PI*.55,e.density)
		hint="青色箭头指向下一圈的开口"
	elif e.practice>=E.Paths.FIRST: hint=E.Paths.ROWS[e.practice-E.Paths.FIRST][7]
	if not hint.is_empty():c.label(hint,200,392,14,c.INK)
	c.label("点按切换，滑动起飞",200,414,12,c.MUTED)
	for i in 2:
		var x=130+i*140
		var color=c.SKY if i==0 else Color("148a68")
		c.box(Rect2(x-61,434,122,44),Color(color,.08),22)
		var title="节奏  "+E.Rhythm.LABELS[e.rhythm] if i==0 else "间距  "+E.Rhythm.SPACING[e.density]
		c.label(title,x-7,456,14,color)
		c.glyph("next",Vector2(x+41,456),.5,color)
		c.hit(Rect2(x-63,431,126,50),"trial_rhythm" if i==0 else "trial_density")

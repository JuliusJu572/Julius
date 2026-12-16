extends RefCounted
## One fixed, breakable source. Every child is an ordinary arena dot.
enum Shape { RING, STAR, SURF, PULSE, SPIRAL, CROSS, GAP, WORDS, BLOOM, HEART, DIAMOND, PINWHEEL, GATE, HOURGLASS,
	ROSE, CLOVER, BUTTERFLY, PLUM, LOTUS, METEOR,
	RELAY, FAN, MOON, EIGHT, CROWN, SNOW, BOLT, LINKS, FISH, ARROWS,
	SUGAR, SAIL, BELL, SHELL, LOOM, SCROLL, ASTROID, KNOT, STAMP, TWINE,
	RIBBON, WINGS, BRAID, STAIRS, CURTAIN, ARCH, ROWS, UMBRELLA, ZIPPER, FLAGS }
const Paths=preload("res://game/pattern_paths.gd")
const QueueWave=preload("res://game/pattern_queue.gd")
const Letters=preload("res://game/letters.gd")
static var TITLES=["圆环","五角星","海浪","脉冲","单螺旋","双十字","缺口同心圆","字母来信","六瓣花","心跳",
	"方钻","纸风车","游动闸门","沙漏","四叶玫瑰","三叶草","双环蝶","五瓣梅","波纹莲","流星雨",
	"追浪","折扇","弦月","八字结","小王冠","雪晶","闪电","双扣环","小金鱼","雁阵"] + Paths.column(0)
static var RATINGS=[1,1,1,2,2,3,3,2,2,2, 2,2,2,1,3,2,2,2,3,3, 3,1,2,3,2,3,1,2,2,1] + Paths.column(1)
static var PACE=["等速","交错","起伏","忽快忽慢","连发","连转","移位","展开漂移","错瓣","三拍",
	"转角","四拍","换道","对开","急停冲刺","顿挫","双拍","渐快","长短拍","逐阵加速",
	"后排追越","摆动","换向","翻转","齿隙","旋转","折返","错扣","摆尾","分列"] + Paths.column(2)
const DENSE_LIMIT=272
const Rhythm=preload("res://game/pattern_tempo.gd")
var rhythm:=0
var variants:=RandomNumberGenerator.new()
var density := 1
var practice=-1
var phrase=-1
var previous=-1
var letter_index=0
var repeat_phrase=false
var previous_gap=0.0
var last_word=""
var featured=0

const FIRST := 14.0
const PERIOD := 22.0
const LIFE := 8.25
const WARNING := 1.8
# Wind-up, then cyclic gaps. No wait for the previous front to disappear.
# Time is relative to birth so a missed shot cannot retard the following one.
static var CADENCE := [
	[1.2,.84], [1.2,.96], [1.2,.79], [1.2,.52,1.03],
	[],[],[1.05,1.08],[.83,.90,1.56],
	[.90,1.04],[.85,.68,.74,1.06],[.78,.89],[.86,.59,.59,.59,.88],
	[.84,.79],[.83,.9],[.96,1.08],[.90,1.02],[.92,.96],[.88,1.04],
	[.96,1.05],[.9,.72,.72,.72,.90],
	[.84,.18,.18,.18,.18,1.04],[.90,.58],[.95,.84],[.92,1.02],[.87,.86],
	[.93,.98],[.83,.71],[.92,1.04],[.92,.94],[.86,.63]
] + Paths.column(5)
# Convert existing outlines to field units / second. Streams retain their
# measured straight-line speed. Curved silhouettes have slower inner points.
const SCALE := [1.85,1.55,1.56,1.75, 1.,1.,1.,1.,1.52,1.60,1.44,1.56,1.64,1.48,
	1.48,1.52,1.46,1.48,1.46,1.42]
const LIMIT := 155
const RED := Color("ee4936")
const CHARGE := .88
const STREAM_TIME := 3.0
const SPIRAL_RATES := [22.,30.,36.]
const CROSS_RATES := [10.,12.,15.]
const DRAW_TIME := 1.16
const FALL_SPEED := 150.
const Motifs=preload("res://game/motifs.gd")
var _word_started := false
var sites := RandomNumberGenerator.new()
var content := RandomNumberGenerator.new()
var _last_in_pool := [-1,-1,-1]
var _queues:Array[QueueWave] = []
var _plan_wave:QueueWave
var _arrows := PackedVector2Array()
var _ends := LIFE
var _gap_sign := 1.
var skipped := 0
var last_skip := {}
# Keep the 0.6.1 endpoint rays (two omitted margins on a 59/73/87 grid).
# Only resample the body. Even counts put a seam exactly opposite the arrow.
# At r=90 the standard pitch is 29.5, leaving 17.3 for the aircraft centre
# even with the largest two cores. Every bead still has its normal hit area.
const GAP_N := [14,18,20]
const GAP_WIDTH := [360.*10/59,360.*8/73,360.*8/87]
const GAP_TURN := [10.,15.,18.]
const GAP_SPEED := [122.,140.,152.]
const GAP_PERIOD := [1.18,1.08,.98]
const GAP_COUNT := [4,5,6]

var live := false
var clock := 20.0
var schedule := RandomNumberGenerator.new()

func schedule_live(value: int):
	live=true
	next_at=INF
	schedule.seed=value^0x77b11
	variants.seed=value^0x584ba
	sites.seed=value^0x340d2
	content.seed=value^0x38fb7
	letter_index=posmod(value,Letters.PHRASES.size())


func _opportunity(a):
	if a.elapsed<clock: return
	var t := floori(clock)
	clock+=5
	if not source.is_empty() or next_at<INF: return
	var odds := 4 if t<100 else (3 if t<150 else 2)
	# Show each signature formation once during the opening minute if
	# the director has not already picked it naturally.
	var spotlight=-1
	if t>=30 and t<75 and (featured&1)==0:spotlight=Shape.GAP
	elif t>=45 and t<75 and (featured&2)==0:spotlight=Shape.WORDS
	if schedule.randi_range(1,odds)!=1 and spotlight<0:return
	var pool := 22 if t<100 else (20 if t<150 else (18 if t<200 else 16))
	var draw := schedule.randi_range(0,pool-1)
	if draw==13 and spotlight<0:return
	if spotlight>=0:
		pattern=spotlight
	else:
		# Consume the original scheduling draw, independently select content.
		var old := schedule.randi_range(0,29)
		var roll := content.randi_range(0,99)
		var pool_id := 0 if roll<60 else (1 if roll<80 else 2)
		if pool_id==0:
			pattern=(old+1)%30 if old==_last_in_pool[0] else old
		else:
			var options := []
			var start := Paths.FIRST if pool_id==1 else Paths.QUEUE
			var rating := 1 if t<60 else (2 if t<120 else 3)
			for id in range(start,start+10):
				if RATINGS[id]<=rating and id!=_last_in_pool[pool_id]:options.append(id)
			pattern=options[content.randi_range(0,options.size()-1)]
	next_at=a.elapsed+2.0

var next_at := FIRST
var source: Dictionary = {}
var marker := Vector2.INF
var pattern := Shape.RING
var issued := 0
var fired := 0
var _born := 0.0
var _pulse_until := 0.0
var _down := 1.0


func step(a, dt: float) -> void:
	if not _queues.is_empty() and dt>0:
		for wave in _queues: wave.advance(a,dt)
		for d in a.dots:
			if d.has("formation_id"): d.queue.move(d,dt)
		for j in range(_queues.size()-1,-1,-1):
			if _queues[j].age>=_queues[j].ttl: _queues.remove_at(j)
	# Pulse timing belongs to each dot and survives removal of the source.
	if a.elapsed < _pulse_until:
		for d in a.dots:
			if d.has("pulse"):
				d.v = d.pulse * _pace(d.motif, d.age, d.lane)
	if a.level != 0 or a.practice_item >= 0 or a.boss or a.director.pending or a.director.breathe > 0:
		if not source.is_empty(): _retire(a)
		for wave in _queues: wave.waiting.clear()
		marker = Vector2.INF
		if live:
			# A visitor replaces these beats. Don't replay missed rolls on exit.
			clock=maxf(clock,5*(floorf(a.elapsed/5)+1))
			next_at=INF
		else:next_at = maxf(next_at, a.elapsed + 2.5)
		return
	if live: _opportunity(a)
	if source.is_empty():
		if a.elapsed < next_at - WARNING: return
		if not marker.is_finite(): _plan(a)
		if marker.is_finite() and a.elapsed >= next_at:
			if a.dots.size() < LIMIT - 20 and marker.distance_to(a.player) >= 90:
				_spawn(a)
			else:
				# Never teleport the hazard away from a camped warning.
				next_at = INF if live else a.elapsed + 2.5
			marker = Vector2.INF
		return
	var age: float = a.elapsed - _born
	var stream := pattern == Shape.SPIRAL or pattern == Shape.CROSS
	if age >= (CHARGE + STREAM_TIME if stream else _ends) or source.ttl <= dt or not a.dots.has(source):
		_retire(a)
		return
	var palette_index := issued + (floori(age * 6) if a.view_motion else 0)
	source.col = a.COLORS[palette_index % a.COLORS.size()]
	while age + .00001 >= _next_shot():
		_emit(a)
		fired += 1
		if pattern>=Paths.QUEUE: _prepare_wave()


func _next_shot() -> float:
	var mode := clampi(density,0,2)
	if pattern==Shape.GAP:
		return 1.05+fired*GAP_PERIOD[mode] if fired<GAP_COUNT[mode] else INF
	if pattern>=Paths.FIRST:
		return Paths.WINDUP+fired*Paths.interval(pattern,mode) if fired<Paths.batches(pattern) else INF
	if pattern in [Shape.SPIRAL,Shape.CROSS]:
		var rate:float = SPIRAL_RATES[mode] if pattern==Shape.SPIRAL else CROSS_RATES[mode]
		return CHARGE + fired / rate if fired < rate * STREAM_TIME else INF
	var row:Array=CADENCE[pattern]
	var width:=row.size()-1
	var span:=0.0
	for i in width:
		span+=row[i+1]*(fired/width+int(i<fired%width))
	var factor:float=[1.13,1.,.89][mode]
	if rhythm==Rhythm.Kind.FAST:factor*=.86
	elif rhythm==Rhythm.Kind.SLOW:factor*=1.05
	var t:float=row[0]+span*factor
	# Do not start a final line if its partner would miss the cutoff.
	var end:=t
	if pattern==Shape.WORDS and fired%2==0:end+=row[1]*factor
	return t if end<LIFE-.06 else INF


# The source can disappear at any time. Each point carries its own initial
# vector, score and beat. No per-frame allocations or lists of dead children.
static func _pace(shape: int, age: float, lane: int) -> float:
	match shape:
		Shape.PULSE:
			return 1.0 + .57 * cos(age * TAU / 1.18)
		Shape.ROSE:
			if age < 1.02: return 1.0
			if age < 1.42: return 0.0
			return 1.62 - .40*smoothstep(1.85,2.3,age)
		Shape.CLOVER:
			return 1.55 - .76*smoothstep(.14,.74,age) + .47*smoothstep(.94,1.37,age)
		Shape.BUTTERFLY:
			var t := fmod(age,1.28)
			return .53 + .88*maxf(0,1-absf(t-.15)/.15) + .72*maxf(0,1-absf(t-.54)/.19)
		Shape.PLUM:
			return .48 + .96*smoothstep(.21,2.1,age)
		Shape.LOTUS:
			var beat := fmod(age + lane*.72,1.44)
			if beat < .65: return 1.28
			return 1.46 if beat > .97 and beat < 1.18 else .52
		Shape.METEOR:
			var begin := .72 - lane*.13
			return .72 + (.36 + .15*lane)*smoothstep(begin,begin+.6,age)
	return 1.0


# Both ends of a rose petal meet at the source. Omit the shared endpoints
# and redistribute points toward the stalk to keep the tip from clumping.
func _petals(points: PackedVector2Array, count: int, steps: int, span: float, base: float) -> void:
	# An even step count keeps each petal tip present in every mode.
	steps += 4 * (clampi(density,0,2)-1)
	var rotation := (fired * PI / count) + PI/2
	for k in count:
		var axis := rotation + k * TAU / count
		for j in range(1,steps):
			var u := float(j)/steps
			u -= .042*sin(TAU*u)
			var angle := axis + (u-.5) * span
			var r := base + (112.0-base)*sin(PI*u)
			points.append(Vector2.from_angle(angle)*r)


func _plan(a) -> void:
	if live:
		var choice:=Rhythm.roll(variants,a.elapsed)
		rhythm=choice.x
		density=mini(1,choice.y) if a.elapsed<120 else choice.y
		if pattern==Shape.GAP and (featured&1)==0:
			rhythm=0
			density=0
	if practice>=0:pattern=practice
	elif not live: pattern = issued % Shape.size()
	_down = 1.0 if live or practice>=0 or a.player.y >= 310 else -1.0
	# Roll once per warning. Pick a visible point away from the aircraft,
	# pickups and any surviving old shots. A camped warning is cancelled,
	# never moved on top of the player on the frame the source activates.
	for attempt in 16:
		var site:=Vector2(sites.randf_range(48.,352.),sites.randf_range(52.,568.))
		if pattern>=Paths.QUEUE:
			# A stationary edge beacon announces and can cancel future waves.
			# Its paint dots enter at their own announced points, not from it.
			if pattern==Shape.ROWS:
				site.x=lerpf(48.,80.,(site.x-48.)/152.) if site.x<200 else lerpf(320.,352.,(site.x-200.)/152.)
			else:
				site.y=lerpf(52.,94.,(site.y-52.)/516.)
		if site.distance_squared_to(a.player)<145*145:continue
		if pattern==Shape.GAP and _turn_for(site,a.player)==0:continue
		if a.items.any(func(it):return it.p.distance_squared_to(site)<42*42):continue
		if attempt<10 and a.dots.any(func(d):return d.p.distance_squared_to(site)<24*24):continue
		marker=site
		break
	if not marker.is_finite():
		# A crowded board may not have room for a clear warning.
		next_at=INF if live else a.elapsed+2.5
		return
	_down=1.0 if marker.y<310 else -1.0


func _spawn(a) -> void:
	if pattern==Shape.GAP:
		_gap_sign=_turn_for(marker,a.player)
		if _gap_sign==0:
			next_at=INF if live else a.elapsed+2.5
			return
		previous_gap=marker.angle_to_point(a.player)+.14
		_intro_gap=(featured&1)==0
		featured|=1
	elif pattern>=Paths.FIRST:
		previous_gap=marker.angle_to_point(a.player)
	issued += 1
	previous=pattern
	_last_in_pool[0 if pattern<Paths.FIRST else (1 if pattern<Paths.QUEUE else 2)]=pattern
	if pattern==Shape.WORDS:
		featured|=2
		phrase=letter_index%Letters.PHRASES.size()
		if not repeat_phrase:letter_index+=1
	_ends=LIFE
	if pattern>=Paths.FIRST:
		_ends=Paths.WINDUP+(Paths.batches(pattern)-1)*Paths.interval(pattern,density)+.12
	a.add_dot(marker, Vector2.ZERO, 0, 9.6, _ends + 1.0)
	source = a.dots.back()
	source.source = issued
	source.col = a.COLORS[issued % a.COLORS.size()]
	fired = 0
	_born = a.elapsed
	if pattern>=Paths.QUEUE: _prepare_wave()
	var pause := 10.5 if practice>=0 else PERIOD
	if pattern>=Paths.FIRST: pause=maxf(pause,_ends+Paths.LIMIT+WARNING)
	next_at = INF if live else _born+pause


func _velocities() -> PackedVector2Array:
	if pattern>=Paths.QUEUE:
		# Edge paths have no shared launch velocity. See QueueWave.move.
		return PackedVector2Array()
	if pattern>=Paths.FIRST: return Paths.vectors(pattern,density,fired,previous_gap)
	var delta := clampi(density,0,2)-1
	var points := PackedVector2Array()
	match pattern:
		Shape.RING:
			var count := 14 + 4*delta
			for i in count:
				points.append(Vector2.from_angle(i * TAU / count + fired * .21) * 91)
		Shape.STAR:
			for i in 10:
				var angle := -PI / 2 + i * TAU / 10 + fired * PI / 5
				var p := Vector2.from_angle(angle) * (51 if i%2 else 111)
				var q := Vector2.from_angle(angle + TAU / 10) * (111 if i%2 else 51)
				points.append(p)
				if delta == 0: points.append((p + q) * .5)
				elif delta > 0:
					points.append(p.lerp(q,1./3))
					points.append(p.lerp(q,2./3))
		Shape.SURF:
			var reach := 7 + 2*delta
			for i in range(-reach, reach+1):
				var x := i * 7.0 / reach
				var height := 94.0 + 17.0 * sin(x * PI / 4 + fired * PI)
				points.append(Vector2(x * 12, height * _down))
		Shape.PULSE:
			var count := 10 + 2*delta
			for i in count:
				points.append(Vector2.from_angle(i * TAU / count + (fired%2) * PI / count) * 92)
		Shape.SPIRAL:
			# About 1.35 turns at radius 165. The outer beads separate naturally.
			# Preserve the winding rate while changing the bead spacing.
			var turn: float = [.08,.06,.05][delta+1]
			points.append(Vector2.from_angle(fired * TAU * turn) * 193.24)
		Shape.CROSS:
			var beat: int = fired
			# Two counter-rotating crosses coincide every tenth beat.
			for arm in 4:
				var angle := arm * PI / 2
				points.append(Vector2.from_angle(angle + deg_to_rad(beat * 5.4)) * 193.24)
				if beat % 10 != 0:
					points.append(Vector2.from_angle(angle - deg_to_rad(beat * 3.6)) * 193.24)
			# Keep the finer spray on alternate group heads only.
			if beat % 8 == 0:
				var count := 10 + 4*delta
				for i in count:
					var v := Vector2.from_angle(i * TAU / count + deg_to_rad(beat * 3.6)) * 193.24
					var clear := true
					for other in points:
						if v.distance_squared_to(other) < 32 * 32: clear = false
					if clear: points.append(v)
		Shape.GAP:
			var gap := _axis(fired)
			var n:int = GAP_N[density]
			var width := deg_to_rad(GAP_WIDTH[density])
			for i in n:
				var theta := gap+width*.5+(TAU-width)*i/(n-1)
				points.append(Vector2.from_angle(theta)*GAP_SPEED[density])
			return points
		Shape.BLOOM:
			var count := 42 + 12*delta
			for i in count:
				var t=i*TAU/count
				points.append(Vector2.from_angle(t+fired*PI/6)*(80+26*cos(6*t)))
		Shape.HEART:
			var count := 36 + 8*delta
			for i in count:
				var t=i*TAU/count
				var y=13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t)
				points.append(Vector2(16*pow(sin(t),3),-y)*5.9)
		Shape.DIAMOND:
			var edge := 8 + 2*delta
			for i in 4:
				var tip=Vector2.UP.rotated(i*PI/2+fired*PI/4)*116
				for j in edge:points.append(tip.lerp(tip.rotated(PI/2),float(j)/edge))
		Shape.PINWHEEL:
			var length := 6 + 2*delta
			for i in 4:
				for j in length:
					var u := j*5./(length-1)
					points.append(Vector2.from_angle(i*PI/2+.18*u+fired*.37)*(39+15*u))
		Shape.GATE:
			var opening: int = [-1,0,1,0][fired%4] * (4+delta)
			var reach: int = [10,11,14][delta+1]
			var free := 2 if delta < 0 else 1
			for i in range(-reach,reach+1):
				if absi(i-opening)>free:points.append(Vector2(i*110./reach,98*_down))
		Shape.HOURGLASS:
			var reach := 6 + 2*delta
			for side in [-1,1]:
				for i in range(-reach,reach+1):
					var x := i*6./reach
					points.append(Vector2(x*12,side*(104-absf(x)*5)))
		Shape.ROSE:
			_petals(points,4,16,PI/2,0.0)
		Shape.CLOVER:
			_petals(points,3,18,1.80,0.0)
		Shape.BUTTERFLY:
			var steps := 23 + 6*delta
			for side in [-1,1]:
				for j in range(1,steps):
					var t := j*PI/steps
					var wing := Vector2(side*115*sin(t),68*sin(2*t))
					points.append(wing.rotated((fired-1)*PI/7))
		Shape.PLUM:
			_petals(points,5,12,1.08,33.0)
		Shape.LOTUS:
			# Separate inner and outer rings, each with an actual missing arc.
			var slots := 30 + 6*delta
			for band in 2:
				for j in range(2,slots-1):
					var t := TAU*j/slots + band*.36 + fired*.71
					var r := (104-39*band) + (14-6*band)*cos(6*t)
					points.append(Vector2.from_angle(t+PI*.5)*r)
		Shape.METEOR:
			for arm in range(-3,4):
				if arm == [-1,1,0,-1][fired%4]: continue
				var dir := Vector2.from_angle(_down*(PI*.5 + arm*.32))
				# Change the train length in dots, never fill the skipped arm.
				var steps := 4 + delta
				for j in steps+1:
					points.append(dir * (62+j*56./steps))
		_:
			return Motifs.vectors(pattern-Shape.RELAY,fired,delta,_down)
	if SCALE[pattern]!=1.0:
		for i in points.size():points[i]*=SCALE[pattern]
	return points


func _word(a):
	# The leading line travels farther. Send the bottom word first when
	# dropping so both lines read top to bottom once they have opened.
	var first:=fired%2==0
	if first:_word_started=false
	elif not _word_started:return
	var line:=1-fired%2 if _down>0 else fired%2
	var text:String=Letters.PHRASES[phrase][line]
	var pts=Letters.pixels(text)
	# Reserve room for the matching line before beginning a new phrase.
	var reserve:=Letters.pixels(Letters.PHRASES[phrase][1-line]).size() if first else 0
	if a.dots.size()+pts.size()+reserve>DENSE_LIMIT:return
	if source.p.distance_squared_to(a.player)<36*36:return
	_word_started=first
	last_word=text
	# Keep every pixel and a side passage even for seven-letter words.
	var mode := clampi(density,0,2)
	var scale: float = [1.09,1.,.9][mode]
	var span: float = Letters.spread(text)*scale
	var pitch := Vector2(span,span*(1.08 if mode == 0 else .96 if mode == 2 else 1.))
	for q:Vector2 in pts:
		# All strokes leave the same point. The horizontal component
		# ends once the lettering has unfolded, even after the source dies.
		var end=Vector2(200,source.p.y+_down*144)+q*pitch
		var v=(end-source.p)/DRAW_TIME
		a.add_dot(source.p,v,0,minf(5.45,span*.39),7.4,0.0,true)
		var d=a.dots.back()
		d.volley=source.source
		d.unfold=DRAW_TIME
		d.drift=Vector2(0,FALL_SPEED*_down)
		var ix=floori((q.x+2*text.length()-1)/4.)
		d.col=a.COLORS[[1,0,3,7,4,8,1][(ix+fired)%7]]


func _emit(a) -> void:
	if pattern>=Paths.QUEUE:
		if a.dots.size()+_reserved()+_plan_wave.waiting.size()>DENSE_LIMIT:
			_skip("capacity")
		elif Array(_arrows).any(func(p):return p.distance_squared_to(a.player)<36*36):
			_skip("camped edge")
		else:
			_plan_wave.web_delay=QueueWave.Web.DELAY if a.buffs.has(13) else 0.
			_queues.append(_plan_wave)
		return
	if pattern==Shape.WORDS:
		var first:int=a.dots.size()
		_word(a)
		for i in range(first,a.dots.size()):_time_child(a.dots[i],0.)
		return
	var points := _velocities()
	var stream := pattern == Shape.SPIRAL or pattern == Shape.CROSS
	# Drop a whole beat under pressure. Leave room for ordinary spawns.
	var dense:=pattern>=Shape.CROSS
	if a.dots.size()+_reserved()+points.size() > (DENSE_LIMIT if dense else LIMIT - (15 if stream else 0)):
		_skip("capacity")
		return
	if source.p.distance_squared_to(a.player)<36*36:
		_skip("camped source")
		return
	for i in points.size():
		var v := points[i]
		var p: Vector2 = source.p
		# Arena supplies a fresh color from the full palette on each add.
		var radius := 7.4 if pattern<Paths.FIRST and (fired+i)%4==1 else 5.8
		a.add_dot(p,v,0,radius,5.2,0.,dense)
		var child: Dictionary = a.dots.back()
		child.volley = source.source
		if rhythm!=0:
			_time_child(child, _next_shot()-CHARGE if stream else 0.0)
		elif pattern == Shape.PULSE or (pattern >= Shape.ROSE and pattern <= Shape.METEOR):
			child.pulse = v
			child.motif = pattern
			child.lane = (0 if i*2 < points.size() else 1) if pattern == Shape.LOTUS else (fired%4 if pattern == Shape.METEOR else 0)
			child.v = v * _pace(pattern, 0, child.lane)
			_pulse_until = a.elapsed + child.ttl
		if pattern>=Paths.FIRST:
			child.ttl=Paths.lifetime(pattern,density,fired)
			child.wave_id=fired
			child.index=i
		elif pattern==Shape.GAP:
			child.wave_id=fired


# Nothing here refers back to the source. A second source cannot change
# the pace of dots still crossing the page from the first one.
func _time_child(d: Dictionary, offset: float) -> void:
	if rhythm==0:return
	d.rhythm=rhythm
	d.phase=offset
	if rhythm in [Rhythm.Kind.SLOW,Rhythm.Kind.BRAKE]:
		d.ttl*=1.32


func cancel(owner: int) -> void:
	if not source.is_empty() and source.source == owner:
		for wave in _queues:
			if wave.owner==owner: wave.waiting.clear()
		source = {}
		_prepare_wave()


func _retire(a) -> void:
	a.dots.erase(source)
	source = {}
	_prepare_wave()


func draw(a) -> void:
	if marker.is_finite():
		var phase := fposmod(a.elapsed - next_at + WARNING, .4)
		if not a.view_motion or phase < .2:
			var top := marker + Vector2(0, -18)
			var left := marker + Vector2(-19, 15)
			var right := marker + Vector2(19, 15)
			a.poly([top, right, left], Color.WHITE)
			a.path([top, right, left, top], RED, 3.2)
			a.line(marker + Vector2(0, -6), marker + Vector2(0, 4), RED, 3.5)
			a.disk(marker + Vector2(0, 9), 2, RED)
	if source.is_empty(): return
	var p: Vector2 = source.p
	if pattern==Shape.GAP and fired<GAP_COUNT[density]: _draw_opening(a,p)
	if pattern>=Paths.QUEUE and _next_shot()-(a.elapsed-_born)<=Paths.WINDUP: _draw_edge(a)
	a.disk(p, 10.4, RED)
	a.disk(p, 8.1, Color.WHITE)
	a.disk(p, 6.5, source.col)
	if pattern not in [Shape.SPIRAL,Shape.CROSS]:
		var left: float = _next_shot() - (a.elapsed-_born)
		if left >= 0.0 and left <= .66:
			# A single contracting mark before each volley, stationary in calm mode.
			a.ring(p, 13.0+left*11 if a.view_motion else 14.0, Color(RED,.82),1.6)


# Reserve the first two rings and their approach, never the entire run.
var _intro_gap := false

func holds_wall() -> bool:
	if not live or pattern!=Shape.GAP: return false
	if source.is_empty(): return next_at<INF and (featured&1)==0
	return _intro_gap and fired<3


# Sweep only this individual bead against the probe, never a connecting line
# to a neighbouring bead. Fast curves carry interior trajectory samples.
static func swept_distance(d:Dictionary, point:Vector2, from:=Vector2.INF) -> float:
	var start:Vector2 = from if from.is_finite() else point
	if from.is_finite():start=start.lerp(point,d.get("sweep_start",0.))
	var p:Vector2 = d.get("previous_pos",d.p)-start
	var trail:PackedVector2Array = d.sweep if d.has("sweep") else PackedVector2Array([d.p])
	var closest := p.length_squared()
	for i in trail.size():
		var q := trail[i]-start.lerp(point,(i+1.)/trail.size())
		if p!=q: closest=minf(closest,Geometry2D.get_closest_point_to_segment(Vector2.ZERO,p,q).length_squared())
		p=q
	return sqrt(closest)


func _reserved() -> int:
	var n := 0
	for wave in _queues: n+=wave.waiting.size()
	return n


func _skip(reason:String) -> void:
	skipped+=1
	last_skip={"owner":issued,"wave":fired,"reason":reason}


func _prepare_wave() -> void:
	_plan_wave=null
	_arrows=PackedVector2Array()
	if source.is_empty() or fired>=Paths.batches(pattern): return
	_plan_wave=QueueWave.new(pattern,density,fired,issued,rhythm)
	_arrows=_plan_wave.warnings()


func _axis(k:int) -> float:
	return previous_gap+_gap_sign*k*deg_to_rad(GAP_TURN[density])


# A ray which reaches r=150 inside this inset rectangle also crosses the
# two closer radii. Keep both collision cores clear at the inner sample.
func _turn_for(site:Vector2, pilot:Vector2) -> float:
	var origin := site.angle_to_point(pilot)+.14
	var half := .5*deg_to_rad(GAP_WIDTH[density])-.14
	for sign in [1.,-1.]:
		var good := true
		for k in GAP_COUNT[density]:
			var axis:float = origin+sign*k*deg_to_rad(GAP_TURN[density])
			var fits := false
			for offset in [0.,-.25,.25,-.5,.5,-.75,.75,-1.,1.]:
				var point := site+150*Vector2.from_angle(axis+offset*half)
				if Rect2(10,10,380,600).has_point(point):
					fits=true
					break
			if not fits:
				good=false
				break
		if good: return sign
	return 0.


func _draw_opening(a,p:Vector2) -> void:
	gap_mark(a,p,_axis(fired),density)


static func gap_mark(a,p:Vector2,axis:float,spacing:int) -> void:
	var half := .5*deg_to_rad(GAP_WIDTH[spacing])
	var color := Color("087b78")
	var v := Vector2.from_angle(axis)
	for sign in [-1.,1.]:
		var edge := v.rotated(sign*half)
		# Stagger bracket and arrow radii so the restored, narrower opening
		# remains legible on a small phone and in the practice thumbnail.
		var end := p+edge*38
		var mark := [end-edge*6,end,end+edge.orthogonal()*sign*4]
		a.path(mark,Color.WHITE,4.1)
		a.path(mark,color,2.2)
	var tip := p+v*30
	var wing := v.orthogonal()*4.5
	var arrow := [tip-v*6+wing,tip,tip-v*6-wing]
	a.path(arrow,Color.WHITE,4.4)
	a.path(arrow,color,2.4)


func _draw_edge(a) -> void:
	for p in _arrows:
		var inward := Vector2.DOWN
		if pattern==Shape.ROWS: inward=Vector2.RIGHT if p.x<200 else Vector2.LEFT
		var wing := inward.orthogonal()*4.5
		var chevron := [p-inward*3+wing,p+inward*2,p-inward*3-wing]
		a.path(chevron,Color.WHITE,4.5)
		a.path(chevron,RED,2.6)

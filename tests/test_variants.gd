extends SceneTree
## godot --headless --script tests/test_variants.gd
## Each case uses the normal practice snapshot twice: uninterrupted and cancelled.
const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const Emitter := preload("res://game/emitter.gd")
const Rhythm := preload("res://game/pattern_tempo.gd")
const Shape := Emitter.Shape
const Kind := Rhythm.Kind
const STEP := 1.0/60
const SITE := Vector2(200,132)
# Authored number of points in the first complete volley. WORLD retains
# every pixel at all three densities. Streams also vary in beats per second.
const SIZE := [
	[10,14,18], [10,20,30], [11,15,19], [8,10,12], [1,1,1], [8,12,16],
	[50,66,80], [51,51,51], [30,42,54], [28,36,44], [24,32,40],
	[16,24,32], [16,20,26], [18,26,34], [44,60,76], [39,51,63],
	[32,44,56], [35,55,75], [42,54,66], [24,30,36]]
const BEATS := [3,2,3,4,0,0,3,2,2,3,3,4,4,3,3,3,3,3,2,4]
var checks := 0
var errors := 0
var cases := 0
var skipped := 0
var launches := 0
var current := ""
var originals := {}
var spacing := {}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors<=12: push_error(current+" "+reason)


func trial(shape: int, mode: int, density: int) -> Arena:
	var a := Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":417, "practice_pattern":shape, "rhythm":mode, "density":density,
		"phrase":0},Profile.new().data)
	a.view_motion = false
	a.paint.enabled = false
	a.player = Vector2(22,594)
	a.target = a.player
	a.safe = 60
	# Fast forward the empty introduction, retaining the warning and charge.
	a.step(.35)
	check(a.emitter.marker==SITE and a.dots.is_empty(),"warning")
	a.step(1.60)
	for i in 5:
		if a.emitter.issued==0: a.step(STEP)
	check(a.emitter.issued==1 and a.emitter.pattern==shape and a.emitter.density==density
		and a.emitter.rhythm==mode and a.dots.size()==1,"practice selection")
	a.step(.64)
	return a


# Independent expectations for displacement, not just the stored velocity:
# time scaling, stops and releases happen when the arena advances a dot.
func rate(mode: int, t: float) -> float:
	match mode:
		Kind.SLOW: return .72
		Kind.FAST: return 1.28
		Kind.SURGE: return .68 if t<1.30 else 1.47
		Kind.BRAKE: return 1.38 if t<.87 else .58
		Kind.HOLD: return 1.0 if t<1.02 else (0.0 if t<1.48 else 1.49)
	return 1.0


func first_volley(a: Arena, shape: int, mode: int, density: int) -> Array:
	for i in 42:
		if a.emitter.fired==0: a.step(STEP)
	var fresh := a.dots.filter(func(d): return d.has("volley"))
	check(a.emitter.fired==1 and fresh.size()==SIZE[shape][density],"first volley size %d"%fresh.size())
	var signature := PackedVector2Array()
	var good := true
	for d in fresh:
		var v: Vector2 = d.get("pulse",d.v)
		signature.append(v)
		var offset := .19 if shape<Shape.SPIRAL else 0.
		var origin := SITE+v*offset
		var expected: Vector2 = origin+d.v*STEP*rate(mode,d.age)
		good = good and d.volley==1 and d.get("rhythm",0)==mode and d.p.is_finite() and v.is_finite()
		good = good and v.length()>.01 and v.length()<240 and d.p.distance_to(expected)<.001
	check(good,"valid motion and common origin")
	var key := Vector2i(shape,density)
	if mode==Kind.NATIVE: originals[key]=signature
	else: check(originals[key]==signature,"a speed setting changed the geometry")
	return fresh


func interruption(shape: int, mode: int, density: int) -> void:
	var a := trial(shape,mode,density)
	var e = a.emitter
	var first := first_volley(a,shape,mode,density)
	if first.is_empty():
		a.free()
		return
	# Follow a downward bead so the fast setting cannot send it off the page.
	# For continuous streams, select a later row with a nonzero time offset.
	var row := 4+density if shape==Shape.SPIRAL else (2 if shape==Shape.CROSS else 1)
	for i in 16:
		if e.fired<row: a.step(STEP)
	var probe: Dictionary = {}
	var score := -INF
	for d in a.dots:
		if not d.has("volley") or d.age>STEP+.00001:continue
		var toward_center: float = d.v.y-.33*absf(d.v.x)
		if toward_center>score:
			score=toward_center
			probe=d
	check(e.fired==row and not probe.is_empty(),"downward probe")
	if e.source.is_empty() or probe.is_empty():
		a.free()
		return
	var phase := 0.0
	if shape==Shape.SPIRAL: phase=(row-1)/[22.,30.,36.][density]
	if shape==Shape.CROSS: phase=1./[10.,12.,15.][density]
	if mode!=Kind.NATIVE: check(is_equal_approx(probe.phase,phase),"stream phase")
	var amount := a.dots.size()-1
	a.destroy(a.dots.find(e.source))
	check(e.source.is_empty() and a.dots.size()==amount and a.kills==1,"cancel source only")
	# Simulate changing the next selection. Children retain their own clocks.
	e.rhythm=(mode+3)%6
	e.density=(density+1)%3
	var timer := STEP*rate(mode,STEP)
	var healthy := true
	var still := false
	var resumed := false
	var initial_velocity: Vector2 = probe.v
	var dt := STEP
	for tick in 105:
		var before: Vector2 = probe.p
		a.step(dt)
		var factor := rate(mode,probe.age+phase)
		var motion: Vector2 = probe.p-before
		timer += dt*factor
		healthy = healthy and probe.p.is_finite() and probe.v.is_finite() and probe.v.length()<300
		if shape!=Shape.WORDS:
			healthy = healthy and motion.distance_to(probe.v*dt*factor)<.001
			if mode!=Kind.NATIVE: healthy = healthy and probe.v == initial_velocity
		if factor==0: still = still or motion==Vector2.ZERO
		elif still and motion.length()>.01: resumed=true
	if mode==Kind.HOLD:check(still and resumed,"hold and relaunch")
	check(healthy and a.dots.has(probe) and e.fired==row and e.issued==1,"survivor clock and travel")
	if shape==Shape.WORDS:
		var pixels := Emitter.Letters.pixels("WORLD")
		var step_x: float = 15.5*[1.09,1.,.9][density]
		var step_y: float = step_x*[1.08,1.,.96][density]
		var drift := Vector2.DOWN*92*(timer-1.22)
		var whole := timer>=1.22 and a.dots.size()==pixels.size()
		for i in mini(first.size(),pixels.size()):
			var q := SITE+Vector2.DOWN*160+pixels[i]*Vector2(step_x,step_y)+drift
			whole = whole and first[i].p.distance_to(q)<.005 and first[i].v==Vector2(0,92)
		check(whole,"all letters unfold, then drift after cancellation")
		spacing[Vector2i(mode,density)] = first[0].p.distance_to(first[1].p)
	a.free()


func complete(shape: int, mode: int, density: int) -> void:
	var a := trial(shape,mode,density)
	var e = a.emitter
	var stream := shape in [Shape.SPIRAL,Shape.CROSS]
	# Isolated volleys are separated by at least half a second. Use a coarser
	# tick for those; sample both continuous streams at full physics rate.
	var dt := STEP if stream else STEP*2
	var beats := 0
	var emitted := 0
	var peak := 0
	var intact := true
	var last := 0.0
	var lifetime := Emitter.CHARGE+3. if stream else Emitter.LIFE
	for i in ceili(lifetime/dt)+1:
		a.step(dt)
		peak=maxi(peak,a.dots.size())
		if e.source.is_empty():break
		if e.fired==beats:continue
		last=a.elapsed
		var count := 0
		for d in a.dots:
			if d.age>dt+.00001 or not d.has("volley"):continue
			count+=1
			intact = intact and d.p.is_finite() and d.v.is_finite() and d.v.length()<=300
		var expected: int = SIZE[shape][density]
		if shape==Shape.WORDS and beats:expected=Emitter.Letters.pixels("HELLO").size()
		if shape==Shape.SPIRAL:
			var beat_time: float = Emitter.CHARGE+beats/[22.,30.,36.][density]
			intact=intact and absf(last-e._born-beat_time)<dt+.0001
		if shape==Shape.CROSS:
			var beat: int = (beats/3)*8+beats%3 if density==0 else (beats/4)*8+beats%4
			var beat_time: float = Emitter.CHARGE+beat/[10.,12.,15.][density]
			intact=intact and absf(last-e._born-beat_time)<dt+.0001
			expected = 4 if beat%10==0 else 8
			if beat%16==0:
				# Both crosses and the fine spray share a few directions.
				expected=[[8,10,12],[12,14,14],[16,18,16]][density][beat/16]
			if count==0 and a.dots.size()+expected>140:
				skipped+=1
				expected=0
		intact=intact and count==expected
		emitted+=count
		beats+=1
	var n: int = BEATS[shape]
	if shape==Shape.SPIRAL:n=[66,90,108][density]
	if shape==Shape.CROSS:n=[12,20,24][density]
	check(intact and beats==n and emitted>0,"whole beats %d/%d, %d points"%[beats,n,emitted])
	check(e.source.is_empty() and e.issued==1 and peak<=(140 if stream else Emitter.DENSE_LIMIT),"cap and expiry")
	launches+=beats
	if shape!=Shape.WORDS and not stream:
		var span: float = Emitter.TIMES[shape][-1]-Emitter.TIMES[shape][0]
		var expected: float = Emitter.TIMES[shape][0]+span*[1.16,1.,.86][density]
		check(absf(last-e._born-expected)<=dt+.001,"last beat spacing")
	a.free()


func run() -> void:
	var start := Time.get_ticks_msec()
	check(Shape.size()==20 and Kind.size()==6 and Rhythm.SPACING.size()==3,"selection dimensions")
	for shape in 20:
		for mode in 6:
			for density in 3:
				current="%02d/%d/%d"%[shape,mode,density]
				interruption(shape,mode,density)
				complete(shape,mode,density)
				cases+=1
	for mode in 6:
		var wide: float = spacing.get(Vector2i(mode,0),0)
		var normal: float = spacing.get(Vector2i(mode,1),0)
		var close: float = spacing.get(Vector2i(mode,2),0)
		check(wide>normal and normal>close and close>0,"word pitch %d"%mode)
	for bad in [-1,6,999]:
		check(Rhythm.rate(bad,1.2)==1.0 and not Rhythm.warning(bad,1.2),"neutral invalid speed")
	print("Pattern variants: %d combinations, %d beats, %d skipped by cap, %d checks, %d errors, %.2f s."%
		[cases,launches,skipped,checks,errors,(Time.get_ticks_msec()-start)/1000.0])
	quit(int(errors>0 or cases!=360))

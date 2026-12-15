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
	[32,44,56], [35,55,75], [42,54,66], [24,30,36],
	[5,7,9], [10,14,18], [20,28,36], [36,44,52], [19,25,31],
	[30,36,42], [13,19,25], [34,42,50], [24,30,36], [15,21,27]]
# Independent score in hundredths of a second. The first number is the windup.
# Subsequent numbers are gaps in one cycle, counted one at a time below.
const SCORE := [
	[120,84], [120,96], [120,79], [120,52,103], [], [], [85,82], [83,90,156],
	[90,104], [85,68,74,106], [78,89], [86,59,59,59,88], [84,79], [83,90],
	[96,108], [90,102], [92,96], [88,104], [96,105], [90,72,72,72,90],
	[84,18,18,18,18,104], [90,58], [95,84], [92,102], [87,86], [93,98],
	[83,71], [92,104], [92,94], [86,63]]
# Every eighth cross has a finer spray. Omit rays that coincide with the arms.
const SPRAY := [[8,12,10,12],[12,14,14,14,14],[16,16,18,14,16,14]]
var sites := {}
var overlaps := 0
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
	a.setup(0,0,{"seed":417+shape*18+mode*3+density, "practice_pattern":shape, "rhythm":mode, "density":density,
		"phrase":0},Profile.new().data)
	a.view_motion = false
	a.paint.enabled = false
	a.player = Vector2(22,594)
	a.target = a.player
	a.safe = 60
	# Fast forward the empty introduction, retaining the warning and charge.
	a.step(.35)
	var marker: Vector2 = a.emitter.marker
	check(marker.is_finite() and marker.x>=48 and marker.x<=352 and marker.y>=52 and marker.y<=568
		and marker.distance_to(a.player)>=145 and a.dots.is_empty(),"safe random warning")
	check(a.emitter._down==(1. if marker.y<310 else -1.),"heading faces into the field")
	sites[marker]=true
	# Only after the normal warning, control the origin and heading so speed
	# variants have the same geometry and the probe has room to travel.
	a.emitter.marker=SITE
	a.emitter._down=1.
	a.step(1.60)
	for i in 5:
		if a.emitter.issued==0: a.step(STEP)
	check(a.emitter.issued==1 and a.emitter.pattern==shape and a.emitter.density==density
		and a.emitter.rhythm==mode and a.dots.size()==1 and a.emitter.source.p==SITE,"practice selection")
	a.step(.64)
	return a


# Independent expectations for displacement, not just the stored velocity:
# time scaling, stops and releases happen when the arena advances a dot.
func rate(mode: int, t: float) -> float:
	match mode:
		Kind.SLOW: return .82
		Kind.FAST: return 1.28
		Kind.SURGE: return .68 if t<1.30 else 1.47
		Kind.BRAKE: return 1.38 if t<.87 else (.58 if t<1.22 else 1.24)
		Kind.HOLD: return 1.0 if t<1.02 else (0.0 if t<1.48 else 1.49)
	return 1.0


func first_volley(a: Arena, shape: int, mode: int, density: int) -> Array:
	for i in 42:
		if a.emitter.fired==0: a.step(STEP)
	var fresh := a.dots.filter(func(d): return d.has("volley"))
	check(a.emitter.fired==1 and fresh.size()==SIZE[shape][density],"first volley size %d"%fresh.size())
	var signature := PackedVector2Array()
	var good := true
	var fastest := 0.
	for d in fresh:
		var v: Vector2 = d.get("pulse",d.v)
		signature.append(v)
		var expected: Vector2 = SITE+d.v*STEP*rate(mode,d.age)
		good = good and d.volley==1 and d.get("rhythm",0)==mode and d.p.is_finite() and v.is_finite()
		fastest=maxf(fastest,v.length())
		good = good and v.length()>.01 and v.length()<242 and d.p.distance_to(expected)<.001
	check(good,"valid motion and common origin")
	if shape==Shape.GATE:
		check(absf(fastest-Vector2(110,98).length()*1.64)<.001,"full gate span")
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
		var toward_center: float = d.v.y-2.0*absf(d.v.x)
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
	var braked := false
	var recovered := false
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
		if mode==Kind.BRAKE:
			var distance: float = motion.length()/(dt*probe.v.length())
			if factor==.58 and absf(distance-.58)<.001: braked=true
			if braked and factor==1.24 and absf(distance-1.24)<.001: recovered=true
	if mode==Kind.HOLD:check(still and resumed,"hold and relaunch")
	if mode==Kind.BRAKE:check(braked and recovered,"braking is temporary, then accelerates")
	if mode==Kind.NATIVE and shape in [Shape.ROSE,Shape.CLOVER,Shape.PLUM,Shape.METEOR]:
		check(probe.v.length()>probe.pulse.length(),"native slowdown ends after source removal")
	check(healthy and a.dots.has(probe) and e.fired==row and e.issued==1,"survivor clock and travel")
	if shape==Shape.WORDS:
		var pixels := Emitter.Letters.pixels("WORLD")
		var step_x: float = 15.5*[1.09,1.,.9][density]
		var step_y: float = step_x*[1.08,1.,.96][density]
		var drift := Vector2.DOWN*150*(timer-1.16)
		var whole := timer>=1.16 and a.dots.size()==pixels.size()
		for i in mini(first.size(),pixels.size()):
			var q := SITE+Vector2.DOWN*144+pixels[i]*Vector2(step_x,step_y)+drift
			whole = whole and first[i].p.distance_to(q)<.005 and first[i].v==Vector2(0,150)
		check(whole,"all letters unfold, then drift after cancellation")
		spacing[Vector2i(mode,density)] = first[0].p.distance_to(first[1].p)
	a.free()


func schedule(shape: int, mode: int, density: int) -> PackedFloat64Array:
	var times := PackedFloat64Array()
	if shape in [Shape.SPIRAL,Shape.CROSS]:
		var hz: int = [22,30,36][density] if shape==Shape.SPIRAL else [10,12,15][density]
		for k in 3*hz: times.append(.88+float(k)/hz)
	else:
		var row: Array = SCORE[shape]
		var interval: float = [1.13,1.,.89][density]
		if mode==Kind.FAST: interval*=.86
		if mode==Kind.SLOW: interval*=1.05
		var time: float = row[0]*.01
		while time<8.19-.000001:
			var gap: int = 1+times.size()%(row.size()-1)
			times.append(time)
			time+=row[gap]*.01*interval
		if shape==Shape.WORDS and times.size()%2: times.resize(times.size()-1)
	return times


func visible_overlap(a: Arena) -> bool:
	# Require two distinct ages outside the source badge, on the playable
	# paper. A newly scheduled wave still hidden at the origin does not count.
	var age := -1.
	for d in a.dots:
		if not d.has("volley") or d.p.distance_squared_to(SITE)<=18*18: continue
		if not Rect2(0,0,400,620).has_point(d.p): continue
		if age>=0 and absf(age-d.age)>.001: return true
		age=d.age
	return false


func complete(shape: int, mode: int, density: int) -> void:
	var a := trial(shape,mode,density)
	var e = a.emitter
	var stream := shape in [Shape.SPIRAL,Shape.CROSS]
	var cap := 272 if shape>=Shape.CROSS else (140 if stream else 155)
	var times := schedule(shape,mode,density)
	var lifetime := 3.88 if stream else 8.25
	var beats := 0
	var emitted := 0
	var peak := 0
	var overlap := false
	var pair := false
	var hello := Emitter.Letters.pixels("HELLO").size()
	# Batch quiet stretches for CI. Always land on the simulation tick
	# immediately before each expected shot, then step exactly one frame.
	# The interruption trial above samples individual motion at 60 Hz.
	var age: float = a.elapsed-e._born
	for i in 520:
		var next: float = times[beats] if beats<times.size() else lifetime
		var ticks := ceili((next-age-.00001)/STEP)
		var dt := STEP*clampi(ticks-1,1,24)
		var before := a.dots.size()
		a.step(dt)
		age=a.elapsed-e._born
		peak=maxi(peak,a.dots.size())
		if e.source.is_empty():break
		if not overlap and e.fired>=2: overlap=visible_overlap(a)
		if e.fired==beats:
			if age>=next+.00001:
				check(false,"late beat %d at %.4f"%[beats,age])
				break
			continue
		if beats>=times.size() or e.fired!=beats+1:
			check(false,"unexpected extra or merged beat %d"%e.fired)
			break
		check(absf(age-next)<STEP+.00001 and age>=next-.00001,"beat %d clock"%beats)
		var count := 0
		var valid := true
		for d in a.dots:
			if not d.has("volley") or d.age>dt+.00001:continue
			count+=1
			valid=valid and d.p.is_finite() and d.v.is_finite() and d.v.length()<=300 and d.volley==1
		var expected: int = SIZE[shape][density]
		if shape==Shape.CROSS:
			expected=4 if beats%10==0 else 8
			if beats%8==0: expected=SPRAY[density][beats/8]
		if shape==Shape.WORDS:
			if beats%2==0: pair=before+expected+hello<=cap
			else: expected=hello
			if not pair: expected=0
		if before+expected>cap:expected=0
		if expected==0:skipped+=1
		check(valid and count==expected,"beat %d: %d/%d points, %d prior"%[beats,count,expected,before])
		emitted+=count
		beats+=1
	check(beats==times.size() and emitted>0,"whole beats %d/%d, %d points"%[beats,times.size(),emitted])
	check(e.source.is_empty() and e.issued==1 and peak<=cap and absf(age-lifetime)<=STEP+.00001,
		"cap and expiry at %.4f"%age)
	check(overlap,"multiple waves visible at once")
	if overlap:overlaps+=1
	launches+=beats
	a.free()


func run() -> void:
	var start := Time.get_ticks_msec()
	check(Shape.size()==30 and Kind.size()==6 and Rhythm.SPACING.size()==3,"selection dimensions")
	for shape in 30:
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
	check(sites.size()==540,"seeded placements vary and repeat exactly")
	check(skipped>0,"the matrix exercised whole-beat skipping")
	for bad in [-1,6,999]:
		check(Rhythm.rate(bad,1.2)==1.0 and not Rhythm.warning(bad,1.2),"neutral invalid speed")
	print("Pattern variants: %d combinations, %d with overlapping shots, %d beats, %d skipped by cap, %d checks, %d errors, %.2f s."%
		[cases,overlaps,launches,skipped,checks,errors,(Time.get_ticks_msec()-start)/1000.0])
	quit(int(errors>0 or cases!=540))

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
	[14,18,20], [51,51,51], [30,42,54], [28,36,44], [24,32,40],
	[16,24,32], [16,20,26], [18,26,34], [44,60,76], [39,51,63],
	[32,44,56], [35,55,75], [42,54,66], [24,30,36],
	[5,7,9], [10,14,18], [20,28,36], [36,44,52], [19,25,31],
	[30,36,42], [13,19,25], [34,42,50], [24,30,36], [15,21,27]]
# Independent score in hundredths of a second. The first number is the windup.
# Subsequent numbers are gaps in one cycle, counted one at a time below.
const SCORE := [
	[120,84], [120,96], [120,79], [120,52,103], [], [], [105,108], [83,90,156],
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
	a.player = Vector2(200,592) if shape>=40 else Vector2(22,594)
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
	if shape==Shape.GAP:
		for k in 4+density: times.append(1.05+k*[1.18,1.08,.98][density])
	elif shape in [Shape.SPIRAL,Shape.CROSS]:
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


# Independent upper bounds and centisecond intervals from the paper patterns.
const COUNTS := [32,30,42,34,38,36,32,36,40,32,18,24,24,24,20,22,24,24,24,24]
const GAPS := [146,155,168,175,182,188,148,176,155,166,252,273,292,275,305,265,246,302,255,315]


func paths(shape:int, mode:int, density:int) -> void:
	var queue := shape>=40
	var batches := 3 if queue else 4
	var interval:float = GAPS[shape-30]*.01*[1.12,1.,.96][density]
	var n:int = COUNTS[shape-30]+4*(density-1)
	var a := trial(shape,mode,density)
	var e = a.emitter
	var start:float = e._born
	var origins := {}
	var appeared := {}
	var missing := {}
	var seen := {}
	var ages := [0.,0.,0.,0.]
	var times := [0.,0.,0.,0.]
	var previous := {}
	var warnings := [0,0,0]
	var signature := []
	var outside := true
	var repeated := false
	var moving := true
	var limited := true
	var overlap := false
	var peak := 0
	var beats := 0
	var visible := {}
	var paused := false
	var resumed := false
	var last := 0.
	var verified := true
	var arrow_start := 0
	if queue:
		for k in batches:
			for i in n:
				var p:=Emitter.Paths.position(shape,n,k,i,0.)
				outside=outside and not Rect2(-6.78,-6.78,413.56,633.56).has_point(p)
		# Include the part of the wind-up the fixture already advanced.
		arrow_start=roundi((a.elapsed-start)*60)
		warnings[0]=arrow_start
	for frame in 970:
		var k:int = e.fired
		var age:float = a.elapsed-start
		if queue and not e.source.is_empty() and k<3 and e._next_shot()-age<=1.05 and not e._arrows.is_empty():
			warnings[k]+=1
		a.step(STEP)
		age=a.elapsed-start
		for wave in beats:
			ages[wave]+=STEP
			times[wave]+=STEP*rate(mode,ages[wave])
		if k<e.fired:
			check(e.fired==k+1 and k<batches and absf(age-1.05-k*interval)<=STEP+.00001,"wave clock %d"%k)
			if queue:
				check(warnings[k]>=57,"at least .95 seconds independent edge warning")
				check(e._queues.back().waiting.size()>=n*.75 and e._queues.back().waiting.size()<=n,
					"whole unseen plan before activation")
			else:
				ages[k]+=STEP
				times[k]+=STEP*rate(mode,ages[k])
			beats+=1
		if not e.source.is_empty(): last=age
		var present := {}
		var active := {}
		for d in a.dots:
			if not d.has("volley"): continue
			var wave:int = d.wave_id
			var key := Vector2i(wave,d.index)
			var pos:Vector2 = d.p
			repeated = repeated or present.has(key) or missing.has(key)
			present[key]=pos
			peak=maxi(peak,a.dots.size())
			if Rect2(0,0,400,620).has_point(pos):
				active[wave]=true
				visible[wave]=true
			verified=verified and pos.is_finite() and d.v.is_finite() and d.volley==1 and d.index<n
			verified=verified and d.r==5.8 and absf(d.core-2.7144)<.00001 and d.get("rhythm",0)==mode
			if not appeared.has(key):
				appeared[key]=true
				seen[wave]=seen.get(wave,0)+1
				if queue:
					outside=outside and not Rect2(.01,.01,399.98,619.98).has_point(d.previous_pos)
					verified=verified and d.active and d.owner==1 and d.formation_id==shape
					if shape==45:
						verified=verified and absf((pos.x-200.)/166.-.31*cos(wave*PI))>=.14999
				else:
					var axis := Vector2.from_angle(e.previous_gap+wave*.16)
					verified=verified and absf(axis.angle_to(d.v))>=.34999 and d.v.length()>=.135*148-.001
					for old in origins.get(wave,[]): verified=verified and d.v.distance_to(old)>=7.999
					if not origins.has(wave):origins[wave]=[]
					origins[wave].append(d.v)
				if wave==0: signature.append([frame,d.index,pos])
			if queue:
				var expected:=Emitter.Paths.position(shape,n,wave,d.index,times[wave])
				moving=moving and absf(d.age_eff-times[wave])<.00001 and pos.distance_to(expected)<.002
				moving=moving and d.previous_pos==previous.get(key,d.previous_pos) and d.sweep.size()>0
				moving=moving and pos.distance_to(d.previous_pos)<8.1
			else:
				moving=moving and pos.distance_to(SITE+d.v*times[wave])<.012
			if previous.has(key):
				if rate(mode,ages[wave])==0: paused=paused or previous[key]==pos
				elif paused and pos.distance_to(previous[key])>.1: resumed=true
		for key in previous:
			if not present.has(key): missing[key]=true
		previous=present
		overlap=overlap or active.size()==2
		limited=limited and active.size()<=2 and a.dots.size()+e._reserved()<=272
		if e.source.is_empty() and a.dots.is_empty() and e._queues.is_empty():break
	for wave in batches:
		var amount:int=seen.get(wave,0)
		check(amount>=n*.50 and amount<=n and (not queue or shape==45 or amount==n),
			"admitted count %d/%d in wave %d"%[amount,n,wave])
	check(not repeated and outside and verified,"valid indexed entries, no duplicates or resurrection")
	check(moving and (mode!=Kind.HOLD or (paused and resumed)),"integrated trajectories, no double travel or jumps")
	check(visible.size()==batches and e.fired==batches and e.skipped==0,"visible intact waves %d/%d"%[visible.size(),beats])
	check(absf(last-1.05-(batches-1)*interval-.12)<=STEP+.0001,"actual last shot controls beacon expiry")
	# The short horizontal rows have 490 units between the first entry and
	# the last exit. Wide spacing at 1.28x leaves an intentional empty beat.
	var expect_overlap:bool = shape!=46 or mode!=Kind.FAST or interval<490./(147*1.28)
	check(limited and peak>1 and overlap==expect_overlap,"two-wave limit and expected overlap")
	check(e.issued==1 and a.dots.is_empty() and e._queues.is_empty(),"all tails clear before next warning")
	if overlap: overlaps+=1
	launches+=beats
	a.free()

	# Replay with motion settings changed. Remove one bead, then only its
	# beacon. Remaining beads must keep the same clock and never repopulate.
	a=trial(shape,mode,density)
	a.view_motion=true
	e=a.emitter
	var replay := []
	for frame in 205:
		a.step(STEP)
		for d in a.dots:
			if d.has("volley") and d.age<=STEP+.00001: replay.append([frame,d.index,d.p])
		if replay.size()>=mini(3,signature.size()) and a.dots.size()>3:break
	check(not replay.is_empty() and replay==signature.slice(0,replay.size()),"repeatable entries and cosmetic independence")
	if a.dots.size()>3:
		var first:Dictionary=a.dots[1]
		var probe:Dictionary=a.dots[2]
		var before:Vector2=probe.p
		a.destroy(1)
		a.destroy(a.dots.find(e.source))
		e.rhythm=(mode+3)%6
		e.density=(density+1)%3
		for frame in 42:a.step(STEP)
		check(a.dots.has(probe) and probe.p!=before and not a.dots.any(func(d):return d.index==first.index),
			"survival after owner cancellation, no resurrection")
		check(e.source.is_empty() and e._reserved()==0 and e.fired==1,"future arrows and admissions cancelled")
	else:check(false,"interruption fixture had no survivors")
	a.free()


func run() -> void:
	var start := Time.get_ticks_msec()
	check(Shape.size()==50 and Kind.size()==6 and Rhythm.SPACING.size()==3,"selection dimensions")
	for shape in 50:
		for mode in 6:
			for density in 3:
				current="%02d/%d/%d"%[shape,mode,density]
				if shape<30:
					interruption(shape,mode,density)
					complete(shape,mode,density)
				else:
					paths(shape,mode,density)
				cases+=1
	for mode in 6:
		var wide: float = spacing.get(Vector2i(mode,0),0)
		var normal: float = spacing.get(Vector2i(mode,1),0)
		var close: float = spacing.get(Vector2i(mode,2),0)
		check(wide>normal and normal>close and close>0,"word pitch %d"%mode)
	check(sites.size()==900,"seeded placements vary and repeat exactly")
	check(skipped>0,"the matrix exercised whole-beat skipping")
	for bad in [-1,6,999]:
		check(Rhythm.rate(bad,1.2)==1.0 and not Rhythm.warning(bad,1.2),"neutral invalid speed")
	print("Pattern variants: %d combinations, %d with overlapping shots, %d beats, %d skipped by cap, %d checks, %d errors, %.2f s."%
		[cases,overlaps,launches,skipped,checks,errors,(Time.get_ticks_msec()-start)/1000.0])
	quit(int(errors>0 or cases!=900))

extends SceneTree
## Uninterrupted practice takes at the default speed and spacing.
## The only skipped time is the empty field and triangle before the first dot.
## For a matched comparison the warning site is fixed before spawning. With
## -- --random-sites, leave the real game's placement and direction untouched.
## -- --third-page plays all ten new patterns at their game-selected sites.
## godot --headless --fixed-fps 30 -s scripts/overlap_replay.gd
## godot --always-on-top --fixed-fps 30 --write-movie /tmp/overlap.avi -s scripts/overlap_replay.gd
## For a separate baseline folder append -- --reference. Movie Maker can append
## blank frames on exit. Mux only the gameplay frames with -frames:v 1530 -an
## for the comparison or -frames:v 2550 -an for the third page.
const E := preload("res://game/emitter.gd")
const STEP := 1.0/60.0
const FRAMES := 255
const DIR := "res://builds/Overlap"
const CONTROL := Vector2(200,132)
const TAKES := [
	[E.Shape.GAP,"gap",100,145],
	[E.Shape.STAR,"star",147,168],
	[E.Shape.ROSE,"rose",127,156],
	[E.Shape.SURF,"surf",123,164],
	[E.Shape.WORDS,"julius",115,138],
	[E.Shape.BLOOM,"bloom",138,162],
]
# Numeric IDs keep the six-take comparison usable on the 20-pattern revision.
const THIRD := [
	[20,"relay",89,148],
	[21,"fan",84,145],
	[22,"moon",98,134],
	[23,"eight",96,153],
	[24,"crown",91,145],
	[25,"snow",95,152],
	[26,"bolt",99,145],
	[27,"links",95,153],
	[28,"fish",91,152],
	[29,"arrows",88,142],
]
var takes := TAKES
var game
var rendered := false
var random_sites := false
var sites := {}
var folder := DIR
var take := 0
var frame := 0
var saved := 0
var tick := 0
var born := 0.0
var peak := 0
var max_waves := 0
var finger := Vector2.ZERO
var velocity := Vector2.ZERO
var wish := Vector2.ZERO
var failed := false


func _initialize():
	seed(2016)
	rendered = DisplayServer.get_name() != "headless"
	if "--reference" in OS.get_cmdline_user_args(): folder += "/before"
	random_sites = "--random-sites" in OS.get_cmdline_user_args()
	if "--third-page" in OS.get_cmdline_user_args():
		takes = THIRD
		random_sites = true
		folder += "/third"
	elif random_sites: folder += "/random"
	game = preload("res://main.tscn").instantiate()
	game.profile.volatile_mode = true
	root.add_child.call_deferred(game)
	if rendered and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		_fail("Could not create capture folder")


func _fail(reason: String):
	if failed: return
	failed = true
	push_error("Overlap take %d frame %d: %s" % [take,frame,reason])
	quit(1)


func _start(cut: Array):
	var id: int = cut[0]
	var options := {"seed":641+id,"practice_pattern":id,"rhythm":0,"density":1}
	if id == E.Shape.WORDS: options.phrase = 1
	game.play(0,options)
	game.change("play")
	var a = game.arena
	var e = a.emitter
	for i in 130:
		a.step(STEP)
		if not e.source.is_empty(): break
		if not random_sites and e.marker.is_finite():
			e.marker = CONTROL
			e._down = 1.0
	if e.source.is_empty() or a.safe>0 or a.done:
		_fail("expected a live source after normal spawn protection")
		return
	if not random_sites and (e.source.p != CONTROL or e._down != 1.0):
		_fail("control site or heading changed")
		return
	sites[e.source.p] = true
	print("%s site %s heading %d" % [cut[1],e.source.p,e._down])
	born = a.elapsed
	peak = 0
	max_waves = 0
	tick = 0
	finger = Vector2(200,310)
	velocity = Vector2.ZERO
	wish = Vector2.ZERO
	a.begin_drag(finger)
	a.announce("%s    ·    %s    ·    %s" % [E.TITLES[id],E.Rhythm.LABELS[0],E.Rhythm.SPACING[1]],9.0)


# Steer toward a gentle sweep. Score short candidate strokes against nearby
# visible dots only. Nothing here writes the source, the pilot or the dots.
func _steer(a) -> Vector2:
	var t := tick*STEP
	var goal := Vector2(200 + 126*sin(.96*t+.37*take),483+54*cos(t*1.64))
	if a.emitter.practice == E.Shape.WORDS:
		goal = Vector2(21,484 + 68*sin(1.6*t))
	var start: Vector2 = a.player
	var wanted := (goal-start).limit_length(60)*3.1
	var best := INF
	var result := Vector2.ZERO
	var near := []
	for d in a.dots:
		if d.p.distance_squared_to(start)<91*91: near.append(d)
	for k in 26:
		var v := wanted if k==0 else Vector2.ZERO
		if k>=2: v = Vector2.from_angle(k*TAU/12)*(88 if k<14 else 185)
		var move := velocity*.058+v*.16
		var end := start+move
		if not Rect2(13,280,374,317).has_point(end): continue
		var cost := v.distance_to(wanted)+.48*v.distance_to(velocity)
		for d in near:
			var rel: Vector2 = start-d.p
			var delta: Vector2 = move-d.v*.218*a.pressure
			var when := clampf(-rel.dot(delta)/maxf(.001,delta.length_squared()),0,1)
			var sep: float = (rel+delta*when).length()-d.core-a.hit_radius
			cost += maxf(0,16-sep)*15 + maxf(0,6-sep)*220
			if cost>=best: break
		if cost<best:
			best = cost
			result = v
	return result


func _fly():
	var a = game.arena
	if tick%4==0: wish = _steer(a)
	velocity = velocity.move_toward(wish,STEP*2700)
	var delta: Vector2 = velocity*STEP/a.sensitivity
	finger += delta
	a.drag_to(finger,delta)
	a.step(STEP)
	tick += 1
	if a.done or a.hits or a.safe>0: _fail("pilot hit or protected")
	if a.elapsed-born < E.LIFE-.001 and a.emitter.source.is_empty(): _fail("source removed early")
	peak = maxi(peak,a.dots.size())


func _waves(a) -> int:
	# A cohort has one age, shared across independently moving projectiles.
	var ages := {}
	for dot in a.dots:
		if dot.has("volley") and Rect2(0,0,400,620).has_point(dot.p):
			ages[roundi(dot.age*60)] = true
	return ages.size()


func _capture(stem: String):
	if not rendered: return
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(folder+"/"+stem+".png") != OK:
		_fail("save "+stem)
	else:
		saved += 1


func _process(_dt):
	if not is_instance_valid(game): return true
	if failed or not game.is_node_ready(): return false
	if take==takes.size():
		if rendered and saved!=2*takes.size(): _fail("missing stills")
		if random_sites and sites.size()!=takes.size(): _fail("repeated source sites")
		print("Source positions: %d (%s)" % [sites.size(),"game-selected" if random_sites else "fixed control"])
		print("Overlap: %d full takes, %d frames, %d PNGs, no extra protection." % [take,FRAMES*take,saved])
		game.queue_free()
		return false
	var cut: Array = takes[take]
	if take==0 and frame==0:
		game.preview = true
		game.data.vibrate = false
		game.audio.configure(false,false)
	if frame==0: _start(cut)
	else:
		for j in 2: _fly()
	if failed: return false
	var a = game.arena
	var layers := _waves(a)
	max_waves = maxi(max_waves,layers)
	if frame==cut[2] or frame==cut[3]:
		if layers<2:
			_fail("capture needs two visible waves")
			return false
		print("%s @ %.2f: %d visible waves." % [cut[1],a.elapsed-born,layers])
		_capture("%s-%02d" % [cut[1],1 if frame==cut[2] else 2])
	frame += 1
	if frame==FRAMES:
		if a.elapsed-born<=E.LIFE or not a.emitter.source.is_empty() or a.emitter.issued!=1:
			_fail("source lifetime mismatch")
		a.end_drag()
		print("%s: %.2fs, %d scheduled, peak %d objects, %d layers, hits %d" % [
			cut[1],a.elapsed-born,a.emitter.fired,peak,max_waves,a.hits])
		frame = 0
		take += 1
	return false

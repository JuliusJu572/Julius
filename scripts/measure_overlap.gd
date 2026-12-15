extends SceneTree
## godot --headless --script scripts/measure_overlap.gd
## The last output line is JSON. Raw volleys are [tick, dot count], relative to
## source appearance. A beat cancelled by the population cap has no entry.
const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
const Emitter := preload("res://game/emitter.gd")
const HZ := 60
const DT := 1.0/HZ
const SEED := 417
const FIELD := Rect2(0,0,400,620)
const SITE := Vector2(200,132)


func _initialize() -> void:
	run.call_deferred()


func measure(shape: int) -> Dictionary:
	var a := Arena.new()
	root.add_child(a)
	a.setup(0,0,{"seed":SEED,"practice_pattern":shape,"rhythm":0,"density":1,"phrase":0},Profile.new().data)
	# Keep the practice starting position. Protect the observer so all sources
	# run to expiry. Impacts still consume dots. Disable paint and impact pause.
	a.safe = 60.0
	a.paint.enabled = false
	a.view_motion = false
	var queue := shape>=Emitter.Paths.QUEUE
	var source_frames := 0
	var start := -1
	var placed := false
	var owner := -1
	var frames := []
	var volleys := []
	var peak := 0
	var previous: Array[Dictionary] = []
	var positions := PackedVector2Array()
	for tick in 30*HZ:
		a.step(DT)
		var source: Dictionary = a.emitter.source
		if start<0:
			if source.is_empty():
				# Only fix the announced location and facing, before Arena spawns
				# the source. Otherwise site randomization changes visible travel.
				if not placed and a.emitter.marker.is_finite():
					a.emitter.marker = SITE
					a.emitter._down = 1.0
					placed = true
				continue
			if not placed or source.p!=SITE or a.emitter._down!=1.0:
				push_error("Unmatched source location for shape %d"%shape)
				a.free()
				return {}
			start = tick
			owner = source.source
		elif source.is_empty() or source.source!=owner:
			# Edge waves have one launch, then staggered admissions. Include
			# the final queue's tail without counting each bead as a new wave.
			if not queue or a.emitter._queues.is_empty(): break
		if not source.is_empty(): source_frames+=1
		if queue and not a.emitter._queues.is_empty():
			var latest=a.emitter._queues.back()
			if latest.age==0: volleys.append([tick-start,latest.waiting.size()])
		# Measure motion from the same live dictionaries before and after the
		# physics step. Both endpoints must be on paper. Stops count as zero.
		var distance := 0.0
		var samples := 0
		for i in previous.size():
			var d := previous[i]
			if d.ttl>0 and FIELD.has_point(d.p):
				distance += positions[i].distance_to(d.p)
				samples += 1
		previous.clear()
		positions.clear()
		var visible := {}
		var born := 0
		for d in a.dots:
			if d.get("volley",-1)!=owner: continue
			var age := roundi(d.age*HZ)
			if age==1: born+=1
			if not FIELD.has_point(d.p):continue
			visible[d.wave_id if queue else tick-age+1] = true
			previous.append(d)
			positions.append(d.p)
		if born>0 and not queue: volleys.append([tick-start,born])
		peak = maxi(peak,visible.size())
		frames.append([born,distance,samples,visible.size()])
	var expired: bool = a.emitter.source.is_empty() or a.emitter.source.source!=owner
	a.free()
	if not expired or volleys.size()<2:
		push_error("Incomplete source %d: %d observed volleys"%[shape,volleys.size()])
		return {}
	var half := frames.size()/2
	var count := [0,0]
	var travel := [0.,0.]
	var samples := [0,0]
	var silent := 0
	var empty := 0
	var max_silent := 0
	var max_empty := 0
	for tick in frames.size():
		var h := int(tick>=half)
		var row: Array = frames[tick]
		count[h] += row[0]
		travel[h] += row[1]
		samples[h] += row[2]
		if h==1:
			silent = silent+1 if row[0]==0 else 0
			empty = empty+1 if row[3]==0 else 0
			max_silent = maxi(max_silent,silent)
			max_empty = maxi(max_empty,empty)
	var last: int = volleys.back()[0]
	return {"shape":shape,"name":Emitter.TITLES[shape],"seconds":source_frames*DT,"observation_s":frames.size()*DT,
		"batches":volleys.size(),"dots":count[0]+count[1],"first_s":volleys[0][0]*DT,
		"first_gap_s":(volleys[1][0]-volleys[0][0])*DT,"peak_batches":peak,
		"early_dps":count[0]*float(HZ)/half,"late_dps":count[1]*float(HZ)/(frames.size()-half),
		"early_speed":travel[0]*HZ/maxi(1,samples[0]),"late_speed":travel[1]*HZ/maxi(1,samples[1]),
		"last_s":last*DT,"tail_s":(source_frames-last)*DT,
		"late_max_no_birth_s":max_silent*DT,"late_max_empty_s":max_empty*DT,"volleys":volleys}


func run() -> void:
	var rows := []
	print("60 Hz | native, standard | half rates are dots/s and visible dot travel in arena units/s")
	print("id   life beats dots  gap12 peak  earlyD  lateD earlyV  lateV  last  tail  quiet empty  name")
	for shape in Emitter.TITLES.size():
		var r := measure(shape)
		if r.is_empty(): continue
		rows.append(r)
		print("%02d  %5.2f %5d %4d %6.2f %4d %7.1f %6.1f %6.1f %6.1f %5.2f %5.2f %5.2f %5.2f  %s" %
			[shape,r.seconds,r.batches,r.dots,r.first_gap_s,r.peak_batches,r.early_dps,r.late_dps,
			r.early_speed,r.late_speed,r.last_s,r.tail_s,r.late_max_no_birth_s,r.late_max_empty_s,r.name])
	print(JSON.stringify({"hz":HZ,"seed":SEED,"rhythm":0,"density":1,"phrase":0,
		"site":[SITE.x,SITE.y],"down":1,"rows":rows}))
	quit(int(rows.size()!=Emitter.TITLES.size()))

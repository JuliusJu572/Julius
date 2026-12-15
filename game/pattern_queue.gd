extends RefCounted
## One committed queue. Waiting indices are removed exactly once at admission.
## No reference to a materialized dot is retained, even after an area clear.
const Paths := preload("res://game/pattern_paths.gd")
const Rhythm := preload("res://game/pattern_tempo.gd")
const Web := preload("res://game/web.gd")
const STEP := 1./60
const COLORS := [1,3,7,0,4,8,2,5,6,9]

var id:int
var n:int
var k:int
var owner:int
var mode:int
var ttl:float
var age := 0.
var age_eff := 0.
var previous_eff := 0.
var waiting := PackedInt32Array()
var entry := PackedFloat64Array()
var web_delay := 0.


func _init(shape:int, density:int, wave:int, origin:int, rhythm:int) -> void:
	id=shape
	n=Paths.count(id,density)
	k=wave
	owner=origin
	mode=rhythm
	ttl=Paths.lifetime(id,density,k)
	waiting=Paths.indices(id,n,k)
	entry.resize(n)
	for i in waiting:
		# Every route crosses one edge exactly once. Solve the first touch
		# including the visible radius so a new bead slides in from outside.
		var lo := 0.
		var hi := 4.
		for sample in 16:
			var t := (lo+hi)*.5
			var p := Paths.position(id,n,k,i,t)
			if p.x < -6.8 or p.x > 406.8 or p.y < -6.8: lo=t
			else: hi=t
		entry[i]=hi


func warnings() -> PackedVector2Array:
	var marks := PackedVector2Array()
	for i in waiting:
		var p := Paths.position(id,n,k,i,entry[i])
		p=p.clamp(Vector2(10,10),Vector2(390,610))
		var distinct := true
		for other in marks:
			if other.distance_squared_to(p)<24*24:
				distinct=false
				break
		if distinct: marks.append(p)
	return marks


# Clock belongs to the entire wave, including members still outside.
# Never recalculate t by multiplying its full age by a changed multiplier.
func advance(a, dt:float) -> void:
	previous_eff=age_eff
	var remaining := dt
	while remaining>.0000001:
		var sub := minf(STEP,remaining)
		age+=sub
		var speed := Rhythm.rate(mode,age)
		if a.buffs.has(13) and age>=web_delay: speed*=Web.RATE
		age_eff+=sub*speed
		remaining-=sub
	if age>=ttl: return
	for j in range(waiting.size()-1,-1,-1):
		var i := waiting[j]
		if age_eff<entry[i]: continue
		waiting.remove_at(j)
		var p := Paths.position(id,n,k,i,entry[i])
		var before:int = a.dots.size()
		a.add_dot(p,Vector2.ZERO,0,Paths.RADIUS,ttl-age+dt,0.,true)
		if before==a.dots.size(): continue
		var d:Dictionary = a.dots.back()
		d.formation_id=id
		d.volley=owner
		d.wave_id=k
		d.index=i
		d.age_eff=entry[i]
		d.previous_pos=p
		d.active=true
		d.owner=owner
		d.queue=self
		d.col=a.COLORS[COLORS[i%COLORS.size()]]
		d.phase=age-dt
		d.rhythm=mode
		d.web_delay=maxf(0.,web_delay-age+dt)


func move(d:Dictionary, dt:float) -> void:
	var t0:float = d.age_eff
	var elapsed := age_eff-t0
	var segments := maxi(1,ceili(elapsed*90.))
	var trail := PackedVector2Array()
	d.previous_pos=d.p
	# On first entry the pilot may already have crossed part of its path.
	d.sweep_start=clampf((t0-previous_eff)/maxf(.0000001,age_eff-previous_eff),0.,1.)
	for sample in segments:
		trail.append(Paths.position(id,n,k,d.index,t0+elapsed*(sample+1)/segments))
	d.p=trail[-1]
	d.sweep=trail
	d.v=(d.p-d.previous_pos)/dt if dt>0 else Vector2.ZERO
	d.speed=d.v.length()
	d.age_eff=age_eff
	if age>=ttl or d.p.x>407 or d.p.x< -7 or d.p.y>627:
		d.active=false
		d.ttl=0.

extends RefCounted
## Ordered drag samples. A new stroke reaches the aircraft in three physics
## updates. The distance budget follows the actual path, preserving corners.
const ROTATE_SECONDS := .10
const SAMPLE_SECONDS := 3.0 / 60.0
var path: Array[Vector2] = []
var next := 0.0
var last := 0.0
var phase := 0.0
var rotate_left := 0.0
var turn_to := -PI / 2


func reset():
	path.clear()
	next = 0
	last = 0


func advance(a):
	var epoch:int=a.motion_epoch
	if not a.relative:
		reset()
		for dest in a.strokes.duplicate():
			a._stroke_to(dest)
			if a.done or epoch!=a.motion_epoch:return
		a.strokes.clear()
		if not a.done and not a.warped and a.target != a.player: a._stroke_to(a.target)
		return
	if path.is_empty() and a.strokes.is_empty():
		if a.target != a.player: a._stroke_to(a.target)
		return
	var origin: Vector2 = a.player if path.is_empty() else path.back()
	var third := 0.0
	for dest: Vector2 in a.strokes:
		third += origin.distance_to(dest) / 3.0
		origin = dest
		path.append(dest)
	a.strokes.clear()
	var budget := third + next
	next = last + third
	last = third
	while not path.is_empty():
		var distance: float = a.player.distance_to(path[0])
		var whole := distance <= budget + .001 or next == 0
		var dest: Vector2 = path.pop_front() if whole else a.player.move_toward(path[0], budget)
		a._stroke_to(dest)
		if a.done or epoch!=a.motion_epoch or a.target == a.player and not path.is_empty() and path.back() != a.target:
			reset()
			break
		if not whole: break
		budget = maxf(0,budget-distance)
	if path.is_empty(): reset()


func heading(a, dt: float):
	if not a.view_motion or a.buffs.has(26) or a.paper.charge > 0.0:
		phase = 0.0
		rotate_left = 0.0
		a.display_angle = a.angle
		return
	while dt > .000001:
		if phase <= .000001:
			phase = SAMPLE_SECONDS
			if not is_equal_approx(turn_to, a.angle):
				turn_to = a.angle
				rotate_left = ROTATE_SECONDS
		var part := minf(dt, phase)
		if rotate_left > 0:
			a.display_angle = lerp_angle(a.display_angle, turn_to, minf(1, part / rotate_left))
			rotate_left = maxf(0, rotate_left - part)
		phase -= part
		dt -= part

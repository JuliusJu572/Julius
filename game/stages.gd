extends RefCounted
## The first pattern teaches the chapter. Each block of four rooms pairs it
## with one accent. The five-room checkpoint and the boss index are unchanged.
const ROOMS := 255
const LEG := 5
const NAMES := ["初航","疾驰","环流","双生","引力","骤雨","镜面","交错","凝霜","航道","狂欢","日蚀","乱流","回忆","错位","梦魇","归航"]
const PATTERNS := ["追逐","急流","旋涡","双线","聚散","落雨","折返","横渡","停顿","缺口","花火","环蚀","乱流","旧影","错位","交织","归航"]
const ACCENTS := [
	[5, 3, 7],    # learn to break a chase with a turn
	[0, 5, 9],    # choose a lane before the rush
	[0, 1, 4],    # move with the rotation
	[7, 2, 6],    # compare parallel lines with reflections
	[2, 3, 10],   # change radius
	[9, 1, 7],    # falling, then crossing
	[3, 7, 4],    # return from a wall
	[1, 5, 6],    # alternating traffic
	[0, 5, 1],    # waits and bursts
	[3, 7, 8],    # find a wide gap
	[2, 4, 6],    # escape a bloom
	[4, 9, 10],   # follow the missing arc
	[6, 8, 2],    # find the steady lane
	[0, 7, 11],   # leave the old position
	[5, 8, 9],    # compensate for the offset
	[6, 12, 13],  # two successive crossings
	[0, 10, 15],  # reprise the opening, bloom, then weave
]
# A is the chapter and B is its accent. Short rooms can end mid-cycle.
# Longer rooms wrap around to the opening beat.
const ROUTES := ["AAABAAABAAAB", "AABAABAAABAA", "ABAABAABAABA", "ABBABABAABAB"]
const CENTER := Vector2(200, 310)
const GROUP := 32
const LIGHT := 1
const FULL := 2
const PEAK := 3
const BREATH := 4


const Routes=preload("res://game/routes.gd")
const Rules=preload("res://game/rules.gd")

static func info(level:int)->Dictionary:
	var s=legacy_info(level)
	if level<=0 or not Rules.ROOMS:return s
	var plan=Routes.ROOMS[level]
	s.plan=plan
	if s.boss:return s
	s.time=float(plan.duration)
	s.count=plan.events.size()
	var names:=[]
	for entry in plan.events:
		var title=PATTERNS[entry[1]]
		if title not in names:names.append(title)
	s.wave=" · ".join(names)
	return s

static func legacy_info(level: int) -> Dictionary:
	var k := clampi(level - 1, 0, ROOMS - 1)
	var chapter := k / 15
	var leg := k % 15 / LEG
	var room := k % LEG
	var accent: int = ACCENTS[chapter][leg]
	var count := 6 + chapter / 4 + int(leg == 2) + int(room >= 2)
	var duration := mini(60,20 + level/2)
	var period := maxf(2,7-.5*(level/20))
	return {
		"chapter": chapter, "leg": leg, "room": room, "name": NAMES[chapter],
		"boss": level > 0 and room == 4, "pattern": chapter, "accent": accent,
		"wave": PATTERNS[chapter] + " · " + PATTERNS[accent],
		"count": count, "period": period if level > 0 else 10.6,
		"difficulty": minf(1.0, chapter * .045 + leg * .056 + room * .047),
		"seed": (level + 1) * 73129, "time": float(duration) if level else 60.0
	}


static func pattern_for(stage: Dictionary, wave_no: int) -> int:
	if stage.has("plan") and not stage.boss:
		var i=posmod(wave_no-1,stage.count)
		var weight=FULL
		if i==0 or i==stage.count-1:weight=LIGHT
		elif i==stage.count-2 and stage.room>=2 and stage.plan.level>3:weight=PEAK
		return stage.plan.events[i][1]+GROUP*(weight+5*(stage.leg*4+stage.room))
	# Keep calls allocation free. 0..16 remain valid standalone endless ids.
	var n := 1 + (maxi(1,wave_no)-1) % int(stage.count)
	var route: String = ROUTES[mini(stage.room, 3)]
	var motif: int = stage.pattern if route[n - 1] == "A" else stage.accent
	var weight := FULL
	var middle := ceili(stage.count * .5)
	if n == 1 or n == stage.count:
		weight = LIGHT
	elif n == middle:
		weight = BREATH
	elif n == stage.count - 1 or (middle > 3 and n == middle - 1):
		weight = PEAK
	# A room's phase changes the order of entrances, lane offsets and spin.
	var phase: int = stage.leg * 4 + stage.room
	return motif + GROUP * (weight + 5 * phase)


static func _place(out: Array, p: Vector2, v: Vector2, kind := 0) -> void:
	out.append([p, v, kind])


static func _aim(p: Vector2, target: Vector2) -> Vector2:
	# A player camping on a telegraph must not produce stationary dots.
	return p.direction_to(CENTER if p.distance_squared_to(target) < 1.0 else target)


static func wave(which: int, n: int, target: Vector2, difficulty: float) -> Array:
	var out := []
	var motif := which % GROUP
	var weight := (which / GROUP) % 5 if which >= GROUP else FULL
	var turn := n + (which / GROUP) / 5
	var sign_x := 1.0 if turn % 2 == 0 else -1.0
	var x := 8.0 if sign_x > 0 else 392.0
	var wall := 10.0 if turn % 3 != 0 else 610.0
	var sign_y := 1.0 if wall < CENTER.y else -1.0
	var pace := clampf(difficulty, 0, 1.3)
	var speed := (76.0 + pace * 53.0) * float([1.0, .87, 1.0, 1.1, .79][weight])
	var count := int([6, 4, 6, 8, 3][weight])
	if pace >= .62 and weight in [FULL, PEAK]:
		count += 2
	var start := float(turn) * .83
	var base_y := 138.0 + float((turn * 89) % 339)
	var gap := 1 + turn * 5 % (count - 1)
	match motif:
		0: # A loose flock from a single side. Only the leader turns.
			var followers := maxi(2, count - 3)
			for i in followers:
				var p := Vector2(x, base_y + (i - (followers - 1) * .5) * 30.0)
				_place(out, p, _aim(p, target) * speed, 1 if i == 0 else 0)
		1: # Fast columns with an unoccupied pair of lanes.
			for i in count + 2:
				if i == gap or i == gap + 1: continue
				var px := (i + .5) * 400.0 / (count + 2)
				_place(out, Vector2(px, wall), Vector2(0, sign_y * speed * 1.33), 3)
		2: # Off-axis chords carve a rotating path around an empty center.
			for i in count:
				var radial := Vector2.from_angle(start + TAU * i / (count + 2))
				_place(out, CENTER + radial * 174.0, -radial.rotated(sign_x * .94) * speed)
		3: # Mirrored pairs rising together, then falling together.
			var pairs := maxi(2, count / 2)
			for i in pairs:
				var y := base_y + (i - (pairs - 1) * .5) * 52.0
				for side in [-1, 1]:
					_place(out, Vector2(200 - 192 * side, y), Vector2(side, sign_x * .18) * speed)
		4: # A contracting ellipse leaves one sector open, then expands.
			for i in count:
				var axis := Vector2.from_angle(start + TAU * i / (count + 2))
				var p := CENTER + axis * Vector2(180, 238)
				_place(out, p, p.direction_to(CENTER) * speed)
		5: # Droplets in staggered rows, always falling from above.
			for i in count:
				var p := Vector2((i + .5) * 400 / count, 10 + (i + turn) % 3 * 36)
				_place(out, p, Vector2(sign_x * .14, .89 + .10 * (i % 3)) * speed)
		6: # Both sides bounce. Limit the return traffic, even in late rooms.
			var mirrors := mini(6, count)
			for i in mirrors:
				var side := sign_x if i % 2 == 0 else -sign_x
				var p := Vector2(200 - 192 * side, 90 + i * 440.0 / (mirrors - 1))
				_place(out, p, Vector2(side, sign_y * .28) * speed, 2)
		7: # The first traffic lane is followed by a lane going the other way.
			for i in count:
				var side := sign_x if i % 2 == 0 else -sign_x
				var p := Vector2(200 - 192 * side, (i + .5) * 620 / count)
				_place(out, p, Vector2(side * speed, 0))
		8: # Every other dot hesitates at the edge before overtaking its pair.
			for i in count:
				var p := Vector2(x, (i + .5) * 620 / count)
				var delayed := (i + turn) % 2 == 0
				_place(out, p, Vector2(sign_x * speed * (1.21 if delayed else .78), 0), 4 if delayed else 0)
		9: # Horizontal gate, with a continuous corridor even at peak density.
			for i in count + 2:
				if i == gap or i == gap + 1: continue
				var p := Vector2(x, (i + .5) * 620 / (count + 2))
				_place(out, p, Vector2(sign_x * speed, 0))
		10: # A firework expands away from an offset center.
			var origin := CENTER + Vector2(70 * sign_x, 98 * sign_y)
			for i in count:
				var ray := Vector2.from_angle(start + TAU * i / count)
				_place(out, origin + ray * 42, ray * speed)
		11: # A crescent sweeps across the field as one piece.
			for i in count:
				var a := lerpf(-1.18, 1.18, float(i) / (count - 1))
				var p := Vector2(200 - sign_x * (48 + 134 * cos(a)), 310 + 248 * sin(a))
				_place(out, p, Vector2(sign_x * speed, 0))
		12: # A diagonal fan in each corner, led by a single heavy chaser.
			for i in count:
				var side := sign_x if i % 2 == 0 else -sign_x
				var p := CENTER - Vector2(168 * side, side * (286 - (i / 2) * 32))
				var v := p.direction_to(CENTER).rotated((i / 2 - 1) * .17)
				_place(out, p, v * speed, 5 if i == 0 else 0)
		13: # Lock on to the old position. The player can lure the lines away.
			for i in count:
				var p := Vector2((i + .5) * 400 / count, wall if i % 2 == 0 else 620 - wall)
				_place(out, p, _aim(p, target) * speed)
		14: # Staggered up/down columns share a gap that shifts each turn.
			for i in count + 2:
				if i == gap or i == gap + 1: continue
				var vertical := sign_y if i % 2 == 0 else -sign_y
				var p := Vector2((i + .5) * 400 / (count + 2), 310 - vertical * 300)
				_place(out, p, Vector2(.13 * sign_x, vertical) * speed)
		15: # Two rows weave into an X, leaving the outer lanes open.
			for i in count:
				var side := sign_x if i % 2 == 0 else -sign_x
				var p := Vector2(200 - 192 * side, 310 - side * (75 + 41 * (i / 2)))
				_place(out, p, Vector2(side, side * .64).normalized() * speed, 2 if i < 2 else 0)
		16: # Paper-plane chevron moving together through a final clear lane.
			var width := maxi(1, count / 2)
			for i in range(-width, width + 1):
				var p := Vector2(200 + i * 31, wall + sign_y * (width - absi(i)) * 23)
				_place(out, p, Vector2(0, sign_y * speed))
	return out

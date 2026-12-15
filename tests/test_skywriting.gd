extends SceneTree
## godot --headless --path . --script tests/test_skywriting.gd
## Add -- --sheet=/tmp/waves.png to inspect the motifs at arena scale.
const Skywriting = preload("res://game/skywriting.gd")
var errors := 0


func check(ok: bool, why: String):
	if ok: return
	errors += 1
	if errors <= 8: push_error(why)


func sheet(path: String):
	# Four 400 x 224 crops. Supersample before scaling down to the game's
	# logical six-unit dot radius so the spacing is easy to judge.
	var image := Image.create(1600, 896, false, Image.FORMAT_RGB8)
	image.fill(Color.WHITE)
	for i in 4:
		var origin := Vector2(i % 2 * 400, i / 2 * 224)
		for dot in Skywriting.wave(i):
			var center := Vector2i((origin + dot[0]) * 2)
			for x in range(-12, 13):
				for y in range(-12, 13):
					if x*x + y*y <= 144:
						image.set_pixelv(center + Vector2i(x, y), dot[3])
	image.resize(800, 448, Image.INTERPOLATE_BILINEAR)
	check(image.save_png(path) == OK, "save sheet")


func _initialize():
	var counts := []
	for index in 8:
		var wave := Skywriting.wave(index)
		if index < 4: counts.append(wave.size())
		check(wave.size() >= 18 and wave.size() <= 29, "density budget")
		check(wave == Skywriting.wave(index + 8), "stable replay")
		check(wave[0][1].x == -Skywriting.wave(index + 4)[0][1].x, "reverse drift on repeat")
		var colors := {}
		var origins := {}
		var velocity: Vector2 = wave[0][1]
		check(velocity.y >= 80 and velocity.y <= 116 and absf(velocity.x) <= 12, "gentle drift")
		for dot: Array in wave:
			check(dot.size() == 4 and dot[2] == 0 and dot[3] is Color, "dot format")
			check(dot[1] == velocity, "no shearing")
			var p: Vector2 = dot[0]
			check(p.x >= 15 and p.x <= 385 and p.y >= 22 and p.y <= 203, "spawn bounds")
			for other: Vector2 in origins:
				check(p.distance_to(other) >= 21.0, "warning overlap in figure %d" % index)
			origins[p] = dot[3]
			colors[dot[3]] = true
			# On the side the figure moves away from, leave the same corridor
			# open from first warning through the last crossing, including a
			# 9 px margin, the dot radius and the largest pilot's hit radius.
			var clearance := p.x if velocity.x > 0 else 400.0 - p.x
			check(clearance - 9 - 6 - 6 >= 74.0, "closes the safe passage")
		check(colors.size() >= 2, "missing accent")
		if index % 4 == 0:
			check(colors.size() == 2, "heart palette")
			for point: Vector2 in origins:
				check(origins.get(Vector2(400 - point.x, point.y)) == origins[point], "heart symmetry")
	check(counts == [22, 24, 27, 20], "unexpected motif sizes")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="): sheet(arg.trim_prefix("--sheet="))
	print("Skywriting: %s dots, eight passes, %d errors." % [counts, errors])
	quit(int(errors > 0))

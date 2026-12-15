extends SceneTree
## Verify ink without reading GPU pixels or touching player save files.
const Paint := preload("res://game/paint.gd")
const Arena := preload("res://game/arena.gd")
const Profile := preload("res://game/profile.gd")
var failures := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failures += 1


func _same_hue(sample: Color, expected: Color) -> bool:
	return absf(sample.r - expected.r) < .02 and absf(sample.g - expected.g) < .02 and absf(sample.b - expected.b) < .02


func _initialize() -> void:
	var sheet := Paint.new()
	sheet.enabled = false
	sheet.stain(Vector2(20, 20), 5, Color.BLUE, 77)
	_check(sheet._sheet == null, "simulation mode should allocate no ink buffer")
	sheet.enabled = true
	sheet.stain(Vector2(-200, -300), 5, Color.RED, 0)
	_check(sheet.image_copy().get_used_rect().size == Vector2i.ZERO, "fully off-screen marks")
	var centers: Array[Vector2i] = []
	for i in 48:
		var point := Vector2(24 + 50 * (i % 8), 35 + 64 * (i / 8))
		sheet.stain(point, 6, Arena.COLORS[i % Arena.COLORS.size()], i)
		centers.append(Vector2i(point) * Paint.SCALE)
	var first := sheet.image_copy()
	_check(first.get_size() == Vector2i(800, 1240), "export resolution")
	_check(first.get_format() == Image.FORMAT_RGBA8, "transparent export")
	for i in centers.size():
		var sample := first.get_pixelv(centers[i])
		_check(_same_hue(sample, Arena.COLORS[i % Arena.COLORS.size()]), "ink color %d" % i)
		_check(sample.a > .34 and sample.a <= .53, "opacity %d" % i)
	_check(first.get_pixel(400, 1050).a == 0, "untouched paper remains transparent")

	# Exercise corner clipping and heavy overlap in a patch separate from the
	# first strokes. Many colors force brush cache eviction.
	var oldest := first.get_pixelv(centers[0])
	first.set_pixelv(centers[0], Color.BLACK)
	var begin := Time.get_ticks_usec()
	for i in 2000:
		sheet.stain(Vector2(200, 550), 5 + (i % 6), Arena.COLORS[i % Arena.COLORS.size()], i)
	var elapsed := Time.get_ticks_usec() - begin
	for i in 220:
		sheet.stain(Vector2(200, 550), 6, Color.from_hsv(i / 220.0, 1.0, 1.0), i)
	sheet.stain(Vector2(400, 620), 7, Color.ORANGE, -1)
	sheet.stain(Vector2.ZERO, 7, Color.BLUE, 1)
	var last := sheet.image_copy()
	_check(_same_hue(last.get_pixel(799, 1239), Color.ORANGE), "bottom-right clipping")
	_check(_same_hue(last.get_pixel(0, 0), Color.BLUE), "top-left clipping")
	_check(last.get_pixelv(centers[0]) == oldest, "earliest mark lost or mutated")
	_check(last.get_pixel(400, 1100).a <= .53, "dense ink hides enemies")
	_check(last.get_data_size() == first.get_data_size(), "arena bitmap should stay fixed")
	_check(Paint._brushes.size() <= Paint.CACHE_LIMIT, "unbounded brush cache")

	sheet.reset()
	_check(sheet.image_copy().get_used_rect().size == Vector2i.ZERO, "fresh paper")
	_check(first.get_pixelv(centers[1]).a > .34, "reset modified album copy")
	sheet.free()

	# Integration: the actual dot removal path must deposit the dot's own color.
	var game := Arena.new()
	game.setup(0, 0, {"seed": 42}, Profile.new().data)
	game.dots.clear()
	game.add_dot(Vector2(90, 230), Vector2.ZERO, 0, 5.5)
	var color: Color = game.dots[0].col
	game.destroy(0)
	game.elapsed = 300
	var ink := game.paint.image_copy().get_pixel(180, 460)
	_check(ink.a > .34 and _same_hue(ink, color), "kill to pigment")
	game.free()
	print("Paint: 48 variants, 2,000 deposits in %.1f ms (CPU only), %d errors." % [elapsed / 1000.0, failures])
	quit(1 if failures else 0)

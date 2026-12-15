extends SceneTree
## Headless checks the backing image. A renderer also verifies the final
## layer order and the contrast of real live dots over fresh impact marks.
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
	_verify.call_deferred()


func _verify() -> void:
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
		_check(sample.a > .13 and sample.a <= .16, "matte opacity %d" % i)
	_check(first.get_pixel(400, 1050).a == 0, "untouched paper remains transparent")
	# A single full stamp, then the equivalent of many same-colour kills.
	# Do not let opacity accumulate or let the original mark vanish.
	var spot := Vector2(320,495)
	var loc := Vector2i(spot)*Paint.SCALE
	var color_test: Color = Arena.COLORS[1]
	sheet.stain(spot,6,color_test,0)
	var once := sheet.image_copy().get_pixelv(loc)
	for i in 100: sheet.stain(spot,6,color_test,i)
	var overlap := sheet.image_copy()
	_check(once==overlap.get_pixelv(loc) and once.a>.13, "same-colour overlap stays flat")
	var max_alpha := 0.0
	for y in range(loc.y-38,loc.y+39):
		for x in range(loc.x-38,loc.x+39):
			max_alpha=maxf(max_alpha,overlap.get_pixel(x,y).a)
	_check(max_alpha<.16,"overlapping feathered edges stay light")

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
	_check(last.get_pixel(400, 1100).a <= .16, "dense ink hides enemies")
	_check(last.get_data_size() == first.get_data_size(), "arena bitmap should stay fixed")
	_check(Paint._brushes.size() <= Paint.CACHE_LIMIT, "unbounded brush cache")

	sheet.reset()
	_check(sheet.image_copy().get_used_rect().size == Vector2i.ZERO, "fresh paper")
	_check(first.get_pixelv(centers[1]).a > .13, "reset modified album copy")
	sheet.free()

	# Integration: the actual dot removal path must deposit the dot's own color.
	var game := Arena.new()
	game.setup(0, 0, {"seed": 42}, Profile.new().data)
	game.dots.clear()
	game.add_dot(Vector2(90, 230), Vector2.ZERO, 0, 5.5)
	var color: Color = game.dots[0].col
	game.destroy(0)
	_check(game.wet.size()==1 and not game.flakes.is_empty(),"fresh mark and particle feedback")
	for tick in 22: game.step(1.0/60)
	_check(game.wet.is_empty() and game.flakes.is_empty(),"temporary ink released after .35 seconds")
	game.elapsed = 300
	var ink := game.paint.image_copy().get_pixel(180, 460)
	_check(ink.a > .13 and ink.a <= .16 and _same_hue(ink, color), "kill to pigment")
	game.free()
	if DisplayServer.get_name()!="headless": await _render_check()
	print("Paint: 48 variants, 2,000 deposits in %.1f ms (CPU only), %d errors." % [elapsed / 1000.0, failures])
	quit(1 if failures else 0)


func _render_check() -> void:
	var view := SubViewport.new()
	view.size=Paint.SHEET
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.canvas_transform=Transform2D().scaled(Vector2.ONE*Paint.SCALE)
	var a := Arena.new()
	view.add_child(a)
	a.setup(0,0,{"seed":92},Profile.new().data)
	a.dots.clear()
	var p := Vector2(115,156)
	var tint: Color = Arena.COLORS[1]
	for i in 54:
		a.add_dot(p,Vector2.ZERO,0,6)
		a.dots.back().col=tint
		a.destroy(0)
	a.elapsed=.11
	var q := p+Vector2(24,0)
	a.add_dot(q,Vector2.ZERO,0,6)
	a.dots.back().col=Arena.COLORS[5]
	# Force a dark fragment across a pale live enemy, including the white rim.
	for fleck in a.flakes:
		fleck.life=.28
		fleck.v=Vector2.RIGHT
		fleck.p=q
	a.queue_redraw()
	await RenderingServer.frame_post_draw
	var fresh := view.get_texture().get_image()
	var spot := Vector2i(p*Paint.SCALE)
	var live := Vector2i(q*Paint.SCALE)
	_check(fresh.get_pixelv(spot).r>.63, "fresh overlap cannot regain enemy saturation")
	_check(_same_hue(fresh.get_pixelv(live),Arena.COLORS[5]), "live center above all fragments")
	a.elapsed=1.4
	a.wet.clear()
	a.flakes.clear()
	a.queue_redraw()
	await RenderingServer.frame_post_draw
	var dry := view.get_texture().get_image()
	var value := dry.get_pixelv(spot).r
	_check(value>.82 and value<.95, "dry center visible, never opaque")
	_check(_same_hue(dry.get_pixelv(live),Arena.COLORS[5]), "live centers keep their palette")
	view.free()

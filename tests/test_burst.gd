extends SceneTree
## godot --headless -s tests/test_burst.gd
## With a renderer add -- --sheet=res://builds/Burst-scale.png to measure actual pixels.
const Burst := preload("res://game/burst.gd")
const BASE := preload("res://game/arena.gd").BLAST_R
const SCALES := [1.0,.90,1.10,.95,1.15]
const CELL := 232
var errors:=0

func _initialize():
	run.call_deferred()

func check(ok:bool, why:String):
	if not ok:
		if errors<4:push_error(why)
		errors+=1

func draw_frame(n:Node2D,i:int):
	var time:=i*.4
	n.draw_rect(Rect2(0,0,CELL,288),Color.WHITE)
	Burst.blast(n,Vector2(116,116),BASE,time)
	var ink:=Color("343241")
	var font:=preload("res://fonts/Outfit.ttf")
	n.draw_string(font,Vector2(0,245),"%d%%"%roundi(100*SCALES[i]),HORIZONTAL_ALIGNMENT_CENTER,CELL,20,ink)
	n.draw_string(font,Vector2(0,267),"%.1f s"%time,HORIZONTAL_ALIGNMENT_CENTER,CELL,15,Color("727484"))

func measure(path:String):
	var view:=SubViewport.new()
	view.size=Vector2i(CELL*SCALES.size(),288)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for i in SCALES.size():
		var n:=Node2D.new()
		n.position.x=CELL*i
		n.draw.connect(draw_frame.bind(n,i))
		view.add_child(n)
	await RenderingServer.frame_post_draw
	var img:=view.get_texture().get_image()
	var widths:=[]
	for i in SCALES.size():
		var lo:=CELL
		var hi:=-1
		for x in CELL:
			var c:=img.get_pixel(CELL*i+x,116)
			if c.r>.80 and c.g<.65:
				lo=mini(x,lo)
				hi=maxi(x,hi)
		widths.append(hi+1-lo)
		check(absf(hi+1-lo-BASE*2*SCALES[i])<=2,"diameter at key %d"%i)
	print("Rendered diameters at %.1f base radius: "%BASE,widths)
	check(img.save_png(path)==OK,"save comparison strip")
	view.queue_free()
	await process_frame

func run():
	for i in SCALES.size():
		check(is_equal_approx(Burst.pulse(i*.4),SCALES[i]),"radius at key %d"%i)
	for hz in [30,60,90,120,144]:
		var previous:=1.
		var alpha:=.96
		for tick in 3*hz+1:
			var t:=float(tick)/float(hz)
			var scale:=Burst.pulse(t)
			check(scale>=.89999 and scale<=1.15001,"overshoot")
			check(absf(scale-previous)<=.751/hz,"frame discontinuity")
			if t>=1.6:check(is_equal_approx(scale,1.15),"shrank during fade")
			var opacity:=Burst.opacity(t)
			check(opacity>=0 and opacity<=alpha+.00001,"repeated flash")
			if t<=1.6:check(is_equal_approx(opacity,.96),"premature fade")
			if t>=2.4:check(is_zero_approx(opacity),"disc visible after fade")
			previous=scale
			alpha=opacity
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):
			if DisplayServer.get_name()=="headless":check(false,"display required")
			else:await measure(arg.trim_prefix("--sheet="))
	print("Burst: five key radii, 30–144 Hz, %d errors."%errors)
	quit(int(errors>0))

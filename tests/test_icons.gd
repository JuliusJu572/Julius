extends SceneTree
## Validate the vector originals in the two live sizes. Add
## -- --sheet=/tmp/icons.png to inspect the actual Godot draw path.
const Icons=preload("res://game/icons.gd")
const Feedback=preload("res://game/feedback.gd")
const Badge=preload("res://game/pickup_badge.gd")
const SHEET_SIZE:=Vector2i(1200,128*ceili(Icons.COUNT/6.0))
var errors:=0

func _initialize():
	verify.call_deferred()


func check(condition:bool,why:String):
	if condition:return
	errors+=1
	push_error(why)


func verify():
	check(Icons.COUNT==60 and Feedback.HUES.size()==Icons.COUNT,"feedback and pickup count")
	check(Badge.FACES.size()==Icons.COUNT,"one emoji per tool")
	var seen:={}
	for face in Badge.FACES:
		check(face!=null and face.get_width()>0 and not seen.has(face),"readable distinct emoji")
		seen[face]=true
	for size in [26,50]:
		var designs:={}
		for id in Icons.COUNT:
			var icon:=Icons.rasterize(id,size)
			check(icon!=null,"SVG import %d"%id)
			if not icon:continue
			var pixels:=icon.get_data()
			var key:=hash(pixels)
			check(not designs.has(key),"repeated mark %d"%id)
			designs[key]=true
			var area:=0
			var focus:=0
			for y in size:
				for x in size:
					var c:=icon.get_pixel(x,y)
					if c.a<.6:continue
					area+=1
					if c.get_luminance()<.6:focus+=1
					var edge:=Vector2(x+.5,y+.5).distance_to(Vector2.ONE*size*.5)
					check(edge<size*.51,"out of bounds %d %s"%[id,Vector2i(x,y)])
			check(area>size*size*.18 and area<size*size*.73,"unbalanced silhouette %d %d"%[id,area])
			check(focus>size*size*.09,"insufficient contrast %d %d"%[id,focus])
	check(Icons.rasterize(-1,26)==null and Icons.rasterize(Icons.COUNT,26)==null,"invalid item ids")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):
			await sheet(arg.trim_prefix("--sheet="))
	print("Icons: %d distinct marks, sizes 26/50, %d errors."%[Icons.COUNT,errors])
	quit(int(errors>0))


class ProofPanel extends Node2D:
	func _draw():
		draw_rect(Rect2(Vector2.ZERO,Vector2(SHEET_SIZE)),Color.WHITE)
		for id in Icons.COUNT:
			var cell:=Vector2(100+200*(id%6),64+128*(id/6))
			var p:=cell+Vector2(-57,0)
			for r in [20.0,18.3]:
				var pts:=PackedVector2Array()
				for i in 6:pts.append(p+Vector2.from_angle(-PI/2+i*TAU/6)*r)
				draw_colored_polygon(pts,Color("202537") if r>19 else Color.WHITE)
			Icons.draw(self,id,p,13.0)
			Icons.draw(self,id,cell+Vector2(-1,0),25)
			Icons.draw(self,id,cell+Vector2(61,0),35)


func sheet(file:String):
	if DisplayServer.get_name()=="headless":
		check(false,"sheet requires a renderer")
		return
	var view:=SubViewport.new()
	view.size=SHEET_SIZE
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(ProofPanel.new())
	await RenderingServer.frame_post_draw
	var proof:=view.get_texture().get_image()
	for id in Icons.COUNT:
		var cell:=Vector2i(100+200*(id%6),64+128*(id/6))
		for format in [[-57,13],[-1,25],[61,35]]:
			var r:int=format[1]
			var center:=cell+Vector2i(format[0],0)
			var filled:=0
			for x in range(-r,r):
				for y in range(-r,r):
					if x*x+y*y>r*r:continue
					var pixel:=proof.get_pixel(center.x+x,center.y+y)
					if pixel.get_luminance()<.84:filled+=1
			check(filled>r*r*.42,"blank draw %d radius %d"%[id,r])
	check(proof.save_png(file)==OK,"failed to save")
	view.free()

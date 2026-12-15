extends SceneTree
## Run with a graphical driver. The exported launch storyboard and engine
## splash share the exact paper cut and dot positions used by the home screen.
const Paper = preload("res://game/art.gd")
const Brand = preload("res://game/wordmark.gd")

func _initialize():
	render.call_deferred()

func render():
	var view := SubViewport.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var art := Paper.new()
	view.add_child(art)
	art.draw.connect(func():
		art.draw_rect(Rect2(0,200,400,400),Color.WHITE)
		art.plane(Vector2(200,330),20,-PI/2,0)
		Brand.draw_on(art))
	for factor in [2,3]:
		view.size = Vector2i(400,400)*factor
		art.scale = Vector2.ONE*factor
		art.position = Vector2(0,-200*factor)
		art.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var file := "res://game/launch/splash%dx.png"%factor
		if view.get_texture().get_image().save_png(file)!=OK:
			push_error(file)
			quit(1)
			return
	quit()

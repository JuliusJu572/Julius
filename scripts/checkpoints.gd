extends SceneTree
const Game=preload("res://main.tscn")
var m
var dest
func _initialize():run.call_deferred()
func snap(name):
	m.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dest+"/"+name+".png")
func run():
	dest=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dest)
	m=Game.instantiate()
	m.profile.volatile_mode=true
	root.add_child(m)
	m.preview=true
	m.act("hangar")
	m.choose_pilot(1)
	await snap("preview")
	m.home()
	for l in [1,4,5,8,15,255]:
		m.play(l,{"seed":7101})
		await snap("%03d-ready"%l)
		m.change("play")
		var a=m.arena
		var times={1:5.7,4:5.7,5:6.0,8:9.3,15:7.5,255:2.3}
		for i in roundi(times[l]*60):
			if l==8 and not a.items.is_empty() and a.elapsed>4.61:a.target=a.items[0].p
			if l==1:a.target=Vector2(296,458)
			if l==4:a.target=Vector2(200,405)
			a.step(1./60)
			if a.done:break
		print(l," ",a.elapsed," live=",not a.done," items=",a.items.size())
		await snap("%03d-flight"%l)
		m.home()
	m.free()
	quit()

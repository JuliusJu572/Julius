extends SceneTree
## Diagnostic setups, not scores. Use the actual collision and drawing methods.
## godot --resolution 540x1170 --audio-driver Dummy -s scripts/study.gd
const DT=1.0/60
var game
var a

func _initialize():
	start.call_deferred()

func setup(n:int):
	game.play(0,{"seed":131+n})
	game.change("play")
	a=game.arena
	a.dots.clear()
	a.items.clear()
	a.safe=0
	a.spawn_cd=60
	a.emitter.live=false
	a.emitter.next_at=a.emitter.FIRST
	a.wave_cd=60
	a.item_cd=60
	a.emitter.next_at=100
	a.coins=70+n
	a.elapsed=30
	a.player=Vector2(331,544)
	a.target=a.player

func snap(label:String):
	game.queue_redraw()
	a.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var out=ProjectSettings.globalize_path("res://builds/Frames/"+label+".png")
	if root.get_texture().get_image().save_png(out)!=OK:
		quit(1)
		return
	print(label," ",a.dots.size()," points, ",a.grazes," near misses")

func start():
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://builds/Frames")
	game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child(game)
	game.preview=true
	seed(411)
	setup(41)
	a.elapsed=31
	a.player=Vector2(89,167)
	a.target=a.player
	a.angle=-2.04
	a.pickup(14,a.player)
	for j in 18:
		var p=Vector2(a.rng.randf_range(14,386),a.rng.randf_range(24,602))
		a.add_dot(p,Vector2.ZERO,0,5.8)
	for j in 5:a.destroy(a.dots.size()-1)
	for i in 100:a.step(DT)
	a.burst(Vector2(266,103),a.BLAST_R,a.RED)
	for i in 36:a.step(DT)
	await snap("print")
	for pattern in [4,5]:
		setup(pattern)
		a.emitter.issued=pattern
		a.emitter.next_at=a.elapsed+1.8
		a.step(DT)
		a.emitter.marker=Vector2(260,159) if pattern==4 else Vector2(138,124)
		if pattern==5:await snap("warning")
		for i in 109:a.step(DT)
		if pattern==5:await snap("source")
		for i in (124 if pattern==4 else 157):a.step(DT)
		await snap("spiral" if pattern==4 else "cross")
	setup(103)
	a.elapsed=46
	a.player=Vector2(290,552)
	a.target=a.player
	for j in 75:
		var p=Vector2(a.rng.randf_range(11,389),a.rng.randf_range(15,527))
		a.add_dot(p,Vector2.ZERO,0,7.4 if j%4==0 else 5.8)
	a._spawn_item(32,Vector2(276,62))
	a.items.back().appeared-=1
	a.add_dot(Vector2(329,553),Vector2.ZERO,0,5.8)
	a.begin_drag(a.player)
	a.drag_to(a.player+Vector2(78,33),Vector2(78,33)/a.sensitivity)
	a.end_drag()
	for i in 6:a.step(DT)
	if a.grazes!=1 or a.done:
		push_error("Missing graze in study capture")
		quit(1)
		return
	await snap("near")
	game.queue_free()
	await process_frame
	quit()

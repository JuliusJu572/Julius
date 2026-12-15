extends SceneTree
## Godot 4.8. Use the same external script and options in both project trees.
## godot --audio-driver Dummy --resolution 480x960 --disable-vsync --max-fps 0 --fixed-fps 60 --script scripts/bench_stability.gd -- /tmp/julius-perf v1
## 3,600 submitted frames per case. Fixed steps, real submission timestamps.
## No disk profile or audio playback. The app alone reads the GPU on impact.
const FRAMES:=3600
const STEP:=1./60.
const BASE_SEED:=8392
const RETRY_PERIOD:=70
const Paint=preload("res://game/paint.gd")
const Icons=preload("res://game/icons.gd")
var game
var target_dir:String
var tag:String
var results:={}
var errors:=[]
var old_nodes:=[]
var old_resources:=[]
var old_frames:=[]
var old_textures:=[]
var counters:={}
var with_review:=false
var previous:=0
var times:=PackedFloat64Array()
var failures:=0
var captures:=PackedFloat64Array()
var draw_times:=PackedFloat64Array()
var modes:=PackedStringArray()


func _initialize():
	run.call_deferred()


func check(condition:bool,why:String):
	if not condition:
		if not errors.has(why):errors.append(why)
		failures+=1


func watch(a):
	old_nodes.append(weakref(a))
	old_nodes.append(weakref(a.paint))
	if a.boss:old_nodes.append(weakref(a.boss))
	if a.paint._texture:old_resources.append(weakref(a.paint._texture))
	if a.paint._sheet:old_resources.append(weakref(a.paint._sheet))
	if with_review and a.review:old_resources.append(weakref(a.review))


func alive(list:Array)->int:
	var n:=0
	for ref in list:
		if ref.get_ref()!=null:n+=1
	return n


func summary(samples:PackedFloat64Array)->Dictionary:
	if samples.is_empty():return {}
	var ordered:=samples.duplicate()
	ordered.sort()
	var total:=0.
	var slow:=0
	for t in ordered:
		total+=t
		slow+=int(t>1000./60.)
	var n:=ordered.size()
	return {"n":n,"p50_ms":ordered[(n-1)/2],"p95_ms":ordered[ceili(.95*n)-1],
		"p99_ms":ordered[ceili(.99*n)-1],"max_ms":ordered[n-1],"over_60hz":slow,
		"mean_ms":snappedf(total/n,.001)}


func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or DisplayServer.get_name()=="headless":
		printerr("A renderer, an output directory and a revision label are required.")
		quit(2)
		return
	target_dir=args[0]
	tag=args[1]
	DirAccess.make_dir_recursive_absolute(target_dir)
	game=preload("res://main.tscn").instantiate()
	game.profile.volatile_mode=true
	root.add_child(game)
	game.preview=true
	game.audio.configure(false,false)
	game.data.vibrate=false
	game.data.motion=true
	game.data.pilot=0
	with_review=ResourceLoader.exists("res://game/flight_review.gd")
	results={"version":tag,"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name(),
			"renderer":RenderingServer.get_current_rendering_driver_name(),"resolution":str(DisplayServer.window_get_size()),
			"fixed_hz":60,"seed":BASE_SEED,"profile":"volatile","review":with_review,"cases":{}}
	# Warm the scene and the shared pigment/geometry caches before each run.
	for mode in ["peak","clear","finale","result"]:
		if args.size()>2 and mode!=args[2]:continue
		_prepare(mode)
		for i in 90:
			if mode!="result":_tick(mode,i)
			await RenderingServer.frame_post_draw
		watch(game.arena)
		_prepare(mode)
		for i in 4:await RenderingServer.frame_post_draw
		previous=Time.get_ticks_usec()
		for i in FRAMES:
			var start:=Time.get_ticks_usec()
			if mode=="result":_impact(i)
			else:_tick(mode,i)
			draw_times.append((Time.get_ticks_usec()-start)/1000.)
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			var ms:=(now-previous)/1000.
			times.append(ms)
			modes.append(game.scene)
			previous=now
			_observe(i,ms)
		_record_case(mode)
		watch(game.arena)
		game.home()
		for i in 5:await RenderingServer.frame_post_draw
		check(alive(old_nodes)==0,"unreleased arena node after "+mode)
		check(alive(old_resources)==0,"unreleased paint or review after "+mode)
	_flush()
	game.queue_free()
	for i in 6:await RenderingServer.frame_post_draw
	results.after_free={"nodes":alive(old_nodes),"buffers":alive(old_resources),
			"images":alive(old_frames),"textures":alive(old_textures)}
	for k in results.after_free:check(results.after_free[k]==0,"unreleased "+k)
	_flush()
	print("AFTER_FREE ",results.after_free,"  ERRORS ",errors)
	quit(int(failures>0))


func _flush():
	results.failures=failures
	results.errors=errors
	var out:=FileAccess.open(target_dir.path_join(tag+".json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(results,"  ",true,true))
	out.close()


func _prepare(mode:String):
	seed(BASE_SEED)
	game.play(255 if mode=="finale" else (1 if mode=="result" else 0),{"seed":BASE_SEED})
	game.change("play")
	var a=game.arena
	a.safe=999.
	a.begin_drag(a.player)
	if mode!="finale":
		a.dots.clear()
		a.items.clear()
		a.item_cd=INF
		a.spawn_cd=INF
		a.wave_cd=INF
		a.next_figure=INF
		a.emitter.next_at=INF
	times.clear()
	captures.clear()
	draw_times.clear()
	modes.clear()
	counters={"max_dots":0,"max_visual_dots":0,"max_draw_calls":0,"max_static_bytes":0,
			"max_texture_bytes":0,"max_pigments":0,"max_icons":0,"max_review_payload":0,
			"max_review_frames":0,"max_review_path":0,"max_album":0,"max_nodes":0,
			"lost_focus":0,"retry":0,"capture":0,"kills":0,"touch_listeners":0,
			"orphaned":0,"max_images":0,"max_readback_bytes":0,"max_textures":0}


func _tick(mode:String,i:int):
	var a=game.arena
	var t:=i*STEP
	var dest:=Vector2(200+127*sin(2.23*t),342+124*cos(2.67*t))
	a.drag_to(Vector2(200,300),(dest-a.target)/a.sensitivity)
	if mode=="peak":
		# Constant 272-dot envelope independent of changes to the gap motif.
		var count:int=272-a.dots.size()
		for j in count:
			var k:=i*839+j
			var p:=Vector2(12+(137*k)%376,14+(89*k)%591)
			a.add_dot(p,Vector2.from_angle(k*2.31)*71,2,5.7,61.,0.,true)
	elif mode=="clear" and i%18==0:
		# Repeated real destruction, ink upload and wet marks in every cycle.
		var origin:=Vector2(200+90*sin(t*4),310+165*cos(t*3.7))
		for j in 66:
			var q:=origin+Vector2.from_angle(j*2.4)*sqrt((j+.5)/66.)*82.
			a.add_dot(q,Vector2.ZERO,0,5.7)
		a.pickup(0,origin)
	counters.max_dots=maxi(counters.max_dots,a.dots.size())
	a.step(STEP)
	check(not a.done and game.scene=="play","ended during "+mode)


func _impact(i:int):
	var frame:=i%RETRY_PERIOD
	if i>=RETRY_PERIOD*51:return
	if frame==0 and i>0:
		check(game.scene=="end" and game.results.get("captured",false),"impact failed to reach result")
		watch(game.arena)
		game.act("again")
		game.change("play")
		counters.retry+=1
	var a=game.arena
	if frame==0:
		a.safe=999.
		a.items.clear()
		a.dots.clear()
		a.spawn_cd=INF
		a.item_cd=INF
		a.wave_cd=INF
		for j in 96:
			var p:=Vector2(12+(137*j)%376,14+(89*j)%591)
			a.add_dot(p,Vector2.from_angle(j*2.31)*41,2,5.7)
		a.paint.stain(Vector2(170,300),6.,a.COLORS[i%10],i)
		a.begin_drag(a.player)
	if game.scene!="play":return
	if frame<44:a.drag_to(Vector2(200,300),Vector2(cos(i*.1),sin(i*.1)))
	elif frame==44:
		a.cancel_drag()
		a.safe=0.
		a.add_dot(a.player,Vector2.ZERO,0,5.7)
	a.step(STEP)
	if frame==44:check(a.done and game.scene=="impact","failed to trigger a real collision")


func _observe(i:int,ms:float):
	var a=game.arena
	counters.max_visual_dots=maxi(counters.max_visual_dots,a.dots.size())
	counters.max_pigments=maxi(counters.max_pigments,Paint._brushes.size())
	counters.max_icons=maxi(counters.max_icons,Icons._cache.size())
	counters.max_album=maxi(counters.max_album,game.album.cards.size())
	counters.lost_focus+=int(not root.has_focus())
	counters.max_nodes=maxi(counters.max_nodes,get_node_count())
	counters.max_draw_calls=maxi(counters.max_draw_calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	counters.max_static_bytes=maxi(counters.max_static_bytes,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
	counters.max_texture_bytes=maxi(counters.max_texture_bytes,int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)))
	if with_review and a.review:
		counters.max_review_frames=maxi(counters.max_review_frames,a.review.frames.size())
		counters.max_review_path=maxi(counters.max_review_path,a.review.path.size())
		# Payload only, excluding dictionaries and allocator overhead. The
		# static-memory monitor above includes the whole running game.
		var payload:int=a.review.path.size()*16
		for f in a.review.frames:payload+=f.dots.size()*4
		counters.max_review_payload=maxi(counters.max_review_payload,payload)
	if game.scene=="impact" and game.results.get("captured",false) and game.data.plays>counters.capture:
		captures.append(ms)
		counters.capture+=1
		var album=game.album
		var image=album._temporary[album.cards.front().slot]
		old_frames.append(weakref(image))
		old_textures.append(weakref(album.image))
		counters.max_images=maxi(counters.max_images,alive(old_frames))
		counters.max_textures=maxi(counters.max_textures,alive(old_textures))
		counters.max_readback_bytes=maxi(counters.max_readback_bytes,image.get_data_size()*album.cards.size())
	if i%70==63:
		counters.orphaned=maxi(counters.orphaned,alive(old_nodes)+alive(old_resources))
		counters.touch_listeners=maxi(counters.touch_listeners,_input_count(root))
		check(game.field.get_child_count()==1,"field holds stale arena")
		check(a.finished.get_connections().size()==1 and a.sound.get_connections().size()==1,"duplicated arena listeners")
		check(root.size_changed.get_connections().size()==1,"resize listener drift")


func _input_count(node:Node)->int:
	var n:=int(node.is_processing_input())
	for child in node.get_children():n+=_input_count(child)
	return n


func _record_case(mode:String):
	var a=game.arena
	counters.kills=a.kills
	counters.last_elapsed=a.elapsed
	counters.frames=summary(times)
	counters.update=summary(draw_times)
	counters.capture_frames=summary(captures)
	var total:=0.
	for t in times:total+=t
	counters.actual_seconds=snappedf(total/1000.,.001)
	check(counters.max_review_frames<=61 and counters.max_review_path<=2048,"review bounds")
	check(counters.orphaned==0,"unreleased resources at retry boundary")
	check(counters.max_pigments<=180 and counters.max_icons<=Icons.CACHE_LIMIT,"drawing cache bounds")
	if mode=="result":
		check(counters.retry==50 and counters.capture==51,"incomplete 50 retries")
		check(counters.max_images<=4 and counters.max_textures<=1 and counters.max_album<=4,"album retention")
	if mode=="peak":check(counters.max_dots==272,"peak not reached")
	results.cases[mode]=counters
	print("BENCH ",mode," ",JSON.stringify(counters))
	var f:=FileAccess.open(target_dir.path_join(tag+"-"+mode+".csv"),FileAccess.WRITE)
	f.store_csv_line(["frame","scene","frame_ms","update_ms"])
	for i in times.size():f.store_line("%d,%s,%.3f,%.3f"%[i,modes[i],times[i],draw_times[i]])
	f.close()
	_flush()

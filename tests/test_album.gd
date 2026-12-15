extends SceneTree
## Exercise the PNG ring separately from the real-renderer --preview check.
const Album = preload("res://game/album.gd")
var failures:=0

class SandboxAlbum extends Album:
	var prefix:String
	func _init(key:String):
		prefix=key

	func _path(slot:int)->String:
		return prefix+"-%d.png"%slot


func check(ok:bool,why:String):
	if not ok:
		push_error(why)
		failures+=1


func _initialize():
	var prefix="user://test-album-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var album=SandboxAlbum.new(prefix)
	var frame=Image.create(3,6,false,Image.FORMAT_RGBA8)
	frame.fill(Color(1,0,0,.5))
	check(frame.save_png(album._path(2))==OK,"write old ink sheet")
	var legacy={"slot":2,"pilot":0,"time":5.5,"level":1,"kills":10}
	var data={"album":[legacy,legacy.duplicate(),{"pilot":1},null]}
	album.load_saved(data)
	check(album.cards==[legacy],"keep an older painting exactly once")
	var flight={"elapsed":0.25,"pilot":1,"level":0,"kills":0}
	check(not album.record(flight,null,data,false),"empty frame must not replace a photo")
	check(album.record(flight,frame,data,false),"keep a loss without kills")
	check(album.cards[0].impact and album.cards[0].kills==0 and album.cards[1]==legacy,"new and old entries coexist")
	for i in 6:
		flight.elapsed=i+1
		frame.fill(Color8(i+1,100,130))
		check(album.record(flight,frame,data,false),"save flight %d"%i)
	album=SandboxAlbum.new(prefix)
	album.load_saved(JSON.parse_string(JSON.stringify(data)))
	check(album.cards.size()==4,"keep only the last four entries")
	for i in album.cards.size():
		var meta=album.cards[i]
		var sheet=Image.load_from_file(album._path(int(meta.slot)))
		check(meta.time==6-i and sheet.get_pixel(0,0).r8==6-i,"slot and metadata agree after reload")
		check(DirAccess.remove_absolute(album._path(int(meta.slot)))==OK,"remove temporary PNG")
	check(album.record(flight,frame,data,true),"preview uses an in-memory picture")
	check(not FileAccess.file_exists(album._path(album.cards[0].slot)),"preview wrote to disk")
	var bounds=Rect2(10,20,300,500)
	check(Album.fit(Vector2(480,960),bounds).is_equal_approx(Rect2(35,20,250,500)),"retain portrait aspect")
	check(Album.fit(Vector2(480,240),bounds).is_equal_approx(Rect2(10,195,300,150)),"center wide aspect")
	print("Album: legacy, zero-kill loss, PNG rotation, preview isolation and fit. %d errors."%failures)
	quit(int(failures>0))

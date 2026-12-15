extends RefCounted
## Four local death frames. Old ink-only PNGs keep their slots until they age out.
const LIMIT=4
var cards:Array=[]
var image:Texture2D
var index=0
var _temporary:Dictionary={}

func load_saved(data:Dictionary):
	cards.clear()
	_temporary.clear()
	image=null
	index=0
	var seen=[]
	for meta in data.album:
		if not meta is Dictionary or not meta.has_all(["slot","time","pilot","level","kills"]):continue
		var valid=true
		for key in ["slot","time","pilot","level","kills"]:
			if typeof(meta[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(meta[key]):valid=false
		if not valid or meta.pilot<0 or meta.pilot>7:continue
		var id=int(meta.slot)
		if id<0 or id>=LIMIT or id in seen or not FileAccess.file_exists(_path(id)):continue
		cards.append(meta)
		seen.append(id)
		if cards.size()==LIMIT:break

func _path(slot:int)->String:
	return "user://ink-%d.png"%slot

func _next_slot()->int:
	if cards.size()==LIMIT:return int(cards.back().slot)
	# A missing old file can leave a gap anywhere in the ring.
	var used=0
	for card in cards:used|=1<<int(card.slot)
	for slot in LIMIT:
		if (used&(1<<slot))==0:return slot
	return 0

func record(a,frame:Image,data:Dictionary,volatile_mode:bool)->bool:
	if not frame or frame.is_empty():return false
	var slot=_next_slot()
	if volatile_mode:
		_temporary[slot]=frame
	else:
		var path=_path(slot)
		var pending=path+".tmp.png"
		if frame.save_png(pending)!=OK:return false
		if DirAccess.rename_absolute(pending,path)!=OK:
			DirAccess.remove_absolute(pending)
			return false
	var meta={"slot":slot,"time":a.elapsed,"pilot":a.pilot,"level":a.level,"kills":a.kills,"impact":true}
	cards.push_front(meta)
	if cards.size()>LIMIT:cards.pop_back()
	data.album=cards.duplicate(true)
	index=0
	if DisplayServer.get_name()!="headless":image=ImageTexture.create_from_image(frame)
	return true

func flip(by:int):
	if cards.is_empty() or DisplayServer.get_name()=="headless":return
	var next=posmod(index+by,cards.size())
	if next==index and image:return
	var slot=int(cards[next].slot)
	var frame:Image=_temporary.get(slot)
	if not frame:frame=Image.load_from_file(_path(slot))
	if frame and not frame.is_empty():
		image=ImageTexture.create_from_image(frame)
		index=next

static func fit(size:Vector2,bounds:Rect2)->Rect2:
	var scaled=size*minf(bounds.size.x/size.x,bounds.size.y/size.y)
	return Rect2(bounds.get_center()-scaled*.5,scaled)

extends RefCounted
## Keep only the last four finished ink sheets. PNGs never leave user://.
const LIMIT=4
var cards:Array=[]
var image:Texture2D
var index=0

func load_saved(data:Dictionary):
	cards.clear()
	for meta in data.album:
		if not meta is Dictionary or not meta.has_all(["slot","time","pilot","level","kills"]):continue
		var valid=true
		for key in ["slot","time","pilot","level","kills"]:
			if typeof(meta[key]) not in [TYPE_INT,TYPE_FLOAT]:valid=false
		if not valid or meta.pilot<0 or meta.pilot>7:continue
		var id=int(meta.slot)
		if id<0 or id>=LIMIT or not FileAccess.file_exists(_path(id)):continue
		cards.append(meta)
		if cards.size()==LIMIT:break

func _path(slot:int)->String:
	return "user://ink-%d.png"%slot

func record(a,data:Dictionary,volatile_mode:bool):
	if a.kills<1 or not a.paint.enabled:return
	index=0
	var slot=0 if cards.is_empty() else (int(cards[0].slot)+1)%LIMIT
	var sheet:Image=a.paint.image_copy()
	var meta={"slot":slot,"time":a.elapsed,"pilot":a.pilot,"level":a.level,"kills":a.kills}
	if not volatile_mode:
		if sheet.save_png(_path(slot))!=OK:return
	cards.push_front(meta)
	if cards.size()>LIMIT:cards.pop_back()
	data.album=cards.duplicate(true)
	if DisplayServer.get_name()!="headless":image=ImageTexture.create_from_image(sheet)

func flip(by:int):
	if cards.is_empty() or DisplayServer.get_name()=="headless":return
	var next=posmod(index+by,cards.size())
	if next==index and image:return
	var sheet=Image.load_from_file(_path(int(cards[next].slot)))
	if sheet:
		image=ImageTexture.create_from_image(sheet)
		index=next

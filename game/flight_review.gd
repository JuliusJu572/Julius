extends RefCounted
## Read-only snapshots for a single run. No nodes, textures, or simulation
## references. Six 32-bit fields per ball, 61 frames and a separate flight line.
const LIMIT:=61
const STRIDE:=6
const CENTER:=Vector2(200,366)
const ZOOM:=.78
var frames:Array[Dictionary]=[]
var path:Array[Vector4]=[]
var clock:=0.
var focus:=0
var protection_end:=-1.
var was_safe:=false

func trace(a,instant:float):
	if not path.is_empty() and Vector2(path.back().x,path.back().y)==a.player and path.back().w==a.motion_epoch and instant-path.back().z<.016:return
	path.append(Vector4(a.player.x,a.player.y,instant,a.motion_epoch))
	while path.size()>2048 or path[0].z<instant-2.01:path.pop_front()

func sample(a,final:=false):
	trace(a,a.elapsed)
	var protected:bool=a.safe>0 or a.shield>0 or a.buffs.has(14) or a.buffs.has(33) or a.buffs.has(24)
	if was_safe and not protected:protection_end=a.elapsed
	was_safe=protected
	if not final and a.elapsed+.000001<clock:return
	if not final:clock+=1./30
	if final and not frames.is_empty() and is_equal_approx(frames.back().t,a.elapsed):frames.pop_back()
	var dots=PackedFloat32Array()
	dots.resize(a.dots.size()*STRIDE)
	var j=0
	for d in a.dots:
		dots[j]=d.p.x
		dots[j+1]=d.p.y
		dots[j+2]=d.core
		dots[j+3]=d.get("entity_id",0)
		dots[j+4]=d.kind+(32 if d.warm>0 else 0)
		dots[j+5]=d.col.to_rgba32()>>8
		j+=STRIDE
	var body:=Vector3.ZERO
	if a.boss and a.boss.hp>0:body=Vector3(a.boss.position.x,a.boss.position.y,a.boss.radius)
	frames.append({"p":a.player,"r":a.hit_radius,"angle":a.angle,"t":a.elapsed,"tick":a.tick,"dots":dots,"body":body,
		"safe":protected,"until":protection_end,"goal":a.objective(),"epoch":a.motion_epoch})
	while frames.size()>LIMIT or frames.front().t<a.elapsed-2.00001:frames.pop_front()
	focus=frames.size()-1

func seek(x:float):
	if frames.is_empty():return
	var sought=lerpf(frames.front().t,frames.back().t,clampf((x-50.)/300.,0,1))
	focus=0
	while focus+1<frames.size() and frames[focus+1].t<=sought+.000001:focus+=1

func bytes()->int:
	var n:=path.size()*16
	for entry in frames:n+=var_to_bytes(entry).size()
	return n

func draw(c,a):
	if frames.is_empty():return
	var row=frames[focus]
	var hit=focus==frames.size()-1
	var end:float=frames.back().t
	var duration:float=end-frames.front().t
	c.label("最后两秒" if duration>1.9 else "中弹回看",200,51,22,c.INK,0,true)
	var info:String=a.last_hit.get("cause","中弹") if hit else row.goal
	if not hit and not row.safe and row.until>=0. and row.t-row.until<=.8:info="保护已结束 %.1f 秒"%(row.t-row.until)
	c.label(info,200,86,14,c.RED if hit else c.MUTED,0,false,320)
	c.box(Rect2(42,122,316,488),Color("faf9f6"),13,1,c.RULE)
	var base:=CENTER-Vector2(200,310)*ZOOM
	var prev:Vector4
	var init:=false
	for p in path:
		if p.z>row.t+.00001:break
		if init and prev.w==p.w and p.z>=frames.front().t:
			var alpha=clampf(1-(row.t-p.z)*.6,.12,1.)
			c.line(base+Vector2(p.x,p.y)*ZOOM,base+Vector2(prev.x,prev.y)*ZOOM,Color(c.SKY,alpha),2.)
		prev=p
		init=true
	if row.body.z>0:
		var center:=base+Vector2(row.body.x,row.body.y)*ZOOM
		c.disk(center,row.body.z*ZOOM,Color(c.INK,.09))
		c.ring(center,row.body.z*ZOOM,c.INK,1.25)
	var data:PackedFloat32Array=row.dots
	for i in range(0,data.size(),STRIDE):
		var pt:=base+ZOOM*Vector2(data[i],data[i+1])
		if not Rect2(44,124,312,484).has_point(pt):continue
		var hue:=Color.hex((int(data[i+5])<<8)|255)
		if data[i+4]>=32:c.ring(pt,data[i+2]*ZOOM,Color(hue,.6),1.)
		else:c.disk(pt,maxf(2.,data[i+2]*ZOOM),hue)
	var pilot:Vector2=base+row.p*ZOOM
	c.plane(pilot,9,row.angle,a.pilot)
	c.ring(pilot,9,c.SKY if not row.safe else c.MINT,1.6)
	c.disk(pilot,row.r*ZOOM,c.PAPER)
	if hit:
		var q:Vector2=base+a.last_hit.get("contact_center",row.p)*ZOOM
		var radius:=maxf(7.,a.last_hit.get("contact_radius",0.)*ZOOM)
		c.ring(q,radius+1,c.RED,1.6)
		c.ring(q,radius+5,c.RED,1.)
	c.label("−%.2f 秒"%(end-row.t) if not hit else "中弹瞬间",200,635,15,c.INK)
	c.line(Vector2(50,666),Vector2(350,666),c.RULE,3)
	var x=50.+300.*clampf((row.t-frames.front().t)/maxf(.00001,duration),0,1)
	c.line(Vector2(50,666),Vector2(x,666),c.SKY,3)
	c.disk(Vector2(x,666),9,c.SKY)
	c.disk(Vector2(x,666),4,c.PAPER)
	c.label("−%.1f"%duration,50,688,11,c.MUTED)
	c.label("0",350,688,11,c.MUTED)
	c.hit(Rect2(23,638,354,58),"scrub")
	c.action_btn(711,"返回结果","back")

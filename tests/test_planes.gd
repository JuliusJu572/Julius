extends SceneTree
## Godot --headless --script tests/test_planes.gd
## With a renderer, use -- --sheet=/tmp/fleet.png for three actual display scales.
const Art := preload("res://game/art.gd")
const NAMES := ["Julius","Pico","Flash","Ember","Echo","Atlas","Nova","Void"]
const CELL := Vector2i(300,296)
const SIZE := CELL*Vector2i(4,2)
const FACTOR := [1.0,.81,1.0,1.0,1.0,1.12,1.0,1.0]
var checks := 0
var errors := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(why)


func inside(p: Vector2, hull: PackedVector2Array) -> bool:
	for i in hull.size():
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,hull[i-1],hull[i])) < .000001:
			return true
	return Geometry2D.is_point_in_polygon(p,hull)


func verify() -> void:
	var sil := {}
	for i in NAMES.size():
		var mesh := Art._plane_mesh(i)
		var body: PackedVector2Array = mesh.panels[0][0]
		check(not sil.has(hash(body)), "duplicate hull "+NAMES[i])
		sil[hash(body)] = true
		check(mesh.rim.size() == body.size()+1 and mesh.rim[0]==mesh.rim[-1],"rim "+NAMES[i])
		check(body[0].x>1 and body[0].y==0,"forward direction "+NAMES[i])
		check(body.size()%2 == 0 and Geometry2D.is_point_in_polygon(Vector2.ZERO,body),"center "+NAMES[i])
		for j in body.size():
			check(body[j].is_equal_approx(body[-j]*Vector2(1,-1)) and body[j].length()<1.36,"symmetry "+NAMES[i])
		for j in mesh.panels.size():
			var face: PackedVector2Array = mesh.panels[j][0]
			var tri := Geometry2D.triangulate_polygon(face)
			check(tri.size() == (face.size()-2)*3,"triangulation %s/%d"%[NAMES[i],j])
			var within := true
			for k in face.size():
				for step in 17:
					within = within and inside(face[k-1].lerp(face[k],step/16.0),body)
			check(within,"fold crosses outline %s/%d"%[NAMES[i],j])
	var dart: PackedVector2Array = Art._plane_mesh(0).panels[0][0]
	check(dart == PackedVector2Array([Vector2(1.13,0),Vector2(-.83,-.78),Vector2(-.48,0),Vector2(-.83,.78)]),
		"Julius outline changed")


class FleetPanel extends "res://game/art.gd":
	func _draw():
		prepare_art()
		draw_rect(Rect2(Vector2.ZERO,Vector2(SIZE)),Color("f0f2f5"))
		for i in NAMES.size():
			var origin := Vector2(CELL*Vector2i(i%4,i/4))
			box(Rect2(origin+Vector2(5,5),Vector2(CELL)-Vector2(10,10)),Color.WHITE,18)
			plane(origin+Vector2(150,88),59,-1.0,i)
			label(NAMES[i],origin.x+150,origin.y+182,23,INK,0,true)
			line(origin+Vector2(45,208),origin+Vector2(255,208),RULE,1)
			plane(origin+Vector2(78,248),20,-PI/2,i)
			plane(origin+Vector2(150,248),13,-.95,i)
			plane(origin+Vector2(222,248),9*FACTOR[i],-PI/2,i)


func sheet(file: String) -> void:
	if DisplayServer.get_name()=="headless":
		check(false,"sheet needs a renderer")
		return
	var view := SubViewport.new()
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(FleetPanel.new())
	await RenderingServer.frame_post_draw
	var page := view.get_texture().get_image()
	var silhouettes := {}
	for i in NAMES.size():
		var at := CELL*Vector2i(i%4,i/4) + Vector2i(222,248)
		var pixels := PackedByteArray()
		var count := 0
		for y in range(-14,14):
			for x in range(-14,14):
				var pixel := page.get_pixel(at.x+x,at.y+y)
				var marked := pixel.get_luminance()<.84
				if marked: count+=1
				pixels.append(int(marked))
		check(count>44 and count<295,"small silhouette area %s %d"%[NAMES[i],count])
		check(not silhouettes.has(hash(pixels)), "silhouette at play scale "+NAMES[i])
		silhouettes[hash(pixels)] = true
	check(page.save_png(file)==OK,"save fleet")
	view.free()


func run() -> void:
	verify()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="): await sheet(arg.trim_prefix("--sheet="))
	print("Fleet: %d checks, %d errors."%[checks,errors])
	quit(int(errors>0 or checks<150))

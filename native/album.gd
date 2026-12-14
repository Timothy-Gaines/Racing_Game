extends Label
## Save exactly the view the player chose. PNG encoding runs independently of
## the simulation, and a second request never races the active writer.
var folder:String
var worker:Thread
var pending=false
var saved_name:String
var remaining:=0.
var testing:=false

func configure(test:bool):
	testing=test
	folder=ProjectSettings.globalize_path("user://Photos")
	if testing:
		var origin=OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("res://")
		folder=origin.path_join("../output/photos").simplify_path()
	top_level=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font",preload("res://assets/race.woff"))
	add_theme_font_size_override("font_size",20)
	var ink=StyleBoxFlat.new()
	ink.bg_color=Color("#131b26ee")
	ink.set_corner_radius_all(6)
	ink.set_content_margin_all(12)
	ink.set_border_width(SIDE_LEFT,4)
	ink.border_color=Color("#ff6927")
	add_theme_stylebox_override("normal",ink)
	hide()

func message(caption):
	text=caption
	reset_size()
	position=Vector2((get_viewport_rect().size.x-size.x)*.5,46.)
	remaining=2.
	show()

func open_folder():
	if testing:return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK or OS.shell_open(folder)!=OK:
		message("Could not open photo folder")

func take():
	if pending or worker:return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		message("Could not create photo folder")
		return
	pending=true
	hide()
	await RenderingServer.frame_post_draw
	var shot=get_viewport().get_texture().get_image()
	pending=false
	if shot==null or shot.is_empty():
		message("Could not capture the frame")
		return
	var stamp=Time.get_datetime_string_from_system(false,true).replace(":","-")
	saved_name="APEX  %s  %d.png"%[stamp,Time.get_ticks_msec()]
	worker=Thread.new()
	if worker.start(encode.bind(shot,folder.path_join(saved_name)),Thread.PRIORITY_LOW)!=OK:
		worker=null
		message("Could not start photo export")

func encode(frame:Image,path:String)->Error:
	# Keep a strong reference to the pixels for the entire asynchronous write.
	return frame.save_png(path)

func _process(dt):
	if worker and not worker.is_alive():
		var result=worker.wait_to_finish()
		worker=null
		if testing:print("Album export ",saved_name,"  ",result)
		message("Saved to Photos   /   "+saved_name if result==OK else "Could not save photo")
	if visible:
		remaining-=dt
		if remaining<=0.:hide()

func _exit_tree():
	if worker and worker.is_started():worker.wait_to_finish()

extends RefCounted
## Raw interleaved RGB straight to the encoder. There is no wall-clock capture
## or frame skipping, and only one uncompressed frame is needed at a time.
var child:Dictionary
var io:FileAccess
var dims:Vector2i
var sent:=0
var output:String

func open(movie:String,size:Vector2i,fps:int) -> bool:
	if not OS.has_feature("editor") or FileAccess.file_exists(movie):
		push_error("Use a new output directory in an editor build")
		return false
	dims=size
	output=movie
	var ff=OS.get_environment("APEX_FFMPEG")
	if not ff.is_absolute_path() or not FileAccess.file_exists(ff) or ff.get_file().to_lower() not in ["ffmpeg.exe","ffmpeg"]:
		push_error("APEX_FFMPEG must point to the local video encoder")
		return false
	var args=PackedStringArray(["-hide_banner","-nostdin","-n","-loglevel","error","-f","rawvideo",
		"-pix_fmt","rgb24","-s:v","%dx%d"%[size.x,size.y],"-r",str(fps),"-i","pipe:0",
		"-an","-vf","scale=in_range=pc:out_range=tv:out_color_matrix=bt709:flags=accurate_rnd+full_chroma_int,format=yuv420p",
		"-c:v","libx264","-preset","medium","-crf","14","-threads","9","-pix_fmt","yuv420p","-profile:v","high",
		"-g",str(fps*2),"-color_primaries","bt709","-colorspace","bt709","-color_trc","bt709",
		"-video_track_timescale","90000","-movflags","+faststart",output])
	child=OS.execute_with_pipe(ff,args,true)
	if not child.has("stdio"):
		push_error("Cannot start encoder")
		return false
	io=child.stdio
	print("Recording ",dims,"  ",fps," fps   process ",child.pid)
	return true

func send(img:Image) -> bool:
	if img.get_size()!=dims or not OS.is_process_running(child.pid):return false
	if img.get_format()!=Image.FORMAT_RGB8:img.convert(Image.FORMAT_RGB8)
	if not io.store_buffer(img.get_data()):return false
	sent+=1
	return true

func finish():
	io.close()
	var end=Time.get_ticks_msec()+90000
	while OS.is_process_running(child.pid) and Time.get_ticks_msec()<end:OS.delay_msec(30)
	var result=OS.get_process_exit_code(child.pid)
	if result>0 or not FileAccess.file_exists(output):
		push_error("Encoder failed %d"%result)
	child.stderr.close()
	child.clear()
	print("Output ",output,"  ",sent," frames  ",result)

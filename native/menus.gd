extends Control
## Live setup preview and session menus. Only Apply commits performance changes.
signal command(action:String)
signal preview(height:float,paint:int)
const Setup=preload("res://setup.gd")
const Circuit=preload("res://circuit.gd")
const Vehicle=preload("res://vehicle.gd")
const Timing=preload("res://timing.gd")
const Face=preload("res://assets/barlow.woff")
const Race=preload("res://assets/race.woff")
const Digits=preload("res://assets/digits.woff")
const ORANGE=Color("#ff5827")
const WHITE=Color("#fafbff")
const DIM=Color("#a3adbc")
const LIGHT=Color("#d4dbe4")
const BORDER=Color("#354150")
const INK=Color("#0c121bed")
const BUTTON=Color("#242d39")
var profile
var path
var trial_results:=[]
var handling_results:=[]
var handling:=false
var comparing:=false
const Trial=preload("res://performance.gd")
var opened:=""
var driving:=false
var tab:="Suspension"
var pause_tab:="Session"
var draft:Dictionary={}
var color_index:=0
var rim_index:=0
var graphic_index:=0
var events=preload("res://events.gd").new()
var heat
var table:=false
var pending_model:=0
var pending_mixed:=true
var working:={}
var pending_mode:=0
var tape_slot:=-1
var analysis
var saving:=false
var tape_message:=""
var replace_tape:=false
var pending_level:=1
var pending_grid:=4
var pending_laps:=2
var fit_rain:=true
var pending_course:=0
var pending_day:=0
var pending_wet:=false
var circuits=[]
var viewbar:HBoxContainer
var list:VBoxContainer
var holder:PanelContainer
var hp_label:Label
var apply:Button
var preferred:Control
var title:Label
var gear_values:={}
var preset_buttons:={}
var saved_panel:=false
var replace_slot:=-1
var saved_slot:=-1
var diagram
var hood_button:Button
var hood_open:=false
var rev_button:Button
var rev_rpm:=0.
var rev_cut:=false
var rev_boost:=0.

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()
	var gui_theme=Theme.new()
	gui_theme.default_font=Face
	gui_theme.default_font_size=17
	theme=gui_theme

func _draw():
	if opened!="":
		if opened=="pause" and pause_tab=="Cockpit":return
		if opened in ["pause","courses","results"]:
			draw_rect(Rect2(Vector2.ZERO,size),Color("#03070eaa"))
		else:
			for i in 96:
				draw_rect(Rect2(size.x-805.+i*9.,0,9.,size.y),Color(0.015,0.023,0.04,minf(.51,i*.006)))

func _notification(what):
	if what==NOTIFICATION_RESIZED and is_instance_valid(holder):place()

func style(bg:Color,radius:int=6,border:Color=Color.TRANSPARENT,margins:float=0.0) -> StyleBoxFlat:
	var b=StyleBoxFlat.new()
	b.bg_color=bg
	b.set_corner_radius_all(radius)
	b.border_color=border
	b.set_border_width_all(1 if border.a>0 else 0)
	if margins>0:
		b.content_margin_left=margins
		b.content_margin_right=margins
		b.content_margin_bottom=margins
		b.content_margin_top=margins
	return b

func add_row(parent:Control,sep:int=10) -> HBoxContainer:
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",sep)
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	return row

func add_list(parent:Control,sep:int=12) -> VBoxContainer:
	var col=VBoxContainer.new()
	col.add_theme_constant_override("separation",sep)
	parent.add_child(col)
	return col

func label(parent:Control,caption:String,px:int=17,color:Color=WHITE,font:Font=Face,expand=false) -> Label:
	var l=Label.new()
	l.text=caption
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if expand:l.size_flags_horizontal=SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func space(parent:Control,h:float=4.):
	var node=Control.new()
	node.custom_minimum_size.y=h
	parent.add_child(node)

func rule(parent:Control):
	var line=ColorRect.new()
	line.color=Color("#ffffff26")
	line.custom_minimum_size.y=1
	parent.add_child(line)

func button(parent:Control,caption:String,callback:Callable,active:bool=false,expand:bool=true,h:float=40.) -> Button:
	var b=Button.new()
	b.text=caption
	b.custom_minimum_size=Vector2(0,h)
	if expand:b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_color_override("font_color",WHITE if active else LIGHT)
	b.add_theme_stylebox_override("normal",style(ORANGE if active else BUTTON,6,Color("#ffffff16")))
	b.add_theme_stylebox_override("hover",style(Color("#ff733d") if active else Color("#384454"),6,Color("#ffffff40")))
	b.add_theme_stylebox_override("pressed",style(Color("#dd491e"),6))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,6,Color("#ffffffa5")))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func header(sub:String,heading:String):
	var row=add_row(list)
	var titles=add_list(row,1)
	titles.size_flags_horizontal=SIZE_EXPAND_FILL
	hp_label=label(titles,sub,15,ORANGE)
	title=label(titles,heading,34,WHITE,Race)
	var close=button(row,"×",func():command.emit("resume"),false,false,37.)
	close.custom_minimum_size.x=37.
	close.size_flags_vertical=SIZE_SHRINK_CENTER
	close.add_theme_font_size_override("font_size",25)
	close.tooltip_text="Close (Esc)"

func place():
	var left=size.x-holder.size.x-42 if opened=="garage" else (size.x-holder.size.x)*.5
	if opened=="pause" and pause_tab=="Cockpit":left=22.
	holder.position=Vector2(round(left),round((size.y-holder.size.y)*.5))
	if is_instance_valid(viewbar):
		viewbar.position=Vector2(42,size.y-81.)

func dismiss():
	analysis=null
	opened=""
	rev_rpm=0.
	hide()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	holder=null
	reset_cursor()

func reset_cursor():
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func issue(key:String):
	command.emit(key)

func change_table(flag:bool):
	table=flag
	build("Standings" if table else "Race")

func open(which:String,running:bool,mode:int=0):
	driving=running
	analysis=null
	saving=false
	replace_tape=false
	tape_message=""
	comparing=false
	saved_panel=false
	replace_slot=-1
	saved_slot=-1
	opened=which
	working.clear()
	pending_model=profile.model
	pending_mixed=profile.mixed
	draft=profile.tune.duplicate()
	color_index=profile.paint
	rim_index=profile.rims
	graphic_index=profile.graphics
	if which=="garage":hood_open=false
	if which=="pause":pause_tab="Session"
	if which=="courses":
		pending_mode=mode
		select_tape()
		pending_level=profile.race_level
		pending_laps=profile.race_laps
		pending_grid=profile.race_slot
		fit_rain=true
		pending_day=profile.daylight
		pending_wet=profile.wet
		pending_course=profile.course
		if circuits.is_empty():
			for id in Circuit.NAMES.size():circuits.append(Circuit.new(id))
	build()

func build(focus_caption:String=""):
	reset_cursor()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	preferred=null
	viewbar=null
	diagram=null
	gear_values.clear()
	preset_buttons.clear()
	show()
	queue_redraw()
	holder=PanelContainer.new()
	holder.custom_minimum_size.x=518. if opened=="garage" else 550.
	if analysis:holder.custom_minimum_size.x=1128.
	elif opened=="courses":holder.custom_minimum_size.x=1065.
	elif opened=="results":holder.custom_minimum_size.x=927.
	holder.add_theme_stylebox_override("panel",style(INK,14,Color("#ffffff29"),26.))
	add_child(holder)
	list=add_list(holder,10 if opened=="garage" else 15)
	if analysis:analysis.display(self)
	elif opened=="garage":garage()
	elif opened=="courses":events.setup(self)
	elif opened=="results":events.results(self)
	else:pause()
	holder.reset_size()
	place()
	holder.resized.connect(place)
	if not focus_caption.is_empty():
		for ctrl in holder.find_children("*","Button",true,false):
			if ctrl.text==focus_caption:
				preferred=ctrl
				break
	if preferred:focus_if_present.call_deferred(preferred)

func focus_if_present(control):
	if is_instance_valid(control) and control.is_inside_tree():control.grab_focus()

func build_slider(parent,low,high,step,current,change:Callable,caption):
	var track=HSlider.new()
	track.name=caption.replace(" ","_")
	track.min_value=low
	track.max_value=high
	track.step=step
	track.value=current
	track.editable=true
	track.size_flags_horizontal=SIZE_EXPAND_FILL
	track.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	track.custom_minimum_size=Vector2(126,23)
	for state in ["grabber_area","grabber_area_highlight"]:
		var fill=style(ORANGE,2)
		fill.content_margin_top=2.5
		fill.content_margin_bottom=2.5
		track.add_theme_stylebox_override(state,fill)
	var bg=style(Color("#3c4755"),2)
	bg.content_margin_top=2.5
	bg.content_margin_bottom=2.5
	track.add_theme_stylebox_override("slider",bg)
	track.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,5,Color("#ffffff67")))
	track.value_changed.connect(change)
	parent.add_child(track)
	return track

func refresh_specs():
	var drive="RWD" if draft.split==0 else "AWD"
	hp_label.text="%s    /    %d HP    /    %s    /    %d KG"%["4.8 V10" if draft.model else "2.6 TURBO",Setup.power(draft),drive,Setup.WEIGHT[draft.model]]
	var current=Setup.validated(draft)
	apply.text="Apply & restart" if driving and current!=profile.tune else "Apply setup"
	for key in gear_values:gear_values[key].text=gear_value(draft[key])
	for key in preset_buttons:
		var active=current==Setup.preset(draft.model,key)
		var b=preset_buttons[key]
		b.add_theme_stylebox_override("normal",style(ORANGE if active else BUTTON,6,Color("#ffffff16")))
		b.add_theme_stylebox_override("hover",style(Color("#ff733d") if active else Color("#384454"),6,Color("#ffffff40")))
	preview.emit(draft.height,color_index)
	if diagram:diagram.queue_redraw()

func gear_value(ratio) -> String:
	var speed=Setup.ENGINE_LIMIT[draft.model]*(TAU*.333)*.06/(draft.final_drive*ratio)
	return "%d %s     %.2f:1"%[profile.displayed_speed(speed),profile.unit_name(),ratio]

func hood_caption():
	return ("Close " if hood_open else "Open ")+("hatch" if draft.model else "hood")+"   ·   K"

func choose_car(id:int):
	if draft.model==id:return
	if heat and heat.team:return
	working[draft.model]={"tune":draft,"paint":color_index,"rims":rim_index,"graphics":graphic_index}
	var state=working[id] if working.has(id) else profile.garage(id)
	draft=state.tune.duplicate()
	pending_model=id
	color_index=state.paint
	rim_index=state.rims
	graphic_index=state.graphics
	hood_open=false
	saved_slot=-1
	replace_slot=-1
	build(Setup.NAMES[id])

func garage():
	header(Setup.TITLES[draft.model],"TUNING")
	if not comparing and not saved_panel:
		var pick=add_row(title.get_parent(),6)
		title.reparent(pick)
		title.add_theme_font_size_override("font_size",28)
		title.size_flags_horizontal=SIZE_EXPAND_FILL
		for id in Setup.NAMES.size():
			var choice=button(pick,Setup.NAMES[id],choose_car.bind(id),draft.model==id,false,33.)
			choice.custom_minimum_size.x=119
			if heat and heat.team and id!=draft.model:
				choice.disabled=true
				choice.tooltip_text="Each car has its own season. Change cars in Events."
	viewbar=add_row(self,8)
	button(viewbar,"View   ·   C",func():command.emit("camera"),false,false,40).custom_minimum_size.x=112
	hood_button=button(viewbar,hood_caption(),issue.bind("hood"),hood_open,false,40)
	hood_button.custom_minimum_size.x=145
	button(viewbar,"Turntable",func():command.emit("spin"),false,false,40).custom_minimum_size.x=106
	button(viewbar,"Full view   ·   H",func():command.emit("showcase"),false,false,40).custom_minimum_size.x=140
	rev_button=button(viewbar,"Rev   ·   W",func():command.emit("rev"),false,false,40)
	rev_button.custom_minimum_size.x=106
	rev_button.tooltip_text="Hold W or RT to rev in neutral. M switches sound on or off."
	button(viewbar,"Photos",func():command.emit("photos"),false,false,40).custom_minimum_size.x=92
	label(viewbar,"  Drag to orbit   /   Scroll to zoom   /   F12 to save",15,WHITE)
	viewbar.reset_size()
	if comparing:
		comparison()
		return
	var presets=add_row(list,4)
	button(presets,"My setups",toggle_setups,saved_panel,true,34)
	for key in Setup.PRESETS:
		var b=button(presets,key,choose_preset.bind(key),draft==Setup.preset(draft.model,key),false,34)
		preset_buttons[key]=b
		b.custom_minimum_size.x=92 if key=="Qualifying" else 63
		b.add_theme_font_size_override("font_size",15)
	diagram=preload("res://tuning_display.gd").new()
	diagram.menu=self
	add_child(diagram)
	if saved_panel:
		setup_library()
		preview.emit(draft.height,color_index)
		return
	var tabs=add_row(list,6)
	for key in Setup.PAGES:
		var b=button(tabs,key,select_tab.bind(key),tab==key,true,40)
		b.add_theme_font_size_override("font_size",15)
		if key==tab:preferred=b
	rule(list)
	var settings=add_list(list,6 if tab=="Alignment" else 13)
	for row in Setup.rows(draft.model,tab):
		var key:String=row[0]
		if row[6] is Array:
			var rc=add_row(settings,5)
			label(rc,row[1],17,LIGHT,Face,true)
			for i in row[6].size():
				var b=button(rc,row[6][i],select_value.bind(key,i,row[6][i]),int(draft[key])==i,false,34)
				b.custom_minimum_size.x=77.
		else:
			var col=add_list(settings,1)
			var rc=add_row(col)
			label(rc,row[1],17,LIGHT,Face,true)
			var value=label(rc,format_value(row,draft[key]),17,WHITE,Digits)
			if key.begins_with("gear"):gear_values[key]=value
			var control=build_slider(col,row[2],row[3],row[4],draft[key],slide.bind(row,value),key)
			if key=="steering_angle":
				control.tooltip_text="Maximum front steering angle at low speed. The range narrows as speed rises."
			if key=="incidence" and draft.wing==0:
				value.text="GT wing only"
				if control:control.editable=false
	if tab=="Aero":
		var help=label(list,"Attack adds dive planes to the front lip. More GT wing angle adds rear grip and drag at speed.",16,DIM)
		help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rule(list)
	var wheels=add_row(list,7)
	label(wheels,"Wheels",16,LIGHT,Face,true)
	for j in Vehicle.RIMS.size():
		var b=button(wheels,(Vehicle.V_RIMS if draft.model else Vehicle.RIMS)[j],choose_rims.bind(j),j==rim_index,false,31)
		b.add_theme_font_size_override("font_size",14)
		b.custom_minimum_size.x=101 if j==1 else 91
	var vinyl=add_row(list,7)
	label(vinyl,"Graphics",16,LIGHT,Face,true)
	for j in Vehicle.GRAPHICS.size():
		var b=button(vinyl,(Vehicle.V_GRAPHICS if draft.model else Vehicle.GRAPHICS)[j],choose_graphics.bind(j),j==graphic_index,false,31)
		b.add_theme_font_size_override("font_size",14)
		b.custom_minimum_size.x=95
	var colors=add_row(list,9)
	label(colors,Vehicle.color_name(draft.model,color_index),16,LIGHT,Face,true)
	for i in Vehicle.COLORS.size():
		var b=button(colors,"",choose_color.bind(i),false,false,30)
		b.tooltip_text=Vehicle.color_name(draft.model,i)
		b.custom_minimum_size.x=31
		var swatch=style(Vehicle.pigment(draft.model,i),15,WHITE if color_index==i else Color("#ffffff55"))
		swatch.set_border_width_all(3 if color_index==i else 1)
		b.add_theme_stylebox_override("normal",swatch)
		b.add_theme_stylebox_override("hover",style(Vehicle.pigment(draft.model,i).lightened(.14),15,ORANGE))
		b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,15,ORANGE))
	var footer=add_row(list)
	button(footer,"Cancel",func():command.emit("resume"),false,true,48)
	button(footer,"Test setup",compare_setup,false,true,48)
	apply=button(footer,"Apply setup",apply_setup,true,true,48)
	refresh_specs()

func compare_setup():
	handling=false
	handling_results=[]
	trial_results=[Trial.evaluate(path,Setup.preset(draft.model),profile.wet),Trial.evaluate(path,draft,profile.wet)]
	comparing=true
	build()

func back_to_tuning():
	comparing=false
	build("Test setup")

func comparison():
	hp_label.text=Setup.TITLES[draft.model]+"    /    "+("WET TRACK" if profile.wet else "DRY TRACK")
	title.text="SETUP TEST"
	var tabs=add_row(list,6)
	button(tabs,"Acceleration & braking",choose_trial.bind(false),not handling,true,39)
	button(tabs,"Handling",choose_trial.bind(true),handling,true,39)
	if handling:
		handling_report()
		return
	rule(list)
	var note=label(list,"Both cars shift automatically. The two brake runs begin\nwith disc temperatures of 46°C and 600°C.",16,LIGHT)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var h=add_row(list)
	label(h,"STRAIGHT-LINE TEST",14,DIM,Face,true)
	for caption in ["FACTORY","PREVIEW"]:
		var l=label(h,caption,14,ORANGE if caption=="PREVIEW" else DIM)
		l.custom_minimum_size.x=115
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	rule(list)
	var imperial=profile.units==1
	var metrics=[["Power","hp"],["0 – 30 mph","mph30"] if imperial else ["0 – 60 mph","mph60"],["0 – 60 mph","mph60"] if imperial else ["0 – 100 km/h","kph100"],["656 ft time" if imperial else "200 m time","sprint"],["656 ft speed" if imperial else "200 m speed","trap"],["60 – 0 mph" if imperial else "100 – 0 km/h","stop60" if imperial else "stop100"],["Same stop at 600°C","stop_hot60" if imperial else "stop_hot"]]
	for row in metrics:
		var line=add_row(list)
		label(line,row[0],17,LIGHT,Face,true)
		var key=row[1]
		var reference=0.
		for j in 2:
			var v=Setup.power(draft if j else Setup.preset(draft.model)) if key=="hp" else trial_results[j][key]
			var caption="%.3f s"%v
			if key=="hp":caption="%d HP"%v
			if key=="trap":caption="%d %s"%[profile.displayed_speed(v),profile.unit_name()]
			if key.begins_with("stop"):caption="%.1f ft"%(v*3.28084) if imperial else "%.1f m"%v
			if not v:caption="—"
			var color=WHITE if j else DIM
			if j==1 and v and reference and absf(v-reference)>.005 and key!="hp":
				var better=v>reference if key=="trap" else v<reference
				color=Color("#88ecaf") if better else Color("#ff9665")
			var stat=label(line,caption,17,color,Digits)
			stat.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			stat.custom_minimum_size.x=115.
			reference=v
	rule(list)
	label(list,"The test leaves your lap and records unchanged.",15,DIM)
	comparison_buttons()

func choose_trial(cornering:bool):
	handling=cornering
	if handling and handling_results.is_empty():
		var test=preload("res://handling_trial.gd")
		handling_results=[test.evaluate(Setup.preset(draft.model),profile.wet),test.evaluate(draft,profile.wet)]
	build("Handling" if handling else "Acceleration & braking")

func handling_report():
	var units=profile.units
	var sweep="%d %s"%[profile.displayed_speed(96.),profile.unit_name()]
	var impact="%d %s"%[profile.displayed_speed(62.),profile.unit_name()]
	var size_="1.89 in" if units else "48 mm"
	var intro=label(list,"Steering builds over four seconds near %s.\nA second run crosses a %s kerb at %s."%[sweep,size_,impact],16,LIGHT)
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var graph=preload("res://handling_plot.gd").new()
	graph.records=handling_results
	graph.units=units
	list.add_child(graph)
	var row=add_row(list)
	label(row,"Hover to inspect",15,DIM,Face,true)
	for j in 2:
		var entry=label(row,"PREVIEW" if j else "FACTORY",14,ORANGE if j else Color("#96defc"))
		entry.custom_minimum_size.x=112
		entry.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	rule(list)
	for field in [["Max. sustained grip","grip"],["Body roll at 0.4 g","roll"],["Steer angle at 0.4 g","steer"],
			["Peak compression","travel"],["Peak wheel load","force"],["Below 10% load","light"],["Settled within ±3 mm" if not units else "Settled within ±0.12 in","settle"]]:
		var line=add_row(list)
		label(line,field[0],17,LIGHT,Face,true)
		for i in 2:
			var datum=handling_results[i][field[1]]
			var value=""
			match field[1]:
				"grip":value="%.3f g"%datum
				"roll","steer":value="%.2f°"%datum if datum>.0 else "—"
				"travel":value="%.2f in"%(datum*39.37) if units else "%.1f mm"%(datum*1000.)
				"force":value="%d lbf"%roundi(datum*.22481) if units else "%.2f kN"%(datum*.001)
				_:value="%d ms"%roundi(datum*1000.)
			var item=label(line,value,17,WHITE if i else DIM,Digits)
			item.custom_minimum_size.x=112
			item.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	rule(list)
	var note=label(list,"Grip uses a 0.25 s average. Kerb readings come from the\nright front wheel. Your live lap stays paused.",15,DIM)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	comparison_buttons()

func comparison_buttons():
	var footer=add_row(list)
	preferred=button(footer,"Back to tuning",back_to_tuning,false,true,47)
	var changed=driving and Setup.validated(draft)!=profile.tune
	button(footer,"Apply & restart" if changed else "Apply setup",apply_setup,true,true,47)

func toggle_setups():
	saved_panel=not saved_panel
	replace_slot=-1
	saved_slot=-1
	build("My setups")

func setup_library():
	hp_label.text=Setup.TITLES[draft.model]+"    /    %d HP    /    %s"%[Setup.power(draft),Vehicle.color_name(draft.model,color_index).to_upper()]
	title.text="MY SETUPS"
	rule(list)
	var help=label(list,"Each slot saves the tune, paint, wheels and graphics. Load a slot to preview or change it.",16,LIGHT)
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for i in 3:
		var slot=profile.garage(draft.model).slots[i]
		var caption="Setup "+["A","B","C"][i]
		rule(list)
		var row=add_row(list)
		var details=add_list(row,4)
		details.size_flags_horizontal=SIZE_EXPAND_FILL
		label(details,caption+("    /    Saved" if saved_slot==i else ""),21,ORANGE if saved_slot==i else WHITE,Race)
		if slot:
			var t=slot.tune
			label(details,"%d HP   ·   %s   ·   %s"%[Setup.power(t),["Street","Sport","Slick","Rain"][t.compound],Vehicle.color_name(draft.model,slot.paint)],15,LIGHT)
			label(details,"%d mm   ·   %d N/mm   ·   %s"%[t.height,t.spring,"AWD" if t.split else "RWD"],14,DIM)
			var load_button=button(row,"Load",load_slot.bind(i),false,false,37)
			load_button.custom_minimum_size.x=72
			load_button.size_flags_vertical=SIZE_SHRINK_CENTER
		else:label(details,"Empty",15,DIM)
		var save_button=button(row,"Replace?" if replace_slot==i else ("Overwrite" if slot else "Save here"),save_slot.bind(i),replace_slot==i,false,37)
		save_button.custom_minimum_size.x=99
		save_button.size_flags_vertical=SIZE_SHRINK_CENTER
		if not preferred or replace_slot==i or saved_slot==i:preferred=save_button
	rule(list)
	button(list,"Back to tuning",toggle_setups,true,true,46)

func load_slot(i:int):
	var saved=profile.garage(draft.model).slots[i]
	draft=saved.tune.duplicate()
	color_index=saved.paint
	rim_index=saved.get("rims",0)
	graphic_index=saved.get("graphics",0)
	saved_panel=false
	replace_slot=-1
	build()

func save_slot(i:int):
	saved_slot=-1
	if profile.garage(draft.model).slots[i] and replace_slot!=i:
		replace_slot=i
	else:
		profile.store_setup(i,draft,color_index,rim_index,graphic_index)
		replace_slot=-1
		saved_slot=i
	build()

func format_value(row:Array,value) -> String:
	if row[0]=="steering_angle":
		var metric=profile.units==0
		var at_speed=preload("res://simulation.gd").player_steer((100./3.6 if metric else 26.8224),1.,value,profile.wet)
		return "%d°   /   %.1f° at %s"%[roundi(value),rad_to_deg(at_speed),"100 km/h" if metric else "60 mph"]
	var formatted=str(roundi(value)) if row[4]>=1 else ("%.1f"%value if row[4]==.1 else "%.2f"%value)
	return formatted+("" if row[6] in [":1","°"] else " ")+row[6]

func slide(value,row:Array,out:Label):
	draft[row[0]]=roundi(value) if row[4]>=1 else value
	out.text=format_value(row,value)
	refresh_specs()

func choose_preset(key:String):
	saved_panel=false
	draft=Setup.preset(draft.model,key)
	build(key)

func select_tab(key:String):
	tab=key
	build(key)

func select_value(key:String,val:int,caption:String):
	draft[key]=val
	build(caption)

func choose_color(i:int):
	color_index=i
	build()

func choose_rims(i:int):
	rim_index=i
	build((Vehicle.V_RIMS if draft.model else Vehicle.RIMS)[i])

func choose_graphics(i:int):
	graphic_index=i
	build((Vehicle.V_GRAPHICS if draft.model else Vehicle.GRAPHICS)[i])

func apply_setup():
	var changed=Setup.validated(draft)!=profile.tune
	profile.select_car(draft.model)
	profile.tune=Setup.validated(draft)
	profile.paint=color_index
	profile.rims=rim_index
	profile.graphics=graphic_index
	profile.save()
	command.emit("setup" if changed else "paint")

func choose_race(key:String,index:int,caption:String):
	match key:
		"mode":
			pending_mode=index
			if index==3:select_tape()
		"model":pending_model=index
		"field":pending_mixed=bool(index)
		"level":pending_level=index
		"grid":pending_grid=index
		"laps":pending_laps=index+1
		"tire":fit_rain=bool(index)
	build(caption)

func select_tape():
	profile.library.refresh()
	tape_slot=-1
	replace_tape=false
	tape_message=""
	for i in profile.library.COUNT:
		var card=profile.library.slots[i]
		if saving:
			if not card:
				tape_slot=i
				return
		elif card and not card.has("unavailable") and (tape_slot<0 or (heat and heat.saved==i)):
			tape_slot=i
	if saving and tape_slot<0:tape_slot=0

func choose_tape(i:int):
	tape_slot=i
	replace_tape=false
	tape_message=""
	build()

func film_picker(on:bool):
	saving=on
	if on:select_tape()
	build()

func write_tape():
	if not saving or tape_slot<0 or not heat or heat.archive:return
	if profile.library.slots[tape_slot] and not replace_tape:
		replace_tape=true
		build()
		return
	if not profile.library.save(tape_slot,heat,profile.daylight):
		tape_message="Save failed. Check free space and try again."
		replace_tape=false
		build()
		return
	film_picker(false)

func choose_course(i:int):
	pending_course=i
	build()

func change_route_option(water:bool,i:int,caption:String):
	if water:pending_wet=bool(i)
	else:pending_day=i
	build(caption)

func pause():
	var mode="TIME TRIAL"
	if heat:mode="APEX CUP   /   R%d"%(heat.heat+1) if heat.team else "QUICK RACE"
	header(path.label+"    /    "+("WET" if profile.wet else "DRY")+" "+mode,"PAUSED")
	var tabs=add_row(list,6)
	for key in (["Session","Settings","Cockpit","Controls"] if heat else ["Session","Settings","Cockpit","Controls","Laps"]):
		button(tabs,key,set_pause_tab.bind(key),key==pause_tab)
	rule(list)
	match pause_tab:
		"Settings":
			settings_page()
		"Controls":
			controls_page()
		"Cockpit":
			seat_options()
		"Laps":
			laps_page()
		_ when heat!=null:
			events.session(self)
		_:
			var records=add_row(list)
			var a=add_list(records,5)
			var b=add_list(records,5)
			for col in [a,b]:col.size_flags_horizontal=SIZE_EXPAND_FILL
			label(a,"PERSONAL BEST",14,DIM)
			label(b,"TOP SPEED",14,DIM)
			label(a,Timing.clock(profile.best) if profile.best>0 else "--:--.---",29,WHITE,Digits)
			label(b,"%d %s"%[profile.displayed_speed(profile.peak),profile.unit_name()],29,WHITE,Digits)
			rule(list)
			var car=add_row(list)
			label(car,Setup.TITLES[profile.model],20,WHITE,Race,true)
			label(car,"%d HP    /    %d KG    /    %s"%[Setup.power(profile.tune),Setup.WEIGHT[profile.model],"AWD" if profile.tune.split else "RWD"],15,LIGHT)
			var options=add_row(list)
			button(options,"Car tuning   ·   T",func():command.emit("tune"))
			button(options,"Restart run   ·   R",func():command.emit("reset"))
			var views=add_row(list)
			button(views,"Choose track   ·   B",func():command.emit("courses"))
			button(views,"Photo mode   ·   O",func():command.emit("photo"))
			var surface=add_row(list)
			label(surface,"Surface    /    "+("Wet" if profile.wet else "Dry"),16,LIGHT,Face,true)
			button(surface,"Start a dry run" if profile.wet else "Start a wet run",func():command.emit("surface"),false,false,37).custom_minimum_size.x=222.
			button(list,"Race against five drivers   ·   J",issue.bind("race"))
			var info=label(list,"Drive a full lap to record a ghost. Stay inside track limits.\nPress V for suspension and tire telemetry.",16,DIM)
			info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rule(list)
	var footer=add_row(list)
	button(footer,"Exit game",func():command.emit("quit"),false,false,47).custom_minimum_size.x=152
	preferred=button(footer,"Resume",func():command.emit("resume"),true,true,47)

func set_pause_tab(key):
	if key=="Cockpit" or pause_tab=="Cockpit":issue("seat_view")
	pause_tab=key
	build(key)

func seat_options():
	label(list,"DRIVER POSITION    /    LIVE PREVIEW",15,ORANGE,Race)
	for row in profile.SEAT:
		var group=add_row(list,8)
		label(group,row[0],16,LIGHT).custom_minimum_size.x=161.
		var value=label(group,str(profile.seat[row[1]])+row[5],15,WHITE,Digits)
		value.custom_minimum_size.x=79.
		build_slider(group,row[2],row[3],1,profile.seat[row[1]],move_seat.bind(row,value),row[0])
	var instruments=add_row(list,6)
	label(instruments,"Instruments",16,LIGHT,Face,true)
	for i in 2:
		var option=["Dash + HUD","Dash only"][i]
		button(instruments,option,pick_cluster.bind(i),profile.seat.instruments==i,false,35).custom_minimum_size.x=118
	rule(list)
	label(list,"Drag or use the right stick to look around while driving.\nRelease to centre your view.",16,DIM)
	var tools=add_row(list,10)
	button(tools,"Restore defaults",factory_view)
	button(tools,"Drive in cockpit",use_interior)

func pick_cluster(option:int):
	profile.seat.instruments=option
	profile.dirty=true
	build(["Dash + HUD","Dash only"][option])

func move_seat(v,row,out):
	profile.seat[row[1]]=roundi(v)
	profile.dirty=true
	out.text=str(roundi(v))+row[5]

func factory_view():
	profile.seat.merge(profile.default_seat(profile.model),true)
	profile.dirty=true
	build("Restore defaults")

func use_interior():
	profile.camera=3
	profile.dirty=true
	issue("seat_view")
	issue("resume")

func settings_page():
	for setting in [["volume","Master volume"],["turbo_volume","Turbo and valve"]]:
		var audio_row=add_row(list)
		label(audio_row,setting[1],17,LIGHT).custom_minimum_size.x=178
		var gain=profile.get(setting[0])
		var val=label(audio_row,str(roundi(gain*100))+"%",16,WHITE,Digits)
		val.custom_minimum_size.x=63
		build_slider(audio_row,0.,1.,.01,gain,set_volume.bind(val,setting[0]),setting[1])
	for item in [["muted","Sound",["On","Off"]],["units","Speed units",["km/h","mph"]],["quality","Graphics",["Light","High","Ultra"]],["resolution","3D scale",["70%","85%","100%","125%"]],["daylight","Lighting",["Day","Sunset","Dusk"]],["rain","Rain on wet tracks",["Off","On"]],["ghost_on","Best-lap ghost",["Off","On"]],["line_on","Driving guide",["Off","On"]]]:
		var row=add_row(list,5)
		label(row,item[1],17,LIGHT,Face,true)
		for i in item[2].size():
			var b=button(row,item[2][i],select_option.bind(item[0],i),int(profile.get(item[0]))==i,false,34)
			b.custom_minimum_size.x=82
			if item[0]=="resolution":
				b.tooltip_text=["Upscale from 70% for higher frame rates","Upscale from 85% for more headroom","Native resolution","Render above native resolution for finer details"][i]
	button(list,"Toggle full screen   ·   F11",func():command.emit("fullscreen"))

func set_volume(v,out,field:String):
	profile.set(field,v)
	profile.dirty=true
	out.text=str(roundi(v*100))+"%"

func select_option(key,i):
	if key in ["units","quality","daylight","resolution"]:profile.set(key,i)
	else:profile.set(key,bool(i))
	profile.save()
	command.emit("settings")
	build("Settings")

func controls_page():
	var rows=add_list(list,8)
	for pair in [
		["Accelerate","W   /   ↑   /   RT"],["Brake, hold to reverse","S   /   ↓   /   LT"],
		["Steer","A  D   /   ←  →   /   Left stick"],["Handbrake","Space   /   A"],
		["Manual shift down / up","Q  E   /   LB  RB"],["Change camera","C   /   Y"],
		["Look back","Shift   /   Press right stick"],["Orbit or look around","Drag   /   Right stick"],
		["Recover / restart","F   /   R"],["Tuning / telemetry","T   /   V"],
		["Ghost / driving guide","G   /   L"],["Lighting / hide HUD","N   /   H"],
		["Sound / full screen / FPS","M   /   F11   /   F3"],["Photo mode / save","O   /   F12"],["Events / quick race","B   /   J"],["Pause","Esc   /   Start"]]:
		var row=add_row(rows)
		label(row,pair[0],16,LIGHT,Face,true)
		label(row,pair[1],16,WHITE)

func show_analysis():
	analysis=preload("res://lap_data.gd").new(path,profile,heat)
	if not analysis.a:
		analysis=null
		return
	build()

func close_analysis():
	analysis=null
	build("Lap analysis")

func laps_page():
	var rows=add_list(list,8)
	if profile.best>0:
		label(rows,("WET" if profile.wet else "DRY")+" BEST    /    "+Timing.clock(profile.best),18,ORANGE,Digits)
		var split=add_row(rows)
		for j in 3:label(split,"S%d  %s"%[j+1,Timing.clock(profile.best_sectors[j])],14,WHITE,Digits,true)
		var tools=add_row(rows)
		if profile.has_replay():
			button(tools,"Watch best lap",func():command.emit("review"),true)
			button(tools,"Lap analysis",show_analysis)
		button(tools,"Load best-lap setup",recall_best)
		space(rows)
	label(rows,"THIS SESSION",14,DIM)
	if profile.laps.is_empty():label(rows,"Finish a lap to see your time here.",16,LIGHT)
	for i in mini(6,profile.laps.size()):
		var lap=profile.laps[i]
		var row=add_row(rows)
		label(row,Timing.clock(lap.time),17,WHITE if lap.valid else DIM,Digits,true)
		label(row,str(Setup.power(lap.setup))+" HP" if lap.valid else "INVALID",14,LIGHT)
		var speed=label(row,"%d %s"%[profile.displayed_speed(lap.peak),profile.unit_name()],15,LIGHT,Digits)
		speed.custom_minimum_size.x=109.
		speed.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func recall_best():
	opened="garage"
	comparing=false
	saved_panel=false
	draft=profile.best_setup.duplicate()
	color_index=profile.paint
	build()
	command.emit("garage_restored")

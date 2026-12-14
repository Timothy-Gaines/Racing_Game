extends RefCounted
## Race setup, live classification and season standings. Reuse the menu's
## focusable controls so all choices work with a keyboard, pad and pointer.
const Heat=preload("res://heat.gd")
const Cup=preload("res://cup.gd")
const Timing=preload("res://timing.gd")
const Colors=preload("res://race_hud.gd")
const MODES=["Time trial","Quick race","APEX Cup","Replays"]
const LIGHT=["Daylight","Sunset","Dusk"]
const RUBBER=["Street","Sport","Slick","Rain"]
const MINT=Color("#83efad")
const RED=Color("#ff9986")
const PAPER=Color("#f8f9fd")
const MUTED=Color("#adbbcd")
const LINE=Color("#26313f")

func selector(m,row,key:String,items:Array,selected:int):
	for i in items.size():
		var caption=str(items[i])
		m.button(row,caption,m.choose_race.bind(key,i,caption),i==selected)

func setup(m):
	var mode=m.pending_mode
	m.header("APEX    /    EVENTS",["CHOOSE A TRACK","SET UP A RACE","APEX CUP","SAVED RACES"][mode])
	selector(m,m.add_row(m.list,9),"mode",MODES,mode)
	if mode==3:
		library(m)
		return
	var cars=m.add_row(m.list,9)
	m.label(cars,"Your car",17,m.LIGHT).custom_minimum_size.x=86.
	selector(m,cars,"model",m.Setup.NAMES,m.pending_model)
	var current=m.profile.garage(m.pending_model)
	if mode:
		m.label(cars,"     Field",17,m.LIGHT).custom_minimum_size.x=94.
		var series=current.cups[m.pending_level]
		if mode==2 and series.history and not series.complete():
			m.label(cars,("Mixed" if series.mixed else "One make")+"   /   Season in progress",16,MUTED, m.Face,true)
		else:selector(m,cars,"field",["One make","Mixed"],int(m.pending_mixed))
	else:
		var t=current.tune
		m.label(cars,"    %d HP    /    %s    /    %d KG"%[m.Setup.power(t),"AWD" if t.split else "RWD",m.Setup.WEIGHT[m.pending_model]],16,MUTED)
	if mode==2:
		cup_setup(m)
		return
	var row=m.add_row(m.list,16)
	for circuit in m.circuits:
		var card=preload("res://course_card.gd").new()
		card.setup(circuit,m.profile.units,m.pending_course==circuit.course)
		card.pressed.connect(m.choose_course.bind(circuit.course))
		row.add_child(card)
		if card.selected:m.preferred=card
	var selectors=m.add_row(m.list,9)
	m.label(selectors,"Surface",17,m.LIGHT).custom_minimum_size.x=86.
	for i in 2:
		var name_=["Dry","Wet"][i]
		m.button(selectors,name_,m.change_route_option.bind(true,i,name_),m.pending_wet==bool(i))
	m.label(selectors,"     Lighting",17,m.LIGHT).custom_minimum_size.x=107.
	for i in 3:
		var name_=LIGHT[i]
		m.button(selectors,name_,m.change_route_option.bind(false,i,name_),m.pending_day==i)
	if mode==1:
		var distance=m.add_row(m.list,9)
		m.label(distance,"Opponents",17,m.LIGHT).custom_minimum_size.x=86.
		selector(m,distance,"level",Heat.LEVELS,m.pending_level)
		m.label(distance,"     Laps",17,m.LIGHT).custom_minimum_size.x=94.
		selector(m,distance,"laps",["1","2","3","4","5"],m.pending_laps-1)
		var grid=m.add_row(m.list,9)
		m.label(grid,"Your grid",17,m.LIGHT).custom_minimum_size.x=86.
		selector(m,grid,"grid",["P1","P2","P3","P4","P5","P6"],m.pending_grid)
	m.rule(m.list)
	var footer=m.add_row(m.list,11)
	var info=m.add_list(footer,6)
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var status="Start a new event to leave this race." if m.heat and m.heat.phase!=Heat.FLAG else ("Starting a new run ends your current lap." if m.driving and not m.heat else "Each track keeps separate dry and wet records.")
	if mode==1:
		status="Six cars    /    %s    /    %s"%[Heat.LEVELS[m.pending_level],distance_text(m,m.pending_laps,m.pending_course)]
		if m.heat and m.heat.team and m.heat.phase!=Heat.FLAG:status="Your unfinished Cup round will restart from the grid."
	m.label(info,status,16,m.DIM)
	if mode==1:
		m.label(info,"Race times are separate from time trials.",16,m.LIGHT)
		tyres(m,footer,m.pending_wet)
	else:m.label(info,"Rain tires are recommended." if m.pending_wet else "Set a clean lap to record your ghost.",16,m.LIGHT)
	back(m,footer)
	m.apply=m.button(footer,"Start time trial" if mode==0 else "Go to grid",m.issue.bind("load_course"),true,false,50.)
	m.apply.custom_minimum_size.x=188.

func distance_text(m,laps:int,venue:int):
	var km=m.circuits[venue].length*float(laps)*.001
	return "%.2f mi"%(km*.6213712) if m.profile.units else "%.2f km"%km

func back(m,footer):
	var title="Results" if m.heat and m.heat.phase==Heat.FLAG else "Cancel"
	m.button(footer,title,m.issue.bind("resume"),false,false,50).custom_minimum_size.x=120.

func tyres(m,footer,water):
	var tire=RUBBER[m.profile.garage(m.pending_model).tune.compound]
	if water and tire!="Rain":
		var caption="Rain tires" if m.fit_rain else tire+" tires"
		var item=m.button(footer,caption,m.choose_race.bind("tire",int(not m.fit_rain),"Rain tires" if not m.fit_rain else tire+" tires"),false,false,50)
		item.custom_minimum_size.x=152.
		item.tooltip_text="Switch between your saved compound and rain tires for this race only."
		item.add_theme_color_override("font_color",MINT if m.fit_rain else RED)
	else:
		var label=m.label(footer,"  "+tire+" tires   ",16,RED if not water and tire=="Rain" else m.DIM)
		label.tooltip_text="Change your car’s setup in Tuning."

func cup_setup(m):
	var season=m.profile.garage(m.pending_model).cups[m.pending_level]
	var round_index=season.history.size()
	var next=0 if season.complete() else round_index
	var spec=Cup.SERIES[next]
	var tier=m.add_row(m.list,9)
	m.label(tier,"Difficulty",17,m.LIGHT).custom_minimum_size.x=97.
	selector(m,tier,"level",Heat.LEVELS,m.pending_level)
	m.label(tier,"    %d titles    /    %d seasons"%[season.titles,season.seasons],16,MUTED,m.Digits).custom_minimum_size.x=250
	m.rule(m.list)
	var content=m.add_row(m.list,26)
	var left=m.add_list(content,10)
	var right=m.add_list(content,13)
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	m.label(left,"CALENDAR",17,m.ORANGE,m.Race)
	m.label(right,"FINAL STANDINGS" if season.complete() else "STANDINGS",17,m.ORANGE,m.Race)
	for j in Cup.SERIES.size():
		var leg=Cup.SERIES[j]
		var active=j==next and not season.complete()
		var card=PanelContainer.new()
		card.add_theme_stylebox_override("panel",m.style(Color("#1c2734") if active else Color("#101924"),6,m.ORANGE if active else LINE,10.))
		left.add_child(card)
		var line=m.add_row(card,12)
		m.label(line,"%02d"%(j+1),22,m.ORANGE if active else m.DIM,m.Digits).custom_minimum_size.x=33
		var details=m.add_list(line,2)
		details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		m.label(details,leg.title,18,PAPER,m.Race)
		var sub="%s   /   %s   /   %d lap%s"%[LIGHT[leg.day],"Wet" if leg.wet else "Dry",leg.laps,"s" if leg.laps!=1 else ""]
		m.label(details,sub,15,MUTED)
		var status="NEXT" if active else ""
		if j<round_index:status="P%d"%(season.history[j].find(0)+1)
		m.label(line,status,15,m.ORANGE if active else PAPER,m.Digits).custom_minimum_size.x=48.
	championship(m,right,season,true)
	m.rule(m.list)
	var footer=m.add_row(m.list,11)
	var info=m.add_list(footer,4)
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var result="P%d on the grid   /   %s"%[season.next_grid()+1,m.Circuit.SHORT[spec.track]]
	if season.complete():
		result="Cup champion" if season.ranking[0]==0 else "Season complete   /   P%d"%season.place[0]
	m.label(info,result,18,MINT if season.complete() else PAPER,m.Race)
	m.label(info,"Saved per car and difficulty.",16,MUTED)
	tyres(m,footer,spec.wet)
	back(m,footer)
	m.apply=m.button(footer,"New season" if season.complete() else "Start round  %02d"%(next+1),m.issue.bind("load_course"),true,false,50.)
	m.apply.custom_minimum_size.x=194.
	m.preferred=m.apply

func race_spec(m):
	if m.pending_mode==0:return {}
	m.profile.race_level=m.pending_level
	m.profile.mixed=m.pending_mixed
	var config={"mixed":m.pending_mixed,"skill":m.pending_level,"round":0,"slot":m.pending_grid,"laps":m.pending_laps,"cup":m.pending_mode==2,"fit_rain":m.fit_rain}
	if config.cup:
		var season=m.profile.garage(m.pending_model).cups[m.pending_level]
		if season.complete():season.clear()
		if season.history:config.mixed=season.mixed
		config.round=season.history.size()
		config.slot=season.next_grid()
		config.order=season.next_field()
		var plan=Cup.SERIES[config.round]
		config.laps=plan.laps
		m.pending_course=plan.track
		m.pending_wet=plan.wet
		m.pending_day=plan.day
	else:
		m.profile.race_slot=m.pending_grid
		m.profile.race_laps=m.pending_laps
	return config

func cell(m,row,value:String,width:float,color:Color=MUTED,px:int=16,numeric=true,right=true,fill=false):
	var box=m.label(row,value,px,color,m.Digits if numeric else m.Face,fill)
	box.custom_minimum_size.x=width
	if right:box.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	return box

func person(m,row,id:int,position:int,small=false):
	var accent=Color(Colors.COLORS[id])
	cell(m,row,"P%d"%position,33,PAPER,17,true,false)
	var strip=ColorRect.new()
	strip.color=accent
	strip.custom_minimum_size.x=4.
	row.add_child(strip)
	cell(m,row,"%02d"%Heat.NUMBERS[id],27,accent,16,true,false)
	var picture=m.opened=="results" and m.heat and m.heat.showcase
	var caption=m.heat.driver_name(id) if picture else Heat.NAMES[id]
	if not small and m.heat and m.heat.mixed:
		caption+="    /    "+("V10" if m.heat.cars[id].model else "K34")
	cell(m,row,caption,77 if small else 125,m.ORANGE if id==(1 if picture else 0) else PAPER,18,false,false,true)

func championship(m,parent,season,small=false):
	var leg_count=season.history.size()
	var top=m.add_row(parent,7)
	cell(m,top,"DRIVER",128,MUTED,14,false,false,true)
	for k in Cup.SERIES.size():cell(m,top,"R%d"%(k+1),29 if small else 78,MUTED,14,false)
	cell(m,top,"PTS",53 if small else 106,MUTED,14,false)
	for id in season.ranking:
		var row=m.add_row(parent,7)
		if not small:row.custom_minimum_size.y=31
		person(m,row,id,season.place[id],small)
		for k in Cup.SERIES.size():
			var s="–"
			if k<leg_count:s="%d"%Cup.POINTS[season.history[k].find(id)]
			cell(m,row,s,29 if small else 78,MUTED,15)
		cell(m,row,str(season.points[id]),53 if small else 106,MINT if id==0 else PAPER,19)
	m.rule(parent)
	m.label(parent,"Points    /    12  ·  9  ·  7  ·  5  ·  3  ·  1",15,MUTED)
	m.label(parent,"The next starting grid reverses the finishing order." if small else "Ties go to more wins, then stronger placings, then the latest finish.",15,MUTED)

func race_grid(m):
	var field=m.heat
	var best=INF
	for e in field.order:
		if e.best>.0:best=minf(best,e.best)
	var headings=m.add_row(m.list,12)
	cell(m,headings,"DRIVER",175,MUTED,14,false,false,true)
	for col in [["GRID",58],["BEST LAP",117],["TOP "+m.profile.unit_name(),105],["FINISH / GAP",157]]:
		cell(m,headings,col[0],col[1],MUTED,14,false)
	if field.team:cell(m,headings,"PTS",60,MUTED,14,false)
	for e in field.order:
		var row=m.add_row(m.list,12)
		row.custom_minimum_size.y=32
		person(m,row,e.id,e.place)
		cell(m,row,"P%d"%(e.row+1),58)
		cell(m,row,Timing.clock(e.best) if e.best>0. else "–",117,MINT if e.best==best else PAPER,17)
		cell(m,row,str(m.profile.displayed_speed(e.top)),105)
		var gap=Timing.clock(e.finished) if e.place==1 else "+%.3f"%(e.finished-field.order[0].finished)
		if e.finished==0.:
			var remaining=field.track.length*field.count_laps-e.progress
			gap="−%d ft"%ceili(remaining*3.28084) if m.profile.units else "−%d m"%ceili(remaining)
		cell(m,row,gap,157,PAPER if e.finished else MUTED,17)
		if field.team:cell(m,row,"+%d"%Cup.POINTS[e.place-1],60,MINT if e.id==0 else MUTED,17)
	m.rule(m.list)
	var laps=m.add_row(m.list,10)
	cell(m,laps,"WINNING LAP" if field.showcase else "YOUR LAPS",97,m.ORANGE,15,false,false,true)
	var own=field.order[0] if field.showcase else field.entries[0]
	for k in own.laps.size():cell(m,laps,"L%d  "%(k+1)+Timing.clock(own.laps[k]),126,MINT if own.laps[k]==own.best else MUTED,15)
	var end="Cars over 38 s behind are classified by distance." if field.order[-1].finished==.0 else "Gaps are measured at the finish line."
	m.label(m.list,end,15,MUTED)

func feature(m):
	m.tape_slot=m.profile.library.PICTURE
	m.issue("load_course")

func library(m):
	if not m.saving:
		var premiere=m.add_row(m.list,13)
		var block=m.add_list(premiere,4)
		block.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		m.label(block,"LAST LIGHT",24,m.ORANGE,m.Race)
		var details="Red Mesa    /    Solis V10 vs Kaisei K34    /    One lap"
		if m.driving and (not m.heat or m.heat.phase!=Heat.FLAG):details+="    /    Ends current run"
		m.label(block,details,16,MUTED)
		var play=m.button(premiere,"Watch featured race",feature.bind(m),true,false,46)
		play.custom_minimum_size.x=217
		if m.tape_slot<0:m.preferred=play
	m.rule(m.list)
	var row=m.add_row(m.list,15)
	for i in m.profile.library.COUNT:
		var card=preload("res://replay_card.gd").new()
		card.setup(i,m.profile.library.slots[i],i==m.tape_slot,m.saving)
		card.pressed.connect(m.choose_tape.bind(i))
		row.add_child(card)
		if card.chosen:m.preferred=card
	m.rule(m.list)
	var footer=m.add_row(m.list,10)
	var info=m.add_list(footer,5)
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var state="Finish a race and select Save replay to keep it here."
	var hint="Recordings stay on this computer."
	if m.tape_slot>=0:
		state="Choose a slot for this race." if m.saving else "Watch from any of the six cars."
		hint="Includes all drivers, setups and lap times." if m.saving else "Switch drivers with [ and ] or the shoulder buttons."
		if not m.saving and m.driving and (not m.heat or m.heat.phase!=Heat.FLAG):
			hint="Playing a recording ends your current run."
	if m.replace_tape:
		state="Replace the recording in slot %02d?"%(1+m.tape_slot)
		hint="This erases the previous recording from this slot."
	if m.tape_message!="":state=m.tape_message
	m.label(info,state,17,RED if m.tape_message or m.replace_tape else PAPER)
	m.label(info,hint,16,MUTED)
	if m.saving:
		var cancel=m.button(footer,"Cancel",m.film_picker.bind(false),false,false,48)
		cancel.custom_minimum_size.x=125.
		m.apply=m.button(footer,"Replace replay" if m.replace_tape else "Save to slot %02d"%(1+m.tape_slot),m.write_tape,true,false,48)
		if m.replace_tape:m.preferred=cancel
	else:
		back(m,footer)
		m.apply=m.button(footer,"Play replay",m.issue.bind("load_course"),m.tape_slot>=0,false,48)
		m.apply.disabled=m.tape_slot<0
	m.apply.custom_minimum_size.x=178.

func results(m):
	if m.saving:
		m.header("APEX    /    REPLAYS","SAVE RACE")
		library(m)
		return
	var field=m.heat
	var who=field.order[0] if field.showcase else field.entries[0]
	var season=m.profile.cups[field.difficulty]
	var label="APEX CUP    /    ROUND %02d"%[field.heat+1] if field.team else "QUICK RACE"
	if field.archive:label="LAST LIGHT    /    RED MESA" if field.showcase else "REPLAY    /    SLOT %02d"%(field.saved+1)
	var top=m.add_row(m.list,19)
	var left=m.add_list(top,4)
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	m.label(left,label+"    /    "+Heat.LEVELS[field.difficulty].to_upper(),15,m.ORANGE)
	var title="RACE WIN" if who.place==1 and not field.archive else "RACE RESULTS"
	if m.table:
		title="CUP STANDINGS"
		if season.complete():title="CUP CHAMPION" if season.ranking[0]==0 else "FINAL STANDINGS"
	m.label(left,title,38,PAPER,m.Race)
	var right=m.add_list(top,4)
	m.label(right,m.path.label,17,MUTED,m.Race).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	m.label(right,"P%d   /   %s"%[who.place,Timing.clock(who.finished)],25,PAPER,m.Digits).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if field.team or field.can_watch():
		var tabs=m.add_row(m.list,9)
		m.button(tabs,"Race",m.change_table.bind(false),not m.table)
		if field.team:m.button(tabs,"Standings",m.change_table.bind(true),m.table)
		if field.can_watch():m.button(tabs,"Lap analysis",m.show_analysis)
	m.rule(m.list)
	if m.table:championship(m,m.list,season)
	else:race_grid(m)
	m.rule(m.list)
	var footer=m.add_row(m.list,11)
	m.button(footer,"Events",m.issue.bind("courses"),false,true,48)
	m.button(footer,"Watch race",m.issue.bind("watch"),false,true,48).disabled=not field.can_watch()
	if not field.archive:
		var text="Saved  %02d"%(field.saved+1) if field.saved>=0 else "Save replay"
		m.button(footer,text,m.film_picker.bind(true),false,true,48).disabled=not field.can_watch() or field.saved>=0
	if field.team:
		var caption="Cup summary" if season.complete() else "Next round"
		m.preferred=m.button(footer,caption,m.issue.bind("next_round"),true,true,48)
	else:m.preferred=m.button(footer,"Race this track" if field.showcase else "Race again",m.issue.bind("again"),true,true,48)
	m.button(footer,"Time trial",m.issue.bind("solo"),false,true,48)
	m.button(footer,"Exit game",m.issue.bind("quit"),false,true,48)

func session(m):
	var heat=m.heat
	var info=m.add_row(m.list)
	var who=heat.entries[0]
	var block=m.add_list(info,2)
	block.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	m.label(block,"POSITION    /    LAP",14,MUTED)
	m.label(block,"P%d     %d  /  %d"%[who.place,mini(heat.count_laps,1+who.laps.size()),heat.count_laps],26,PAPER,m.Digits)
	var stats=m.add_list(info,2)
	m.label(stats,"RACE TIME",14,MUTED)
	m.label(stats,Timing.clock(heat.elapsed),26,PAPER,m.Digits)
	m.rule(m.list)
	for e in heat.order:
		var row=m.add_row(m.list)
		person(m,row,e.id,e.place)
		cell(m,row,Timing.clock(e.best) if e.best>0. else "–",104,MUTED)
		cell(m,row,("LEADER" if e.place==1 else "+%.2f"%e.lag) if heat.elapsed>2. else "GRID",95,PAPER)
	m.rule(m.list)
	var a=m.add_row(m.list)
	m.button(a,"Tune car   ·   T",m.issue.bind("tune"))
	m.button(a,"Restart race   ·   R",m.issue.bind("reset"))
	var b=m.add_row(m.list)
	m.button(b,"Events   ·   B",m.issue.bind("courses"))
	m.button(b,"Photo mode   ·   O",m.issue.bind("photo"))
	m.label(m.list,"Changing the mechanical setup restarts the race.",15,MUTED)

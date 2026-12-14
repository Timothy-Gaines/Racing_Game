extends RefCounted
## The race overlay shares the cluster's font, navigation and units.
const Heat=preload("res://heat.gd")
const Timing=preload("res://timing.gd")
const COLORS=["#ff5827","#ff4952","#dfeaf0","#ffb744","#59e7c0","#d38cfe"]
const TEXT=Color("#c5d3df")
const DARK=Color("#070d15e9")
const WHITE=Color.WHITE
const GO=Color("#7cfca5")

func markers(h):
	var heat=h.heat
	for i in Heat.COUNT:
		if i==h.fleet.focus:continue
		var pos=heat.cars[i].pos
		if h.replay.active:
			var k=h.fleet.watched.find(i)
			if k<0:continue
			pos=h.fleet.state(k).pos
		var p=h.map_point(pos)
		h.draw_circle(p,6.25,DARK,true,-1.,true)
		h.draw_circle(p,4.5,Color(COLORS[i]),true,-1.,true)

func live(h):
	var heat=h.heat
	var driver=heat.entries[0]
	var n=mini(heat.count_laps,driver.laps.size()+1)
	var compact=h.telemetry or h.interior
	var before=heat.phase<Heat.LIVE
	var p=Vector2(28,22) if h.interior else Vector2(42,40)
	var width=236 if h.interior else 268
	var line=28
	var height=86 if h.interior else (122 if compact else 292)
	h.panel(Rect2(p,Vector2(width,height)))
	h.draw_rect(Rect2(p+Vector2(0,14),Vector2(4,26)),h.FIRE)
	var label="APEX CUP   /   R%d"%[heat.heat+1] if heat.team else "QUICK RACE"
	h.text(p+Vector2(17,27),label,16,h.FIRE,h.DISPLAY)
	h.text(p+Vector2(width-17,27),Heat.LEVELS[heat.difficulty].to_upper(),14,h.LIGHT,h.DIGITS,1.)
	h.text(p+Vector2(16,76),"P%d"%driver.place,43,WHITE,h.DISPLAY)
	h.text(p+Vector2(74,76),"/ 6",20,TEXT,h.DISPLAY)
	h.draw_line(p+Vector2(115,45),p+Vector2(115,77),h.EDGE,1.)
	var shift=22 if h.interior else 0
	h.text(p+Vector2(144-shift,76),"LAP",17,TEXT,h.DISPLAY)
	h.text(p+Vector2(186-shift,76),str(n),39,WHITE,h.DISPLAY)
	h.text(p+Vector2(214-shift,76),"/ %d"%heat.count_laps,20,TEXT,h.DISPLAY)
	if not h.interior:
		h.text(p+Vector2(18,106),"RACE TIME",14,TEXT)
		h.text(p+Vector2(width-18,107),Timing.clock(heat.elapsed),22,WHITE,h.DIGITS,1.)
	if not compact:
		var j=0
		h.draw_line(p+Vector2(17,117),p+Vector2(width-17,117),h.EDGE,1.)
		for e in heat.order:
			var v=p+Vector2(0,139+j*line)
			var mine=e.id==0
			var detail=Color(COLORS[e.id])
			if mine:h.draw_rect(Rect2(v+Vector2(1,-20),Vector2(width-2,line)),Color("#ff642230"))
			h.text(v+Vector2(16,0),str(j+1),17,WHITE,h.DISPLAY)
			h.draw_rect(Rect2(v+Vector2(39,-13),Vector2(3,14)),detail)
			h.text(v+Vector2(51,-1),"%02d"%Heat.NUMBERS[e.id],15,detail,h.DIGITS)
			h.text(v+Vector2(84,0),Heat.NAMES[e.id],17,WHITE,h.FACE)
			var gap="LEADER" if j==0 else "+%.2f"%minf(9999.,e.lag)
			if before:gap="P%d"%(e.row+1)
			elif e.finished>0.:gap="FIN"
			elif heat.skip[e.id]>0.:gap="OUT"
			elif heat.elapsed<3.:gap=""
			h.text(v+Vector2(width-17,-1),gap,15,WHITE if mine else TEXT,h.DIGITS,1.)
			j+=1
	var center=h.size.x*.5
	if heat.phase==Heat.GRID:
		var q=Vector2(center-180,h.size.y-105)
		h.panel(Rect2(q,Vector2(360,81)))
		for k in 3:
			h.draw_line(q+Vector2(23+k*7,31),q+Vector2(31+k*7,15),h.FIRE,4,true)
		h.text(q+Vector2(62,31),"HOLD %s TO START"%("RT" if h.show_pad else "W  /  ↑"),23,WHITE,h.DISPLAY)
		var condition="Wet track" if h.sim.wet else "Dry track"
		var hint="%s    /    %s    /    %d lap%s"%[condition,h.circuit.SHORT[h.circuit.course],heat.count_laps,"s" if heat.count_laps>1 else ""]
		h.text(q+Vector2(180,60),hint,16,TEXT,h.FACE,.5)
	elif heat.phase==Heat.LIGHTS or heat.elapsed<Heat.GREEN_FOR:
		var q=Vector2(center,152)
		var green=heat.phase==Heat.LIVE
		h.panel(Rect2(q-Vector2(134,31),Vector2(268,62)),DARK,12)
		for j in 5:
			var at=q+Vector2(49.*(j-2),0)
			var c=GO if green else (Color("#ff2d19") if j<heat.light_step else Color("#381c21"))
			h.draw_circle(at,21.,Color(c,.19),true,-1.,true)
			h.draw_circle(at,16.,c,true,-1.,true)
			h.draw_arc(at,16.,3.6,5.57,22,Color(1.,1.,1.,.41),1.41,true)
	elif heat.phase==Heat.FLAG:
		h.notice("FINISH    /    P%d"%driver.place,GO if driver.place==1 else WHITE)
	if not before and heat.phase==Heat.LIVE:
		radar(h,heat)
		if heat.wake>.16 and h.sim.u>16.:
			var q=Vector2(h.size.x-433,h.size.y-81)
			h.panel(Rect2(q,Vector2(128,41)),DARK,6)
			h.text(q+Vector2(64,23),"SLIPSTREAM",15,WHITE,h.DISPLAY,.5)
			h.draw_rect(Rect2(q+Vector2(12,30),Vector2(104*heat.wake,3)),GO)
		if heat.event_time>0. and h.message_left<=.0 and not h.sim.wrong_way:
			h.notice(heat.event,h.WARN if heat.skip[0]>.0 or driver.cut>0. else WHITE)

func radar(h,heat):
	var sim=h.sim
	var close=false
	for i in range(1,Heat.COUNT):
		if heat.cars[i].pos.distance_squared_to(sim.pos)<19.9**2:
			close=true
			break
	if not close:return
	var center=Vector2(h.size.x-369,h.size.y-193)
	h.draw_circle(center,94.,Color("#080f19ac"),true,-1.,true)
	h.draw_arc(center,94.,.0,TAU,90,Color("#cfdef14c"),1.5,true)
	h.draw_arc(center,44.,.0,TAU,60,Color("#cfdef14c"),1.,true)
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		h.draw_line(center+dir*32.,center+dir*93.,Color("#cfdef14c"),1.5,true)
	for i in Heat.COUNT:
		var rival=heat.cars[i]
		var rel=(rival.pos-sim.pos).rotated(-sim.heading)
		var span=rel.length()
		if span>21.:continue
		var c=WHITE if i==0 else Color(COLORS[i])
		if heat.skip[i]>0.:c.a=.32
		var pos=center+rel.limit_length(18.5)*4.35
		h.draw_set_transform(pos,rival.heading-sim.heading)
		h.draw_colored_polygon(PackedVector2Array([Vector2(-4,-8),Vector2(0,-10),Vector2(4,-8),Vector2(4,9.3),Vector2(-4,9.3)]),c)
		h.draw_line(Vector2(-3,-4),Vector2(3,-4),DARK,2.)
		h.draw_set_transform(Vector2.ZERO)
		if i>0 and absf(rel.y)<4.9 and absf(rel.x)<5.5 and heat.skip[i]==.0 and heat.skip[0]==.0:
			var r=signf(rel.x)
			var v=center+Vector2(86.*r,clampf(rel.y*6.,-22.,22.))
			h.draw_polyline(PackedVector2Array([v+Vector2(-9*r,-15),v,v+Vector2(-9*r,15)]),h.WARN,5.,true)

func flag(h):
	var q=Vector2(h.size.x*.5,h.size.y-114)
	var own=h.heat.entries[0]
	h.panel(Rect2(q-Vector2(205,50),Vector2(410,100)),DARK,9)
	for i in 11:
		for j in 3:
			if (i+j)%2==0:h.draw_rect(Rect2(q+Vector2(-183+i*7,-26+j*7),Vector2(7,7)),WHITE)
	h.text(q+Vector2(-182,28),"FINISH",22,h.FIRE,h.DISPLAY)
	h.draw_line(q+Vector2(-85,-28),q+Vector2(-85,28),h.EDGE,1.)
	h.text(q+Vector2(-65,17),"P%d"%own.place,48,GO if own.place==1 else WHITE,h.DISPLAY)
	h.text(q+Vector2(179,-8),Heat.LEVELS[h.heat.difficulty].to_upper(),16,TEXT,h.DISPLAY,1.)
	h.text(q+Vector2(179,24),Timing.clock(own.finished),26,WHITE,h.DIGITS,1.)

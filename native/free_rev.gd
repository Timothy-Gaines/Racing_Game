extends RefCounted
## Unloaded crankshaft for the showroom. The rotating mass here includes
## the flywheel. It has no coupled gearbox, braking or longitudinal motion.
const Physics=preload("res://simulation.gd")
const Setup=preload("res://setup.gd")
const STEP=1./240.
const INERTIA=.197
var live:=false
var armed:=false
var idle_time:=0.
var remainder:=0.
var touch:=0.
var shake:=0.
var age:=0.
var limiter_hits:=0

func blip():
	touch=.19

func frame(display,draft:Dictionary,pedal:float,dt:float):
	# Opening the garage while accelerating should never start a sound test.
	if pedal<.02:armed=true
	if not armed:return
	var throttle=clampf(maxf(1. if touch>0. else 0.,pedal),0.,1.)
	touch=maxf(.0,touch-dt)
	if throttle>.015:
		live=true
		idle_time=0.
	if not live:return
	display.t=draft
	remainder+=dt
	while remainder>=STEP:
		integrate(display,throttle)
		remainder-=STEP
	if idle_time>.92:
		shake=0.
		live=false
		age=0.
		remainder=0.

func integrate(m,throttle:float):
	age+=STEP
	var old_gas=m.gas
	var was_cut=m.cut
	m.gas=lerpf(m.gas,throttle,1.-exp(-STEP*(17. if throttle>m.gas else 27.)))
	if m.gas<.0001:m.gas=0.
	m.limiter=maxf(0.,m.limiter-STEP)
	if m.rpm>=m.rev_limit and m.limiter<=0.:
		m.limiter=.094
		limiter_hits+=1
	m.cut=m.limiter>0.
	m.exhaust_step(STEP,old_gas,was_cut,true)
	var open=0. if m.cut else m.gas
	# Little exhaust load in neutral. Reaching the full set point requires
	# positive road load. Partial throttle reaches a lower equilibrium.
	var requested=m.t.boost*.161*open*open*smoothstep(3900.,7910.,m.rpm)
	m.boost=lerpf(m.boost,requested,1.-exp(-STEP*(3.1 if requested>m.boost else 9.2)))
	var torque=Setup.torque(m.rpm,m.boost,m.t)*open
	var loss=(28.+.0081*m.rpm+.000000598*m.rpm*m.rpm)*smoothstep(870.,1130.,m.rpm)
	var accel=(torque-loss)/(.223 if m.model else INERTIA)
	m.rpm=clampf(m.rpm+STEP*accel*Physics.RAD_TO_RPM,Physics.IDLE,m.rev_limit+65.)
	shake=lerpf(shake,clampf(accel*.001,-1.,1.),1.-exp(-STEP*12.9))
	if m.rpm<=Physics.IDLE+.11 and throttle<=.015:idle_time+=STEP

extends RefCounted
## Two separate straight-line trials, using the same car and fixed timestep
## as the time trial. No changes to player state or track records.
const Physics=preload("res://simulation.gd")
const MPH60=96.56064

static func crossing(time:float,before:float,after:float,value:float) -> float:
	if after<=before:return time
	return time-Physics.DT*clampf((after-value)/(after-before),0.,1.)

static func evaluate(path,setup:Dictionary,wet:bool):
	var test=setup.duplicate()
	# Give each transmission the same shift policy, including manual setups.
	test.manual=0
	var car=Physics.new(path,test,wet)
	var stats={"mph30":0.,"mph60":0.,"kph100":0.,"sprint":0.,"trap":0.,"stop100":0.,"stop60":0.,"stop_hot":0.,"stop_hot60":0.}
	for n in 3300:
		var v=car.speed_kph
		var d=car.last_distance
		car.tick(1.,0.,0.)
		if stats.mph30==0. and car.speed_kph>=MPH60*.5:
			stats.mph30=crossing(car.elapsed,v,car.speed_kph,MPH60*.5)
		if stats.mph60==0. and car.speed_kph>=MPH60:
			stats.mph60=crossing(car.elapsed,v,car.speed_kph,MPH60)
		if stats.kph100==0. and car.speed_kph>=100.:
			stats.kph100=crossing(car.elapsed,v,car.speed_kph,100.)
		if d<200. and car.last_distance>=200.:
			stats.sprint=crossing(car.elapsed,d,car.last_distance,200.)
			stats.trap=car.speed_kph
			break
	# Hot and cold runs use identical speeds and tire conditions. Starting
	# disc temperature is the only difference in the second pair.
	for entry in [["stop100",100.,46.],["stop60",MPH60,46.],["stop_hot",100.,600.],["stop_hot60",MPH60,600.]]:
		var k:float=entry[1]
		var braking=Physics.new(path,test,wet)
		braking.gear=3
		braking.disc_temp.fill(entry[2])
		braking.u=k/3.6
		braking.wheel_speed.fill(braking.u/braking.RADIUS)
		for n in 1500:
			braking.tick(0.,1.,0.)
			if braking.speed_kph<.3:
				stats[entry[0]]=braking.last_distance
				break
	return stats

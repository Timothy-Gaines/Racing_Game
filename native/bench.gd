extends SceneTree
const Sim=preload("res://simulation.gd")
const Driver=preload("res://driver.gd")
const Setup=preload("res://setup.gd")
const Circuit=preload("res://circuit.gd")
func _init():
	var path=Circuit.new()
	var start=Time.get_ticks_msec()
	print("Length %.3f m, factory %d hp"%[path.length,Setup.power(Setup.validated())])
	for pace in [.75,1.0,1.1,1.18]:
		var sim=Sim.new(path)
		var robot=Driver.new(path,pace)
		var peak=0.
		var maxd=0.
		var maxroll=0.
		var impact=0
		var dirt=0
		var zero_hundred=0.
		var max_at=0.
		var done=false
		for i in int(200*Sim.HZ):
			var input=robot.controls(sim)
			sim.tick(input.x,input.y,input.z)
			if sim.speed_kph>100 and zero_hundred==0.:zero_hundred=sim.elapsed
			if sim.impact_speed>0:impact+=1
			if sim.offroad>0:dirt+=1
			if absf(sim.road.y)>maxd:
				maxd=absf(sim.road.y)
				max_at=sim.road.w
			peak=maxf(peak,sim.speed_kph)
			maxroll=maxf(maxroll,absf(sim.roll))
			if "--verbose-drive" in OS.get_cmdline_user_args() and i%240==0:
				print("t%5.1f  %6.1f m %+5.2f d  %.2f m/s  %.2f turn  %.3f yaw"%[sim.elapsed,sim.last_distance,sim.road.y,sim.u,input.z,sim.yaw])
			if sim.last_distance>path.length:
				done=true
				break
		print("Pace %.2f lap %s t%.2f 0-100 %.3f peak %.1f dev %.2f @ %.1f m roll %.2f deg, hits %d grass %.2f s, tires %s"%[pace,done,sim.elapsed,zero_hundred,peak,maxd,max_at,rad_to_deg(maxroll),impact,dirt/Sim.HZ,sim.temperatures])
	print("Duration %d ms"%(Time.get_ticks_msec()-start))
	quit()

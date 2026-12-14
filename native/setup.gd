extends RefCounted
const K34=0
const SOLIS=1
const NAMES=["Kaisei K34","Solis V10"]
const TITLES=["KAISEI  K34","SOLIS  V10"]
const WEIGHT=[1540.,1370.]
const ENGINE_LIMIT=[8420.,9250.]
const AXLE_F=[1.22,1.53]
const AXLE_R=[1.44,1.15]
const TRACK_F=[1.56,1.628]
const TRACK_R=[1.56,1.658]

static func model_of(data:Dictionary) -> int:
	# Series III setups and recorded races have no model field.
	var selection=data.get("model",K34)
	return SOLIS if selection is int and selection==SOLIS else K34

## All tunable values use the same units as the setup screen. Each row is
## [key, caption, minimum, maximum, increment, factory setting, units or labels].
const PAGES = {
	"Suspension": [
		["height","Ride height",85,155,1,115,"mm"],
		["spring","Springs",35,110,1,66,"N/mm"],
		["damping","Damper rate",2.3,8.5,.1,4.8,"kN·s/m"],
		["rebound","Rebound multiplier",70,165,1,112,"%"],
		["anti_roll","Anti-roll bars",0,50,1,21,"N/mm"],
		["balance","Front roll stiffness",30,75,1,54,"%"]
	],
	"Alignment": [
		["camber_f","Front camber",-4.,.5,.1,-1.1,"°"],
		["camber_r","Rear camber",-4.,.5,.1,-.8,"°"],
		["toe_f","Front toe-in per side",-.28,.28,.01,-.02,"°"],
		["toe_r","Rear toe-in per side",-.28,.28,.01,.08,"°"],
		["steering_angle","Steering angle",24,54,1,42,"°"],
		["response","Steering response",65,175,1,100,"%"],
		["esc","Stability control",0,1,1,1,["Off","On"]]
	],
	"Tires & brakes": [
		["compound","Tire compound",0,3,1,1,["Street","Sport","Slick","Rain"]],
		["pressure_f","Front pressure",24,40,1,32,"psi"],
		["pressure_r","Rear pressure",24,40,1,32,"psi"],
		["brake","Brake torque",65,140,1,100,"%"],
		["bias","Front brake bias",50,78,1,62,"%"],
		["abs_on","ABS",0,1,1,1,["Off","On"]],
		["pad","Brake pads",0,2,1,1,["Street","Sport","Race"]]
	],
	"Powertrain": [
		["engine","Engine output",75,150,5,100,"%"],
		["boost","Turbo boost",0.0,1.80,.05,.95,"bar"],
		["split","Front torque split",0,60,1,32,"%"],
		["locking","Rear differential lock",0,100,1,36,"%"],
		["tc","Traction control",0,1,1,1,["Off","On"]],
		["manual","Gearbox",0,1,1,0,["Auto","Manual"]]
	],
	"Aero": [
		["splitter","Front aero",0,2,1,0,["Road","Lip","Attack"]],
		["tray","Underfloor",0,1,1,0,["Road","Venturi"]],
		["wing","Rear wing",0,1,1,0,["Road","GT"]],
		["incidence","GT wing angle",0,16,1,8,"°"]
	],
	"Gearing": [
		["final_drive","Final drive",2.8,4.8,.05,3.55,":1"],
		["gear1","1st gear",3.11,4.60,.01,3.83,":1"],
		["gear2","2nd gear",2.06,3.05,.01,2.36,":1"],
		["gear3","3rd gear",1.55,2.02,.01,1.69,":1"],
		["gear4","4th gear",1.17,1.52,.01,1.31,":1"],
		["gear5","5th gear",.92,1.14,.01,1.00,":1"],
		["gear6","6th gear",.61,.89,.01,.79,":1"]
	]
}
const PRESETS={
	"Factory":{},
	"Track":{"compound":2,"height":101,"spring":79,"damping":5.4,"anti_roll":26,"balance":47,
		"splitter":2,"tray":1,"wing":1,"incidence":5,"camber_f":-2.1,"camber_r":-1.4,
		"toe_f":-.06,"toe_r":.11,"response":131,"split":27,"locking":32},
	"Rain":{"compound":3,"height":126,"spring":54,"damping":4.1,"anti_roll":13,"brake":93,"bias":59,"boost":.83,"split":42,"locking":27,"camber_f":-1.3,"camber_r":-1.1,"pressure_f":30,"pressure_r":31,"response":88},
	"Qualifying":{"splitter":2,"tray":1,"wing":1,"incidence":8,"compound":2,"height":96,"spring":81,"damping":5.4,"anti_roll":31,"brake":116,"bias":61,"engine":120,"boost":1.3,"final_drive":3.8,"split":38,"locking":61,"camber_f":-2.3,"camber_r":-1.6,"toe_f":-.08,"toe_r":.12,"gear2":2.53,"gear3":1.86,"gear4":1.44,"gear5":1.13,"gear6":.87},
	"Slide":{"height":105,"spring":59,"damping":3.8,"balance":36,"pressure_r":38,"bias":64,"split":0,"tc":0,"esc":0,"engine":105,"boost":1.2,"locking":94,"camber_f":-3.1,"camber_r":-.3,"toe_f":-.16,"toe_r":-.03,"response":133}
}

const V10_MOTOR=[
	["engine","Engine output",75,150,5,100,"%"],
	["ram","Inlet length",130,270,5,205,"mm"],
	["coast","Coast differential",0,90,1,18,"%"],
	["locking","Power differential",0,100,1,44,"%"],
	["tc","Traction control",0,1,1,1,["Off","On"]],
	["manual","Gearbox",0,1,1,0,["Auto","Manual"]]
]
const V10_ROAD={"height":107,"spring":74,"damping":5.1,"rebound":117,"anti_roll":24,"balance":53,
	"camber_f":-1.5,"camber_r":-1.3,"toe_r":.14,"response":106,"pressure_f":31,"pressure_r":32,
	"bias":56,"brake":107,"split":0,"boost":0.,"locking":44,"final_drive":3.85,
	"gear1":3.35,"gear2":2.31,"gear3":1.76,"gear4":1.41,"gear5":1.13,"gear6":.89}
const V10_PRESETS={
	"Factory":{},
	"Track":{"compound":2,"height":100,"spring":83,"damping":5.6,"anti_roll":27,"balance":48,
		"splitter":2,"tray":1,"wing":1,"incidence":6,"camber_f":-2.,"camber_r":-1.6,
		"toe_f":-.05,"toe_r":.13,"pressure_f":32,"response":128,"coast":13,"locking":37},
	"Rain":{"compound":3,"height":124,"spring":59,"damping":4.2,"anti_roll":16,"balance":55,"brake":97,"bias":55,
			"coast":12,"locking":24,"ram":240,"pressure_f":30,"pressure_r":30,"toe_r":.17,"response":88},
	"Qualifying":{"splitter":2,"tray":1,"wing":1,"incidence":7,"compound":2,"height":97,"spring":86,
			"damping":5.8,"anti_roll":28,"brake":118,"bias":57,"engine":115,"ram":145,"coast":24,"final_drive":4.05,
			"locking":56,"camber_f":-2.5,"camber_r":-1.9,"toe_f":-.05,"toe_r":.16},
	"Slide":{"height":105,"spring":62,"damping":4.2,"balance":34,"pressure_r":36,"bias":59,"tc":0,"esc":0,
			"engine":110,"ram":270,"coast":64,"locking":96,"camber_f":-2.7,"camber_r":-.45,"toe_r":.00,"response":128}
}

static func preset(model:int,key:String="Factory")->Dictionary:
	if model==SOLIS:return validated(V10_PRESETS[key].merged({"model":SOLIS}))
	return validated(PRESETS[key])

static func rows(model:int,page:String)->Array:
	if model==SOLIS and page=="Powertrain":return V10_MOTOR
	return PAGES[page]

static func validated(data:Dictionary={}) -> Dictionary:
	var model=model_of(data)
	var result={"model":model}
	if model==SOLIS:
		result.boost=.0
		result.split=0
	var defaults=V10_ROAD if model==SOLIS else {}
	for tab in PAGES:
		for row in rows(model,tab):
			var factory=defaults.get(row[0],row[5])
			var v = data.get(row[0],factory)
			if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(v):
				v=factory
			v=clampf(snappedf(v,row[4]), row[2],row[3])
			result[row[0]]=roundi(v) if row[4]>=1 else v
	return result

# Effective force per (m/s)^2, apportioned to the two axles. The base car's
# centre of pressure matches its static load split. These are game tuning
# values, not wind-tunnel measurements. X drag, Y front, Z rear.
static func aero(t:Dictionary) -> Vector3:
	var package=t.splitter
	var drag=.416+[.0,.018,.036][package]
	var front=.47*1.44/2.66+[.0,.122,.184][package]
	var rear=.47*1.22/2.66
	if model_of(t)==SOLIS:
		drag=.394+[.0,.015,.031][package]
		front=.266+[.0,.107,.168][package]
		rear=.381
	if t.tray:
		var under=clampf(1.-.0049*(t.height-104.),.68,1.07)
		drag+=.009
		front+=.071*under
		rear+=.085*under
	if t.wing:
		# Greater incidence trades top speed for rear load. Endplate losses
		# and induced drag grow faster than the downforce near full angle.
		var angle=float(t.incidence)
		var extra=.101+.0168*angle-.00037*angle*angle
		front-=.19*extra
		rear+=1.19*extra
		drag+=.017+.000298*angle*angle
	return Vector3(drag,front,rear)

static func torque(rpm:float,boost:float,t:Dictionary) -> float:
	if model_of(t)==SOLIS:
		# Ten individual throttles. A longer inlet trades high-speed breathing
		# for a ram-pressure peak lower in the rev range. No compressor.
		var inlet=(t.ram-205.)/65.
		var peak=6640.-inlet*1460.
		var filling=exp(-.5*((rpm-peak)/1370.)**2)
		var base_v=248.+192.*smoothstep(700.,4740.,rpm)+68.*filling
		base_v+=34.*smoothstep(5980.,8060.,rpm)-88.*smoothstep(8200.,9610.,rpm)
		return base_v*t.engine*.01
	# Approximation of a 2.6 L six with a broad midrange and high-rpm taper.
	var base=169.0+120.0*smoothstep(700.0,3800.0,rpm)-71.0*smoothstep(5400.0,8820.0,rpm)
	return base*(t.engine*.01)*(1.+.67*boost)

static func power(t:Dictionary) -> int:
	var hp=0.0
	for rpm in range(900,int(ENGINE_LIMIT[model_of(t)])+1,50):
		hp=maxf(hp,torque(rpm,t.boost,t)*rpm/7120.91)
	return roundi(hp)

import {clamp, curb, halfWidth, length, project, wall} from './circuit.js'

export const stock = {
  spring:66, damping:4.8, height:115, antiRoll:21,
  compound:1, pressure:32, brake:100, bias:62,
  engine:100, boost:0.95, finalDrive:3.55, split:32, tc:1, abs:1, manual:0
}
export const gears = [3.55,3.83,2.36,1.69,1.31,1.00,0.79]
export const dt = 1/120
const mass=1540, wheelRadius=.333, g=9.81, cog=.51, inertia=2390
const approach=(v,target,k)=>v+(target-v)*(1-Math.exp(-k*dt))
export const corners = [[-.78,1.22],[.78,1.22],[-.78,-1.44],[.78,-1.44]]
const friction = [.98,1.19,1.37]
export const horsepower=t=>Math.round(257*t.engine/100*(1+.67*t.boost))

export class Car {
  constructor(tune={}) {
    this.t={...stock,...tune}
    this.reset()
  }
  reset(){
    Object.assign(this,{
      x:0,z:0,u:0,v:0,yaw:0,heading:0,steer:0,heave:0,vh:0,
      pitch:0,vp:0,roll:0,vr:0,rpm:910,gear:1,shiftTime:0,boost:0,
      throttle:0,braking:0,slip:0,offroad:0,impact:0,reverseHold:0,
      lap:1,elapsed:0,distance:0,started:false,wrongWay:false,
      last:0,lapTop:0,completed:null,road:project(0,0),
      wheels:corners.map(()=>({spring:0,road:0,angle:0,load:0,slip:0}))
    })
  }
  shift(gear){
    if(gear===this.gear || gear<1 || gear>6 || this.shiftTime>0 || !this.gear) return
    if(this.u*gears[gear]*this.t.finalDrive*9.55/wheelRadius>8550)return
    this.gear=gear
    this.shiftTime=.16
  }
  tick({gas=0,brake=0,turn=0,handbrake=false}={}){
    const t=this.t
    const speed=Math.abs(this.u)
    if(gas || brake) this.started=true
    if(this.started) this.elapsed+=dt
    if (speed<.45 && brake && !gas){
      this.reverseHold+=dt
      if(this.reverseHold>.38)this.gear=0
    } else this.reverseHold=0
    if(this.gear===0 && gas && this.u>-.45) this.gear=1
    const rev=this.gear===0
    const accel=rev?brake:gas, stop=rev?gas:brake
    this.throttle=approach(this.throttle,accel,accel?9:18)
    this.braking=approach(this.braking,stop,stop?17:29)
    const steerLock=clamp(.025+18/(speed*speed+32),.059,.56)
    const request=turn*steerLock
    this.steer=approach(this.steer,request,turn?5.4:9)
    this.shiftTime=Math.max(0,this.shiftTime-dt)
    const ratio=gears[this.gear]*t.finalDrive
    const coupled=speed*ratio*9.55/wheelRadius
    const clutchRpm=910+this.throttle*1920
    this.rpm=approach(this.rpm,clamp(Math.max(coupled,clutchRpm),900,8650),this.shiftTime?15:23)
    if(!t.manual && !rev && !this.shiftTime){
      if(this.rpm>7870) this.shift(this.gear+1)
      else if(this.rpm<3300+950*accel && this.gear>1) this.shift(this.gear-1)
    }
    const power=this.shiftTime>.045 || coupled>8400 ? 0 : this.throttle
    this.boost=approach(this.boost,power*t.boost*clamp((this.rpm-1650)/2200,0,1),power?3.3:8)
    const torque=(244+45*Math.sin((Math.min(this.rpm,8500)-2300)*.00057))*(1+.67*this.boost)*t.engine/100
    const thrust=(rev?-1:1)*power*torque*ratio*.89/wheelRadius
    const drag=-.42*this.u*speed - Math.tanh(this.u*2)*(mass*.014*g + (1-power)*ratio*46)
    let fx=drag, fy=0, moment=0, vertical=-mass*g, pitchTorque=0, rollTorque=0
    this.offroad=0
    let slip=0
    const road=this.road
    const angle=this.heading-road.heading
    const spring=t.spring*1000, damper=t.damping*1000
    const grip=friction[t.compound]*(1-.0024*(t.pressure-32)**2)
    for(let i=0;i<4;i++){
      const [side,f]=corners[i], front=f>0, w=this.wheels[i]
      const d=road.offset+side*Math.cos(angle)+f*Math.sin(angle)
      const outside=Math.abs(d)-halfWidth
      const kerb=outside>=0 && outside<1.05 && curb(road.curve,d)
      const grass=outside>0 && !kerb
      if(grass) this.offroad+=.25
      const s=road.s+f
      const h=kerb?.033+.013*Math.sin(s*4.4):grass?.012*Math.sin(s*2+side)+.009*Math.sin(s*4.1):.0018*Math.sin(s*1.2+side)
      const compression=h-this.heave-side*this.roll-f*this.pitch
      const velocity=(h-w.road)/dt-this.vh-side*this.vr-f*this.vp
      w.road=h
      w.spring=compression
      const bump=Math.max(0,compression-(t.height-54)*.001)*220000
      const load=clamp(mass*g*(front?1.44:1.22)/5.32+compression*spring+
        damper*clamp(velocity,-1.1,1.1)-side*this.roll*t.antiRoll*2000+bump,0,15500)
      w.load=load
      vertical+=load
      rollTorque+=load*side
      pitchTorque+=load*f

      const steer=front?this.steer:0, sn=Math.sin(steer), cs=Math.cos(steer)
      const ux=this.u-this.yaw*side, vy=this.v+this.yaw*f
      const forward=ux*cs+vy*sn, lateral=vy*cs-ux*sn
      const alpha=Math.atan2(lateral,Math.max(2.7,Math.abs(forward)))
      const mu=grass?.44:kerb?.92:grip
      const limit=load*mu*clamp(1-.000033*(load-3750),.71,1.09)
      const drive=thrust*(front?t.split:100-t.split)/200
      const stopping=this.braking*mass*13.8*t.brake/100*(front?t.bias:100-t.bias)/200
      const locked=(!front && handbrake) || (!t.abs && stopping>limit*1.03)
      const brakeForce=locked?limit:Math.min(stopping,limit*(t.abs?.96:1))
      const braking=Math.sign(forward)*Math.min(brakeForce,Math.abs(forward)*mass/(4*dt))
      let long=drive-braking
      const latDemand=-limit*Math.tanh(alpha*(9.6+t.pressure*.078))
      const spinning=!t.tc && Math.abs(drive)>limit*1.08
      if(t.tc && !locked) long=clamp(long,-limit,limit*Math.max(.4,1-.46*Math.abs(latDemand)/(limit+1)))
      let lat=latDemand*(locked?.16:spinning?.38:1)
      const use=Math.hypot(long,lat)/(limit+.01)
      const scale=Math.min(1,1/Math.max(.001,use))*(locked?.84:spinning?.91:1)
      long*=scale
      lat*=scale
      if(grass)long-=Math.tanh(forward)*load*(.09+.004*speed)
      const longitudinal=long*cs-lat*sn, sideways=long*sn+lat*cs
      fx+=longitudinal
      fy+=sideways
      moment+=sideways*f-longitudinal*side
      w.angle+=dt*(locked?0:forward/wheelRadius+(spinning?30:0))
      w.slip=clamp(Math.max((Math.abs(alpha)-.088)*4,locked?1:0,spinning?.7:0),0,1)*clamp(speed/8,0,1)
      slip=Math.max(slip,w.slip)
    }
    this.slip=approach(this.slip,slip,14)
    const height=cog+(t.height-115)*.001
    this.vh+=dt*(vertical-.46*speed*speed)/mass
    this.vp+=dt*(pitchTorque+fx*height)/2170
    this.vr+=dt*(rollTorque+fy*height)/735
    this.heave+=dt*this.vh
    this.pitch+=dt*this.vp
    this.roll+=dt*this.vr
    const du=fx/mass+this.v*this.yaw, dv=fy/mass-this.u*this.yaw
    this.u+=du*dt
    this.v+=dv*dt
    this.yaw+=dt*moment/inertia
    if(speed<.3 && power<.01){
      this.u=approach(this.u,0,24)
      this.v=approach(this.v,0,24)
      this.yaw=approach(this.yaw,0,24)
    }
    this.heading+=dt*this.yaw
    const sin=Math.sin(this.heading),cos=Math.cos(this.heading)
    this.x+=dt*(this.u*sin+this.v*cos)
    this.z+=dt*(-this.u*cos+this.v*sin)
    this.road=project(this.x,this.z,road.index)
    const q=this.road
    const relative=this.heading-q.heading
    const si=Math.sin(relative),co=Math.cos(relative)
    this.impact=Math.max(0,this.impact-dt*3)
    const penetration=Math.abs(q.offset)-wall+Math.abs(si)*2.24+Math.abs(co)*.94
    if(penetration>0){
      const side=Math.sign(q.offset)
      this.x-=side*penetration*Math.cos(q.heading)
      this.z-=side*penetration*Math.sin(q.heading)
      const inbound=side*(si*this.u+co*this.v)
      if(inbound>0){
        this.impact=Math.max(this.impact,Math.min(1,inbound/8))
        this.u-=side*si*inbound*1.23
        this.v-=side*co*inbound*1.23
        this.yaw*=.65
        this.u*=.96
      }
    }
    const delta=q.s-road.s
    this.distance+=delta+(delta<-length/2?length:delta>length/2?-length:0)
    this.wrongWay=this.u*co-this.v*si < -2
    this.lapTop=Math.max(this.lapTop,speed*3.6)
    if(this.distance>=length && delta<-length/2){
      this.last=this.elapsed
      this.completed={lap:this.lap++,time:this.last,top:this.lapTop}
      this.elapsed=0
      this.distance-=length
      this.lapTop=0
    }
  }
}

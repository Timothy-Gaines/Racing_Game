// One 720-degree cycle contains six exhaust pulses. The first six orders
// model unequal pulses, with induction and exhaust following different loads.
function combustion(ctx,bright){
  const re=new Float32Array(193),im=new Float32Array(193)
  const weights=[1,.78,.94,.72,.98,.83]
  for(let i=1;i<re.length;i++){
    const envelope=Math.exp(-i/(bright?61:24))/(1+.014*i)
    for(let p=0;p<6;p++){
      const a=(p/6+.004*Math.sin(p*11))*2*Math.PI*i
      re[i]+=Math.cos(a)*envelope*weights[p]
      im[i]+=Math.sin(a)*envelope*weights[p]
    }
  }
  return ctx.createPeriodicWave(re,im)
}
export class MotorSound{
  constructor(){this.enabled=true;this.lastBoost=0;this.pedal=0;this.blow=0;this.hit=0}
  start(){
    if(this.ctx){if(this.ctx.state==='suspended')this.ctx.resume();return}
    if(!window.AudioContext)return
    const ctx=this.ctx=new AudioContext()
    const master=this.master=ctx.createGain(), compressor=ctx.createDynamicsCompressor()
    master.gain.value=0
    compressor.threshold.value=-15
    compressor.ratio.value=4
    compressor.connect(master).connect(ctx.destination)
    const noise=ctx.createBuffer(1,ctx.sampleRate*2,ctx.sampleRate)
    const data=noise.getChannelData(0)
    for(let i=0;i<data.length;i++)data[i]=Math.random()*2-1
    const layer=(type,filter,frequency,q=1)=>{
      const src=type==='noise'?ctx.createBufferSource():ctx.createOscillator()
      if(type==='noise'){src.buffer=noise;src.loop=true}
      else if(type==='sine')src.type=type
      else src.setPeriodicWave(combustion(ctx,type==='intake'))
      const tone=ctx.createBiquadFilter(),gain=ctx.createGain()
      tone.type=filter;tone.frequency.value=frequency;tone.Q.value=q
      gain.gain.value=0
      src.connect(tone).connect(gain).connect(compressor)
      src.start(0,Math.random()*1.8)
      return (pitch,volume,cutoff)=>{
        const now=ctx.currentTime
        if(src.frequency)src.frequency.setTargetAtTime(pitch,now,.027)
        gain.gain.setTargetAtTime(volume,now,.026)
        if(cutoff)tone.frequency.setTargetAtTime(cutoff,now,.035)
      }
    }
    this.exhaust=layer('engine','lowpass',535,.75)
    this.intake=layer('intake','bandpass',1040,.69)
    this.bass=layer('sine','lowpass',600)
    this.turbo=layer('sine','highpass',970)
    this.air=layer('noise','bandpass',1400,1.05)
    this.road=layer('noise','lowpass',330)
    this.tires=layer('noise','bandpass',1600,13)
    this.gravel=layer('noise','bandpass',390,1.5)
    this.crash=layer('noise','lowpass',760)
  }
  update(car,paused,dt){
    if(!this.ctx)return
    const now=this.ctx.currentTime
    this.master.gain.setTargetAtTime(paused||!this.enabled?0:.54,now,.045)
    if(paused||!this.enabled)return
    const throttle=car.shiftTime>0?.04:car.throttle
    const rpm=car.rpm
    const speed=Math.min(1,Math.abs(car.u)/72)
    if(this.pedal>.45 && car.throttle<=.45 && this.lastBoost>.58 && car.shiftTime===0)this.blow=this.lastBoost
    this.pedal=car.throttle
    this.blow*=Math.exp(-dt*10.25)
    this.lastBoost=car.boost
    this.exhaust(rpm/120,.33+throttle*.34,354+rpm*.089+throttle*620)
    this.intake(rpm/120,.07+throttle*.47,730+rpm*.118)
    this.bass(rpm/40,.094+throttle*.056)
    this.turbo(924+car.boost*584,.005*Math.max(0,car.boost-.33)*throttle)
    this.air(0,car.boost*.007*throttle+this.blow*.032,1240+this.blow*1530)
    this.road(0,speed*.65,187+speed*480)
    this.tires(0,car.slip*(1-car.offroad)*.87,1030+car.slip*374+Math.sin(now*60)*62)
    this.gravel(0,car.offroad*speed*1.18,297+Math.sin(now*38)*64)
    this.crash(0,car.impact**2*1.72)
  }
}

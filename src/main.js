import {createView} from './view.js'
import {Car,dt} from './physics.js'
import {MotorSound} from './audio.js'
import {clock,makeHUD,readSave,writeSave} from './hud.js'

const canvas=document.getElementById('world')
const load=document.getElementById('load')
async function boot(){
  const save=readSave(),car=new Car(save.tune),sound=new MotorSound()
  sound.enabled=!save.muted
  const view=await createView(canvas)
  const keys=new Set(),touch=new Map()
  let screen='',mode=0,dirty=true,preview=car.t.height,orbit=0,pointer=null
  let prev=performance.now(),acc=0,top=save.top||0,driving=false
  const hud=makeHUD(car,save,action)
  hud.soundIcon(sound.enabled)
  view.paint.color.setHex(hud.storedColor())
  function clear(){
    keys.clear()
    touch.clear()
    document.querySelectorAll('#touch button').forEach(b=>b.classList.remove('active'))
    pointer=null
  }
  function action(name,value){
    dirty=true
    if(name==='preview'){preview=value;return}
    if(name==='paint'){view.paint.color.setHex(value);return}
    sound.start()
    if(name==='sound'){
      sound.enabled=!sound.enabled
      save.muted=!sound.enabled
      hud.soundIcon(sound.enabled);writeSave(save);return
    }
    if(name==='camera'){
      mode=(mode+1)%3;orbit=0
      hud.notify(['Chase','Far chase','Hood'][mode])
      return
    }
    if(name==='reset'){
      car.reset();mode=0;hud.notify('Back on the grid')
    }
    clear()
    orbit=0
    preview=car.t.height
    view.paint.color.setHex(hud.storedColor())
    screen=name==='tune'?'garage':name==='pause'?'paused':''
    acc=0;prev=performance.now()
    hud.show(screen)
    sound.update(car,!!screen,dt)
  }
  const commands={KeyT:'tune',KeyM:'sound',KeyC:'camera',KeyR:'reset',Escape:'pause',KeyP:'pause'}
  const bindings=['KeyW','KeyS','KeyA','KeyD','ArrowUp','ArrowDown','ArrowLeft','ArrowRight','Space','KeyQ','KeyE']
  addEventListener('keydown',e=>{
    if(e.ctrlKey||e.metaKey||e.altKey)return
    if(screen){
      if(e.code==='KeyP'||e.code==='KeyT'&&screen==='garage'){
        if(!e.repeat)action('resume')
      }
      return
    }
    if(!commands[e.code]&&!bindings.includes(e.code))return
    if(e.target.tagName==='BUTTON'&&e.code==='Space')return
    e.preventDefault()
    if(e.repeat)return
    sound.start()
    if(commands[e.code]){action(commands[e.code]);return}
    keys.add(e.code)
    if(car.t.manual){
      if(e.code==='KeyE')car.shift(car.gear+1)
      if(e.code==='KeyQ')car.shift(car.gear-1)
    }
  })
  addEventListener('keyup',e=>keys.delete(e.code))
  addEventListener('blur',()=>{
    clear()
    if(!screen&&car.started)action('pause')
    if(sound.ctx)sound.ctx.suspend()
  })
  addEventListener('focus',()=>{if(sound.ctx&&sound.enabled)sound.ctx.resume()})
  addEventListener('resize',()=>dirty=true)
  canvas.onpointerdown=e=>{
    if(mode===2)return
    sound.start()
    pointer={id:e.pointerId,start:e.clientX,angle:orbit}
    canvas.setPointerCapture(e.pointerId)
  }
  canvas.onpointermove=e=>{
    if(e.pointerId!==pointer?.id)return
    orbit=pointer.angle+(pointer.start-e.clientX)*Math.PI*2/innerWidth
    dirty=true
  }
  canvas.onlostpointercapture=()=>{pointer=null}
  for(const button of document.querySelectorAll('[data-key]')){
    button.onpointerdown=e=>{
      e.preventDefault()
      sound.start()
      button.setPointerCapture(e.pointerId)
      touch.set(e.pointerId,button.dataset.key)
      button.classList.add('active')
    }
    button.onlostpointercapture=e=>{
      touch.delete(e.pointerId);button.classList.remove('active')
    }
  }
  function held(...codes){return codes.some(k=>keys.has(k)||[...touch.values()].includes(k))?1:0}
  function tick(now){
    const elapsed=Math.min((now-prev)/1000,.16)
    prev=now
    if(!screen){
      const input={
        gas:held('KeyW','ArrowUp'),brake:held('KeyS','ArrowDown'),
        turn:held('KeyD','ArrowRight')-held('KeyA','ArrowLeft'),handbrake:held('Space')
      }
      if(!pointer&&orbit!==0&&car.started){
        orbit*=Math.exp(-elapsed*6)
        if(Math.abs(orbit)<.001)orbit=0
        dirty=true
      }
      acc+=Math.max(0,elapsed)
      while(acc>=dt){
        car.tick(input);acc-=dt
        if(car.completed){
          const best=!save.best||car.last<save.best
          if(best)save.best=car.last
          writeSave(save)
          hud.notify((best?'Personal best  ·  ':'Lap '+car.completed.lap+'  ·  ')+clock(car.last))
          car.completed=null
        }
      }
      if(Math.floor(car.lapTop)>top){
        top=save.top=Math.floor(car.lapTop)
        writeSave(save)
      }
      if(driving!==car.started){
        driving=car.started;view.moving(driving);dirty=true
      }
      if(input.turn||Math.abs(car.steer)>.0005||car.started)dirty=true
      if(dirty)hud.update()
      sound.update(car,false,elapsed)
    }
    if(dirty){
      view.draw(car,elapsed,screen==='garage'?0:mode,orbit,screen==='garage',preview)
      dirty=false
    }
    requestAnimationFrame(tick)
  }
  tick(performance.now())
  load.classList.add('done')
  setTimeout(()=>load.remove(),400)
}
boot().catch(error=>{
  console.error(error)
  load.querySelector('span').textContent='Could not load the circuit. Check WebGL 2 and reload.'
})

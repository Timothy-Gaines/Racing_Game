import '@fontsource/barlow/latin-500.css'
import '@fontsource/barlow/latin-600.css'
import '@fontsource/barlow/latin-700.css'
import '@fontsource/barlow/latin-800-italic.css'
import '@fontsource/barlow-condensed/latin-700-italic.css'
import '@fontsource/barlow-condensed/latin-800-italic.css'
import '@fontsource/oxanium/latin-600.css'
import '@fontsource/oxanium/latin-700.css'
import './style.css'
import {length,points} from './circuit.js'
import {stock,horsepower} from './physics.js'

const $=id=>document.getElementById(id)
const glyphs={
  sliders:'M3 6h5m4 0h9M3 12h10m4 0h4M3 18h2m4 0h12M8 4v4h4V4zM13 10v4h4v-4zM5 16v4h4v-4z',
  camera:'M3 6.5h4L9 4h6l2 2.5h4a1 1 0 0 1 1 1V19a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1V7.5a1 1 0 0 1 1-1z M16 13a4 4 0 1 1-8 0 4 4 0 0 1 8 0',
  pause:'M6 4h4v16H6zM14 4h4v16h-4z',
  sound:'M11 4 6 9H2v6h4l5 5zM15 8q4 4 0 8M18 5q7 7 0 14',
  mute:'M11 4 6 9H2v6h4l5 5zM16 9l6 6m0-6-6 6',
  trophy:'M7 4h10v6c0 7-10 7-10 0zM7 6H3c0 4 1 6 4 6M17 6h4c0 4-1 6-4 6M12 16v4m-4 0h8',
  close:'m5 5 14 14M5 19 19 5', left:'M15 5 8 12l7 7',right:'M9 5l7 7-7 7',
  up:'M12 20V4m-7 7 7-7 7 7',down:'M12 4v16m-7-7 7 7 7-7',
  boost:'M19 13a7 7 0 1 1-8-7h10v5h-3M14 13a3 3 0 1 1-6 0 3 3 0 0 1 6 0M12 6v4'
}
const icon=name=>`<svg viewBox="0 0 24 24" aria-hidden="true" fill="${name==='pause'?'currentColor':'none'}" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round"><path d="${glyphs[name]}"/></svg>`
const pad=n=>String(n).padStart(2,'0')
export function clock(t){
  const ms=Math.round(t*1000)
  return pad(Math.floor(ms/60000))+':'+pad(Math.floor(ms/1000)%60)+'.'+String(ms%1000).padStart(3,'0')
}
const pos=(x,z)=>[18+x*.254,104+z*.254]
function map(){
  const d='M'+points.filter((p,i)=>i%4===0).map(({x,z})=>pos(x,z).map(v=>v.toFixed(2)).join(' ')).join('L')+'Z'
  return `<svg id="map" viewBox="0 0 184 194">
    <path d="${d}" fill="none" stroke="#090d14" stroke-opacity=".54" stroke-width="8"/>
    <path d="${d}" fill="none" stroke="#fff" stroke-width="4.5"/>
    <path d="M10 103h16" stroke="#fff" stroke-width="3"/>
    <g id="marker"><path d="M0 -12 8 9 0 6 -8 9Z" fill="#ff541c" stroke="#fff" stroke-width="1.7" stroke-linejoin="round"/></g>
  </svg>`
}
const angle=v=>(-222+v*29.333)*Math.PI/180
const polar=(r,v)=>[135+r*Math.cos(angle(v)),135+r*Math.sin(angle(v))]
const arc=(r,a,b)=>'M'+polar(r,a)+' A'+r+' '+r+' 0 '+((b-a)>6?1:0)+' 1 '+polar(r,b)
function gauge(){
  let ticks=''
  for(let i=0;i<=45;i++){
    const major=i%5===0, v=i/5, color=v>=7.6?'#ff562b':major?'white':'#ffffffa8'
    ticks+='<path d="M'+polar(major?104:111,v)+' L'+polar(117,v)+'" stroke="'+color+'" stroke-width="'+(major?2.7:1.6)+'"/>'
    if(major){
      const [x,y]=polar(90,v)
      ticks+='<text x="'+x+'" y="'+(y+5.8)+'" font-size="16" font-style="italic" fill="'+color+'" text-anchor="middle">'+v+'</text>'
    }
  }
  return `<svg viewBox="0 0 270 270" id="dial">
    <path d="${arc(122,0,9)}" stroke="#ffffff52" stroke-width="4" fill="none"/>
    <path d="${arc(122,7.6,9)}" stroke="#ff481e" stroke-width="5" fill="none"/>
    <path id="revs" stroke="#fff" stroke-width="5" fill="none"/>
    ${ticks}
    <path id="needle" d="M6 135 57 132 64 135 57 138Z" fill="#ff511f"/>
  </svg>
  <div class="gear" id="gear"></div><div id="speed"></div><div class="unit">MPH</div>
  <div class="rpm">RPM × 1000</div>
  <div class="boost">${icon('boost')}<div class="boostTrack"><div id="boostBar"></div></div><span id="boost"></span> BAR</div>`
}
const setup={
  Suspension:[
    ['height','Ride height',85,155,1,'mm'], ['spring','Spring rate',32,112,1,'N/mm'],
    ['damping','Damping',2.3,8.5,.1,'kN·s/m'],['antiRoll','Anti-roll stiffness',0,50,1,'N/mm']
  ],
  'Tires & brakes':[
    ['compound','Tire compound',['Street','Sport','Slick']],['pressure','Tire pressure',24,40,1,'psi'],
    ['brake','Brake force',65,135,1,'%'],['bias','Front brake bias',50,78,1,'%'],['abs','ABS',['Off','On']]
  ],
  Powertrain:[
    ['engine','Engine output',75,150,5,'%'],['boost','Turbo boost',0,1.8,.05,'bar'],
    ['finalDrive','Final drive',2.8,4.8,.05,''],['split','Front torque split',0,60,1,'%'],
    ['tc','Traction control',['Off','On']],['manual','Transmission',['Auto','Manual']]
  ]
}
const choices={blue:['Bayside blue',0x1659cc],silver:['Brushed silver',0xb2b6c1],white:['Pearl white',0xf2f3ee],red:['Carmine',0xb51524],dark:['Graphite',0x282d35]}
export function readSave(){
  try{return JSON.parse(localStorage.getItem('alpine-1'))||{}}catch{return {}}
}
export function writeSave(data){
  try{localStorage.setItem('alpine-1',JSON.stringify(data))}catch{ /* session still runs */ }
}
export function makeHUD(car,save,handle){
  document.body.insertAdjacentHTML('beforeend',`
  <div id="vignette"></div>
  <main id="hud">
    <section class="timing">
      <div class="lapline"><svg viewBox="0 0 24 20" aria-hidden="true"><path fill="currentColor" d="M5 1h4L8 5H4zm7 4h4l1-4h-4zm4 0h4l-1 4h-4zM4 5 3 9h4l1-4zm4 0h4l-1 4H7zM3 9h4l-1 4H2zm8 0h4l-1 4h-4zm-5 4h4l-1 4H5zm8 0h4l-1 4h-4zM21 1h3l-1 4h-3z"/></svg>
      TIME TRIAL <b>LAP <span id="lap"></span></b></div>
      <div id="time"></div>
      <div class="split">${icon('trophy')}BEST <span id="best"></span></div>
      <div class="split last" hidden>LAST <span id="last"></span></div>
    </section>
    <nav>
      <button id="tune" title="Tune car (T)">${icon('sliders')}<span>Tuning</span></button>
      <button id="camera" title="Change camera (C)" aria-label="Change camera">${icon('camera')}</button>
      <button id="sound" title="Toggle sound (M)" aria-label="Toggle sound">${icon('sound')}</button>
      <button id="pause" title="Pause (Esc)" aria-label="Pause">${icon('pause')}</button>
    </nav>
    <div class="circuit">${map()}<div class="trackName"><i></i>ALPINE RING</div><small>${(length/1000).toFixed(2)} KM</small></div>
    <div class="gauge">${gauge()}</div>
    <div id="hints">
      <span><kbd>W</kbd> Accelerate</span><span><kbd>S</kbd> Brake</span><span><kbd>A</kbd><kbd>D</kbd> Steer</span><span><kbd>Space</kbd> Handbrake</span><span><kbd>R</kbd> Reset</span>
    </div>
    <div id="touch">${[['ArrowLeft','left'],['ArrowRight','right'],['Space','Handbrake'],['ArrowDown','down'],['ArrowUp','up']].map(([key,title])=>'<button aria-label="'+title+'" data-key="'+key+'">'+(key==='Space'?'E-BRAKE':icon(title))+'</button>').join('')}</div>
    <div id="notice" role="status"></div>
  </main>
  <dialog id="garage">
    <header><div><small>Kaisei 34 &nbsp; / &nbsp; <span id="power"></span> HP</small><h1>CAR TUNING</h1></div><button aria-label="Cancel" data-close>${icon('close')}</button></header>
    <div class="tabs">${Object.keys(setup).map(name=>'<button>'+name+'</button>').join('')}</div>
    <div id="adjust"></div>
    <div class="colors"><label>Paint</label>${Object.entries(choices).map(([key,[label,color]])=>`<button aria-label="${label}" data-color="${key}" style="--paint:#${color.toString(16).padStart(6,'0')}" title="${label}"></button>`).join('')}</div>
    <footer><button id="stock">Restore stock</button><button id="apply" class="primary">Apply setup</button></footer>
  </dialog>
  <dialog id="paused">
    <header><div><small>Alpine Ring &nbsp; / &nbsp; Time trial</small><h1>PAUSED</h1></div><button aria-label="Close" data-close>${icon('close')}</button></header>
    <div class="records"><div>BEST LAP<b id="bestLap"></b></div><div>TOP SPEED<b id="top"></b></div></div>
    <div class="instructions">
      <div>Accelerate / brake & reverse <span>W / S</span></div>
      <div>Steer <span>A / D</span></div><div>Handbrake <span>Space</span></div>
      <div>Shift down / up (manual) <span>Q / E</span></div>
      <div>Camera / look around <span>C / Drag</span></div>
      <div>Tuning / sound <span>T / M</span></div>
    </div>
    <p>Kaisei K34 &nbsp; / &nbsp; Turbocharged inline-six &nbsp; / &nbsp; 6-speed</p>
    <footer><button id="reset">Restart run</button><button id="resume" class="primary">Resume</button></footer>
  </dialog>`)
  const bind=(id,fn)=>$(id).addEventListener('click',e=>{e.currentTarget.blur();fn()})
  for(const id of ['tune','camera','sound','pause','resume','reset'])bind(id,()=>handle(id))
  for(const el of document.querySelectorAll('dialog')){
    el.querySelector('[data-close]').onclick=()=>handle('resume')
    el.oncancel=e=>{e.preventDefault();handle('resume')}
    el.addEventListener('click',e=>{
      if(e.target===el && !el.matches(':hover'))handle('resume')
    })
  }
  let draft,paint,tab='Suspension'
  const power=()=>$('power').textContent=horsepower(draft)
  function controls(){
    power()
    for(const btn of document.querySelectorAll('.tabs button'))btn.classList.toggle('selected',btn.textContent===tab)
    $('adjust').innerHTML=setup[tab].map(([key,label,min,max,step,unit])=>{
      if(Array.isArray(min))return `<div class="row"><label>${label}</label><div class="toggle">${min.map((name,v)=>`<button data-field="${key}" data-value="${v}" class="${draft[key]===v?'selected':''}">${name}</button>`).join('')}</div></div>`
      return `<div class="slider"><div class="row"><label for="${key}">${label}</label><output for="${key}"></output></div>
        <input type="range" id="${key}" min="${min}" max="${max}" step="${step}" value="${draft[key]}" data-unit="${unit}"></div>`
    }).join('')
    for(const el of $('adjust').querySelectorAll('input')){
      el.oninput=()=>{
        draft[el.id]=Number(el.value)
        el.style.setProperty('--pct',100*(el.value-el.min)/(el.max-el.min)+'%')
        el.previousElementSibling.querySelector('output').value=el.value+' '+el.dataset.unit
        power()
        if(el.id==='height')handle('preview',draft.height)
      }
      el.oninput()
    }
    for(const btn of $('adjust').querySelectorAll('button'))btn.onclick=()=>{
      draft[btn.dataset.field]=+btn.dataset.value
      controls()
    }
    for(const b of document.querySelectorAll('[data-color]'))b.classList.toggle('selected',b.dataset.color===paint)
  }
  for(const btn of document.querySelectorAll('.tabs button'))btn.onclick=()=>{tab=btn.textContent;controls()}
  for(const btn of document.querySelectorAll('[data-color]'))btn.onclick=()=>{
    paint=btn.dataset.color
    handle('paint',choices[paint][1])
    controls()
  }
  bind('stock',()=>{draft={...stock};paint='blue';handle('paint',choices.blue[1]);handle('preview',stock.height);controls()})
  bind('apply',()=>{
    save.tune={...draft};save.paint=paint
    Object.assign(car.t,draft)
    writeSave(save);handle('resume')
    notify('Setup applied'+(draft.manual?'  ·  Q / E to shift':''))
  })
  let timeout
  function notify(text){
    clearTimeout(timeout)
    $('notice').textContent=text
    timeout=setTimeout(()=>$('notice').textContent='',2200)
  }
  const soundIcon=on=>{$('sound').innerHTML=icon(on?'sound':'mute');$('sound').setAttribute('aria-pressed',on)}
  function show(dialog){
    for(const el of document.querySelectorAll('dialog'))el.close()
    $('hud').hidden=!!dialog
    if(dialog==='garage'){
      draft={...car.t};paint=save.paint||'blue';controls()
    }
    if(dialog==='paused'){
      $('bestLap').textContent=save.best?clock(save.best):'--:--.---'
      $('top').textContent=Math.round((save.top||0)/1.609344)+' mph'
    }
    if(dialog)$(dialog).showModal()
  }
  const value=(id,v)=>{if($(id).textContent!==String(v))$(id).textContent=v}
  function update(){
    value('time',clock(car.elapsed))
    value('lap',pad(car.lap))
    value('best',save.best?clock(save.best):'--:--.---')
    $('last').parentElement.hidden=!car.last
    value('last',clock(car.last))
    value('speed',Math.round(Math.abs(car.u)*3.6/1.609344))
    value('gear',car.gear||'R')
    $('gear').classList.toggle('shift',car.rpm>7700)
    $('revs').setAttribute('d',arc(122,0,car.rpm/1000))
    $('needle').setAttribute('transform','rotate('+(-42+car.rpm*.029333)+' 135 135)')
    $('boostBar').style.width=100*car.boost/1.8+'%'
    value('boost',car.boost.toFixed(2))
    $('marker').setAttribute('transform','translate('+pos(car.x,car.z)+') rotate('+car.heading*180/Math.PI+')')
    $('hints').classList.toggle('hidden',car.started)
    if(car.wrongWay)notify('Wrong way')
  }
  return {update,show,notify,soundIcon,storedColor:()=>choices[save.paint||'blue'][1]}
}

import * as T from 'three'
import {buildWorld,lightScene,loadMaps} from './world.js'
import {createCoupe} from './coupe.js'

export async function createView(canvas){
  const renderer=new T.WebGLRenderer({canvas,antialias:true,powerPreference:'high-performance'})
  renderer.shadowMap.enabled=true
  renderer.shadowMap.type=T.PCFSoftShadowMap
  renderer.toneMapping=T.ACESFilmicToneMapping
  renderer.toneMappingExposure=1.03
  const scene=new T.Scene()
  const camera=new T.PerspectiveCamera(40,1,.055,1700)
  const [maps,coupe]=await Promise.all([loadMaps(),createCoupe()])
  const light=lightScene(scene,maps)
  light(0,0)
  buildWorld(scene,maps)
  let pixelRatio=Math.min(Math.max(devicePixelRatio,1.45),1.8)
  function resize(){
    renderer.setPixelRatio(Math.min(pixelRatio,Math.sqrt(2800000/(innerWidth*innerHeight))))
    renderer.setSize(innerWidth,innerHeight,false)
    camera.aspect=innerWidth/innerHeight
    camera.updateProjectionMatrix()
  }
  addEventListener('resize',resize)
  resize()
  // Capture trackside objects and the horizon for the paint, windows and rims.
  const probe=new T.WebGLCubeRenderTarget(256,{type:T.HalfFloatType})
  const cube=new T.CubeCamera(.12,1400,probe)
  cube.position.set(0,1.25,0)
  cube.update(renderer,scene)
  coupe.root.traverse(mesh=>{
    if(mesh.material?.isMeshStandardMaterial){
      mesh.material.envMap=probe.texture
      mesh.material.envMapIntensity=1.08
    }
  })
  scene.add(coupe.root)
  let follow=0, reveal=1
  function draw(car,dt,mode=0,orbit=0,garage=false,preview=car.t.height){
    const speed=Math.abs(car.u)
    const damping=1-Math.exp(-dt*8)
    if(!car.started){follow=car.heading;reveal=1}
    follow+=Math.atan2(Math.sin(car.heading-follow),Math.cos(car.heading-follow))*damping
    reveal*=Math.exp(-dt*1.8*(car.started?1:0))
    const intro=garage?1:mode===0?reveal:0
    const yaw=follow-intro*.373+orbit
    const s=Math.sin(yaw),c=Math.cos(yaw)
    const dist=mode===1?9.6:6.95
    const height=mode===1?4.26:2.46-intro*.78
    camera.fov=(mode===1?52:mode===2?68:53-13*intro)+Math.min(9,speed*.145)
    if(camera.aspect<1.45)camera.fov=2*Math.atan(Math.tan(camera.fov*Math.PI/360)*(1.45/camera.aspect)**.67)*180/Math.PI
    if(garage && innerWidth>820)camera.setViewOffset(innerWidth,innerHeight,215,0,innerWidth,innerHeight)
    else camera.clearViewOffset()
    camera.updateProjectionMatrix()
    if(mode===2){
      camera.position.set(car.x+Math.sin(car.heading)*.49,1.24+car.heave,car.z-Math.cos(car.heading)*.49)
      camera.rotation.set(-.083+car.pitch,-car.heading,car.roll*.54,'YXZ')
    } else {
      camera.position.set(car.x-s*dist,height,car.z+c*dist)
      camera.lookAt(car.x-c*.48*intro,mode===1?1.46:1.31-.22*intro,car.z-s*.48*intro)
    }
    light(car.x,car.z)
    coupe.update(car)
    if(garage)coupe.body.position.y+=(preview-car.t.height)*.001
    renderer.render(scene,camera)
  }
  function moving(isDriving){
    pixelRatio=isDriving?Math.min(devicePixelRatio,1.23):Math.min(Math.max(devicePixelRatio,1.45),1.8)
    resize()
  }
  return {draw,paint:coupe.paint,moving}
}

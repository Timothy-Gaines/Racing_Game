import * as T from 'three'
import k34URL from '../native/assets/k34.glb?url'
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js'
import {canvasMap,flat,put,standard} from './mesh.js'
import {corners} from './physics.js'

export async function createCoupe(){
  const {scene}=await new GLTFLoader().loadAsync(k34URL)
  const root=new T.Group(),body=new T.Group(),wheel=new T.Group()
  const column=new T.Group(),rim=new T.Group(),gloves=new T.Group()
  column.position.set(.362,.792,-.122)
  column.rotation.x=-.238
  column.add(rim,gloves)
  body.add(column)
  const upper=[],lower=[]
  const paint=new T.MeshPhysicalMaterial({color:0x1659cc,metalness:.56,roughness:.27,clearcoat:1,clearcoatRoughness:.085})
  const brake=standard(0xa30000,.23,.4,{emissive:0xff0000})
  const finishes={
    Paint:paint, Glass:standard(0x1a2737,.105,.41,{transparent:true,opacity:.57,depthWrite:false}),
    Crystal:standard(0x849fc2,.095,.41,{transparent:true,opacity:.17,depthWrite:false}),
    Acrylic:standard(0x76161f,.09,.47,{transparent:true,opacity:.24,depthWrite:false}),
    Tail:flat(0xff1104,{toneMapped:false}),
    Lamp:flat(0xf0ffff), Diode:flat(0xff5446), Red:standard(0x710608,.18,.37), Brake:brake,
    Lens:standard(0x7c0301,.2,.44,{emissive:0x740006}),WheelRubber:standard(0x151517,.83),
    Bright:standard(0xbec6cf,.18,.93),Number:flat(0xeeeeef),Badge:flat(0xbbc4d4),
    Mirror:standard(0x888b96,.08,.96), WheelScript:standard(0x393938,.63),
    UpperArm:standard(0x1c2031,.73),Forearm:standard(0x242939,.76),
    Visor:standard(0x142d42,.09,.72), Helmet:standard(0xdbe0e5,.19,.38)
  }
  root.add(body)
  const caliper=new T.Group()
  for(const part of [...scene.children]){
    if(part.name.endsWith('__Track'))continue
    part.material=finishes[part.name.split('__')[0]]||part.material
    part.material.side=T.DoubleSide
    part.receiveShadow=true
    part.castShadow=!part.material.transparent
    if(part.name.startsWith('Caliper'))caliper.add(part)
    else if(part.name.startsWith('Steer'))rim.add(part)
    else if(part.name.startsWith('Grip'))gloves.add(part)
    else if(part.name==='Forearm'||part.name==='UpperArm'){
      const arm=part.name==='Forearm'?lower:upper
      arm.push(part,part.clone())
      body.add(...arm)
    }
    else (part.name.startsWith('Wheel')&&part.name!=='WheelWells'?wheel:body).add(part)
  }
  const wheels=corners.map(([x,f])=>{
    const pivot=new T.Group(),tire=wheel.clone(),assembly=new T.Group()
    assembly.add(tire,caliper.clone());assembly.scale.x=Math.sign(x)
    pivot.add(assembly);root.add(pivot)
    pivot.position.set(x,.333,-f)
    return {pivot,tire}
  })
  const shade=canvasMap(256,512,(c,w,h)=>{
    c.filter='blur(14px)'; c.fillStyle='rgba(0,0,0,.95)'
    c.fillRect(46,47,w-92,h-94)
    c.filter='blur(5px)'; c.fillRect(53,59,w-106,h-118)
    for(const x of [48,181])for(const y of [135,367])c.fillRect(x,y,27,41)
  })
  const shadow=put(root,new T.PlaneGeometry(2.98,5.97),flat(0xffffff,{transparent:true,map:shade,depthWrite:false}),0,.023,0)
  shadow.rotation.x=-Math.PI/2
  shadow.castShadow=shadow.receiveShadow=false
  const up=new T.Vector3(0,1,0),axis=new T.Vector3(),bend=new T.Vector3()
  const shoulder=new T.Vector3(),wrist=new T.Vector3(),elbow=new T.Vector3()
  function sleeve(mesh,end){
    axis.subVectors(end,elbow)
    mesh.position.copy(elbow)
    mesh.scale.y=axis.length()/.30
    mesh.quaternion.setFromUnitVectors(up,axis.normalize())
  }
  function update(c){
    root.position.set(c.x,0,c.z);root.rotation.y=-c.heading
    body.position.y=(c.t.height-115)*.001+c.heave
    body.rotation.set(c.pitch,0,c.roll)
    rim.rotation.z=-c.steer*13.4
    gloves.rotation.z=T.MathUtils.clamp(rim.rotation.z,-1.19,1.19)
    for(let i=0;i<2;i++){
      const s=i===0?-1:1
      wrist.set(.202*s,-.031,.094).applyQuaternion(gloves.quaternion)
        .applyQuaternion(column.quaternion).add(column.position)
      shoulder.set(.362+s*.169,.888,.339)
      axis.subVectors(wrist,shoulder).normalize()
      bend.set(.372*s,-1,.38).projectOnPlane(axis).normalize()
      elbow.lerpVectors(shoulder,wrist,.5).addScaledVector(bend,
        Math.sqrt(Math.max(.0006,.294**2-wrist.distanceToSquared(shoulder)*.25)))
      sleeve(upper[i],shoulder)
      sleeve(lower[i],wrist)
    }
    brake.emissiveIntensity=.15+3*c.braking
    finishes.Red.emissive.setRGB(.071+c.braking*1.2,0,.001)
    wheels.forEach(({pivot,tire},i)=>{
      pivot.position.y=.333+c.wheels[i].road
      pivot.rotation.y=i<2?-c.steer:0
      tire.rotation.x=-c.wheels[i].angle
    })
  }
  return {root,body,paint,update}
}

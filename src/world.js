import * as T from 'three'
import skylineURL from './skyline.webp?url'
import cloudURL from '../native/assets/clouds.png?url'
import stoneURL from '../native/assets/aggregate.png?url'
import grassURL from '../native/assets/verge.png?url'
import {batch,box,canvasMap,flat,put,standard,tube} from './mesh.js'
import {count,curb,halfWidth,onTrack,points,step,wall,wrap} from './circuit.js'
const tau=Math.PI*2
let seed=384
function random(){
  seed=(Math.imul(seed,1664525)+1013904223)>>>0
  return seed/4294967296
}

// The distant rock relief comes from the same height data as the Windows track.
// Bake that skyline into the lighting probe as well as the visible background.
function mountainDome(ridge){
  const w=1536,h=768, pixels=new Float32Array(w*h*4)
  const c=document.createElement('canvas')
  c.width=w;c.height=h/4
  const ctx=c.getContext('2d')
  ctx.drawImage(ridge.image,0,0,w,h/4)
  const band=ctx.getImageData(0,0,w,h/4).data
  const blend=(a,b,x)=>a+(b-a)*x
  const clamp=x=>Math.min(1,Math.max(0,x))
  for(let x=0;x<w;x++){
    const a=((x+.5)/w-.5)*tau
    for(let y=0;y<h;y++){
      const lat=((y+.5)/h-.5)*Math.PI
      const up=Math.sin(lat), index=4*(x+w*y)
      const sun=Math.max(0,Math.cos(a+2.217)*Math.cos(lat)*.94+up*.343)
      let r,g,b
      if(lat<-.034){
        const earth=.038+.046*Math.exp(lat*5.7)
        r=earth;g=earth*.954;b=earth*.903
      }else if(lat<.2*Math.PI&&band[(x+w*Math.floor(h*.70-y-.5))*4+3]>128){
        const i=(x+w*Math.floor(h*.70-y-.5))*4
        r=(band[i]/255)**2.2
        g=(band[i+1]/255)**2.2
        b=(band[i+2]/255)**2.2
      }else{
        const height=Math.sqrt(clamp(up))
        const disc=12*Math.pow(sun,1542)+.843*Math.pow(sun,19)
        r=blend(.873,.068,height)+disc
        g=blend(.918,.215,height)+.824*disc
        b=blend(1.03,.517,height)+.637*disc
      }
      pixels.set([r,g,b,1],index)
    }
  }
  const map=new T.DataTexture(pixels,w,h,T.RGBAFormat,T.FloatType)
  map.mapping=T.EquirectangularReflectionMapping
  map.colorSpace=T.LinearSRGBColorSpace
  map.wrapS=T.RepeatWrapping
  map.magFilter=map.minFilter=T.LinearFilter
  map.needsUpdate=true
  return map
}

// Unpack the hand-authored aggregate texture. R stores the aggregate height
// variation and G/B are the signed tangent-plane components.
function asphaltMaps(source){
  const {width:w,height:h}=source.image
  const canvas=document.createElement('canvas')
  canvas.width=w;canvas.height=h
  const ctx=canvas.getContext('2d')
  ctx.drawImage(source.image,0,0)
  const bytes=ctx.getImageData(0,0,w,h).data
  const normal=new Uint8Array(bytes.length)
  for(let i=0;i<bytes.length;i+=4){
    const lum=37+.36*(bytes[i]-121)
    const x=bytes[i+1]/127.5-1,y=bytes[i+2]/127.5-1
    normal[i]=bytes[i+1];normal[i+1]=bytes[i+2]
    normal[i+2]=127.5*(1+Math.sqrt(Math.max(0,1-x*x-y*y)));normal[i+3]=255
    bytes[i]=lum*1.062;bytes[i+1]=lum;bytes[i+2]=lum*.97
  }
  source.dispose()
  return [new Uint8Array(bytes.buffer),normal].map(data=>{
    const map=new T.DataTexture(data,w,h)
    map.flipY=true
    map.generateMipmaps=true
    map.minFilter=T.LinearMipmapLinearFilter
    map.magFilter=T.LinearFilter
    map.needsUpdate=true
    return map
  })
}

export async function loadMaps(){
  const loader=new T.TextureLoader()
  const [clouds,aggregate,grass,ridge]=await Promise.all(
    [cloudURL,stoneURL,grassURL,skylineURL].map(url=>loader.loadAsync(url)))
  const [asphalt,normal]=asphaltMaps(aggregate)
  for(const map of [clouds,asphalt,normal,grass]){
    map.anisotropy=8
    map.wrapS=map.wrapT=T.RepeatWrapping
    if(map===asphalt||map===grass)map.colorSpace=T.SRGBColorSpace
  }
  ridge.wrapS=T.RepeatWrapping
  ridge.colorSpace=T.SRGBColorSpace
  return {env:mountainDome(ridge),clouds,ridge,asphalt,normal,grass}
}
export function lightScene(scene,{env,clouds,ridge}){
  scene.fog=new T.FogExp2(0x8491a1,.00218)
  scene.environment=env
  scene.environmentIntensity=.63
  scene.environmentRotation.y=0
  const sky=new T.Mesh(new T.SphereGeometry(1350,48,32),new T.ShaderMaterial({
    uniforms:{mountains:{value:env},clouds:{value:clouds},ridge:{value:ridge}},
    side:T.BackSide, depthWrite:false,
    vertexShader:`varying vec3 dir;
      void main(){
        dir=position;
        gl_Position=projectionMatrix*vec4(mat3(viewMatrix)*position,1.);
        gl_Position.z=gl_Position.w;
      }`,
    fragmentShader:`uniform sampler2D mountains;
      uniform sampler2D clouds;
      uniform sampler2D ridge;
      varying vec3 dir;
      void main(){
        vec3 d=normalize(dir);
        float u=atan(d.z,d.x)/6.2831853+.5;
        float e=asin(clamp(d.y,-1.,1.))/3.1415926;
        vec3 horizon=texture2D(mountains,vec2(u,e+.5)).rgb;
        vec2 p=d.xz/(max(.086,d.y)+.263)*.286;
        vec3 cloud=texture2D(clouds,p+vec2(.123,.074)).rgb;
        float mask=smoothstep(.38,.744,cloud.r)*smoothstep(.07,.18,e);
        vec3 color=mix(horizon,vec3(.86,.915,.992)*(.743+.503*cloud.g),mask*.769);
        vec4 range=texture2D(ridge,vec2(u,(e+.05)*4.));
        color=mix(color,range.rgb,range.a*smoothstep(-.05,-.01,e));
        gl_FragColor=vec4(color,1.);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }`
  }))
  sky.frustumCulled=false
  sky.renderOrder=50
  scene.add(sky)
  const sun=new T.DirectionalLight(0xffe5c2,4.1)
  sun.castShadow=true
  sun.shadow.mapSize.set(2048,2048)
  Object.assign(sun.shadow.camera,{left:-24,right:24,bottom:-24,top:24,near:1,far:135})
  sun.shadow.normalBias=.019
  sun.shadow.bias=-.00012
  sun.shadow.radius=2
  scene.add(sun,sun.target,new T.HemisphereLight(0xfff7ed,0x929cbc,.57))
  return (x,z)=>{
    sun.position.set(x-43,31,z-57)
    sun.target.position.set(x,0,z)
    sun.target.updateMatrixWorld()
  }
}

function strip(scene,m,start,end,offset0,offset1,height0,height1=height0,repeat=1,scale=1){
  const vertices=[],uv=[],indices=[]
  for(let i=start; i<=end; i++){
    const a=onTrack(i,offset0,height0),b=onTrack(i,offset1,height1)
    vertices.push(...a.toArray(),...b.toArray())
    uv.push(0,(i-start)*step/repeat,scale,(i-start)*step/repeat)
    const v=(i-start)*2
    if(i<end)indices.push(v,v+1,v+3,v,v+3,v+2)
  }
  const geom=new T.BufferGeometry()
  geom.setAttribute('position',new T.Float32BufferAttribute(vertices,3))
  geom.setAttribute('uv',new T.Float32BufferAttribute(uv,2))
  geom.setIndex(indices)
  geom.computeVertexNormals()
  m.side=T.DoubleSide
  const mesh=put(scene,geom,m)
  mesh.castShadow=false
  return mesh
}

function track(scene,{asphalt,normal,grass}){
  const road=standard(0xb7d2eb,.76,.09,{map:asphalt,normalMap:normal,normalScale:new T.Vector2(.87,.87)})
  // Macro variation, tyre paths, worn patches and bitumen seams independent of the detail tile.
  road.onBeforeCompile=shader=>{
    shader.fragmentShader=shader.fragmentShader.replace('#include <map_fragment>',`
      #include <map_fragment>
      vec2 p=vMapUv;
      float x=p.x*3.625-7.25;
      float y=p.y*3.625;
      float macro=texture2D(map,p*.138).r+texture2D(map,p*.042).r;
      float lanes=abs(abs(x+.55*sin(y*.095))-1.04);
      float rubber=1.-smoothstep(.2,1.65,lanes);
      float seam=1.-smoothstep(.003,.024,abs(abs(x+.021*sin(y*1.8))-3.64));
      diffuseColor.rgb=(diffuseColor.rgb*3.24+vec3(.008,.011,.015))*(.62+macro*8.6-.18*rubber-.42*seam);
    `)
  }
  strip(scene,road,0,count,-halfWidth,halfWidth,0,0,3.625,4)
  const meadow=standard(0xc9d7ab,.95,0,{map:grass})
  grass.repeat.set(204,204)
  const turf=put(scene,new T.PlaneGeometry(1550,1550),meadow,280,-.016,-20)
  turf.rotation.x=-Math.PI/2
  turf.castShadow=false
  const white=standard(0xe7e5d8,.81), scarlet=standard(0xd32919,.65)
  const shoulder=standard(0x98999e,.9,0,{map:asphalt})
  const rails=standard(0x8e959d,.47,.69)
  const black=standard(0x181c20,.72),grout=standard(0x767774,.94)
  const kerbTex=canvasMap(64,512,(c,w,h)=>{
    c.fillStyle='#d3221c';c.fillRect(0,0,w,h)
    c.fillStyle='#e7e3d5';c.fillRect(0,0,w,h/2)
    for(let i=0;i<32;i++){
      c.fillStyle='#28150033';c.fillRect(0,i*16,w,2)
      c.fillStyle='#ffffff44';c.fillRect(0,i*16+2,w,2)
    }
  })
  kerbTex.wrapT=T.RepeatWrapping
  const kerb=standard(0xffffff,.81,0,{map:kerbTex})
  const posts=[]
  const straight=new T.Group()
  for(const s of [-1,1]){
    strip(scene,white,0,count,s*6.98,s*7.16,.009)
    strip(scene,shoulder,-59,98,s*7.25,s*11.51,0,0,4.26)
    let kerbStart=null
    for(let i=0;i<=count;i++){
      if(curb(points[wrap(i)].curve,s)){
        if(kerbStart===null)kerbStart=i
      } else if(kerbStart!==null){
        strip(scene,kerb,kerbStart,i,s*7.24,s*7.91,.012,.068,4)
        strip(scene,kerb,kerbStart,i,s*7.91,s*8.31,.068,0,4)
        kerbStart=null
      }
      if(i%2===0){
        const p=onTrack(i,s*(wall+.14),.413)
        posts.push([p.x,p.y,p.z,-points[wrap(i)].heading])
      }
    }
    for(let j=0;j<3;j++){
      const base=.16+.236*j
      strip(scene,rails,0,count,wall*s,wall*s,base,base+.139)
      strip(scene,rails,0,count,wall*s,(wall+.073)*s,base+.139,base+.183)
      strip(scene,grout,0,count,(wall+.073)*s,wall*s,base+.183,base+.234)
    }
    for(let j=0;j<16;j++){
      const z=2.3+j*6.8+(s<0?3.4:0)
      box(straight,white,s*3,.013,z,2.62,.008,.106)
      for(const d of [-1,1])box(straight,white,s*3+d*1.263,.013,z+.442,.096,.008,.937)
      box(straight,scarlet,s*3,.014,z-.33,1.24,.008,.128)
    }
  }
  const postMesh=new T.InstancedMesh(new T.BoxGeometry(.105,.84,.119),rails,posts.length)
  const temp=new T.Object3D()
  posts.forEach(([x,y,z,a],i)=>{
    temp.position.set(x,y,z);temp.rotation.y=a;temp.updateMatrix()
    postMesh.setMatrixAt(i,temp.matrix)
  })
  scene.add(postMesh)
  for(let j=0;j<32;j++)for(let i=0;i<2;i++)box(straight,(i+j)%2?white:black,(j-15.5)*.45,.01,-.22-i*.45,.45,.009,.45)
  batch(straight)
  scene.add(straight)
  // Rubber deposited on the approach to the major braking zones.
  const skid=flat(0x17100e,{transparent:true,opacity:.152,depthWrite:false,side:T.DoubleSide})
  const marks=new T.Group()
  for(const start of [90,168,272,432,596,714,896,1040,1245,1327]){
    for(let j=0;j<8;j++){
      const d=(random()-.5)*8, i=start+Math.floor(random()*32)
      strip(marks,skid,i,i+7+Math.floor(random()*20),d,d+.25,.014)
    }
  }
  scene.add(marks)
}
function brand(c,w,h,label,bg='#131922',ink='#ffffff'){
  c.fillStyle=bg;c.fillRect(0,0,w,h)
  c.fillStyle=ink;c.textAlign='center'
  c.font='italic 1000 '+Math.floor(h*.64)+'px Arial'
  const tw=c.measureText(label).width
  c.save()
  c.translate(w*.516,0)
  c.scale(Math.min((w*.8)/tw,1.38),1)
  c.fillText(label,0,h*.715);c.restore()
  c.fillStyle='#ff4e19'
  for(const x of [0,w*.902]){
    for(let j=0;j<3;j++){
      const dx=x+j*w*.028
      c.beginPath();c.moveTo(dx,h);c.lineTo(dx+w*.045,0)
      c.lineTo(dx+w*.064,0);c.lineTo(dx+w*.019,h);c.fill()
    }
  }
}
function facilities(scene){
  const stands=new T.Group()
  const steel=standard(0x697580,.49,.68),roof=standard(0xdbdddc,.61,.39),dark=standard(0x1a202a,.53,.34)
  const red=standard(0xc22c19,.64),white=standard(0xe7e5dc,.59),concrete=standard(0x898787,.91)
  const window=standard(0x253548,.162,.76),led=flat(0xff5b20)
  const banner=standard(0xffffff,.64,0,{map:canvasMap(2048,256,(c,w,h)=>brand(c,w,h,'ALPINE RING'))})
  const ad=standard(0xffffff,.64,0,{map:canvasMap(1024,256,(c,w,h)=>brand(c,w,h,'APEX'))})
  const lightAd=standard(0xffffff,.62,0,{map:canvasMap(1024,256,(c,w,h)=>brand(c,w,h,'KA I S E I','#e8e8e6','#191c22'))})
  const b=(...args)=>box(stands,...args)
  // Start bridge, trusses, timing lights and access ladder.
  for(const s of [-1,1]){
    for(const dz of [-.7,.7])b(steel,s*11.85,4.57,-34+dz,.302,9.14,.303)
    b(concrete,s*11.85,.95,-34,.83,1.94,2.22)
    for(let j=0;j<10;j++)b(steel,s*11.85,.9+j*.85,-34,.145,.12,1.71).rotation.x=(j%2?1:-1)*.53
  }
  for(let j=0;j<19;j++)b(steel,j*1.272-11.4,8.05,-34,.138,2.78,.154).rotation.z=(j%2?1:-1)*.56
  b(dark,0,8.02,-34,24.46,2.33,1.39)
  for(const dz of [-1,1])b(banner,0,8,-34+dz*.718,24.37,2.248,.045)
  for(const y of [6.782,9.246])b(steel,0,y,-34,24.6,.148,1.77)
  b(dark,0,6.282,-33.87,4.65,1.08,.701)
  for(let j=-2;j<3;j++){
    b(steel,j*.877,6.32,-33.497,.757,.892,.077)
    b(dark,j*.877,6.32,-33.441,.687,.84,.1)
    for(const y of [6.12,6.513]) b(led,j*.877,y,-33.378,.286,.234,.03)
  }
  for(const part of stands.children)part.position.z-=29
  // Ribbed grandstands with alternating seat sections and cantilevered canopy.
  for(let i=0;i<16;i++){
    const z=31-i*8
    const start=stands.children.length
    b(concrete,22,2.3,z,11,4.67,7.99)
    b(dark,24.91,7.75,z,1.12,8.2,7.97)
    b(roof,19.55,12.05,z,14.89,.394,7.97).rotation.z=-.113
    b(steel,19.55,11.71,z+3.99,15.04,.342,.142).rotation.z=-.113
    b(white,12.187,12.832,z,.28,.893,7.98)
    b(red,12.04,12.51,z,.12,.262,8)
    b(steel,24.22,8.568,z+.15,.334,8.13,.312).rotation.z=.052
    b(steel,20.46,11.00,z+.15,8.6,.132,.177).rotation.z=-.285
    b(steel,19.21,11.126,z+.15,11.8,.14,.154)
    for(let j=0;j<14;j++){
      const x=15+j*.694,y=2.5+j*.458
      b(concrete,x,y,z,.701,.514,8)
      b((i+Math.floor(j/5))%4===0?red:i%3?dark:steel,x,y+.53,z,.451,.523,6.9)
      b(white,x,y+.117,z+3.6,.707,.821,.7)
    }
    b(dark,14.54,1.232,z,.421,2.46,8)
    b(i%3===1?lightAd:ad,14.28,2.03,z,7.91,1.62,.106).rotation.y=-Math.PI/2
    for(const part of stands.children.slice(start)){
      part.position.x+=6
      part.position.z-=39
    }
    // Pit boxes opposite the main stand
    if(i<9)continue
    b(concrete,-21,3.2,z,11,6.43,8.02)
    b(window,-15.636,5.515,z,1.08,2.18,7.88)
    b(dark,-15.4,2.11,z,.346,3.92,7.65)
    b(white,-15.407,4.274,z,2.02,.471,8.04)
    b(red,-14.357,4.226,z,.12,.13,8.02)
    b(roof,-19.676,6.966,z,12.961,.303,8.01)
    for(let j=0;j<4;j++)b(steel,-15.03,5.516,z-3.98+j*2,.162,2.15,.122)
  }
  const chain=canvasMap(128,128,(c,w,h)=>{
    c.strokeStyle='#333841'; c.lineWidth=3.9;c.beginPath()
    for(let i=-w;i<=w;i+=w/4){
      c.moveTo(i,0);c.lineTo(i+w,h);c.moveTo(i,h);c.lineTo(i+w,0)
    }
    c.stroke()
  })
  chain.wrapS=chain.wrapT=T.RepeatWrapping
  chain.repeat.set(232,3.5)
  const chainMat=flat(0xffffff,{map:chain,side:T.DoubleSide,transparent:true,opacity:.61,depthWrite:false})
  for(const s of [-1,1]){
    const fence=put(stands,new T.PlaneGeometry(232,3.5),chainMat,s*11.863,2.48,-49)
    fence.rotation.y=Math.PI/2
    fence.castShadow=false
    for(let j=0;j<=58;j++){
      const z=67-j*4
      b(steel,s*11.858,2.11,z,.094,4.22,.105)
      b(steel,s*11.641,4.576,z,.081,.93,.086).rotation.z=s*.516
    }
    for(const y of [1.16,3.02,4.18,4.912])b(steel,s*(y>4.8?11.38:11.852),y,-49,.043,.043,232)
    for(let j=0;j<28;j++){
      const z=51-j*6.8
      b(concrete,s*11.706,.594,z,.461,1.188,6.8)
      b(j%3?ad:lightAd,s*11.44,.655,z,5.32,1.064,.031).rotation.y=-s*Math.PI/2
    }
    for(let j=0;j<11;j++){
      const z=22-j*14
      if(s<0 && z>-38)continue
      const x=s*(s>0?18.68:13.12), y=s>0?15.454:9.13
      b(steel,x,y-2,z-(s>0?39:0),.084,5.83,.084)
      b(j%2?red:white,x,y,z-.98-(s>0?39:0),.03,1.19,1.96).rotation.y=.13
    }
  }
  // High mast lights and braking markers at the approach to each major turn.
  for(let i=8;i<count;i+=49){
    const v=onTrack(i,i%2?-14.5:14.5)
    b(steel,v.x,7,v.z,.159,14,.159)
    b(dark,v.x,14.09,v.z,2.82,1.08,.235)
    for(let j=0;j<5;j++)b(white,v.x+j*.537-1.074,14.13,v.z,.497,.919,.269)
  }
  for (const n of [50,100,150]){
    const marker=standard(0xffffff,.82,0,{map:canvasMap(256,144,(c,w,h)=>{
      c.fillStyle='#f0f0ec';c.fillRect(0,0,w,h)
      c.fillStyle='#171717';c.font='900 111px Arial';c.textAlign='center';c.fillText(n,w/2,112)
    })})
    for(const i of [140,256,403,539,694,866,974,1103,1224,1365]){
      const idx=i-Math.round(n/step), p=points[idx]
      const pos=onTrack(idx,points[i].curve>0?-10:10)
      b(marker,pos.x,.82,pos.z,1.52,.86,.088).rotation.y=-p.heading
      b(steel,pos.x,.26,pos.z,.081,.51,.074)
    }
  }
  batch(stands)
  scene.add(stands)
}
function forest(scene){
  const pine=canvasMap(512,1024,(c,w,h)=>{
    c.fillStyle='#342c24';c.fillRect(246,155,20,869)
    for(let j=0;j<310;j++){
      const p=random(), y=8+p*861, side=random()>.5?1:-1, reach=(.49+random()*.51)*(16+p*214)
      const g=23+random()*32+(1-p)*23
      c.strokeStyle='rgb('+g*.66+','+g+','+g*.7+')'
      c.lineWidth=4.3;c.beginPath()
      c.moveTo(256,y);c.lineTo(256+side*reach,y+reach*.395)
      for(let k=0;k<64;k++){
        const r=random(),x=256+side*reach*r, y0=y+reach*r*.395
        const z=(.52+random()*.48)*(.28+1-r)*(6+p*58)
        c.moveTo(x,y0);c.lineTo(x+z*side*.58,y0+z*(random()*2-.9))
      }
      c.stroke()
    }
  })
  const material=flat(0xffffff,{map:pine,alphaTest:.4,side:T.DoubleSide})
  const trees=[]
  for(let j=0;j<1900;j++){
    const a=random()*tau,r=430+random()*310
    const x=268+r*Math.cos(a),z=-47+r*Math.sin(a)
    if(points.some(p=>Math.abs(p.x-x)<19 && Math.abs(p.z-z)<19)) continue
    trees.push([x,z,10+random()*30+12*Math.cos(a*8)])
  }
  for(let i=68;i<count-76;i+=2){
    const p=onTrack(i,(random()<.5?-1:1)*(19+random()*40))
    if(points.some(q=>Math.abs(q.x-p.x)<17 && Math.abs(q.z-p.z)<17))continue
    trees.push([p.x,p.z,6+random()*15])
  }
  const obj=new T.Object3D()
  const mesh=new T.InstancedMesh(new T.PlaneGeometry(1,1),material,trees.length*2)
  const color=new T.Color()
  trees.forEach(([x,z,h],i)=>{
    const a=random()*tau
    for(let j=0;j<2;j++){
      obj.position.set(x,h/2-.25,z)
      obj.scale.set(h*.54,h,1)
      obj.rotation.y=a+j*Math.PI/2
      obj.updateMatrix()
      mesh.setMatrixAt(i*2+j,obj.matrix)
      mesh.setColorAt(i*2+j,color.setScalar(.67+random()*.95))
    }
  })
  scene.add(mesh)
}
export function buildWorld(scene,maps){
  track(scene,maps)
  facilities(scene)
  forest(scene)
}

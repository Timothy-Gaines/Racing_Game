import * as T from 'three'
import {RoundedBoxGeometry} from 'three/addons/geometries/RoundedBoxGeometry.js'
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js'

export const standard=(color,roughness=.6,metalness=0,props={})=>new T.MeshStandardMaterial({color,roughness,metalness,...props})
export const flat=(color,props={})=>new T.MeshBasicMaterial({color,...props})
export function canvasMap(w,h,paint){
  const c=document.createElement('canvas')
  c.width=w;c.height=h
  paint(c.getContext('2d'),w,h)
  const tex=new T.CanvasTexture(c)
  tex.colorSpace=T.SRGBColorSpace
  tex.anisotropy=8
  return tex
}
export function put(parent,geometry,material,x=0,y=0,z=0){
  const mesh=new T.Mesh(geometry,material)
  mesh.position.set(x,y,z)
  mesh.castShadow=mesh.receiveShadow=true
  parent.add(mesh)
  return mesh
}
export function box(parent,m,x,y,z,w,h,d,r=0){
  return put(parent,r?new RoundedBoxGeometry(w,h,d,2,r):new T.BoxGeometry(w,h,d),m,x,y,z)
}
export function cylinder(parent,m,x,y,z,r,h,axis='x',segments=40){
  const c=put(parent,new T.CylinderGeometry(r,r,h,segments),m,x,y,z)
  if(axis==='x') c.rotation.z=-Math.PI/2
  if(axis==='z') c.rotation.x=Math.PI/2
  return c
}
export function tube(parent,m,path,r=.005,segments=6){
  const points=path.map(p=>Array.isArray(p)?new T.Vector3(...p):p)
  return put(parent,new T.TubeGeometry(new T.CatmullRomCurve3(points),Math.max(path.length*2,10),r,segments),m)
}
export function surface(parent,m,n,k,fn){
  const coords=[],uv=[],indices=[]
  for(let j=0;j<=k;j++) for(let i=0;i<=n;i++){
    const a=i/n,b=j/k
    coords.push(...fn(a,b,i,j))
    uv.push(a,b)
    const v=j*(n+1)+i
    if(i<n && j<k) indices.push(v,v+1,v+n+2,v,v+n+2,v+n+1)
  }
  const g=new T.BufferGeometry()
  g.setAttribute('position',new T.Float32BufferAttribute(coords,3))
  g.setAttribute('uv',new T.Float32BufferAttribute(uv,2))
  g.setIndex(indices)
  g.computeVertexNormals()
  m.side=T.DoubleSide
  return put(parent,g,m)
}
// Batch rigid parts by finish, keeping suspension and steering transforms independent.
export function batch(group){
  const sets=new Map()
  for(const mesh of [...group.children]){
    if(!mesh.isMesh || mesh.material.transparent) continue
    mesh.updateMatrix()
    const g=mesh.geometry.index?mesh.geometry.toNonIndexed():mesh.geometry
    g.applyMatrix4(mesh.matrix)
    const key=mesh.material
    if(!sets.has(key))sets.set(key,[])
    sets.get(key).push(g)
    group.remove(mesh)
  }
  for(const [m,gs] of sets) put(group,mergeGeometries(gs),m)
}
export const mix=(x,y,t)=>x+(y-x)*t
export function sample(table,x){
  for(let i=1;i<table.length;i++){
    const b=table[i],a=table[i-1]
    if(x<=b[0])return mix(a[1],b[1],Math.max(0,(x-a[0])/(b[0]-a[0])))
  }
  return table[table.length-1][1]
}

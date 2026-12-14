import { CatmullRomCurve3, Vector3 } from 'three'

// Coordinates in metres. The grid faces north (-Z), positive offsets go right.
const controls = [
  [0,0], [0,-150], [1,-275], [27,-340], [110,-378], [225,-375],
  [271,-338], [273,-290], [222,-249], [153,-215], [134,-168],
  [171,-118], [239,-109], [321,-164], [409,-253], [477,-274],
  [552,-245], [589,-162], [567,-68], [480,37], [470,107],
  [497,171], [484,223], [424,238], [337,191], [304,139],
  [308,67], [280,29], [236,33], [211,92], [208,207],
  [180,279], [113,303], [42,277], [2,195], [0,105]
]
const path = new CatmullRomCurve3(controls.map(([x,z]) => new Vector3(x,0,z)), true)
path.arcLengthDivisions = 6000
export const length = path.getLength()
export const count = Math.round(length / 2)
export const step = length / count
export const halfWidth = 7.25
export const wall = 11.5
export const clamp = (x,lo,hi) => Math.min(hi,Math.max(lo,x))
export const wrap = i => ((i % count) + count) % count
export const points = Array.from({length:count}, (_,i)=>{
  const {x,z} = path.getPointAt(i/count)
  const t = path.getTangentAt(i/count)
  return {x,z,dx:t.x,dz:t.z,heading:Math.atan2(t.x,-t.z)}
})
for (let i=0;i<count;i++){
  const a=points[wrap(i-5)], b=points[wrap(i+5)]
  points[i].curve = (a.dx*b.dz-a.dz*b.dx)/(10*step)
}
export function onTrack(i,offset=0,h=0) {
  const p=points[wrap(i)]
  return new Vector3(p.x-offset*p.dz,h,p.z+offset*p.dx)
}

export function project(x,z,near=0,range=5){
  let dist=Infinity, index=0, fraction=0
  for (let i=near-range; i<=near+range; i++){
    const a=points[wrap(i)],b=points[wrap(i+1)]
    const dx=b.x-a.x, dz=b.z-a.z
    const t=clamp(((x-a.x)*dx+(z-a.z)*dz)/(dx*dx+dz*dz),0,1)
    const d=(x-a.x-t*dx)**2+(z-a.z-t*dz)**2
    if (d<dist){ dist=d; index=wrap(i); fraction=t }
  }
  const a=points[index],b=points[wrap(index+1)]
  const heading=Math.atan2(b.x-a.x,a.z-b.z)
  const offset=(x-a.x)*Math.cos(heading)+(z-a.z)*Math.sin(heading)
  return {index,offset,heading,s:(index+fraction)*step,curve:a.curve+(b.curve-a.curve)*fraction}
}

export function curb(curve,offset){
  return Math.abs(curve)>.004 && curve*offset>0
}

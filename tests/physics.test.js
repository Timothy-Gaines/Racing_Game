import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {length, points, project, onTrack} from '../src/circuit.js'
import {Car, stock, horsepower} from '../src/physics.js'

test('the two renderers use the same original car and path',()=>{
  const glb=readFileSync('native/assets/k34.glb')
  assert.ok(glb.equals(readFileSync('public/assets/kaisei.glb')))
  assert.equal(glb.toString('ascii',0,4),'glTF')
  const json=JSON.parse(glb.toString('utf8',20,20+glb.readUInt32LE(12)))
  const names=new Set(json.nodes.map(n=>n.name))
  for(const name of ['Paint__Bonnet','Paint__Roof','Paint__Door_L','Paint__Door_R',
    'Paint__Fender_L','Paint__Fender_R','Paint__RearBumper','Paint__FrontBumper',
    'Glass','Glass__Windscreen','Wipers','WheelRim__Split','WheelRubber','WheelRotor','Caliper','Forearm','UpperArm','SteerRim','Grip','Helmet'])
    assert.ok(names.has(name),name)
  const path=JSON.parse(readFileSync('native/assets/path.json','utf8'))
  assert.equal(path.length,points.length)
  for (let j=0;j<path.length;j+=23){
    assert.ok(Math.hypot(path[j][0]-points[j].x,path[j][1]-points[j].z)<.001)
  }
})
test('projection across the start line keeps the correct side',()=>{
  assert.ok(Math.abs(length-2987)<1)
  for(let i=-24;i<points.length;i+=7){
    const p=onTrack(i,2.5)
    assert.ok(Math.abs(project(p.x,p.z,i).offset-2.5)<.04)
  }
})
test('the grid remains untimed until a pedal is applied',()=>{
  const car=new Car()
  for(let i=0;i<240;i++)car.tick()
  assert.equal(car.elapsed,0)
  for(let i=0;i<600;i++)car.tick({gas:1})
  assert.ok(car.gear>=2 && car.u>24 && car.boost>.5)
  assert.ok(car.wheels.every(w=>Number.isFinite(w.load) && w.load>0))
  car.reset()
  assert.equal(car.distance,0)
  assert.equal(car.u,0)
})
test('changing boost affects measured performance',()=>{
  const fast=new Car(), slow=new Car({boost:0})
  assert.ok(horsepower(fast.t)>horsepower(slow.t))
  for(let i=0;i<600;i++){
    fast.tick({gas:1})
    slow.tick({gas:1})
  }
  assert.ok(fast.distance>slow.distance && fast.u>slow.u)
  assert.equal(stock.boost,.95)
})
test('reversing over the line and pulling forward does not count as a lap',()=>{
  const car=new Car()
  for(let i=0;i<310;i++)car.tick({brake:1})
  assert.equal(car.gear,0)
  assert.ok(car.distance<0)
  for(let i=0;i<790;i++)car.tick({gas:1})
  assert.ok(car.u>0 && car.distance>0)
  assert.equal(car.completed,null)
})

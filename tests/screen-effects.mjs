import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'

const source=readFileSync('main.swift','utf8')
const placement=source.slice(source.indexOf('func playFullScreen('),source.indexOf('func play(_ smash:Bool)'))
assert.match(placement,/panel\.isOnActiveSpace,let display=panel\.screen/)
assert.match(placement,/setFrame\(display\.frame,/)
assert.doesNotMatch(placement,/NSScreen\.(screens|main)|canJoinAllSpaces|moveToActiveSpace/)
const script=source.match(/let screenEffectHTML=#"""[\s\S]*?<script>([\s\S]*?)<\/script>/)[1]
for(const [title,id,scene] of [['来财来财',25,'coins'],['击破黑暗',26,'shatter']]){
  assert(source.includes(`("${title}",${id})`) && source.includes(`selectItem(${id})">${title}`))
  assert(source.includes(`case ${id}: glass.playFullScreen(.${scene})`))
  for(const [width,height,reduced] of [[1920,1080,false],[900,1600,true]]){
    const calls=[]
    const context=new Proxy({createLinearGradient:()=>({addColorStop(){}})}, {
      get(target,key){return target[key] ?? ((...args)=>calls.push([key,...args]))}
    })
    const makeCanvas=()=>({getContext:()=>context}),canvas=makeCanvas()
    let pending
    runInNewContext(script,{
      innerWidth:width,innerHeight:height,devicePixelRatio:2,
      matchMedia:()=>({matches:reduced}),performance:{now:()=>0},Date:{now:()=>1000},
      document:{documentElement:{dataset:{scene,start:'1000',ink:String(reduced)}},querySelector:()=>canvas,createElement:makeCanvas},
      requestAnimationFrame:callback=>{assert(!pending);pending=callback}
    })
    assert(Math.max(canvas.width,canvas.height)<=3200)
    function frame(at){
      calls.length=0
      const draw=pending;pending=undefined;draw(at)
      assert.deepEqual(calls[0],['clearRect',0,0,width,height])
    }
    frame(-10);assert.equal(calls.length,1)
    frame(1100)
    const draws=calls.filter(([method])=>method===(scene==='coins'?'drawImage':'fill'))
    assert(draws.length>1)
    if(scene==='shatter'){
      const initial=calls.filter(([method])=>method==='translate')
      frame(2150)
      assert.notDeepEqual(calls.filter(([method])=>method==='translate'),initial)
    }
    frame(5000);assert.equal(calls.length,1);assert.equal(pending,undefined)
  }
  console.log(`${title}: menu routing, drawing and cleanup passed`)
}

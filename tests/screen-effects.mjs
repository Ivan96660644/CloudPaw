import assert from 'node:assert/strict'
import {readFileSync,mkdtempSync,writeFileSync,rmSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {createContext,runInContext} from 'node:vm'

const source=readFileSync('main.swift','utf8')
const dir=mkdtempSync(join(tmpdir(),'cloudpaw-show-wallet-'))
try {
  const file=join(dir,'wallet.swift')
  writeFileSync(file,source.slice(source.indexOf('struct CoinWallet {'),source.indexOf('var wallet=CoinWallet'))+`
var account=CoinWallet(ledger:["balance":2,"bond":7,"prior-day":1])
precondition(account.debit(1) && account.debit(1) && !account.debit(1) && !account.debit(-1))
precondition(account.ledger==["balance":0,"bond":7,"prior-day":1])
precondition(account.credit("today",60,0,0) && account.spend(1) && account.balance==0 && account.bond==8)
`)
  execFileSync('swift',['-module-cache-path',join(tmpdir(),'CloudPawModules'),file],{stdio:'inherit'})
} finally {rmSync(dir,{recursive:true,force:true})}
const placement=source.slice(source.indexOf('func playFullScreen('),source.indexOf('func play(_ smash:Bool)'))
assert.match(placement,/cloudPawWindow\.isOnActiveSpace,let display=cloudPawWindow\.screen/)
assert.match(placement,/setFrame\(display\.frame,/)
assert.doesNotMatch(placement,/NSScreen\.(screens|main)|canJoinAllSpaces|moveToActiveSpace/)
const script=source.match(/let screenEffectHTML=#"""[\s\S]*?<script>([\s\S]*?)<\/script>/)[1]
assert.equal((placement.match(/wallet\.debit\(1\)/g)||[]).length,1)
assert.match(placement,/case \.success[\s\S]*wallet\.debit\(1\)[\s\S]*forKey:"pawCoins"[\s\S]*screen\.orderFrontRegardless/)
for(const [title,id,scene] of [['来财来财',25,'coins'],['击破黑暗',26,'shatter'],['一起来看流星雨',27,'meteors'],['下雪了',28,'snow']]){
  assert(source.includes(`("${title} · 1 金币",${id})`) && source.includes(`selectItem(${id})">${title} · 1 金币`))
  assert(source.includes(`case ${id}: glass.playFullScreen(.${scene})`))
  for(const [width,height,reduced] of [[1920,1080,false],[900,1600,true]]){
    const calls=[]
    const context=new Proxy({createLinearGradient:()=>({addColorStop(){}})}, {
      get(target,key){return target[key] ?? ((...args)=>calls.push([key,...args]))}
    })
    const makeCanvas=()=>({getContext:()=>context}),canvas=makeCanvas()
    let pending
    const sandbox=createContext({
      innerWidth:width,innerHeight:height,devicePixelRatio:2,
      matchMedia:()=>({matches:reduced}),performance:{now:()=>0},Date:{now:()=>1000},
      document:{documentElement:{dataset:{scene,start:'1000',ink:String(reduced)}},querySelector:()=>canvas,createElement:makeCanvas},
      requestAnimationFrame:callback=>{assert(!pending);pending=callback}
    })
    runInContext(script,sandbox);assert.equal(pending,undefined)
    const duration=runInContext('startScene(.77,.84)',sandbox);assert(duration>0);assert.equal(runInContext('startScene(.77,.84)',sandbox),0)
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
    if(scene==='meteors'){
      frame(3500);assert(calls.some(([op,x,y])=>op==='translate'&&Math.abs(x-width/2)<.001&&Math.abs(y-height/2)<.001));assert(calls.some(([op,x,y,r])=>op==='arc'&&r===4.2))
    }
    if(scene==='snow'){
      frame(1600);assert(calls.some(([op,x])=>op==='translate'&&x===-36));frame(5700)
      assert(calls.some(([op,x,y])=>op==='translate'&&Math.abs(x-(width*.77-32))<.001&&Math.abs(y-(height*.84-48))<.001))
    }
    frame(duration*1000+1);assert.equal(calls.length,1);assert.equal(pending,undefined)
  }
  console.log(`${title}: menu routing, drawing and cleanup passed`)
}

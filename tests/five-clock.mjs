import assert from 'node:assert/strict'
import {existsSync,readFileSync} from 'node:fs'
import {createContext,runInContext} from 'node:vm'

const page=existsSync('main.swift')?readFileSync('main.swift','utf8').split('let fiveHTML=#"""')[1].split('\n"""#')[0]:readFileSync('src/assets/five.html','utf8')
const script=page.match(/<script>([\s\S]*?)<\/script>/)[1].replace(/let excel=[^\n]+/,'let excel=false')
function player(){
  let time=0
  const events=[],elements=new Map(),element=()=>({classList:{toggle(){},remove(){}},appendChild(){},setAttribute(){},focus(){},textContent:'',checked:false})
  const byKey=key=>{if(!elements.has(key))elements.set(key,element());return elements.get(key)}
  const context=createContext({document:{getElementById:byKey,body:element(),querySelector:byKey,createElement:element,addEventListener(){}},
    performance:{now:()=>time},webkit:{messageHandlers:{five:{postMessage:event=>events.push(event)}}},setTimeout:()=>1,clearTimeout(){}})
  const run=command=>runInContext(command,context)
  run(script)
  return {events,run,byKey,at(value){time=value},pair(timed){run(`mode(true);$('timed').checked=${timed};pair('ABCDEFG234')`)},
    receive(event){run(`receive(${JSON.stringify(event)})`)},count(event){return events.filter(item=>event===item).length}}
}
function match(timed=true){
  const black=player(),white=player();for(const [peer,color] of [[black,'black'],[white,'white']]){
    peer.pair(timed);assert.equal(peer.events.at(-1),`${timed?'join30':'join'}:ABCDEFG234`);assert.equal(peer.run('deadline'),null)
    peer.receive(color+(timed?'30':''));assert.equal(peer.run('connected'),true)
  }
  return [black,white]
}
{
  const [black,white]=match()
  black.at(14999);black.run('clockTick()');assert.equal(black.count('clock:warn'),0)
  black.at(15000);black.run("clockTick();clockTick();$('look').onclick();draw()");assert.equal(black.count('clock:warn'),1)
  white.at(30001);white.run('clockTick()');assert.equal(white.count('netWin'),0);assert.equal(white.count('clock:warn'),0)
  black.at(29999);black.run('play(112)');assert.equal(black.events.at(-1),'m.1.0.112');white.receive('m.1.0.112')
  assert.equal(white.run('deadline'),60001);white.at(45001);white.run('clockTick();play(112)');assert.equal(white.count('clock:warn'),1);assert.equal(white.run('deadline'),60001)
  white.at(60001);white.run('play(113);clockTick();play(114)');assert.equal(white.count('f.1.1'),1);assert.equal(white.count('netLose'),1)
  black.receive('f.1.0');assert.equal(black.count('netWin'),0);black.receive('f.1.1');black.receive('f.1.1');black.receive('m.1.1.113')
  assert.equal(black.count('netWin'),1);assert.equal(black.run('moves.length'),1);assert.equal(black.run('deadline'),null)
  black.run("$('again').onclick()");white.receive('r.1');white.run("$('again').onclick()");black.receive('r.1');assert.equal(black.run('round'),2)
  black.receive('f.1.0');white.receive('m.1.0.112');assert.equal(white.run('moves.length'),0);assert.equal(black.run('flagged'),0)
  black.at(45000);black.run('clockTick()');assert.equal(black.count('clock:warn'),2)
  black.receive('lost');black.at(90000);black.run('clockTick()');assert.equal(black.count('netLose'),0)
}
{
  const [black,white]=match();black.at(30000);black.run('play(0)');white.receive('f.1.0');assert.equal(black.count('netLose'),1);assert.equal(white.count('netWin'),1)
  assert.equal(black.run('moves.length'),0);assert.equal(black.count('clock:warn'),0)
  const peer=player();peer.pair(true);peer.receive('black');assert.equal(peer.run('connected'),false)
  peer.receive('rules');assert.equal(peer.byKey('timed').disabled,false);assert.match(peer.byKey('msg').textContent,/规则不同/)
}
for(const timed of [false,true]){
  const [black,white]=match(timed)
  for(const [ply,cell] of [0,15,1,16,2,17,3,18,4].entries()){
    const [from,to]=ply%2?[white,black]:[black,white];from.run(`play(${cell})`);to.receive(timed?`m.1.${ply}.${cell}`:String(cell))
  }
  black.at(100000);black.run('clockTick()');assert.equal(black.count('netWin'),1);assert.equal(white.count('netLose'),1);assert.equal(black.run('deadline'),null)
  if(!timed)assert.equal(black.count('clock:on'),0)
  black.run('mode(false);play(22)');assert.equal(black.run('deadline'),null);assert.equal(black.run('moves.length'),1)
}
console.log('Five: timed/legacy rooms, 15s once per turn, legal moves, exact deadline, late delivery, rematch, disconnect and single scoring passed')

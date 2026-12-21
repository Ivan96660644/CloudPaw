// Run from the repository root with node tests/traits.mjs on the development Mac.
import assert from 'node:assert/strict'
import {readFileSync, mkdtempSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {execFileSync} from 'node:child_process'
const source=readFileSync('main.swift','utf8')
function between(a,b){
  const start=source.indexOf(a),end=source.indexOf(b,start)
  assert(start>=0 && end>start)
  return source.slice(start,end)
}
assert.doesNotMatch(between('func behave(){','var checkedWeb=false'),/["']flat["']|loafUntil\s*=/)
assert.equal((source.match(/act\(["']flat["']/g)||[]).length,1)
assert.match(source,/case 5:\s*guard !milk && !napping[\s\S]*?js\("act\('flat',8000\)"\)/)
const dir=mkdtempSync(join(tmpdir(),'CloudPaw-traits-'))
const script=join(dir,'pools.swift')
writeFileSync(script,`
import Foundation
var salary=false,milk=false,pup=false,sheep=false,frog=false,running=false,personality=0
${between('let signatureFaces=', 'var askingUntil=')}
for skin in 0..<7 {
    salary=skin==2; milk=skin==3; pup=skin==4; frog=skin==5; sheep=skin==6
    precondition(emoteIDs.count==emotes.count && Set(emoteIDs).count==emotes.count)
    var natural=Set<Int>()
    var pool=Set<Int>()
    for p in 0..<5 {
        for hour in 0..<24 {
            for work in [false,true] {
                let ids=idleChoices(p,pay:salary,mouse:milk,dog:pup,amphibian:frog,lamb:sheep,hour:hour,working:work)
                precondition(Set(ids).count>1 && Set(ids).isSubset(of:Set(emoteIDs)))
                precondition(!ids.contains(74) || (6..<11).contains(hour))
                precondition(!ids.contains(75) || hour>=21 || hour<6)
                precondition(!ids.contains(work ? 45:41))
                if !work && hour==12 {natural.formUnion(ids)}
                pool.formUnion(ids)
            }
        }
    }
    if salary {precondition(Set(149...160).isSubset(of:natural))}
    if frog {precondition(Set(137...148).isSubset(of:natural))}
    print(String(decoding:try! JSONEncoder().encode([emoteIDs,pool.sorted()]),as:UTF8.self))
}
`)
const results=execFileSync('swift',['-module-cache-path',join(tmpdir(),'CloudPawModules'),script],{encoding:'utf8'}).trim().split('\n').map(JSON.parse)
const [common,pay,mouse,dog,frog]=new Function(between('const reactions=', 'let previousReaction=')+'return [reactions,salaryReactions,milkReactions,pupReactions,frogReactions]')()
const total=new Set()
for(const [index,[ids,idle]] of results.entries()){
  const covered=new Set([...idle,0,7,8,12,14]) // reach, dizzy, annoyed, delighted, angry
  for(const table of [common,[null,null,pay,mouse,dog,frog][index]].filter(Boolean)){
    assert.deepEqual(Object.keys(table),Object.keys(common))
    for(const rows of Object.values(table)){
      assert.equal(rows.length,5)
      for(const row of rows){
        assert(row.length>0)
        row.forEach(id=>covered.add(id))
      }
    }
  }
  assert.deepEqual(covered,new Set(ids))
  ids.forEach(id=>total.add(id))
  console.log(['jelly','ink','salary','milk','pup','frog','sheep'][index],covered.size)
}
const expected=Array.from({length:169},(_,i)=>i)
assert.equal(results[0][0].length,41)
assert.deepEqual(total,new Set(expected))

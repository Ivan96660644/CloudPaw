import {readFileSync,mkdtempSync,writeFileSync,existsSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {execFileSync} from 'node:child_process'
import assert from 'node:assert/strict'
const source=readFileSync('main.swift','utf8')
const log=source.slice(source.indexOf('struct LetterArt:'),source.indexOf('enum PetMail {'))
const entries=JSON.parse(readFileSync('Album/catalog.json','utf8'))
assert.equal(new Set(entries.map(a=>a.id)).size,entries.length)
for(const a of entries)assert(existsSync('Album/'+a.id+'.png'))
for(const skin of ['jelly','ink','salary','milk','pup','frog','sheep'])assert(existsSync('Album/Weekly/'+skin+'.jpg'))
assert(!source.includes('WeeklyWindow')&&!source.includes('add("工作周报"'))
const test=join(mkdtempSync(join(tmpdir(),'cloudpaw-mail-')),'test.swift')
writeFileSync(test,`import Foundation
${log}
let arts=try! JSONDecoder().decode([LetterArt].self,from:Data(contentsOf:URL(fileURLWithPath:"Album/catalog.json")))
var old=MailLog(["2026-12-10","2026-12-11"])
precondition(old.ids==["cloud","sea"])
precondition(!old.deliver(on:"2026-12-10",theme:"pup",from:arts))
precondition(old.deliver(on:"2026-12-18",theme:"milk",from:arts))
precondition(old.unusedCount(in:arts)==arts.count-3)
precondition(old.dates.count==3 && old.ids.prefix(2)==["cloud","sea"])
for theme in ["ink","salary","milk","frog","jelly","pup"] {
 var box=MailLog([])
 for n in 1...arts.count*3 {
    let day=String(format:"%04d",n)
    precondition(box.deliver(on:day,theme:theme,from:arts))
    box=try! JSONDecoder().decode(MailLog.self,from:JSONEncoder().encode(box))
    precondition(!box.deliver(on:day,theme:"ink",from:arts))
    precondition(box.unusedCount(in:arts)==max(0,arts.count-n))
    if n==1 {precondition(arts.contains{$0.id==box.ids[0] && $0.themes.contains(theme)})}
    if n%arts.count==0 {precondition(Set(box.ids.suffix(arts.count)).count==arts.count)}
 }
}
print("Mail history, palettes and three rounds passed")
let oldHistory=Data(#"{"dates":["2026-12-20"],"ids":["star"]}"#.utf8)
var inbox=try JSONDecoder().decode(MailLog.self,from:oldHistory)
let card=WeeklyPostcard(week:"2026-12-14",end:"2026-12-20",delivered:"2026-12-21",skin:"sheep",grade:"green",total:2000)
precondition(inbox.deliver(card) && !inbox.deliver(on:"2026-12-21",theme:"ink",from:arts))
let change=WeeklyPostcard(week:card.week,end:card.end,delivered:"2026-12-22",skin:"frog",grade:"green",total:2000)
inbox=try JSONDecoder().decode(MailLog.self,from:JSONEncoder().encode(inbox))
precondition(!inbox.deliver(change) && inbox.postcards?.first?.skin=="sheep" && inbox.postcards?.count==1)
precondition(inbox.keys==["2026-12-20","week:2026-12-14"] && inbox.ids==["star"])
precondition(inbox.deliver(on:"2026-12-22",theme:"frog",from:arts))
var upgraded=MailLog(["2026-12-21"])
precondition(upgraded.deliver(card) && Set(upgraded.keys).count==2 && upgraded.ids==["cloud"])
print("Weekly postcards: migration, daily-mail coexistence, stable identity, skin and restart passed")
`)
execFileSync('swift',['-module-cache-path',join(tmpdir(),'CloudPawModules'),test],{stdio:'inherit'})

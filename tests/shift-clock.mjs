import {readFileSync, mkdtempSync, writeFileSync, rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {execFileSync} from 'node:child_process'

const source=readFileSync('main.swift','utf8')
const model=source.slice(source.indexOf('struct ShiftClock {'),source.indexOf('let shiftClock='))
const dir=mkdtempSync(join(tmpdir(),'CloudPaw-shift-'))
try {
  const file=join(dir,'shift.swift')
  writeFileSync(file,`import Foundation
${model}
let domain="CloudPaw-shift-test-"+UUID().uuidString
let store=UserDefaults(suiteName:domain)!
defer { store.removePersistentDomain(forName:domain) }
var calendar=Calendar(identifier:.gregorian)
calendar.timeZone=TimeZone(identifier:"Asia/Singapore")!
let dates=DateFormatter(); dates.calendar=calendar; dates.locale=Locale(identifier:"en_US_POSIX"); dates.timeZone=calendar.timeZone; dates.dateFormat="yyyy-MM-dd"
let clock=ShiftClock(store:store,dates:dates,calendar:calendar)
func instant(_ day:Int,_ hour:Int,_ minute:Int,_ second:Int=0)->Date {
    calendar.date(from:DateComponents(year:2026,month:12,day:day,hour:hour,minute:minute,second:second))!
}
clock.recordStart(at:instant(21,9,0),active:false)
precondition(clock.countdown(at:instant(21,9,0))=="待开始")
clock.recordStart(at:instant(21,11,29,59),active:true)
precondition(clock.countdown(at:instant(21,16,20))=="01:40")
clock.recordStart(at:instant(21,17,0),active:false)
clock.recordStart(at:instant(21,17,5),active:true)
let reopened=ShiftClock(store:UserDefaults(suiteName:domain)!,dates:dates,calendar:calendar)
precondition(reopened.countdown(at:instant(21,17,5))=="00:55")
precondition(reopened.countdown(at:instant(21,18,0))=="00:00")
precondition(reopened.countdown(at:instant(21,19,1))=="-01:01")
precondition(clock.countdown(at:instant(22,0,0))=="待开始")
clock.recordStart(at:instant(22,11,30),active:true)
precondition(clock.countdown(at:instant(22,16,20))=="04:40")
precondition(clock.countdown(at:instant(22,21,1))=="-00:01")
clock.recordStart(at:instant(23,23,10),active:true)
precondition(clock.countdown(at:instant(23,23,10))=="-02:10")
clock.recordStart(at:instant(24,0,0),active:true)
precondition(clock.countdown(at:instant(24,0,0))=="18:00")
store.set(6*3600,forKey:"2026-12-25")
clock.recordStart(at:instant(25,17,0),active:true)
precondition(clock.countdown(at:instant(25,17,0))=="01:00")
store.set(3600,forKey:"2026-12-26")
clock.recordStart(at:instant(26,17,0),active:true)
precondition(clock.countdown(at:instant(26,17,0))=="04:00")
print("Shift clock: cutoff, pause/resume, restart, overtime, rollover and legacy hours passed")
precondition(clock.workMinutes(at:instant(21,17,30))==450)
precondition(clock.workMinutes(at:instant(21,18,15))==495)
precondition(clock.workMinutes(at:instant(22,21,15))==495)
precondition(clock.workMinutes(at:instant(27,17,0))==nil)
clock.saveWork(at:instant(21,18,15));clock.saveWork(at:instant(21,18,16))
precondition(store.integer(forKey:"workMinutes.2026-12-21")==496)
let journal=WorkJournal(clock:clock)
store.set(3600,forKey:"2026-12-14");store.set(120,forKey:"workMinutes.2026-12-15");store.set(0,forKey:"workMinutes.2026-12-16")
store.set(500,forKey:"workMinutes.2026-12-20")
precondition(journal.generate(at:instant(21,0,0)))
let archive=journal.history["2026-12-14"]!
let weekly=try JSONDecoder().decode(WorkReport.self,from:archive)
precondition(weekly.end=="2026-12-20" && weekly.total==680)
let summary=try JSONSerialization.jsonObject(with:archive) as! [String:Any]
precondition(Set(summary.keys)==Set(["end","total","days"]))
precondition(weekly.days!.map(\\.minutes)==[60,120,0,nil,nil,nil,500])
precondition(weekly.days!.map(\\.date)==(14...20).map{"2026-12-"+String($0)})
let oldDays=(14...20).map{["date":"2026-12-"+String($0),"minutes":10,"legacy":false] as [String:Any]}
let oldBytes=try JSONSerialization.data(withJSONObject:["days":oldDays])
let oldReport=try JSONDecoder().decode(WorkReport.self,from:oldBytes)
precondition(oldReport.total==70 && oldReport.end==weekly.end && oldReport.days?.last?.minutes==10)
let oldSummary=try JSONEncoder().encode(WorkReport(end:weekly.end,total:weekly.total))
store.set(["2026-12-14":oldSummary],forKey:"workReport.history")
journal.restoreDailySnapshots()
let restored=journal.history["2026-12-14"]!,restoredReport=try JSONDecoder().decode(WorkReport.self,from:restored)
precondition(restoredReport.days!.map(\\.minutes)==weekly.days!.map(\\.minutes))
store.set(999,forKey:"workMinutes.2026-12-20")
journal.restoreDailySnapshots()
precondition(!WorkJournal(clock:reopened).generate(at:instant(27,23,59)) && journal.history["2026-12-14"]==restored)
store.set(["2026-12-14":oldSummary],forKey:"workReport.history")
journal.restoreDailySnapshots()
precondition(journal.history["2026-12-14"]==oldSummary)
precondition(journal.generate(at:instant(30,12,0)) && journal.history["2026-12-21"] != nil)
let january=calendar.date(from:DateComponents(year:2027,month:1,day:4))!
precondition(journal.generate(at:january))
let crossYear=try JSONDecoder().decode(WorkReport.self,from:journal.history["2026-12-28"]!)
precondition(crossYear.end=="2027-01-03" && crossYear.total==0 && crossYear.days?.count==7 && crossYear.days?.first?.date=="2026-12-28")
for (minutes,grade) in [(1979,"fish"),(1980,"green"),(2280,"green"),(2281,"yellow"),(2400,"yellow"),(2401,"red")] {
    precondition(WorkReport(end:"test",total:minutes).grade==grade)
}
print("Weekly report: formula, daily snapshots, grades, Monday/Sunday, late opening, archives and year rollover passed")
`)
  execFileSync('swift',['-module-cache-path',join(tmpdir(),'CloudPawModules'),file],{stdio:'inherit'})
} finally { rmSync(dir,{recursive:true,force:true}) }

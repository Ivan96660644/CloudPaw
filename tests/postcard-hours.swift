import Cocoa
import WebKit

let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let folder=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("Album",isDirectory:true)

final class PostcardHoursCheck:NSObject,WKNavigationDelegate {
    let page=WKWebView(frame:NSMakeRect(0,0,440,580))
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){
        page.evaluateJavaScript("""
        (()=>{
          const key='week:2026-12-14', values=['01:00','00:00','未记录','07:30','08:15','未记录','未记录'];
          const days=values.map((value,index)=>['2026-12-'+(14+index),value]);
          const weekly=['salary','小笺','寄语','weekly',key,'fish','2026-12-14 — 2026-12-20','16 小时 45 分'];
          receive(['2026-12-20','2026-12-21'],'小云',[],[['cloud','日常来信','短笺','local','2026-12-20'],weekly],'jelly',{[key]:days});
          show(1);
          const actual=Array.from(document.querySelectorAll('#daily dd'),item=>item.textContent);
          if(actual.join()!==values.join()||find('#daily').hidden||!find('#daily p').hidden||!find('#hours').textContent.includes('16 小时 45 分'))return false;
          if(!find('#daily dt').textContent.includes('周一12-14')||!find('#daily dl div:last-child dt').textContent.includes('周日12-20'))return false;
          show(0);if(!find('#daily').hidden||find('#daily dl').children.length)return false;
          receive(['2026-12-21'],'小云',[],[weekly],'ink');show(0);
          return !find('#daily p').hidden&&find('#daily dl').children.length===0;
        })()
        """){result,error in
            guard error==nil,result as? Bool==true else{print("Postcard hours check failed:",error as Any);exit(1)}
            print("Postcard hours: seven dates, zero vs missing, ordinary mail and summary-only fallback passed");exit(0)
        }
    }
}
let check=PostcardHoursCheck();check.page.navigationDelegate=check
check.page.loadFileURL(folder.appendingPathComponent("index.html"),allowingReadAccessTo:folder)
DispatchQueue.main.asyncAfter(deadline:.now()+15){exit(2)}
app.run()

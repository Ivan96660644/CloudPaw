import Cocoa
import WebKit
let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let source=try String(contentsOfFile:"main.swift",encoding:.utf8)
func embedded(_ name:String)->String {source.components(separatedBy:"let "+name+"=#\"\"\"\n")[1].components(separatedBy:"\n\"\"\"#")[0]}
final class Check:NSObject,WKNavigationDelegate {
    let page=WKWebView(frame:NSMakeRect(0,0,224,222))
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){
        page.evaluateJavaScript("""
        (()=>{for(const skin of ['','ink','salary','milk','pup','frog','sheep']){
          document.documentElement.className=skin;housePunch(1);if(!houseGlove?.isConnected)return false;
          housePunch(-1,true);if(houseGlove||!houseMoves.length)return false;
          for(const [index,effect] of ['coins','shatter','meteors','snow'].entries()){
            houseScene(effect,index,1);if(index>1&&(mode!=='skywatch'||skyLineAt!==0))return false;
            if(!el('note').textContent)return false;endSkyWatch();if(mode==='skywatch')return false;
          }}return true})()
        """){value,error in guard value as? Bool==true else{print(error as Any);exit(1)};print("Seven visitor skins, boxing/recoil, four ensemble reactions and cleanup passed");exit(0)}
    }
}
let check=Check();check.page.navigationDelegate=check
check.page.loadHTMLString("<!doctype html><html data-wear='0'><head><style>"+embedded("inkCSS")+"</style>"+embedded("petHTML"),baseURL:nil)
DispatchQueue.main.asyncAfter(deadline:.now()+15){exit(2)};app.run()

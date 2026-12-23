import Cocoa
import WebKit

let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let source=try String(contentsOfFile:"main.swift",encoding:.utf8)
func embedded(_ name:String)->String {source.components(separatedBy:"let "+name+"=#\"\"\"\n")[1].components(separatedBy:"\n\"\"\"#")[0]}
final class SkyCheck:NSObject,WKNavigationDelegate {
    let page=WKWebView(frame:NSMakeRect(0,0,800,500))
    var scenes=["coins","shatter","meteors","snow","pet"]
    func next(){
        guard let scene=scenes.first else{exit(0)}
        let html=scene=="pet" ? "<!doctype html><html data-wear='0'><head><style>"+embedded("inkCSS")+"</style>"+embedded("petHTML") : "<!doctype html><html data-scene='\(scene)' data-ink='false'>"+embedded("screenEffectHTML")
        page.loadHTMLString(html,baseURL:nil)
    }
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){
        let sky="""
        (()=>{const duration=startScene(.77,.84);if(!duration||startScene(.77,.84)!==0)return false;
          function pixels(at){frame(offset+at);const bytes=brush.getImageData(0,0,canvas.width,canvas.height).data;let count=0;
            for(let index=3;index<bytes.length;index+=32)if(bytes[index]>10)count++;return count}
          return pixels(duration*500)>0&&pixels((duration+1)*1000)===0})()
        """
        let pet="""
        (()=>{const real=Date.now;let time=real();Date.now=()=>time;
          for(const skin of ['', 'ink','salary','milk','pup','frog','sheep']){
            document.documentElement.className=skin;watchSky('snow',-1);time+=2300;
            frame(12,11,false,0,false,false,0,0,0,0);
            if(mode!=='skywatch'||skyLineAt!==0||!el('note').textContent.endsWith('斗转星移下，又下雪了。')||!el('gaze').style.transform.includes('-6px'))return false;
            endSkyWatch();if(classes.contains('skywatch')||el('note').style.opacity!=='0')return false;
            watchSky('meteors',1);if(skyLineAt!==0)return false;endSkyWatch();
          }Date.now=real;return true})()
        """
        page.evaluateJavaScript(scenes.first=="pet" ? pet:sky){value,error in
            guard value as? Bool==true else{print(value as Any,error as Any);exit(1)}
            print(self.scenes.removeFirst(),"WebKit passed");self.next()
        }
    }
}
let probe=SkyCheck();probe.page.navigationDelegate=probe;probe.next()
DispatchQueue.main.asyncAfter(deadline:.now()+20){exit(2)};app.run()

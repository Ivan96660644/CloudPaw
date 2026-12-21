import Cocoa
import WebKit

let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let source=try String(contentsOfFile:"main.swift",encoding:.utf8)
func embedded(_ name:String)->String {
    source.components(separatedBy:"let "+name+"=#\"\"\"\n")[1].components(separatedBy:"\n\"\"\"#")[0]
}
final class FidgetCheck:NSObject,WKNavigationDelegate {
    let page=WKWebView(frame:NSMakeRect(0,0,224,222))
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){
        page.evaluateJavaScript("""
        (()=>{
          function check(ok,label){if(!ok)throw Error(label)}
          const render=(peek=false,hide=0,drag=false,nap=false,run=0)=>frame(112,134,peek,hide,drag,nap,0,0,run,0)
          for(const skin of ['jelly','ink','salary','milk','pup','frog','sheep']){
            document.documentElement.className=skin==='jelly'?'':skin
            let previous,compound=false
            const seen=new Set(),size=idleFidgets[skin].length
            for(let count=0;count<size+1;count++){
              check(idleFidget(),skin+' start');const motions=fidgetMotions.slice(),choice=fidgetPicks.get(skin).last
              check(!idleFidget()&&choice!==previous,skin+' overlap or repeat');previous=choice
              if(count<size)seen.add(choice)
              const tracks=idleFidgets[skin][choice];check(motions.length===tracks.length,skin+' track count')
              motions.forEach((motion,index)=>{
                const [selector,property]=tracks[index],part=motion.effect.target,box=part.getBoundingClientRect(),frames=motion.effect.getKeyframes(),timing=motion.effect.getTiming()
                check(part.matches(selector)&&box.width>0&&box.height>0,skin+' invisible target')
                check(frames.length===4&&frames[0][property]===frames[3][property]&&frames[1][property]!==frames[0][property],skin+' keyframes')
                check(timing.delay+timing.duration<=1000&&timing.iterations===1,skin+' intensity')
                if(index>0){compound=true;check(timing.delay>0,skin+' stagger')}
              })
              stopIdleFidget();check(motions.every(motion=>motion.playState==='idle'),skin+' cancel all tracks')
            }
            check(size===3&&seen.size===size&&compound,skin+' repertoire')
          }
          function interrupt(action,label){check(idleFidget(),label+' start');const active=fidgetMotions.slice();action();check(!fidgetMotions.length&&!idleFidget()&&active.every(motion=>motion.playState==='idle'),label+' interrupt')}
          interrupt(()=>holdPaw(0),'grip');classes.remove('holding');act('idle',0);mode=''
          interrupt(()=>expression(3),'expression');act('idle',0);mode=''
          interrupt(()=>render(false,0,false,true),'nap');render()
          interrupt(()=>render(false,0,true),'drag');render();mode=''
          interrupt(()=>{classes.add('mini');render()},'mini');classes.remove('mini')
          render(true);check(idleFidget(true)&&fidgetMotions.length===1&&fidgetMotions[0].effect.target.matches('.ramEye'),'perched eyes')
          render(true,111);check(!fidgetMotions.length&&!idleFidget(true),'tucked ears');render()
          check(idleFidget(),'motion start');reduceSetting.matches=true;render();check(!fidgetMotions.length&&!idleFidget(),'reduced motion')
          return 'Seven skins, 21 gestures, staggered motion, shuffle, perch and interaction guards passed'
        })()
        """){result,error in
            if let error {print(error);exit(1)}
            print(result ?? "no result");exit(result is String ? 0:1)
        }
    }
}
let probe=FidgetCheck();probe.page.navigationDelegate=probe
let settings="<script>const reduceSetting={matches:false};window.matchMedia=()=>reduceSetting;Object.defineProperty(document,'hidden',{get:()=>false})</script>"
probe.page.loadHTMLString("<!doctype html><html data-wear='0'><head><style>"+embedded("inkCSS")+"</style>"+settings+embedded("petHTML"),baseURL:nil)
DispatchQueue.main.asyncAfter(deadline:.now()+15){exit(2)}
app.run()

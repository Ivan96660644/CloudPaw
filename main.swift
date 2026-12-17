import Cocoa
import Carbon.HIToolbox
import WebKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let defaults = UserDefaults.standard
defaults.register(defaults:["minutes":45,"follow":true])
let cloudPawWindow = NSPanel(contentRect:NSMakeRect(0,0,224,222),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
cloudPawWindow.isOpaque = false
cloudPawWindow.backgroundColor = .clear
cloudPawWindow.hasShadow = false
cloudPawWindow.level = .floating
cloudPawWindow.hidesOnDeactivate = false
cloudPawWindow.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
let web = WKWebView(frame:cloudPawWindow.contentView!.bounds)
web.setValue(false,forKey:"drawsBackground")
cloudPawWindow.contentView!.addSubview(web)
var ink=defaults.bool(forKey:"inkCat")
let inkCSS=#"""
.pen{display:none}
.ink .pen{display:inline}
.ink .jelly{display:none}
.ink svg{filter:grayscale(1)}
.ink #heart,.ink #tinyHeart path:first-child{fill:white;stroke:#151515;stroke-width:4}
.ink #paw g,.ink #beans g{fill:white;stroke:#181818;stroke-width:2.8}
.ink #badge,.ink #open{fill:white;stroke:#191919}
.ink #note span{background:white;color:#151515;border:2px solid;border-radius:13px 19px 12px 17px;box-shadow:2px 2px #222}
.ink #loaf ellipse{fill:none;stroke:#333;stroke-width:2.5}
.ink #features{stroke:#111;stroke-width:5}
.ink #lip[fill="#ffacbd"]{fill:white}
.ink #extra:not([fill="none"]):not([fill="#484250"]):not([fill="#28212b"]){fill:white}
.ink #closed,.ink #mouth{stroke:#111;stroke-width:4.6}
.ink #symbol{filter:grayscale(1)}
"""#
func themed(_ html:String)->String{
    "<!doctype html><html class=\"\(ink ? "ink":"")\"><head><style>"+inkCSS+"</style>"+html
}
let petHTML=#"""
<meta charset="utf-8"><style>
body{margin:0;overflow:hidden;user-select:none;-webkit-user-select:none}
#note{position:absolute;top:3px;width:100%;text-align:center;pointer-events:none;opacity:0;transition:opacity .3s}
span{display:inline-block;background:#fff8ed;border:1.5px solid #241f25;border-radius:16px;padding:5px 10px;color:#372731;font:600 13px system-ui}
svg{pointer-events:none}.skin{pointer-events:visiblePainted}
g,path,ellipse{transform-box:view-box;transform-origin:112px 195px;transition:transform .36s cubic-bezier(.2,.8,.32,1.18),opacity .25s}
#scale{transform:translateY(var(--hide,0px)) scale(.49,.56)}
body:not(.peek):not(.mini) #face{transform:scale(1,.97)}
#breath{animation:breathe 3.9s ease-in-out infinite}
@keyframes breathe{0%,100%{transform:none}
 43%{transform:scale(.977,1.045)}
 72%{transform:scale(1.024,.975)}
 85%{transform:scale(.994,1.012)}}
#ears{animation:flick 6.3s infinite}
@keyframes flick{72%,78%{transform:none}75%{transform:scale(1.016,.98)}}
#eyes,#closed{transform-origin:112px 139px;transition:transform .11s}
#closed,#heart,#open{opacity:0}
.shut #closed,.love #heart,.yawn #open{opacity:1}
.shut #eyes,.yawn #mouth{opacity:0}
.shut #eyes{transform:scaleY(.05)}
.sleep #pose{transform:scale(1.035,.88)}
#loaf,.flat #pose{display:none}
.flat:not(.pull):not(.nap):not(.mini) #loaf{display:inline;animation:settle .58s ease-out,doze 4s .58s ease-in-out infinite}
@keyframes settle{0%{transform:scale(.76,1.55)}55%{transform:scale(1.09,.84)}80%{transform:scale(.97,1.08)}100%{transform:none}}
.stretch #pose{transform:scale(.91,1.12)}
.stretch #paws{transform:scale(1.45,1) translateY(8px)}
.rub #paws{animation:rub .65s infinite alternate}
@keyframes rub{from{transform:translateY(-47px) scaleX(.7)}to{transform:translateY(-58px) scaleX(.56)}}
.tilt #pose{transform:rotate(9deg)}
.peek #paws{transform:translateY(-36px)}
.peek #face{clip-path:inset(0 0 74px 0)}
.peek #ears{animation:none;transform-origin:112px 150px;transform:scaleY(.76)}
.peek #pose{transform:none}
.peek #breath{animation:none}
#heart{transform-origin:center;transform-box:fill-box;fill:#ff628c}
.love #heart{transform:translateY(-10px) scale(1.2)}
#paws{display:none}
.peek #paws{display:inline}
.peek #scale{transform:translateY(3px) scale(.32,.32)}
.peek.tucked #scale{transform:translateY(var(--offset)) scale(.32,.32)}
.peek.tucked #paws{display:none}
#badge{display:none}
.mini #badge{display:inline}
.mini #scale{transform:scale(.18,.2)}
.mini #breath,.mini #ears{animation:none}
#note{top:67px}
.peek #note{top:91px}
#symbol{opacity:0}
#coin,#flower,#snack{display:none;transform-origin:0 0}
.tease #coin,.bouquet #flower,.treat #snack{display:inline}
#flower{transform-origin:145px 201px;animation:sway 1s ease-in-out infinite alternate}
@keyframes sway{to{transform:rotate(10deg)}}
#snack{animation:nibble .44s ease-in-out infinite alternate}
@keyframes nibble{to{transform:translate(4px,5px)}}
.treat #open{opacity:1}.treat #mouth{opacity:0}
.ink #coin circle,.ink #snack path,.ink #flower path{stroke:black;fill:white}
.ink #coin circle:nth-child(2){fill:none}
.ink #coin path,.ink #flower circle{fill:black}
#puff,.nap #pose,.nap #heart{display:none}
.nap #puff{display:inline;animation:doze 3.8s ease-in-out infinite}
@keyframes doze{50%{transform:scale(.975,1.065)}}
.pull #pose,.pull #heart{display:none}
.pull #puff{display:inline;animation:none}
.pull #bounce{transform-origin:112px 88px;transition:transform .12s ease-out}
#asking,#features,.mood #gaze,.ask #pose{display:none}
.mood #features{display:inline}
.ask #asking{display:inline}
#reach{transform-origin:112px 198px;animation:reachUp 6s both}
#beans{transform-origin:112px 145px;animation:spread 6s both}
#tinyHeart{transform-origin:112px 73px;animation:beat 6s both}
@keyframes reachUp{
 0%,100%{transform:translate(8px,126px) rotate(13deg)}
 12%{transform:translate(5px,94px) rotate(9deg)}
 34%{transform:translate(-2px,14px) rotate(-5deg) scale(.97,1.05)}
 45%{transform:translateY(3px) rotate(-7deg)}
 57%{transform:translateY(-4px) rotate(5deg) scale(1.03,1)}
 68%{transform:rotate(-3deg)}
 79%{transform:translateY(9px) rotate(1deg)}
}
@keyframes spread{0%,27%,95%,100%{transform:scale(.84,.9)}43%,67%{transform:scale(1.08,1.03)}56%,80%{transform:scale(.97)}}
@keyframes beat{0%,32%,87%,100%{opacity:0;transform:translateY(15px) scale(.4)}45%,63%{opacity:1;transform:scale(1.12)}53%,75%{opacity:1;transform:translateY(-6px) scale(.92)}}
.ask #asking{animation:appear .2s ease-out}
@keyframes appear{from{opacity:0}}
#features{stroke-linecap:round;stroke-linejoin:round}
.mood #pose,.mood #features{animation:nod .55s ease-out}
@keyframes nod{40%{transform:rotate(-4deg) scale(1.02,.96)}}
</style>
<svg width="224" height="222" xmlns="http://www.w3.org/2000/svg">
<defs><g id="paw"><rect class="skin" x="-17" y="-17" width="34" height="32" rx="15" fill="white" stroke="#171518" stroke-width="3.5"/>
<g fill="#ff91a9"><ellipse cy="4" rx="8" ry="6"/><circle cx="-9" cy="-4" r="3"/><circle cy="-8" r="3"/><circle cx="9" cy="-4" r="3"/></g></g></defs>
<g id="dust" pointer-events="none" fill="#fffaf5" stroke="#a99aa5" stroke-width="1"></g><rect id="badge" class="skin" x="91" y="161" width="42" height="42" rx="13" fill="#f6d9e7" stroke="#392632" stroke-width="1.5"/>
<g id="scale"><g id="bounce"><g id="puff">
<path class="skin" fill="white" stroke="#171518" stroke-width="4" d="M112 195 C61 195 42 183 45 154 Q41 134 54 121 Q58 101 78 96 Q92 84 112 88 Q133 84 146 96 Q166 101 170 121 Q183 134 179 154 C182 183 163 195 112 195Z"/>
<path fill="none" stroke="#171518" stroke-width="4.5" stroke-linecap="round" d="M77 151q9 8 18 0M129 151q9 8 18 0"/>
</g><g id="loaf">
<path class="skin" fill="white" stroke="#171518" stroke-width="4" stroke-linejoin="round" d="M32 173 Q34 153 53 143 L59 125 Q61 121 66 124 L81 132 Q112 124 143 132 L158 124 Q163 121 165 125 L171 143 Q190 153 192 173 C196 194 159 195 112 195 S28 194 32 173Z"/>
<g fill="#ffb0bf"><ellipse cx="61" cy="173" rx="12" ry="5"/><ellipse cx="163" cy="173" rx="12" ry="5"/></g>
<path stroke="#171518" stroke-width="4" stroke-linecap="round" fill="none" d="M70 162q9 6 18 0 M136 162q9 6 18 0 M102 170q5 8 10 0q5 8 10 0"/>
</g><defs><clipPath id="ledge"><rect width="224" height="196" rx="6"/></clipPath></defs>
<g id="asking" stroke="#29212a" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round">
<g clip-path="url(#ledge)">
<g id="reach">
<path class="skin" fill="white" d="M79 226 Q81 183 74 169 Q63 151 78 133 L144 132 Q160 149 150 169 Q143 187 148 226"/>
<g id="beans">
<path class="skin" fill="white" d="M75 174 C48 171 49 131 75 135 C68 103 97 92 111 115 C128 90 157 106 148 134 C175 130 179 169 150 174"/>
<g fill="#ff9eb5" stroke="#d97491" stroke-width="1.7">
<ellipse cx="72" cy="153" rx="6" ry="7" transform="rotate(-23 72 153)"/>
<ellipse cx="94" cy="124" rx="6.5" ry="8"/>
<ellipse cx="130" cy="124" rx="6.5" ry="8"/>
<ellipse cx="152" cy="153" rx="6" ry="7" transform="rotate(23 152 153)"/>
<path d="M91 161 Q112 123 133 161 C144 186 119 173 112 173 S80 186 91 161Z"/></g>
</g></g></g>
<g id="tinyHeart"><path fill="#ffadc1" d="M112 81 C67 60 102 38 112 56 C126 36 156 61 112 81Z"/>
<path stroke-width="3" d="M52 120l-7-8M60 113l-3-9M168 114l5-10M175 121l8-7"/></g>
</g>
<g id="pose"><g id="breath">
<g id="face">
<g id="ears">
<g class="pen" fill="none" stroke="#161616" stroke-width="4.8" stroke-linecap="round" stroke-linejoin="round">
<path class="skin" fill="white" d="M45 117 Q47 111 53 106 Q53 84 59 68 Q63 64 88 84 Q107 80 135 83 Q152 70 161 67 Q167 68 170 105 C181 116 191 141 181 162 Q175 175 158 182 Q140 192 108 191 C73 192 44 181 39 157 Q34 137 45 117Z"/>
<path stroke-width="3.4" d="M62 93l3-12 9 7M151 88l8-6 2 11M46 137l-22-4M45 148l-19 6M177 137q12-4 22-3M179 148l19 5"/>
<path stroke-width="3.6" d="M61 153l-2 6M69 154l-1 6M155 154l1 6M163 153l2 6"/>
</g><path class="skin jelly" fill="white" stroke="#171518" stroke-width="4" stroke-linejoin="round" d="M51 111 Q50 91 56 73 Q58 67 65 70 L88 85 Q112 81 136 85 L159 70 Q166 67 168 73 Q174 91 173 111 C182 122 188 136 185 152 C181 181 153 195 112 195 C71 195 43 181 39 152 C36 136 42 122 51 111Z"/></g>
<g class="jelly" fill="none" stroke-linecap="round" stroke-linejoin="round">
<path stroke="#e595a6" stroke-width="3.7" d="M61 98l3-15 10 7M150 90l10-7 3 15"/>
<path stroke="#332830" stroke-width="3.6" d="M48 140l-19-4M48 150l-18 5M176 140l19-4M176 150l18 5"/>
</g><g class="jelly" fill="#ffb4c4"><ellipse cx="64" cy="153" rx="13" ry="7"/><ellipse cx="160" cy="153" rx="13" ry="7"/></g>
<g id="gaze" fill="#171518"><g id="eyes"><path class="pen" fill="#111" d="M77 131q1-7 6-6q6 1 5 9q-1 7-6 6q-6-1-5-9M136 132q0-7 5-7q6 0 6 8q0 7-6 7q-5 0-5-8"/><g class="jelly"><ellipse cx="83" cy="134" rx="8" ry="9"/><ellipse cx="141" cy="134" rx="8" ry="9"/><g fill="white"><circle cx="81" cy="131" r="2.6"/><circle cx="139" cy="131" r="2.6"/></g></g></g>
<g stroke="#171518" stroke-width="3.5" stroke-linecap="round" fill="none">
<path id="closed" d="M76 135q7 7 14 0M134 135q7 7 14 0"/>
<path id="mouth" d="M101 144c0 9 11 9 11 0c0 9 11 9 11 0"/>
<ellipse id="open" cx="112" cy="157" rx="9" ry="13" fill="#ff96aa"/></g></g></g>
<g id="paws"><use href="#paw" x="70" y="194"/><use href="#paw" x="154" y="194"/></g>
</g></g><g id="features" fill="none" stroke="#241c23" stroke-width="4"><path id="look"/><path id="lip"/><path id="extra"/></g></g><path id="heart" d="M112 78 C70 51 106 41 112 57 C118 41 154 51 112 78"/></g><g id="coin" stroke="#754414" stroke-width="1.5"><circle class="skin" r="12" fill="#ffca46"/><circle r="9" fill="none" stroke="#fff2ac"/><path fill="#fff6d2" d="M0-7L2-2L6 0L2 2L0 7L-2 2L-6 0L-2-2Z"/></g>
<g id="flower" stroke-linecap="round" stroke-width="2" stroke="#493341"><path d="M145 201l14-36" stroke="#457856" stroke-width="3"/><path fill="#90cc8f" d="M151 186q-18 0-14-12q11 1 14 12M150 191q8-16 18-9q-5 11-18 9"/>
<path fill="#ff99b5" d="M159 149c9-10 17 0 11 8c14 4 6 17-3 13c-1 14-16 10-15 1c-14 6-17-10-7-13c-7-10 7-17 14-9Z"/><circle fill="#ffe37d" cx="158" cy="161" r="5"/></g>
<g id="snack" stroke="#412435" stroke-width="1.6"><path fill="#ffac93" d="M111 173l8-4 26 32-15 8Z"/><path fill="white" d="M117 185l10-6 10 12-12 7Z"/><path fill="#d57247" d="M111 174q-8-14 7-5Z"/></g>
<text id="symbol" x="143" y="149" font-size="20"></text></svg>
<div id="note"><span></span></div>
<script>
const el=id=>document.getElementById(id), classes=document.body.classList
let until=0,blink=0,next=0,timer,mode=''
function gift(i){
 act(['tease','bouquet','treat'][i],i===0?8000:3500)
 say(['移动鼠标，逗我玩吧～','花香香的，谢谢你 ♡','啊呜，好吃！'][i],2500)
}
function record(i){
 let b=el('bounce'),symbol=el('symbol')
 symbol.textContent=i?'💧':'💨'
 b.getAnimations().forEach(a=>a.cancel())
 b.animate(i?['none','rotate(-13deg)','rotate(6deg)','rotate(-10deg)','none']:['none','translateX(-7px)','translate(12px,-15px)','translateX(7px)','none'],{duration:780,easing:'ease-in-out'})
 symbol.animate([{opacity:0},{opacity:1},{opacity:0,transform:'translateY(-18px)'}],850)
 if(i&&!classes.contains('peek')&&!classes.contains('nap')){expression(17);until=Date.now()+1050}
 else act(i?'happy':'tilt',820)
 say(i?'咕噜咕噜～':'快去快回～',1050)
}
function say(msg,ms=5000){msg=(window.petName||'小云')+'：'+msg;clearTimeout(timer);el('note').firstChild.textContent=msg;el('note').style.opacity=1;timer=setTimeout(()=>el('note').style.opacity=0,ms)}
function act(m,ms){classes.remove(mode||'idle');mode=m;classes.add(m);until=Date.now()+ms}
function jig(){
 let b=el('bounce');b.getAnimations().forEach(a=>a.cancel())
 b.animate((['none','scale(1.13,.81) rotate(-5deg)','scale(.91,1.1) rotate(4deg)','scale(1.04,.96)','none']).map(transform=>({transform,easing:'ease-in-out'})),640)
}
const dots='M83 132v4M141 132v4', smile='M102 145q4 10 10 0q6 10 10 0'
const grin='M99 146h26q-2 32-26 0Z',up='M73 135q9-19 18 0M133 135q9-19 18 0'
const round='M74 133a9 10 0 1 0 18 0a9 10 0 1 0-18 0M132 133a9 10 0 1 0 18 0a9 10 0 1 0-18 0'
const pout='M104 156l8-9 8 9',kiss='M106 143q16-3 5 6q11 8-5 8'
const faces=[
 [dots,smile],['M75 125l15 8-15 6M149 125l-15 8 15 6',grin],
 ['M91 122l42 20M133 122l-42 20','M100 154q5-8 12-2t12-1','M65 127q-13 20 0 19q12 0 0-19Z','#95dafa'],
 [up,grin],[dots,kiss],['M90 124q-24 2-17 15q10 8 17-15ZM134 124q24 2 17 15q-10 8-17-15Z',pout],
 ['M72 141c-12-28 32-23 19-6q-10 8-9-3M130 141c-12-28 32-23 19-6q-10 8-9-3',grin],
 ['M71 133l22-5q-8 26-17 5M153 133l-22-5q8 26 17 5',pout],
 [dots,kiss,'M79 148q-22 12 0 18M145 148q22 12 0 18','none'],
 [round,pout],['M68 127h26M130 127h26',pout,'M74 128h14l3 35H70ZM136 128h14l4 35h-22Z','#b3e5ff'],
 ['','M104 151a8 10 0 1 0 16 0a8 10 0 1 0-16 0','M82 117l6 10 8 5-8 6-6 11-6-11-8-6 8-5ZM142 117l6 10 8 5-8 6-6 11-6-11-8-6 8-5Z','#ffdb76'],
 [up,grin,'M66 155q-10-8-9 3t15 0M158 155q10-8 9 3t-15 0','none'],
 ['M69 122l25 9M155 122l-25 9',pout,'M70 125l22 7q-13 18-22-7M154 125l-22 7q13 18 22-7','#28212b'],
 [round,'M104 147l8 8 8-8'],
 ['M60 122h104',grin,'M61 122h44q-5 43-44 8ZM119 122h44l-1 8q-38 35-43-8Z','#484250'],
 ['M73 134h17M134 134h17',smile,'M82 161h52v23H82ZM134 166q25 0 0 14','#feddb2'],
 [up,grin,'M77 160h70v34H77ZM77 160l35 20 35-20','#ffdfeb'],
 [dots,grin,'M51 168h122v30H51ZM51 168l-13 14h62l12-14 12 14h62l-13-14','#efc69b'],
 ['M74 135h16M134 135h16',smile,'M112 182C81 159 81 195 112 182C143 159 143 195 112 182','white']
]
function expression(i){
 if(i===0){act('ask',6000);return}
 const [eyes,mouth,detail='',color='none']=faces[i-1]
 el('look').setAttribute('d',eyes)
 el('look').setAttribute('stroke-width',eyes===dots?'9':'4.6')
 el('lip').setAttribute('d',mouth)
 el('lip').setAttribute('fill',mouth===grin?'#ffacbd':'none')
 el('extra').setAttribute('d',detail)
 el('extra').setAttribute('fill',color)
 act('mood',3400)
}
function pet(p,answered=false,count=1){
 const body=el('bounce')
 body.getAnimations().forEach(a=>a.cancel())
 if(count===1){
   jig()
   expression(answered||Math.random()<.5?12:4)
   say(answered?'你来啦 ♡':['呼噜噜，继续摸嘛 ♡','给你踩踩奶～','今天也陪着你呀','最喜欢你啦 ♡','嗯，舒服～'][p],2000)
 }else if(count===2){
   expression(Math.random()<.5?8:14)
   say('轻一点嘛…',1700)
 }else{
   expression(7)
   say('晕乎乎的～',2600)
   body.animate(['none','rotate(-9deg)','rotate(11deg)','translateY(4px) rotate(-16deg) scale(1.09,.72)','translateY(4px) rotate(-16deg) scale(1.09,.72)','scale(.96,1.06)','none'].map(transform=>({transform,easing:'ease-in-out'})),2600)
 }
}
let swing=0,lift=0
let trailDistance=0,step=0
function trail(vx,vy){
 const speed=Math.hypot(vx,vy)
 if(speed<1){trailDistance=0;return}
 trailDistance+=speed
 if(trailDistance<38)return
 trailDistance%=38
 step++
 const dir=vx/speed,rise=vy/speed
 for(let i=0;i<3;i++){
   const dot=document.createElementNS('http://www.w3.org/2000/svg','circle')
   const x=112-dir*(23+i*7)+(step%2?5:-5), y=196-rise*7-i*3
   dot.setAttribute('cx',x);dot.setAttribute('cy',y);dot.setAttribute('r',6-i*1.4)
   dot.style.transformOrigin=x+'px '+y+'px'
   el('dust').appendChild(dot)
   dot.animate([{opacity:.85,transform:'scale(.55)'},{opacity:0,transform:'translate('+(-dir*49+i*4)+'px,'+(-16-rise*23-i*4)+'px) scale(1.6)'}],{duration:350+i*40,easing:'ease-out'}).onfinish=()=>dot.remove()
 }
}
function frame(x,y,peek,hide,drag,nap,dx,dy,vx,vy){
 trail(vx,vy)
 if((drag||nap||classes.contains('mini'))&&['ask','mood'].includes(mode))act('idle',1)
 if(drag&&!classes.contains('pull')){
   el('bounce').getAnimations().forEach(a=>a.cancel())
   swing=lift=0
 }
 classes.toggle('pull',drag)
 swing=.65*swing+.35*Math.tanh(dx/18)
 lift=.65*lift+.35*Math.tanh(dy/18)
 classes.toggle('nap',nap)
 let now=Date.now()
 if(mode==='tease'){
   const u=Math.tanh((x-112)/75),v=Math.tanh((y-143)/65)
   el('coin').style.transform='translate('+(112+68*u)+'px,'+(105+18*v+4*Math.sin(now/260))+'px)'
   el('pose').style.transform='rotate('+(8*u)+'deg)'
 }else if(el('pose').style.transform)el('pose').style.transform=''
 if(now>until&&mode){classes.remove(mode);mode=''}
 if(now>next){blink=now+150;next=now+2200+Math.random()*5100}
 classes.toggle('peek',peek);classes.toggle('shut',now<blink||['happy','love','sleep','flat','rub','yawn','bouquet','treat'].includes(mode))

 document.body.style.setProperty('--hide',(peek?0:hide)+'px')
 classes.toggle('tucked',peek&&hide>0)
 document.body.style.setProperty('--offset',(hide===111?8:4)+'px')
 el('face').style.clipPath=peek&&hide?'inset(0 0 '+hide+'px 0)':''
 el('gaze').style.transform='translate('+5*Math.tanh((x-112)/90)+'px,'+4*Math.tanh((y-140)/85)+'px)'
 el('bounce').style.transform=drag?'rotate('+(24*swing)+'deg) scale('+(0.91-.06*lift)+','+(1.14+.18*lift+.07*Math.abs(swing))+')':'none'
 let hit=document.elementFromPoint(x,y)
 const earTarget=hide>0 && Math.abs(x-112)<(peek?31:37) && (peek ? y>=134&&y<=174 : y>=198&&y<222)
 return earTarget || !!hit && (hit.tagName==='use'||hit.classList.contains('skin'))
}
</script>
"""#
web.loadHTMLString(themed(petHTML),baseURL:nil)
func js(_ s:String){web.evaluateJavaScript(s,completionHandler:nil)}
let status = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
let petMenu = NSMenu()
petMenu.autoenablesItems = false
let fmt = DateFormatter()
fmt.dateFormat = "yyyy-MM-dd"
var day = fmt.string(from:Date())
var seconds = defaults.integer(forKey:day)
defaults.register(defaults:["water":60,"eyes":20])
let keys=["minutes","water","eyes"], labels=["运动","喝水","护眼"]
let messages=["一起站起来伸个懒腰吧！","喝口水吧～","看看远处，放松眼睛吧"]
let types=["活泼","害羞","慵懒","黏人","高冷"]
var personality=defaults.integer(forKey:"personality")
var remaining=keys.map{defaults.integer(forKey:$0)*60}
var running = !defaults.bool(forKey:"paused")
var follow=defaults.bool(forKey:"follow"), dragging=false
var blockers=Set<String>(), streak=0
var last=ProcessInfo.processInfo.systemUptime
func save(){defaults.set(seconds,forKey:day)}
let giftPrices=[1,10,5]
struct CoinWallet {
    var ledger:[String:Int]
    var balance:Int {ledger["balance"] ?? 0}
    mutating func credit(_ date:String,_ work:Int,_ toilet:Int,_ water:Int)->Bool{
        let earned=work/60+5*toilet+2*water
        let delta=earned-(ledger[date] ?? 0)
        guard delta>0 else{return false}
        ledger[date]=earned
        ledger["balance"]=balance+delta
        return true
    }
    mutating func spend(_ cost:Int)->Bool{
        guard cost>0,balance>=cost else{return false}
        ledger["balance"]=balance-cost
        return true
    }
}
var wallet=CoinWallet(ledger:defaults.dictionary(forKey:"pawCoins") as? [String:Int] ?? [:])
func creditToday(){
    if wallet.credit(day,seconds,defaults.integer(forKey:"toilet."+day),defaults.integer(forKey:"refill."+day)){
        save()
        defaults.set(wallet.ledger,forKey:"pawCoins")
    }
}
creditToday()
func timeText(_ n:Int)->String{String(format:"%02d:%02d:%02d",n/3600,n/60%60,n%60)}
func display(){
    status.button?.title=(running && blockers.isEmpty ? "☁ ":"Ⅱ ")+String(timeText(seconds).prefix(5))
}
func tick(){

    let now=ProcessInfo.processInfo.systemUptime
    let delta=Int(now-last)
    last += Double(delta)
    let key=fmt.string(from:Date())
    if key != day {save();day=key;seconds=defaults.integer(forKey:key)}
    if running && blockers.isEmpty && delta>0 && delta<6 {
        seconds+=delta
        streak+=delta
        var due=[Int]()
        for i in keys.indices {
            remaining[i]-=delta
            if remaining[i]<=0 {due.append(i);remaining[i]=defaults.integer(forKey:keys[i])*60}
        }
        if let i=due.first {
            let msg=due.count==1 ? messages[i] : "休息一下："+due.map{labels[$0]}.joined(separator:"、")
            named("act('stretch',2900);say('\(msg)')")
        }
        if seconds%10<delta {save()}
    }
    creditToday()
    if profile.card.isVisible {profile.refresh()}
    display()
}
func suspend(_ reason:String,_ on:Bool){
    if on {tick();blockers.insert(reason);streak=0;save()}
    else {blockers.remove(reason)}
    last=ProcessInfo.processInfo.systemUptime
    display()
}
let workspace=NSWorkspace.shared
for (a,b,id) in [(NSWorkspace.willSleepNotification,NSWorkspace.didWakeNotification,"sleep"),(NSWorkspace.sessionDidResignActiveNotification,NSWorkspace.sessionDidBecomeActiveNotification,"session"),(NSWorkspace.screensDidSleepNotification,NSWorkspace.screensDidWakeNotification,"screen")] {
    for n in [a,b] {
        _ = workspace.notificationCenter.addObserver(forName:n,object:nil,queue:.main){_ in suspend(id,n==a)}
    }
}
for name in ["com.apple.screenIsLocked","com.apple.screenIsUnlocked"] {
    _ = DistributedNotificationCenter.default().addObserver(forName:Notification.Name(name),object:nil,queue:.main){_ in suspend("lock",name.hasSuffix("Locked"))}
}
_ = NotificationCenter.default.addObserver(forName:NSApplication.willTerminateNotification,object:nil,queue:.main){_ in save()}
let panel=cloudPawWindow
var home=NSPoint.zero, target=NSPoint.zero, peek=false, hide=0, pulling=false
var previousMouse=NSEvent.mouseLocation
let emotes=["伸爪求摸","乖巧","吐舌","冒汗","大笑","亲亲","委屈","晕乎乎","不高兴","鼓脸","惊讶","大哭","星星眼","害羞笑","气鼓鼓","好奇","墨镜","捧杯","情书","纸箱","合爪"]
var askingUntil=0.0
var lastPaw=Date.timeIntervalSinceReferenceDate
var emoteUntil=0.0
var nextAction=0.0, touched=Date.timeIntervalSinceReferenceDate
func bounded(_ p:NSPoint)->NSPoint {
    let c=NSPoint(x:p.x+112,y:p.y+111)
    guard let r=(NSScreen.screens.first{$0.frame.contains(c)} ?? NSScreen.main)?.visibleFrame else{return p}
    return NSPoint(x:max(r.minX,min(p.x,r.maxX-224)),y:max(r.minY,min(p.y,r.maxY-222)))
}
func anchor()->NSPoint? {
    guard follow,let pid=workspace.frontmostApplication?.processIdentifier,
          let top=NSScreen.screens.first?.frame.maxY,
          let list=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] else{return nil}
    for w in list {
        guard w["kCGWindowOwnerPID"] as? Int==Int(pid),w["kCGWindowLayer"] as? Int==0,
              let bounds=w["kCGWindowBounds"] as? NSDictionary,let r=CGRect(dictionaryRepresentation:bounds),
              r.width>=260,r.height>=190 else{continue}
        let x=r.minX+r.width*0.72,y=top-r.minY
        guard let screen=NSScreen.screens.first(where:{$0.frame.contains(NSPoint(x:x,y:y-8))}) else{continue}
        let f=screen.visibleFrame
        // The clipped chin is 42 points above the panel bottom.
        let edge=y+85<=f.maxY ? y : max(f.minY+8,y-r.height)
        return NSPoint(x:min(f.maxX-60,max(f.minX+60,x))-112,y:edge-42)
    }
    return nil
}
var mini=false
var petName=defaults.string(forKey:"petName") ?? "小云"
func named(_ script:String) {
    let name=String(decoding:try! JSONEncoder().encode(petName),as:UTF8.self)
    js("window.petName=\(name);"+script)
}
final class CatPanel:NSPanel {
    override var canBecomeKey:Bool {true}
    override func cancelOperation(_ sender:Any?){close()}
}
final class Profile:NSObject,NSWindowDelegate,WKScriptMessageHandler {
    let card=CatPanel(contentRect:NSMakeRect(0,0,258,244),styleMask:.borderless,backing:.buffered,defer:false)
    let view=WKWebView()
    let keys=["toilet","refill"]
    var menuMode=false
    var stamp=""
    override init(){
        super.init()
        card.isReleasedWhenClosed=false
        card.delegate=self
        card.hidesOnDeactivate=false
        card.level = .floating
        card.isOpaque=false
        card.backgroundColor = .clear
        card.hasShadow=true
        card.contentView=view
        view.setValue(false,forKey:"drawsBackground")
        view.configuration.userContentController.add(self,name:"cat")
    }
    func key(_ i:Int)->String {keys[i]+"."+fmt.string(from:Date())}
    func refresh(){
        let current=fmt.string(from:Date())+String(wallet.balance)
        if !menuMode && stamp==current {return}
        stamp=current
        view.evaluateJavaScript("update('\(timeText(seconds))','\(timeText(streak))',\(defaults.integer(forKey:key(0))),\(defaults.integer(forKey:key(1))),\(wallet.balance))",completionHandler:nil)
    }
    func show(menu:Bool=false){
        menuMode=menu
        stamp=""
        let face=petHTML.components(separatedBy:"<g id=\"face\">")[1].components(separatedBy:"<g id=\"paws\">")[0]
        let state:[String:Any]=["balance":wallet.balance,"prices":giftPrices,"ink":ink,"emotes":emotes,"name":petName,"kind":types[personality],"types":types,"menu":menu,"running":running,"follow":follow,"nap":napping,"mini":mini,"labels":labels,"minutes":keysForReminders(),"today":timeText(seconds),"session":timeText(streak),"counts":[defaults.integer(forKey:key(0)),defaults.integer(forKey:key(1))]]
        let json=String(decoding:try! JSONSerialization.data(withJSONObject:state),as:UTF8.self).replacingOccurrences(of:"<",with:"\\u003c")
        view.loadHTMLString(themed(#"""
<meta charset="utf-8">
<style>
*{box-sizing:border-box}body{margin:0;background:white;border-radius:21px;border:1px solid #efdfe6;height:100vh;overflow:auto;padding:9px;color:#403442;font:12px -apple-system,system-ui;-webkit-user-select:none}
header,.row,button,.stats{display:flex;align-items:center;gap:6px}
header{background:linear-gradient(115deg,#ffebef,#fff6fa 60%,#f2edff);border-radius:15px;padding:6px 9px;height:56px;margin-bottom:6px}
svg{width:41px;flex:none}#closed,#open{display:none}
b{font-size:16px;display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:129px}
small{display:block;color:#856675;margin-top:4px;font-size:12px}
button,input{font:inherit;color:inherit;border:0;border-radius:10px;background:white;height:22px;padding:0 8px}
button{cursor:pointer;width:100%;font-weight:500;transition:background .14s}
button:hover{background:#fff0f5;color:#9f375d}button:active{background:#ffdfec}
button:disabled{opacity:.5;cursor:default}
.close,.plus{width:28px;height:28px;justify-content:center;margin-left:auto;color:#a34a69;font-size:18px;border-radius:50%}
.stats{background:#f8f6fc;border-radius:13px;padding:6px 0;margin-bottom:4px;text-align:center}
.stats div{width:50%;font-size:11px;color:#766880}.stats div+div{border-left:1px solid #e6deef}
strong{display:block;color:#473b54;font:600 13px ui-monospace,monospace;margin-top:3px}
hr{border:0;border-top:1px solid #f1e9ee;margin:3px 6px}
i{width:18px;color:#c55c83;font:17px system-ui;text-align:center}
em{font:12px system-ui;color:#876f81;margin-left:auto}
input{min-width:0;flex:1;border:1px solid #eadfe6;-webkit-user-select:text}
input:focus{outline:2px solid #f9c7da}
.save{width:auto;background:#ffd6e4;color:#772746;padding:0 16px}
h4{margin:13px 3px 7px;font-size:12px;color:#846b79}
.tile{flex:1;background:#fff1f4;border-radius:14px;padding:9px}
.tile+.tile{background:#edf7ff}.tile+.tile button{color:#387ca6}
.tile b{font-size:21px;margin-top:7px}
.ink body{border:2px solid #222;border-radius:17px 22px 16px 21px;color:#191919}
.ink header,.ink .stats,.ink .tile,.ink .faces button,.ink input,.ink .save,.ink .plus,.ink .close{background:white;color:#171717;border:1.5px solid #292929;border-radius:12px 8px 13px 9px}
.ink header{border:0;border-bottom:2px dashed #333;border-radius:0;padding:4px}
.ink .stats,.ink .tile{box-shadow:2px 2px #222}
.ink .stats div,.ink small,.ink strong,.ink em,.ink h4,.ink i,.ink .tile button{color:#222}
.ink .stats div+div{border-left:1px dashed #555}
.ink hr{border-top:1px dashed #999}
.ink input:focus{outline:1px solid #222}
.ink button:hover,.ink .faces button:hover,.ink .save{background:#191919;color:white}
.ink button:hover i,.ink button:hover em{color:white}
.ink .save:hover{background:#444}
.wallet{margin-top:12px;padding:10px;background:#fff6dd;border-radius:13px;color:#714719}
.wallet strong{font-size:17px;margin:0;color:inherit}
.wallet small{margin:0 0 0 auto;font-size:11px;color:inherit}
.shop{display:flex;gap:5px;margin:9px 0 6px}
.shop button{flex:1;display:grid;gap:2px;justify-content:center;height:49px;padding:5px 0;font-size:12px}
.shop span{font-weight:600;color:#a55d0c}
#receipt{text-align:center;font-size:11px}
.ink .wallet,.ink .shop button{background:white;color:#111;border:1.5px solid;border-radius:9px 14px 8px 10px}
.ink .shop span{color:inherit}
.ink .shop button:enabled:hover{background:#111;color:white}
.tile{padding:8px}
.styles{display:flex;gap:8px;margin-top:15px}
.styles button{height:138px;flex-direction:column;justify-content:center;border:1px solid #bbb;background:white;color:#222}
.styles svg{width:86px;filter:none}
.styles button.ink .pen{display:inline}
.styles button.ink .jelly{display:none}
.styles button.soft .pen{display:none}
.styles button.soft .jelly{display:inline}
.styles button:hover,.styles button.chosen{box-shadow:inset 0 0 0 2px currentColor;background:#f7f7f7;color:#111}
.faces{display:grid;grid-template-columns:repeat(3,1fr);gap:5px}.faces button{height:38px;background:#fff3f7;justify-content:center;padding:0}.faces button:hover{background:#ffdae8}#page button{height:34px}#page{padding-top:4px}
</style>
<header><svg viewBox="24 38 176 174"><g>\#(face)</svg><div><b id="name"></b><small id="kind"></small></div><button class="close" aria-label="关闭" onclick="send(-1)">×</button></header>
<main></main>
<script>
const s=\#(json), $=id=>document.getElementById(id),main=document.querySelector('main')
const send=(id,value='')=>webkit.messageHandlers.cat.postMessage({id,value})
$('name').textContent=s.name
$('kind').textContent=s.kind+'型  ·  '+(s.menu?'陪伴菜单':'猫咪资料卡')
function update(a,b,c,d,money=s.balance){
 if($('balance')&&money!==undefined){
   $('balance').textContent=money
   if(money>s.balance)$('receipt').textContent='＋'+(money-s.balance)+' 枚已到账'
   s.balance=money
   document.querySelectorAll('.shop button').forEach((btn,i)=>btn.disabled=money<s.prices[i]||s.nap)
 }
 s.today=a;s.session=b;s.counts=[c,d]
 if($('today')){$('today').textContent=a;$('session').textContent=b}
 if($('c0'))[c,d].forEach((n,i)=>$('c'+i).textContent=n+' 次')
}
function row(icon,title,id,hint='',disabled=false){
 return '<button '+(disabled?'disabled':'')+' onclick="selectItem('+id+')"><i>'+icon+'</i>'+title+'<em>'+hint+'</em></button>'
}
function render(){
 if(!s.menu){
 main.innerHTML='<form class="row"><input id="edit" aria-label="猫咪名字"><button class="save">保存</button></form><h4>今日记录</h4><div class="row">'+['上厕所 +5','喝水 +2'].map((t,i)=>'<div class="tile"><div class="row">'+t+'<button aria-label="'+t+'加一次" class="plus" onclick="send('+(90+i)+')">+</button></div><b id="c'+i+'"></b></div>').join('')+'</div>'
 main.insertAdjacentHTML('beforeend','<section class="wallet"><div class="row">金币账户 <strong id="balance"></strong><small>每工作 1 分钟 +1</small></div><div class="shop">'+['取币逗猫','送鲜花','喂猫条'].map((label,i)=>'<button onclick="send('+(93+i)+')">'+label+'<span>◉ '+s.prices[i]+'</span></button>').join('')+'</div><div id="receipt">'+(s.nap?'猫咪睡着了，醒来再玩吧':'金币可跨天积攒')+'</div></section>')
 $('edit').value=s.name
 document.querySelector('form').onsubmit=e=>{e.preventDefault();send(92,$('edit').value)}
 }else{
 main.innerHTML='<div class="stats"><div>今日工时<strong id="today"></strong></div><div>连续工作<strong id="session"></strong></div></div>'+
 row(s.running?'Ⅱ':'▷',s.running?'暂停计时':'继续上班',1)+row('◎','跟随当前窗口',2,s.follow?'已开启':'已关闭')+
 '<hr>'+row('☼','伸个懒腰',3,'',s.nap)+row('◡','摊成一团',5,'',s.nap)+row('☾',s.nap?'熟睡中 · 连点三次唤醒':'趴着睡一会儿',4,'',s.nap)+row('◇','形象',-9,(s.ink?'线条小猫':'果冻猫')+'  ›')+row('♡','性格',-2,s.kind+'型  ›')+row('✧','表情与动作',-8,'预览  ›',s.nap)+
 '<hr>'+s.labels.map((t,i)=>row(['✧','♧','◉'][i],t+'提醒',-3-i,s.minutes[i]+' 分钟  ›')).join('')+
 '<hr>'+row('●','小游戏',-7,'五子棋  ›')+row('♙','个人资料',8)+row('◫',s.mini?'恢复猫咪':'最小化为图标',7)+row('↪','下班并退出',6)
 }
 update(s.today,s.session,...s.counts)
}
function selectItem(id){
 if(id===-9){
   const avatar=document.querySelector('header svg').outerHTML
   main.innerHTML=row('‹','选择形象',-6,'返回')+'<div class="styles">'+['果冻猫','线条小猫'].map((name,i)=>{
     const chosen=Number(s.ink)===i
     return '<button class="'+(i?'ink':'soft')+(chosen?' chosen':'')+'" onclick="send('+(60+i)+')">'+avatar+(chosen?'✓ ':'')+name+'</button>'
   }).join('')+'</div><small>形象和卡片配色会一起切换</small>'
   return
 }
 if(id===-8){main.innerHTML='<section>'+row('‹','表情与动作',-6,'返回')+'<hr><div class="faces">'+s.emotes.map((t,i)=>'<button onclick="selectItem('+(30+i)+')">'+t+'</button>').join('')+'</div></section>';return}
 if(id===-7){main.innerHTML='<section id="page">'+row('‹','小游戏',-6,'返回')+'<hr>'+row('●','五子棋',20,'单机 / 联网')+'</section>';return}
 if(id===-6)return render()
 if(id>=0)return send(id)
 const i=-3-id,n=1000*(i+1)
 main.innerHTML='<section id="page">'+row('‹',i<0?'性格':s.labels[i]+'提醒',-6,'返回')+'<hr>'+
 (i<0?s.types.map((t,j)=>row('♡',t+'型',10+j,s.kind===t?'✓':'')).join(''):
 [20,30,45,60,90].map(m=>row('◷','每 '+m+' 分钟',n+m,s.minutes[i]===m?'✓':'')).join('')+row('✎','自定义间隔…',n)+row('◷','5 分钟后提醒',n+999))+'</section>'
}
document.onkeydown=e=>{if(e.key==='Escape')send(-1)}
render()
</script>
"""#),baseURL:nil)
        if let f=cloudPawWindow.screen?.visibleFrame {
            let x=cloudPawWindow.frame.midX
            let h:CGFloat=menu ? 496:378
            let y=min(f.maxY-h-5,max(f.minY+5,cloudPawWindow.frame.minY+65-h/2))
            card.setFrame(NSMakeRect(x+320<f.maxX ? x+54:x-312,y,258,h),display:true)
        }
        app.activate(ignoringOtherApps:true)
        card.makeKeyAndOrderFront(nil)
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard let body=message.body as? [String:Any],let id=body["id"] as? Int else{return}
        if (93...95).contains(id){
            let choice=id-93
            guard !menuMode,card.isVisible,!napping,!mini,wallet.spend(giftPrices[choice]) else{return}
            defaults.set(wallet.ledger,forKey:"pawCoins")
            card.close()
            let now=Date.timeIntervalSinceReferenceDate
            emoteUntil=now+(choice==0 ? 8:3.5)
            lastPaw=now;askingUntil=0;nextAction=emoteUntil
            target=bounded(cloudPawWindow.frame.origin)
            peek=false;hide=0
            named("gift(\(choice))")
        } else if id==92 {
            let text=(body["value"] as? String ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
            if !text.isEmpty {petName=String(text.prefix(12));defaults.set(petName,forKey:"petName")}
            let value=String(decoding:try! JSONEncoder().encode(petName),as:UTF8.self)
            view.evaluateJavaScript("$('name').textContent=$('edit').value=\(value)",completionHandler:nil)
            named("say('记住啦 ♡')")
        } else if id==90 || id==91 {
            let i=id-90,k=key(i)
            defaults.set(defaults.integer(forKey:k)+1,forKey:k)
            creditToday();stamp="";refresh();named("record(\(i))")
        } else {
            card.close()
            if id>0 {let item=NSMenuItem();item.tag=id;actions.choose(item)}
        }
    }
    func windowDidResignKey(_ notification:Notification){if menuMode && card.isVisible {card.orderOut(nil)}}
    func windowWillClose(_ notification:Notification){touched=Date.timeIntervalSinceReferenceDate;nextAction=touched+2}
}
func keysForReminders()->[Int]{keys.map{defaults.integer(forKey:$0)}}
let profile=Profile()
func toggleMini(){
    profile.card.close()
    mini.toggle()
    peek=false;hide=0
    target=mini ? bounded(panel.frame.origin):home
    touched=Date.timeIntervalSinceReferenceDate
    nextAction=touched+2
    js("act('idle',1);document.body.classList.toggle('mini',\(mini))")
}

var napping=false
var wakeTaps=0
var lastTap = -Double.infinity
func beginNap(){
    if mini {toggleMini()}
    profile.card.close()
    napping=true
    wakeTaps=0
    hide=0
    peek=false
    target=bounded(panel.frame.origin)
    js("act('idle',1);el('note').style.opacity=0;jig()")
}
func tapPuff(_ now:Double){
    wakeTaps = now-lastTap <= 1.5 ? wakeTaps+1 : 1
    lastTap=now
    if wakeTaps<3 {
        js("el('bounce').animate(['none','scale(1.06,.88)','none'],300)")
        return
    }
    napping=false
    named("jig();act('yawn',1100);say('唔…醒啦～',1800)")
}
var loafUntil=0.0
var recallUntil=0.0
func recallCat(){
    if mini {toggleMini()}
    profile.card.close()
    let mouse=NSEvent.mouseLocation
    let screen=NSScreen.screens.first{$0.frame.contains(mouse)}
    let side:CGFloat=mouse.x > (screen?.visibleFrame.midX ?? mouse.x) ? -64:64
    target=bounded(NSPoint(x:mouse.x+side-112,y:mouse.y-64))
    peek=false;hide=0;loafUntil=0
    touched=Date.timeIntervalSinceReferenceDate
    recallUntil=touched+8
    nextAction=recallUntil
    panel.setFrameOrigin(target)
    panel.orderFrontRegardless()
    named("act('idle',1);say('我在这里～',3000)")
}
var hotKey:EventHotKeyRef?
var hotHandler:EventHandlerRef?
func registerRecall()->Bool {
    var event=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
    let id=EventHotKeyID(signature:0x43506177,id:1)
    let result=InstallEventHandler(GetApplicationEventTarget(),{_,event,_ in
        var key=EventHotKeyID()
        guard let event,GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&key)==noErr,
              key.signature==0x43506177,key.id==1 else{return OSStatus(eventNotHandledErr)}
        DispatchQueue.main.async {recallCat()}
        return noErr
    },1,&event,nil,&hotHandler)
    guard result==noErr else{return false}
    return RegisterEventHotKey(UInt32(kVK_ANSI_Backslash),UInt32(cmdKey),id,GetApplicationEventTarget(),0,&hotKey)==noErr
}
let recallReady=registerRecall()
print("CloudPaw recall hotkey:",recallReady)
fflush(stdout)
func performEmote(_ id:Int){
    guard !napping,emotes.indices.contains(id) else{return}
    if mini {toggleMini()}
    let now=Date.timeIntervalSinceReferenceDate
    lastPaw=now
    emoteUntil=now+(id==0 ? 6.1:3.5)
    askingUntil=id==0 ? emoteUntil:0
    nextAction=emoteUntil
    target=bounded(panel.frame.origin)
    peek=false;hide=0
    js("expression(\(id))")
}
func behave(){
    if napping {return}
    if mini || profile.card.isVisible {return}
    guard !dragging,blockers.isEmpty,let f=NSScreen.main?.visibleFrame else{return}
    let mouse=NSEvent.mouseLocation, now=Date.timeIntervalSinceReferenceDate
    if now<recallUntil || now<loafUntil || now<emoteUntil {return}
    if now-max(lastPaw,touched)>=180 && now>=nextAction {
        performEmote(0)
        return
    }
    let dock=anchor()
    if peek && dock==nil {target=home}
    peek=dock != nil
    if let d=dock {target=d}
    let previousHide=hide
    hide=0
    if personality==1 && (now-touched>2 || previousHide>0) {
        if !peek {target=NSPoint(x:home.x,y:f.minY)}
        let near=hypot(mouse.x-panel.frame.midX,mouse.y-panel.frame.minY-20)<135
        // Keep the ears reachable and hold their position while aiming.
        let aiming=abs(mouse.x-panel.frame.midX)<46 && abs(mouse.y-panel.frame.minY-(peek ? 65:20))<34
        let tucked=near || Int(now)%12>=3
        if peek {
            hide=aiming && [103,111].contains(previousHide) ? previousHide : (tucked ? 111:103)
        } else {
            hide=aiming && [81,86].contains(previousHide) ? previousHide : (tucked ? 86:81)
        }
        return
    }
    guard now>=nextAction else{return}
    let r=Double.random(in:0..<1)
    nextAction=now+[3,6,15,4,12][personality]+Double.random(in:0...3)
    func act(_ s:String,_ ms:Int=2500){js("act('\(s)',\(ms))")}
    func approach(){
        if !peek {target=bounded(NSPoint(x:mouse.x+(mouse.x>f.midX ? -228:4),y:mouse.y-85))}
        if personality != 0 || peek {act("tilt")}
    }
    switch personality {
    case 0:
        if r<0.3 {approach()}
        else if r<0.8 {
            if !peek {target=bounded(NSPoint(x:CGFloat.random(in:f.minX...max(f.minX,f.maxX-224)),y:CGFloat.random(in:f.minY...max(f.minY,f.maxY-222))))}
        } else if r<0.9 {act("stretch")} else {named("say('陪我玩一会儿吧～')")}
    case 2:
        if r<0.55 {act("sleep",14000)} else if r<0.78 {act("flat",10000)} else {act(r<0.9 ? "rub":"yawn")}
    case 3:
        if r<0.75 || now-touched>45 {approach()} else {act("rub")}
    case 4:
        if r<0.23 {act("tilt")}
    default: break
    }
}
var checkedWeb=false
func render(){
    guard blockers.isEmpty else{return}
    let before=panel.frame.origin
    let canRun=personality==0 && !peek && !mini && !napping && !dragging && !profile.card.isVisible
    if !dragging {
        let o=panel.frame.origin
        let distance=hypot(target.x-o.x,target.y-o.y)
        let k:CGFloat=peek ? 1 : (canRun ? min(0.14,10/max(1,distance)):0.14)
        if hypot(target.x-o.x,target.y-o.y)>0.5 {panel.setFrameOrigin(NSPoint(x:o.x+(target.x-o.x)*k,y:o.y+(target.y-o.y)*k))}
    }
    let vx=canRun ? panel.frame.minX-before.x : 0
    let vy=canRun ? before.y-panel.frame.minY : 0
    let p=panel.mouseLocationOutsideOfEventStream
    let mouse=NSEvent.mouseLocation
    let dx=mouse.x-previousMouse.x, dy=mouse.y-previousMouse.y
    previousMouse=mouse
    web.evaluateJavaScript("frame(\(p.x),\(222-p.y),\(peek),\(hide),\(pulling),\(napping),\(dx),\(dy),\(vx),\(vy))"){value,_ in
        if !checkedWeb, value is Bool {
            checkedWeb=true
            web.evaluateJavaScript("""
            (()=>{const r=el('eyes').getBoundingClientRect();
            return [r.width,document.elementFromPoint(r.left+3,r.top+3)?.getAttribute('class'),document.elementFromPoint(1,1)?.tagName]})()
            """){result,error in print("WebKit geometry, face hit, corner:",result as Any,error as Any);fflush(stdout)}
        }
        panel.ignoresMouseEvents = !dragging && (value as? Bool != true)
    }
}
import CryptoKit

// MQTT 3.1.1, clean session, non-retained encrypted game messages.
final class PawRoom {
    let identity=String(UUID().uuidString.prefix(18))
    let topic:[UInt8]
    let key:SymmetricKey
    let emit:(String)->Void
    let socket=URLSession.shared.webSocketTask(with:URL(string:"wss://broker.emqx.io:8084/mqtt")!,protocols:["mqtt"])
    var ready=false,stopped=false,subscribed=false
    var peer="",sent=0,received=0
    var lastSeen=Date(),timer:Timer?
    var buffer=[UInt8]()
    init(code:String,emit:@escaping(String)->Void){
        key=SymmetricKey(data:SHA256.hash(data:Data(("cp-five-key-"+code).utf8)))
        let token=SHA256.hash(data:Data(("cp-five-room-"+code).utf8)).prefix(16).map{String(format:"%02x",$0)}.joined()
        topic=Array(("cloudpaw/v1/"+token).utf8)
        self.emit=emit
    }
    func packet(_ type:UInt8,_ body:[UInt8]){
        guard !stopped else{return}
        var n=body.count,bytes=[type]
        repeat {let b=UInt8(n%128);n/=128;bytes.append(n>0 ? b|128:b)} while n>0
        socket.send(.data(Data(bytes+body))){[weak self] error in
            if error != nil {DispatchQueue.main.async{self?.fail()}}
        }
    }
    func start(){
        socket.maximumMessageSize=8192
        socket.resume()
        packet(16,[0,4,77,81,84,84,4,2,0,45,0,UInt8(identity.utf8.count)]+identity.utf8)
        read()
        timer=Timer.scheduledTimer(withTimeInterval:4,repeats:true){[weak self] _ in
            guard let self else{return}
            if (!self.subscribed || !self.peer.isEmpty) && Date().timeIntervalSince(self.lastSeen)>20 {self.fail();return}
            if self.subscribed {self.publish(self.ready ? "ping":self.peer.isEmpty ? "hello":"pair")}
        }
    }
    func read(){
        socket.receive{[weak self] result in
            DispatchQueue.main.async{
                guard let self,!self.stopped else{return}
                guard case .success(.data(let data))=result else{self.fail();return}
                self.buffer+=data
                self.parse()
                if !self.stopped {self.read()}
            }
        }
    }
    func parse(){
        while buffer.count>=2 && !stopped {
            let type=buffer[0]
            var i=1,length=0,factor=1
            while true {
                guard i<buffer.count else{return}
                let b=buffer[i];i+=1
                length+=Int(b&127)*factor
                if b<128 {break}
                if i>3 {fail();return}
                factor*=128
            }
            guard length<=4096 else{fail();return}
            guard buffer.count>=i+length else{return}
            let body=Array(buffer[i..<(i+length)])
            buffer.removeFirst(i+length)
            switch type {
            case 32:
                guard body==[0,0] else{fail();return}
                packet(130,[0,1,0,UInt8(topic.count)]+topic+[0])
            case 144:
                guard body==[0,1,0] else{fail();return}
                subscribed=true;publish("hello")
            case 48:
                guard body.starts(with:[0,UInt8(topic.count)]+topic),
                      let box=try? AES.GCM.SealedBox(combined:Data(body.dropFirst(2+topic.count))),
                      let plain=try? AES.GCM.open(box,using:key) else{continue}
                handle(String(decoding:plain,as:UTF8.self))
            default:break
            }
        }
    }
    func publish(_ value:String){
        let msg=identity+"|"+peer+"|"+value
        guard let data=try? AES.GCM.seal(Data(msg.utf8),using:key).combined else{fail();return}
        packet(48,[0,UInt8(topic.count)]+topic+data)
    }
    func handle(_ msg:String){
        let parts=msg.components(separatedBy:"|")
        guard parts.count==3,parts[0].count==18,parts[0] != identity else{return}
        let other=parts[0],value=parts[2]
        if value=="hello" && peer.isEmpty && parts[1].isEmpty {
            peer=other;lastSeen=Date();publish("pair");return
        }
        guard parts[1]==identity,peer==other || (peer.isEmpty && value=="pair") else{return}
        peer=other;lastSeen=Date()
        if value=="pair" {publish("ok")}
        if !ready && (value=="pair" || value=="ok") {
            ready=true;emit(identity<peer ? "black":"white");return
        }
        guard ready else{return}
        if value=="bye" {fail();return}
        let fields=value.components(separatedBy:":")
        guard fields.count==2,let seq=Int(fields[0]),let n=Int(fields[1]),(-1...224).contains(n) else{return}
        if seq<=received{return}
        guard seq==received+1 else{fail();return}
        received=seq;emit(String(n))
    }
    func send(_ line:String){sent+=1;publish("\(sent):"+line)}
    func fail(){if !stopped {emit(ready ? "lost":"failed");stop()}}
    func stop(){
        guard !stopped else{return}
        if ready {publish("bye")}
        timer?.invalidate();stopped=true;ready=false
        let task=socket
        DispatchQueue.main.asyncAfter(deadline:.now()+0.25){task.cancel(with:.normalClosure,reason:nil)}
    }
}

final class FiveWindow:NSObject,NSWindowDelegate,WKScriptMessageHandler {
    let window=NSWindow(contentRect:NSMakeRect(0,0,490,640),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
    let page=WKWebView()
    var room:PawRoom?
    override init(){
        super.init()
        window.title="CloudPaw  ·  五子棋"
        window.contentMinSize=NSSize(width:390,height:510)
        window.isReleasedWhenClosed=false
        window.delegate=self
        window.contentView=page
        window.center()
        page.configuration.userContentController.add(self,name:"five")
    }
    func show(){
        if !window.isVisible && !window.isMiniaturized {page.loadHTMLString(themed(fiveHTML),baseURL:nil)}
        app.activate(ignoringOtherApps:true)
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification:Notification){room?.stop();room=nil}
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard let text=message.body as? String else{return}
        if text=="leave" {room?.stop();room=nil;return}
        if text.hasPrefix("join:"){
            let code=String(text.dropFirst(5))
            guard code.range(of:"^[A-Z0-9]{4,12}$",options:.regularExpression) != nil else{return}
            room?.stop()
            let next=PawRoom(code:code){ [weak self] event in
                self?.page.evaluateJavaScript("receive('\(event)')",completionHandler:nil)
            }
            room=next;next.start()
        } else if let n=Int(text),(-1...224).contains(n),room?.ready==true {room?.send(String(n))}
    }
}
let fiveHTML=#"""
<meta charset="utf-8"><style>
*{box-sizing:border-box}body{margin:0;background:#fffafc;color:#423342;font:13px system-ui;text-align:center;-webkit-user-select:none}
header,footer,form{display:flex;align-items:center;gap:7px;margin:12px auto;width:min(92vw,600px)}
b{font-size:17px;margin-right:auto}button,input{border:1px solid #eadbe2;background:white;color:inherit;border-radius:12px;font:inherit;padding:7px 12px}
button{cursor:pointer}button:hover,.on{background:#ffdfeb;border-color:#f2a9c5;color:#8d3157}
button:disabled{opacity:.5;cursor:default}
form[hidden]{display:none}input{flex:1;min-width:0;text-transform:uppercase;-webkit-user-select:text}
#msg{height:35px;line-height:32px;color:#8c4667}
#board{margin:auto;width:min(92vw,calc(100vh - 160px));aspect-ratio:1;display:grid;grid-template-columns:repeat(15,1fr);position:relative;background:#f7dfbf;border-radius:15px;box-shadow:inset 0 0 0 1px #e4c198,0 5px 14px #96604c12}
.lan #board{width:min(92vw,calc(100vh - 210px))}
#board:before{content:'';position:absolute;inset:3.333%;background:linear-gradient(#ac8058 1px,transparent 1px),linear-gradient(90deg,#ac8058 1px,transparent 1px);background-size:calc(100% / 14) calc(100% / 14);border-right:1px solid #ac8058;border-bottom:1px solid #ac8058;pointer-events:none}
#board button{position:relative;padding:0;border:0;background:none;border-radius:50%}
#board button:after{content:'';position:absolute;inset:6%;border-radius:50%}
#board .star:before,#board .last:before{content:'';position:absolute;inset:41%;background:#795536;border-radius:50%}
#board .last:before{z-index:1;background:#ff648a}
#board .b:after{background:radial-gradient(circle at 34% 25%,#605867,#201c26 65%);box-shadow:0 2px 3px #69463760}
#board .w:after{background:radial-gradient(circle at 34% 25%,white 15%,#fff9f2 55%,#c9bcb3);box-shadow:0 2px 3px #69463760}
#board .win:after{outline:2px solid #ec5888}
#board button:not(.b):not(.w):hover:after{background:#fff8}
footer span{margin-right:auto;color:#876c7a}
.ink body{background:white;color:#161616}
.ink #msg,.ink footer span{color:#222}
.ink button,.ink input{border:1.5px solid #171717;border-radius:10px 7px 11px 8px}
.ink header button:hover,.ink button.on,.ink footer button:hover,.ink form button:hover{background:#191919;color:white}
.ink #board{background:white;border:2px solid #222;border-radius:11px 15px 12px 17px;box-shadow:3px 3px #222}
.ink #board:before{filter:grayscale(1)}
.ink #board .star:before,.ink #board .b:after{background:#141414}
.ink #board .w:after{background:white;border:1.6px solid #111}
.ink #board .last:before{background:#111;outline:1.5px solid white}
.ink #board .win:after{outline:2px dashed #222}
.ink #board button:not(.b):not(.w):hover:after{background:#3333}
.ink header b:before{content:'ฅ•ω•ฅ  ';font-size:13px}
</style>
<header><b>五子棋</b><button id="solo" class="on">单机</button><button id="net">联网</button></header>
<form hidden><input placeholder="房间码 · 建议 10–12 位随机字母数字" maxlength="12" autocomplete="off" aria-label="房间码"><button id="join">配对</button></form>
<div id="msg"></div><div id="board"></div>
<footer><span id="count"></span><button id="undo">悔棋</button><button id="again">重新开始</button></footer>
<script>
const $=id=>document.getElementById(id),send=v=>webkit.messageHandlers.five.postMessage(String(v))
const form=document.querySelector('form'),code=document.querySelector('input')
const cells=Array.from({length:225},(_,i)=>{
 const c=document.createElement('button')
 c.onclick=()=>play(i);c.setAttribute('aria-label',(i%15+1)+' 列 '+(Math.floor(i/15)+1)+' 行')
 $('board').appendChild(c);return c
})
let board,moves,win,me=1,lan=false,connected=false,waiting=false,ai,mine=false,theirs=false
const dirs=[[1,0],[0,1],[1,1],[1,-1]]
function ray(i,dx,dy,p){
 let x=i%15+dx,y=Math.floor(i/15)+dy,line=[]
 while(x>=0&&y>=0&&x<15&&y<15&&board[x+y*15]===p){
   line.push(x+y*15);x+=dx;y+=dy
 }
 return [line,x>=0&&y>=0&&x<15&&y<15&&!board[x+y*15]]
}
function lines(i,p){
 return dirs.map(([x,y])=>{
   const [a,l]=ray(i,x,y,p),[b,r]=ray(i,-x,-y,p)
   return {stones:[...a,i,...b],open:Number(l)+Number(r)}
 })
}
function score(i,p){
 return lines(i,p).reduce((v,{stones,open})=>{
   let n=stones.length
   return v+(n>=5?1000000:open?[0,1,12,240,9000][n]*(open===2?5:1):0)
 },0)
}
function best(){
 let top=-1,choice
 board.forEach((p,i)=>{
   if(p)return
   const v=Math.max(score(i,2)*1.1,score(i,1))+Math.random()
   if(v>top){top=v;choice=i}
 })
 return choice
}
function reset(){
 clearTimeout(ai);board=Array(225).fill(0);moves=[];win=[];mine=theirs=false;draw()
}
function turn(){return moves.length%2+1}
function over(){return win.length>0||moves.length===225}
function put(i,p){
 if(!Number.isInteger(i)||i<0||i>=225||board[i]||over()||p!==turn())return false
 board[i]=p;moves.push(i)
 win=lines(i,p).find(a=>a.stones.length>=5)?.stones||[]
 draw();return true
}
function draw(){
 cells.forEach((c,i)=>c.className=(board[i]===1?'b':board[i]===2?'w':[48,56,112,168,176].includes(i)?'star':'')+(moves.at(-1)===i?' last':'')+(win.includes(i)?' win':''))
 $('count').textContent=(me===1?'● 黑棋':'○ 白棋')+' · '+moves.length+' 手'
 $('undo').hidden=lan;$('undo').disabled=!moves.length
 $('again').disabled=lan&&(!connected||mine)
 $('again').textContent=lan?(mine?'等待同意':theirs?'同意重开':'申请重开'):'重新开始'
 $('msg').textContent=lan&&!connected?'EMQX 公共中转 · 双方输入同一随机长码':win.length?(turn()!==me?'你赢啦！':'对方获胜'):over()?'平局':turn()===me?'轮到你了':lan?'等待对方落子':'猫咪思考中…'
}
function play(i){
 if(lan&&!connected||!put(i,me))return
 if(lan)send(i)
 else if(!over())ai=setTimeout(()=>put(best(),2),320)
}
function mode(network){
 send('leave');lan=network;connected=waiting=false;me=1
 document.body.classList.toggle('lan',lan);form.hidden=!lan
 $('solo').classList.toggle('on',!lan);$('net').classList.toggle('on',lan)
 code.disabled=false;$('join').textContent='配对';reset()
 if(lan)code.focus()
}
$('solo').onclick=()=>{if(lan)mode(false)}
$('net').onclick=()=>{if(!lan)mode(true)}
form.onsubmit=e=>{
 e.preventDefault()
 if(waiting||connected)return mode(true)
 const k=code.value.trim().toUpperCase()
 if(!/^[A-Z0-9]{4,12}$/.test(k)){$('msg').textContent='请输入 4–12 位英文字母或数字';return}
 reset();waiting=true;code.disabled=true;$('join').textContent='取消'
 $('msg').textContent='正在通过公网寻找棋友…';send('join:'+k)
}
function receive(v){
 if(!lan)return

 if(v==='lost'||v==='failed'){
   connected=waiting=false;code.disabled=false;$('join').textContent='重新配对';draw()
   $('msg').textContent=v==='lost'?'连接断开，请重新配对':'连接失败，请检查网络或稍后重试';return
 }
 if(waiting&&(v==='black'||v==='white')){
   connected=true;waiting=false;me=v==='black'?1:2;$('join').textContent='离开';reset();return
 }
 if(!connected)return
 if(v==='-1'){theirs=true;if(mine)reset();else draw();return}
 put(Number(v),3-me)
}
$('again').onclick=()=>{
 if(!lan)return reset()
 if(!connected||mine)return
 mine=true;send(-1);if(theirs)reset();else draw()
}
$('undo').onclick=()=>{
 if(lan||!moves.length)return
 clearTimeout(ai)
 do{board[moves.pop()]=0}while(turn()!==1)
 win=[];draw()
}
reset()
</script>
"""#
let fiveWindow=FiveWindow()

final class Actions:NSObject, NSMenuDelegate {
    func menuNeedsUpdate(_ m:NSMenu){
        m.removeAllItems()
        func add(_ s:String,_ tag:Int){
            let item = m.addItem(withTitle:s,action:#selector(choose(_:)),keyEquivalent:"")
            item.target = self
            item.tag = tag
        }
        if m === petMenu {add(recallReady ? "找回猫咪      ⌘、":"找回猫咪",9)}
        add("今日工时 "+String(format:"%02d:%02d:%02d",seconds/3600,seconds/60%60,seconds%60),0)
        m.items.last?.isEnabled = false
        add(running ? "暂停计时" : "继续上班",1)
        add(follow ? "✓ 跟随当前窗口" : "跟随当前窗口",2)
        add("连续工作 "+timeText(streak),0)
        m.items.last?.isEnabled=false
        add("伸个懒腰",3)
        m.items.last?.isEnabled = !napping
        add("摊成一团",5)
        m.items.last?.isEnabled = !napping
        add(napping ? "熟睡中 · 连点三次唤醒":"趴着睡一会儿",4)
        m.items.last?.isEnabled = !napping
        func group(_ title:String,_ entries:[(String,Int)]){
            let sub=NSMenu()
            m.addItem(withTitle:title,action:nil,keyEquivalent:"").submenu=sub
            for (text,id) in entries {
                let item=sub.addItem(withTitle:text,action:#selector(choose(_:)),keyEquivalent:"")
                item.tag=id
                item.target=self
            }
        }
        group("表情与动作",emotes.indices.map{(emotes[$0],30+$0)})
        group("形象",[(ink ? "果冻猫":"✓ 果冻猫",60),(ink ? "✓ 线条小猫":"线条小猫",61)])
        group("小游戏",[("五子棋",20)])
        group("性格 · "+types[personality],types.indices.map{(types[$0],10+$0)})
        for i in keys.indices {
            let n=defaults.integer(forKey:keys[i])
            var choices=[20,30,45,60,90].map{("\($0) 分钟",1000*(i+1)+$0)}
            choices.append(("自定义…",1000*(i+1)))
            choices.append(("5 分钟后提醒",1000*(i+1)+999))
            group("\(labels[i]) · 每 \(n) 分钟",choices)
        }
        m.addItem(.separator())
        add(mini ? "恢复猫咪":"最小化为图标",7)
        add("个人资料",8)
        add("下班并退出",6)
    }
    @objc func choose(_ item:NSMenuItem){
        let id=item.tag
        switch id {
        case 1: tick();running.toggle();streak=0;defaults.set(!running,forKey:"paused");save();display()
        case 2: follow.toggle();defaults.set(follow,forKey:"follow");target=home
        case 5:
            if mini {toggleMini()}
            peek=false;hide=0;target=bounded(cloudPawWindow.frame.origin)
            loafUntil=Date.timeIntervalSinceReferenceDate+8
            nextAction=loafUntil
            js("act('flat',8000)")
        case 4: beginNap()
        case 3:
            nextAction=Date.timeIntervalSinceReferenceDate+3
            js("act('stretch',2900)")
        case 30...50: performEmote(id-30)
        case 60,61:
            ink=id==61
            defaults.set(ink,forKey:"inkCat")
            let apply="document.documentElement.classList.toggle('ink',\(ink))"
            js(apply)
            profile.view.evaluateJavaScript(apply,completionHandler:nil)
            fiveWindow.page.evaluateJavaScript(apply,completionHandler:nil)
        case 20: fiveWindow.show()
        case 9: recallCat()
        case 7: toggleMini()
        case 8: if mini {toggleMini()};profile.show()
        case 6: save();app.terminate(nil)
        case 10...14:
            personality=id-10;defaults.set(personality,forKey:"personality")
            target=home;nextAction=0;touched=0;js("act('idle',1)")
        default:
            let i=id/1000-1
            guard keys.indices.contains(i) else{return}
            var n=id%1000
            if n==999 {remaining[i]=300;return}
            if n==0 {
                let alert=NSAlert()
                alert.messageText=labels[i]+"间隔（1–1440 分钟）"
                let field=NSTextField(frame:NSMakeRect(0,0,200,24))
                field.integerValue=defaults.integer(forKey:keys[i])
                alert.accessoryView=field
                alert.addButton(withTitle:"保存");alert.addButton(withTitle:"取消")
                app.activate(ignoringOtherApps:true)
                guard alert.runModal() == .alertFirstButtonReturn,let v=Int(field.stringValue),(1...1440).contains(v) else{return}
                n=v
            }
            defaults.set(n,forKey:keys[i]);remaining[i]=n*60
        }
    }
}
let actions = Actions()
petMenu.delegate = actions
status.menu = petMenu
struct TapSeries {
    var count=0
    var last = -Double.infinity
    mutating func tap(_ time:Double)->Int {
        count=time-last<=1.5 ? min(5,count+1):1
        last=time
        return count
    }
}
final class Touch:NSView {
    var series=TapSeries()
    var pending:Timer?
    var answered=false
    var start = NSPoint.zero
    var base = NSPoint.zero
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func mouseDown(with event:NSEvent){
        start = NSEvent.mouseLocation
        base = cloudPawWindow.frame.origin
        pending?.invalidate()
        answered=Date.timeIntervalSinceReferenceDate<askingUntil && !napping && !mini
        askingUntil=0
        lastPaw=Date.timeIntervalSinceReferenceDate
        if emoteUntil>lastPaw {emoteUntil=0;js("act('idle',1)")}
        dragging = true
    }
    override func mouseDragged(with event:NSEvent){
        let p = NSEvent.mouseLocation
        if pulling || hypot(p.x-start.x,p.y-start.y)>4 {
            if mini {target=bounded(NSPoint(x:base.x+p.x-start.x,y:base.y+p.y-start.y));cloudPawWindow.setFrameOrigin(target);return}
            follow = false
            defaults.set(false,forKey:"follow")
            home=bounded(NSPoint(x:base.x+p.x-start.x,y:base.y+p.y-start.y));target=home;cloudPawWindow.setFrameOrigin(home);peek=false;hide=0;pulling=true
        }
    }
    override func mouseUp(with event:NSEvent){
        dragging = false
        let p = NSEvent.mouseLocation
        let wasPulled=pulling
        pulling=false
        touched=Date.timeIntervalSinceReferenceDate;nextAction=touched+4
        if wasPulled || hypot(p.x-start.x,p.y-start.y)>4 {
            series=TapSeries()
            if !mini {js("classes.remove('pull');jig()")}
            return
        }
        if mini {toggleMini();return}
        target=cloudPawWindow.frame.origin
        if napping {tapPuff(event.timestamp);return}
        let count=series.tap(event.timestamp)
        hide=0;peek=false
        emoteUntil=touched+3.5
        named("pet(\(personality),\(answered),\(count))")
        // Delay only the double-click action so a third tap can cancel it.
        if count==2 && event.clickCount==2 {
            pending=Timer.scheduledTimer(withTimeInterval:NSEvent.doubleClickInterval,repeats:false){[weak self] _ in
                guard let self,!napping,!mini else{return}
                self.series=TapSeries()
                profile.show()
            }
        }
    }
    override func rightMouseDown(with event:NSEvent){
        pending?.invalidate();series=TapSeries()
        profile.show(menu:true)
    }
}
panel.contentView!.addSubview(Touch(frame:panel.contentView!.bounds))
if let r=NSScreen.main?.visibleFrame {home=NSPoint(x:r.maxX-260,y:r.minY+10)}
target=home;panel.setFrameOrigin(home);display();panel.orderFrontRegardless()
let clockTimer=Timer.scheduledTimer(withTimeInterval:1,repeats:true){_ in tick()}
let behaviorTimer=Timer.scheduledTimer(withTimeInterval:0.15,repeats:true){_ in behave()}
let frameTimer=Timer(timeInterval:1/30,repeats:true){_ in render()}
RunLoop.main.add(frameTimer,forMode:.common)
signal(SIGTERM,SIG_IGN)
let stopSignal=DispatchSource.makeSignalSource(signal:SIGTERM,queue:.main)
stopSignal.setEventHandler {save();defaults.synchronize();app.terminate(nil)}
stopSignal.resume()
app.run()

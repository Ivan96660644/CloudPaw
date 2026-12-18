import Cocoa
import Carbon.HIToolbox
import WebKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let defaults = UserDefaults.standard
let releaseVersion = "1.2.0"
let releasesPage = URL(string:"https://github.com/Ivan96660644/CloudPaw/releases/latest")!
var checkingRelease=false
func checkRelease(manual:Bool) {
    let now=Date().timeIntervalSince1970
    guard !checkingRelease, manual || now-defaults.double(forKey:"lastReleaseCheck")>=86400 else{return}
    checkingRelease=true
    let url=URL(string:"https://api.github.com/repos/Ivan96660644/CloudPaw/releases/latest")!
    var request=URLRequest(url:url,timeoutInterval:12)
    request.setValue("CloudPaw/"+releaseVersion,forHTTPHeaderField:"User-Agent")
    URLSession.shared.dataTask(with:request){ data,response,_ in
        DispatchQueue.main.async {
            checkingRelease=false
            var message="暂时无法检查更新"
            var download=true
            if (response as? HTTPURLResponse)?.statusCode==200,let data,
               let obj=try? JSONSerialization.jsonObject(with:data) as? [String:Any],
               let tag=obj["tag_name"] as? String,
               tag.range(of:#"^v[0-9]+\.[0-9]+\.[0-9]+$"#,options:.regularExpression) != nil {
                defaults.set(now,forKey:"lastReleaseCheck")
                download=releaseVersion.compare(String(tag.dropFirst()),options:.numeric) == .orderedAscending
                message=download ? "CloudPaw "+tag+" 可以下载了" : "已是最新版本"
            } else if !manual {return}
            if !manual && !download {return}
            let alert=NSAlert()
            alert.messageText=message
            alert.informativeText="当前版本 v"+releaseVersion
            if download {alert.addButton(withTitle:"前往 GitHub")}
            alert.addButton(withTitle:download ? "稍后":"好")
            if alert.runModal() == .alertFirstButtonReturn && download {NSWorkspace.shared.open(releasesPage)}
        }
    }.resume()
}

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
var outfit=defaults.integer(forKey:"accessory")
var ink=defaults.bool(forKey:"inkCat")
var salary=defaults.bool(forKey:"salaryCat")
let inkCSS=#"""
.payArt,#payProps{display:none}
.salary .payArt,.styles button.payPick .payArt{display:inline}
.salary .jelly,.styles .payPick .jelly,.styles .payPick .pen,.styles button:not(.payPick) .payArt{display:none}
.salary #mouth,.salary #closed,.salary #lip{stroke:#513127}
.salary #look,.salary #closed{stroke:#284d91}
.salary #gaze{translate:0 -12px}
.salary #features{translate:0 -12px}
.salary .payTail{transform-origin:153px 181px;animation:payWag 2.1s ease-in-out infinite alternate}
@keyframes payWag{from{transform:rotate(9deg)}to{transform:rotate(-14deg)}}
.salary .mood #payProps{display:inline}
.salary .mood.prop .payArms,.salary .mood.hat #gear{display:none}
.salary #payProps *{transition:none}
.salary .peek #payProps,.salary .mini #payProps{display:none}
.salary .peek #gaze{translate:0 -7px}
.salary #note span,.salary header,.salary .stats,.salary .wallet{background:#fff2d6;color:#583a2a}
.salary .faces button,.salary .shop button,.salary .tile{background:#fff7ea;color:#563728}
.salary h4,.salary strong,.salary i,.salary em,.salary .stats div,.salary small{color:#36548b}
.salary .save,.salary .plus{background:#34558b;color:white}
.salary .styles button.payPick.chosen{background:#fff1cd;color:#6a4029}
.styles button.payPick svg{filter:none}
#payProps g[transform]{transform-origin:0 0}
.salary .nap #puff path,.salary .pull #puff path{stroke:#513127}
.salary .nap #puff .closedPay,.salary .pull #puff .closedPay{stroke:#274c8c}
.salary .payRun #breath{animation:payStep .32s ease-in-out infinite}
.salary .payRun .payTail{animation-duration:.28s}
.salary .payRun .payArms{transform-origin:112px 158px;animation:payStride .32s ease-in-out infinite}
@keyframes payStep{50%{transform:translateY(-6px) scale(.98,1.03)}}
@keyframes payStride{25%{transform:rotate(9deg)}75%{transform:rotate(-9deg)}}
#gear>*{display:none}
[data-wear="1"] #gear>:nth-child(1),[data-wear="2"] #gear>:nth-child(2),[data-wear="3"] #gear>:nth-child(3),[data-wear="4"] #gear>:nth-child(4),[data-wear="5"] #gear>:nth-child(5){display:inline}
.ink #gear *{fill:white;stroke:#111}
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
func themed(_ html:String,style:Bool=ink,pay:Bool=salary,wear:Int=outfit)->String{
    "<!doctype html><html data-wear=\"\(wear)\" class=\"\(pay ? "salary":style ? "ink":"")\"><head><style>"+inkCSS+"</style>"+html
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
.flat:not(.pull):not(.nap):not(.mini) #loaf{display:inline}
#softFace{transition:none;transform-origin:112px 144px}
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
#payLift,.liftSleep,.salary .pull #puff,.salary .pull.nap .liftEyes{display:none}
.salary .pull #payLift,.salary .pull.nap .liftSleep{display:inline}
.salary .pull #bounce{transform-origin:112px 52px}
#dangling{transform-origin:112px 120px;transition:transform .2s ease-out}
.salary .pull #looseTail{transform-origin:140px 178px;animation:payWag .68s ease-in-out infinite alternate}
.salary .pull .hangArm{transform-origin:112px 134px;animation:dangle .75s ease-in-out infinite alternate}
.salary .pull .hangArm:last-child{animation-delay:-.75s}
@keyframes dangle{from{transform:rotate(-6deg)}to{transform:rotate(6deg) translateY(3px)}}
.salary #asking,.salary #paw rect{stroke:#523629}
.salary #reach>.skin,.salary #paw rect{fill:#caab90}
.salary #beans>.skin{fill:#fffefa}
.salary #beans g,.salary #paw g{fill:#ff9390;stroke:#c96b60;stroke-width:1.4}
.salary #tinyHeart path:first-child{fill:#ff6277}
.salary #tinyHeart path:last-child{stroke:#294e91}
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
.holding #reach{animation:none;transform:translate(var(--hx,0px),var(--hy,0px)) rotate(var(--turn,0deg));transition:transform .14s ease-out}
.holding #beans{animation:squeeze var(--grip,1.35s) ease-in-out infinite}
.holding #beans ellipse{transform-box:fill-box;transform-origin:center;animation:curl var(--grip,1.35s) ease-in-out infinite}
.holding #tinyHeart{animation:pulse var(--grip,1.35s) ease-in-out infinite}
@keyframes squeeze{0%,100%{transform:scale(.96,.93)}45%{transform:translateY(4px) scale(.84,.77)}}
@keyframes curl{45%{transform:translateY(7px) scale(1.12,.88)}}
@keyframes pulse{45%{transform:translateY(-7px) scale(1.24)}}
#features{stroke-linecap:round;stroke-linejoin:round}
.mood #pose,.mood #features{animation:nod .55s ease-out}
@keyframes nod{40%{transform:rotate(-4deg) scale(1.02,.96)}}
</style>
<svg width="224" height="222" xmlns="http://www.w3.org/2000/svg">
<defs><g id="paw"><rect class="skin" x="-17" y="-17" width="34" height="32" rx="15" fill="white" stroke="#171518" stroke-width="3.5"/>
<g fill="#ff91a9"><ellipse cy="4" rx="8" ry="6"/><circle cx="-9" cy="-4" r="3"/><circle cy="-8" r="3"/><circle cx="9" cy="-4" r="3"/></g></g></defs>
<g id="dust" pointer-events="none" fill="#fffaf5" stroke="#a99aa5" stroke-width="1"></g><rect id="badge" class="skin" x="91" y="161" width="42" height="42" rx="13" fill="#f6d9e7" stroke="#392632" stroke-width="1.5"/>
<g id="scale"><g id="bounce"><g id="payLift" fill="#fffefa" stroke="#523629" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round">
 <g id="dangling">
  <path id="looseTail" fill="#caab90" d="M137 166Q161 195 178 169C188 156 200 171 189 186Q168 211 134 188Z"/>
  <path class="skin" d="M79 111Q70 147 80 180Q79 217 94 216Q105 216 106 191Q112 194 118 191Q121 219 133 215Q146 212 144 181Q154 145 144 111Z"/>
  <path class="hangArm" d="M80 132Q75 177 91 176Q102 175 99 138"/>
  <path class="hangArm" d="M144 132Q149 177 133 176Q122 175 125 138"/>
 </g>
 <path class="skin" fill="#caab90" d="M79 133L42 130L49 119L37 121L48 106L40 108L60 85L60 54Q61 48 84 66Q99 64 104 52Q112 37 120 52Q125 64 140 66Q163 48 164 54L164 85L184 108L176 106L187 121L175 119L182 130L145 133Q112 146 79 133Z"/>
 <path stroke="none" d="M78 135C98 126 94 83 112 83S126 126 146 135L140 143H84Z"/>
 <path stroke-width="3" fill="none" d="M105 61l-5 8M119 61l5 8"/>
 <path stroke="#ff8589" d="M61 115l-2 5m10-5-2 5m90-5-2 5m10-5-2 5"/>
 <path class="liftEyes" stroke="#294e91" stroke-width="9" d="M84 99v14M140 99v14"/>
 <path class="liftSleep" stroke="#294e91" fill="none" d="M76 108q8 7 16 0M132 108q8 7 16 0"/>
 <path fill="#ff9296" d="M106 118c0-7 12-7 12 0s-12 9-12 0Z"/>
</g>
<g id="puff">
<path class="skin" fill="white" stroke="#171518" stroke-width="4" d="M112 195 C61 195 42 183 45 154 Q41 134 54 121 Q58 101 78 96 Q92 84 112 88 Q133 84 146 96 Q166 101 170 121 Q183 134 179 154 C182 183 163 195 112 195Z"/>
<g class="payArt">
<path fill="#caab90" stroke="none" d="M47 153Q47 131 56 123Q63 103 79 98Q112 80 145 98Q166 105 168 123Q178 134 177 153C141 160 134 111 112 111S83 160 47 153Z"/>
<path fill="#ffc4d1" d="M46 174Q112 150 178 174Q190 198 164 198H60Q35 198 46 174Z" stroke-width="4"/>
</g>
<path class="closedPay" fill="none" stroke="#171518" stroke-width="4.5" stroke-linecap="round" d="M77 151q9 8 18 0M129 151q9 8 18 0"/>
</g><g id="loaf">
<path id="puddle" class="skin" fill="white" stroke="#201a21" stroke-width="4" stroke-linejoin="round"/>
<g id="softFace">
<g fill="#ffb0bf"><ellipse cx="64" cy="152" rx="11" ry="5"/><ellipse cx="160" cy="152" rx="11" ry="5"/></g>
<path stroke="#171518" stroke-width="4" stroke-linecap="round" fill="none" d="M74 135q9 5 18 0 M132 135q9 5 18 0 M102 146q5 8 10 0q5 8 10 0"/>
</g>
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
<g id="ears"><g class="payArt" stroke="#523629" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round" fill="#fffefa">
 <path class="payTail skin" fill="#c9a588" d="M147 175Q175 184 188 163C198 147 211 169 199 183Q184 201 147 191Z"/>
 <path class="skin" d="M57 104L59 70Q59 63 67 67L87 80Q109 73 135 79L158 64Q165 60 166 70L168 99L190 121L182 120L192 137L181 134L187 147L155 150Q165 176 158 198Q152 210 139 194Q114 191 84 195Q69 211 65 196Q59 177 68 150L37 148L43 134L31 139L41 121L34 123Z"/>
 <path stroke="none" fill="#caab90" d="M59 105L61 70Q61 66 66 69L87 83Q109 76 136 82L160 66Q164 64 164 71L166 100L183 117L178 117L186 133L176 130L183 145L155 148C132 144 131 99 112 99S91 145 68 148L41 146L47 130L36 135L46 117L40 119Z"/>
 <path stroke="#ff8283" stroke-width="4" d="M56 134l-2 5m10-5-2 5m98-5-2 5m11-5-2 5"/>
 <path class="payArms" fill="none" d="M69 153q-2 40 16 9M155 153q2 40-16 9"/>
</g>

<g class="pen" fill="none" stroke="#161616" stroke-width="4.8" stroke-linecap="round" stroke-linejoin="round">
<path class="skin" fill="white" d="M45 117 Q47 111 53 106 Q53 84 59 68 Q63 64 88 84 Q107 80 135 83 Q152 70 161 67 Q167 68 170 105 C181 116 191 141 181 162 Q175 175 158 182 Q140 192 108 191 C73 192 44 181 39 157 Q34 137 45 117Z"/>
<path stroke-width="3.4" d="M62 93l3-12 9 7M151 88l8-6 2 11M46 137l-22-4M45 148l-19 6M177 137q12-4 22-3M179 148l19 5"/>
<path stroke-width="3.6" d="M61 153l-2 6M69 154l-1 6M155 154l1 6M163 153l2 6"/>
</g><path class="skin jelly" fill="white" stroke="#171518" stroke-width="4" stroke-linejoin="round" d="M51 111 Q50 91 56 73 Q58 67 65 70 L88 85 Q112 81 136 85 L159 70 Q166 67 168 73 Q174 91 173 111 C182 122 188 136 185 152 C181 181 153 195 112 195 C71 195 43 181 39 152 C36 136 42 122 51 111Z"/></g>
<g class="jelly" fill="none" stroke-linecap="round" stroke-linejoin="round">
<path stroke="#e595a6" stroke-width="3.7" d="M61 98l3-15 10 7M150 90l10-7 3 15"/>
<path stroke="#332830" stroke-width="3.6" d="M48 140l-19-4M48 150l-18 5M176 140l19-4M176 150l18 5"/>
</g><g class="jelly" fill="#ffb4c4"><ellipse cx="64" cy="153" rx="13" ry="7"/><ellipse cx="160" cy="153" rx="13" ry="7"/></g>
<g id="gaze" fill="#171518"><g id="eyes"><path class="payArt" stroke="#294e91" stroke-linecap="round" stroke-width="9" d="M83 124v17M141 124v17"/><path class="pen" fill="#111" d="M77 131q1-7 6-6q6 1 5 9q-1 7-6 6q-6-1-5-9M136 132q0-7 5-7q6 0 6 8q0 7-6 7q-5 0-5-8"/><g class="jelly"><ellipse cx="83" cy="134" rx="8" ry="9"/><ellipse cx="141" cy="134" rx="8" ry="9"/><g fill="white"><circle cx="81" cy="131" r="2.6"/><circle cx="139" cy="131" r="2.6"/></g></g></g>
<g stroke="#171518" stroke-width="3.5" stroke-linecap="round" fill="none">
<path id="closed" d="M76 135q7 7 14 0M134 135q7 7 14 0"/>
<path id="mouth" d="M101 144c0 9 11 9 11 0c0 9 11 9 11 0"/>
<ellipse id="open" cx="112" cy="157" rx="9" ry="13" fill="#ff96aa"/></g></g><g id="gear" stroke="#302335" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round">
<g fill="#ff779c"><path d="M147 86Q110 48 119 98Q126 108 147 91Q178 111 175 86Q173 63 147 86Z"/><circle cx="147" cy="88" r="7" fill="#ffda80"/></g>
<path fill="#ffda63" d="M84 88L77 57L98 70L112 46L127 70L147 57L140 88Z"/>
<g fill="white"><path d="M145 75C139 52 165 52 160 75C181 60 190 87 165 88C184 105 157 116 153 95C137 118 120 95 140 86C114 82 130 60 145 75Z"/><circle fill="#ffcf54" cx="152" cy="83" r="10"/></g>
<g fill="#9cddf6"><path d="M121 88Q140 66 156 84L170 75V99L156 90Q140 107 121 88Z"/><circle cx="134" cy="86" r="2"/></g>
<g fill="#9ed486"><path d="M112 82V62Q83 72 84 46Q107 42 112 62Q122 33 145 46Q139 68 112 62"/></g>
</g>
</g>
<g id="paws"><use href="#paw" x="70" y="194"/><use href="#paw" x="154" y="194"/></g>
</g></g><g id="features" fill="none" stroke="#241c23" stroke-width="4"><path id="look"/><path id="lip"/><path id="extra"/></g><g id="payProps" stroke="#513127" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"></g></g><path id="heart" d="M112 78 C70 51 106 41 112 57 C118 41 154 51 112 78"/></g><g id="coin" stroke="#754414" stroke-width="1.5"><circle class="skin" r="12" fill="#ffca46"/><circle r="9" fill="none" stroke="#fff2ac"/><path fill="#fff6d2" d="M0-7L2-2L6 0L2 2L0 7L-2 2L-6 0L-2-2Z"/></g>
<g id="flower" stroke-linecap="round" stroke-width="2" stroke="#493341"><path d="M145 201l14-36" stroke="#457856" stroke-width="3"/><path fill="#90cc8f" d="M151 186q-18 0-14-12q11 1 14 12M150 191q8-16 18-9q-5 11-18 9"/>
<path fill="#ff99b5" d="M159 149c9-10 17 0 11 8c14 4 6 17-3 13c-1 14-16 10-15 1c-14 6-17-10-7-13c-7-10 7-17 14-9Z"/><circle fill="#ffe37d" cx="158" cy="161" r="5"/></g>
<g id="snack" stroke="#412435" stroke-width="1.6"><path fill="#ffac93" d="M111 173l8-4 26 32-15 8Z"/><path fill="white" d="M117 185l10-6 10 12-12 7Z"/><path fill="#d57247" d="M111 174q-8-14 7-5Z"/></g>
<text id="symbol" x="143" y="149" font-size="20"></text></svg>
<div id="note"><span></span></div>
<script>
const el=id=>document.getElementById(id), classes=document.body.classList
let until=0,blink=0,next=0,timer,mode=''
function gift(i,p){
 act(['tease','bouquet','treat'][i],i===0?8000:3500)
 const style=traits[p]
 say(style.gifts[i],2500)
 const poses=[['rotate(-6deg)','rotate(6deg)'],['scale(.96,.91)','rotate(-4deg)'],['scaleY(.91)','scaleY(.96)'],['translateX(5px)','rotate(7deg)'],['skewX(5deg)','rotate(-3deg)']][p]
 el('bounce').animate(['none',...poses,'none'].map(transform=>({transform,easing:'ease-in-out'})),style.speed)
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
function holdPaw(p=0){
 el('reach').style.setProperty('--grip',traits[p].grip+'s')
 act('ask',6000)
 until=Infinity
 classes.add('holding')
 movePaw(0,0)
}
function movePaw(x,y){
 const style=el('reach').style
 style.setProperty('--hx',22*Math.tanh(x/30)+'px')
 style.setProperty('--hy',-14*Math.tanh(y/25)+'px')
 style.setProperty('--turn',12*Math.tanh(x/25)+'deg')
}
function releasePaw(p,seconds){
 classes.remove('holding')
 if(seconds<.32){pet(p,true);return}
 const reply=['拉钩！再玩一次吧～','手心暖暖的…','再握一小会儿嘛','握住你啦 ♡','嗯，允许再握一次']
 expression(seconds>=1.5?traits[p].hold:[21,23,26,27,30][p])
 say(reply[p],2600)
}
// Matching cubic segments let the cheeks spread after the ears sink.
const roundHead='M112 83 C103 83 94 84 87 85 C76 78 63 64 59 70 C54 79 51 99 51 111 C41 122 37 139 39 152 C40 166 49 177 62 183 C74 191 95 195 112 195 C132 195 151 190 162 183 C178 173 183 162 185 152 C187 138 182 122 173 111 C173 96 170 80 165 70 C160 65 148 78 136 85 C127 83 120 83 112 83Z'
const pool='M112 158 C98 158 85 158 71 162 C62 161 54 149 49 154 C46 158 47 165 39 169 C32 173 11 174 10 185 C9 196 36 193 50 194 C66 194 76 202 112 198 C136 195 148 203 174 195 C192 193 216 198 214 185 C213 177 188 173 179 168 C173 165 174 151 167 153 C160 155 158 163 148 161 C136 159 122 158 112 158Z'
const coords=d=>d.match(/\d+/g).map(Number),fromHead=coords(roundHead),toPool=coords(pool)
let meltingAt=0
function melt(now){
 const age=now-meltingAt
 const ease=v=>v*v*(3-2*v)
 const sink=ease(Math.min(1,Math.max(0,age/1050),(Math.max(0,until-now))/720))
 const ripple=Math.sin(age/490)*sink
 let i=0
 const outline=roundHead.replace(/\d+/g,()=>{
   const k=i++,vertical=k%2
   const f=vertical?sink:Math.pow(sink,1.6)
   const wave=vertical ? (toPool[k]<177?1.6:0) : (toPool[k]-112)*.029
   return (fromHead[k]+(toPool[k]-fromHead[k])*f+wave*ripple).toFixed(2)
 })
 el('puddle').setAttribute('d',outline)
 el('softFace').style.transform='translateY('+(35*sink+ripple)+'px) scale(1,'+(1-.38*sink)+')'
}
function clearPay(){
 const layer=el('payProps')
 layer.getAnimations({subtree:true}).forEach(a=>a.cancel())
 layer.replaceChildren()
 classes.remove('prop','hat')
}
function act(m,ms){if(classes.contains('holding'))return;if(mode==='mood')clearPay();classes.remove('holding');classes.remove(mode||'idle');mode=m;classes.add(m);until=Date.now()+ms;if(m==='flat'){meltingAt=Date.now();melt(meltingAt)}}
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
 ['M74 135h16M134 135h16',smile,'M112 182C81 159 81 195 112 182C143 159 143 195 112 182','white'] ,
 ['M73 136q10-16 19 0M141 130v6',grin,'M166 92l4 9 9 3-9 4-4 10-4-10-9-4 9-3Z','#ffe37a'],
 [up,'M101 145q11 31 22 0Z','M57 105v-17l18-5v16M57 105a5 4 0 1 1-2-3M75 99a5 4 0 1 1-2-3','#ffb8ce'],
 ['M73 132q9 10 18 0M133 132q9 10 18 0',smile,'M57 148l-4 8M65 148l-4 8M161 148l-4 8M169 148l-4 8'],
 ['M75 133h7M134 132q8-9 16 0','M107 150q5 4 10 0','M56 164q19-17 29 4M139 168q12-20 29-4','white'],
 ['M72 134h20M132 134h20','M105 151a7 8 0 1 0 14 0a7 8 0 1 0-14 0','M142 107h13l-13 12h13M158 86h16l-16 14h16'],
 ['M75 131q8 9 16 0M133 131q8 9 16 0',smile,'M124 150q14-22 23-9q7 18-23 9Z','#d8edff'],
 [up,kiss,'M112 111C80 93 102 81 112 95C124 79 144 94 112 111Z','#ff94ae'],
 ['M79 135v-5M139 135v-5',smile,'M58 165q20-25 28 1q-4 17-28-1M166 165q-20-25-28 1q4 17 28-1','white'],
 ['M71 128l20 3M133 131l20-3','M105 150h14','M84 132v4M146 132v4'],
 ['M73 130h18M133 130h18','M103 149q11 6 18-3','M79 132v5M139 132v5'],
 [up,grin,'M49 105l-9-12M58 97l-3-15M172 103l11-13M164 95l3-15','#ffcf58'],
 ['M89 128v6M147 128v6','M108 148q6-9 12 0','M162 87C131 52 126 110 162 87C195 53 197 110 162 87M162 80v15','#e3bcff'],
 ['M73 134q8 9 18 0M133 134q8 9 18 0',smile,'M56 165q-5-24 15-18l18 13q5 18-16 17ZM168 165q5-24-15-18l-18 13q-5 18 16 17Z','white'],
 ['M73 128l15 5-15 6M151 128l-15 5 15 6','M102 151q5-6 10 0t10 0','M161 100q-18 25 0 25q17 0 0-25Z','#ade6ff'],
 ['M70 134h22M132 134q9 6 19 0','M107 151q6 4 11-1','M80 135v4M150 112h12l-11 10h12','none'],
 ['M74 133q9 8 18 0M132 133q9 8 18 0',smile,'M144 78q-7 26 21 24q-26 22-34-2q-3-14 13-22Z','#ffda76'],
 ['',kiss,'M82 145C48 120 78 115 82 127C91 111 113 124 82 145ZM142 145C108 120 138 115 142 127C151 111 173 124 142 145Z','#ff829f'],
 [round,'M105 148q7 10 14 0','M42 164q-13-14-24-2q-6 16 20 22M182 164q13-14 24-2q6 16-20 22','white'],
 ['M69 133h24M133 132h22M133 119l21-6','M105 150h13','M78 134v6M141 133v7'],
 ['M68 131q9 7 18 0M129 131h18','M99 149l13-2','M134 133v5M155 105h1M166 105h1M177 105h1']
]
const gestures=[
 ['rotate(-9deg)','rotate(6deg)'],['translateY(-6px) rotate(4deg)','scale(1.03,.96)'],
 ['translateY(3px) rotate(-6deg)','scale(.97,.94)'],['scale(1.05,.84)','rotate(7deg)'],
 ['rotate(6deg)','rotate(9deg) scaleY(.91)'],['scale(1.05,.9)','scale(.98,1.02)'],
 ['rotate(-8deg)','translateY(-4px) rotate(7deg)'],['translateX(-5px) rotate(-6deg)','translateX(5px) rotate(6deg)'],
 ['translateX(-5px) skewX(5deg)','translateX(-5px)'],['scaleY(1.04) rotate(3deg)','rotate(-3deg)'],
 ['scale(1.045,.94)','translateY(-6px) scale(.98,1.045)'],
 ['rotate(7deg)','translateX(5px) rotate(-5deg)'],
 ['scale(.96,.92) rotate(-4deg)','rotate(4deg) scale(.97,.89)'],
 ['translateX(-2px) rotate(-3deg)','translateX(2px) rotate(3deg)'],
 ['rotate(5deg) scaleY(.96)','rotate(8deg) scaleY(.88)'],
 ['scale(1.04,.9)','scale(1.02,.95)'],
 ['rotate(-7deg) scale(1.03)','rotate(7deg) scale(1.06)'],
 ['translateY(-4px) scale(1.04)','scale(1.09,.98)'],
 ['rotate(-3deg)','translateX(-3px) rotate(-8deg)'],
 ['translateX(-4px) skewX(4deg)','translateX(-8px) skewX(8deg)']
]
const traits=[
 {speed:1850,grip:.86,hit:[21,31,4],irritated:14,hold:32,timeout:'星星转起来了！',gifts:['抓到它啦！','花丛里有蝴蝶吗？','吃饱了再玩一轮！']},
 {speed:2750,grip:1.65,hit:[23,33,13],irritated:34,hold:33,timeout:'让我躲一小会儿…',gifts:['我可以碰一下吗？','这朵花…是给我的？','我偷偷吃一小口…']},
 {speed:3300,grip:2.15,hit:[4,36,25],irritated:8,hold:36,timeout:'正好躺一会儿…',gifts:['把金币放枕边吧～','闻着花香打个盹…','闭着眼也能吃到～']},
 {speed:2250,grip:1.12,hit:[27,37,4],irritated:9,hold:38,timeout:'晕了，要抱抱…',gifts:['你的手往哪我就往哪～','一起闻闻吧 ♡','你喂的最好吃！']},
 {speed:2950,grip:1.85,hit:[4,30,12],irritated:39,hold:40,timeout:'我只是想躺下。',gifts:['我才没盯着它。','嗯，品味不错。','这次就破例吃一口。']}
]
function peekGesture(p){
 if(mode||classes.contains('holding'))return
 const steps=[['translateY(-6px)','translateY(-2px)'],['rotate(-3deg)','rotate(2deg)'],['scaleY(.94)','scaleY(.96)'],['translateX(-6px)','translateX(6px)'],['rotate(4deg)','rotate(4deg)']][p]
 el('bounce').animate(['none',...steps,'none'].map(transform=>({transform,easing:'ease-in-out'})),traits[p].speed)
 if(p===2||p===4)blink=Date.now()+(p===2?1200:400)
}
const isSalary=()=>document.documentElement.classList.contains('salary')
function payScene(i){
 const layer=el('payProps')
 if(!isSalary())return
 if(el('lip').getAttribute('d')===grin)el('lip').setAttribute('fill','#ff6277')
 const scene=({12:43,17:42,37:44,38:44,16:45,14:46,31:47,15:48,34:49,20:50,25:51,33:52})[i]||i
 const left='M69 157Q64 181 93 169Q98 155 81 161'
 const right='M155 157Q160 181 131 169Q126 155 143 161'
 const heart='M112 194C57 162 96 138 112 158C130 137 168 160 112 194Z'
 const star='M0-13Q2-2 10 0Q2 2 0 13Q-2 2-10 0Q-2-2 0-13Z'
 const path=(d,f='white')=>'<path fill="'+f+'" d="'+d+'"/>'
 const group=(x,y,s)=>'<g transform="translate('+x+' '+y+')">'+s+'</g>'
 const blue='#294e91',gold='#ffda48',pink='#ff6277'
 const sparkle=group(39,79,path(star,gold))+group(181,60,path(star,gold))
 const cap=path('M44 91Q46 44 79 54Q109 33 148 52Q179 44 180 91Q197 94 190 104H35Q29 94 44 91Z',gold)+path('M47 90Q109 83 177 90M112 51V79M73 62L67 80M148 62L156 80','none')
 const arms=path(left+right)
 function piece(markup,frames=[],ms=850,origin='112px 170px',delay=0){
   const g=document.createElementNS('http://www.w3.org/2000/svg','g')
   layer.append(g);g.innerHTML=markup;g.style.transformOrigin=origin
   if(frames.length)g.animate(frames.map(transform=>({transform})),{duration:ms,iterations:Infinity,easing:'ease-in-out',delay})
 }
 function face(eyes,mouth=smile){
   el('look').setAttribute('d',eyes)
   el('look').setAttribute('stroke-width',eyes===bars?'9':'5.5')
   el('lip').setAttribute('d',mouth===grin?'M102 145Q112 151 122 145C123 176 101 176 102 145Z':mouth)
   el('lip').setAttribute('fill',mouth===grin?pink:'none')
   el('extra').setAttribute('d','')
 }
 const bob=['none','translateY(-6px)','none']
 const wave=['rotate(-6deg)','rotate(6deg)','rotate(-6deg)']
 const bars='M83 124v17M141 124v17'
 if(el('look').getAttribute('d')===dots)el('look').setAttribute('d',bars)
 if(scene<41)return
 classes.add('prop')
 if([43,45].includes(scene))classes.add('hat')
 switch(scene){
 case 41: // typing
   face(bars)
   piece(path('M43 191H171V198H43Z','#b1bdcf'))
   piece(path('M74 156Q98 179 121 179Q124 166 99 163'),bob,330)
   piece(path('M155 157Q155 196 121 192Q110 181 138 177'),bob,330,'112px 170px',165)
   piece(path('M42 154H112L124 196H54Z','#707991')+'<circle cx="83" cy="175" r="5" fill="white" stroke="none"/>')
   piece(sparkle,bob);break
 case 42:
   face(bars,'M108 145a4 4 0 1 0 8 0a4 4 0 1 0-8 0')
   piece(path('M112 136L114 163','none')+path('M89 155H135L130 196H95Z','#efc490')+path('M86 151H138V158H86Z')+path('M102 185h2m7-6h2m7 6h2m-11 4h1','none')+arms,['translateY(3px)','translateY(-4px)','translateY(3px)'],1150);break
 case 43:
   face('',grin)
   piece(cap,bob,1450)
   piece(path('M68 152L112 171L155 152L160 203H64Z','#7692cc')+path('M90 162L112 172L136 162L112 195Z')+arms)
   for(const x of [83,141]){
     piece('<ellipse cx="'+x+'" cy="120" rx="15" ry="18" fill="'+blue+'" stroke="none"/>')
     piece(group(x,120,'<path fill="#ffe652" stroke="none" d="'+star+'"/>'),['scale(.72)','scale(1.18)','scale(.72)'],690,x+'px 120px')
   }
   piece(sparkle,bob,600);break
 case 44:
   face(up,grin)
   piece(path(heart,pink)+arms,['scale(.94)','scale(1.1)','scale(.98)','scale(1.05)','scale(.94)'],920)
   piece('<g transform="translate(4 -10) scale(.28)">'+path(heart,pink)+'</g>',bob);break
 case 45:
   face('',grin);piece(cap)
   piece(path('M61 110H163M66 111Q71 147 102 127L107 111M117 111L122 127Q153 147 158 111','#373240'),bob,1600)
   piece(path('M70 159Q39 176 47 138Q50 126 58 142L63 151'),wave,480,'70px 159px')
   piece(path('M132 154H163L159 192H136Z','#91d9b6')+path(right),bob);break
 case 46:
   face('M70 122L94 131M154 122L130 131',pout)
   piece(path('M69 156Q89 185 128 160Q137 148 116 152L82 164M155 157Q142 183 98 166Q88 151 108 155L144 165'),bob,540)
   for(const x of [28,174])piece(group(x,149,path('M0 0H24V32H0ZM5 9H18M5 16H14')),['translateY(27px) rotate(0deg)','translateY(-54px) rotate(22deg)','translateY(27px) rotate(-20deg)'],1300,x+'px 150px')
   break
 case 47:
   face(up,grin)
   for(const x of [46,178]){
     piece(path(x<100?'M74 163L48 155':'M150 163L176 155','none')+group(x,153,path('M0-19Q14-30 15-14Q32-12 20 1Q30 17 12 16Q7 34-3 20Q-20 27-17 11Q-34 3-20-7Q-23-23-9-16Z',gold)),['translateY(10px)','translateY(-15px)','translateY(10px)'],430,x+'px 160px',x<100?0:210)
   }break
 case 48:
   face(bars,grin)
   piece(path('M68 166Q86 193 107 144Q99 132 90 151L82 158')+path(right))
   piece(path('M180 76C170 51 215 56 199 78L191 87M190 96v1','none'),wave,1050,'190px 85px');break
 case 49:
   face(bars,pout);piece(arms,wave,250)
   for(const x of [42,182])piece(group(x,89,path('M0 0Q-16 23 0 23Q15 22 0 0Z','#8fd7ff')),['none','translateY(29px)','none'],730)
   break
 case 50:
   face(up)
   piece(path('M69 156Q71 191 111 175Q112 153 95 161M155 156Q153 191 113 175Q112 153 129 161'),wave,330);break
 case 51:
   face('M73 131q10 7 20 0M131 131q10 7 20 0')
   piece(path('M35 199Q31 150 112 151Q193 150 189 199Z','#ffc1ce')+path('M41 185Q100 170 182 185','none')+arms,['none','scaleY(1.1)','none'],1750)
   piece(path('M178 76h15l-15 14h15M193 54h19l-19 16h19','none'),bob);break
 case 52:
   face(up,grin)
   piece(path('M63 153Q71 184 108 143Q112 132 98 136L83 147'),wave,390)
   piece(path(right));piece(sparkle,bob);break
 }
 layer.animate([{opacity:0},{opacity:1,offset:.08},{opacity:1,offset:.91},{opacity:0}],3400)
}
function expression(i){
 if(i===0){act('ask',6000);return}
 const [eyes,mouth,detail='',color='none']=faces[i>=41?0:i-1]
 el('look').setAttribute('d',eyes)
 el('look').setAttribute('stroke-width',eyes===dots?'9':'4.6')
 el('lip').setAttribute('d',mouth)
 el('lip').setAttribute('fill',mouth===grin?'#ffacbd':'none')
 el('extra').setAttribute('d',detail)
 el('extra').setAttribute('fill',color)
 act('mood',3400)
 payScene(i)
 if(i>=21&&i<=40){
   const [a,b]=gestures[i-21],body=el('bounce')
   body.getAnimations().forEach(anim=>anim.cancel())
   body.animate(['none',a,b,a,'none'].map(transform=>({transform,easing:'ease-in-out'})),traits[Math.floor((i-21)%10/2)].speed)
 }
}
function pet(p,answered=false,count=1){
 const body=el('bounce')
 body.getAnimations().forEach(a=>a.cancel())
 if(count<=3){
   jig()
   const joy=[
     ['呼噜噜，继续摸嘛 ♡','再来一次！','开心得想打滚！'],
     ['嘿嘿，好舒服呀～','再摸摸耳朵吧 ♡','我喜欢这样！'],
     ['嗯～好舒服呀','呼噜噜，好暖和…','再摸一会儿嘛 ♡'],
     ['最喜欢你啦 ♡','贴贴！再贴贴！','今天也要黏着你～'],
     ['嗯，舒服～','手法不错嘛！','嘿嘿，再来一下也行。']
   ]
   const face=traits[p].hit[count-1]
   expression(answered||Math.random()<.4?12:([25,30].includes(face)?4:face))
   say(answered?'你来啦 ♡':joy[p][count-1],2000)
 }else if(count<=6){
   const annoyed=[
     ['慢一点啦！','别一直戳我呀！','哼，我要生气啦！'],
     ['轻一点嘛…','我想躲起来了！','别戳啦，哼！'],
     ['让我歇一会儿…','还让不让猫睡觉啦？','我要睡觉！不许闹！'],
     ['轻轻摸就好啦','摸得太多啦！','哼，暂时不贴贴了！'],
     ['差不多了吧。','适可而止哦。','够了，不许再戳！']
   ]
   expression(count===4?8:count===5?traits[p].irritated:14)
   say(annoyed[p][count-4],1900)
 }else{
   expression(7)
   say(traits[p].timeout,2600)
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
function knockFace(smash,dir){
 const b=el('bounce')
 b.getAnimations().forEach(a=>a.cancel())
 b.animate((smash?['none','rotate('+(-dir*10)+'deg) scale(1.05,.91)','rotate('+(dir*6)+'deg)','none']:['none','rotate('+(dir*6)+'deg)','none']).map(transform=>({transform,easing:'ease-in-out'})),smash?1275:2110)
 blink=Date.now()+140
}
function companion(text,spar,dir){
 const node=el('note')
 clearTimeout(timer);node.firstChild.textContent=text;node.style.opacity=1
 timer=setTimeout(()=>node.style.opacity=0,spar?1750:3150)
 el('bounce').animate(['none','translateX('+(dir*(spar?29:5))+'px) rotate('+(dir*(spar?12:6))+'deg)','none'].map(transform=>({transform,easing:'ease-in-out'})),spar?480:950)
 if(spar){
   const paw=el('paws')
   paw.style.display='inline'
   const anim=paw.animate([{opacity:0},{opacity:1,transform:'translate('+dir*32+'px,-25px)'},{opacity:0}],520)
   anim.onfinish=()=>paw.style.display=''
 }
}
function frame(x,y,peek,hide,drag,nap,dx,dy,vx,vy){
 trail(vx,vy)
 classes.toggle('payRun',isSalary()&&!mode&&!peek&&!drag&&!nap&&Math.hypot(vx,vy)>1)
 if((drag||nap||classes.contains('mini'))&&['ask','mood'].includes(mode))act('idle',1)
 if(drag&&!classes.contains('pull')){
   el('bounce').getAnimations().forEach(a=>a.cancel())
   swing=lift=0
   el('dangling').style.transform='none'
   if(isSalary())act('idle',1)
 }
 classes.toggle('pull',drag)
 swing=.65*swing+.35*Math.tanh(dx/18)
 lift=.65*lift+.35*Math.tanh(dy/18)
 classes.toggle('nap',nap)
 let now=Date.now()
 if(mode==='flat')melt(now)
 if(mode==='tease'){
   const u=Math.tanh((x-112)/75),v=Math.tanh((y-143)/65)
   el('coin').style.transform='translate('+(112+68*u)+'px,'+(105+18*v+4*Math.sin(now/260))+'px)'
   el('pose').style.transform='rotate('+(8*u)+'deg)'
 }else if(el('pose').style.transform)el('pose').style.transform=''
 if(now>until&&mode){if(mode==='mood')clearPay();classes.remove(mode);mode='';el('bounce').getAnimations().forEach(a=>a.cancel())}
 if(now>next){blink=now+150;next=now+2200+Math.random()*5100}
 classes.toggle('peek',peek);classes.toggle('shut',now<blink||['happy','love','sleep','flat','rub','yawn','bouquet','treat'].includes(mode))

 document.body.style.setProperty('--hide',(peek?0:hide)+'px')
 classes.toggle('tucked',peek&&hide>0)
 document.body.style.setProperty('--offset',(hide===111?8:4)+'px')
 el('face').style.clipPath=peek&&hide?'inset(0 0 '+hide+'px 0)':''
 el('gaze').style.transform='translate('+5*Math.tanh((x-112)/90)+'px,'+4*Math.tanh((y-140)/85)+'px)'
 if(drag&&isSalary()){
   el('bounce').style.transform='rotate('+(17*swing)+'deg) scale('+(1-.04*lift)+','+(1+.075*lift)+')'
   el('dangling').style.transform='rotate('+(9*swing)+'deg) scaleY('+(1+.08*lift)+')'
 }else el('bounce').style.transform=drag?'rotate('+(24*swing)+'deg) scale('+(0.91-.06*lift)+','+(1.14+.18*lift+.07*Math.abs(swing))+')':'none'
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
let messages=["起来走动一下吧～","喝口水吧～","看看远处，放松眼睛吧"]
let types=["活泼","害羞","慵懒","黏人","高冷"]
let bondThresholds=[0,10,30,60]
let bondTypes=[1,2,0,3]
func bondLevel(_ points:Int)->Int {bondThresholds.lastIndex(where:{$0<=points}) ?? 0}
var manualMood: Int? {
    guard defaults.bool(forKey:"fixedMood") else{return nil}
    let id=defaults.integer(forKey:"personality")
    return types.indices.contains(id) ? id:nil
}
var personality:Int {manualMood ?? bondTypes[bondLevel(wallet.bond)]}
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
    var bond:Int {ledger["bond"] ?? 0}
    mutating func spend(_ cost:Int)->Bool{
        guard cost>0,balance>=cost else{return false}
        ledger["balance"]=balance-cost
        ledger["bond"]=bond+cost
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
            named("say('\(msg)')")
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
let signatureFaces=[[31,32,21,22,2,16],[33,34,23,24,13,9],[35,36,25,26,17,20],[37,38,27,28,18,5],[39,40,29,30,8,16]]
let salaryActions=["敲键盘","喝奶茶","发薪日","抱爱心","下班啦","掀文件","加油呀","挠头问号","慌了","搓搓手","盖被窝","捂嘴笑"]
let salaryPools=[[43,46,47],[48,49,50,52],[42,51],[44,47,50],[41,45,48]]
var emotes:[String] {baseEmotes + (salary ? salaryActions:[])}
let baseEmotes=["伸爪求摸","乖巧","吐舌","冒汗","大笑","亲亲","委屈","晕乎乎","不高兴","鼓脸","惊讶","大哭","星星眼","害羞笑","气鼓鼓","好奇","墨镜","捧杯","情书","纸箱","合爪","眨眼闪亮","哼小曲","脸红低头","偷看","困困点头","鼻涕泡","爱心亲亲","蹭脸","斜眼看","傲娇浅笑","元气欢呼","追蝴蝶","捂脸偷笑","紧张冒汗","睡眼惺忪","呼噜小梦","贴贴爱心","等你抱抱","挑眉审视","扭头装酷"]
var askingUntil=0.0
struct IdleClock {
    enum Action {case wait,reach,minimize}
    var since=ProcessInfo.processInfo.systemUptime
    var reached=false
    mutating func poll(_ now:Double)->Action {
        if now-since>=180 {return .minimize}
        if !reached && now-since>=60 {reached=true;return .reach}
        return .wait
    }
}
var petIdle=IdleClock()
func interacted(){petIdle=IdleClock()}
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
    var moodMode=false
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
    func show(menu:Bool=false,secret:Bool=false){
        interacted()
        moodMode=secret
        menuMode=menu
        stamp=""
        let face=petHTML.components(separatedBy:"<g id=\"face\">")[1].components(separatedBy:"<g id=\"paws\">")[0]
        var state:[String:Any]=["favorites":signatureFaces[personality],"secret":secret,"bond":wallet.bond,"thresholds":bondThresholds,"stages":bondTypes,"auto":manualMood==nil,"balance":wallet.balance,"prices":giftPrices,"ink":ink,"emotes":emotes,"name":petName,"kind":types[personality],"types":types,"menu":menu,"running":running,"follow":follow,"nap":napping,"mini":mini,"labels":labels,"minutes":keysForReminders(),"today":timeText(seconds),"session":timeText(streak),"counts":[defaults.integer(forKey:key(0)),defaults.integer(forKey:key(1))]]
        state["salary"]=salary
        state["aliases"]=community.aliases
        state["id"]=petID;state["scores"]=community.wins;state["handle"]=community.handle
        state["guest"]=visit.guest?.name ?? "";state["online"]=community.online
        state["enabled"]=community.enabled;state["items"]=accessories;state["wear"]=outfit
        state["protectedNames"]=community.localNames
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
.meter{height:6px;border-radius:6px;background:#ddd;margin:8px 0;overflow:hidden}.meter div{height:100%;background:#dc6995}.ink .meter div{background:#222}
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
.styles button{min-width:0;flex:1;padding:2px;height:99px;font-size:11px}.styles svg{width:60px;filter:none}
.styles button.ink .pen{display:inline}
.styles button.ink .jelly{display:none}
.styles button.soft .pen{display:none}
.styles button.soft .jelly{display:inline}
.styles button:hover,.styles button.chosen{box-shadow:inset 0 0 0 2px currentColor;background:#f7f7f7;color:#111}
.quick{display:flex;margin:3px 0}.quick button{font-size:11px;padding:0 2px;gap:1px}
.score{padding:7px;font:12px ui-monospace,monospace;border-bottom:1px dashed #bbb}
#list{max-height:270px;overflow:auto}
#mine{font:11px monospace}
#notice{min-height:18px}
.faces{display:grid;grid-template-columns:repeat(3,1fr);gap:5px}.faces button{height:32px;background:#fff3f7;justify-content:center;padding:0}.faces button:hover{background:#ffdae8}#page button{height:34px}#page{padding-top:4px}
</style>
<header><svg viewBox="24 38 176 174"><g>\#(face)</svg><div><b id="name"></b><small id="kind"></small></div><button class="close" aria-label="关闭" onclick="send(-1)">×</button></header>
<main></main>
<script>
const s=\#(json), $=id=>document.getElementById(id),main=document.querySelector('main')
const send=(id,value='')=>webkit.messageHandlers.cat.postMessage({id,value})
$('name').textContent=s.name
$('kind').textContent=s.secret?'小猫心情':s.menu?'陪伴菜单':'猫咪资料卡'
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
let section=0,boardKind=0
function notice(text){if($('notice'))$('notice').textContent=text}
function socialUpdate(scores,online,names){
 s.scores=scores;s.online=online;s.protectedNames=names
 if(section===-10)ranking(boardKind)
 if(section===-11&&online&&$('notice')?.textContent==='正在连接中转…')notice('已连接 · 对方需要在线')
 if(section===-13&&$('local'))$('local').textContent=names.join('、');if(section===-13)notice('已添加 '+names.length+' 个名字 · '+(online?'已连接':'等待同步'))
}
function ranking(index){
 boardKind=index
 const rows=Object.entries({...{[s.handle]:[0,0]},...s.scores}).sort((a,b)=>b[1][index]-a[1][index]||a[0].localeCompare(b[0]))
 main.innerHTML=row('‹','五子棋胜局榜',-6,'返回')+'<div class="row"><button onclick="ranking(0)">'+(!index?'✓ ':'')+'单机</button><button onclick="ranking(1)">'+(index?'✓ ':'')+'联网</button></div><small>'+(s.online?'已连接':'本地缓存')+' · 我的胜局 '+(s.scores[s.handle]||[0,0])[index]+' · 前 100 名'+'</small><div id="list"></div>'
 const list=$('list')
 rows.slice(0,100).forEach(([id,points],i)=>{
   const entry=document.createElement('div')
   entry.className='score'
   entry.textContent=(i+1)+'　'+(id===s.handle?'我 · ':'')+(s.aliases[id]||id.slice(0,8))+'　　 '+points[index]+' 胜'
   list.appendChild(entry)
 })
}
function socialPage(id){
 section=id
 if(id===-10){ranking(0);return}
 if(id===-11){
 main.innerHTML=row('‹','找好友',-6,'返回')+'<h4>我的宠物 ID</h4><div class="row"><input readonly id="mine"><button class="save" onclick="send(202)">复制</button></div><small>仅分享给可信好友。持有 ID 的人可在你在线时邀请分身，看到昵称、形象与装扮。</small>'+row('◎','允许好友邀请',203,s.enabled?'已开启':'已关闭')+'<hr><h4>邀请好友的宠物</h4><div class="row"><input id="friend" maxlength="20" placeholder="粘贴好友 ID"><button class="save" id="invite">邀请</button></div><small id="notice"></small>'
 $('mine').value=s.id
 $('invite').onclick=()=>send(204,$('friend').value)
 notice(s.online?'已连接 · 对方需要在线':'正在连接中转…')
 if(s.guest){
   main.insertAdjacentHTML('beforeend','<h4 id="visiting"></h4>'+row('♡','一起聊天',205)+row('☆','友好切磋',206)+row('↗','送好友回家',207))
   $('visiting').textContent=s.guest+' 正在做客'
 }
 return
 }
 if(id===-12){
 main.innerHTML=row('‹','装扮',-6,'点击换装')+s.items.map((t,i)=>row(['○','⋈','♕','✿','◁','♧'][i],t,210+i,i===s.wear?'✓':'')).join('')+'<small>选择后立即佩戴，再次邀请时同步造型。</small>'
 return
 }
 if(id===-13&&s.secret){
 main.innerHTML=row('‹','沙包反击名单',-6,'返回')+'<small>内置 Ivan、蔡永鑫。添加的名字会以摘要形式同步给其他新版客户端。请勿使用敏感信息。</small><form class="row"><input id="shield" placeholder="输入名字" maxlength="8"><button class="save">添加</button></form><small id="notice"></small><h4>本机添加</h4><div id="local"></div>'
 $('local').textContent=s.protectedNames.join('、')||'还没有添加名字'
 document.querySelector('form').onsubmit=e=>{e.preventDefault();const n=$('shield').value.trim();if(n){send(201,n);$('shield').value=''}}
 }
}
function render(){
 section=0
 if(s.secret){
   const level=s.thresholds.filter(n=>s.bond>=n).length-1
   const next=s.thresholds[level+1]
   const hint=next?'再积攒 '+(next-s.bond)+' 点，成长为'+s.types[s.stages[level+1]]+'型':'已经是最亲密的伙伴啦'
   main.innerHTML='<div class="tile"><div class="row">♡ 亲密度 <strong>'+s.bond+'</strong><em>'+s.kind+'型</em></div><div class="meter"><div style="width:'+Math.min(100,s.bond*100/s.thresholds[3])+'%"></div></div><small>'+hint+'</small></div>'+
   '<h4>成长模式</h4>'+row('♡','自动成长',15,s.auto?'✓':'')+
   '<hr><h4>手动选择 · 暂停自动切换</h4>'+s.types.map((t,j)=>row('◇',t+'型',10+j,!s.auto&&s.kind===t?'✓':'')).join('')+
   '<hr><small>逗猫 +1　猫条 +5　鲜花 +10</small><hr>'+row('✧','沙包反击名单',-13,'管理  ›')
   return
 }
 if(!s.menu){
 main.innerHTML='<form class="row"><input id="edit" aria-label="猫咪名字"><button class="save">保存</button></form><h4>今日记录</h4><div class="row">'+['上厕所 +5','喝水 +2'].map((t,i)=>'<div class="tile"><div class="row">'+t+'<button aria-label="'+t+'加一次" class="plus" onclick="send('+(90+i)+')">+</button></div><b id="c'+i+'"></b></div>').join('')+'</div>'
 main.insertAdjacentHTML('beforeend','<section class="wallet"><div class="row">金币账户 <strong id="balance"></strong><small>每工作 1 分钟 +1</small></div><div class="shop">'+['取币逗猫','送鲜花','喂猫条'].map((label,i)=>'<button onclick="send('+(93+i)+')">'+label+'<span>◉ '+s.prices[i]+'</span></button>').join('')+'</div><div id="receipt">'+(s.nap?'猫咪睡着了，醒来再玩吧':'金币可跨天积攒')+'</div></section>')
 $('edit').value=s.name
 document.querySelector('form').onsubmit=e=>{e.preventDefault();send(92,$('edit').value)}
 }else{
 main.innerHTML='<div class="stats"><div>今日工时<strong id="today"></strong></div><div>连续工作<strong id="session"></strong></div></div>'+
 row(s.running?'Ⅱ':'▷',s.running?'暂停计时':'继续上班',1)+row('◎','跟随当前窗口',2,s.follow?'已开启':'已关闭')+
 '<hr>'+row('☾',s.nap?'熟睡中 · 连点三次唤醒':'趴着睡一会儿',4,'',s.nap)+row('◇','形象',-9,(s.salary?'薪资猫':s.ink?'线条小猫':'果冻猫')+'  ›')+row('✧','表情与动作',-8,'预览  ›',s.nap)+
 '<hr>'+s.labels.map((t,i)=>row(['✧','♧','◉'][i],t+'提醒',-3-i,s.minutes[i]+' 分钟  ›')).join('')+
 '<hr>'+'<div class="quick">'+row('♕','排行榜',-10)+row('♡','找好友',-11)+row('⋈','装扮',-12)+'</div>'+row('●','小游戏',-7,'3 个游戏  ›')+row('♙','个人资料',8)+row('◫',s.mini?'恢复猫咪':'最小化为图标',7)+row('↪','下班并退出',6)
 }
 update(s.today,s.session,...s.counts)
}
function selectItem(id){
 if(id<=-10)return socialPage(id)
 if(id===-9){
   const avatar=document.querySelector('header svg').outerHTML
   main.innerHTML=row('‹','选择形象',-6,'返回')+'<div class="styles">'+['果冻猫','线条小猫','薪资猫'].map((name,i)=>{
     const chosen=(s.salary?2:Number(s.ink))===i
     return '<button class="'+(['soft','ink','payPick'][i])+(chosen?' chosen':'')+'" onclick="send('+(70+i)+')">'+avatar+(chosen?'✓ ':'')+name+'</button>'
   }).join('')+'</div><small>形象和卡片配色会一起切换</small>'
   return
 }
 if(id===-8){main.innerHTML='<section>'+row('‹','表情与动作',-6,'返回')+'<hr><div class="faces"><button onclick="selectItem(22)">轻敲屏幕</button><button onclick="selectItem(23)">敲碎屏幕</button><button onclick="selectItem(5)">摊成一团</button>'+[...new Set([...(s.salary?s.emotes.map((_,i)=>i).slice(41):[]),0,...s.favorites,...s.emotes.map((_,i)=>i)])].map(i=>'<button onclick="selectItem('+(100+i)+')">'+s.emotes[i]+'</button>').join('')+'</div></section>';return}
 if(id===-7){main.innerHTML='<section id="page">'+row('‹','小游戏',-6,'返回')+'<hr>'+row('●','五子棋',20,'单机 / 联网')+row('☆','工作受气包',21,'沙包 / 布偶')+row('💥','让人暴躁的工单',24,'联网')+'</section>';return}
 if(id===-6)return render()
 if(id>=0)return send(id)
 const i=-3-id,n=1000*(i+1)
 if(i<0||i>=s.labels.length)return
 main.innerHTML='<section id="page">'+row('‹',s.labels[i]+'提醒',-6,'返回')+'<hr>'+
 [20,30,45,60,90].map(m=>row('◷','每 '+m+' 分钟',n+m,s.minutes[i]===m?'✓':'')).join('')+row('✎','自定义间隔…',n)+row('◷','5 分钟后提醒',n+999)+'</section>'
}
document.onkeydown=e=>{if(e.key==='Escape')send(-1)}
render()
</script>
"""#),baseURL:nil)
        if let f=cloudPawWindow.screen?.visibleFrame {
            let x=cloudPawWindow.frame.midX
            let h:CGFloat=secret ? 458 : menu ? 456:378
            let y=min(f.maxY-h-5,max(f.minY+5,cloudPawWindow.frame.minY+65-h/2))
            card.setFrame(NSMakeRect(x+320<f.maxX ? x+54:x-312,y,258,h),display:true)
        }
        app.activate(ignoringOtherApps:true)
        card.makeKeyAndOrderFront(nil)
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard let body=message.body as? [String:Any],let id=body["id"] as? Int else{return}
        if ((10...15).contains(id) || id==201) && (!moodMode || !card.isVisible) {return}
        let value=body["value"] as? String ?? ""
        switch id {
        case 201: community.add(value.trimmingCharacters(in:.whitespacesAndNewlines));return
        case 202:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(petID,forType:.string)
            community.notice("已复制宠物 ID");return
        case 203:
            community.enabled.toggle();defaults.set(!community.enabled,forKey:"hideFromFriends")
            view.evaluateJavaScript("s.enabled=\(community.enabled);socialPage(-11)",completionHandler:nil);return
        case 204: community.find(value);return
        case 205,206: visit.spar=id==206;visit.next=0;card.close();return
        case 207: visit.leave();card.close();return
        case 210...215:
            outfit=id-210;defaults.set(outfit,forKey:"accessory")
            let apply="document.documentElement.dataset.wear='\(outfit)'"
            js(apply);view.evaluateJavaScript(apply+";s.wear=\(outfit);socialPage(-12)",completionHandler:nil);return
        default:break
        }
        if (93...95).contains(id){
            let oldMood=personality
            let choice=id-93
            guard !menuMode,card.isVisible,!napping,!mini,wallet.spend(giftPrices[choice]) else{return}
            defaults.set(wallet.ledger,forKey:"pawCoins")
            card.close()
            let now=Date.timeIntervalSinceReferenceDate
            emoteUntil=now+(choice==0 ? 8:3.5)
            interacted();askingUntil=0;nextAction=emoteUntil
            target=bounded(cloudPawWindow.frame.origin)
            peek=false;hide=0
            named("gift(\(choice),\(personality))")
            if personality != oldMood {
                let line=["想和你一起玩！","有点害羞…","在你身边好放松～","我想一直陪着你 ♡","嗯？"][personality]
                DispatchQueue.main.asyncAfter(deadline:.now()+2.6){
                    if !napping && !mini {named("say('\(line)',2200)")}
                }
            }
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
    func windowDidResignKey(_ notification:Notification){if menuMode && card.isVisible {interacted();card.orderOut(nil)}}
    func windowWillClose(_ notification:Notification){interacted();touched=Date.timeIntervalSinceReferenceDate;nextAction=touched+2}
}
func keysForReminders()->[Int]{keys.map{defaults.integer(forKey:$0)}}
let profile=Profile()
func toggleMini(){
    interacted()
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
    interacted()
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
    emoteUntil=now+(id==0 ? 6.1:3.5)
    askingUntil=id==0 ? emoteUntil:0
    nextAction=emoteUntil
    target=bounded(panel.frame.origin)
    peek=false;hide=0
    js("expression(\(id))")
}
var previousGesture = -1
var nextGesture=Date.timeIntervalSinceReferenceDate+12
func behave(){
    if mini || profile.card.isVisible {return}
    guard !dragging,blockers.isEmpty,let f=NSScreen.main?.visibleFrame else{return}
    let mouse=NSEvent.mouseLocation, now=Date.timeIntervalSinceReferenceDate
    switch petIdle.poll(ProcessInfo.processInfo.systemUptime) {
    case .minimize: toggleMini();return
    case .reach:
        if !napping {performEmote(0);return}
    case .wait:break
    }
    if napping || now<recallUntil || now<loafUntil || now<emoteUntil {return}
    if visit.guest != nil {visit.play(now);return}
    let dock=anchor()
    if peek && dock==nil {target=home}
    peek=dock != nil
    if let d=dock {target=d}
    // Small movements keep the face behind the window edge.
    if peek && now>=nextGesture && now>=nextAction {
        nextGesture=now+[7,15,18,9,26][personality]+Double.random(in:0...4)
        js("peekGesture(\(personality))")
        if personality != 1 {nextAction=now+3.5;return}
    }
    if !peek && personality==1 && now-touched>=5 && now>=nextGesture {
        nextGesture=now+Double.random(in:14...22)
        js("peekGesture(1)")
    }
    if !peek && now>=nextAction && now>=nextGesture && (personality != 1 || now-touched<5) {
        nextGesture=now+[10,24,21,12,32][personality]+Double.random(in:0...6)
        let pool=signatureFaces[personality] + (salary ? salaryPools[personality]+[running ? 41:45]:[])
        let options=pool.filter{$0 != previousGesture}
        let id=options.randomElement() ?? pool[0]
        previousGesture=id
        hide=0
        nextAction=now+3.5
        js("expression(\(id))")
        return
    }
    let previousHide=hide
    hide=0
    if personality==1 && now<nextAction && previousHide==0 {return}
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
        } else if r<0.9 {act("tilt")} else {named("say('陪我玩一会儿吧～')")}
    case 2:
        if r<0.55 {act("sleep",14000)} else if r<0.78 && !peek {loafUntil=now+10;act("flat",10000)} else {act(r<0.9 ? "rub":"yawn")}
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
    if visit.guest != nil {visit.place()}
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
    var topic:[UInt8]
    var sharedFeed:((String,String)->Void)?
    var prefix="cloudpaw/social/v3/"
    var pingCount=0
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
        if sharedFeed != nil {topic=Array((prefix+"#").utf8)}
        socket.maximumMessageSize=65536
        socket.resume()
        packet(16,[0,4,77,81,84,84,4,2,0,45,0,UInt8(identity.utf8.count)]+identity.utf8)
        read()
        timer=Timer.scheduledTimer(withTimeInterval:4,repeats:true){[weak self] _ in
            guard let self else{return}
            if (!self.subscribed || !self.peer.isEmpty) && Date().timeIntervalSince(self.lastSeen)>20 {self.fail();return}
            if self.sharedFeed != nil {
                self.pingCount+=1
                if self.pingCount%4==0 {self.packet(192,[])}
                return
            }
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
                subscribed=true
                if let sharedFeed {sharedFeed("ready","")} else {publish("hello")}
            case 48,49:
                if let sharedFeed {
                    guard body.count>=2 else{continue}
                    let n=Int(body[0])*256+Int(body[1])
                    guard n>prefix.utf8.count,n+2<=body.count else{continue}
                    let route=String(decoding:body[2..<(n+2)],as:UTF8.self)
                    guard route.hasPrefix(prefix) else{continue}
                    let path=String(route.dropFirst(prefix.count))
                    if type==49 && !path.hasPrefix("rank/") && !path.hasPrefix("shield/"){continue}
                    sharedFeed(path,String(decoding:body.dropFirst(n+2),as:UTF8.self));continue
                }
                guard type==48 else{continue}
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

func digest(_ value:String)->String {
    SHA256.hash(data:Data(value.utf8)).map{String(format:"%02x",$0)}.joined()
}
func encoded<T:Encodable>(_ value:T)->String {
    String(decoding:try! JSONEncoder().encode(value),as:UTF8.self)
}
func shieldHash(_ value:String)->String {
    digest("bag.v1."+value.precomposedStringWithCompatibilityMapping.trimmingCharacters(in:.whitespacesAndNewlines).lowercased())
}
struct Visitor:Codable {
    let name:String
    let salary:Bool?
    let ink:Bool
    let wear:Int
    let mood:Int
    let nonce:String
}
let accessories=["不佩戴","蝴蝶结","小皇冠","小雏菊","小鱼发夹","小绿芽"]

let petID:String={
    if let existing=defaults.string(forKey:"cloudID"){return existing}
    let id=String(UUID().uuidString.replacingOccurrences(of:"-",with:"").prefix(20))
    defaults.set(id,forKey:"cloudID")
    return id
}()

// Only the holder of the private visit code can read the appearance reply.
func sealVisitor(_ visitor:Visitor,_ code:String)->String? {
    let key=SymmetricKey(data:SHA256.hash(data:Data(("visit."+code).utf8)))
    return (try? AES.GCM.seal(Data(encoded(visitor).utf8),using:key))?.combined?.base64EncodedString()
}
func openVisitor(_ text:String,_ code:String)->Visitor? {
    let key=SymmetricKey(data:SHA256.hash(data:Data(("visit."+code).utf8)))
    guard let bytes=Data(base64Encoded:text),let box=try? AES.GCM.SealedBox(combined:bytes),
          let data=try? AES.GCM.open(box,using:key),
          let pet=try? JSONDecoder().decode(Visitor.self,from:data),pet.name.count<=12,
          (0...5).contains(pet.wear),(0...4).contains(pet.mood) else{return nil}
    return pet
}
final class Community {
    var bus:PawRoom?
    var protected=Set(defaults.stringArray(forKey:"counterHashes") ?? [])
    var localNames=defaults.stringArray(forKey:"counterLocal") ?? []
    var wins=defaults.dictionary(forKey:"fiveStandings") as? [String:[Int]] ?? [:]
    let handle=String(digest("score."+petID).prefix(12)).uppercased()
    var enabled = !defaults.bool(forKey:"hideFromFriends")
    var aliases=defaults.dictionary(forKey:"friendAliases") as? [String:String] ?? [:]
    var pendingID="",nonce=""
    var online:Bool {bus?.subscribed==true && bus?.stopped==false}
    var previousReply=Date.distantPast
    func start(){
        let client=PawRoom(code:"social-transport"){[weak self] _ in
            DispatchQueue.main.asyncAfter(deadline:.now()+12){self?.start()}
        }
        bus=client
        client.sharedFeed={ [weak self] path,value in self?.receive(path,value) }
        client.start()
    }
    func post(_ path:String,_ value:String,keep:Bool=false){
        guard online,let bus else{return}
        let bytes=Array((bus.prefix+path).utf8)
        bus.packet(keep ? 49:48,[0,UInt8(bytes.count)]+bytes+Array(value.utf8))
    }
    func sendScore(){
        guard let w=wins[handle] else{return}
        post("rank/"+handle,"\(w[0]),\(w[1])",keep:true)
    }
    func award(_ index:Int){
        var score=wins[handle] ?? [0,0];score[index]+=1
        wins[handle]=score
        defaults.set(wins,forKey:"fiveStandings")
        sendScore();refresh()
    }
    func add(_ name:String){
        guard !name.isEmpty,name.utf16.count<=8 else{return}
        let key=shieldHash(name)
        if !localNames.contains(name){localNames.append(name);defaults.set(localNames,forKey:"counterLocal")}
        protect(key)
        post("shield/"+key,"1",keep:true)
        refresh()
    }
    func protect(_ key:String){
        if protected.count<4096 && protected.insert(key).inserted {
            defaults.set(Array(protected),forKey:"counterHashes")
            breakWindow.page.evaluateJavaScript("rename()",completionHandler:nil)
        }
    }
    func receive(_ path:String,_ value:String){
        if path=="ready" {
            sendScore()
            for name in localNames.prefix(100){post("shield/"+shieldHash(name),"1",keep:true)}
            refresh();return
        }
        let pair=path.split(separator:"/")
        guard pair.count==2 else{return}
        let id=String(pair[1])
        guard id.utf8.allSatisfy({(48...57).contains($0)||(65...70).contains($0)||(97...102).contains($0)}) else{return}
        switch pair[0]{
        case "shield":
            if id.count==64 && value=="1"{protect(id)}
        case "rank":
            let parts=value.components(separatedBy:",")
            guard id.count==12,id != handle,parts.count==2,let a=Int(parts[0]),let b=Int(parts[1]),
                  (0...999999).contains(a),(0...999999).contains(b),wins.count<5000 || wins[id] != nil else{return}
            let old=wins[id] ?? [0,0],new=[max(a,old[0]),max(b,old[1])]
            if old != new {wins[id]=new;defaults.set(wins,forKey:"fiveStandings");refresh()}
        case "ask":
            guard enabled,id==digest("find."+petID),UUID(uuidString:value) != nil,Date().timeIntervalSince(previousReply)>0.6 else{return}
            previousReply=Date()
            let pet=Visitor(name:petName,salary:salary,ink:ink,wear:outfit,mood:personality,nonce:value)
            if let data=sealVisitor(pet,petID){post("reply/"+id,data)}
        case "reply":
            guard !pendingID.isEmpty,id==digest("find."+pendingID),let pet=openVisitor(value,pendingID),pet.nonce==nonce else{return}
            let friendHandle=String(digest("score."+pendingID).prefix(12)).uppercased()
            aliases[friendHandle]=pet.name
            defaults.set(aliases,forKey:"friendAliases")
            pendingID="";nonce=""
            profile.card.close();visit.arrive(pet)
        default:break
        }
    }
    func find(_ code:String){
        let id=code.uppercased().trimmingCharacters(in:.whitespacesAndNewlines)
        guard id != petID,id.range(of:"^[A-F0-9]{20}$",options:.regularExpression) != nil else{notice("请填写另一只猫的 20 位 ID");return}
        guard online else{notice("中转未连接，请稍后重试");return}
        pendingID=id;nonce=UUID().uuidString
        let request=nonce
        notice("正在找这只小猫…")
        post("ask/"+digest("find."+id),request)
        DispatchQueue.main.asyncAfter(deadline:.now()+12){[weak self] in
            guard let self,self.nonce==request else{return}
            self.pendingID="";self.nonce="";self.notice("未找到，请确认 ID、在线状态和来访开关")
        }
    }
    func notice(_ msg:String){profile.view.evaluateJavaScript("notice("+encoded(msg)+")",completionHandler:nil)}
    func refresh(){
        if profile.card.isVisible {profile.view.evaluateJavaScript("socialUpdate(\(encoded(wins)),\(online),\(encoded(localNames)))",completionHandler:nil)}
    }
}
let community=Community()

final class Visit {
    let panel=NSPanel(contentRect:NSMakeRect(0,0,224,222),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let page=WKWebView()
    var guest:Visitor?
    var spar=false,turn=0
    var next=0.0
    init(){
        panel.isOpaque=false;panel.backgroundColor = .clear;panel.hasShadow=false
        panel.level = .floating;panel.ignoresMouseEvents=true;panel.hidesOnDeactivate=false
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
        page.setValue(false,forKey:"drawsBackground");panel.contentView=page
    }
    func arrive(_ pet:Visitor){
        interacted()
        guest=pet;turn=0;spar=false;next=Date.timeIntervalSinceReferenceDate+1
        if mini {toggleMini()}
        hide=0;peek=false
        target=bounded(cloudPawWindow.frame.origin)
        let html=themed(petHTML,style:pet.ink,pay:pet.salary ?? false,wear:pet.wear)
        page.loadHTMLString(html,baseURL:nil)
        place()
    }
    func leave(){guest=nil;panel.orderOut(nil);nextAction=Date.timeIntervalSinceReferenceDate+2}
    func place(){
        guard guest != nil else{return}
        guard !mini,let f=cloudPawWindow.screen?.visibleFrame else{panel.orderOut(nil);return}
        let p=cloudPawWindow.frame
        let x=p.midX+(p.midX>f.midX ? -155:155)
        panel.setFrameOrigin(NSPoint(x:x-112,y:max(f.minY,min(f.maxY-222,p.minY))))
        if !panel.isVisible {panel.orderFrontRegardless()}
    }
    func play(_ now:Double){
        guard let pet=guest,now>=next,!napping,now>=emoteUntil,now>=loafUntil else{return}
        next=now+(spar ? 2.6:4)
        let talks=[["今天玩什么？","一起追光点吧！"],["我有点害羞…","悄悄陪着你。"],["要睡午觉吗？","分你半个枕头～"],["挨着我坐吧！","你身边真暖和 ♡"],["你也来了？","嗯，路过看看。"]]
        let chats=[
            ["今天攒了几枚金币？","都换成猫条啦！"],
            ["要不要一起看窗外？","我刚发现一只小鸟。"],
            ["你先挑个午睡的地方？","就这里吧，暖洋洋的。"],
            ["你闻到花香了吗？","藏在耳朵后面呢。"]
        ]
        let mine=turn%2==0
        let round=(turn/2)%(chats.count+1)
        let talk=round==0 ? talks[mine ? personality:pet.mood] : chats[round-1]
        let duel=[["看我的喵喵拳！","轻轻挡住～"],["再来一招！","嘿，躲开了！"],["碰个爪？","这局平手！"]]
        let line=(spar ? duel[(turn/2)%duel.count]:talk)[mine ? 0:1]
        let dir=panel.frame.midX>cloudPawWindow.frame.midX ? 1:-1
        let text=encoded((mine ? petName:pet.name)+"："+line)
        let script="companion(\(text),\(spar),\(mine ? dir:-dir))"
        if mine {js(script)} else {page.evaluateJavaScript(script,completionHandler:nil)}
        turn+=1
    }
}
let visit=Visit()

// Both games are silent. Block media loads even if future markup includes a media element.
func gamePage(_ html:String)->String {
    themed("<meta http-equiv=\"Content-Security-Policy\" content=\"media-src 'none'; object-src 'none'\">"+html)
}
final class BreakWindow:NSObject,WKScriptMessageHandler {
    let window=NSWindow(contentRect:NSMakeRect(0,0,404,514),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
    let page=WKWebView()
    override init(){
        super.init()
        page.configuration.userContentController.add(self,name:"shield")
        window.title="CloudPaw · 工作受气包"
        window.isReleasedWhenClosed=false
        window.contentView=page
        window.center()
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard let name=message.body as? String,name.utf16.count<=8 else{return}
        let match=community.protected.contains(shieldHash(name))
        page.evaluateJavaScript("if($('title').value.trim()===\(encoded(name)))counter=\(match)",completionHandler:nil)
    }
    func show(){
        if !window.isVisible && !window.isMiniaturized {page.loadHTMLString(gamePage(breakHTML),baseURL:nil)}
        app.activate(ignoringOtherApps:true)
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }
}
let breakHTML=#"""
<meta charset="utf-8"><style>
*{box-sizing:border-box}body{margin:0;padding:16px;background:#fffafd;font:13px system-ui;color:#3c303d;-webkit-user-select:none}
header,nav,footer{display:flex;align-items:center;gap:8px}h1{font-size:18px;margin:0 auto 0 0}
button,input{font:inherit;color:inherit;background:white;border:1px solid #e3d6df;border-radius:12px;padding:7px 13px}
button{cursor:pointer}button:hover,button.on{background:#ffdfeb;border-color:#dc95ac;color:#862949}
nav{margin:12px 0}input{min-width:0;flex:1;-webkit-user-select:text}
section{position:relative;background:radial-gradient(#e9d9db 1px,transparent 1px) 0 0/14px 14px,#fff2df;border:1px solid #ecdccc;border-radius:22px;overflow:hidden}
svg{display:block;width:100%;height:304px;stroke:#392c39;stroke-width:3;stroke-linecap:round;stroke-linejoin:round;fill:none}
#speech{position:absolute;top:13px;left:50%;transform:translateX(-50%);padding:8px 16px;background:white;border:2px solid #443443;border-radius:18px;white-space:nowrap;box-shadow:2px 3px #443443}
#speech:after{content:'';position:absolute;background:white;left:46%;bottom:-7px;width:10px;height:10px;transform:rotate(45deg);border-right:2px solid;border-bottom:2px solid}
#toy,.doll #bag,#oops,.ouch #calm{display:none}.doll #toy,.ouch #oops{display:inline}
#target{transform-origin:185px 170px}#swing{cursor:pointer}#label{font:700 13px system-ui;fill:#392c39;stroke:none;text-anchor:middle}
#glove,#kitten,#lash,#spark{opacity:0;pointer-events:none}
footer{margin-top:12px}footer button{flex:1;font-weight:600;padding:10px 4px;box-shadow:0 3px #ebd7df}button:active{transform:translateY(2px)}
aside{margin-top:12px;display:flex;justify-content:space-between;font-size:12px;color:#826777}
.ink body{background:white;color:black;filter:grayscale(1)}.ink section,.ink button,.ink input{background-color:white;border-color:#222}
.ink button.on,.ink button:hover{background:#222;color:white}.ink svg [fill]:not([fill="none"]):not(.dark){fill:white}
</style>
<header><h1>工作受气包</h1><button id="reset">重新开始</button></header>
<nav><input id="title" aria-label="受气包名字" maxlength="8" placeholder="给它取个名字" value="临时加班"><button class="on" id="bagBtn">沙包</button><button id="toyBtn">人形布偶</button></nav>
<section>
<svg viewBox="0 0 370 304" xmlns="http://www.w3.org/2000/svg">
<ellipse class="dark" cx="185" cy="282" rx="63" ry="7" fill="#3a2336" opacity=".12" stroke="none"/>
<g id="swing">
<path d="M185 0V59M159 104L185 59L211 104"/>
<circle cx="185" cy="62" r="6" fill="white"/>
<g id="target">
<g id="bag">
<rect x="127" y="91" width="116" height="170" rx="33" fill="#f69487"/>
<path d="M129 111Q185 122 241 111M129 239Q185 250 241 239" stroke-dasharray="5 6"/>
<path d="M140 127v90" stroke="#ffd7c1" stroke-width="6"/>
<path d="M157 97v10m14-10v11m14-11v11m14-11v11m14-11v10"/>
</g>
<g id="toy">
<g fill="#796886">
<path d="M148 216h74l-3 39h-29l-5-24-5 24h-29Z"/>
<path class="dark" fill="#493e55" d="M151 248h28v15q-2 9-33 5q-14-10 5-20ZM191 248h28q19 10 5 20q-31 4-33-5Z"/>
</g>
<path fill="#ffe1c6" d="M122 193q-24 8-12 23q15 13 30-9ZM248 193q24 8 12 23q-15 13-30-9Z"/>
<path fill="#b5b9ec" d="M148 173q-17 1-33 22l22 16l11-12v26h74v-26l11 12l22-16q-16-21-33-22Z"/>
<path fill="white" d="M157 171l12 18l16-10l16 10l12-18Z"/>
<path fill="#ffe1c6" d="M131 125c-22-7-22 26 2 22q12 30 52 30t52-30c24 4 24-29 2-22Q240 82 185 82T131 125Z"/>
<path class="dark" fill="#514052" d="M130 133Q111 85 161 79Q178 68 195 77Q246 73 240 130L231 134L224 112Q197 110 181 95Q173 110 145 115L138 133Z"/>
<path stroke="#a38ca4" d="M145 101q7-10 19-12m36-2q14 1 20 9"/>
<path stroke-width="1.6" stroke-dasharray="3 4" d="M137 139q8 31 48 31t48-31M153 220h64M128 190l12 9m102-9l-12 9"/>
<path stroke="#e89190" stroke-width="4" d="M146 147l6 1m66 0l6-1"/>
</g>
<g id="calm"><path stroke-width="8" d="M161 134v5m48-5v5"/><path d="M177 151q8 7 16 0"/></g>
<g id="oops"><path stroke-width="4" d="M152 128l17 8-17 7m66-15-17 8 17 7M174 157q11-16 22 0"/><path fill="#ace3ff" d="M223 146q-12 18 0 18t0-18Z"/></g>
<rect x="144" y="186" width="82" height="32" rx="8" fill="white"/>
<text id="label" x="185" y="207"></text>
</g></g>
<g id="glove"><path fill="#f05c73" d="M24 166Q17 124 57 124Q95 122 96 147L93 170Q91 192 61 189L28 186Z"/><path fill="#ff8191" d="M54 173Q49 154 69 153Q86 152 83 169L78 184L47 189"/><rect x="10" y="149" width="26" height="43" rx="6" fill="#fff"/></g>
<g id="kitten"><path fill="white" d="M13 224Q8 192 21 177L23 150L45 163Q60 158 71 163L92 149L91 181Q119 231 63 235Q25 240 13 224Z"/><path d="M36 189l9 4-9 4m37-8-9 4 9 4m-25 8q4 7 8 0q4 7 8 0"/>
<g id="swat"><rect x="82" y="151" width="36" height="39" rx="17" fill="white"/><g fill="#ff9cb6" stroke="none"><ellipse cx="100" cy="175" rx="8" ry="6"/><circle cx="91" cy="165" r="3"/><circle cx="100" cy="161" r="3"/><circle cx="109" cy="165" r="3"/></g></g></g>
<g id="lash"><path id="cord" stroke-width="4"/><path stroke-width="10" stroke="#865340" d="M315 211l32 29"/></g>
<path id="spark" fill="#ffe580" d="M0-24L7-8L23-12L13 1L22 15L5 10L-5 24L-9 9L-25 7L-12-5L-14-20L-2-12Z"/>
</svg>
<div id="speech" aria-live="polite">今天的烦恼，交给我吧！</div>
</section>
<footer><button id="punch">拳击</button><button id="cat">猫爪连击</button><button id="whip">甩鞭</button></footer>
<aside><span>点沙包或人形布偶也能出拳</span><span id="hits">命中 0 次</span></aside>
<script>
const $=id=>document.getElementById(id)
let angle=0,speed=0,total=0,frame=0,previous=0,queue=[],calm,quiet
const phrases=[0,0,0]
const lines=[
 ['对不起，不该临下班才加需求！','饶了我吧，今晚准点下班！','我错了，会议缩到十分钟！'],
 ['猫大人饶命！我这就改！','对不起，不再催你啦！','爪下留情！我去写周报！'],
 ['我认错，下次一定说清楚！','饶了我吧，不改第十版了！','对不起，周末不发消息了！']
]
let counter=false
function rename(){
 counter=false
 webkit.messageHandlers.shield.postMessage($('title').value.trim())
 const text=$('title').value.trim()||'工作烦恼'
 $('label').textContent=text
 $('label').setAttribute('font-size','13')
 $('label').style.fontSize=Math.min(13,69/Array.from(text).length)+'px'
}
$('title').oninput=rename;rename()
function swing(t){
 const dt=Math.min(.035,(t-previous)/1000);previous=t
 speed+=(-48*Math.sin(angle)-3.8*speed)*dt
 angle+=speed*dt
 if(Math.abs(angle)>.47){angle=Math.sign(angle)*.47;speed*=-.35}
 if(Math.abs(angle)+Math.abs(speed)<.004){angle=speed=frame=0}
 else frame=requestAnimationFrame(swing)
 $('swing').setAttribute('transform','rotate('+angle*180/Math.PI+' 185 60)')
}
function impact(i){
 const n=$('title').value.trim().normalize('NFKC').toLowerCase()
 if(counter||n==='ivan'||n==='蔡永鑫'){
   $('speech').textContent=['反击！这拳还给你～','猫爪被我接住啦！','反弹！今天不加班！'][i]
   speed=(i===2?-1:1)*2
   if(!frame){previous=performance.now();frame=requestAnimationFrame(swing)}
   $('target').animate([{transform:'scale(1)'},{transform:'scale(1.16)'},{transform:'scale(1)'}],310)
   const sign=i===2?1:-1
   $('spark').animate([{transform:'translate(185px,160px)',opacity:1},{transform:'translate('+(185+sign*145)+'px,150px) scale(1.5)',opacity:0}],420)
   $(['glove','kitten','lash'][i]).animate([{opacity:1},{transform:'translateX('+(sign*95)+'px)',opacity:0}],350)
   clearTimeout(quiet);quiet=setTimeout(()=>$('speech').textContent='还要再试试吗？',2600)
   return
 }
 speed+=(i===2?1:-1)*[2.3,1.2,3][i]
 if(!frame){previous=performance.now();frame=requestAnimationFrame(swing)}
 $('hits').textContent='命中 '+(++total)+' 次'
 if(i!==1 || !queue.some(j=>j.pending))$('speech').textContent=lines[i][phrases[i]++%3]
 document.body.classList.add('ouch')
 clearTimeout(calm);calm=setTimeout(()=>document.body.classList.remove('ouch'),800)
 clearTimeout(quiet);quiet=setTimeout(()=>$('speech').textContent='呼……歇一下吧～',3000)
 const x=185-103*Math.sin(angle)+(i===2?52:-52)
 $('spark').animate([{opacity:1,transform:'translate('+x+'px,161px) scale(.4)'},{opacity:0,transform:'translate('+x+'px,145px) scale(1.35)'}],330)
}
function hit(i){
 queue=queue.filter(job=>job.pending)
 if(queue.length)return
 const offsets=i===1?[160,340,520]:[170]
 offsets.forEach(delay=>{
   const job={pending:true}
   job.timer=setTimeout(()=>{job.pending=false;impact(i)},delay)
   queue.push(job)
 })
 const tool=$(['glove','kitten','lash'][i])
 const reach=40-100*Math.sin(angle)
 tool.animate([{opacity:0,transform:'translateX(-18px)'},{opacity:1,offset:.38,transform:'translateX('+(i===2?0:reach)+'px)'},{opacity:1,offset:.72,transform:'translateX('+(i===2?0:reach)+'px)'},{opacity:0}],i===1?670:440)
 if(i===1)$('swat').animate([{transform:'translate(-12px,15px)'},{transform:'translate(18px,-16px)'},{transform:'translate(-12px,15px)'}],{duration:180,iterations:3})
 if(i===2){
   const start=performance.now()
   function flick(t){
     const u=Math.min(1,(t-start)/390),f=Math.sin(Math.PI*u)
     $('cord').setAttribute('d','M315 211 Q'+(370-90*f)+' '+(170-210*f)+' '+(324-90*f-98*Math.sin(angle))+' '+(224-72*f))
     if(u<1)requestAnimationFrame(flick)
   }
   requestAnimationFrame(flick)
 }
}
function reset(){
 queue.forEach(j=>clearTimeout(j.timer));queue=[]
 clearTimeout(calm);clearTimeout(quiet);cancelAnimationFrame(frame)
 document.getAnimations().forEach(a=>a.cancel())
 frame=angle=speed=total=0;phrases.fill(0)
 $('swing').removeAttribute('transform')
 document.body.classList.remove('ouch')
 $('hits').textContent='命中 0 次';$('speech').textContent=document.body.classList.contains('doll')?'我要选妃，谁敢挡我':'今天的烦恼，交给我吧！'
}
function change(doll){
 document.body.classList.toggle('doll',doll)
 reset()
 $('toyBtn').classList.toggle('on',doll);$('bagBtn').classList.toggle('on',!doll)
}
$('bagBtn').onclick=()=>change(false);$('toyBtn').onclick=()=>change(true)
$('reset').onclick=reset
$('swing').onclick=()=>hit(0)
;['punch','cat','whip'].forEach((id,i)=>$(id).onclick=()=>hit(i))
</script>
"""#
let breakWindow=BreakWindow()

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
        if !window.isVisible && !window.isMiniaturized {page.loadHTMLString(gamePage(fiveHTML),baseURL:nil)}
        app.activate(ignoringOtherApps:true)
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification:Notification){room?.stop();room=nil}
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard let text=message.body as? String else{return}
        if text=="soloWin" {community.award(0);return}
        if text=="netWin" {if room?.ready==true {community.award(1)};return}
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
 if(win.length&&p===me)send(lan?'netWin':'soloWin')
 draw();return true
}
function draw(){
 cells.forEach((c,i)=>c.className=(board[i]===1?'b':board[i]===2?'w':[48,56,112,168,176].includes(i)?'star':'')+(moves.at(-1)===i?' last':'')+(win.includes(i)?' win':''))
 $('count').textContent=(me===1?'● 黑棋':'○ 白棋')+' · '+moves.length+' 手'
 $('undo').hidden=lan;$('undo').disabled=!moves.length||over()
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
 if(lan||!moves.length||over())return
 clearTimeout(ai)
 do{board[moves.pop()]=0}while(turn()!==1)
 win=[];draw()
}
reset()
</script>
"""#
final class Tickets:NSObject,NSWindowDelegate,WKScriptMessageHandler,URLSessionTaskDelegate {
    let window=NSWindow(contentRect:NSMakeRect(0,0,470,580),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
    let page=WKWebView()
    lazy var session=URLSession(configuration:.ephemeral,delegate:self,delegateQueue:.main)
    var task:URLSessionDataTask?
    let server=defaults.string(forKey:"ticketHost") ?? "https://cloudpaw-board.cloudpaw-ivan96660644.workers.dev"
    override init(){
        super.init()
        window.title="CloudPaw · 让人暴躁的工单"
        window.isReleasedWhenClosed=false
        window.contentMinSize=NSSize(width:390,height:490)
        window.contentView=page
        window.delegate=self
        window.center()
        page.configuration.userContentController.add(self,name:"tickets")
    }
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping(URLRequest?)->Void){completionHandler(nil)}
    func show(){
        if !window.isVisible && !window.isMiniaturized {
            page.loadHTMLString(gamePage(ticketHTML),baseURL:nil)
        }
        app.activate(ignoringOtherApps:true)
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification:Notification){
        task?.cancel();task=nil
        page.loadHTMLString("",baseURL:nil)
    }
    func reply(_ error:String){
        page.evaluateJavaScript("finish({error:"+encoded(error)+"})",completionHandler:nil)
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard window.isVisible,var payload=message.body as? [String:Any],let op=payload["action"] as? String else{return}
        guard task==nil else{return}
        guard ["list","add","vote"].contains(op),
              let base=URL(string:server),base.host != nil,base.user==nil,base.password==nil,
              base.query==nil,base.fragment==nil,
              base.scheme=="https" || server=="http://127.0.0.1:8765" else{reply("工单服务地址配置错误");return}
        let url=base.appendingPathComponent("board")
        payload["user"]=digest("ticket."+petID)
        var req=URLRequest(url:url,timeoutInterval:12)
        req.httpMethod="POST"
        req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        req.httpBody=try? JSONSerialization.data(withJSONObject:payload)
        let current=UUID()
        requestID=current
        task=session.dataTask(with:req){ [weak self] data,response,error in
            DispatchQueue.main.async{
                guard let self,self.requestID==current,self.task != nil else{return}
                self.task=nil
                guard error==nil,let data,let obj=try? JSONSerialization.jsonObject(with:data) as? [String:Any] else{self.reply("无法连接工单服务，请检查地址或网络");return}
                if let msg=obj["error"] as? String {self.reply(msg);return}
                guard obj["rows"] is [Any] else{self.reply("工单服务响应异常");return}
                let text=String(decoding:data,as:UTF8.self)
                self.page.evaluateJavaScript("finish(JSON.parse("+encoded(text)+"))",completionHandler:nil)
            }
        }
        task?.resume()
    }
    var requestID=UUID()
}
let ticketHTML=#"""
<meta charset="utf-8"><style>
*{box-sizing:border-box}body{background:#fff9fb;margin:0;color:#413242;font:13px system-ui}
header,nav,article,.line{display:flex;align-items:center;gap:9px}header{padding:17px 16px 6px}h2{font-size:18px;margin:0 auto 0 0}
nav{padding:6px 16px 12px;color:#87667a;font-size:12px}nav span{margin-right:auto}
input,button,textarea{font:inherit;border:1px solid #ead4df;background:white;color:inherit;padding:8px 11px;border-radius:11px}
button{cursor:pointer;flex-shrink:0}button:hover,.primary{color:#812247;background:#ffdae7}button:disabled{opacity:.6;cursor:default}
main{padding:0 16px 18px}form,article,.blank{background:white;border-radius:17px;padding:16px;border:1px solid #f0dfe6;margin-bottom:10px}
label{display:block;margin:0 0 13px;font-weight:600}input,textarea{display:block;width:100%;margin-top:6px;font-weight:400}textarea{resize:vertical;min-height:95px}
article{padding:14px}article div{flex:1;min-width:0;overflow-wrap:anywhere}
b{font-size:15px}small{display:block;color:#806e7a;margin:5px 0;line-height:1.55}
p{white-space:pre-wrap;line-height:1.6;margin:7px 0}.vote{min-width:61px;background:#fff1e7;font-size:15px}
.vote:active{transform:scale(1.18)}.link{padding:3px 0;border:none;color:#855386;display:block;overflow-wrap:anywhere;-webkit-user-select:text;cursor:text}
#status{color:#aa3157;padding:0 17px 10px;overflow-wrap:anywhere}#status:empty,[hidden]{display:none!important}
.ink body{background:white;color:black;filter:grayscale(1)}.ink button,.ink article,.ink form,.ink input,.ink textarea{border:1.5px solid black}
</style>
<header><h2>让人暴躁的工单</h2><button id="new" class="primary" hidden>＋ 添加</button></header>
<nav><span>公开试用 · 近 15 天 · 按爆炸票数排序</span><button id="refresh">刷新</button></nav>
<div id="status" role="status"></div>
<main>
<form hidden id="editor">
<small>公开试用板 · 任何人可查看，历史记录会保留。请只用虚构数据，勿填内部地址或个人信息。</small>
<label>工单号 *<input id="number" required maxlength="64" placeholder="例如 INC001234"></label>
<label>标题<input id="title" maxlength="100" placeholder="留空时显示工单号"></label>
<label>吐槽备注<textarea id="note" maxlength="1500" placeholder="这张工单哪里让你抓狂？"></textarea></label>
<label>ITSM 地址（仅展示，不访问）<input id="url" type="url" maxlength="2048" placeholder="https://…"></label>
<small>团队成员可见，15 天后下榜。完整归档仅供所有者查看。请勿填写密码或客户隐私。</small>
<div class="line"><button class="primary">发布工单</button><button type="button" id="cancel">取消</button></div></form>
<div id="list"></div>
</main><script>
const $=id=>document.getElementById(id),send=data=>webkit.messageHandlers.tickets.postMessage(data)
let online=false,busy='',rows=[],stamp=0
function request(action,data={}){
 if(busy)return
 busy=action
 $('status').textContent=!online?'连接中…':''
 document.querySelectorAll('button:not(.link)').forEach(b=>{if(!b.disabled){b.disabled=true;b.dataset.pending='1'}})
 send({action,...data})
}
function finish(data){
 const op=busy;busy=''
 document.querySelectorAll('[data-pending]').forEach(b=>{b.disabled=false;delete b.dataset.pending})
 if(data.error){$('status').textContent=data.error;return}
 if(op==='add')$('editor').reset()
 online=true;rows=data.rows;stamp=data.now
 $('editor').hidden=true;$('list').hidden=false
 $('new').hidden=$('refresh').hidden=false
 $('status').textContent=op==='add'?'工单已发布':op==='vote'?'已投一票':''
 render()
}
function render(){
 const list=$('list');list.replaceChildren()
 if(!rows.length){list.innerHTML='<div class="blank">最近 15 天还没有工单。点「添加」来吐槽吧。</div>';return}
 rows.forEach((r,i)=>{
  const article=document.createElement('article')
  article.innerHTML='<div><b></b><small></small><p></p><small class="link"></small></div><button class="vote"></button>'
  const q=t=>article.querySelector(t)
  q('b').textContent=(i+1)+'　'+(r.title.trim()||r.number)
  q('small').textContent=(r.title.trim()?r.number+' · ':'')+new Date(r.created*1000).toLocaleDateString()+' · 还剩 '+Math.ceil((r.created+1296000-stamp)/86400)+' 天'
  q('p').textContent=r.note
  q('.link').hidden=!r.url;q('.link').textContent=r.url?'ITSM · '+r.url:''
  const vote=q('.vote')
  vote.textContent='💥 '+r.votes;vote.disabled=!!r.voted
  vote.title=r.voted?'已投票':'投一票'
  vote.onclick=()=>request('vote',{ticket:r.id})
  list.appendChild(article)
 })
}
$('new').onclick=()=>{$('editor').hidden=false;$('new').hidden=$('refresh').hidden=true;$('list').hidden=true;$('number').focus()}
$('cancel').onclick=()=>{$('editor').hidden=true;$('new').hidden=$('refresh').hidden=false;$('list').hidden=false}
$('editor').onsubmit=e=>{
 e.preventDefault()
 const data={}
 for(const k of ['number','title','note','url'])data[k]=$(k).value.trim()
 if(!data.number){$('status').textContent='请填写工单号';return}
 request('add',data)
}
$('refresh').onclick=()=>request('list')
request('list')
setInterval(()=>{if(online&&!busy&&$('editor').hidden&&!document.hidden)request('list')},15000)
</script>
"""#
let tickets=Tickets()

let fiveWindow=FiveWindow()
// A separate nonactivating panel keeps the effect transparent to mouse events.
final class GlassEffect {
    let overlay=NSPanel(contentRect:NSMakeRect(0,0,840,680),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let page=WKWebView()
    var cleanup:DispatchWorkItem?
    init(){
        overlay.isOpaque=false
        overlay.backgroundColor = .clear
        overlay.hasShadow=false
        overlay.ignoresMouseEvents=true
        overlay.hidesOnDeactivate=false
        overlay.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
        overlay.level=NSWindow.Level(rawValue:NSWindow.Level.floating.rawValue+1)
        page.setValue(false,forKey:"drawsBackground")
        overlay.contentView=page
        page.loadHTMLString(glassHTML,baseURL:nil)
    }
    func dismiss(){
        cleanup?.cancel()
        overlay.orderOut(nil)
        page.evaluateJavaScript("stopGlass()",completionHandler:nil)
    }
    func play(_ smash:Bool){
        guard !napping,!dragging else{return}
        if mini {toggleMini()}
        dismiss()
        peek=false;hide=0;askingUntil=0;loafUntil=0
        target=bounded(panel.frame.origin)
        panel.setFrameOrigin(target)
        let duration=smash ? 4.6:2.6
        emoteUntil=Date.timeIntervalSinceReferenceDate+duration
        nextAction=emoteUntil
        let dir=panel.frame.midX > (panel.screen?.visibleFrame.midX ?? 0) ? -1:1
        let impact=NSPoint(x:panel.frame.midX+CGFloat(dir)*31,y:target.y+66)
        overlay.setFrameOrigin(NSPoint(x:impact.x-420,y:impact.y-340))
        overlay.orderFrontRegardless()
        page.evaluateJavaScript("playGlass(\(smash),\(dir),\(ink))",completionHandler:nil)
        js("act('idle',1);knockFace(\(smash),\(dir))")
        let work=DispatchWorkItem{[weak self] in self?.overlay.orderOut(nil)}
        cleanup=work
        DispatchQueue.main.asyncAfter(deadline:.now()+duration,execute:work)
    }
}
let glassHTML=#"""
<meta charset="utf-8"><style>body{margin:0;overflow:hidden}canvas{display:block;width:840px;height:680px}</style>
<canvas></canvas>
<script>
const canvas=document.querySelector('canvas'),ctx=canvas.getContext('2d')
const ratio=Math.min(2,window.devicePixelRatio||1)
canvas.width=840*ratio;canvas.height=680*ratio
ctx.setTransform(ratio,0,0,ratio,420*ratio,340*ratio)
const tau=Math.PI*2,rand=(a,b)=>a+Math.random()*(b-a),clamp=n=>Math.max(0,Math.min(1,n))
let raf=0
function stopGlass(){cancelAnimationFrame(raf);ctx.clearRect(-420,-340,840,680)}
function fracture(){
 const lines=[],spokes=[]
 for(let i=0;i<13;i++){
   let a=tau*(i+rand(-.32,.32))/13
   const arm=[[0,0]],length=rand(170,350)
   for(let j=1;j<=12;j++){
     const r=length*Math.pow(j/12,1.55)
     a+=rand(-.105,.105)
     const x=r*Math.cos(a),y=r*Math.sin(a)
     arm.push([x,y])
     if(j>3&&Math.random()<.42){
       const b=a+rand(.35,.87)*(Math.random()<.5?1:-1),l=rand(12,55)
       lines.push([[x,y],[x+Math.cos(b)*l*.5,y+Math.sin(b)*l*.5],[x+Math.cos(b+.18)*l,y+Math.sin(b+.18)*l]])
     }
   }
   spokes.push(arm);lines.push(arm)
 }
 spokes.forEach((a,i)=>{
   for(const j of [2,4,6,8]){
     if(j>2&&Math.random()<.36)continue
     const b=spokes[(i+1)%spokes.length][j+(i%2)]
     lines.push([a[j],[(a[j][0]+b[0])*.48,(a[j][1]+b[1])*.48],b])
   }
 })
 return lines
}
function paw(x,y,size,angle,ink){
 ctx.save();ctx.translate(x,y);ctx.rotate(angle);ctx.scale(size,size)
 ctx.lineWidth=2;ctx.strokeStyle='#28202a';ctx.fillStyle='white'
 ctx.beginPath();ctx.moveTo(-13,21);ctx.bezierCurveTo(-14,11,-24,5,-18,-5)
 ctx.quadraticCurveTo(-15,-12,-10,-9);ctx.bezierCurveTo(-12,-23,-2,-23,0,-15)
 ctx.bezierCurveTo(5,-24,14,-19,11,-10);ctx.bezierCurveTo(22,-14,23,4,15,10)
 ctx.quadraticCurveTo(14,24,8,24);ctx.quadraticCurveTo(-6,27,-13,21);ctx.fill();ctx.stroke()
 ctx.fillStyle=ink?'#333':'#ff90a9'
 for(const [x,y,r] of [[-13,-2,3],[-5,-11,3.4],[6,-11,3.4],[14,-2,3],[0,6,7]]){
   ctx.beginPath();ctx.ellipse(x,y,r,r*.94,0,0,tau);ctx.fill()
 }
 ctx.restore()
}
function playGlass(smash,dir,ink){
 stopGlass()
 const start=performance.now(),hits=smash?[850]:[500,1030,1560],lines=smash?fracture():[]
 const chips=Array.from({length:25},()=>[rand(-215,215),rand(-300,25),rand(2,8)])
 function draw(now){
   const t=now-start,age=t-hits[0]
   ctx.clearRect(-420,-340,840,680)
   ctx.save()
   if(smash&&age>=0){
     ctx.globalAlpha=clamp((3500-age)/760)
     ctx.save();ctx.beginPath();ctx.arc(0,0,Math.min(417,age*1.65),0,tau);ctx.clip()
     for(const [off,color,w] of [[1,'rgba(20,26,39,.58)',2],[0,'rgba(248,253,255,.96)',1.1]]){
       ctx.beginPath()
       for(const l of lines){
         ctx.moveTo(l[0][0]+off,l[0][1]+off)
         for(const [x,y] of l.slice(1))ctx.lineTo(x+off,y+off)
       }
       ctx.lineWidth=w;ctx.strokeStyle=color;ctx.stroke()
     }
     ctx.restore()
     if(age<950)for(const [vx,vy,r] of chips){
       const u=age/1000
       ctx.save();ctx.translate(vx*u,vy*u+580*u*u);ctx.rotate(vx*u*.065)
       ctx.globalAlpha=1-u;ctx.fillStyle=ink?'white':'#dff8ff';ctx.strokeStyle='#65727e'
       ctx.beginPath();ctx.moveTo(0,-r);ctx.lineTo(r,0);ctx.lineTo(-r,r*1.7);ctx.closePath();ctx.fill();ctx.stroke();ctx.restore()
     }
   }
   for(const hit of hits){
     const u=(t-hit)/570
     if(u<0||u>1)continue
     ctx.globalAlpha=1-u
     ctx.strokeStyle=ink?'white':'#ffadc8';ctx.lineWidth=2.4
     ctx.shadowColor='#49394e';ctx.shadowBlur=3
     ctx.beginPath();ctx.arc(0,0,13+u*53,0,tau);ctx.stroke()
   }
   ctx.restore()
   const phase=smash?clamp(1-Math.abs(t-850)/260):Math.max(0,...hits.map(h=>1-Math.abs(t-h)/230))
   const f=clamp(t/300)*clamp((hits[hits.length-1]+500-t)/330)
   if(f>0)paw(-dir*10*(1-phase),12+22*(1-f)-phase*12,f*(.65+phase*(smash?.79:.38)),dir*(.35-.24*phase),ink)
   if(t<(smash?4400:2350))raf=requestAnimationFrame(draw)
   else stopGlass()
 }
 raf=requestAnimationFrame(draw)
}
</script>
"""#
let glass=GlassEffect()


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
        group("表情与动作",[("轻敲屏幕",22),("敲碎屏幕",23),("摊成一团",5)]+emotes.indices.map{(emotes[$0],100+$0)})
        group("形象",[(ink || salary ? "果冻猫":"✓ 果冻猫",70),(ink ? "✓ 线条小猫":"线条小猫",71),(salary ? "✓ 薪资猫":"薪资猫",72)])
        group("小游戏",[("五子棋",20),("工作受气包",21),("让人暴躁的工单",24)])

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
        add("检查更新…",208)
        add("下班并退出",6)
    }
    @objc func choose(_ item:NSMenuItem){
        interacted()
        let id=item.tag
        if glass.overlay.isVisible {glass.dismiss()}
        switch id {
        case 208: checkRelease(manual:true)
        case 1:
            tick();running.toggle();streak=0;defaults.set(!running,forKey:"paused");save();display()
            if salary && !napping && !mini {performEmote(running ? 41:45)}
        case 2: follow.toggle();defaults.set(follow,forKey:"follow");target=home
        case 5:
            guard !napping else{return}
            if mini {toggleMini()}
            peek=false;hide=0;target=bounded(cloudPawWindow.frame.origin)
            loafUntil=Date.timeIntervalSinceReferenceDate+8
            nextAction=loafUntil
            js("act('flat',8000)")
        case 4: beginNap()
        case 100...152: performEmote(id-100)
        case 70,71,72:
            salary=id==72
            defaults.set(salary,forKey:"salaryCat")
            ink=id==71
            defaults.set(ink,forKey:"inkCat")
            let apply="document.documentElement.classList.toggle('ink',\(ink));document.documentElement.classList.toggle('salary',\(salary))"
            js(apply+";if(mode==='mood')act('idle',1)")
            if salary && !napping && !mini {performEmote(43)}
            profile.view.evaluateJavaScript(apply,completionHandler:nil)
            fiveWindow.page.evaluateJavaScript(apply,completionHandler:nil)
            breakWindow.page.evaluateJavaScript(apply,completionHandler:nil)
            tickets.page.evaluateJavaScript(apply,completionHandler:nil)
        case 22,23: glass.play(id==23)
        case 24: tickets.show()
        case 21: breakWindow.show()
        case 20: fiveWindow.show()
        case 9: recallCat()
        case 7: toggleMini()
        case 8: if mini {toggleMini()};profile.show()
        case 6: save();app.terminate(nil)
        case 10...15:
            if id != 15 {defaults.set(id-10,forKey:"personality")}
            defaults.set(id != 15,forKey:"fixedMood")
            target=home;nextAction=0;nextGesture=0;touched=Date.timeIntervalSinceReferenceDate;js("act('idle',1)")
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
        count=time-last<=1.5 ? min(7,count+1):1
        last=time
        return count
    }
}
struct SecretClicks {
    var first = -Double.infinity
    var count=0
    mutating func hit(_ now:Double)->Bool {
        if count==0 || now-first>1.5 {first=now;count=0}
        count+=1
        if count==3 {count=0;return true}
        return false
    }
}
final class Touch:NSView {
    var secretClicks=SecretClicks()
    var series=TapSeries()
    var pending:Timer?
    var answered=false
    var gripStart=0.0
    var start = NSPoint.zero
    var base = NSPoint.zero
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func mouseDown(with event:NSEvent){
        secretClicks=SecretClicks()
        if glass.overlay.isVisible {glass.dismiss()}
        start = NSEvent.mouseLocation
        base = cloudPawWindow.frame.origin
        pending?.invalidate()
        answered=Date.timeIntervalSinceReferenceDate<askingUntil && !napping && !mini
        askingUntil=0
        interacted()
        if answered {
            series=TapSeries()
            gripStart=event.timestamp
            dragging=true
            js("holdPaw(\(personality))")
            return
        }
        if emoteUntil>Date.timeIntervalSinceReferenceDate {emoteUntil=0;js("act('idle',1)")}
        dragging = true
    }
    override func mouseDragged(with event:NSEvent){
        let p = NSEvent.mouseLocation
        if answered {
            js("movePaw(\(p.x-start.x),\(p.y-start.y))")
            return
        }
        if pulling || hypot(p.x-start.x,p.y-start.y)>4 {
            if mini {target=bounded(NSPoint(x:base.x+p.x-start.x,y:base.y+p.y-start.y));cloudPawWindow.setFrameOrigin(target);return}
            follow = false
            defaults.set(false,forKey:"follow")
            // The tuft at SVG (112, 52) maps to (112, 107) in the flipped panel.
            let origin=salary ? NSPoint(x:p.x-112,y:p.y-107) : NSPoint(x:base.x+p.x-start.x,y:base.y+p.y-start.y)
            home=bounded(origin);target=home
            cloudPawWindow.setFrameOrigin(home);peek=false;hide=0;pulling=true
        }
    }
    override func mouseUp(with event:NSEvent){
        interacted()
        dragging = false
        let p = NSEvent.mouseLocation
        let wasPulled=pulling
        pulling=false
        touched=Date.timeIntervalSinceReferenceDate;nextAction=touched+4
        if answered {
            answered=false
            emoteUntil=touched+3.5
            named("releasePaw(\(personality),\(event.timestamp-gripStart))")
            return
        }
        if wasPulled || hypot(p.x-start.x,p.y-start.y)>4 {
            series=TapSeries()
            if !mini {js("classes.remove('pull');jig()")}
            return
        }
        if mini {toggleMini();return}
        target=cloudPawWindow.frame.origin
        if personality==1 {nextGesture=touched+4}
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
        let secret=secretClicks.hit(event.timestamp)
        if secret || !profile.menuMode || !profile.card.isVisible || profile.moodMode {
            profile.show(menu:true,secret:secret)
        }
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
community.start()
if Bundle.main.bundleIdentifier=="local.cloudpaw.pet" {
    DispatchQueue.main.asyncAfter(deadline:.now()+10){checkRelease(manual:false)}
    Timer.scheduledTimer(withTimeInterval:86400,repeats:true){_ in checkRelease(manual:false)}
}
app.run()

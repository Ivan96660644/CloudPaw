import Cocoa
import Carbon.HIToolbox
import WebKit
import JavaScriptCore

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let defaults = UserDefaults.standard
let releaseVersion = "1.6.0"
var checkingRelease=false, installingRelease=false, manualReleaseRequested=false
struct PublishedRelease {
    let tag:String
    let zip=URL(string:"https://github.com/Ivan96660644/CloudPaw/releases/latest/download/CloudPaw-macOS.zip")!
    let digest:String?
    var version:String {String(tag.dropFirst())}
    func newer(than local:String)->Bool {version.compare(local,options:.numeric) == .orderedDescending}
    init?(_ data:Data) {
        guard let obj=try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let tag=obj["tag_name"] as? String,
              tag.range(of:#"^v[0-9]+\.[0-9]+\.[0-9]+$"#,options:.regularExpression) != nil,
              let taggedZip=URL(string:"https://github.com/Ivan96660644/CloudPaw/releases/download/"+tag+"/CloudPaw-macOS.zip"),
              let assets=obj["assets"] as? [[String:Any]],
              let asset=assets.first(where:{$0["browser_download_url"] as? String == taggedZip.absoluteString && $0["state"] as? String == "uploaded"}) else{return nil}
        self.digest=asset["digest"] as? String
        self.tag=tag
    }
}
var canInstallRelease:Bool {
    let bundle=Bundle.main.bundleURL
    return Bundle.main.bundleIdentifier=="local.cloudpaw.pet" && bundle.pathExtension=="app" &&
        !bundle.path.contains("/AppTranslocation/") && FileManager.default.isWritableFile(atPath:bundle.deletingLastPathComponent().path)
}
func runTool(_ path:String,_ args:[String]) throws {
    let p=Process()
    p.executableURL=URL(fileURLWithPath:path)
    p.arguments=args
    p.standardInput=FileHandle.nullDevice
    p.standardOutput=FileHandle.nullDevice
    p.standardError=FileHandle.nullDevice
    try p.run()
    p.waitUntilExit()
    guard p.terminationStatus==0 else{throw NSError(domain:"CloudPawUpdate",code:Int(p.terminationStatus))}
}
func updateMenuTitle(_ title:String) {
    if let mi=petMenu.items.first(where:{$0.tag==208}){mi.title=title}
}
func installRelease(_ release:PublishedRelease) {
    guard !installingRelease else{return}
    let bundleURL=Bundle.main.bundleURL
    let bundlePath=bundleURL.path
    let replace=canInstallRelease && release.newer(than:releaseVersion)
    var saveTo:URL?
    if !replace {
        let panel=NSSavePanel()
        panel.title="保存 CloudPaw 安装包"
        panel.nameFieldStringValue="CloudPaw-"+release.tag+"-macOS.zip"
        panel.directoryURL=FileManager.default.urls(for:.downloadsDirectory,in:.userDomainMask).first
        guard panel.runModal() == .OK,let url=panel.url else{return}
        saveTo=url
    }
    let destination=saveTo
    installingRelease=true
    named("say('正在下载新版本…')")
    updateMenuTitle("正在更新…")
    var request=URLRequest(url:release.zip,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:180)
    request.setValue("CloudPaw/"+releaseVersion,forHTTPHeaderField:"User-Agent")
    URLSession.shared.downloadTask(with:request){ tmp,response,error in
        var result:Result<URL,Error> = .failure(NSError(domain:"CloudPawUpdate",code:1,userInfo:[NSLocalizedDescriptionKey:"无法下载新版本"]))
        if error==nil,let tmp,(response as? HTTPURLResponse)?.statusCode==200 {
            let fm=FileManager.default
            let dir=fm.temporaryDirectory.appendingPathComponent("cloudpaw-update-"+UUID().uuidString)
            do {
                if let expected=release.digest {
                    let bytes=try Data(contentsOf:tmp,options:.mappedIfSafe)
                    let actual=SHA256.hash(data:bytes).map{String(format:"%02x",$0)}.joined()
                    guard expected=="sha256:"+actual else {throw NSError(domain:"CloudPawUpdate",code:3)}
                }
                try fm.createDirectory(at:dir,withIntermediateDirectories:true)
                let zip=dir.appendingPathComponent("CloudPaw-macOS.zip")
                let unpacked=dir.appendingPathComponent("unpacked")
                try fm.copyItem(at:tmp,to:zip)
                try fm.createDirectory(at:unpacked,withIntermediateDirectories:true)
                try runTool("/usr/bin/ditto",["-x","-k",zip.path,unpacked.path])
                let newApp=unpacked.appendingPathComponent("CloudPaw.app")
                guard let info=NSDictionary(contentsOf:newApp.appendingPathComponent("Contents/Info.plist")) as? [String:Any],
                      info["CFBundleIdentifier"] as? String=="local.cloudpaw.pet",
                      let version=info["CFBundleShortVersionString"] as? String,
                      version==release.version,(!replace || release.newer(than:releaseVersion)) else {
                    throw NSError(domain:"CloudPawUpdate",code:2,userInfo:[NSLocalizedDescriptionKey:"更新包版本校验未通过"])
                }
                try runTool("/usr/bin/codesign",["--verify","--strict",newApp.path])
                if let destination {
                    try Data(contentsOf:zip,options:.mappedIfSafe).write(to:destination,options:.atomic)
                    try? fm.removeItem(at:dir)
                }
                result = .success(newApp)
            } catch {
                try? fm.removeItem(at:dir)
                result = .failure(error)
            }
        }
        DispatchQueue.main.async {
            func fail(_ text:String){
                installingRelease=false
                updateMenuTitle("检查更新…")
                let alert=NSAlert()
                alert.messageText="更新失败"
                alert.informativeText=text
                alert.addButton(withTitle:"重试")
                alert.addButton(withTitle:"取消")
                if alert.runModal() == .alertFirstButtonReturn {checkRelease(manual:true)}
            }
            guard case .success(let newApp)=result else {fail("下载、校验或保存失败，请检查网络和可用空间。原版本已保留。");return}
            if let destination {
                installingRelease=false
                updateMenuTitle("检查更新…")
                NSWorkspace.shared.activateFileViewerSelecting([destination])
                named("say('下载好了，解压后放进应用程序吧～')")
                return
            }
            let dir=newApp.deletingLastPathComponent().deletingLastPathComponent()
            let script=dir.appendingPathComponent("update.sh")
            let sh="""
            #!/bin/sh
            old="$1"; new="$2"; pid="$3"
            while kill -0 "$pid" 2>/dev/null; do sleep 0.2; done
            stage=$(mktemp -d "$(dirname "$old")/.CloudPaw-update.XXXXXXXX") || { open "$old"; exit 1; }
            if ditto "$new" "$stage/new.app" && codesign --verify --strict "$stage/new.app" && mv "$old" "$stage/previous.app"; then
              if mv "$stage/new.app" "$old" && open "$old"; then
                rm -rf "$stage/previous.app"
                rmdir "$stage"
                exit 0
              fi
              if [ -d "$old" ]; then mv "$old" "$stage/failed.app"; fi
              mv "$stage/previous.app" "$old"
            fi
            open "$old"
            open -R "$new"
            """
            do {
                try sh.write(to:script,atomically:true,encoding:.utf8)
                let p=Process()
                p.executableURL=URL(fileURLWithPath:"/bin/sh")
                p.arguments=[script.path,bundlePath,newApp.path,String(ProcessInfo.processInfo.processIdentifier)]
                p.standardInput=FileHandle.nullDevice
                p.standardOutput=FileHandle.nullDevice
                p.standardError=FileHandle.nullDevice
                try p.run()
            } catch {fail("无法启动更新程序。");return}
            named("say('新版本好了，马上重启～')")
            save(); defaults.synchronize()
            DispatchQueue.main.asyncAfter(deadline:.now()+0.8){app.terminate(nil)}
        }
    }.resume()
}
func checkRelease(manual:Bool) {
    let now=Date().timeIntervalSince1970
    if installingRelease {if manual {named("say('正在下载并校验，请稍候～')")};return}
    guard manual || now-defaults.double(forKey:"lastReleaseCheck")>=86400 else{return}
    if manual {manualReleaseRequested=true}
    guard !checkingRelease else{return}
    checkingRelease=true
    let url=URL(string:"https://api.github.com/repos/Ivan96660644/CloudPaw/releases/latest")!
    var request=URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:15)
    request.setValue("no-cache",forHTTPHeaderField:"Cache-Control")
    request.setValue("CloudPaw/"+releaseVersion,forHTTPHeaderField:"User-Agent")
    URLSession.shared.dataTask(with:request){ data,response,_ in
        DispatchQueue.main.async {
            checkingRelease=false
            let requested=manualReleaseRequested
            manualReleaseRequested=false
            let alert=NSAlert()
            let local="正在运行 v"+releaseVersion
            guard (response as? HTTPURLResponse)?.statusCode==200,let data,let release=PublishedRelease(data) else {
                guard requested else{return}
                alert.messageText="暂时无法确认最新版本"
                alert.informativeText=local+"。请检查网络后重试。"
                alert.addButton(withTitle:"重新检查")
                alert.addButton(withTitle:"取消")
                let choice=alert.runModal()
                if choice == .alertFirstButtonReturn {checkRelease(manual:true)}
                return
            }
            defaults.set(now,forKey:"lastReleaseCheck")
            let newer=release.newer(than:releaseVersion)
            guard requested || newer else{return}
            alert.messageText=newer ? "发现新版本 "+release.tag : (release.version==releaseVersion ? "已是最新版本":"本机版本高于公开版本")
            alert.informativeText=local+"\nGitHub 最新版 "+release.tag
            if !canInstallRelease && (newer || release.version==releaseVersion) {
                alert.informativeText+="\n当前运行位置无法直接替换。可在这里下载安装包，解压后将 CloudPaw.app 放入「应用程序」。"
            }
            if newer || (!canInstallRelease && release.version==releaseVersion) {
                alert.addButton(withTitle:canInstallRelease ? "立即更新":"下载 "+release.tag)
                alert.addButton(withTitle:"取消")
                let choice=alert.runModal()
                if choice == .alertFirstButtonReturn {installRelease(release)}
            } else {
                alert.addButton(withTitle:"好")
                alert.runModal()
            }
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
let accessories=["不佩戴","蝴蝶结","小皇冠","小雏菊","小鱼发夹","小绿芽","小橘子","双樱桃","星星夹","夏日草帽","软兔耳","棒球帽","贝雷帽","青蛙帽","小黄鸭","小蜜蜂","下雨云","魔法帽","圣诞帽","星月夹","珍珠奶茶"]
let wearRules=accessories.indices.dropFirst().map { "[data-wear='\($0)'] #gear>:nth-child(\($0))" }.joined(separator:",")+"{display:inline}"
var outfit=defaults.integer(forKey:"accessory")
if !accessories.indices.contains(outfit){outfit=0}
var ink=defaults.bool(forKey:"inkCat")
var salary=defaults.bool(forKey:"salaryCat")
var milk=defaults.bool(forKey:"milkMouse") && !salary && !ink
var pup=defaults.bool(forKey:"cloudPup") && !milk && !salary && !ink
var frog=defaults.bool(forKey:"milkFrog") && !pup && !milk && !salary && !ink
var sheep=defaults.bool(forKey:"springSheep") && !frog && !pup && !milk && !salary && !ink
let inkCSS=#"""
.wool,.sheep .jelly,.styles button:not(.sheepPick) .wool,.styles button.sheepPick :is(.jelly,.pen,.milkArt,.payArt,.pupArt,.frogArt),.sheep :is(.nap,.pull) #puff{display:none}
.sheep .wool,.styles button.sheepPick .wool,.sheep :is(.nap,.flat,.pull) #pose{display:inline}
.sheep #gaze path,.sheep #features,.sheep #paw rect,.sheep #beans>.skin,.sheep #reach>.skin{stroke:#793b27}
.sheep #paws,.sheep .ask #asking{display:none}
.sheep .ask #pose{display:inline;animation:ramNuzzle 1.6s ease-in-out infinite}
@keyframes ramNuzzle{50%{transform:translate(-5px,-4px) rotate(-6deg)}}
.sheep #badge,.sheep #note span{background:#fff9ea;color:#92251c;border-color:#df9a48;stroke:#bf4222;fill:#fff5da}
.sheep :is(.nap,.flat) #face{translate:0 16px;scale:.97 .85;rotate:-7deg;transform-origin:112px 173px}
.sheep .pull .tuft{animation:woolSwing .45s ease-in-out infinite alternate;transform-origin:101px 78px}
.ramLid,.sheep #gaze,.sheep .shut .ramEye,.sheep .mood .ramEye,.styles button.sheepPick #gaze{display:none}
.sheep .shut .ramLid,.sheep .mood .ramLid{display:inline}

.sheep .peek #face{translate:0 42px}
.sheep #gear{translate:-25px -25px;scale:.52;transform-origin:112px 98px}
.sheep .tuft{transform-origin:101px 78px;animation:ramEar 5s infinite}
@keyframes ramEar{0%,68%,78%,100%{rotate:0deg}72%{rotate:-19deg}75%{rotate:7deg}}
.sheep .pull .tuft{transform-origin:101px 78px}
 .sheep .mood :is(.ramLid,.ramSmile){display:none}
.sheep .mood #features{display:inline;animation:none}
.sheep #features>*{transform-origin:0 0;transition:none}
.sheep #look,.sheep #extra{transform:translate(53px,16px) scale(.41);clip-path:url(#ramCrop)}
.sheep #lip{transform:translate(33px,31px) scale(.28)}
.sheep .ramProp #extra{transform:translate(25px,14px) scale(.78);clip-path:none}
.sheep .peek #features{translate:0 42px}
.sheep .peek #gear{display:none}
.sheep .peek #springProps,.sheep .mini #springProps{display:none}
@keyframes woolSwing{to{rotate:8deg}}
.sheep .mood #pose,.sheep .mood #breath{animation:none}.sheep body.mood:not(.peek):not(.mini) #face{transform:none;transition:none}
.frogArt,#frogProps,.frogSquat,.frogSit,.frogLids,.frog .jelly,.frog #gaze :is(#mouth,#closed),.styles button.frogPick :is(.jelly,.pen,.milkArt,.payArt,.pupArt,#mouth),.styles button:not(.frogPick) .frogArt{display:none}
.frog .frogArt,.styles button.frogPick .frogArt,.frog .mood #frogProps,.frog :is(.nap,.pull,.flat) #pose,.frog .shut .frogLids,.frog .wide .frogSquat,.frog .seated .frogSit{display:inline}
.frog :is(.nap,.pull) #puff,.frog .shut .frogIris,.frog .mood .frogLip,.frog .mood:not(.frogAct) .frogIris,.frog .frogAct :is(#features,.frogRest),.frog :is(.wide,.seated) .frogStand,.frog :is(.flat,.nap) #frogLegs{display:none}
.frog .mood.frogAct #gaze{display:inline}
.frog #features{translate:-2px -52px;scale:.75;transform-origin:112px 134px;stroke:#604318}
.frog #eyes{transform-origin:110px 82px}
.frog #gear{translate:0 -22px;scale:.7;transform-origin:112px 84px}
.frog :is(.nap,.flat) #face{transform-origin:112px 190px;translate:0 12px}
.frog .flat #face{transform-origin:112px 127px;rotate:-82deg;translate:0 27px}
.frog .nap #face{rotate:-10deg}
/* Raise the torso, lengthening only the standing legs. */
.frog body:not(.peek,.flat,.nap,.pull,.mini,.seated,.wide) #face{translate:0 -14px}
.frog body:not(.peek,.flat,.nap,.pull,.mini,.seated,.wide) .frogStand path:first-child{transform-origin:112px 170px;transform:scaleY(1.42)}
.frog body:not(.peek,.flat,.nap,.pull,.mini,.seated,.wide) .frogStand path:last-child{translate:0 14px}
.frog .pull #frogLegs{transform-origin:112px 172px;translate:0 4px}
.frog .pull #bounce{transform-origin:112px 53px}
.frog .pull .frogRest{display:none}
.frogHang{display:none}
.frog .pull .frogHang{display:inline;transform-origin:112px 114px;animation:dangle .53s ease-in-out infinite alternate}
@keyframes dangle{from{transform:rotate(-5deg)}to{transform:rotate(5deg)}}
.frog .peek #face{translate:0 35px}
.frog .peek #face .frogRest{display:none}
.frog .mood #pose,.frog .mood #features{animation:none}
.frog .frogRest{animation:belly 3s ease-in-out infinite}
@keyframes belly{50%{transform:translateY(-3px)}}
.frog #asking,.frog #paw rect,.frog #gear *{stroke:#826128}
.frog #paw rect,.frog #reach>.skin,.frog #beans>.skin,.frog #badge{fill:#ffda67;stroke:#906627}
.frog #beans g,.frog #paw g{fill:#88652c;stroke:none}
.frog #note span{background:#fffae1;border-color:#b59854;color:#66501d}
.frogArt *:not(.skin),#frogProps *{pointer-events:none}
#frogProps *{transition:none}
.pupArt,#pupProps,.pupHang,.pup .jelly,.styles button.pupPick :is(.jelly,.milkArt,.payArt,.pen),.styles button:not(.pupPick) .pupArt{display:none}
.pup .pupArt,.styles button.pupPick .pupArt,.pup .mood #pupProps,.pup :is(.nap,.pull,.flat) #pose,.pup .pull .pupHang{display:inline}
.pup :is(.pull,.flat,.nap) #puff,.pup :is(.pull,.flat,.pupScene) .pupHug,.pup :is(.pull,.flat,.pupScene) .pupCloud,.pup .pupHat #gear{display:none}
.pup #gaze,.pup #features,.styles button.pupPick #gaze{translate:0 -12px}
.pup :is(#look,#closed,#mouth,#lip,#asking,#paw rect,#gear *),.styles button.pupPick #mouth{stroke:#6795c6}
.pup .lookOn #eyes{opacity:0}
.pup #beans g,.pup #paw g,.pup #badge{fill:#cbe9ff;stroke:#789fcd}
.pup #note span{background:#f3faff;border-color:#bcd7ef;color:#456b97}
.pupArt *{pointer-events:none}
.pupArt .skin{pointer-events:visiblePainted}
.pupArt .flop{transform-origin:68px 94px;animation:flop 3s ease-in-out infinite alternate}
.pupArt .rightEar{transform-origin:156px 94px;animation-direction:alternate-reverse}
@keyframes flop{from{transform:rotate(-5deg)}to{transform:rotate(6deg)}}
.pup .pull .flop{animation:none;transform:rotate(-24deg)}
.pup .pull .rightEar{transform:rotate(24deg)}
#pupBody{transform-origin:112px 141px}
.pup .pull #pupBody{translate:0 10px}
.pup #face{transition:scale .52s ease,rotate .45s ease,transform .36s}
.pup .mood #pose,.pup .mood #features{animation:none}
.pup #breath{animation:pupBreathe 3.7s ease-in-out infinite}
@keyframes pupBreathe{50%{transform:translateY(-2px)}}
#pupCurl,.pup .flat:not(.pull) #face{display:none}
.pup .flat:not(.pull) #pupCurl{display:inline;transform-origin:112px 194px;animation:tuckIn .55s ease-out}
@keyframes tuckIn{0%{transform:translateY(-13px) rotate(-12deg)}65%{transform:rotate(4deg)}}
#pupCurl .wrap{transform-origin:72px 117px;animation:wrapEar .55s ease-out}
#pupCurl .far{transform-origin:152px 117px;animation-direction:normal;--spread:-32deg}
@keyframes wrapEar{from{transform:rotate(var(--spread,32deg))}}
#pupCurl .curlTail{transform-origin:143px 189px;animation:curlTail 4s ease-in-out infinite}
@keyframes curlTail{12%,23%{transform:rotate(9deg)}18%,30%{transform:none}}
.pup .patting .pupHug,.pup .patting .flop{animation:none}
.pup .patting .pupHug{translate:0 8px}
#pupWag,.pup .wagging #pupTail{display:none}
.pup .wagging #pupWag{display:inline}
.pup .patting #extra{stroke:#739bc7}
.pup .nap #face{rotate:-8deg}
.pup .pupHug{animation:flop 2.6s ease-in-out infinite alternate;transform-origin:112px 170px}
#pupProps *{transition:none;pointer-events:none}
.payArt,#payProps,#milkProps,.milkArt{display:none}
.salary .payArt,.styles button.payPick .payArt{display:inline}
.milk .milkArt,.styles button.milkPick .milkArt{display:inline}
.salary .jelly,.styles .payPick .jelly,.styles .payPick .pen,.styles button:not(.payPick) .payArt{display:none}
.milk .jelly,.milk .pen,.milk .payArt,.styles .milkPick .jelly,.styles .milkPick .pen,.styles .milkPick .payArt,.styles button:not(.milkPick) .milkArt{display:none}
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
.ink #gear [fill="none"]{fill:none}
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
.milk .mood #milkProps{display:inline}
.milk #gaze,.milk #features,.styles .milkPick #gaze{translate:0 -13px}
.milk .peek #gaze{translate:0 -8px}
.milk .peek #ears{transform:none}
.milk .milkPose .milkHands,.milk .milkHat #gear{display:none}
.milk .milkPose #milkProps{stroke-width:3.7}
.milk .milkPose #look{transition:none}
.milk #milkProps text{font-family:system-ui}
#milkLift,.milk .pull #puff,.milk .pull.nap .liftEyes{display:none}
.milk .pull #milkLift,.milk .pull.nap .liftSleep{display:inline}
.milk .pull #bounce{transform-origin:112px 52px}
#milkBody{transform-origin:112px 125px;transition:transform .19s ease-out}
.milk .pull .milkArm{transform-origin:112px 146px;animation:dangle .64s ease-in-out infinite alternate}
.milk .pull .milkArm:last-child{animation-delay:-.64s}
.milk .pull:not(.nap) .milkFeet{transform-origin:112px 179px;animation:milkKick .38s ease-in-out infinite alternate}
@keyframes milkKick{from{transform:rotate(-7deg)}to{transform:rotate(7deg)}}
#milkProps *{transition:none}
#milkProps [transform]{transform-origin:0 0}
.milk #mouth,.milk #lip{stroke-width:4.8}
.milk #gear{translate:0 6px}
.milk #paw rect{fill:#fffaf1}
.milk #badge{fill:#ffe6cd;stroke:#915c57}
.milk #note span{background:#fff7ea;border-color:#915c57;color:#6b4534}
.milk #asking,.milk #paw rect{stroke:#915c57}
.milk #reach>.skin,.milk #beans>.skin{fill:#fff7ec}
.milk #beans g,.milk #paw g{fill:#ffb7c5;stroke:#c47b8c;stroke-width:1.4}
.milk #tinyHeart path:first-child{fill:#ff9db2}
.milk #tinyHeart path:last-child{stroke:#915c57}
.milk #closed,.milk #mouth,.milk #lip{stroke:#915c57}
.milk #look{stroke:#915c57;transform:scale(.62,1);transform-origin:112px 136px}
.milk #mouth{transform:scaleX(1.25);transform-origin:112px 148px}
.milk #closed{transform:scale(.62,1);transform-origin:112px 136px}
.milk .mood.lookOn #eyes{opacity:0}
.salary #puddle{stroke:#523629;fill:#fffefa}
.milk #puddle{stroke:#915c57;fill:#fffdf8}
.salary #softFace>path{stroke:#294e91;stroke-width:6}
.salary #softFace g{fill:#ff8589}
.milk #softFace>path{stroke:#915c57;transform-origin:112px 144px;transform:scaleX(.62)}
.milk #softFace g{fill:#ffbdc3}
.ink #softFace>path{stroke:#111;stroke-width:5}
.ink #puddle{stroke:#111;stroke-width:4.8}
#softFace{transition:none}
#loaf #meltFur,#loaf #meltEars,#loaf #meltWhiskers{transition:none;transform-origin:0 0}
.milk #puff>.skin{stroke:#915c57}
.milk #puff .closedPay{stroke:#915c57}
.milk #features{stroke:#915c57}
.milk #open{fill:#ff96a8}
.milk #heart{fill:#ff9db4}
.milk #gear *{stroke:#915c57}
"""#
func themed(_ html:String,style:Bool=ink,pay:Bool=salary,milkMouse:Bool=milk,puppy:Bool=pup,amphibian:Bool=frog,lamb:Bool=sheep,wear:Int=outfit)->String{
    "<!doctype html><html data-wear=\"\(wear)\" class=\"\(pay ? "salary":style ? "ink":milkMouse ? "milk":puppy ? "pup":amphibian ? "frog":lamb ? "sheep":"")\"><head><style>"+inkCSS+wearRules+"</style>"+html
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
.skywatch #pose{rotate:var(--sky-tilt,0deg);translate:0 -2px;transition:rotate .65s ease-out,translate .65s ease-out}
@media(prefers-reduced-motion:reduce){.skywatch #pose{rotate:0deg;translate:none}}
@keyframes flick{72%,78%{transform:none}75%{transform:scale(1.016,.98)}}
#eyes,#closed{transform-origin:112px 139px;transition:transform .11s}
#closed,#heart,#open{opacity:0}
.shut #closed,.love #heart,.yawn #open{opacity:1}
.shut #eyes,.yawn #mouth{opacity:0}
.shut #eyes{transform:scaleY(.05)}
.sleep #pose{transform:scale(1.035,.88)}
#loaf,.flat #pose{display:none}
html:not(.pup):not(.frog):not(.sheep) .flat:not(.pull):not(.nap):not(.mini) #loaf{display:inline}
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
<g id="milkLift" fill="#fffdf9" stroke="#915c57" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
 <g id="milkBody">
  <path class="milkFeet skin" d="M84 174Q79 210 94 209Q104 209 105 189H119Q120 209 130 209Q145 210 140 174Z"/>
  <path class="skin" d="M84 128Q76 156 83 178Q91 193 112 193T141 178Q148 156 140 128"/>
  <path class="milkArm" d="M79 137Q65 175 81 177Q94 178 95 151"/>
  <path class="milkArm" d="M145 137Q159 175 143 177Q130 178 129 151"/>
 </g>
 <g fill="#f8cfa4"><circle cx="79" cy="72" r="13"/><circle cx="145" cy="72" r="13"/></g>
 <path class="skin" stroke="none" d="M69 88Q112 53 155 88C204 76 208 153 155 150L112 145L69 150C16 153 20 76 69 88Z"/>
 <path fill="#f8cfa4" stroke="none" d="M69 88Q80 72 99 66C106 63 105 51 112 51S118 63 125 66Q144 72 155 88C135 96 135 111 112 111S89 96 69 88Z"/>
 <path fill="none" d="M69 88Q80 72 99 66C106 63 105 51 112 51S118 63 125 66Q144 72 155 88M72 88C17 74 23 172 93 144M152 88C207 74 201 172 131 144"/>
 <path fill="none" stroke-width="3" d="M106 68l-5 6M118 68l5 6"/>
 <g stroke="none"><ellipse cx="60" cy="116" rx="12" ry="7" fill="#ffe0df"/><ellipse cx="164" cy="116" rx="12" ry="7" fill="#ffe0df"/><ellipse cx="112" cy="111" rx="5" ry="3.6" fill="#915c57"/></g>
 <path class="liftEyes" stroke-width="8" d="M96 95v11M128 95v11"/>
 <path class="liftEyes" fill="#ffb4b6" stroke-width="4" d="M106 124a6 7 0 1 0 12 0a6 7 0 1 0-12 0Z"/>
 <path class="liftSleep" fill="none" d="M88 102q8 8 16 0M120 102q8 8 16 0M100 119q6 6 12 0q6 6 12 0"/>
</g>
<g id="puff">
<path class="skin" fill="white" stroke="#171518" stroke-width="4" d="M112 195 C61 195 42 183 45 154 Q41 134 54 121 Q58 101 78 96 Q92 84 112 88 Q133 84 146 96 Q166 101 170 121 Q183 134 179 154 C182 183 163 195 112 195Z"/>
<g class="payArt">
<path fill="#caab90" stroke="none" d="M47 153Q47 131 56 123Q63 103 79 98Q112 80 145 98Q166 105 168 123Q178 134 177 153C141 160 134 111 112 111S83 160 47 153Z"/>
<path fill="#ffc4d1" d="M46 174Q112 150 178 174Q190 198 164 198H60Q35 198 46 174Z" stroke-width="4"/>
</g>
<g class="milkArt">
 <circle class="skin" cx="84" cy="100" r="11" fill="#f8cfa4" stroke="#915c57" stroke-width="4.2"/>
 <circle class="skin" cx="140" cy="100" r="11" fill="#f8cfa4" stroke="#915c57" stroke-width="4.2"/>
 <path class="skin" fill="#f8cfa4" stroke="#915c57" stroke-width="4.2" stroke-linejoin="round" d="M112 90 C132 90 150 96 162 110 C170 120 172 134 168 146 C150 152 132 146 112 132 C92 146 74 152 56 146 C52 134 54 120 62 110 C74 96 92 90 112 90Z"/>
 <g fill="#ffe0e1"><ellipse cx="68" cy="160" rx="11" ry="6"/><ellipse cx="156" cy="160" rx="11" ry="6"/></g>
</g>
<path class="closedPay" fill="none" stroke="#171518" stroke-width="4.5" stroke-linecap="round" d="M77 151q9 8 18 0M129 151q9 8 18 0"/>
</g><g id="loaf">
<g class="payArt"><path id="meltTail" fill="#caab90" stroke="#523629" stroke-width="4.6"/></g>
<g class="milkArt" id="meltEars" fill="#f8cfa4" stroke="#915c57" stroke-width="4">
<circle cx="75" cy="98" r="13"/><circle cx="149" cy="98" r="13"/></g>
<path id="puddle" class="skin" fill="white" stroke="#201a21" stroke-width="4" stroke-linejoin="round"/>
<clipPath id="poolClip"><use href="#puddle"/></clipPath>
<g clip-path="url(#poolClip)">
<g id="meltFur">
<path class="payArt" fill="#caab90" d="M0 10H224V164L186 155L191 166Q148 170 135 132Q112 92 89 132Q76 170 33 166L38 155L0 164Z"/>
<path class="milkArt" fill="#f8cfa4" d="M42 10H182L154 115Q132 112 112 130Q92 112 70 115Z"/>
</g>
<g class="pen" stroke="#151515" stroke-width="3.5" stroke-linecap="round" id="meltWhiskers" fill="none"><path d="M25 132l28 6M26 151l27-4M199 132l-28 6M198 151l-27-4"/></g>
</g>
<path id="poolBorder" fill="none" stroke-width="4.5" stroke-linejoin="round"/>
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
<g id="pupCurl" stroke="#80a4d5" stroke-width="3.7" fill="white" stroke-linejoin="round" stroke-linecap="round">
 <ellipse cx="112" cy="203" rx="55" ry="7" fill="#accffa" opacity=".35" stroke="none"/>
 <path class="skin" d="M57 163Q49 145 59 130Q58 105 82 98Q92 84 111 90Q134 84 146 98Q168 103 167 128Q179 141 168 161Q173 184 152 193Q140 209 116 202Q95 209 79 197Q56 192 57 163Z"/>
 <path class="skin" d="M69 132Q71 106 112 105Q154 106 155 132L148 164Q115 186 75 164Z" stroke="none"/>
 <path fill="none" d="M84 139q6 7 13 0M127 139q7 7 13 0M103 151q4 7 9 1q5 6 9-1"/>
 <g fill="#ffdbe7" stroke="none"><ellipse cx="81" cy="151" rx="9" ry="5"/><ellipse cx="143" cy="151" rx="9" ry="5"/></g>
 <path class="skin wrap" d="M73 113C42 122 42 175 72 187C99 198 113 169 90 164Q66 158 73 130"/>
 <path class="skin wrap far" d="M151 113C182 122 182 175 152 187C125 198 111 169 134 164Q158 158 151 130"/>
 <path class="skin" d="M87 174Q89 157 107 162L112 167Q127 152 137 174"/>
 <path class="skin curlTail" fill="#eef6ff" d="M153 181C147 210 80 209 82 182C83 166 108 166 111 179Q113 190 99 185Q119 197 140 180"/>
</g>
<g id="face">
<g id="ears"><g class="payArt" stroke="#523629" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round" fill="#fffefa">
 <path class="payTail skin" fill="#c9a588" d="M147 175Q175 184 188 163C198 147 211 169 199 183Q184 201 147 191Z"/>
 <path class="skin" d="M57 104L59 70Q59 63 67 67L87 80Q109 73 135 79L158 64Q165 60 166 70L168 99L190 121L182 120L192 137L181 134L187 147L155 150Q165 176 158 198Q152 210 139 194Q114 191 84 195Q69 211 65 196Q59 177 68 150L37 148L43 134L31 139L41 121L34 123Z"/>
 <path stroke="none" fill="#caab90" d="M59 105L61 70Q61 66 66 69L87 83Q109 76 136 82L160 66Q164 64 164 71L166 100L183 117L178 117L186 133L176 130L183 145L155 148C132 144 131 99 112 99S91 145 68 148L41 146L47 130L36 135L46 117L40 119Z"/>
 <path stroke="#ff8283" stroke-width="4" d="M56 134l-2 5m10-5-2 5m98-5-2 5m11-5-2 5"/>
 <path class="payArms" fill="none" d="M69 153q-2 40 16 9M155 153q2 40-16 9"/>
</g>
<g class="milkArt" fill="#f8cfa4" stroke="#915c57" stroke-width="5">
 <circle class="skin" cx="82" cy="89" r="12"/>
 <circle class="skin" cx="142" cy="89" r="12"/>
</g>
<g class="pen" fill="none" stroke="#161616" stroke-width="4.8" stroke-linecap="round" stroke-linejoin="round">
<path class="skin" fill="white" d="M45 117 Q47 111 53 106 Q53 84 59 68 Q63 64 88 84 Q107 80 135 83 Q152 70 161 67 Q167 68 170 105 C181 116 191 141 181 162 Q175 175 158 182 Q140 192 108 191 C73 192 44 181 39 157 Q34 137 45 117Z"/>
<path stroke-width="3.4" d="M62 93l3-12 9 7M151 88l8-6 2 11"/><path id="inkWhiskers" stroke-width="3.4" d="M46 137l-22-4M45 148l-19 6M177 137q12-4 22-3M179 148l19 5"/>
<path stroke-width="3.6" d="M61 153l-2 6M69 154l-1 6M155 154l1 6M163 153l2 6"/>
</g><path class="skin jelly" fill="white" stroke="#171518" stroke-width="4" stroke-linejoin="round" d="M51 111 Q50 91 56 73 Q58 67 65 70 L88 85 Q112 81 136 85 L159 70 Q166 67 168 73 Q174 91 173 111 C182 122 188 136 185 152 C181 181 153 195 112 195 C71 195 43 181 39 152 C36 136 42 122 51 111Z"/></g>
<g class="jelly" fill="none" stroke-linecap="round" stroke-linejoin="round">
<path stroke="#e595a6" stroke-width="3.7" d="M61 98l3-15 10 7M150 90l10-7 3 15"/>
<path id="jellyWhiskers" stroke="#332830" stroke-width="3.6" d="M48 140l-19-4M48 150l-18 5M176 140l19-4M176 150l18 5"/>
</g><g class="jelly" fill="#ffb4c4"><ellipse cx="64" cy="153" rx="13" ry="7"/><ellipse cx="160" cy="153" rx="13" ry="7"/></g>
<g class="milkArt" stroke="#915c57" stroke-width="5.2" stroke-linecap="round" stroke-linejoin="round" fill="#fffdf9">
 <path class="skin" d="M79 151Q55 187 78 187Q78 209 89 207L94 202H130L135 207Q146 209 146 187Q169 187 145 151Z"/>
 <path class="milkHands" d="M78 187L79 174M146 187L145 174"/>
 <path class="skin" d="M73 105C26 97 18 157 60 166Q78 170 94 159Q112 149 130 159Q146 170 164 166C206 157 198 97 151 105Q113 81 73 105Z" stroke="none"/>
 <path class="skin" fill="#f8cfa4" stroke="none" d="M70 105Q111 64 154 105C138 111 133 128 112 128S86 111 70 105"/>
 <path fill="none" d="M71 105Q110 64 153 105M73 105C26 97 18 157 60 166Q78 170 94 159M130 159Q146 170 164 166C206 157 198 97 151 105"/>
 <g stroke="none" fill="#ffe3e1"><ellipse cx="61" cy="131" rx="12" ry="7"/><ellipse cx="163" cy="131" rx="12" ry="7"/></g>
 <ellipse id="mouseNose" fill="#915c57" stroke="none" cx="112" cy="126" rx="5" ry="3.5"/>
</g>
<g class="pupArt" fill="white" stroke="#80a4d5" stroke-width="3.6" stroke-linejoin="round" stroke-linecap="round">
 <path class="pupCloud skin" fill="#edf7ff" d="M50 210C12 215 15 179 44 181Q52 155 83 173Q111 158 143 171Q171 157 183 181C215 180 213 216 177 209Q158 226 120 213Q88 226 74 211Q61 217 50 210Z"/>
 <g id="pupBody">
  <path id="pupWag" class="skin" d="M85 177Q58 179 46 157C35 136 13 152 29 172Q49 196 85 192Z"/>
  <path id="pupTail" class="skin" d="M86 191C34 211 52 153 77 168Q90 179 72 184Q66 178 74 177"/>
  <path class="skin" d="M82 139Q61 166 78 191Q110 205 149 190Q163 170 140 139Z"/>
  <ellipse class="skin" cx="83" cy="187" rx="16" ry="14"/><ellipse class="skin" cx="141" cy="187" rx="16" ry="14"/>
 </g>
 <g id="pupHead">
 <path class="skin flop" d="M77 89C46 85 48 112 22 117C-16 126 16 184 62 140Q78 123 77 89Z"/>
 <path class="skin flop rightEar" d="M147 89C178 85 176 112 202 117C240 126 208 184 162 140Q146 123 147 89Z"/>
 <path class="skin" d="M55 116C45 164 86 147 112 149C152 151 179 154 169 116L164 94Q143 70 112 75Q81 70 60 94Z" stroke="none"/>
 <path fill="none" d="M59 96Q79 70 112 75Q145 70 165 96M57 112C39 165 91 145 112 149C133 145 185 165 167 112"/>
 <g fill="#ffdae6" stroke="none"><ellipse cx="71" cy="135" rx="11" ry="7"/><ellipse cx="153" cy="135" rx="11" ry="7"/></g>
 </g>
 <g class="pupHug">
  <path fill="#ffedab" d="M106 145Q112 131 118 145L125 155L140 158Q147 159 141 166L130 177L132 193Q133 201 125 197L112 190L99 197Q91 201 92 193L94 177L83 166Q77 159 84 158L99 155Z"/>
  <path id="pupPaw" d="M74 180C61 163 91 147 95 161Q100 169 81 176"/><path d="M150 180C163 163 133 147 129 161Q124 169 143 176"/>
 </g>
 <path class="pupHang" d="M75 150Q57 186 76 181L85 158M149 150Q167 186 148 181L139 158"/>
</g>
<g class="wool" stroke-linejoin="round" stroke-linecap="round">
<defs>
 <linearGradient id="porcelain" x2="0" y2="1"><stop stop-color="#fffffc"/><stop offset=".51" stop-color="#fffefd"/><stop offset=".81" stop-color="#ffe7db"/><stop offset="1" stop-color="#ff9460"/></linearGradient>
 <linearGradient id="peachTip" x2="0" y2="1"><stop stop-color="#fff" stop-opacity="0"/><stop offset=".63" stop-color="#fff3ee"/><stop offset=".93" stop-color="#ffcc98"/><stop offset="1" stop-color="#ff7735"/></linearGradient>
 <radialGradient id="rouge"><stop stop-color="#ff917e" stop-opacity=".78"/><stop offset="1" stop-color="#ffd38b" stop-opacity="0"/></radialGradient>
</defs>
<path fill="#ff5818" d="M66 117C43 114 46 90 59 73Q88 27 106 60L101 109Z"/>
<path class="skin" fill="url(#porcelain)" stroke="#da925e" stroke-width="1.25" d="M61 84C51 64 72 52 91 58C121 63 140 94 157 116C183 149 169 191 140 198Q117 203 98 197Q96 205 84 204C59 201 35 161 55 124C65 104 72 104 61 84Z"/>
<path fill="url(#peachTip)" d="M79 123C72 164 88 204 107 209Q117 211 122 208L132 184Q142 155 121 129Z"/>
<path fill="#f54b13" d="M67 117C63 125 50 141 63 143C78 145 72 123 67 117M72 117Q77 138 83 135Q90 130 72 117M79 116Q97 129 94 120Q91 114 79 116M158 139C158 133 167 137 161 146Q153 157 151 170Z M147 174Q131 152 141 151Q146 151 147 174M147 180Q134 169 140 168Z"/>
<path fill="#12b8b6" d="M56 123Q45 145 52 140ZM74 135Q82 146 78 147Q75 147 74 135M86 125Q101 136 97 137Q93 138 86 125M150 150Q144 135 150 136Q153 137 150 150M138 172Q130 165 134 164Z"/>
<g stroke="#ffce83" stroke-width=".64" fill="#ff540d">
<path class="skin" fill="#16b8b3" d="M99 74C85 48 135 43 156 65C189 99 160 143 124 131C107 126 98 108 108 88Z"/>
<path d="M103 83C72 58 111 51 121 52Q139 54 130 75Z M130 75Q134 49 151 61Q170 75 141 83Z M141 83Q166 62 172 87Q174 97 149 94Z M149 94Q177 91 166 110Q159 123 144 105Z M144 105Q164 125 145 131Q127 136 131 112Z M131 112Q128 138 112 123Q100 111 117 102Z"/>
<path fill="none" stroke="#ffab81" stroke-width="7" d="M102 82C122 63 152 78 149 99C147 120 115 123 115 103C115 87 136 83 136 98Q136 107 127 105Q121 101 127 97"/>
<path d="M110 98Q104 86 118 84L123 90Q122 76 133 83L131 88Q144 82 145 96L139 97Q147 108 134 111L132 108Q121 116 120 104L124 101Q116 99 124 93L128 96Q132 90 133 98L128 100Q135 104 128 104L125 100Z"/>
<path fill="none" d="M114 75l-2-8m6 8v-9m18 13 6-9m5 17 8-3m-6 15 8 3m-17 8 5 9m-10-7 2 8m-20-13-5 6"/>
</g>
<g class="tuft"><path fill="#fffdf9" d="M100 76C104 70 127 87 116 91Q104 95 100 76Z"/><path fill="#ffd1bc" d="M101 79Q107 81 113 89Q103 88 101 79"/></g>
<ellipse cx="84" cy="75" rx="13" ry="11" fill="url(#rouge)"/>
<path class="ramSmile" d="M61 70q2 4 6 0" stroke="#783d27" stroke-width="1.3" fill="none"/>
<g class="ramEye" fill="#391c14"><ellipse cx="87" cy="67" rx="4.1" ry="4.7"/><circle cx="88" cy="65" r="1.65" fill="white"/><circle cx="85" cy="69" r=".8" fill="white"/><path d="M87 63q4 0 6 5" fill="none" stroke="#542e21" stroke-width="1.1"/></g>
<path class="ramLid" d="M83 67q4 5 9 0" stroke="#673420" stroke-width="1.7" fill="none"/>
</g>
<g class="frogArt" stroke-linecap="round" stroke-linejoin="round">
 <defs>
  <radialGradient id="custard" cx=".62" cy=".22" r=".82">
   <stop stop-color="#fff39b"/><stop offset=".46" stop-color="#ffdb57"/><stop offset=".83" stop-color="#edaa36"/><stop offset="1" stop-color="#c57b26"/>
  </radialGradient>
  <radialGradient id="frogCream" cx=".6" cy=".3" r=".75"><stop stop-color="#fff0c8"/><stop offset="1" stop-color="#e9bc70"/></radialGradient>
  <radialGradient id="iris" cx=".6" cy=".6" r=".6"><stop stop-color="#dcf3bd"/><stop offset=".76" stop-color="#97bf66"/><stop offset="1" stop-color="#648948"/></radialGradient>
  <linearGradient id="frogFoot" x2="0" y2="1"><stop stop-color="#997333"/><stop offset="1" stop-color="#503914"/></linearGradient>
 </defs>
 <g id="frogLegs" fill="url(#custard)" stroke="#ac7129" stroke-width="1.6">
  <g class="frogStand">
   <path class="skin" d="M73 166Q65 184 88 205H98L107 174M117 174Q128 200 133 205H145Q157 186 151 164"/>
   <path class="skin" fill="url(#frogFoot)" d="M98 200Q83 198 68 207Q60 217 100 211ZM133 201Q115 205 117 213Q122 218 148 213L145 202Z"/>
  </g>
  <g class="frogSquat">
   <path class="skin" d="M83 162Q18 170 57 204H73L65 187L100 180M141 162Q206 170 167 204H151L159 187L124 180"/>
   <path fill="url(#frogFoot)" d="M73 201Q38 198 33 212H75ZM151 201Q186 198 191 212H149Z"/>
  </g>
 </g>
 <path class="skin" fill="url(#custard)" stroke="#c48a32" stroke-width="1.8" d="M76 86C76 41 140 37 149 85C155 111 187 141 166 172C145 202 69 197 56 160C45 132 78 113 76 86Z"/>
 <ellipse id="frogBelly" class="skin" cx="108" cy="148" rx="43" ry="32" fill="url(#frogCream)"/>
 <g class="frogHang" fill="none">
  <path stroke="#f5b839" stroke-width="19" d="M77 114Q46 137 56 168M147 114Q178 137 168 168"/>
  <path stroke="#775522" stroke-width="6" d="M52 167v10M57 167l2 12M62 167l3 9M172 167v10M167 167l-2 12M162 167l-3 9"/>
 </g>
 <g class="frogRest">
  <path d="M76 115Q43 144 83 148M147 114Q171 143 131 150" stroke="#c28a36" stroke-width="21" fill="none"/>
  <path d="M76 114Q43 143 83 147M147 113Q171 142 131 149" stroke="#fac64b" stroke-width="19" fill="none"/>
  <path d="M79 144l10-5M79 147l12-1M79 150l11 2M133 146l-9-6M133 149l-12-2M133 152l-12 2" fill="none" stroke="#775522" stroke-width="6"/>
 </g>
 <g class="frogSit" fill="url(#frogFoot)">
  <path d="M61 186Q51 158 65 166Q69 152 76 164Q85 154 88 168Q101 164 93 187Q79 219 61 186M131 187Q123 164 136 168Q139 154 148 164Q155 152 159 166Q173 158 163 186Q145 219 131 187"/>
 </g>
 <g class="frogIris" fill="url(#iris)"><circle cx="88" cy="81" r="11"/><circle cx="132" cy="81" r="12"/></g>
 <path class="frogLids" stroke="#765326" stroke-width="3" fill="none" d="M80 81q8 6 16 0M124 81q8 6 16 0"/>
 <path class="frogLip" d="M96 99q14 1 25 0" stroke="#623812" stroke-width="2.8"/>
</g>
<g id="gaze" fill="#171518"><g id="eyes"><g class="frogArt" fill="#141610"><circle cx="88" cy="82" r="6.5"/><circle cx="132" cy="82" r="7"/></g><g class="pupArt" fill="#779fd3"><ellipse cx="83" cy="134" rx="6" ry="9"/><ellipse cx="141" cy="134" rx="6" ry="9"/></g><path class="payArt" stroke="#294e91" stroke-linecap="round" stroke-width="9" d="M83 124v17M141 124v17"/><path class="pen" fill="#111" d="M77 131q1-7 6-6q6 1 5 9q-1 7-6 6q-6-1-5-9M136 132q0-7 5-7q6 0 6 8q0 7-6 7q-5 0-5-8"/><g class="jelly"><ellipse cx="83" cy="134" rx="8" ry="9"/><ellipse cx="141" cy="134" rx="8" ry="9"/><g fill="white"><circle cx="81" cy="131" r="2.6"/><circle cx="139" cy="131" r="2.6"/></g></g><g class="milkArt"><path stroke="#915c57" stroke-width="7.5" stroke-linecap="round" fill="none" d="M97 124v12M127 124v12"/></g></g>
<g stroke="#171518" stroke-width="3.5" stroke-linecap="round" fill="none">
<path id="closed" d="M76 135q7 7 14 0M134 135q7 7 14 0"/>
<path id="mouth" d="M101 144c0 9 11 9 11 0c0 9 11 9 11 0"/>
<ellipse id="open" cx="112" cy="157" rx="9" ry="13" fill="#ff96aa"/></g></g><g id="gear" stroke="#302335" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round">
<g fill="#ff779c"><path d="M147 86Q110 48 119 98Q126 108 147 91Q178 111 175 86Q173 63 147 86Z"/><circle cx="147" cy="88" r="7" fill="#ffda80"/></g>
<path fill="#ffda63" d="M84 88L77 57L98 70L112 46L127 70L147 57L140 88Z"/>
<g fill="white"><path d="M145 75C139 52 165 52 160 75C181 60 190 87 165 88C184 105 157 116 153 95C137 118 120 95 140 86C114 82 130 60 145 75Z"/><circle fill="#ffcf54" cx="152" cy="83" r="10"/></g>
<g fill="#9cddf6"><path d="M121 88Q140 66 156 84L170 75V99L156 90Q140 107 121 88Z"/><circle cx="134" cy="86" r="2"/></g>
<g fill="#9ed486"><path d="M112 82V62Q83 72 84 46Q107 42 112 62Q122 33 145 46Q139 68 112 62"/></g>
<g fill="#ffb248"><path d="M85 83C72 38 152 38 139 83Q114 96 85 83Z"/><path fill="#99cb77" d="M111 54Q93 55 91 38Q107 35 111 54Q116 36 137 41Q130 57 111 54Z"/><path stroke="white" d="M93 67l4-5"/></g>
<g fill="#ee6882"><path fill="#8bc989" d="M151 66Q123 74 120 52Q141 46 151 66Z"/><path fill="none" d="M137 85L151 65Q165 70 166 91"/><circle cx="135" cy="89" r="12"/><circle cx="166" cy="93" r="12"/><path stroke="white" d="M130 86l2-2M161 90l2-2"/></g>
<g fill="#ffe074"><path d="M71 54L79 71L98 73L84 87L87 104L71 95L54 104L58 86L44 73L63 71Z"/><path fill="#fff3b0" d="M101 47l3 9 9 4-9 3-3 10-4-10-9-3 9-4Z"/></g>
<g fill="#ffe69e"><ellipse cx="112" cy="80" rx="63" ry="12"/><path d="M70 77Q74 43 100 43H124Q151 43 154 77Z"/><path fill="#ed8874" d="M71 66Q112 71 153 66L155 78Q112 84 69 78Z"/><path fill="#fff9d9" d="M134 71q-10-15 3-15q5-12 11 0q16-1 4 12q4 14-10 7q-11 9-8-4Z"/></g>
<g fill="#c9b8f6"><path d="M85 87Q46 34 63 29Q78 23 99 78Q108 24 125 31Q142 38 111 89Z"/><path stroke="#f8dbec" stroke-width="6" d="M69 43L87 74M122 46L107 74"/><path d="M72 88Q96 68 124 85L121 94Q99 83 77 98Z"/></g>
<g fill="#91bded"><path d="M60 83Q67 50 100 48L113 42L125 48Q151 51 161 82Z"/><path d="M110 49V79" fill="none"/><path fill="#fffaf2" d="M102 62l8-6 9 6-4 11h-10Z"/><path fill="#6c91db" d="M62 80H159Q180 99 110 91Q67 88 62 80Z"/></g>
<g fill="#ef969d"><path d="M75 88Q44 54 93 47Q131 36 159 60Q174 79 146 86Z"/><path fill="#b85e70" d="M73 79Q111 75 151 78L147 89H77Z"/><path d="M110 46l4-12" fill="none" stroke-width="6"/><circle cx="137" cy="67" r="6" fill="#fff4da"/></g>
<g fill="#93d4a5"><circle cx="87" cy="60" r="13"/><circle cx="137" cy="60" r="13"/><path d="M68 86Q73 58 112 59Q151 58 156 86Q112 96 68 86Z"/><g fill="#fff"><circle cx="87" cy="60" r="8"/><circle cx="137" cy="60" r="8"/></g><path d="M87 59v2M137 59v2M104 73q8 9 16 0" fill="none"/></g>
<g fill="#ffcc51"><path d="M89 78C75 64 84 42 103 46Q121 48 118 65Q128 72 141 58Q153 91 112 89Q91 89 89 78Z"/><path fill="#fd915c" d="M87 58l-14 6 14 5Z"/><circle cx="96" cy="58" r="2"/><path d="M104 73q9 9 22 1" fill="none"/></g>
<g fill="#fff9dd"><ellipse cx="126" cy="63" rx="12" ry="18"/><ellipse cx="148" cy="62" rx="12" ry="18"/><ellipse fill="#ffda63" cx="137" cy="82" rx="25" ry="16"/><path stroke-width="6" d="M124 70v24M136 68v28"/><circle cx="151" cy="80" r="2"/></g>
<g fill="#fffdf8"><path d="M70 82C48 81 48 54 74 55Q89 24 116 48Q146 37 151 57C180 52 181 84 157 84Z"/><path stroke="#73b7eb" stroke-width="5" d="M86 91l-4 7M112 91l-4 7M138 91l-4 7"/></g>
<g fill="#8070b8"><path d="M68 78L103 37Q118 21 148 44L125 47L151 81Z"/><path fill="#ffbf6f" d="M76 68L141 66L151 80H67Z"/><ellipse cx="111" cy="83" rx="63" ry="9"/><path fill="#ffe998" d="M109 44l4 7 9 3-9 3-4 8-3-8-9-3 9-3Z"/></g>
<g fill="#f68080"><path d="M67 78Q75 40 104 40Q139 32 162 71Q137 61 126 61L150 78Z"/><circle cx="165" cy="75" r="13" fill="#fffbec"/><rect x="59" y="72" width="96" height="19" rx="9" fill="#fffbec"/></g>
<g fill="#fff0c1"><path d="M82 76C49 54 111 32 119 48Q85 71 137 73Q105 101 82 76Z"/><path fill="#ffcd61" d="M150 50l5 11 12 3-10 8 1 12-11-7-10 5 3-12-9-9 13-1Z"/></g>
<g fill="#f4d7b5"><path d="M91 48H133L129 86Q112 93 95 86Z"/><path stroke-width="5" d="M116 48L126 27"/><rect x="86" y="44" width="52" height="10" rx="5" fill="#fff6ed"/><g fill="#83534b"><circle cx="104" cy="78" r="3"/><circle cx="115" cy="81" r="3"/><circle cx="124" cy="75" r="3"/></g><path fill="#ff8895" d="M112 72Q95 60 112 61Q129 60 112 72Z"/></g>
</g>
</g>
<g id="paws"><use href="#paw" x="70" y="194"/><use href="#paw" x="154" y="194"/></g>
</g></g><defs><clipPath id="ramCrop"><rect x="32" y="70" width="73" height="138"/></clipPath></defs><g id="features" fill="none" stroke="#241c23" stroke-width="4"><path id="look"/><path id="lip"/><path id="extra"/></g><g id="springProps" class="wool" stroke-linecap="round" stroke-linejoin="round"></g><g id="frogProps" stroke-linejoin="round" stroke-linecap="round"></g><g id="pupProps" stroke="#739ccc" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round"></g><g id="payProps" stroke="#513127" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"></g><g id="milkProps" stroke="#915c57" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"></g></g><path id="heart" d="M112 78 C70 51 106 41 112 57 C118 41 154 51 112 78"/></g><g id="coin" stroke="#754414" stroke-width="1.5"><circle class="skin" r="12" fill="#ffca46"/><circle r="9" fill="none" stroke="#fff2ac"/><path fill="#fff6d2" d="M0-7L2-2L6 0L2 2L0 7L-2 2L-6 0L-2-2Z"/></g>
<g id="flower" stroke-linecap="round" stroke-width="2" stroke="#493341"><path d="M145 201l14-36" stroke="#457856" stroke-width="3"/><path fill="#90cc8f" d="M151 186q-18 0-14-12q11 1 14 12M150 191q8-16 18-9q-5 11-18 9"/>
<path fill="#ff99b5" d="M159 149c9-10 17 0 11 8c14 4 6 17-3 13c-1 14-16 10-15 1c-14 6-17-10-7-13c-7-10 7-17 14-9Z"/><circle fill="#ffe37d" cx="158" cy="161" r="5"/></g>
<g id="snack" stroke="#412435" stroke-width="1.6"><path fill="#ffac93" d="M111 173l8-4 26 32-15 8Z"/><path fill="white" d="M117 185l10-6 10 12-12 7Z"/><path fill="#d57247" d="M111 174q-8-14 7-5Z"/></g>
<text id="symbol" x="143" y="149" font-size="20"></text></svg>
<div id="note"><span></span></div>
<script>
const el=id=>document.getElementById(id), classes=document.body.classList
let until=0,blink=0,next=0,timer,mode=''
let giftReply=null
function gift(i,p){
 act(['tease','bouquet','treat'][i],i===0?8000:3500)
 // Keep the original gift on screen before the short thank-you expression.
 giftReply={at:until-1550,kind:['coin','flower','snack'][i],p}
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
 if(i&&!classes.contains('peek')&&!classes.contains('nap')){expression(isPup()?102:isSalary()?42:17);until=Date.now()+1050}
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
let skySide=0,skyLineAt=0
const snowLine='斗转星移下，又下雪了。'
function watchSky(scene,side,speak=true){
 act('skywatch',Infinity);skySide=side<0?-1:1
 document.body.style.setProperty('--sky-tilt',(isSheep()?3:skySide*3)+'deg')
 skyLineAt=scene==='snow'&&speak?Date.now()+2200:0
}
function endSkyWatch(){
 skyLineAt=0
 if(mode==='skywatch')act('idle',1)
 document.body.style.removeProperty('--sky-tilt')
 if(el('note').firstChild.textContent.endsWith('：'+snowLine))el('note').style.opacity=0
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
 expression(seconds>=1.5&&Math.random()<.45?traits[p].hold:reaction('grip',p))
 say(reply[p],2600)
}
// Matching cubic segments let the cheeks spread after the ears sink.
const roundHead='M112 83 C103 83 94 84 87 85 C76 78 63 64 59 70 C54 79 51 99 51 111 C41 122 37 139 39 152 C40 166 49 177 62 183 C74 191 95 195 112 195 C132 195 151 190 162 183 C178 173 183 162 185 152 C187 138 182 122 173 111 C173 96 170 80 165 70 C160 65 148 78 136 85 C127 83 120 83 112 83Z'
const pool='M112 158 C98 158 85 158 71 162 C62 161 54 149 49 154 C46 158 47 165 39 169 C32 173 11 174 10 185 C9 196 36 193 50 194 C66 194 76 202 112 198 C136 195 148 203 174 195 C192 193 216 198 214 185 C213 177 188 173 179 168 C173 165 174 151 167 153 C160 155 158 163 148 161 C136 159 122 158 112 158Z'
const coords=d=>d.match(/\d+/g).map(Number),fromHead=coords(roundHead),toPool=coords(pool)
let meltingAt=0
function milkPool(s,w){
 const y=102+55*s+w,x=40-29*s
 return `M112 ${y} Q${x+28} ${y} ${x+21} ${y+15-8*s}
 C${x-9} ${y+20} ${x-14} 195 ${x+20} 195 Q112 203 ${204-x} 195
 C${238-x} 195 ${233-x} ${y+20} ${203-x} ${y+15-8*s} Q${196-x} ${y} 112 ${y}Z`
}
function melt(now){
 if(isPup()||isFrog()||isSheep())return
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
 const shape=isMilk() ? milkPool(sink,ripple) : outline
 el('puddle').setAttribute('d',shape)
 const border=el('poolBorder')
 border.setAttribute('d',shape)
 border.setAttribute('stroke',isMilk()?'#915c57':isSalary()?'#523629':'none')
 const top=(isMilk()?19+55*sink:75*sink)+ripple
 el('meltFur').setAttribute('transform','translate(112 '+(83+top)+') scale('+(1+.28*sink)+' '+(1-.68*sink)+') translate(-112 -83)')
 el('meltEars').setAttribute('transform','translate(112 '+(104+51*sink+ripple)+') scale('+(1+.53*sink)+' '+(1-.23*sink)+') translate(-112 -98)')
 el('meltTail').setAttribute('d','M144 180Q177 181 184 '+(154-8*ripple)+'C197 '+(126-6*ripple)+' 217 161 192 184Q175 199 145 192Z')
 const whiskers=el('meltWhiskers')
 whiskers.setAttribute('transform','translate(112 '+(144+35*sink+ripple)+') scale('+(1+.14*sink)+' '+(1-.42*sink)+') translate(-112 -144)')
 el('softFace').style.transform='translateY('+(35*sink+ripple)+'px) scale(1,'+(1-.38*sink)+')'
}
let pupMoves=[]
function stopPupMotion(){
 for(const motion of pupMoves)motion.cancel()
 pupMoves=[]
 classes.remove('patting','wagging')
}
function clearPay(){
 stopPupMotion()
 classes.remove('ramProp','wide','seated','frogAct')
 ;[...el('pose').getAnimations(),...el('features').getAnimations()].filter(a=>a.id==='frogPose'||a.id==='springPose').forEach(a=>a.cancel())
 for(const id of ['springProps','frogProps','payProps','milkProps','pupProps']){
  const layer=el(id)
  layer.getAnimations({subtree:true}).forEach(a=>a.cancel())
  layer.replaceChildren()
 }
 classes.remove('prop','hat','lookOn','milkPose','milkHat','pupScene','pupHat')
}
function act(m,ms){stopIdleFidget();if(classes.contains('holding'))return;giftReply=null;if(mode==='mood')clearPay();classes.remove('holding');classes.remove(mode||'idle');mode=m;classes.add(m);until=Date.now()+ms;if(m==='flat'){meltingAt=Date.now();melt(meltingAt)}}
// Keep the feet planted. Animate each joint about its own pivot.
function pupMotion(p,count,grip=false){
 stopPupMotion()
 classes.add('patting')
 const pleased=count<=3, dizzy=count>6, side=count%2?1:-1
 const energy=[1.15,.78,.62,1,.72][p]
 const duration=dizzy?2450:pleased?1050/energy:930
 function joint(node,pivot,keys,ms=duration,delay=0){
   const frames=keys.map(transform=>({transform,transformOrigin:pivot,easing:'ease-in-out'}))
   pupMoves.push(node.animate(frames,{duration:ms,delay}))
 }
 const turns=angles=>angles.map(v=>'rotate('+v+'deg)')
 const tilt=side*(grip?9:7)*energy
 const head=dizzy?['none','rotate(-12deg)','rotate(13deg)','translateY(9px) rotate(-10deg)','translateY(9px) rotate(-10deg)','none']:
   pleased?['none','translateY(-6px) rotate('+tilt+'deg)','translateY(-3px) rotate('+tilt+'deg)','translateY(2px)','none']:
   turns([0,side*13,-side*8,side*5,0])
 for(const id of ['pupHead','features','gear'])joint(el(id),'112px 135px',head)
 el('pupHead').querySelectorAll('.flop').forEach((ear,k)=>{
   const dir=k?-1:1
   const arc=pleased?[0,17,-9,12,-4,0]:dizzy?[0,-13,-25,-25,0]:[0,-27,-20,-25,0]
   joint(ear,k?'156px 94px':'68px 94px',turns(arc.map(a=>a*dir*energy)),duration,45+k*65)
 })
 if(pleased){
   classes.add('wagging')
   joint(el('pupWag'),'80px 183px',turns([0,19,-24,18,-22,15,-17,9,0]),duration*1.25)
   joint(el('pupPaw'),'76px 178px',turns([0,-92,-48,-87,0]),duration,100)
   if(el('lip').getAttribute('fill')==='#ffacbd')
     joint(el('lip'),'112px 146px',['none','translateY(2px)','none','translateY(2px)','none'],duration)
 }
}
function jig(){
 if(isPup())return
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
const idleFidgets={
 jelly:[[['#jellyWhiskers','rotate','1.9deg','-.65deg',570,'112px 145px']],
       [['#eyes > .jelly','translate','2.5px -.6px','1.6px 0px',830]],
       [['#eyes > .jelly','scale','1 .22','1 .48',940,'112px 134px'],['#jellyWhiskers','translate','0 1.2px','0 .4px',540,'',240]]],
 ink:[[['#inkWhiskers','translate','0 -1.8px','0 .55px',520]],
      [['#eyes > .pen','translate','-2.8px 0','-2px .5px',870]],
      [['#eyes > .pen','translate','2.4px -1.4px','1px -.7px',700],['#pose','rotate','2.2deg','1deg',720,'112px 183px',140]]],
 salary:[[['#face .payTail','rotate','4deg','-1.5deg',740]],
         [['#face .payArms','translate','0 -2.3px','0 -.8px',680]],
         [['#pose','rotate','-1.9deg','-.8deg',820,'84px 196px'],['#face .payTail','rotate','3.8deg','-1deg',620,'',140]]],
 milk:[[['#mouseNose','translate','0 -2px','0 .7px',490]],
       [['#ears .milkArt circle','translate','-.8px -1.9px','0 .4px',620]],
       [['#face .milkHands','scale','.94 1','.98 1',770,'112px 183px'],['#mouseNose','translate','.5px -1.6px','0 .7px',510,'',210]]],
 pup:[[['#pupHead .rightEar','rotate','3.4deg','-1deg',810]],
      [['#pupPaw','translate','1.8px -1.6px','.6px -.6px',740]],
      [['#pupHead .flop:not(.rightEar)','rotate','4deg','1deg',740],['#pupHead .rightEar','rotate','-3deg','-.8deg',690,'',200]]],
 frog:[[['#eyes > .frogArt','translate','2.5px -1px','1.4px -.6px',920]],
       [['#frogBelly','scale','1.035 1.045','1.01 1.015',960,'108px 148px']],
       [['#frogLegs .frogStand path:last-child','rotate','-1.8deg','-.5deg',690,'84px 205px'],['#frogBelly','translate','1.4px .5px','.5px 0',640,'',120]]],
 sheep:[[['#face .tuft','transform','rotate(-4deg)','rotate(1.5deg)',680]],
        [['#face .ramEye','scale','1 .82','1 .96',590,'87px 67px']],
        [['#face .ramSmile','translate','1.4px 1.2px','-.5px .4px',760],['#face .tuft','transform','rotate(-3.5deg)','rotate(1deg)',620,'',210]]]
}
const reducedFidgets=matchMedia('(prefers-reduced-motion: reduce)'), fidgetPicks=new Map()
let fidgetMotions=[],fidgetPeeking=false
function pickFidget(skin){
 const options=idleFidgets[skin],previous=fidgetPicks.get(skin)
 const remaining=previous?.remaining.length?previous.remaining:options.map((_,index)=>index)
 const candidates=remaining.filter(index=>index!==previous?.last)
 const choice=candidates[Math.floor(Math.random()*candidates.length)]
 fidgetPicks.set(skin,{last:choice,remaining:remaining.filter(index=>index!==choice)})
 return options[choice]
}
function stopIdleFidget(){
 for(const motion of fidgetMotions)motion.cancel()
 fidgetMotions=[]
}
function idleFidget(peeking=false){
 if(mode||fidgetMotions.length||reducedFidgets.matches||document.hidden||classes.contains('peek')!==peeking||['tucked','nap','pull','mini','holding','payRun'].some(state=>classes.contains(state)))return false
 const skin=Object.keys(idleFidgets).find(name=>document.documentElement.classList.contains(name))||'jelly'
 const peekEyes=skin==='sheep'?['.ramEye','transform','translateX(2px)','translateX(.7px)',760]:['#eyes','translate','2px 0','.7px 0',760]
 const tracks=peeking?[peekEyes]:pickFidget(skin),parts=tracks.map(([selector])=>document.querySelector(selector))
 if(parts.some(part=>!part))return false
 fidgetPeeking=peeking
 fidgetMotions=tracks.map(([,property,peak,settle,duration,pivot,delay=0],index)=>{
   const neutral=property==='scale'?'1':property==='rotate'?'0deg':property==='translate'?'0px':'none'
   const frames=[neutral,peak,settle,neutral].map(value=>({[property]:value,...(pivot?{transformOrigin:pivot}:{}),easing:'ease-in-out'}))
   const motion=parts[index].animate(frames,{duration,delay})
   motion.onfinish=()=>{fidgetMotions=fidgetMotions.filter(active=>active!==motion)}
   return motion
 })
 return true
}
function peekGesture(p){
 if(mode||classes.contains('holding'))return
 const steps=[['translateY(-6px)','translateY(-2px)'],['rotate(-3deg)','rotate(2deg)'],['scaleY(.94)','scaleY(.96)'],['translateX(-6px)','translateX(6px)'],['rotate(4deg)','rotate(4deg)']][p]
 el('bounce').animate(['none',...steps,'none'].map(transform=>({transform,easing:'ease-in-out'})),traits[p].speed)
 if(p===2||p===4)blink=Date.now()+(p===2?1200:400)
}
const isSalary=()=>document.documentElement.classList.contains('salary')
const isMilk=()=>document.documentElement.classList.contains('milk')
const isFrog=()=>document.documentElement.classList.contains('frog')
function frogScene(i){
 if(!isFrog()||i<125)return
 classes.add('frogAct')
 const layer=el('frogProps')
 const line=(d,c='#65431b',w=3,f='none')=>'<path d="'+d+'" stroke="'+c+'" stroke-width="'+w+'" fill="'+f+'"/>'
 const dot=(x,y,r,c)=>'<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="'+c+'"/>'
 function part(svg,keys=[],pivot='112px 148px',duration=1150){
   const g=document.createElementNS('http://www.w3.org/2000/svg','g')
   layer.append(g);g.innerHTML=svg;g.style.transformOrigin=pivot
   if(keys.length)g.animate(keys.map(transform=>({transform})),{duration,iterations:Infinity,easing:'ease-in-out'})
 }
 const bob=['none','translateY(-5px)','none']
 const turn=a=>['none','rotate('+a+'deg)','none']
 const hand='#775624'
 function arm(side,x,y,ex,ey,angle,sign='',speed=910){
   const sx=side?146:77
   const d='M'+sx+' 115Q'+ex+' '+ey+' '+x+' '+y
   const fingers=sign==='v'?'M0 0L-11 -18M0 0L10 -17':sign==='down'?'M0 0v17':sign==='wave'?'M-6 0l-4-11M0 0v-15M6 0l4-11':'M0 -6h11M0 0h13M0 6h10'
   const palm='<g style="transform-origin:0 0" transform="translate('+x+' '+y+') scale('+(side?-1:1)+' 1)">'+dot(0,0,9,hand)+line(fingers,hand,5)+'</g>'
   part(line(d,'#ba802c',21)+line(d,'#ffd053',18)+palm,turn(angle),sx+'px 115px',i===125?1350:speed)
 }
 const rest=()=>arm(0,87,147,45,145,7)
 const smile='M96 97Q109 111 124 97Z'
 let mouth='M96 99H122'
 switch(i){
 case 125:
   mouth=smile;arm(0,93,137,47,150,16);arm(1,124,160,179,146,13);break
 case 126:
   classes.add('seated');arm(0,67,108,39,174,-3);arm(1,136,169,163,155,4);break
 case 127:
   mouth='M92 97Q111 116 128 97Q111 103 92 97Z'
   arm(0,106,164,53,154,4);arm(1,116,165,173,148,-4);break
 case 128:
 case 131:
   if(i===131){classes.add('seated');part(dot(111,64,13,'#f579575e'),bob)}
   arm(0,81,60,29,93,4);arm(1,143,60,196,93,-4)
   mouth='M102 103q7-9 15 0';break
 case 129:
   arm(0,43,53,48,93,-10,'wave');arm(1,181,53,178,88,10,'wave')
   mouth='M101 102q8-17 17 0Z'
   part(line('M82 204H196L213 147H125L108 198H82Z','#475160',3,'#8491a2')+dot(160,175,6,'#edf7ff'));break
 case 130:
   arm(0,54,168,41,140,9);arm(1,164,168,175,138,-9)
   part(line('M107 194v12M128 196v15M148 194v10','#c59538'),bob)
   break
 case 132:
   arm(0,51,114,43,153,11,'down');arm(1,137,155,169,141,-5)
   mouth='M94 103Q111 91 125 103Z';break
 case 133:
   arm(0,74,63,29,111,5);arm(1,157,165,176,135,-5)
   part(line('M170 60C170 38 206 41 196 60Q193 65 184 69V74','#c55537',7)+dot(184,86,4,'#c55537'),bob);break
 case 134:
   classes.add('wide');rest();arm(1,189,88,177,127,18,'wave');break
 case 135:
   classes.add('wide');arm(0,65,85,18,113,8,'v');arm(1,157,85,206,113,-8,'v')
   mouth=smile;part(line('M102 101Q110 128 118 101Z','#cb6252',1.5,'#ff8b86'),bob);break
 case 136:
   classes.add('seated')
   part(line('M73 80a16 14 0 1 0 32 0a16 14 0 1 0-32 0M116 80a16 14 0 1 0 32 0a16 14 0 1 0-32 0M105 80q5-5 11 0','#975522',2.5))
   part(line('M63 123L112 137L161 123V165L112 180L63 165Z','#285678',3,'#4a89ad')+line('M112 137V180M67 120L112 133L157 120','#f6e2b4',4),bob,'112px 148px',2200)
   arm(0,65,148,41,143,4);arm(1,158,148,181,142,-4);break
 case 137: // The beat lands on alternating sides of the belly.
   classes.add('wide')
   arm(0,81,132,38,156,30,'',540);arm(1,143,153,187,143,30,'',540)
   part(line('M44 152l-14 6M42 143H28M180 153l14 6M181 144h15','#b87a27',4),bob,'112px 145px',270)
   mouth=smile;break
 case 138:
   classes.add('wide');arm(0,37,107,51,144,35,'wave',600);arm(1,180,77,162,112,24,'wave',600)
   part(line('M68 71H151L145 89Q124 105 115 78H104Q100 103 76 89Z','#332d25',3,'#343239')+line('M79 82l9-7M125 82l9-7','#fdf7ca',3))
   break
 case 139:
   classes.add('seated')
   arm(0,65,100,37,148,4);arm(1,157,100,185,148,-4)
   part(dot(187,57,13,'#fdf7c9')+dot(194,51,4,'white')+dot(174,80,5,'#a4d3df'),['none','translate(-12px,-21px)','none'],'180px 60px',1700)
   mouth='M103 100q6 10 13 0q-7-7-13 0';break
 case 140:
   rest();arm(1,155,156,168,141,-6)
   part(line('M38 64l8 4M37 77l9-4','#788885',5)+dot(45,71,5,'#342e26'),['translate(-15px,-12px)','translate(15px,-19px)','none','translate(-7px,-15px)','translate(-15px,-12px)'],'45px 71px',1500)
   part(line('M108 100Q77 102 45 71','#ea7773',7)+dot(45,71,6,'#f78f8b'),['scale(0)','scale(0)','scale(1)','scale(0)','scale(0)'],'108px 100px',1500)
   break
 case 141:
   classes.add('wide');const liftBar=['none','translateY(-19px)','none']
   for(const x of [62,162]){
     const armPath=x===62?'M77 115Q46 126 62 138':'M147 115Q178 126 162 138'
     part(line(armPath,'#ba802c',21)+line(armPath,'#ffd053',18),turn(x===62?56:-56),x===62?'77px 115px':'147px 115px',560)
   }
   part(line('M79 65l18 7M123 72l18-7','#5e461f',4))
   part(line('M52 138H172M48 116v44M176 116v44','#545d62',9)+line('M37 124v28M187 124v28','#8598a3',7)+dot(55,138,11,hand)+dot(169,138,11,hand),liftBar,'112px 138px',560)
   mouth='M101 103Q110 94 120 103';break
 case 142:
   classes.add('seated')
   part(line('M59 135H165L156 175H68Z','#a84d3e',3,'#ee7861')+line('M69 140H154M72 149H91M130 149H151','#fff0be',4))
   arm(0,70,152,39,146,6);arm(1,144,105,189,129,-6)
   part(line('M104 100Q88 121 104 135M112 100Q126 120 113 135M119 100L113 135','#fff3bf',4)+line('M110 110L158 95M110 111L158 105','#663a22',3),bob,'112px 120px',450)
   break
 case 143:
   classes.add('seated')
   part(line('M61 125L109 136L163 126V174L111 184L61 174Z','#385044',3,'#65a27c')+line('M111 137v45M68 163l12-21 12 21M74 155h12M134 145v17l-8-7M147 145v17l-8-7','#fff7cd',3),turn(5))
   arm(0,66,152,47,136,5);arm(1,157,152,177,137,-5)
   part(line('M165 55q5-17 16-5q4 6-8 12v4','#aa562c',4)+dot(173,73,3,'#aa562c'),bob)
   break
 case 144:
   arm(0,61,126,47,142,9);arm(1,163,126,177,142,-9)
   part(line('M60 111H164V176H60Z','#9b6c33',3,'#dcb577')+line('M105 113V139L112 134L119 139V113','#fff2c3',3,'#fff2c3')+line('M80 164V142l-7 8M80 142l7 8M143 164V142l-7 8M143 142l7 8'),bob)
   break
 case 145:
   rest();arm(1,162,118,200,159,6)
   part(line('M165 145V82','#72511a',6)+line('M165 88Q126 71 157 57Q170 33 178 63Q205 81 165 88','#c54f37',3,'#ff8765')+dot(166,74,7,'#ffdc62'),turn(-17),'165px 127px',570)
   part(line('M177 59Q197 43 180 29M155 53Q141 38 157 28','#b2b8ab',4),bob)
   mouth='M95 103Q112 93 127 103Z';break
 case 146:
   classes.add('wide');arm(0,42,76,43,127,-14,'wave',550);arm(1,181,77,183,127,14,'wave',550)
   part(line('M70 53Q112 23 151 53L147 65Q111 41 75 65Z','#ae5133',2,'#e96f46')+line('M76 58L45 40M75 60L42 64','#d35939',7))
   mouth=smile;break
 case 147:
   arm(0,65,90,45,133,8);arm(1,152,95,187,127,-8)
   part(line('M51 89L62 124H159L172 89Z','#568b8e',3,'#b1e9ed')+line('M73 104H149M83 113H141','#fff',3),bob)
   part(line('M37 57l-9-7M38 73H23M189 57l9-7M188 73h15','#87bdcf',5),turn(9),'112px 95px',480)
   break
 case 148:
   rest();arm(1,145,135,176,128,6)
   part(line('M148 145L174 85','#69491e',5)+line('M151 35H216V85H151Z','#996f36',3,'#fff7ce')+'<text x="183" y="69" text-anchor="middle" font-size="26" font-weight="800" fill="#914b32">下班</text>',turn(-6),'148px 135px',850)
   mouth=smile;break
 }
 if(i!==147)part(line(mouth,'#653818',2.6,'#7a422a'))
 const lean=i===126?-24:i===130?69:i===127?8:i===132?-10:0
 const pose=el('pose')
 if([137,138,146,147].includes(i)){
   const dance=i===147?['none','translateY(-5px)','translateY(3px)','none']:
     ['rotate(-5deg)','rotate(5deg)','rotate(-5deg)']
   const move=pose.animate(dance.map(transform=>({transform,transformOrigin:'112px 192px'})),{duration:i===147?480:1100,iterations:3,easing:'ease-in-out'})
   move.id='frogPose'
 }else if(lean||i===129){
   const frames=i===129?['none','translateY(-17px)','none']:['none','rotate('+lean+'deg)','rotate('+lean+'deg)','none']
   const motion=pose.animate(frames.map(transform=>({transform,transformOrigin:'112px 143px'})),{duration:i===129?850:2950,iterations:i===129?4:1,easing:'ease-in-out'})
   motion.id='frogPose'
 }
}
const isPup=()=>document.documentElement.classList.contains('pup')
function pupScene(i){
 if(!isPup()||i<101)return
 const layer=el('pupProps')
 classes.add('pupScene')
 const bob=['none','translateY(-5px)','none']
 const path=(d,f='none')=>'<path fill="'+f+'" d="'+d+'"/>'
 function piece(markup,frames=[],ms=900,origin='112px 150px',delay=0){
   const g=document.createElementNS('http://www.w3.org/2000/svg','g')
   layer.append(g);g.innerHTML=markup;g.style.transformOrigin=origin
   if(frames.length)g.animate(frames.map(transform=>({transform})),{duration:ms,iterations:Infinity,easing:'ease-in-out',delay})
 }
 function face(eyes,mouth='M102 145q4 10 10 0q6 10 10 0',width=9.5,fill='none'){
   el('look').setAttribute('d',eyes)
   el('look').setAttribute('stroke-width',width)
   el('lip').setAttribute('d',mouth)
   el('lip').setAttribute('fill',fill)
   el('extra').setAttribute('d','')
 }
 const eyesHappy='M76 134q10-14 20 0M128 134q10-14 20 0'
 const blue='#acdfff',pink='#ffbace',gold='#ffedac',white='white'
 const oval=(x,y,r,h=r,c=white)=>'<ellipse cx="'+x+'" cy="'+y+'" rx="'+r+'" ry="'+h+'" fill="'+c+'"/>'
 const box=(x,y,w,h,c,r=5)=>'<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" rx="'+r+'" fill="'+c+'"/>'
 const paws=(w=26,y=172)=>oval(112-w,y,9,8)+oval(112+w,y,9,8)
 const sway=['rotate(-7deg)','rotate(7deg)','rotate(-7deg)']
 const closed='M74 132q9 9 18 0M132 132q9 9 18 0',grin='M103 143h18q-9 23-18 0Z'
 const smile=()=>face(eyesHappy,grin,4,pink)
 const hat=()=>classes.add('pupHat')
 face('M83 131v5M141 131v5',undefined,10)
 switch(i){
 case 101:
  smile();piece(path('M81 177Q63 171 55 153C49 138 69 134 73 149Q76 156 92 159',white),sway,550,'85px 170px');break
 case 102:
  piece(path('M82 158H142L135 204H89Z',gold)+oval(112,158,30,5)+path('M112 138V161')+oval(104,190,3,3,blue)+oval(120,182,3,3,blue)+oval(125,195,3,3,blue)+paws(),bob,1500);break
 case 103:
  smile();piece(oval(112,181,75,28,gold)+oval(112,173,75,25,blue)+oval(112,164,43,11)+path('M55 169l7 4M86 188l6 -3M122 184l8 3M166 174l5 -6')+paws(32,159),sway,2100);break
 case 104:
  piece(path('M74 174L40 91')+oval(37,70,26,30,blue)+oval(46,57,5,8)+oval(74,172,10),sway,1800,'74px 174px');break
 case 105:
  face(closed,undefined,4);hat();piece(path('M64 87Q106 8 175 73L144 63L155 86Z',blue)+oval(176,73,9)+box(65,76,94,13,white)+box(48,151,128,55,'#d4ecff',24)+paws(35,154),bob,2600);break
 case 106:
  smile();piece(path('M112 202C32 154 93 131 112 160C131 131 192 154 112 202Z',pink)+paws(33),sway);break
 case 107:
  piece(path('M65 147L112 158L159 147V190L112 204L65 190Z',blue)+path('M112 158V203M75 161l24 6M126 167l22 -6')+paws(46),bob,1900);break
 case 108:
  piece(box(52,173,120,27,blue)+paws(29,175)+path('M69 177L56 144M97 182h30M97 189h20'),['none','translateX(5px)','none'],390);break
 case 109:
  piece(box(48,150,128,46,'#c3dcfa')+box(42,195,140,7,white)+oval(112,173,7));piece(paws(53,156),bob,300);break
 case 110:
  piece(box(68,155,88,40,blue,14)+box(94,162,36,25,white)+path('M77 175H89M83 169V181')+oval(143,174,4,4,pink)+paws(47,182),sway,620);break
 case 111:
  piece(path('M46 179H178')+[44,56,168,180].map(x=>box(x,158,10,42,blue)).join('')+paws(32,179),['none','translateY(-28px)','none'],1250);break
 case 112:
  smile();piece(box(74,158,76,44,blue)+box(69,151,86,14,white)+box(106,151,12,51,pink)+path('M112 151Q76 126 87 151H137Q148 126 112 151',pink)+paws(39),bob);break
 case 113:
  hat();smile();piece(path('M83 84V66Q58 42 92 43Q112 22 132 43Q166 42 141 66V84Z',white)+box(81,74,62,11,white));piece(path('M91 173H133L128 201H96Z',blue)+oval(112,172,23,12)+oval(112,158,5,5,pink)+paws(27,182),bob);break
 case 114:
  hat();smile();piece(path('M82 80L104 30L134 80Z',pink)+oval(104,30,6,6,gold)+path('M92 60L118 52')+paws(54,146),sway,640);break
 case 115:
  piece(box(59,101,45,32,'none',12)+box(120,101,45,32,'none',12)+path('M104 114H120'));piece(oval(119,149,11)+path('M126 154L140 172'),bob);break
 case 116:
  face('M73 124l18 8v6M151 124l-18 8v6','M105 151q7-8 14 0',5);piece(path('M81 157C65 169 104 190 123 179Q132 169 104 165L90 157',white)+path('M139 157C159 169 112 190 100 179Q91 169 121 164L133 157',white),bob,420);break
 case 117:
  face(closed,'M105 150q7-7 14 0',4);piece(oval(81,134,4,8,blue)+oval(142,136,4,8,blue),['none','translateY(19px)','none']);piece(path('M61 177L85 144L109 181Z','#def5ff')+oval(72,165,8),bob);break
 case 118:
  piece(path('M72 179L49 102')+path('M47 65L53 78L68 81L56 92L60 107L46 99L32 107L35 91L24 81L40 78Z',gold)+oval(72,179,10),sway,790,'72px 179px');break
 case 119:
  hat();face(closed,undefined,4);piece([84,101,120,139].map((x,j)=>oval(x,76,10,10,j%2?pink:gold)).join('')+paws(10),bob,2100);break
 case 120:
  piece(path('M61 109H163L154 128Q128 140 122 112H102Q96 140 70 128Z','#486288')+path('M72 115l6 6M139 115l6 6'));piece(path('M88 176L53 161Q37 143 62 149L97 158M122 160L170 135Q192 134 173 151L143 177',white),sway);break
 case 121:
  piece(oval(112,177,36,19,blue)+path('M144 177L166 160V194Z',blue)+oval(91,174,3)+path('M110 167q-9 9 0 18')+paws(26,188),sway);break
 case 122:
  piece(box(51,154,122,51,'#ffe5bf')+path('M51 154L31 176H92L112 154L132 176H193L173 154Z',gold)+paws(32,151),bob);break
 case 123:
  face('M82 131v5M149 127l-15 6 15 6',grin,5,pink);piece(oval(78,148,14,14,pink)+oval(78,161,10),sway,660);break
 case 124:
  face(closed,undefined,4);piece(oval(112,177,24,24,pink)+path('M91 165L122 198M101 157L133 189M123 155L93 192M133 166L102 198Q61 209 42 191')+paws(),sway);break
 }
}
function milkScene(i){
 const layer=el('milkProps')
 if(!isMilk()||!((i>=53&&i<=64)||(i>=77&&i<=100)))return
 const bob=['none','translateY(-5px)','none']
 const path=(d,f='none')=>'<path fill="'+f+'" d="'+d+'"/>'
 function piece(markup,frames=[],ms=900,origin='112px 150px',delay=0){
   const g=document.createElementNS('http://www.w3.org/2000/svg','g')
   layer.append(g);g.innerHTML=markup;g.style.transformOrigin=origin
   if(frames.length)g.animate(frames.map(transform=>({transform})),{duration:ms,iterations:Infinity,easing:'ease-in-out',delay})
 }
 function face(eyes,mouth='M102 145q4 10 10 0q6 10 10 0',width=9.5,fill='none'){
   el('look').setAttribute('d',eyes)
   el('look').setAttribute('stroke-width',width)
   el('lip').setAttribute('d',mouth)
   el('lip').setAttribute('fill',fill)
   el('extra').setAttribute('d','')
 }
 const eyesHappy='M76 134q10-14 20 0M128 134q10-14 20 0'
 const eyesRound='M84 132a11 12 0 1 0 22 0a11 12 0 1 0 -22 0M126 132a11 12 0 1 0 22 0a11 12 0 1 0 -22 0'
 const grin='M98 143q14-5 28 0q-3 20-14 20t-14-20Z'
 const tongue=path('M105 141q7-4 14 0q-2 9-7 9t-7-9Z','#ff8fa2')
 const star='M0-13Q2-2 10 0Q2 2 0 13Q-2 2-10 0Q-2-2 0-13Z'
 const scene=i>=77?i:i-52
 const wink='M84 127v10M149 126l-13 6 13 5'
 const plain='M84 127v10M140 127v10'
 const calm='M75 132q9 9 18 0M131 132q9 9 18 0'
 const wave=['rotate(-9deg)','rotate(9deg)','rotate(-9deg)']
 const pulse=['scale(.9)','scale(1.08)','scale(.9)']
 const pink='#ffa5a1', cream='#ffdcab', cocoa='#915c57'
 const dot=(x,y,r,fill)=>'<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="'+fill+'"/>'
 const mark=(x,y,text)=>'<text x="'+x+'" y="'+y+'" font-size="31" font-weight="800" stroke="none" fill="'+cocoa+'">'+text+'</text>'
 const hands=path('M76 177q10-21 21-7q6 15-16 15M148 177q-10-21-21-7q-6 15 16 15','white')
 const chin=path('M79 187Q92 180 101 149Q119 135 115 158Q104 190 92 194','white')
 const at=(x,y,d)=>'<g transform="translate('+x+' '+y+')">'+d+'</g>'
 const shine=at(179,81,path(star,'#ffda75'))
 if(i>=77)classes.add('milkPose')
 if([89,96,99,100].includes(i))classes.add('milkHat')
 switch(scene){
 case 77:
   face(wink,smile,6);piece(chin,bob,870);break
 case 78:
   face(wink,smile,6)
   piece(path('M143 188Q121 158 146 157Q150 131 158 140L159 157Q184 157 163 181Z','white'),wave,660,'145px 182px');piece(shine,pulse);break
 case 79:
   face('', 'M104 148h16')
   piece(dot(94,117,12,'white')+dot(130,117,12,'white')+path('M82 117h24M118 117h24M94 118v4M130 118v4'),['none','translateY(3px)','none'],1850);break
 case 80:
   face('',grin,5,pink)
   piece([95,129].map(x=>dot(x,116,11,cocoa)+'<circle cx="'+(x-3)+'" cy="112" r="4" stroke="none" fill="white"/>').join(''),pulse,950,'112px 116px')
   piece('<ellipse cx="119" cy="155" rx="3" ry="7" fill="#9edbff" stroke="none"/>',['none','translateY(19px)'],810);break
 case 81:
   face(eyesRound,pout,4.5);piece(mark(167,87,'?'),wave,710,'176px 79px')
   el('bounce').animate(['none','rotate(-10deg)','rotate(-8deg)','none'].map(transform=>({transform})),3100);break
 case 82:
   face(calm,'M99 155a13 15 0 1 0 26 0a13 15 0 1 0-26 0',5,pink)
   piece(chin,bob,1250);piece(mark(158,90,'zZ'),bob,1500);break
 case 83:
   face('M72 123l20 10m-7 0v6M152 123l-20 10m7 0v6',pout,6)
   piece(path('M77 165Q94 190 132 170Q145 151 91 172M147 166Q141 198 92 177Q74 153 121 172','white'),bob,480)
   piece(path('M43 96q-25-4-17-14q-8-19 11-13q11-10 13 7l-2 12M181 96q25-4 17-14q8-19-11-13q-11-10-13 7l2 12','white'),pulse,620);break
 case 84:
   face(eyesHappy,grin,5,pink)
   piece(path('M73 128q-26-10-17 3q7 6 17-3M151 128q26-10 17 3q-7 6-17-3','#93ceef'),['scaleX(.9)','scaleX(1.8)'],580)
   piece(hands,bob,340);break
 case 85:
   face('M72 121h20M131 120q9-10 19 0M84 130v7M140 130v7','M104 149h16',6)
   piece(chin,wave);piece(dot(176,70,13,'#ffdc70')+path('M171 86h10M175 92h3M157 55l-5-5M195 55l5-5'),pulse,880,'176px 70px');break
 case 86:
   face(wink,smile,6)
   piece(path('M112 199C40 158 93 135 112 158C133 134 183 159 112 199Z',pink)+hands,pulse,890,'112px 174px');break
 case 87:
   face(plain)
   piece(path('M68 190H156V198H68ZM112 198v12M98 210h28',cream))
   piece(path('M98 150H126C114 168 152 175 128 189H96C72 175 110 168 98 150Z','#de906e')+path('M99 156h26M92 178q18 6 40 0'),['scaleX(.89)','scaleX(1.08)','scaleX(.89)'],1350)
   piece(hands,bob);break
 case 88:
   face(eyesHappy,grin,5,pink)
   piece(path('M153 127l-10 79M180 130l16 76M142 122h55v66h-55Z','#fffbeb')+'<path stroke="#f39376" stroke-width="9" d="M155 145l22 10-11 10"/><path stroke="#89c5b2" d="M175 175l10-14"/>')
   piece(path('M91 193l64-46')+dot(153,149,5,pink)+dot(114,176,9,'white'),wave,820,'110px 172px');break
 case 89:
   face('M71 124l21 9M153 124l-21 9','M101 149q12 6 22-2',6)
   piece(path('M77 171h70v9H77ZM112 175l-10 18M112 175l14 17',cocoa))
   piece(path('M132 185L182 153Q200 152 196 167L142 199','white')+path('M181 143l8-12M196 145l11-5'),['rotate(24deg)','rotate(-8deg)','rotate(-8deg)','rotate(24deg)'],1040,'137px 185px');break
 case 90:
   face(calm,smile,5)
   piece(path('M89 184C58 159 92 147 102 158Q112 165 126 151Q151 137 150 158L189 175L184 183L147 169Q136 193 118 175Q106 201 89 184Z','#cf805f')+path('M90 166l97 13'))
   piece(path('M86 198L158 132')+dot(101,184,9,'white'),['translate(-9px,9px)','translate(10px,-10px)','translate(-9px,9px)'],920);break
 case 91:
   face(plain)
   piece(path('M31 160H193V215H31Z','#ffe2bf')+path('M31 160H193'))
   piece(dot(73,160,10,cream)+dot(151,160,10,cream),bob)
   piece(mark(167,91,'?'),wave,890,'174px 84px');break
 case 92:
   face(eyesHappy,grin,5,pink)
   for(const x of [81,143]){
    piece(at(x,174,path('M-23-8H23L16 28H-16Z','#de8e6d')+path('M-22 0l11 20 11-20 11 20 11-20')+'<ellipse rx="24" ry="8" cy="-8" fill="#ffe1b7"/>'))
    piece(dot(x,157,10,'white'),['none','translateY(-17px)','none'],410,x+'px 157px',x===81?0:205)
   }break
 case 93:
   face(plain)
   piece(path('M112 164Q94 149 71 153V189L112 204L153 189V153Q130 149 112 164V204','#eba78a')+hands,bob,1900)
   piece(path('M113 166l27-9v29l-27 12Z','#fff0cc'),['scaleX(1)','scaleX(-1)','scaleX(1)'],2300,'112px 170px');break
 case 94:
   face('M75 129l13 5M149 129l-13 5',smile,6)
   piece(path('M63 97Q112 117 161 97C156 127 137 142 112 122C87 142 68 127 63 97Z','#fc9377')+path('M85 113l15 6M139 113l-15 6'))
   piece(path('M81 160L48 202L82 195M144 160L176 202L144 195','#ee826b')+hands,bob,680);break
 case 95:
   face(plain)
   piece(path('M153 135l25 43')+dot(138,116,24,'#ddf4fa')+dot(138,116,11,cocoa)+dot(174,173,9,'white'),wave,1500,'174px 173px');break
 case 96:
   face(wink,smile,6)
   piece(path('M83 88V71C55 69 74 46 88 55C90 30 119 36 122 50C145 30 161 64 141 72V88Z','white'))
   piece(path('M71 171H150L141 200H80ZM55 178H71','#c6af98'))
   piece(path('M118 177L162 138')+dot(160,140,9,cream),wave,620,'118px 177px');break
 case 97:
   face('M75 124l15-5M149 124l-15-5M82 130v6M142 130v6',smile,6)
   piece(path('M78 183Q94 143 112 151Q130 143 146 183M112 151V174','white')+path('M52 132l4-7m4 8 4-7M162 132l4-7m4 8 4-7'),bob);break
 case 98:
   face(eyesHappy,grin,5,pink)
   for(const x of [53,171])piece(at(x,164,path('M0-20Q19-32 19-16Q38-10 23 2Q31 23 12 19Q5 35-7 21Q-25 29-21 9Q-37 1-21-10Q-22-30 0-20Z',cream)+path('M-10-7l5 10M13-9l-4 13')),['translateY(9px)','translateY(-14px)','translateY(9px)'],490,x+'px 160px',x===53?0:245);break
 case 99:
   face(plain)
   piece(path('M83 61H141V85H83ZM64 55L112 37L160 55L112 73Z','#9f7064')+path('M150 59v24')+dot(150,83,4,cream))
   piece(dot(94,118,13,'none')+dot(130,118,13,'none')+path('M107 117h10M61 110l20 5M143 115l20-5'))
   piece(path('M111 163l14-10 31 39-14 9Z','#ffedce')+dot(132,177,6,pink),wave);break
 case 100:
   face('M70 121l22 10M154 121l-22 10',smile,6)
   piece(path('M38 126Q112 145 186 126Q167 186 112 167Q48 182 38 126Z','#916059')+path('M74 172L146 199M150 172L83 199','#714743'))
   piece(path('M162 94q25-38 38-19l-28 20q45-13 35 13Z','#ba7367'),wave,570,'166px 96px');break

 case 1:
   face(eyesHappy,grin,5.5,'#ffb0bd')
   piece(tongue,bob,420,'112px 158px')
   piece('<g fill="none" stroke="#ffa8b8" stroke-width="6" stroke-linecap="round"><path d="M64 100l-8-18M80 94l-3-19"/></g>',['rotate(-7deg)','rotate(7deg)','rotate(-7deg)'],380,'68px 96px');break
 case 2:
   face(eyesRound,'M101 151q6-6 11 0t11 0',5)
   piece('<circle cx="96" cy="116" r="2.6" fill="white" stroke="none"/><circle cx="123" cy="116" r="2.6" fill="white" stroke="none"/>')
   piece('<ellipse cx="101" cy="128" rx="7" ry="3.6" fill="#a6dcff" stroke="none"/><ellipse cx="128" cy="128" rx="7" ry="3.6" fill="#a6dcff" stroke="none"/>',['translateY(0px)','translateY(2px)','translateY(0px)'],1500)
   piece('<ellipse cx="101" cy="133" rx="2.6" ry="4.4" fill="#8fd2ff" stroke="none"/><ellipse cx="128" cy="133" rx="2.6" ry="4.4" fill="#8fd2ff" stroke="none"/>',['translateY(-8px)','translateY(16px)'],900,'112px 150px');break
 case 3:
   face(eyesHappy,grin,5.5,'#ffb0bd')
   piece(tongue,bob,420,'112px 158px')
   piece('<path fill="#ffd85e" stroke="#c9942f" stroke-width="2" d="'+star+'" transform="translate(163 98)"/>',['rotate(0deg) scale(.8)','rotate(18deg) scale(1.15)','rotate(0deg) scale(.8)'],900,'163px 98px');break
 case 4:
   face('M77 136q10 8 20 0M127 136q10 8 20 0','M104 149q8 6 16 0',5)
   piece('<g fill="none" stroke="#7fa8d8" stroke-width="4" stroke-linecap="round"><path d="M160 114h13l-13 14h13"/></g>',['translate(0px,6px)','translate(8px,-10px)'],1500,'166px 114px')
   piece('<g fill="none" stroke="#7fa8d8" stroke-width="3" stroke-linecap="round"><path d="M178 94h9l-9 10h9"/></g>',['translate(0px,5px)','translate(6px,-8px)'],1400,'182px 94px',200);break
 case 5:
   face(eyesRound,'M106 150a6 7 0 1 0 12 0a6 7 0 1 0 -12 0',5,'#ffb0bd')
   piece('<g fill="#ff9fb3" stroke="none" font-weight="700"><text x="58" y="106" font-size="30">?!</text></g>',['scale(.8)','scale(1.12)','scale(.8)'],450,'70px 96px');break
 case 6:
   face(eyesHappy,'M104 147q8 6 16 0',5)
   piece(path('M112 190C69 166 98 142 112 160C127 141 156 166 112 190Z','#ff9fb6'),['scale(.95)','scale(1.05)','scale(.95)'],900,'112px 164px')
   piece('<g fill="#ffb7c6" stroke="none"><path d="M74 102q-8-12 2-8q3-11 9-1q8-3 1 9l-6 5Z"/><path d="M150 90q-7-10 2-7q2-9 8-1q7-2 1 8l-6 4Z"/></g>',bob,1100,'136px 94px',160);break
 case 7:
   face('M78 127l19 8M146 127l-19 8','M104 151l6-5 6 5',4)
   piece('<g fill="none" stroke="#ff7f8c" stroke-width="4.4" stroke-linecap="round"><path d="M158 96q7 0 10 7M166 92q-3 8-9 4M166 90q4 3 4 8"/></g>',['scale(.9)','scale(1.15)','scale(.9)'],520,'165px 97px')
   piece('<g fill="none" stroke="#b79884" stroke-width="3.4" stroke-linecap="round"><circle cx="56" cy="108" r="10"/><path d="M50 103q-5-6-1-7M62 103q5-6 1-7"/></g>',['translateY(0px)','translateY(-5px)'],1100,'56px 108px');break
 case 8:
   face(eyesHappy,grin,5.5,'#ffb0bd')
   piece(tongue,bob,420,'112px 158px')
   piece('<path fill="#ffd85e" stroke="#c9942f" stroke-width="2" d="'+star+'" transform="translate(56 100)"/>',['rotate(0deg) scale(.7)','rotate(20deg) scale(1.2)','rotate(0deg) scale(.7)'],760,'56px 100px')
   piece('<path fill="#ffd85e" stroke="#c9942f" stroke-width="2" d="'+star+'" transform="translate(170 104)"/>',['rotate(0deg) scale(.7)','rotate(-20deg) scale(1.2)','rotate(0deg) scale(.7)'],760,'170px 104px',180);break
 case 9:
   face(eyesRound,grin,5,'#ffb0bd')
   piece('<g fill="#ffe37a" stroke="#c9942f" stroke-width="2"><path d="'+star+'" transform="translate(101 120) scale(.62)"/><path d="'+star+'" transform="translate(128 120) scale(.62)"/></g>',['scale(.88)','scale(1.08)','scale(.88)'],700,'112px 133px')
   piece(tongue,bob,420,'112px 158px')
   piece('<g fill="none" stroke="#f5c04e" stroke-width="4" stroke-linecap="round"><path d="M58 90l6 12M50 102l12-2M170 90l-6 12M178 102l-12-2"/></g>',['rotate(-5deg)','rotate(5deg)','rotate(-5deg)'],600,'112px 96px');break
 case 10:
   face('M76 134q10 9 20 0M128 134q10 9 20 0',grin,5,'#ffb0bd')
   piece('<g fill="#9fd8ff" opacity=".85" stroke="none"><path d="M96 139h12q2 30-4 44h-14q8-16 6-44Z"/><path d="M123 139h12q-2 28 6 44h-14q-6-14-4-44Z"/></g>',['scaleY(.92)','scaleY(1.08)','scaleY(.92)'],620,'112px 139px')
   piece('<ellipse cx="112" cy="203" rx="42" ry="7" fill="#a9ddff" opacity=".8" stroke="none"/>',['scaleX(.9)','scaleX(1.05)','scaleX(.9)'],1100,'112px 203px');break
 case 11:
   face('M86 132h20M130 132h20','M104 150h16',5)
   piece('<g fill="#915c57" stroke="none"><circle cx="154" cy="112" r="3.2"/><circle cx="166" cy="112" r="3.2"/><circle cx="178" cy="112" r="3.2"/></g>',['translateX(0px)','translateX(6px)'],900,'166px 112px');break
 case 12:
   face('M86 130q10-14 20 0M128 130q10-14 20 0','M106 148q6 5 12 0',4.5)
   piece('<path d="M154 70H205V210H154Z" fill="#ffe2bf" stroke="#915c57" stroke-width="4.4"/><ellipse cx="150" cy="152" rx="10" ry="13" fill="#fffdf8" stroke="#915c57" stroke-width="4"/>',['translateX(8px)','translateX(-27px)','translateX(8px)'],1600);break
 }
 layer.animate([{opacity:0},{opacity:1,offset:.08},{opacity:1,offset:.91},{opacity:0}],3400)
}
function payScene(i){
 const layer=el('payProps')
 if(!isSalary())return
 if(el('lip').getAttribute('d')===grin)el('lip').setAttribute('fill','#ff6277')
 const scene=i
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
 if(scene<41 || (scene>=53 && scene<=64) || (scene>76 && scene<149) || scene>160)return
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
 case 65: { // phone
   face('M73 129l18 4M133 133l18-4')
   piece(path('M62 139L90 129Q94 128 96 134L108 174L78 184Z','#43485a')+
     path('M71 144l18-6 9 27-18 6Z','#abdafa')+path('M66 155Q69 191 96 178Q105 164 84 166')+path(right),wave,1250)
   piece(path('M65 139l-9-7M64 149l-12-2','none'),bob,620);break
 }
 case 66: { // bear
   face(up)
   const fur='#edb67f'
   piece(path('M89 188Q86 162 112 163Q137 162 135 188Q146 206 123 198H102Q80 206 89 188Z',fur)+
     path('M91 151C71 138 97 128 100 144Q112 140 124 144C128 128 151 138 134 151Q147 177 112 177Q77 177 91 151Z',fur)+
     path('M102 157v2M122 157v2M110 164h4','none')+arms,wave,1460)
   piece(group(42,78,path('M0 10C-32-14-4-20 0-8C10-23 26-8 0 10Z',pink)),bob);break
 }
 case 67:
   face(bars,grin)
   piece(path('M72 160Q38 183 42 116Q49 103 57 118L63 143')+path('M38 124V83','none')+
     path('M9 47H72V89H9Z','#fff1c9')+path('M20 68h19M29 59v18M47 62l9-5v21','none'),wave,990,'65px 152px')
   piece(path(right));break
 case 68:
   face(bars,pout)
   piece(path('M21 160H203V210H21Z','#e9ae71')+path('M21 160L9 176H50L57 160M203 160L215 176H176L169 160','#ffdcad')+
     '<text x="112" y="197" font-size="23" font-weight="700" text-anchor="middle" fill="#513127" stroke="none">求放过</text>')
   piece(path('M61 160a14 11 0 1 0 28 0a14 11 0 1 0-28 0M135 160a14 11 0 1 0 28 0a14 11 0 1 0-28 0'),bob,900)
   break
 case 69:
   face(up,grin)
   piece(path('M82 194L88 151H136L142 194Z','#79b66e')+path('M89 158H135','none')+
     '<g fill="white" stroke="none"><circle cx="112" cy="180" r="8"/><circle cx="101" cy="172" r="3"/><circle cx="112" cy="168" r="3"/><circle cx="123" cy="172" r="3"/></g>'+arms,bob,660)
   piece(sparkle,wave,1400);break
 case 70:
   classes.add('hat');face(bars,pout)
   piece(path('M133 51Q101 28 73 54Q101 82 133 61L153 72V39Z','#86c7f5')+
     path('M88 53v1M102 44q9 10 0 20','none'),wave,990,'112px 58px')
   piece(path('M181 59c0-19 29-11 13 4l-4 7m0 10v1','none'),bob)
   piece(arms);break
 case 71:
   face(up,grin)
   piece(path('M72 158Q34 161 59 104Q73 92 73 110L69 131'),['none','rotate(8deg)','none'],880,'69px 152px')
   piece(path(right));piece(sparkle,bob);break
 case 72:
   face(bars,grin)
   piece(group(-18,3,path('M142 195L100 145M123 168l16-13','#81bb70')+
     path('M94 132C66 115 66 149 83 148C66 165 98 177 99 155C110 177 135 148 112 144C135 129 103 108 102 132C100 113 79 115 94 132Z',pink)+
     '<circle cx="98" cy="142" r="9" fill="#ffdc4e"/>')+arms,wave,1300)
   break
 case 73:
   classes.add('hat');face(bars,grin)
   piece(path('M47 109C42 10 182 10 177 109','none')+
     path('M43 95Q25 116 43 136H56V95ZM181 95Q199 116 181 136H168V95Z',blue))
   piece(path('M75 166Q77 148 96 155H128Q147 148 149 166L157 189Q151 205 133 182H91Q73 205 67 189Z','#716d85')+
     path('M84 167h14M91 160v14','none')+'<circle cx="130" cy="169" r="4" fill="#ff938a"/><circle cx="140" cy="162" r="4" fill="#8ee5f4"/>'+arms,wave,440)
   break
 case 74:
   face(up,grin)
   piece(path('M74 157Q39 137 39 104Q50 95 58 111L75 132M150 157Q185 137 185 104Q174 95 166 111L149 132'),bob)
   piece('<circle cx="35" cy="65" r="15" fill="#ffd652"/>'+path('M35 39v-7M35 90v6M10 65H5M59 65h7M17 47l-5-5M53 47l5-5','none'),bob,1250)
   piece(path('M30 205Q31 152 112 157Q193 152 194 205Z','#ffdc8a')+path('M36 184Q112 167 188 184','none'))
   break
 case 75:
   classes.add('hat');face('M74 133q9 8 18 0M132 133q9 8 18 0')
   piece(path('M56 85Q112 3 165 74L181 96Q121 61 56 85Z','#829edc')+path('M59 78Q116 53 166 78L162 91Q112 72 60 91Z')+'<circle cx="179" cy="93" r="12" fill="white"/>')
   piece(path('M40 47Q19 75 53 72Q12 95 16 56Q24 43 40 47Z',gold),bob,1900)
   piece(path('M28 204Q33 148 112 150Q191 148 196 204Z','#8fa9e8')+group(112,178,path(star,gold))+arms,['none','scaleY(1.09)','none'],1850);break
 case 76:
   face(up,grin)
   piece(path('M69 155Q47 132 55 66Q60 54 68 66L72 132M155 155Q177 132 169 66Q164 54 156 66L152 132')+
     path('M69 65Q59 44 84 46Q85 18 112 24Q139 18 140 46Q165 44 155 65Q112 82 69 65Z',gold)+
     path('M96 48v2M128 48v2M106 55l6 6 6-6Z','#ff9162'),['translateY(8px)','translateY(-9px)','translateY(8px)'],1120)
   piece(sparkle,bob);break
 case 149: // Stamping the last page
   face('M72 123l19 6M152 123l-19 6M84 133v6M140 133v6','M104 149h16')
   piece(path('M36 179H176L187 207H47Z')+path('M59 188h48M62 197h35','none')+path(left))
   piece(path('M157 147Q175 167 142 173L130 158')+path('M119 179h37v-11h-10q11-26-9-26q-18 0-9 26h-9Z',pink),['translateY(-4px)','translateY(6px)','translateY(6px)','translateY(-4px)'],560)
   piece(path('M125 195l7 5 15-11','none'),['scale(0)','scale(1)','scale(1)','scale(0)'],560,'135px 195px');break
 case 150:
   face('M73 128h19M132 128h19M76 132v4M135 132v4','M103 149l7-3 9 3')
   piece(path('M47 147H177V206H47Z','#96bacc')+path('M47 147l65 35 65-35','none')+path('M65 153q-8-24 13-18q14 1 9 18ZM137 153q-4-23 13-18q17 0 9 18Z'),['none','translateY(12px)','translateY(12px)','none'],1800)
   piece(path('M181 88q14 22 0 22q-13 0 0-22Z','#8adcf4'),bob);break
 case 151:
   face('M73 134q10 7 20 0M131 134q10 7 20 0','M106 149a6 5 0 1 0 12 0a6 5 0 1 0-12 0')
   piece(arms)
   piece('<circle cx="129" cy="118" r="15" stroke="#689eb9" fill="#b9ecff" fill-opacity=".77"/>'+path('M129 108q7 0 9 7','none'),['scale(.18)','scale(1.32)','scale(.2)'],1670,'118px 129px')
   piece(path('M171 79h14l-14 14h14M184 51h19l-19 19h19','none'),bob,1600);break
 case 152: // Clock hands race
   face('M80 124v15M137 124v15','M103 151q9-8 18 0')
   piece('<circle fill="#fff1c9" cx="112" cy="174" r="32"/>'+path('M112 147v5M112 196v5M85 174h5M134 174h5M112 174l-11 8','none'))
   piece(path('M112 174v-17','none'),['none','rotate(360deg)'],1200,'112px 174px')
   piece(arms);break
 case 153:
   face(up,grin)
   piece(path('M57 176L43 151Q49 137 61 149L79 172M145 172L163 149Q175 137 181 151L167 176'),wave,600)
   piece(path('M66 180H158L148 207H76Z',gold)+path('M73 191h78M112 181v25','none'))
   piece('<circle cx="112" cy="61" r="18" fill="#ffda48"/>'+path('M104 52l8 8 8-8M103 62h18M112 61v10','none'),['translateY(4px)','translateY(-21px)','translateY(4px)'],900)
   piece(sparkle,bob);break
 case 154:
   face('M74 133h18M132 133h18','M100 148h24')
   piece(path('M68 155Q49 185 117 178Q136 161 109 162L82 166'))
   piece(path('M156 156Q167 184 98 184Q81 168 102 169L140 164'),bob,1200)
   piece(path('M165 77h1M182 77h1M199 77h1','none'),bob,1450);break
 case 155:
   face('M72 133q10-16 20 0M141 126v13',smile)
   piece(path('M64 153H160V204H64Z','#fff4cf')+path('M64 153l48 31 48-31','none')+group(0,8,path('M112 186C88 172 105 162 112 171C119 162 136 172 112 186Z',pink))+arms,wave,1350)
   piece(group(74,-87,path(heart,pink)),bob);break
 case 156:
   face('M72 126l17 7-17 6M152 126l-17 7 17 6',grin)
   piece(path('M42 190Q112 176 182 190V207H42Z','#81bac3')+path('M66 190v12M91 187v15M117 187v15M143 189v13','none'))
   piece(path('M70 154Q54 176 88 183Q106 170 80 162'),['none','translateY(9px)','none'],300)
   piece(path('M154 154Q170 176 136 183Q118 170 144 162'),['none','translateY(9px)','none'],300,'145px 170px',150)
   piece(path('M35 91V62l22-7v26M35 91q-18-3-13 7q10 5 13-7M57 81q-18-3-13 7q10 5 13-7',blue),bob,550);break
 case 157:
   face('M74 128h18M132 128h18M84 133v3M142 133v3','M104 147h16')
   piece(path('M111 190C57 200 68 150 112 151C168 149 169 196 111 190Z','#ffe3bd')+path('M88 159l8 10M105 155l7 11M123 155l7 10','none')+arms,bob,780)
   piece(path('M76 139l-4 5M143 141l6 6','none'),wave,780);break
 case 158:
   face('M71 121l19 6M153 121l-19 6M84 131v9M140 131v9',pout)
   piece(path('M51 154h115v50H51Z','#f3d9a1')+path('M51 167h115M51 180h115M51 193h115','none')+arms,['translateY(10px)','translateY(-9px)','translateY(10px)'],1000)
   piece(path('M179 108q-6-7 1-12q-2-10 10-6q8-10 12 2q12 9-2 14M175 113l-5 6','none'),bob,470);break
 case 159:
   face('M74 132q9 7 18 0M132 132q9 7 18 0',smile)
   piece(path('M78 156H145V180Q144 199 110 199Q78 199 78 180ZM145 162q30 0 19 16l-19 4','#b6dbc1')+arms,bob,1850)
   piece(path('M86 151q-9-8 0-15M136 151q-8-7 0-12','none'),['none','translate(-7px,-9px)','none'],1200);break
 case 160:
   face(bars,grin)
   classes.add('hat')
   piece(path('M112 89V62','none')+path('M112 69Q69 64 78 41Q107 38 112 69Q115 39 149 40Q155 61 112 69Z','#8ac968'),wave,1120,'112px 86px')
   piece(path('M73 156H151L141 202H83Z','#ec9876')+path('M73 155H151V169H73Z','#ffce9c')+arms,bob,1700)
   piece(sparkle,bob);break
 case 52:
   face(up,grin)
   piece(path('M63 153Q71 184 108 143Q112 132 98 136L83 147'),wave,390)
   piece(path(right));piece(sparkle,bob);break
 }
 layer.animate([{opacity:0},{opacity:1,offset:.08},{opacity:1,offset:.91},{opacity:0}],3400)
}
const isSheep=()=>document.documentElement.classList.contains('sheep')
function springScene(i){
 if(!isSheep()||i<161||i>168)return
 const layer=el('springProps'),n=i-161
 el('extra').setAttribute('d','')
 const bob=['rotate(-10deg)','rotate(-7deg)','rotate(6deg)','translateY(-6px)','rotate(4deg)','translateY(-4px)','rotate(-5deg)','translateY(-14px)'][n]
 const beat=[790,1080,1300,800,540,920,1600,680][n]
 for(const id of ['pose','features']){
  const dance=el(id).animate([{transform:'none'},{transform:bob},{transform:'none'}],{duration:beat,iterations:Math.floor(3300/beat),easing:'ease-in-out'})
  dance.id='springPose'
 }
 el('look').setAttribute('d',n===6?'M74 133q9 9 18 0M132 133q9 9 18 0':'M74 135q9-16 18 0M132 135q9-16 18 0')
 el('look').setAttribute('stroke-width',4.8)
 el('lip').setAttribute('d',n===6?'M106 146q6 5 12 0':'M100 144Q112 163 124 144Z')
 el('lip').setAttribute('fill','#ff9684')
 function piece(markup,move,origin='112px 178px',speed=beat){
  const g=document.createElementNS('http://www.w3.org/2000/svg','g')
  g.innerHTML=markup;layer.appendChild(g)
  g.style.transformOrigin=origin
  g.animate([{transform:'none'},{transform:move},{transform:'none'}],{duration:speed,iterations:Infinity,easing:'ease-in-out'})
  return g
 }
 switch(n){
 case 0:break // Bow from the feet without adding forelimbs.
 case 1:piece('<path d="M177 127v77" stroke="#ce3620" stroke-width="5"/><ellipse cx="177" cy="163" rx="27" ry="24" fill="#dc2416" stroke="#ffc048" stroke-width="3"/><path d="M177 139q-28 22 0 48q28-26 0-48M164 140h26M164 187h26" stroke="#ffcb55" stroke-width="3" fill="none"/>','rotate(-23deg)','177px 127px');break
 case 2:piece('<path d="M114 202Q69 181 40 137L29 127M54 156L26 159" stroke="#924524" stroke-width="5" fill="none"/>'+[[38,134],[26,160],[63,161]].map(([x,y])=>'<g transform="translate('+x+' '+y+')">'+[0,72,144,216,288].map(a=>'<circle transform="rotate('+a+')" cy="-8" r="7" fill="#ed4040"/>').join('')+'<circle r="5" fill="#ffd36b"/></g>').join(''),'rotate(9deg)');break
 case 3:piece('<path d="M112 153l31 31-31 31-31-31Z" fill="#d52818" stroke="#ffcf62" stroke-width="3"/><text x="112" y="194" font-size="27" font-weight="bold" fill="#fff1a4" text-anchor="middle">福</text>','translateY(-10px)');break
 case 4:
 piece('<rect x="78" y="171" width="68" height="34" rx="10" fill="#d3311a" stroke="#ffb83b" stroke-width="4"/><ellipse cx="112" cy="173" rx="34" ry="10" fill="#ffe7a2" stroke="#ba4721" stroke-width="3"/>','translateY(3px)')
 for(const d of [-1,1])piece('<path d="M'+(112+d*60)+' 162l'+(-d*42)+' 12" stroke="#99442a" stroke-width="7"/>','rotate('+d*36+'deg)',(112+d*60)+'px 162px').getAnimations()[0].currentTime=d===1?beat/2:0
 break
 case 5:piece('<ellipse cx="112" cy="179" rx="22" ry="16" fill="#ffdc53"/><path d="M71 169Q112 193 153 169L137 201H87Z" fill="#ffb11f" stroke="#d98717" stroke-width="3"/>','rotate(-14deg)');break
 case 6:for(let j=0;j<7;j++)piece('<circle cx="'+(27+j*28)+'" cy="'+(48+j%3*9)+'" r="5" fill="#fff" stroke="#8bcfc1" stroke-width="2"/>','translate(-16px,54px)','0 0',1150+j*150);break
 case 7:piece('<path d="M53 199q-25-22 4-25q17 1 6 12q25-8 37 9q15-29 44-12q12-29 35-4q9 21-19 22Z" fill="#c2f2df" stroke="#259887" stroke-width="3"/>','translateY(12px)')
 }
 layer.animate([{opacity:0},{opacity:1,offset:.09},{opacity:1,offset:.88},{opacity:0}],3400)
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
 milkScene(i)
 pupScene(i)
 frogScene(i)
 if(isSheep()){
  if(i===20)el('extra').setAttribute('d','')
  classes.toggle('ramProp',[17,18,19,22].includes(i))
  if(i===3)el('look').setAttribute('d','M73 126l18 14M91 126l-18 14')
 }
 springScene(i)
 classes.toggle('lookOn',!!el('look').getAttribute('d'))
 if(i>=21&&i<=40){
   const [a,b]=gestures[i-21],body=el('bounce')
   body.getAnimations().forEach(anim=>anim.cancel())
   body.animate(['none',a,b,a,'none'].map(transform=>({transform,easing:'ease-in-out'})),traits[Math.floor((i-21)%10/2)].speed)
 }
}
// Rows follow the Swift personality order. Pick only from the current skin.
const reactions={
 touch:[[4,21,31],[13,23,33],[4,13,12],[5,27,37],[4,21,30]],
 grip:[[21,32],[20,23,33],[26,36],[27,28,38],[30,40]],
 protest:[[8,14],[3,6,11,34],[8,9],[6,9,11],[8,29,39]],
 coin:[[12,31],[10,23],[1,12],[28,37],[16,30]],
 flower:[[21,32],[13,33],[20,36],[18,27],[23,30]],
 snack:[[2,4],[1,13],[2,20],[5,28],[1,30]]
}
const salaryReactions={
 touch:[[43,47],[50,52],[52],[44,66],[52]],
 grip:[[67,76],[50,52],[66],[44,66],[71]],
 protest:[[46],[49,68],[49],[49],[46]],
 coin:[[43],[43],[43],[43],[43]],
 flower:[[72],[72],[72],[72],[72]],
 snack:[[69],[69],[69],[69],[69]]
}
const milkReactions={
 touch:[[53,60],[55],[55],[58],[61]],
 grip:[[53],[54,55],[56],[58],[60]],
 protest:[[59,83],[54,62],[63,79],[62],[59,63,83]],
 coin:[[60],[61],[60],[61],[60]],
 flower:[[55,78],[58,97],[55],[58,86],[61,78]],
 snack:[[53,96],[55,80],[55,80],[58,96],[55,80]]
}
const pupReactions={
 touch:[[101,114],[123],[103],[106],[120]],
 grip:[[101],[122],[104],[106],[115]],
 protest:[[116],[117],[116],[117],[116]],
 coin:[[114],[118],[124],[112],[110]],
 flower:[[112],[119],[119],[106],[101]],
 snack:[[113],[102],[121],[113],[102]]
}
const frogReactions={
 touch:[[135],[127],[125],[135],[134]],
 grip:[[134],[127],[126],[125],[133]],
 protest:[[129],[128],[131],[133],[132]],
 coin:[[130],[127],[125],[135],[136]],
 flower:[[135],[127],[126],[125],[134]],
 snack:[[125],[127],[125],[125],[127]]
}
let previousReaction=-1
function reaction(event,p){
 const themed=isSalary()?salaryReactions:isMilk()?milkReactions:isPup()?pupReactions:isFrog()?frogReactions:null
 const regular=reactions[event][p]
 const options=themed?[...regular,...themed[event][p],...themed[event][p]]:regular
 const fresh=options.filter(id=>id!==previousReaction)
 const pool=fresh.length?fresh:options
 previousReaction=pool[Math.floor(Math.random()*pool.length)]
 return previousReaction
}
function pet(p,answered=false,count=1){
 const body=el('bounce')
 body.getAnimations().forEach(a=>a.cancel())
 if(count<=3){
   if(!isPup()&&!isFrog())jig()
   const joy=[
     ['呼噜噜，继续摸嘛 ♡','再来一次！','开心得想打滚！'],
     ['嘿嘿，好舒服呀～','再摸摸耳朵吧 ♡','我喜欢这样！'],
     ['嗯～好舒服呀','呼噜噜，好暖和…','再摸一会儿嘛 ♡'],
     ['最喜欢你啦 ♡','贴贴！再贴贴！','今天也要黏着你～'],
     ['嗯，舒服～','手法不错嘛！','嘿嘿，再来一下也行。']
   ]
   const face=traits[p].hit[count-1]
   const roll=Math.random()
   if(isSheep()){
     expression(answered?163:[161,12,168][count-1])
   }else if(isFrog()){
     expression(answered?frogReactions.grip[p][0]:count===2?12:count===3?135:frogReactions.touch[p][0])
   }else if(isPup()){
     expression(answered?4:count===2?12:count===3?13:4)
     pupMotion(p,count,answered)
   }else expression(answered?reaction('grip',p):roll<.28?12:roll<.52?([25,30].includes(face)?4:face):reaction('touch',p))
   const reply=isSheep()?['咩～给你拜年啦！','福气满满！','三阳开泰！']:isFrog()?['呱！你好呀～','嘿嘿，再摸一下！','给你比个耶～']:isPup()?['汪！再摸摸嘛～','耳朵也喜欢你 ♡','蹭蹭你的手！']:joy[p]
   say(answered?'你来啦 ♡':reply[count-1],2000)
 }else if(count<=6){
   const annoyed=[
     ['慢一点啦！','别一直戳我呀！','哼，我要生气啦！'],
     ['轻一点嘛…','我想躲起来了！','别戳啦，哼！'],
     ['让我歇一会儿…','还让不让猫睡觉啦？','我要睡觉！不许闹！'],
     ['轻轻摸就好啦','摸得太多啦！','哼，暂时不贴贴了！'],
     ['差不多了吧。','适可而止哦。','够了，不许再戳！']
   ]
   if(isFrog()){
     expression(count===4?133:count===5?frogReactions.protest[p][0]:132)
   }else if(isPup()){
     expression(count===4?8:count===5?116:14)
     pupMotion(p,count)
   }else expression(count===4?8:count===5?(Math.random()<.3?traits[p].irritated:reaction('protest',p)):14)
   say(annoyed[p][count-4].replace('猫',isSheep()?'绵绵':isPup()?'小狗':isFrog()?'奶蛙':'猫'),1900)
 }else{
   expression(7)
   say(traits[p].timeout,2600)
   if(isPup())pupMotion(p,count)
   else body.animate(['none','rotate(-9deg)','rotate(11deg)','translateY(4px) rotate(-16deg) scale(1.09,.72)','translateY(4px) rotate(-16deg) scale(1.09,.72)','scale(.96,1.06)','none'].map(transform=>({transform,easing:'ease-in-out'})),2600)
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
 if(isPup()){expression(14);pupMotion(0,6);return}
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
let houseMoves=[],houseGlove=null
function housePunch(dir,hit=false){
 for(const move of houseMoves)move.cancel();houseMoves=[];houseGlove?.remove();houseGlove=null
 const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches
 const offset=dir*(reduced?2:hit?12:20)
 houseMoves.push(el('bounce').animate([{transform:'none'},{transform:`translateX(${offset}px) rotate(${dir*(hit?4:2)}deg)`},{transform:'none'}],{duration:hit?380:460,easing:'ease-out'}))
 if(hit){blink=Date.now()+220;return}
 const glove=document.createElementNS('http://www.w3.org/2000/svg','g');houseGlove=glove
 glove.innerHTML='<path d="M-13 7q-4-7 2-12q2-10 9-7q12-4 15 5q6 8-1 14l-7 5h-13z" fill="#ed8884" stroke="#62444d" stroke-width="2"/><path d="M-12 6l9 5-4 6-10-5z" fill="#fff2df" stroke="#62444d" stroke-width="2"/>'
 el('bounce').append(glove)
 const pos=dir>0?167:56;glove.setAttribute('transform',`translate(${pos} 151) scale(${dir} 1)`)
 const jab=glove.animate([{opacity:0,translate:'0px 4px'},{opacity:1,translate:`${dir*(reduced?3:24)}px -3px`},{opacity:0,translate:'0px 1px'}],480)
 houseMoves.push(jab);jab.onfinish=()=>{glove.remove();if(houseGlove===glove)houseGlove=null}
}
function houseScene(scene,slot,dir){
 if(scene==='meteors'||scene==='snow'){watchSky(scene,dir,false);say((scene==='snow'?['雪落在你耳尖啦～','挨近一点，好暖。']:['看，那边也有一颗！','我们一起许个愿吧。'])[slot%2],2400);return}
 if(scene==='coins'){expression(slot%2?10:12);say(slot%2?'给你留一枚！':'接住小金币啦～',2100)}
 else if(scene==='shatter'){expression(slot%2?15:3);say(slot%2?'别怕，有我呢。':'呀！借我躲一下～',2100)}
}
function frame(x,y,peek,hide,drag,nap,dx,dy,vx,vy){
 if(fidgetMotions.length&&(drag||nap||peek!==fidgetPeeking||hide||classes.contains('mini')||classes.contains('holding')||reducedFidgets.matches||Math.hypot(vx,vy)>1))stopIdleFidget()
 const lifted=drag&&(isSalary()||isMilk()||isPup()||isFrog())
 const torso=isFrog()?'frogLegs':isPup()?'pupBody':isMilk()?'milkBody':'dangling'
 trail(vx,vy)
 classes.toggle('payRun',isSalary()&&!mode&&!peek&&!drag&&!nap&&Math.hypot(vx,vy)>1)
 if((drag||nap||classes.contains('mini'))&&['ask','mood'].includes(mode))act('idle',1)
 if(drag&&!classes.contains('pull')){
   el('bounce').getAnimations().forEach(a=>a.cancel())
   swing=lift=0
   el(torso).style.transform='none'
   if(lifted)act('idle',1)
 }
 classes.toggle('pull',drag)
 swing=.65*swing+.35*Math.tanh(dx/18)
 lift=.65*lift+.35*Math.tanh(dy/18)
 classes.toggle('nap',nap)
 let now=Date.now()
 if(giftReply && now>=giftReply.at){
   const reply=giftReply,remaining=until-now
   giftReply=null
   if(remaining>250&&!drag&&!nap&&!peek&&!classes.contains('mini')){
     expression(reaction(reply.kind,reply.p))
     until=now+remaining
   }
 }
 if(mode==='flat')melt(now)
 if(mode==='tease'){
   const u=Math.tanh((x-112)/75),v=Math.tanh((y-143)/65)
   el('coin').style.transform='translate('+(112+68*u)+'px,'+(105+18*v+4*Math.sin(now/260))+'px)'
   el('pose').style.transform='rotate('+(8*u)+'deg)'
 }else if(el('pose').style.transform)el('pose').style.transform=''
 if(now>until&&mode){if(mode==='mood')clearPay();classes.remove(mode);mode='';el('bounce').getAnimations().forEach(a=>a.cancel())}
 if(now>next){blink=now+150;next=now+2200+Math.random()*5100}
 classes.toggle('peek',peek);classes.toggle('shut',(nap&&(isPup()||isFrog()||isSheep()))||now<blink||['happy','love','sleep','flat','rub','yawn','bouquet','treat'].includes(mode))

 document.body.style.setProperty('--hide',(peek?0:hide)+'px')
 classes.toggle('tucked',peek&&hide>0)
 document.body.style.setProperty('--offset',(hide===111?8:4)+'px')
 el('face').style.clipPath=peek&&hide?'inset(0 0 '+hide+'px 0)':''
 const watching=mode==='skywatch'
 if(watching&&skyLineAt&&now>=skyLineAt){skyLineAt=0;say(snowLine,4300)}
 if(isSheep())document.querySelector('.ramEye').style.translate=(watching?skySide:1.6*Math.tanh((x-88)/80))+'px '+(watching?-1.8:1.2*Math.tanh((y-68)/80))+'px'
 el('gaze').style.transform='translate('+(watching?skySide*3:5*Math.tanh((x-112)/90))+'px,'+(watching?-6:4*Math.tanh((y-140)/85))+'px)'
 if(lifted){
   el('bounce').style.transform='rotate('+(17*swing)+'deg) scale('+(1-.04*lift)+','+(1+.075*lift)+')'
   el(torso).style.transform='rotate('+(9*swing)+'deg) scaleY('+(1+.08*lift)+')'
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
    mutating func debit(_ cost:Int)->Bool{
        guard cost>0,balance>=cost else{return false}
        ledger["balance"]=balance-cost
        return true
    }
    mutating func spend(_ cost:Int)->Bool{
        guard debit(cost) else{return false}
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
struct ShiftClock {
    let store:UserDefaults
    let dates:DateFormatter
    var calendar:Calendar = .autoupdatingCurrent

    func recordStart(at now:Date,active:Bool){
        guard active else{return}
        let dayKey=dates.string(from:now),key="offHour."+dayKey
        guard store.object(forKey:key)==nil else{return}
        let worked=max(0,store.integer(forKey:dayKey))
        let latestStart=max(calendar.startOfDay(for:now),now.addingTimeInterval(-Double(worked)))
        let parts=calendar.dateComponents([.hour,.minute],from:latestStart)
        let beforeCutoff=(parts.hour ?? 0)*60+(parts.minute ?? 0)<11*60+30
        store.set(beforeCutoff ? 18:21,forKey:key)
    }

    func remainingMinutes(at now:Date)->Int? {
        let hour=store.integer(forKey:"offHour."+dates.string(from:now))
        guard hour==18 || hour==21,
              let end=calendar.date(bySettingHour:hour,minute:0,second:0,of:now),
              let minute=calendar.dateInterval(of:.minute,for:now)?.start else{return nil}
        return Int(end.timeIntervalSince(minute))/60
    }
    static func text(_ minutes:Int?)->String {
        guard let minutes else{return "待开始"}
        return (minutes<0 ? "-":"")+String(format:"%02d:%02d",abs(minutes)/60,abs(minutes)%60)
    }
    func countdown(at now:Date)->String {Self.text(remainingMinutes(at:now))}
    func workMinutes(at now:Date)->Int? {remainingMinutes(at:now).map{8*60-$0}}
    func saveWork(at now:Date){
        guard let minutes=workMinutes(at:now) else{return}
        let key="workMinutes."+dates.string(from:now)
        if (store.object(forKey:key) as? Int) != minutes {store.set(minutes,forKey:key)}
    }
}
struct WorkReport:Codable {
    struct Day:Codable {let date:String,minutes:Int?}
    let end:String,total:Int
    let days:[Day]?
    var grade:String {total>40*60 ? "red":total>38*60 ? "yellow":total>=33*60 ? "green":"fish"}
    init(end:String,total:Int,days:[Day]?=nil){self.end=end;self.total=total;self.days=days}
    init(from decoder:Decoder)throws {
        let summary=try decoder.container(keyedBy:CodingKeys.self)
        days=try summary.decodeIfPresent([Day].self,forKey:.days)
        if summary.contains(.total){end=try summary.decode(String.self,forKey:.end);total=try summary.decode(Int.self,forKey:.total);return}
        guard let days,days.count==7,let last=days.last else{throw DecodingError.dataCorrupted(.init(codingPath:decoder.codingPath,debugDescription:"Incomplete weekly archive"))}
        end=last.date;total=days.compactMap(\.minutes).reduce(0,+)
    }
}
struct WorkJournal {
    let clock:ShiftClock
    var history:[String:Data] {clock.store.dictionary(forKey:"workReport.history") as? [String:Data] ?? [:]}
    func snapshot(start:Date)->WorkReport? {
        var days=[WorkReport.Day]()
        for offset in 0..<7 {
            guard let date=clock.calendar.date(byAdding:.day,value:offset,to:start) else{return nil}
            let key=clock.dates.string(from:date)
            let minutes=(clock.store.object(forKey:"workMinutes."+key) as? Int) ?? (clock.store.object(forKey:key) as? Int).map{max(0,$0)/60}
            days.append(.init(date:key,minutes:minutes))
        }
        return WorkReport(end:days[6].date,total:days.compactMap(\.minutes).reduce(0,+),days:days)
    }
    func restoreDailySnapshots(){
        var records=history,changed=false
        for (week,data) in records {
            guard let saved=try? JSONDecoder().decode(WorkReport.self,from:data),saved.days==nil,
                  let start=clock.dates.date(from:week),let rebuilt=snapshot(start:start),
                  rebuilt.end==saved.end,rebuilt.total==saved.total,
                  let updated=try? JSONEncoder().encode(rebuilt) else{continue}
            records[week]=updated;changed=true
        }
        if changed {clock.store.set(records,forKey:"workReport.history")}
    }
    func generate(at now:Date)->Bool {
        let calendar=clock.calendar,weekday=calendar.component(.weekday,from:now)
        let offset=(weekday+5)%7+7
        guard let start=calendar.date(byAdding:.day,value:-offset,to:calendar.startOfDay(for:now)) else{return false}
        let key=clock.dates.string(from:start)
        var records=history
        guard records[key]==nil else{return false}
        guard let report=snapshot(start:start),let data=try? JSONEncoder().encode(report) else{return false}
        records[key]=data;clock.store.set(records,forKey:"workReport.history");return true
    }
}
let shiftClock=ShiftClock(store:defaults,dates:fmt)
let workJournal=WorkJournal(clock:shiftClock)
func recordShift(at now:Date=Date()){
    guard blockers.isEmpty else{return}
    shiftClock.recordStart(at:now,active:running);shiftClock.saveWork(at:now)
}
func todayWork()->String {ShiftClock.text(shiftClock.workMinutes(at:Date()))}
func offShort()->String {shiftClock.countdown(at:Date())}
recordShift()
func petStatusIcon(_ style:String)->NSImage {
    let img=NSImage(size:NSSize(width:18,height:18),flipped:false){ _ in
        func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ fill:NSColor,_ stroke:NSColor?=nil,_ lw:CGFloat=1){
            let p=NSBezierPath(ovalIn:NSRect(x:x,y:y,width:w,height:h))
            fill.setFill();p.fill()
            if let stroke{stroke.setStroke();p.lineWidth=lw;p.stroke()}
        }
        func roundRect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ fill:NSColor,_ stroke:NSColor,_ lw:CGFloat){
            let p=NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r)
            fill.setFill();p.fill();stroke.setStroke();p.lineWidth=lw;p.stroke()
        }
        func triangle(_ pts:[NSPoint],_ fill:NSColor,_ stroke:NSColor,_ lw:CGFloat){
            let p=NSBezierPath();p.move(to:pts[0]);for q in pts.dropFirst(){p.line(to:q)};p.close()
            fill.setFill();p.fill();stroke.setStroke();p.lineWidth=lw;p.lineJoinStyle = .round;p.stroke()
        }
        switch style {
        case "milk":
            let fill=NSColor(calibratedRed:0.97,green:0.81,blue:0.64,alpha:1),line=NSColor(calibratedRed:0.57,green:0.36,blue:0.34,alpha:1)
            oval(2.2,10.5,5.2,5.2,fill,line,1.1);oval(10.6,10.5,5.2,5.2,fill,line,1.1)
            oval(1.6,2.6,14.8,9.4,fill,line,1.1)
            oval(5.2,7.2,1.5,2.0,NSColor(calibratedWhite:0.15,alpha:1))
            oval(11.3,7.2,1.5,2.0,NSColor(calibratedWhite:0.15,alpha:1))
            oval(7.8,5.4,2.4,1.5,line)
        case "pup":
            let fill=NSColor(calibratedRed:0.93,green:0.97,blue:1,alpha:1),line=NSColor(calibratedRed:0.5,green:0.64,blue:0.84,alpha:1)
            oval(0.4,5.2,4.6,8.2,fill,line,1.1);oval(13,5.2,4.6,8.2,fill,line,1.1)
            roundRect(3.2,2.6,11.6,10.2,4.8,fill,line,1.1)
            oval(5.6,7.0,1.5,2.0,NSColor(calibratedRed:0.24,green:0.39,blue:0.6,alpha:1))
            oval(10.9,7.0,1.5,2.0,NSColor(calibratedRed:0.24,green:0.39,blue:0.6,alpha:1))
            oval(8.2,4.9,1.6,1.2,NSColor(calibratedRed:0.42,green:0.55,blue:0.75,alpha:1))
        case "salary":
            let fill=NSColor(calibratedRed:0.79,green:0.67,blue:0.56,alpha:1),line=NSColor(calibratedRed:0.32,green:0.19,blue:0.15,alpha:1)
            triangle([NSPoint(x:2.3,y:10.5),NSPoint(x:3.0,y:15.8),NSPoint(x:6.3,y:12.6)],fill,line,1.1)
            triangle([NSPoint(x:15.7,y:10.5),NSPoint(x:15.0,y:15.8),NSPoint(x:11.7,y:12.6)],fill,line,1.1)
            roundRect(2,3.2,14,9.6,4.6,fill,line,1.1)
            oval(5.3,8.0,1.5,2.4,NSColor(calibratedRed:0.16,green:0.3,blue:0.57,alpha:1))
            oval(11.2,8.0,1.5,2.4,NSColor(calibratedRed:0.16,green:0.3,blue:0.57,alpha:1))
            triangle([NSPoint(x:7.3,y:3.0),NSPoint(x:10.7,y:3.0),NSPoint(x:9,y:5.8)],NSColor(calibratedRed:0.16,green:0.3,blue:0.57,alpha:1),line,0.8)
        case "sheep":
            let cinnabar=NSColor(calibratedRed:0.93,green:0.26,blue:0.12,alpha:1)
            for x in [0.5,10.5] {oval(x,6,7,7,cinnabar,.orange,1)}
            oval(3,2,12,12,.white,cinnabar,0.8)
            for x in [6.0,10.5] {oval(x,6,1.6,2.1,.brown)}
        case "frog":
            let fill=NSColor(calibratedRed:0.95,green:0.84,blue:0.55,alpha:1),line=NSColor(calibratedRed:0.51,green:0.38,blue:0.16,alpha:1)
            oval(1.6,2.8,14.8,8.4,fill,line,1.1)
            oval(3.6,8.8,4.6,4.6,fill,line,1.1);oval(9.8,8.8,4.6,4.6,fill,line,1.1)
            oval(5.1,10.4,1.6,2.2,NSColor(calibratedWhite:0.08,alpha:1))
            oval(11.3,10.4,1.6,2.2,NSColor(calibratedWhite:0.08,alpha:1))
            line.setStroke()
            let mouth=NSBezierPath();mouth.move(to:NSPoint(x:5.6,y:5.8));mouth.curve(to:NSPoint(x:12.4,y:5.8),controlPoint1:NSPoint(x:7.5,y:4.4),controlPoint2:NSPoint(x:10.5,y:4.4));mouth.lineWidth=1;mouth.stroke()
        case "ink":
            let fill=NSColor.white,line=NSColor(calibratedWhite:0.1,alpha:1)
            triangle([NSPoint(x:2.3,y:10.2),NSPoint(x:3.0,y:15.8),NSPoint(x:6.5,y:12.5)],fill,line,1.2)
            triangle([NSPoint(x:15.7,y:10.2),NSPoint(x:15.0,y:15.8),NSPoint(x:11.5,y:12.5)],fill,line,1.2)
            roundRect(2,3.2,14,9.6,4.6,fill,line,1.2)
            oval(5.5,8.0,1.4,2.2,line);oval(11.1,8.0,1.4,2.2,line)
            line.setStroke()
            let whisk=NSBezierPath();whisk.move(to:NSPoint(x:0.6,y:7.2));whisk.line(to:NSPoint(x:3.2,y:7.8));whisk.move(to:NSPoint(x:17.4,y:7.2));whisk.line(to:NSPoint(x:14.8,y:7.8));whisk.lineWidth=1;whisk.stroke()
        default:
            let fill=NSColor.white,line=NSColor(calibratedRed:0.09,green:0.08,blue:0.09,alpha:1)
            triangle([NSPoint(x:2.3,y:10.2),NSPoint(x:3.0,y:15.8),NSPoint(x:6.5,y:12.5)],fill,line,1.1)
            triangle([NSPoint(x:15.7,y:10.2),NSPoint(x:15.0,y:15.8),NSPoint(x:11.5,y:12.5)],fill,line,1.1)
            roundRect(2,3.2,14,9.6,4.6,fill,line,1.1)
            oval(3.6,6.1,2.6,1.4,NSColor(calibratedRed:1,green:0.71,blue:0.77,alpha:1))
            oval(11.8,6.1,2.6,1.4,NSColor(calibratedRed:1,green:0.71,blue:0.77,alpha:1))
            oval(5.5,8.0,1.5,2.2,line);oval(11.0,8.0,1.5,2.2,line)
        }
        return true
    }
    img.isTemplate=false
    return img
}
var statusIconStyle=""
func display(){
    let style=sheep ? "sheep":salary ? "salary":milk ? "milk":pup ? "pup":frog ? "frog":ink ? "ink":"jelly"
    if style != statusIconStyle {
        statusIconStyle=style
        status.button?.image=petStatusIcon(style)
        status.button?.imagePosition = .imageLeading
        status.button?.imageScaling = .scaleProportionallyDown
    }
    status.button?.title=(running && blockers.isEmpty ? "" : "Ⅱ ")+"离下班 "+offShort()
}
func tick(){

    let now=ProcessInfo.processInfo.systemUptime
    let delta=Int(now-last)
    last += Double(delta)
    let wallTime=Date(),key=fmt.string(from:wallTime)
    if blockers.isEmpty {
        PetMail.check()
        if PetMail.creator && !mini && !napping && !peek && hide==0 {PetMail.remindIfNeeded()}
    }
    if key != day {save();day=key;seconds=defaults.integer(forKey:key)}
    recordShift(at:wallTime)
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
    if running && blockers.isEmpty && !Calendar.current.isDateInWeekend(wallTime) {
        let parts=Calendar.current.dateComponents([.hour,.minute],from:wallTime)
        let minute=(parts.hour ?? 0)*60+(parts.minute ?? 0)
        if minute>=17*60+50 && minute<20*60+45 && seconds>3*3600 && !defaults.bool(forKey:"offWarn."+key) {
            defaults.set(true,forKey:"offWarn."+key)
            named("say('要上厕所准备下班了～')")
        }
        if minute>=20*60+45 && !defaults.bool(forKey:"offClose."+key) {
            defaults.set(true,forKey:"offClose."+key)
            named("say('上厕所、关单，准备下班啦～')")
        }
    }
    creditToday()
    if profile.card.isVisible {profile.refresh()}
    display()
}
func suspend(_ reason:String,_ on:Bool){
    if on {house.run("clear");house.run("online",["value":false]);if glass.isVisible {glass.dismiss()};tick();blockers.insert(reason);streak=0;save()}
    else {blockers.remove(reason);recordShift();if blockers.isEmpty{house.run("online",["value":community.online])}}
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
// The first six entries are the signature expressions shown first in the menu.
// Other entries are quiet variations. Distress and dizziness require interaction.
let signatureFaces=[
    [31,32,21,22,2,16,4,10,12,15],
    [33,34,23,24,13,19,1,15,20],
    [35,36,25,26,17,20,1,13,19],
    [37,38,27,28,18,5,1,4,13,20],
    [39,40,29,30,15,16,1,17,24]
]
let salaryActions=["敲键盘","喝奶茶","发薪日","抱爱心","下班啦","掀文件","加油呀","挠头问号","慌了","搓搓手","盖被窝","捂嘴笑","摸鱼中","抱小熊","举牌＋1","求放过","干饭啦","头顶小鱼","辛苦啦","收到花花","上号啦","早安","晚安","举高高","疯狂盖章","文件后偷瞄","困到冒泡","盯钟等下班","接住工资","抱臂无语","悄悄递情书","键盘弹奏","偷啃面包","文件压顶","捧杯放空","头顶发芽"]
let milkActions=["兴奋","泪汪汪","开心","打瞌睡","吓一跳","抱爱心","气呼呼","亮晶晶","闪亮大眼","嚎啕大哭","无语","门后探头","嘘～","点赞","半月眼","馋嘴","歪头问号","捂嘴哈欠","抱臂生气","笑出眼泪","有灵感","捧心","捏陶杯","小画家","飞踢","小提琴","探头看","敲手鼓","读书","小英雄","小侦探","小厨师","拜托啦","啦啦队","毕业啦","小忍者"]
let salaryPools=[
    [43,47,67,69,73,76,149,153,156,158,160], [48,50,52,68,70,150,151,155,157,160], [42,51,65,69,151,152,154,157,159],
    [44,47,50,66,71,76,150,153,155,156,159], [41,48,65,67,70,73,149,152,154,158,159]
]
let milkPools=[
    [53,55,57,60,61,78,84,89,92,94,98], [54,64,77,81,87,91,97],
    [55,56,63,79,80,82,93,96], [53,55,58,61,86,88,90,97,98],
    [56,60,63,64,79,85,93,95,99,100]
]
// Keep the original per-skin IDs stable even when the menu is compact.
let pupActions=["挥爪问好","喝奶茶","甜甜圈漂浮","牵气球","睡帽晚安","抱爱心","捧书阅读","写作业","敲键盘","玩掌机","举哑铃","送礼物","烤蛋糕","派对欢呼","眼镜思考","抱臂生气","委屈擦泪","星星魔杖","花冠冥想","墨镜舞步","抱小鱼","纸箱探头","眨眼补妆","玩毛线球"]
let pupPools=[
    [101,103,104,110,111,114,118,120],
    [104,107,115,119,122,123,124],
    [102,103,105,107,110,119,121,124],
    [101,102,106,112,113,118,123],
    [107,108,109,110,115,119,120,121]]
let sheepActions=["点头拜年","摇小灯笼","梅开迎春","福到啦","咚咚腰鼓","元宝滚滚","瑞雪轻飘","祥云小跳"]
let sheepPools=[[165,162,168,164],[163,164,167,161],[167,166,163],[161,163,162,166],[164,166,167,168]]
let frogActions=["揉揉肚子","托腮发呆","拘谨陪笑","双手抱头","电脑前崩溃","放手一搏","坐地不信","倒竖拇指","挠头问号","马步出掌","吐舌比耶","戴眼镜读书","肚皮打鼓","墨镜摇摆","发呆冒泡","伸舌抓飞虫","硬撑举铁","暴风嗦面","倒着看书","纸箱挡肚","烫手烤串","头巾热舞","捂嘴喷嚏","举牌下班"]
let frogPools=[
    [130,134,135,137,138,140,141,146],
    [126,127,133,139,143,144,147],
    [125,126,131,136,139,140,142,145,148],
    [125,127,135,137,142,144,145,146],
    [132,133,134,136,138,141,143,147,148]
]
var emoteIDs:[Int] {
    let common=Array(baseEmotes.indices)
    if salary {return common + Array(41...52) + Array(65...76) + Array(149...160)}
    if sheep {return common + Array(161...168)}
    if frog {return common + Array(125...148)}
    if pup {return common + Array(101...124)}
    if milk {return common + Array(53...64) + Array(77...100)}
    return common
}
func idleChoices(_ p:Int, pay:Bool, mouse:Bool, dog:Bool, amphibian:Bool, lamb:Bool=false, hour:Int, working:Bool)->[Int] {
    let common=signatureFaces[p]
    var choices=common + Array(common.prefix(4))
    if lamb {for _ in 0..<5 {choices += sheepPools[p]}}
    if pay {
        let special=salaryPools[p].filter{working || $0 != 41}
        choices += special + special
        if hour>=17 {choices += [152,152]}
        if (12...14).contains(hour) {choices += [157,151]}
        if working {choices += [41,149,158]} else {choices += [45,65]}
        if hour>=21 || hour<6 {choices += [75,75]}
        else if hour<11 {choices += [74,74]}
    } else if mouse {
        choices += milkPools[p] + milkPools[p]
    } else if amphibian {
        let special=frogPools[p]
        choices += special + special + special
        if working {choices += [128,129,136]}
        if hour>=17 {choices += [148,148]}
    } else if dog {
        let special=pupPools[p]
        choices += special + special
        if working {choices += [108,109]}
        if hour>=21 || hour<6 {choices += [105,105]}
    }
    return choices
}
func idleFace(_ last:Int)->Int {
    let pool=idleChoices(personality,pay:salary,mouse:milk,dog:pup,amphibian:frog,lamb:sheep,hour:Calendar.current.component(.hour,from:Date()),working:running)
    return pool.filter{$0 != last}.randomElement() ?? pool[0]
}
var emotes:[String] {(sheep ? ["歪头求摸"] + Array(baseEmotes.dropFirst()):baseEmotes) + (salary ? salaryActions: milk ? milkActions:pup ? pupActions:frog ? frogActions:sheep ? sheepActions:[])}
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
struct LetterArt:Codable {
    let id:String
    let title:String
    let note:String
    let themes:[String]
}
struct WeeklyPostcard:Codable {
    let week:String,end:String,delivered:String,skin:String,grade:String,total:Int
    var key:String {"week:"+week}
    var message:String {
        switch grade {
        case "red":return "不要太卷了。把忙碌留在上周吧，今晚留一点时间给自己。"
        case "yellow":return "生命是自己的，放轻松。手头的事可以等等，先陪我吹一会儿风。"
        case "green":return "健康生活每一天。这一周走得刚刚好，愿下周也有散步和好眠。"
        default:return "摸鱼大师，继续保持。寄你一枚小鱼干，把悠闲的好手气也收好。"
        }
    }
}
struct MailLog:Codable {
    private(set) var dates:[String]
    private(set) var ids:[String]
    private(set) var postcards:[WeeklyPostcard]?
    var keys:[String] {dates+(postcards ?? []).map(\.key)}
    mutating func deliver(_ card:WeeklyPostcard)->Bool {
        guard !keys.contains(card.key) else{return false}
        if postcards==nil {postcards=[]}
        postcards?.append(card);return true
    }
    init(_ legacy:[String]){
        ids=Array(["cloud","sea","bike","rain","guitar","star"].prefix(legacy.count))
        dates=Array(legacy.prefix(ids.count))
    }
    mutating func deliver(on day:String,theme:String,from catalog:[LetterArt])->Bool {
        guard day > (dates.last ?? ""), !(postcards ?? []).contains(where:{$0.delivered==day}), !catalog.isEmpty else{return false}
        let used=Set(ids)
        var choices=catalog.filter{!used.contains($0.id)}
        if choices.isEmpty {
            // Rotate through another deck without consecutive duplicates.
            let recent=Set(ids.suffix(ids.count % catalog.count))
            choices=catalog.filter{!recent.contains($0.id) && $0.id != ids.last}
            if choices.isEmpty {choices=catalog.filter{$0.id != ids.last}}
        }
        let matched=choices.filter{$0.themes.contains(theme)}
        guard let picture=matched.randomElement() ?? choices.randomElement() else{return false}
        dates.append(day)
        ids.append(picture.id)
        return true
    }
    func unusedCount(in catalog:[LetterArt])->Int {
        Set(catalog.map{$0.id}).subtracting(ids).count
    }
    static func today(_ now:Date)->String {
        let date=Calendar(identifier:.gregorian).dateComponents(in:.current,from:now)
        return String(format:"%04d-%02d-%02d",date.year!,date.month!,date.day!)
    }
}

enum PetMail {
    static let title="来自远方的邮件"
    static var theme:String {sheep ? "sheep":salary ? "salary":milk ? "milk":pup ? "pup":frog ? "frog":ink ? "ink":"jelly"}
    static let folder:URL = {
        let b=Bundle.main
        let root=b.bundleURL.pathExtension=="app" ? b.resourceURL : b.executableURL?.deletingLastPathComponent()
        return (root ?? b.bundleURL).appendingPathComponent("Album",isDirectory:true)
    }()
    static let cache=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("CloudPaw/Letters",isDirectory:true)
    static let feed=URL(string:"https://raw.githubusercontent.com/Ivan96660644/CloudPaw/distant-mail/")!
    static var nextSync=Date.distantPast
    static func sync(){
        guard Date()>=nextSync else{return}
        nextSync=Date().addingTimeInterval(3600)
        let request=URLRequest(url:feed.appendingPathComponent("catalog.json"),cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:16)
        URLSession.shared.dataTask(with:request){data,response,_ in
            guard (response as? HTTPURLResponse)?.statusCode==200,let data,data.count<2000000,
                  let list=try? JSONDecoder().decode([LetterArt].self,from:data) else{return}
            DispatchQueue.main.async {
                let known=Set(catalog.map{$0.id})
                let pending=list.filter{!known.contains($0.id) && $0.id.range(of:"^[a-z0-9-]{1,48}$",options:.regularExpression) != nil && $0.note.count<=250 && $0.title.count<=60}
                guard let art=pending.last(where:{$0.themes.contains(theme)}) ?? pending.last else{return}
                URLSession.shared.dataTask(with:feed.appendingPathComponent(art.id+".png")){bytes,response,_ in
                    guard (response as? HTTPURLResponse)?.statusCode==200,let bytes,bytes.count<=10000000,
                          bytes.starts(with:[137,80,78,71,13,10,26,10]),let rep=NSBitmapImageRep(data:bytes),
                          rep.pixelsWide<=4096,rep.pixelsHigh<=4096 else{return}
                    do {
                        try FileManager.default.createDirectory(at:cache,withIntermediateDirectories:true)
                        try bytes.write(to:cache.appendingPathComponent(art.id+".png"),options:.atomic)
                        try JSONEncoder().encode(art).write(to:cache.appendingPathComponent(art.id+".json"),options:.atomic)
                        DispatchQueue.main.async {
                            if !catalog.contains(where:{$0.id==art.id}) {catalog.append(art)}
                        }
                    } catch {NSLog("Failed to cache illustration: %@",error.localizedDescription)}
                }.resume()
            }
        }.resume()
    }
    static var catalog:[LetterArt] = {
        guard let data=try? Data(contentsOf:folder.appendingPathComponent("catalog.json")),
              let entries=try? JSONDecoder().decode([LetterArt].self,from:data) else{return []}
        var all=entries.filter{FileManager.default.fileExists(atPath:folder.appendingPathComponent($0.id+".png").path)}
        for url in (try? FileManager.default.contentsOfDirectory(at:cache,includingPropertiesForKeys:nil)) ?? [] where url.pathExtension=="json" {
            guard let data=try? Data(contentsOf:url),let art=try? JSONDecoder().decode(LetterArt.self,from:data),
                  art.id==url.deletingPathExtension().lastPathComponent,
                  FileManager.default.fileExists(atPath:cache.appendingPathComponent(art.id+".png").path),
                  !all.contains(where:{$0.id==art.id}) else{continue}
            all.append(art)
        }
        return all
    }()
    static var log=defaults.data(forKey:"post.history").flatMap{try? JSONDecoder().decode(MailLog.self,from:$0)} ?? MailLog(defaults.stringArray(forKey:"post.dates") ?? [])
    static var read=Set(defaults.stringArray(forKey:"post.opened") ?? [])
    static var unread:Bool {log.keys.contains{!read.contains($0)}}
    // The local creator marker is deliberately absent from distributed builds.
    static let creator=Bundle.main.bundleURL.pathExtension != "app" &&
        FileManager.default.fileExists(atPath:folder.deletingLastPathComponent().appendingPathComponent(".mail-reminder").path)
    static var remaining:Int? {
        guard creator,!catalog.isEmpty else{return nil}
        let count=log.unusedCount(in:catalog)
        return count<=3 ? count:nil
    }
    static func remindIfNeeded(){
        guard let count=remaining,!mini,!napping,blockers.isEmpty else{return}
        let batch=catalog.map{$0.id}.sorted().joined(separator:",")
        guard defaults.string(forKey:"post.reminded") != batch else{return}
        defaults.set(batch,forKey:"post.reminded")
        named("say('来信新图只剩 "+String(count)+" 张啦，记得补图～',10000)")
    }
    static var checked=""
    static func check(){
        sync()
        let now=Date(),day=MailLog.today(now)
        guard checked != day else{return}
        checked=day
        _=workJournal.generate(at:now)
        workJournal.restoreDailySnapshots()
        var addedCard=false
        let existing=Set((log.postcards ?? []).map(\.week))
        for (week,data) in workJournal.history where !existing.contains(week) {
            guard let report=try? JSONDecoder().decode(WorkReport.self,from:data),report.end<day,
                  let sunday=fmt.date(from:report.end),let monday=Calendar.current.date(byAdding:.day,value:1,to:sunday),
                  let next=Calendar.current.date(byAdding:.day,value:7,to:monday) else{continue}
            let delivered=now<next ? day:fmt.string(from:monday)
            let card=WeeklyPostcard(week:week,end:report.end,delivered:delivered,skin:theme,grade:report.grade,total:report.total)
            if log.deliver(card){addedCard=true}
        }
        let addedDaily=log.deliver(on:day,theme:theme,from:catalog)
        guard addedCard || addedDaily else{return}
        defaults.set(try? JSONEncoder().encode(log),forKey:"post.history")
        if MailWindow.active?.window.isVisible==true { MailWindow.active?.render() }
        if !mini && !napping {named(addedCard ? "say('上周的山水明信片寄到啦，去信箱看看吧～',3200)":"say('收到一封远方来信啦！',3200)")}
    }
}

final class MailWindow:NSObject,WKNavigationDelegate,WKScriptMessageHandler {
    static weak var active:MailWindow?
    static let shared=MailWindow()
    private let page=WKWebView()
    let window=NSWindow(contentRect:NSMakeRect(0,0,660,720),
        styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
    private override init(){
        super.init()
        Self.active=self
        page.navigationDelegate=self
        page.configuration.userContentController.add(self,name:"opened")
        page.configuration.userContentController.add(self,name:"picture")
        window.title=PetMail.title
        window.isReleasedWhenClosed=false
        window.contentMinSize=NSSize(width:440,height:420)
        window.contentView=page
        window.center()
    }
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){render()}
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        if message.name=="picture" {
            guard let id=message.body as? String,PetMail.log.ids.contains(id),
                  let data=try? Data(contentsOf:PetMail.cache.appendingPathComponent(id+".png")) else{return}
            page.callAsyncJavaScript("cachedImage(id,png)",arguments:["id":id,"png":data.base64EncodedString()],in:nil,in:.page,completionHandler:nil)
            return
        }
        guard let key=message.body as? String,PetMail.log.keys.contains(key) else{return}
        PetMail.read.insert(key)
        defaults.set(Array(PetMail.read),forKey:"post.opened")
    }
    func render(){
        var entries=zip(PetMail.log.dates,PetMail.log.ids).map{ day,id -> (String,[String]) in
            let art=PetMail.catalog.first(where:{$0.id==id})
            return (day,[id,art?.title ?? "远方来信",art?.note ?? "",FileManager.default.fileExists(atPath:PetMail.folder.appendingPathComponent(id+".png").path) ? "local":"cache",day])
        }
        let history=workJournal.history
        var dailyHours=[String:[[String]]]()
        for card in PetMail.log.postcards ?? [] {
            if let archive=history[card.week],let report=try? JSONDecoder().decode(WorkReport.self,from:archive),
               report.total==card.total,report.end==card.end,let days=report.days,days.count==7,days.first?.date==card.week {
                dailyHours[card.key]=days.map{[$0.date,$0.minutes.map{ShiftClock.text($0)} ?? "未记录"]}
            }
            let minutes=abs(card.total),duration=(card.total<0 ? "−":"")+"\(minutes/60) 小时 \(minutes%60) 分"
            entries.append((card.delivered,[card.skin,"上周的山水明信片",card.message,"weekly",card.key,card.grade,card.week+" — "+card.end,duration]))
        }
        entries.sort{($0.0,$0.1[4])<($1.0,$1.1[4])}
        page.callAsyncJavaScript("receive(dates,pet,opened,letters,theme,dailyHours)",arguments:["letters":entries.map{$0.1},"theme":PetMail.theme,"dates":entries.map{$0.0},"pet":petName,"opened":Array(PetMail.read),"dailyHours":dailyHours],in:nil,in:.page,completionHandler:nil)
    }
    func show(){
        PetMail.check()
        window.title=PetMail.title+(PetMail.remaining.map{" · 未收新图剩余 \($0) 张"} ?? "")
        let folder=PetMail.folder
        guard FileManager.default.fileExists(atPath:folder.appendingPathComponent("index.html").path) else{
            js("say('暂时找不到信件资源')")
            return
        }
        if !window.isVisible {
            page.loadFileURL(folder.appendingPathComponent("index.html"),allowingReadAccessTo:folder)
        } else {render()}
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(page)
    }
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
        let off=offShort(),work=todayWork(),current=[day,String(wallet.balance),work,off].joined(separator:"|")
        if !menuMode && stamp==current {return}
        stamp=current
        view.evaluateJavaScript("update('\(work)',\(defaults.integer(forKey:key(0))),\(defaults.integer(forKey:key(1))),\(wallet.balance),'\(off)')",completionHandler:nil)
    }
    func show(menu:Bool=false,secret:Bool=false){
        interacted()
        moodMode=secret
        menuMode=menu
        stamp=""
        let face=petHTML.components(separatedBy:"<g id=\"face\">")[1].components(separatedBy:"<g id=\"paws\">")[0]
        var state:[String:Any]=["favorites":signatureFaces[personality],"secret":secret,"bond":wallet.bond,"thresholds":bondThresholds,"stages":bondTypes,"auto":manualMood==nil,"balance":wallet.balance,"prices":giftPrices,"ink":ink,"emotes":emotes,"name":petName,"kind":types[personality],"types":types,"menu":menu,"running":running,"follow":follow,"nap":napping,"mini":mini,"labels":labels,"minutes":keysForReminders(),"today":todayWork(),"counts":[defaults.integer(forKey:key(0)),defaults.integer(forKey:key(1))]]
        state["salary"]=salary
        state["milk"]=milk
        if menu && !secret {PetMail.check()}
        state["newMail"]=PetMail.unread
        state["pup"]=pup
        state["sheep"]=sheep
        state["frog"]=frog
        state["emoteIDs"]=emoteIDs
        state["off"]=offShort()
        state["releaseVersion"]=releaseVersion
        state["aliases"]=community.aliases
        state["id"]=petID;state["scores"]=community.wins;state["handle"]=community.handle
        state["house"]=house.state;state["online"]=community.online
        state["whacks"]=community.whacks
        state["items"]=accessories;state["wear"]=outfit
        state["protectedNames"]=community.localNames
        let json=String(decoding:try! JSONSerialization.data(withJSONObject:state),as:UTF8.self).replacingOccurrences(of:"<",with:"\\u003c")
        view.loadHTMLString(themed(#"""
<meta charset="utf-8">
<style>
*{box-sizing:border-box}body{margin:0;background:white;border-radius:21px;border:1px solid #efdfe6;height:100vh;overflow:auto;padding:9px;color:#403442;font:12px -apple-system,system-ui;-webkit-user-select:none}
header,.row,button,.stats{display:flex;align-items:center;gap:6px}
.houseContact{display:flex;align-items:center;flex-wrap:wrap;gap:4px;padding:6px 0;border-bottom:1px dashed currentColor}.houseContact b{width:100%;font-size:12px;overflow-wrap:anywhere}.houseContact button{width:auto;min-height:22px;padding:3px 6px;font-size:11px}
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
.stats div{flex:1;font-size:11px;color:#766880}.stats div+div{border-left:1px solid #e6deef}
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
.closet{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:5px;margin:6px 0;max-height:308px;overflow:auto;padding:1px 3px 2px 1px}
.closet button{height:72px;position:relative;flex-direction:column;justify-content:center;padding:0;gap:0;font-size:11px;border:1px solid #f0dfe4;background:#fff8fa}
.closet svg{width:49px;height:51px}
.closet button[aria-pressed=true]{box-shadow:inset 0 0 0 1.6px currentColor;background:#ffe7f0;color:#a44165}
.closet button[aria-pressed=true]:after{content:"✓";position:absolute;top:2px;right:5px;font-weight:700}
.milk .closet button{background:#fff7ef;border-color:#eed6be;color:#79483e}
.salary .closet button{background:#fff6df;border-color:#ecd8b4;color:#395789}
.ink .closet button{background:white;color:#111;border-color:#333}
.closet button:hover{border-color:currentColor}
.styles{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-top:12px}
.styles button{height:138px;flex-direction:column;justify-content:center;border:1px solid #bbb;background:white;color:#222}
.styles button{min-width:0;flex:1;padding:2px;height:76px;font-size:11px}.styles svg{width:49px;max-width:100%;filter:none}
.styles button.ink .pen{display:inline}
.styles button.ink .jelly{display:none}
.styles button.soft .pen{display:none}
.styles button.soft .jelly{display:inline}
.styles button:hover,.styles button.chosen{box-shadow:inset 0 0 0 2px currentColor;background:#f7f7f7;color:#111}
.quick{display:flex;margin:3px 0}.quick button{font-size:11px;padding:0 2px;gap:1px}
.tabs{display:flex;gap:5px;margin:2px 0 5px}.tabs button{height:26px;justify-content:center;background:#fff5f9;border:1px solid #f0dbe6}.tabs button.on{background:#ffdfeb;color:#8d3157;box-shadow:inset 0 0 0 1.3px currentColor}
.ink .tabs button{background:white;border:1.5px solid #222}.ink .tabs button.on{background:#191919;color:white}
.milk .tabs button{background:#fffdf8;border-color:#e8d0b4}.milk .tabs button.on{background:#ffe6cf;color:#8a4b2c}
.score{padding:7px;font:12px ui-monospace,monospace;border-bottom:1px dashed #bbb}
#list{max-height:270px;overflow:auto}
#mine{font:11px monospace}
#notice{min-height:18px}
.faces{display:grid;grid-template-columns:repeat(3,1fr);gap:5px}.faces button{height:32px;background:#fff3f7;justify-content:center;padding:0}.faces button:hover{background:#ffdae8}#page button{height:34px}#page{padding-top:4px}
.sheep body{background:#fffcf5;color:#752818;border-color:#e9b568}
.sheep header{background:linear-gradient(115deg,#ffe6c9,#fff8e6 60%,#dcf4ea);border-bottom:2px solid #dfad62}
.sheep :is(button,small,input,h4,strong,i,em,.stats div,.shop button,.shop span,.tile+.tile button){color:#922f20;border-color:#edc58e}
.sheep :is(.tile,.stats,.faces button,.shop button,.close,.plus,.styles button,.meter){background:#ffecd6}
.sheep :is(.tile+.tile,.wallet,button:hover,.faces button:hover,.styles button.chosen){background:#dcf4ea;color:#16695e}
.sheep button.save,.sheep .meter div{background:#c33521;color:white}
.frog body{background:#fffdf0;border-color:#f5dc91;color:#604924}
.frog header,.frog .meter div{background:linear-gradient(120deg,#ffe085,#fff5ce 60%,#dcebb7)}
.frog :is(button,input,strong,small,h4,em,i,.stats div,.shop span,.shop button,.tile+.tile button){color:#644c23;border-color:#e3cb84}
.frog :is(.tile,.tile+.tile,.stats,.faces button,.shop button,.plus,.close,.meter,.styles button){background:#fff1bb}
.frog :is(.wallet,button:hover,.styles button.chosen,.faces button:hover){background:#e4efc7;color:#465928}
.frog button.save{background:#627d38;color:white}
.styles button.frogPick svg{filter:none}
.pup body{background:#f6fbff;border-color:#c1daf5;color:#405e87}
.pup header,.pup .meter div{background:linear-gradient(115deg,#cde6ff,#eef7ff 60%,#ffeebd)}
.pup :is(button,input,strong,small,h4,em,i,.stats div,.shop span,.shop button,.tile+.tile button){color:#41658d;border-color:#bad6f2}
.pup :is(.tile,.tile+.tile,.stats,.faces button,.shop button,.plus,.close,.meter,.styles button){background:#e0f0ff}
.pup :is(.wallet,button:hover,.styles button.chosen,.faces button:hover){background:#fff2c7;color:#4c6890}
.pup .save{background:#527cad;color:white}
.styles button.pupPick svg{filter:none}
.milk body{background:#fffaf3;border-color:#eddcc8;color:#5f4233}
.milk header{background:linear-gradient(115deg,#ffe7cd,#fff6e9 60%,#ffeedb)}
.milk small{color:#96765f}
.milk button{background:#fffdf8}
.milk button:hover{background:#ffeedd;color:#9a5730}.milk button:active{background:#ffe2c9}
.milk .close,.milk .plus{color:#a4603a}
.milk .stats{background:#fbf2e6}.milk .stats div{color:#8c6c58}.milk .stats div+div{border-left-color:#eedcc8}
.milk strong{color:#6a4530}
.milk hr{border-top-color:#f0e2d2}
.milk i{color:#ba7a51}.milk em{color:#9c7c66}
.milk input{border-color:#ead6c1}.milk input:focus{outline-color:#f3c69b}
.milk .save{background:#f7cfa4;color:#6b3d1f}
.milk h4{color:#96755e}
.milk .tile{background:#fff3e3}.milk .tile+.tile{background:#fff0df}.milk .tile+.tile button{color:#a05d2f}
.milk .meter div{background:#e2a273}
.milk .wallet{background:#fff1d9;color:#7a4a20}
.milk .shop span{color:#a8622c}
.milk .styles button{border-color:#e2c9ab;background:#fffdf8;color:#6b4530}
.milk .styles button.milkPick.chosen{background:#ffe7cc;color:#6b3c1e}
.milk .faces button{background:#fff3e2}.milk .faces button:hover{background:#ffe0c4}
.milk .score{border-bottom-color:#e8d6c3}
.milk header{background:linear-gradient(115deg,#ffe3c3,#fff2de 60%,#ffe4df);border:1px solid #efd5bb}
.milk button,.milk input,.milk .shop button{color:#70453e}
.milk .shop button,.milk .plus,.milk .close{background:#ffe2d3}
.milk .save{background:#915c57;color:#fffaf0}
.milk .meter{background:#f4ddcc}
.milk .meter div{background:linear-gradient(90deg,#d89067,#e89391)}
.milk .tile,.milk .wallet,.milk .stats{border:1px solid #eed7c5}
.milk .faces button:hover,.milk .shop button:enabled:hover{background:#f9cfa8;color:#653932}
.styles button.milkPick svg{filter:none}
.styles button:not(.milkPick) #gaze{translate:0 0}
</style>
<header><svg viewBox="24 38 176 174"><g>\#(face)</svg><div><b id="name"></b><small id="kind"></small></div><button class="close" aria-label="关闭" onclick="send(-1)">×</button></header>
<main></main>
<script>
const s=\#(json), $=id=>document.getElementById(id),main=document.querySelector('main')
const send=(id,value='')=>webkit.messageHandlers.cat.postMessage({id,value})
$('name').textContent=s.name
$('kind').textContent=s.secret?(s.sheep?'绵绵心情':s.frog?'奶蛙心情':s.pup?'大耳狗心情':s.milk?'奶茶鼠心情':'小猫心情'):s.menu?'陪伴菜单':s.sheep?'美美绵绵 · 丁未迎春':s.frog?'奶蛙资料卡':s.pup?'大耳狗资料卡':s.milk?'奶茶鼠资料卡':'猫咪资料卡'
function update(work,c,d,money=s.balance,off=s.off){
 if($('balance')&&money!==undefined){
   $('balance').textContent=money
   if(money>s.balance)$('receipt').textContent='＋'+(money-s.balance)+' 枚已到账'
   s.balance=money
   document.querySelectorAll('.shop button').forEach((btn,i)=>btn.disabled=money<s.prices[i]||s.nap)
 }
 s.today=work;s.counts=[c,d];if(off!==undefined)s.off=off
 if($('today'))$('today').textContent=work
 if($('offIn'))$('offIn').textContent=s.off||''

 if($('c0'))[c,d].forEach((n,i)=>$('c'+i).textContent=n+' 次')
}
function row(icon,title,id,hint='',disabled=false){
 return '<button '+(disabled?'disabled':'')+' onclick="selectItem('+id+')"><i>'+icon+'</i>'+title+'<em>'+hint+'</em></button>'
}
let section=0
function notice(text){if($('notice'))$('notice').textContent=text}
function socialUpdate(scores,online,names,whacks){
 s.scores=scores;s.online=online;s.protectedNames=names;if(whacks)s.whacks=whacks
 if(section===-10)ranking()
 if(section===-11&&online&&$('notice')?.textContent==='正在连接中转…')notice('已连接 · 对方需要在线')
 if(section===-13&&$('local'))$('local').textContent=names.join('、');if(section===-13)notice('已添加 '+names.length+' 个名字 · '+(online?'已连接':'等待同步'))
}
let rankTab=0
function rankTabs(tab){
 return '<div class="tabs"><button class="'+(tab===0?'on':'')+'" onclick="ranking(0)">五子棋联网榜</button><button class="'+(tab===1?'on':'')+'" onclick="ranking(1)">狂扁小朋友</button></div>'
}
function ranking(tab=rankTab){
 rankTab=tab
 const head=row('‹','排行榜',-6,'返回')+rankTabs(tab)
 if(tab===1){
   const name=h=>h===s.handle?'我':(s.aliases[h]||h.slice(0,8))
   const rows=Object.entries(s.whacks||{}).filter(([k,n])=>k.length===24&&Number.isInteger(n)&&n>0).sort((a,b)=>b[1]-a[1]||a[0].localeCompare(b[0]))
   main.innerHTML=head+'<small>'+(s.online?'已连接':'本地缓存')+' · 谁打了谁的宠物 · 次数越多越靠前 · 前 100 名</small><div id="list"></div>'
   const list=$('list')
   rows.slice(0,100).forEach(([k,n],i)=>{
     const entry=document.createElement('div')
     entry.className='score'
     entry.textContent=(i+1)+'　'+name(k.slice(0,12))+' 狂扁 '+name(k.slice(12))+' 的宠物　　'+n+' 次'
     list.appendChild(entry)
   })
   return
 }
 const won=p=>p[1]||0,lost=p=>Math.min(0,p[3]||0),net=p=>won(p)+lost(p),mine=s.scores[s.handle]||[]
 const rows=Object.entries({...{[s.handle]:[0,0,0,0]},...s.scores}).sort((a,b)=>net(b[1])-net(a[1])||won(b[1])-won(a[1])||a[0].localeCompare(b[0]))
 main.innerHTML=head+'<small>'+(s.online?'已连接':'本地缓存')+' · 我的胜局 '+won(mine)+' · 我的负局 '+lost(mine)+' · 前 100 名'+'</small><div id="list"></div>'
 const list=$('list')
 rows.slice(0,100).forEach(([id,points],i)=>{
   const entry=document.createElement('div')
   entry.className='score'
   entry.textContent=(i+1)+'　'+(id===s.handle?'我 · ':'')+(s.aliases[id]||id.slice(0,8))+'　　 '+won(points)+' 胜 '+lost(points)+' 负'
   list.appendChild(entry)
 })
}
function markOutfit(){
 document.querySelectorAll('.closet button').forEach((btn,i)=>btn.setAttribute('aria-pressed',String(i===s.wear)))
}
function houseUpdate(model){
 s.house=model
 if(section===-11){const text=$('friend')?.value||'',focus=document.activeElement===$('friend');socialPage(-11);$('friend').value=text;if(focus)$('friend').focus()}
 else if(section===-16)socialPage(-16)
 else if(section===0&&s.menu&&!s.secret)render()
}
function contactRow(label,actions){
 const box=document.createElement('section'),title=document.createElement('b');box.className='houseContact';title.textContent=label;box.append(title)
 for(const [caption,action,id] of actions){const button=document.createElement('button');button.textContent=caption;button.onclick=()=>send(action,id);box.append(button)}
 main.append(box)
}
function socialPage(id){
 section=id
 if(id===-10||id===-14){section=-10;ranking(id===-14?1:rankTab);return}
 if(id===-11){
 main.innerHTML=row('‹','找好友',-6,'返回')+'<h4>我的宠物 ID</h4><div class="row"><input readonly id="mine"><button class="save" onclick="send(202)">复制</button></div><small>只分享给可信好友。首次添加需对方确认，之后可一键互访。</small><hr><div class="row"><input id="friend" maxlength="20" placeholder="输入好友宠物 ID"><button class="save" id="invite">添加</button></div><small id="notice"></small>'
 $('mine').value=s.id
 $('invite').onclick=()=>send(204,$('friend').value)
 notice(s.online?'已连接 · 对方需要在线':'正在连接中转…')
 const home=s.house||{},skins={jelly:'果冻猫',ink:'线条小猫',salary:'薪资猫',milk:'奶茶鼠',pup:'大耳狗',frog:'奶蛙',sheep:'美美绵绵'}
 for(const request of home.requests||[])contactRow(request.name+' 想成为好友',[['同意',682,request.id],['忽略',683,request.id]])
 main.insertAdjacentHTML('beforeend','<h4>我的好友</h4>')
 if(!home.friends?.length)contactRow('还没有好友，添加成功后会自动记在这里。',[])
 else main.insertAdjacentHTML('beforeend','<small>金币和好感为上次同步的记录。</small>')
 for(const friend of home.friends||[]){const here=home.guests.includes(friend.id),away=home.away?.id===friend.id;
   contactRow(friend.name+' · '+skins[friend.skin]+(here?' · 在我家':'')+' · 金币 '+friend.balance+' / 好感 '+friend.bond,[...(here?[['一起聊天',205,friend.id],['友好切磋',206,friend.id],['送 TA 回家',686,friend.id]]:[['邀请来我家',680,friend.id]]),...(away?[['回家',685,friend.id]]:[['去 TA 家',681,friend.id]])])}
 return
 }
 if(id===-16&&s.secret){main.innerHTML=row('‹','我家的大门',-6,'返回')+row('⌂',s.house?.open?'大门开着 · 点击关门':'大门关着 · 点击开门',687)+'<small>开门时，已确认的好友可直接邀请你或来做客。关门会送客并召回你的宠物。</small>';return}
 if(id===-12){
 main.innerHTML=row('‹','装扮',-6,(s.items.length-1)+' 件 · 点击试戴')+'<div class="closet"></div><small>再次邀请时，好友也能看到新造型。</small>'
 const grid=main.querySelector('.closet')
 const avatar=document.querySelector('header svg')
 s.items.forEach((title,i)=>{
   const button=document.createElement('button'),icon=avatar.cloneNode(true)
   icon.setAttribute('viewBox','12 18 200 200')
   icon.setAttribute('aria-hidden','true')
   const gear=icon.querySelector('#gear')
   Array.from(gear.children).forEach((item,j)=>{
     if(i===j+1)item.style.display='inline'
     else item.remove()
   })
   button.append(icon,title)
   button.onclick=()=>send(210+i)
   grid.append(button)
 })
 markOutfit()
 grid.children[s.wear]?.scrollIntoView({block:'nearest'})
 return
 }
 if(id===-13&&s.secret){
 main.innerHTML=row('‹','沙包反击名单',-6,'返回')+'<small>请勿使用敏感信息。</small><form class="row"><input id="shield" placeholder="输入名字" maxlength="8"><button class="save">添加</button></form><small id="notice"></small><h4>本机添加</h4><div id="local"></div>'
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
   '<hr><small>'+(s.sheep?'逗羊':s.frog?'逗蛙':s.pup?'逗狗':s.milk?'逗鼠':'逗猫')+' +1　猫条 +5　鲜花 +10</small><hr>'+row('⌂','我家的大门',-16,s.house?.open?'开着  ›':'关着  ›')+row('✧','沙包反击名单',-13,'管理  ›')
   return
 }
 if(!s.menu){
 main.innerHTML='<form class="row"><input id="edit" aria-label="猫咪名字"><button class="save">保存</button></form><h4>今日记录</h4><div class="row">'+['上厕所 +5','喝水 +2'].map((t,i)=>'<div class="tile"><div class="row">'+t+'<button aria-label="'+t+'加一次" class="plus" onclick="send('+(90+i)+')">+</button></div><b id="c'+i+'"></b></div>').join('')+'</div>'
 main.insertAdjacentHTML('beforeend','<section class="wallet"><div class="row">金币账户 <strong id="balance"></strong><small>每工作 1 分钟 +1</small></div><div class="shop">'+['取币逗猫','送鲜花','喂猫条'].map((label,i)=>'<button onclick="send('+(93+i)+')">'+label+'<span>◉ '+s.prices[i]+'</span></button>').join('')+'</div><div id="receipt">'+(s.nap?'猫咪睡着了，醒来再玩吧':'金币可跨天积攒')+'</div></section>')
 if(s.sheep){
   $('edit').setAttribute('aria-label','绵绵名字')
   document.querySelector('.shop button').firstChild.textContent='取币逗羊'
   document.querySelector('.shop button:last-child').firstChild.textContent='喂青草'
 }else if(s.frog){
   $('edit').setAttribute('aria-label','奶蛙名字')
   document.querySelector('.shop button').firstChild.textContent='取币逗蛙'
 }
 if(s.pup){
   $('edit').setAttribute('aria-label','大耳狗名字')
   document.querySelector('.shop button').firstChild.textContent='取币逗狗'
 }
 if(s.milk){
   $('edit').setAttribute('aria-label','奶茶鼠名字')
   document.querySelector('.shop button').firstChild.textContent='取币逗鼠'
 }
 $('edit').value=s.name
 document.querySelector('form').onsubmit=e=>{e.preventDefault();send(92,$('edit').value)}
 }else{
 main.innerHTML='<div class="stats"><div>今日工时<strong id="today"></strong></div><div>距下班<strong id="offIn"></strong></div></div>'+
 (s.house?.away?row('⌂','回家',685,s.house.away.confirmed?'正在做客':'正在出发')+(s.house.away.confirmed?row('☆','拳击对方宠物',684,'卡通切磋'): ''):'')+row(s.running?'Ⅱ':'▷',s.running?'暂停计时':'继续上班',1)+row('◎','跟随当前窗口',2,s.follow?'已开启':'已关闭')+
 '<hr>'+row('☾',s.nap?'熟睡中 · 连点三次唤醒':'趴着睡一会儿',4,'',s.nap)+row('◇','形象',-9,(s.salary?'薪资猫':s.ink?'线条小猫':s.sheep?'美美绵绵':s.frog?'奶蛙':s.pup?'大耳狗':s.milk?'奶茶鼠':'果冻猫')+'  ›')+row('✧','表情与动作',-8,'预览  ›',s.nap)+row('✉','来自远方的邮件',209,s.newMail?'新邮件  ›':'›')+
 '<hr>'+row('♡','希望主人健康',-15,'运动 / 喝水 / 护眼  ›')+
 '<hr>'+'<div class="quick">'+row('♕','排行榜',-10)+row('♡','找好友',-11)+row('⋈','装扮',-12)+'</div>'+row('●','小游戏',-7,'3 个游戏  ›')+row('♙','个人资料',8)+row('⟳','检查更新',208,'v'+s.releaseVersion)+row('◫',s.mini?'恢复猫咪':'最小化为图标',7)+row('↪','下班并退出',6)
 }
 update(s.today,...s.counts)
}
function selectItem(id){
 if(id===-15){main.innerHTML='<section id="page">'+row('‹','希望主人健康',-6,'返回')+'<hr>'+s.labels.map((t,i)=>row(['✧','♧','◉'][i],t+'提醒',-3-i,s.minutes[i]+' 分钟  ›')).join('')+'</section>';return}
 if(id<=-10)return socialPage(id)
 if(id===-9){
   const avatar=document.querySelector('header svg').outerHTML
   main.innerHTML=row('‹','选择形象',-6,'返回')+'<div class="styles">'+['果冻猫','线条小猫','薪资猫','奶茶鼠','大耳狗','奶蛙','美美绵绵'].map((name,i)=>{
     const chosen=(s.sheep?6:s.frog?5:s.pup?4:s.milk?3:s.salary?2:Number(s.ink))===i
     return '<button class="'+(['soft','ink','payPick','milkPick','pupPick','frogPick','sheepPick'][i])+(chosen?' chosen':'')+'" onclick="send('+(70+i)+')">'+avatar+(chosen?'✓ ':'')+name+'</button>'
   }).join('')+'</div><small>形象和卡片配色会一起切换</small>'
   return
 }
 if(id===-8){main.innerHTML='<section>'+row('‹','表情与动作',-6,'返回')+'<hr><div class="faces"><button onclick="selectItem(25)">来财来财 · 1 金币</button><button onclick="selectItem(26)">击破黑暗 · 1 金币</button><button onclick="selectItem(27)">一起来看流星雨 · 1 金币</button><button onclick="selectItem(28)">下雪了 · 1 金币</button><button onclick="selectItem(22)">轻敲屏幕</button><button onclick="selectItem(23)">敲碎屏幕</button>'+(s.milk?'':'<button onclick="selectItem(5)">摊成一团</button>')+[...new Set([...((s.salary||s.milk||s.pup||s.frog||s.sheep)?s.emotes.map((_,i)=>i).slice(41):[]),0,...s.favorites,...s.emotes.map((_,i)=>i)])].map(i=>'<button onclick="selectItem('+((s.emoteIDs[i]>100?400:100)+s.emoteIDs[i])+')">'+s.emotes[i]+'</button>').join('')+'</div></section>';return}
 if(id===-7){main.innerHTML='<section id="page">'+row('‹','小游戏',-6,'返回')+'<hr>'+row('●','五子棋',20,'单机 / 联网')+row('☆','工作受气包',21,'沙包 / 布偶')+row('💥','让人暴躁的工单',24,'联网')+'</section>';return}
 if(id===-6)return render()
 if(id>=0)return send(id)
 const i=-3-id,n=1000*(i+1)
 if(i<0||i>=s.labels.length)return
 main.innerHTML='<section id="page">'+row('‹',s.labels[i]+'提醒',-15,'返回')+'<hr>'+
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
        guard message.frameInfo.isMainFrame,let body=message.body as? [String:Any],let id=body["id"] as? Int else{return}
        if ((10...15).contains(id) || id==201) && (!moodMode || !card.isVisible) {return}
        let value=body["value"] as? String ?? ""
        switch id {
        case 201: community.add(value.trimmingCharacters(in:.whitespacesAndNewlines));return
        case 202:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(petID,forType:.string)
            community.notice("已复制宠物 ID");return
        case 204,680...687:
            guard card.isVisible, id != 687 || moodMode else{return}
            if let action=[204:"add",680:"invite",681:"visit",682:"accept",683:"decline",684:"punch",685:"return",686:"kick",687:"gate"][id]{house.run(action,["id":value])}
            return
        case 205,206: if let visit=visitors.all[value]{visit.spar=id==206;visit.next=0;card.close()};return
        case 210..<(210+accessories.count):
            outfit=id-210;defaults.set(outfit,forKey:"accessory")
            let apply="document.documentElement.dataset.wear='\(outfit)'"
            js(apply);view.evaluateJavaScript(apply+";s.wear=\(outfit);markOutfit()",completionHandler:nil);return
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
    if glass.isVisible {glass.dismiss()}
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
    guard !napping,emoteIDs.contains(id) else{return}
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
var nextFidget=Date.timeIntervalSinceReferenceDate+3
func behave(){
    if mini || profile.card.isVisible || glass.watching {return}
    guard !dragging,blockers.isEmpty,let f=NSScreen.main?.visibleFrame else{return}
    let mouse=NSEvent.mouseLocation, now=Date.timeIntervalSinceReferenceDate
    switch petIdle.poll(ProcessInfo.processInfo.systemUptime) {
    case .minimize: toggleMini();return
    case .reach:
        if !napping {performEmote(0);return}
    case .wait:break
    }
    if napping || now<recallUntil || now<loafUntil || now<emoteUntil {return}
    if !visitors.all.isEmpty {visitors.play(now);return}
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
    let shyAway=personality==1 && now-touched>=5
    func offerFidget(){
        guard hide==0,now>=nextFidget,now+1<nextGesture,hypot(target.x-panel.frame.minX,target.y-panel.frame.minY)<1 else{return}
        nextFidget=now+[11.0,15,22,13,24][personality]+Double.random(in:0...5)
        js("idleFidget(\(peek))")
    }
    if now+1<nextAction {offerFidget()}
    if !peek && now>=nextGesture && now>=nextAction {
        if shyAway && hypot(mouse.x-panel.frame.midX,mouse.y-panel.frame.minY-20)<135 {
            nextGesture=now+Double.random(in:14...22)
            js("peekGesture(1)")
            return
        }
        let intervals:[Double]=(frog || sheep) ? [8,18,16,10,24] : [10,24,21,12,32]
        nextGesture=now+intervals[personality]+Double.random(in:0...6)
        let id=idleFace(previousGesture)
        previousGesture=id
        hide=0
        nextAction=now+3.5
        emoteUntil=nextAction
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
        if r<0.55 {act("sleep",14000)} else if r<0.78 {offerFidget()} else {act(r<0.9 ? "rub":"yawn")}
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
    visitors.track()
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
    let timed:Bool
    func handshake(_ word:String)->String {timed ? word+"30":word}
    func acceptsMove(_ line:String)->Bool {
        if timed {return line.range(of:#"^(m\.[1-9][0-9]{0,7}\.[0-9]{1,3}\.[0-9]{1,3}|f\.[1-9][0-9]{0,7}\.[0-9]{1,3}|r\.[1-9][0-9]{0,7})$"#,options:.regularExpression) != nil}
        return Int(line).map{(-1...224).contains($0) && String($0)==line} ?? false
    }
    init(code:String,timed:Bool=false,emit:@escaping(String)->Void){
        self.timed=timed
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
            if self.subscribed {self.publish(self.ready ? "ping":self.handshake(self.peer.isEmpty ? "hello":"pair"))}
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
                if let sharedFeed {sharedFeed("ready","")} else {publish(handshake("hello"))}
            case 48,49:
                if let sharedFeed {
                    guard body.count>=2 else{continue}
                    let n=Int(body[0])*256+Int(body[1])
                    guard n>prefix.utf8.count,n+2<=body.count else{continue}
                    let route=String(decoding:body[2..<(n+2)],as:UTF8.self)
                    guard route.hasPrefix(prefix) else{continue}
                    let path=String(route.dropFirst(prefix.count))
                    if type==49 && !path.hasPrefix("rank/") && !path.hasPrefix("loss/") && !path.hasPrefix("shield/") && !path.hasPrefix("whack/"){continue}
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
        if ["hello","hello30"].contains(value) && peer.isEmpty && parts[1].isEmpty {
            peer=other;lastSeen=Date()
            if value != handshake("hello"){publish("rules");emit("rules");stop();return}
            publish(handshake("pair"));return
        }
        guard parts[1]==identity,peer==other || (peer.isEmpty && ["pair","pair30","rules"].contains(value)) else{return}
        peer=other;lastSeen=Date()
        if !ready && (value=="rules" || (["pair","pair30"].contains(value) && value != handshake("pair"))){if value != "rules"{publish("rules")};emit("rules");stop();return}
        if value==handshake("pair") {publish(handshake("ok"))}
        if !ready && (value==handshake("pair") || value==handshake("ok")) {
            ready=true;emit(handshake(identity<peer ? "black":"white"));return
        }
        guard ready else{return}
        if value=="bye" {fail();return}
        let fields=value.components(separatedBy:":")
        guard fields.count==2,let seq=Int(fields[0]),acceptsMove(fields[1]) else{return}
        if seq<=received{return}
        guard seq==received+1 else{fail();return}
        received=seq;emit(fields[1])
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
    let sheep:Bool?
    let frog:Bool?
    let pup:Bool?
    let milk:Bool?
    let ink:Bool
    let wear:Int
    let newWear:Int?
    var appearance:Int {newWear ?? wear}
    let mood:Int
    let nonce:String
    let balance:Int?
    let bond:Int?
}
struct Complaint:Codable {
    let handle:String
    let name:String
    let count:Int
}


let petID:String={
    if let existing=defaults.string(forKey:"cloudID"){return existing}
    let id=String(UUID().uuidString.replacingOccurrences(of:"-",with:"").prefix(20))
    defaults.set(id,forKey:"cloudID")
    return id
}()

// A whacked guest tells its own owner through an encrypted one-way note.
func sealComplaint(_ note:Complaint,_ code:String)->String? {
    let key=SymmetricKey(data:SHA256.hash(data:Data(("complain."+code).utf8)))
    return (try? AES.GCM.seal(Data(encoded(note).utf8),using:key))?.combined?.base64EncodedString()
}
func openComplaint(_ text:String,_ code:String)->Complaint? {
    let key=SymmetricKey(data:SHA256.hash(data:Data(("complain."+code).utf8)))
    guard let bytes=Data(base64Encoded:text),let box=try? AES.GCM.SealedBox(combined:bytes),
          let data=try? AES.GCM.open(box,using:key),
          let note=try? JSONDecoder().decode(Complaint.self,from:data),
          !note.name.isEmpty,note.name.count<=12,(1...999999).contains(note.count),
          note.handle.count==12,note.handle.utf8.allSatisfy({(48...57).contains($0)||(65...70).contains($0)}) else{return nil}
    return note
}
final class Community {
    var bus:PawRoom?
    var protected=Set(defaults.stringArray(forKey:"counterHashes") ?? [])
    var localNames=defaults.stringArray(forKey:"counterLocal") ?? []
    var wins=defaults.dictionary(forKey:"fiveStandings") as? [String:[Int]] ?? [:]
    let handle=String(digest("score."+petID).prefix(12)).uppercased()
    static func tally(_ score:[Int])->[Int] {
        [score.count>0 ? score[0]:0,score.count>1 ? score[1]:0,score.count>2 ? score[2]:0,score.count>3 ? score[3]:0]
    }
    func ownScore()->[Int] {Community.tally(wins[handle] ?? [])}
    var aliases=defaults.dictionary(forKey:"friendAliases") as? [String:String] ?? [:]
    var whacks=defaults.dictionary(forKey:"whackBoard") as? [String:Int] ?? [:]
    var online:Bool {bus?.subscribed==true && bus?.stopped==false}
    var syncTimer:Timer?
    func start(){
        let client=PawRoom(code:"social-transport"){[weak self] _ in
            house.run("online",["value":false]);self?.refresh()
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
        guard let stored=wins[handle] else{return}
        let w=Community.tally(stored)
        post("rank/"+handle,"\(w[0]),\(w[1])",keep:true)
        post("loss/"+handle,"\(w[2]),\(w[3])",keep:true)
    }
    func sendWhacks(){
        for (key,n) in whacks where key.count==24 && key.hasPrefix(handle) {post("whack/"+key,"\(n)",keep:true)}
    }
    func complain(to id:String,count:Int){
        guard online,id.range(of:"^[A-F0-9]{20}$",options:.regularExpression) != nil else{return}
        let note=Complaint(handle:handle,name:petName,count:max(1,min(999999,count)))
        if let data=sealComplaint(note,id){post("complain/"+digest("find."+id),data)}
    }
    func whack(_ victim:String){
        let target=victim.uppercased()
        guard target.count==12,target != handle,target.utf8.allSatisfy({(48...57).contains($0)||(65...70).contains($0)}) else{return}
        let key=handle+target
        let count=min(999999,(whacks[key] ?? 0)+1)
        whacks[key]=count
        defaults.set(whacks,forKey:"whackBoard")
        post("whack/"+key,"\(count)",keep:true)
        refresh()
    }
    func scheduleSync(){
        syncTimer?.invalidate()
        syncTimer=Timer.scheduledTimer(withTimeInterval:90,repeats:true){[weak self] _ in
            guard let self,self.online else{return}
            self.sendScore();self.sendWhacks()
        }
    }
    func award(_ index:Int,loss:Bool=false){
        var score=ownScore()
        let slot=loss ? index+2:index
        score[slot]+=loss ? -1:1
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
            house.run("online",["value":blockers.isEmpty])
            sendScore();sendWhacks();scheduleSync()
            for name in localNames.prefix(100){post("shield/"+shieldHash(name),"1",keep:true)}
            refresh();return
        }
        let pair=path.split(separator:"/")
        guard pair.count==2 else{return}
        let id=String(pair[1])
        guard id.utf8.allSatisfy({(48...57).contains($0)||(65...70).contains($0)||(97...102).contains($0)}) else{return}
        switch pair[0]{
        case "home","door":
            if id.count==64 {house.run("packet",["route":path,"cipher":value])}
        case "shield":
            if id.count==64 && value=="1"{protect(id)}
        case "rank":
            let parts=value.components(separatedBy:",")
            guard id.count==12,id != handle,parts.count==2,let a=Int(parts[0]),let b=Int(parts[1]),
                  (0...999999).contains(a),(0...999999).contains(b),wins.count<5000 || wins[id] != nil else{return}
            var old=Community.tally(wins[id] ?? []),new=old
            new[0]=max(a,old[0]);new[1]=max(b,old[1])
            if old != new {wins[id]=new;defaults.set(wins,forKey:"fiveStandings");refresh()}
        case "loss":
            let parts=value.components(separatedBy:",")
            guard id.count==12,id != handle,parts.count==2,let a=Int(parts[0]),let b=Int(parts[1]),
                  (-999999...0).contains(a),(-999999...0).contains(b),wins.count<5000 || wins[id] != nil else{return}
            var old=Community.tally(wins[id] ?? []),new=old
            new[2]=min(a,old[2]);new[3]=min(b,old[3])
            if old != new {wins[id]=new;defaults.set(wins,forKey:"fiveStandings");refresh()}
        case "whack":
            guard id.count==24,let n=Int(value),(1...999999).contains(n),whacks.count<5000 || whacks[id] != nil else{return}
            let attacker=String(id.prefix(12)),victim=String(id.suffix(12))
            guard attacker != victim,attacker.utf8.allSatisfy({(48...57).contains($0)||(65...70).contains($0)}),victim.utf8.allSatisfy({(48...57).contains($0)||(65...70).contains($0)}) else{return}
            if (whacks[id] ?? 0) < n {whacks[id]=n;defaults.set(whacks,forKey:"whackBoard");refresh()}
        case "complain":
            guard id==digest("find."+petID),let note=openComplaint(value,petID) else{return}
            if aliases[note.handle]==nil {aliases[note.handle]=note.name;defaults.set(aliases,forKey:"friendAliases")}
            let text="主人！\(note.name) 刚才狂扁了我 \(note.count) 下，快替我出气！"
            interacted()
            named("say(\(encoded(text)),5500)")
            refresh()
        default:break
        }
    }
    func notice(_ msg:String){profile.view.evaluateJavaScript("notice("+encoded(msg)+")",completionHandler:nil)}
    func refresh(){
        if profile.card.isVisible {profile.view.evaluateJavaScript("socialUpdate(\(encoded(wins)),\(online),\(encoded(localNames)),\(encoded(whacks)))",completionHandler:nil)}
    }
}
let community=Community()

final class HouseController {
    let context=JSContext()!
    private var engine:JSValue?
    var state:[String:Any]=["friends":[],"requests":[],"guests":[],"open":false]
    init(){
        let stored=defaults.data(forKey:"house.identity").flatMap{try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation:$0)}
        let identity=stored ?? Curve25519.KeyAgreement.PrivateKey()
        if stored==nil {defaults.set(identity.rawRepresentation,forKey:"house.identity")}
        let agree:@convention(block)(String)->String={other in
            guard let bytes=Data(base64Encoded:other),let publicKey=try? Curve25519.KeyAgreement.PublicKey(rawRepresentation:bytes),
                  let secret=try? identity.sharedSecretFromKeyAgreement(with:publicKey) else{return ""}
            return secret.hkdfDerivedSymmetricKey(using:SHA256.self,salt:Data("CloudPaw/Home/v1".utf8),sharedInfo:Data("door".utf8),outputByteCount:32).withUnsafeBytes{Data($0).base64EncodedString()}
        }
        func boxKey(_ seed:String)->SymmetricKey {SymmetricKey(data:SHA256.hash(data:Data(("home.box.v1."+seed).utf8)))}
        let seal:@convention(block)(String,String)->String={seed,text in (try? AES.GCM.seal(Data(text.utf8),using:boxKey(seed)).combined)?.base64EncodedString() ?? ""}
        let open:@convention(block)(String,String)->String={seed,text in
            guard let bytes=Data(base64Encoded:text),let box=try? AES.GCM.SealedBox(combined:bytes),let plain=try? AES.GCM.open(box,using:boxKey(seed)) else{return ""};return String(decoding:plain,as:UTF8.self)
        }
        let hash:@convention(block)(String)->String={digest($0)},uuid:@convention(block)()->String={UUID().uuidString}
        context.setObject(agree,forKeyedSubscript:"agree" as NSString);context.setObject(seal,forKeyedSubscript:"seal" as NSString);context.setObject(open,forKeyedSubscript:"unbox" as NSString)
        context.setObject(hash,forKeyedSubscript:"hash" as NSString);context.setObject(uuid,forKeyedSubscript:"uuid" as NSString)
        let folder=PetMail.folder.deletingLastPathComponent().appendingPathComponent("Home/house.js")
        guard let logic=try? String(contentsOf:folder,encoding:.utf8) else{return}
        context.evaluateScript(logic)
        let config:[String:Any]=["id":petID,"pub":identity.publicKey.rawRepresentation.base64EncodedString(),"wears":accessories.count,
            "open":defaults.object(forKey:"house.open") as? Bool ?? !defaults.bool(forKey:"hideFromFriends"),"friends":defaults.array(forKey:"house.friends") ?? []]
        if let api=context.evaluateScript("({agree,seal,open:unbox,hash,uuid})"){engine=context.objectForKeyedSubscript("createPetHouse")?.call(withArguments:[config,api])}
    }
    func run(_ type:String,_ fields:[String:Any]=[:]){
        var event=fields;event["type"]=type;event["now"]=Date().timeIntervalSince1970*1000
        event["pet"]=["name":petName,"skin":PetMail.theme,"wear":outfit,"mood":personality,"handle":community.handle,"balance":wallet.balance,"bond":wallet.bond] as [String:Any]
        guard let result=engine?.call(withArguments:[event])?.toDictionary() else{return}
        if let update=result["state"] as? [String:Any]{state=update
            if profile.card.isVisible,let json=try? JSONSerialization.data(withJSONObject:update){profile.view.callAsyncJavaScript("houseUpdate(JSON.parse(model))",arguments:["model":String(decoding:json,as:UTF8.self)],in:nil,in:.page,completionHandler:nil)}
        }
        for action in result["actions"] as? [[String:Any]] ?? [] {
            let id=action["id"] as? String ?? "",text=action["text"] as? String ?? ""
            switch action["type"] as? String {
            case "send":if let route=action["route"] as? String,let cipher=action["cipher"] as? String {community.post(route,cipher)}
            case "save":if let friends=action["friends"] as? [[String:Any]] {defaults.set(friends,forKey:"house.friends");for friend in friends {if let pet=friend["pet"] as? [String:Any],let handle=pet["handle"] as? String,let name=pet["name"] as? String{community.aliases[handle]=name}};defaults.set(community.aliases,forKey:"friendAliases")}
            case "gate":if let open=action["open"] as? Bool {defaults.set(open,forKey:"house.open");defaults.set(!open,forKey:"hideFromFriends")}
            case "arrive":if let pet=action["pet"] as? [String:Any]{visitors.arrive(id,pet)}
            case "remove":visitors.remove(id)
            case "box":visitors.box(id)
            case "swing":js("housePunch(1)")
            case "credit":if let handle=action["handle"] as? String {community.whack(handle)}
            case "say":named("say("+encoded(text)+",3200)")
            case "notice":community.notice(text)
            default:break
            }
        }
    }
}
let house=HouseController()

final class GuestInfo {
    let panel=NSPanel(contentRect:NSMakeRect(0,0,210,96),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let box=NSView(frame:NSMakeRect(0,0,210,96))
    let label=NSTextField(wrappingLabelWithString:"")
    var hideWork:DispatchWorkItem?
    init(){
        panel.isOpaque=false;panel.backgroundColor = .clear;panel.hasShadow=true
        panel.level = .floating;panel.ignoresMouseEvents=true;panel.hidesOnDeactivate=false
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
        box.wantsLayer=true
        box.layer?.cornerRadius=16
        box.layer?.borderWidth=1
        label.frame=NSMakeRect(14,10,182,76)
        label.isSelectable=false;label.drawsBackground=false;label.isBordered=false
        label.maximumNumberOfLines=4
        box.addSubview(label)
        panel.contentView=box
    }
    func origin(_ frame:NSRect,_ visible:NSRect)->NSPoint {
        let x=min(visible.maxX-216,max(visible.minX+6,frame.midX-105))
        let y=frame.maxY+102<=visible.maxY ? frame.maxY+6 : max(visible.minY+6,frame.minY-102)
        return NSPoint(x:x,y:y)
    }
    func show(_ pet:Visitor,near frame:NSRect,visible:NSRect){
        let inkStyle=pet.ink,milkStyle=pet.milk ?? false
        box.layer?.backgroundColor=(inkStyle ? NSColor(calibratedWhite:0.09,alpha:0.96) : milkStyle ? NSColor(calibratedRed:1,green:0.97,blue:0.91,alpha:0.98) : NSColor(calibratedWhite:1,alpha:0.97)).cgColor
        box.layer?.borderColor=(inkStyle ? NSColor(calibratedWhite:0.35,alpha:1) : milkStyle ? NSColor(calibratedRed:0.57,green:0.36,blue:0.34,alpha:0.55) : NSColor(calibratedRed:0.94,green:0.87,blue:0.9,alpha:1)).cgColor
        let color:NSColor=inkStyle ? .white : milkStyle ? NSColor(calibratedRed:0.42,green:0.27,blue:0.2,alpha:1) : NSColor(calibratedRed:0.25,green:0.2,blue:0.26,alpha:1)
        let text=NSMutableAttributedString(string:pet.name+"\n",attributes:[.font:NSFont.systemFont(ofSize:14,weight:.semibold),.foregroundColor:color])
        let coins=pet.balance.map{String($0)+" 枚"} ?? "未同步"
        let bond=pet.bond.map{String($0)} ?? "未同步"
        text.append(NSAttributedString(string:"金币：\(coins)\n好感值：\(bond)",attributes:[.font:NSFont.systemFont(ofSize:12.5,weight:.medium),.foregroundColor:color]))
        label.attributedStringValue=text
        panel.setFrameOrigin(origin(frame,visible))
        panel.orderFrontRegardless()
        hideWork?.cancel()
        let work=DispatchWorkItem{[weak self] in self?.panel.orderOut(nil)}
        hideWork=work
        DispatchQueue.main.asyncAfter(deadline:.now()+6,execute:work)
    }
    func follow(near frame:NSRect,visible:NSRect){guard panel.isVisible else{return};panel.setFrameOrigin(origin(frame,visible))}
    func close(){hideWork?.cancel();panel.orderOut(nil)}
}

final class VisitTouch:NSView {
    var onDown:((Double)->Void)?
    var onRight:(()->Void)?
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func mouseDown(with event:NSEvent){onDown?(event.timestamp)}
    override func rightMouseDown(with event:NSEvent){onRight?()}
}

final class Visit:NSObject,WKNavigationDelegate {
    let panel=NSPanel(contentRect:NSMakeRect(0,0,224,222),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let page=WKWebView()
    let touch=VisitTouch()
    let info=GuestInfo()
    var guest:Visitor?
    var guestHandle=""
    var guestID=""
    var tracking=false
    var hits=0
    var series=TapSeries()
    var lastTell=0.0
    var spar=false,turn=0
    var next=0.0
    override init(){
        super.init()
        panel.isOpaque=false;panel.backgroundColor = .clear;panel.hasShadow=false
        panel.level = .floating;panel.ignoresMouseEvents=true;panel.hidesOnDeactivate=false
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
        page.setValue(false,forKey:"drawsBackground");panel.contentView=page;page.navigationDelegate=self
        touch.frame=page.bounds;touch.autoresizingMask=[.width,.height]
        touch.onDown={[weak self] time in self?.clicked(time)}
        touch.onRight={[weak self] in self?.menu()}
        page.addSubview(touch)
    }
    func arrive(_ pet:Visitor,handle:String="",id:String=""){
        interacted()
        info.close()
        guest=pet;guestHandle=handle;guestID=id;hits=0;turn=0;spar=false;series=TapSeries();lastTell=0
        next=Date.timeIntervalSinceReferenceDate+1
        panel.ignoresMouseEvents=true
        if mini {toggleMini()}
        let html=themed(petHTML,style:pet.ink,pay:pet.salary ?? false,milkMouse:pet.milk ?? false,puppy:pet.pup ?? false,amphibian:pet.frog ?? false,lamb:pet.sheep ?? false,wear:pet.appearance)
        page.loadHTMLString(html,baseURL:nil)
        place()
    }
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){
        guard let guest else{return};page.evaluateJavaScript("window.petName="+encoded(guest.name),completionHandler:nil)
        if !visitors.scene.isEmpty {visitors.reactOne(guestID)}
    }
    func leave(){info.close();guest=nil;guestHandle="";guestID="";hits=0;panel.ignoresMouseEvents=true;panel.orderOut(nil);nextAction=Date.timeIntervalSinceReferenceDate+2}
    func track(){
        guard guest != nil,panel.isVisible else{panel.ignoresMouseEvents=true;return}
        guard !tracking else{return};tracking=true
        let p=panel.mouseLocationOutsideOfEventStream
        page.evaluateJavaScript("frame(\(p.x),\(222-p.y),false,0,false,false,0,0,0,0)"){[weak self] value,_ in
            guard let self else{return};self.tracking=false;guard self.guest != nil else{return}
            self.panel.ignoresMouseEvents = value as? Bool != true
        }
    }
    func clicked(_ time:Double){
        guard guest != nil,panel.isVisible else{return}
        if series.tap(time)==1 {showInfo()} else {whack()}
    }
    func showInfo(){
        guard let pet=guest,panel.isVisible,let f=panel.screen?.visibleFrame else{return}
        info.show(pet,near:panel.frame,visible:f)
    }
    func menu(){
        guard guest != nil,panel.isVisible else{return}
        let m=NSMenu();m.autoenablesItems=false
        let entries:[(String,Selector)]=[("查看金币与好感值",#selector(menuInfo)),("痛扁一顿",#selector(menuBeat)),("回家 · 送 TA 回去",#selector(menuKick))]
        for (title,action) in entries {
            let item=NSMenuItem(title:title,action:action,keyEquivalent:"")
            item.target=self;m.addItem(item)
            if title=="痛扁一顿"{m.addItem(.separator())}
        }
        m.popUp(positioning:nil,at:NSEvent.mouseLocation,in:nil)
    }
    @objc func menuInfo(){showInfo()}
    @objc func menuBeat(){whack()}
    @objc func menuKick(){kick()}
    func kick(){
        guard let pet=guest,panel.isVisible else{return}
        interacted()
        let text="把 \(pet.name) 踢回家啦～"
        house.run("kick",["id":guestID])
        named("say(\(encoded(text)),2400)")
    }
    func whack(){
        guard let pet=guest,panel.isVisible else{return}
        interacted()
        info.close()
        hits+=1
        let dir=panel.frame.midX>cloudPawWindow.frame.midX ? 1:-1
        let lines=["哎哟！别打头……","痛痛痛！我错了！","呜……我要告诉主人听！","轻一点啦！","主人救命，我被狂扁了！"]
        let line=lines[(hits-1)%lines.count]
        page.evaluateJavaScript("knockFace(true,\(dir));if(!isPup())expression(8);(function(){const old=window.petName;window.petName=\(encoded(pet.name));say(\(encoded(line)),1500);window.petName=old})()",completionHandler:nil)
        community.whack(guestHandle)
        let now=Date.timeIntervalSinceReferenceDate
        if hits==1 || now-lastTell>=1.2 {lastTell=now;community.complain(to:guestID,count:hits)}
        next=now+1.3
    }
    var position=NSPoint.zero,boxingUntil=0.0
    func place(){
        guard guest != nil else{return}
        guard !mini,let f=cloudPawWindow.screen?.visibleFrame else{info.close();panel.orderOut(nil);return}
        if panel.frame.origin != position {panel.setFrameOrigin(position)}
        if !panel.isVisible {panel.orderFrontRegardless()}
        info.follow(near:panel.frame,visible:f)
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
final class GuestHouse {
    var all=[String:Visit](),order=[String](),nextChat=0.0,round=0,scene=""
    func arrive(_ id:String,_ snap:[String:Any]){
        guard blockers.isEmpty else{return}
        guard all[id]==nil,all.count<6,let skin=snap["skin"] as? String,let name=snap["name"] as? String,let handle=snap["handle"] as? String else{return}
        let visitor=Visitor(name:name,salary:skin=="salary",sheep:skin=="sheep",frog:skin=="frog",pup:skin=="pup",milk:skin=="milk",ink:skin=="ink",wear:snap["wear"] as? Int ?? 0,newWear:nil,mood:snap["mood"] as? Int ?? 0,nonce:"",balance:snap["balance"] as? Int,bond:snap["bond"] as? Int)
        let seat=Visit();all[id]=seat;order.append(id);seat.position=cloudPawWindow.frame.origin;seat.arrive(visitor,handle:handle,id:id);track()
    }
    func remove(_ id:String){all.removeValue(forKey:id)?.leave();order.removeAll{$0==id}}
    func track(){
        guard !order.isEmpty,let screen=cloudPawWindow.screen else{return}
        let area=screen.visibleFrame,home=cloudPawWindow.frame,now=Date.timeIntervalSinceReferenceDate
        let step=min(132,max(80,(area.width-224)/3)),rise=min(125,max(80,(area.height-222)/2))
        var used=[home.origin]
        for id in order {guard let seat=all[id] else{continue};var point=home.origin
            let direction:CGFloat=home.midX>area.midX ? -1:1,vertical:CGFloat=home.midY>area.midY ? -1:1
            search:for row in [0,1,-1,2,-2,3,-3] {for column in [0,1,-1,2,-2,3,-3,4,-4,5,-5,6,-6] {
                let candidate=NSPoint(x:max(area.minX,min(area.maxX-224,home.minX+CGFloat(column)*step*direction)),y:max(area.minY,min(area.maxY-222,home.minY+CGFloat(row)*rise*vertical)))
                if used.allSatisfy({hypot($0.x-candidate.x,$0.y-candidate.y)>72}){point=candidate;break search}
            }}
            used.append(point);seat.position=now<seat.boxingUntil ? NSPoint(x:home.minX+direction*69,y:home.minY):point;seat.place();seat.track()
        }
    }
    func play(_ now:Double){guard scene.isEmpty,now>=nextChat,!order.isEmpty else{return};nextChat=now+2;round=(round+1)%order.count;all[order[round]]?.play(now)}
    func box(_ id:String){guard let seat=all[id] else{return};seat.boxingUntil=Date.timeIntervalSinceReferenceDate+0.65;track();let dir=seat.panel.frame.midX>cloudPawWindow.frame.midX ? -1:1
        seat.page.evaluateJavaScript("housePunch(\(dir))",completionHandler:nil);js("housePunch(\(dir),true)")
    }
    func reactOne(_ id:String){guard let slot=order.firstIndex(of:id),let seat=all[id],!scene.isEmpty else{return};let dir=seat.panel.frame.midX<cloudPawWindow.frame.midX ? 1:-1
        seat.page.evaluateJavaScript("houseScene(\(encoded(scene)),\(slot),\(dir))",completionHandler:nil)
    }
    func react(_ effect:String){scene=effect;order.forEach(reactOne);if !order.isEmpty && ["coins","shatter"].contains(effect){named("houseScene(\(encoded(effect)),1,-1)")}}
    func endScene(){guard !scene.isEmpty else{return};scene="";for seat in all.values {seat.page.evaluateJavaScript("endSkyWatch()",completionHandler:nil)}}
}
let visitors=GuestHouse()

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
.milk body{background:#fff8ef;color:#5f4132}
.milk button,.milk input{border-color:#e8d2b8;background:#fffdf8}
.milk button:hover,.milk button.on{background:#ffe4c9;border-color:#e0aa7c;color:#8b4a26}
.milk section{background:radial-gradient(#e8d2bb 1px,transparent 1px) 0 0/14px 14px,#fff0dc;border-color:#ecd2b4}
.milk header h1{color:#7a4a2c}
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
    var pulse:Timer?
    func stopPulse(){pulse?.invalidate();pulse=nil}
    func leave(){stopPulse();room?.stop();room=nil}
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
    func windowWillClose(_ notification:Notification){leave();page.loadHTMLString("",baseURL:nil)}
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard message.frameInfo.isMainFrame,let text=message.body as? String else{return}
        if text=="clock:off" {stopPulse();return}
        if text=="clock:on" {
            guard room?.ready==true,room?.timed==true,pulse==nil else{return}
            let timer=Timer(timeInterval:0.25,repeats:true){[weak self] _ in self?.page.evaluateJavaScript("clockTick()",completionHandler:nil)}
            pulse=timer;RunLoop.main.add(timer,forMode:.common);return
        }
        if text=="clock:warn" {if room?.ready==true && room?.timed==true {named("say('五子棋快落子啦，剩余不超过 15 秒～',3000)")};return}
        if text=="netWin" {if room?.ready==true {community.award(1)};return}
        if text=="netLose" {if room?.ready==true {community.award(1,loss:true)};return}
        if text.hasPrefix("copy:"){
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(String(text.dropFirst(5)),forType:.string)
            page.evaluateJavaScript("copied()",completionHandler:nil);return
        }
        if text.hasPrefix("excel:"){defaults.set(text=="excel:1",forKey:"fiveExcel");return}
        if text=="leave" {leave();return}
        if text.hasPrefix("join:") || text.hasPrefix("join30:"){
            let timed=text.hasPrefix("join30:"),code=String(text.dropFirst(timed ? 7:5))
            guard code.range(of:"^[A-Z0-9]{4,12}$",options:.regularExpression) != nil else{return}
            leave()
            let next=PawRoom(code:code,timed:timed){ [weak self] event in
                if ["lost","failed","rules"].contains(event){self?.stopPulse()}
                self?.page.evaluateJavaScript("receive("+encoded(event)+")",completionHandler:nil)
            }
            room=next;next.start()
        } else if let room,room.ready,room.acceptsMove(text) {room.send(text)}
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
#side{font:600 12px system-ui;padding:5px 10px;border-radius:999px;background:#fff;border:1px solid #eadbe2;color:#8c4667;white-space:nowrap}
#side.b{background:#2b2530;border-color:#2b2530;color:#fff}
#side.w{background:#fff;border-color:#b9aaa4;color:#423342}
#board{margin:auto;width:min(92vw,calc(100vh - 160px));aspect-ratio:1;display:grid;grid-template-columns:repeat(15,1fr);position:relative;background:#f7dfbf;border-radius:15px;box-shadow:inset 0 0 0 1px #e4c198,0 5px 14px #96604c12}
.lan #board{width:min(92vw,calc(100vh - 248px))}
#rules{min-height:28px;display:flex;align-items:center;justify-content:center;gap:12px;flex-wrap:wrap}#rules[hidden]{display:none}#rules input{vertical-align:middle}#clock{font-variant-numeric:tabular-nums}#clock.urgent{font-weight:700;text-decoration:underline}
#sheet{display:contents}
#cols,#rows{display:none}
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
.milk body{background:#fff9f0;color:#5f4233}
.milk button,.milk input{border-color:#e8d0b4;background:#fffdf8;color:#5f4233}
.milk button:hover,.milk .on{background:#ffe6cf;border-color:#e2a97e;color:#8a4b2c}
.milk #msg,.milk footer span{color:#a0643c}
.milk #board{background:#fbe3c2;box-shadow:inset 0 0 0 1px #e8c79c,0 5px 14px #96604c12}
.milk #board .last:before{background:#e8894c}
.milk #board .win:after{outline-color:#d97a3c}
body.excel{background:#f6f8fa;color:#1f2933}
.excel #msg,.excel footer span{color:#44515e}
.excel #side{background:#fff;border-color:#b5bec8;color:#1f2933}
.excel #side.b{background:#217346;border-color:#217346;color:#fff}
.excel button,.excel input{border-color:#b5bec8;border-radius:5px;background:#fff;color:#1f2933}
.excel button:hover,.excel .on{background:#e6f4ea;border-color:#217346;color:#17603a}
.excel #sheet{display:grid;grid-template-columns:22px 1fr;grid-template-rows:22px 1fr;width:min(92vw,calc(100vh - 160px));aspect-ratio:1;margin:auto;background:#eef1f4;border:1px solid #b5bec8;border-radius:4px;box-shadow:0 5px 14px #96604c12;overflow:hidden}
.lan.excel #sheet{width:min(92vw,calc(100vh - 248px))}
.excel #sheet:before{content:'';grid-column:1;grid-row:1;background:linear-gradient(to bottom right,transparent 46%,#8d99a6 46% 54%,transparent 54%),#eef1f4;border-right:1px solid #b5bec8;border-bottom:1px solid #b5bec8}
.excel #cols{display:grid;grid-column:2;grid-row:1;grid-template-columns:repeat(15,1fr);background:#eef1f4}
.excel #rows{display:grid;grid-column:1;grid-row:2;grid-template-rows:repeat(15,1fr);background:#eef1f4}
.excel #cols span,.excel #rows span{display:flex;align-items:center;justify-content:center;font:10px system-ui;color:#4f5b67;min-height:0;min-width:0;overflow:hidden}
.excel #cols span{border-right:1px solid #cfd6dd;border-bottom:1px solid #b5bec8}
.excel #rows span{border-bottom:1px solid #cfd6dd;border-right:1px solid #b5bec8}
.excel #cols span:last-child,.excel #rows span:last-child{border-right:0;border-bottom:0}
.excel #board{width:100%;height:100%;margin:0;border-radius:0;box-shadow:none;border:0;background:#fff}
.excel #board:before{display:none}
.excel #board button{border-radius:0;background:#fff;border-right:1px solid #cfd6dd;border-bottom:1px solid #cfd6dd}
.excel #board button:nth-child(15n){border-right:0}
.excel #board button:nth-child(n+211){border-bottom:0}
.excel #board button:after{inset:9%}
.excel #board .star:before,.excel #board .last:before{display:none}
.excel #board .last{box-shadow:inset 0 0 0 2px #217346}
.excel #board .win:after{outline:2px solid #217346}
.excel #board button:not(.b):not(.w):hover{background:#e6f4ea}
.excel #board button:not(.b):not(.w):hover:after{background:transparent}
</style>
<header><b>五子棋</b><span id="side"></span><button id="solo" class="on">单机</button><button id="net">联网</button></header>
<form hidden><input placeholder="房间码 · 建议 10–12 位随机字母数字" maxlength="12" autocomplete="off" aria-label="房间码"><button id="invite" type="button">复制邀请信息</button><button id="join">配对</button></form>
<div id="rules" hidden><label title="双方选择相同规则；剩余 15 秒提醒一次，超时判负"><input id="timed" type="checkbox"> 每手限时 30 秒</label><span id="clock"></span></div>
<div id="msg" role="status"></div><div id="sheet"><div id="cols"></div><div id="rows"></div><div id="board"></div></div>
<footer><span id="count"></span><button id="undo">悔棋</button><button id="again">重新开始</button><button id="look" type="button">Excel 棋盘</button></footer>
<script>
const $=id=>document.getElementById(id),send=v=>webkit.messageHandlers.five.postMessage(String(v))
const form=document.querySelector('form'),code=document.querySelector('input')
const cells=Array.from({length:225},(_,i)=>{
 const c=document.createElement('button')
 c.onclick=()=>play(i);c.setAttribute('aria-label',(i%15+1)+' 列 '+(Math.floor(i/15)+1)+' 行')
 $('board').appendChild(c);return c
})
'ABCDEFGHIJKLMNO'.split('').forEach(l=>{const s=document.createElement('span');s.textContent=l;$('cols').appendChild(s)})
for(let i=1;i<=15;i++){const s=document.createElement('span');s.textContent=i;$('rows').appendChild(s)}
let excel=\#(defaults.bool(forKey:"fiveExcel"))
function look(){
 document.body.classList.toggle('excel',excel)
 $('look').textContent=excel?'木色棋盘':'Excel 棋盘'
 $('look').classList.toggle('on',excel)
}
$('look').onclick=()=>{excel=!excel;send('excel:'+(excel?'1':'0'));look()}
let board,moves,win,me=1,lan=false,connected=false,waiting=false,ai,mine=false,theirs=false
let timed=false,round=0,flagged=0,deadline=null,warned=false
function stopClock(){
 if(deadline!==null)send('clock:off')
 deadline=null;warned=false;$('clock').textContent='';$('clock').classList.remove('urgent')
}
function beginTurn(){
 if(!lan||!timed||!connected||over()){stopClock();return}
 if(deadline===null)send('clock:on')
 deadline=performance.now()+30000;warned=false;clockTick()
}
function clockTick(){
 if(deadline===null)return
 const left=Math.max(0,Math.ceil((deadline-performance.now())/1000)),myTurn=turn()===me
 if(!left&&myTurn){send(`f.${round}.${moves.length}`);endOnTime(me);return}
 const label=left?(myTurn?'你的回合':'对方回合')+' · '+left+' 秒':'等待对方确认落子或超时…'
 if($('clock').textContent!==label)$('clock').textContent=label
 $('clock').classList.toggle('urgent',myTurn&&left<=15)
 if(myTurn&&left<=15&&!warned){warned=true;$('msg').textContent='落子提醒：本手剩余不超过 15 秒';send('clock:warn')}
}
function endOnTime(loser){
 if(!connected||!timed||over()||loser!==turn())return
 flagged=loser;stopClock();send(loser===me?'netLose':'netWin');draw()
}
document.addEventListener('visibilitychange',()=>{if(!document.hidden)clockTick()})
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
 clearTimeout(ai);board=Array(225).fill(0);moves=[];win=[];mine=theirs=false;flagged=0;beginTurn();draw()
}
function turn(){return moves.length%2+1}
function over(){return flagged!==0||win.length>0||moves.length===225}
function put(i,p){
 if(!Number.isInteger(i)||i<0||i>=225||board[i]||over()||p!==turn())return false
 board[i]=p;moves.push(i)
 win=lines(i,p).find(a=>a.stones.length>=5)?.stones||[]
 if(lan&&win.length)send(p===me?'netWin':'netLose')
 beginTurn();draw();return true
}
function draw(){
 cells.forEach((c,i)=>c.className=(board[i]===1?'b':board[i]===2?'w':[48,56,112,168,176].includes(i)?'star':'')+(moves.at(-1)===i?' last':'')+(win.includes(i)?' win':''))
 const stone=me===1?'● 黑子':'○ 白子',myTurn=turn()===me
 $('count').textContent=stone+' · '+moves.length+' 手'
 $('side').textContent=lan&&!connected?'配对后定黑白':(myTurn&&!over()?'即将落子 ':'你执 ')+stone
 $('side').className=me===1?'b':'w'
 $('undo').hidden=lan;$('undo').disabled=!moves.length||over()
 $('again').disabled=lan&&(!connected||mine)
 $('again').textContent=lan?(mine?'等待同意':theirs?'同意重开':'申请重开'):'重新开始'
 $('msg').textContent=lan&&!connected?'EMQX 公共中转 · 双方输入同一随机长码':win.length?(turn()!==me?'你赢啦！':'对方获胜'):over()?'平局':myTurn?(lan?'轮到你了 · 即将落子 ':'轮到你 · 即将落子 ')+stone:lan?'等待对方落子 · 你执 '+stone:'猫咪思考中… · 你执 '+stone
 if(flagged)$('msg').textContent=flagged===me?'你超时未落子，本局判负':'对方超时未落子，你赢啦！'
 else if(connected&&warned&&myTurn&&!over())$('msg').textContent='落子提醒：本手剩余不超过 15 秒'
}
function play(i){
 clockTick()
 const ply=moves.length
 if(lan&&!connected||!put(i,me))return
 if(lan)send(timed?`m.${round}.${ply}.${i}`:i)
 else if(!over())ai=setTimeout(()=>put(best(),2),320)
}
function mode(network){
 stopClock();send('leave');lan=network;connected=waiting=timed=false;me=1;round=0
 document.body.classList.toggle('lan',lan);form.hidden=!lan
 $('rules').hidden=!lan;$('timed').disabled=false
 $('solo').classList.toggle('on',!lan);$('net').classList.toggle('on',lan)
 code.disabled=false;$('invite').disabled=false;$('join').textContent='配对';reset()
 if(lan)code.focus()
}
$('solo').onclick=()=>{if(lan)mode(false)}
$('net').onclick=()=>{if(!lan)mode(true)}
function pair(k){
 reset();timed=$('timed').checked;waiting=true;code.disabled=$('timed').disabled=$('invite').disabled=true;$('join').textContent='取消'
 $('msg').textContent='正在配对 · 双方须选择相同规则';send((timed?'join30:':'join:')+k)
}
function inviteCode(){
 const chars='ABCDEFGHJKLMNPQRSTUVWXYZ23456789',a=new Uint8Array(10)
 if(window.crypto&&crypto.getRandomValues)crypto.getRandomValues(a);else for(let i=0;i<10;i++)a[i]=Math.random()*256|0
 return Array.from(a,b=>chars[b%chars.length]).join('')
}
$('invite').onclick=()=>{
 if(waiting||connected)return
 const k=inviteCode()
 code.value=k
 send('copy:来和我下五子棋吧！打开 CloudPaw → 小游戏 → 五子棋 → 联网，选择'+($('timed').checked?'每手限时 30 秒（剩 15 秒提醒，超时判负）':'不限时（不勾选倒计时）')+'，输入房间码：'+k)
 pair(k)
}
function copied(){$('invite').textContent='✓ 已复制';setTimeout(()=>$('invite').textContent='复制邀请信息',1600)}
form.onsubmit=e=>{
 e.preventDefault()
 if(waiting||connected)return mode(true)
 const k=code.value.trim().toUpperCase()
 if(!/^[A-Z0-9]{4,12}$/.test(k)){$('msg').textContent='请输入 4–12 位英文字母或数字';return}
 pair(k)
}
function receive(v){
 if(!lan)return

 if(v==='lost'||v==='failed'||v==='rules'){
   stopClock();connected=waiting=timed=false;code.disabled=$('timed').disabled=$('invite').disabled=false;$('join').textContent='重新配对';draw()
   $('msg').textContent=v==='rules'?'限时规则不同，请双方选择相同规则后重新配对':v==='lost'?'连接断开，请重新配对':'连接失败，请检查网络或稍后重试';return
 }
 if(waiting&&(timed?['black30','white30']:['black','white']).includes(v)){
   connected=true;waiting=false;me=v.startsWith('black')?1:2;round=1;$('join').textContent='离开';reset();return
 }
 if(!connected)return
 clockTick()
 if(v===(timed?`r.${round}`:'-1')){theirs=true;if(mine){round++;reset()}else draw();return}
 if(timed){
   if(v===`f.${round}.${moves.length}`){endOnTime(3-me);return}
   const match=/^m\.(\d+)\.(\d+)\.(\d{1,3})$/.exec(v)
   if(match&&Number(match[1])===round&&Number(match[2])===moves.length)put(Number(match[3]),3-me)
 }else if(/^\d{1,3}$/.test(v))put(Number(v),3-me)
}
$('again').onclick=()=>{
 if(!lan)return reset()
 if(!connected||mine)return
 clockTick();mine=true;send(timed?`r.${round}`:-1);if(theirs){round++;reset()}else draw()
}
$('undo').onclick=()=>{
 if(lan||!moves.length||over())return
 clearTimeout(ai)
 do{board[moves.pop()]=0}while(turn()!==1)
 win=[];draw()
}
look()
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
#status{color:#aa3157;padding:0 17px 10px;overflow-wrap:anywhere}#status:empty,[hidden]{display:none!important}#warn{color:#aa3157;padding:0 17px 10px;font-size:12px;font-weight:600}
.ink body{background:white;color:black;filter:grayscale(1)}.ink button,.ink article,.ink form,.ink input,.ink textarea{border:1.5px solid black}
.milk body{background:#fff9f0;color:#5f4133}
.milk button,.milk article,.milk form,.milk input,.milk textarea{border-color:#ead4bb;background:#fffdf8}
.milk button:hover,.milk .primary{background:#ffe3c7;color:#8a4a24}
.milk .vote{background:#fff0df}
.milk .link{color:#a8623a}
</style>
<header><h2>让人暴躁的工单</h2><button id="new" class="primary" hidden>＋ 添加</button></header>
<nav><span>公开试用 · 近 15 天 · 按爆炸票数排序</span><button id="refresh">刷新</button></nav>
<div id="warn">请勿使用敏感信息。</div>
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
final class GlassEffect:NSObject,WKNavigationDelegate {
    let overlay=NSPanel(contentRect:NSMakeRect(0,0,840,680),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let page=WKWebView()
    var cleanup:DispatchWorkItem?
    var scenePanel:NSPanel?
    private var pending:Scene?
    private(set) var watching=false
    var isVisible:Bool {overlay.isVisible || scenePanel != nil}
    override init(){
        super.init()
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
        cleanup=nil
        pending=nil
        visitors.endScene()
        if watching {watching=false;js("endSkyWatch()")}
        if let effect=scenePanel?.contentView as? WKWebView {effect.navigationDelegate=nil;effect.stopLoading()}
        scenePanel?.orderOut(nil)
        scenePanel?.contentView=nil
        scenePanel=nil
        overlay.orderOut(nil)
        page.evaluateJavaScript("stopGlass()",completionHandler:nil)
    }
    enum Scene:String {case coins,shatter,meteors,snow
        var watches:Bool {self == .meteors || self == .snow}
    }
    func expire(_ screen:NSPanel,after seconds:Double){
        cleanup?.cancel()
        let work=DispatchWorkItem{[weak self,weak screen] in
            guard let self,let screen,self.scenePanel===screen else{return};self.dismiss()
        }
        cleanup=work;DispatchQueue.main.asyncAfter(deadline:.now()+seconds,execute:work)
    }
    func playFullScreen(_ scene:Scene){
        guard !napping,!dragging,blockers.isEmpty,cloudPawWindow.isVisible,cloudPawWindow.isOnActiveSpace,let display=cloudPawWindow.screen else{return}
        guard wallet.balance>=1 else{named("say('这个动作需要 1 金币，攒够再来吧～')");return}
        dismiss()
        let html="<!doctype html><html data-scene='\(scene.rawValue)' data-ink='\(ink)'>"+screenEffectHTML
        let screen=NSPanel(contentRect:display.frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        screen.isOpaque=false;screen.backgroundColor = .clear;screen.hasShadow=false
        screen.ignoresMouseEvents=true;screen.hidesOnDeactivate=false
        screen.collectionBehavior=[.fullScreenAuxiliary,.ignoresCycle]
        screen.level = .statusBar
        screen.setFrame(display.frame,display:false)
        let effect=WKWebView(frame:NSRect(origin:.zero,size:display.frame.size))
        effect.setValue(false,forKey:"drawsBackground")
        screen.contentView=effect
        scenePanel=screen;pending=scene;effect.navigationDelegate=self
        expire(screen,after:8)
        effect.loadHTMLString(html,baseURL:nil)
    }
    func webView(_ effect:WKWebView,didFinish navigation:WKNavigation!){
        guard let screen=scenePanel,screen.contentView===effect,let scene=pending else{return}
        pending=nil
        let bounds=screen.frame
        guard let display=cloudPawWindow.screen,display.frame==bounds else{dismiss();return}
        var pet=cloudPawWindow.frame
        if scene.watches {
            let visible=display.visibleFrame
            pet.origin=NSPoint(x:max(visible.minX,min(pet.minX,visible.maxX-pet.width)),y:max(visible.minY,min(pet.minY,visible.maxY-pet.height)))
        }
        let x=(pet.midX-bounds.minX)/bounds.width,y=(bounds.maxY-pet.maxY+160)/bounds.height
        effect.callAsyncJavaScript("return startScene(petX,petY)",arguments:["petX":x,"petY":y],in:nil,in:.page){[weak self,weak screen] result in
            guard let self,let screen,self.scenePanel===screen else{return}
            guard case .success(let value)=result,let duration=value as? Double,(1...12).contains(duration),
                  !napping,!dragging,blockers.isEmpty,cloudPawWindow.isVisible,cloudPawWindow.isOnActiveSpace,cloudPawWindow.screen?.frame==screen.frame else{self.dismiss();return}
            guard wallet.debit(1) else{self.dismiss();named("say('这个动作需要 1 金币，攒够再来吧～')");return}
            defaults.set(wallet.ledger,forKey:"pawCoins")
            if profile.card.isVisible {profile.refresh()}
            if scene.watches {
                if mini {toggleMini()}
                peek=false;hide=0;askingUntil=0;loafUntil=0;target=pet.origin;cloudPawWindow.setFrameOrigin(pet.origin)
                self.watching=true
                named("watchSky('\(scene.rawValue)',\(x<0.5 ? 1:-1))")
            }
            visitors.react(scene.rawValue);screen.orderFrontRegardless();self.expire(screen,after:duration+0.2)
        }
    }
    func webView(_ effect:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){
        if scenePanel?.contentView===effect {dismiss()}
    }
    func webView(_ effect:WKWebView,didFail navigation:WKNavigation!,withError error:Error){
        if scenePanel?.contentView===effect {dismiss()}
    }
    func webViewWebContentProcessDidTerminate(_ effect:WKWebView){
        if scenePanel?.contentView===effect {dismiss()}
    }
    func play(_ smash:Bool){
        guard !napping,!dragging else{return}
        if mini {toggleMini()}
        dismiss()
        peek=false;hide=0;askingUntil=0;loafUntil=0
        target=bounded(cloudPawWindow.frame.origin)
        cloudPawWindow.setFrameOrigin(target)
        let duration=smash ? 4.6:2.6
        emoteUntil=Date.timeIntervalSinceReferenceDate+duration
        nextAction=emoteUntil
        let dir=cloudPawWindow.frame.midX > (cloudPawWindow.screen?.visibleFrame.midX ?? 0) ? -1:1
        let impact=NSPoint(x:cloudPawWindow.frame.midX+CGFloat(dir)*31,y:target.y+66)
        overlay.setFrameOrigin(NSPoint(x:impact.x-420,y:impact.y-340))
        overlay.orderFrontRegardless()
        page.evaluateJavaScript("playGlass(\(smash),\(dir),\(ink),\(milk),\(salary),\(pup),\(frog))",completionHandler:nil)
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
function paw(x,y,size,angle,ink,milk,salary,pup,frog){
 ctx.save();ctx.translate(x,y);ctx.rotate(angle);ctx.scale(size,size)
 ctx.lineWidth=2;ctx.strokeStyle=frog?'#835620':pup?'#779fd3':salary?'#523629':milk?'#915c57':'#28202a';ctx.fillStyle='white'
 ctx.beginPath();ctx.moveTo(-13,21);ctx.bezierCurveTo(-14,11,-24,5,-18,-5)
 ctx.quadraticCurveTo(-15,-12,-10,-9);ctx.bezierCurveTo(-12,-23,-2,-23,0,-15)
 ctx.bezierCurveTo(5,-24,14,-19,11,-10);ctx.bezierCurveTo(22,-14,23,4,15,10)
 ctx.quadraticCurveTo(14,24,8,24);ctx.quadraticCurveTo(-6,27,-13,21);ctx.fill();ctx.stroke()
 ctx.fillStyle=frog?'#ffd250':pup?'#cbe9ff':salary?'#ff9390':milk?'#ffc0cd':ink?'#333':'#ff90a9'
 for(const [x,y,r] of [[-13,-2,3],[-5,-11,3.4],[6,-11,3.4],[14,-2,3],[0,6,7]]){
   ctx.beginPath();ctx.ellipse(x,y,r,r*.94,0,0,tau);ctx.fill()
 }
 ctx.restore()
}
function playGlass(smash,dir,ink,milk,salary,pup,frog){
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
       ctx.globalAlpha=1-u;ctx.fillStyle=milk?'#fff3df':ink?'white':'#dff8ff';ctx.strokeStyle='#65727e'
       ctx.beginPath();ctx.moveTo(0,-r);ctx.lineTo(r,0);ctx.lineTo(-r,r*1.7);ctx.closePath();ctx.fill();ctx.stroke();ctx.restore()
     }
   }
   for(const hit of hits){
     const u=(t-hit)/570
     if(u<0||u>1)continue
     ctx.globalAlpha=1-u
     ctx.strokeStyle=milk?'#f0b57e':ink?'white':'#ffadc8';ctx.lineWidth=2.4
     ctx.shadowColor='#49394e';ctx.shadowBlur=3
     ctx.beginPath();ctx.arc(0,0,13+u*53,0,tau);ctx.stroke()
   }
   ctx.restore()
   const phase=smash?clamp(1-Math.abs(t-850)/260):Math.max(0,...hits.map(h=>1-Math.abs(t-h)/230))
   const f=clamp(t/300)*clamp((hits[hits.length-1]+500-t)/330)
   if(f>0)paw(-dir*10*(1-phase),12+22*(1-f)-phase*12,f*(.65+phase*(smash?.79:.38)),dir*(.35-.24*phase),ink,milk,salary,pup,frog)
   if(t<(smash?4400:2350))raf=requestAnimationFrame(draw)
   else stopGlass()
 }
 raf=requestAnimationFrame(draw)
}
</script>
"""#
let screenEffectHTML=#"""
<meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'">
<style>html,body,canvas{margin:0;width:100%;height:100%;overflow:hidden;background:transparent;pointer-events:none}canvas{display:block}</style>
<canvas aria-hidden="true"></canvas><script>
const {scene,ink}=document.documentElement.dataset, mono=ink==='true'
const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches
const canvas=document.querySelector('canvas'), brush=canvas.getContext('2d')
const width=innerWidth,height=innerHeight,scale=Math.min(devicePixelRatio||1,2,3200/Math.max(width,height))
canvas.width=Math.round(width*scale);canvas.height=Math.round(height*scale)
brush.setTransform(canvas.width/width,0,0,canvas.height/height,0,0)
const range=(low,high)=>low+Math.random()*(high-low),unit=value=>Math.max(0,Math.min(1,value)),turn=Math.PI*2
function mint(){
 const tile=document.createElement('canvas');tile.width=tile.height=80
 const pen=tile.getContext('2d');pen.translate(40,40)
 const metal=pen.createLinearGradient(-25,-30,25,30)
 for(const [offset,color] of [[0,mono?'#777':'#bb6a12'],[.34,mono?'#fff':'#fff6aa'],[.59,mono?'#ccc':'#ffd65a'],[1,mono?'#888':'#dc8c20']])metal.addColorStop(offset,color)
 pen.fillStyle=metal;pen.strokeStyle=mono?'#555':'#975716';pen.lineWidth=3
 pen.beginPath();pen.arc(0,0,35,0,turn);pen.rect(-7,-7,14,14);pen.fill('evenodd');pen.stroke()
 pen.strokeStyle=mono?'#eee':'#fff1a0';pen.lineWidth=2;pen.beginPath();pen.arc(0,0,29,0,turn);pen.stroke()
 for(let quadrant=0;quadrant<4;quadrant++){
   pen.rotate(Math.PI/2);pen.fillRect(-7,-21,14,3);pen.fillRect(-2,-24,4,10)
 }
 return tile
}
function coinRain(){
 const stamp=mint(),count=Math.min(reduced?45:190,Math.max(32,Math.round(width*height/(reduced?36000:12000))))
 const coins=Array.from({length:count},(_,index)=>({x:(index+Math.random())/count*width,
   delay:range(-.48,2.85),fall:range(1.05,1.62),size:range(17,43),phase:range(0,turn),drift:range(-36,36)}))
 return time=>{
   for(const coin of coins){
     const travel=(time-coin.delay)/coin.fall
     if(travel<0||travel>1)continue
     const left=coin.x+coin.drift*Math.sin(travel*Math.PI),top=-coin.size+(height+2*coin.size)*(.55*travel+.45*travel*travel)
     brush.save();brush.globalAlpha=(reduced?.55:.95)*unit(time*5)
     brush.translate(left,top);brush.rotate(.24*Math.sin(coin.phase+travel*4))
     const flip=reduced?1:.19+.81*Math.abs(Math.cos(coin.phase+travel*8))
     brush.drawImage(stamp,-coin.size*flip/2,-coin.size/2,coin.size*flip,coin.size);brush.restore()
   }
 }
}
function breakDarkness(){
 const radius=Math.hypot(width,height),origin=[width*.5,height*.49],sectors=17,shards=[]
 const directions=Array.from({length:sectors},(_,index)=>turn*(index+range(-.22,.22))/sectors)
 let previous=directions.map(()=>origin)
 for(const distance of [.105,.25,.49,1.08]){
   const ring=directions.map(angle=>{
     const reach=distance*radius*range(.89,1.11),ray=angle+range(-.045,.045)
     return [origin[0]+reach*Math.cos(ray),origin[1]+reach*Math.sin(ray)]
   })
   ring.forEach((point,index)=>{
     const next=(index+1)%sectors,points=previous[index]===origin?[origin,point,ring[next]]:[previous[index],point,ring[next],previous[next]]
     const cx=points.reduce((sum,pt)=>sum+pt[0],0)/points.length,cy=points.reduce((sum,pt)=>sum+pt[1],0)/points.length
     shards.push({points:points.map(([px,py])=>[px-cx,py-cy]),cx,cy,delay:distance*.34+range(0,.12),spin:range(-.68,.68),tone:Math.floor(range(19,36))})
   })
   previous=ring
 }
 return time=>{
   const veil=unit(time/.48)*(reduced?.58:.9)
   for(const shard of shards){
     const crack=unit((time-.49-shard.delay)/.45),fall=unit((time-1.24-shard.delay)/1.43)
     if(fall===1)continue
     const motion=fall*fall*(reduced?.12:1)
     brush.save();brush.translate(shard.cx+(shard.cx-origin[0])*.8*motion,shard.cy+((shard.cy-origin[1])*.54+height*.48)*motion)
     brush.rotate(shard.spin*motion);brush.scale(1-.25*motion,1-.12*motion)
     brush.beginPath();shard.points.forEach(([px,py],index)=>index?brush.lineTo(px,py):brush.moveTo(px,py));brush.closePath()
     brush.globalAlpha=veil*(1-fall*fall);const tone=shard.tone
     brush.fillStyle=`rgb(${tone-5},${tone},${tone+(mono?0:12)})`;brush.fill()
     brush.globalAlpha*=crack*(1-fall);brush.lineWidth=1.5;brush.strokeStyle=mono?'#ededed':'#c0e7ff';brush.stroke();brush.restore()
   }
 }
}
function meteorRain(){
 const span=Math.hypot(width,height),stars=Array.from({length:reduced?16:48},()=>[Math.random()*width,Math.random()*height,range(.7,1.6)])
 const shower=Array.from({length:reduced?12:36},(_,index)=>({x:range(-.15,.99)*width,y:range(-.25,.8)*height,at:.2+index/(reduced?12:36)*5.8,life:range(.55,1.2),length:span*range(.018,.06)}))
 function streak(x,y,dx,dy,tail,alpha,big){
   const angle=Math.atan2(dy,dx);brush.save();brush.translate(x,y);brush.rotate(angle);brush.globalAlpha=alpha
   const glow=brush.createLinearGradient(-tail,0,0,0);glow.addColorStop(0,'rgba(158,193,255,0)');glow.addColorStop(.72,mono?'#b5b5b5':'#9ecffd');glow.addColorStop(1,mono?'white':'#fff2b7')
   brush.fillStyle=glow;brush.beginPath();brush.moveTo(-tail,0);brush.lineTo(-2,big?4.5:1.5);brush.lineTo(1,0);brush.lineTo(-2,big?-4.5:-1.5);brush.closePath();brush.fill()
   brush.fillStyle='#fff';brush.beginPath();brush.arc(0,0,big?4.2:1.5,0,turn);brush.fill()
   if(big){brush.strokeStyle=mono?'#ddd':'#fff2bd';brush.lineWidth=1.2;brush.beginPath();brush.moveTo(-9,0);brush.lineTo(9,0);brush.moveTo(0,-8);brush.lineTo(0,8);brush.stroke()}
   brush.restore()
 }
 return time=>{
   const fade=unit(time/.8)*unit((7.5-time)/1.1)
   brush.save();brush.globalAlpha=fade*(reduced?.14:.29);brush.fillStyle=mono?'#252525':'#1b2748';brush.fillRect(0,0,width,height)
   brush.fillStyle='#fff';brush.globalAlpha=fade*.6
   for(const [x,y,radius] of stars){brush.beginPath();brush.arc(x,y,radius,0,turn);brush.fill()}brush.restore()
   for(const star of shower){const progress=(time-star.at)/star.life;if(progress<0||progress>1)continue
     streak(star.x+progress*width*.30,star.y+progress*height*.26,width*.30,height*.26,star.length,fade*Math.sin(Math.PI*progress)*.88,false)}
   const flight=(time-2.25)/2.5
   if(flight>=0&&flight<=1)streak(width*(-.15+1.3*flight),height*(.18+.64*flight),width*1.3,height*.64,span*(reduced?.085:.19),Math.min(1,flight*7,(1-flight)*7),true)
 }
}
function foldedPlane(time,anchorX,anchorY){
 const progress=unit((time-1.6)/3.9),fromLeft=anchorX>=width/2,side=fromLeft?1:-1
 const startX=fromLeft?-36:width+36,endX=Math.min(width-24,Math.max(24,anchorX-side*32)),endY=Math.min(height-28,Math.max(36,anchorY-48))
 const startY=Math.max(18,endY-height*.32),arc=Math.min(68,height*.1)*(reduced?.3:1)
 const eased=1-(1-progress)**2,x=startX+(endX-startX)*eased,y=startY+(endY-startY)*eased+Math.sin(eased*turn)*arc
 const slope=(endY-startY+arc*turn*Math.cos(eased*turn))/Math.max(1,Math.abs(endX-startX))
 if(time<1.6||time>=6.8)return
 brush.save();brush.translate(x,y);brush.scale(side,1);brush.rotate(Math.atan(slope));brush.globalAlpha=unit((6.8-time)/.95)
 function fold(points,color){brush.fillStyle=color;brush.strokeStyle=mono?'#555':'#667a90';brush.lineWidth=1.2;brush.beginPath();points.forEach(([px,py],i)=>i?brush.lineTo(px,py):brush.moveTo(px,py));brush.closePath();brush.fill();brush.stroke()}
 fold([[-19,-11],[24,-3],[-9,2]],'#fffdf6');fold([[-9,2],[24,-3],[-7,12]],mono?'#aaa':'#a8bdce');fold([[-4,5],[24,-3],[-16,14]],mono?'#eee':'#e4edf5');brush.restore()
}
function snowfall(anchorX,anchorY){
 const flakes=Array.from({length:Math.min(reduced?45:175,Math.max(28,Math.round(width*height/(reduced?30000:11500))))},()=>({x:range(-14,width+14),y:range(-.15,1)*height,r:range(1.4,5.3),speed:range(23,73)*(reduced?.55:1),phase:range(0,turn)}))
 return time=>{
   const fade=unit(time/.85)*unit((8-time)/1.1)
   for(const flake of flakes){const x=flake.x+Math.sin(time*.8+flake.phase)*11,y=((flake.y+height+time*flake.speed)%(height+16))-8
     brush.save();brush.translate(x,y);brush.rotate(flake.phase+time*.22);brush.globalAlpha=fade*(flake.r<3?.62:.9)
     if(flake.r<3){brush.fillStyle=mono?'#eee':'#e6eff7';brush.beginPath();brush.arc(0,0,flake.r,0,turn);brush.fill()}
     else{brush.beginPath();for(let arm=0;arm<6;arm++){brush.moveTo(0,0);brush.lineTo(flake.r,0);brush.moveTo(flake.r*.58,0);brush.lineTo(flake.r*.82,-flake.r*.24);brush.rotate(turn/6)}
       brush.strokeStyle=mono?'#888':'#a5bacb';brush.lineWidth=2.4;brush.stroke();brush.strokeStyle='#fff';brush.lineWidth=1.2;brush.stroke()}
     brush.restore()
   }
   foldedPlane(time,anchorX,anchorY)
 }
}
const durations={coins:4.5,shatter:3.25,meteors:7.5,snow:8}
let paint=null,offset=0
function startScene(petX,petY){
 if(paint||!Object.hasOwn(durations,scene)||!brush)return 0
 paint=scene==='coins'?coinRain():scene==='shatter'?breakDarkness():scene==='meteors'?meteorRain():snowfall(unit(petX)*width,unit(petY)*height)
 offset=performance.now();requestAnimationFrame(frame);return durations[scene]
}
function frame(now){
 const time=(now-offset)/1000
 brush.clearRect(0,0,width,height)
 if(!paint||time>=durations[scene])return
 if(time>=0)paint(time)
 requestAnimationFrame(frame)
}
</script></html>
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
        add("今日工时 "+todayWork(),0)
        m.items.last?.isEnabled = false
        add(running ? "暂停计时" : "继续上班",1)
        add(follow ? "✓ 跟随当前窗口" : "跟随当前窗口",2)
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
        group("表情与动作",[("来财来财 · 1 金币",25),("击破黑暗 · 1 金币",26),("一起来看流星雨 · 1 金币",27),("下雪了 · 1 金币",28),("轻敲屏幕",22),("敲碎屏幕",23)]+(milk ? [] : [("摊成一团",5)])+emotes.indices.map{(emotes[$0],(emoteIDs[$0]>100 ? 400:100)+emoteIDs[$0])})
        group("形象",[(ink || salary || milk || pup || frog || sheep ? "果冻猫":"✓ 果冻猫",70),(ink ? "✓ 线条小猫":"线条小猫",71),(salary ? "✓ 薪资猫":"薪资猫",72),(milk ? "✓ 奶茶鼠":"奶茶鼠",73),(pup ? "✓ 大耳狗":"大耳狗",74),(frog ? "✓ 奶蛙":"奶蛙",75),(sheep ? "✓ 美美绵绵":"美美绵绵",76)])
        add(PetMail.title+(PetMail.unread ? "  •":""),209)
        group("小游戏",[("五子棋",20),("工作受气包",21),("让人暴躁的工单",24)])

        let health=NSMenu()
        m.addItem(withTitle:"希望主人健康",action:nil,keyEquivalent:"").submenu=health
        for i in keys.indices {
            if i>0 {health.addItem(.separator())}
            let n=defaults.integer(forKey:keys[i])
            let header=health.addItem(withTitle:"\(labels[i])提醒 · 每 \(n) 分钟",action:nil,keyEquivalent:"")
            header.isEnabled=false
            var choices=[20,30,45,60,90].map{(($0==n ? "✓ ":"")+"每 \($0) 分钟",1000*(i+1)+$0)}
            choices.append(("自定义…",1000*(i+1)))
            choices.append(("5 分钟后提醒",1000*(i+1)+999))
            for (text,id) in choices {
                let item=health.addItem(withTitle:text,action:#selector(choose(_:)),keyEquivalent:"")
                item.tag=id
                item.target=self
            }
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
        if !(25...28).contains(id) && glass.isVisible {glass.dismiss()}
        switch id {
        case 209: MailWindow.shared.show()
        case 208: checkRelease(manual:true)
        case 1:
            tick();running.toggle();recordShift();streak=0;defaults.set(!running,forKey:"paused");save();display()
            if salary && !napping && !mini {performEmote(running ? 41:45)}
        case 2: follow.toggle();defaults.set(follow,forKey:"follow");target=home
        case 5:
            guard !milk && !napping else{return}
            if mini {toggleMini()}
            peek=false;hide=0;target=bounded(cloudPawWindow.frame.origin)
            loafUntil=Date.timeIntervalSinceReferenceDate+8
            nextAction=loafUntil
            js("act('flat',8000)")
        case 4: beginNap()
        case 100...200: performEmote(id-100)
        case 501...568: performEmote(id-400)
        case 70...76:
            sheep=id==76
            defaults.set(sheep,forKey:"springSheep")
            frog=id==75
            defaults.set(frog,forKey:"milkFrog")
            pup=id==74
            defaults.set(pup,forKey:"cloudPup")
            milk=id==73
            if milk {loafUntil=0}
            defaults.set(milk,forKey:"milkMouse")
            salary=id==72
            defaults.set(salary,forKey:"salaryCat")
            ink=id==71
            defaults.set(ink,forKey:"inkCat")
            let apply="document.documentElement.classList.toggle('sheep',\(sheep));document.documentElement.classList.toggle('ink',\(ink));document.documentElement.classList.toggle('salary',\(salary));document.documentElement.classList.toggle('milk',\(milk));document.documentElement.classList.toggle('pup',\(pup));document.documentElement.classList.toggle('frog',\(frog))"
            js("stopIdleFidget();"+apply+";if(mode==='mood'||(isMilk()&&mode==='flat'))act('idle',1)")
            if salary && !napping && !mini {performEmote(43)}
            if sheep && !napping && !mini {performEmote(161)}
            if frog && !napping && !mini {performEmote(125)}
            if pup && !napping && !mini {performEmote(101)}
            if milk && !napping && !mini {performEmote(53)}
            profile.view.evaluateJavaScript(apply,completionHandler:nil)
            fiveWindow.page.evaluateJavaScript(apply,completionHandler:nil)
            breakWindow.page.evaluateJavaScript(apply,completionHandler:nil)
            tickets.page.evaluateJavaScript(apply,completionHandler:nil)
            display()
            break
        case 22,23: glass.play(id==23)
        case 25: glass.playFullScreen(.coins)
        case 26: glass.playFullScreen(.shatter)
        case 27: glass.playFullScreen(.meteors)
        case 28: glass.playFullScreen(.snow)
        case 24: tickets.show()
        case 21: breakWindow.show()
        case 20: fiveWindow.show()
        case 9: recallCat()
        case 7: toggleMini()
        case 8: if mini {toggleMini()};profile.show()
        case 6: house.run("clear");recordShift();save();app.terminate(nil)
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
        if glass.isVisible {glass.dismiss()}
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
        let now=Date.timeIntervalSinceReferenceDate
        if emoteUntil>now || loafUntil>now {
            emoteUntil=0;loafUntil=0
            js("act('idle',1)")
        }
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
            let origin=frog ? NSPoint(x:p.x-112,y:p.y-108) : pup ? NSPoint(x:p.x-112,y:p.y-94) : (salary || milk) ? NSPoint(x:p.x-112,y:p.y-107) : NSPoint(x:base.x+p.x-start.x,y:base.y+p.y-start.y)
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
        // Glass only reacts to deliberate repeated taps. A seventh tap cancels it.
        if count==6 && (personality==0 || personality==4) {
            glass.play(true)
        } else if count==5 && (personality==0 || personality==3) {
            glass.play(false)
        }
        named("pet(\(personality),\(answered),\(count))")
        // A single left click opens the profile card; repeated taps keep counting.
        if count==1 && !profile.card.isVisible {
            profile.show()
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
house.run("state")
let clockTimer=Timer.scheduledTimer(withTimeInterval:1,repeats:true){_ in tick();house.run("tick")}
let behaviorTimer=Timer.scheduledTimer(withTimeInterval:0.15,repeats:true){_ in behave()}
let frameTimer=Timer(timeInterval:1/30,repeats:true){_ in render()}
RunLoop.main.add(frameTimer,forMode:.common)
signal(SIGTERM,SIG_IGN)
let stopSignal=DispatchSource.makeSignalSource(signal:SIGTERM,queue:.main)
stopSignal.setEventHandler {house.run("clear");recordShift();save();defaults.synchronize();app.terminate(nil)}
stopSignal.resume()
community.start()
if Bundle.main.bundleIdentifier=="local.cloudpaw.pet" {
    DispatchQueue.main.asyncAfter(deadline:.now()+10){checkRelease(manual:false)}
    Timer.scheduledTimer(withTimeInterval:86400,repeats:true){_ in checkRelease(manual:false)}
}
app.run()

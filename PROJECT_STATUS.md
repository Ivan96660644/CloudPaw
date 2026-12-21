## 2026-12-18 提醒收进「希望主人健康」二级菜单
- 菜单栏与右键菜单：原来三个一级子菜单「运动/喝水/护眼 · 每 N 分钟」合并为一个一级子菜单「希望主人健康」，子菜单内按「运动提醒 · 每 N 分钟」「喝水提醒 · 每 N 分钟」「护眼提醒 · 每 N 分钟」分组列出（组标题禁用、当前间隔带 ✓、组间分隔线），选项与事件编号 `1000*(i+1)+m` 不变。
- 资料卡：主页面三项提醒行改为一行「希望主人健康」（事件 -15），点击进入二级页面列出三项提醒，点进详情后「返回」回到该二级页面。
- 备份 `main.swift.before-health-menu-1797594178`。已验证：`swiftc -typecheck`、内嵌脚本语法 6/6、新增 `/tmp/cp-health-menu.js` 静态校验、`git diff --check`；dev.sh 已重建重启。待实机验收：菜单栏/右键菜单悬停展开「希望主人健康」的效果、资料卡二级页面返回层级。

## 2026-12-18 发布 v1.3.3
- 版本号升至 `1.3.3`，包含奶蛙（第六种形象与 24 个专属动作）、薪资猫日常待机动作、访客金币好感卡与右键菜单（痛扁/踢走）、告状、排行榜双 tab、菜单栏形象图标与「离下班」倒计时；README、AGENTS.md、CLAUDE.md 已同步为六种形象与 v1.3.3 基线。
- 已验证：`swiftc -typecheck`、内嵌脚本语法 6/6、`node tests/traits.mjs`（jelly 41 / ink 41 / salary 77 / milk 77 / pup 65 / frog 65）、DOM 模拟、`/tmp/cp-five-now.js`、`/tmp/cp-rank-tabs.js`、`git diff --check`、`unzip -t`、`codesign --verify --strict`、`lipo -archs`（x86_64 arm64）、Info.plist 版本 1.3.3 与标识 `local.cloudpaw.pet`。`dist/CloudPaw-macOS.zip` SHA-256 `eabefb91022f770f7e04649bbc01c8752334dfa13c45278015d517dad867ffd9`。
- 20:09 用最新源码（含「希望主人健康」二级菜单与大耳狗相册，package.sh 把 `Album/` 复制进 `Contents/Resources/Album`）重新打包，SHA-256 `876f348e18375e3c6589d353657c8d2e6edb24a85d7b7e3fde5e4d9aec7fd60d`（17,333,651 字节），已复验 `unzip -t`、`codesign --verify --strict`、`lipo -archs`（x86_64 arm64）、Info.plist 版本 1.3.3 与标识 `local.cloudpaw.pet`、包内含相册 7 个文件。本地提交 `fb6d68d` 尚不含这两项改动，也尚未推送，v1.3.3 标签未创建。
- 待人工验收：奶蛙各动作实机观感、六种菜单栏图标与倒计时、访客信息卡位置与点击/右键命中、痛扁后主人端告状气泡、踢走访客、排行榜两个 tab 切换与刷新、应用内从 1.3.2 一键更新到 1.3.3。

## 2026-12-18 右键资料卡加入检查更新
右键资料卡的菜单行新增「检查更新」（事件 208），点击后卡片的默认分支调用 `actions.choose(208)` → `checkRelease(manual:true)`；此前入口只在顶部菜单栏菜单里。备份 `main.swift.before-card-update-*`。Swift typecheck、内嵌脚本语法 6/6、DOM 模拟通过；dev.sh 已重建重启（16:39）。开发版不是 `.app` 且版本已是 1.3.1，只会显示「已是最新版本」或打开网页；测试一键更新需运行版本号为 1.3.0 的 `~/Applications/CloudPawTest.app`。
## 2026-12-18 发布 v1.3.1
- 版本号升至 `1.3.1`，包含菜单一键更新与五子棋「复制邀请信息」；更新 README、AGENTS.md、CLAUDE.md 与 PROJECT_STATUS。
- 已验证：`swiftc -typecheck`、内嵌脚本语法 6/6、DOM 模拟、`node tests/traits.mjs`、`git diff --check`、`unzip -t`、`codesign --verify --strict`、`lipo -archs`（x86_64 arm64）、Info.plist 版本 1.3.1 与标识 `local.cloudpaw.pet`。`dist/CloudPaw-macOS.zip` SHA-256 `6c5f6d81d375da7799274a6892a1da36a86c950a510ffa5cb26a8e44c351d7c1`。
- 待人工验收：应用内真实下载→替换→重启全流程、五子棋复制邀请后跨设备配对。

## 2026-12-18 五子棋复制邀请信息
联网五子棋表单在房间码输入框与「配对」之间新增「复制邀请信息」按钮：点击后用 `crypto.getRandomValues`（缺省回退 `Math.random`）从去掉 0/1/I/O 的字符集生成 10 位房间码，写入输入框，调用 `send('copy:来和我下五子棋吧！…输入房间码：' + k)` 由 Swift 写入 `NSPasteboard.general` 并回传 `copied()` 将按钮短暂改为「✓ 已复制」（1.6 秒后恢复），随后复用 `pair(k)` 自动开始等待配对；等待或已连接时按钮禁用，取消/失败后恢复。Swift `FiveWindow.userContentController` 新增 `copy:` 前缀处理。备份 `main.swift.before-invite-1797581520`。Swift typecheck、内嵌脚本语法 6/6、node 验证 500 次生成均符合 `^[A-Z0-9]{10}$` 且无歧义字符、回退分支通过；dev.sh 已重建重启；实机点击与跨设备邀请配对待人工确认。已随 v1.3.1 发布。
## 2026-12-18 菜单一键更新
「检查更新…」发现新版本时弹出「立即更新 / 前往 GitHub / 稍后」。选「立即更新」后下载 `releases/latest/download/CloudPaw-macOS.zip` 到临时目录，用 `ditto -x -k` 解压，校验新包 `CFBundleIdentifier=local.cloudpaw.pet`、版本严格高于当前 `releaseVersion` 且 `codesign --verify --strict` 通过；随后写入临时辅助脚本并启动 `/bin/sh`，待本进程退出后把旧 `.app` 改名备份、复制新包到原路径、`open` 重启并清理备份，复制失败则恢复旧包。仅在打包版（`local.cloudpaw.pet`）、路径为 `.app`、不在 App Translocation 且所在目录可写时执行，否则直接打开发布页；下载/解压/校验/启动失败弹「更新失败」并提供打开发布页，不触碰用户偏好。备份 `main.swift.before-self-update-1797581225`。Swift typecheck 通过，临时目录模拟替换脚本通过（替换、open、无残留）；dev.sh 已重建重启；真实 GitHub 下载与实机替换待验收。已随 v1.3.1 发布（1.3.0 用户需手动下载一次）。
## 2026-12-18 发布 v1.3.0
- 版本号升至 `1.3.0`，包含奶茶鼠、大耳狗、20 件配饰装扮、性格动作分配、联网负局排行榜、单击资料卡、下班倒计时与 17:50/20:45 提醒；同步更新 README、AGENTS.md、CLAUDE.md 中的形象与榜单描述。
- 已验证：`swiftc -typecheck`、内嵌脚本语法（6/6）、DOM 模拟、`node tests/traits.mjs`（jelly 41 / ink 41 / salary 65 / milk 77 / pup 65）、`git diff --check`、`unzip -t`、`codesign --verify --strict`、`lipo -archs`（x86_64 arm64）、Info.plist 版本 1.3.0 与标识 `local.cloudpaw.pet`。`dist/CloudPaw-macOS.zip` SHA-256 `9d5005dd2d56b1d6fa8ef130b7327ba282d15fcd96cc131e0e037c3e48cefd12`。
- 待人工验收：五形象各动作实机观感、双端联网排行榜、双击/单击/睡眠唤醒、下班提醒实际时间触发。

## 2026-12-18 访客金币好感卡、右键菜单、告状、排行榜 tab 与菜单栏图标倒计时
- 访客互动：`Visitor` 新增可选 `balance`/`bond`（`ask` 回复时带上 `wallet.balance`/`wallet.bond`，`openVisitor` 校验 0～99,999,999）；新增 `GuestInfo` 小卡片，左键单击访客宠物显示对方昵称、金币和好感值（旧客户端显示「未同步」），6 秒自动收起并跟随访客移动。`VisitTouch` 支持左键时间和右键；`TapSeries` 第 1 次点击看信息，1.5 秒内继续点击才痛扁；右键弹出菜单「查看金币与好感值 / 痛扁一顿 / 踢走，让 TA 回家」。
- 告状：新增 `Complaint` 与 `sealComplaint`/`openComplaint`（AES-GCM，密钥由 `complain.` + 好友宠物 ID 派生），`Community.complain(to:count:)` 向 `complain/<digest(find.+id)>` 发非保留消息（1.2 秒节流）；主人端只接受 `id == digest(find.+petID)` 的密文，记下对方别名并让本地宠物气泡说「主人！X 刚才狂扁了我 N 下，快替我出气！」。
- 排行榜：「排行榜」页改为两个同级 tab（五子棋联网榜 / 狂扁小朋友），`ranking(tab)` 复用同一页头，`socialPage(-10/-14)` 路由到对应 tab，`socialUpdate` 刷新当前 tab；移除原 `whackRanking` 中间页。
- 菜单栏：`display()` 改为显示当前形象小图标（`petStatusIcon` 按果冻/线条/薪资/奶茶/大耳狗/奶蛙六种绘制 18×18 图标）加「离下班 MM:HH」（`offShort()`，超时带负号）；切换形象后立即刷新图标，暂停时前缀「Ⅱ」。
- 已通过：`swiftc -typecheck`、内嵌脚本语法 6/6、`node tests/traits.mjs`（含奶蛙 53）、`/tmp/paw-sim2.js`、`/tmp/cp-five-now.js`、新增 `/tmp/cp-rank-tabs.js`（两 tab 渲染与 -10/-14 路由）、`git diff --check`。dev.sh 已重建重启。待实机验收：菜单栏六种图标观感、访客信息卡位置与点击/右键命中、告状气泡真实双端出现、排行榜 tab 切换。

## 2026-12-18 发布 v1.3.2
- 版本号升至 `1.3.2`，包含右键资料卡「检查更新」入口、五子棋落子颜色提示与 Excel 棋盘、访客痛扁与「狂扁小朋友」榜；README、AGENTS.md、CLAUDE.md 已同步。
- 已验证：`swiftc -typecheck`、内嵌脚本语法 6/6、`node tests/traits.mjs`、DOM 模拟、`/tmp/cp-five-now.js`、`git diff --check`、`unzip -t`、`codesign --verify --strict`、`lipo -archs`（x86_64 arm64）、Info.plist 版本 1.3.2 与标识 `local.cloudpaw.pet`。
- 待人工验收：应用内从 1.3.1 一键更新到 1.3.2、五子棋颜色提示与 Excel 棋盘实机观感、访客痛扁与双端狂扁榜同步。

## 2026-12-18 五子棋落子颜色提示、Excel 棋盘与访客痛扁榜
- 五子棋：`draw()` 在页头新增 `#side` 徽标与 `#msg`/`#count` 文案，始终显示「你执黑子/白子」及是否「即将落子」；单机固定执黑，联网由 `me` 决定。底部新增「Excel 棋盘」按钮切换 `body.excel`（A–O 列标、1–15 行号、细网格线、绿色选中框），偏好写入 `fiveExcel`（`FiveWindow` 处理 `excel:1/0`）。
- 访客痛扁：`Visit` 增加 `VisitTouch` 透明事件层，`render()` 每帧调用 `visit.track()` 用访客页 `frame()` 命中测试切换 `panel.ignoresMouseEvents`；点击触发访客 `knockFace(true,dir)`、表情与气泡并调用 `community.whack(guestHandle)`。`Community.receive` 在 `reply` 时把 `friendHandle` 传入 `visit.arrive`。
- 狂扁榜：本机 `whackBoard` 以 `attackerHandle+victimHandle`（24 位大写十六进制）为键保存次数，保留消息 `whack/<键>` 同步（PawRoom 保留消息过滤加入 `whack/`），只接受 1–999999 并取较大值；就绪和 90 秒周期重发本端记录。「排行榜」页新增「狂扁小朋友」入口（`-14`），按次数倒序显示「A 狂扁 B 的宠物 N 次」，别名沿用 `friendAliases`，未知 handle 显示前 8 位。
- 备份 `main.swift.before-gomoku-excel-whack-1797584649`。已验证：`swiftc -typecheck`、内嵌脚本语法 6/6、`node tests/traits.mjs`、`/tmp/paw-sim2.js`、新增 `/tmp/cp-five-now.js`（落子颜色提示、Excel 切换与持久化消息、黑白方消息）、`git diff --check`；dev.sh 已自动重建重启。待实机验收：五子棋页面实际显示与 Excel 棋盘观感、访客宠物点击命中与痛扁动画、双端狂扁榜同步。
# CloudPaw 进度
## 2026-12-17
原版已有悬浮、跟随、拖动、点击、菜单、每日工时和运动提醒。原始源码与程序保存在 main.swift.original 和 CloudPaw.original，原 main.swift.bak 保留。
本轮已写入白色猫头与肉垫、随机眨眼和鼠标注视、弹性动作、五种性格、窗口探头及 SVG 命中测试。加入连续计时、锁屏睡眠暂停、喝水和护眼提醒、独立间隔与延后。暂停或系统休息时清零连续时间，重启后重新开始连续计时及提醒倒计时。
开发模式运行 ./dev.sh。待实测多屏与全屏停靠、透明穿透、锁屏唤醒、跨日统计和长时间行为频率。待优化探头时的动作幅度及窗口边缘适配。
首次编译修复 NSView 名称冲突后启动成功。新增 WebKit 渲染命中诊断及重载前工时保存。
监听器已检测改动并重新编译启动。诊断输出立即刷新。
两次重载后 WebKit 回调正常，眼部宽约 76，脸部命中 skin，左上透明角命中 BODY。系统级点击穿透仍待实测。

## 小尺寸与资料卡
备份 main.swift.before-profile。桌面缩放 49% × 56%，仅扒窗显示爪子。新增双击资料卡、改名与带名字的气泡、按本地日期保存的上厕所和接水计数及短动画。新增右键最小化、单击恢复和图标拖动。待手动验收双击、输入法、计数动画及图标落点。
手动睡眠改为持续呼吸的闭眼果冻毛球，前两次点击轻弹，第三次打哈欠醒来。保留自主短睡和健康计时。备份 main.swift.before-nap。
拖动毛球已接入，松手回弹并恢复原睡醒状态，保留图标拖动。备份 main.swift.before-pull。待实机检查摆幅。
待机轮廓改为圆颊、高额头、圆耳尖，增大豆眼并加高光，调整呼吸回弹和慵懒压缩幅度。备份 main.swift.before-round。
活泼型桌面跑动根据实际位移控制交替迈爪、身体起伏与反向烟尘，限制每帧移动距离，停下收爪。备份 main.swift.before-run。
跑动动画新增弯曲白色小手，腾空时两爪向前伸、交替领跑，保留落地烟尘。备份 main.swift.before-pounce。
撤除前扑、跑爪、烟尘，减慢活泼移动。双击资料卡和右键菜单改为 WKWebView 白粉主题，系统菜单栏仍用 NSMenu。备份 main.swift.before-card。
按移动距离恢复活泼型跑动烟尘，不恢复前扑或跑爪。备份 main.swift.before-dust。
害羞型减少探头高度，靠近时不再完全消失，耳朵周围扩展点击范围，并在瞄准时固定高度。备份 main.swift.before-shy。
缩小右键菜单和资料卡，缩短扒窗额头和害羞探头高度，新增摊成一团姿势和菜单项。备份 main.swift.before-loaf。
新增 Carbon 全局快捷键 ⌥⌘J，菜单栏提供找回入口。召回后暂停自主移动 8 秒。备份 main.swift.before-recall。
进一步减少害羞探头和窗口露出高度，召回快捷键改为 Command 加反斜杠键（中文顿号）。备份 main.swift.before-tips。
调整猫头轮廓与五官，压低额头，重新校准害羞耳尖高度。备份 main.swift.before-brow。
新增小游戏五子棋。单机支持悔棋，局域网双方输入相同的 4–12 位字母数字码自动分色，双方同意重开。编译重启成功。模拟验证四方向连五、电脑攻防、同步与重开。本机两端 Bonjour 配对和 TCP 双向落子通过，未实测两台 Mac。备份 main.swift.before-gomoku。
五子棋改为跨网络同码配对，依赖 broker.emqx.io:8084，保留单机。随机测试码双客户端经公网配对、分色和双向落子通过，未实测异地双机。备份 main.swift.before-online。
参考图优化猫头，新增 20 种表情和伸爪求摸。右键与菜单栏可预览。约 3 分钟无触碰后伸爪 6 秒，摸爪回应星星眼。备份 main.swift.before-emotes 和 main.swift.emotes-v1。
新增线条小猫，形象选择页并排预览。切换同步桌宠、资料卡、右键菜单、气泡、迷你图标和五子棋。原形象为默认值。编译重启及 SVG、两种选择状态、资料卡、表情、五子棋逻辑检查通过。尚未人工核对所有黑白主题界面及重启后的选择。备份 main.swift.before-ink。
资料卡新增金币余额、到账反馈、取币逗猫（1 枚）、鲜花（10 枚）、猫条（5 枚）。首次补发当天已记录奖励。两套主题同步，备份 main.swift.before-coins。
连续点击分阶段反馈，第三次起晕倒。备份 main.swift.before-taps。新增本地 Git、README 和通用版打包脚本。点击序列、表情、资料卡与五子棋模拟测试通过。
新增十种表情和动作、五种握爪反馈。按住伸出的肉垫可小幅牵动，松开恢复。30 种表情、五种性格的短按与长按、连点、菜单与五子棋模拟测试通过。备份 main.swift.before-handshake。
隐藏心情菜单与成长系统。亲密度与金币余额一起存入 pawCoins。0/10/30/60 对应害羞、慵懒、活泼、黏人。首次升级保留旧性格键但默认自动，手动可选五种。备份 main.swift.before-bond。
每种性格新增两套表情及动作，共 40 种表情和伸爪。增加扒窗小动作、握爪节奏、长握反馈和三类礼物反应，预览优先显示当前性格的六个表情。编译重启、40 表情、五性格交互、41 菜单项、五子棋模拟测试通过，实机动画待观察。备份 main.swift.before-traits。
新增隐藏小游戏工作受气包，支持改名、切换沙包与布偶、拳击、猫爪三连、甩鞭、道歉气泡、命中统计与重置。两种主题，所有游戏静音。备份 main.swift.before-bag。
人形布偶新增头发、衬衫、手脚、鞋和缝线。切换及重置时显示「我要选妃，谁敢挡我」。备份 main.swift.before-doll。
工作受气包移至小游戏，新增 Ivan / 蔡永鑫及同步反击名单。右键增加五子棋双榜、找好友、五种装扮。好友分身携带形象与配饰，可聊天或切磋。使用 EMQX 公共中转，匿名客户端计分，非权威榜单。已通过同机两个临时客户端的公网保留消息和加密外观传输、菜单、双榜、反击及 SVG 模拟测试。异地双机和访客动画尚未人工验收。通用 ZIP 已更新。备份 main.swift.before-social。
连续点击改为 1～3 开心、4～6 烦躁、7 次及以上晕倒。保留双击资料卡、握爪及睡眠唤醒。备份 main.swift.before-tap7。
移除伸懒腰入口、待机动作和提醒动作。摊成一团移入动作子菜单并重绘为流动软泥，手动 8 秒、慵懒待机 10 秒。已验证菜单、轮廓插值、连点、编译重启。备份 main.swift.before-melt。
新增 60 秒伸爪和 180 秒最小化，验证边界与互动重置。备份 main.swift.before-idle。
加入轻敲三次的波纹和敲碎屏幕的放射裂纹、飞散碎片。已编译启动，模拟检查菜单、动画帧及清理。备份 main.swift.before-glass。
新增「让人暴躁的工单」及 ticket-server 共享后台，支持标题回退、备注、ITSM 链接、按爆炸票数排序、15 天滚动下榜、Excel 历史与投票记录。双客户端模拟及本机 HTTP 连接检查通过。本地运行，尚无团队部署地址或 Microsoft 365 工作簿授权。备份 main.swift.before-tickets。
ITSM 地址改为只读文本。移除归档下载路由，归档和数据库限制本机所有者权限。已导入并核实 Google 私有表格。持续同步工具已通过模拟授权检查，未配置独立后台 OAuth。
工单板打开即加载，移除地址与邀请码表单和后台口令校验。默认本机，保留 ticketHost 配置与私有归档。备份 main.swift.before-direct-board。
v1.1.0 已部署 Workers + D1 独立公开试用工单板，本地隔离测试通过，远端列表返回 200。保留本机 Python 后台，未迁移历史记录，D1 尚未同步到私有表格。新增 GitHub 更新提示和菜单栏检查，手动下载安装。通用包编译通过，未 Apple 公证。备份 main.swift.before-cloud-v110。
v1.2.0新增薪资猫，支持右键与状态菜单切换、配色、好友分身、尾巴摆动、跑步、睡眠和 12 个专用动作。恢复工作敲键盘、暂停戴墨镜挥手、接水喝奶茶。已用 WKWebView 渲染核对，发布包支持 Intel 与 Apple Silicon。原图其余双猫和节日场景未逐一实现。
薪资猫新增被拎起的悬垂姿势，身体随移动滞后摆动，前爪和尾巴独立晃动，睡眠拖动保持闭眼。求摸大爪和扒窗小爪同步配色。

## 2026-12-18 维护接管
接替 Codex 维护 v1.2.0（提交 de31229）。已核对 main 与 origin/main 一致、标签 v1.1.0/v1.2.0 与 GitHub 正式版（附件 CloudPaw-macOS.zip）一致；Swift 6.3.3、Node 26.13.1、dev.sh 监听器和本目录实例运行正常；Git 推送权限经 dry-run 验证；Wrangler OAuth 已登录且 D1 cloudpaw-board 存在；worker npm test 通过，线上 /board list 返回 HTTP 200。新增 CLAUDE.md 汇总开发规范、环境现状与发布流程。未修改业务代码。待确认：gh 未安装（发版需 REST API 或安装 gh）、ticket-server 虚拟环境缺失。

## 敏感信息提示
隐藏心情页的反击名单说明精简为「请勿使用敏感信息。」；工单板顶部新增常驻提醒「请勿使用敏感信息。」。

## 薪资猫待机和多形象动作
薪资猫新增摸鱼、抱熊、举牌、纸箱、干饭、顶鱼、敬礼、收花、上号、早安、晚安、举高高。按性格、工作状态和时段分配，避开上次动作，保留窗口吸附、靠近躲藏和空闲计时。三种摊平样式与敲屏爪配色分开。备份 main.swift.before-salary-idle-1797574337。WebKit 已核对新增动作和三种摊平姿势，尚未发布。

## 性格动作分配
按五种性格分配三套形象的待机、摸头、握爪、送礼和抗议反应。害羞型在鼠标远离时可短暂现身。活泼或黏人连点第 5 次轻敲，活泼或高冷第 6 次碎屏，第 7 次晕倒。工作时不随机触发屏幕特效。新增 tests/traits.mjs 覆盖 65 个动作 ID。备份 main.swift.before-trait-reactions-1797574937。未发布。

## 2026-12-18 移除气鼓鼓鼠
按用户要求删除此前添加的第四套「气鼓鼓鼠」全部内容：去掉 `bunCat` 偏好读取、形象菜单第 4 项（70～72 恢复为果冻/线条/薪资三项）、12 个专属动作（53～64）及其菜单事件、`bunScene`/`bunArt`/`bunProps`/`bunReactions` 等 JS 与 SVG 绘制、资料卡和五子棋/受气包/工单/敲屏页面的 `.bun` 样式与暖色主题、访客快照的 `bun` 字段及发送值；`themed`、`melt`、`clearPay`、`reaction` 恢复三套形象分支。保留「请勿使用敏感信息。」提示和薪资猫、性格动作分配等其余改动。同步更新 AGENTS.md、README.md、CLAUDE.md、tests/traits.mjs（三套形象、65 个动作 ID）。备份 main.swift.before-remove-bun-1797575200。Swift typecheck、内嵌脚本语法、节点模拟与 `node tests/traits.mjs` 通过；重启后的界面待人工确认。用户本机若曾选择过气鼓鼓鼠，偏好键 bunCat 不再被读取，会回落到其他形象。

## 奶茶鼠
当前源码仅有三款形象，在此基础上添加第四款奶茶鼠，沿用旧鼠形象备份中的菜单、访客和部分动作逻辑，重新绘制圆耳、奶茶色头顶、连贯的白色双颊和小身体。新增独立 milkMouse 偏好和可选访客字段 milk。两组参考图共 36 个专属动作，五种性格待机与互动均已分配。资料卡、菜单、小游戏、工单、敲屏和摊平同步主题。备份 main.swift.before-milk-1797575545。WebKit 渲染 36 个动作，tests/traits.mjs 覆盖 101 个动作编号。未发布。
奶茶鼠拖动时从头顶拎起，手臂轻晃、身体随速度摆动、小脚交替动。睡眠拖动保持闭眼，松开沿用回弹。未发布。

## 2026-12-18 五子棋排行榜记录负局
`fiveStandings` 每项由 `[单机胜, 联网胜]` 扩展为 `[单机胜, 联网胜, 单机负, 联网负]`，负场记为负数，旧的两项数据读取时自动补零。单机输给电脑发送 `soloLose`、联网输棋发送 `netLose`，分别调用 `award(index, loss:true)`。联网新增 `loss/<handle>` 保留消息（值为负数），与原有 `rank/<handle>` 分开，旧客户端仍能收到胜场并忽略负场消息；接收时负场取更小值合并。排行榜行显示 `X 胜 -Y 负`，表头显示我的胜局和负局，按胜局加负局排序、胜局多者优先。备份 main.swift.before-five-losses-1797576918。Swift typecheck、内嵌脚本语法和计分函数节点/Swift 验证通过；界面与联网双端实机待人工确认。未发布。

## 2026-12-18 排行榜只记联网并排查好友纪录不同步
单机对局不再计入排行榜：棋局脚本只在 `lan` 模式下上报 `netWin`/`netLose`，移除 `soloWin`/`soloLose` 处理；排行榜页去掉单机/联网切换，只显示联网胜负数（仍按四项布局 `[单机胜, 联网胜, 单机负, 联网负]` 读写，兼容旧客户端发的两数字 `rank/`，单机两栏保留但不再更新/显示）。`sendScore` 恢复为仅本端有记录时发布，并在连接就绪后每 90 秒重发 `rank/`、`loss/` 保留消息。排查"我能被对方看到、看不到对方"：此前版本只记录胜者，败方本机没有 `wins[handle]` 记录且旧版 `sendScore` 无记录直接返回，导致只输过的客户端从未发布任何数据；对方需更新到同一新版本并联网对局后才会出现。备份 main.swift.before-five-netonly-1797578189。Swift typecheck、脚本语法、DOM 模拟与排序逻辑验证通过；双端实机待确认。未发布。

## 装扮衣柜
保留原 5 件，新增 15 件配饰。右键装扮改为三列可滚动的当前形象试戴图，点选立即生效，单件佩戴，沿用 accessory 存档。新版好友重新邀请时可见新配饰，旧版对新款显示不佩戴。WebKit 核对四种形象各 21 种选择。备份 main.swift.before-accessories-1797578499。未发布。

## 2026-12-18 左键单击打开资料卡
左键单击猫咪改为立即打开资料卡（`count==1` 且资料卡未显示时调用 `profile.show()`），移除原先的双击延迟定时器；资料卡已打开时单击继续摸猫，不重复加载。拖动、握爪、最小化恢复、睡眠三击唤醒逻辑不变，睡眠时单击不打开资料卡。同步更新 AGENTS.md、README.md、CLAUDE.md。备份 main.swift.before-click-profile-1797578693。Swift typecheck 通过，dev.sh 已重建重启；实机单击/连点/睡眠待人工确认。

## 大耳狗
新增蓝白长耳犬、抱星云座、悬垂拖动、闭眼休息和摊平，配套蓝黄资料卡与好友快照。24 个专属动作接入五种性格、互动和双菜单。待验证跨设备好友显示。
WebKit 检查时发现摊平的旧猫轮廓叠层，已将旧轮廓限定在其他形象。

## 大耳狗点击和蜷身
轻点歪头抬爪摇尾，连点时收耳躲闪、晕乎摇头。摊成一团改用闭眼、长耳裹身和卷尾的独立毛球。保留单击资料卡和原有计数规则。通过五形象动作覆盖检查和 WebKit 关键帧检查。

形象显示名统一为「大耳狗」，沿用 cloudPup 存档和用户昵称。

## 2026-12-18 资料卡下班倒计时与下班提醒
资料卡主页面新增「距下班」倒计时，按 8:00:00 减今日工时（`seconds`）计算，到 8 小时显示 00:00:00，超出后显示负值如 `-00:12:00`；资料卡打开时每秒刷新，暂停计时后倒计时同步停住。`tick()` 新增两条每天一次的提醒（仅计时进行中且无锁屏/休眠 blockers 时）：17:50–20:45 之间若倒计时小于 5 小时（今日工时超过 3 小时）说「要上厕所准备下班了～」；20:45 起说「上厕所、关单，准备下班啦～」。已用 UserDefaults 键 `offWarn.日期`、`offClose.日期` 记录当天是否已提醒。`stats` 由两格改为三格等宽。备份 main.swift.before-offwork-1797579562。Swift typecheck、内嵌脚本语法、DOM 模拟通过；dev.sh 已重建重启；实机时间触发与卡片显示待人工确认。

奶茶鼠已取消手动和待机摊平，保留睡眠和其他形象的摊平动作。

## 奶蛙
新增奶黄色圆肚奶蛙和黄绿主题，12 个专属动作分配至五种性格、工作待机和互动。接入菜单、好友快照、悬垂拖动、休息和探头。已检查 Swift 类型、动作覆盖和 WebKit 动作预览，跨设备好友显示待实机验证。
已核对资料卡与六形象菜单，校正托腮和抱头时的手部位置及侧躺边界。

## 奶蛙待机更新
站姿增高约 9%，保留原有坐姿、马步和圆肚比例。新增 12 个搞笑动作，专属动作共 24 个，按五种性格分配并缩短奶蛙待机间隔。17 点后增加举牌下班的概率。

## 薪资猫日常待机
新增 12 组动作和表情，现有 36 个专属动作。按性格分配，午间更常偷啃面包和犯困，17 点后更常盯钟，计时中更常盖章和搬文件。已检查六种形象的待机覆盖和 WebKit 关键帧。

## 大耳狗的相册（已由每日来信替代）
新增专属右键和状态栏入口。云端少年系列共六幅本地 PNG，支持缩略图、整图、左右翻页和 Esc 返回。

大耳狗菜单入口简化为「相册」，保留窗口标题与六幅插画。

## 来自远方的邮件
六种形象共用收件箱，首次运行和后续有运行的本地日期各送一幅插画和短笺，六封后停止。收到时有气泡提示，支持未读标记、已投递邮件翻页与持久化。

## 随机来信
内置 12 幅，按形象优先匹配未收图片，每轮收齐可重新抽取。应用定期检查 distant-mail 的静态目录并缓存新画，不提交用户信息。旧版本需更新客户端。

## 暂停自动创作
已卸载并禁用 local.cloudpaw.daily-art，dev.sh 不再恢复任务。创作者本机开发版按实际收信历史计算，剩余不超过 3 张时每批气泡提醒一次，信箱标题持续显示余量。用户每日来信照常。

## 2026-12-21 美美绵绵
新增羊年形象、资料卡配色、八个新春动作、性格待机与点击拜年。待实机目测探头、拖动和装饰叠加。

美美绵绵改为仰头侧身、单侧大螺旋花角、象牙白到杏橙渐变，调整侧脸表情和探头位置。
在 Chrome 渲染检查侧身待机与拜年关键帧，校正笑眼和嘴的位置。
绵绵改为点头拜年、梅开迎春与歪头求摸，去掉双手，分出前后小脚。

## v1.4.0 · 2026-12-21
整合奶蛙、美美绵绵、来信与好友资料卡，内置 12 幅插画，支持 macOS 13+ 双架构。

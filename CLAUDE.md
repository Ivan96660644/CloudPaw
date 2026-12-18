# CloudPaw 维护说明（CLAUDE.md）

本文件与 AGENTS.md 配合使用：AGENTS.md 记录产品行为红线，本文件记录接手后的开发规范、环境现状和发布流程。执行前以当前源码、Git 和线上状态为准；历史交接见 dist/CloudPaw-Claude.md 和 PROJECT_STATUS.md。

## 项目概况

- 目录：`/Users/ivan/CloudPaw.jhXwwE`，公开仓库 `https://github.com/Ivan96660644/CloudPaw.git`，分支 `main`，无强推。
- 当前基线：`v1.3.3`（标签 `v1.3.3`），历史标签 `v1.1.0`、`v1.2.0`、`v1.3.0`、`v1.3.1`、`v1.3.2`。
- 客户端：单文件 `main.swift`（约 3400 行，macOS 13+，Intel 与 Apple Silicon），直接 `swiftc -module-name CloudPaw` 编译，无 Xcode 工程或 Swift Package。Swift 用 Cocoa、Carbon.HIToolbox、WebKit、CryptoKit 管理窗口、菜单、行为概率、工时、金币、计时与 MQTT；内联 HTML/CSS/SVG/JS 负责形象、表情、动画和命中测试，Swift 通过 `evaluateJavaScript` 与 `WKScriptMessageHandler` 双向通信。禁止把用户输入直接拼进 JS/HTML。
- 云端：`worker/` 为 Cloudflare Workers + D1 工单板（`cloudpaw-board`，绑定 DB，表 `ticket`、`vote`），线上地址 `https://cloudpaw-board.cloudpaw-ivan96660644.workers.dev`，POST `/board`，操作 `list`/`add`/`vote`，15 天滚动下榜。
- 本地后台：`ticket-server/` 为 Python 3.11+ Flask/Waitress（127.0.0.1:8765），数据与 Excel 在 `ticket-server/data/`，不提供下载路由。

## 本机环境（接管时核实）

- macOS 26.6.2 arm64，Swift 6.3.3，`xcrun --show-sdk-path` → `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk`，Node 26.13.1 / npm 11.20.0，Python 3.14.7。
- 未安装 `gh`；Git 推送权限已用 `git push --dry-run origin main` 核实可用（osxkeychain 凭据）。GitHub Release 若继续用 REST API，发布前先确认令牌具备 repo 写权限，或安装并登录官方 `gh`。不要打印凭据。
- Cloudflare 已通过 Wrangler OAuth 登录（`worker/` 下 `npx --no-install wrangler whoami`），账号 ID `7765830341a656a156e35a3e86c1d016`，令牌含 `workers`、`workers_scripts` 写权限。D1 `cloudpaw-board` 存在（uuid `6e5ea025-34d0-43da-94c0-65e9aff287b8`）。`worker/wrangler.production.json` 已在本机且被忽略，模板 `wrangler.json` 是占位 ID，不要覆盖生产配置。
- `ticket-server/.venv` 当前不存在，系统 Python 缺 flask/waitress/openpyxl；要跑本地后台需按 ticket-server/README.md 建虚拟环境。
- 开发版监听器 `./dev.sh` 常驻（只重启本目录实例），当前运行的是 `/Users/ivan/CloudPaw.jhXwwE/CloudPaw`。开发二进制的偏好域是 `CloudPaw`（打包版是 `local.cloudpaw.pet`），两套数据互不影响。

## 开发流程（每次改动都要做）

1. 先 `git status -sb`、`git log -1 --oneline`、`git fetch origin --tags`，对比 `HEAD` 与 `origin/main`。不要重置工作区或强推。
2. 修改 `main.swift` 前备份为 `main.swift.before-<主题>`（或带时间戳），不要覆盖或删除已有备份。
3. 小步修改并观察 `./dev.sh` 编译结果；失败时保留运行中的旧版，修好再测。`dev.sh` 只用 `pgrep` 定位本目录实例，不使用 `killall`。
4. 每次改动同步 `PROJECT_STATUS.md`（按主题追加，区分「已编译/模拟通过」和「实机人工验收」）；约定变化更新 `AGENTS.md`，使用方式变化更新 `README.md`。
5. 提交前 `git diff --check`，只暂存本次文件，复核 `git diff --cached`。仅在用户要求时提交/推送。
6. 改完回复里说明：改了什么、编译/测试结果、哪些需要实机确认。

## 验证方式

- Swift 编译成功不等于内嵌 JS 正确：改到 `petHTML`、`profile` 的 HTML 或游戏页脚本时，提取 `<script>` 用 `node --check` 检查语法，并在 WKWebView 中实测。
- 需要实机检查的重点：菜单、动画、切窗探头、拖动悬垂、透明穿透、计时、快捷键、六种形象（果冻/线条/薪资/奶茶/大耳狗/奶蛙）、单击资料卡、右键菜单、隐藏心情页、连点阶段、睡眠唤醒、淡爪握持、小游戏。
- 后端：`cd worker && npm test`（Miniflare 隔离 D1，覆盖新增、重复、投票、下榜、无归档路由）。当前已通过。部署前也先 `npm test`。
- Python 后台：建 `.venv` 后运行 `python test_board.py`。
- 不清理用户偏好重测：保留 `yyyy-MM-dd`、`minutes`、`water`、`eyes`、`paused`、`follow`、`petName`、`toilet.日期`、`refill.日期`、`pawCoins`（含 `balance`、`bond`）、`fixedMood`、`personality`、`cloudID`、`accessory`、`inkCat`、`salaryCat`、`ticketHost`、`counterHashes`、`counterLocal`、`fiveStandings`、`friendAliases`、`offWarn.日期`、`offClose.日期`、`milkMouse`、`cloudPup`、`fiveExcel`、`whackBoard`、`hideFromFriends`、`lastReleaseCheck` 等键及类型。

## 源码地图（main.swift，按符号搜索）

| 入口 | 内容 |
|---|---|
| `releaseVersion`、`checkRelease`、`installRelease`、`runTool`、`updateMenuTitle` | 版本号、GitHub 更新检查与应用内一键更新（下载 zip → ditto 解压 → 校验 Info.plist 与 codesign → 辅助脚本等本进程退出后替换 .app 并 `open`）；顶部 `let releaseVersion = "X.Y.Z"`，package.sh 用 awk 读取 |
| `themed`、`inkCSS`、`petHTML`、`frame`、`expression`、`payScene`/`pupScene` | 六套形象（果冻/线条/薪资/奶茶/大耳狗/奶蛙）、SVG、CSS/JS 动画、命中测试、道具层 |
| `traits`、`faces`、`gestures`、`signatureFaces`、`salaryActions`/`salaryPools` | 表情池、性格节奏、菜单排序 |
| `tick`、`suspend`、`CoinWallet`、`IdleClock`、`TapSeries`、`SecretClicks` | 工时计时、锁屏睡眠、提醒、金币、空闲与连点 |
| `Profile`、`Actions`、`Touch` | 资料卡/右键面板/菜单栏、快捷键、点击拖动；`display`/`petStatusIcon`/`offShort` 绘制菜单栏图标与离下班倒计时 |
| `anchor`、`behave`、`render`、`performEmote`、`recallCat`、`registerRecall` | 窗口吸附、性格行为、30 FPS 渲染、找回 |
| `PawRoom`、`FiveWindow`、`Community`、`Visit`/`Visitor`/`GuestInfo`、`BreakWindow`、`Tickets`、`GlassEffect` | 五子棋、社交/访客（含金币好感卡、右键菜单、告状）、工作受气包、工单板、敲屏特效 |

菜单与 JS 消息编号要同步：资料卡/右键面板事件 ID 在 `Profile.userContentController` 与 HTML 脚本两边成对修改；形象 70–75，表情 100+ID，提醒 1000 起。新增访客/动作字段时保持旧客户端 `Visitor` 可选字段兼容。

## 发布流程（仅在用户要求发版时执行）

1. 核对 GitHub 最新正式版和远端标签；只改 `releaseVersion` 数字，更新 `PROJECT_STATUS.md`/`README.md`，完成验证。
2. 仓库根目录 `./package.sh`（arm64+x86_64 lipo，临时签名，生成 `dist/CloudPaw-macOS.zip`）。检查 `unzip -t`、`unzip -Z1`、`shasum -a 256`。包内只应有应用及元数据。未做 Developer ID 与公证，向用户说明。
3. 准备 `dist/release-notes.md`（功能、兼容性、临时签名、工单公开提醒、SHA-256），提交并 `git push origin HEAD:main` 核对远端。
4. 发布正式 Release：标签 `vX.Y.Z`，附件名固定 `CloudPaw-macOS.zip`，目标为同一提交。本机无 `gh` 时可在内存中用 GitHub REST API（先确认令牌权限），不打印凭据、不依赖临时脚本。只推代码或标签不会发布安装包，项目没有自动发布 CI。
5. 发布后验证匿名下载与更新接口一致：
   ```sh
   tmp=$(mktemp -d)
   curl -fsSL "https://github.com/Ivan96660644/CloudPaw/releases/latest/download/CloudPaw-macOS.zip" -o "$tmp/app.zip"
   cmp "$tmp/app.zip" dist/CloudPaw-macOS.zip
   ditto -x -k "$tmp/app.zip" "$tmp"
   codesign --verify --strict "$tmp/CloudPaw.app"
   lipo -archs "$tmp/CloudPaw.app/Contents/MacOS/CloudPaw"
   ```
   并确认 `releases/latest` 的 `tag_name` 与 `Info.plist` 版本一致。
6. 回复用户：版本号、提交、发布页、固定链接、SHA-256、未验证项（公证、真实工单鉴权、D1 到私有表格归档等）。

## 云端与隐私红线

- 默认工单服务是公开试用板，禁止上传本地历史、真实工单、内部地址或个人敏感信息；测试用虚构数据。工单不经过公共 MQTT。
- 公共社交/棋局走 `wss://broker.emqx.io:8084/mqtt`（非自有服务器），对局与访客资料用 CryptoKit AES-GCM 加密；反击名单只同步摘要，不在公共频道发布宠物 ID、反击原文或工单。
- 严禁提交或打包：`ticket-server/data/`（sqlite、xlsx、key、private.json）、`worker/wrangler.production.json`、`.env`/`.dev.vars`、`.wrangler`、node_modules、`dist/`、`main.swift.*` 备份、CloudPaw 可执行文件、令牌、OAuth 文件。保持 `.gitignore` 现状。
- Google 私有表格归档（private_sync.py）仅所有者可用，需单独 OAuth；不要把账号、私表链接、OAuth 文件或密钥写入源码、文档或聊天。
- 部署 Worker：`cd worker && npm test && npx wrangler deploy --config wrangler.production.json`；不新建数据库替换原库；改表先备份并评估迁移回滚。上线后用虚构 `user`（≥16 字符）做只读 `list` 检查 HTTP 200 与 `rows`。

## 与用户沟通

使用中文；汇报时明确区分「已验证（编译/测试/接口）」与「待实机/人工验收」，不把规划写成已上线功能。

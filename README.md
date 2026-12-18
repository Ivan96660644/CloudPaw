# CloudPaw

macOS 桌面猫咪。支持果冻猫、线条小猫和薪资猫三套形象、五种性格、工时与健康提醒、金币互动、单机及联网五子棋。

右键 → 形象 → 薪资猫，打开「表情与动作」可预览 12 个专属动作。拖动小猫可以把它拎起来。

## 使用

[下载最新版本](https://github.com/Ivan96660644/CloudPaw/releases/latest/download/CloudPaw-macOS.zip)。解压 CloudPaw-macOS.zip，把 CloudPaw.app 拖到「应用程序」后打开。需要 macOS 13 或更高版本。开发测试包只有本机临时签名，未经过 Apple 公证，macOS 可能阻止打开。仅使用来自可信来源的副本。

- 单击摸猫，第 1～3 次开心，第 4～6 次不耐烦，第 7 次起晕倒。间隔超过 1.5 秒重新开始。
- 双击打开资料卡。右键切换形象和性格。睡眠时连点三次唤醒。
- 使用 Command 加反斜杠键找回猫咪，也可以点击顶部菜单栏的工时。
- 数据通过 UserDefaults 保存在本机。打包版和开发版使用各自的偏好设置。
- 联网五子棋通过 EMQX 公共服务中转，双方使用同一随机长码。请勿使用个人密码。

## 开发和打包

安装 macOS 的 Xcode 命令行工具后，在项目根目录运行 ./dev.sh 监听源码并自动重启。运行 ./package.sh 构建通用版 dist/CloudPaw-macOS.zip。仓库不跟踪本地备份和构建产物。分享时只需发送 ZIP 文件。

## 好友与小游戏

右键进入「找好友」，复制宠物 ID 给可信好友。对方输入 ID 邀请你的分身。双方要运行支持这个功能的版本并联网。分身使用邀请时的昵称、性格、造型和配饰，聊天和切磋在邀请者的电脑上播放。可以在「找好友」关闭邀请或送走访客。

右键进入「排行榜」查看五子棋的单机和联网胜局。统计从支持计分的版本开始。工作受气包已移到「小游戏」。在猫咪上 1.5 秒内右键三次可访问心情与反击名单。不要在同步名单中填写敏感信息。

社交功能会在启动时连接公共 EMQX 中转。中转保留匿名战绩和反击名字的摘要，短名字摘要可能被猜出。榜单来自客户端上报，未经独立审核。公共中转可能中断或清除保留数据。好友外观回复使用宠物 ID 派生的密钥加密，请勿公开 ID。

「小游戏 → 让人暴躁的工单」打开即进入列表，默认使用 Cloudflare Workers + D1 公开试用板。任何人都可读写近 15 天的内容，历史保留，请只提交虚构测试数据。云端记录不写入本地 Excel 或 Google 表格。工单不经过公共游戏中转。

打包版在启动后和持续运行期间每天检查 GitHub 最新正式版，发现新版本会提示打开下载页。也可在顶部菜单栏点「检查更新」。退出旧版后用新版本替换应用，保留原有的应用标识和偏好设置。

## 维护

- 云端使用 worker 目录。执行 npm ci 和 npm test 后，用自己的 D1 ID 替换 wrangler.json 内的占位符，将结果保存为不入库的 wrangler.production.json。初次运行 npx wrangler d1 execute DB --remote --config wrangler.production.json --file schema.sql 建表。执行 npx wrangler deploy --config wrangler.production.json 发布。保持服务地址和接口兼容时无需重新分发客户端。
- 本机 Python 后台见 [开发说明](ticket-server/README.md)。如需本机测试，可将应用的 ticketHost 偏好设为 http://127.0.0.1:8765。
- 客户端发布时递增 main.swift 的 releaseVersion，运行 ./package.sh 后将 dist/CloudPaw-macOS.zip 附到同一提交的 GitHub 正式 Release，标签为 v 加三段版本号。

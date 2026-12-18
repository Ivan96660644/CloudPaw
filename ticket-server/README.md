# 让人暴躁的工单

运行一个共享后台，数据保存在服务器的持久目录。请用专门的团队服务地址，禁止使用公开游戏频道或把数据目录打包发给其他人。

## 运行

在 ticket-server 目录执行以下命令，需要 Python 3.11 或更高版本。

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python server.py
```

服务只监听 127.0.0.1，默认端口 8765，可通过 PORT 修改。停止后台后工单和 Excel 仍留在磁盘。

## 部署

将 server.py 与 requirements.txt 放到团队服务器上。以普通用户运行单进程，配置进程管理器保持服务常驻。设置 CLOUDPAW_DATA 为持久化的私有目录，默认是 server.py 旁的 data。定期备份整个目录。反向代理仅开放 /board，通过 HTTPS 提供服务。域名及证书由服务器管理员配置。不要把 data 设为网站静态目录。

客户端打开即请求列表，默认连接 http://127.0.0.1:8765，团队部署时设置客户端 ticketHost 为统一 HTTPS 根地址。任何能连接服务的人均可查看近 15 天工单、发布和投票，内部工单请限制在可信网络内。每份宠物存档每张工单可投一次票，不具备实名或跨设备去重能力。

## 私有归档

后台已移除 /archive.xlsx。数据目录必须仅允许运行后台的系统账号访问。ITSM 字段只展示地址，不检查目标访问权限。在线归档只允许指定所有者账号访问，团队邀请码不授予表格权限。

可选私有同步使用单独的 private_sync.py 进程。仅在所有者信任的机器上运行。将 Google Cloud 桌面应用 OAuth 配置文件保存在 data/desktop.json，启用 Google Sheets 和 Google Drive API。data/private.json 中的 owner 指定账号，sheet 指定目标私有表格 ID。不要提交或分发 data 目录。

```sh
.venv/bin/python -m pip install google-auth-oauthlib openpyxl
.venv/bin/python private_sync.py --authorize
```

首次授权会请求读取 Drive 元数据和编辑 Google 表格，请核对账户及权限。授权后再次运行可省略 --authorize。每 15 秒检查本地文件变化，有更新才核验权限并写入。所有者不匹配或存在其他共享权限时停止。工作表仅用于归档，不要手动更改排序或编辑数据。

工作簿含工单和投票两个工作表，时间为 UTC。数据库 tickets.sqlite 是原始记录，每次新增、投票和服务启动都会自动重建 CloudPaw.xlsx。请勿直接编辑导出文件。服务不提供归档下载。Google 表格自动更新需要单独启动并授权同步进程。

## 验证

```sh
.venv/bin/python -m pip install openpyxl
.venv/bin/python test_board.py
```

测试使用临时目录，不改动实际的工单或凭据。

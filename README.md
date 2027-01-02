# wnmmp

- window+nginx+mysql+mongodb+php绿色集成开发环境（mongodb、mongosh、mysql、nginx、php）。
- 双击"install.bat"时会自动装好 Microsoft Visual C++ 运行库（php 要运行需要它）：注册表里已装就直接跳过，未装则静默运行 bin\VC_redist.x64.exe，全程不用点任何对话框；随后"install.bat"自动下载相关组件并自动完成初始化。
- 安装完成后，会将bin/composer/目录添加到系统环境变量。

### 当前版本说明：
wnmmp 是一个基于 Windows 的 Nginx、MySQL、MongoDB 和 PHP 的集成环境包。它提供了一整套用于 Web 开发和部署的工具和服务，适用于快速搭建本地或生产环境。

### 运行说明
wnmmp 提供了一系列脚本和工具来管理服务和组件。以下是主要功能和操作指南：

#### 主要组件
- **Nginx**：高性能的 HTTP 服务器和反向代理服务器。
- **MySQL**：广泛使用的关系型数据库管理系统。
- **MongoDB**：NoSQL 数据库，适用于处理大量非结构化数据。
- **PHP**：流行的服务器端脚本语言，适用于 Web 开发。
- **RoadRunner**：**可选**的站点级 PHP 后端（`wnmmp.ini` 的 `rr` 留空即完全不装），装了之后每个登记为 rr 的站点单跑一个 `rr.exe`，见下面「RoadRunner 后端」。

#### 常用脚本
- `install.bat`（要正常使用，必须先执行一次install.bat）：自动补齐 VC++ 运行库（系统已装就跳过，不再弹安装/修复窗口）并下载对应组件,并自动完成初始化（mongodb和mysql数据库账号默认为root，密码默认为：xqkeji.cn。）。
- `start.bat`：启动所有服务（Nginx、MySQL、MongoDB、PHP），结束后附带一次新版本提示（见 `bin\check-update.bat`）。
- `stop.bat`：停止所有服务。
- `install_service.bat`：右键install_service.bat"以管理员身份运行”,可以将服务安装为 Windows 服务。
- `uninstall_service.bat`：右键uninstall_service.bat"以管理员身份运行”,可以卸载 Windows 服务。
- `bin\make-ssl.bat`：签发本地受信证书。站点配置出厂就是 443 https（80 只做 301 跳转），缺证书时 nginx 起不来，所以 `install.bat` 末尾会自动执行一次，详见下面「启用 HTTPS」。
- `bin\check-update.bat`：只读地检查有没有更新的 wnmmp 版本——拿仓库根 `VERSION` 与本机安装目录的 `VERSION` 比大小，不下载任何包、不改任何文件。`start.bat` 启动完成后自动跑一次，也可单独执行。取不到远端值就打印 `[skip]`，永不阻断启动；不想提示：`set WNMMP_SKIP_UPDATE_CHECK=1`，或在 `tmp\` 里新建 `update-off` 文件。`VERSION` 由 `bin\release.sh` 在每次打标签时更新，所以老版本的安装目录里没有这个文件，此时只报告「本机版本未记录」。远端探测与版本比较的本事在 `bin\update-util.bat`，`upgrade.bat` 用的是同一份，所以两者不会各说一套。
- `upgrade.bat`：把新版本装到当前目录的**同级新目录**，并迁移本机数据与配置，当前目录一字不动，新版跑不通还能继续用旧目录的 `start.bat` 回退。为什么不原地覆盖：`data\mysql`、`data\mongodb`、`www\` 是本机跑出来的状态，得整份留着才能一句话回退。流程：读仓库 `VERSION` 定目标版本（`set WNMMP_UPGRADE_VER=<目标版本>` 指定；内网 `set WNMMP_UPGRADE_URL=` 指向自己的 zip）→ 确认没有 wnmmp 进程在跑（数据目录被 mysqld/mongod 占用时复制出来的是坏数据）→ 依次试 `WNMMP_UPGRADE_URL`、ghproxy.net、ghfast.top、github 下载该 tag 的 zip，`unzip -tqq` 验完整性，中途断了重跑会续传 → 把发布文件写进新目录 → 迁移 `data\mysql`、`data\mongodb`、`www\`、`tmp\skipped.lst`（本机那份为准）→ `etc\` 用 `bin\upgrade-etc.ps1` 分级：新版出厂的文件一律按新版落定，本机跟它不一样的只报名字（旧目录那份原样留在那儿，手工改过就拿它对照），本机独有的才带过来，也就是 `bin\add-site.bat` 写的站点 vhost（`etc\nginx\conf.d`）和 `bin\make-ssl.bat` 生成的证书（`etc\nginx\ssl`）；`etc\nginx\php_processes.conf` 是 start.bat 生成的，沿用新版那份 → 用 `bin\upgrade-paths.ps1` 把 `etc\` 下 nginx vhost、`php.ini` 里的旧安装根路径改写成新目录（次序不能颠倒：带过来的 vhost 写的就是旧安装根路径，得先落进新目录再改写）→ 用 `bin\upgrade-ini.ps1` 合并 `wnmmp.ini`：组件版本键 `nginx/mysql/mongodb/mongosh/php/xqkeji` 用新版（升级要换的正是这些），`rr=`、`rr_sha256=`、`rr_url=` 这类本机键和以后新增的键从旧目录带过来 → 用 `bin\upgrade-links.ps1` 按原目标重建站点 `vendor\xqkeji\` 下的目录联接（composer 的 path 仓库是目录联接，robocopy 只能跳过它们，不重建就等于在新目录里少了那几个包；目标已不存在的只重建不改指向并给出个数——源码树挪过位置的话要把站点 `composer.json` 的 path 仓库改成新位置再跑 `composer install`）→ 打印下一步。**之后还要在新目录以管理员身份跑一次 `install.bat`**：发布包只含仓库跟踪文件，nginx/mysql/mongodb/php 这些组件按新版 `wnmmp.ini` 现下；要开机自启就先在旧目录 `uninstall_service.bat` 释放 `wnmmp-*` 服务、再在新目录 `install_service.bat`（服务里记死的是安装路径）；`wnmmp.ini` 的版本键已由 `bin\upgrade-ini.ps1` 按新版落定、本机键按旧目录带过来，不用再手工对照。非交互：`set WNMMP_UPGRADE_YES=1`。


#### 配置文件
- **Nginx**：`etc/nginx/nginx.conf`
- **MySQL**：`etc/mysql/my.ini`
- **MongoDB**：`etc/mongodb/mongo.conf`
- **PHP**：`etc/php/php.ini`
- **PHP-CGI 多进程**：`etc/php/php-cgi.conf`（`processes` 进程数，默认 4；`port` 第一个进程的端口，默认 9000，第 i 个进程监听 port+i-1）。nginx 的 `etc/nginx/php_processes.conf` 由脚本按这份配置自动生成，不要手工编辑。
- **RoadRunner（可选）**：`wnmmp.ini` 的 `rr` 填版本号（`3.3.2` 或 `v3.3.2` 都行）才会下载 `rr\rr.exe`，留空即整个后端不参与；`rr_sha256` 可选填发布包摘要，`rr_url` 可选填自己镜像的完整下载地址。站点的实际端口不在这里，在 `etc\nginx\conf.d\<站点>.conf` 的登记行里，见「RoadRunner 后端」。
- **HTTPS**：`etc/nginx/nginx.conf` 的 http 层出厂就带 `include ssl.conf;` 与 `include http_redirect.conf;`；`etc/nginx/ssl.conf` 是证书路径与 TLS 参数，`etc/nginx/http_redirect.conf` 是 80 上做 301 跳转的 server 块，虚拟主机默认 `listen 443 ssl`。证书文件在 `etc/nginx/ssl/`（不入库），要 `install.bat` 或 `bin\make-ssl.bat` 现签。
- **目录禁止执行 PHP**：`etc/nginx/php_no_exec.conf`（`asset/`、`upload/` 目录里的 php 文件一律不解析执行，返回 403）。`etc/nginx/conf.d/` 下每个虚拟主机都要在 `location /` 里面、`location ~ \.php$` 之前加一行 `include php_no_exec.conf;`——顺序不能换，放在 server 层也拦不住 php 处理块。

#### 日志和数据
- **日志目录**：
  - `logs/mysql/`
  - `logs/mongodb/`
  - `logs/nginx/`（访问日志按年月分片：全局 `access-2026-12.log`，`bin\add-site.bat` 登记的站点是 `<站点>-access-2026-12.log`；错误日志按站点单文件 `<站点>_error.log`——nginx 的 `error_log` 不接受变量，做不了分片）
  - `logs/php/`
  - `logs/rr/`（RoadRunner 站点后端，每个站点两份：`<站点>.log` 与 `<站点>.php.log`；未启用 rr 时不会有这个目录）
- **数据目录**：
  - `data/mysql`（MySQL数据库数据目录）
  - `data/mongodb`（MongoDB数据库数据目录）
  - `www/default/`（默认网站根目录）

#### 第三方工具
- `RunHiddenConsole.exe`：用于在后台运行控制台程序。
- `nssm.exe`：用于管理 Windows 服务。
- `wget.exe` 和 `unzip.exe`：用于下载和解压文件。
- `bin\mkcert.exe`：生成本地受信 HTTPS 证书（BSD-3-Clause，许可证见 `bin\mkcert\LICENSE`）。
- `rr\rr.exe`：RoadRunner 二进制（MIT），仅在 `wnmmp.ini` 的 `rr` 填了版本号时由 `bin\download-rr.bat` 下载，可选的站点级 PHP 后端。

#### 使用方法
1. **下载和安装**：
   - 要使用前必须先执行一次 `install.bat`：补齐 VC++ 运行库（注册表里已装就跳过，未装则静默安装 bin\VC_redist.x64.exe）、下载所有组件,并自动完成初始化。最后一步会自动签发 https 本地证书（站点配置出厂就是 443，80 只做 301 跳转），详见下面「启用 HTTPS」。
2. **启动服务**：
   - 运行 `start.bat` 启动所有服务。
3. **停止服务**：
   - 运行 `stop.bat` 停止所有服务。
4. **安装Window服务**：
   - 右键`install_service.bat`"以管理员身份运行”可以将服务注册为 Windows 服务，默认开机启动。
5. **卸载服务**：
   - 右键`uninstall_service.bat`"以管理员身份运行”可以卸载已注册的 Windows 服务。


#### 启用 HTTPS
- 站点配置出厂就是 https：`etc\nginx\conf.d\*.conf` 是 `listen 443 ssl`，`etc\nginx\nginx.conf` 的 http 层带着 `include ssl.conf;` 与 `include http_redirect.conf;`。仓库里不含证书，所以**没跑过证书这步之前 nginx 起不来**（`nginx -t` 会报加载证书失败）。
- `install.bat` 的最后一步会自动运行一次 `bin\make-ssl.bat`：用自带的 `bin\mkcert.exe`（BSD-3-Clause，已随包放在 bin 目录，不需要联网下载）创建本地根证书并装入**当前用户**信任库（不需要管理员权限），签发 `etc\nginx\ssl\wnmmp.pem` / `etc\nginx\ssl\wnmmp-key.pem`，再跑 `nginx -t` 自检。手工执行同一个命令即可，证书已在位时不改配置、也不重签。
- 证书签发给 `localhost`、`127.0.0.1`、`::1`、`*.xqkeji.dev`（通配符只有一级，正好覆盖 `crm.xqkeji.dev` 这类本地域名）。`*.xqkeji.dev` 的子域名用 `bin\add-site.bat` 自动登记（nginx 配置 + hosts + 重载），见下面「新增本地站点」。
- 443 提供 https，80 只负责跳转：`etc\nginx\http_redirect.conf` 把 http 请求 301 到 `https://$host$request_uri`，即同一个域名同一个路径，不再有明文访问。`start.bat`、`stop.bat`、`install.bat` 会自己识别当前是 443 还是 80，不用改端口配置。
- 切换前先探测 443 和 80：占用者不是 nginx 就拒绝继续，并指明是哪个程序（IIS 的 W3SVC、IIS Express、VMware NAT 或其他 web 服务），停掉后重新运行即可；占用者是 nginx 则放行——`install.bat` 开头本来就会先停掉所有 nginx。同时跑着另一份 wnmmp 时两份会互相抢 80，先在那一份里 `bin\make-ssl.bat disable` 或者直接停掉它。
- 证书签不出来（或端口探测失败）且 `etc\nginx\ssl` 里确实没有证书时，`bin\make-ssl.bat` 会自动把配置退回 80 并说明原因，保证站点还能用 http 访问；处理完再运行一次就回到 443。
- `bin\make-ssl.bat renew` 只重新签发证书，不动配置；`disable` 让站点回到 80（两行 include 含 80 跳转一并撤销，就是本仓库改动之前的那份配置），证书保留；`uninstall` 回到 80 并从信任库移除根证书、删除 `etc\nginx\ssl` 里的证书文件。
- Firefox 用自己独立的证书库，装完根证书要重启浏览器才生效；命令行 curl、PHP 的 `openssl_verify` 读不到系统信任库，需要把 mkcert 输出提示的根证书目录（默认 `%LOCALAPPDATA%\mkcert`）里的 `rootCA.pem` 配给 `curl.cainfo` / `openssl.cafile`。


#### 新增本地站点
- `bin\add-site.bat <name> [project-dir]` 一条命令登记一个本地站点：生成 `etc\nginx\conf.d\<name>.conf`（443 ssl、`server_name <name>.xqkeji.dev`、root 指向项目的 `www` 目录、`fastcgi_pass php_processes`、带 `include php_no_exec.conf;`），往 hosts 追加 `127.0.0.1 <name>.xqkeji.dev`，`nginx -t` 通过后 `nginx -s reload`，不用 stop/start。
- `project-dir` 省略时取 `www\<name>`；站点入口目录必须是 `<project-dir>\www`，不存在就报错，不写任何配置。例：`bin\add-site.bat crm`、`bin\add-site.bat crm "D:\wnmmp\www\crm"`。
- 项目放在 `www\<name>`，不要放进 `www\default\`：`default.conf` 的 root 就是 `www/default`，它接的是 `https://localhost/` 与 `https://127.0.0.1/`，项目塞进去等于同一份代码又被默认站点服务一遍（`https://localhost/<name>/`）。检测到这种位置时脚本会警告，配置照常生成。
- **幂等**：`<name>.conf` 已存在、或 `<name>.xqkeji.dev` 已被 `conf.d` 里其它配置使用，就跳过生成；hosts 里已有该域名（大小写不同、与其它域名写在同一行都算已有）就跳过追加。重复执行不会覆盖手工改过的配置。
- 写 hosts 需要管理员权限：脚本先直接尝试，被拒绝就弹一次 UAC 提权重试；仍失败会提示手工加那一行，已生成的 nginx 配置不受影响。
- `nginx -t` 不通过时会删掉刚生成的配置再报错，原有站点不受影响；还没签证书时只提示先跑 `bin\make-ssl.bat enable`。
- fast-admin 用 `composer create-project` 建项目时会自动向上找到本脚本并执行，不需要手工跑。
- 装了 RoadRunner 时，脚本会多问一句「PHP 后端 [cgi/rr]」（直接回车用 cgi，即原有行为）。选 `rr` 需要项目根自带 `.rr.yaml` 与 `psr-worker.php`（fast-admin 骨架都有），否则报错退出，不会替你生成；脚本化执行用环境变量 `ADD_SITE_BACKEND=cgi|rr` 免交互。详见下面「RoadRunner 后端」。

#### RoadRunner 后端（可选，一站一进程）
- `wnmmp.ini` 的 `rr` 填了版本号，`bin\download-rr.bat` 就把官方 release 里的 `rr.exe` 装到 `rr\`（发布物只有 GitHub，所以先试两个国内代理再直连；`rr_url` 可整条覆盖）；`bin\add-site.bat` 选 `rr` 后端时，本站多一个 rr 进程接管 `.php`，nginx 仍负责 TLS、静态文件和上传目录拦截，形态与 dnmmp / lnmp 一致。
- **为什么不能一个 rr 进程服务多个站点**：上游 http 插件在 container/plugins.go 里只注册一次，全进程只有一个 worker pool；骨架的 `psr-worker.php` 又用进程级 `const APP_ROOT` 定位项目。隔离粒度是进程，不是请求。所以 http 端口从 `8080-8099` 里挑，RPC 端口恒为 http+100：一次分配定两个地址，两个 rr 进程不会抢同一个 `tcp://127.0.0.1:6001`（实测第二个会 `bind: Only one usage of each socket address` 直接退出）。
- **本仓库不生成也不改写** `psr-worker.php` 与 `.rr.yaml`：这两份属项目骨架（`xqkeji/fast-admin` 自带，随 `composer create-project` 落地）。宿主形态靠 `.rr.yaml` 里的 `${RR_COMMAND:-…}` 等占位切换，由启动方给环境变量，因此同一份骨架文件容器与宿主通用。wnmmp 提供的是五个：`RR_COMMAND`、`RR_ADDRESS`、`RR_RPC_LISTEN`、`RR_UPLOADS_DIR`、`XQ_TRUSTED_PROXIES`（后者必须是 `127.0.0.1/32`，同机 nginx 反代时 worker 拿到的对端就是它，不设等于日志与限流全记成回环地址）。
- **账本是站点配置头部那一行**，没有独立状态文件：
  `# PHP backend: rr http=127.0.0.1:8081 rpc=tcp://127.0.0.1:8181 dir=F:\wnmmp\www\<站点>`
  `dir` 是项目根（nginx root 的上一级）。`start.bat`、`stop.bat`、`install_service.bat`、`uninstall_service.bat` 都通过 `bin\rr-util.bat` 读这一行；删掉站点配置就同时删掉了后端登记，不会留孤儿。改端口只改这一行，再 `stop.bat` / `start.bat`。
- **进程与日志**：`start.bat` 用 `RunHiddenConsole` 起前台进程，工作目录切到项目根；注册服务后由 `nssm` 管，服务名 `wnmmp-rr-<站点>`，`AppDirectory` 同样是项目根。日志在 `logs\rr\<站点>.log`（rr 自身，nssm 轮转 10MB）与 `logs\rr\<站点>.php.log`（worker 的 PHP 错误：`RR_COMMAND` 里的 `-d display_errors=0` 不能省，否则一个字节写进 stdout 就毁掉本轮 goridge 帧，而 fatal 只能从 error_log 看）。
- **切 443 / 80 不影响 rr 的转发**：`bin\make-ssl.bat` 只把不带端口的回环 `proxy_pass http://127.0.0.1/` 改成 https（那是站点自指本机 nginx），带端口的目标一律不动——rr 站点的 `proxy_pass http://127.0.0.1:8081` 若被改成 https，rr 没有证书只会返回 502。站点配置里的 `listen` 行仍照常两向切换。
- **路径不能带空格**：RoadRunner 把 `server.command` 按空格切词且保留引号，`"F:\p hp\php.exe"` 会被当成 `F:\p`。`bin\rr-util.bat` 因此对 php.exe、项目根、日志目录各做一次 8.3 短名转换；卷关闭了短名生成时脚本明确报错并让该站点留在 php-cgi 上，不会起一个必然崩的进程。
- **开机自启**：以管理员身份运行 `install_service.bat`，它按 conf.d 的登记逐个注册 `wnmmp-rr-<站点>`；`uninstall_service.bat` 反过来按服务名清理，即使站点配置已被手工删除也不会残留。
- 站点从 cgi 换到 rr（或换回去）只影响新生成的配置：已有站点的后端以它自己 conf.d 里的登记行为准，脚本不改别人的文件。

#### 注意事项
- 修改配置文件后，需重启对应服务以生效。
- 日志文件可用于排查服务运行中的问题。

#### 发布与 CHANGELOG
- 发布走 `bin/release.sh`（Git Bash 里执行）：按提交记录生成 `CHANGELOG.md` 的版本段落 → 提交 → 打标签 → 推送，一条命令完成。不带参数即在最近的标签上 patch +1；`--dry-run` 只打印将要写入的段落，`--help` 列全部选项。
- `CHANGELOG.md` 不存在时脚本自动创建；`bin/release.sh --regen` 按全部历史标签重建整份文件（本仓库的历史就是用这条补齐的）。
- 打标签的自动更新靠 `.githooks/reference-transaction`：git 没有 pre-tag 钩子，能在建标签之前中止的只有 reference-transaction（git>=2.34，参数 `prepared` 阶段退出非 0 才拦得住）。所以手工 `git tag 1.3.20` 时，如果被标的那份提交的 `CHANGELOG.md` 里没有 `## 1.3.20` 段落，标签会被直接拒绝并提示改跑 `bin/release.sh 1.3.20`。脚本首次运行会自动 `git config core.hooksPath .githooks`（只想开钩子：`bin/release.sh --install-hooks`）。
- 段落质量取决于提交信息的头一句：写成「主题：做了什么；为什么」，脚本按「：」取主题、按「；」截断，超长在分隔符处收尾，所以详细说明放正文、别塞进标题。


#### 第三方组件许可与协议
- **wnmmp 本体**（脚本、配置等）以 AGPL-3.0-only（GNU Affero General Public License version 3）发布，详见仓库根 `LICENSE` 文件。
- 集成包内附带的第三方组件保留各自许可证，随官方发布物提供；其中：
  - **php-xqkeji**（xqkeji 低代码开发框架 PHP 扩展，二进制 `php_xqkeji.dll`）：采用「双重授权」协议（专有软件）。其二进制随包分发时必须附带 `LICENSE.md` 与 `NOTICES`（含 Phalcon BSD-3-Clause、Zephir MIT 第三方声明）且不得移除。`install.bat` 执行后会把这两个文件安装到 `php/ext/` 目录（与 `php_xqkeji.dll` 同目录）。基于该扩展开发的应用须遵循其双重授权条款：以 OSI 认证开源协议开源用户代码，或向授权方获取商业授权。详见 https://xqkeji.cn/。
  - Nginx / MySQL / MongoDB / PHP / Composer / nssm / RunHiddenConsole 等：各自遵循其官方许可证。

#### 许可证
wnmmp 本体遵循 AGPL-3.0-only 许可证（GNU Affero General Public License，仅第 3 版）。有关详细信息，请参阅 `LICENSE` 文件。

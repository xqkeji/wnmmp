# 更新日志

按版本记录本项目的变更，新版本在上。
段落由 `bin/release.sh` 在打标签时按提交记录自动生成，需要补充说明可以直接改这个文件。

## 1.3.19 - 2026-12-09

### 新增

- 新增 RoadRunner 可选站点后端（一站一进程），php/xqkeji pin 提到 8.5.13 与 v1.3.18 (`3023e91`)
- 新增发布脚本 bin/release.sh 与 .githooks/reference-transaction：打标签自动更新 CHANGELOG (`c96267c`)

### 文档

- 重建 CHANGELOG（按全部历史标签） (`ea38929`)

### 其他

- fix(release): 钩子遮蔽提示读旧目录，空标签段落文案改准 (`f3ae569`)


### 其他

- add-site.bat 增加站点目录约定检查：项目落在 www\default 下时警告（默认站点 root 就是 www\default，https://localhost/ 与 https://127.0.0.1/ 命中的是它，同一份代码还会从 https://localhost/<name>/ 再服务一遍）… (`944ca4f`)


### 修复

- 扩展安装判据改为「存在且版本匹配」：download-php.bat 新增 :ext_version（用已装好的 php.exe 跑 phpversion('ext') 取实际加载版本，带 -d display_errors=0… (`dd8be87`)


### 新增

- 新增 bin\add-site.bat：一条命令登记一个本地站点，生成 etc\nginx\conf.d\<name>.conf（443 ssl、server_name <name>.xqkeji.dev、root 指向项目的 www 目录、fastcgi_pass php_processes… (`1a05de8`)

### 修复

- xqkeji 下载改走 gitcode：gitee 那条路已断，download-php.bat 换成三级 zip 阶梯（gitcode archive → gitcode clone → GitHub archive），不再依赖 tar.exe (`caf3002`)


### 修复

- 启动提速：start.bat 去掉每个组件 3 秒的定长睡眠与"进程名是否存在"的存活判定，改为脚本末尾统一按端口就绪轮询（:wait_all，最多 8 轮），端口占用探测改读一次 netstat 快照（bin\port-util.bat 新增 :port_owner_snap… (`0e157d6`)


### 其他

- 域名与协议：本地测试域名由 *.xqkeji.com 改为 *.xqkeji.dev（make-ssl.bat 的 CERT_HOSTS、crm 虚拟主机 server_name、default 的 proxy_set_header Host，README 与各配置注释同步） (`eb6040b`)


### 其他

- xqkeji升级到1.2.1 (`f3f4497`)


### 其他

- HTTPS：站点配置出厂即 443（nginx.conf 带上 ssl.conf 与 http_redirect.conf，两个虚拟主机 listen 443 ssl、proxy_pass 走 https），install.bat 末步只负责签发证书 (`a392f98`)


### 其他

- HTTPS：安装默认启用 https，站点走 443，80 只做 301 跳转 (`66e81de`)


### 其他

- 版本更新：nginx 1.31.8、mysql 26.10.0、mongodb 9.0.8、mongosh 2.14.2、php 8.5.12-1 (`1036f00`)


### 其他

- HTTPS：新增 bin\make-ssl.bat，用自带的 mkcert 签发本地受信证书并把站点切到 443（只留 443，http 不可用），start/stop/install 自动识别当前端口 (`ac61afa`)
- nginx：新增 etc\php_no_exec.conf 共享片段，禁止 asset 与 upload 目录里的 php 被执行，两份虚拟主机在 location / 内、php 处理块之前引入 (`af4210e`)


### 其他

- php-cgi 多进程：进程数改由 etc\php\php-cgi.conf 配置，默认 4 个实例占用 9000-9003 (`0514fa9`)


### 其他

- download-php: 抑制扩展 dll 拷贝的原始输出，xqkeji 安装时输出许可证文件随附状态提示 (`f15b8a1`)


### 变更

- 同步 php-xqkeji 双重授权协议：安装时随 dll 附带 LICENSE.md/NOTICES，README 补第三方组件许可说明 (`38215df`)


### 其他

- init-composer: 撤销自动配置腾讯镜像，恢复 Composer 官方默认源（私有包/未同步包在镜像下会 404） (`a01e98f`)


### 其他

- init-composer: 移除无效的 use-parent-dir，初始化时自动配置腾讯 Composer 镜像 (`d2f2198`)


### 新增

- 增加一个目录映射到子站点的配置示例 (`394df98`)


### 新增

- 添加忽略 (`78c5e2b`)
- 添加启动状态和服务运行状态检查，有异常发出警告 (`8e8baf9`)

### 修复

- 修复一些中文显示问题 (`7612471`)

### 其他

- 更正vc-redist的安装 (`a72c3df`)


### 其他

- Update wnmmp.ini (`554219c`)


### 其他

- xqkeji升级为1.1.4 (`6f88a72`)


### 其他

- feat(bat): install.bat 同步 ANSI 彩色风格（与 start/stop/service 一致） (`808ac88`)


### 其他

- feat(bat): start/stop 状态提示加 ANSI 颜色——成功绿色勾、跳过/失败红色叉 (`874f5d8`)
- chore(check-bat): 新增裸 CR / 双重 CR 检测，堵住上一轮漏检的 \r\r\n 损坏 (`836b764`)
- fix(bat): 调整状态颜色语义——清单白色、警告黄色、成功绿色、跳过红色叉 (`b461cd0`)
- feat(bat): install/uninstall_service 同步 ANSI 彩色风格（与 start/stop 一致） (`1955c44`)


### 其他

- fix(bat): 全量消除中文 echo 引发的 phantom 报错，新增 static 检查器 (`ec3e800`)
- .gitattributes 对 *.py 同样锁死 CRLF（与 .bat 约定一致） (`ead5863`)


### 其他

- fix(bat): 块内长中文 echo 被 cmd 切错行边界导致 phantom (`3253f9f`)


### 其他

- fix(bat): 端口占用提示中字面 ! 破坏延迟展开配对，导致 !VAR! 全被吞掉并炸 phantom 命令 (`5387e45`)


### 其他

- fix(bat): 消除 stop/start 中 call 到标签时的 phantom 命令（标签前中文 REM 改 ASCII） (`53b249b`)


### 其他

- 更新xqkeji为1.1.3 (`fad1129`)


- 相对上一标签没有新提交


### 修复

- fix(bat): 修复 wnmmp-ini.bat 定位失败（%~dp0 在裸名 call 下退化为 CWD） (`9cb24ac`)
- fix(bat): 修复 register-path.bat 里 findstr 因裸 ! 被吞导致 install 永久卡住 (`8c15cdc`)

### 其他

- refactor(bat): 用根目录 wnmmp.ini 取代 get-latest.bat 网络版本探测 (`1462f10`)
- 简化内容 (`ce59d8a`)


### 修复

- fix(bat): xqkeji 探测失败时正确回退到钉死下载地址（修复空标签 URL 404） (`4eedb78`)


### 修复

- fix(bat): 消除中文 REM 被当命令的 phantom 风险 (`1ce8821`)


### 变更

- 优化外部程序占用端口的处理 (`8e6cf27`)


- 相对上一标签没有新提交


### 修复

- 端口预检的 tasklist 解析错误 + 块内 %var% 插值导致中文行被劈开 (`f94e462`)
- xqkeji 标签探测失败，一直回落钉死的 v1.1.1 (`006506e`)

### 其他

- 去除psr扩展 (`123ebaa`)


### 修复

- MySQL 钉到 26.7.0 创新版，修复探测锚点含 = 的语法坑 (`e1cdd00`)
- 配置文件强制 CRLF，修复 php.ini 扩展被重复加载 (`6af7ab1`)
- pie/composer 启动器补 @echo off，并让 PIE 绕过 psr 扩展 (`7cd7442`)
- pie 临时 ini 同时移除 psr 与 xqkeji（xqkeji 依赖 psr） (`a8d2b8c`)
- 新装的 wnmmp 在 PATH 里优先级最高，并清理旧版本残留 (`c835a64`)


### 修复

- 去掉 .bat 的 UTF-8 BOM，改用 .gitattributes(-text) 强制 CRLF，修复 clone/归档后 @echo off 失效与 REM 回显 (`88ea71f`)
- 组件版本不再停留在手动配置旧版 (`648c4e5`)
- install_service 增加安装目录有效性预检，修复 uninstall 路径拼接 (`744d10c`)


- 相对上一标签没有新提交


### 新增

- 添加pie功能和修复一些脚本 (`e23ae26`)

### 修复

- 所有 .bat 加 UTF-8 BOM，修复 gitee/github 下载归档(LF)后中文批处理乱码报错 (`584f826`)
- 补全 bin/composer 下 3 个启动器 .bat 的 UTF-8 BOM (共25个全部带BOM) (`4fba96d`)

### 其他

- 升级为自动检测最新版本的组件 (`dbe8084`)


### 修复

- 修复mysql配置 (`8c57e76`)


### 修复

- 修复错误和更新composer (`4e50f73`)


### 其他

- 升级组件： mongodb-windows-x86_64-8.3.2 mongosh-2.8.3-win32-x64 mysql-9.7.0-winx64 nginx-1.31.0 php-8.5.6-nts-Win32-vs17-x64 php_mongodb-2.3.1-8.5-nts-vs17-x64 php_a… (`4bc55d6`)


### 其他

- xqkeji更新到1.0.3 (`040d24f`)


### 修复

- 修复php下载文件被归档的问题 (`977b15e`)


### 新增

- 添加composer初始化时默认允许使用父目录的composer.json文件 (`ea66fa7`)

### 其他

- 安装window服务时，默认先停止服务，防止有用户start.bat后，再去点击安装window服务 (`a99cc70`)


### 其他

- xqkeji升级到1.0.2 (`bdaeb25`)


### 其他

- Update composer.bat (`fca3c11`)
- Update php.bat (`e281054`)
- Update install.bat (`a3d9557`)
- Update start.bat (`c4489b0`)
- Update stop.bat (`de16bf7`)
- Update README.md (`41773d9`)


### 修复

- 修复重复添加环境变量的问题 (`8bdf509`)


### 修复

- 修复下载错误 (`23fa7dc`)


### 其他

- 更新index.html (`079e731`)


### 其他

- 更新README.md说明 (`50f39ba`)


### 新增

- 增加mongodb下载失败时，偿试下载旧版本 (`06f7e7c`)

### 其他

- 安装时，执行安装VC_redist.x64.exe，如果已经安装过的，可以直接关闭VC_redist.x64.exe的安装程序 (`4467881`)


### 其他

- 完善README.md文件的说明 (`d01f5d6`)


### 新增

- 增加自动携带composer，不用下载。 增加自动设置composer和php的环境变量 增加下载失败的判断 (`b056dee`)


### 新增

- 增加切换工作目录脚本 增加初始化时数据库数据目录不存在，先创建目录 (`081cd0d`)
- 增加composer的自动安装 (`026084a`)


### 新增

- 增加版权注释 (`efcd409`)

### 其他

- Initial commit (`6832ee9`)
- 初始化 (`3e68916`)


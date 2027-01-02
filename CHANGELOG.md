# 更新日志

按版本记录本项目的变更，新版本在上。
段落由 `bin/release.sh` 在打标签时按提交记录自动生成，需要补充说明可以直接改这个文件。

## 1.3.29 - 2027-01-02

### 修复

- 升级迁移：etc\ 分级与 wnmmp.ini 键归属 (`e053e1a`)

## 1.3.28 - 2026-12-31

### 新增

- xqkeji pin v1.6.8 -> v1.6.9 —— 1.6.9 让站点根 config/router.php 从「不读」变为可读，并把站点级路由条目占到编译表的头尾（动态最前、静态最后落），入口 / 由站点自己声明，不再取决于模块注册次序 (`abe174b`)

## 1.3.27 - 2026-12-29

### 新增

- xqkeji pin v1.6.7 -> v1.6.8 —— 1.6.8 修掉「按类名注册的模型事件恒不派发」… (`8a0824b`)

### 修复

- 显式传给 bin/release.sh 的裸版本号继承最近标签的 v 前缀 —— 原脚本的「沿用 v 前缀」只在自动递增那条路上成立，裸传无 v 的版本号会打出与历史标签写法并列的无前缀标签，CHANGELOG 段落标题跟着少个 v… (`cd719ff`)

## 1.3.26 - 2026-12-29

### 新增

- xqkeji pin 抬到 v1.6.7 —— 1.6.7 收口缺失语言键的回写（改落 runtime/app/lang-missing，不再写进包目录），并把 identity 占位遮蔽与陈旧缓存回写两处误判修掉 (`8f644d8`)

## 1.3.25 - 2026-12-28

### 新增

- nginx 访问日志默认按年月分片 —— http 级 access_log、add-site.bat 的 rr/php-cgi 两个站点模板、入库的 default.conf 与 crm.conf 都改成 <名>-access-$year-$mon.log (`81b39f3`)

## 1.3.24 - 2026-12-28

### 新增

- xqkeji pin 抬到 v1.6.6 —— 1.6.6 给配置缓存加了数据指纹失效（getDbStamp/.stamp），批量写库与直接改库不再只能靠人工更新缓存 (`ced8b82`)

### 文档

- upgrade.bat/README 的 WNMMP_UPGRADE_VER 举例去掉写死的版本号 (`e411590`)

## 1.3.23 - 2026-12-28

### 新增

- xqkeji pin 抬到 v1.6.5 —— 1.6.5 修的是配置缓存的两处失效（lang 监视表补 config/composer.php、新增 XQ_CACHE_TTL 有界陈旧开关），装机默认拿到才有自愈 (`b649a7d`)

## 1.3.22 - 2026-12-25

### 修复

- 迁移时跳过站点目录联接并在新目录重建，避免误报复制失败（upgrade.bat + bin/upgrade-links.ps1） (`b58a122`)
- xqkeji 自检改为先启用再探测，ini 缺启用行时不再误判档位不匹配（bin/download-php.bat） (`c4370ec`)
- xqkeji 钉到上游存在的 v1.6.3（wnmmp.ini） (`54a32e9`)
- VC++ 运行库按注册表判定，已装不再弹安装/修复窗口（install.bat + README.md） (`a22c802`)

## 1.3.21 - 2026-12-25

### 新增

- upgrade.bat 一键升级到同级新目录并迁移数据与配置（bin/update-util.bat + bin/upgrade-paths.ps1） (`a37617b`)

## 1.3.20 - 2026-12-25

### 新增

- 运行栈切到 PHP 8.6.1 ZTS/vs18 (`8a764af`)
- start.bat 收尾附带一次新版本提示（bin/check-update.bat + VERSION） (`97f2d1a`)

### 修复

- 插入新段落时保留下一个版本标题 (`e53abcc`)
- 带作用域的提交前缀正确分组，缺钩子时不再中止发布 (`35004e9`)
- 段落截断不落在括号内，全角冒号与带作用域前缀正确分组 (`ee225b1`)

### 文档

- 重建 CHANGELOG（按全部历史标签） (`8fada72`)
- 重建 CHANGELOG（按全部历史标签） (`b9634e0`)
- 重建 CHANGELOG（按全部历史标签） (`3af86e7`)

## 1.3.19 - 2026-12-09

### 新增

- 新增 RoadRunner 可选站点后端（一站一进程），php/xqkeji pin 提到 8.5.13 与 v1.3.18 (`3023e91`)
- 新增发布脚本 bin/release.sh 与 .githooks/reference-transaction：打标签自动更新 CHANGELOG (`c96267c`)

### 修复

- 钩子遮蔽提示读旧目录，空标签段落文案改准 (`f3ae569`)

### 文档

- 重建 CHANGELOG（按全部历史标签） (`ea38929`)

## 1.3.18 - 2026-12-08

### 其他

- add-site.bat 增加站点目录约定检查：项目落在 www\default 下时警告（默认站点 root 就是 www\default，https://localhost/ 与 https://127.0.0.1/ 命中的是它，同一份代码还会从 https://localhost/<name>/ 再服务一遍）… (`944ca4f`)

## 1.3.17 - 2026-11-18

### 修复

- 扩展安装判据改为「存在且版本匹配」：download-php.bat 新增 :ext_version… (`dd8be87`)

## 1.3.16 - 2026-11-18

### 新增

- 新增 bin\add-site.bat：一条命令登记一个本地站点，生成 etc\nginx\conf.d\<name>.conf… (`1a05de8`)

### 修复

- xqkeji 下载改走 gitcode：gitee 那条路已断，download-php.bat 换成三级 zip 阶梯（gitcode archive → gitcode clone → GitHub archive），不再依赖 tar.exe (`caf3002`)

## 1.3.15 - 2026-11-17

### 修复

- 启动提速：start.bat 去掉每个组件 3 秒的定长睡眠与"进程名是否存在"的存活判定，改为脚本末尾统一按端口就绪轮询（:wait_all，最多 8 轮）… (`0e157d6`)

## 1.3.14 - 2026-11-16

### 其他

- 域名与协议：本地测试域名由 *.xqkeji.com 改为 *.xqkeji.dev（make-ssl.bat 的 CERT_HOSTS、crm 虚拟主机 server_name、default 的 proxy_set_header Host，README 与各配置注释同步） (`eb6040b`)

## 1.3.13 - 2026-11-15

### 其他

- xqkeji升级到1.2.1 (`f3f4497`)

## 1.3.12 - 2026-11-14

### 其他

- HTTPS：站点配置出厂即 443（nginx.conf 带上 ssl.conf 与 http_redirect.conf，两个虚拟主机 listen 443 ssl、proxy_pass 走 https），install.bat 末步只负责签发证书 (`a392f98`)

## 1.3.11 - 2026-11-14

### 其他

- HTTPS：安装默认启用 https，站点走 443，80 只做 301 跳转 (`66e81de`)

## 1.3.10 - 2026-11-13

### 其他

- 版本更新：nginx 1.31.8、mysql 26.10.0、mongodb 9.0.8、mongosh 2.14.2、php 8.5.12-1 (`1036f00`)

## 1.3.9 - 2026-11-13

### 其他

- HTTPS：新增 bin\make-ssl.bat，用自带的 mkcert 签发本地受信证书并把站点切到 443（只留 443，http 不可用），start/stop/install 自动识别当前端口 (`ac61afa`)
- nginx：新增 etc\php_no_exec.conf 共享片段，禁止 asset 与 upload 目录里的 php 被执行，两份虚拟主机在 location / 内、php 处理块之前引入 (`af4210e`)

## 1.3.8 - 2026-11-01

### 其他

- php-cgi 多进程：进程数改由 etc\php\php-cgi.conf 配置，默认 4 个实例占用 9000-9003 (`0514fa9`)

## 1.3.7 - 2026-09-16

### 其他

- download-php: 抑制扩展 dll 拷贝的原始输出，xqkeji 安装时输出许可证文件随附状态提示 (`f15b8a1`)

## 1.3.6 - 2026-09-16

### 变更

- 同步 php-xqkeji 双重授权协议：安装时随 dll 附带 LICENSE.md/NOTICES，README 补第三方组件许可说明 (`38215df`)

## 1.3.5 - 2026-09-12

### 其他

- init-composer: 撤销自动配置腾讯镜像，恢复 Composer 官方默认源（私有包/未同步包在镜像下会 404） (`a01e98f`)

## 1.3.4 - 2026-09-12

### 其他

- init-composer: 移除无效的 use-parent-dir，初始化时自动配置腾讯 Composer 镜像 (`d2f2198`)

## 1.3.3 - 2026-09-12

### 新增

- 增加一个目录映射到子站点的配置示例 (`394df98`)

## 1.3.2 - 2026-09-12

### 新增

- 添加忽略 (`78c5e2b`)
- 添加启动状态和服务运行状态检查，有异常发出警告 (`8e8baf9`)

### 修复

- 修复一些中文显示问题 (`7612471`)

### 其他

- 更正vc-redist的安装 (`a72c3df`)

## 1.3.1 - 2026-09-09

### 其他

- Update wnmmp.ini (`554219c`)

## 1.2.9 - 2026-09-07

### 其他

- xqkeji升级为1.1.4 (`6f88a72`)

## 1.2.8 - 2026-09-06

### 新增

- install.bat 同步 ANSI 彩色风格（与 start/stop/service 一致） (`808ac88`)

## 1.2.7 - 2026-09-06

### 新增

- start/stop 状态提示加 ANSI 颜色——成功绿色勾、跳过/失败红色叉 (`874f5d8`)
- 新增裸 CR / 双重 CR 检测，堵住上一轮漏检的 \r\r\n 损坏 (`836b764`)
- install/uninstall_service 同步 ANSI 彩色风格（与 start/stop 一致） (`1955c44`)

### 修复

- 调整状态颜色语义——清单白色、警告黄色、成功绿色、跳过红色叉 (`b461cd0`)

## 1.2.6 - 2026-09-06

### 修复

- 全量消除中文 echo 引发的 phantom 报错，新增 static 检查器 (`ec3e800`)

### 其他

- .gitattributes 对 *.py 同样锁死 CRLF（与 .bat 约定一致） (`ead5863`)

## 1.2.5 - 2026-09-06

### 修复

- 块内长中文 echo 被 cmd 切错行边界导致 phantom (`3253f9f`)

## 1.2.4 - 2026-09-06

### 修复

- 端口占用提示中字面 ! 破坏延迟展开配对，导致 !VAR! 全被吞掉并炸 phantom 命令 (`5387e45`)

## 1.2.3 - 2026-09-06

### 修复

- 消除 stop/start 中 call 到标签时的 phantom 命令（标签前中文 REM 改 ASCII） (`53b249b`)

## 1.2.2 - 2026-09-03

### 其他

- 更新xqkeji为1.1.3 (`fad1129`)

## 1.2.1 - 2026-08-30

- 相对上一标签没有新提交

## 1.2.0 - 2026-08-30

### 变更

- 用根目录 wnmmp.ini 取代 get-latest.bat 网络版本探测 (`1462f10`)

### 修复

- 修复 wnmmp-ini.bat 定位失败（%~dp0 在裸名 call 下退化为 CWD） (`9cb24ac`)
- 修复 register-path.bat 里 findstr 因裸 ! 被吞导致 install 永久卡住 (`8c15cdc`)

### 其他

- 简化内容 (`ce59d8a`)

## 1.1.9 - 2026-08-29

### 修复

- xqkeji 探测失败时正确回退到钉死下载地址（修复空标签 URL 404） (`4eedb78`)

## 1.1.8 - 2026-08-29

### 修复

- 消除中文 REM 被当命令的 phantom 风险 (`1ce8821`)

## 1.1.7 - 2026-08-29

### 变更

- 优化外部程序占用端口的处理 (`8e6cf27`)

## 1.1.6 - 2026-08-29

- 相对上一标签没有新提交

## 1.1.5 - 2026-08-29

### 修复

- 端口预检的 tasklist 解析错误 + 块内 %var% 插值导致中文行被劈开 (`f94e462`)
- xqkeji 标签探测失败，一直回落钉死的 v1.1.1 (`006506e`)

### 其他

- 去除psr扩展 (`123ebaa`)

## 1.1.4 - 2026-08-29

### 修复

- MySQL 钉到 26.7.0 创新版，修复探测锚点含 = 的语法坑 (`e1cdd00`)
- 配置文件强制 CRLF，修复 php.ini 扩展被重复加载 (`6af7ab1`)
- pie/composer 启动器补 @echo off，并让 PIE 绕过 psr 扩展 (`7cd7442`)
- pie 临时 ini 同时移除 psr 与 xqkeji（xqkeji 依赖 psr） (`a8d2b8c`)
- 新装的 wnmmp 在 PATH 里优先级最高，并清理旧版本残留 (`c835a64`)

## 1.1.3 - 2026-08-29

### 修复

- 去掉 .bat 的 UTF-8 BOM，改用 .gitattributes(-text) 强制 CRLF，修复 clone/归档后 @echo off 失效与 REM 回显 (`88ea71f`)
- 组件版本不再停留在手动配置旧版 (`648c4e5`)
- install_service 增加安装目录有效性预检，修复 uninstall 路径拼接 (`744d10c`)

## 1.1.2 - 2026-08-28

- 相对上一标签没有新提交

## 1.1.1 - 2026-08-28

### 新增

- 添加pie功能和修复一些脚本 (`e23ae26`)

### 修复

- 所有 .bat 加 UTF-8 BOM，修复 gitee/github 下载归档(LF)后中文批处理乱码报错 (`584f826`)
- 补全 bin/composer 下 3 个启动器 .bat 的 UTF-8 BOM (共25个全部带BOM) (`4fba96d`)

### 其他

- 升级为自动检测最新版本的组件 (`dbe8084`)

## 1.0.17 - 2026-05-15

### 修复

- 修复mysql配置 (`8c57e76`)

## 1.0.16 - 2026-05-15

### 修复

- 修复错误和更新composer (`4e50f73`)

## 1.0.15 - 2026-05-15

### 其他

- 升级组件： mongodb-windows-x86_64-8.3.2 mongosh-2.8.3-win32-x64 mysql-9.7.0-winx64 nginx-1.31.0 php-8.5.6-nts-Win32-vs17-x64 php_mongodb-2.3.1-8.5-nts-vs17-x64 php_a… (`4bc55d6`)

## 1.0.14 - 2025-12-20

### 其他

- xqkeji更新到1.0.3 (`040d24f`)

## 1.0.13 - 2025-10-26

### 修复

- 修复php下载文件被归档的问题 (`977b15e`)

## 1.0.12 - 2025-10-26

### 新增

- 添加composer初始化时默认允许使用父目录的composer.json文件 (`ea66fa7`)

### 其他

- 安装window服务时，默认先停止服务，防止有用户start.bat后，再去点击安装window服务 (`a99cc70`)

## 1.0.11 - 2025-09-28

### 其他

- xqkeji升级到1.0.2 (`bdaeb25`)

## 1.0.10 - 2025-09-15

### 其他

- Update composer.bat (`fca3c11`)
- Update php.bat (`e281054`)
- Update install.bat (`a3d9557`)
- Update start.bat (`c4489b0`)
- Update stop.bat (`de16bf7`)
- Update README.md (`41773d9`)

## 1.0.9 - 2025-09-02

### 修复

- 修复重复添加环境变量的问题 (`8bdf509`)

## 1.0.8 - 2025-09-02

### 修复

- 修复下载错误 (`23fa7dc`)

## 1.0.7 - 2025-08-30

### 其他

- 更新index.html (`079e731`)

## 1.0.6 - 2025-07-25

### 其他

- 更新README.md说明 (`50f39ba`)

## 1.0.5 - 2025-07-25

### 新增

- 增加mongodb下载失败时，偿试下载旧版本 (`06f7e7c`)

### 其他

- 安装时，执行安装VC_redist.x64.exe，如果已经安装过的，可以直接关闭VC_redist.x64.exe的安装程序 (`4467881`)

## 1.0.4 - 2025-07-24

### 其他

- 完善README.md文件的说明 (`d01f5d6`)

## 1.0.3 - 2025-07-24

### 新增

- 增加自动携带composer，不用下载。 增加自动设置composer和php的环境变量 增加下载失败的判断 (`b056dee`)

## 1.0.2 - 2025-07-23

### 新增

- 增加切换工作目录脚本 增加初始化时数据库数据目录不存在，先创建目录 (`081cd0d`)
- 增加composer的自动安装 (`026084a`)

## 1.0.1 - 2025-07-23

### 新增

- 增加版权注释 (`efcd409`)

### 其他

- Initial commit (`6832ee9`)
- 初始化 (`3e68916`)


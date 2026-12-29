#!/bin/sh
# =============================================================================
# bin/release.sh —— 发布：写 CHANGELOG.md -> 提交 -> 打标签 -> 推送
#
# 为什么是脚本而不是"打标签钩子"：git 没有 pre-tag 钩子（钩子清单里只有 pre-push、
# post-checkout 那些），能在建标签之前中止的只有 reference-transaction（git>=2.34），
# 它按事务被调两次（参数 prepared / committed），只有 prepared 阶段退出非 0 才拦得住。
# 所以 CHANGELOG 的写入放在这里一次做完，.githooks/reference-transaction 只负责兜底：
# 手工 git tag 一个 CHANGELOG 里没有的版本号时拒绝，并让改跑本脚本。
#
# 用法：
#   bin/release.sh                  最近标签 patch +1（沿用它的 v 前缀写法）
#   bin/release.sh v1.2.3           指定版本号
#   bin/release.sh --dry-run        只打印将要写入的段落，不落盘不提交
#   bin/release.sh --regen          按全部历史标签重建整份 CHANGELOG.md
#   bin/release.sh --no-push        本地提交并打标签，不推送
#   bin/release.sh --no-tag         只更新 CHANGELOG 并提交
#   bin/release.sh --install-hooks  启用仓库内钩子（core.hooksPath=.githooks）
#   bin/release.sh --allow-dirty    跳过"工作区必须干净"检查
#
# 段落内容来自 git log 的提交标题，因此提交信息的头一句就是 changelog 正文：
# 写"主题：做了什么；为什么"，脚本按"："取主题、按"；"截首句，长说明不会灌进列表。
# =============================================================================
set -eu

CHANGELOG=CHANGELOG.md
TAG_RE='^v?[0-9]+(\.[0-9]+)*([-._][0-9A-Za-z][-0-9A-Za-z]*)?$'

die() {
	echo "[release] $*" >&2
	exit 1
}

usage() {
	sed -n '3,26p' "$0" | sed 's/^# \{0,1\}//'
}

# ---- 参数 ----
VER=""
DRY=0
PUSH=1
DOTAG=1
REGEN=0
ALLOW_DIRTY=0
HOOKS_ONLY=0
for arg in "$@"; do
	case "$arg" in
	--dry-run) DRY=1 ;;
	--no-push) PUSH=0 ;;
	--no-tag) DOTAG=0 ;;
	--regen) REGEN=1 ;;
	--allow-dirty) ALLOW_DIRTY=1 ;;
	--install-hooks) HOOKS_ONLY=1 ;;
	-h | --help)
		usage
		exit 0
		;;
	-*) die "未知选项 $arg（bin/release.sh --help）" ;;
	*) [ -z "$VER" ] || die "只能给一个版本号（已有 $VER，又给了 $arg）"; VER="$arg" ;;
	esac
done

git rev-parse --git-dir >/dev/null 2>&1 || die "当前目录不在 git 仓库里"
cd "$(git rev-parse --show-toplevel)"

# ---- 钩子：CHANGELOG 的拦截逻辑靠 .githooks 生效，这里顺手把它接上 ----
install_hooks() {
	# strict=1（显式 --install-hooks）时缺文件是错误；发布流程里只是"顺带接上"，
	# 仓库还没提交钩子就该发版还得能发，所以只提示由本脚本更新 CHANGELOG，不中止。
	if [ ! -f .githooks/reference-transaction ]; then
		if [ "${1:-}" = strict ]; then
			die "缺少 .githooks/reference-transaction，无法启用拦截"
		fi
		return 0
	fi
	chmod +x .githooks/reference-transaction 2>/dev/null || true
	now=$(git config --get core.hooksPath 2>/dev/null || true)
	if [ "$now" = ".githooks" ]; then return 0; fi
	# 旧目录要在改配置之前问一次：core.hooksPath 一旦生效，--git-path hooks 返回的
	# 就是 .githooks 自己，再列它就成了"自己的钩子被自己遮蔽"的假警告
	old_dir=$(git rev-parse --git-path hooks 2>/dev/null || true)
	git config core.hooksPath .githooks
	echo "[release] 已启用仓库内钩子 core.hooksPath=.githooks"
	if [ -n "$old_dir" ] && [ "$old_dir" != ".githooks" ]; then
		shadowed=$(ls "$old_dir" 2>/dev/null | grep -v '\.sample$' || true)
		if [ -n "$shadowed" ]; then
			set -- $shadowed
			echo "[release] 注意：$old_dir 里的 $# 个本地钩子（$*）将被 .githooks 停用，需要保留就搬进 .githooks"
		fi
	fi
}

if [ "$HOOKS_ONLY" = 1 ]; then
	install_hooks strict
	exit 0
fi

# ---- 前置检查 ----
git rev-parse --verify -q HEAD >/dev/null || die "仓库还没有提交，先提交再说"
if [ "$DRY" = 0 ]; then
	install_hooks
	[ -f .githooks/reference-transaction ] ||
		echo "[release] 提示：没有 .githooks/reference-transaction，手工 git tag 不会被拦，只会由本脚本更新 CHANGELOG"
fi
if [ "$ALLOW_DIRTY" = 0 ] && [ "$DRY" = 0 ]; then
	dirty=$(git -c core.quotepath=off status --porcelain -uno |
		grep -v "^.. $CHANGELOG\$" || true)
	[ -z "$dirty" ] || die "工作区还有未提交的改动，先提交（或加 --allow-dirty）：
$dirty"
fi
untracked=$(git -c core.quotepath=off status --porcelain | grep '^??' || true)
if [ -n "$untracked" ]; then
	echo "[release] 提示：以下未跟踪文件不会进入本次发布：$(printf '%s\n' "$untracked" | sed 's/^?? //' | tr '\n' ' ')"
fi

# ---- 版本推导 ----
last=$(git describe --tags --abbrev=0 HEAD 2>/dev/null || true)
today=$(git log -1 --date=short --pretty=%ad)

if [ "$REGEN" = 0 ]; then
	if [ -z "$VER" ]; then
		[ -n "$last" ] || die "没有可参考的历史标签，请显式给版本号：bin/release.sh v1.0.0"
		VER=$(printf '%s' "$last" | awk '{
			p = ""
			if (substr($0,1,1) == "v") { p = "v"; s = substr($0,2) } else s = $0
			n = split(s, a, ".")
			if (n < 2 || a[n] !~ /^[0-9]+$/) { print "!" s; exit }
			a[n] = a[n] + 1
			out = a[1]
			for (i = 2; i <= n; i++) out = out "." a[i]
			print p out
		}')
		case "$VER" in
		!*) die "最近的标签 ${last} 末段不是数字，无法自动 +1，请显式给版本号" ;;
		esac
		echo "[release] 版本自动推导：$last -> $VER"
	fi
	# 显式给的版本号也要跟本仓的标签写法一致：上面那句"沿用它的 v 前缀"只在自动递增那条路上成立，
	# 裸传 1.1.16 会打出一个与 v1.1.13/v1.1.14/v1.1.15 并列的无前缀标签，CHANGELOG 段落标题跟着少个 v，
	# 而 .githooks/reference-transaction 又按标签原样去 CHANGELOG 里找标题。
	if [ -n "$last" ] && [ "$(printf '%s' "$last" | cut -c1)" = "v" ]; then
		case "$VER" in
		v*) ;;
		*)
			echo "[release] 沿用最近标签 $last 的 v 前缀：$VER -> v$VER"
			VER="v$VER"
			;;
		esac
	fi
	printf '%s' "$VER" | grep -Eq "$TAG_RE" || die "版本号 '$VER' 不像版本标签（形如 1.2.3 / v1.2.3）"
	# 标签已存在时不能再走"覆盖同版本段落"的写入：那个版本区间此刻变成空集，
	# 已经把 CHANGELOG 里那一段历史抹平了。要重刷整份文件用 --regen。
	if git rev-parse -q --verify "refs/tags/$VER" >/dev/null; then
		at=$(git rev-parse --short "$VER^{}" 2>/dev/null || echo 未知)
		if [ "$at" = "$(git rev-parse --short HEAD)" ]; then
			die "标签 $VER 已存在且正指向 HEAD，无需重复发布"
		fi
		die "标签 $VER 已存在（指向 $at，HEAD 是 $(git rev-parse --short HEAD)）：重刷整份 CHANGELOG 用 bin/release.sh --regen，想改用这个标签先 git tag -d $VER"
	fi
	range="HEAD"
	[ -z "$last" ] || range="$last..HEAD"
	if [ "$(git rev-list --count "$range" 2>/dev/null || echo 0)" = 0 ]; then
		die "自 ${last:-初始提交} 以来没有新提交，先提交要发布的内容（HEAD=$(git rev-parse --short HEAD)）"
	fi
fi

# ---- 段落生成 ----
# 每个版本一段：标题 `## <tag> - <日期>`，正文按 新增/变更/修复/文档/其他 分组。
# 提交标题里的 conventional 前缀（feat/fix/docs…）用来分组，没有前缀的按中文关键词判断。
make_section() {
	# $1=版本号 $2=git 区间 $3=日期
	git log --no-merges --reverse --pretty=format:'%x1f%s%x1f%h' $2 2>/dev/null |
		awk -v ver="$1" -v date="$3" '
		function balanced_at(s, at,  pre, oc, cc) {
			# 截点前的全角括号是否配平：在 "（…；…）" 里面下刀会留下 "（回车 fpm" 这种半句
			pre = substr(s, 1, at - 1)
			oc = gsub(/（/, "（", pre)
			cc = gsub(/）/, "）", pre)
			return oc == cc
		}
		function first_sep(s, sep, lim,  pos, q, at) {
			pos = 1
			while ((q = index(substr(s, pos), sep)) > 0) {
				at = pos + q - 1
				pos = at + 1
				if (lim > 0 && at > lim) return 0
				if (balanced_at(s, at)) return at
			}
			return 0
		}
		function enclosing_open(s, at,  i, pos, q, o, c) {
			o = 0
			pos = 1
			while ((q = index(substr(s, pos), "（")) > 0) { i = pos + q - 1; pos = i + 1; if (i < at) o = i }
			c = 0
			pos = 1
			while ((q = index(substr(s, pos), "）")) > 0) { i = pos + q - 1; pos = i + 1; if (i < at) c = i }
			return (o > c) ? o : 0
		}
		function shorten(s,  i, j, head, tail) {
			i = first_sep(s, "：", 70)
			if (i > 1) {
				head = substr(s, 1, i - 1)
				tail = substr(s, i + 1)
				j = first_sep(tail, "；", 0)
				if (j > 1) tail = substr(tail, 1, j - 1)
				if (head != "" && tail != "") return head "：" tail
				return head tail
			}
			j = first_sep(s, "；", 0)
			if (j > 1) return substr(s, 1, j - 1)
			return s
		}
		function cap(s,  lim, np, i, sp, pos, q, at, k, kb, o) {
			lim = 160
			if (length(s) <= lim) return s
			# 只在分隔符处下刀：硬截截出来的是半句话，而且脚本若在非 UTF-8 locale 下跑
			# （gawk 退化成按字节处理），硬截还会把汉字切成半个
			np = split("， ； 、 。", sp, " ")
			k = 0
			kb = 0
			for (i = 1; i <= np; i++) {
				pos = 1
				while ((q = index(substr(s, pos), sp[i])) > 0) {
					at = pos + q - 1
					pos = at + 1
					if (at > lim) continue
					if (at > k) k = at
					if (at > kb && balanced_at(s, at)) kb = at
				}
			}
			# 优先配平的截点；只能切在括号里时改成在开括号处收口，宁可丢掉整段括注
			# 也不留 "……（用已装好的 php.exe 跑……" 这种半截括号
			if (kb > 40) return substr(s, 1, kb - 1) "…"
			if (k > 40) {
				o = enclosing_open(s, k)
				if (o > 40) return substr(s, 1, o - 1) "…"
				return substr(s, 1, k - 1) "…"
			}
			return substr(s, 1, lim) "…"
		}
		function parse(s,  t, rest) {
			# conventional 前缀只认已知类型，避免把 "NOTE: xxx" 这类普通句子当成前缀拆掉
			ggrp = ""
			# 冒号两种写法都收：半角 "fix: x" 和中文输入法下的全角 "fix(rr)：x"。
			# 字母段后必须紧跟冒号，"PHP 8.5.13：说明" 这类不会被误当成前缀
			if (match(s, /^[A-Za-z]+(\([^)]*\))?!?(: |：)/)) {
				# 只取开头那段字母：把整段前缀里的非字母一律删掉会让 "fix(release):" 变成
				# "fixrelease"，既不在已知类型里，于是带作用域的提交全落进"其他"且留着前缀
				t = substr(s, 1, RLENGTH)
				sub(/[^A-Za-z].*/, "", t)
				t = tolower(t)
				if (known[t] == 1) {
					rest = substr(s, RLENGTH + 1)
					if (t == "feat" || t == "revert") ggrp = "新增"
					else if (t == "fix") ggrp = "修复"
					else if (t == "docs") ggrp = "文档"
					else if (t == "perf" || t == "refactor" || t == "style") ggrp = "变更"
					s = rest
				}
			}
			gtext = s
			if (ggrp != "") return
			if (s ~ /^(新增|支持|增加|添加|实现|引入|落地)/) ggrp = "新增"
			else if (s ~ /(修复|修正|根治|避免|解决|兜底|不回退|不再)/) ggrp = "修复"
			else if (s ~ /^(优化|重构|调整|改为|提升|统一|同步|精简|移除|删除|收紧)/) ggrp = "变更"
			else if (s ~ /^(README|注释|文档)/) ggrp = "文档"
			else ggrp = "其他"
		}
		BEGIN {
			FS = "\037"; n = split("新增 变更 修复 文档 其他", order, " ")
			nk = split("feat fix docs chore refactor perf style test build ci revert security", kk, " ")
			for (i = 1; i <= nk; i++) known[kk[i]] = 1
		}
		{
			s = $2; sha = $3
			if (s == "") next
			if (s ~ /^chore\(release\):/) next   # 本脚本自己产生的提交不进列表
			parse(s)
			item[ggrp, ++cnt[ggrp]] = cap(shorten(gtext)) " (`" sha "`)"
		}
		END {
			printf "## %s - %s\n", ver, date
			empty = 1
			for (i = 1; i <= n; i++) {
				g = order[i]
				if (cnt[g] + 0 == 0) continue
				printf "\n### %s\n\n", g
				for (j = 1; j <= cnt[g]; j++) printf "- %s\n", item[g, j]
				empty = 0
			}
			if (empty) printf "\n- 相对上一标签没有新提交\n"
		}'
}

write_header() {
	echo "# 更新日志"
	echo
	echo "按版本记录本项目的变更，新版本在上。"
	echo "段落由 \`bin/release.sh\` 在打标签时按提交记录自动生成，需要补充说明可以直接改这个文件。"
	echo
}

secdir=$(mktemp -d) || die "mktemp 失败"
trap 'rm -rf "$secdir"' EXIT INT TERM

if [ "$REGEN" = 0 ]; then
	make_section "$VER" "$range" "$today" >"$secdir/new"
	if [ "$DRY" = 1 ]; then
		cat "$secdir/new"
		exit 0
	fi
	COMMIT_MSG="chore(release): $VER"
else
	i=0
	prev=""
	for t in $(git tag --sort=creatordate); do
		i=$((i + 1))
		if [ -z "$prev" ]; then rng="$t"; else rng="$prev..$t"; fi
		d=$(git log -1 --date=short --pretty=%ad "$t" 2>/dev/null || echo 未知)
		make_section "$t" "$rng" "$d" >>"$secdir/s$i"
		echo >>"$secdir/s$i"
		prev="$t"
	done
	write_header >"$secdir/new"
	total=$i
	# 段落按标签从新到旧排：上面是按时间从旧到新生成的，倒着拼接即可（不能整文件倒行）
	while [ "$i" -gt 0 ]; do
		cat "$secdir/s$i" >>"$secdir/new"
		i=$((i - 1))
	done
	if [ "$DRY" = 1 ]; then
		cat "$secdir/new"
		exit 0
	fi
	cp "$secdir/new" "$CHANGELOG"
	COMMIT_MSG="docs: 重建 CHANGELOG（按全部历史标签）"
	echo "[release] CHANGELOG.md 已按全部 $total 个历史标签重建"
fi

# ---- 写入 CHANGELOG.md（不存在就建）----
if [ ! -f "$CHANGELOG" ]; then
	write_header >"$CHANGELOG"
	echo "[release] 已创建 $CHANGELOG"
fi

if [ "$REGEN" = 0 ]; then
	awk -v sec="$secdir/new" -v ver="$VER" '
	function headver(l,  t) { t = l; sub(/^## /, "", t); gsub(/[][]/, "", t); sub(/[ \t].*/, "", t); return t }
	BEGIN { while ((getline l < sec) > 0) block[++nb] = l; close(sec) }
	function emit() { for (i = 1; i <= nb; i++) print block[i]; print "" }
	/^## / {
		if (!inserted) { emit(); inserted = 1 }
		# 同版本重发时丢掉旧段落，其余标题必须原样留下：
		# 少打这一行，上一级的 "## x - 日期" 会被 next 吞掉，它的正文就挂进了新段落里。
		if (headver($0) == ver) { drop = 1; next }
		drop = 0
		print
		next
	}
	{ if (!drop) print }
	END { if (!inserted) emit() }
	' "$CHANGELOG" >"$secdir/out" && mv "$secdir/out" "$CHANGELOG"
fi

# ---- VERSION 文件（有此约定的仓库跟着一起走，如 dnmmp）----
if [ -f VERSION ] && [ -n "$VER" ]; then
	num=${VER#v}
	if [ "$(sed -n '1p' VERSION)" != "$num" ]; then
		printf '%s\n' "$num" >VERSION
		echo "[release] VERSION -> $num"
	fi
fi

git add -- "$CHANGELOG"
if [ -f VERSION ]; then
	git add -- VERSION
fi

if git diff --cached --quiet; then
	echo "[release] CHANGELOG 与 VERSION 都没有变化，跳过提交"
else
	git commit -q -m "$COMMIT_MSG" -m "由 bin/release.sh 生成：$(if [ "$REGEN" = 1 ]; then echo 全部历史标签; else echo "${last:-初始提交}..HEAD"; fi)。"
	echo "[release] 已提交（$COMMIT_MSG）"
fi

if [ -z "$VER" ]; then
	echo "[release] 未给版本号，只更新 CHANGELOG 不发布；要打标签就再跑一次并带上版本号"
	exit 0
fi

if [ "$DOTAG" = 0 ]; then
	echo "[release] --no-tag：不打标签；提交留在本地，需要自己 push"
	exit 0
fi

if git rev-parse -q --verify "refs/tags/$VER" >/dev/null; then
	echo "[release] 标签 $VER 已存在，跳过创建"
else
	git tag -a "$VER" -m "$VER"
	echo "[release] 已打标签 $VER"
fi

if [ "$PUSH" = 0 ]; then
	echo "[release] --no-push：标签与提交留在本地"
	exit 0
fi
if [ -z "$(git remote)" ]; then die "没有配置 remote，无法推送（提交与标签已在本地）"; fi
branch=$(git rev-parse --abbrev-ref HEAD)
if git rev-parse --abbrev-ref -q '@{u}' >/dev/null 2>&1; then
	git push
else
	[ "$branch" != "HEAD" ] || die "当前处于游离 HEAD，先切回分支再发布"
	git push -u origin "$branch"
fi
git push origin "refs/tags/$VER"
echo "[release] 已推送 $branch 与标签 $VER"

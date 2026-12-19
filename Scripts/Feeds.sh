#!/bin/bash
# SPDX-License-Identifier: MIT
# feeds update 之前运行（cwd = wrt/ 源码根目录）。
#
# OpenWRT-CI-ipq6000 没有这个文件，它的插件都在 feeds install 之后
# 用 Packages.sh 拉。RTL9617C 有几个包只能以 feed 形式接入
# （FTTR 三件套、IPK 安装器、Squishy Bird、daeuniverse/honk），
# 必须在 feeds update 之前把 feed 写进 feeds.conf.default，
# 所以单独拆一个 Feeds.sh，其余架构与 ipq6000 项目一致。
set -euo pipefail

echo "=========================================="
echo "接入额外 feeds (Scripts/Feeds.sh)"
echo "=========================================="

clone() { # clone <url> <dir> [branch]
	local url="$1" dir="$2" br="${3:-}"
	[ -d "$dir" ] && { echo "已存在，跳过: $dir"; return 0; }
	echo "--- git clone $url -> $dir ---"
	if [ -n "$br" ]; then
		git clone --depth 1 -b "$br" "$url" "$dir" 2>&1 | tail -3
	else
		git clone --depth 1 "$url" "$dir" 2>&1 | tail -3
	fi
	[ -d "$dir" ] || { echo "::error::克隆失败: $url"; return 1; }
	echo "✅ 克隆成功: $dir"
}

# 修复 crysister/rtl9617c-immortalwrt 上游 image/Makefile 包名拼写错误：
# net/conntrack-tools 只产出 conntrack / conntrackd，没有 conntrack-tools 包，
# PER_DEVICE_ROOTFS=y 下最后组装 rootfs 会报 no such package。
IMG_MK="target/linux/rtl9617c/image/Makefile"
if [ -f "$IMG_MK" ] && grep -qw 'conntrack-tools' "$IMG_MK"; then
	sed -i 's/\bconntrack-tools\b/conntrack/g' "$IMG_MK"
	echo "✅ 已修正 $IMG_MK 中的 conntrack-tools -> conntrack"
fi

# ---------------------------------------------------------
# daeuniverse feed（honk + luci-app-honk + vmlinux-btf-builtin）
# 钉在 2026-11-25 的 main（与腾达 BE7200 honk 分支同一个提交，
# 提供 honk v0.1.0-beta.7）。honk 源码不在 feed 里，见 Packages.sh。
# ---------------------------------------------------------
if ! grep -q 'src-git daeuniverse ' feeds.conf.default; then
	echo "src-git daeuniverse https://github.com/daeuniverse/openwrt-packages.git^2feceaca37f9f54754a95a574a86220f508854ac" >>feeds.conf.default
	echo "✅ 已追加 daeuniverse feed（钉 2feceaca）"
fi

# ---------------------------------------------------------
# FTTR feeds（天邑 TYFZA1）
# 1) fengUi/PonWRT-TYFZA1-FTTR：只保留 tyfza1-fttr-olt（默认关闭，
#    与 luci-app-fttr 抢同一个菜单文件，不能同时开，其余目录清掉）
# 2) LazuliKao/openwrt-fttr @ main：Rust 后端 + TYFZA1 FPGA 驱动
# 3) crysister/luci-app-rtl9617c-fttr @ package：LuCI 控制中心
# ---------------------------------------------------------
FTTR_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr-feed"
clone https://github.com/fengUi/PonWRT-TYFZA1-FTTR.git "$FTTR_FEED" main
if [ -d "$FTTR_FEED/fttr" ]; then
	rm -rf "$FTTR_FEED/fttr/luci-app-fttr-src" \
		"$FTTR_FEED/fttr/tyfza1-fttr-ni" \
		"$FTTR_FEED/fttr/luci-app-fttr" \
		"$FTTR_FEED/fttr/openwrt-fttr"
	if ! grep -q 'src-link fttr ' feeds.conf.default; then
		echo "src-link fttr $FTTR_FEED/fttr" >>feeds.conf.default
		echo "✅ 已追加 FTTR feed: $FTTR_FEED/fttr"
	fi
else
	echo "::error::$FTTR_FEED/fttr 不存在，FTTR feed 未添加"
	exit 1
fi

FTTR_CORE_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr_core-feed"
clone https://github.com/LazuliKao/openwrt-fttr.git "$FTTR_CORE_FEED" main
if [ -f "$FTTR_CORE_FEED/fttr/Makefile" ] && [ -f "$FTTR_CORE_FEED/tyfza1-cane-fpga/Makefile" ]; then
	if ! grep -q 'src-link fttr_core ' feeds.conf.default; then
		echo "src-link fttr_core $FTTR_CORE_FEED" >>feeds.conf.default
		echo "✅ 已追加 FTTR core feed: $FTTR_CORE_FEED"
	fi
else
	echo "::error::openwrt-fttr 缺少 fttr/Makefile 或 tyfza1-cane-fpga/Makefile"
	exit 1
fi

FTTR_LUCI_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr_luci-feed"
clone https://github.com/crysister/luci-app-rtl9617c-fttr.git "$FTTR_LUCI_FEED" package
if [ -f "$FTTR_LUCI_FEED/Makefile" ]; then
	if ! grep -q 'src-link fttr_luci ' feeds.conf.default; then
		echo "src-link fttr_luci $FTTR_LUCI_FEED" >>feeds.conf.default
		echo "✅ 已追加 FTTR LuCI feed: $FTTR_LUCI_FEED"
	fi
else
	echo "::error::$FTTR_LUCI_FEED/Makefile 不存在"
	exit 1
fi

# ---------------------------------------------------------
# IPK/APK 安装器 feed（dhxdltx/IPK-installer，顶层就是标准包目录）
# feed 名只能用 \w，用下划线不用连字符。
# ---------------------------------------------------------
if ! grep -q 'src-git ipk_installer ' feeds.conf.default; then
	echo "src-git ipk_installer https://github.com/dhxdltx/IPK-installer.git" >>feeds.conf.default
	echo "✅ 已追加 IPK 安装器 feed: ipk_installer"
fi

# ---------------------------------------------------------
# Squishy Bird 游戏 feed（dhxdltx/luci-app-squishybird）
# 包在子目录里，必须 src-link 指向仓库根：scripts/feeds 的 scan.mk
# 用 sed 剥包名，Makefile 直接位于 feed 根下会生成畸形索引。
# ---------------------------------------------------------
SQUISHY_FEED="${GITHUB_WORKSPACE:-$PWD}/squishybird-feed"
clone https://github.com/dhxdltx/luci-app-squishybird.git "$SQUISHY_FEED" main
if [ -f "$SQUISHY_FEED/luci-app-squishybird/Makefile" ]; then
	if ! grep -q 'src-link squishybird ' feeds.conf.default; then
		echo "src-link squishybird $SQUISHY_FEED" >>feeds.conf.default
		echo "✅ 已追加 Squishy Bird feed: squishybird"
	fi
else
	echo "::error::$SQUISHY_FEED/luci-app-squishybird/Makefile 不存在"
	exit 1
fi

echo "=========================================="
echo "Scripts/Feeds.sh 完成"
echo "=========================================="

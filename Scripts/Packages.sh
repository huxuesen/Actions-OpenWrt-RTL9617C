#!/bin/bash
# SPDX-License-Identifier: MIT
# 仿 OpenWRT-CI-ipq6000 的 Scripts/Packages.sh（UPDATE_PACKAGE 拉插件），
# feeds install 之后运行，cwd = wrt/package/。
# 只拉本固件真正要的包，不照搬 ipq6000 那一长串。
set -euo pipefail

#安装和更新软件包
UPDATE_PACKAGE() {
	local PKG_NAME=$1
	local PKG_REPO=$2
	local PKG_BRANCH=$3
	local PKG_SPECIAL=${4:-}
	local REPO_NAME=${PKG_REPO#*/}

	echo " "
	echo "--- $PKG_NAME <- $PKG_REPO ($PKG_BRANCH) ---"
	rm -rf "./$REPO_NAME" "./$PKG_NAME"
	git clone --depth=1 --single-branch --branch "$PKG_BRANCH" "https://github.com/$PKG_REPO.git"

	if [[ "$PKG_SPECIAL" == "pkg" ]]; then
		# 从大杂烩仓库里单独提取包名插件
		find "./$REPO_NAME" -maxdepth 2 -type d -iname "*$PKG_NAME*" -prune -exec cp -rf {} ./ \;
		rm -rf "./$REPO_NAME"
	elif [[ "$PKG_SPECIAL" == "name" ]]; then
		mv -f "$REPO_NAME" "$PKG_NAME"
	fi
}

USES_IMMORTAL_LUCI=false
if grep -qi 'immortalwrt/luci' ../feeds.conf.default; then
	USES_IMMORTAL_LUCI=true
	echo "ℹ️ 上游 feeds 使用 immortalwrt/luci（自带 homeproxy / zerotier LuCI）"
fi

# homeproxy（官方 luci feed 没有，从 immortalwrt/homeproxy 拉界面，
# 本体 sing-box-tiny 在官方 packages feed）
if [ "$USES_IMMORTAL_LUCI" = "true" ]; then
	echo "⏭️ 跳过 homeproxy（immortalwrt/luci feed 已自带）"
else
	UPDATE_PACKAGE "luci-app-homeproxy" "immortalwrt/homeproxy" "master" "name"
	[ -f luci-app-homeproxy/Makefile ] || { echo "::error::luci-app-homeproxy 未拉到"; exit 1; }
	rm -rf luci-app-homeproxy/.git
fi

# luci-app-zerotier（官方 luci 没有，从 immortalwrt/luci 稀疏拉取，
# Makefile 里的 ../../luci.mk 要改成 feeds 路径）
if [ "$USES_IMMORTAL_LUCI" = "true" ]; then
	echo "⏭️ 跳过 luci-app-zerotier（immortalwrt/luci feed 已自带）"
else
	ZT_TMP="$(mktemp -d)/immortal-luci"
	git clone --depth 1 --filter=blob:none --sparse -b master https://github.com/immortalwrt/luci "$ZT_TMP" 2>&1 | tail -3
	git -C "$ZT_TMP" sparse-checkout set applications/luci-app-zerotier
	[ -f "$ZT_TMP/applications/luci-app-zerotier/Makefile" ] || { echo "::error::luci-app-zerotier 拉取失败"; exit 1; }
	rm -rf luci-app-zerotier
	cp -r "$ZT_TMP/applications/luci-app-zerotier" luci-app-zerotier
	sed -i 's|include \.\./\.\./luci\.mk|include $(TOPDIR)/feeds/luci/luci.mk|' luci-app-zerotier/Makefile
	if grep -q '\.\./\.\./luci\.mk' luci-app-zerotier/Makefile; then
		echo "::error::luci-app-zerotier Makefile 里的 ../../luci.mk 替换失败"
		exit 1
	fi
	rm -rf "$ZT_TMP"
	echo "✅ 已就绪: luci-app-zerotier"
fi

# gecoosac 集客 AC（laipeng668 的 JS 增强版，两个目录展平拷贝）
GECO_TMP="$(mktemp -d)/gecoosac"
git clone --depth 1 -b main https://github.com/laipeng668/luci-app-gecoosac "$GECO_TMP" 2>&1 | tail -3
if [ -f "$GECO_TMP/gecoosac/Makefile" ] && [ -f "$GECO_TMP/luci-app-gecoosac/Makefile" ] && [ -f "$GECO_TMP/LICENSE" ]; then
	rm -rf gecoosac luci-app-gecoosac
	cp -r "$GECO_TMP/gecoosac" ./
	cp -r "$GECO_TMP/luci-app-gecoosac" ./
	cp -f "$GECO_TMP/LICENSE" gecoosac/LICENSE
	sed -i 's|\.\./LICENSE|$(CURDIR)/LICENSE|' gecoosac/Makefile
	if grep -q '\.\./LICENSE' gecoosac/Makefile; then
		echo "::error::gecoosac Makefile 里的 ../LICENSE 没替换成功"
		exit 1
	fi
	echo "✅ 已就绪: gecoosac $(grep -m1 '^PKG_VERSION' gecoosac/Makefile)"
else
	echo "::error::gecoosac 拉取失败或仓库结构变化"
	exit 1
fi
rm -rf "$GECO_TMP"

# OpenClash（vernesong/OpenClash dev 分支，钉提交保证可复现）
# 28c9c7e = 2026-12-29 的 dev 头，PKG_VERSION 0.48.027。
OPENCLASH_COMMIT="28c9c7e1ef8ffeeb35522a295ba36cd848e285da"
# immortalwrt/luci feed 自带旧版 luci-app-openclash（无 INCLUDE_CORE 选项），
# 同名包会顶掉下面拉的新版，先删 feed 里的
if [ "$USES_IMMORTAL_LUCI" = "true" ]; then
	rm -rf ../feeds/luci/applications/luci-app-openclash ../package/feeds/luci/luci-app-openclash
fi
rm -rf OpenClash luci-app-openclash
git clone --single-branch --branch dev https://github.com/vernesong/OpenClash.git OpenClash 2>&1 | tail -3
git -C OpenClash checkout -q "$OPENCLASH_COMMIT"
[ -f OpenClash/luci-app-openclash/Makefile ] || { echo "::error::OpenClash 结构变化，没有 luci-app-openclash/Makefile"; exit 1; }
mv OpenClash/luci-app-openclash ./luci-app-openclash
rm -rf OpenClash luci-app-openclash/.git
echo "✅ 已就绪: luci-app-openclash $(grep -m1 '^PKG_VERSION' luci-app-openclash/Makefile) @ ${OPENCLASH_COMMIT:0:7}"

# MaoFan 主题与仪表盘（钉版 v1.3.4，packages 四件套放入 package/maofan）
rm -rf luci-theme-maofan maofan
git clone --depth=1 --single-branch --branch v1.3.4 https://github.com/huladabang/luci-theme-maofan.git luci-theme-maofan 2>&1 | tail -3
mkdir -p maofan && cp -rf luci-theme-maofan/packages/* maofan/ && rm -rf luci-theme-maofan
[ -f maofan/luci-theme-maofan/Makefile ] || { echo "::error::MaoFan 拉取失败"; exit 1; }
echo "✅ 已就绪: MaoFan v1.3.4"

# luci-theme-argon（上游 feeds 用官方 openwrt luci，没有 argon；
# 从 jerrykuku 拉，钉提交。Makefile 已 include feeds/luci/luci.mk，
# 直接放 package/ 下即可，依赖 wget-ssl/ca-bundle 等都在 packages feed）
ARGON_COMMIT="0968f7ab22571b45ab28b3950b566740dc303062"
rm -rf luci-theme-argon
git clone --single-branch --branch master https://github.com/jerrykuku/luci-theme-argon.git luci-theme-argon 2>&1 | tail -3
git -C luci-theme-argon checkout -q "$ARGON_COMMIT"
[ -f luci-theme-argon/Makefile ] || { echo "::error::luci-theme-argon 拉取失败，没有 Makefile"; exit 1; }
rm -rf luci-theme-argon/.git
echo "✅ 已就绪: luci-theme-argon $(grep -m1 '^PKG_VERSION' luci-theme-argon/Makefile) @ ${ARGON_COMMIT:0:7}"

# honk 源码（daeuniverse feed 里只有 Makefile/build.sh，源码单独检出
# 到包目录的 src/，钉 v0.1.0-beta.7，与 feed Makefile 默认 tag 一致）
HONK_PKG="../feeds/daeuniverse/honk"
[ -d "$HONK_PKG" ] || { echo "::error::honk 包目录不存在: $HONK_PKG（daeuniverse feed 没装上？）"; exit 1; }
HONK_TAG="v0.1.0-beta.7"
if [ -f "$HONK_PKG/src/ci/fetch-doona.sh" ]; then
	echo "honk 源码已存在，跳过克隆"
else
	rm -rf "$HONK_PKG/src"
	git clone --depth 1 --branch "$HONK_TAG" https://github.com/daeuniverse/honk.git "$HONK_PKG/src" 2>&1 | tail -3
	[ -f "$HONK_PKG/src/ci/fetch-doona.sh" ] || { echo "::error::honk 克隆失败: 没有 ci/fetch-doona.sh"; exit 1; }
	echo "✅ 已就绪: honk 源码 @ $HONK_TAG"
fi
# WRT-CORE 的 Rust 工具链步骤从源码里读钉住的版本，这里先校验标志文件在
grep -q 'channel = "1.100.0"' "$HONK_PKG/src/rust-toolchain.toml" || { echo "::error::honk stable 工具链版本变了，更新 WRT-CORE"; exit 1; }
grep -q 'channel = "nightly-2026-10-20"' "$HONK_PKG/src/crates/honk-ebpf/rust-toolchain.toml" || { echo "::error::honk nightly 工具链版本变了，更新 WRT-CORE"; exit 1; }

# epg-sync（山东联通 IPTV 节目单/清单同步，源码在私有研究仓，
# 这里同步 package 骨架+预编译二进制，Makefile 校验 sha256）
rm -rf epg-sync luci-app-epg-sync
cp -r "$GITHUB_WORKSPACE/package/epg-sync" ./
cp -r "$GITHUB_WORKSPACE/package/luci-app-epg-sync" ./
[ -f epg-sync/Makefile ] && [ -f epg-sync/epg-sync.bin ] && [ -f luci-app-epg-sync/Makefile ] || { echo "::error::epg-sync package 缺失"; exit 1; }
(cd epg-sync && sha256sum -c epg-sync.sha256) || { echo "::error::epg-sync 二进制校验失败"; exit 1; }
echo "✅ 已就绪: epg-sync + luci-app-epg-sync"

echo "=========================================="
echo "Scripts/Packages.sh 完成"
echo "=========================================="

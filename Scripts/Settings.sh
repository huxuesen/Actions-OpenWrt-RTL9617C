#!/bin/bash
# SPDX-License-Identifier: MIT
# 仿 OpenWRT-CI-ipq6000 的 Scripts/Settings.sh（默认值定制），
# generate_config() 之后、make defconfig 之前运行，cwd = wrt/。
# 默认值用 WRT_* 环境变量集中定义，见 .github/workflows/RTL9617C.yml。
set -euo pipefail

. "$(dirname "$(realpath "$0")")/function.sh"

#移除 luci-app-attendedsysupgrade（在线升级会冲掉定制固件）
sed -i "/attendedsysupgrade/d" $(find ./feeds/luci/collections/ -type f -name "Makefile")

#修改默认主题（argon 由 Packages.sh 从 jerrykuku 拉，上游官方 luci feed 没有；
# 这里把 LuCI 集合的 bootstrap 换成 WRT_THEME）
sed -i "s/luci-theme-bootstrap/luci-theme-$WRT_THEME/g" $(find ./feeds/luci/collections/ -type f -name "Makefile")

CFG_FILE="./package/base-files/files/bin/config_generate"
#修改默认 IP 地址（LAN）
sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" "$CFG_FILE"
#修改默认主机名
sed -i "s/hostname='[^']*'/hostname='$WRT_NAME'/g" "$CFG_FILE"
#修改默认时区
sed -i "s/timezone='[^']*'/timezone='CST-8'/; s/option timezone.*/option timezone 'CST-8'/" "$CFG_FILE"
sed -i "s|zonename='[^']*'|zonename='Asia/Shanghai'|; s|option zonename.*|option zonename 'Asia/Shanghai'|" "$CFG_FILE"
grep -q "timezone='CST-8'\|option timezone 'CST-8'" "$CFG_FILE" || { echo "::error::时区没写进 config_generate"; exit 1; }
echo "✅ 默认 LAN $WRT_IP / 主机名 $WRT_NAME / 时区 Asia/Shanghai"

#修改 WIFI 名称和密码（密码来自仓库 Secret WRT_WORD）
[ -n "${WRT_WORD:-}" ] || { echo "::error::WRT_WORD 未设置，检查仓库 Secret"; exit 1; }
# RTL9617C 的无线默认走 board.d/04_wireless 的 ucidef_set_country("CN")，
# mac80211.uc 按 wlan.defaults 生成 wireless 配置：有 defaults 才启用
# （disabled=0），没有就生成 OpenWrt 开放网络且默认禁用。
# 所以在这里给 2g/5g 各加一行 ucidef_set_wireless，加密 sae-mixed。
WIFI_BOARD="./target/linux/taurus/base-files/etc/board.d/04_wireless"
if [ -f "$WIFI_BOARD" ]; then
	if grep -q 'ucidef_set_wireless' "$WIFI_BOARD"; then
		echo "04_wireless 已有 ucidef_set_wireless，跳过"
	else
		sed -i "s|ucidef_set_country \"CN\"|ucidef_set_country \"CN\"\n\tucidef_set_wireless \"2g\" \"$WRT_SSID_2G\" \"sae-mixed\" \"$WRT_WORD\"\n\tucidef_set_wireless \"5g\" \"$WRT_SSID_5G\" \"sae-mixed\" \"$WRT_WORD\"|" "$WIFI_BOARD"
		echo "✅ Wi-Fi 默认: 2.4G=$WRT_SSID_2G 5G=$WRT_SSID_5G（sae-mixed，密码来自 Secret）"
	fi
	grep -q "ucidef_set_wireless \"2g\" \"$WRT_SSID_2G\"" "$WIFI_BOARD" || { echo "::error::2.4G SSID 没写进 04_wireless"; exit 1; }
	grep -q "ucidef_set_wireless \"5g\" \"$WRT_SSID_5G\"" "$WIFI_BOARD" || { echo "::error::5G SSID 没写进 04_wireless"; exit 1; }
else
	echo "::error::找不到 $WIFI_BOARD，上游结构变了，Wi-Fi 默认值没法设置"
	exit 1
fi

#仓库 files/ 覆盖进 rootfs（有才拷，没有就跳过）
if [ -d "$GITHUB_WORKSPACE/files" ]; then
	mkdir -p ./files
	cp -a "$GITHUB_WORKSPACE/files/." ./files/
fi

#配置文件修改
echo "CONFIG_PACKAGE_luci=y" >>./.config
echo "CONFIG_LUCI_LANG_zh_Hans=y" >>./.config
echo "CONFIG_PACKAGE_luci-theme-$WRT_THEME=y" >>./.config

#手动调整的插件（workflow_dispatch 的 PACKAGE 输入）
if [ -n "${WRT_PACKAGE:-}" ]; then
	echo -e "$WRT_PACKAGE" >>./.config
fi

echo "=========================================="
echo "Scripts/Settings.sh 完成"
echo "=========================================="

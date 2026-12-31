#!/bin/bash
# SPDX-License-Identifier: MIT
# defconfig 之后硬校验（cwd = wrt/）。
# make defconfig 对依赖不满足 / 符号不存在都是静默剔除，不报错，
# 编完才发现少插件。这里提前拦下：必选包必须 =y，带 ! 的必须不启用。
# 清单来自上游 Actions-OpenWrt-RTL9617C 的 required-packages.txt，
# 按本固件调整：tailscale/openclash/honk 改为必选，dnsmasq 换 dnsmasq-full。
set -uo pipefail

REQUIRED="
rtl9617c-pon-control
rtl9617c-pe-offload
luci-app-rtl9617c-pon
luci-app-rtl9617c-qos-v2
luci-app-rtl9617c-pe
luci-app-frpc
frpc
luci-app-zerotier
zerotier
luci-app-homeproxy
sing-box-tiny
luci-app-gecoosac
gecoosac
openssl-util
coreutils-timeout
kmod-nf-flow
kmod-nft-offload
kmod-nft-tproxy
kmod-wireguard
kmod-tcp-bbr
!sing-box
!luci-app-airoha-npu
!luci-app-rtl9617c-qos
luci-i18n-rtl9617c-pon-zh-cn
luci-i18n-rtl9617c-qos-v2-zh-cn
luci-i18n-rtl9617c-pe-zh-cn
luci
uhttpd
uhttpd-mod-ubus
luci-mod-system
luci-theme-argon
luci-i18n-base-zh-cn
luci-i18n-firewall-zh-cn
luci-i18n-package-manager-zh-cn
luci-compat
luci-lua-runtime
ucode-mod-lua
dnsmasq-full
ip-full
luci-i18n-frpc-zh-cn
luci-i18n-zerotier-zh-cn
luci-i18n-homeproxy-zh-cn
luci-app-upnp
luci-i18n-upnp-zh-cn
kmod-nft-bridge
kmod-tun
kmod-sched-cake
mount-utils
iperf3
ethtool
curl
htop
mtr-nojson
socat
conntrack
kmod-ifb
kmod-sched-core
kmod-sched-connmark
kmod-sched-ctinfo
kmod-nf-conntrack-netlink
kmod-inet-diag
kmod-usb-net
kmod-usb-net-rndis
kmod-usb-net-cdc-ncm
kmod-usb-net-cdc-eem
iptables-nft
ip6tables-nft
iptables-mod-conntrack-extra
iptables-mod-ipopt
iptables-mod-tproxy
iptables-mod-socket
ip6tables-mod-nat
kmod-nft-socket
kmod-nft-compat
kmod-nft-queue
kmod-ipt-ipset
kmod-ipt-ipopt
kmod-ipt-conntrack
kmod-ipt-conntrack-extra
kmod-ipt-tproxy
kmod-ipt-nat
kmod-ip6tables
kmod-ipt-nat6
kmod-dummy
libopenssl-conf
luci-app-filebrowser
luci-i18n-filebrowser-zh-cn
ipset
nftables-json
!docker
!dockerd
!luci-app-dockerman
!luci-i18n-dockerman-zh-cn
!docker-compose
openwrt-keyring
ca-bundle
libatomic
libstdcpp
libpthread
librt
kmod-ovpn-backports
openwrt-fttr
luci-app-fttr
kmod-tyfza1-cane-fpga
squashfs-tools-unsquashfs
!tyfza1-fttr-olt
audio-support
kmod-sound-core
kmod-rtl9617c-fxs
rtl9617c-fxs-tools
luci-app-rtl9617c-fxs
luci-i18n-rtl9617c-fxs-zh-cn
rtl9617c-fxs-h248
!rtl9617c-fxs-v90d
pkg-installer-apk
pkg-installer
luci-app-pkg-installer
luci-app-squishybird
luci-app-rtl9617c-iptv-v2
rtl9617c-iptv-m2u-joiner
rtl9617c-iptv-msd
!luci-app-rtl9617c-iptv-v2_WITH_RTP2HTTPD
luci-app-rtl9617c-status-temp
ruby
ruby-yaml
unzip
curl
ca-bundle
ip-full
kmod-tun
kmod-inet-diag
kmod-nft-tproxy
luci-compat
dnsmasq-full
vmlinux-btf-builtin
v2ray-geoip
v2ray-geosite
tailscale
luci-app-tailscale-community
!vmlinux-btf
!luci-app-passwall2
"

MISS=""
BAD=""
for p in $REQUIRED; do
	case "$p" in
	\!*)
		q="${p#!}"
		if grep -q "^CONFIG_PACKAGE_${q}=y" .config; then
			echo "::error::${q} 不应启用"
			BAD="$BAD $q"
		fi
		;;
	*)
		if ! grep -q "^CONFIG_PACKAGE_${p}=y" .config; then
			MISS="$MISS $p"
		fi
		;;
	esac
done
if [ -n "$MISS" ]; then
	echo "::error::defconfig 之后这些包没有生效:$MISS"
	echo "::error::排查依赖不满足 / 源码没拉到（Scripts/Feeds.sh、Scripts/Packages.sh）"
	exit 1
fi
[ -z "$BAD" ] || exit 1
echo "✅ 必选包校验通过"

# honk/OpenClash 不内置、编单独包：必须是 =m，=y 说明又进固件了，没选说明包产不出来
# 两者的依赖在 REQUIRED 里按 =y 校验，确保后装时依赖已在固件里。
for p in honk luci-app-honk luci-lib-daeuniverse luci-app-openclash; do
	grep -q "^CONFIG_PACKAGE_${p}=m" .config || { echo "::error::${p} 应为 =m（单独包），实际不是"; exit 1; }
done
echo "✅ honk/OpenClash 单独包（=m）校验通过"

# 内核与关键开关（不是 PACKAGE_ 符号，单独查）
for sym in CONFIG_KERNEL_DEBUG_INFO CONFIG_KERNEL_DEBUG_INFO_BTF CONFIG_KERNEL_BPF_EVENTS CONFIG_LUCI_APP_OPENCLASH_INCLUDE_CORE CONFIG_TARGET_MULTI_PROFILE CONFIG_TARGET_PER_DEVICE_ROOTFS; do
	grep -q "^${sym}=y" .config || { echo "::error::${sym} 没有生效（honk/OpenClash/机型包会出问题）"; exit 1; }
done
for sym in CONFIG_KERNEL_DEBUG_INFO_REDUCED CONFIG_PACKAGE_dnsmasq_full_dhcpv6 CONFIG_RUBY_ENABLE_YJIT; do
	if grep -q "^${sym}=y" .config; then
		echo "::error::${sym} 不应开启"
		exit 1
	fi
done
echo "✅ 内核 BTF / OpenClash 内核 / dnsmasq-full DHCPv6 关 / YJIT 关 校验通过"

# 机型选择
if [ -n "${WRT_PROFILE:-}" ] && [ "$WRT_PROFILE" != "all" ]; then
	WANT=$(echo "$WRT_PROFILE" | tr ',' '\n')
	for profile in $WANT; do
		grep -q "^CONFIG_TARGET_DEVICE_taurus_generic_DEVICE_${profile}=y" .config || {
			echo "::error::机型没被选中: ${profile}"
			grep -oE "^CONFIG_TARGET_DEVICE_taurus_generic_DEVICE_[A-Za-z0-9_.-]+=y" .config || true
			exit 1
		}
	done
	EXTRA=$(grep -oE "^CONFIG_TARGET_DEVICE_taurus_generic_DEVICE_[A-Za-z0-9_.-]+=y" .config | sed 's/.*_DEVICE_//; s/=y$//' | grep -vxF "$WANT" || true)
	[ -z "$EXTRA" ] || { echo "::error::除 ${WRT_PROFILE} 外还勾中了: ${EXTRA}"; exit 1; }
	echo "✅ 机型: ${WRT_PROFILE}"
else
	grep -q "^CONFIG_TARGET_ALL_PROFILES=y" .config || { echo "::error::ALL_PROFILES 没生效"; exit 1; }
	echo "✅ 机型: all（全部）"
fi

# 默认值真的落进源码树了
grep -q "$WRT_IP" package/base-files/files/bin/config_generate || { echo "::error::LAN IP $WRT_IP 没写进 config_generate"; exit 1; }
grep -q "ucidef_set_wireless \"2g\" \"$WRT_SSID_2G\"" target/linux/taurus/base-files/etc/board.d/04_wireless || { echo "::error::2.4G SSID 没写进 04_wireless"; exit 1; }
grep -q "ucidef_set_wireless \"5g\" \"$WRT_SSID_5G\"" target/linux/taurus/base-files/etc/board.d/04_wireless || { echo "::error::5G SSID 没写进 04_wireless"; exit 1; }
[ -f feeds/daeuniverse/honk/build.sh ] || { echo "::error::honk build.sh 缺失"; exit 1; }
[ -f feeds/daeuniverse/honk/src/ci/fetch-doona.sh ] || { echo "::error::honk 源码缺失（Packages.sh 没检出）"; exit 1; }
[ -f package/luci-app-openclash/Makefile ] || { echo "::error::OpenClash 缺失"; exit 1; }
echo "✅ 默认值与插件源码校验通过"

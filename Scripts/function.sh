#!/bin/bash
# SPDX-License-Identifier: MIT
# 仿 OpenWRT-CI-ipq6000 的 Scripts/function.sh，内容换成 RTL9617C 的。
# 被 WRT-CORE.yml 的 Custom Settings 步骤 source，cwd = wrt/ 源码根目录。

# eBPF / BTF 配置（honk 必需）
# DEBUG_INFO_BTF 只在 buildbot 默认开，我们不是 buildbot，得显式打开；
# REDUCED 默认开，必须显式关掉，否则 BTF 会被依赖关系悄悄丢掉，
# honk 的 CO-RE 重定位就加载不了。BPF_EVENTS 跟着显式写上。
function cat_ebpf_config() {
	cat >>"$1" <<EOF

# eBPF / BTF（honk）
CONFIG_KERNEL_DEBUG_INFO=y
# CONFIG_KERNEL_DEBUG_INFO_REDUCED is not set
CONFIG_KERNEL_DEBUG_INFO_BTF=y
CONFIG_KERNEL_BPF_EVENTS=y
CONFIG_KERNEL_CGROUPS=y
CONFIG_KERNEL_CGROUP_BPF=y
EOF
}

# 合成 .config：平台配置 + 通用插件，再按 WRT_PROFILE 收敛机型。
# WRT_PROFILE=all（默认）：ALL_PROFILES=y，全部机型一起编。
# 单机型：去掉 ALL_PROFILES，只勾这一台（MULTI_PROFILE + PER_DEVICE_ROOTFS
# 保持，DEVICE_PACKAGES 才会按机型并入 rootfs；单选的
# CONFIG_TARGET_rtl9617c_generic_DEVICE_<profile> 与 MULTI_PROFILE 互斥，
# 不要写它）。
function generate_config() {
	local config_file=".config"
	cat "$GITHUB_WORKSPACE/Config/${WRT_CONFIG}.txt" \
		"$GITHUB_WORKSPACE/Config/GENERAL.txt" >"$config_file"

	if [ -n "${WRT_PROFILE:-}" ] && [ "$WRT_PROFILE" != "all" ]; then
		sed -i '/^CONFIG_TARGET_ALL_PROFILES=/d' "$config_file"
		{
			echo "CONFIG_TARGET_ALL_PROFILES=n"
			echo "CONFIG_TARGET_DEVICE_rtl9617c_generic_DEVICE_${WRT_PROFILE}=y"
			echo "CONFIG_TARGET_DEVICE_PACKAGES_rtl9617c_generic_DEVICE_${WRT_PROFILE}=\"\""
		} >>"$config_file"
		echo "机型收敛为单台: ${WRT_PROFILE}"
	else
		echo "机型: all（全部机型）"
	fi

	cat_ebpf_config "$config_file"
}

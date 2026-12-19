#!/bin/bash
# SPDX-License-Identifier: MIT
# 编译环境准备（以 runner 用户运行，内部 sudo，见 WRT-CORE.yml）。
# 仿 OpenWRT-CI-ipq6000 的同名脚本，但内容用上游 RTL9617C 仓库
# 实测过的精简版：不加 PPA、不 full-upgrade，apt 依赖够用即可。
# RTL9617C 专属需求：
#   - clang/lld/llvm：rtl9617c-wfo-firmware 实时编译 Taroko MIPS32 固件
#   - libbpf-dev/libclang-dev/zstd：honk 的 eBPF 构建
#   - rustup + aarch64-unknown-linux-musl：rtl9617c-pon-control / FTTR /
#     honk（honk 的钉版工具链在 WRT-CORE 里单独装）
set -e
export DEBIAN_FRONTEND=noninteractive

# 腾磁盘：runner 可用空间有限，OpenWrt 全量编 + honk Rust 很容易写满
# （腾达 BE7200 honk 第二构建即挂于 No space left on device）。
# 必须保住 ubuntu.sources（24.04 的主源），删 sources.list.d 前先备份。
sudo cp -a /etc/apt/sources.list.d/ubuntu.sources /tmp/ubuntu.sources.bak 2>/dev/null || true
sudo rm -rf /etc/apt/sources.list.d/* /usr/share/dotnet /usr/local/lib/android \
	/opt/ghc /opt/hostedtoolcache /opt/az /usr/lib/jvm \
	/usr/local/share/powershell /opt/microsoft
[ -f /tmp/ubuntu.sources.bak ] && sudo cp -a /tmp/ubuntu.sources.bak /etc/apt/sources.list.d/ubuntu.sources
sudo docker image prune --all --force || true

sudo -E apt-get -qq update
if ! apt-cache policy build-essential | grep -q 'Candidate: [0-9]'; then
	echo "::error::apt 源为空（build-essential 无候选版本）"
	ls -l /etc/apt/sources.list.d/ 2>/dev/null || true
	exit 1
fi

sudo -E apt-get -qq install -y \
	ack antlr3 asciidoc autoconf automake autopoint binutils bison build-essential \
	bzip2 ccache clang cmake cpio curl device-tree-compiler dos2unix file flex gawk gettext \
	gcc-multilib g++-multilib git gperf haveged help2man intltool libc6-dev-i386 \
	libbpf-dev libclang-dev libelf-dev libfuse-dev libglib2.0-dev libgmp3-dev \
	libltdl-dev libmpc-dev libmpfr-dev libncurses5-dev libncursesw5-dev libpython3-dev \
	libreadline-dev libssl-dev libtool lld llvm lrzsz mkisofs msmtp ninja-build \
	p7zip p7zip-full patch pkgconf python3 python3-pyelftools python3-setuptools \
	qemu-utils rsync scons squashfs-tools subversion swig texinfo uglifyjs \
	upx-ucl unzip vim wget xmlto xxd zlib1g-dev libgnutls28-dev libjson-c-dev \
	libyaml-dev zstd

# Rust（以 runner 用户身份装，cargo 在 $HOME/.cargo）
export PATH="$HOME/.cargo/bin:$PATH"
if ! command -v rustup >/dev/null 2>&1; then
	curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal
	export PATH="$HOME/.cargo/bin:$PATH"
fi
rustup target add aarch64-unknown-linux-musl
echo "✅ Rust 就绪: $(rustc --version) / $(cargo --version)"
echo "✅ LLVM 就绪: $(clang --version | head -1)"

sudo -E apt-get -qq autoremove --purge
sudo -E apt-get -qq clean
df -hT / | tail -1

#!/bin/bash
# SPDX-License-Identifier: MIT
# 仿 OpenWRT-CI-ipq6000 的 Scripts/Handles.sh（拉完包后的修复），
# feeds install 之后运行，cwd = wrt/package/。
set -euo pipefail

PKG_PATH="$PWD"

#修复 OpenClash 内核下载 URL（$$CORE_ARCH 被展开两次吃掉）
# 上游 Makefile 用 $$CORE_ARCH 取 shell 变量，但 OpenWrt 包构建会把
# 这段展开两次：第一次 $$ 变 $，第二次 $C 被当成 make 变量吃掉，
# URL 变成 clash-ORE_ARCH.tar.gz 直接 404（腾达 BE7200 第二构建
# 即挂于此，本地 make 复现过）。改成 $$$$CORE_ARCH 后 URL 正确。
# 幂等：已经是 $$$$ 的不动，上游以后自己修了也不会重复改。
OC_MK="./luci-app-openclash/Makefile"
if [ -f "$OC_MK" ]; then
	if grep -q '\$\$\$\$CORE_ARCH' "$OC_MK"; then
		echo "OpenClash CORE_ARCH 已是 \$\$\$\$ 写法，跳过"
	else
		sed -i 's/\$\$CORE_ARCH/$$$$CORE_ARCH/g' "$OC_MK"
		echo "✅ OpenClash CORE_ARCH 已修: \$\$ -> \$\$\$\$"
	fi
	if grep -qE '(^|[^$])\$\$CORE_ARCH' "$OC_MK"; then
		echo "::error::OpenClash Makefile 里还有未修的 \$\$CORE_ARCH"
		grep -n 'CORE_ARCH' "$OC_MK"
		exit 1
	fi
	cd "$PKG_PATH" && echo "openclash has been fixed!"
fi

#修复 Rust 编译失败（ci-llvm 预编译包会被上游删掉导致 404）
RUST_FILE=$(find ../feeds/packages/ -maxdepth 3 -type f -wholename "*/rust/Makefile" 2>/dev/null | head -1)
if [ -n "$RUST_FILE" ] && [ -f "$RUST_FILE" ]; then
	if grep -q 'ci-llvm=true' "$RUST_FILE"; then
		sed -i 's/ci-llvm=true/ci-llvm=false/g' "$RUST_FILE"
		echo "✅ rust ci-llvm 已关"
	fi
	cd "$PKG_PATH" && echo "rust has been fixed!"
fi

# musl-fts 的 autoreconf 需要 libtool 的 m4 定义，aclocal 只搜 staging，
# 系统装的 libtool 用不上；给它补 libtool/host 构建依赖
MUSL_FTS_MK="./libs/musl-fts/Makefile"
if [ -f "$MUSL_FTS_MK" ] && ! grep -q 'libtool/host' "$MUSL_FTS_MK"; then
	sed -i 's#^include $(INCLUDE_DIR)/package.mk#PKG_BUILD_DEPENDS+=libtool/host\n\ninclude $(INCLUDE_DIR)/package.mk#' "$MUSL_FTS_MK"
	grep -q 'libtool/host' "$MUSL_FTS_MK" || { echo "::error::musl-fts 补 libtool/host 失败"; exit 1; }
	echo "✅ musl-fts 已补 libtool/host 构建依赖"
fi
# autoreconf 生成的 aclocal.m4 与 staging libtool 版本不一致（2.4.7 vs 2.6.2），
# 关掉 autoreconf，用源码自带的 configure/Makefile.in
if [ -f "$MUSL_FTS_MK" ] && grep -q '^PKG_FIXUP:=autoreconf' "$MUSL_FTS_MK"; then
	sed -i '/^PKG_FIXUP:=autoreconf/d' "$MUSL_FTS_MK"
	echo "✅ musl-fts 已关 autoreconf"
fi
# aclocal 只搜 staging，tools/libtool 不装 m4；把系统 libtool 的 m4 拷进 staging
for aclocal_dir in ../staging_dir/host/share/aclocal ../staging_dir/hostpkg/share/aclocal ../staging_dir/target-aarch64_cortex-a53_musl/host/share/aclocal ../staging_dir/target-aarch64_cortex-a53_musl/usr/share/aclocal; do
	mkdir -p "$aclocal_dir"
	cp -f /usr/share/aclocal/libtool.m4 /usr/share/aclocal/lt*.m4 "$aclocal_dir/" 2>/dev/null || true
done
ls ../staging_dir/hostpkg/share/aclocal/libtool.m4 >/dev/null 2>&1 || { echo "::error::libtool.m4 没拷进 staging"; exit 1; }
echo "✅ libtool.m4 已进 staging aclocal"

echo "=========================================="
echo "Scripts/Handles.sh 完成"
echo "=========================================="

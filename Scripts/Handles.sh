#!/bin/bash
# SPDX-License-Identifier: MIT
# 仿 OpenWRT-CI-ipq6000 的 Scripts/Handles.sh（拉完包后的修复），
# feeds install 之后运行，cwd = wrt/package/。
set -euo pipefail

PKG_PATH="$PWD"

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

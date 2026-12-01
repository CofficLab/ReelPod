#!/usr/bin/env bash
# 为测试包准备 vendored FFmpeg / mpv 动态库。
#
# 背景：PluginPlayback 在 macOS 下链接 PluginHEVCDecoder（FFmpeg）与 mpv，
# 这些第三方库以 @rpath 方式引用，测试 bundle 运行时必须在 rpath 目录里
# 找到它们，否则 dlopen 失败（signal 5）。
#
# 另外，vendored dylib 自带的签名在拷贝后会失效，AMFI 会拒绝加载并直接杀掉
# 测试进程（signal 9），所以拷贝后必须做一次 ad-hoc 重签。
#
# 用法：在 `swift test` 之前手动执行一次（与 FactoryReelPod / FactoryiOS 同约定），
# 工作目录为包目录。

set -euo pipefail

PKG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "${PKG_DIR}/../.." && pwd)"
DEST="${BUILT_PRODUCTS_DIR:-${PKG_DIR}/.build/out/Products/Debug}"

SOURCES=(
  "${REPO_ROOT}/Packages/PluginHEVCDecoder/Sources/FFmpegC/dylibs"
  "${REPO_ROOT}/Packages/MPVKit/Sources/MPVC/dylibs"
)

if [ ! -d "${DEST}" ]; then
  echo "stage-vendored-dylibs: 目标目录不存在，跳过：${DEST}"
  exit 0
fi

copied=()
for src in "${SOURCES[@]}"; do
  [ -d "${src}" ] || continue
  for dylib in "${src}"/*.dylib; do
    [ -e "${dylib}" ] || continue
    cp -p "${dylib}" "${DEST}/"
    copied+=("$(basename "${dylib}")")
  done
done

if [ "${#copied[@]}" -eq 0 ]; then
  echo "stage-vendored-dylibs: 没有需要拷贝的动态库"
  exit 0
fi

# 只对本次拷贝的库重签，避免影响 SwiftPM 自己产出的动态库。
for name in "${copied[@]}"; do
  codesign --force --sign - --timestamp=none "${DEST}/${name}" >/dev/null 2>&1 || true
done

echo "stage-vendored-dylibs: 已准备 ${#copied[@]} 个动态库 -> ${DEST}"

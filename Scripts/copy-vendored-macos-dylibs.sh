#!/usr/bin/env bash
set -euo pipefail

# Copy vendored FFmpeg + libmpv dylibs into ReelPod.app/Contents/Frameworks and
# sign them with the same identity Xcode selected for the app archive. Unsigned
# or differently-signed nested dylibs can make TestFlight/App Store builds open
# as "damaged" even when local Debug runs work.

if [[ "${PLATFORM_NAME:-}" != "macosx" ]]; then
  echo "Skipping dylib copy for non-macOS platform (${PLATFORM_NAME:-unknown})"
  exit 0
fi

if [[ "${CODE_SIGNING_ALLOWED:-YES}" == "NO" ]]; then
  echo "Skipping dylib copy/sign because CODE_SIGNING_ALLOWED=NO"
  exit 0
fi

FRAMEWORKS_DIR="${BUILT_PRODUCTS_DIR}/${FRAMEWORKS_FOLDER_PATH}"
FFMPEG_DYLIBS_DIR="${SRCROOT}/Packages/PluginHEVCDecoder/Sources/FFmpegC/dylibs"
MPV_DYLIBS_DIR="${SRCROOT}/Packages/MPVKit/Sources/MPVC/dylibs"
SIGN_IDENTITY="${EXPANDED_CODE_SIGN_IDENTITY:-${CODE_SIGN_IDENTITY:-}}"
APP_MIN_OS="${MACOSX_DEPLOYMENT_TARGET:-}"

mkdir -p "${FRAMEWORKS_DIR}"

copy_dylibs_from() {
  local source_dir="$1"
  local label="$2"

  if [[ ! -d "${source_dir}" ]]; then
    echo "error: ${label} dylibs directory not found at ${source_dir}" >&2
    exit 1
  fi

  shopt -s nullglob
  local dylibs=("${source_dir}"/*.dylib)
  shopt -u nullglob

  if [[ "${#dylibs[@]}" -eq 0 ]]; then
    echo "error: no ${label} dylibs found at ${source_dir}" >&2
    exit 1
  fi

  for dylib in "${dylibs[@]}"; do
    cp -p "${dylib}" "${FRAMEWORKS_DIR}/"
  done
  echo "Copied ${#dylibs[@]} ${label} dylibs to ${FRAMEWORKS_DIR}"
}

copy_dylibs_from "${FFMPEG_DYLIBS_DIR}" "FFmpeg"
copy_dylibs_from "${MPV_DYLIBS_DIR}" "mpv"

CHECK_SCRIPT="${SRCROOT}/Scripts/check-vendored-macos-dylibs.sh"
if [[ -x "${CHECK_SCRIPT}" ]]; then
  "${CHECK_SCRIPT}" "${FRAMEWORKS_DIR}"
else
  echo "error: missing vendored dylib self-containment checker at ${CHECK_SCRIPT}" >&2
  exit 1
fi

version_greater_than() {
  local left="$1"
  local right="$2"
  local left_major="${left%%.*}"
  local right_major="${right%%.*}"
  local left_minor="${left#*.}"
  local right_minor="${right#*.}"
  left_minor="${left_minor%%.*}"
  right_minor="${right_minor%%.*}"

  [[ "${left_major}" =~ ^[0-9]+$ ]] || left_major=0
  [[ "${right_major}" =~ ^[0-9]+$ ]] || right_major=0
  [[ "${left_minor}" =~ ^[0-9]+$ ]] || left_minor=0
  [[ "${right_minor}" =~ ^[0-9]+$ ]] || right_minor=0

  (( left_major > right_major || (left_major == right_major && left_minor > right_minor) ))
}

if [[ -n "${APP_MIN_OS}" ]] && command -v vtool >/dev/null 2>&1; then
  for dylib in "${FRAMEWORKS_DIR}"/*.dylib; do
    [[ -e "${dylib}" ]] || continue
    dylib_min_os="$(
      vtool -show-build "${dylib}" 2>/dev/null |
        awk '/platform MACOS/{in_macos=1} in_macos && /minos/{print $2; exit}'
    )"
    if [[ -n "${dylib_min_os}" ]] && version_greater_than "${dylib_min_os}" "${APP_MIN_OS}"; then
      echo "error: $(basename "${dylib}") requires macOS ${dylib_min_os}, but app deployment target is ${APP_MIN_OS}" >&2
      exit 1
    fi
  done
fi

if [[ -z "${SIGN_IDENTITY}" ]]; then
  echo "error: no code signing identity available for vendored dylibs" >&2
  exit 1
fi

for dylib in "${FRAMEWORKS_DIR}"/*.dylib; do
  [[ -e "${dylib}" ]] || continue
  xattr -cr "${dylib}" || true
  codesign --force --sign "${SIGN_IDENTITY}" --options runtime --timestamp=none "${dylib}"
  codesign --verify --strict "${dylib}"
done

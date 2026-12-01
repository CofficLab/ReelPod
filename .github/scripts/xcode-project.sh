#!/bin/bash
#
# xcode-project.sh - Locate and edit Xcode project version settings
#
# 参考 CofficLab/Cisum 的同名脚本。Xcode 27 使用 JSON 格式的
# project.xcproj，这里负责定位工程文件并读写版本设置。
#
# Source this file; do not execute it directly.
#

xcode_project_file() {
  local root="${1:-$(pwd)}"
  local name candidate
  local prune=(-not -path "*/.build/*" -not -path "*/.git/*")

  for name in project.xcproj project.pbxproj; do
    candidate=$(find "$root" -type f -name "$name" "${prune[@]}" 2>/dev/null \
      | head -n 1 || true)
    if [ -n "$candidate" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  return 1
}

xcode_project_setting() {
  local file="$1"
  local setting="$2"
  local value=""

  if [ ! -f "$file" ]; then
    return 1
  fi

  case "$file" in
    *.xcproj)
      value=$(grep -m 1 -oE "\"${setting}\": \"[^\"]*\"" "$file" 2>/dev/null \
        | sed -E 's/.*: "(.*)"/\1/' || true)
      ;;
    *)
      value=$(grep -m 1 -oE "${setting} = [^;]*" "$file" 2>/dev/null \
        | sed -E 's/.*=[[:space:]]*//; s/^"//; s/"$//' || true)
      ;;
  esac

  if [ -z "$value" ]; then
    return 1
  fi

  printf '%s\n' "$value"
}

xcode_project_setting_count() {
  local file="$1"
  local setting="$2"
  local value="$3"
  local count=0

  [ -f "$file" ] || { printf '0\n'; return 0; }

  case "$file" in
    *.xcproj)
      count=$(grep -c "\"${setting}\": \"${value}\"" "$file" 2>/dev/null || true)
      ;;
    *)
      count=$(grep -c "${setting} = ${value};" "$file" 2>/dev/null || true)
      ;;
  esac

  printf '%s\n' "${count:-0}"
}

# Replace every occurrence of a setting that currently holds <old> with <new>.
# Rewrite via a temp file so the same implementation works with BSD and GNU sed.
xcode_project_set_setting() {
  local file="$1"
  local setting="$2"
  local old="$3"
  local new="$4"
  local escaped tmp

  escaped=$(printf '%s' "$old" | sed 's/\./\\./g')
  tmp=$(mktemp)

  case "$file" in
    *.xcproj)
      sed -E "s/(\"${setting}\": )\"${escaped}\"/\1\"${new}\"/g" "$file" > "$tmp"
      ;;
    *)
      sed -E "s/(${setting} = )${escaped};/\1${new};/g" "$file" > "$tmp"
      ;;
  esac

  mv "$tmp" "$file"
}

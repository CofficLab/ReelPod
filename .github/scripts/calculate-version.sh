#!/bin/bash
#
# calculate-version.sh - Calculate the next semantic version
#
# 参考 CofficLab/Cisum 的同名脚本。
#
# Usage: ./calculate-version.sh
# Output: <version> (e.g., 1.2.52)
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

INCREMENT_TYPE=$("${SCRIPT_DIR}/bump-version.sh")

GIT_TAG=$(git describe --tags --match "v*" --abbrev=0 2>/dev/null || echo "v0.0.0")
GIT_TAG="${GIT_TAG#v}"

PROJECT_FILE=$(find . -maxdepth 1 -name "*.xcodeproj" -print -quit)

if [ -z "$PROJECT_FILE" ]; then
  echo "Error: No .xcodeproj file found in current directory" >&2
  exit 1
fi

PROJECT_VERSION=$(grep -m1 '"MARKETING_VERSION"' "$PROJECT_FILE/project.xcproj" \
  | sed 's/.*"MARKETING_VERSION": *"\([^"]*\)".*/\1/' | xargs)

LAST_TAG=$(printf '%s\n%s\n' "$GIT_TAG" "$PROJECT_VERSION" | sort -V | tail -n1)

IFS='.' read -r MAJOR MINOR PATCH <<< "$LAST_TAG"

MAJOR=${MAJOR:-0}
MINOR=${MINOR:-0}
PATCH=${PATCH:-0}

case $INCREMENT_TYPE in
  major)
    NEW_MAJOR=$((MAJOR + 1))
    NEW_VERSION="${NEW_MAJOR}.0.0"
    ;;
  minor)
    NEW_MINOR=$((MINOR + 1))
    NEW_VERSION="${MAJOR}.${NEW_MINOR}.0"
    ;;
  patch)
    NEW_PATCH=$((PATCH + 1))
    NEW_VERSION="${MAJOR}.${MINOR}.${NEW_PATCH}"
    ;;
  *)
    echo "Error: Unknown increment type '$INCREMENT_TYPE'" >&2
    exit 1
    ;;
esac

echo "$NEW_VERSION"

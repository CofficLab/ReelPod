#!/bin/bash
#
# bump-version.sh - Calculate next version based on Conventional Commits
#
# 参考 CofficLab/Cisum 的同名脚本：分析上一个 v* tag 以来的提交，
# 决定 major / minor / patch 递增级别。
#
# Usage: ./bump-version.sh
# Output: major|minor|patch
#

set -euo pipefail

LAST_TAG=$(git describe --tags --match "v*" --abbrev=0 2>/dev/null || echo "v0.0.0")

# Subjects drive the type prefixes; full messages are needed for footers.
SUBJECTS=$(git log ${LAST_TAG}..HEAD --pretty=format:%s 2>/dev/null || echo "")
MESSAGES=$(git log ${LAST_TAG}..HEAD --pretty=format:%B 2>/dev/null || echo "")

if [ -z "$SUBJECTS" ]; then
  echo "patch"
  exit 0
fi

if echo "$MESSAGES" | grep -qE '^BREAKING CHANGE:'; then
  echo "major"
  exit 0
fi

if echo "$SUBJECTS" | grep -qE '^(feat|fix|refactor|perf)(\([^)]*\))?!:'; then
  echo "major"
  exit 0
fi

if echo "$SUBJECTS" | grep -qE '^feat(\([^)]*\))?:'; then
  echo "minor"
  exit 0
fi

echo "patch"

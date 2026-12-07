#!/bin/bash
# WorktreeRemove hook
# worktree-create.sh で作った worktree を git-wt で片付け、wt.deletehook とマージ済みブランチの削除を効かせる。
# 未マージのブランチは作業の取りこぼしを防ぐため残し、worktree だけ消す。

set -euo pipefail

INPUT=$(cat)
WT_PATH=$(jq -r '.worktree_path // empty' <<<"$INPUT")

if [ -z "$WT_PATH" ]; then
  echo "worktree-remove: worktree_path が入力にありません" >&2
  exit 1
fi
[ -d "$WT_PATH" ] || exit 0

COMMON_DIR=$(git -C "$WT_PATH" rev-parse --path-format=absolute --git-common-dir)
cd "$(dirname "$COMMON_DIR")"

if git wt -d "$WT_PATH" >&2; then
  exit 0
fi

echo "worktree-remove: git wt -d が失敗したため、ブランチを残して worktree のみ削除します" >&2
git worktree remove --force "$WT_PATH" >&2

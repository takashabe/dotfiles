#!/bin/bash
# WorktreeRemove hook
# worktree-create.sh で作った worktree を git-wt で片付け、wt.deletehook とマージ済みブランチの削除を効かせる。
# 未マージのブランチは作業の取りこぼしを防ぐため残し、worktree だけ消す。
# git wt -d が拒否した削除（未コミットの変更・wt.deletehook の失敗）は強制削除で上書きしない。作業ディレクトリ内の未コミット作業はブランチを残しても戻らないため。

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

RC=0
git wt -d "$WT_PATH" >&2 || RC=$?
if [ "$RC" -ne 0 ]; then
  echo "worktree-remove: git wt -d が終了コード $RC で失敗したため、worktree を残します" >&2
fi
exit "$RC"

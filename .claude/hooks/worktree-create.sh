#!/bin/bash
# WorktreeCreate hook
# Claude Code 標準の worktree 作成を git-wt に置き換え、wt.copy / wt.hook / wt.basedir を Claude 経由の worktree にも効かせる。
# stdout は worktree パスとして解釈されるため、git-wt の出力はすべて stderr に逃がす。

set -euo pipefail

INPUT=$(cat)
NAME=$(jq -r '.name // empty' <<<"$INPUT")
CWD=$(jq -r '.cwd // empty' <<<"$INPUT")

if [ -z "$NAME" ] || [ -z "$CWD" ]; then
  echo "worktree-create: name/cwd が入力にありません" >&2
  exit 1
fi

# linked worktree から呼ばれても basedir の {gitroot} がメインリポジトリ基準になるよう、共通 git dir の親で実行する。
COMMON_DIR=$(git -C "$CWD" rev-parse --path-format=absolute --git-common-dir)
cd "$(dirname "$COMMON_DIR")"

BRANCH="claude/$NAME"

worktree_path_of_branch() {
  git worktree list --porcelain | awk -v b="branch refs/heads/$BRANCH" '
    /^worktree / { p = substr($0, 10) }
    $0 == b      { print p; exit }
  '
}

WT_PATH=$(worktree_path_of_branch)
if [ -n "$WT_PATH" ]; then
  echo "$WT_PATH"
  exit 0
fi

# git-wt は既存ブランチに start-point を渡すとエラーにするため、ブランチが残っている場合はそれを checkout する。
if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
  git wt --nocd "$BRANCH" >&2
else
  # Claude 標準 (worktree.baseRef=fresh) と同じくリモートの既定ブランチから切る。origin/HEAD が無いリポジトリは HEAD にフォールバック。
  START_POINT=$(git symbolic-ref -q --short refs/remotes/origin/HEAD || echo HEAD)
  git wt --nocd "$BRANCH" "$START_POINT" >&2
fi

WT_PATH=$(worktree_path_of_branch)

if [ -z "$WT_PATH" ]; then
  echo "worktree-create: $BRANCH の worktree パスを特定できません" >&2
  exit 1
fi

echo "$WT_PATH"

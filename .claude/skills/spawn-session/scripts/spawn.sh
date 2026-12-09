#!/usr/bin/env bash
# usage: spawn.sh <branch> [start-point] < prompt
set -euo pipefail

branch=${1:?branch を指定してください}
start_point=${2:-}

# 引数は git と claude のオプションとして解釈されうる。許可なしで実行されるスクリプトなので、
# --upload-pack= や --dangerously-skip-permissions のような値を入口で弾く
if ! git check-ref-format --branch "$branch" >/dev/null 2>&1; then
  echo "ブランチ名として不正です: $branch" >&2
  exit 1
fi
if [ -n "$start_point" ]; then
  if ! git check-ref-format --branch "${start_point#origin/}" >/dev/null 2>&1; then
    echo "起点として不正です: $start_point" >&2
    exit 1
  fi
fi

if [ -z "${TMUX:-}" ]; then
  echo "tmux の中で実行してください" >&2
  exit 1
fi

prompt_file=$(mktemp "${TMPDIR:-/tmp}/spawn-session-prompt.XXXXXX")
cat >"$prompt_file"
if [ ! -s "$prompt_file" ]; then
  echo "プロンプトが空です" >&2
  exit 1
fi
if [ "$(head -c 1 "$prompt_file")" = "-" ]; then
  echo "プロンプトを - で始めると claude のオプションとして解釈されます" >&2
  exit 1
fi

# linked worktree から呼ばれても git wt の basedir がメインリポジトリ基準になるよう、共通 git dir の親で実行する
cd "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"

worktree_of() {
  git worktree list --porcelain | awk -v b="branch refs/heads/$1" '
    /^worktree / { p = substr($0, 10) }
    $0 == b      { print p; exit }
  '
}

wt_path=$(worktree_of "$branch")
if [ -z "$wt_path" ]; then
  # git wt は既存ブランチに start-point を渡すとエラーにする
  if git show-ref --verify --quiet "refs/heads/$branch"; then
    git wt --nocd "$branch" >&2
  else
    if [[ "$start_point" == origin/* ]]; then
      git fetch -q origin "${start_point#origin/}"
    fi
    git wt --nocd "$branch" ${start_point:+"$start_point"} >&2
  fi
  wt_path=$(worktree_of "$branch")
fi
if [ -z "$wt_path" ]; then
  echo "$branch の worktree のパスを特定できません" >&2
  exit 1
fi

window_name=${branch##*/}
pane=$(tmux new-window -d -c "$wt_path" -n "$window_name" -P -F '#{pane_id}')
tmux send-keys -t "$pane" "ide.sh && claude \"\$(cat '$prompt_file')\"" Enter

echo "worktree=$wt_path"
echo "window=$window_name"
echo "pane=$pane"

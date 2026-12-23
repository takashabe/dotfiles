#!/usr/bin/env bash
# usage: spawn.sh [-m model] [-e effort] <branch> [start-point] < prompt
set -euo pipefail

model=opus
effort=high
while getopts m:e: opt; do
  case $opt in
    m) model=$OPTARG ;;
    e) effort=$OPTARG ;;
    *) exit 1 ;;
  esac
done
shift $((OPTIND - 1))

# model と effort は起動コマンドの文字列に埋め込んでシェルに打ち込むため、クォートを壊す文字と - で始まる値を弾く
model_re='^[A-Za-z0-9][]A-Za-z0-9._[-]*$'
if [[ ! "$model" =~ $model_re ]]; then
  echo "モデルとして不正です: $model" >&2
  exit 1
fi
case $effort in
  low | medium | high | xhigh | max) ;;
  *)
    echo "effort として不正です: $effort" >&2
    exit 1
    ;;
esac

branch=${1:?branch を指定してください}
start_point=${2:-}

# 引数は git と claude のオプションとして解釈されうる。許可なしで実行されるスクリプトなので、
# --upload-pack= や --dangerously-skip-permissions のような値を入口で弾く
if ! git check-ref-format --branch "$branch" >/dev/null 2>&1; then
  echo "ブランチ名として不正です: $branch" >&2
  exit 1
fi
window_name=${branch##*/}
# git はブランチ名の途中の要素が - で始まるのを許す。rex window new はタブ名を位置引数で受け、-- はコマンドの区切りに使うため、ここで弾く
if [[ "$window_name" == -* ]]; then
  echo "ブランチ名の最後の要素を - で始めると rex のオプションとして解釈されます: $branch" >&2
  exit 1
fi
if [ -n "$start_point" ]; then
  if ! git check-ref-format --branch "${start_point#origin/}" >/dev/null 2>&1; then
    echo "起点として不正です: $start_point" >&2
    exit 1
  fi
fi

if [ -n "${REX_BLOCK:-}" ]; then
  mux=rex
  # Rex は REX_BIN_DIR を渡すだけで、PATH に rex が入るかはシェルの設定しだいのため
  rex_bin=$(type -P rex || true)
  if [ -z "$rex_bin" ]; then
    rex_bin="${REX_BIN_DIR:-$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS}/rex"
  fi
elif [ -n "${TMUX:-}" ]; then
  mux=tmux
else
  echo "Rex か tmux の中で実行してください" >&2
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
  # 見つけた時点で awk を exit させると、worktree が多いとき git が SIGPIPE を受け、pipefail でスクリプトごと落ちるため、最後まで読む
  git worktree list --porcelain | awk -v b="branch refs/heads/$1" '
    /^worktree / { p = substr($0, 10) }
    $0 == b      { print p }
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

command="ide.sh && claude --model '$model' --effort '$effort' \"\$(cat '$prompt_file')\""
case $mux in
  rex)
    # claude をタブのプログラムとして起動せずシェルに打ち込むのは、claude を抜けてもタブをシェルとして使い続けるため
    pane=$("$rex_bin" window new "$window_name" -c "$wt_path" --focus=false --json | jq -er '.block_ids[0]')
    "$rex_bin" send -b "$pane" "$command"
    "$rex_bin" send-key -b "$pane" enter
    ;;
  tmux)
    pane=$(tmux new-window -d -c "$wt_path" -n "$window_name" -P -F '#{pane_id}')
    tmux send-keys -t "$pane" "$command" Enter
    ;;
esac

echo "worktree=$wt_path"
echo "window=$window_name"
echo "pane=$pane"
echo "model=$model"
echo "effort=$effort"

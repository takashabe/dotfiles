#!/usr/bin/env bash

set -euo pipefail

top_ratio=0.7

tmux_ide() {
  # -t を省くとセッションの現在の window が対象になり、バックグラウンドの window から実行すると別の window を操作するため
  local target
  target=${TMUX_PANE:-$(tmux display-message -p '#{pane_id}')}

  # Count sidebar panes marked by tmux-agent-sidebar (@pane_role=sidebar)
  local sidebar_count pane_count work_pane_count
  sidebar_count=$(tmux list-panes -t "$target" -F '#{@pane_role}' | grep -c '^sidebar$' || true)
  pane_count=$(tmux list-panes -t "$target" | wc -l)
  work_pane_count=$((pane_count - sidebar_count))

  if [ "$work_pane_count" -eq 1 ]; then
    # Find the main (non-sidebar) pane and create IDE layout
    local main_pane bottom_pane
    main_pane=$(tmux list-panes -t "$target" -F '#{pane_id}|#{@pane_role}' | grep -v '|sidebar$' | head -1 | cut -d'|' -f1)
    bottom_pane=$(tmux split-window -d -v -l 30% -t "$main_pane" -P -F '#{pane_id}')
    tmux split-window -d -h -t "$bottom_pane"
  elif [ "$work_pane_count" -eq 3 ]; then
    # Find the bottom-left pane (2nd non-sidebar pane) and adjust size
    local bottom_left_pane
    bottom_left_pane=$(tmux list-panes -t "$target" -F '#{pane_id}|#{@pane_role}' | grep -v '|sidebar$' | sed -n '2p' | cut -d'|' -f1)
    tmux resize-pane -t "$bottom_left_pane" -y 30%
  fi

  # Resize sidebar to 15% width
  local sidebar_pane
  sidebar_pane=$(tmux list-panes -t "$target" -F '#{pane_id}|#{@pane_role}' | grep '|sidebar$' | cut -d'|' -f1)
  if [ -n "$sidebar_pane" ]; then
    tmux resize-pane -t "$sidebar_pane" -x 15%
  fi
}

herdr_ide() {
  local layout pane_count
  layout=$(herdr pane layout --current)
  pane_count=$(jq '.result.layout.panes | length' <<<"$layout")

  if [ "$pane_count" -eq 1 ]; then
    local main_pane bottom_pane
    main_pane=$(jq -r '.result.layout.panes[0].pane_id' <<<"$layout")
    bottom_pane=$(herdr pane split --pane "$main_pane" --direction down --ratio "$top_ratio" --cwd "$PWD" --no-focus | jq -r '.result.pane.pane_id')
    herdr pane split --pane "$bottom_pane" --direction right --ratio 0.5 --cwd "$PWD" --no-focus >/dev/null
  elif [ "$pane_count" -eq 3 ]; then
    local root_ratio bottom_left_pane delta
    root_ratio=$(jq -r '
      .result.layout as $l
      | $l.splits[]
      | select(.direction == "down" and .rect == $l.area)
      | .ratio
    ' <<<"$layout")
    if [ -z "$root_ratio" ]; then
      return 0
    fi
    bottom_left_pane=$(jq -r '.result.layout.panes | max_by(.rect.y, -.rect.x) | .pane_id' <<<"$layout")
    delta=$(jq -n --argjson r "$root_ratio" --argjson t "$top_ratio" '$t - $r')
    if jq -en --argjson d "$delta" '$d > 0' >/dev/null; then
      herdr pane resize --pane "$bottom_left_pane" --direction down --amount "$delta" >/dev/null
    elif jq -en --argjson d "$delta" '$d < 0' >/dev/null; then
      herdr pane resize --pane "$bottom_left_pane" --direction up --amount "$(jq -n --argjson d "$delta" '-$d')" >/dev/null
    fi
  fi
}

rex() {
  # Rex は REX_BIN_DIR を渡すだけで、PATH に rex が入るかはシェルの設定しだいのため
  local bin
  bin=$(type -P rex || true)
  if [ -z "$bin" ]; then
    bin="${REX_BIN_DIR:-$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS}/rex"
  fi
  "$bin" "$@"
}

rex_ide() {
  # -b を省くとフォーカス中の block が起点になり、バックグラウンドのタブから実行すると別の window を分割するため
  local self session_id window_id pane_count
  self=$REX_BLOCK
  read -r session_id window_id < <(rex block inspect "$self" --json | jq -r '[.session_id, .block.window_id] | @tsv')
  pane_count=$(rex window inspect -s "$session_id" "$window_id" --json | jq '[.layers[0].layout | .. | objects | select(has("block_id"))] | length')

  if [ "$pane_count" -eq 1 ]; then
    local bottom_pane
    bottom_pane=$(rex split -b "$self" --split below --cwd "$PWD" --focus=false --json | jq -r '.block_ids[0]')
    rex split -b "$bottom_pane" --split right --cwd "$PWD" --focus=false >/dev/null
  elif [ "$pane_count" -ne 3 ]; then
    return 0
  fi

  # Rex.app に表示中のウィンドウでは rex split --ratio が効かず 50% になるため、分割後に境界を動かして比率を決める
  local top_pane bottom_left_pane
  read -r top_pane bottom_left_pane < <(rex window inspect -s "$session_id" "$window_id" --json | jq -r '
    .layers[0].layout.split
    | select(.direction == "vertical")
    | [([.before | .. | objects | select(has("block_id"))][0].block_id),
       ([.after | .. | objects | select(has("block_id"))][0].block_id)]
    | @tsv')
  if [ -z "${top_pane:-}" ]; then
    return 0
  fi
  rex api call session.resize_pane "$(jq -nc --arg s "$session_id" --arg b "$top_pane" --arg a "$bottom_left_pane" --argjson r "$top_ratio" \
    '{session_id: $s, direction: "vertical", before_block_id: $b, after_block_id: $a, ratio: $r}')" >/dev/null
}

if [ -n "${REX_BLOCK:-}" ]; then
  rex_ide
elif [ "${HERDR_ENV:-}" = "1" ]; then
  herdr_ide
elif [ -n "${TMUX:-}" ]; then
  tmux_ide
else
  echo "Rex、tmux、herdr のどれかの中で実行してください" >&2
  exit 1
fi

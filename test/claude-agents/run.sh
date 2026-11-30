#!/bin/bash
set -uo pipefail

bin="$(cd "$(dirname "$0")/../.." && pwd)/bin/claude-agents"
root=$(mktemp -d)
sleepers=()
cleanup() {
  [ ${#sleepers[@]} -gt 0 ] && kill "${sleepers[@]}" 2>/dev/null
  rm -rf "$root"
}
trap cleanup EXIT

export CLAUDE_AGENTS_SESSIONS_DIR="$root/sessions"
export CLAUDE_AGENTS_SEEN_FILE="$root/state/seen.json"
mkdir -p "$CLAUDE_AGENTS_SESSIONS_DIR"

fails=0
assert_eq() {
  local desc=$1 want=$2 got=$3
  if [ "$want" = "$got" ]; then
    echo "ok   $desc"
  else
    echo "FAIL $desc"
    echo "     want: $want"
    echo "     got:  $got"
    fails=$((fails + 1))
  fi
}

proc_start() {
  local stat
  stat=$(cat "/proc/$1/stat")
  stat=${stat##*) }
  awk '{print $20}' <<<"$stat"
}

# $(...) で呼ぶと背景の sleep が stdout を握ったままになり置換が終わらないため、結果は変数で返す
spawn() {
  sleep 600 >/dev/null &
  sleepers+=("$!")
  spawned=$!
}

write_session() {
  jq -n --argjson pid "$1" --arg ps "$2" "{pid: \$pid, procStart: \$ps, kind: \"interactive\"} + $3" \
    >"$CLAUDE_AGENTS_SESSIONS_DIR/$1.json"
}

list() { "$bin" list; }

spawn; desktop=$spawned
spawn; tmux_pid=$spawned
spawn; term=$spawned
spawn; busy=$spawned
spawn; headless=$spawned
spawn; reused=$spawned

write_session "$desktop" "$(proc_start "$desktop")" \
  '{sessionId: "s-desktop", name: "desktop job", cwd: "/w/a", entrypoint: "claude-desktop", hostSessionId: "local_x", status: "idle", statusUpdatedAt: 2000}'
write_session "$tmux_pid" "$(proc_start "$tmux_pid")" \
  '{sessionId: "s-tmux", cwd: "/w/tmux-repo", tmux: "work:@1.%1", status: "idle", statusUpdatedAt: 3000}'
write_session "$term" "$(proc_start "$term")" \
  '{sessionId: "s-term", name: "term job", cwd: "/w/c", status: "idle", statusUpdatedAt: 1000}'
write_session "$busy" "$(proc_start "$busy")" \
  '{sessionId: "s-busy", name: "busy job", cwd: "/w/d", tmux: "work:@2.%5", status: "busy", statusUpdatedAt: 4000}'
write_session "$headless" "$(proc_start "$headless")" \
  '{sessionId: "s-headless", name: "headless", cwd: "/w/e", kind: "print", status: "idle", statusUpdatedAt: 5000}'
write_session "$reused" "1" \
  '{sessionId: "s-reused", name: "reused pid", cwd: "/w/f", status: "idle", statusUpdatedAt: 6000}'
write_session 999999999 "1" \
  '{sessionId: "s-dead", name: "dead", cwd: "/w/g", status: "idle", statusUpdatedAt: 7000}'
echo '{broken' >"$CLAUDE_AGENTS_SESSIONS_DIR/123.json"

assert_eq "dead, pid-reused, non-interactive and broken files are excluded" \
  "s-busy s-desktop s-term s-tmux" \
  "$(list | jq -r 'map(.sessionId) | sort | join(" ")')"

assert_eq "surface is derived from entrypoint and tmux" \
  "desktop terminal tmux" \
  "$(list | jq -r '[.[] | select(.sessionId != "s-busy") | .surface] | sort | join(" ")')"

assert_eq "name falls back to the cwd basename" \
  "tmux-repo" \
  "$(list | jq -r '.[] | select(.sessionId == "s-tmux") | .name')"

assert_eq "never-seen idle sessions are unread, busy is not" \
  "s-tmux:true s-desktop:true s-term:true s-busy:false" \
  "$(list | jq -r 'map("\(.sessionId):\(.unread)") | join(" ")')"

"$bin" ack "$desktop"
assert_eq "ack marks only that session read" \
  "s-tmux:true s-term:true s-busy:false s-desktop:false" \
  "$(list | jq -r 'map("\(.sessionId):\(.unread)") | join(" ")')"

write_session "$desktop" "$(proc_start "$desktop")" \
  '{sessionId: "s-desktop", name: "desktop job", cwd: "/w/a", entrypoint: "claude-desktop", hostSessionId: "local_x", status: "idle", statusUpdatedAt: 2500}'
assert_eq "a session that finished another turn after ack is unread again" \
  "true" \
  "$(list | jq -r '.[] | select(.sessionId == "s-desktop") | .unread')"

echo '{"s-dead": 1, "s-gone": 1}' >"$CLAUDE_AGENTS_SEEN_FILE"
"$bin" ack --all
assert_eq "ack --all reads everything and drops ended sessions from the state" \
  "s-busy s-desktop s-term s-tmux|0" \
  "$(jq -r 'keys | join(" ")' "$CLAUDE_AGENTS_SEEN_FILE")|$(list | jq '[.[] | select(.unread)] | length')"

"$bin" jump "$term" 2>/dev/null
assert_eq "jump to a plain-terminal session succeeds without a focus target" "0" "$?"

"$bin" jump 424242 2>/dev/null
assert_eq "jump to an unknown pid fails" "1" "$?"

mkdir -p "$root/stub"
export CALLS="$root/calls.log"
cat >"$root/stub/tmux" <<'EOF'
#!/bin/bash
echo "tmux $*" >>"$CALLS"
[ "$1" = list-clients ] && echo "100 /dev/pts/9 $STUB_CLIENT_PID"
exit 0
EOF
cat >"$root/stub/hyprctl" <<'EOF'
#!/bin/bash
echo "hyprctl $*" >>"$CALLS"
[ "$1" = clients ] && echo "[{\"pid\": $STUB_WINDOW_PID}]"
exit 0
EOF
cat >"$root/stub/xdg-open" <<'EOF'
#!/bin/bash
echo "xdg-open $*" >>"$CALLS"
EOF
chmod +x "$root/stub"/*
spawn
export STUB_CLIENT_PID=$spawned STUB_WINDOW_PID=$$

wait_for_call() {
  local i
  for i in $(seq 50); do
    grep -qF "$1" "$CALLS" 2>/dev/null && return 0
    sleep 0.05
  done
  return 1
}

: >"$CALLS"
PATH="$root/stub:$PATH" "$bin" jump "$desktop"
wait_for_call "xdg-open"
assert_eq "jump to a desktop session opens its deep link and focuses the app" \
  'hyprctl dispatch hl.dsp.focus({ window = "class:com.anthropic.Claude" })|xdg-open claude://claude.ai/epitaxy/local_x' \
  "$(sort "$CALLS" | paste -sd'|')"

: >"$CALLS"
PATH="$root/stub:$PATH" "$bin" jump "$tmux_pid"
assert_eq "jump to a tmux session switches the latest client to the pane and focuses its terminal window" \
  "tmux switch-client -c /dev/pts/9 -t %1|tmux select-window -t %1|tmux select-pane -t %1|hyprctl dispatch hl.dsp.focus({ window = \"pid:$$\" })" \
  "$(grep -E 'switch-client|select-|dispatch' "$CALLS" | paste -sd'|')"

echo 'not json' >"$CLAUDE_AGENTS_SEEN_FILE"
assert_eq "a broken seen file is treated as nothing read" \
  "3" \
  "$(list | jq '[.[] | select(.unread)] | length')"

rm -f "$CLAUDE_AGENTS_SESSIONS_DIR"/*.json
assert_eq "no sessions yields an empty array" "[]" "$(list)"
"$bin" ack --all
assert_eq "ack --all with no sessions is a no-op" "0" "$?"

echo
if [ "$fails" -gt 0 ]; then
  echo "$fails failure(s)"
  exit 1
fi
echo "all passed"

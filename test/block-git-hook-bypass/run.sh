#!/usr/bin/env bash
set -uo pipefail

hook=${HOOK:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.claude/hooks" && pwd -P)/block-git-hook-bypass.sh}

failures=0

ok() { printf 'ok   %s\n' "$1"; }
fail() {
  printf 'FAIL %s\n     %s\n' "$1" "$2"
  failures=$((failures + 1))
}

run_hook() {
  jq -n --arg c "$1" '{tool_input:{command:$c}}' | bash "$hook" 2>&1
}

expect_block() {
  local name=$1 want=$2 command=$3 out status
  out=$(run_hook "$command")
  status=$?
  if [ "$status" -eq 2 ] && [[ $out == *"$want"* ]]; then
    ok "$name"
  else
    fail "$name" "status=$status out=$out"
  fi
}

expect_allow() {
  local name=$1 command=$2 out status
  out=$(run_hook "$command")
  status=$?
  if [ "$status" -eq 0 ]; then
    ok "$name"
  else
    fail "$name" "status=$status out=$out"
  fi
}

expect_block "CLAUDECODE を空にして push" CLAUDECODE 'CLAUDECODE= git push'
expect_block "CLAUDECODE を export で上書き" CLAUDECODE 'export CLAUDECODE=; git push'
expect_block "env で CLAUDECODE を空にする" CLAUDECODE 'env CLAUDECODE= git push'
expect_block "引用符で崩した CLAUDECODE" CLAUDECODE 'CLAUDE""CODE= git push'
expect_block "エスケープで崩した CLAUDECODE" CLAUDECODE 'CLAUDE\CODE= git push'
expect_block "printf -v で CLAUDECODE を書き換える" CLAUDECODE 'printf -v CLAUDECODE ""; git push'
expect_block "空のバッククォートで崩した CLAUDECODE" CLAUDECODE 'export CLAUDE``CODE=; git push'
expect_block "空の \$() で崩した CLAUDECODE" CLAUDECODE 'env CLAUDE$()CODE= git push'
expect_block "ブレース展開で崩した CLAUDECODE" CLAUDECODE 'env CLAUDE{,}CODE= git push'

expect_allow "コミットメッセージ中の Claude Code" 'git commit -m "Claude Code のシェルでも動かす"'
expect_allow "claude と codex の OR 検索" "git ls-files | grep -iE 'claude|codex'"
expect_allow ".claude と codex を並べたパス" 'git ls-files .claude codex'
expect_allow "claude_code を含む名前" 'ls ~/.config/claude_code'
expect_allow "別名の環境変数" 'CLAUDE_CODE_ENTRYPOINT=cli git status'
expect_allow "大文字で空白をはさんだ文章" 'git commit -m "CLAUDE CODE 対応"'

expect_block "--no-verify" "no-verify" 'git push --no-verify'
expect_block "hooksPath の上書き" "hooksPath" 'git -c core.hooksPath=/dev/null push'
expect_block "gh pr merge" "マージ" 'gh pr merge 12'
expect_allow "通常の push" 'git push -u origin HEAD'

[ "$failures" -eq 0 ] || exit 1

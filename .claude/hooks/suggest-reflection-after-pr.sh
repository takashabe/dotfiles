#!/usr/bin/env bash
# WHY: /learn と /retro はセッションの文脈が残っているうちに実行しないと材料が消えるが、
# 本人が思い出すのに任せると忘れる。レビュー依頼は GitHub の画面で出すためセッションから見えず、
# 見える範囲で最も近い区切りである PR 作成の成功を合図にする。
# 両スキルは disable-model-invocation のため、Claude には実行させず勧めさせるだけにする。
set -uo pipefail

input=$(cat)

cmd=$(jq -r '.tool_input.command // ""' <<<"$input" 2>/dev/null)
grep -qE '(^|[^[:alnum:]_-])gh[[:space:]]+pr[[:space:]]+create([[:space:]]|$)' <<<"$cmd" || exit 0

# --help や --dry-run でも成功扱いで来るため、PR の URL が出たときだけ作成とみなす
out=$(jq -r '.tool_response.stdout // ""' <<<"$input" 2>/dev/null)
grep -qE 'https://github\.com/[^[:space:]]+/pull/[0-9]+' <<<"$out" || exit 0

ctx='PR を作成しました。このターンの最後のメッセージで、開発の振り返りとして次の2つを実行するよう本人に一度だけ勧めてください。どちらも本人が入力するコマンドで、Claude からは実行しないでください。
- `/learn`: このセッションで得た知見・判断・疑問を Obsidian Vault に残す
- `/retro`: このセッションで Agent が手間取った点から、リポジトリの lint・CI・AGENTS.md などの改善候補を出す
このセッションですでに勧めていれば繰り返さないでください。'

jq -n --arg c "$ctx" '{hookSpecificOutput:{hookEventName:"PostToolUse", additionalContext:$c}}'
exit 0

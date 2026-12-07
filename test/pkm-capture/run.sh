#!/usr/bin/env bash
set -uo pipefail

cmd=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../bin" && pwd -P)/pkm-capture
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

failures=0

ok() { printf 'ok   %s\n' "$1"; }
fail() {
  printf 'FAIL %s\n     %s\n' "$1" "$2"
  failures=$((failures + 1))
}

expect_fail() {
  local name=$1 want=$2 out status
  shift 2
  out=$("$@" 2>&1)
  status=$?
  if [ "$status" -ne 0 ] && [[ $out == *"$want"* ]]; then
    ok "$name"
  else
    fail "$name" "status=$status out=$out"
  fi
}

new_vault() {
  local v="$work/$1"
  mkdir -p "$v/.obsidian" "$v/Inbox"
  printf '%s\n' "$v"
}

note="$work/note.md"
printf -- '---\ntype: capture\n---\n\n本文\n' >"$note"

vault=$(new_vault vault)
out=$(OBSIDIAN_VAULT="$vault" XDG_CONFIG_HOME="$work/cfg" "$cmd" "$note")
if [ -f "$out" ] && [[ $out == "$vault/Inbox/"*.md ]] && cmp -s "$note" "$out"; then
  ok "保存して作成パスを返す"
else
  fail "保存して作成パスを返す" "out=$out"
fi

expect_fail "OBSIDIAN_VAULT 未設定" "未設定" \
  env OBSIDIAN_VAULT= "$cmd" "$note"
expect_fail "存在しない Vault" "Obsidian Vault ではありません" \
  env OBSIDIAN_VAULT="$work/nope" "$cmd" "$note"
mkdir -p "$work/plain/Inbox"
expect_fail ".obsidian のないディレクトリ" "Obsidian Vault ではありません" \
  env OBSIDIAN_VAULT="$work/plain" "$cmd" "$note"
mkdir -p "$work/noinbox/.obsidian"
expect_fail "Inbox がない" "Inbox がありません" \
  env OBSIDIAN_VAULT="$work/noinbox" "$cmd" "$note"
expect_fail "入力ファイルがない" "入力ファイルがありません" \
  env OBSIDIAN_VAULT="$vault" "$cmd" "$work/missing.md"
expect_fail "引数なし" "usage" \
  env OBSIDIAN_VAULT="$vault" "$cmd"

: >"$work/empty.md"
expect_fail "空の本文" "空" \
  env OBSIDIAN_VAULT="$vault" "$cmd" "$work/empty.md"
head -c 70000 /dev/zero | tr '\0' 'a' >"$work/big.md"
expect_fail "大きすぎる本文" "超えています" \
  env OBSIDIAN_VAULT="$vault" "$cmd" "$work/big.md"

escape=$(new_vault escape)
rmdir "$escape/Inbox"
mkdir -p "$work/outside"
ln -s "$work/outside" "$escape/Inbox"
expect_fail "Inbox の symlink で Vault 外へ出ない" "Vault の外" \
  env OBSIDIAN_VAULT="$escape" "$cmd" "$note"
if [ -z "$(ls -A "$work/outside")" ]; then ok "Vault 外に何も書かれていない"; else fail "Vault 外に何も書かれていない" "$(ls "$work/outside")"; fi

for s in 'AKIAABCDEFGHIJKLMNOP' 'ghp_abcdefghijklmnopqrstuvwxyz0123' '-----BEGIN RSA PRIVATE KEY-----' 'password: hunter2hunter2'; do
  printf 'x\n%s\n' "$s" >"$work/secret.md"
  expect_fail "秘密情報を拒否: ${s:0:12}" "秘密情報" \
    env OBSIDIAN_VAULT="$vault" XDG_CONFIG_HOME="$work/cfg" "$cmd" "$work/secret.md"
done

printf 'token: リフレッシュトークンの寿命は短くする\nsecret = 共有しない\n' >"$work/prose.md"
if out=$(OBSIDIAN_VAULT="$vault" XDG_CONFIG_HOME="$work/cfg" "$cmd" "$work/prose.md" 2>&1); then
  ok "token などの語を含む普通の文章は拒否しない"
else
  fail "token などの語を含む普通の文章は拒否しない" "$out"
fi

mkdir -p "$work/cfg/pkm"
printf '# 社名など\n\nAcmeCorp\n' >"$work/cfg/pkm/deny-patterns"
printf 'acmecorp の件\n' >"$work/deny.md"
expect_fail "deny-patterns を大文字小文字無視で拒否" "deny-patterns" \
  env OBSIDIAN_VAULT="$vault" XDG_CONFIG_HOME="$work/cfg" "$cmd" "$work/deny.md"
if out=$(OBSIDIAN_VAULT="$vault" XDG_CONFIG_HOME="$work/cfg" "$cmd" "$note"); then
  ok "deny-patterns のコメント・空行で誤拒否しない"
else
  fail "deny-patterns のコメント・空行で誤拒否しない" "$out"
fi

conc=$(new_vault conc)
pids=()
for i in $(seq 1 20); do
  printf 'note %s\n' "$i" >"$work/c$i.md"
  OBSIDIAN_VAULT="$conc" "$cmd" "$work/c$i.md" >/dev/null &
  pids+=($!)
done
for p in "${pids[@]}"; do wait "$p"; done
count=$(find "$conc/Inbox" -name '*.md' | wc -l)
distinct=$(cat "$conc"/Inbox/*.md | sort -u | wc -l)
if [ "$count" -eq 20 ] && [ "$distinct" -eq 20 ]; then
  ok "同時20件で衝突・上書きしない"
else
  fail "同時20件で衝突・上書きしない" "files=$count distinct=$distinct"
fi

if [ "$failures" -gt 0 ]; then
  printf '\n%d failure(s)\n' "$failures"
  exit 1
fi
printf '\nall passed\n'

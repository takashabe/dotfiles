#!/bin/bash
set -uo pipefail

bin="$(cd "$(dirname "$0")/../.." && pwd)/bin/clamav-scan-home"
root=$(mktemp -d)
trap 'chmod -R u+r "$root"; rm -rf "$root"' EXIT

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

export HOME=$root
export LC_ALL=C
mk() {
  mkdir -p "$(dirname "$root/$1")"
  : >"$root/$1"
}

mk Downloads/a.zip
mk dev/src/github.com/x/app/main.go
mk dev/src/github.com/x/app/node_modules/left-pad/index.js
mk dev/src/github.com/x/app/web/node_modules/.bin/vite
mk dev/src/github.com/x/app/.git/objects/pack/p.pack
mk dev/pkg/mod/golang.org/x/mod@v0.1.0/go.mod
mk go/pkg/mod/cache/download/x.zip
mk .cache/go-build/00/abc
mk .npm/_cacache/index
mk .local/share/pnpm/store/v11/files/00/abc
mk .cargo/registry/cache/x.crate
mk .cargo/bin/rg
# プロジェクト内の pkg/mod は Go のモジュールキャッシュではないので対象に残す
mk dev/src/github.com/x/app/pkg/mod/mod.go
# node_modules という名前のファイルは除外対象のディレクトリではない
mk notes/node_modules
mk secret/unreadable
chmod 000 "$root/secret/unreadable"
mkfifo "$root/Downloads/fifo"

want=$(printf '%s\n' \
  .cargo/bin/rg \
  Downloads/a.zip \
  dev/src/github.com/x/app/main.go \
  dev/src/github.com/x/app/pkg/mod/mod.go \
  notes/node_modules | sort)
got=$("$bin" --list | sed "s|^$root/||" | sort)
assert_eq "依存キャッシュ・.git・読めないファイル・通常ファイル以外を除き、それ以外を列挙する" "$want" "$got"

got=$("$bin" --list "$root/Downloads" | sed "s|^$root/||" | sort)
assert_eq "引数のディレクトリ配下だけを列挙する" "Downloads/a.zip" "$got"

fakebin=$root/fakebin
mkdir -p "$fakebin"
cat >"$fakebin/clamdscan" <<'EOF'
#!/bin/bash
[ "$1" = "--ping" ] && exit "${FAKE_PING_RC:-0}"
seen_dashes=false
for a in "$@"; do
  case $a in
    --file-list=*) sed 's/^/list:/' "${a#--file-list=}" >>"$SCAN_LOG" ;;
    --) seen_dashes=true ;;
    *) $seen_dashes && printf 'arg:%q\n' "$a" >>"$SCAN_LOG" ;;
  esac
done
printf '%s\n' "${FAKE_OUT:-}"
exit "${FAKE_RC:-0}"
EOF
cat >"$fakebin/notify-send" <<'EOF'
#!/bin/bash
echo "$5|$6" >>"$NOTIFY_LOG"
EOF
chmod +x "$fakebin"/*
export PATH="$fakebin:$PATH" NOTIFY_LOG=$root/notify.log SCAN_LOG=$root/scan.log
scan_dir=$root/Downloads

run_scan() {
  : >"$NOTIFY_LOG"
  FAKE_OUT=$1 FAKE_RC=$2 FAKE_PING_RC=${3:-0} "$bin" "$scan_dir" >/dev/null 2>&1
  echo "rc=$? $(cut -d'|' -f1 "$NOTIFY_LOG" | paste -sd,)"
}

assert_eq "検出なしなら通知せず成功する" "rc=0 " "$(run_scan '' 0)"
assert_eq "検出したら警告を通知して失敗する" "rc=1 ClamAV: 定期スキャンで検出しました" \
  "$(run_scan "$scan_dir/a.zip: Eicar-Test-Signature FOUND" 1)"
assert_eq "スキャン中に消えたファイルのエラーは数えない" "rc=0 " \
  "$(run_scan "ERROR: Can't access file $root/vanished" 2)"
assert_eq "存在するファイルを開けなかったら通知して失敗する" "rc=1 ClamAV: スキャンできなかったファイルがあります" \
  "$(run_scan "ERROR: Can't access file $scan_dir/a.zip" 2)"
assert_eq "エラー行なしで異常終了したら通知して失敗する" "rc=1 ClamAV: スキャンできなかったファイルがあります" \
  "$(run_scan '' 2)"
assert_eq "clamd に繋がらなければスキャンせず通知して失敗する" "rc=1 ClamAV: 定期スキャンを実行できません" \
  "$(run_scan '' 0 1)"

odd_dir=$root/odd
odd_name=$odd_dir/$'evil\n'$root/odd/ok.txt
mkdir -p "$odd_dir" "$(dirname "$odd_name")"
: >"$odd_dir/ok.txt"
: >"$odd_name"
: >"$SCAN_LOG"
FAKE_OUT='' FAKE_RC=0 "$bin" "$odd_dir" >/dev/null 2>&1
want=$(printf 'list:%s\narg:%q' "$odd_dir/ok.txt" "$odd_name")
assert_eq "改行を含む名前は一覧に入れず、引数でそのまま渡す" "$want" "$(cat "$SCAN_LOG")"

if [ "$fails" -gt 0 ]; then
  echo "$fails failed"
  exit 1
fi
echo "all passed"

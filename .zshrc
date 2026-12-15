typeset -U path PATH
path=(
  /opt/homebrew/bin(N-/)
  /opt/homebrew/sbin(N-/)
  /usr/bin
  /usr/sbin
  /bin
  /sbin
  /usr/local/bin(N-/)
  /usr/local/sbin(N-/)
  /Library/Apple/usr/bin
)

# ログインシェルは zsh のまま、対話用に開いた最初のシェルだけ fish に切り替える（Arch Wiki の fish の項の方式）
# fish から zsh を明示的に起動したときや、zsh -c でコマンドを実行するときは切り替えない
if [[ $(ps -o comm= -p $PPID) != *fish && -z $ZSH_EXECUTION_STRING && $SHLVL == 1 ]] && command -v fish >/dev/null; then
  [[ -o login ]] && exec fish --login
  exec fish
fi

. "$HOME/.local/share/../bin/env"

[[ "$TERM_PROGRAM" == "kiro" ]] && . "$(kiro --locate-shell-integration-path zsh)"




# Added by Antigravity
export PATH="/Users/takashabe/.antigravity/antigravity/bin:$PATH"


source ~/.safe-chain/scripts/init-posix.sh # Safe-chain Zsh initialization script
# CF CLI completions
[[ -f "/Users/takashabe/.config/cf/completions/_cf.zsh" ]] && source "/Users/takashabe/.config/cf/completions/_cf.zsh"

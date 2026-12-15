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

# ここから下はツールのインストーラが追記したもの。dotfiles を入れたばかりのマシンではまだ無いことがあるため、存在するときだけ読む
[[ -f "$HOME/.local/bin/env" ]] && . "$HOME/.local/bin/env"
[[ "$TERM_PROGRAM" == "kiro" ]] && (( $+commands[kiro] )) && . "$(kiro --locate-shell-integration-path zsh)"
path=("$HOME/.antigravity/antigravity/bin"(N-/) $path)
[[ -f "$HOME/.safe-chain/scripts/init-posix.sh" ]] && source "$HOME/.safe-chain/scripts/init-posix.sh"

# 補完スクリプトは compdef を呼ぶため、先に compinit しておく
autoload -Uz compinit && compinit
[[ -f "$HOME/.config/cf/completions/_cf.zsh" ]] && source "$HOME/.config/cf/completions/_cf.zsh"

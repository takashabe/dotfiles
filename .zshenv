# Cargo を入れる前のマシンでもエラーにしないため、あるときだけ読む
[[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

# fish を通らずに起動した Claude Code のシェルでも pkm-capture が Vault を見つけられるようにする
export OBSIDIAN_VAULT="${OBSIDIAN_VAULT:-$HOME/garden}"

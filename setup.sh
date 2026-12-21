#!/bin/bash

DOTFILES=$HOME/dotfiles

# ln -sf だと既存の実ファイルを黙って置き換えて手元の設定を失うため、シンボリックリンク以外は警告してスキップする
# dest が / で終わる場合はそのディレクトリ配下に src と同名で張る
link() {
  local sudo=()
  if [ "$1" = "--sudo" ]; then
    sudo=(sudo)
    shift
  fi
  local src=${1%/} dest=$2
  case $dest in
    */) dest=$dest$(basename "$src") ;;
  esac

  if [ -L "$dest" ]; then
    local current
    current=$(readlink "$dest")
    [ "${current%/}" = "$src" ] && return 0
    "${sudo[@]}" ln -sfn "$src" "$dest"
  elif [ -e "$dest" ]; then
    echo "WARN: skipped $dest (exists and is not a symlink)" >&2
  else
    local parent
    parent=$(dirname "$dest")
    [ -d "$parent" ] || "${sudo[@]}" mkdir -p "$parent"
    "${sudo[@]}" ln -s "$src" "$dest"
  fi
}

## .rc files for home directory
link "$DOTFILES/.zshenv" "$HOME/"
link "$DOTFILES/.zshrc" "$HOME/"
# ターミナルを開くたびに login が出す Last login の表示を消すため
touch "$HOME/.hushlogin"
link "$DOTFILES/.tmux.conf" "$HOME/"
link "$DOTFILES/.gitconfig" "$HOME/"
link "$DOTFILES/.gitignore" "$HOME/"
link "$DOTFILES/.tigrc" "$HOME/"
link "$DOTFILES/.terraformrc" "$HOME/"
link "$DOTFILES/.yabairc" "$HOME/"
link "$DOTFILES/.skhdrc" "$HOME/"
link "$DOTFILES/.myclirc" "$HOME/"
link "$DOTFILES/.codex" "$HOME/"
link "$DOTFILES/.claude" "$HOME/"

## $HOME/bin
for f in "$DOTFILES"/bin/*; do
  link "$f" "$HOME/bin/"
done

# $HOME/.config
link "$DOTFILES/.config/fish/config.fish" "$HOME/.config/fish/"
link "$DOTFILES/.config/karabiner" "$HOME/.config/"
link "$DOTFILES/.config/nvim" "$HOME/.config/"
link "$DOTFILES/.config/tmux" "$HOME/.config/"
link "$DOTFILES/.config/alacritty" "$HOME/.config/"
link "$DOTFILES/.config/rofi" "$HOME/.config/"
link "$DOTFILES/.config/i3" "$HOME/.config/"
link "$DOTFILES/.config/i3blocks" "$HOME/.config/"
link "$DOTFILES/.config/Xresources.d" "$HOME/.config/"
link "$DOTFILES/.config/fontconfig" "$HOME/.config/"
link "$DOTFILES/.config/wezterm" "$HOME/.config/"
link "$DOTFILES/.config/go" "$HOME/.config/"
link "$DOTFILES/.config/lazygit" "$HOME/.config/"
link "$DOTFILES/.config/ghostty" "$HOME/.config/"
link "$DOTFILES/.config/tmuxp" "$HOME/.config/"
link "$DOTFILES/.config/bat" "$HOME/.config/"
link "$DOTFILES/.config/mcphub" "$HOME/.config/"
link "$DOTFILES/.config/gitui" "$HOME/.config/"
link "$DOTFILES/.config/zellij" "$HOME/.config/"
link "$DOTFILES/.config/hypr" "$HOME/.config/"
link "$DOTFILES/.config/niri" "$HOME/.config/"
link "$DOTFILES/.config/ironbar" "$HOME/.config/"
link "$DOTFILES/.config/noctalia" "$HOME/.config/"
link "$DOTFILES/.config/environment.d" "$HOME/.config/"
link "$DOTFILES/.config/herdr/config.toml" "$HOME/.config/herdr/"
link "$DOTFILES/.config/vivaldi-stable.conf" "$HOME/.config/"
link "$DOTFILES/.config/starship.toml" "$HOME/.config/"

# vscode
if [ "$(uname)" = "Linux" ]; then
  CODE_PATH=$HOME/.config/Code/User/
else
  CODE_PATH="$HOME/Library/Application Support/Code/User/"
fi
link "$DOTFILES/.config/code/vsicons.settings.json" "$CODE_PATH"
link "$DOTFILES/.config/code/settings.json" "$CODE_PATH"
link "$DOTFILES/.config/code/keybindings.json" "$CODE_PATH"

# macOS では Vault が ~/Documents にあるため、~/garden から張って OBSIDIAN_VAULT を OS 間で同じ値に保つ
if [ "$(uname)" = "Darwin" ] && [ -d "$HOME/Documents/garden/.obsidian" ]; then
  link "$HOME/Documents/garden" "$HOME/garden"
fi

# Obsidian は Vault 内の .obsidian に設定と workspace.json などの状態を混ぜて書くため、手で決めた設定だけをファイル単位で張る
OBSIDIAN_VAULT=${OBSIDIAN_VAULT:-$HOME/garden}
if [ -d "$OBSIDIAN_VAULT/.obsidian" ]; then
  link "$DOTFILES/obsidian/.obsidian.vimrc" "$OBSIDIAN_VAULT/"
  (cd "$DOTFILES/obsidian/.obsidian" && find . -type f) | while read -r f; do
    link "$DOTFILES/obsidian/.obsidian/${f#./}" "$OBSIDIAN_VAULT/.obsidian/${f#./}"
  done
fi

if [ "$(uname)" = "Linux" ]; then
  echo "=== Linux only ==="
  link "$DOTFILES/.config/xremap/" "$HOME/.config/"
  link "$DOTFILES/.config/systemd/user/xremap.service" "$HOME/.config/systemd/user/"
  link "$DOTFILES/.config/systemd/user/hyprland-session.target" "$HOME/.config/systemd/user/"
  ln -sfn linux "$DOTFILES/.config/ghostty/os"
  link "$DOTFILES/.gitconfig.credential.linux" "$HOME/.gitconfig.credential"
  link "$DOTFILES/.config/paru" "$HOME/.config/"
  # ~/.config/dms は DMS 自身が settings.json を書き換えるため丸ごとは張らず、自作プラグインだけを張る
  for d in "$DOTFILES"/.config/dms/plugins/*/; do
    link "$d" "$HOME/.config/dms/plugins/"
  done
  link "$DOTFILES/.local/share/applications/screenshot.desktop" "$HOME/.local/share/applications/"
  link "$DOTFILES/.local/share/applications/tiling-restart.desktop" "$HOME/.local/share/applications/"

  # /etc
  link --sudo "$DOTFILES/etc/greetd/config.toml" /etc/greetd/config.toml
  for f in "$DOTFILES"/etc/sysctl.d/*; do
    link --sudo "$f" /etc/sysctl.d/
  done
  ## network, time
  for f in "$DOTFILES"/etc/NetworkManager/conf.d/*; do
    link --sudo "$f" /etc/NetworkManager/conf.d/
  done
  sudo ln -sf "$DOTFILES/etc/nftables.conf" /etc/nftables.conf
  sudo systemctl enable --now nftables systemd-timesyncd
  ## 1password
  # ブラウザ検証のため root 所有である必要があり、symbolic link だと動かないためコピーする
  sudo install -D -o root -g root -m 755 "$DOTFILES/etc/1password/custom_allowed_browsers" /etc/1password/custom_allowed_browsers
  ## xremap
  sudo modprobe uinput
  sudo cp "$DOTFILES/etc/modules-load.d/uinput.conf" /etc/modules-load.d/uinput.conf
  # symbolic link だと動かないためコピーする
  sudo cp "$DOTFILES/etc/udev/rules.d/99-input.rules" /etc/udev/rules.d/
  ## clamav
  if command -v clamd >/dev/null; then
    # freshclam が clamav ユーザーで clamd.conf を読み、権限 700 のホーム配下へのリンクは辿れないためコピーする
    sudo install -D -o root -g root -m 644 "$DOTFILES/etc/clamav/clamd.conf" /etc/clamav/clamd.conf
    # root で動くユニットの設定をユーザーが書き換えられるファイルへのリンクにすると、
    # ユーザー権限から root でコマンドを実行できてしまうためコピーする
    for d in "$DOTFILES"/etc/systemd/system/clamav-*.service.d; do
      sudo install -D -o root -g root -m 644 "$d/override.conf" "/etc/systemd/system/$(basename "$d")/override.conf"
    done
    sudo systemctl daemon-reload
    # clamd はウイルス定義が無いと起動条件を満たさず黙ってスキップされるため、先に一度取得する
    compgen -G '/var/lib/clamav/daily.c[vl]d' >/dev/null || sudo freshclam
    sudo systemctl enable --now clamav-freshclam clamav-daemon clamav-clamonacc
    for f in clamav-notify.service clamav-scan-home.service clamav-scan-home.timer; do
      link "$DOTFILES/.config/systemd/user/$f" "$HOME/.config/systemd/user/"
    done
    systemctl --user daemon-reload
    systemctl --user enable --now clamav-notify.service clamav-scan-home.timer
  fi
fi

if [ "$(uname)" = "Darwin" ]; then
  echo "=== macOS only ==="
  # -int 1 == 15ms
  # Bluetooth キーボードのキーを離した信号が遅れて届いたとき、150ms では連打になったため
  defaults write -g InitialKeyRepeat -int 15
  defaults write -g KeyRepeat -int 1
  # settings
  link "$DOTFILES/.gitconfig.credential.darwin" "$HOME/.gitconfig.credential"
  link "$DOTFILES/.config/sketchybar/" "$HOME/.config/"
  # OmniWM は設定ファイルの横に shell/ やバックアップを作るため、ディレクトリではなくファイル単位で張る
  link "$DOTFILES/.config/omniwm/settings.luau" "$HOME/.config/omniwm/"
  # Rex も設定ファイルの横にバックアップを作るため、ファイル単位で張る
  link "$DOTFILES/.config/rex/init.lua" "$HOME/.config/rex/"
  ln -sfn darwin "$DOTFILES/.config/ghostty/os"
  # enable key repeat for vscode. https://twismik0.hatenablog.com/entry/2017/08/14/115502
  defaults write com.microsoft.VSCode ApplePressAndHoldEnabled -bool false
  defaults write com.microsoft.VSCodeInsiders ApplePressAndHoldEnabled -bool false
  # disable accent character input. https://discussions.apple.com/thread/252082207?sortBy=rank
  defaults write -g ApplePressAndHoldEnabled -bool false

  # Stats: coding agent を並べて動かすと詰まるのは CPU とメモリなので、その2つだけを出し、取得間隔を延ばして軽くする
  # Stats は起動時にしか設定を読まないため、反映には Stats の再起動が要る
  STATS=eu.exelban.Stats
  # 初回の設定ウィザードがモジュールの有効・無効を上書きするため
  defaults write $STATS setupProcess -bool true
  # 既定で有効で、アカウントにログインすると system-stats.com へメトリクスを送り始めるため
  defaults write $STATS remote_monitoring -bool false
  defaults write $STATS CPU_state -bool true
  defaults write $STATS RAM_state -bool true
  # Disk は取得間隔の設定によらず読み書き量を毎秒取りに行くため、空き容量を見るためだけには有効にしない
  for m in Disk Network GPU Battery Sensors Bluetooth Clock; do
    defaults write $STATS "${m}_state" -bool false
  done
  # 一瞬の山か張り付いた負荷かを見分けられるよう、CPU は履歴グラフに値を重ねて出す
  defaults write $STATS CPU_widget -string line_chart
  defaults write $STATS CPU_line_chart_value -bool true
  defaults write $STATS CPU_updateInterval -int 3
  defaults write $STATS RAM_widget -string mini
  defaults write $STATS RAM_updateInterval -int 5
  # macOS はメモリをキャッシュに回すので使用率は常に高く出る。逼迫が分かるよう、色は memory pressure で付ける
  defaults write $STATS RAM_mini_color -string pressure
  # プロセス一覧はポップアップを開いている間しか取得しないが、開いたときの負荷も抑える
  defaults write $STATS CPU_updateTopInterval -int 3
  defaults write $STATS RAM_updateTopInterval -int 3
  # Stats 自身の「Start at login」は SMAppService で Stats の中からしか登録できないため、外からはログイン項目に足す
  if [ -d /Applications/Stats.app ]; then
    osascript -e 'tell application "System Events" to if not (exists login item "Stats") then make login item at end with properties {path:"/Applications/Stats.app", hidden:false}' >/dev/null
  fi

  # OrbStack: macOS 27.3 で vmnet の開始がタイムアウトし、その後に届く vmnet の応答で OrbStack Helper が SIGSEGV で落ちるため、
  # vmnet を使うホストブリッジを止める。コンテナ IP への直接アクセスは使えなくなるが、localhost へのポート公開と *.orb.local は残る
  # vmconfig.json は OrbStack が書き換えるので、ファイルは張らずに CLI で値だけ入れる
  if command -v orb >/dev/null; then
    orb config set network_bridge false
  fi
fi

# TODO homebrew, homebrew-cask, paru

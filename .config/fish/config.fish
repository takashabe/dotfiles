## fish plugin manager
# TODO

##################################### general
## basic command alias
alias make 'make --no-print-directory'
alias mv 'mv -i'
alias l 'eza -alh'
alias ll 'eza -lh'
alias ... 'cd ../..'
alias .... 'cd ../../..'
alias ..... 'cd ../../../..'
alias lg 'lazygit'
alias ld 'lazydocker'

if status --is-interactive; and test (uname) = "Linux"
  alias pbcopy 'wl-copy'
  alias pbpaste 'wl-paste'
end

set -x PATH $HOME/bin $PATH
set -x PATH $HOME/.local/bin $PATH
set -x OBSIDIAN_VAULT $HOME/garden
if status --is-interactive; and test (uname) = "Darwin"
  # gnu coreutils
  alias sed 'gsed'
  set -x PATH /opt/homebrew/bin $PATH
end

## Encoding
set -x LANG en_US.UTF-8
set -x LC_CTYPE en_US.UTF-8

## XDG Base Directory
set -x XDG_DATA_HOME $HOME/.local/share
set -x XDG_CACHE_HOME $HOME/.cache
set -x XDG_CONFIG_HOME $HOME/.config

## agent notes
# 未設定だと impl-loop plugin が実行記録を worktree の中に書き、worktree と一緒に消える
set -x AGENT_NOTES_DIR $XDG_DATA_HOME/agent-notes

## claude-code
set -x PATH $HOME/.claude/local $PATH

## vim
alias vi nvim
alias vim nvim
set -x EDITOR nvim

## alternative grep
alias rg "rg --hidden --glob '!.git/*' --glob '!node_modules/*' --glob '!vendor/*' -i"

## fzf
set -x FZF_DEFAULT_COMMAND 'rg --files --hidden --glob "!.git/*" -i'
# tmuxを使うバージョン
set -x FZF_DEFAULT_OPTS '--height 80% --tmux --reverse --border --layout=reverse --inline-info'
# tmuxを使わないバージョン(ghosttyネイティブにした)
# set -x FZF_DEFAULT_OPTS '--height 80% --reverse --border --layout=reverse --inline-info'

## takashabe/fish-fzf
set -x FZF_CD_IGNORE_CASE '.git|vendor/|node_modules'
set -x FZF_CD_MAX_DEPTH 5

# postgres
set -x PATH /opt/homebrew/opt/libpq/bin $PATH

# mole
# mole の keg には mo -> mole の symlink も入っており、k1LoW/mo を優先させるため末尾に追加する
if test (uname) = "Darwin"
  set -x PATH $PATH /opt/homebrew/opt/mole/bin
end

# git, github
# alias git 'hub'
alias g 'git'
alias gst 'git status'
alias gb 'git branch'
alias gc 'git commit -v'
alias gpush 'git push origin HEAD'

function gpw --wraps fzf_gh_pr_wt
  set -l before $PWD
  fzf_gh_pr_wt $argv
  # fzf_gh_pr_wt はキャンセル時も git wt 失敗時も 0 を返すため、worktree へ移れたかは cd の有無で判定する
  if test "$PWD" != "$before"; and begin; set -q TMUX; or test "$HERDR_ENV" = 1; end
    ide.sh
  end
end

function gpr --wraps fzf_gh_pr_wt
  set -l before $PWD
  gpw $argv
  test "$PWD" = "$before"; and return 0
  # claude は worktree にある設定や指示を読み込むため、PR がそれらを変えていると、レビューを起動しただけで PR 側の hooks や指示が効く
  # API の差分は取得した時点の PR の head を表し、checkout 済みのコミットとずれうるため、手元のコミットから求める。
  # -z を使うのは、非 ASCII を含むパスが引用符付きで出力されて照合をすり抜けないようにするため
  set -l base
  set -l merge_base
  set -l changed
  if not begin
      set base (gh pr view --json baseRefName -q .baseRefName)
      and set merge_base (git merge-base origin/$base HEAD)
      and set changed (git diff -z --no-renames --name-only $merge_base HEAD | string split0)
    end
    echo "gpr: PR の変更ファイルを取得できないため、レビューを起動しません" >&2
    return 1
  end
  # macOS のように大文字小文字を区別しないファイルシステムでは claude.md も読まれる。.claude 自体を symlink に差し替えられる場合もある
  set -l agent_files (string match -ri --entire '(?:^|/)(?:\.claude(?:/|$)|\.mcp\.json$|claude(?:\.local)?\.md$)' -- $changed)
  if test (count $agent_files) -gt 0
    echo "gpr: PR が Claude Code の設定や指示を変更しているため、レビューを起動しません。中身を確かめてから手動で起動してください:" >&2
    printf '  %s\n' $agent_files >&2
    return 1
  end
  claude "/parallel-code-review:parallel-code-review"
end

function gpull
  git pull origin (git branch --show-current)
end

source $HOME/dotfiles/.config/fish/gfetchprune.fish

# ブランチ一覧をfzfで選択してチェックアウトする
function gbp
  git branch -a --sort=-authordate | cut -b 3- | perl -pe 's#^remotes/origin/###' | perl -nlE 'say if !$c{$_}++' | grep -v -- "->" | fzf | xargs git checkout
end

# GitHubのPRからブランチをfzfで選択してチェックアウトする
function ghp
  fzf_gh_pr_checkout
end

# git worktree listをfzfで選択してcdする
function gwl
  fzf_git_wt
end

# for not supported 256-color
alias ssh 'env TERM=xterm ssh'

# 1Password SSH agent
if test (uname) = "Linux"
  set -x SSH_AUTH_SOCK $HOME/.1password/agent.sock
end

# less
set -x LESS '-R'
set -x LESSOPEN '| /usr/local/bin/src-hilite-lesspipe.sh %s'

### homebrew
set -x PATH /usr/local/bin $PATH
set -g fish_user_paths "/usr/local/sbin" $fish_user_paths
# openssl with homebrew
set -x PATH /usr/local/opt/openssl/bin $PATH

# node
if status --is-interactive; and command -v nodebrew > /dev/null
  set -x PATH $HOME/.nodebrew/current/bin $PATH
end
if status --is-interactive; and command -v volta > /dev/null
  set -x VOLTA_HOME $HOME/.volta
  set -x PATH $VOLTA_HOME/bin $PATH
end

set -x NUXT_TELEMETRY_DISABLED 1

# java
set -x PATH /opt/homebrew/opt/openjdk/bin $PATH

# rbenv
if status --is-interactive; and command -v rbenv > /dev/null
  rbenv init - | source
end

# z
set -x Z_DATA $HOME/.z

function reload_tmux
  tmux source-file ~/.tmux.conf
  echo "reload tmux"
end

# aquaproj/aqua
# https://github.com/aquaproj/aqua
set -x AQUA_GLOBAL_CONFIG "$XDG_CONFIG_HOME/aqua/aqua.yaml"
set -x PATH "$XDG_DATA_HOME/aquaproj-aqua/bin" $PATH

# bat (https://github.com/sharkdp/bat)
set -x BAT_THEME "TwoDark"

### gcloud
set -x GOOGLE_APPLICATION_CREDENTIALS "$HOME/.config/gcloud/application_default_credentials.json"
if status --is-interactive
  if test (uname) = "Linux"
    source "/opt/google-cloud-cli/path.fish.inc"
  else
    source "$(brew --prefix)/share/google-cloud-sdk/path.fish.inc"
  end
end

## switch gcloud project
function switch_gcloud
  fzf_gcloud_configurations
end

### docker, k8s
# alias docker 'nerdctl'
alias dk 'docker'
alias dkc 'docker compose'
alias k 'kubectl'
alias kg 'kubectl get'
alias kt 'kubectl top'
alias kd 'kubectl describe'
alias kcp fzf_k8s_context
set -x PATH $HOME/bin/kubebuilder $PATH
set -x PATH $HOME/.krew/bin $PATH
set -x DOCKER_BUILDKIT 1
set -x COMPOSE_DOCKER_CLI_BUILD 1
function docker_clean
  docker stop (docker ps -a -q)
  docker rm (docker ps -a -q)
end
function docker_restart
  docker stop (docker ps -a -q)
  docker rm (docker ps -a -q)
  docker compose up -d
end

# Go
set -x GOPATH $HOME/dev
set -x PATH $GOPATH/bin $GOROOT/bin $PATH
set -x GO111MODULE on
set -x GOTEST_CMD gotest
# ディレクトリが無いと go コマンドが全部失敗するので、起動のたびに作る
set -x GOTMPDIR $HOME/Library/Caches/go-tmp
mkdir -p $GOTMPDIR
# set -x GOROOT $GOPATH/src/go.googlesource.com/go
### Install golang tool binaries
function go_install_binaries
  set -l GO_BINARIES \
    'go.uber.org/mock/mockgen@latest' \
    'golang.org/x/tools/cmd/goimports@latest' \
    'mvdan.cc/gofumpt@latest' \
    'github.com/google/pprof@latest' \
    'github.com/cweill/gotests/gotests@latest' \
    'github.com/haya14busa/gtrans@latest'  \
    'github.com/rakyll/gotest@latest' \
    'github.com/fatih/gomodifytags@latest' \
    'github.com/rubenv/sql-migrate/sql-migrate@latest' \
    'github.com/swaggo/swag/cmd/swag@master' \
    'github.com/skanehira/swagger-preview/cmd/spr@latest' \
    'github.com/golangci/golangci-lint/cmd/golangci-lint@latest' \
    'github.com/nametake/golangci-lint-langserver@latest' \
    'github.com/josharian/impl@latest' \
    'github.com/air-verse/air@latest' \
    'google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest' \
    'google.golang.org/protobuf/cmd/protoc-gen-go@latest' \
    'github.com/GoogleCloudPlatform/protoc-gen-bq-schema@latest' \
    'github.com/pwaller/goimports-update-ignore@latest' \
    'github.com/onsi/ginkgo/v2/ginkgo@latest' \
    'github.com/kisielk/godepgraph@latest' \
    'mvdan.cc/gofumpt@latest' \
    'github.com/k1LoW/tcmux@latest' \
    'github.com/fe3dback/go-arch-lint@latest'
  pushd $HOME
  for uri in $GO_BINARIES
    echo "go install $uri ..."
    go install $uri
  end
  popd
end

# Rust
set -x PATH $HOME/.cargo/bin $PATH
if status --is-interactive; and test -r "$HOME/.cargo/env.fish"
  source "$HOME/.cargo/env.fish"
end

# Python
set -x CLOUDSDK_PYTHON_SITEPACKAGES 1

### fish history
function history-merge --on-event fish_preexec
  history --save
  history --merge
end
function wrap_fzf_history
  history-merge
  fzf_history
end
function wrap_fzf_file
  fzf_file --preview "bat --style=numbers --color=always --line-range :500 {}"
end

### Key binding
function fish_user_key_bindings
  bind \c] fzf_ghq
  bind \cr wrap_fzf_history
  bind \cu fzf_z
  bind \co wrap_fzf_file
  bind \cg fzf_cd
  bind \ck kill-line
end

# direnv
direnv hook fish | source

#### general function
function reload_config
  source $HOME/.config/fish/config.fish
end
function edit_config
  $EDITOR ~/dotfiles/.config/fish/config.fish
end

function reload_network
  sudo ifconfig en0 down
  sudo ifconfig en0 up
end

function randomize_mac_address
  # for macos
  sudo spoof-mac randomize en0
end

function reload_keyboard
  systemctl --user restart xkeysnail
  systemctl --user restart imwheel
end

function get_global_ip
  curl -s https://httpbin.org/ip
end

## osx system functions
function msleep
  osascript -e 'tell application "Finder" to sleep'
end

function rolling_update
  paru -Syu --noconfirm && go_install_binaries
end

## Terraform
alias tf 'terraform'

## haya14busa/gtrans
# set -x GOOGLE_TRANSLATE_API_KEY "set local"
set -x GOOGLE_TRANSLATE_LANG ja
set -x GOOGLE_TRANSLATE_SECONDLANG en

## terraform
set -x TF_CLI_ARGS_plan "--parallelism=254"
set -x TF_CLI_ARGS_apply "--parallelism=254"

## Login message
# emtpy
set fish_greeting

# Load local env, functions and so on.
if status --is-interactive; and test -r $HOME/.config/fish/conf.d/local.fish
  source $HOME/.config/fish/conf.d/local.fish
end

# tab completion very slow...  may be fix next-release. (3.1.3?)
# https://github.com/fish-shell/fish-shell/issues/7511
if status --is-interactive; and test (uname) = "Darwin"
  function __fish_describe_command; end
end

# mysql-client via homebrew
if status --is-interactive; and test (uname) = "Darwin"
  fish_add_path /opt/homebrew/opt/mysql-client@5.7/bin
  eval $(/opt/homebrew/bin/brew shellenv)
end

# コマンド実行時間が一定時間を超えていればnotificationを表示
if status --is-interactive
  function __postexec_notify_on_long_running_commands --on-event fish_postexec
    # インタラクティブなコマンドは通知しない
    set --function interactive_commands vi vim nvim man less zed pgcli psql tig lg lazygit ld lazydocker
    set --function command (string split ' ' $argv[1])
    if contains $command $interactive_commands
      return
    end

    # 通知するコマンドの実行時間が閾値を超えた場合に通知を行う (milliseconds)
    set -l threshold_duration 10000
    set -l display_cmd_length 20
    if test $CMD_DURATION -gt $threshold_duration
      # 実行コマンドの先頭30文字を通知する
      set -l full_command (string join ' ' $argv)
      set -l display_command (string sub -s 1 -l $display_cmd_length $full_command)
      if test (string length $full_command) -gt $display_cmd_length
        set display_command (string join '' $display_command '...')
      end
      set -l duration_in_seconds (math "floor($CMD_DURATION / 1000)")
      set -l notification_message "'$display_command' finished. took $duration_in_seconds s"
      switch (uname)
        case Darwin
          osascript -e "display notification \"$notification_message\" with title \"Command Notification\""
        case Linux
          command -q notify-send; and notify-send -a fish "Command Notification" "$notification_message"
      end
    end
  end
end

if test -r ~/.safe-chain/scripts/init-fish.fish; and command -v safe-chain > /dev/null
  source ~/.safe-chain/scripts/init-fish.fish # Safe-chain Fish initialization script
end

if status --is-interactive; and command -v starship > /dev/null
  starship init fish | source
end

if status --is-interactive; and command -q git; and git wt -h &>/dev/null
  git wt --init fish | source
end
source ~/.safe-chain/scripts/init-fish.fish # Safe-chain Fish initialization script

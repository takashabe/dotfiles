---
name: spawn-session
description: Task の実装を、新しい worktree と tmux の新しい window で起動した別の Claude Code セッションに渡す。「別セッションで始めて」「新しいセッションに渡して」「worktree を切って claude を起動して」と頼まれたときに使う。sub-agent ではなく、ユーザーが直接話せるセッションを作る
argument-hint: <渡す Task。例: STM-21562 を impl-loop で>
user-invocable: true
---

# Spawn Session

ユーザーは、Task の実装セッションと直接話しながら進めたい。sub-agent に委ねず、worktree・tmux の window・Claude Code のセッションを作って、そこにプロンプトを渡す。この会話は調査と段取りまでで、実装は渡した先のセッションがやる。

## 1. 渡す内容を決める

- ブランチ名と起点。stack にするなら親のブランチ（`origin/<親>`）を起点にする。起点を省くと、メインの worktree の HEAD から切られる。この会話で決まっていなければ、推奨案をつけてユーザーに聞く
- プロンプト。新しいセッションはこの会話を見られない。ただし、ファイル（計画、impl-loop の記録、Notion の Task、メモリ、CLAUDE.md）に書いてあることは書かない。ファイルの場所を 1 行で示し、読みに行かせる。書くのは、ファイルに無いものだけ
  - Notion の URL など、ファイルに載っていない参照
  - この会話で決めたこと（ブランチの切り方、スコープ）
  - この会話で気づいた、最初に詰めるべき論点
- impl-loop で進めるなら、プロンプトの先頭を `/impl-loop` にする

## 2. 起動する

```bash
bash ~/.claude/skills/spawn-session/scripts/spawn.sh <branch> [start-point] <<'EOF'
<プロンプト>
EOF
```

スクリプトが行うこと:
- ブランチの worktree が既にあれば、それを使う。無ければ `git wt --nocd` で作る（起点が `origin/` で始まれば先に fetch する）
- `tmux new-window -d` で window をバックグラウンドに開く。サイドバーは tmux-agent-sidebar が付ける
- メインのペインで `ide.sh && claude "<プロンプト>"` を実行する

## 3. 確かめる

```bash
tmux list-panes -t <pane> -F '#{pane_id} role=#{@pane_role} cmd=#{pane_current_command}'
tmux capture-pane -p -t <pane> | tail -20
```

- ペインがサイドバーを含めて 4 つあること。足りなければ ide.sh が分割していない。メインのペインを `-t` で指定して、`split-window -d -v -l 30%`、下のペインを `split-window -d -h`、サイドバーを `resize-pane -x 15%` の順で組む
- メインのペインで Claude Code が起動し、プロンプトを受け取っていること

## 4. 報告する

worktree のパス、window の名前、ブランチの起点と upstream を伝える。`git wt` で `origin/<親>` から切ると、upstream が親のブランチになる。`push.default=simple` なので誤 push にはならず、初回の push を `git push -u origin <branch>` にすれば付け替わる。

---
name: morning-dev-recap
description: 毎朝9時に dev-recap スキルで直近のセッション・worktree・PR を棚卸しする
---

/dev-recap

dev-recap スキル（~/.claude/skills/dev-recap/SKILL.md）の手順どおりに、直近7日の Claude Code セッション・worktree・PR を棚卸しする。

- 期間の引数は省略（直近7日）。
- 収集と確認は読み取りのコマンドだけで行い、ファイル・DB・PR・Terraform などへの書き込みはしない。
- 結果はスキルの「書く」節の構成どおり、日本語の Markdown で最終メッセージに出す。
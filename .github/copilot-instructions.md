# Copilot CLI 向けの補足

このリポジトリの規約の正本は、ルートの `CLAUDE.md` と `.claude/rules/` にある。`CLAUDE.md` は Copilot CLI も読むので、ここには本文を複写しない（Issue #275）。このファイルは入口と、Copilot CLI だけに要る補足を書く。

`.claude/rules/` は Copilot CLI が自動では読まない。常に要る規則はここで取り込み、パス別の規則は `.github/instructions/*.instructions.md` が指す。

@../.claude/rules/shell-and-aws-cli.md

## Copilot CLI での補足

- Copilot CLI の既定シェルは PowerShell である。`CLAUDE.md` と上の規則に書かれたコマンドは Bash 構文なので、そのまま貼らない。`*.sh` は `bash ./x.sh` の形で呼ぶ（`./x.sh` は PowerShell では動かない）。`bash` が Git Bash であること（WSL の `bash.exe` でないこと）は、`bash -c 'uname -s'` が `MINGW` で始まることで確かめる。
- Superpowers のスキル名は Claude Code と共通である。`CLAUDE.md` の開発フローの `superpowers:brainstorming` などを、そのまま使う。
- plan の実行は inline で行う。Copilot CLI で `subagent-driven-development` が動くかは未実測である。

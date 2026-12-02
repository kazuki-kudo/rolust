# Copilot CLI との併用に向けたエージェント指示ファイルの整備（設計）

Issue #275。bounded な変更で、チャットで設計を承認した（2026-12-02）。

## 意図と理由

開発で Claude Code に加えて GitHub Copilot CLI を併用する。どちらでも同じ規約（保護値・TDD・開発フロー・Windows の注意）が効くようにしたい。

## 目標・非目標

- 目標: Copilot CLI でも、ルートの `CLAUDE.md` と `.claude/rules/` の規約が効く。規約の本文は 1 か所（既存のまま）に保つ。
- 非目標: `AGENTS.md` の新設（Copilot で本文が二重に載る。Codex などを足すときに移す案を検討する）。`.claude/settings.json`（権限は各エージェントの個人設定）・`.githooks/`・`ci-local.sh`・tarball の変更。`paths` と `applyTo` の一致の機械判定（Issue #276 に切り出した）。
- アンチゴール: 規約の本文を 2 か所に書いて食い違わせること。

## 実測（Copilot CLI 1.0.118、Windows。2026-12-02）

| 確かめたこと | 結果 |
|---|---|
| ルートの `CLAUDE.md` | 読まれる |
| `@` の基準パス | `@../.claude/rules/x.md`（ファイルからの相対）も `@.claude/rules/x.md`（ルートからの相対）も展開される。ファイルからの相対を採る |
| `.claude/rules/` | 自動では読まれない（`paths` も効かない）。入口が要る |
| `.github/instructions/*.instructions.md` の `applyTo` | `applyTo` に合うファイルを読むと読まれ、本文の「規則ファイルを読め」の 1 行に従って `.claude/rules/*.md` まで読む |
| 既定シェル | PowerShell（ツール名 `powershell`）。PowerShell から `bash` を呼ぶと、この環境では PATH の先頭の Git Bash が動く（WSL の `bash.exe` も PATH にあり、順序に依存する） |
| 認証 | 環境変数 `GH_TOKEN` が fine-grained PAT だと失敗する。`env -u GH_TOKEN` で通る |

未実測: Copilot 経由の `bash ./x.sh`（許可を広げる操作が拒否され、押し通さなかった）、Copilot 上の `subagent-driven-development`（Superpowers のプラグイン導入が要り、利用者の Copilot 設定を変える）。確かめるまでは、plan は inline で実行する。

## アプローチ

- 案 A（採用）: `CLAUDE.md` を本文の正本のまま残し、`.github/` に薄い入口を足す。本文が 1 か所で、Copilot で二重に載らない。
- 案 B: `AGENTS.md` に本文を移し、`CLAUDE.md` を `@AGENTS.md` にする。Codex などを足すときに有利だが、Copilot は `AGENTS.md` と `CLAUDE.md` を両方読むので、今は本文が二重に載るおそれがある。足すときに再検討する。
- 案 C: `.claude/rules/` を `.github/instructions/` に複写する。本文が 2 か所になり、食い違う。退ける。

## 設計

1. `.github/copilot-instructions.md`（新規）: `@../.claude/rules/shell-and-aws-cli.md` で Windows の注意を取り込む。補足は 3 点: 既定シェルは PowerShell で `*.sh` と Bash 構文は `bash ./x.sh` で呼ぶ／スキル名は Claude Code と共通／plan は inline で実行する（subagent は未実測）。
2. `.github/instructions/aws-infra.instructions.md`（`applyTo: "infra/**,.github/**"`）と `frontend.instructions.md`（`applyTo: "packages/web/**"`）（新規）: 本文は「対応する `.claude/rules/*.md` を先に読むこと」の 1 行だけ。カンマ区切りの `applyTo` は、実装時に使い捨てのプローブで確かめる。
3. `CLAUDE.md`: 開発フローに、スキル名は Claude Code・Copilot CLI で共通であること、1 チェックアウトに同時 1 エージェント（並行は `.worktrees/`）を足す。決定済みの仕様に、監視系を提案しないこと、旧 #14 の残件一覧を再提案しないことを足す（Claude Code のメモリにだけあった決定の昇格）。記録の場所に Copilot 用の入口を足す。
4. `docs/development.md`: 節「エージェントの設定（Claude Code・Copilot CLI）」を新設する（入口ファイルの構成、上の実測、`env -u GH_TOKEN`、未実測の 2 点）。`CONTRIBUTING.md` の「開発の手引き」から指す。

## 検証

- 実装後に本物のリポジトリで再実測する: `copilot-instructions.md` の取り込み、`infra/` のファイルを読ませたときの `applyTo` の入口。
- `protected-values-guard.sh` と、文書に関係する `ci-local.sh` のジョブを走らせる。

## 正本への反映

- `docs/design/`: なし（`copilot`・`CLAUDE.md`・`AGENTS.md` を grep し、該当は tarball 向け指示書（#262）だけで、今回の対象とは別）。
- `CLAUDE.md`（開発フロー・決定済みの仕様・記録の場所）、`docs/development.md`、`CONTRIBUTING.md`: 上のとおり更新する。
- `CHANGELOG.md`: 利用者に影響しないので不要。

## ビルダーに任せること

入口ファイルの文面の細部。

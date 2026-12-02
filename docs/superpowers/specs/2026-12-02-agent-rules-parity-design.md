# `paths` と `applyTo` の一致を機械判定する検査（設計）

Issue #276（#275 から切り出し）。bounded な変更で、チャットで設計を承認した（2026-12-02）。

## 意図と理由

規則の正本は `.claude/rules/*.md` で、Copilot CLI にはパス別の入口 `.github/instructions/*.instructions.md` を介して届ける（#275）。規則ファイルを足す・`paths` を変えるときに入口を直し忘れると、片方のエージェントだけに規則が効かなくなる。気づく仕組みが無いので、CI で止める。

## 目標・非目標

- 目標: 規則ファイルと入口の対応・`paths` と `applyTo` の一致・規則ファイルへの参照を、機械で検査する。`guide-parity.sh` と同じ形（スクリプト・回帰テスト・CI と `ci-local.sh` への配線）で足す。
- 非目標: 規則ファイルの本文の検査。入口の自動生成。Copilot CLI を実際に走らせる検査（認証が要り、CI では再現できない）。
- アンチゴール: 読めない形を黙って通すこと（検査が静かに壊れて何でも通す状態になる）。

## 設計

新しいスクリプト `.github/scripts/agent-rules-parity.sh [ROOT]`（ROOT の既定はリポジトリのルート）と回帰テスト `agent-rules-parity.test.sh`。

見るもの（`.claude/rules/*.md` の front matter の `paths` の有無で分ける）:

1. `paths` を持つ規則ファイル `X.md` には、`.github/instructions/X.instructions.md` がちょうど 1 つ対応する。対応する規則ファイルの無い `.instructions.md`、および `paths` を持たない規則ファイルに対応する `.instructions.md` は落とす（常時の規則に入口を重ねると、Copilot CLI で二重に載る）。
2. `paths` の集合と、`applyTo` をカンマで分けた集合が、順序を問わず一致する。
3. `.instructions.md` の本文（front matter の後）が、`.claude/rules/X.md` を含む。
4. `paths` を持たない規則ファイル `Y.md` は、`.github/copilot-instructions.md` に `@../.claude/rules/Y.md` だけの行がある。（Issue #276 の本文に無い、設計で足した検査。新しい常時規則の取り込み忘れを防ぐ。）

読み方: front matter は先頭行が `---` のときだけ、次の `---` までを読む。`paths` は `paths:` の次行以降の `- "glob"`（引用符は付いても付かなくてもよい）、`applyTo` は `applyTo: "a,b"`。`paths:` の同じ行に値がある（インライン配列）、`applyTo` が無い、`paths:` の下に項目が無い、といった読めない形は、通さずに落とす。

終了コード: 0 すべて一致 / 1 食い違いあり / 2 前提不足（`ROOT/.claude/rules/` が無い）。出力: 食い違いは標準エラーに `NG: <ファイル>: <理由>` で出す。

配線: `ci.yml` の `release-artifacts` ジョブと `ci-local.sh` の同ジョブに、回帰テストと本検査の 2 ステップを足す（`guide-parity` の隣）。ジョブの表示名とキーは変えない（`ci-local.test.sh` がキーの一致を見張る。設計書がジョブ名を変えない前提を置く）。

## アプローチ

- 採用: 専用スクリプト。関心が別で、`guide-parity.sh` と同じ配線に乗せられる。
- 退けた案: `guide-parity.sh` に混ぜる（手順書の英日の整合と、エージェントの入口の整合は別の関心）。入口を規則から自動生成する（入口を 1 行にした設計と、生成の差分管理が重い）。

## 検証

- 回帰テストを先に書き、失敗を確かめてから実装する（TDD）。正常系・各検査の異常系・読めない形・出力に値を含まないこと・使い方の誤り。
- 本物のリポジトリで本検査が通ること。`paths` や入口を 1 つずつ崩して落ちること（確かめたら戻す）。
- `ci-local.sh release-artifacts` と `ci-local.test.sh`、保護値の検査。

## 正本への反映

- `docs/design/cicd-pipeline.md` § `release-artifacts` の行: 検査の一覧に本検査を足す（Issue #276 により追記）。
- `CLAUDE.md`: コマンド一覧に 2 本を足し、記録の場所の Copilot CLI の入口の項の「同じ PR で直す」に検査を添える。
- `docs/development.md`: コマンド一覧に 2 本を足し、「エージェントの設定」の「機械判定は Issue #276」を実体に直す。
- `CHANGELOG.md`: 利用者に影響しないので不要。

## ビルダーに任せること

テストの作業用文書の細部、エラー文の文面。

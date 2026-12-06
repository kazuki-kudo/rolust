# 日本語のみの文書 7 件の英語版 Implementation Plan（Issue #283）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `limitations.md`・`overview.md`・`managed-roles.md`・`docs/guide/README.md`・`CONTRIBUTING.md`・`SECURITY.md`・Issue テンプレートの英語版を足し、見出しの整合検査をルートの `*.ja.md` の組に広げ、英語版の一覧を書いている記述をすべて直す。

**Architecture:** 日本語が正本。手順書は `docs/guide/en/` に、ルートの文書は README と同じ形（英語がいまの名前、日本語が `*.ja.md`）に置く。Issue テンプレートは 1 本の中で併記する。`guide-parity.sh` はルートの `*.ja.md` と英語版の組も比べる。

**Tech Stack:** Markdown、bash（Git Bash / ubuntu）、GitHub Actions。

**Spec:** `docs/superpowers/specs/2026-12-06-english-docs-design.md`

## Global Constraints

- 日本語が正本。英語は日本語から訳す。日本語版の内容は変えない（触ってよいのは、言語切替の行・改名に伴うリンク先・英語版の一覧の記述・「受け付ける言語」の追記だけ）。
- 言語切替の行（タイトルの直後、空行を挟む）: 英語版 `**English** | [日本語](<日本語版>)`、日本語版 `[English](<英語版>) | **日本語**`。
- 英訳していないページへのリンクは日本語版に向け、リンクの直後に ` (Japanese)` を添える。英訳済みどうしは英語版どうしでリンクする。
- 訳語は `docs/development.md` の「英語表記の用語対応」と、既存の `README.md`・`docs/guide/en/*.md` の語に揃える。コマンド・パス・変数名・画面の項目名・AWS のリソース名は原文のまま。画面の文言は `packages/core/src/messages/en.ts` の語に揃える。来歴注記は訳して残す。
- 英語版と日本語版の見出しの階層の列（`#` の数を出現順に並べたもの）を一致させる。
- 保護値（アカウント ID・CloudFront の DNS 名・IP・会社ドメイン・メール）を書かない。日本語版のプレースホルダをそのまま使う。
- 来歴は「Issue #283 により 2026-12-06 訂正／追記」。凍結済みの過去の spec・plan、`docs/security-review.md`、`CHANGELOG.md` の過去の版の節は書き換えない。
- 文書は LF（`.gitattributes`）。編集は Edit ツールで行い、`sed -i` を使わない。
- 各タスクの最後のコミットの前に `./.github/scripts/guide-parity.sh` が 0 で終わること（Task 1 以降）。

## Review Focus

1. **改名で切れるリンク**: `SECURITY.md`・`CONTRIBUTING.md` を `*.ja.md` に移すと、日本語の文書のリンクが英語版を指したままになりうる。→ Task 8 の grep の総当たりと、Task 9 のリンク検査で拾う。
2. **英語版の中の「(Japanese)」の付け外し**: 今回英訳した文書を指すのに「(Japanese)」が残る、または英訳していない文書を指すのに付いていない。→ Task 9 のリンク検査の (b)(c)。
3. **アンカーの不一致**: README の Status 行が `docs/guide/en/README.md#constraints-and-known-consequences` を指すが、見出しの文言が違うとアンカーが無くなる。→ Task 6 で見出しの文言を固定し、Task 9 で照合する。
4. **`guide-parity.sh` の既存の呼び方の意味の変化**: `guide-parity.sh <GUIDE_DIR>` が実リポジトリのルートを見に行くと、テストが作業用ディレクトリで完結しなくなる。→ Task 1 のテスト「GUIDE_DIR だけを渡したらルートの組は見ない」。
5. **Release の tarball で切れるリンク**: `README.ja.md` が `SECURITY.ja.md` を指すのに、tarball に入らない。→ Task 2 のテスト。

---

### Task 1: `guide-parity.sh` をルートの `*.ja.md` の組に広げる

**Files:**
- Modify: `.github/scripts/guide-parity.sh`
- Test: `.github/scripts/guide-parity.test.sh`
- Modify: `.github/workflows/ci.yml`（手順名とコメントだけ）

**Interfaces:**
- Produces: `guide-parity.sh [GUIDE_DIR [ROOT_DIR]]`
  - 引数なし: `GUIDE_DIR=<repo>/docs/guide`、`ROOT_DIR=<repo>`（両方を検査）
  - `GUIDE_DIR` だけ: 手順書の組だけを検査し、ルートの組は見ない（既存の意味のまま）
  - `GUIDE_DIR ROOT_DIR`: 両方を検査
  - ルートの組: `ROOT_DIR/*.ja.md` の各ファイル `X.ja.md` を `ROOT_DIR/X.md` と比べる。`X.md` が無ければ `NG: X.ja.md: 英語版（X.md）が無い`。階層の列が違えば `NG: X.ja.md: 見出しの階層の列が英語版と違う（日本語版 N 個、英語版 M 個。最初の食い違いは K 番目）`。`ROOT_DIR/*.md` で `.ja.md` の対が無いファイル（`CHANGELOG.md` など）は見ない。
  - 終了コード: 0 一致 / 1 食い違いあり / 2 `GUIDE_DIR` または `ROOT_DIR` が無い

- [ ] **Step 1: 失敗するテストを足す**

`guide-parity.test.sh` に、作業用のルートを作る関数と次のケースを足す（`mkroot <名前> <日本語版> <英語版または空>` が `$TMP/<名前>-root/` に `X.ja.md` と `X.md` を置き、空の `guide/` を `$TMP/<名前>-root/guide` に作る。呼び出しは `"$SCRIPT" "$d/guide" "$d"`）:

```bash
echo "== ルートの *.ja.md の組 =="
expect "ルートの組の階層の列が同じなら通る" 0 "$SCRIPT" "$(mkroot rsame "$JA" "$EN_SAME")/guide" "$TMP/rsame-root"
expect "ルートの組の節が足りなければ落ちる" 1 "$SCRIPT" "$(mkroot rfewer "$JA" '# Title\n\n## One\n')/guide" "$TMP/rfewer-root"
expect "ルートの英語版が無ければ落ちる" 1 "$SCRIPT" "$(mkroot rnoen "$JA" '')/guide" "$TMP/rnoen-root"
expect "対の無いルートの .md（CHANGELOG など）は見ない" 0 "$SCRIPT" "$(d="$(mkroot rsolo "$JA" "$EN_SAME")"; printf '# 変更履歴\n\n## a\n' > "$TMP/rsolo-root/CHANGELOG.md"; echo "$d")/guide" "$TMP/rsolo-root"
expect "ルートの食い違いは日本語版のファイル名を出す" 0 bash -c "'$SCRIPT' '$(mkroot rnamed "$JA" '# Title\n')/guide' '$TMP/rnamed-root' 2>&1 | grep -q 'NG: X.ja.md'"
expect "GUIDE_DIR だけを渡したらルートの組は見ない" 0 "$SCRIPT" "$(mkroot ronlyguide "$JA" '# Title\n')/guide"
expect "ROOT_DIR が無ければ終了コード 2" 2 "$SCRIPT" "$(mk same2 "$JA" "$EN_SAME")" "$TMP/no-such-root"
```

（`mkroot` は作ったルートのディレクトリを echo する。上の `$(...)/guide` はその下の `guide` を指す。形は実装者が整えてよいが、ケースの名前と期待する終了コードは変えない。）

- [ ] **Step 2: 失敗を確かめる**

Run: `./.github/scripts/guide-parity.test.sh`
Expected: 新しいケースのうち「節が足りなければ落ちる」「英語版が無ければ落ちる」「日本語版のファイル名を出す」「ROOT_DIR が無ければ終了コード 2」が FAIL。既存のケースは PASS。

- [ ] **Step 3: `guide-parity.sh` を広げる**

既存の `levels()` を使い回し、比較の部分を `compare <日本語版> <英語版> <表示名>` に括り出して、手順書の組とルートの組の両方から呼ぶ。冒頭のコメント（使い方・見るもの・終了コード）にルートの組を足し、来歴に「Issue #283」を書く。

- [ ] **Step 4: 通ることを確かめる**

Run: `./.github/scripts/guide-parity.test.sh && ./.github/scripts/guide-parity.sh; echo "exit=$?"`
Expected: `FAIL=0`、`exit=0`（実リポジトリでは README の組だけがルートの組として比べられ、一致している）。

- [ ] **Step 5: README の組で落ちることを確かめて戻す**

Run: `cp README.ja.md "$SCRATCH/r.bak" && printf '\n## 余分\n' >> README.ja.md && ./.github/scripts/guide-parity.sh; echo "exit=$?"; cp "$SCRATCH/r.bak" README.ja.md && git diff --quiet README.ja.md && echo restored`
Expected: `NG: README.ja.md: ...`、`exit=1`、`restored`。（`$SCRATCH` はセッションのスクラッチパッド。）

- [ ] **Step 6: `ci.yml` の手順名とコメントを直す**

`release-artifacts` ジョブの `name` を「ターゲット側ロールのテンプレート・Release のスクリプト・英語版の文書の整合」に、手順名「手順書の英語版と日本語版の見出しの整合」を「英語版と日本語版の見出しの整合（手順書・ルートの *.ja.md）」に、直前のコメントに「Issue #283 によりルートの `*.ja.md` の組も比べる」を足す。`run:` の行は変えない（`ci-local.sh` と `ci-local.test.sh` はコマンドで対応を見るので、変更不要）。

Run: `./.github/scripts/ci-local.test.sh; echo "exit=$?"`
Expected: `exit=0`

- [ ] **Step 7: Commit**

```bash
git add .github/scripts/guide-parity.sh .github/scripts/guide-parity.test.sh .github/workflows/ci.yml
git commit -m "ci: guide-parity.sh でルートの *.ja.md と英語版の組も比べる（Issue #283）"
```

---

### Task 2: Release の tarball に `SECURITY.ja.md` と新しい英語版を入れる

**Files:**
- Modify: `.github/scripts/build-release.sh:49`（`git ls-files` の列）
- Modify: `.github/scripts/check-release.sh:64-70`（`REQUIRED`）
- Test: `.github/scripts/release.test.sh`

**Interfaces:**
- Produces: tarball の必須ファイルに `SECURITY.ja.md`、`docs/guide/en/README.md`・`overview.md`・`limitations.md`・`managed-roles.md` が加わる。

- [ ] **Step 1: 失敗するテストを足す**

`release.test.sh` の `make_repo` に `echo '# security ja' > SECURITY.ja.md` と、`docs/guide/en/README.md`・`overview.md`・`limitations.md`・`managed-roles.md` の模擬ファイル（`echo "# <名前> en" > …`）を足す。ケースを足す:

```bash
# README.ja.md が SECURITY.ja.md を相対リンクで指す（Issue #283）。
expect "SECURITY.ja.md が tarball に入っている" 0 bash -c "tar -tzf '$OUT/rolust-v1.2.3.tar.gz' | grep -q 'rolust-v1.2.3/SECURITY.ja.md\$'"
expect "英語の手順書 4 本（README・overview・limitations・managed-roles）が tarball に入っている" 0 bash -c "for f in README overview limitations managed-roles; do tar -tzf '$OUT/rolust-v1.2.3.tar.gz' | grep -q \"docs/guide/en/\$f.md\\\$\" || exit 1; done"
expect "SECURITY.ja.md が無ければ落ちる" 1 "$CHECK" "$(repack nosecurityja 'rm SECURITY.ja.md')"
expect "英語の手順書（docs/guide/en/managed-roles.md）が無ければ落ちる" 1 "$CHECK" "$(repack noguideenmr 'rm docs/guide/en/managed-roles.md')"
```

（`repack` は既存の関数。ケースの置き場所は、既存の SECURITY.md・英語の手順書のケースの直後。）

- [ ] **Step 2: 失敗を確かめる**

Run: `./.github/scripts/release.test.sh`
Expected: 「SECURITY.ja.md が tarball に入っている」「SECURITY.ja.md が無ければ落ちる」「…managed-roles.md が無ければ落ちる」が FAIL。

- [ ] **Step 3: 実装する**

`build-release.sh` の `git ls-files` の列の `SECURITY.md` の後に `SECURITY.ja.md` を足す。`check-release.sh` の `REQUIRED` に `SECURITY.ja.md` と、`docs/guide/en/README.md docs/guide/en/overview.md docs/guide/en/limitations.md docs/guide/en/managed-roles.md` を足す。各所のコメントに Issue #283 を書く。

- [ ] **Step 4: 通ることを確かめる**

Run: `./.github/scripts/release.test.sh; echo "exit=$?"`
Expected: `FAIL=0`、`exit=0`

- [ ] **Step 5: Commit**

```bash
git add .github/scripts/build-release.sh .github/scripts/check-release.sh .github/scripts/release.test.sh
git commit -m "ci: Release の tarball に SECURITY.ja.md と手順書の英語版 4 本を必須で入れる（Issue #283）"
```

---

### Task 3: `SECURITY.md` を英語に、日本語を `SECURITY.ja.md` に

**Files:**
- Rename: `SECURITY.md` → `SECURITY.ja.md`（`git mv`）
- Create: `SECURITY.md`（英語）

- [ ] **Step 1: `git mv SECURITY.md SECURITY.ja.md` し、日本語版を直す**

- タイトルの直後に `[English](SECURITY.md) | **日本語**`。
- 「報告の方法」の「**公開の Issue や PR には書かないでください。**…」の段落の後に、1 行「報告は日本語でも英語でも書けます。返事は書かれた言語で返します。（Issue #283 により 2026-12-06 追記）」。
- 本文のリンク（`docs/guide/operations.md`・`access-control.md`・`limitations.md`）は日本語版のまま。

- [ ] **Step 2: 英語版 `SECURITY.md` を書く**

`# Security`、直後に `**English** | [日本語](SECURITY.ja.md)`。節は日本語版と 1 対 1（`## Scope`・`## How to report`・`### What to include`・`### What not to include`・`## Response`・`## Out of scope` など）。リンクは、`operations.md` は ` (Japanese)` 付きの日本語版、`access-control.md` は `docs/guide/en/access-control.md`、`limitations.md` は `docs/guide/en/limitations.md`（Task 6 で作る。この時点でリンク先が無いのは Task 6 で解消する）。

- [ ] **Step 3: 確かめる**

Run: `./.github/scripts/guide-parity.sh; echo "exit=$?"; git ls-files --eol SECURITY.md SECURITY.ja.md`
Expected: `exit=0`、両方 `i/lf`。

- [ ] **Step 4: Commit**

```bash
git add SECURITY.md SECURITY.ja.md
git commit -m "docs: SECURITY.md を英語にし、日本語の正本を SECURITY.ja.md に移す（Issue #283）"
```

---

### Task 4: `CONTRIBUTING.md` を英語に、日本語を `CONTRIBUTING.ja.md` に

**Files:**
- Rename: `CONTRIBUTING.md` → `CONTRIBUTING.ja.md`（`git mv`）
- Create: `CONTRIBUTING.md`（英語）

- [ ] **Step 1: `git mv CONTRIBUTING.md CONTRIBUTING.ja.md` し、日本語版を直す**

- タイトルの直後に `[English](CONTRIBUTING.md) | **日本語**`。
- `[SECURITY.md](SECURITY.md)`（2 か所）を `[SECURITY.ja.md](SECURITY.ja.md)` に。
- 「流れ」の 1 の末尾に「Issue・PR は日本語でも英語でも書けます。返事は書かれた言語で返します（Issue #283 により 2026-12-06 追記）。」。
- 「変更履歴」の節の「- 日本語のみです（英訳は持ちません）。」に続けて「英語で貢献する場合は、追記をメンテナーが行います。PR に利用者への影響を英語で書いてください（Issue #283 により 2026-12-06 追記）。」。
- 「README を更新する」の最後の項を次に置き換える: 「`docs/guide/` は日本語が正本です。英語版を持つのは `README.md`・`overview.md`・`setup.md`・`access-control.md`・`cross-account.md`・`managed-roles.md`・`limitations.md` の 7 本で、`docs/guide/en/` に置きます。ほかの手順書は日本語のみです（英訳は持ちません。Issue #283 により 2026-12-06 訂正: 訂正前は `setup.md`・`access-control.md`・`cross-account.md` の 3 本だった）。」
- 「手順書の英語版を更新する」の冒頭の対象を「英語版を持つ手順書（上の 7 本）」に直す。節の末尾に段落を足す: 「`CONTRIBUTING.md`・`SECURITY.md` も README と同じ形で、日本語の正本は `CONTRIBUTING.ja.md`・`SECURITY.ja.md`、英語版はいまの名前です。変える PR は 2 本を同じ PR で更新します。`guide-parity.sh` は、リポジトリ直下の `*.ja.md`（README を含む）と英語版の組も比べます。Issue テンプレート（`.github/ISSUE_TEMPLATE/`）は 1 本の中で英語と日本語を併記します（Issue #283 により 2026-12-06 追記）。」

- [ ] **Step 2: 英語版 `CONTRIBUTING.md` を書く**

`# Contributing to Rolust`、直後に `**English** | [日本語](CONTRIBUTING.ja.md)`。節は 1 対 1。リンクは `SECURITY.md`（英語）、`docs/development.md` (Japanese)、`docs/guide/operations.md` (Japanese)。「CHANGELOG is Japanese only」の項と、英語で貢献する場合はメンテナーが追記する旨を訳す。

- [ ] **Step 3: 確かめる**

Run: `./.github/scripts/guide-parity.sh; echo "exit=$?"`
Expected: `exit=0`

- [ ] **Step 4: Commit**

```bash
git add CONTRIBUTING.md CONTRIBUTING.ja.md
git commit -m "docs: CONTRIBUTING.md を英語にし、日本語の正本を CONTRIBUTING.ja.md に移す（Issue #283）"
```

---

### Task 5: Issue テンプレートを英語と日本語の併記にする

**Files:**
- Modify: `.github/ISSUE_TEMPLATE/bug_report.md`、`.github/ISSUE_TEMPLATE/question.md`、`.github/ISSUE_TEMPLATE/config.yml`

- [ ] **Step 1: 併記に直す**

- `name`・`about`: 英語を先に ` / ` で日本語を続ける（例: `name: Bug report / 不具合の報告`）。front matter の値に `:` を含めない。
- 見出し: `## What happened / 何が起きたか` の形。既存の見出しの数と順序は変えない。
- 注記のコメント: 英語の文（`SECURITY.md` を指す）と日本語の文（`SECURITY.ja.md` を指す）を続け、「Issues can be written in English or Japanese. / 日本語でも英語でも書けます。」を足す。
- `config.yml`: `contact_links` の `name`・`about` を併記。`url` は変えない。

- [ ] **Step 2: 確かめる**

Run: `python -c "import yaml,sys; yaml.safe_load(open('.github/ISSUE_TEMPLATE/config.yml',encoding='utf-8')); [yaml.safe_load(open(f,encoding='utf-8').read().split('---')[1]) for f in ['.github/ISSUE_TEMPLATE/bug_report.md','.github/ISSUE_TEMPLATE/question.md']]; print('ok')"`
Expected: `ok`（front matter と `config.yml` が YAML として読める。PyYAML は cfn-lint の依存で入っている）

- [ ] **Step 3: Commit**

```bash
git add .github/ISSUE_TEMPLATE
git commit -m "docs: Issue テンプレートを英語と日本語の併記にする（Issue #283）"
```

---

### Task 6: 手順書の英語版（README・overview・limitations）

**Files:**
- Create: `docs/guide/en/README.md`、`docs/guide/en/overview.md`、`docs/guide/en/limitations.md`
- Modify: `docs/guide/README.md`、`docs/guide/overview.md`、`docs/guide/limitations.md`（言語切替の行、一覧の記述）

**Interfaces:**
- Produces: `docs/guide/en/README.md` の見出し `## Constraints and known consequences`（アンカー `#constraints-and-known-consequences`。Task 8 の README が指す）。

- [ ] **Step 1: `docs/guide/en/overview.md`・`limitations.md` を書き、日本語版に切替の行を足す**

リンク先: `setup.md`・`access-control.md`・`cross-account.md`・`limitations.md`・`overview.md`・`managed-roles.md`（Task 7 で作る）は英語版どうし。`users.md`・`operations.md` は日本語版に ` (Japanese)`。

- [ ] **Step 2: `docs/guide/en/README.md` を書き、`docs/guide/README.md` を直す**

- 英語版のタイトルは `# Rolust user guide`、直後に切替の行。表は英語版のある 7 本を英語版に、`users.md`・`operations.md` を日本語版に ` (Japanese)` で向ける。「Constraints and known consequences」の節の見出しは上の文言で固定する。最後の段落（開発に加わる人）は `docs/development.md` (Japanese) と `CONTRIBUTING.md` を指す。
- 日本語版: 切替の行を足す。2 段落目を「`setup.md`・`access-control.md`・`cross-account.md`・`overview.md`・`managed-roles.md`・`limitations.md` と、この案内は英語版があります（`en/`。日本語が正本です）。ほかは日本語のみです。」に直し（来歴を添える）、表の `overview.md`・`managed-roles.md`・`limitations.md` に `（[English](en/<名前>.md)）` を足す。最後の段落の `CONTRIBUTING.md` を `CONTRIBUTING.ja.md` に。

- [ ] **Step 3: 確かめる**

Run: `./.github/scripts/guide-parity.sh; echo "exit=$?"; grep -n '^## Constraints and known consequences$' docs/guide/en/README.md`
Expected: `exit=0`、1 行出る。

- [ ] **Step 4: Commit**

```bash
git add docs/guide
git commit -m "docs: 手順書の案内・概要・制約の英語版を足す（Issue #283）"
```

---

### Task 7: `managed-roles.md` の英語版と、既存の英語版のリンクの向け直し

**Files:**
- Create: `docs/guide/en/managed-roles.md`
- Modify: `docs/guide/managed-roles.md`（切替の行）、`docs/guide/en/setup.md`・`access-control.md`・`cross-account.md`（今回英訳した文書を指す ` (Japanese)` のリンク）

- [ ] **Step 1: `docs/guide/en/managed-roles.md` を書き、日本語版に切替の行を足す**

コードブロックの中のシェルのコメント（`# 登録したいロールにタグを付ける（運用者の作業）` など）は英訳してよい（`guide-parity.sh` はフェンスの中を数えない）。出力例（`# => {...}`）は値を変えない。

- [ ] **Step 2: 既存の英語版のリンクを向け直す**

Run: `grep -n '\.\./\(overview\|limitations\|managed-roles\|README\)\.md' docs/guide/en/*.md`
出た行（`en/setup.md` の `limitations.md`・`managed-roles.md` への 4 か所など）を、`limitations.md`・`managed-roles.md` のように英語版へ向け、直後の ` (Japanese)` を外す。引用した節名（"Sensitive data ends up in the Terraform state" など）は、英語版の見出しの文言と一致させる。日本語のアンカー付きのリンク（`../operations.md#…`）は触らない。

- [ ] **Step 3: 確かめる**

Run: `./.github/scripts/guide-parity.sh; echo "exit=$?"; grep -n '\.\./\(overview\|limitations\|managed-roles\|README\)\.md' docs/guide/en/*.md; echo "grep=$?"`
Expected: `exit=0`、`grep=1`（今回英訳した文書を日本語版で指すリンクが残っていない）。

- [ ] **Step 4: Commit**

```bash
git add docs/guide
git commit -m "docs: 管理対象のロールの手順書の英語版を足し、英語版どうしのリンクに向け直す（Issue #283）"
```

---

### Task 8: 入口・規約・正本の記述を直す

**Files:**
- Modify: `README.md`、`README.ja.md`、`docs/tarball-agent-instructions.md`、`CLAUDE.md`、`docs/development.md`、`docs/design/requirements.md`、`docs/design/deployment-strategy.md`、`CHANGELOG.md`
- Create: なし（grep の結果は Step 1 でこの plan の末尾「総当たりの記録」に追記する）

- [ ] **Step 1: 古い記述を総当たりする**

Run:
```bash
git grep -n -e '日本語のみ' -e '英訳' -e '3 本' -e 'Japanese only' -e '(Japanese)' -e 'in Japanese' -e 'SECURITY\.md' -e 'CONTRIBUTING\.md' -- . ':!docs/superpowers' ':!docs/security-review.md' ':!packages' ':!package-lock.json'
```
各行を「直す／直さない（理由）」に分け、この plan の末尾「総当たりの記録」に書く。直さないものの例: `CHANGELOG.md` の過去の版の節、英語の文書から英語版の `SECURITY.md`・`CONTRIBUTING.md` を指す箇所、英訳していない文書を指す ` (Japanese)`。

- [ ] **Step 2: README 2 本を直す（構造とリンクを 1 対 1 に保つ）**

- `README.md` 10 行目: `[Constraints and known consequences](docs/guide/en/README.md#constraints-and-known-consequences)`、` (in Japanese)` を外す。
- `README.md` 68 行目・87 行目と表（91〜98 行目）: 英語版のある手順書を 7 本（案内・overview・setup・access-control・cross-account・managed-roles・limitations）にし、表の `overview.md`・`managed-roles.md`・`limitations.md` に `([English](docs/guide/en/<名前>.md))` を足す。`docs/guide/` へのリンクの横に英語の案内 `docs/guide/en/README.md` を添える。
- `README.ja.md`: 同じ箇所を同じ構造で。`[SECURITY.md](SECURITY.md)` を `[SECURITY.ja.md](SECURITY.ja.md)` に、102 行目の `CONTRIBUTING.md` を `CONTRIBUTING.ja.md` に。

- [ ] **Step 3: エージェント向けの指示書と開発者向けの文書を直す**

- `docs/tarball-agent-instructions.md` 手順 4: 英語版のある手順書を `README.md`・`overview.md`・`setup.md`・`access-control.md`・`cross-account.md`・`managed-roles.md`・`limitations.md` の 7 本に直す（41 行目の節の引き方の注記は変えない）。
- `docs/development.md`: `../CONTRIBUTING.md` を `../CONTRIBUTING.ja.md` に、`SECURITY.md` を `SECURITY.ja.md`（日本語の正本。英語版は `SECURITY.md`）に。コマンドの節の `guide-parity.sh` の説明に「リポジトリ直下の `*.ja.md` と英語版の組も比べる（Issue #283）」を足す。
- `CLAUDE.md`: 開発フローの README の項を、英語版を持つ手順書 7 本・`CONTRIBUTING`/`SECURITY` の `*.ja.md` が正本であること・Issue テンプレートの併記・`guide-parity.sh` がルートの組も比べることに直す（来歴）。構成の節の `docs/guide/en/` の説明（「セットアップ・認証・クロスアカウントの英語版」）と `CONTRIBUTING.md` の記述、コマンドの節の `guide-parity.sh` の説明、`CONTRIBUTING.md` を節の名前で指す箇所（「`CONTRIBUTING.md` の「Release を出す」」「…「README を更新する」」）を `CONTRIBUTING.ja.md` に。

- [ ] **Step 4: 正本と CHANGELOG を直す**

- `docs/design/requirements.md`: 冒頭に追記注記（Issue #283 により 2026-12-06 追記: `overview.md`・`limitations.md`・`managed-roles.md`・`docs/guide/README.md` の英語版を足し、`CONTRIBUTING`・`SECURITY` を英語版と `*.ja.md` の正本の 2 本にした。ID・節番号・要件文は変えない。spec のパス）。Issue #205 の注記と Issue #179 の注記の「ほかは日本語のみ」、Out of Scope の表の行に同じ来歴の追記。
- `docs/design/deployment-strategy.md`: 冒頭に追記注記、§ 配布物（107 行目の段落）に「（Issue #283 により 2026-12-06 追記: 同梱物に `SECURITY.ja.md` を足した。`README.ja.md` が相対リンクで指すため。`check-release.sh` の必須ファイルにも足した。）」。
- `CHANGELOG.md` の `## 未リリース` の `### 変更` に:
  - 「手順書の案内（`docs/guide/README.md`）・概要（`overview.md`）・制約（`limitations.md`）・管理対象のロール（`managed-roles.md`）の英語版を `docs/guide/en/` に追加した。Release の tarball にも入る。」
  - 「`SECURITY.md` と `CONTRIBUTING.md` を英語版にし、日本語版（正本）を `SECURITY.ja.md`・`CONTRIBUTING.ja.md` に移した。Release の tarball には `SECURITY.ja.md` も入る。」
  - 「Issue・PR・脆弱性の報告を、日本語でも英語でも受け付ける。Issue テンプレートを英語と日本語の併記にした。」

- [ ] **Step 5: 確かめる**

Run: Step 1 と同じ `git grep` を再実行し、「直す」に分けた行が残っていないこと。`./.github/scripts/guide-parity.sh; echo "exit=$?"`
Expected: 残りは「直さない」に記録した行だけ。`exit=0`。

- [ ] **Step 6: Commit**

```bash
git add README.md README.ja.md docs/tarball-agent-instructions.md CLAUDE.md docs/development.md docs/design/requirements.md docs/design/deployment-strategy.md CHANGELOG.md docs/superpowers/plans/2026-12-06-english-docs.md
git commit -m "docs: 英語版の一覧の記述と正本を更新する（Issue #283）"
```

---

### Task 9: 全体の検証

**Files:** なし（検証用のスクリプトはスクラッチパッドに置き、コミットしない）

- [ ] **Step 1: 相対リンクの検査**

スクラッチパッドに `check-links.sh` を作る。対象: `README.md`・`README.ja.md`・`SECURITY*.md`・`CONTRIBUTING*.md`・`docs/guide/**/*.md`・`.github/ISSUE_TEMPLATE/*.md`・`docs/development.md`・`docs/tarball-agent-instructions.md`。各 `](<相対パス>[#アンカー])` について:
- (a) パスがファイルとして実在する。
- (b) 英語の文書（`README.md`・`SECURITY.md`・`CONTRIBUTING.md`・`docs/guide/en/*.md`）の中で、直後に ` (Japanese)` が付くリンクは、`*.ja.md` か `docs/guide/` 直下の英語版の無い文書（`users.md`・`operations.md`）か、`docs/` の日本語のみの文書を指す。
- (c) 英語の文書の中で ` (Japanese)` が付かないリンクは、英語版（または言語に依らないファイル）を指す。
- (d) `docs/guide/en/README.md#constraints-and-known-consequences` のように英語版を指すアンカーは、その文書の見出しから作ったアンカー（小文字化・空白を `-`・英数字と `-` 以外を除く）と一致する。

Run: `bash "$SCRATCH/check-links.sh"; echo "exit=$?"`
Expected: `exit=0`。NG があれば該当のタスクのファイルを直し、修正をコミットする。

- [ ] **Step 2: CI と同じ検査**

Run: `./.github/scripts/ci-local.sh release-artifacts; ./.github/scripts/ci-local.sh secrets; ./.github/scripts/protected-values-guard.sh; echo "exit=$?"`
Expected: どれも PASS（`SKIP` があれば理由を記録する）、`exit=0`。

- [ ] **Step 3: 訳の忠実さの突き合わせ**

7 件の英語版を、日本語版と節ごとに突き合わせる（抜けた文・足した文・数値やコマンドの違い）。指摘があれば直してコミットする。

- [ ] **Step 4: 改行コードと差分の範囲**

Run: `git ls-files --eol -- '*.md' '.github/ISSUE_TEMPLATE/*' | grep -v 'i/lf' ; git diff --stat main...HEAD`
Expected: 1 行目の出力なし。差分は plan の Files に挙げたファイルだけ。

---

## 総当たりの記録

（Task 8 Step 1 で追記する。）

2026-12-06 の実行時の結果（`.github/scripts`・`.github/ISSUE_TEMPLATE`・翻訳した文書そのものは、それぞれのタスクで直したので除いて読んだ）。

**直した**: `README.md`（10・68・87 行と表・102 行）、`README.ja.md`（10・68・87 行と表・102・106 行）、`CLAUDE.md`（3・20・22・37・57・58 行）、`docs/development.md`（3・52・73・175 行）、`docs/tarball-agent-instructions.md`（22 行）、`docs/design/cd-config.md`（4 行。日本語の正本を指す `CONTRIBUTING.md` を `CONTRIBUTING.ja.md` に）、`docs/design/requirements.md`（冒頭の注記・Issue #205 と #179 の注記・Out of Scope の行）、`docs/design/deployment-strategy.md`（冒頭の注記・§ 配布物）、`CHANGELOG.md`（`## 未リリース`）、`docs/guide/overview.md`（表示言語の既知の限界。Task 6）。

**直さない**:
- `CHANGELOG.md` 54・71 行 — 過去の版の節（当時の事実の記録）。
- `CLAUDE.md` 21 行 — `docs/tarball-agent-instructions.md` は日本語のみのまま（対象外）。
- `docs/design/deployment-strategy.md` 6 行・`requirements.md` 93 行 — 過去の来歴の注記（当時の事実）。
- `docs/design/ci-config.md` 296・372 行、`rollback-runbook.md` 380 行、`docs/development.md` 101 行 — 「3 本」が英訳と無関係（テストやロールの本数）。
- `README.md` 24 行 — 管理画面の表示言語の記述で、文書とは無関係。
- `README.md` 102・106 行 — 英語の README から英語版の `CONTRIBUTING.md`・`SECURITY.md` を指すので正しい。`docs/development.md` (Japanese) は英訳しない文書。
- `docs/security-review.md` — 凍結した点検の記録（spec の「やってはいけないこと」）。

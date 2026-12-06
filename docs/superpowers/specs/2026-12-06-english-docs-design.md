# 日本語のみの文書 7 件の英語版（Issue #283）

## 意図

英語圏の技術ブログなどへの投稿を予定している。英語の README から来た読者が、評価・試用・報告・貢献の経路で日本語のみの文書に行き当たらないようにする。

いま英語版を持つのは `README.md` と、`docs/guide/en/` の `setup.md`・`access-control.md`・`cross-account.md` の 3 本だけ（Issue #205・#245）。英語の README の Status 行は、実運用の前に読む「制約と既知の帰結」を日本語の `docs/guide/README.md` に向けている。脆弱性の報告窓口（`SECURITY.md`）、貢献の手引き（`CONTRIBUTING.md`）、Issue テンプレートも日本語のみである。

## 決めたこと（依頼者の判断）

| 項目 | 決定 |
|---|---|
| 対象 | `docs/guide/limitations.md`・`docs/guide/overview.md`・`CONTRIBUTING.md`（依頼者の指定）、`SECURITY.md`・`.github/ISSUE_TEMPLATE/`・`docs/guide/README.md`・`docs/guide/managed-roles.md`（提案の「高」「中〜高」を依頼者が採った） |
| Issue テンプレートの形 | 1 本の中で英語と日本語を併記する（選択肢 A。英語のみ・言語別に分ける案は採らない） |
| 進め方 | PR を 1 本にし、`guide-parity.sh` をルートの文書の組にも広げる（方式 1） |
| 受け付ける言語 | Issue・PR・脆弱性の報告は日本語でも英語でも書けて、返事は書かれた言語で返す、と日本語版・英語版の両方に明記する。英語で貢献する場合、`CHANGELOG.md` の追記はメンテナーが行う（選択肢 A。何も書かない案・英語版だけに書く案は採らない） |

### 検討した方式

1. **PR 1 本で、`guide-parity.sh` を広げる（採用）。** 英訳と、英語版の一覧を書いている記述の訂正を、同じ PR で行う。規約の記述と実態がずれる時期が無い。差分は大きい（英訳で約 400 行）が、大半は訳文で、レビューは見出しとリンクの対応を追えばよい。ブログの投稿の時点で、揃った `main` を見せられる。
2. **PR 2 本に分ける**（手順書と、ルートの文書）。レビューは軽いが、英語版の一覧の記述を 2 回直し、1 本目の merge 後は記述が中途半端になる。
3. **ルートの組は検査しない。** スクリプトに触れないが、`CONTRIBUTING.md`・`SECURITY.md` の英語版が古くなっても機械で気づけない。

## 目標・非目標・やってはいけないこと

**目標**

- 英語しか読めない人が、評価（概要・制約）、試用（導入・管理対象のロール）、報告（Issue・脆弱性）、貢献（`CONTRIBUTING.md`）の入口を、英語で読める。
- 英語の README から、制約の案内（`docs/guide/en/README.md` の「制約と既知の帰結」）に英語でたどれる。
- 日本語版だけ更新されて英語版が古くなる事態のうち、構造のずれを、ルートの文書の組についても機械で見つける。

**非目標**

- `docs/guide/users.md`・`docs/guide/operations.md`・`docs/development.md`・`CHANGELOG.md`・`docs/design/`・`docs/runbooks/`・`docs/security-review.md`・`docs/tarball-agent-instructions.md` の英訳。
- 見出しの文言・リンク・本文の訳の正しさの機械検査（従来どおりレビューで見る）。
- 管理画面の文言や API の挙動の変更。

**やってはいけないこと**

- 英語版を正本にしない。日本語が正本で、英語は日本語から訳す（README・手順書と同じ）。
- 英訳していないページへのリンクを、存在しない英語版に向けない。
- 日本語版の内容を、英訳の都合で変えない（触るのは、言語切替の行、改名に伴うリンク先・英語版の一覧の記述、下の「受け付ける言語」の追記だけ）。
- `docs/security-review.md` など、記録として凍結している文書の `SECURITY.md` の記述は書き換えない（当時の事実の記録のため）。

## 設計

### 置き場所と運用規則

| 日本語（正本） | 英語 | 備考 |
|---|---|---|
| `docs/guide/limitations.md` | `docs/guide/en/limitations.md` | 既存の英語版 3 本と同じ |
| `docs/guide/overview.md` | `docs/guide/en/overview.md` | 同上 |
| `docs/guide/managed-roles.md` | `docs/guide/en/managed-roles.md` | 同上 |
| `docs/guide/README.md` | `docs/guide/en/README.md` | 同上 |
| `CONTRIBUTING.ja.md`（いまの `CONTRIBUTING.md` を `git mv`） | `CONTRIBUTING.md` | README と同じ形。GitHub が PR の画面で案内するのは英語版になる |
| `SECURITY.ja.md`（いまの `SECURITY.md` を `git mv`） | `SECURITY.md` | 同上。Security タブに出るのは英語版。`SECURITY.md` への既存のリンクは切れない |
| `.github/ISSUE_TEMPLATE/bug_report.md`・`question.md`・`config.yml` | 同じファイルに併記 | 正本の区別は持たない（1 本しか無いため） |

- 言語切替の行: 英語版の冒頭に `**English** | [日本語](<日本語版>)`、日本語版の冒頭に `[English](<英語版>) | **日本語**` を置く（README・既存の英語版 3 本と同じ書式・同じ位置。タイトルの直後）。
- 英訳していないページへのリンクは日本語版に向け、リンクの直後に「(Japanese)」を添える。英訳済みのページどうしは英語版どうしでリンクする。
- 日本語の節名を指す固定アンカーは、英訳していないページへは日本語のアンカーのまま向ける。英訳したページへ向け直すときは、英語版の見出しから GitHub が作るアンカーに直す。
- `git mv` した日本語版の中のリンクは、改名に合わせて直す（`CONTRIBUTING.ja.md` から `SECURITY.ja.md` へ、など）。日本語の文書から `SECURITY.md`・`CONTRIBUTING.md` を指す箇所は、日本語版（`*.ja.md`）に向け直す。対象は `README.ja.md`、`CONTRIBUTING.ja.md`、`docs/development.md`（2 か所）、`docs/guide/README.md`（地の文での言及）。
- 英語版の README の `CONTRIBUTING.md`・`SECURITY.md` は英語版を指すので、そのまま。

- 日本語の文書が `CONTRIBUTING.md` を節の名前で指す箇所（`CLAUDE.md` の「`CONTRIBUTING.md` の「Release を出す」」など）も、上の列の外にある。plan の grep で総当たりし、`CONTRIBUTING.ja.md` に向け直す。

### 受け付ける言語

- 日本語を正本に足し、英語版に訳す（正本と英語版はずれない）。
- `CONTRIBUTING.ja.md` の「流れ」の 1（Issue から始める）に、「Issue・PR は日本語でも英語でも書けます。返事は書かれた言語で返します」を足す。
- `CONTRIBUTING.ja.md` の「変更履歴（CHANGELOG.md）を更新する」の「日本語のみです」の項に、「英語で貢献する場合は、追記をメンテナーが行います（PR に利用者への影響を英語で書いてください）」を足す。
- `SECURITY.ja.md` の「報告の方法」に、「報告は日本語でも英語でも書けます。返事は書かれた言語で返します」を足す。
- Issue テンプレートは併記なので、注記のコメントに同じ趣旨を英語・日本語で書く。

### Issue テンプレートの併記

- 見出しは `## What happened / 何が起きたか` のように、英語を先に、` / ` で日本語を続ける。
- `name` と `about` も同じ形にする（例: `name: Bug report / 不具合の報告`）。
- 注記のコメント（脆弱性は書かない）は、英語の文と日本語の文を続けて書く。`SECURITY.md`（英語）を指し、日本語の文は `SECURITY.ja.md` を指す。
- `config.yml` の `contact_links` の `name`・`about` も併記する。URL は変えない。

### 見出しの整合検査（`guide-parity.sh` の拡張）

- 既存の検査（`docs/guide/en/*.md` と `docs/guide/*.md`）はそのまま。
- 加えて、リポジトリ直下の `*.ja.md` の各ファイルを、拡張子の `.ja` を除いた同名のファイル（英語版）と比べる。対象は `README`・`CONTRIBUTING`・`SECURITY`。README の 1 対 1 の規則（`CONTRIBUTING.md` の「README を更新する」）も、機械で検査されるようになる。
- 英語版が無い `*.ja.md` は落とす（ルートの `*.ja.md` は、英語版と対で置く規約のため。`docs/guide/` とは逆向き）。
- 比べるもの・出力の形・終了コードは既存と同じ（見出しの階層の列。本文は出さない。食い違いは `NG: <パス>: ...`）。
- 回帰テスト（`guide-parity.test.sh`）に、ルートの組の一致・食い違い・英語版の欠落の場合を足す。テストは作業用ディレクトリで完結させ、実リポジトリの文書に依存しない。
- CI は既存の `release-artifacts` ジョブの手順のまま（ジョブは増やさない）。手順名の文言は、ルートの文書を含む名前に直す。`ci-local.sh` 側の名前も揃え、`ci-local.test.sh` が通ること。

### Release の tarball

- `build-release.sh` は `git ls-files … SECURITY.md … docs/guide` で入れる。`docs/guide/en/` の新しいファイルは自動で入る。`SECURITY.ja.md` は名前で足す（`README.ja.md` が相対リンクで指すため。Issue #194 で `SECURITY.md` を同梱したのと同じ理由）。`CONTRIBUTING.*` は従来どおり入れない。
- `check-release.sh` の必須ファイルに、`SECURITY.ja.md` と、新しい英語版 4 本（`docs/guide/en/README.md`・`overview.md`・`limitations.md`・`managed-roles.md`）を足す。`release.test.sh` の模擬ツリーとケース（同梱される・無ければ落ちる）も合わせる。

### 英訳の方針

- 訳語は `docs/development.md` の「英語表記の用語対応」と、既存の英語版（README・手順書 3 本）が使っている語に揃える。
- コマンド、パス、変数名、画面の項目名、AWS のリソース名は原文のまま。画面の文言は SPA の英語カタログ（`packages/core/src/messages/en.ts` など）の語に揃える。
- 日本語版にある来歴注記（`Issue #N により YYYY-MM-DD 追記` など）は、訳して残す（既存の英語版と同じ）。
- 実値は書かない。日本語版にあるプレースホルダをそのまま使う。

### 入口と、英語版の一覧の更新

- `README.md`（英語）: Status 行のリンクを `docs/guide/en/README.md#constraints-and-known-consequences` に向け、「(in Japanese)」を外す。Guides の節の「3 本だけ」の記述と表を、英語版 7 本（README を含む手順書 7 本）に合わせる。表の `overview.md`・`managed-roles.md`・`limitations.md` に英語版へのリンクを足す。
- `README.ja.md`: 同じ箇所を同じ構造で直す（見出し・リンクを 1 対 1 に保つ）。
- `docs/guide/README.md`・`docs/guide/en/README.md`: 英語版のある文書の案内と表。
- 既存の英語版の中の「(Japanese)」付きのリンクのうち、今回英訳した文書を指すもの（`en/setup.md` の `limitations.md`・`managed-roles.md` への 4 か所など）を、英語版に向け直す。
- `docs/tarball-agent-instructions.md` の手順 4（「英語版の手順書があるのは 3 本だけ」）を、英語版のある手順書の列に直す。表の「節」の引き方の注記（英語版は番号か位置で引く）は変えない。

## 正本への反映

覆す・足す ID と節（来歴は「Issue #283 により 2026-12-06 訂正／追記」）:

- `docs/design/requirements.md`: Out of Scope の表の「…docs/guide/ の英訳…」の行に、`overview.md`・`limitations.md`・`managed-roles.md`・`README.md` の英訳を対象に含める旨を足す。冒頭の追記注記（Issue #205・#179）の「ほかは日本語のみ」も同じ来歴で直し、Issue #283 の追記注記を冒頭に足す。要件文（FR・NFR）は覆さない。ID と節番号は変えない。
- `docs/design/deployment-strategy.md`: § 配布物の同梱物に `SECURITY.ja.md` を足す（来歴と冒頭の追記注記）。戦略・手順は変えない。
- `CLAUDE.md`: 開発フローの README の項（英語版を持つ文書の列、`CONTRIBUTING.md`・`SECURITY.md` の英語版と `*.ja.md` の正本、`guide-parity.sh` の対象）、構成の節の `CONTRIBUTING.md` の記述、コマンドの節の `guide-parity.sh` の説明。
- `CONTRIBUTING.ja.md`（と英語版の `CONTRIBUTING.md`）: 「README を更新する」の英語版の一覧、「手順書の英語版を更新する」の対象と、ルートの組（`CONTRIBUTING`・`SECURITY`）の規則、Issue テンプレートは併記で 1 本であること。
- `docs/development.md`: `guide-parity.sh` の説明（ルートの組も見ること）と、`CONTRIBUTING.ja.md`・`SECURITY.ja.md` へのリンク。
- `CHANGELOG.md` の `## 未リリース` の `### 変更`: 英語版を足したこと、`SECURITY.md`・`CONTRIBUTING.md` が英語になり日本語版が `*.ja.md` に移ったこと、Release の tarball に `SECURITY.ja.md` が入ること、報告・Issue・PR を英語でも受け付けること。`### 更新時にやること` は無し。
- 上の記述は、plan で `日本語のみ`・`英訳`・`3 本`・`Japanese only`・`(Japanese)`・`in Japanese`・`SECURITY.md`・`CONTRIBUTING.md` を grep して同種の古い記述を総当たりし、同じ来歴で直す（結果を plan に記録する）。凍結済みの過去の spec・plan、`docs/security-review.md`、`CHANGELOG.md` の過去の版の節は書き換えない。
- `docs/design/` の FR・画面・IAM の記述は、ほかに触れない。

## 検証

- `guide-parity.test.sh` に足すケースを先に書き、失敗を確かめてから `guide-parity.sh` を広げる（TDD の流儀。スクリプトは configuration 扱いだが、既存の回帰テストがあるため）。
- 実際の文書で `guide-parity.sh` が通ること。日本語版の見出しを 1 つ消すと落ちること（ルートの組でも確かめ、確かめたら戻す）。
- `release.test.sh`、`ci-local.test.sh`、`./.github/scripts/ci-local.sh release-artifacts`、`protected-values-guard.sh`、gitleaks。
- 相対リンクの機械判定: 変更・追加したすべての文書について、相対リンクの先がファイルとして実在すること。英語版の中の「(Japanese)」付きのリンクが日本語版を指し、付いていないリンクが英語版（または言語に依らないファイル）を指すこと。
- 英語の README の Status 行のアンカーが、`docs/guide/en/README.md` の見出しから GitHub が作るアンカーと一致すること。
- 訳の忠実さは、日本語版との節ごとの突き合わせで確かめる（内容は日本語版と同一で、日本語版は検証済みのため、手順の再実行はしない）。

## 実装者に任せること

- 訳文の言い回し。
- `guide-parity.sh` の引数の形（ルートのディレクトリの指定方法）。既存の呼び出し `guide-parity.sh` と `guide-parity.sh <GUIDE_DIR>` の意味を変えないこと、テストが作業用ディレクトリで完結することを守る。
- `ci.yml`・`ci-local.sh` の手順名の文言。

## 私の判断（依頼者が確認する点）

1. `CONTRIBUTING.md`・`SECURITY.md` は README と同じ形にした（英語がいまの名前、日本語が `*.ja.md` で正本）。GitHub が案内する文書を英語にし、既存の `SECURITY.md` へのリンクを切らないため。
2. ルートの組の検査に README も含めた（`*.ja.md` を一律に比べる形のため。いまの README 2 本は一致している）。
3. Issue テンプレートは見出しを英語先・` / ` 区切りで併記する。
4. `SECURITY.ja.md` を tarball に入れる。`CONTRIBUTING.*` は入れない（従来どおり）。
5. `CHANGELOG.md` に追記する（利用者が読む文書と、tarball の中身が変わるため。前例は Issue #205）。
6. 受け付ける言語の一文を置く場所（`CONTRIBUTING` の「流れ」の 1 と CHANGELOG の節、`SECURITY` の「報告の方法」）と、英語の貢献者には PR に利用者への影響を英語で書いてもらう、という頼み方。

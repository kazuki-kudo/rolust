# 申請履歴の CSV 出力 実装計画

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 申請履歴の現在の絞り込み結果を、詳細情報とUTC・ローカル両方の日時を含むCSVでダウンロードできるようにする。

**Architecture:** CSV文字列生成を純粋関数に分離し、詳細な `ChangeRequest` を1申請1行で出力する。画面は `items` のみをBlobとしてダウンロードし、ブラウザのロケールとタイムゾーンを指定してローカル日時列を作る。

**Tech Stack:** React, TypeScript, Cloudscape Design System, browser Blob/URL APIs, `Intl.DateTimeFormat`, Vitest

**Spec:** `docs/superpowers/specs/2026-12-18-history-csv-export-design.md`

## Global Constraints

- 出力対象は申請履歴の現在の絞り込み結果。全期間は作成日範囲を空にし、他の条件も外した結果とする。
- 1申請1行。複数の追加・削除 ARN は JSON 配列、空配列は `[]` とする。
- 作成日時・反映日時はUTC ISO 8601列と、ブラウザのロケール・タイムゾーンのローカル列を対で出し、ローカル列にはUTCオフセットを含める。
- CSVはUTF-8 BOM付き、RFC 4180のセルエスケープ、数式として解釈され得るテキストの無害化を行う。
- Issue #290 の範囲に限定し、ロール検索候補（Issue #289）は含めない。

## Review Focus

- 日付範囲や他条件で絞ったとき、エクスポート対象が画面の `items` と一致する（画面テスト）。
- 引用符・カンマ・改行を含むデータが壊れず、数式として実行され得るテキストが無害化される（serializer unit test）。
- 空配列・null結果・複数ARNが仕様どおりで、1申請が1行に保たれる（serializer unit test）。
- UTC値を保持しつつ、異なるブラウザのタイムゾーン・ロケールに応じたローカル表示とオフセットを出す（serializer unit test）。
- 0件でもヘッダー付きでダウンロードされ、Blob URLが解放される（画面テスト）。

---

### Task 1: CSV serializer

**Files:**
- Create: `packages/web/src/history-csv.ts`
- Test: `packages/web/src/history-csv.test.ts`
- Modify: `packages/web/src/i18n/messages/ja/history.ts`
- Modify: `packages/web/src/i18n/messages/en/history.ts`

**Interfaces:**
- Consumes: `ChangeRequest[]`, `Messages`, app `Locale`, browser locale string, browser time zone string.
- Produces: `buildHistoryCsv(requests, messages, appLocale, browserLocale, timeZone): string`。返す文字列は UTF-8 BOM と CRLF 行終端を含む。

- [x] **Step 1: serializer の失敗テストを書く**

  `history-csv.test.ts` に、列ヘッダー、full request ID / role ARN、状態・種別、ISO UTC列と `Intl.DateTimeFormat` によるローカル列およびオフセット、actor name、JSON配列、結果列を検証するケースを書く。加えて、0件時のヘッダーのみ、空配列、カンマ・二重引用符・改行の引用、`=`, `+`, `-`, `@` で始まるテキストの数式対策を検証する。時刻テストは明示的な locale と time zone を渡す。

- [x] **Step 2: serializer テストが失敗することを確認する**

  Run: `npx vitest run packages/web/src/history-csv.test.ts`
  Expected: `history-csv.ts` が未作成のため import に失敗する。

- [x] **Step 3: `buildHistoryCsv` を実装する**

  `history-csv.ts` に上記の関数を作る。作成・反映日時は元のISO文字列をUTC列に使い、別列は指定された browser locale/time zone と `timeZoneName: "shortOffset"` を使って整形する。status/kind/result message と header は app locale の `Messages` を使う。追加・削除ARNは `JSON.stringify` し、CSVセルは必要に応じて二重引用符で囲み内部の引用符を二重化する。式実行対策は先頭の空白を除いて `=`, `+`, `-`, `@` で始まる文字列セルにアポストロフィを付けてからCSV escapeする。`sub` と `poolId` は出力しない。

- [x] **Step 4: serializer テストを実行する**

  Run: `npx vitest run packages/web/src/history-csv.test.ts`
  Expected: 追加した全ケースが PASS。

### Task 2: CSV ダウンロード UI

**Files:**
- Modify: `packages/web/src/screens/HistoryScreen.tsx`
- Test: `packages/web/src/screens/HistoryScreen.test.tsx`
- Depends on: Task 1 の `buildHistoryCsv`。

**Interfaces:**
- Consumes: `buildHistoryCsv(requests, messages, appLocale, browserLocale, timeZone): string`。
- Produces: 申請履歴テーブルのヘッダーにCSVダウンロードボタン。Blobの内容は `items` から作り、filenameは `change-requests-YYYY-MM-DD.csv` とする。

- [x] **Step 1: ダウンロードボタンの失敗テストを書く**

  画面テストに、CSVボタンが `items` の申請だけをserializerへ渡してダウンロードし、0件時も押せることを検証するケースを書く。`URL.createObjectURL` とアンカーの `click` をstubし、Blob URLがクリック後に `URL.revokeObjectURL` で解放されることも確認する。

- [x] **Step 2: 画面テストが失敗することを確認する**

  Run: `npx vitest run packages/web/src/screens/HistoryScreen.test.tsx`
  Expected: CSVボタンがまだ存在しないため失敗する。

- [x] **Step 3: CSVダウンロードを画面に接続する**

  テーブルの `header` にCSVボタンを置く。クリック時に `Intl.DateTimeFormat().resolvedOptions()` から browser locale と time zone を取得し、`buildHistoryCsv(items, t, locale, browserLocale, timeZone)` を呼ぶ。戻り値を `text/csv;charset=utf-8` の Blob にし、`change-requests-YYYY-MM-DD.csv` としてダウンロードして object URL を解放する。ボタン名・列見出しは ja/en に追加する。0件でもヘッダーのみのCSVを出す。

- [x] **Step 4: 画面テストを実行する**

  Run: `npx vitest run packages/web/src/screens/HistoryScreen.test.tsx`
  Expected: 既存テストとCSVダウンロードの追加テストがすべて PASS。

### Task 3: 正本・変更履歴と最終検証

**Files:**
- Modify: `docs/design/requirements.md`
- Modify: `docs/design/mockups.md`
- Modify: `docs/design/interaction-spec.md`
- Modify: `docs/design/design-system-mapping.md`
- Modify: `CHANGELOG.md`
- Modify: `docs/superpowers/specs/2026-12-18-history-csv-export-design.md`

- [x] **Step 1: Issue #290 の正本と変更履歴を更新する**

  FR-7.5 に、現在の絞り込み結果・詳細列・UTC/ローカル日時列・0件時の出力を反映する。画面 5 のmockup、interaction spec、design-system mappingにもボタン・出力列・全期間指定手順を追記し、未リリースのCHANGELOGを更新する。承認済み設計書の「正本への反映」を実施済みにする。

- [x] **Step 2: 対象テスト・型検査・lintを実行する**

  Run: `npx vitest run packages/web/src/history-csv.test.ts packages/web/src/screens/HistoryScreen.test.tsx && npm run typecheck && npm run lint`
  Expected: すべて exit 0。

- [x] **Step 3: Issue #290 の変更をコミットする**

  ```bash
  git add packages/web/src/history-csv.ts packages/web/src/history-csv.test.ts packages/web/src/screens/HistoryScreen.tsx packages/web/src/screens/HistoryScreen.test.tsx packages/web/src/i18n/messages/ja/history.ts packages/web/src/i18n/messages/en/history.ts docs/design/requirements.md docs/design/mockups.md docs/design/interaction-spec.md docs/design/design-system-mapping.md CHANGELOG.md docs/superpowers/specs/2026-12-18-history-csv-export-design.md docs/superpowers/plans/2026-12-18-history-csv-export.md
  git commit -m "feat: #290 申請履歴のCSV出力" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
  ```

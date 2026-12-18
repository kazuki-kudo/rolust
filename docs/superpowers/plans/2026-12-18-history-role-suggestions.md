# 申請履歴のロール検索候補 実装計画

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 申請履歴のロール検索で、登録済み IAM ロールを入力中に候補提示し、従来の自由入力も維持する。

**Architecture:** `HistoryScreen` が `api.listRoles()` を履歴取得と独立して呼び、Cloudscape `Autosuggest` に一致する候補を表示する。候補選択時は ARN を検索値にし、現在の `roleArn` 部分一致フィルタを再利用する。

**Tech Stack:** React, TypeScript, Cloudscape Design System, Vitest, Testing Library

**Spec:** `docs/superpowers/specs/2026-12-18-history-role-suggestions-design.md`

## Global Constraints

- 対象ロールは `roleArn` の部分一致（大文字小文字を区別しない）。
- 候補は現在登録済みのロールから作り、登録解除済みロールも自由入力で検索できるようにする。
- 候補取得に失敗しても履歴一覧と自由入力検索を利用可能にし、取得失敗は明示する。
- 日本語・英語の両方を更新し、packages のアプリコードはテストを先に書く。
- Issue #289 の範囲に限定し、CSV出力（Issue #290）は含めない。

## Review Focus

- 同名ロールが複数アカウントにあるとき、アカウント ID で候補を見分けられる（画面テスト）。
- 表示名・ロール名・アカウント ID・ARN の入力から適切な候補が得られる（候補絞り込みテスト）。
- 候補選択は ARN で既存の申請履歴を絞り、任意の自由入力は従来どおり動く（選択・自由入力テスト）。
- `GET /roles` の失敗で空データと誤認したり履歴一覧を失ったりしない（失敗状態の画面テスト）。
- 既定で履歴の無い登録済みロールも候補となり、登録解除済みロールは候補に出なくても自由入力検索できる（候補母集団の画面テスト）。

---

### Task 1: 登録済み IAM ロールの入力候補

**Files:**
- Modify: `packages/web/src/screens/HistoryScreen.tsx`
- Test: `packages/web/src/screens/HistoryScreen.test.tsx`
- Modify: `packages/web/src/i18n/messages/ja/history.ts`
- Modify: `packages/web/src/i18n/messages/en/history.ts`

**Interfaces:**
- Consumes: `api.listRoles(): Promise<RolesResponse>`（既存 API）、`IamRole`（`arn`, `accountId`, `roleName`, `displayName`）。
- Produces: `HistoryScreen` のロール条件を制御する `Autosuggest`。選択値は ARN、自由入力値は変更せず既存フィルタへ渡す。

- [x] **Step 1: 候補表示・選択・失敗時のテストを書く**

  `HistoryScreen.test.tsx` の API mock に `listRoles` を追加し、次を検証する。
  - 表示名（未設定ならロール名）とアカウント ID を含む登録済みロール候補が入力に応じて絞られる。候補に ARN が確認できる。
  - 同名ロールが複数アカウントにあっても候補を識別でき、選択後は選んだ ARN の申請だけが表示される。
  - 候補を選ばない部分文字列入力でも従来の `roleArn` 検索が機能する。
  - `listRoles` の失敗は検索欄の近くに表示されるが、履歴と自由入力検索は使用できる。

- [x] **Step 2: テストが失敗することを確認する**

  Run: `npx vitest run packages/web/src/screens/HistoryScreen.test.tsx`
  Expected: 追加した候補・失敗時のテストが、現状の `Input` とロール一覧を取得しない画面のため失敗する。

- [x] **Step 3: `HistoryScreen` に候補を実装する**

  `api.listRoles()` 用に安定した `useCallback` と独立した `useAsync` 状態を追加する。入力 query で表示名・ロール名・アカウント ID・ARN を大文字小文字を区別せず照合し、表示名（なければロール名）とアカウント ID をラベルに、ARN を value と description に持つ Autosuggest 候補を作る。選択時は value（ARN）を `role` に入れる。候補取得エラーは `FormField.errorText` で明示し、履歴取得や自由入力を止めない。必要な文言を ja/en の `history.filter` に追加する。

- [x] **Step 4: 対象テストを実行する**

  Run: `npx vitest run packages/web/src/screens/HistoryScreen.test.tsx`
  Expected: 既存テストと追加したロール候補テストがすべて PASS。

- [x] **Step 5: 正本と変更履歴を Issue #289 の範囲で更新する**

  `requirements.md` の FR-7.5、`mockups.md` の画面 5、`interaction-spec.md` の FR-7.5、`design-system-mapping.md` の FR-7.5 に、候補表示・選択・自由入力・候補取得失敗時の挙動を追記する。`CHANGELOG.md` の「未リリース」に利用者向けの変更を追記し、設計書の正本への反映表と整合させる。

- [x] **Step 6: 型・lint・画面テストを確認する**

  Run: `npx vitest run packages/web/src/screens/HistoryScreen.test.tsx && npm run typecheck && npm run lint`
  Expected: すべて exit 0。

- [x] **Step 7: Issue #289 の変更をコミットする**

  ```bash
  git add packages/web/src/screens/HistoryScreen.tsx packages/web/src/screens/HistoryScreen.test.tsx packages/web/src/i18n/messages/ja/history.ts packages/web/src/i18n/messages/en/history.ts docs/design/requirements.md docs/design/mockups.md docs/design/interaction-spec.md docs/design/design-system-mapping.md CHANGELOG.md docs/superpowers/specs/2026-12-18-history-role-suggestions-design.md docs/superpowers/plans/2026-12-18-history-role-suggestions.md
  git commit -m "feat: #289 申請履歴のロール検索候補" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
  ```

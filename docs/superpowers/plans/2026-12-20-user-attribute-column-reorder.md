# IAM ユーザ属性列の表示順変更 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 「属性列を編集」モーダルで IAM ユーザ属性列を上下に移動し、保存した順序をユーザ一覧と割り当てマトリクスへ反映する。

**Architecture:** 既存の `AttributeColumnsModal` が持つ列配列の下書きを、名前変更・追加・削除に加えて上下入れ替えにも使う。保存 API と DynamoDB の形は変えず、配列順だけを更新するため、`columnId` と `IamUser.attributes` は不変のまま既存の表示経路が新しい順序を利用する。

**Tech Stack:** TypeScript、React 19、Cloudscape Design System、Vitest、Testing Library、既存の i18n。

**Spec:** `docs/superpowers/specs/2026-12-20-user-attribute-column-reorder-design.md`

## Global Constraints

- 操作場所は既存の「属性列を編集」モーダルだけとし、一覧・マトリクスの列見出しは操作対象にしない。
- 並べ替えは各行の「上へ」「下へ」ボタンで行い、ドラッグ＆ドロップは追加しない。
- `columnId`、列名と値の対応、`IamUser.attributes`、既存 API のエンドポイントとリクエスト形は変更しない。
- 先頭の「上へ」と末尾の「下へ」は無効化し、行を入れ替えた後もフォーカスを失わせない。
- 並べ替えだけでも未保存変更として扱い、既存の `GuardedModal` の破棄確認を通す。
- 保存失敗時はモーダルを閉じず、並べ替えを含む下書きとエラーを保持する。
- 利用者向け文言には要件 ID を入れず、日本語と英語の i18n を同じ変更で更新する。

## Review Focus

- 先頭・末尾での境界操作: 不可能な方向だけ無効化し、移動後のフォーカスを同じ列の操作へ戻す。`AttributeColumnsModal.test.tsx` で状態とフォーカスを確認する。
- 新規列（`columnId` なし）の移動: 新規列を移動しても名前と配列順をそのまま保存する。モーダルテストで確認する。
- 並べ替え後の保存失敗: API に送った順序を保持し、入力とエラーを失わない。モーダルテストで確認する。
- `columnId` と属性値の不変性: 保存 payload は列オブジェクトの順序だけを変え、ID やユーザ属性 API を変更しない。既存の API 呼び出しテストとモーダルテストで確認する。
- 日本語・英語の accessible name: 上下ボタンが列名と位置を含むラベルを持つ。日本語・英語のメッセージ定義とモーダルテストで確認する。

---

### Task 1: 属性列編集モーダルの上下移動

**Files:**
- Modify: `packages/web/src/screens/AttributeColumnsModal.tsx`
- Modify: `packages/web/src/screens/AttributeColumnsModal.test.tsx`
- Modify: `packages/web/src/i18n/messages/ja/pool.ts`
- Modify: `packages/web/src/i18n/messages/en/pool.ts`

**Interfaces:**
- Consumes: `AttributeColumnsModal` の既存 `rows` 下書き、既存 `api.saveAttributeColumns`, `GuardedModal`、ロール並べ替えで使っている Cloudscape `Button variant="icon"` の `angle-up` / `angle-down` パターン。
- Produces: 列配列の隣接要素を交換するモーダル操作、`attribute-column-move-up-{index}` / `attribute-column-move-down-{index}` のテスト対象、列名を含む上下操作の i18n 文言。

- [ ] **Step 1: 上下移動の失敗テストを書く**

  `AttributeColumnsModal.test.tsx` に、次のテストを追加する。

  - 既存の 2 列で 2 列目を上へ移動すると、表示順が逆になり、保存時に `[{ columnId: "c-role", name: "役割" }, { columnId: "c-name", name: "名前" }]` を送る。
  - 先頭の上移動と末尾の下移動が無効で、中間列の上下移動だけが有効である。
  - 新規列（`columnId` なし）を移動しても `{ name: ... }` のまま payload の順序だけが変わる。
  - 移動後にキャンセルすると、変更があるため破棄確認が出る。
  - 移動後の保存が失敗したとき、API に送った順序・モーダル内の列順・エラー表示が保持される。
  - 移動後、同じ列の操作ボタンへフォーカスが戻る。移動先が先頭または末尾になった場合は、無効になっていない反対方向のボタンへ戻る。

- [ ] **Step 2: 対象テストを実行して失敗を確認する**

  Run: `npx vitest run packages/web/src/screens/AttributeColumnsModal.test.tsx`

  Expected: 新しく追加した上下移動関連のテストが、移動用 test id または i18n 文言が未実装で FAIL する。既存テストは PASS のままにする。

- [ ] **Step 3: 上下移動とフォーカス復元を実装する**

  `AttributeColumnsModal.tsx` に、ロールの並べ替え実装と同じく `useRef` で移動ボタンを保持し、移動要求を `useEffect` で処理する仕組みを追加する。`rows` の隣接要素だけを交換し、行の `key` は既存の `columnId ?? new-${index}` を維持する。各行に `Button variant="icon"`、`iconName="angle-up"` / `"angle-down"` を追加し、先頭・末尾と `saving` 中の状態を `disabled` にする。既存の削除ボタンと入力欄、dirty 判定、保存 payload は変更しない。

  `ja/pool.ts` と `en/pool.ts` に、各列名と位置を含む `moveUpAria` / `moveDownAria` を追加する。テストで使用する test id は `attribute-column-move-up-${index}` と `attribute-column-move-down-${index}` に固定する。

- [ ] **Step 4: 対象テストを実行して成功を確認する**

  Run: `npx vitest run packages/web/src/screens/AttributeColumnsModal.test.tsx`

  Expected: 対象テストが全件 PASS。

- [ ] **Step 5: Task 1 の変更をコミットする**

  ```bash
  git add packages/web/src/screens/AttributeColumnsModal.tsx packages/web/src/screens/AttributeColumnsModal.test.tsx packages/web/src/i18n/messages/ja/pool.ts packages/web/src/i18n/messages/en/pool.ts
  git commit -m "feat: allow reordering user attribute columns"
  ```

### Task 2: 設計正本とデータ設計の更新

**Files:**
- Modify: `docs/superpowers/specs/2026-10-03-user-attribute-columns-design.md`
- Modify: `docs/superpowers/specs/2026-12-20-user-attribute-column-reorder-design.md`
- Modify: `docs/design/requirements.md`
- Modify: `docs/design/mockups.md`
- Modify: `docs/design/interaction-spec.md`
- Modify: `docs/design/design-system-mapping.md`
- Modify: `packages/api/TABLE-DESIGN.md`

**Interfaces:**
- Consumes: Task 1 の操作仕様（モーダル内の上下ボタン、保存時の配列順、フォーカス復元）。
- Produces: Issue #299 の仕様と実装の正本への反映。API の形とデータキーは変更しないことの明記。

- [ ] **Step 1: 既存の「追加順固定」記述を更新する**

  `2026-10-03-user-attribute-columns-design.md` の D-4 と「範囲の外」から、並べ替え禁止の記述を除く。属性列編集モーダル内の上下ボタン、境界での無効化、未保存変更、保存後の全画面への反映を Issue #299 の追記として記載する。作成した `2026-12-20-user-attribute-column-reorder-design.md` の状態を「承認済み」に更新する。

- [ ] **Step 2: 要件と画面仕様を更新する**

  `requirements.md` の FR-1.9 に、属性列の順序を変更できることと、`columnId`・属性値を変えないことを追記する。`mockups.md`、`interaction-spec.md`、`design-system-mapping.md` には、上下アイコンボタン、accessible name、先頭・末尾の無効状態、保存・破棄確認・保存失敗時の挙動を追記する。

- [ ] **Step 3: テーブル設計を更新する**

  `packages/api/TABLE-DESIGN.md` の `attributeColumns` の説明に、配列順がユーザ一覧・マトリクスの表示順であることを追記する。アクセスパターン、API の丸ごと置換、IAM ユーザの `attributes` の持ち方は変更しない。

- [ ] **Step 4: 文書差分を検査する**

  Run: `git diff --check`

  Expected: 空白エラーなし。正本に追加した Issue #299 の記述が、旧仕様の「追加順固定」「並べ替えは作らない」と矛盾して残っていない。

- [ ] **Step 5: Task 2 の変更をコミットする**

  ```bash
  git add docs/superpowers/specs/2026-10-03-user-attribute-columns-design.md docs/superpowers/specs/2026-12-20-user-attribute-column-reorder-design.md docs/design/requirements.md docs/design/mockups.md docs/design/interaction-spec.md docs/design/design-system-mapping.md packages/api/TABLE-DESIGN.md
  git commit -m "docs: specify user attribute column reordering"
  ```

### Task 3: 変更範囲の検証

**Files:**
- Test: `packages/web/src/screens/AttributeColumnsModal.test.tsx`
- Verify: `packages/web/src/screens/AttributeColumnsModal.tsx`, i18n、設計文書、テーブル設計

**Interfaces:**
- Consumes: Task 1 と Task 2 の変更。
- Produces: Web の対象テスト、型検査、lint、全体テストでの回帰がないこと。

- [ ] **Step 1: 対象テストを実行する**

  Run: `npx vitest run packages/web/src/screens/AttributeColumnsModal.test.tsx`

  Expected: AttributeColumnsModal の既存テストと新規テストが全件 PASS。

- [ ] **Step 2: 型検査を実行する**

  Run: `npm run typecheck`

  Expected: core、api、edge-auth、web の全てが exit code 0。

- [ ] **Step 3: lint を実行する**

  Run: `npm run lint`

  Expected: ESLint のエラー 0 件。

- [ ] **Step 4: 全ユニットテストを実行する**

  Run: `npm run test`

  Expected: 全テスト PASS。属性列順序を表示する既存の PoolScreen・MatrixGrid テストを含め、回帰なし。

- [ ] **Step 5: 変更内容を最終確認する**

  Run: `git diff --check` と `git status --short`

  Expected: 差分は #299 の UI・i18n・正本文書だけで、API 実装・IAM ポリシー・依存関係に不要な変更がない。


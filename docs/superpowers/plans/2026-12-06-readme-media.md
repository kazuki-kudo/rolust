# README の管理画面スクリーンショットとデモ GIF Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** AWS アカウント ID だけを指定値に置き換えた英語画面のスクリーンショットとデモ GIF を README に載せ、メディアは tarball に含めない。

**Architecture:** 静的メディアは `docs/images/` に置き、README 2 本は GitHub raw URL で参照する。Release の配布スクリプトと検査スクリプトでメディアの tarball 除外を固定する。提供されたメディアにある AWS アカウント ID だけを `123456789012` に置き換え、その他の表示内容は変更しない。再撮影時の確認手順を開発者文書に残す。

**Tech Stack:** Markdown、Git、Git Bash、AWS、既存の Release シェルスクリプト、PNG/GIF メディア

**Spec:** `docs/superpowers/specs/2026-12-06-readme-media-design.md`

> **決定追記**（Issue #284 により 2026-12-07）: README では GIF を直接埋め込まず、先頭フレームの静止 PNG を表示する。プレビューまたは再生リンクのクリックで、同じタブに GIF を開く。README 内では再生しない。

## Global Constraints

- 今回は依頼者提供の英語メディアを使い、指定どおり AWS アカウント ID だけを `123456789012` に置き換える。ほかの表示値はダミー値と確認済みであり、変更しない。今後撮り直す場合はダミーデータのみを使い、本番環境へ接続しない。
- `README.ja.md` を正本にし、`README.md` の見出し構造・順序・画像 URL を 1 対 1 に揃える。
- 今回の置換対象は AWS アカウント ID のみ。他の表示内容をマスク・変更しない。新たな素材では、保護値 5 種を確認する。
- メディアは `docs/images/` に置く。
- `docs/images/` は Release tarball に含めない。
- GitHub raw URL で画像を参照するため、閲覧にはネットワーク接続が必要。
- AWS アカウント ID の置換と他の表示内容の保持を、静止画と GIF の全フレームで確認する。
- 利用者に影響するため、同じ PR に `CHANGELOG.md` の `## 未リリース` を追記する。

## Review Focus

- README の片方だけが画像を参照している場合は、日本語版と英語版の parity が崩れるため、2 本を同時に更新する。テスト: 対象タスクのリンク確認と `guide-parity.sh` を使う。
- 画像または GIF が tarball に混入する場合は、検査がリリースを止める。テスト: Task 2。
- アカウント ID 以外の画像内容が変わる場合は要件に反する。テスト: Task 3 の全フレーム確認と元画像との差分確認。
- README のリモート画像 URL が誤っている場合は、日英両 README のリンクを確認する。テスト: Task 4 と Task 5。
- tarball 展開時に画像を表示するにはネットワークが要る。tarball 自体に画像を格納しない仕様として記録し、README で確認する。テスト: Task 4。

---

### Task 1: Release の画像同梱と検査を失敗テストで固定する

**Files:**
- Modify: `.github/scripts/release.test.sh`
- Not yet modify: `.github/scripts/build-release.sh`
- Not yet modify: `.github/scripts/check-release.sh`

**Interfaces:**
- Consumes: 既存の合成リポジトリと `docs/guide/` の tarball 検査。
- Produces: `docs/images/` が正常tarballに存在せず、tarballに混入すると検査が落ちる回帰テスト。

- [x] **Step 1: 正常系に `docs/images/` のダミーファイルを追加するテスト用リポジトリを作る**

`make_repo()` 内に次のファイルを作る。

- `docs/images/rolust-roles-en.png`
- `docs/images/rolust-diff-en.png`
- `docs/images/rolust-demo-en.gif`

各ファイルはテスト用の小さなダミー本文でよい。

- [x] **Step 2: 正常系で PNG と GIF が tarball に入らないことを検査する**

`release.test.sh` に、3 つのファイルが tarball 一覧に存在しないことを個別に確認する `expect` を足す。

- [x] **Step 3: メディアを注入した tarball を検査が拒否するテストを足す**

`repack()` で `docs/images/` に PNG と GIF を注入し、`check-release.sh` が終了コード 1 を返すことを確認する。

- [x] **Step 4: テストを実行して失敗を確認する**

Run: `bash ./.github/scripts/release.test.sh`

Expected: 新しい正常系の同梱検査または欠落拒否検査が失敗する。

- [x] **Step 5: テストの失敗だけを確認し、実装には進まない**

このタスクはテスト追加のみで完了する。

### Task 2: Release のメディア除外と検査を実装する

**Files:**
- Modify: `.github/scripts/build-release.sh`
- Modify: `.github/scripts/check-release.sh`
- Test: `.github/scripts/release.test.sh`

**Interfaces:**
- Consumes: Task 1 のテストが要求する `docs/images/` の PNG/GIF。
- Produces: tarball に `docs/images/` を含めず、存在した場合は 1 を返す検査。

- [x] **Step 1: `build-release.sh` の配布対象に `docs/images` を含めない**

既存の `git ls-files -z --` の引数に `docs/images` が無いことを維持する。README が GitHub raw URL を使うため、画像ファイルは tarball 不要であることをコメントに記録する。

- [x] **Step 2: `check-release.sh` で `docs/images/` の混入を拒否する**

- [x] **Step 3: Release 回帰テストを実行する**

Run: `bash ./.github/scripts/release.test.sh`

Expected: PASS で終了する。

### Task 3: 提供済みメディアのアカウント ID だけを置換する

**Files:**
- Modify: `docs/images/rolust-roles-en.png`
- Modify: `docs/images/rolust-diff-en.png`
- Modify: `docs/images/rolust-demo-en.gif`

**Interfaces:**
- Consumes: 依頼者が配置した英語の PNG/GIF。
- Produces: AWS アカウント ID だけが指定値に置き換わり、その他の表示内容は保持された PNG/GIF。

- [x] **Step 1: 提供された画像と全 GIF フレームのアカウント ID を特定する**

AWS アカウント ID が見える領域だけを特定する。GIF は全フレーム（199 枚）を調べる。

- [x] **Step 2: 両 PNG のアカウント ID だけを置換する**

すべてのアカウント ID を `123456789012` に置き換える。IAM ユーザ名、申請 ID、ポリシー詳細など他の表示内容は変えない。ARN の文字列は値の長さに合わせて続く文字列を詰め、項目の内容が同じであることを確認する。

- [x] **Step 3: GIF の全フレームでアカウント ID だけを置換する**

元の全199フレームで同じ置換を行い、他の内容・アニメーションの総再生時間とループを保つ。最終 GIF は幅1280 px、66フレーム、約2.8 MB にして全フレームを再確認する。

### Task 4: README と再撮影手順を更新する

**Files:**
- Create: `docs/images/rolust-demo-en-preview.png`
- Modify: `README.ja.md`
- Modify: `README.md`
- Modify: `CONTRIBUTING.ja.md`
- Modify: `CONTRIBUTING.md`
- Modify: `CHANGELOG.md`
- Modify: `docs/design/deployment-strategy.md`

**Interfaces:**
- Consumes: Task 3 の画像パス。
- Produces: 日英 README の画像表示と、再撮影時のアカウント ID 置換手順。

- [x] **Step 1: 日本語 README のマトリクス編集の説明の近くにロール一覧を載せる**

`README.ja.md` に次の GitHub raw URL と日本語の代替テキストを追加する。

```markdown
![ロール一覧画面で IAM ユーザと IAM ロールの割り当てを編集する](https://raw.githubusercontent.com/kazuki-kudo/rolust/main/docs/images/rolust-roles-en.png)
```

- [x] **Step 2: 日本語 README の申請・差分確認の説明の近くに差分画面とクリック再生プレビューを載せる**

代替テキストを日本語で追加し、差分確認の静止画と GIF の先頭フレームの静止プレビューを表示する。プレビューと「デモを再生」リンクをクリックすると、同じタブで GIF を開く。

- [x] **Step 3: 英語 README を同じ見出し位置・順序・相対パスで更新する**

英語の代替テキストを使い、画像 URL は日本語 README と同じにする。

- [x] **Step 4: メディアの保護値確認手順を CONTRIBUTING の日英両方へ追加する**

ダミーデータ、ブラウザ chrome 等を外すこと、保護値 5 種の確認、依頼者指定の置換値に従うこと、静止画と GIF の全フレームの目視を明記する。

- [x] **Step 5: CHANGELOG の `## 未リリース` に追記する**

利用者が README で画面を確認でき、静止プレビューをクリックすると同じタブでデモ GIF が再生される旨を書く。

### Task 5: 検査と目視確認を完了する

**Files:**
- Verify: `README.ja.md`
- Verify: `README.md`
- Verify: `docs/images/`
- Verify: `.github/scripts/build-release.sh`
- Verify: `.github/scripts/check-release.sh`
- Verify: `.github/scripts/release.test.sh`

**Interfaces:**
- Consumes: Task 2-4 の成果物。
- Produces: Release 配布と README の表示可能性の検証結果。

- [x] **Step 1: Release 回帰テストを実行する**

Run: `bash ./.github/scripts/release.test.sh`

Expected: 全件 PASS。

- [x] **Step 2: 日英 README の見出しとリンクの parity を確認する**

Run: `bash ./.github/scripts/guide-parity.sh`

Expected: 0 を返す。

- [x] **Step 3: tarball に画像・GIFが含まれないことを検査する**

Release ビルドの回帰テストで、PNG/GIFが出力されず、check-release.sh が混入を拒否することを確認する。

Expected: tarball 内に `docs/images/` が無く、合成テストでメディアを注入すると拒否される。

- [x] **Step 4: アカウント ID の置換と他の内容の保持を最終確認する**

実際の 3 ファイルを確認し、全フレームでアカウント ID が置換され、他の表示内容と GIF のタイミング・ループが保たれていることを確かめる。

- [x] **Step 5: 保護値の検査を走らせる**

Run: `bash ./.github/scripts/protected-values-guard.sh`

Expected: 0 を返す。画像の中身は検査できないため、Step 4 の目視確認は別に記録する。

### Review follow-up: incorporating review findings

- [x] ARN の置換行を描き直し、マトリクスの ID を名前の下へ配置する。指定値 `123456789012` を使う。
- [x] README の画像を対応する機能説明の近くへ移し、代替テキストを設計と一致させる。
- [x] CONTRIBUTING の素材確認手順を保護値 5 種に広げ、設計書に今回提供された素材の例外と今後の撮影規則を分けて記す。
- [x] GIF の幅を上限 1280 px に合わせ、全体時間を保ったまま約 2.8 MB へ最適化する。

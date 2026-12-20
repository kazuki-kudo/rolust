# Issue #297: Windows の Git Bash で E2E テストを実行する設計

## 意図

Windows の Git Bash から、WSL を使わずに既存の E2E スモークテストを実行できるようにする。現在の npm script は POSIX のインライン環境変数指定を使っているため、Windows の npm が `cmd.exe` で解釈するとテスト開始前に失敗する。

## 目標

- `npm run test:e2e` を Linux と Windows の Git Bash の両方で実行できるようにする。
- E2E ランナーと匿名利用統計の無効化を維持する。
- Chromium の準備方法と Windows の実行方法を開発者向け手引きに記す。
- Linux の CI 経路を変更しない。

## 非目標・失敗条件

- E2E テストケース、テスト対象の SPA、CI の実行環境を変更しない。
- Windows で Linux 用の OS パッケージを導入する `--with-deps` を要求しない。
- 新しい匿名利用統計の設定経路を導入しない。

## 制約

- 既存の `e2e run` を使用する。
- 追加依存を増やさず、Node.js 24 の標準 API でプラットフォーム差を吸収する。
- 変更は Issue #297 の範囲に限定する。

## アプローチ

### 採用: Node.js の薄いランチャー

Node.js スクリプトで `E2E_TELEMETRY_DISABLED=1` を設定し、`e2e run` を子プロセスとして起動する。Windows では `e2e.cmd`、それ以外では `e2e` を選び、終了コードとシグナルを呼び出し元へ伝える。これにより npm のシェル解釈に依存せず、既存のランナーと CI のコマンドを維持できる。

### 不採用: `cross-env`

実績のある解決策だが、環境変数の設定だけのために本番コードではない依存を追加する。Node.js が既に必須であるため、標準 API の薄いランチャーの方が依存グラフと更新対象を増やさない。

### 不採用: E2E 設定への移動

ランナーの設定ファイルに利用統計の設定を移すと、ランナーが提供する環境変数の契約から外れる可能性がある。既存の設定を変えず、起動境界で環境変数を設定する方が安全である。

## 設計

- `package.json` の `test:e2e` は Node.js ランチャーを起動する。
- ランチャーはリポジトリの `node_modules/.bin` が npm script から PATH に入る前提でローカルの `e2e` CLI を起動する。
- `docs/development.md` は Linux/CI と Windows Git Bash の Chromium 導入コマンドを分け、Windows では WSL を要求しない。
- CI の `.github/workflows/ci.yml` とローカル CI スクリプトの経路は変更しない。

## 正本への反映

- 追加: 本設計書。
- 更新: `docs/development.md` の E2E セットアップ・実行手順。
- 要件・画面・IAM・CI/CD 設計の正本（`docs/design/`）への反映: なし。開発者ローカルの実行方法に限られ、CI の挙動や設計判断を変更しない。

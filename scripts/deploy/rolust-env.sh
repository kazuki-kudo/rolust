#!/usr/bin/env bash
#
# 反映先の環境を名指しして plan・apply する（Issue #313）。
#
# 本番と試用サイトを同じ作業ツリーから反映するので、取り違えると、一方の state に他方の設定を
# 当ててしまう。設定は環境ごとに `.local/env/<環境名>/`（gitignore 済み）に分け、このスクリプトが、
# 期待する環境であることを確かめてから Terraform を呼ぶ。雛形は scripts/deploy/env.example。
set -euo pipefail

usage() {
  cat >&2 <<'USAGE'
使い方: ./scripts/deploy/rolust-env.sh <環境名> <操作>
  plan                          ビルドして plan を取り、照合と plan-guard にかける（反映しない）
  apply [--allow-active-trial]  直前の plan だけを反映し、キャッシュを無効化して動作を確かめる
  verify                        反映せずに、動作だけを確かめる
  output [名前]                 terraform output を表示する
USAGE
  exit 2
}
die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}
mask() { sed -E 's/[0-9]{12}/<ACCOUNT_ID>/g'; }

[[ $# -ge 2 ]] || usage
ENV_NAME=$1
ACTION=$2
shift 2
[[ "$ENV_NAME" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "環境名は、英小文字・数字・ハイフンにする: $ENV_NAME"

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
# Git Bash では、Windows 版の terraform・aws に渡せる形（C:/...）にする。
if command -v cygpath >/dev/null 2>&1; then ROOT=$(cygpath -m "$ROOT"); fi
cd "$ROOT"

ENV_DIR="$ROOT/.local/env/$ENV_NAME"
PLAN_DIR="$ENV_DIR/plan"
PLAN="$PLAN_DIR/tfplan"
PLAN_JSON="$PLAN_DIR/tfplan.json"
META="$PLAN_DIR/meta"

load_environment() {
  local file name
  for file in env backend.hcl terraform.tfvars; do
    [[ -f "$ENV_DIR/$file" ]] || die "$ENV_NAME の設定が無い: .local/env/$ENV_NAME/$file（雛形は scripts/deploy/env.example）"
  done

  # infra/ の変数ファイルは、どの環境の plan でも自動で読み込まれる。別の環境の値が黙って入る。
  for file in infra/terraform.tfvars infra/terraform.tfvars.json infra/*.auto.tfvars infra/*.auto.tfvars.json; do
    [[ ! -e "$file" ]] || die "$file がある。どの環境でも自動で読み込まれるので、.local/env/<環境名>/terraform.tfvars に移す"
  done
  # 同じ理由で、シェルに残った Terraform の変数・引数も受け付けない。
  name=$(compgen -e | grep -E '^TF_(VAR_|CLI_ARGS|WORKSPACE$)' | head -1 || true)
  [[ -z "$name" ]] || die "環境変数 $name が設定されている。設定に混ざるので unset する（TF_VAR_・TF_CLI_ARGS・TF_WORKSPACE は使わない）"

  unset AWS_PROFILE AWS_REGION ROLUST_EXPECTED_ACCOUNT_ID ROLUST_EXPECTED_STATE_KEY \
    ROLUST_EXPECTED_PROJECT_NAME ROLUST_EXPECTED_TRIAL_ENABLED
  # shellcheck disable=SC1091
  source "$ENV_DIR/env"
  for name in AWS_PROFILE AWS_REGION ROLUST_EXPECTED_ACCOUNT_ID ROLUST_EXPECTED_STATE_KEY \
    ROLUST_EXPECTED_PROJECT_NAME ROLUST_EXPECTED_TRIAL_ENABLED; do
    [[ -n "${!name:-}" ]] || die ".local/env/$ENV_NAME/env に $name が無い"
  done
  [[ "$ROLUST_EXPECTED_TRIAL_ENABLED" =~ ^(true|false)$ ]] || die "ROLUST_EXPECTED_TRIAL_ENABLED は true か false にする"

  export TF_DATA_DIR="$ENV_DIR/tfdata"
  export MSYS_NO_PATHCONV=1
}

check_account() {
  local actual
  actual=$(aws sts get-caller-identity --query Account --output text | tr -d '\r') ||
    die "AWS の資格情報を使えない。aws sso login --profile $AWS_PROFILE を実行する"
  [[ "$actual" == "$ROLUST_EXPECTED_ACCOUNT_ID" ]] || die "AWS アカウントが、$ENV_NAME の期待値と違う"
}

backend_value() { sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"([^\"]*)\".*/\1/p" "$ENV_DIR/backend.hcl" | tr -d '\r'; }

init_and_check_state() {
  local log key bucket
  if ! log=$(terraform -chdir=infra init -input=false -reconfigure -lockfile=readonly \
    -backend-config="$ENV_DIR/backend.hcl" 2>&1); then
    printf '%s\n' "$log" | mask | tail -20 >&2
    die "terraform init に失敗した"
  fi
  key=$(jq -r '.backend.config.key' "$TF_DATA_DIR/terraform.tfstate" | tr -d '\r')
  bucket=$(jq -r '.backend.config.bucket' "$TF_DATA_DIR/terraform.tfstate" | tr -d '\r')
  [[ "$key" == "$ROLUST_EXPECTED_STATE_KEY" && "$bucket" == "$(backend_value bucket)" ]] ||
    die "state の場所が、$ENV_NAME の期待値と違う"
}

require_clean_tree() {
  [[ -z "$(git status --porcelain)" ]] || die "コミットしていない変更がある。反映するコードを後から特定できないので、先にコミットする"
}

# コード・ビルド成果物・環境の設定をまとめた指紋。plan の後に変わっていないことを確かめる。
fingerprint() {
  {
    git rev-parse HEAD
    find packages/*/dist infra/.build "$ENV_DIR/env" "$ENV_DIR/backend.hcl" "$ENV_DIR/terraform.tfvars" \
      -type f -print0 2>/dev/null | LC_ALL=C sort -z | xargs -0 sha256sum
  } | sha256sum | cut -d' ' -f1
}

plan_variable() { jq -r --arg n "$1" '.variables[$n].value' "$PLAN_JSON" | tr -d '\r'; }

check_plan_variables() {
  local project trial
  project=$(plan_variable project_name)
  trial=$(plan_variable trial_enabled)
  [[ "$project" == "$ROLUST_EXPECTED_PROJECT_NAME" ]] || die "plan の project_name が、$ENV_NAME の期待値と違う"
  # 本番で有効になると、API がすべて TrialExpired で拒否される（2026-12 に実際に起きた）。
  [[ "$trial" == "$ROLUST_EXPECTED_TRIAL_ENABLED" ]] ||
    die "plan の trial_enabled が $trial で、$ENV_NAME の期待値 $ROLUST_EXPECTED_TRIAL_ENABLED と違う"
}

remove_plan() { rm -rf "$PLAN_DIR"; }

action_plan() {
  [[ $# -eq 0 ]] || usage
  require_clean_tree
  check_account
  remove_plan
  # plan ファイルには API キーの値が入る。途中で止まったときは残さない。
  trap remove_plan EXIT
  (umask 077 && mkdir -p "$PLAN_DIR")

  echo "[$ENV_NAME] ビルド"
  npm run build >"$ENV_DIR/build.log" 2>&1 || die "ビルドに失敗した（.local/env/$ENV_NAME/build.log）"
  init_and_check_state
  echo "[$ENV_NAME] plan"
  terraform -chdir=infra plan -input=false -no-color -var-file="$ENV_DIR/terraform.tfvars" -out="$PLAN" \
    >"$PLAN_DIR/plan.log" 2>&1 || {
    mask <"$PLAN_DIR/plan.log" | tail -30 >&2
    die "terraform plan に失敗した"
  }
  terraform -chdir=infra show -json "$PLAN" >"$PLAN_JSON"
  check_plan_variables
  ./.github/scripts/plan-guard.sh "$PLAN_JSON" 2>&1 | mask || die "plan-guard が止めた。反映しない"
  printf '%s\n%s\n' "$ENV_NAME" "$(fingerprint)" >"$META"
  trap - EXIT

  echo "[$ENV_NAME] 変更点"
  jq -r '.resource_changes[]? | select(.change.actions != ["no-op"] and .change.actions != ["read"])
    | "  \(.change.actions | join("+"))\t\(.address)"' "$PLAN_JSON" | tr -d '\r' | mask
  grep -E '^(Plan:|No changes)' "$PLAN_DIR/plan.log" || true
  git fetch --quiet origin main 2>/dev/null || true
  [[ "$(git rev-parse HEAD)" == "$(git rev-parse --verify --quiet origin/main || true)" ]] ||
    echo "注意: いまのコミットは origin/main と違う"
  echo "内容を確かめてから反映する: ./scripts/deploy/rolust-env.sh $ENV_NAME apply"
}

check_active_trial() { # 試用中の利用者がいないこと。$1 が 1 なら了承済み
  [[ "$ROLUST_EXPECTED_TRIAL_ENABLED" == true ]] || return 0
  local value end
  value=$(aws ssm get-parameter --name "$(plan_variable trial_end_at_parameter_name)" \
    --query Parameter.Value --output text | tr -d '\r') || die "試用の終了日時を読めない"
  [[ "$value" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T ]] && end=$(date -u -d "$value" +%s 2>/dev/null) ||
    die "試用の終了日時が不正"
  if ((end > $(date -u +%s))); then
    [[ "$1" == 1 ]] || die "試用中の利用者がいる（終了は $value）。開いたままの画面が動かなくなりうる。了承して進めるなら --allow-active-trial を付ける"
    echo "[$ENV_NAME] 試用中の利用者がいる（終了は $value）。了承済みとして進める"
  fi
}

action_apply() {
  local allow=0
  if [[ $# -gt 0 ]]; then
    [[ $# -eq 1 && "$1" == --allow-active-trial ]] || usage
    allow=1
  fi
  [[ -f "$PLAN" && -f "$PLAN_JSON" && -f "$META" ]] || die "$ENV_NAME の plan が無い。先に plan を実行する"
  [[ "$(sed -n 1p "$META")" == "$ENV_NAME" ]] || die "この plan は別の環境のもの。plan をやり直す"
  require_clean_tree
  [[ "$(sed -n 2p "$META")" == "$(fingerprint)" ]] || die "plan の後に、コード・成果物・設定が変わった。plan をやり直す"
  check_account
  check_plan_variables
  check_active_trial "$allow"
  init_and_check_state

  # 成功でも失敗でも、この plan はもう使えない。
  trap remove_plan EXIT
  echo "[$ENV_NAME] 反映"
  terraform -chdir=infra apply -input=false -no-color "$PLAN" >"$ENV_DIR/apply.log" 2>&1 || {
    mask <"$ENV_DIR/apply.log" | tail -30 >&2
    die "terraform apply が失敗した。一部だけ反映された可能性がある。plan をやり直して残りを確かめる"
  }
  grep -E '^Apply complete' "$ENV_DIR/apply.log" || true

  local distribution invalidation
  distribution=$(tf_output cloudfront_distribution_id)
  invalidation=$(aws cloudfront create-invalidation --distribution-id "$distribution" --paths '/index.html' \
    --query Invalidation.Id --output text | tr -d '\r')
  aws cloudfront wait invalidation-completed --distribution-id "$distribution" --id "$invalidation"
  echo "[$ENV_NAME] キャッシュを無効化した"
  verify
}

tf_output() { terraform -chdir=infra output -raw "$1" | tr -d '\r'; }

verify() {
  local function="$ROLUST_EXPECTED_PROJECT_NAME-crud" url auth want_page got_page got_api work code
  auth=$(aws lambda get-function-configuration --function-name "$function" \
    --query Environment.Variables.ROLUST_AUTH_MODE --output text | tr -d '\r')
  want_page=401
  [[ "$auth" != cognito ]] || want_page=302
  url=$(tf_output console_url)
  url=${url%/}
  got_page=$(curl -s -m 20 -o /dev/null -w '%{http_code}' "$url/" || true)
  got_api=$(curl -s -m 20 -o /dev/null -w '%{http_code}' "$url/api/me" || true)
  [[ "$got_page" == "$want_page" && "$got_api" == 401 ]] ||
    die "認証なしの応答が想定と違う（画面 $got_page / 期待 $want_page、API $got_api / 期待 401）"
  echo "[$ENV_NAME] 認証なしのアクセスは拒否される（画面 $got_page、API $got_api）"

  # 認証なしの応答は CloudFront で返るので、API が動いているかは分からない。Lambda を直接呼ぶ。
  # 実行者のヘッダーが無いので、権限は none で、何も読み書きしない。
  work="$ENV_DIR/verify"
  mkdir -p "$work"
  printf '{"httpMethod":"GET","path":"/api/me","headers":{}}' >"$work/event.json"
  aws lambda invoke --function-name "$function" --cli-binary-format raw-in-base64-out \
    --payload "file://$work/event.json" --query StatusCode --output text "$work/response.json" >/dev/null
  code=$(jq -r '"\(.statusCode) \(.body | fromjson | .code // "ok")"' "$work/response.json" | tr -d '\r')
  rm -rf "$work"
  case "$code" in
    "200 ok") echo "[$ENV_NAME] API は正常に応答する" ;;
    "403 TrialExpired")
      [[ "$ROLUST_EXPECTED_TRIAL_ENABLED" == true ]] || die "API が TrialExpired で拒否している。trial_enabled を確かめる"
      echo "[$ENV_NAME] API は試用期間外として拒否する（試用中でなければ正常）"
      ;;
    *) die "API の応答が想定と違う: $code" ;;
  esac
  echo "[$ENV_NAME] 動作を確認できた"
}

case "$ACTION" in
  plan | apply)
    load_environment
    "action_$ACTION" "$@"
    ;;
  verify | output)
    load_environment
    check_account
    init_and_check_state
    if [[ "$ACTION" == verify ]]; then
      [[ $# -eq 0 ]] || usage
      verify
    elif [[ $# -eq 0 ]]; then
      terraform -chdir=infra output
    else
      [[ $# -eq 1 ]] || usage
      terraform -chdir=infra output -raw "$1"
    fi
    ;;
  *) usage ;;
esac

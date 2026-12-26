#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

require_env TRIAL_USER_POOL_ID
require_env TRIAL_END_AT_PARAMETER
require_env TRIAL_EXPECTED_ACCOUNT_ID
require_env TRIAL_BASELINE_DIR
require_env TRIAL_STATE_TABLE
require_env TRIAL_CHANGE_REQUEST_TABLE
check_account
acquire_trial_lock
rm -f "$(trial_reset_marker)"

# まず期限を過去にして、API を止める。途中で失敗したときもこの値のまま残る。
aws_trial ssm put-parameter \
  --name "$TRIAL_END_AT_PARAMETER" \
  --type String \
  --value "1970-01-01T00:00:00Z" \
  --overwrite \
  >/dev/null

usernames=$(aws_trial cognito-idp list-users \
  --user-pool-id "$TRIAL_USER_POOL_ID" \
  --filter 'username ^= "trial-"' \
  --query 'Users[].Username' \
  --output text | tr -d '\r' | tr '\t' '\n')
while IFS= read -r username; do
  [[ -z "$username" ]] && continue
  aws_trial cognito-idp admin-delete-user \
    --user-pool-id "$TRIAL_USER_POOL_ID" \
    --username "$username" \
    >/dev/null
done <<<"$usernames"

clear_table() {
  local table=$1
  local start_key=""
  while :; do
    local response
    if [[ -n "$start_key" ]]; then
      response=$(aws_trial dynamodb scan \
        --table-name "$table" \
        --exclusive-start-key "$start_key" \
        --projection-expression 'pk, sk' \
        --output json)
    else
      response=$(aws_trial dynamodb scan \
        --table-name "$table" \
        --projection-expression 'pk, sk' \
        --output json)
    fi

    while IFS= read -r key; do
      [[ -z "$key" ]] && continue
      aws_trial dynamodb delete-item --table-name "$table" --key "$key" >/dev/null
    done < <(jq -c '.Items[] | {pk: .pk, sk: .sk}' <<<"$response" | tr -d '\r')

    start_key=$(jq -c '.LastEvaluatedKey // empty' <<<"$response" | tr -d '\r')
    [[ -n "$start_key" ]] || break
  done
}

clear_assignments() {
  local table=$1
  local start_key=""
  while :; do
    local response
    if [[ -n "$start_key" ]]; then
      response=$(aws_trial dynamodb scan \
        --table-name "$table" \
        --exclusive-start-key "$start_key" \
        --filter-expression 'begins_with(sk, :assignment_prefix)' \
        --expression-attribute-values '{":assignment_prefix":{"S":"ASSIGN#"}}' \
        --projection-expression 'pk, sk' \
        --output json)
    else
      response=$(aws_trial dynamodb scan \
        --table-name "$table" \
        --filter-expression 'begins_with(sk, :assignment_prefix)' \
        --expression-attribute-values '{":assignment_prefix":{"S":"ASSIGN#"}}' \
        --projection-expression 'pk, sk' \
        --output json)
    fi

    while IFS= read -r key; do
      [[ -z "$key" ]] && continue
      aws_trial dynamodb delete-item --table-name "$table" --key "$key" >/dev/null
    done < <(jq -c '.Items[] | {pk: .pk, sk: .sk}' <<<"$response" | tr -d '\r')

    start_key=$(jq -c '.LastEvaluatedKey // empty' <<<"$response" | tr -d '\r')
    [[ -n "$start_key" ]] || break
  done
}

clear_assignments "$TRIAL_STATE_TABLE"
clear_table "$TRIAL_CHANGE_REQUEST_TABLE"

if [[ -n "${TRIAL_ROLE_NAMES:-}" ]]; then
  for role_name in $(split_roles); do
    baseline_file="$TRIAL_BASELINE_DIR/$role_name.json"
    [[ -f "$baseline_file" ]] || die "baseline is missing for IAM role $role_name"
    aws_trial iam update-assume-role-policy \
      --role-name "$role_name" \
      --policy-document "$(baseline_file_uri "$baseline_file")" \
      >/dev/null
  done
fi

# 完了した時刻を終了日時に記録する。create-trial-user.sh は、ここから 24 時間は作成を拒否する。
# ユーザーを削除するまでは新しい ID トークン（有効期間 24 時間）を取得できるので、
# 本来の試用の終了日時ではなく、削除の後の時刻から数える（Issue #307）。
reset_at=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
aws_trial ssm put-parameter \
  --name "$TRIAL_END_AT_PARAMETER" \
  --type String \
  --value "$reset_at" \
  --overwrite \
  >/dev/null

touch "$(trial_reset_marker)"
printf 'trial_site_reset=ok\n'
printf 'next_trial_available_at=%s\n' "$(date -u -d "$reset_at + 24 hours" '+%Y-%m-%dT%H:%M:%SZ')"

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

epoch=$(date -u -d '1970-01-01T00:00:00Z' +%s)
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
  --output text | tr -d '\r')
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

touch "$(trial_reset_marker)"
printf 'trial_site_reset=ok\n'
printf 'reset_epoch=%s\n' "$epoch"

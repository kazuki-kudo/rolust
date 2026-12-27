# rolust Trial Site Operations (Issue #301)

## Purpose and assumptions

This runbook is for the **trial-only environment** deployed in dev3-admin.

- The trial lasts three days from its start.
- Only one trial user may be active at a time.
- Do not start the next trial until the previous ID-token validity window of 24 hours has passed.
- Only trial-specific IAM users and roles are in scope.
- IAM users and roles are reusable fixtures; every role trust policy is reset to deny-all after each trial.
- Cognito, Rolust assignments, and change-request records are reset after each trial.
- CloudWatch Logs are retained for troubleshooting and are not part of the audit reset.
- Production accounts, production roles, and production data are never in scope.

The current rolust implementation has no per-user data namespace. Do not increase the concurrent trial limit.

## Values that must not be committed

Keep the following outside the public repository, in a password manager or the gitignored `.local/` directory:

- AWS account IDs
- AWS profile names
- Cognito user pool IDs
- IAM role names
- The actual trial site URL
- Applicant email addresses
- Cognito temporary passwords

The actual `trial_end_at` value is stored in AWS Systems Manager Parameter Store.

The Cognito invitation email includes the trial site URL from the private Terraform variable `cognito_invite_site_url`. Never put the real URL in the public tfvars example. The invitation also includes the username, temporary password, and a first-login password-change instruction.

## Initial environment setup

Set the following in the Terraform configuration for the trial-only environment:

```hcl
trial_enabled               = true
trial_end_at_parameter_name = "/rolust/trial/end-at"
auth_mode                   = "cognito"
```

Tag only the trial IAM roles with the existing managed-role tag, and configure `allowed_account_ids` to contain only the trial target account. Do not place non-trial managed-tagged roles in the trial account, and do not tag the trial site's own execution roles.

Create 20 fixed trial IAM users and 10 fixed trial IAM roles, and register them in Rolust as the initial state. The initial matrix (Assignments) is empty. Each role starts with a deny-all trust policy: no principal is allowed to call `sts:AssumeRole`. List every role in `TRIAL_ROLE_NAMES`, and store its deny-all policy in `TRIAL_BASELINE_DIR/<role-name>.json`. The reset does not delete IAM users, roles, or their permission policies.

After Terraform is applied, the SSM `trial_end_at` parameter starts with an expired value. The trial-user script updates it to three days after the start time.

Deploy with `./scripts/deploy/rolust-env.sh <environment> plan` and then `apply`. `apply` stops while a trial is in progress. See "反映（メンテナー）" in `docs/development.md` (Japanese) for where the settings live.

## Review an application

1. Review the Forms response.
2. Check the purpose, requested start date, and consent.
3. Confirm that the purpose does not involve production resources.
4. Confirm that the previous trial ended and the environment was reset.
5. Create a user only after approval.

Never use the applicant's email address as the Cognito username.

## Create a trial user

In the operator's Git Bash session, set the required environment variables. Load real values from `.local/` or another private store; do not write them directly in this document.

```bash
export AWS_PROFILE=<operator-profile>
export AWS_REGION=<trial-region>
export TRIAL_EXPECTED_ACCOUNT_ID=<trial-account-id>
export TRIAL_USER_POOL_ID=<trial-user-pool-id>
export TRIAL_END_AT_PARAMETER=/rolust/trial/end-at
export TRIAL_BASELINE_DIR=<private-baseline-directory>
export TRIAL_STATE_TABLE=<trial-state-table>
export TRIAL_CHANGE_REQUEST_TABLE=<trial-change-request-table>
export TRIAL_ROLE_NAMES=<all-reusable-trial-role-names-comma-separated>
```

Run the following command and enter the applicant's email address at the prompt:

```bash
bash scripts/trial-site/create-trial-user.sh
```

The script:

- verifies the target AWS account through STS;
- refuses to start while another trial is active;
- refuses to start until 24 hours have passed since the last reset completed;
- saves baseline IAM trust policies if they are not already saved;
- creates a random Cognito username beginning with `trial-`;
- sends the Cognito invitation email; and
- sets the SSM trial end time to three days after the start.

Store the generated trial ID and end time only in an operator-only record. Do not paste email addresses, passwords, or real AWS values into logs or Issues.

## End a trial and reset the environment

After the end time, or before starting the next trial, run:

```bash
bash scripts/trial-site/reset-trial-site.sh
```

The script:

- moves the SSM trial end time into the past, blocking new API operations;
- deletes Cognito users whose usernames begin with `trial-`;
- clears only Assignment items from the trial state table, preserving the registered users, roles, and pool settings;
- clears the change-request table; these are the Rolust audit and pending-request records;
- applies the saved deny-all trust policy to every role listed in `TRIAL_ROLE_NAMES`;
- does not delete IAM users, IAM roles, permission policies, or CloudWatch Logs;
- records the completion time as the SSM trial end time and creates the reset-success marker only after every step succeeds.

The next trial can start 24 hours after the completion time. The script prints that time as `next_trial_available_at`. The wait is counted from the completion of the reset, not from the trial end time, because new ID tokens can be obtained until the user is deleted. Running the reset again restarts the wait. If you run the reset right after building the environment, the first trial also has to wait 24 hours.

If any step fails, do not start another trial. The marker is not created, so record the failed step, verify the target account and resources, and rerun only after the environment is understood.

## Start the next trial

After a successful reset, reuse the IAM fixtures and the Rolust user/role registrations:

1. After the `next_trial_available_at` time has passed, run `create-trial-user.sh` to create a new Cognito trial user.
2. Sign in as that trial user.
3. Confirm that Rolust lists the initial 20 users and 10 roles.
4. Because every trust policy is deny-all, confirm that there are zero Assignment or matrix entries.

## Forms and messages

The bilingual form fields, consent text, and approval, rejection, start, and end messages are in `docs/operations/trial-site-form.md`. Do not add AWS account IDs, credentials, or passwords to Google Forms or Microsoft Forms.

## Regression check

```bash
bash scripts/trial-site/test.sh
```

This uses a fake AWS CLI and does not connect to a real AWS account. It checks syntax, rejection while another trial is active, the 24-hour wait after a reset, a failed reset, and the basic successful creation path. The `release-artifacts` CI job also runs it.

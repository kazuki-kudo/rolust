# Constraints and known consequences (other)

**English** | [日本語](../limitations.md)

## Sensitive data ends up in the Terraform state

(Corrected by Issue #266 on 2026-11-21: before the correction, this said that the Basic authentication credentials (an SSM SecureString) also end up in the state, and that "this cannot be resolved". The credentials were taken out of Terraform's management, so they no longer end up there. Only the value of the API Gateway API key does.)

`terraform plan` / `refresh` **decrypt and read an SSM SecureString (`aws_ssm_parameter`), and write it to the state in plain text** (it also goes into the plan file of `terraform plan -out`). `ignore_changes` suppresses diffs; it does not stop the value from being recorded in the state.

For this reason, the Basic authentication credentials (`/rolust/basic-auth`) are **kept out of Terraform's management**. Terraform does not create them; you create them with `aws ssm put-parameter` (step "5. Prepare authentication" in [setup.md](setup.md)), so they go into neither the state nor the plan.

**The value of the API Gateway API key (`aws_api_gateway_api_key`) cannot be kept out.** Terraform holds the value to pass it to CloudFront as `x-api-key`, and it goes into the state. What a remote state gives you is encryption and access control; it does not change the fact that the value is in the state.

- Keep the state in S3 (SSE-KMS) (step "2. Decide where to keep the Terraform state" in [setup.md](setup.md)). Restrict access to the bucket.
- The bucket that `infra/bootstrap/` creates has SSE-KMS, versioning enabled, all public access blocked, HTTPS enforced, and `force_destroy = false`. **If you use an existing bucket, check at least that encryption and versioning are enabled.**
- Do not share or commit a local `terraform.tfstate` (it is in `.gitignore`).
- `infra/backend.hcl` contains the account ID, so it is in `.gitignore`. You do not need to share it.
- **The value of the API Gateway API key (`aws_api_gateway_api_key`) goes into the state and into the plan artifact** (because it is the value passed to CloudFront as `x-api-key`). If you run `terraform plan` in CI, keep the retention period of the plan artifact to a minimum. Restrict access to the state as well. To rotate the key, run `terraform apply -replace=aws_api_gateway_api_key.rolust`. Until the CloudFront update finishes, `/api/*` returns 403 for a few minutes.

With `auth_mode = "cognito"`, Rolust holds no secrets. The connection information kept in SSM (`/rolust/auth-cognito`) is only the issuer, the client ID, and the endpoint URLs, which are public information. Terraform does not create the `basic-auth` SSM parameter (SecureString) (Corrected by Issue #266 on 2026-11-21: before the correction, this said that it is created with a placeholder even with `cognito`). With `cognito` you do not need to create it, and it is never read.

S3 access logging is not configured on the state bucket (Trivy `AWS-0089`, severity LOW), because it would need an additional bucket for the logs and increase what `terraform apply` creates. If you want to audit reads of the state, enable CloudTrail data events.

## Other

- **Rolust is intended for switch-role operations through a jump account. It does not support operations using AWS IAM Identity Center (IIC).**
- **Requests have no retention period and no limit on their number**. The request history initially loads the requests created in the last 3 months (and drafts and failed requests regardless of the period). If you change the creation date range, you can also load older requests. When the number reaches about 1,000, paging will be considered separately.
- **Each IAM role can have at most one unapplied (draft / failed) request**. If you leave a failed request as it is, you cannot create a new request for that role. Apply it, or discard it from the request history.
- If you change `basic_auth_parameter_name` from its default, Lambda@Edge cannot have environment variables, so you also need to rewrite `CREDENTIALS_PARAMETER_NAME` in `packages/edge-auth/src/index.ts` to the same value and rebuild.
- The same applies if you change `ip_allowlist_parameter_name` from its default: you need to rewrite `IP_ALLOWLIST_PARAMETER_NAME` in `packages/edge-auth/src/index.ts` to the same value and rebuild.
- The same applies if you change `auth_mode_parameter_name` or `auth_cognito_parameter_name` from their defaults: you need to rewrite `AUTH_MODE_PARAMETER_NAME` and `AUTH_OIDC_PARAMETER_NAME` in `packages/edge-auth/src/index.ts` to the same values and rebuild.
- The SPA bundle includes Cloudscape, so even after compression it is about 290 kB of JS and about 230 kB of CSS. The first load is correspondingly heavy.

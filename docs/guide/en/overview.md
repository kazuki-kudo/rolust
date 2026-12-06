# Rolust overview

**English** | [日本語](../overview.md)

Rolust is a management tool that applies the **trust policies** (`AssumeRolePolicyDocument`) of AWS IAM roles after a request and a review. You edit the assignments between groups of IAM users (user pools) and IAM roles in a matrix, review the diff, and then explicitly tell Rolust to apply. When it applies, principals that Rolust does not manage (service principals, the root of another account, federated identities, and so on) are never removed; they stay as they are.

## What it can do

- **Managing a pool of IAM users**: there is one user pool per deployment. IAM users of several AWS accounts can be mixed in one pool. An IAM role you register is linked to the pool as it is. When you register a role, the IAM users in its trust policy are imported into the pool. Each pool has attribute columns (up to 10), and you can enter values for each IAM user (screen 1. They do not appear in the matrix or in requests). You can register IAM users one at a time, or in bulk by pasting a CSV with attributes (users that are already registered are not changed).
- **Registering IAM roles**: the managed roles are narrowed down by a tag on the role. You can also register roles in another account (for the preparation on the target side, see [cross-account.md](cross-account.md)). You can enter an optional description at registration and edit it from the list row; it is also shown in the column header of the assignment matrix. You can choose a background color for the role from a fixed palette of 8 colors (it is not written to AWS; it is applied to the header of the role's column in the matrix). A role that has no unapplied (draft / failed) request can be unregistered (its assignments are removed with it. The role and its trust policy in AWS do not change).
- **Editing the user × role matrix**: nothing is written to AWS at this point. You can change and save the order of the columns with "Edit order" on the IAM roles screen. The attribute columns of the user pool appear to the right of the row headers of the matrix; clicking a column name collapses it, and the "▾" menu sorts and filters by attribute value.
- **Creating requests and reviewing the diff**: you review the diff of the principals that will be added or removed, and principals that Rolust does not manage are flagged with a warning.
- **Checking trust policies for drift**: only when you press "Check trust policies" on the IAM roles screen, Rolust compares, for every registered role, the applied assignments it recorded with the actual trust policy by reading it, and shows the users that are missing or extra. This check is for noticing that a trust policy was changed from outside Rolust. The result is not saved, and it disappears when you reload the screen. The check itself does not write to AWS and does not create a request.
- **Fixing trust policy drift**: from "Details" of a role with drift, you choose, role by role, which side is correct. "Make IAM match the records (create request)" treats Rolust's records as correct, creates a draft request that restores the trust policy, and you instruct the apply from the diff review. "Make the records match IAM" treats the trust policy as correct and updates Rolust's records (the assignments) (AWS is not modified). The difference is explained in "Fixing trust policy drift" in [managed-roles.md](managed-roles.md).
- **Applying to the trust policy while keeping unmanaged principals**: the result is shown per role, and a failed request can be applied again.
- **Access restriction**: access restriction of the console by Basic authentication or Amazon Cognito, IP address restriction (optional), and blocking the direct URL of API Gateway ([access-control.md](access-control.md)).
- **Display in Japanese and English**: switch at the top right of the screen.

## What it cannot do

| What it cannot do | Reason |
|---|---|
| Checking that IAM users exist | Manual input is the only source of information |
| Creating the roles on the target account side (Reader and Manager) | Rolust does not create them (it does not have `iam:CreateRole`). To operate on roles in another account, create `RolustTrustPolicyReader` and `RolustTrustPolicyManager` on the target side with the bundled CloudFormation template (`cloudformation/target-roles.yaml`) ([cross-account.md](cross-account.md)). A Terraform module and StackSets are not provided |
| Editing permission policies (inline / attached) | Rolust handles only trust policies |
| An approval step (states, approvers) | There is none. A person with the apply permission (`applier`) presses "Apply". The view, create, and apply permissions are separated by Cognito groups (when `auth_mode = "cognito"`. [access-control.md](access-control.md)) |
| An administrator entity | Out of scope for the poc (the name of the person who ran an operation is recorded) |
| Paging, search, virtualization | The policy is not to build for large scale |
| Mobile display | Desktop only (1024px or wider) |

## Architecture

```
CloudFront ──(viewer-request: Lambda@Edge authentication)──┬──▶ S3        SPA (React + Cloudscape)
                                                           └──▶ API GW ──┬──▶ Lambda crud   + iam:ListRoleTags (tag check at registration) / iam:GetRole (import at registration)
                                                                          ├──▶ Lambda diff   + iam:GetRole
                                                                          └──▶ Lambda apply  + iam:UpdateAssumeRolePolicy
```

**Why Lambda is split into 3 functions**: `iam:UpdateAssumeRolePolicy` can become a path to privilege escalation, so it is not given to every Lambda. The only IAM permissions of the crud Lambda, which handles the matrix operations, are reading tags at role registration (`iam:ListRoleTags`) and reading the trust policy at role registration (`iam:GetRole`, only for roles with the managed tag). It has no write permission, so the guarantee that operating the matrix (adding and removing checks) does not write to AWS holds structurally, by the design of the permissions.

## Third-party licenses

The license of Rolust itself is `LICENSE` (Apache License 2.0) at the top of the repository (and at the top of the Release tarball).

The console (SPA) contains third-party software (React, AWS Cloudscape, and so on). The full text of their licenses and NOTICE files is generated as `THIRD-PARTY-NOTICES.txt` in `packages/web/dist/` on every build, and is also included in the Release tarball. In the deployed console, you can read it at `/THIRD-PARTY-NOTICES.txt` (behind the same authentication as the console).

The Lambda bundles (crud, diff, apply, Lambda@Edge) contain no third-party code. `@aws-sdk/*` is externalized and provided by the Lambda runtime.

## Display language

The console can be displayed in Japanese and English.

- **Switching**: press the language name (日本語 / English) at the top right of the screen to choose (with Cognito authentication, it is to the left of "Log out"). Switching changes the text of the screen, the tab title, and the text of the Cloudscape components at the same time.
- **Initial language**: if no choice has been saved, it follows the browser's language (Japanese if the first language is `ja`, English otherwise).
- **Saving the choice**: the chosen language is saved in that browser's localStorage (`rolust.locale`). It is not saved on the server, so you choose per browser and per device.
- **API errors and results**: the text is shown in the chosen language. Error codes (such as `AccessDenied`) do not depend on the language and are shown alongside.

Known limitations:

- The header column name of the bulk registration CSV stays `ユーザ名` even on the English screen (it is an identifier of the data format, and it appears as is in the header row that is prefilled in the first line of the input field, even on the English screen).
- Apply results recorded before display language switching was introduced, and text returned by AWS, are shown in the language in which they were recorded (Japanese or English). Even on the English screen, the text of old records is in Japanese.
- The design documents (`docs/design/`) are in Japanese. Of these guides, only some have an English version; the list is in [README.md](README.md). (Corrected by Issue #283 on 2026-12-06: before the correction, this said that the design documents and these guides are in Japanese.)

# Rolust user guide

**English** | [日本語](../README.md)

These guides are for people who deploy and use Rolust. First check what it can do in the [overview](overview.md), then go on to [setup](setup.md).

`overview.md`, `setup.md`, `access-control.md`, `cross-account.md`, `managed-roles.md`, `limitations.md`, and this guide have English versions (in `en/`. The Japanese versions are the source of truth). The others are Japanese only (Corrected by Issue #283 on 2026-12-06: before the correction, there were 3 files, `setup.md`, `access-control.md`, and `cross-account.md`).

| Document | Contents |
|---|---|
| [overview.md](overview.md) | What it can and cannot do, architecture, display language |
| [setup.md](setup.md) | Prerequisites, and the steps from getting Rolust to checking that it works |
| [access-control.md](access-control.md) | Authentication methods (Basic / Cognito), administrator permissions, IP address restriction, the direct URL of API Gateway |
| [cross-account.md](cross-account.md) | Preparing to manage roles in another account |
| [managed-roles.md](managed-roles.md) | Managed roles (tags, placeholder, registration, fixing drift, removal) |
| [users.md](../users.md) (Japanese) | Limits of the user pool, and the allow list of accounts that can be registered |
| [operations.md](../operations.md) (Japanese) | Updating to a new version, deploying the SPA, uninstalling |
| [limitations.md](limitations.md) | Sensitive data in the Terraform state, and other constraints |

## Constraints and known consequences

> **Status**: proof of concept (poc). Before using it in production, be sure to read the documents in this section.

These are the points you need to judge whether to use it in production. **All of them are intentional design decisions, not bugs.**

- [access-control.md](access-control.md) — Basic authentication is a minimal access restriction; do not hand out the API Gateway endpoint
- [cross-account.md](cross-account.md) — cautions when operating on roles in another account
- [managed-roles.md](managed-roles.md) — the managed roles are decided by a tag; the permissions of whoever can attach tags become the point of control; a trust policy cannot be made empty
- [users.md](../users.md) (Japanese) — there is only one user pool; IAM users already applied to a trust policy cannot be removed
- [limitations.md](limitations.md) — sensitive data ends up in the Terraform state, and other constraints

If you want to take part in development, read `docs/development.md` (Japanese) and `CONTRIBUTING.md` in the repository.

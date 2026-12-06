# Security

**English** | [日本語](SECURITY.ja.md)

Rolust is a tool that rewrites the trust policies of AWS IAM roles. The impact of a vulnerability can reach the permissions of the user's AWS account itself. We are grateful to anyone who reports one.

## Scope

| Target | Handling |
|---|---|
| `main` and the latest Release | We fix it |
| Earlier Releases | We do not fix it (update to the latest Release) |

Rolust is a tool that each user deploys from a single repository into their own AWS account. There is no service operated by the developers. Fixes are therefore published as a new Release, and each user applies it by following the steps in [docs/guide/operations.md](docs/guide/operations.md) (Japanese).

## How to report

**Do not write it in a public issue or PR.** Use GitHub's private vulnerability reporting.

You can write your report in English or Japanese. We reply in the language you wrote in. (Added by Issue #283 on 2026-12-06)

1. Open the **Security** tab of the repository
2. Press **Report a vulnerability**
3. Send it with the information listed in "What to include" below

Anyone can read the issues and PRs of this repository. If the steps to reproduce are written in a public place, they can be exploited before a fix is released.

### What to include

- The impact (what can be done: privilege escalation, rewriting someone else's trust policy, bypassing authentication, and so on)
- The steps to reproduce, and if needed, a minimal reproduction
- The affected version (a Release tag, or a commit on `main`)
- The configuration you think is affected (whether `auth_mode` is `basic` or `cognito`, whether there is an IP allow list, and so on)

### What not to include

Do not include the following real values in the report. They are not needed to explain the impact.

- AWS account IDs, CloudFront DNS names, IP addresses, email addresses
- AWS credentials, Basic authentication credentials, actual ID tokens or refresh tokens

If needed, replace them with forms such as `<ACCOUNT_ID>`, `dXXXXXXXXXXXXX.cloudfront.net`, and `203.0.113.x`. If you are reporting leaked credentials, write "where" and "what kind" they are, not the values themselves.

## Response

- Acknowledgement of receipt: within 7 days
- Assessment of the impact and the plan for a response: within 30 days

Rolust is developed by an individual in the spare time left by their job. This is not a commercial maintenance contract, and responses may take longer than this.

Please hold off on disclosure until a fix is released. After we release a fixed version, we will credit the reporter in the Release notes if they wish (if you do not want to be named, say so). There is no bounty program.

## Out of scope

The following are by design and are not treated as vulnerabilities. The reasons are in [docs/guide/en/access-control.md](docs/guide/en/access-control.md) and [docs/guide/en/limitations.md](docs/guide/en/limitations.md).

- **The IP allow list is fully open by default** — it is a setting that the person who deploys narrows down.
- **Basic authentication has no protection against brute force** — there is no rate limiting or lockout. This is stated in `docs/guide/en/access-control.md`.
- **ID tokens cannot be revoked** — they are judged only by verifying the signature, so they are accepted until they expire, even after signing out.
- **The Terraform state contains sensitive data** — this is stated in `docs/guide/en/limitations.md`.
- **IAM can be changed from outside Rolust** — Rolust does not replace AWS permissions; its role ends at detecting drift.
- **There is no WAF or monitoring** — we decided these are out of scope.

Proposals to change these defaults or policies themselves are welcome. Write them in a public issue.

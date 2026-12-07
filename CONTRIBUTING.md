# Contributing to Rolust

**English** | [日本語](CONTRIBUTING.ja.md)

Contributions to Rolust are welcome. Read this document before you start.

## Workflow

1. **Start from an issue.** Bug reports, feature proposals, and corrections to the documentation start as a GitHub issue. Work proceeds per issue, and the branch name, commit messages, and PR include the issue number. **Vulnerabilities are the only thing you do not write in an issue** — report them through the route in [SECURITY.md](SECURITY.md) (GitHub's private vulnerability reporting). There are issue templates for bug reports and questions. We reply to ordinary bug reports and questions when we notice them. We cannot promise a deadline (the response deadlines in [SECURITY.md](SECURITY.md) are a promise only for vulnerabilities. Added by Issue #252 on 2026-11-04). You can write issues and PRs in English or Japanese. We reply in the language you wrote in (Added by Issue #283 on 2026-12-06).
2. **Create a branch.** Create a short-lived branch from `main`. Do not commit directly to `main`.
3. **Write the tests first.** Application code (`packages/`) is written with TDD. Write a failing test first, confirm that it fails, and then implement. Terraform, CI settings, and documents are checked per changed layer with a mechanical check (`terraform validate`, grep, and so on). The policy is in [docs/development.md](docs/development.md) (Japanese).
4. **Run the checks before opening a PR.** `./.github/scripts/ci-local.sh` runs the same checks as the 7 CI jobs, with the same versions and the same arguments (a version that does not match your local Node appears as `SKIP`). Running a single job and the individual commands are described in [docs/development.md](docs/development.md) (Japanese).
5. **Open a PR.** Write the intent of the change and how you checked it.

## Updating the design source of truth

The requirements, the screen design, and the IAM policy design have their source of truth in `docs/design/`. When a change touches the design, update the source of truth in the same PR as the implementation. The guide is in `docs/design/README.md` (Japanese).

## Updating the changelog (CHANGELOG.md)

A PR that brings a change that affects users (the behavior of features, screens, or the API; Terraform variables or outputs; work needed when updating) adds an entry under `## 未リリース` (unreleased) in `CHANGELOG.md`, in the same PR as the implementation. Changes only to tests, CI, or developer documents are not written there (the list of merged PRs is generated automatically in the Release notes).

- Under `### 変更` (changes), write the change as users see it.
- Add `### 更新時にやること` (what to do when updating) after `### 変更` **only when work is needed in addition to the normal update steps ([docs/guide/operations.md](docs/guide/operations.md) (Japanese))**. Examples: a required variable was added, a value to carry over changed, the roles on the target side (`cloudformation/target-roles.yaml`) changed. Do not write it for a version that needs no such work (a version without this section is read as one that can be updated with the normal steps only).
- It is Japanese only (there is no English translation). If you contribute in English, the maintainer writes the entry. Describe the impact on users in English in your PR (Added by Issue #283 on 2026-12-06).

## Publishing a Release (maintainers)

1. Open and merge a PR that changes the heading `## 未リリース` in `CHANGELOG.md` to `## vX.Y.Z - YYYY-MM-DD`. Above it, leave an empty `## 未リリース` for the next version.
2. Run the checks on the latest `main` (the section "CI が走る時と、Release の前" (when CI runs, and before a Release) in [docs/development.md](docs/development.md) (Japanese)).
3. Tag the latest `main` with `vX.Y.Z` and push the tag. `release.yml` builds and checks the tarball, and creates the Release with the section of `CHANGELOG.md` for that version at the top of the body. A version without that section, or with an empty one, fails the check and no Release is created (except a prerelease, which contains `-`).

## Updating the README

There are two READMEs: English (`README.md`) and Japanese (`README.ja.md`). **The Japanese one is the source of truth**, and the English one is translated from it.

- A PR that changes the README updates both in the same PR. Do not fix only one of them.
- Keep the structure and order of the headings, and the links, one to one. The diagrams (Mermaid) also keep the same structure; only the labels follow the language.
- Keep the README a short introduction. Details go in `docs/guide/`, not in the README.
- `docs/guide/` has its source of truth in Japanese. The guides with an English version are the 7 files `README.md`, `overview.md`, `setup.md`, `access-control.md`, `cross-account.md`, `managed-roles.md`, and `limitations.md`, placed in `docs/guide/en/`. The other guides are Japanese only (there is no English translation. Corrected by Issue #283 on 2026-12-06: before the correction, there were 3 files, `setup.md`, `access-control.md`, and `cross-account.md`).

### README screenshots and GIFs

For new README media, use dummy data only and do not connect to a production environment. Keep browser chrome such as the address bar, developer tools, notifications, and the cursor outside the capture. Before publishing or updating media, inspect each still image in full and every GIF frame for all protected-value categories in [Do not write real values](#do-not-write-real-values); replace real values with safe forms, following any owner-approved substitution for supplied media, and preserve other intentional dummy content. Put the files in `docs/images/` and reference the same GitHub file URLs from both READMEs. Do not include the media in Release tarballs. (Added by Issue #284 on 2026-12-06.)

## Updating the English versions of the guides

A PR that changes any of the guides with an English version (the 7 files above. Corrected by Issue #283 on 2026-12-06: before the correction, the 3 files `setup.md`, `access-control.md`, and `cross-account.md`) fixes the Japanese version first, and updates the file with the same name in `docs/guide/en/` in the same PR. Check with `./.github/scripts/guide-parity.sh` that the sequence of heading levels (the number of `#` in order of appearance) matches the Japanese version (the CI job `release-artifacts` also checks it. `#` lines inside code blocks are not counted as headings). Links to pages that are not translated point to the Japanese version, followed by " (Japanese)".

`CONTRIBUTING.md` and `SECURITY.md` take the same form as the README: the Japanese sources of truth are `CONTRIBUTING.ja.md` and `SECURITY.ja.md`, and the English versions keep the current names. A PR that changes them updates both in the same PR. `guide-parity.sh` also compares each `*.ja.md` at the top of the repository (including the README) with its English version. The issue templates (`.github/ISSUE_TEMPLATE/`) carry English and Japanese side by side in a single file (Added by Issue #283 on 2026-12-06).

## Do not write real values

Do not write AWS account IDs, CloudFront DNS names, home or company IP addresses, company domains, or personal email addresses in code, documents, commit messages, issues, PRs, or comments. Use the following forms in examples.

| Target | Form to write |
|---|---|
| AWS account ID | `<ACCOUNT_ID>`, `111122223333`, `123456789012` |
| CloudFront DNS name | `dXXXXXXXXXXXXX.cloudfront.net` |
| IP address | `203.0.113.x` (the RFC 5737 ranges) |
| Email address | `user@example.com` (`example.com`, `example.org`, `example.net`) |

The check is done by `.github/scripts/protected-values-guard.sh` (it needs gitleaks 8.30.1). After you clone, run the following once to enable the check of commit messages.

```bash
git config core.hooksPath .githooks
```

You can also check the text of an issue or PR before you post it, with `./.github/scripts/protected-values-guard.sh text <file>`.

## Development guide

The directory layout, the commands, the testing policy, and the prerequisites of the integration tests are in [docs/development.md](docs/development.md) (Japanese). The configuration for developing with AI coding agents (Claude Code and GitHub Copilot CLI) is in the section "エージェントの設定" (agent configuration) of the same document.

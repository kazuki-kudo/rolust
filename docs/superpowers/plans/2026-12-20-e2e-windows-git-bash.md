# Windows Git Bash E2E Test Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the existing E2E smoke test runnable from Windows Git Bash without WSL while preserving telemetry opt-out and Linux CI behavior.

**Architecture:** Replace the POSIX-only npm inline environment assignment with a small Node.js launcher. The launcher sets the telemetry environment variable and invokes the existing local `e2e` binary using the Windows `.cmd` shim when needed; the E2E configuration and test cases remain unchanged.

**Tech Stack:** Node.js 24, npm workspaces, `e2e.com`, Markdown documentation.

**Spec:** `docs/superpowers/specs/2026-12-20-e2e-windows-git-bash-design.md`

## Global Constraints

- Keep `E2E_TELEMETRY_DISABLED=1` enabled for every `npm run test:e2e` invocation.
- Use the existing `e2e run` command and do not add a dependency for environment-variable portability.
- Keep Linux/CI Chromium installation with `--with-deps`; document Windows Git Bash installation without it.
- Do not change E2E test cases, `e2e.config.ts`, or the CI workflow.
- Do not add a `CHANGELOG.md` entry because this changes only CI/developer tooling and documentation.

## Review Focus

- Windows command resolution: the launcher must invoke `e2e.cmd`, not a POSIX executable, when `process.platform === "win32"`.
- Exit status propagation: a failing E2E run must make `npm run test:e2e` fail with the child exit status.
- Signal propagation: a terminated child must not be reported as a successful test.
- Telemetry invariant: the child environment must contain `E2E_TELEMETRY_DISABLED=1` even if the caller provides another value.
- Documentation accuracy: Windows must not be told to use WSL or Linux-only `--with-deps`.

---

### Task 1: Add the cross-platform E2E launcher

**Files:**
- Create: `scripts/run-e2e.mjs`
- Modify: `package.json:23`

**Interfaces:**
- Produces a CLI entry point invoked by `npm run test:e2e`; it accepts no project-specific arguments and forwards the fixed `run` argument to the existing `e2e` binary.

- [ ] **Step 1: Implement `scripts/run-e2e.mjs`**

  Set `E2E_TELEMETRY_DISABLED` to `"1"` in a copy of `process.env`. Select `e2e.cmd` on Windows and `e2e` on other platforms. Spawn the command with `["run"]`, inherited stdio, and no shell-specific inline assignment. Exit with the child exit code; if the process ends by signal, exit non-zero.

- [ ] **Step 2: Change the npm script**

  Replace the POSIX-only value in `package.json` with `node scripts/run-e2e.mjs`.

- [ ] **Step 3: Run static and behavior checks**

  Run `node --check scripts/run-e2e.mjs` and a temporary fake `e2e` executable on PATH that records its arguments and environment, verifying it receives `run` and `E2E_TELEMETRY_DISABLED=1`. Also verify a fake non-zero child status is returned by the launcher.

- [ ] **Step 4: Commit**

  ```bash
  git add package.json scripts/run-e2e.mjs
  git commit -m "fix: #297 make E2E launcher cross-platform"
  ```

### Task 2: Document Windows Git Bash setup

**Files:**
- Modify: `docs/development.md:30-37`

**Interfaces:**
- Documents the same `npm run test:e2e` entry point for Linux, CI, and Windows Git Bash.

- [ ] **Step 1: Update the command block**

  Keep the Linux/CI command `npm exec -- e2e-web install chromium --with-deps`, add the Windows Git Bash command `npm exec -- e2e-web install chromium`, and retain `npm run test:e2e` as the execution command.

- [ ] **Step 2: Update the explanatory paragraph**

  State that Linux and CI use `--with-deps`, Windows Git Bash does not use that option because it is for Linux system packages, and Windows Git Bash runs directly without WSL. Preserve the AWS/credential/telemetry statements and Node.js 24.8 minimum.

- [ ] **Step 3: Verify documentation invariants**

  Run a focused text check confirming the obsolete `Windows では WSL 内で実行してください。` sentence is gone, the Windows install command exists without `--with-deps`, and the Linux/CI command remains.

- [ ] **Step 4: Commit**

  ```bash
  git add docs/development.md
  git commit -m "docs: #297 document Windows Git Bash E2E setup"
  ```

### Task 3: Run repository checks

**Files:**
- No additional files.

- [ ] **Step 1: Run the targeted E2E smoke test**

  Run `npm exec -- e2e-web install chromium` on Windows and then `npm run test:e2e`. Confirm the launcher starts the existing E2E suite and the result is reported by npm.

- [ ] **Step 2: Run relevant repository checks**

  Run `npm run lint`, `npm run typecheck`, and the guide/documentation mechanical checks required by the repository for the changed files. Inspect `git diff --check` and `git status --short`.

- [ ] **Step 3: Commit any necessary test-only correction**

  If a check exposes an issue introduced by this change, fix only that issue and rerun the affected check before final review.

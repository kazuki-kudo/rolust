import { chmod, mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { delimiter, join } from "node:path";
import { spawnSync } from "node:child_process";
import { test } from "node:test";
import assert from "node:assert/strict";

const launcher = join(process.cwd(), "scripts", "run-e2e.mjs");

async function createFakeE2e() {
  const directory = await mkdtemp(join(tmpdir(), "rolust-e2e-launcher-"));
  const helper = join(directory, "fake-e2e.mjs");
  const command = join(
    directory,
    process.platform === "win32" ? "e2e.cmd" : "e2e",
  );

  await writeFile(
    helper,
    [
      "import { writeFileSync } from 'node:fs';",
      "writeFileSync(process.env.E2E_TEST_OUTPUT, JSON.stringify({",
      "  args: process.argv.slice(2),",
      "  telemetry: process.env.E2E_TELEMETRY_DISABLED,",
      "}));",
      "process.exit(Number(process.env.E2E_TEST_EXIT));",
      "",
    ].join("\n"),
  );

  if (process.platform === "win32") {
    await writeFile(
      command,
      [
        "@echo off",
        `"%NODE_EXE%" "%~dp0fake-e2e.mjs" %*`,
        "",
      ].join("\r\n"),
    );
  } else {
    await writeFile(
      command,
      [
        "#!/usr/bin/env node",
        `await import(${JSON.stringify(helper)});`,
        "",
      ].join("\n"),
    );
    await chmod(command, 0o755);
  }

  return { command, directory };
}

async function runLauncher(exitCode) {
  const { directory } = await createFakeE2e();
  const output = join(directory, "output.json");
  const pathKey =
    Object.keys(process.env).find((key) => key.toLowerCase() === "path") ??
    "PATH";
  const env = {
    ...process.env,
    [pathKey]: `${directory}${delimiter}${process.env[pathKey] ?? ""}`,
    E2E_TEST_EXIT: String(exitCode),
    E2E_TEST_OUTPUT: output,
    E2E_TELEMETRY_DISABLED: "caller-value",
  };
  if (process.platform === "win32") {
    env.NODE_EXE = process.execPath;
  }

  const result = spawnSync(process.execPath, [launcher], {
    env,
    stdio: "inherit",
  });
  const recorded = JSON.parse(await readFile(output, "utf8"));
  await rm(directory, { recursive: true, force: true });
  return { recorded, result };
}

test("forwards run and forces telemetry opt-out", async () => {
  const { recorded, result } = await runLauncher(0);

  assert.equal(result.status, 0);
  assert.deepEqual(recorded.args, ["run"]);
  assert.equal(recorded.telemetry, "1");
});

test("propagates a failing E2E exit status", async () => {
  const { result } = await runLauncher(7);

  assert.equal(result.status, 7);
});

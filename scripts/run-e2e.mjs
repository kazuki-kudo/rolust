import { spawnSync } from "node:child_process";

const isWindows = process.platform === "win32";
const command = isWindows ? "e2e.cmd" : "e2e";
const executable = isWindows ? process.env.ComSpec ?? "cmd.exe" : command;
const args = isWindows ? ["/d", "/s", "/c", `${command} run`] : ["run"];
const result = spawnSync(executable, args, {
  env: {
    ...process.env,
    E2E_TELEMETRY_DISABLED: "1",
  },
  stdio: "inherit",
});

if (result.error) {
  console.error(`Failed to start ${command}: ${result.error.message}`);
  process.exitCode = 1;
} else if (result.signal) {
  console.error(`${command} terminated by ${result.signal}`);
  process.exitCode = 1;
} else {
  process.exitCode = result.status ?? 1;
}

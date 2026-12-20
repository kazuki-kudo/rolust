import { createServer } from "node:http";
import { fileURLToPath } from "node:url";
import { resolve } from "node:path";

import { createServer as createViteServer } from "vite";

const appPort = Number(process.argv[2]);
if (!Number.isInteger(appPort) || appPort < 1 || appPort > 65535) {
  throw new Error("e2e runner must provide a valid app port");
}

const pool = {
  poolId: "e2e-pool",
  createdAt: "2026-01-01T00:00:00.000Z",
  attributeColumns: [],
};

const responses = new Map([
  ["/api/me", { permission: "view", actor: { name: "e2e-test" }, authMode: "basic" }],
  ["/api/config", { managedTagKey: "rolust:managed", managedTagValue: "true" }],
  ["/api/pool", { pool: { ...pool, users: [], linkedRoleCount: 0 } }],
  ["/api/roles", { roles: [] }],
  ["/api/pool/matrix", { pool, users: [], roles: [], assignments: [], locks: {} }],
  ["/api/change-requests", { changeRequests: [] }],
]);

const apiServer = createServer((request, response) => {
  response.setHeader("Access-Control-Allow-Origin", `http://127.0.0.1:${appPort}`);
  response.setHeader("Access-Control-Allow-Methods", "GET, OPTIONS");
  response.setHeader("Vary", "Origin");

  if (request.method === "OPTIONS") {
    response.writeHead(204).end();
    return;
  }

  const url = new URL(request.url ?? "/", "http://127.0.0.1");
  if (request.method !== "GET" || !responses.has(url.pathname)) {
    response.writeHead(404, { "Content-Type": "application/json" });
    response.end(JSON.stringify({ message: "Unknown E2E API route" }));
    return;
  }

  response.writeHead(200, { "Content-Type": "application/json" });
  response.end(JSON.stringify(responses.get(url.pathname)));
});

function listen(server, port) {
  return new Promise((resolveListen, reject) => {
    const onError = (error) => reject(error);
    server.once("error", onError);
    server.listen(port, "127.0.0.1", () => {
      server.off("error", onError);
      resolveListen(server.address().port);
    });
  });
}

function close(server) {
  return new Promise((resolveClose, reject) => {
    server.close((error) => (error ? reject(error) : resolveClose()));
  });
}

const apiPort = await listen(apiServer, 0);
process.env.VITE_ROLUST_API_BASE_URL = `http://127.0.0.1:${apiPort}/api`;

const webRoot = fileURLToPath(new URL("../packages/web/", import.meta.url));
const vite = await createViteServer({
  configFile: resolve(webRoot, "vite.config.ts"),
  root: webRoot,
  server: { host: "127.0.0.1", port: appPort, strictPort: true },
});

try {
  await vite.listen();
} catch (error) {
  await Promise.all([vite.close(), close(apiServer)]);
  throw error;
}

let stopping;
function shutdown() {
  stopping ??= Promise.all([vite.close(), close(apiServer)]);
  return stopping;
}

process.once("SIGINT", () => void shutdown());
process.once("SIGTERM", () => void shutdown());

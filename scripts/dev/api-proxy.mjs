#!/usr/bin/env node
// Development-only API proxy for the Flutter web dev servers (Codespaces).
//
//   browser -> Flutter dev server :8080/:8081 (/api/ proxy, web_dev_config.yaml)
//           -> this proxy 127.0.0.1:4001  (adds X-Dev-Access-Token)
//           -> API :4000
//
// DEV_ACCESS_TOKEN stays in this server-side process: the Flutter tool and the
// web apps never receive it (scripts/dev/flutter-web.sh removes it from their
// environment). Same role as the admin's Vite proxy (apps/admin-dashboard/vite.config.ts).
//
// Safety:
// - Listens on 127.0.0.1 only and is never forwarded (devcontainer.json:
//   port 4001 "ignore"). Like 5173/8080/8081, it must never be made public:
//   whoever can reach it gets the token's access to the API.
// - Forwards only /api/... and only to a loopback API (the token never
//   leaves the Codespace).
// - Never logs, echoes or returns the token: no request logging, errors
//   report only a code, a client-supplied X-Dev-Access-Token is replaced.
// - Refuses to run with NODE_ENV=production. Node built-ins only.
//
// Started automatically by `npm run dev:customer|vendor`; run it alone with
// `npm run dev:api-proxy`. Settings: DEV_API_PROXY_PORT (default 4001),
// API_PROXY_TARGET (default http://127.0.0.1:4000).
import http from "node:http";

const TOKEN_HEADER = "x-dev-access-token";
const LISTEN_HOST = "127.0.0.1";
const LOOPBACK_HOSTS = new Set(["127.0.0.1", "localhost", "[::1]"]);
// Hop-by-hop headers (RFC 9110 7.6.1) are not forwarded.
const HOP_BY_HOP = new Set([
  "connection", "keep-alive", "proxy-connection", "proxy-authenticate",
  "proxy-authorization", "te", "trailer", "transfer-encoding", "upgrade",
]);

function fail(message) {
  console.error(`[api-proxy] ${message}`);
  process.exit(1);
}

if (process.env.NODE_ENV === "production") fail("refusing to run with NODE_ENV=production");

const listenPort = Number(process.env.DEV_API_PROXY_PORT ?? 4001);
if (!Number.isInteger(listenPort) || listenPort < 1 || listenPort > 65535) fail("invalid DEV_API_PROXY_PORT");

let target;
try {
  target = new URL(process.env.API_PROXY_TARGET ?? "http://127.0.0.1:4000");
} catch {
  fail("API_PROXY_TARGET is not a valid URL");
}
if (target.protocol !== "http:" || !LOOPBACK_HOSTS.has(target.hostname)) {
  fail("API_PROXY_TARGET must be an http:// loopback address (the token must not leave the Codespace)");
}

// Read once, then drop it from this process's environment.
const token = process.env.DEV_ACCESS_TOKEN?.trim() ?? "";
delete process.env.DEV_ACCESS_TOKEN;

function sendJson(res, status, message) {
  const body = JSON.stringify({ status: "error", message });
  res.writeHead(status, { "content-type": "application/json; charset=utf-8", "content-length": Buffer.byteLength(body) });
  res.end(body);
}

function forwardable(headers) {
  const out = {};
  for (const [name, value] of Object.entries(headers)) {
    if (!HOP_BY_HOP.has(name) && name !== TOKEN_HEADER && value !== undefined) out[name] = value;
  }
  return out;
}

const server = http.createServer((req, res) => {
  const url = req.url ?? "/";
  if (!url.startsWith("/api/")) {
    sendJson(res, 404, "Not found");
    return;
  }

  const headers = forwardable(req.headers);
  headers.host = target.host;
  if (token) headers[TOKEN_HEADER] = token;

  const upstream = http.request(
    { hostname: target.hostname.replace(/^\[|\]$/g, ""), port: target.port || 80, method: req.method, path: url, headers },
    (apiRes) => {
      res.writeHead(apiRes.statusCode ?? 502, forwardable(apiRes.headers));
      apiRes.pipe(res);
    },
  );
  upstream.on("error", (err) => {
    console.error(`[api-proxy] API not reachable at ${target.origin} (${err.code ?? "error"})`);
    if (!res.headersSent) sendJson(res, 502, "Development API is not reachable");
    else res.destroy();
  });
  // Client went away before the response finished: stop the upstream request.
  res.on("close", () => {
    if (!res.writableFinished) upstream.destroy();
  });
  req.pipe(upstream);
});

server.on("clientError", (_err, socket) => socket.destroy());
server.on("error", (err) => {
  if (err.code === "EADDRINUSE") {
    console.error(`[api-proxy] port ${listenPort} is already in use (another proxy is probably running)`);
    process.exit(0);
  }
  fail(`server error (${err.code ?? "unknown"})`);
});

server.listen(listenPort, LISTEN_HOST, () => {
  console.log(
    `[api-proxy] http://${LISTEN_HOST}:${listenPort}/api/ -> ${target.origin}/api/ ` +
      `(${token ? "adds X-Dev-Access-Token" : "DEV_ACCESS_TOKEN not set: forwards without it"})`,
  );
});

for (const signal of ["SIGINT", "SIGTERM"]) {
  process.on(signal, () => {
    server.close(() => process.exit(0));
    server.closeAllConnections();
  });
}

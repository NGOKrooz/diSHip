/// Where the app reaches the diSHip API. Values are fixed at build time with
/// `--dart-define`; nothing here is read at runtime from the device.
///
/// No credential is ever part of a Flutter build. In Codespaces the web dev
/// server's `/api/` proxy goes through `scripts/dev/api-proxy.mjs`, which adds
/// the development access token on the server side; installed apps will get a
/// short-lived token at runtime (docs/cloud-development.md#security-model).
library;

/// API base URL, including the version prefix.
///
/// Web (`npm run dev:<app>` in Codespaces): the default same-origin path. The
/// Flutter dev server proxies `/api/` to the API (see `web_dev_config.yaml`).
///
/// Installed apps (APK, iOS): pass the API's HTTPS address, e.g.
/// `--dart-define=API_BASE_URL=https://<codespace>-4000.app.github.dev/api/v1`.
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: '/api/v1',
);

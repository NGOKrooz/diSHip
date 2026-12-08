/// Where the app reaches the diSHip API. Values are fixed at build time with
/// `--dart-define`; nothing here is read at runtime from the device.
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

/// Development-only access token, sent in the [devAccessTokenHeader] header on
/// every API request while the API is exposed for device testing. Empty when
/// not provided. Anything compiled into an app can be extracted from it, so
/// this must never hold a production secret.
const String devAccessToken = String.fromEnvironment('DEV_ACCESS_TOKEN');

/// Header that carries [devAccessToken].
const String devAccessTokenHeader = 'X-Dev-Access-Token';

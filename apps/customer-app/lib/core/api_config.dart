/// Where the app reaches the diSHip API. Values are fixed at build time with
/// `--dart-define`; nothing here is read at runtime from the device.
library;

import 'package:flutter/foundation.dart' show kDebugMode;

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

/// Development-only access token, sent in the [devAccessTokenHeader] header
/// by the **debug** web app served from a private Codespaces port
/// (`npm run dev:<app>`). Empty when not provided.
///
/// Always empty in release and profile builds (APK, iOS, web release): the
/// condition is resolved at compile time, so the value is never compiled into
/// a distributable app, even if `--dart-define=DEV_ACCESS_TOKEN` is passed.
/// Installed apps must obtain any development credential at runtime instead
/// (docs/cloud-development.md#testing-installed-apps-against-the-codespace-api).
const String devAccessToken =
    kDebugMode ? String.fromEnvironment('DEV_ACCESS_TOKEN') : '';

/// Header that carries [devAccessToken].
const String devAccessTokenHeader = 'X-Dev-Access-Token';

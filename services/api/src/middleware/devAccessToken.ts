import { createHash, timingSafeEqual } from "crypto";
import { RequestHandler } from "express";

export const DEV_ACCESS_TOKEN_HEADER = "x-dev-access-token";

function digest(value: string): Buffer {
  return createHash("sha256").update(value).digest();
}

/* Development-only gate (see DEV_ACCESS_TOKEN in config/env.ts). Every request
 * must carry the shared token, except:
 * - GET <basePath>/health, the liveness probe, which reveals nothing;
 * - OPTIONS preflights, which browsers send without custom headers.
 * Comparison is constant-time on fixed-length digests.
 * This is an extra gate in front of the API, not authentication: a valid
 * token must never identify a user or grant any permission. */
export function devAccessTokenGuard(token: string, basePath: string): RequestHandler {
  const expected = digest(token);
  const livenessPaths = new Set([`${basePath}/health`, `${basePath}/health/`]);

  return (req, res, next) => {
    if (req.method === "OPTIONS" || (req.method === "GET" && livenessPaths.has(req.path))) {
      next();
      return;
    }
    const provided = req.get(DEV_ACCESS_TOKEN_HEADER);
    if (provided && timingSafeEqual(digest(provided), expected)) {
      next();
      return;
    }
    res.status(401).json({ status: "error", message: "Missing or invalid development access token" });
  };
}

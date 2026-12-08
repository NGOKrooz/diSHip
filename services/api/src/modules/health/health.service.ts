import { prisma } from "../../config/database";
import { logger } from "../../utils/logger";

// Fail the readiness check quickly when MongoDB is unreachable, instead of
// waiting for the driver's 30 s server-selection timeout.
const DATABASE_CHECK_TIMEOUT_MS = 5000;

export async function checkDatabase(): Promise<"ok" | "error"> {
  let timer: NodeJS.Timeout | undefined;
  try {
    await Promise.race([
      prisma.$runCommandRaw({ ping: 1 }),
      new Promise<never>((_, reject) => {
        timer = setTimeout(
          () => reject(new Error(`no response within ${DATABASE_CHECK_TIMEOUT_MS} ms`)),
          DATABASE_CHECK_TIMEOUT_MS,
        );
      }),
    ]);
    return "ok";
  } catch (err) {
    logger.warn("Database readiness check failed", { reason: summariseDatabaseError(err) });
    return "error";
  } finally {
    clearTimeout(timer);
  }
}

// Prisma errors start with an "Invalid `prisma.x()` invocation:" header; the
// first line after it names the cause (bad URL, unreachable host, auth
// failure). Log only that line, with any user:password@ masked as a safeguard.
function summariseDatabaseError(err: unknown): string {
  const message = err instanceof Error ? err.message : String(err);
  const cause = message
    .split("\n")
    .map((line) => line.trim())
    .find((line) => line !== "" && !line.startsWith("Invalid `prisma"));
  return (cause ?? "unknown error").replace(/\/\/[^\s/@]+@/g, "//<credentials>@").slice(0, 300);
}

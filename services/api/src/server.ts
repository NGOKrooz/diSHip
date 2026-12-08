import { createApp } from "./app";
import { disconnectDatabase } from "./config/database";
import { env } from "./config/env";
import { logger } from "./utils/logger";

const app = createApp();

const server = app.listen(env.port, () => {
  logger.info(`diSHip API listening on port ${env.port}`, {
    basePath: env.apiBasePath,
    env: env.nodeEnv,
  });
});

// Render (and Ctrl+C locally) stop the process with SIGTERM/SIGINT: stop
// accepting requests, then close the MongoDB connection pool cleanly.
function shutdown(signal: NodeJS.Signals): void {
  logger.info(`Received ${signal}, shutting down`);
  server.close(() => {
    disconnectDatabase()
      .catch((err: unknown) => logger.error("Error closing database connection", { err: String(err) }))
      .finally(() => process.exit(0));
  });
  // Do not hang forever on open keep-alive connections.
  setTimeout(() => process.exit(1), 10_000).unref();
}

process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);

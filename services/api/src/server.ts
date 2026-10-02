import { createApp } from "./app";
import { env } from "./config/env";
import { logger } from "./utils/logger";

const app = createApp();

app.listen(env.port, () => {
  logger.info(`gooChop API listening on port ${env.port}`, {
    basePath: env.apiBasePath,
    env: env.nodeEnv,
  });
});

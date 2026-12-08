import cors from "cors";
import express, { Application } from "express";
import helmet from "helmet";
import { env } from "./config/env";
import { devAccessTokenGuard } from "./middleware/devAccessToken";
import { errorHandler } from "./middleware/errorHandler";
import { notFoundHandler } from "./middleware/notFound";
import { v1Router } from "./routes/v1";

export function createApp(): Application {
  const app = express();

  app.use(helmet());
  // Only the configured browser origins (CORS_ORIGINS) may call the API
  // cross-origin. This is browser policy, not authentication.
  app.use(cors({ origin: env.corsOrigins }));
  if (env.devAccessToken) {
    app.use(devAccessTokenGuard(env.devAccessToken, env.apiBasePath));
  }
  app.use(express.json());

  app.use(env.apiBasePath, v1Router);

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}

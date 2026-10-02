import cors from "cors";
import express, { Application } from "express";
import helmet from "helmet";
import { env } from "./config/env";
import { errorHandler } from "./middleware/errorHandler";
import { notFoundHandler } from "./middleware/notFound";
import { v1Router } from "./routes/v1";

export function createApp(): Application {
  const app = express();

  app.use(helmet());
  app.use(cors());
  app.use(express.json());

  app.use(env.apiBasePath, v1Router);

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}

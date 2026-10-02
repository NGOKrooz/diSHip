import { Router } from "express";
import { getLiveness, getReadiness } from "./health.controller";

export const healthRouter = Router();

// GET /api/v1/health - process liveness only
healthRouter.get("/", getLiveness);

// GET /api/v1/health/ready - liveness + dependency connectivity (DB, later Redis)
healthRouter.get("/ready", getReadiness);

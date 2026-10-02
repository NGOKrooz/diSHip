import { Request, Response } from "express";
import { checkDatabase } from "./health.service";

export async function getLiveness(_req: Request, res: Response): Promise<void> {
  res.status(200).json({ status: "ok", service: "goochop-api" });
}

export async function getReadiness(_req: Request, res: Response): Promise<void> {
  const database = await checkDatabase();
  const overall = database === "ok" ? 200 : 503;

  res.status(overall).json({
    status: database === "ok" ? "ok" : "degraded",
    service: "goochop-api",
    dependencies: { database },
  });
}

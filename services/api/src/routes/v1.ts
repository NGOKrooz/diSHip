import { Router } from "express";
import { healthRouter } from "../modules/health/health.routes";

export const v1Router = Router();

v1Router.use("/health", healthRouter);

// Future module routers mount here, e.g.:
// v1Router.use("/auth", authRouter);
// v1Router.use("/users", usersRouter);
// v1Router.use("/vendors", vendorsRouter);
// v1Router.use("/menu", menuRouter);
// v1Router.use("/orders", ordersRouter);
// v1Router.use("/delivery", deliveryRouter);
// v1Router.use("/payments", paymentsRouter);
// v1Router.use("/notifications", notificationsRouter);
// v1Router.use("/reviews", reviewsRouter);

import { PrismaClient } from "@prisma/client";

/* The single Prisma client for the whole API. Every module imports this one
 * instance instead of constructing its own, so the process holds one MongoDB
 * connection pool. Prisma connects lazily on the first query and reads the
 * connection string from DATABASE_URL (see docs/mongodb-atlas.md). */
export const prisma = new PrismaClient();

export async function disconnectDatabase(): Promise<void> {
  await prisma.$disconnect();
}

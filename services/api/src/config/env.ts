import dotenv from "dotenv";

dotenv.config();

function required(name: string, fallback?: string): string {
  const value = process.env[name] ?? fallback;
  if (value === undefined) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
}

// Development-only shared token (header X-Dev-Access-Token). When set, every
// API route except GET <base>/health requires it; this is what protects the
// API while its Codespaces port is public for installed-app testing. CORS is
// not access control. Never valid in production.
function devAccessToken(): string | undefined {
  const value = process.env.DEV_ACCESS_TOKEN?.trim();
  if (!value) return undefined;
  if (process.env.NODE_ENV === "production") {
    throw new Error("DEV_ACCESS_TOKEN must not be set in production");
  }
  if (value.length < 32) {
    throw new Error("DEV_ACCESS_TOKEN must be at least 32 characters (e.g. `openssl rand -hex 32`)");
  }
  return value;
}

// Browser origins allowed to call the API cross-origin, comma-separated.
// Empty by default: the admin dashboard and the Flutter web apps reach the API
// through their dev-server proxies (same origin), and installed apps do not
// use CORS at all.
function corsOrigins(): string[] {
  return (process.env.CORS_ORIGINS ?? "")
    .split(",")
    .map((origin) => origin.trim())
    .filter((origin) => origin !== "");
}

export const env = {
  nodeEnv: process.env.NODE_ENV ?? "development",
  port: Number(process.env.PORT ?? 4000),
  apiBasePath: process.env.API_BASE_PATH ?? "/api/v1",
  apiPublicUrl: process.env.API_PUBLIC_URL,
  devAccessToken: devAccessToken(),
  corsOrigins: corsOrigins(),
  // MongoDB connection string, read by Prisma. Required in production so a
  // misconfigured deploy fails at startup instead of on the first request.
  databaseUrl: process.env.NODE_ENV === "production" ? required("DATABASE_URL") : process.env.DATABASE_URL,
  redisUrl: process.env.REDIS_URL,
  jwtSecret: process.env.NODE_ENV === "production" ? required("JWT_SECRET") : process.env.JWT_SECRET ?? "dev-secret",
  jwtExpiresIn: process.env.JWT_EXPIRES_IN ?? "7d",
  termiiApiKey: process.env.TERMII_API_KEY,
  termiiSenderId: process.env.TERMII_SENDER_ID,
  paystackSecretKey: process.env.PAYSTACK_SECRET_KEY,

  // Integration settings below are configuration-ready only: nothing reads
  // them yet, so they are optional here. Each integration should validate its
  // own settings (via required()) when it is implemented.
  firebase: {
    projectId: process.env.FIREBASE_PROJECT_ID,
    clientEmail: process.env.FIREBASE_CLIENT_EMAIL,
    // Env vars hold the PEM key on one line with escaped "\n" sequences.
    privateKey: process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, "\n"),
  },
  googleMapsServerKey: process.env.GOOGLE_MAPS_SERVER_KEY,
  cloudinary: {
    cloudName: process.env.CLOUDINARY_CLOUD_NAME,
    apiKey: process.env.CLOUDINARY_API_KEY,
    apiSecret: process.env.CLOUDINARY_API_SECRET,
    uploadFolder: process.env.CLOUDINARY_UPLOAD_FOLDER ?? "diship/dev",
  },
};

import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));

export interface ServerConfig {
  port: number;
  host: string;
  nodeEnv: string;
  jwtSecret: string;
  godotBin: string;
  godotProjectDir: string;
  enableGodotVerifier: boolean;
  verifierTimeoutMs: number;
  dbPath: string;
  rateLimitWindowMs: number;
  rateLimitMaxRequests: number;
}

export function loadConfig(overrides: Partial<ServerConfig> = {}): ServerConfig {
  const defaultGodot = process.env.LOCALAPPDATA
    ? path.join(process.env.LOCALAPPDATA, "Godot", "4.7.2", "Godot_v4.7.2-stable_win64_console.exe")
    : "godot";
  const nodeEnv = process.env.NODE_ENV ?? "development";
  const secret = process.env.JUGAAD_JWT_SECRET ?? "dev-only-jugaad-local-secret-change-in-prod";
  if (nodeEnv === "production" && secret.startsWith("dev-only")) {
    throw new Error("JUGAAD_JWT_SECRET must be set explicitly in production.");
  }
  return {
    port: Number(process.env.PORT ?? 8787),
    host: process.env.HOST ?? "127.0.0.1",
    nodeEnv,
    jwtSecret: secret,
    godotBin: process.env.GODOT_BIN ?? defaultGodot,
    godotProjectDir: path.resolve(__dirname, "..", "..", process.env.GODOT_PROJECT_DIR ?? "godot"),
    enableGodotVerifier: (process.env.ENABLE_GODOT_VERIFIER ?? "true") !== "false",
    verifierTimeoutMs: Number(process.env.VERIFIER_TIMEOUT_MS ?? 20000),
    dbPath: process.env.DB_PATH ?? path.resolve(__dirname, "..", "data", "jugaad.sqlite"),
    rateLimitWindowMs: Number(process.env.RATE_LIMIT_WINDOW_MS ?? 60_000),
    rateLimitMaxRequests: Number(process.env.RATE_LIMIT_MAX_REQUESTS ?? 120),
    ...overrides,
  };
}

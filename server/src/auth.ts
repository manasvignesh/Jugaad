import crypto from "node:crypto";

export interface AuthPayload {
  sub: string;
  name: string;
  iat: number;
  exp: number;
}

function b64u(input: string | Buffer): string {
  return Buffer.from(input).toString("base64url");
}

export function signToken(userId: string, displayName: string, secret: string, ttlSeconds = 86400 * 7): string {
  const now = Math.floor(Date.now() / 1000);
  const payload: AuthPayload = { sub: userId, name: displayName, iat: now, exp: now + ttlSeconds };
  const header = b64u(JSON.stringify({ alg: "HS256", typ: "JWT" }));
  const body = b64u(JSON.stringify(payload));
  const sig = crypto.createHmac("sha256", secret).update(`${header}.${body}`).digest("base64url");
  return `${header}.${body}.${sig}`;
}

export function verifyToken(token: string, secret: string): AuthPayload | null {
  if (!token || typeof token !== "string") return null;
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const [header, body, sig] = parts;
  const expected = crypto.createHmac("sha256", secret).update(`${header}.${body}`).digest("base64url");
  const sigBuf = Buffer.from(sig);
  const expBuf = Buffer.from(expected);
  if (sigBuf.length !== expBuf.length || !crypto.timingSafeEqual(sigBuf, expBuf)) {
    return null;
  }
  try {
    const parsed = JSON.parse(Buffer.from(body, "base64url").toString("utf8")) as AuthPayload;
    if (!parsed.sub || typeof parsed.exp !== "number" || parsed.exp < Math.floor(Date.now() / 1000)) {
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

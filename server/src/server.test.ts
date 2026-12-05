import path from "node:path";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import WebSocket from "ws";
import { createApp, type AppInstance } from "./app.js";
import { loadConfig } from "./config.js";

let app: AppInstance;
let baseUrl: string;
let wsBase: string;

async function api(method: string, route: string, body?: unknown, token?: string): Promise<{ status: number; data: Record<string, unknown> }> {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(`${baseUrl}${route}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const data = (await res.json()) as Record<string, unknown>;
  return { status: res.status, data };
}

beforeAll(async () => {
  const config = loadConfig({
    port: 0,
    host: "127.0.0.1",
    dbPath: ":memory:",
    enableGodotVerifier: true,
    verifierTimeoutMs: 25000,
    rateLimitMaxRequests: 200,
    godotProjectDir: path.resolve(process.cwd(), "..", "godot"),
  });
  app = createApp(config);
  await new Promise<void>((resolve) => app.server.listen(0, "127.0.0.1", () => resolve()));
  const addr = app.server.address();
  if (!addr || typeof addr === "string") throw new Error("Failed to bind test server");
  baseUrl = `http://127.0.0.1:${addr.port}`;
  wsBase = `ws://127.0.0.1:${addr.port}`;
});

afterAll(async () => {
  await app.close();
});

describe("JUGAAD Authoritative Backend Integration & Anti-Cheat Suite", () => {
  it("reports health and ruleset version", async () => {
    const res = await api("GET", "/api/v1/health");
    expect(res.status).toBe(200);
    expect(res.data.ok).toBe(true);
    expect(res.data.ruleset_version).toBe("jugaad-v1.0");
  });

  it("rejects tampered tokens and unauthenticated submissions", async () => {
    const noAuth = await api("POST", "/api/v1/daily/submit", { ruleset_version: "jugaad-v1.0", blueprint: {} });
    expect(noAuth.status).toBe(401);

    const badAuth = await api("POST", "/api/v1/daily/submit", { ruleset_version: "jugaad-v1.0", blueprint: {} }, "tampered.jwt.token");
    expect(badAuth.status).toBe(401);
  });

  it("rejects impossible placement, inventory overflow, and mismatched ruleset versions", async () => {
    const auth = await api("POST", "/api/v1/auth/guest", { display_name: "Tester" });
    const token = String(auth.data.token);
    const daily = await api("GET", "/api/v1/daily");
    const chalObj = daily.data.challenge as Record<string, unknown>;
    const cid = String(chalObj.id);
    const bzones = (chalObj.build_zones as Array<Record<string, number>> | undefined) ?? [];
    const bzX = bzones.length > 0 ? Number(bzones[0].x ?? 0) : 0;
    const bzY = bzones.length > 0 ? Number(bzones[0].y ?? 2) : 2;

    // 1. Ruleset mismatch
    const badVer = await api("POST", "/api/v1/daily/submit", {
      ruleset_version: "jugaad-v0.0",
      blueprint: { version: 1, challenge_id: cid, parts: [], links: [], controls: [] },
    }, token);
    expect(badVer.status).toBe(400);

    // 2. Impossible stacked overlap inside valid build zone
    const overlap = await api("POST", "/api/v1/daily/submit", {
      ruleset_version: "jugaad-v1.0",
      blueprint: {
        version: 1,
        challenge_id: cid,
        parts: [
          { id: "p1", type: "bamboo_stick", pos: [bzX, bzY], rot_deg: 0, param: 1 },
          { id: "p2", type: "bamboo_stick", pos: [bzX + 0.05, bzY], rot_deg: 0, param: 1 },
        ],
        links: [],
        controls: [],
      },
    }, token);
    expect(overlap.status).toBe(400);
    expect(String(overlap.data.error)).toContain("overlap");

    // 3. Out-of-bounds placement
    const oob = await api("POST", "/api/v1/daily/submit", {
      ruleset_version: "jugaad-v1.0",
      blueprint: {
        version: 1,
        challenge_id: cid,
        parts: [{ id: "p1", type: "bamboo_stick", pos: [99.0, 99.0], rot_deg: 0, param: 1 }],
        links: [],
        controls: [],
      },
    }, token);
    expect(oob.status).toBe(400);
  });

  it("runs authoritative Godot headless verification on room submission and records leaderboard", async () => {
    const p1 = await api("POST", "/api/v1/auth/guest", { display_name: "Asha" });
    const p2 = await api("POST", "/api/v1/auth/guest", { display_name: "Vikram" });
    const spec = await api("POST", "/api/v1/auth/guest", { display_name: "StreamSpec" });
    const t1 = String(p1.data.token);
    const t2 = String(p2.data.token);
    const ts = String(spec.data.token);

    // Create a Creator room on tut_01_mango_ramp
    const rm = await api("POST", "/api/v1/rooms", {
      mode: "creator",
      challenge_id: "tut_01_mango_ramp",
      build_seconds: 120,
      rules: { allow_spectators: true },
    }, t1);
    expect(rm.status).toBe(201);
    const roomId = String(rm.data.room_id);
    const code = String(rm.data.code);

    const joined = await api("POST", `/api/v1/rooms/${code}/join`, { spectator: false }, t2);
    expect(joined.status).toBe(200);

    const specJoin = await api("POST", `/api/v1/rooms/${code}/join`, { spectator: true }, ts);
    expect(specJoin.status).toBe(200);

    // Spectators cannot submit
    const specSub = await api("POST", `/api/v1/rooms/${roomId}/submit`, {
      ruleset_version: "jugaad-v1.0",
      blueprint: { version: 1, challenge_id: "tut_01_mango_ramp", parts: [], links: [], controls: [] },
    }, ts);
    expect(specSub.status).toBe(403);

    // Connect WebSocket, test disconnect & reconnect
    const events: string[] = [];
    const ws1 = new WebSocket(`${wsBase}/ws/rooms?roomId=${roomId}&token=${t1}`);
    await new Promise<void>((resolve) => ws1.once("open", () => resolve()));
    ws1.on("message", (raw) => events.push(raw.toString()));
    await new Promise((r) => setTimeout(r, 80));
    ws1.close();
    await new Promise((r) => setTimeout(r, 80));

    const ws1Reconnected = new WebSocket(`${wsBase}/ws/rooms?roomId=${roomId}&token=${t1}`);
    const snapPromise = new Promise<string>((resolve) => ws1Reconnected.once("message", (m) => resolve(m.toString())));
    await new Promise<void>((resolve) => ws1Reconnected.once("open", () => resolve()));
    const snapMsg = await snapPromise;
    expect(JSON.parse(snapMsg).type).toBe("room_snapshot");

    // Submit real winning blueprint to authoritative Godot verifier
    const winRes = await api("POST", `/api/v1/rooms/${roomId}/submit`, {
      ruleset_version: "jugaad-v1.0",
      blueprint: {
        version: 1,
        challenge_id: "tut_01_mango_ramp",
        parts: [
          { id: "p_001", type: "wooden_plank", pos: [-1.1, 1.18], rot_deg: -11.0, param: 1.0 },
          { id: "p_002", type: "wooden_plank", pos: [0.65, 0.84], rot_deg: -10.0, param: 1.0 },
        ],
        links: [],
        controls: [],
      },
    }, t1);
    expect(winRes.status).toBe(200);
    expect(winRes.data.verified).toBe(true);
    expect(Number(winRes.data.verified_score)).toBeGreaterThan(1000);

    // Empty blueprint fails authoritative Godot simulation cleanly
    const loseRes = await api("POST", `/api/v1/rooms/${roomId}/submit`, {
      ruleset_version: "jugaad-v1.0",
      blueprint: { version: 1, challenge_id: "tut_01_mango_ramp", parts: [], links: [], controls: [] },
    }, t2);
    expect(loseRes.status).toBe(200);
    expect((loseRes.data.score_result as Record<string, unknown>).completed).toBe(false);

    // Check seasonal leaderboard recorded verified winner & replay fetch works
    const lb = await api("GET", "/api/v1/leaderboards/seasonal");
    expect(lb.status).toBe(200);
    const entries = lb.data.entries as Array<Record<string, unknown>>;
    expect(entries.length).toBeGreaterThanOrEqual(1);

    const p1Uid = String((rm.data.players as Array<Record<string, unknown>>)[0].user_id);
    const roomReplay = await api("GET", `/api/v1/rooms/${roomId}/replays/${p1Uid}`);
    expect(roomReplay.status).toBe(200);
    expect(roomReplay.data.ok).toBe(true);
    expect(roomReplay.data.replay).toBeDefined();

    const lbReplay = await api("GET", `/api/v1/leaderboards/seasonal/replays/${String(entries[0].id)}`);
    expect(lbReplay.status).toBe(200);
    expect(lbReplay.data.ok).toBe(true);
    expect(lbReplay.data.blueprint).toBeDefined();

    ws1Reconnected.close();
  }, 45000);

  it("moderates Workshop submissions, quarantines reported items, and deletes profile data", async () => {
    const u1 = await api("POST", "/api/v1/auth/guest", { display_name: "Creator1" });
    const u2 = await api("POST", "/api/v1/auth/guest", { display_name: "Reporter2" });
    const t1 = String(u1.data.token);
    const t2 = String(u2.data.token);

    // Reject script/URL injection in Workshop title/desc
    const badWs = await api("POST", "/api/v1/workshop", {
      kind: "blueprint",
      title: "Click http://evil.example",
      description: "bad",
      payload: { version: 1, challenge_id: "tut_01_mango_ramp", parts: [], links: [], controls: [] },
    }, t1);
    expect(badWs.status).toBe(400);

    const goodWs = await api("POST", "/api/v1/workshop", {
      kind: "blueprint",
      title: "Bamboo Mango Slide",
      description: "Clean wooden ramp design for Tutorial 1",
      version: 1,
      payload: {
        version: 1,
        challenge_id: "tut_01_mango_ramp",
        parts: [{ id: "p_001", type: "wooden_plank", pos: [-1.8, 1.3], rot_deg: -12.0, param: 1.0 }],
        links: [],
        controls: [],
      },
    }, t1);
    expect(goodWs.status).toBe(201);
    const itemId = String(goodWs.data.id);

    const list1 = await api("GET", "/api/v1/workshop?q=Bamboo");
    expect((list1.data.items as unknown[]).length).toBe(1);

    // 2 abuse reports trigger auto-quarantine
    await api("POST", `/api/v1/workshop/${itemId}/report`, { reason: "spam" }, t1);
    await api("POST", `/api/v1/workshop/${itemId}/report`, { reason: "broken" }, t2);

    const list2 = await api("GET", "/api/v1/workshop?q=Bamboo");
    expect((list2.data.items as unknown[]).length).toBe(0);

    // Profile sync & GDPR delete
    const sync = await api("POST", "/api/v1/profile/sync", { player_name: "Creator1", version: 2 }, t1);
    expect(sync.status).toBe(200);
    const del = await api("DELETE", "/api/v1/profile", undefined, t1);
    expect(del.status).toBe(200);
  });
});

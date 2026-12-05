import crypto from "node:crypto";
import http from "node:http";
import { WebSocketServer, type WebSocket } from "ws";
import { signToken, verifyToken, type AuthPayload } from "./auth.js";
import type { ServerConfig } from "./config.js";
import { openDatabase } from "./db.js";
import { RateLimiter } from "./rate_limit.js";
import {
  getCatalog,
  getDailyChallenge,
  sanitizeAndModerateWorkshopText,
  validateBlueprintSubmission,
  type BlueprintInput,
} from "./validator.js";
import { runAuthoritativeVerification } from "./verifier.js";

export interface AppInstance {
  server: http.Server;
  wss: WebSocketServer;
  close: () => Promise<void>;
}

export function createApp(config: ServerConfig): AppInstance {
  const db = openDatabase(config.dbPath);
  const limiter = new RateLimiter(config.rateLimitWindowMs, config.rateLimitMaxRequests);
  const roomSockets = new Map<string, Set<WebSocket>>();

  const broadcastRoom = (roomId: string, event: Record<string, unknown>) => {
    const clients = roomSockets.get(roomId);
    if (!clients) return;
    const msg = JSON.stringify(event);
    for (const ws of clients) {
      if (ws.readyState === ws.OPEN) ws.send(msg);
    }
  };

  const getRoomSnapshot = (roomId: string) => {
    const room = db.prepare("SELECT * FROM rooms WHERE room_id = ?").get(roomId) as Record<string, unknown> | undefined;
    if (!room) return null;
    const participants = db
      .prepare(
        "SELECT user_id, display_name, role, connected, submitted_at, verified_score, medal, elapsed_s, cost, blueprint_hash FROM room_participants WHERE room_id = ? ORDER BY COALESCE(verified_score, -1) DESC, COALESCE(elapsed_s, 9999) ASC"
      )
      .all(roomId);
    return {
      room_id: room.room_id,
      code: room.code,
      mode: room.mode,
      host_user_id: room.host_user_id,
      challenge_id: room.challenge_id,
      seed: room.seed,
      build_seconds: room.build_seconds,
      phase: room.phase,
      rules: JSON.parse(String(room.rules_json ?? "{}")),
      players: participants,
    };
  };

  const json = (res: http.ServerResponse, status: number, body: Record<string, unknown>) => {
    res.writeHead(status, {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
      "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
    });
    res.end(JSON.stringify(body));
  };

  const readJson = async (req: http.IncomingMessage): Promise<Record<string, unknown>> => {
    const chunks: Buffer[] = [];
    let total = 0;
    for await (const ch of req) {
      const buf = Buffer.from(ch);
      total += buf.length;
      if (total > 128 * 1024) throw new Error("Payload too large");
      chunks.push(buf);
    }
    if (total === 0) return {};
    return JSON.parse(Buffer.concat(chunks).toString("utf8")) as Record<string, unknown>;
  };

  const requireAuth = (req: http.IncomingMessage): AuthPayload | null => {
    const h = req.headers.authorization ?? "";
    if (!h.startsWith("Bearer ")) return null;
    return verifyToken(h.slice(7).trim(), config.jwtSecret);
  };

  const server = http.createServer(async (req, res) => {
    if (req.method === "OPTIONS") {
      res.writeHead(204, {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers": "Content-Type, Authorization",
        "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
      });
      res.end();
      return;
    }

    const ip = req.socket.remoteAddress ?? "local";
    const rl = limiter.check(ip);
    if (!rl.allowed) {
      json(res, 429, { error: "Rate limit exceeded. Please slow down." });
      return;
    }

    const url = new URL(req.url ?? "/", `http://${req.headers.host ?? "127.0.0.1"}`);
    const pathname = url.pathname;
    const method = (req.method ?? "GET").toUpperCase();

    try {
      if (method === "GET" && pathname === "/api/v1/health") {
        const catalog = getCatalog();
        json(res, 200, { ok: true, ruleset_version: catalog.ruleset_version, verifier_enabled: config.enableGodotVerifier });
        return;
      }

      if (method === "POST" && pathname === "/api/v1/auth/guest") {
        const body = await readJson(req);
        const rawName = String(body.display_name ?? "Maker").replace(/[<>]/g, "").trim().slice(0, 24) || "Maker";
        const userId = "usr_" + crypto.randomUUID().slice(0, 12);
        db.prepare("INSERT INTO users (id, display_name, created_at) VALUES (?, ?, ?)").run(userId, rawName, Date.now());
        const token = signToken(userId, rawName, config.jwtSecret);
        json(res, 200, { user_id: userId, display_name: rawName, token });
        return;
      }

      if (method === "GET" && pathname === "/api/v1/daily") {
        const daily = getDailyChallenge();
        json(res, 200, {
          day_key: daily.dayKey,
          seed: daily.seed,
          ruleset_version: getCatalog().ruleset_version,
          challenge: daily.challenge,
        });
        return;
      }

      if (method === "POST" && pathname === "/api/v1/daily/submit") {
        const user = requireAuth(req);
        if (!user) {
          json(res, 401, { error: "Authentication required" });
          return;
        }
        const body = await readJson(req);
        const ruleset = String(body.ruleset_version ?? "");
        const bp = body.blueprint as BlueprintInput;
        const daily = getDailyChallenge();
        const precheck = validateBlueprintSubmission(ruleset, bp, daily.challenge.id, true);
        if (!precheck.ok) {
          json(res, 400, { error: precheck.errors[0] ?? "Invalid blueprint", details: precheck.errors });
          return;
        }
        const ver = await runAuthoritativeVerification(config, ruleset, bp, daily.seed, true);
        if (!ver.ok || !ver.score_result) {
          json(res, 422, { error: ver.error ?? "Authoritative verification failed" });
          return;
        }
        if (!ver.score_result.completed) {
          json(res, 422, { error: "Submission did not complete objective on authoritative server", score_result: ver.score_result });
          return;
        }
        const entryId = crypto.randomUUID();
        db.prepare(
          "INSERT INTO leaderboards (id, scope, day_key, challenge_id, user_id, display_name, score, stars, medal, elapsed_s, cost, blueprint_hash, replay_hash, blueprint_json, replay_json, created_at) VALUES (?, 'daily', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        ).run(
          entryId,
          daily.dayKey,
          daily.challenge.id,
          user.sub,
          user.name,
          ver.score_result.score,
          ver.score_result.stars,
          ver.score_result.medal,
          ver.score_result.elapsed_s,
          ver.score_result.cost,
          ver.blueprint_hash ?? "",
          ver.replay_hash ?? "",
          JSON.stringify(bp),
          JSON.stringify(ver.replay ?? {}),
          Date.now()
        );
        json(res, 200, {
          verified: true,
          verified_score: ver.score_result.score,
          score_result: ver.score_result,
          blueprint_hash: ver.blueprint_hash,
          replay_hash: ver.replay_hash,
        });
        return;
      }

      const lbReplayMatch = pathname.match(/^\/api\/v1\/leaderboards\/([^/]+)\/replays\/([^/]+)$/);
      if (method === "GET" && lbReplayMatch) {
        const scope = decodeURIComponent(lbReplayMatch[1]);
        const entryId = decodeURIComponent(lbReplayMatch[2]);
        const row = db
          .prepare(
            "SELECT id, scope, challenge_id, user_id, display_name, score, stars, medal, elapsed_s, cost, blueprint_json, replay_json, created_at FROM leaderboards WHERE id = ? AND scope = ?"
          )
          .get(entryId, scope) as Record<string, unknown> | undefined;
        if (!row) {
          json(res, 404, { error: "Leaderboard replay not found" });
          return;
        }
        json(res, 200, {
          ok: true,
          id: row.id,
          scope: row.scope,
          challenge_id: row.challenge_id,
          user_id: row.user_id,
          display_name: row.display_name,
          score: row.score,
          stars: row.stars,
          medal: row.medal,
          elapsed_s: row.elapsed_s,
          cost: row.cost,
          blueprint: JSON.parse(String(row.blueprint_json ?? "{}")),
          replay: JSON.parse(String(row.replay_json ?? "{}")),
        });
        return;
      }

      if (method === "GET" && pathname.startsWith("/api/v1/leaderboards/")) {
        const scope = decodeURIComponent(pathname.slice("/api/v1/leaderboards/".length));
        if (scope === "daily") {
          const daily = getDailyChallenge();
          const entries = db
            .prepare(
              "SELECT id, user_id, display_name, challenge_id, score, stars, medal, elapsed_s, cost, blueprint_hash, created_at FROM leaderboards WHERE scope = 'daily' AND day_key = ? ORDER BY score DESC, elapsed_s ASC LIMIT 50"
            )
            .all(daily.dayKey);
          json(res, 200, { scope: "daily", day_key: daily.dayKey, entries });
          return;
        }
        const entries = db
          .prepare(
            "SELECT id, user_id, display_name, challenge_id, score, stars, medal, elapsed_s, cost, blueprint_hash, created_at FROM leaderboards WHERE scope = ? ORDER BY score DESC, elapsed_s ASC LIMIT 50"
          )
          .all(scope);
        json(res, 200, { scope, entries });
        return;
      }

      if (method === "POST" && pathname === "/api/v1/rooms") {
        const user = requireAuth(req);
        if (!user) {
          json(res, 401, { error: "Authentication required" });
          return;
        }
        const body = await readJson(req);
        const mode = String(body.mode ?? "competitive") === "creator" ? "creator" : "competitive";
        const challengeId = String(body.challenge_id ?? "trans_01_mango_river");
        const chal = getCatalog().challenges[challengeId];
        if (!chal) {
          json(res, 400, { error: "Unknown challenge_id" });
          return;
        }
        const buildSeconds = Math.min(600, Math.max(30, Number(body.build_seconds ?? 120)));
        const roomId = "rm_" + crypto.randomUUID().slice(0, 10);
        const code = "JGD" + String(Math.floor(100 + Math.random() * 899));
        const seed = Math.floor(10000 + Math.random() * 90000);
        const rules = typeof body.rules === "object" && body.rules ? body.rules : {};
        db.prepare(
          "INSERT INTO rooms (room_id, code, mode, host_user_id, challenge_id, seed, build_seconds, phase, rules_json, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, 'building', ?, ?)"
        ).run(roomId, code, mode, user.sub, challengeId, seed, buildSeconds, JSON.stringify(rules), Date.now());
        db.prepare("INSERT INTO room_participants (room_id, user_id, display_name, role, connected) VALUES (?, ?, ?, 'player', 1)").run(
          roomId,
          user.sub,
          user.name
        );
        json(res, 201, getRoomSnapshot(roomId)!);
        return;
      }

      const joinMatch = pathname.match(/^\/api\/v1\/rooms\/([^/]+)\/join$/);
      if (method === "POST" && joinMatch) {
        const user = requireAuth(req);
        if (!user) {
          json(res, 401, { error: "Authentication required" });
          return;
        }
        const key = decodeURIComponent(joinMatch[1]);
        const room = db.prepare("SELECT * FROM rooms WHERE room_id = ? OR code = ?").get(key, key.toUpperCase()) as Record<string, unknown> | undefined;
        if (!room) {
          json(res, 404, { error: "Room not found" });
          return;
        }
        const body = await readJson(req);
        const role = body.spectator ? "spectator" : "player";
        const roomId = String(room.room_id);
        db.prepare(
          "INSERT INTO room_participants (room_id, user_id, display_name, role, connected) VALUES (?, ?, ?, ?, 1) ON CONFLICT(room_id, user_id) DO UPDATE SET connected = 1, display_name = excluded.display_name"
        ).run(roomId, user.sub, user.name, role);
        const snap = getRoomSnapshot(roomId)!;
        broadcastRoom(roomId, { type: "room_updated", room: snap });
        json(res, 200, snap);
        return;
      }

      const submitRoomMatch = pathname.match(/^\/api\/v1\/rooms\/([^/]+)\/submit$/);
      if (method === "POST" && submitRoomMatch) {
        const user = requireAuth(req);
        if (!user) {
          json(res, 401, { error: "Authentication required" });
          return;
        }
        const roomId = decodeURIComponent(submitRoomMatch[1]);
        const room = db.prepare("SELECT * FROM rooms WHERE room_id = ?").get(roomId) as Record<string, unknown> | undefined;
        if (!room) {
          json(res, 404, { error: "Room not found" });
          return;
        }
        const participant = db
          .prepare("SELECT role FROM room_participants WHERE room_id = ? AND user_id = ?")
          .get(roomId, user.sub) as { role: string } | undefined;
        if (!participant || participant.role !== "player") {
          json(res, 403, { error: "Spectators or non-members cannot submit match entries" });
          return;
        }
        const body = await readJson(req);
        const ruleset = String(body.ruleset_version ?? "");
        const bp = body.blueprint as BlueprintInput;
        const precheck = validateBlueprintSubmission(ruleset, bp, String(room.challenge_id), true);
        if (!precheck.ok) {
          json(res, 400, { error: precheck.errors[0] ?? "Invalid blueprint", details: precheck.errors });
          return;
        }
        const ver = await runAuthoritativeVerification(config, ruleset, bp, Number(room.seed), true);
        if (!ver.ok || !ver.score_result) {
          json(res, 422, { error: ver.error ?? "Authoritative simulation error" });
          return;
        }
        db.prepare(
          "UPDATE room_participants SET submitted_at = ?, verified_score = ?, medal = ?, elapsed_s = ?, cost = ?, blueprint_hash = ?, replay_json = ? WHERE room_id = ? AND user_id = ?"
        ).run(
          Date.now(),
          ver.score_result.score,
          ver.score_result.medal,
          ver.score_result.elapsed_s,
          ver.score_result.cost,
          ver.blueprint_hash ?? "",
          JSON.stringify(ver.replay ?? {}),
          roomId,
          user.sub
        );
        if (ver.score_result.completed) {
          db.prepare(
            "INSERT INTO leaderboards (id, scope, day_key, challenge_id, user_id, display_name, score, stars, medal, elapsed_s, cost, blueprint_hash, replay_hash, blueprint_json, replay_json, created_at) VALUES (?, 'seasonal', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
          ).run(
            crypto.randomUUID(),
            "season_1",
            String(room.challenge_id),
            user.sub,
            user.name,
            ver.score_result.score,
            ver.score_result.stars,
            ver.score_result.medal,
            ver.score_result.elapsed_s,
            ver.score_result.cost,
            ver.blueprint_hash ?? "",
            ver.replay_hash ?? "",
            JSON.stringify(bp),
            JSON.stringify(ver.replay ?? {}),
            Date.now()
          );
        }
        const snap = getRoomSnapshot(roomId)!;
        broadcastRoom(roomId, { type: "submission_verified", user_id: user.sub, score_result: ver.score_result, room: snap });
        json(res, 200, { verified: true, verified_score: ver.score_result.score, score_result: ver.score_result, room: snap });
        return;
      }

      const roomReplayMatch = pathname.match(/^\/api\/v1\/rooms\/([^/]+)\/replays\/([^/]+)$/);
      if (method === "GET" && roomReplayMatch) {
        const roomId = decodeURIComponent(roomReplayMatch[1]);
        const targetUid = decodeURIComponent(roomReplayMatch[2]);
        const room = db.prepare("SELECT challenge_id, seed FROM rooms WHERE room_id = ?").get(roomId) as Record<string, unknown> | undefined;
        if (!room) {
          json(res, 404, { error: "Room not found" });
          return;
        }
        const part = db
          .prepare(
            "SELECT user_id, display_name, verified_score, medal, elapsed_s, cost, blueprint_hash, replay_json FROM room_participants WHERE room_id = ? AND user_id = ?"
          )
          .get(roomId, targetUid) as Record<string, unknown> | undefined;
        if (!part || !part.replay_json) {
          json(res, 404, { error: "Submitted replay not found for participant" });
          return;
        }
        json(res, 200, {
          ok: true,
          room_id: roomId,
          challenge_id: room.challenge_id,
          seed: room.seed,
          user_id: part.user_id,
          display_name: part.display_name,
          verified_score: part.verified_score,
          medal: part.medal,
          elapsed_s: part.elapsed_s,
          cost: part.cost,
          blueprint_hash: part.blueprint_hash,
          replay: JSON.parse(String(part.replay_json)),
        });
        return;
      }

      const roomGetMatch = pathname.match(/^\/api\/v1\/rooms\/([^/]+)$/);
      if (method === "GET" && roomGetMatch) {
        const roomId = decodeURIComponent(roomGetMatch[1]);
        const snap = getRoomSnapshot(roomId);
        if (!snap) {
          json(res, 404, { error: "Room not found" });
          return;
        }
        json(res, 200, snap);
        return;
      }

      if (method === "GET" && pathname === "/api/v1/workshop") {
        const q = `%${(url.searchParams.get("q") ?? "").trim()}%`;
        const rows = db
          .prepare(
            "SELECT id, kind, title, description, author_id, author_name, version, payload_json, created_at FROM workshop_items WHERE moderation_status = 'approved' AND (title LIKE ? OR description LIKE ?) ORDER BY created_at DESC LIMIT 40"
          )
          .all(q, q) as Array<Record<string, unknown>>;
        json(res, 200, {
          items: rows.map((r) => ({
            id: r.id,
            kind: r.kind,
            title: r.title,
            description: r.description,
            author_id: r.author_id,
            author_name: r.author_name,
            version: r.version,
            payload: JSON.parse(String(r.payload_json)),
            created_at: r.created_at,
          })),
        });
        return;
      }

      if (method === "POST" && pathname === "/api/v1/workshop") {
        const user = requireAuth(req);
        if (!user) {
          json(res, 401, { error: "Authentication required" });
          return;
        }
        const body = await readJson(req);
        const mod = sanitizeAndModerateWorkshopText(String(body.title ?? ""), String(body.description ?? ""));
        if (!mod.ok) {
          json(res, 400, { error: mod.reason ?? "Content rejected by moderation filter" });
          return;
        }
        const kind = String(body.kind ?? "blueprint") === "challenge" ? "challenge" : "blueprint";
        const payload = body.payload as BlueprintInput;
        if (kind === "blueprint") {
          const check = validateBlueprintSubmission(getCatalog().ruleset_version, payload, undefined, false);
          if (!check.ok) {
            json(res, 400, { error: check.errors[0] ?? "Invalid blueprint payload" });
            return;
          }
        }
        const itemId = "ws_" + crypto.randomUUID().slice(0, 10);
        const ver = Math.max(1, Number(body.version ?? 1));
        db.prepare(
          "INSERT INTO workshop_items (id, kind, title, description, author_id, author_name, version, payload_json, moderation_status, report_count, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'approved', 0, ?)"
        ).run(itemId, kind, mod.title, mod.description, user.sub, user.name, ver, JSON.stringify(payload), Date.now());
        json(res, 201, { id: itemId, title: mod.title, version: ver, moderation_status: "approved" });
        return;
      }

      const repMatch = pathname.match(/^\/api\/v1\/workshop\/([^/]+)\/report$/);
      if (method === "POST" && repMatch) {
        const user = requireAuth(req);
        if (!user) {
          json(res, 401, { error: "Authentication required" });
          return;
        }
        const itemId = decodeURIComponent(repMatch[1]);
        const body = await readJson(req);
        const reason = String(body.reason ?? "flagged").slice(0, 120);
        db.prepare("INSERT INTO workshop_reports (id, item_id, reporter_id, reason, created_at) VALUES (?, ?, ?, ?, ?)").run(
          crypto.randomUUID(),
          itemId,
          user.sub,
          reason,
          Date.now()
        );
        db.prepare("UPDATE workshop_items SET report_count = report_count + 1 WHERE id = ?").run(itemId);
        // Auto-quarantine items exceeding 2 reports until reviewed
        db.prepare("UPDATE workshop_items SET moderation_status = 'quarantined' WHERE id = ? AND report_count >= 2").run(itemId);
        json(res, 200, { ok: true, reported: true });
        return;
      }

      if (method === "POST" && pathname === "/api/v1/profile/sync") {
        const user = requireAuth(req);
        if (!user) {
          json(res, 401, { error: "Authentication required" });
          return;
        }
        const body = await readJson(req);
        db.prepare(
          "INSERT INTO profile_sync (user_id, profile_json, updated_at) VALUES (?, ?, ?) ON CONFLICT(user_id) DO UPDATE SET profile_json = excluded.profile_json, updated_at = excluded.updated_at"
        ).run(user.sub, JSON.stringify(body), Date.now());
        json(res, 200, { ok: true, synced_at: Date.now() });
        return;
      }

      if (method === "DELETE" && pathname === "/api/v1/profile") {
        const user = requireAuth(req);
        if (!user) {
          json(res, 401, { error: "Authentication required" });
          return;
        }
        db.prepare("DELETE FROM profile_sync WHERE user_id = ?").run(user.sub);
        db.prepare("DELETE FROM leaderboards WHERE user_id = ?").run(user.sub);
        db.prepare("UPDATE users SET deleted_at = ? WHERE id = ?").run(Date.now(), user.sub);
        json(res, 200, { ok: true, deleted: true });
        return;
      }

      json(res, 404, { error: "Route not found" });
    } catch (err) {
      json(res, 400, { error: err instanceof Error ? err.message : "Bad request" });
    }
  });

  const wss = new WebSocketServer({ noServer: true });

  server.on("upgrade", (req, socket, head) => {
    const url = new URL(req.url ?? "/", `http://${req.headers.host ?? "127.0.0.1"}`);
    if (url.pathname !== "/ws/rooms") {
      socket.destroy();
      return;
    }
    const roomId = url.searchParams.get("roomId") ?? "";
    const token = url.searchParams.get("token") ?? "";
    const user = verifyToken(token, config.jwtSecret);
    if (!roomId || !user) {
      socket.destroy();
      return;
    }
    wss.handleUpgrade(req, socket, head, (ws) => {
      let set = roomSockets.get(roomId);
      if (!set) {
        set = new Set();
        roomSockets.set(roomId, set);
      }
      set.add(ws);
      db.prepare("UPDATE room_participants SET connected = 1 WHERE room_id = ? AND user_id = ?").run(roomId, user.sub);
      const snap = getRoomSnapshot(roomId);
      if (snap) {
        ws.send(JSON.stringify({ type: "room_snapshot", room: snap }));
        broadcastRoom(roomId, { type: "player_connected", user_id: user.sub, room: snap });
      }
      ws.on("close", () => {
        set?.delete(ws);
        db.prepare("UPDATE room_participants SET connected = 0 WHERE room_id = ? AND user_id = ?").run(roomId, user.sub);
        const after = getRoomSnapshot(roomId);
        if (after) broadcastRoom(roomId, { type: "player_disconnected", user_id: user.sub, room: after });
      });
    });
  });

  return {
    server,
    wss,
    close: async () => {
      for (const clients of roomSockets.values()) {
        for (const ws of clients) ws.close();
      }
      await new Promise<void>((resolve) => wss.close(() => resolve()));
      await new Promise<void>((resolve) => server.close(() => resolve()));
      db.close();
    },
  };
}

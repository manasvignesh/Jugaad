# JUGAAD Authoritative Backend (`server/`)

Lightweight Node.js 22 + TypeScript + SQLite (`node:sqlite`) + WebSocket (`ws`) backend that validates construction blueprints and dispatches **`godot --headless`** to verify Daily Jugaad, Competitive 1v1/Group matches, Creator Rooms, and Community Workshop submissions.

---

## Local Setup

```powershell
cd server
Copy-Item .env.example .env
# Edit .env: set GODOT_BIN to your Godot 4.7.2 console binary if not on PATH
npm ci
npm run build
npm test
npm start
```

Server defaults to `http://127.0.0.1:8787` (WebSockets at `ws://127.0.0.1:8787/ws/rooms`).

---

## API Overview (`/api/v1`)
- `GET /api/v1/health` — Liveness & ruleset version check
- `POST /api/v1/auth/guest` — Issues HMAC-SHA256 bearer token for display name
- `GET /api/v1/daily` — Returns today's standardized Daily Jugaad challenge & seed
- `POST /api/v1/daily/submit` — Validates & runs authoritative Godot verification; records leaderboard
- `GET /api/v1/leaderboards/:scope` — Returns verified `daily` or `seasonal` rankings
- `POST /api/v1/rooms` / `POST /api/v1/rooms/:code/join` / `GET /api/v1/rooms/:id` — Competitive & Creator Rooms (supports `spectator: true`)
- `POST /api/v1/rooms/:id/submit` — Authoritative Godot physics scoring & WebSocket broadcast
- `GET /api/v1/workshop` / `POST /api/v1/workshop` / `POST /api/v1/workshop/:id/report` — Moderated Community Workshop with auto-quarantine
- `POST /api/v1/profile/sync` / `DELETE /api/v1/profile` — Optional profile backup & deletion
- `WS /ws/rooms?roomId=...&token=...` — Real-time room snapshots, disconnect/reconnect state, and verified match broadcasts

---

## Production Deployment (Docker / Cloud Run / VM)

1. Build and run with `server/Dockerfile` from the repository root (`Jugaad/`):
   ```bash
   docker build -f server/Dockerfile -t jugaad-server .
   docker run -p 8787:8787 \
     -e NODE_ENV=production \
     -e JUGAAD_JWT_SECRET="$(openssl rand -hex 32)" \
     -v jugaad_data:/app/server/data \
     jugaad-server
   ```
2. Terminate TLS (HTTPS/WSS) in front of port `8787` via Nginx, Caddy, Cloudflare, or Cloud Run.
3. Never use the development fallback `JUGAAD_JWT_SECRET` in production; `config.ts` refuses to start in `NODE_ENV=production` if left unset.

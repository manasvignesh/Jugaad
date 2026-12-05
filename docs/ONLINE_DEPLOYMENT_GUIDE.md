# Online Deployment Guide — JUGAAD: Make It Work

This guide covers deploying the authoritative multiplayer, daily challenge, and workshop backend (`server/`).

---

## 1. Architecture & Resource Sizing

- **Runtime:** Node.js + TypeScript (`server/dist/index.js`) with built-in SQLite persistence and WebSocket room sync.
- **Authoritative Physics Verification:** `server/src/verifier.ts` spawns headless Godot (`verify_submission.gd`) to re-simulate submitted blueprints against `server/dist/generated_catalog.json`.
  - Concurrency cap: `MAX_CONCURRENT_VERIFIERS = 3` (`server/src/verifier.ts`), keeping peak CPU/RAM bounded during burst submissions.
- **Recommended VPS Tier (\$5–\$12/mo):**
  - 1–2 vCPU, 2 GB RAM, 20+ GB SSD (Ubuntu 24.04 LTS), sufficient for SQLite + up to 3 concurrent headless Godot 4.7.2 instances.
  - Install the Linux headless Godot 4.7.2 binary on the server and point `GODOT_BIN` to it.

---

## 2. Build & Run Steps

1. Re-export the challenge/component catalog whenever challenges or components change:
   ```bash
   godot --headless --path godot --script res://scripts/headless/export_catalog_json.gd
   ```
2. Build and test the backend:
   ```bash
   cd server
   npm ci
   npm run build
   npm test
   ```
3. Run behind a reverse proxy (Caddy or Nginx) with automatic Let's Encrypt HTTPS/WSS TLS termination on your public domain, and configure `systemd` to keep `node dist/index.js` running across reboots.

---

## 3. Remaining External Blockers Before Public Launch

- **Google Play Console & Upload Key:** Generate a private Play App Signing upload keystore (`jugaad-upload.jks`), complete Data Safety + IARC Content Rating forms, and upload `build/android/jugaad-release.aab` to Internal Testing.
- **Public Domain & HTTPS:** Provision a production domain, configure HTTPS/WSS reverse proxy for the backend, and host `docs/PRIVACY_POLICY.md` at a public HTTPS URL.
- **Physical Device / Pre-Launch Testing:** Run Google Play Pre-Launch Report or physical device testing on target low-end Android hardware (`2 GB RAM` class).

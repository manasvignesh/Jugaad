# Privacy Policy Draft — JUGAAD: Make It Work

**Effective Date:** 2026-12-05  
**Developer Contact:** https://github.com/manasvignesh/Jugaad/issues

This Privacy Policy describes how **JUGAAD — Make It Work** handles player data across offline and optional online modes.

---

## 1. Offline-First Principle
- You can play the full 42-challenge Campaign, Free Sandbox, and local Invention Collection **without creating an account or connecting to the internet**.
- Local progress, settings, saved inventions, and replays are stored strictly on your device inside the app's private storage directory (`user://`).
- Enable **Strict Offline Mode** at any time in **Privacy & Account Controls** to block all outbound network requests.

---

## 2. Optional Online Features (What We Collect & Why)
When you choose to use **Daily Jugaad**, **Competitive Jugaad**, **Creator Rooms**, **Community Workshop**, or **Cloud Profile Sync**, the app connects to the configured game backend and stores only the minimum data necessary to operate those features:

| Data Category | Stored Where | Purpose | Retention / Deletion |
|---|---|---|---|
| Guest / Display Name & Pseudonymous User ID | Client (`user://save_profile.json`) + Server SQLite (`users`) | Identify your room participant entry, leaderboard rank, and workshop authorship | Deleted on **Reset Local & Cloud Account Data** (`DELETE /api/v1/profile`) |
| Submitted Invention Blueprints & Control Timelines | Server SQLite (`leaderboards`, `room_participants`, `workshop_items`) | Authoritative server physics verification, replay playback, and anti-cheat | Deleted on account deletion (publicly shared Workshop items can be reported/removed) |
| Transient IP Address (In-Memory Only) | Server memory (`RateLimiter`) | Short-window anti-abuse rate limiting (`60s` sliding window) | Never persisted to disk; expires automatically after 60 seconds |
| Optional Cloud Profile Backup | Server SQLite (`profile_sync`) | Sync campaign unlocks/medals when explicitly requested | Deleted immediately on `DELETE /api/v1/profile` |

---

## 3. What We Do NOT Collect
- **No** precise or coarse location data.
- **No** camera, microphone, contacts, SMS, or external file-system access.
- **No** third-party advertising SDKs, behavioral ad tracking IDs, or cross-app tracking.
- **No** real-money lootboxes, gambling telemetry, or dark-pattern engagement profiling.

---

## 4. Children & Family Safety
- Community Workshop text inputs undergo automated sanitization and abuse filtering, and every item supports instant player reporting and automatic quarantine review.
- Parents or younger players can enable **Strict Offline Mode** inside Privacy & Account Controls to disable all multiplayer and user-generated Workshop access cleanly.

---

## 5. User Rights & Data Deletion
Inside **Main Menu → Privacy & Account Controls**, players can:
1. Toggle **Strict Offline Mode** on/off.
2. Delete both local saved data and server-side profile/leaderboard records in one tap (`DELETE /api/v1/profile`).

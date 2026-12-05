import fs from "node:fs";
import path from "node:path";
import { DatabaseSync } from "node:sqlite";

export function openDatabase(dbPath: string): DatabaseSync {
  if (dbPath !== ":memory:") {
    fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  }
  const db = new DatabaseSync(dbPath);
  db.exec(`
    PRAGMA journal_mode = WAL;
    CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      display_name TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      deleted_at INTEGER
    );
    CREATE TABLE IF NOT EXISTS leaderboards (
      id TEXT PRIMARY KEY,
      scope TEXT NOT NULL,
      day_key TEXT NOT NULL,
      challenge_id TEXT NOT NULL,
      user_id TEXT NOT NULL,
      display_name TEXT NOT NULL,
      score INTEGER NOT NULL,
      stars INTEGER NOT NULL,
      medal TEXT NOT NULL,
      elapsed_s REAL NOT NULL,
      cost INTEGER NOT NULL,
      blueprint_hash TEXT NOT NULL,
      replay_hash TEXT NOT NULL,
      blueprint_json TEXT NOT NULL,
      replay_json TEXT NOT NULL,
      created_at INTEGER NOT NULL
    );
    CREATE INDEX IF NOT EXISTS idx_lb_scope_score ON leaderboards(scope, day_key, score DESC, elapsed_s ASC);
    CREATE TABLE IF NOT EXISTS rooms (
      room_id TEXT PRIMARY KEY,
      code TEXT UNIQUE NOT NULL,
      mode TEXT NOT NULL,
      host_user_id TEXT NOT NULL,
      challenge_id TEXT NOT NULL,
      seed INTEGER NOT NULL,
      build_seconds INTEGER NOT NULL,
      phase TEXT NOT NULL,
      rules_json TEXT NOT NULL,
      created_at INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS room_participants (
      room_id TEXT NOT NULL,
      user_id TEXT NOT NULL,
      display_name TEXT NOT NULL,
      role TEXT NOT NULL,
      connected INTEGER NOT NULL DEFAULT 1,
      submitted_at INTEGER,
      verified_score INTEGER,
      medal TEXT,
      elapsed_s REAL,
      cost INTEGER,
      blueprint_hash TEXT,
      replay_json TEXT,
      PRIMARY KEY (room_id, user_id)
    );
    CREATE TABLE IF NOT EXISTS workshop_items (
      id TEXT PRIMARY KEY,
      kind TEXT NOT NULL,
      title TEXT NOT NULL,
      description TEXT NOT NULL,
      author_id TEXT NOT NULL,
      author_name TEXT NOT NULL,
      version INTEGER NOT NULL,
      payload_json TEXT NOT NULL,
      moderation_status TEXT NOT NULL DEFAULT 'approved',
      report_count INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS workshop_reports (
      id TEXT PRIMARY KEY,
      item_id TEXT NOT NULL,
      reporter_id TEXT NOT NULL,
      reason TEXT NOT NULL,
      created_at INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS profile_sync (
      user_id TEXT PRIMARY KEY,
      profile_json TEXT NOT NULL,
      updated_at INTEGER NOT NULL
    );
  `);
  return db;
}

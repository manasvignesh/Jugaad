import { spawn } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import type { ServerConfig } from "./config.js";
import type { BlueprintInput } from "./validator.js";

export interface VerificationOutcome {
  ok: boolean;
  verified: boolean;
  error?: string;
  challenge_id?: string;
  blueprint_hash?: string;
  replay_hash?: string;
  score_result?: {
    completed: boolean;
    score: number;
    stars: number;
    medal: string;
    elapsed_s: number;
    cost: number;
    parts_used: number;
    efficiency_bonus: number;
    speed_bonus: number;
    integrity_bonus: number;
    reason: string;
    ruleset_version: string;
  };
  replay?: Record<string, unknown>;
}

const MAX_CONCURRENT_VERIFIERS = 3;
let activeVerifiers = 0;
const waitQueue: Array<() => void> = [];

async function acquireVerifierSlot(): Promise<void> {
  if (activeVerifiers < MAX_CONCURRENT_VERIFIERS) {
    activeVerifiers++;
    return;
  }
  await new Promise<void>((resolve) => waitQueue.push(resolve));
  activeVerifiers++;
}

function releaseVerifierSlot(): void {
  activeVerifiers = Math.max(0, activeVerifiers - 1);
  const next = waitQueue.shift();
  if (next) next();
}

export async function runAuthoritativeVerification(
  config: ServerConfig,
  rulesetVersion: string,
  blueprint: BlueprintInput,
  seed: number,
  enforceInventory = true
): Promise<VerificationOutcome> {
  if (!config.enableGodotVerifier) {
    return { ok: false, verified: false, error: "Authoritative Godot verifier is disabled in server config." };
  }

  await acquireVerifierSlot();
  const jobId = crypto.randomUUID();
  const jobPath = path.join(os.tmpdir(), `jugaad_job_${jobId}.json`);
  const outPath = path.join(os.tmpdir(), `jugaad_out_${jobId}.json`);

  fs.writeFileSync(
    jobPath,
    JSON.stringify({
      ruleset_version: rulesetVersion,
      seed,
      enforce_inventory: enforceInventory,
      blueprint,
    }),
    "utf8"
  );

  try {
    await new Promise<void>((resolve, reject) => {
      const child = spawn(
        config.godotBin,
        [
          "--headless",
          "--path",
          config.godotProjectDir,
          "--script",
          "res://scripts/headless/verify_submission.gd",
          "--",
          "--job",
          jobPath,
          "--out",
          outPath,
        ],
        { stdio: ["ignore", "pipe", "pipe"] }
      );

      let stdout = "";
      let stderr = "";
      child.stdout.on("data", (d) => (stdout += d.toString()));
      child.stderr.on("data", (d) => (stderr += d.toString()));

      const timer = setTimeout(() => {
        child.kill("SIGKILL");
        reject(new Error(`Verifier timeout after ${config.verifierTimeoutMs}ms`));
      }, config.verifierTimeoutMs);

      child.on("error", (err) => {
        clearTimeout(timer);
        reject(err);
      });
      child.on("exit", (code) => {
        clearTimeout(timer);
        if (fs.existsSync(outPath)) {
          resolve();
        } else {
          reject(new Error(`Godot verifier exited ${code}: ${stderr || stdout}`));
        }
      });
    });

    const parsed = JSON.parse(fs.readFileSync(outPath, "utf8")) as VerificationOutcome;
    return parsed;
  } catch (err) {
    return {
      ok: false,
      verified: false,
      error: err instanceof Error ? err.message : String(err),
    };
  } finally {
    releaseVerifierSlot();
    fs.rmSync(jobPath, { force: true });
    fs.rmSync(outPath, { force: true });
  }
}

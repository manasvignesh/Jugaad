import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));

export interface ComponentDef {
  id: string;
  cost: number;
  z_lane: number;
  is_link: boolean;
  param_min: number;
  param_max: number;
}

export interface ChallengeDef {
  id: string;
  index: number;
  title: string;
  category: string;
  theme: string;
  seed: number;
  budget: number;
  inventory: Record<string, number>;
  build_zones: Array<{ x: number; y: number; w: number; h: number }>;
  anchors: Array<{ id: string; pos: [number, number] }>;
}

export interface CatalogData {
  ruleset_version: string;
  components: Record<string, ComponentDef>;
  challenges: Record<string, ChallengeDef>;
  ordered_challenge_ids: string[];
}

let _cachedCatalog: CatalogData | null = null;

export function getCatalog(): CatalogData {
  if (_cachedCatalog) return _cachedCatalog;
  const candidates = [
    path.resolve(__dirname, "generated_catalog.json"),
    path.resolve(__dirname, "..", "src", "generated_catalog.json"),
  ];
  for (const p of candidates) {
    if (fs.existsSync(p)) {
      _cachedCatalog = JSON.parse(fs.readFileSync(p, "utf8")) as CatalogData;
      return _cachedCatalog;
    }
  }
  throw new Error("generated_catalog.json not found. Run Godot export_catalog_json.gd first.");
}

export function getDailyChallenge(dayKey?: string): { dayKey: string; challenge: ChallengeDef; seed: number } {
  const cat = getCatalog();
  const key = dayKey ?? new Date().toISOString().slice(0, 10);
  const daysEpoch = Math.floor(Date.parse(key + "T00:00:00Z") / 86_400_000);
  const nonTutorials = cat.ordered_challenge_ids.filter((id) => cat.challenges[id]?.category !== "tutorial");
  const idx = ((daysEpoch % nonTutorials.length) + nonTutorials.length) % nonTutorials.length;
  const base = cat.challenges[nonTutorials[idx]];
  const seed = 10000 + Math.abs(daysEpoch) * 7919;
  return {
    dayKey: key,
    seed,
    challenge: { ...base, seed },
  };
}

export interface BlueprintInput {
  version?: number;
  challenge_id?: string;
  seed?: number;
  title?: string;
  parts?: Array<{ id?: string; type?: string; pos?: [number, number]; rot_deg?: number; param?: number; pinned?: boolean }>;
  links?: Array<{ id?: string; type?: string; a?: string; b?: string; a_local?: [number, number]; b_local?: [number, number]; param?: number }>;
  controls?: Array<{ tick?: number; part_id?: string; action?: string; value?: number }>;
}

export function validateBlueprintSubmission(
  rulesetVersion: string,
  bp: BlueprintInput,
  expectedChallengeId?: string,
  enforceInventory = true
): { ok: boolean; errors: string[]; totalCost: number } {
  const catalog = getCatalog();
  const errors: string[] = [];

  if (rulesetVersion !== catalog.ruleset_version) {
    errors.push(`Ruleset version mismatch: expected ${catalog.ruleset_version}, got ${rulesetVersion}`);
  }
  if (!bp || typeof bp !== "object") {
    return { ok: false, errors: ["Blueprint payload missing"], totalCost: 0 };
  }
  if (Number(bp.version ?? 1) !== 1) {
    errors.push("Unsupported blueprint schema version");
  }
  const challengeId = String(bp.challenge_id ?? "");
  if (expectedChallengeId && challengeId !== expectedChallengeId) {
    errors.push(`Challenge mismatch: expected ${expectedChallengeId}, got ${challengeId}`);
  }
  const chal = catalog.challenges[challengeId];
  if (!chal) {
    errors.push(`Unknown challenge_id: ${challengeId}`);
    return { ok: false, errors, totalCost: 0 };
  }

  const parts = Array.isArray(bp.parts) ? bp.parts : [];
  const links = Array.isArray(bp.links) ? bp.links : [];
  const controls = Array.isArray(bp.controls) ? bp.controls : [];

  if (parts.length > 64) errors.push(`Too many parts (${parts.length} > 64)`);
  if (links.length > 96) errors.push(`Too many links (${links.length} > 96)`);
  if (controls.length > 300) errors.push(`Too many control events (${controls.length} > 300)`);

  const counts: Record<string, number> = {};
  const partMap = new Map<string, { type: string; x: number; y: number; rotDeg: number; zLane: number }>();
  let totalCost = 0;

  for (const p of parts) {
    const pid = String(p?.id ?? "");
    const pType = String(p?.type ?? "");
    const def = catalog.components[pType];
    if (!pid || partMap.has(pid)) {
      errors.push(`Invalid or duplicate part id: ${pid}`);
      continue;
    }
    if (!def || def.is_link) {
      errors.push(`Invalid placeable component type: ${pType}`);
      continue;
    }
    if (!Array.isArray(p.pos) || p.pos.length < 2) {
      errors.push(`Missing coordinates on part ${pid}`);
      continue;
    }
    const x = Number(p.pos[0]);
    const y = Number(p.pos[1]);
    if (!Number.isFinite(x) || !Number.isFinite(y)) {
      errors.push(`Non-finite coordinates on part ${pid}`);
      continue;
    }
    if (chal.build_zones?.length > 0) {
      const inside = chal.build_zones.some(
        (z) => x >= z.x - z.w * 0.5 && x <= z.x + z.w * 0.5 && y >= z.y - z.h * 0.5 && y <= z.y + z.h * 0.5
      );
      if (!inside) {
        errors.push(`Part ${pid} placed outside allowed build zone`);
      }
    }
    const param = Number(p.param ?? 1);
    if (!Number.isFinite(param) || param < def.param_min - 0.001 || param > def.param_max + 0.001) {
      errors.push(`Parameter out of range on ${pid}`);
    }
    partMap.set(pid, { type: pType, x, y, rotDeg: Number(p.rot_deg ?? 0), zLane: def.z_lane });
    counts[pType] = (counts[pType] ?? 0) + 1;
    totalCost += def.cost;
  }

  // Impossible same-lane overlap check
  const partEntries = [...partMap.entries()];
  for (let i = 0; i < partEntries.length; i++) {
    const [idA, a] = partEntries[i];
    for (let j = i + 1; j < partEntries.length; j++) {
      const [idB, b] = partEntries[j];
      if (a.zLane === b.zLane && a.type !== "hinge" && b.type !== "hinge") {
        const dist = Math.hypot(a.x - b.x, a.y - b.y);
        if (dist < 0.22) {
          errors.push(`Impossible overlap between ${idA} and ${idB}`);
        }
      }
    }
  }

  const anchorMap = new Map<string, [number, number]>();
  for (const a of chal.anchors ?? []) {
    anchorMap.set(a.id, a.pos);
  }

  const linkIds = new Set<string>();
  for (const l of links) {
    const lid = String(l?.id ?? "");
    const lType = String(l?.type ?? "");
    const aId = String(l?.a ?? "");
    const bId = String(l?.b ?? "");
    const def = catalog.components[lType];
    if (!lid || linkIds.has(lid)) {
      errors.push(`Invalid or duplicate link id: ${lid}`);
      continue;
    }
    linkIds.add(lid);
    if (!def || !def.is_link) {
      errors.push(`Invalid link type: ${lType}`);
      continue;
    }
    if (aId === bId) {
      errors.push(`Self-loop link on ${aId}`);
      continue;
    }
    const hasA = partMap.has(aId) || anchorMap.has(aId);
    const hasB = partMap.has(bId) || anchorMap.has(bId);
    if (!hasA || !hasB) {
      errors.push(`Link ${lid} references missing endpoint`);
      continue;
    }
    const posA = partMap.has(aId) ? [partMap.get(aId)!.x, partMap.get(aId)!.y] : anchorMap.get(aId)!;
    const posB = partMap.has(bId) ? [partMap.get(bId)!.x, partMap.get(bId)!.y] : anchorMap.get(bId)!;
    if (Math.hypot(posA[0] - posB[0], posA[1] - posB[1]) > 6.5) {
      errors.push(`Link ${lid} exceeds maximum span (6.5m)`);
    }
    counts[lType] = (counts[lType] ?? 0) + 1;
    totalCost += def.cost;
  }

  if (enforceInventory) {
    for (const [mat, used] of Object.entries(counts)) {
      const allowed = chal.inventory[mat] ?? 0;
      if (used > allowed) {
        errors.push(`Material limit exceeded for ${mat}: ${used} > ${allowed}`);
      }
    }
    if (totalCost > chal.budget) {
      errors.push(`Budget exceeded: ${totalCost} > ${chal.budget}`);
    }
  }

  return { ok: errors.length === 0, errors, totalCost };
}

const BLOCKED_TERMS = ["<script", "javascript:", "http://", "https://", "fuck", "shit", "slur"];

export function sanitizeAndModerateWorkshopText(title: string, description: string): { ok: boolean; title: string; description: string; reason?: string } {
  const cleanTitle = title.replace(/[<>]/g, "").trim().slice(0, 64);
  const cleanDesc = description.replace(/[<>]/g, "").trim().slice(0, 320);
  if (cleanTitle.length < 3) {
    return { ok: false, title: cleanTitle, description: cleanDesc, reason: "Title must be at least 3 characters." };
  }
  const combined = `${cleanTitle} ${cleanDesc}`.toLowerCase();
  for (const term of BLOCKED_TERMS) {
    if (combined.includes(term)) {
      return { ok: false, title: cleanTitle, description: cleanDesc, reason: `Disallowed content detected: ${term}` };
    }
  }
  return { ok: true, title: cleanTitle, description: cleanDesc };
}

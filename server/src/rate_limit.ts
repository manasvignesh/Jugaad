export class RateLimiter {
  private readonly hits = new Map<string, { count: number; resetAt: number }>();

  constructor(private readonly windowMs: number, private readonly maxRequests: number) {}

  check(key: string, weight = 1): { allowed: boolean; remaining: number; resetAt: number } {
    const now = Date.now();
    if (this.hits.size > 1000) {
      for (const [k, v] of this.hits.entries()) {
        if (v.resetAt <= now) {
          this.hits.delete(k);
        }
      }
    }
    const cur = this.hits.get(key);
    if (!cur || cur.resetAt <= now) {
      const next = { count: weight, resetAt: now + this.windowMs };
      this.hits.set(key, next);
      return { allowed: weight <= this.maxRequests, remaining: Math.max(0, this.maxRequests - weight), resetAt: next.resetAt };
    }
    cur.count += weight;
    if (cur.count > this.maxRequests) {
      return { allowed: false, remaining: 0, resetAt: cur.resetAt };
    }
    return { allowed: true, remaining: this.maxRequests - cur.count, resetAt: cur.resetAt };
  }
}

import type { Store } from "./types.js";

export interface Limit { key: string; max: number; windowMs: number }

export async function checkLimits(store: Store, limits: Limit[], now: Date): Promise<boolean> {
  for (const l of limits) {
    const start = new Date(Math.floor(now.getTime() / l.windowMs) * l.windowMs).toISOString();
    if ((await store.hit(l.key, start)) > l.max) return false;
  }
  return true;
}

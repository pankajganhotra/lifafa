import { createHash } from "node:crypto";
import { parseRupeesToPaise } from "./money.js";
import { checkLimits } from "./rateLimit.js";
import type { Store } from "./types.js";

export class PledgeError extends Error {
  constructor(public status: number, message: string) { super(message); }
}

export interface PledgeInput {
  shareCode: string; goalId: string | null; guestName: string; amount: string; message?: string; ip: string;
}
export interface PledgeDeps { store: Store; now: () => Date; notify: (eventId: string, guestName: string) => Promise<void> }

const clean = (s: string, max: number) => s.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim().slice(0, max);

export async function pledge(input: PledgeInput, { store, now, notify }: PledgeDeps): Promise<{ id: string; eventId: string }> {
  const code = input.shareCode.trim().toUpperCase();
  const event = await store.eventByShareCode(code);
  if (!event) throw new PledgeError(404, "This wishlist does not exist");
  if (event.status !== "live") throw new PledgeError(410, "This wishlist is closed");

  const guestName = clean(input.guestName, 60);
  if (!guestName) throw new PledgeError(400, "Please add your name so the couple knows it was you");
  let amountPaise: number;
  try { amountPaise = parseRupeesToPaise(input.amount); } catch (e) { throw new PledgeError(400, (e as Error).message); }
  if (input.goalId && !(await store.getGoal(event.id, input.goalId))) throw new PledgeError(400, "That goal no longer exists");

  const ipHash = createHash("sha256").update(input.ip).digest("hex").slice(0, 16);
  const ok = await checkLimits(store, [
    { key: `pledge:${code}:${ipHash}`, max: 5, windowMs: 60_000 },
    { key: `pledge:${code}`, max: 200, windowMs: 86_400_000 },
  ], now());
  if (!ok) throw new PledgeError(429, "Too many tries. Please wait a minute and try again");

  const id = await store.addContribution(event.id, {
    goalId: input.goalId ?? null, guestName, amountPaise, message: clean(input.message ?? "", 280),
    channel: "upi", status: "pending", createdAt: now().toISOString(), ipHash,
  });
  await notify(event.id, guestName);
  return { id, eventId: event.id };
}

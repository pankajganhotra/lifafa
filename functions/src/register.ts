import type { ContributionStatus, Store } from "./types.js";

// Only a confirmed contribution counts towards its goal. Moving into or out of "confirmed"
// adjusts the goal total inside one transaction, so repeats and races never double count.
export async function setContributionStatus(store: Store, eventId: string, id: string, next: ContributionStatus): Promise<void> {
  await store.transact(async (tx) => {
    const c = await tx.getContribution(eventId, id);
    if (!c) throw new Error("Contribution not found");
    if (c.status === next) return;
    const delta = (next === "confirmed" ? 1 : 0) - (c.status === "confirmed" ? 1 : 0);
    if (delta !== 0 && c.goalId && (await tx.getGoal(eventId, c.goalId))) tx.addToGoal(eventId, c.goalId, delta * c.amountPaise);
    tx.setContributionStatus(eventId, id, next);
  });
}

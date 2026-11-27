import type { EventDoc, GoalDoc } from "./types.js";

export interface PublicGoal { id: string; title: string; icon: string; pctFunded: number; confirmedPaise?: number; targetPaise?: number }
export interface PublicSnapshot {
  eventId: string; shareCode: string; title: string; coupleNames: string; type: string; date: string;
  vpa: string; payeeName: string; status: string; thankYou: string; goals: PublicGoal[];
}

// The only document guests can read; the couple's app writes it (Firestore rules allow exactly these
// fields). Never guest names, messages or per-guest amounts; goal totals only when the couple switched them on.
export function buildSnapshot(event: EventDoc, goals: GoalDoc[]): PublicSnapshot {
  return {
    eventId: event.id,
    shareCode: event.shareCode,
    title: event.title ?? "",
    coupleNames: event.coupleNames ?? "",
    type: event.type ?? "wedding",
    date: event.date ?? "",
    vpa: event.vpa ?? "",
    payeeName: event.payeeName ?? "",
    status: event.status,
    thankYou: event.thankYou ?? "",
    goals: [...goals]
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0))
      .map((g) => {
        const pct = g.targetPaise > 0 ? Math.min(100, Math.floor((g.confirmedPaise / g.targetPaise) * 100)) : 0;
        const base: PublicGoal = { id: g.id, title: g.title ?? "", icon: g.icon ?? "gift", pctFunded: pct };
        return event.showTotals ? { ...base, confirmedPaise: g.confirmedPaise, targetPaise: g.targetPaise } : base;
      }),
  };
}

import type { ContributionDoc, ContributionStatus, EventDoc, GoalDoc, Store, StoreTx } from "./types.js";

// In-memory Store for tests and local demos.
export class MemoryStore implements Store {
  events = new Map<string, EventDoc>();
  goals = new Map<string, GoalDoc>();
  contributions = new Map<string, ContributionDoc>();
  counters = new Map<string, number>();
  private seq = 0;

  async putEvent(e: EventDoc) { this.events.set(e.id, e); }
  async putGoal(eventId: string, g: GoalDoc) { this.goals.set(`${eventId}/${g.id}`, { ...g }); }
  async eventByShareCode(code: string) { return [...this.events.values()].find((e) => e.shareCode === code); }
  async getGoal(eventId: string, goalId: string) { return this.goals.get(`${eventId}/${goalId}`); }
  async getContribution(eventId: string, id: string) { return this.contributions.get(`${eventId}/${id}`); }
  async addContribution(eventId: string, c: Omit<ContributionDoc, "id">) {
    const id = `c${++this.seq}`;
    this.contributions.set(`${eventId}/${id}`, { ...c, id });
    return id;
  }
  async hit(key: string, windowStartIso: string) {
    const k = `${key}@${windowStartIso}`;
    const n = (this.counters.get(k) ?? 0) + 1;
    this.counters.set(k, n);
    return n;
  }
  async transact<T>(fn: (tx: StoreTx) => Promise<T>): Promise<T> {
    const writes: Array<() => void> = [];
    const tx: StoreTx = {
      getContribution: (e, id) => this.getContribution(e, id),
      getGoal: (e, g) => this.getGoal(e, g),
      setContributionStatus: (e, id, s: ContributionStatus) => writes.push(() => {
        const c = this.contributions.get(`${e}/${id}`); if (c) c.status = s;
      }),
      addToGoal: (e, g, d) => writes.push(() => {
        const goal = this.goals.get(`${e}/${g}`); if (goal) goal.confirmedPaise += d;
      }),
    };
    const out = await fn(tx);
    writes.forEach((w) => w());
    return out;
  }
}

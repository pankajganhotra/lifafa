export type EventType = "wedding" | "reception" | "housewarming" | "baby_shower" | "birthday";
export type EventStatus = "draft" | "live" | "ended";
export type ContributionStatus = "pending" | "claimed" | "confirmed" | "rejected";

export interface EventDoc {
  id: string; ownerUid: string; coHostUids: string[]; shareCode: string; status: EventStatus;
  type?: EventType; title?: string; coupleNames?: string; date?: string;
  vpa?: string; payeeName?: string; showTotals?: boolean; thankYou?: string;
}
export interface GoalDoc { id: string; title?: string; icon?: string; order?: number; targetPaise: number; confirmedPaise: number }
export interface ContributionDoc {
  id: string; goalId: string | null; guestName: string; amountPaise: number; message: string;
  channel: "upi" | "cash" | "gift"; status: ContributionStatus; createdAt: string; ipHash?: string;
}

// Storage seam: Firestore in production, MemoryStore in tests.
export interface Store {
  eventByShareCode(code: string): Promise<EventDoc | undefined>;
  getGoal(eventId: string, goalId: string): Promise<GoalDoc | undefined>;
  getContribution(eventId: string, id: string): Promise<ContributionDoc | undefined>;
  addContribution(eventId: string, c: Omit<ContributionDoc, "id">): Promise<string>;
  /** Atomically apply `fn` to a contribution and the goal totals it touches. */
  transact<T>(fn: (tx: StoreTx) => Promise<T>): Promise<T>;
  /** Fixed-window counter; returns the count after incrementing. */
  hit(key: string, windowStartIso: string): Promise<number>;
}
export interface StoreTx {
  getContribution(eventId: string, id: string): Promise<ContributionDoc | undefined>;
  getGoal(eventId: string, goalId: string): Promise<GoalDoc | undefined>;
  setContributionStatus(eventId: string, id: string, status: ContributionStatus): void;
  addToGoal(eventId: string, goalId: string, deltaPaise: number): void;
}

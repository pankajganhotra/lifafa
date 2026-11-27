export type EventType = "wedding" | "reception" | "housewarming" | "baby_shower" | "birthday";
export type EventStatus = "draft" | "live" | "ended";

export interface EventDoc {
  id: string; ownerUid: string; coHostUids: string[]; shareCode: string; status: EventStatus;
  type?: EventType; title?: string; coupleNames?: string; date?: string;
  vpa?: string; payeeName?: string; showTotals?: boolean; thankYou?: string;
}
/** confirmedPaise is summed by the couple's app from its own register entries for this goal. */
export interface GoalDoc { id: string; title?: string; icon?: string; order?: number; targetPaise: number; confirmedPaise: number }

export type EventType = "wedding" | "reception" | "housewarming" | "baby_shower" | "birthday";
export type EventStatus = "draft" | "live" | "ended";

export interface EventFunction { id: string; name: string; date: string; time: string; venue: string; mapsUrl: string }
export type DesignId = "marigold" | "ivory" | "peacock" | "minimal";

export interface EventDoc {
  id: string; ownerUid: string; coHostUids: string[]; shareCode: string; status: EventStatus;
  type?: EventType; title?: string; coupleNames?: string; date?: string;
  vpa?: string; payeeName?: string; showTotals?: boolean; thankYou?: string;
  design?: DesignId; inviteMessage?: string; families?: string; functions?: EventFunction[];
  rsvpOpen?: boolean; rsvpBy?: string; shagunOn?: boolean;
}
/** confirmedPaise is summed by the couple's app from its own register entries for this goal. */
export interface GoalDoc { id: string; title?: string; icon?: string; order?: number; targetPaise: number; confirmedPaise: number }

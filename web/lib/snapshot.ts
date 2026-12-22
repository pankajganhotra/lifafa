import "server-only";
import type { EventFunction } from "./invite";

export interface PublicGoal { id: string; title: string; icon: string; pctFunded: number; confirmedPaise?: number; targetPaise?: number }
export interface Snapshot {
  eventId?: string; shareCode: string; title: string; coupleNames: string; type: string; date: string;
  vpa: string; payeeName: string; status: string; thankYou: string; goals: PublicGoal[];
  // Invite fields (TVC-132). Snapshots published before the merge lack all of them: absent = today's shagun-only page.
  design?: string; inviteMessage?: string; families?: string; functions?: EventFunction[];
  rsvpOpen?: boolean; rsvpBy?: string; shagunOn?: boolean;
}

export const DEMO_CODE = "DEM0WED01";
const demo: Snapshot = {
  shareCode: DEMO_CODE, title: "Aisha & Kabir", coupleNames: "Aisha & Kabir", type: "wedding", date: "2027-02-14",
  vpa: "demo@okaxis", payeeName: "Kabir Mehta", status: "live",
  thankYou: "Thank you for being part of our day.",
  goals: [
    { id: "g1", title: "Honeymoon in Europe", icon: "plane", pctFunded: 8 },
    { id: "g2", title: "First home down payment", icon: "home", pctFunded: 23 },
    { id: "g3", title: "A sofa we both like", icon: "sofa", pctFunded: 100 },
  ],
  design: "marigold", families: "With the blessings of Meera and Sanjay Mehta",
  inviteMessage: "Together with our families, we would love you with us for every function.",
  functions: [
    { id: "f1", name: "Haldi", date: "2027-02-12", time: "10:00", venue: "Home, Malviya Nagar, Jaipur", mapsUrl: "" },
    { id: "f2", name: "Sangeet", date: "2027-02-12", time: "20:00", venue: "Rose Garden Lawns, Jaipur", mapsUrl: "" },
    { id: "f3", name: "Wedding", date: "2027-02-13", time: "19:00", venue: "Rose Garden Lawns, Jaipur", mapsUrl: "" },
  ],
  rsvpOpen: true, rsvpBy: "2027-01-31", shagunOn: true,
};

// Pre-merge fixture (no invite fields): proves the legacy shagun-only page. Demo mode only, like DEM0WED01.
export const LEGACY_DEMO_CODE = "DEM0RET01";
const legacyDemo: Snapshot = {
  shareCode: LEGACY_DEMO_CODE, title: "Aisha & Kabir", coupleNames: "Aisha & Kabir", type: "wedding", date: "2027-02-14",
  vpa: "demo@okaxis", payeeName: "Kabir Mehta", status: "live", thankYou: "Thank you for being part of our day.",
  goals: demo.goals,
};
const demos: Record<string, Snapshot> = { [DEMO_CODE]: demo, [LEGACY_DEMO_CODE]: legacyDemo };

// Firestore REST values → plain JSON (publicSnapshots is world-readable by the rules).
type FsValue = { stringValue?: string; integerValue?: string; doubleValue?: number; booleanValue?: boolean;
  arrayValue?: { values?: FsValue[] }; mapValue?: { fields?: Record<string, FsValue> } };
function plain(v: FsValue): unknown {
  if (v.stringValue !== undefined) return v.stringValue;
  if (v.integerValue !== undefined) return Number(v.integerValue);
  if (v.doubleValue !== undefined) return v.doubleValue;
  if (v.booleanValue !== undefined) return v.booleanValue;
  if (v.arrayValue) return (v.arrayValue.values ?? []).map(plain);
  if (v.mapValue) return Object.fromEntries(Object.entries(v.mapValue.fields ?? {}).map(([k, x]) => [k, plain(x)]));
  return null;
}

export async function getSnapshot(code: string): Promise<Snapshot | null> {
  const c = code.toUpperCase();
  if (!/^[0-9A-HJKMNP-TV-Z]{9}$/.test(c)) return null;
  const project = process.env.FIREBASE_PROJECT_ID;
  if (!project) return demos[c] ?? null;
  const res = await fetch(
    `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents/publicSnapshots/${c}`,
    { next: { revalidate: 30 } },
  );
  if (res.status === 404) return process.env.LIFAFA_DEMO === "1" ? (demos[c] ?? null) : null;
  if (!res.ok) throw new Error(`snapshot ${c}: ${res.status}`);
  const doc = (await res.json()) as { fields?: Record<string, FsValue> };
  return plain({ mapValue: { fields: doc.fields } }) as Snapshot;
}

// Invite templates (tvc-web apps/lifafa/DESIGN.md "Invite designs"; Flutter copies the same hex values).
export type DesignId = "marigold" | "ivory" | "peacock" | "minimal";
export interface Design { bg: string; ink: string; accent: string; motif: "garland" | "rules" | "glow" | "none" }
export const DESIGNS: Record<DesignId, Design> = {
  marigold: { bg: "#FFF1CF", ink: "#3B2206", accent: "#9E450A", motif: "garland" },
  ivory: { bg: "#FBF7EE", ink: "#2B241B", accent: "#74551F", motif: "rules" },
  peacock: { bg: "#0E3A3B", ink: "#F3EEDF", accent: "#E7C06A", motif: "glow" },
  minimal: { bg: "#FFFFFF", ink: "#1B1B1B", accent: "#B0155A", motif: "none" },
};
export const designOf = (id: string | undefined): (Design & { id: DesignId }) | null =>
  id && id in DESIGNS ? { id: id as DesignId, ...DESIGNS[id as DesignId] } : null;

export interface EventFunction { id: string; name: string; date?: string; time?: string; venue?: string; mapsUrl?: string }

const IST = (iso: string) => new Date(`${iso}T00:00:00+05:30`);

/** "Fri 12 Feb, 8 pm" from YYYY-MM-DD + HH:mm (either may be missing). */
export function whenLabel(date?: string, time?: string): string {
  const parts: string[] = [];
  if (date && /^\d{4}-\d{2}-\d{2}$/.test(date)) {
    parts.push(new Intl.DateTimeFormat("en-IN", { weekday: "short", day: "numeric", month: "short", timeZone: "Asia/Kolkata" }).format(IST(date)).replace(/^(\w+),? /, "$1 "));
  }
  const m = time?.match(/^(\d{1,2}):(\d{2})$/);
  if (m) {
    const h = Number(m[1]);
    const t = `${h % 12 || 12}${m[2] === "00" ? "" : `:${m[2]}`} ${h < 12 ? "am" : "pm"}`;
    parts.push(t);
  }
  return parts.join(", ");
}

/** The host's own Maps link if it is http(s); otherwise a Maps search for the venue; otherwise none. */
export function mapsHref(f: Pick<EventFunction, "mapsUrl" | "venue">): string | null {
  const u = f.mapsUrl?.trim();
  if (u && /^https?:\/\//i.test(u)) return u;
  const v = f.venue?.trim();
  return v ? `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(v)}` : null;
}

export const isInvite = (s: { design?: string; functions?: unknown[] }) => Boolean(s.design) || (s.functions?.length ?? 0) > 0;

import { DESIGNS, designOf, mapsHref, whenLabel, type EventFunction } from "@/lib/invite";

const Garland = () => (
  <svg viewBox="0 0 240 28" aria-hidden className="mx-auto h-7 w-full max-w-sm" style={{ color: "#E8900C" }}>
    <path d="M4 4 Q120 40 236 4" fill="none" stroke="currentColor" />
    <g fill="currentColor"><circle cx="25" cy="11" r="5" /><circle cx="67" cy="19" r="4" /><circle cx="109" cy="22" r="5" /><circle cx="151" cy="21" r="4" /><circle cx="193" cy="16" r="5" /><circle cx="226" cy="7" r="4" /></g>
  </svg>
);

export function InviteCard({ design, coupleNames, families, inviteMessage, occasion, dateLabel }: {
  design: string; coupleNames: string; families?: string; inviteMessage?: string; occasion: string; dateLabel: string;
}) {
  const d = designOf(design) ?? { id: "minimal" as const, ...DESIGNS.minimal };
  const left = d.id === "minimal";
  return (
    <header
      className={`rise relative overflow-hidden rounded-[28px] border border-black/10 px-5 py-9 shadow-[0_8px_30px_rgba(42,28,18,0.12)] sm:px-10 sm:py-12 ${left ? "text-left" : "text-center"}`}
      style={{
        background: d.id === "peacock" ? `radial-gradient(120% 60% at 50% 0%, rgba(231,192,106,0.22), transparent 60%), ${d.bg}` : d.bg,
        color: d.ink,
      }}
    >
      {d.id === "marigold" && <Garland />}
      {d.id === "ivory" && <span aria-hidden className="absolute inset-3 rounded-[20px] border-y-[3px] border-double" style={{ borderColor: "#B8964F" }} />}
      <div className="relative grid gap-2">
        {families && <p className="text-base leading-7">{families}</p>}
        <h1 className="font-display text-[clamp(2.5rem,11vw,4.25rem)] leading-[1.05] [overflow-wrap:anywhere]" style={{ color: d.accent }}>{coupleNames}</h1>
        <p className="text-lg">invite you to their {occasion.toLowerCase()}</p>
        {dateLabel && <p className="mt-2 text-lg font-semibold">{dateLabel}</p>}
        {inviteMessage && <p className={`mt-4 max-w-[34rem] text-base leading-7 ${left ? "" : "mx-auto"}`}>{inviteMessage}</p>}
      </div>
    </header>
  );
}

export function FunctionsList({ functions }: { functions: EventFunction[] }) {
  if (functions.length === 0) return null;
  return (
    <section aria-labelledby="functions" className="mt-8 rounded-[28px] border border-rule bg-card p-6 sm:p-8">
      <h2 id="functions" className="font-display text-3xl">Functions</h2>
      <ul className="mt-4 grid gap-1">
        {functions.map((f) => {
          const href = mapsHref(f);
          const when = whenLabel(f.date, f.time);
          return (
            <li key={f.id} className="flex items-center justify-between gap-4 border-b border-rule py-4 last:border-0">
              <div className="min-w-0">
                <h3 className="text-lg font-semibold [overflow-wrap:anywhere]">{f.name}</h3>
                {when && <p className="text-ink-soft">{when}</p>}
                {f.venue && <p className="text-ink-soft [overflow-wrap:anywhere]">{f.venue}</p>}
              </div>
              {href && (
                <a href={href} target="_blank" rel="noopener noreferrer" aria-label={`Open ${f.name} venue in Maps`}
                  className="press inline-flex min-h-12 shrink-0 items-center rounded-full border border-ink px-4 text-base font-medium hover:bg-paper-2">
                  Open in Maps
                </a>
              )}
            </li>
          );
        })}
      </ul>
    </section>
  );
}

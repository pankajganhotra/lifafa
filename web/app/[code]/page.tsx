import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { getSnapshot, type Snapshot } from "@/lib/snapshot";
import { GoalIcon } from "../goal-icon";
import { isInvite } from "@/lib/invite";
import { GiveForm } from "./give-form";
import { FunctionsList, InviteCard } from "./invite";
import { RsvpForm } from "./rsvp-form";

const OCCASION: Record<string, string> = {
  wedding: "Wedding", reception: "Reception", housewarming: "Griha pravesh", baby_shower: "Baby shower", birthday: "Birthday",
};
const longDate = (iso: string) =>
  iso ? new Intl.DateTimeFormat("en-IN", { day: "numeric", month: "long", year: "numeric", timeZone: "Asia/Kolkata" }).format(new Date(`${iso}T00:00:00+05:30`)) : "";

export async function generateMetadata(props: PageProps<"/[code]">): Promise<Metadata> {
  const snap = await getSnapshot((await props.params).code);
  return { title: snap ? `${snap.coupleNames} · Shagun Lifafa` : "Shagun Lifafa" };
}

export default async function Wishlist(props: PageProps<"/[code]">) {
  const { code } = await props.params;
  const snap = await getSnapshot(code);
  if (!snap) notFound();
  const closed = snap.status !== "live";

  const invite = isInvite(snap);
  if (invite) return <InvitePage snap={snap} />;

  return (
    <main className="mx-auto max-w-2xl px-5 pt-14 pb-20 sm:pt-20">
      <header className="envelope rise rounded-[24px] border border-rule bg-card px-5 pb-8 pt-8 text-center shadow-[0_2px_12px_rgba(23,26,24,0.06)]">
        <span aria-hidden className="mx-auto grid size-12 place-items-center rounded-full border-2 border-card bg-accent font-display text-xl text-accent-ink">
          {snap.coupleNames.trim().charAt(0).toUpperCase() || "✉"}
        </span>
        <p className="mt-8 text-sm tracking-wide text-ink-soft">
          {OCCASION[snap.type] ?? "Celebration"}{snap.date ? ` · ${longDate(snap.date)}` : ""}
        </p>
        <h1 className="mt-3 font-display text-[clamp(2.25rem,10vw,4rem)] leading-[1.05] [overflow-wrap:anywhere]">{snap.coupleNames}</h1>
        <p className="mx-auto mt-5 max-w-[30rem] text-lg leading-8 text-ink-soft">
          Instead of gifts, we&rsquo;re saving for these. Your shagun goes straight to us.
        </p>
      </header>

      <GoalList goals={snap.goals} />

      {closed ? (
        <p className="mt-12 rounded-[24px] border border-rule bg-card p-6 text-center leading-7 text-ink-soft">
          The couple has closed this wishlist. Thank you for thinking of them.
        </p>
      ) : (
        <GiveForm code={snap.shareCode} eventId={snap.eventId} project={process.env.FIREBASE_PROJECT_ID} vpa={snap.vpa} payeeName={snap.payeeName} couple={snap.coupleNames}
          goals={snap.goals.filter((g) => g.pctFunded < 100).map(({ id, title }) => ({ id, title }))} />
      )}

      <footer className="mt-16 text-center text-sm text-ink-soft">
        <a href="https://www.thevibecoder.co.in/apps/lifafa" className="underline decoration-rule underline-offset-4 hover:decoration-ink">
          Make your own wishlist with Shagun Lifafa
        </a>
      </footer>
    </main>
  );
}

// Merged product (TVC-132): invite, functions, RSVP, then the same shagun section. Only for snapshots that carry
// `design` or `functions`; every older snapshot takes the shagun-only page above, unchanged.
function InvitePage({ snap }: { snap: Snapshot }) {
  const closed = snap.status !== "live";
  const functions = snap.functions ?? [];
  const main = snap.date || functions.find((f) => f.date)?.date || "";
  const showShagun = snap.shagunOn !== false && Boolean(snap.vpa);
  const rsvp = !closed && snap.rsvpOpen !== false && functions.length > 0;
  return (
    <main className="mx-auto max-w-2xl px-5 pt-10 pb-20 sm:pt-16">
      <InviteCard design={snap.design ?? ""} coupleNames={snap.coupleNames} families={snap.families} inviteMessage={snap.inviteMessage}
        occasion={OCCASION[snap.type] ?? "celebration"} dateLabel={longDate(main)} />
      <FunctionsList functions={functions} />
      {rsvp && <RsvpForm eventId={snap.eventId} project={process.env.FIREBASE_PROJECT_ID} functions={functions.map(({ id, name }) => ({ id, name }))}
        deadline={snap.rsvpBy ? longDate(snap.rsvpBy) : undefined} />}
      {showShagun && (closed ? (
        <p className="mt-8 rounded-[24px] border border-rule bg-card p-6 text-center leading-7 text-ink-soft">
          The couple has closed this page. Thank you for thinking of them.
        </p>
      ) : (
        <>
          {snap.goals.length > 0 && <p className="mt-12 text-center text-lg leading-8 text-ink-soft">Instead of gifts, we&rsquo;re saving for these. Your shagun goes straight to us.</p>}
          {snap.goals.length > 0 && <GoalList goals={snap.goals} />}
          <GiveForm code={snap.shareCode} eventId={snap.eventId} project={process.env.FIREBASE_PROJECT_ID} vpa={snap.vpa} payeeName={snap.payeeName} couple={snap.coupleNames}
            goals={snap.goals.filter((g) => g.pctFunded < 100).map(({ id, title }) => ({ id, title }))} />
        </>
      ))}
      <footer className="mt-16 text-center text-base text-ink-soft">
        <a href="https://www.thevibecoder.co.in/apps/lifafa" className="underline decoration-rule underline-offset-4 hover:decoration-ink">Made with Shagun Lifafa</a>
      </footer>
    </main>
  );
}

function GoalList({ goals }: { goals: Snapshot["goals"] }) {
  return (
    <>
      <h2 className="sr-only">What we&rsquo;re saving for</h2>
      <ul className="mt-12 grid grid-cols-[minmax(0,1fr)] gap-3">
        {goals.map((g) => (
          <li key={g.id} className="rounded-[24px] border border-rule bg-card p-5">
            <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
              <span className="grid size-11 shrink-0 place-items-center rounded-full bg-paper-2 text-ink"><GoalIcon name={g.icon} /></span>
              <span className={`flex items-center gap-1 text-sm tabular-nums ${g.pctFunded >= 100 ? "text-done" : "text-ink-soft"}`}>
                {g.pctFunded >= 100 && <svg viewBox="0 0 24 24" aria-hidden className="size-4 shrink-0 fill-none stroke-current" strokeWidth={2.5} strokeLinecap="round" strokeLinejoin="round"><path d="m5 12 5 5 9-10" /></svg>}
                {g.pctFunded >= 100 ? "Fully funded" : `${g.pctFunded}%`}
              </span>
            </div>
            <h3 className="mt-3 text-lg font-medium leading-snug [overflow-wrap:break-word]">{g.title}</h3>
            <div className="mt-4 h-2 overflow-hidden rounded-full bg-paper-2" role="progressbar" aria-valuenow={g.pctFunded} aria-valuemin={0} aria-valuemax={100} aria-label={`${g.title}, ${g.pctFunded}% funded`}>
              <div className={`bar h-full rounded-full ${g.pctFunded >= 100 ? "bg-done" : "bg-accent"}`} style={{ width: `${Math.max(g.pctFunded, 2)}%` }} />
            </div>
          </li>
        ))}
      </ul>
    </>
  );
}

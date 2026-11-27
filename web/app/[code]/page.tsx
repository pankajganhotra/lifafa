import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { getSnapshot } from "@/lib/snapshot";
import { GoalIcon } from "../goal-icon";
import { GiveForm } from "./give-form";

const OCCASION: Record<string, string> = {
  wedding: "Wedding", reception: "Reception", housewarming: "Griha pravesh", baby_shower: "Baby shower", birthday: "Birthday",
};
const longDate = (iso: string) =>
  iso ? new Intl.DateTimeFormat("en-IN", { day: "numeric", month: "long", year: "numeric" }).format(new Date(`${iso}T00:00:00+05:30`)) : "";

export async function generateMetadata(props: PageProps<"/[code]">): Promise<Metadata> {
  const snap = await getSnapshot((await props.params).code);
  return { title: snap ? `${snap.coupleNames} · Shagun Lifafa` : "Shagun Lifafa" };
}

export default async function Wishlist(props: PageProps<"/[code]">) {
  const { code } = await props.params;
  const snap = await getSnapshot(code);
  if (!snap) notFound();
  const closed = snap.status !== "live";

  return (
    <main className="mx-auto max-w-2xl px-5 pt-14 pb-20 sm:pt-20">
      <header className="text-center">
        <p className="text-sm tracking-wide text-ink-soft">
          {OCCASION[snap.type] ?? "Celebration"}{snap.date ? ` · ${longDate(snap.date)}` : ""}
        </p>
        <h1 className="mt-4 font-display text-[clamp(2.75rem,11vw,4.5rem)] leading-[1.02]">{snap.coupleNames}</h1>
        <p className="mx-auto mt-5 max-w-[30rem] text-lg leading-8 text-ink-soft">
          Instead of gifts, we&rsquo;re saving for these. Your shagun goes straight to us.
        </p>
      </header>

      <h2 className="sr-only">What we&rsquo;re saving for</h2>
      <ul className="mt-12 grid gap-3">
        {snap.goals.map((g) => (
          <li key={g.id} className="rounded-[24px] border border-rule bg-card p-5">
            <div className="flex items-center gap-3">
              <span className="grid size-11 shrink-0 place-items-center rounded-full bg-paper-2 text-ink"><GoalIcon name={g.icon} /></span>
              <h3 className="flex-1 text-lg font-medium">{g.title}</h3>
              <span className="text-sm tabular-nums text-ink-soft">{g.pctFunded >= 100 ? "Fully funded" : `${g.pctFunded}%`}</span>
            </div>
            <div className="mt-4 h-2 overflow-hidden rounded-full bg-paper-2" role="progressbar" aria-valuenow={g.pctFunded} aria-valuemin={0} aria-valuemax={100} aria-label={`${g.title}, ${g.pctFunded}% funded`}>
              <div className={`bar h-full rounded-full ${g.pctFunded >= 100 ? "bg-done" : "bg-accent"}`} style={{ width: `${Math.max(g.pctFunded, 2)}%` }} />
            </div>
          </li>
        ))}
      </ul>

      {closed ? (
        <p className="mt-12 rounded-[24px] border border-rule bg-card p-6 text-center leading-7 text-ink-soft">
          The couple has closed this wishlist. Thank you for thinking of them.
        </p>
      ) : (
        <GiveForm code={snap.shareCode} vpa={snap.vpa} payeeName={snap.payeeName} couple={snap.coupleNames}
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

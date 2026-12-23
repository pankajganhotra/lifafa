"use client";

import { useState } from "react";
import { clampHeads, MAX_HEADS, sendRsvp } from "@/lib/rsvp";

type Fn = { id: string; name: string };

export function RsvpForm({ eventId, project, functions, deadline }: { eventId?: string; project?: string; functions: Fn[]; deadline?: string }) {
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [note, setNote] = useState("");
  const [counts, setCounts] = useState<Record<string, number>>(() => Object.fromEntries(functions.map((f) => [f.id, 0])));
  const [needName, setNeedName] = useState(false);
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sent, setSent] = useState<{ name: string; counts: Record<string, number> } | null>(null);

  const step = (id: string, d: number) => setCounts((c) => ({ ...c, [id]: clampHeads((c[id] ?? 0) + d) }));

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (!name.trim()) return setNeedName(true);
    setNeedName(false); setError(null); setSending(true);
    try {
      // The demo page has no Firebase: fake success, like the give form.
      if (eventId && project) await sendRsvp(project, eventId, { guestName: name, phone, replies: counts, note });
      setSent({ name: name.trim(), counts });
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not send");
    } finally {
      setSending(false);
    }
  }

  if (sent) {
    const yes = functions.filter((f) => (sent.counts[f.id] ?? 0) > 0);
    const no = functions.filter((f) => (sent.counts[f.id] ?? 0) === 0);
    return (
      <section aria-labelledby="rsvp" role="status" className="mt-8 rounded-[28px] border border-done/40 bg-card p-6 sm:p-8">
        <p className="inline-flex items-center gap-2 rounded-full bg-paper-2 px-3 py-1 text-base font-semibold text-done">
          <svg viewBox="0 0 24 24" aria-hidden className="size-4 fill-none stroke-current" strokeWidth={2.5} strokeLinecap="round" strokeLinejoin="round"><path d="m5 12 5 5 9-10" /></svg>
          RSVP sent
        </p>
        <h2 id="rsvp" className="mt-3 font-display text-3xl [overflow-wrap:anywhere]">Thanks, {sent.name}. See you there.</h2>
        <p className="mt-2 leading-7 text-ink-soft">
          {yes.map((f) => `${f.name}: ${sent.counts[f.id]} of you.`).join(" ")}
          {yes.length > 0 && no.length > 0 ? " " : ""}
          {no.length > 0 && `Not coming to ${no.map((f) => f.name.toLowerCase()).join(", ")}.`}
        </p>
        <button type="button" onClick={() => setSent(null)} className="press mt-2 inline-flex min-h-12 items-center font-semibold text-accent underline underline-offset-4">
          Change my reply
        </button>
      </section>
    );
  }

  const input = "min-h-12 w-full min-w-0 rounded-2xl border border-ink-soft/50 bg-paper px-4 text-base text-ink focus:border-ink";
  return (
    <form onSubmit={submit} noValidate aria-labelledby="rsvp" className="mt-8 rounded-[28px] border border-rule bg-card p-6 sm:p-8">
      <h2 id="rsvp" className="font-display text-3xl">Will you come?</h2>
      {deadline && <p className="mt-1 text-ink-soft">Please reply by {deadline}</p>}

      <label className="mt-6 grid max-w-sm grid-cols-[minmax(0,1fr)] gap-1 text-base text-ink-soft">
        Your name
        <input value={name} onChange={(e) => { setName(e.target.value); setNeedName(false); }} autoComplete="name" maxLength={40}
          aria-invalid={needName} aria-describedby={needName ? "rsvp-name-err" : undefined} className={input} />
      </label>
      {needName && <p id="rsvp-name-err" role="alert" className="mt-2 text-base text-ink">Add your name so they know who is coming.</p>}
      <label className="mt-4 grid max-w-sm grid-cols-[minmax(0,1fr)] gap-1 text-base text-ink-soft">
        Phone (optional)
        <input value={phone} onChange={(e) => setPhone(e.target.value)} inputMode="tel" autoComplete="tel" maxLength={15} className={input} />
      </label>

      <fieldset className="mt-6">
        <legend className="text-base text-ink-soft">How many of you will come to each function? Use 0 if none.</legend>
        <ul className="mt-2 grid gap-1">
          {functions.map((f) => (
            <li key={f.id} className="flex items-center justify-between gap-3 border-b border-rule py-2 last:border-0">
              <span id={`rsvp-${f.id}`} className="min-w-0 text-lg [overflow-wrap:anywhere]">{f.name}</span>
              <span role="group" aria-labelledby={`rsvp-${f.id}`} className="flex shrink-0 items-center gap-2">
                <button type="button" aria-label={`Fewer for ${f.name}`} disabled={(counts[f.id] ?? 0) <= 0} onClick={() => step(f.id, -1)}
                  className="press grid size-12 place-items-center rounded-full border border-rule bg-paper text-2xl disabled:opacity-40">&minus;</button>
                <output aria-live="polite" className="w-8 text-center text-xl font-semibold tabular-nums">{counts[f.id] ?? 0}</output>
                <button type="button" aria-label={`More for ${f.name}`} disabled={(counts[f.id] ?? 0) >= MAX_HEADS} onClick={() => step(f.id, 1)}
                  className="press grid size-12 place-items-center rounded-full border border-rule bg-paper text-2xl disabled:opacity-40">+</button>
              </span>
            </li>
          ))}
        </ul>
      </fieldset>

      <label className="mt-4 grid grid-cols-[minmax(0,1fr)] gap-1 text-base text-ink-soft">
        A note for the couple (optional)
        <textarea value={note} onChange={(e) => setNote(e.target.value)} maxLength={280} rows={2} className={`${input} py-3`} />
      </label>

      <button type="submit" disabled={sending}
        className="press mt-6 flex min-h-14 w-full items-center justify-center rounded-full bg-ink px-5 text-lg text-paper disabled:opacity-60">
        {sending ? "Sending…" : "Send RSVP"}
      </button>
      {error && <p role="alert" className="mt-2 text-base text-ink">{error}. Please try again.</p>}
      <p className="mt-4 text-base leading-6 text-ink-soft">Only the couple see your reply.</p>
    </form>
  );
}

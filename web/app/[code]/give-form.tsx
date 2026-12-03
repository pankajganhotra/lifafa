"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { sendClaim } from "@/lib/claim";
import { chipAmounts, noteFor, rupeesLabel, upiLink } from "@/lib/upi";

type Goal = { id: string; title: string };

export function GiveForm({ code, eventId, project, vpa, payeeName, couple, goals }: {
  code: string; eventId?: string; project?: string; vpa: string; payeeName: string; couple: string; goals: Goal[];
}) {
  const router = useRouter();
  const [sending, setSending] = useState(false);
  const [sendError, setSendError] = useState<string | null>(null);
  const [needName, setNeedName] = useState(false);
  const [goalId, setGoalId] = useState<string | null>(goals[0]?.id ?? null);
  const [chip, setChip] = useState<number | null>(chipAmounts[1]!);
  const [custom, setCustom] = useState("");
  const [name, setName] = useState("");
  const [opened, setOpened] = useState(false);
  const [desktop, setDesktop] = useState(false);
  const [qr, setQr] = useState<string | null>(null);

  const amountPaise = chip ?? Math.round(Number(custom.replace(/,/g, "")) * 100);
  const validAmount = Number.isFinite(amountPaise) && amountPaise >= 100 && amountPaise <= 50_000_000;
  const goalTitle = goals.find((g) => g.id === goalId)?.title ?? null;
  const link = useMemo(
    () => (validAmount ? upiLink({ vpa, payeeName, amountPaise, note: noteFor(name, couple, goalTitle) }) : null),
    [validAmount, vpa, payeeName, amountPaise, couple, name, goalTitle],
  );

  useEffect(() => setDesktop(!window.matchMedia("(pointer: coarse)").matches), []);
  useEffect(() => {
    if (!desktop || !link) return setQr(null);
    let live = true;
    import("qrcode").then((q) => q.toString(link, { type: "svg", margin: 1, color: { dark: "#2a1c12", light: "#fbf7f0" } })).then((s) => live && setQr(s));
    return () => { live = false; };
  }, [desktop, link]);

  // The demo page has no Firebase: fake success. On a write error the guest sees it and can still continue.
  async function letThemKnow() {
    if (sendError) return router.push(`/${code}/thanks`);
    if (!name.trim()) return setNeedName(true);
    setNeedName(false);
    setSending(true);
    try {
      if (eventId && project) await sendClaim(project, eventId, { guestName: name.trim(), amountPaise, goalId, note: "" });
      router.push(`/${code}/thanks`);
    } catch (e) {
      setSendError(e instanceof Error ? e.message : "Could not send");
      setSending(false);
    }
  }

  const chipClass = (on: boolean) =>
    `press min-h-12 rounded-full border px-4 text-base ${on ? "border-ink bg-ink text-paper" : "border-rule bg-card text-ink hover:border-ink"}`;

  return (
    <section aria-labelledby="give" className="mt-12 rounded-[28px] border border-rule bg-card p-6 sm:p-8">
      <h2 id="give" className="font-display text-3xl">Give your shagun</h2>

      {goals.length > 1 && (
        <fieldset className="mt-6">
          <legend className="text-sm text-ink-soft">Toward</legend>
          <div className="mt-2 flex flex-wrap gap-2">
            {goals.map((g) => (
              <button key={g.id} type="button" aria-pressed={goalId === g.id} onClick={() => setGoalId(g.id)} className={chipClass(goalId === g.id)}>
                {g.title}
              </button>
            ))}
            <button type="button" aria-pressed={goalId === null} onClick={() => setGoalId(null)} className={chipClass(goalId === null)}>
              Wherever it helps
            </button>
          </div>
        </fieldset>
      )}

      <fieldset className="mt-6">
        <legend className="text-sm text-ink-soft">Amount</legend>
        <div className="mt-2 flex flex-wrap gap-2">
          {chipAmounts.map((a) => (
            <button key={a} type="button" aria-pressed={chip === a} onClick={() => { setChip(a); setCustom(""); }} className={chipClass(chip === a)}>
              {rupeesLabel(a)}
            </button>
          ))}
          <label className={`${chipClass(chip === null)} flex items-center gap-1`}>
            <span aria-hidden>₹</span>
            <input
              inputMode="decimal" placeholder="Other" value={custom} aria-label="Other amount in rupees"
              onFocus={() => setChip(null)} onChange={(e) => { setChip(null); setCustom(e.target.value); }}
              className="w-20 min-w-0 bg-transparent outline-none placeholder:text-current placeholder:opacity-70"
            />
          </label>
        </div>
      </fieldset>

      <label className="mt-6 grid max-w-sm grid-cols-[minmax(0,1fr)] gap-1 text-sm text-ink-soft">
        Your name (goes in the payment note and to the couple)
        <input value={name} onChange={(e) => { setName(e.target.value); setNeedName(false); }} autoComplete="name" maxLength={40}
          className="min-h-12 w-full min-w-0 rounded-2xl border border-ink-soft/50 bg-paper px-4 text-base text-ink focus:border-ink" />
      </label>

      {desktop && qr ? (
        <div className="mt-8 mb-4 grid items-center gap-6 sm:grid-cols-[180px_1fr]">
          <div className="w-[180px] overflow-hidden rounded-2xl border border-rule" dangerouslySetInnerHTML={{ __html: qr }} />
          <p className="leading-7 text-ink-soft">
            Scan with any UPI app on your phone to pay {validAmount ? rupeesLabel(amountPaise) : ""} to <strong className="text-ink">{payeeName}</strong>
            {" "}({vpa}). 
          </p>
        </div>
      ) : (
        <a
          href={link ?? undefined} aria-disabled={!link} onClick={() => setOpened(true)}
          className={`press mt-8 flex min-h-14 w-full items-center justify-center rounded-full px-5 py-3 text-center text-lg leading-snug [overflow-wrap:anywhere] ${link ? "bg-accent text-accent-ink" : "pointer-events-none bg-rule text-ink-soft"}`}
        >
          {validAmount ? `Pay ${rupeesLabel(amountPaise)} with UPI` : "Choose an amount"}
        </a>
      )}

      {(opened || desktop) && (
        <>
          <button type="button" onClick={letThemKnow} disabled={sending || !validAmount}
            className="press mt-3 flex min-h-12 w-full items-center justify-center rounded-full border border-ink text-base disabled:opacity-60">
            {sending ? "Sending…" : sendError ? "Continue" : "I\u2019ve paid, let them know"}
          </button>
          {needName && <p role="alert" className="mt-2 text-sm text-ink">So they know who it&rsquo;s from, add your name above.</p>}
          {sendError && <p role="alert" className="mt-2 text-sm text-ink">{sendError}. Your payment is not affected.</p>}
          <Link href={`/${code}/thanks`} prefetch={false} className="mt-3 block text-center text-sm text-ink-soft underline underline-offset-4">Skip</Link>
        </>
      )}

      <p className="mt-6 text-sm leading-6 text-ink-soft">
        Your UPI app pays {payeeName} directly. Shagun Lifafa never holds money. If you tap &ldquo;I&rsquo;ve paid, let them know&rdquo;, your name and the amount are sent to the couple so they can thank you.
      </p>
    </section>
  );
}

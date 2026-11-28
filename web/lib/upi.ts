// UPI deep links: the guest's own UPI app pays the couple directly; nothing passes through us.
const VPA = /^[a-z0-9._-]{2,50}@[a-z][a-z0-9.-]{1,30}$/i;

export const isValidVpa = (vpa: string) => VPA.test(vpa.trim());

const enc = (s: string) => encodeURIComponent(s);

export function upiLink({ vpa, payeeName, amountPaise, note }: { vpa: string; payeeName: string; amountPaise: number; note: string }): string {
  if (!isValidVpa(vpa)) throw new Error("Invalid UPI ID");
  const am = (amountPaise / 100).toFixed(2);
  return `upi://pay?pa=${enc(vpa.trim())}&pn=${enc(payeeName)}&am=${am}&tn=${enc(note.slice(0, 50))}&cu=INR`;
}

export const chipAmounts = [50100, 110000, 210000, 510000];

export function rupeesLabel(paise: number): string {
  const r = String(Math.floor(paise / 100));
  const head = r.slice(0, -3).replace(/\B(?=(\d{2})+(?!\d))/g, ",");
  return `₹${head ? `${head},${r.slice(-3)}` : r}`;
}

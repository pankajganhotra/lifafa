// All money is integer paise. Guests type rupees, possibly with Indian grouping ("1,10,000").
export const MIN_PLEDGE_PAISE = 100;
export const MAX_PLEDGE_PAISE = 500_000 * 100;

export function parseRupeesToPaise(input: string): number {
  const s = input.trim().replace(/,/g, "");
  if (!/^\d+(\.\d{1,2})?$/.test(s)) throw new RangeError("Enter an amount in rupees, like 1100 or 1100.50");
  const [whole, frac = ""] = s.split(".");
  const paise = Number(whole) * 100 + Number(frac.padEnd(2, "0"));
  if (paise < MIN_PLEDGE_PAISE) throw new RangeError("The amount must be at least ₹1");
  if (paise > MAX_PLEDGE_PAISE) throw new RangeError("The amount can be at most ₹5,00,000");
  return paise;
}

export function formatInr(paise: number): string {
  const rupees = Math.floor(paise / 100);
  const rest = paise % 100;
  const s = String(rupees);
  const last3 = s.slice(-3);
  const head = s.slice(0, -3).replace(/\B(?=(\d{2})+(?!\d))/g, ",");
  return `₹${head ? `${head},${last3}` : last3}${rest ? `.${String(rest).padStart(2, "0")}` : ""}`;
}

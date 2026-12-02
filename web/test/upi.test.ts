import { describe, expect, it } from "vitest";
import { noteFor, upiLink, isValidVpa, chipAmounts, rupeesLabel } from "../lib/upi";

describe("isValidVpa", () => {
  it("accepts handle@bank ids", () => {
    for (const v of ["kabir@okaxis", "kabir.mehta@ybl", "98765@paytm"]) expect(isValidVpa(v)).toBe(true);
  });
  it("rejects malformed ids", () => {
    for (const v of ["kabir", "@okaxis", "ka@b@c", "k@", "a b@okaxis", "x".repeat(60) + "@ok"]) expect(isValidVpa(v)).toBe(false);
  });
});

describe("upiLink", () => {
  it("builds the exact upi:// payload", () => {
    expect(upiLink({ vpa: "kabir@okaxis", payeeName: "Kabir Mehta", amountPaise: 110000, note: "Shagun for Aisha & Kabir" }))
      .toBe("upi://pay?pa=kabir%40okaxis&pn=Kabir%20Mehta&am=1100.00&tn=Shagun%20for%20Aisha%20%26%20Kabir&cu=INR");
  });
  it("trims the note to 50 characters", () => {
    const link = upiLink({ vpa: "ab@okaxis", payeeName: "A", amountPaise: 100, note: "x".repeat(80) });
    expect(decodeURIComponent(new URL(link.replace("upi://", "https://u/")).searchParams.get("tn")!)).toHaveLength(50);
  });
  it("refuses an invalid VPA instead of building a link", () => {
    expect(() => upiLink({ vpa: "nope", payeeName: "A", amountPaise: 100, note: "" })).toThrow();
  });
});

describe("chips", () => {
  it("are the shagun amounts ending in one", () => {
    expect(chipAmounts.map(rupeesLabel)).toEqual(["₹501", "₹1,100", "₹2,100", "₹5,100"]);
  });
});

describe("noteFor", () => {
  it("keeps today's text without a goal", () => {
    expect(noteFor("", "Aisha & Kabir")).toBe("Shagun for Aisha & Kabir");
    expect(noteFor("Rohit", "A & K", null)).toBe("Shagun from Rohit");
  });
  it("adds the goal title", () => {
    expect(noteFor("Rohit", "A & K", "Honeymoon")).toBe("Shagun from Rohit · Honeymoon");
  });
  it("never exceeds 50 chars and shortens the goal first", () => {
    const n = noteFor("Sunita Aunty", "A & K", "Honeymoon in Europe with a very long title");
    expect(n.length).toBeLessThanOrEqual(50);
    expect(n.startsWith("Shagun from Sunita Aunty · Honeymoon")).toBe(true);
    expect(n.endsWith("…")).toBe(true);
    expect(noteFor("x".repeat(60), "c", "Goal").length).toBeLessThanOrEqual(50);
  });
});

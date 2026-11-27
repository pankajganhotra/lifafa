import { describe, expect, it } from "vitest";
import { formatInr, parseRupeesToPaise, MAX_PLEDGE_PAISE } from "../src/money.js";

describe("parseRupeesToPaise", () => {
  it("parses whole rupees", () => expect(parseRupeesToPaise("501")).toBe(50100));
  it("parses Indian grouping", () => expect(parseRupeesToPaise("1,10,000")).toBe(11000000));
  it("parses two decimals", () => expect(parseRupeesToPaise("1100.50")).toBe(110050));
  it("rejects zero, negatives and junk", () => {
    for (const v of ["0", "-5", "abc", "", "1.234", "1e3"]) expect(() => parseRupeesToPaise(v)).toThrow();
  });
  it("rejects amounts above the pledge cap", () => {
    expect(() => parseRupeesToPaise("500001")).toThrow();
    expect(parseRupeesToPaise("500000")).toBe(MAX_PLEDGE_PAISE);
  });
});

describe("formatInr", () => {
  it("uses Indian digit grouping", () => {
    expect(formatInr(11000000)).toBe("₹1,10,000");
    expect(formatInr(50100)).toBe("₹501");
    expect(formatInr(110050)).toBe("₹1,100.50");
  });
});

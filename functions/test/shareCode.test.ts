import { describe, expect, it } from "vitest";
import { newShareCode, uniqueShareCode, SHARE_CODE_ALPHABET } from "../src/shareCode.js";

describe("share codes", () => {
  it("are 9 Crockford base32 characters", () => {
    for (let i = 0; i < 200; i++) {
      const c = newShareCode();
      expect(c).toHaveLength(9);
      for (const ch of c) expect(SHARE_CODE_ALPHABET).toContain(ch);
    }
  });
  it("retries on collision", async () => {
    const taken = new Set<string>();
    let calls = 0;
    const gen = () => (calls++ < 2 ? "AAAAAAAAA" : "BBBBBBBBB");
    taken.add("AAAAAAAAA");
    const code = await uniqueShareCode(async (c) => taken.has(c), gen);
    expect(code).toBe("BBBBBBBBB");
  });
  it("gives up after too many collisions", async () => {
    await expect(uniqueShareCode(async () => true, () => "AAAAAAAAA")).rejects.toThrow();
  });
});

import { describe, expect, it, vi } from "vitest";
import { sendClaim } from "../lib/claim";

describe("sendClaim", () => {
  it("commits one create with exactly the claim fields and a server timestamp", async () => {
    const f = vi.fn(async () => new Response("{}", { status: 200 }));
    await sendClaim("tvc-lifafa", "e1", { guestName: "Sunita", amountPaise: 210000, goalId: "g1", note: "" }, f as unknown as typeof fetch);
    const [url, init] = f.mock.calls[0] as unknown as [string, RequestInit];
    expect(url).toBe("https://firestore.googleapis.com/v1/projects/tvc-lifafa/databases/(default)/documents:commit");
    const w = JSON.parse(init.body as string).writes[0];
    expect(w.update.name).toMatch(/^projects\/tvc-lifafa\/databases\/\(default\)\/documents\/events\/e1\/claims\/[0-9a-f-]{36}$/);
    expect(w.update.fields).toEqual({
      guestName: { stringValue: "Sunita" }, amountPaise: { integerValue: "210000" }, goalId: { stringValue: "g1" }, note: { stringValue: "" },
    });
    expect(w.updateTransforms).toEqual([{ fieldPath: "createdAt", setToServerValue: "REQUEST_TIME" }]);
    expect(w.currentDocument).toEqual({ exists: false });
  });
  it("sends a null goal, and throws on a rejected write", async () => {
    const f = vi.fn(async () => new Response("{}", { status: 403 }));
    await expect(sendClaim("p", "e", { guestName: "A", amountPaise: 100, goalId: null, note: "" }, f as unknown as typeof fetch)).rejects.toThrow("403");
    expect(JSON.parse((f.mock.calls[0] as unknown as [string, RequestInit])[1].body as string).writes[0].update.fields.goalId).toEqual({ nullValue: null });
  });
});

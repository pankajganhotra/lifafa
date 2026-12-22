import { describe, expect, it, vi } from "vitest";
import { clampHeads, sendRsvp } from "../lib/rsvp";
import { designOf, isInvite, mapsHref, whenLabel } from "../lib/invite";

describe("sendRsvp", () => {
  it("commits one create with exactly the RSVP fields and a server timestamp", async () => {
    const f = vi.fn(async () => new Response("{}", { status: 200 }));
    await sendRsvp("tvc-lifafa", "e1", { guestName: " Neha ", phone: "", replies: { f1: 3, f2: 0, f3: 99 }, note: "" }, f as unknown as typeof fetch);
    const w = JSON.parse((f.mock.calls[0] as unknown as [string, RequestInit])[1].body as string).writes[0];
    expect(w.update.name).toMatch(/\/events\/e1\/rsvps\/[0-9a-f-]{36}$/);
    expect(Object.keys(w.update.fields).sort()).toEqual(["guestName", "note", "replies"]);
    expect(w.update.fields.guestName).toEqual({ stringValue: "Neha" });
    expect(w.update.fields.replies.mapValue.fields).toEqual({ f1: { integerValue: "3" }, f2: { integerValue: "0" }, f3: { integerValue: "20" } });
    expect(w.updateTransforms).toEqual([{ fieldPath: "createdAt", setToServerValue: "REQUEST_TIME" }]);
    expect(w.currentDocument).toEqual({ exists: false });
  });
  it("sends the phone only when given, and throws on a rejected write", async () => {
    const f = vi.fn(async () => new Response("{}", { status: 403 }));
    await expect(sendRsvp("p", "e", { guestName: "A", phone: "98", replies: {}, note: "" }, f as unknown as typeof fetch)).rejects.toThrow("403");
    expect(JSON.parse((f.mock.calls[0] as unknown as [string, RequestInit])[1].body as string).writes[0].update.fields.phone).toEqual({ stringValue: "98" });
  });
  it("clamps head counts to 0..20", () => {
    expect([clampHeads(-3), clampHeads(7.9), clampHeads(21), clampHeads(NaN)]).toEqual([0, 7, 20, 0]);
  });
});

describe("invite helpers", () => {
  it("formats the function time", () => {
    expect(whenLabel("2027-02-12", "20:00")).toBe("Fri 12 Feb, 8 pm");
    expect(whenLabel("2027-02-13", "09:30")).toBe("Sat 13 Feb, 9:30 am");
    expect(whenLabel("", "")).toBe("");
  });
  it("uses the host's http(s) Maps link, else a venue search, never javascript:", () => {
    expect(mapsHref({ mapsUrl: "https://maps.app.goo.gl/x", venue: "V" })).toBe("https://maps.app.goo.gl/x");
    expect(mapsHref({ mapsUrl: "javascript:alert(1)", venue: "Rose Garden" })).toBe("https://www.google.com/maps/search/?api=1&query=Rose%20Garden");
    expect(mapsHref({})).toBeNull();
  });
  it("old snapshots are not invites; unknown designs fall back", () => {
    expect(isInvite({})).toBe(false);
    expect(isInvite({ functions: [] })).toBe(false);
    expect(isInvite({ design: "peacock" })).toBe(true);
    expect(designOf("nope")).toBeNull();
  });
});

import { beforeEach, describe, expect, it } from "vitest";
import { MemoryStore } from "../src/memoryStore.js";
import { pledge, PledgeError } from "../src/pledge.js";
import { setContributionStatus } from "../src/register.js";

let store: MemoryStore;
const notified: string[] = [];
const deps = () => ({ store, now: () => new Date("2026-12-01T10:00:00Z"), notify: async (eventId: string, guest: string) => { notified.push(`${eventId}:${guest}`); } });

beforeEach(async () => {
  store = new MemoryStore();
  notified.length = 0;
  await store.putEvent({ id: "e1", ownerUid: "u1", coHostUids: [], shareCode: "K7Q2M9XPA", status: "live" });
  await store.putGoal("e1", { id: "g1", targetPaise: 30000000, confirmedPaise: 0 });
});

const base = { shareCode: "K7Q2M9XPA", goalId: "g1", guestName: "Sunita Aunty", amount: "2100", message: "Bless you both", ip: "1.2.3.4" };

describe("pledge", () => {
  it("stores a pending contribution and notifies the couple once", async () => {
    const { id } = await pledge(base, deps());
    const c = await store.getContribution("e1", id);
    expect(c).toMatchObject({ status: "pending", amountPaise: 210000, guestName: "Sunita Aunty", goalId: "g1", channel: "upi" });
    expect(notified).toEqual(["e1:Sunita Aunty"]);
  });
  it("strips HTML and trims the message to 280 characters", async () => {
    const { id } = await pledge({ ...base, message: "<b>hi</b> " + "x".repeat(400) }, deps());
    const c = await store.getContribution("e1", id);
    expect(c!.message.startsWith("hi ")).toBe(true);
    expect(c!.message).toHaveLength(280);
  });
  it("rejects unknown codes, ended events and unknown goals", async () => {
    await expect(pledge({ ...base, shareCode: "ZZZZZZZZZ" }, deps())).rejects.toMatchObject({ status: 404 });
    await expect(pledge({ ...base, goalId: "nope" }, deps())).rejects.toMatchObject({ status: 400 });
    await store.putEvent({ id: "e1", ownerUid: "u1", coHostUids: [], shareCode: "K7Q2M9XPA", status: "ended" });
    await expect(pledge(base, deps())).rejects.toMatchObject({ status: 410 });
  });
  it("rejects a missing name and bad amounts", async () => {
    await expect(pledge({ ...base, guestName: "  " }, deps())).rejects.toBeInstanceOf(PledgeError);
    await expect(pledge({ ...base, amount: "0" }, deps())).rejects.toMatchObject({ status: 400 });
  });
  it("rate-limits five pledges a minute per IP per code", async () => {
    for (let i = 0; i < 5; i++) await pledge(base, deps());
    await expect(pledge(base, deps())).rejects.toMatchObject({ status: 429 });
    await expect(pledge({ ...base, ip: "5.6.7.8" }, deps())).resolves.toBeTruthy();
  });
});

describe("confirm and reject", () => {
  it("adds once on confirm, subtracts on reject, and ignores repeats", async () => {
    const { id } = await pledge(base, deps());
    await setContributionStatus(store, "e1", id, "confirmed");
    await setContributionStatus(store, "e1", id, "confirmed");
    expect((await store.getGoal("e1", "g1"))!.confirmedPaise).toBe(210000);
    await setContributionStatus(store, "e1", id, "rejected");
    expect((await store.getGoal("e1", "g1"))!.confirmedPaise).toBe(0);
  });
  it("counts cash gifts without a goal towards no goal", async () => {
    const { id } = await pledge({ ...base, goalId: null }, deps());
    await setContributionStatus(store, "e1", id, "confirmed");
    expect((await store.getGoal("e1", "g1"))!.confirmedPaise).toBe(0);
  });
});

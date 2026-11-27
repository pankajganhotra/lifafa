import { describe, expect, it } from "vitest";
import { buildSnapshot } from "../src/snapshot.js";

const event = {
  id: "e1", ownerUid: "u1", coHostUids: [] as string[], shareCode: "K7Q2M9XPA", title: "Aisha & Kabir", coupleNames: "Aisha & Kabir",
  type: "wedding" as const, date: "2027-02-14", vpa: "kabir@okaxis", payeeName: "Kabir Mehta",
  status: "live" as const, showTotals: false, thankYou: "Thank you for blessing us!",
};
const goals = [
  { id: "g1", title: "Honeymoon in Europe", icon: "plane", order: 1, targetPaise: 30000000, confirmedPaise: 2400000 },
  { id: "g2", title: "First home down payment", icon: "home", order: 0, targetPaise: 100000000, confirmedPaise: 120000000 },
];

describe("buildSnapshot", () => {
  it("floors and caps percentages and orders goals", () => {
    const s = buildSnapshot(event, goals);
    expect(s.goals.map((g) => [g.id, g.pctFunded])).toEqual([["g2", 100], ["g1", 8]]);
  });
  it("never carries amounts when totals are hidden", () => {
    const json = JSON.stringify(buildSnapshot(event, goals));
    expect(json).not.toMatch(/Paise|paise|amount/i);
    expect(Object.keys(buildSnapshot(event, goals).goals[0]!).sort()).toEqual(["icon", "id", "pctFunded", "title"]);
  });
  it("adds goal totals only when the couple turns them on", () => {
    const s = buildSnapshot({ ...event, showTotals: true }, goals);
    expect(s.goals[1]).toMatchObject({ confirmedPaise: 2400000, targetPaise: 30000000 });
  });
});

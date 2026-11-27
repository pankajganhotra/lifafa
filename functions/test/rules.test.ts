import { readFileSync } from "node:fs";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";
import { assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment } from "@firebase/rules-unit-testing";
import { doc, getDoc, setDoc, updateDoc, deleteDoc } from "firebase/firestore";

// Runs only against the Firestore emulator (CI: `firebase emulators:exec`).
const run = process.env.FIRESTORE_EMULATOR_HOST ? describe : describe.skip;
let env: RulesTestEnvironment;

run("firestore rules", () => {
  beforeAll(async () => {
    env = await initializeTestEnvironment({ projectId: "demo-lifafa", firestore: { rules: readFileSync("../firestore.rules", "utf8") } });
  });
  afterAll(async () => env?.cleanup());
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "events/e1"), { ownerUid: "owner", coHostUids: ["cohost"], vpa: "kabir@okaxis", title: "A & K" });
      await setDoc(doc(db, "events/e1/goals/g1"), { title: "Honeymoon", targetPaise: 100, confirmedPaise: 0 });
      await setDoc(doc(db, "events/e1/contributions/c1"), { guestName: "S", amountPaise: 100, status: "pending", channel: "upi" });
      await setDoc(doc(db, "publicSnapshots/K7Q2M9XPA"), { coupleNames: "A & K", goals: [] });
    });
  });

  const as = (uid: string | null) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

  it("anyone reads a public snapshot; nobody writes one", async () => {
    await assertSucceeds(getDoc(doc(as(null), "publicSnapshots/K7Q2M9XPA")));
    await assertFails(setDoc(doc(as("owner"), "publicSnapshots/K7Q2M9XPA"), { coupleNames: "x" }));
  });
  it("strangers read nothing under events", async () => {
    await assertFails(getDoc(doc(as("stranger"), "events/e1")));
    await assertFails(getDoc(doc(as("stranger"), "events/e1/contributions/c1")));
    await assertFails(getDoc(doc(as(null), "events/e1/goals/g1")));
  });
  it("owner and co-host read the register", async () => {
    await assertSucceeds(getDoc(doc(as("owner"), "events/e1/contributions/c1")));
    await assertSucceeds(getDoc(doc(as("cohost"), "events/e1/contributions/c1")));
  });
  it("a co-host cannot change the UPI ID; the owner can", async () => {
    await assertFails(updateDoc(doc(as("cohost"), "events/e1"), { vpa: "thief@ybl" }));
    await assertSucceeds(updateDoc(doc(as("cohost"), "events/e1"), { title: "Aisha & Kabir" }));
    await assertSucceeds(updateDoc(doc(as("owner"), "events/e1"), { vpa: "kabir@ybl" }));
  });
  it("nobody edits contribution status or goal totals from a client", async () => {
    await assertFails(updateDoc(doc(as("owner"), "events/e1/contributions/c1"), { status: "confirmed" }));
    await assertFails(deleteDoc(doc(as("owner"), "events/e1/contributions/c1")));
    await assertFails(updateDoc(doc(as("owner"), "events/e1/goals/g1"), { confirmedPaise: 999 }));
  });
  it("hosts may add cash entries but not UPI pledges", async () => {
    await assertSucceeds(setDoc(doc(as("cohost"), "events/e1/contributions/c2"), { channel: "cash", status: "pending", guestName: "Mama", amountPaise: 110000 }));
    await assertFails(setDoc(doc(as("cohost"), "events/e1/contributions/c3"), { channel: "upi", status: "pending", guestName: "X", amountPaise: 100 }));
  });
});

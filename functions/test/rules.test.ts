import { readFileSync } from "node:fs";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";
import { assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment } from "@firebase/rules-unit-testing";
import { collection, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, deleteDoc, where } from "firebase/firestore";

// Runs only against the Firestore emulator (CI: `firebase emulators:exec`).
const run = process.env.FIRESTORE_EMULATOR_HOST ? describe : describe.skip;
let env: RulesTestEnvironment;
const snap = { eventId: "e1", shareCode: "K7Q2M9XPA", coupleNames: "A & K", status: "live", goals: [{ id: "g1", title: "Honeymoon", icon: "plane", pctFunded: 8 }] };

run("firestore rules", () => {
  beforeAll(async () => {
    env = await initializeTestEnvironment({ projectId: "demo-lifafa", firestore: { rules: readFileSync("../firestore.rules", "utf8") } });
  });
  afterAll(async () => env?.cleanup());
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "events/e1"), { ownerUid: "owner", coHostUids: ["cohost"], vpa: "kabir@okaxis", title: "A & K", shareCode: "K7Q2M9XPA" });
      await setDoc(doc(db, "events/e1/goals/g1"), { title: "Honeymoon", targetPaise: 100, confirmedPaise: 0 });
      await setDoc(doc(db, "events/e1/contributions/c1"), { guestName: "S", amountPaise: 100, status: "confirmed", channel: "upi" });
    });
  });

  const as = (uid: string | null) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

  // The home screen runs exactly this query. Rules are not filters: a list rule built on get() of the same
  // doc is rejected outright, so the home screen showed a permission error instead of the wishlists.
  it("the owner lists their own events (the home screen query); nobody lists another's", async () => {
    await assertSucceeds(getDocs(query(collection(as("owner"), "events"), where("ownerUid", "==", "owner"))));
    await assertFails(getDocs(query(collection(as("stranger"), "events"), where("ownerUid", "==", "owner"))));
  });
  // The exact createEvent flow: check the code is free via publicSnapshots, then write the draft event.
  it("a fresh user creates an event (share-code check + write)", async () => {
    const db = as("newuser");
    await assertSucceeds(getDoc(doc(db, "publicSnapshots/ABCDEFGHJ")));
    await assertSucceeds(setDoc(doc(db, "events/new1"), { ownerUid: "newuser", coHostUids: [], shareCode: "ABCDEFGHJ", type: "wedding" }));
    await assertFails(getDocs(query(collection(db, "events"), where("shareCode", "==", "K7Q2M9XPA"))));
  });
  it("the owner publishes the snapshot for their own share code; anyone reads it", async () => {
    await assertSucceeds(setDoc(doc(as("owner"), "publicSnapshots/K7Q2M9XPA"), snap));
    await assertSucceeds(getDoc(doc(as(null), "publicSnapshots/K7Q2M9XPA")));
  });
  it("nobody else writes it, and not under another code", async () => {
    await assertFails(setDoc(doc(as("cohost"), "publicSnapshots/K7Q2M9XPA"), snap));
    await assertFails(setDoc(doc(as("stranger"), "publicSnapshots/K7Q2M9XPA"), snap));
    await assertFails(setDoc(doc(as("owner"), "publicSnapshots/ZZZZZZZZZ"), { ...snap, shareCode: "ZZZZZZZZZ" }));
  });
  it("the snapshot cannot carry extra fields such as guest names", async () => {
    await assertFails(setDoc(doc(as("owner"), "publicSnapshots/K7Q2M9XPA"), { ...snap, guests: ["Sunita"] }));
  });
  it("strangers read nothing under events", async () => {
    await assertFails(getDoc(doc(as("stranger"), "events/e1")));
    await assertFails(getDoc(doc(as("stranger"), "events/e1/contributions/c1")));
    await assertFails(getDoc(doc(as(null), "events/e1/goals/g1")));
  });
  it("hosts keep the register by hand", async () => {
    await assertSucceeds(getDoc(doc(as("cohost"), "events/e1/contributions/c1")));
    await assertSucceeds(setDoc(doc(as("cohost"), "events/e1/contributions/c2"), { channel: "cash", status: "confirmed", guestName: "Mama", amountPaise: 110000 }));
    await assertSucceeds(updateDoc(doc(as("owner"), "events/e1/contributions/c1"), { status: "confirmed", amountPaise: 210000 }));
    await assertSucceeds(deleteDoc(doc(as("owner"), "events/e1/contributions/c1")));
    await assertFails(setDoc(doc(as("stranger"), "events/e1/contributions/c3"), { channel: "upi", status: "confirmed", guestName: "X", amountPaise: 100 }));
  });
  it("a co-host cannot change the UPI ID; the owner can", async () => {
    await assertFails(updateDoc(doc(as("cohost"), "events/e1"), { vpa: "thief@ybl" }));
    await assertSucceeds(updateDoc(doc(as("cohost"), "events/e1"), { title: "Aisha & Kabir" }));
    await assertSucceeds(updateDoc(doc(as("owner"), "events/e1"), { vpa: "kabir@ybl" }));
  });

  describe("guest claims", () => {
    const claim = () => ({ guestName: "Sunita", amountPaise: 210000, goalId: "g1", note: "Congrats", createdAt: serverTimestamp() });
    beforeEach(async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        await setDoc(doc(db, "events/e1"), { ownerUid: "owner", coHostUids: ["cohost"], vpa: "kabir@okaxis", title: "A & K", shareCode: "K7Q2M9XPA", status: "live" });
        await setDoc(doc(db, "events/e2"), { ownerUid: "owner", coHostUids: [], status: "draft" });
        await setDoc(doc(db, "events/e1/claims/k1"), { guestName: "Sunita", amountPaise: 100, goalId: null, note: "", createdAt: new Date() });
      });
    });
    it("an anonymous guest creates a claim on a live event", async () => {
      await assertSucceeds(setDoc(doc(as(null), "events/e1/claims/n1"), claim()));
      await assertSucceeds(setDoc(doc(as(null), "events/e1/claims/n2"), { ...claim(), goalId: null, note: "" }));
    });
    it("a claim on a draft event fails", async () => {
      await assertFails(setDoc(doc(as(null), "events/e2/claims/n1"), claim()));
    });
    it("extra fields, a bad name, a bad amount or a forged time fail", async () => {
      const db = as(null);
      await assertFails(setDoc(doc(db, "events/e1/claims/x1"), { ...claim(), channel: "upi" }));
      await assertFails(setDoc(doc(db, "events/e1/claims/x2"), { ...claim(), guestName: "" }));
      await assertFails(setDoc(doc(db, "events/e1/claims/x3"), { ...claim(), guestName: "n".repeat(41) }));
      await assertFails(setDoc(doc(db, "events/e1/claims/x4"), { ...claim(), amountPaise: 99 }));
      await assertFails(setDoc(doc(db, "events/e1/claims/x5"), { ...claim(), amountPaise: 50_000_001 }));
      await assertFails(setDoc(doc(db, "events/e1/claims/x6"), { ...claim(), amountPaise: 100.5 }));
      await assertFails(setDoc(doc(db, "events/e1/claims/x7"), { ...claim(), note: "n".repeat(281) }));
      await assertFails(setDoc(doc(db, "events/e1/claims/x8"), { ...claim(), createdAt: new Date(0) }));
    });
    it("a guest cannot read, change or delete a claim", async () => {
      await assertFails(getDoc(doc(as(null), "events/e1/claims/k1")));
      await assertFails(getDocs(collection(as(null), "events/e1/claims")));
      await assertFails(updateDoc(doc(as(null), "events/e1/claims/k1"), { amountPaise: 999999 }));
      await assertFails(deleteDoc(doc(as(null), "events/e1/claims/k1")));
      await assertFails(getDoc(doc(as("stranger"), "events/e1/claims/k1")));
    });
    it("hosts read and delete claims", async () => {
      await assertSucceeds(getDocs(collection(as("cohost"), "events/e1/claims")));
      await assertSucceeds(deleteDoc(doc(as("owner"), "events/e1/claims/k1")));
    });
  });
  describe("site signups", () => {
    const su = () => ({ email: "a@b.in", product: "kafila-run", source: "hero", createdAt: serverTimestamp() });
    it("anyone adds a signup for a known product", async () => {
      await assertSucceeds(setDoc(doc(as(null), "siteSignups/s1"), su()));
      await assertSucceeds(setDoc(doc(as(null), "siteSignups/s2"), { ...su(), product: "openpace" }));
    });
    it("bad email, unknown product, extra fields or a forged time fail", async () => {
      const db = as(null);
      await assertFails(setDoc(doc(db, "siteSignups/x1"), { ...su(), email: "not-an-email" }));
      await assertFails(setDoc(doc(db, "siteSignups/x2"), { ...su(), product: "drape" }));
      await assertFails(setDoc(doc(db, "siteSignups/x3"), { ...su(), name: "A" }));
      await assertFails(setDoc(doc(db, "siteSignups/x4"), { ...su(), createdAt: new Date(0) }));
    });
    it("nobody reads, lists, changes or deletes signups", async () => {
      await env.withSecurityRulesDisabled(async (ctx) => { await setDoc(doc(ctx.firestore(), "siteSignups/k1"), { email: "a@b.in" }); });
      await assertFails(getDoc(doc(as(null), "siteSignups/k1")));
      await assertFails(getDocs(collection(as("owner"), "siteSignups")));
      await assertFails(updateDoc(doc(as(null), "siteSignups/k1"), { email: "c@d.in" }));
      await assertFails(deleteDoc(doc(as("owner"), "siteSignups/k1")));
    });
  });

  describe("inviteWaitlist", () => {
    const w = () => ({ name: "Aisha", contact: "aisha@example.in", contactKind: "email", weddingMonth: "2027-02", guests: 250, payNow: "maybe", source: "reddit", createdAt: serverTimestamp() });
    it("anyone can add a waitlist entry with email or WhatsApp", async () => {
      await assertSucceeds(setDoc(doc(as(null), "inviteWaitlist/w1"), w()));
      await assertSucceeds(setDoc(doc(as(null), "inviteWaitlist/w2"), { ...w(), contact: "+919876543210", contactKind: "whatsapp", payNow: "yes" }));
    });
    it("bad contact, month, guests, answer, extra fields or a forged time fail", async () => {
      const db = as(null);
      await assertFails(setDoc(doc(db, "inviteWaitlist/x1"), { ...w(), contact: "not-an-email" }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/x2"), { ...w(), contactKind: "whatsapp" }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/x3"), { ...w(), weddingMonth: "2027-13" }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/x4"), { ...w(), guests: 0 }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/x5"), { ...w(), guests: 2.5 }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/x6"), { ...w(), payNow: "sure" }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/x7"), { ...w(), email: "a@b.in" }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/x8"), { ...w(), createdAt: new Date(0) }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/x9"), { ...w(), name: "" }));
    });
    it("nobody reads, lists, changes or deletes entries", async () => {
      await env.withSecurityRulesDisabled(async (ctx) => { await setDoc(doc(ctx.firestore(), "inviteWaitlist/k1"), { name: "A" }); });
      await assertFails(getDoc(doc(as(null), "inviteWaitlist/k1")));
      await assertFails(getDocs(collection(as("owner"), "inviteWaitlist")));
      await assertFails(updateDoc(doc(as(null), "inviteWaitlist/k1"), { name: "B" }));
      await assertFails(deleteDoc(doc(as("owner"), "inviteWaitlist/k1")));
    });
  });
});

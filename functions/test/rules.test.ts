import { readFileSync } from "node:fs";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";
import { assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment } from "@firebase/rules-unit-testing";
import { collection, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, deleteDoc, where, writeBatch } from "firebase/firestore";

// Runs only against the Firestore emulator (CI: `firebase emulators:exec`).
const run = process.env.FIRESTORE_EMULATOR_HOST ? describe : describe.skip;
let env: RulesTestEnvironment;
const snap = { eventId: "e1", shareCode: "K7Q2M9XPA", coupleNames: "A & K", vpa: "kabir@okaxis", payeeName: "Kabir Mehta", status: "live", goals: [{ id: "g1", title: "Honeymoon", icon: "plane", pctFunded: 8 }] };

run("firestore rules", () => {
  beforeAll(async () => {
    env = await initializeTestEnvironment({ projectId: "demo-lifafa", firestore: { rules: readFileSync("../firestore.rules", "utf8") } });
  });
  afterAll(async () => env?.cleanup());
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "events/e1"), { ownerUid: "owner", coHostUids: ["cohost"], vpa: "kabir@okaxis", payeeName: "Kabir Mehta", title: "A & K", shareCode: "K7Q2M9XPA" });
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
  it("strangers cannot write it, nor can a co-host change the UPI ID in it, nor any host use another code", async () => {
    await assertSucceeds(setDoc(doc(as("cohost"), "publicSnapshots/K7Q2M9XPA"), snap));
    await assertFails(setDoc(doc(as("cohost"), "publicSnapshots/K7Q2M9XPA"), { ...snap, vpa: "thief@ybl" }));
    await assertFails(setDoc(doc(as("stranger"), "publicSnapshots/K7Q2M9XPA"), snap));
    await assertFails(setDoc(doc(as("owner"), "publicSnapshots/ZZZZZZZZZ"), { ...snap, shareCode: "ZZZZZZZZZ" }));
  });
  describe("a page stays with its event", () => {
    const CODE = "K7Q2M9XPA", fake = { ...snap, eventId: "evil", vpa: "thief@ybl", payeeName: "Thief" };
    const evil = { ownerUid: "thief", coHostUids: [], vpa: "thief@ybl", payeeName: "Thief", shareCode: CODE };
    const make = (uid: string, id: string, code: string) => {
      const db = as(uid), b = writeBatch(db);
      b.set(doc(db, `events/${id}`), { ownerUid: uid, coHostUids: [], shareCode: code, vpa: "a@b", payeeName: "A" });
      b.set(doc(db, `shareCodes/${code}`), { eventId: id });
      return b.commit();
    };
    it("a stranger with an event of the same code cannot take the page over", async () => {
      await assertSucceeds(setDoc(doc(as("owner"), `publicSnapshots/${CODE}`), snap));
      await assertSucceeds(setDoc(doc(as("thief"), "events/evil"), evil));
      await assertFails(setDoc(doc(as("thief"), `publicSnapshots/${CODE}`), fake));
      await assertFails(deleteDoc(doc(as("thief"), `publicSnapshots/${CODE}`)));
      await assertFails(setDoc(doc(as("thief"), `shareCodes/${CODE}`), { eventId: "evil" }));
      await assertSucceeds(setDoc(doc(as("owner"), `publicSnapshots/${CODE}`), snap));
      await assertSucceeds(setDoc(doc(as("cohost"), `publicSnapshots/${CODE}`), snap));
    });
    it("a reserved code stays reserved after the page is taken down", async () => {
      await assertSucceeds(make("asha", "mine", "NEWCQDE23"));
      const page = { ...snap, eventId: "mine", shareCode: "NEWCQDE23", vpa: "a@b", payeeName: "A" };
      await assertSucceeds(setDoc(doc(as("asha"), "publicSnapshots/NEWCQDE23"), page));
      await assertSucceeds(deleteDoc(doc(as("asha"), "publicSnapshots/NEWCQDE23")));
      await assertFails(make("thief", "evil", "NEWCQDE23"));
      await assertSucceeds(setDoc(doc(as("thief"), "events/evil"), { ...evil, shareCode: "NEWCQDE23" }));
      await assertFails(setDoc(doc(as("thief"), "publicSnapshots/NEWCQDE23"), { ...fake, shareCode: "NEWCQDE23" }));
      await assertSucceeds(setDoc(doc(as("asha"), "publicSnapshots/NEWCQDE23"), page));
    });
    it("nobody reserves a code for another's event, reads codes, or lists pages", async () => {
      await assertFails(setDoc(doc(as("thief"), `shareCodes/${CODE}`), { eventId: "e1" }));
      await assertFails(getDoc(doc(as("owner"), `shareCodes/${CODE}`)));
      await assertFails(getDocs(collection(as(null), "publicSnapshots")));
      await assertFails(getDocs(query(collection(as("owner"), "publicSnapshots"), where("eventId", "==", "e1"))));
    });
  });
  describe("the site's waitlist and visits", () => {
    // The shapes that tvc-web apps/lifafa/app/api/{waitlist,visit} write.
    const w = () => ({ name: "Asha", contact: "+919876543210", contactType: "whatsapp", month: "2027-02", guests: 300, pay: "yes", utmSource: "", utmMedium: "", utmCampaign: "", createdAt: serverTimestamp() });
    const v = () => ({ utmSource: "ig", ref: "", createdAt: serverTimestamp() }), id = "0123456789abcdef0123456789abcdef";
    it("take what the site sends, and nothing else", async () => {
      const db = as(null);
      await assertSucceeds(setDoc(doc(db, "inviteWaitlist/a"), w()));
      await assertSucceeds(setDoc(doc(db, "inviteWaitlist/b"), { ...w(), contactType: "email", contact: "a@b.in", month: "later" }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/c"), { ...w(), contact: "call me" }));
      await assertFails(setDoc(doc(db, "inviteWaitlist/d"), { ...w(), admin: true }));
      await assertFails(getDoc(doc(db, "inviteWaitlist/a")));
      await assertSucceeds(setDoc(doc(db, `inviteVisits/${id}`), v()));
      await assertFails(setDoc(doc(db, `inviteVisits/${id}`), v()));
      await assertFails(setDoc(doc(db, "inviteVisits/short"), v()));
    });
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
        await setDoc(doc(db, "events/e1"), { ownerUid: "owner", coHostUids: ["cohost"], vpa: "kabir@okaxis", payeeName: "Kabir Mehta", title: "A & K", shareCode: "K7Q2M9XPA", status: "live" });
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
  describe("invite, RSVPs and shagunOn", () => {
    const rsvp = () => ({ guestName: "Neha", phone: "9800000000", replies: { f1: 3, f2: 0 }, note: "Can't wait", createdAt: serverTimestamp() });
    const full = { ...snap, design: "peacock", inviteMessage: "Hi", families: "Mehta", rsvpOpen: true, rsvpBy: "2027-01-31", shagunOn: true,
      functions: [{ id: "f1", name: "Sangeet", date: "2027-02-12", time: "20:00", venue: "Rose Garden", mapsUrl: "" }] };
    beforeEach(async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        await setDoc(doc(db, "events/e1"), { ownerUid: "owner", coHostUids: ["cohost"], vpa: "kabir@okaxis", payeeName: "Kabir Mehta", title: "A & K", shareCode: "K7Q2M9XPA", status: "live" });
        await setDoc(doc(db, "events/closed"), { ownerUid: "owner", coHostUids: [], status: "live", rsvpOpen: false });
        await setDoc(doc(db, "events/nogun"), { ownerUid: "owner", coHostUids: [], status: "live", shagunOn: false });
        await setDoc(doc(db, "events/e1/rsvps/r1"), { guestName: "Neha", replies: { f1: 2 }, note: "", createdAt: new Date() });
      });
    });
    it("an anonymous guest creates an RSVP, with or without a phone", async () => {
      await assertSucceeds(setDoc(doc(as(null), "events/e1/rsvps/n1"), rsvp()));
      const { phone: _p, ...noPhone } = rsvp();
      await assertSucceeds(setDoc(doc(as(null), "events/e1/rsvps/n2"), noPhone));
    });
    it("bad keys, name, phone, replies, note or forged time are refused", async () => {
      const db = as(null);
      await assertFails(setDoc(doc(db, "events/e1/rsvps/x1"), { ...rsvp(), amountPaise: 1 }));
      await assertFails(setDoc(doc(db, "events/e1/rsvps/x2"), { ...rsvp(), guestName: "" }));
      await assertFails(setDoc(doc(db, "events/e1/rsvps/x3"), { ...rsvp(), guestName: "n".repeat(41) }));
      await assertFails(setDoc(doc(db, "events/e1/rsvps/x4"), { ...rsvp(), phone: "1".repeat(16) }));
      await assertFails(setDoc(doc(db, "events/e1/rsvps/x5"), { ...rsvp(), replies: "3" }));
      await assertFails(setDoc(doc(db, "events/e1/rsvps/x6"), { ...rsvp(), replies: Object.fromEntries(Array.from({ length: 9 }, (_, i) => [`f${i}`, 1])) }));
      await assertFails(setDoc(doc(db, "events/e1/rsvps/x7"), { ...rsvp(), note: "n".repeat(281) }));
      await assertFails(setDoc(doc(db, "events/e1/rsvps/x8"), { ...rsvp(), createdAt: new Date(0) }));
    });
    it("a closed or draft event takes no RSVPs", async () => {
      await assertFails(setDoc(doc(as(null), "events/closed/rsvps/n1"), rsvp()));
      await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), "events/e1"), { ownerUid: "owner", coHostUids: [], status: "draft" }));
      await assertFails(setDoc(doc(as(null), "events/e1/rsvps/n3"), rsvp()));
    });
    it("a guest cannot read, list, change or delete RSVPs; hosts read and delete", async () => {
      await assertFails(getDoc(doc(as(null), "events/e1/rsvps/r1")));
      await assertFails(getDocs(collection(as(null), "events/e1/rsvps")));
      await assertFails(updateDoc(doc(as(null), "events/e1/rsvps/r1"), { note: "x" }));
      await assertFails(deleteDoc(doc(as(null), "events/e1/rsvps/r1")));
      await assertFails(getDoc(doc(as("stranger"), "events/e1/rsvps/r1")));
      await assertSucceeds(getDocs(collection(as("cohost"), "events/e1/rsvps")));
      await assertSucceeds(deleteDoc(doc(as("owner"), "events/e1/rsvps/r1")));
    });
    it("a co-host edits the invite but cannot flip shagunOn; the owner can", async () => {
      await assertSucceeds(updateDoc(doc(as("cohost"), "events/e1"), { design: "ivory", inviteMessage: "Hello", rsvpOpen: false, rsvpBy: "2027-01-31" }));
      await assertFails(updateDoc(doc(as("cohost"), "events/e1"), { shagunOn: false }));
      await assertSucceeds(updateDoc(doc(as("owner"), "events/e1"), { shagunOn: false }));
    });
    it("a co-host cannot publish shagunOn true after the owner turned it off", async () => {
      await assertSucceeds(updateDoc(doc(as("owner"), "events/e1"), { shagunOn: false }));
      await assertFails(setDoc(doc(as("cohost"), "publicSnapshots/K7Q2M9XPA"), { ...full, shagunOn: true }));
      await assertSucceeds(setDoc(doc(as("cohost"), "publicSnapshots/K7Q2M9XPA"), { ...full, shagunOn: false }));
    });
    it("claims need shagunOn (missing counts as on)", async () => {
      const claim = { guestName: "S", amountPaise: 100, goalId: null, note: "", createdAt: serverTimestamp() };
      await assertSucceeds(setDoc(doc(as(null), "events/e1/claims/c1"), claim));
      await assertFails(setDoc(doc(as(null), "events/nogun/claims/c1"), claim));
    });
    it("old snapshots stay publishable and readable; the new shape too; unknown keys are refused", async () => {
      await assertSucceeds(setDoc(doc(as("owner"), "publicSnapshots/K7Q2M9XPA"), snap));
      await assertSucceeds(getDoc(doc(as(null), "publicSnapshots/K7Q2M9XPA")));
      await assertSucceeds(setDoc(doc(as("owner"), "publicSnapshots/K7Q2M9XPA"), full));
      await assertSucceeds(getDoc(doc(as(null), "publicSnapshots/K7Q2M9XPA")));
      await assertFails(setDoc(doc(as("owner"), "publicSnapshots/K7Q2M9XPA"), { ...full, rsvps: [] }));
      await assertFails(setDoc(doc(as("owner"), "publicSnapshots/K7Q2M9XPA"), { ...full, phone: "98" }));
    });
  });

  describe("site signups", () => {
    const su = () => ({ email: "a@b.in", product: "kafila-run", source: "hero", createdAt: serverTimestamp() });
    it("anyone adds a signup for a known product", async () => {
      await assertSucceeds(setDoc(doc(as(null), "siteSignups/s1"), su()));
      await assertSucceeds(setDoc(doc(as(null), "siteSignups/s2"), { ...su(), product: "openpace" }));
      await assertSucceeds(setDoc(doc(as(null), "siteSignups/s3"), { ...su(), product: "hisaab" }));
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
});

// Guest "I've paid" claim: one anonymous Firestore REST commit into events/<id>/claims (firestore.rules allows
// create only on a live event, with exactly these fields; createdAt must be the server's request time).
export interface Claim { guestName: string; amountPaise: number; goalId: string | null; note: string }

export async function sendClaim(project: string, eventId: string, c: Claim, fetchImpl: typeof fetch = fetch): Promise<void> {
  const db = `projects/${project}/databases/(default)/documents`;
  const res = await fetchImpl(`https://firestore.googleapis.com/v1/${db}:commit`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      writes: [{
        update: {
          name: `${db}/events/${eventId}/claims/${crypto.randomUUID()}`,
          fields: {
            guestName: { stringValue: c.guestName },
            amountPaise: { integerValue: String(c.amountPaise) },
            goalId: c.goalId === null ? { nullValue: null } : { stringValue: c.goalId },
            note: { stringValue: c.note },
          },
        },
        updateTransforms: [{ fieldPath: "createdAt", setToServerValue: "REQUEST_TIME" }],
        currentDocument: { exists: false },
      }],
    }),
  });
  if (!res.ok) throw new Error(`Could not send (${res.status})`);
}

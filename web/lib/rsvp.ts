// Guest RSVP: one anonymous Firestore REST commit into events/<id>/rsvps (firestore.rules allows create only on a
// live event with rsvpOpen, with exactly these fields; createdAt must be the server's request time).
export interface Rsvp { guestName: string; phone: string; replies: Record<string, number>; note: string }
export const MAX_HEADS = 20;
export const clampHeads = (n: number) => Math.max(0, Math.min(MAX_HEADS, Math.trunc(Number.isFinite(n) ? n : 0)));

export async function sendRsvp(project: string, eventId: string, r: Rsvp, fetchImpl: typeof fetch = fetch): Promise<void> {
  const db = `projects/${project}/databases/(default)/documents`;
  const phone = r.phone.trim();
  const fields: Record<string, unknown> = {
    guestName: { stringValue: r.guestName.trim() },
    replies: { mapValue: { fields: Object.fromEntries(Object.entries(r.replies).map(([k, v]) => [k, { integerValue: String(clampHeads(v)) }])) } },
    note: { stringValue: r.note.trim() },
  };
  if (phone) fields.phone = { stringValue: phone };
  const res = await fetchImpl(`https://firestore.googleapis.com/v1/${db}:commit`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      writes: [{
        update: { name: `${db}/events/${eventId}/rsvps/${crypto.randomUUID()}`, fields },
        updateTransforms: [{ fieldPath: "createdAt", setToServerValue: "REQUEST_TIME" }],
        currentDocument: { exists: false },
      }],
    }),
  });
  if (!res.ok) throw new Error(`Could not send (${res.status})`);
}

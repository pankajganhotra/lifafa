# Shagun Lifafa

Wedding and housewarming wishlists for India: the couple lists what they are saving for, guests give their
shagun by UPI straight to the couple, and the couple keeps a private shagun register. The app never holds money.

- Spec and plan: `pankajganhotra/apps-infra` → `docs/superpowers/specs/2026-11-27-lifafa-design.md`,
  `docs/superpowers/plans/2026-11-27-lifafa-phase1.md`
- No server: guests pay by UPI deep link (their name goes in the payment note) and nothing is recorded online. The couple's app keeps the register and publishes `publicSnapshots/<code>` itself; `firestore.rules` allows only the event owner to write it, with whitelisted fields.
- `functions/` — reference logic for the app (money, share codes, snapshot builder) and the Firestore rules tests (not deployed as Cloud Functions)
- `web/` — guest page (`www.thevibecoder.co.in/lifafa/<code>`, proxied by apps-infra); demo wishlist at `/lifafa/DEM0WED01` when no Firebase project is set
- `app/` — couple's Android app (Flutter), not started yet

## Run

```sh
cd functions && npm ci && npm test            # rules tests need: firebase emulators:exec --only firestore "npm --prefix functions test"
cd web && pnpm install && pnpm build && pnpm start   # http://localhost:3300/DEM0WED01
pnpm e2e                                       # Playwright, uses installed Google Chrome
```

Env for the web app: `FIREBASE_PROJECT_ID=tvc-lifafa` (reads `publicSnapshots` over Firestore REST, no credentials).

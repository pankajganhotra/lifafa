# Shagun Lifafa

Wedding and housewarming wishlists for India: the couple lists what they are saving for, guests give their
shagun by UPI straight to the couple, and the couple keeps a private shagun register. The app never holds money.

- Spec and plan: `pankajganhotra/apps-infra` → `docs/superpowers/specs/2026-11-27-lifafa-design.md`,
  `docs/superpowers/plans/2026-11-27-lifafa-phase1.md`
- `functions/` — Cloud Functions core (pledge validation, rate limits, register totals, public snapshot) and Firestore rules tests
- `web/` — guest page (`lifafa.thevibecoder.co.in/<code>`); demo wishlist at `/DEM0WED01` when no Firebase project is set
- `app/` — couple's Android app (Flutter), not started yet

## Run

```sh
cd functions && npm ci && npm test            # rules tests need: firebase emulators:exec --only firestore "npm --prefix functions test"
cd web && pnpm install && pnpm build && pnpm start   # http://localhost:3300/DEM0WED01
pnpm e2e                                       # Playwright, uses installed Google Chrome
```

Env for the web app: `FIREBASE_PROJECT_ID` (reads `publicSnapshots` over Firestore REST), `PLEDGE_URL` (pledge function).

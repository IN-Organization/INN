# Google Play — IN-Backend repository checklist

Use this in the **IN-Backend** repo (not in `INN/app`). The Flutter app talks to this API using `INN_API_URL` at build time.

**App package ID (must match Firebase / Play):** `com.inhangouts.app`

---

## 1. Production deployment (HTTPS)

- [ ] Deploy the Express API to a host with a **valid TLS certificate** (Railway, Render, Fly.io, AWS, Azure, VPS + nginx/Caddy, etc.).
- [ ] Choose one **immutable production base URL**, e.g. `https://inn-api.onrender.com` (no trailing slash).
- [ ] Point DNS (A/CNAME) to the host and confirm HTTPS works in a browser:
  - `GET https://api.YOUR-DOMAIN.com/health` → `200` and `{ "ok": true }` (or your health shape).
- [ ] Run the server behind the reverse proxy on the port your platform expects (often internal `3000`, public `443`).
- [ ] Ensure the process binds to **`0.0.0.0`** inside the container/VM (not only `127.0.0.1`).

**Do not use for Play-bound mobile builds:** `localhost`, `127.0.0.1`, `10.0.2.2`, LAN IPs (`192.168.x.x`), ngrok, or staging-only URLs.

---

## 2. Environment variables (production `.env` on the server)

Set these on the **host** (platform secrets / `.env` — never commit real values):

| Variable / area     | Purpose                                                                                                                     |
| ------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| **Firebase Admin**  | Service account JSON or `GOOGLE_APPLICATION_CREDENTIALS` so the API can verify `Authorization: Bearer <Firebase ID token>`. |
| **PostgreSQL**      | Production connection string; run migrations on deploy.                                                                     |
| **Paymob**          | Production integration ID, API key, HMAC/secret, iframe/redirect URLs — **backend only**, not in the Flutter app.           |
| **Admin key**       | Whatever your `POST /api/admin/validate-key` expects for admin routes.                                                      |
| **Public base URL** | Same as production API URL (used for Paymob return/webhook URLs if your code reads it from env).                            |
| **NODE_ENV**        | `production`                                                                                                                |

- [ ] Rotate any keys that were ever used in dev/ngrok before going live.
- [ ] Confirm no secrets are logged on startup.

---

## 3. API behaviour (release readiness)

- [ ] Every **protected** route returns `401`/`403` without a valid Firebase Bearer token.
- [ ] **`uid` from the token** is the primary key for `users.id` / vendor rows (see `INN_BACKEND_API.md` in the Flutter monorepo).
- [ ] **POST /api/users** runs after sign-up; **GET /api/users/me** and **GET /api/users/:uid** work with a real mobile token.
- [ ] Plans, friends, vendors, admin, and Paymob-related routes match `INN_BACKEND_API.md`.
- [ ] Postgres backups / restore process documented for your team.

---

## 4. Paymob (if payments are in scope for launch)

- [ ] Paymob dashboard: **production** credentials (not test-only).
- [ ] **Return / callback / webhook URLs** use **HTTPS** on your production API host, e.g.  
      `https://api.YOUR-DOMAIN.com/...` (exact paths per your IN-Backend implementation).
- [ ] Backend verifies Paymob signatures and updates booking/payment state correctly.
- [ ] Test at least: success, failure, and cancelled flows against production Paymob **test mode** first if available, then live with small amounts.

---

## 5. Firebase alignment (backend side)

- [ ] Firebase Admin SDK initialized with the **same Firebase project** as the Flutter app (`com.inhangouts.app`).
- [ ] Token verification uses the correct project ID; clock skew / expired tokens handled cleanly.

_(SHA-1/SHA-256 for the **upload keystore** are added in **Firebase Console** — see the manual checklist.)_

---

## 6. Security & ops

- [ ] HTTPS only for public endpoints; HTTP redirects to HTTPS at the load balancer.
- [ ] Rate limiting / request size limits if you expose public routes.
- [ ] CORS: **not required** for the native Android app; configure only if you also serve a web client from another origin.
- [ ] Health check monitored (uptime ping).
- [ ] Logging without PII/passwords/tokens.

---

## 7. Verify before handing URL to mobile

Run on the **deployed** server (Postman or `curl`):

```bash
curl -sS https://api.YOUR-DOMAIN.com/health
```

With a real Firebase ID token from the app (debug log or `getIdToken()`):

```bash
curl -sS -H "Authorization: Bearer YOUR_TOKEN" https://api.YOUR-DOMAIN.com/api/users/me
```

- [ ] Health OK
- [ ] Authenticated user route OK
- [ ] Create/update flows you care about for launch OK

---

## 8. Hand off to Flutter (INN/app)

When the URL is live, the mobile team builds with:

```powershell
cd INN/app
.\scripts\build_play_release.ps1 -ApiUrl "https://api.YOUR-DOMAIN.com"
```

No backend code change is required in the Flutter repo beyond using that URL at build time.

---

## Suggested order

1. Production Postgres + migrations
2. Production env + Firebase Admin
3. Deploy + HTTPS + health
4. Smoke-test auth and core APIs with a mobile token
5. Paymob URLs + payment smoke tests
6. Share final `https://api...` URL for the Play AAB build

# Integration Testing & Quality Evidence

---

## 4.1 Test Coverage

| Component                         | Test Type   | Coverage % | Notes                                                                          |
| --------------------------------- | ----------- | ---------- | ------------------------------------------------------------------------------ |
| Backend health                    | Integration | 100%       | IT-A1: `GET /health` reachability confirmed                                    |
| Auth guard — read endpoints       | Integration | 100%       | IT-A2–A4: `/users/me`, `/friends`, `/plans` reject unauthenticated requests    |
| Auth guard — write endpoints      | Integration | 100%       | IT-A5–A6: `/reservations`, `/friends/request` return **401/403** without token |
| Profile shape (`/api/users/me`)   | Integration | 100%       | IT-B1: uid, email, userType fields present (token required)                    |
| Friends list (`/api/friends`)     | Integration | 100%       | IT-B2: returns list (token required)                                           |
| Plans list + shape (`/api/plans`) | Integration | 100%       | IT-B3: id + title fields on each plan (token required)                         |
| User search (`/api/users/search`) | Integration | 100%       | IT-B4: returns list (token required)                                           |
| Reservation error handling        | Integration | 100%       | IT-B5: bad activity ID returns business error not 401/500                      |
| Friend request error handling     | Integration | 100%       | IT-B6: bad uid returns business error not 401/500                              |

**Automated result:** `12/12 integration tests passed` (IT-B1–B6 skipped when `INN_TEST_FIREBASE_TOKEN` is unset; set it to exercise authenticated scenarios).

**Run command:**

```
flutter test test/integration/api_integration_test.dart --reporter expanded --no-pub
```

**With token (for IT-B tests):**

```
$env:INN_TEST_FIREBASE_TOKEN="<firebase_id_token>"
flutter test test/integration/api_integration_test.dart --reporter expanded --no-pub
```

---

## 4.2 Testing Depth

**Edge cases tested**

- All protected endpoints tested both with and without a Bearer token.
- Write endpoints tested with intentionally invalid IDs to confirm business-layer error handling (not silent 500s).
- Response envelope unwrapping: tests accept both `{ ok, data }` and legacy flat JSON shapes.

**Failure scenarios**

- No token → protected endpoints return **401 or 403** (including POST routes after I001 fix).
- Invalid `planActivityId` or `toUid` (with valid token) → backend returns 400/404/409, never 500.
- Backend unreachable → test fails with a clear message pointing to `INN_API_URL`.

**Example inputs/outputs**

- Input: `GET /health` (no token) → Output: `200 { ok: true }`
- Input: `GET /api/users/me` (no token) → Output: `401` or `403`
- Input: `POST /api/reservations` (no token) → Output: `401` or `403`
- Input: `POST /api/reservations` (valid token, non-existent activity ID) → Output: business error (e.g. `404` on resource), not `500`

---

## 4.3 Bugs & Issues

| Bug ID | Description                                                                                                         | Severity | Status | Fix                                                                      |
| ------ | ------------------------------------------------------------------------------------------------------------------- | -------- | ------ | ------------------------------------------------------------------------ |
| I001   | `POST /api/reservations` and `POST /api/friends/request` returned `404` instead of `401/403` when no token was sent | Medium   | Fixed  | Backend: run auth before route-not-found so missing token yields **401** |

---

## 4.4 Fix Validation

**I001 — Unauthenticated POST returned wrong status**

- **Before:** IT-A5 / IT-A6 received **404** (`NOT_FOUND`) when calling POST without `Authorization`, which looked like “wrong URL” instead of “not logged in.”
- **After (backend fix):** Same requests without a token return **401** or **403**, consistent with other protected routes.
- **Validation:** Re-ran `flutter test test/integration/api_integration_test.dart`; IT-A5 and IT-A6 now assert **only** `401/403` (404 no longer accepted for these cases). Full suite **12/12 passed**.

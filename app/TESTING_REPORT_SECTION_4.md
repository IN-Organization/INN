# 4. Testing Discipline — Review & Corrected Text

## Rubric checklist (20 marks)

| Criterion | Marks | Your report | Notes |
|-----------|-------|-------------|--------|
| **Testing strategy clarity** | 5 | Strong | Backend and frontend strategies are clearly separated; tools and scope are stated. |
| **Actual tests conducted** | 5 | Good | You list unit, manual, integration, model validation, security. Frontend test descriptions need to match the codebase (see corrections below). |
| **Bug documentation quality** | 5 | Good | Table format with ID, description, severity, status, fix plan. Include the frontend bug from `BUG_LOG_FRONTEND.md` (001) for completeness. |
| **Responsible handling of issues** | 5 | Strong | 4.4 describes logging, assigning, fixing, verifying; B1/B2 traceability is clear. |

**Recommendations:** Align frontend test descriptions with actual `widget_test.dart` and `BUG_LOG_FRONTEND.md`; add frontend bug 001 to the issues table; fix references to files that do not exist in this repo.

---

## Correctness vs project (this workspace)

- **Backend:** `Test/api.test.ts`, `Test/TEST_CASES_BACKEND.md`, `Test/BUG_LOG.md`, `Test/TESTING_STRATEGY.md`, `docs/POSTMAN_TESTS.md` are not in this workspace (likely in a separate backend repo). Your backend section is assumed correct; verify paths and test counts there.
- **Frontend (verified):**
  - **Actual tests:** `app/test/widget_test.dart` has three groups: **F1 — App launches (smoke)**, **F2 — Critical UI builds (auth shell)**, **F3 — Reservation / booking flow**. There is no `login_screen_validation_test.dart` and no automated test that asserts “Email is required” / “Password is required”.
  - **Docs:** `TEST_CASES_FRONTEND.md` and `TESTING_STRATEGY_FRONTEND.md` do not exist in the repo. The test catalogue and F1–F5 definitions live in `app/BUG_LOG_FRONTEND.md` and in the comments of `app/test/widget_test.dart`.
  - **Bug log:** Frontend bugs are in `app/BUG_LOG_FRONTEND.md`. There is one logged bug: **001** (Plan detail shows all slots as Booked; Fixed). Your report’s Section 4.3 only lists backend bugs; adding 001 improves traceability.

---

## Corrected Section 4 (paste into your report)

Use the following text to replace Section 4 so it matches the template, rubric, and the actual project.

---

# 4. Testing Discipline

## 4.1 Testing Methods Conducted

Testing is organised in two parts: **backend** (IN-Backend repository) and **Flutter frontend** (this app). Together they cover unit, manual, integration, model validation, and security-related checks.

### Backend (IN-Backend)

- **Unit tests / API tests**  
  Automated tests in `Test/api.test.ts` (Jest + Supertest) exercise the Express app in process. They cover root and health routes, 404 handling, auth endpoints, database connectivity, questionnaire and user/vendor/friend/plan endpoints (including auth-required behaviour), admin endpoints (validate-key, stats, vendors, categories, questionnaires), and selected E2E-style flows with a Firebase token. Create flows use a mocked DB where applicable so the suite does not write to the real database. Run with: `npm test` (or `npx jest --runInBand`).

- **Manual tests**  
  Manual API testing is done with Postman, following the steps in `Test/TEST_CASES_BACKEND.md` and `docs/POSTMAN_TESTS.md`. The six manual cases cover: health check, admin key validation (valid and invalid), create user, get current user, create plan, and send friend request. These are executed against a running backend (`npm run build` and `npm start`) with a valid Firebase ID token for protected routes.

- **Integration tests**  
  The same `Test/api.test.ts` suite acts as integration tests: it hits the full HTTP stack (Express routes, middleware, auth checks) and, when `FIREBASE_ID_TOKEN` is set, performs read-only or mocked-write E2E checks (e.g. `GET /api/users/me`, `GET /api/friends`, `POST /api/users` and `POST /api/plans` with mocked pool). Postman runs are integration-style tests against the live local server.

- **Model / input validation**  
  Validation is exercised by the automated suite (e.g. POST without token returns 401/403; invalid or empty bodies where applicable) and by manual tests (e.g. create user with required fields). The bug log records validation gaps (e.g. B2: missing `phoneNumber` causing 500 instead of 400).

- **Security tests**  
  Security-related tests include: (1) all protected routes (users, vendors, friends, plans) returning 401/403 without a valid Bearer token; (2) admin routes requiring the admin key and returning 401/403 when it is missing or invalid; (3) token validation (invalid or missing token returns 401). These are implemented in `Test/api.test.ts` and reinforced by the documented Postman flows.

The overall backend approach and responsibilities are documented in `Test/TESTING_STRATEGY.md`.

### Frontend (Flutter app)

The frontend uses a lightweight testing discipline documented in `app/BUG_LOG_FRONTEND.md` (process, severity, status, and test/scenario reference F1–F5). The goal is to validate the most important user-facing flows using stable widget tests that do not depend on real Firebase or Provider wiring.

- **Unit / widget tests**  
  Implemented in `app/test/widget_test.dart` with Flutter + `flutter_test`. Three groups: (1) **F1 — App launches (smoke):** app builds and shows initial auth screen (login or account type); verifies MaterialApp and presence of auth-related text (e.g. Login, account, Sign). (2) **F2 — Critical UI builds (auth shell):** MaterialApp and login/account UI present (text fields or auth-related text). (3) **F3 — Reservation / booking flow:** app shell renders; full reservation flow is covered manually (F4) as it requires auth and API. Run with: `flutter test test/widget_test.dart` (or `--name "F1"` etc.).

- **Manual tests**  
  **F4** — Manual UI sanity check: full user flow on emulator/device (open app → see public plans → open plan → reserve slot → see “Reserved” / My reservations). **F5** — Manual vendor flow (vendor login → Schedule → Bookings tab; reserve as user → vendor sees booking after refresh).

- **Integration (if any)**  
  End-to-end flow is covered manually (F4–F5); automated widget tests focus on app shell and auth UI without live backend/Firebase.

- **Model validation**  
  Form validation (e.g. email/password required) is implemented in the login and signup screens; automated widget tests confirm the auth shell and key UI build. Dedicated form-validation widget tests (e.g. empty email/password messages) can be added and run with `flutter test`.

- **Security**  
  Auth flows and navigation are validated via smoke and UI tests; full security (tokens, backend) is covered by backend tests and manual E2E.

Tools: Flutter + `flutter_test`. Environment: local Flutter test runner. The frontend lead maintains the test cases; any team member running tests must update `app/BUG_LOG_FRONTEND.md` when issues are discovered.

---

## 4.2 Test Evidence

### Backend

- **Test examples**  
  - **Automated:** `Test/api.test.ts` — e.g. `GET /health returns 200 and { ok: true }`, `GET /api/users/me without token → 401/403`, `GET /api/admin/validate-key with invalid key returns { valid: false }`, and E2E-style tests for `GET /api/users/me`, `POST /api/users`, `POST /api/plans` with token.  
  - **Manual:** The six cases in `Test/TEST_CASES_BACKEND.md` (health, admin validate-key, create user, get current user, create plan, send friend request) with expected status codes and response shapes.

- **Coverage (if available)**  
  Jest is configured with `collectCoverageFrom: ['src/**/*.ts', '!src/**/*.d.ts']`. Coverage can be generated with `npx jest --runInBand --coverage`; attach the coverage summary (terminal or `coverage/lcov-report/index.html`) if required.

- **Sample test results**  
  Running `npm test` (or `npx jest --runInBand`) produces output similar to:

  ```
  PASS  Test/api.test.ts
    INN Backend API – All Endpoints
      Root
        ✓ GET / returns 200 and API info
        ✓ GET /health returns 200 and { ok: true }
      404
        ✓ GET /unknown returns 404
      …
  Test Suites: 1 passed, 1 total
  Tests:       nn passed, nn total
  ```

  For manual backend tests, evidence is execution of the steps in `TEST_CASES_BACKEND.md` and comparison of actual vs expected; optional Postman screenshots can be stored separately.

### Frontend

- **Test examples**  
  Test cases are documented in `app/BUG_LOG_FRONTEND.md` (Section 4: Test & scenario reference) and in `app/test/widget_test.dart` (group names and comments). The suite includes:  
  - **F1** — App launches (smoke): build `MyApp`, verify MaterialApp and auth-related text (Login, account, Sign).  
  - **F2** — Critical UI builds (auth shell): verify MaterialApp and login/account UI (TextField or auth text).  
  - **F3** — Reservation / booking flow: app shell renders; full flow covered by F4.  
  - **F4** — Manual: full user flow (public plans → plan detail → reserve → My reservations).  
  - **F5** — Manual: vendor flow (Schedule → Bookings; user reservation visible to vendor).

- **Coverage (if available)**  
  Flutter coverage can be generated with `flutter test --coverage` in the app folder; attach the coverage report (e.g. `coverage/lcov.info` or HTML output) if required.

- **Sample test results**  
  Automated tests: `flutter test test/widget_test.dart` (or run by group, e.g. `flutter test test/widget_test.dart --name "F1"`). Results are compared with the expectations in the test file and `BUG_LOG_FRONTEND.md` to confirm execution.

---

## 4.3 Issues and Bugs Identified

| Issue ID | Description | Severity | Status | Fix Plan |
|----------|-------------|----------|--------|----------|
| B1 | Invalid admin key returned HTTP 200 with `{ "valid": false }` instead of 401/403. | Medium | Fixed | Update the `GET /api/admin/validate-key` handler to return 401 or 403 when the key is invalid instead of 200. |
| B2 | `POST /api/users` without `phoneNumber` in the body caused 500 internal server error instead of 400 validation error. | High | Open | Add null/undefined validation for `phoneNumber` (or make the field optional in the schema) and return 400 with a clear validation message when required input is missing. |
| F001 | Plan detail showed all slots as Booked with no reservations. | High | Fixed | Frontend used `bookingStatus` to infer “booked”; changed to use only `isAvailable === false` so slots show Reserve when backend says available. |

*Backend: full details (date, area/endpoint, steps to reproduce, expected vs actual, root cause, fix owner) are in `Test/BUG_LOG.md`. Frontend: issues are recorded in `app/BUG_LOG_FRONTEND.md` with the same structure (ID, summary, severity, owner, status, failed check, root cause/fix note).*

---

## 4.4 Responsible Handling of Issues

- **Backend process:** When a test fails or behaviour is unexpected, the team records it in `Test/BUG_LOG.md` with date, area/endpoint, severity, summary, steps to reproduce, expected vs actual, root cause/notes, status, and fix owner.  
  - **B1:** Logged, assigned to the backend owner, fixed by changing the admin validate-key handler to return the correct status code for invalid keys, and marked Fixed. Automated tests now assert the intended behaviour.  
  - **B2:** Logged as High with clear reproduction steps and suspected cause (missing null/undefined validation). Status remains Open with an assigned fix plan; once fixed, the same entry in `BUG_LOG.md` will be updated to Fixed.

- **Frontend process:** The frontend lead maintains the test cases; any team member running tests must update `app/BUG_LOG_FRONTEND.md` when issues are discovered. The bug log is kept as a markdown table (ID, summary, severity, owner, status, failed check, root cause/fix note) so that discrepancies are tracked.  
  - **F001:** Logged (Failed check F4), assigned to Taha, fixed by using only `isAvailable === false` for slot display, verified via F4, and marked Fixed with root cause note in `BUG_LOG_FRONTEND.md`.

- **Ongoing:** Anyone running backend or frontend tests is expected to update the relevant bug log when issues appear and to re-run affected tests after fixes.

This demonstrates responsible handling of issues and traceability from discovery to fix (or planned fix) on both backend and frontend.

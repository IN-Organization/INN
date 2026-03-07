# Activity reservations – frontend support & how to test

## 1. Does the frontend support this feature?

**Yes.** The Flutter app now has full UI and API wiring for activity reservations:

- **Models** (`plan_models.dart`): `HostedPlan` parses flat plan (title, description, tags, activities from top-level when `template` is missing). `PlanActivity` has `id`, `bookingId`, `bookingStatus` and is parsed from the API (including snake_case).
- **API** (`inn_api_service.dart`): `reserveActivity`, `getMyReservations`, `cancelReservation`, `getVendorReservations`, `updateVendorReservationStatus`.
- **Plan service** (`plan_service.dart`): Wrappers for all of the above.
- **Public plan detail** (`public_plan_detail_screen.dart`): Activities list with Reserve / Reserved (Pending or Confirmed) and Cancel; reserve/cancel refresh the screen.
- **Vendor schedule** (`vendor_schedule_screen.dart`): Bookings tab loads from `getVendorReservations`; each card opens a modal with Confirm / Cancel that call `updateVendorReservationStatus` and refresh the list.

---

## 2. Does the backend support it?

**Yes.** The backend lives in the **`IN-Backend`** folder and already implements the reservation endpoints:

- **Plans** (`IN-Backend/src/routes/plans.route.ts`):  
  `GET /api/plans/me/reservations`, `PATCH /api/plans/reservations/:bookingId`,  
  `POST /api/plans/:planId/activities/:activityId/reservations`
- **Vendors** (`IN-Backend/src/routes/vendors.route.ts`):  
  `GET /api/vendors/:uid/reservations`, `PATCH /api/vendors/:uid/reservations/:bookingId`

So both the Flutter app and the IN-Backend API support this feature. The table below is for reference (request/response shapes).

### Endpoints the frontend calls

| Method | Path | Purpose |
|--------|------|--------|
| POST | `/api/plans/:planId/activities/:activityId/reservations` | User reserves an activity. No body. Returns e.g. `{ "id": "booking-uuid" }`. |
| GET | `/api/plans/me/reservations` | Current user’s reservations. Returns `{ "items": [ ... ] }`. |
| PATCH | `/api/plans/reservations/:bookingId` | User cancels (backend sets status to `cancelled`). No body or empty body. |
| GET | `/api/vendors/:uid/reservations` | Vendor’s reservations. Returns `{ "items": [ ... ] }`. |
| PATCH | `/api/vendors/:uid/reservations/:bookingId` | Vendor updates status. Body: `{ "status": "confirmed" \| "cancelled" \| "pending" }`. |

### Plan object (GET /api/plans/:id)

For the static plan and list to show title, description, and activities with reservation state, the backend can return either:

- Nested: `template: { title, description, tags, imageUrl, activities: [ ... ] }`, or  
- **Flat**: top-level `title`, `description`, `tags`, `imageUrl`, `activities: [ ... ]` (no `template`). The app builds the template from these.

Each activity in `activities` should include (camelCase or snake_case):

- `id` (activity UUID)
- `name` (or `activityName` in vendor list)
- `time` / `start_time` / `activityTime`
- `endTime` / `end_time`
- `location`
- `needsReservation`
- For the **current user’s** reservation on that activity: `bookingId`/`booking_id`, `bookingStatus`/`booking_status` (`pending` | `confirmed` | `cancelled`).

### Vendor reservations list (GET /api/vendors/:uid/reservations)

Each item should expose at least (camelCase or snake_case):

- `id` or `bookingId` / `booking_id` (booking id for PATCH)
- `planTitle` / `plan_title` or `plan`
- `activityName` / `activity_name` or `activity`
- `activityTime` / `activity_time` or `time`
- `userFullName` / `user_full_name` or `customerName` / `userName`
- `userEmail` / `user_email` or `email`
- `status` (`pending` | `confirmed` | `cancelled`)

If your backend uses different keys, you can extend the mapping in `vendor_schedule_screen.dart` (e.g. in `_buildBookingsForDateSection`).

---

## 3. How to test in the frontend

### Prerequisites

- Backend running and reachable (e.g. `http://localhost:3000` or the URL in `.env` / `api_config.dart`).
- Firebase Auth and app configured; you can log in as **user** and as **vendor** (e.g. Ahmed.Taha / ahmed.taha.vendor).
- A **static plan** that has two activities (from the user account), and both activities appear when you open that plan.

### A. User flow: reserve and cancel

1. Log in as the **user** (not the vendor).
2. Open **Home** → **Public plans** (or wherever you list public plans).
3. Find **“Static Plan - Two Vendors”** (or your static plan name) and tap it.
4. **Plan detail** should show:
   - Correct title, description, tags.
   - An **Activities** section with two activities (name, time, location).
5. For an activity that **is not reserved** and has **Reserve**:
   - Tap **Reserve**.
   - You should see a success message and the activity should switch to **Reserved (Pending)** (or Confirmed if the backend sets that).
6. For an activity that is **Reserved**:
   - You should see **Reserved (Pending)** or **Reserved (Confirmed)**.
   - Tap **Cancel**; after success, the activity should show **Reserve** again.

If title/activities are empty, the backend is likely not returning flat plan or activities with the fields above; fix the backend response or add the missing keys to the app’s parsing.

### B. Vendor flow: see bookings and confirm/cancel

1. Log in as the **vendor** (e.g. Ahmed.Taha / ahmed.taha.vendor).
2. Go to **Schedule** → **Bookings** tab.
3. You should see a list of **reservations** (from the user’s reserves). If the list is empty, either:
   - No one has reserved yet (do the user flow first), or
   - Backend `GET /api/vendors/:uid/reservations` is not implemented or returns a different shape.
4. Tap a booking card.
5. **Reservation modal** should show:
   - Customer name, plan, date/time, status.
6. Tap **Confirm** (for a pending reservation):
   - Modal closes, list refreshes, that booking should show as **Confirmed**.
7. Tap **Cancel reservation** (for a pending or confirmed one):
   - Modal closes, list refreshes; that booking should show as **Cancelled** or disappear, depending on backend.

### C. Quick backend check (optional)

- In the app, after logging in, you can copy the Firebase ID token from the console (see INN_BACKEND_API.md).
- In Postman (or similar), call:
  - `GET /api/plans/public` → should include your static plan with `title`, `activities`.
  - `GET /api/plans/:planId` (use the plan id from the list) → same shape, with `bookingId`/`bookingStatus` on activities if the current user has reservations.
  - `GET /api/vendors/:vendorUid/reservations` (vendor’s uid) → `{ "items": [ ... ] }` with the fields above.

---

## 4. Summary

- **Frontend:** Supports the feature end-to-end (plan parsing, reserve/cancel, vendor list and confirm/cancel).
- **Backend:** Not in this repo; ensure your backend implements the five endpoints and response shapes above.
- **Testing:** User path = Public plan → Reserve / Cancel on activities; Vendor path = Schedule → Bookings → open a card → Confirm / Cancel reservation.

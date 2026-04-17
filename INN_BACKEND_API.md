# INN – Backend API specification

This document describes the REST API that the **INN Flutter app** (in `app/`) calls for all app data. The app is **frontend-only**: it uses **Firebase Authentication** for identity and **Firebase Storage** for file uploads; all other data (users, vendors, plans, friends, etc.) must be served by your backend from **PostgreSQL**.

---

## Authentication

- Every request (except health/public) must include:
  - **Header:** `Authorization: Bearer <Firebase_ID_token>`
- The **Flutter app** obtains the token (e.g. `user.getIdToken()`) and sends it in the header. The **backend must only verify** the token (e.g. Firebase Admin SDK); the backend does **not** generate or print the token.
- To get a token for testing (Postman, etc.): run the Flutter app, log in, and check the app console. The app prints the token with clear labels:
  - `========== FIREBASE_ID_TOKEN (copy the line below) ==========`
  - `<the token>`
  - `========== END FIREBASE_ID_TOKEN ==========`
- The backend must:
  1. Verify the Firebase ID token.
  2. Use the token’s **`uid`** as the primary key for `users.id` (and `vendors.id`) in PostgreSQL.
- Do **not** store passwords or duplicate auth state in Postgres; use Firebase only for identity.

---

## Base URL

- The Flutter app uses a configurable base URL (default `http://localhost:3000`).
- Override at build: `flutter run --dart-define=INN_API_URL=https://api.example.com`
- All paths below are relative to this base (e.g. `GET /api/users/me`).

---

## 1. Users

| Method | Path                                         | Description                               | Request body                  | Response                         |
| ------ | -------------------------------------------- | ----------------------------------------- | ----------------------------- | -------------------------------- |
| GET    | `/api/users/me`                              | Current user (from token `uid`)           | —                             | User object (see below)          |
| GET    | `/api/users/:uid`                            | Get user by id                            | —                             | User object                      |
| POST   | `/api/users`                                 | Create user (call after Firebase sign-up) | User body (see below)         | User object or `{ "id": "..." }` |
| PATCH  | `/api/users/:uid`                            | Update user profile                       | `{ "name"?, "phoneNumber"? }` | 200 / empty or user              |
| GET    | `/api/users/username-available?username=...` | Check username availability               | —                             | `{ "available": true \| false }` |
| GET    | `/api/users/email-available?email=...`       | Check email availability                  | —                             | `{ "available": true \| false }` |

**User object (camelCase or snake_case):**  
`id`/`uid`, `full_name`/`name`, `username`, `email`, `phone_number`/`phoneNumber`, `user_type`/`userType`, `is_verified`/`isVerified`, `created_at`/`createdAt` (ISO8601 or timestamp).  
Vendor-only: `business_name`/`businessName`, `business_address`/`businessAddress`, `description`, `default_capacity`/`defaultCapacity`, `operating_hours`/`operatingHours` (map day → `{ isOpen, openTime, closeTime }`), `cover_photo_url`/`coverPhotoUrl`, `profile_photo_url`/`profilePhotoUrl`, `place_photo_urls`/`placePhotoUrls` (array), `is_reservable`/`isReservable` (boolean), `reservation_slot_minutes`/`reservationSlotMinutes` (integer), `activity_categories`/`activityCategories` (array of strings, e.g. "Restaurants", "Cafés", "Padel"), `venue_location`/`venueLocation` (string: "5th Settlement" or "Zayd"), `price_range_min`/`priceRangeMin` (integer), `price_range_max`/`priceRangeMax` (integer, optional).

**POST /api/users body (create user):**  
The app **always sends `userType`** so the backend can store it and create a vendor row when `userType === 'vendor'`. Body fields:

| Field                                                                                                    | Type    | Required | Description                                                   |
| -------------------------------------------------------------------------------------------------------- | ------- | -------- | ------------------------------------------------------------- |
| `uid`                                                                                                    | string  | Yes      | Firebase Auth UID (use as `users.id` in Postgres).            |
| `email`                                                                                                  | string  | Yes      | User email.                                                   |
| `name`                                                                                                   | string  | Yes      | Display name.                                                 |
| `username`                                                                                               | string  | Yes      | Unique username.                                              |
| `phoneNumber`                                                                                            | string  | Yes      | Phone (can be empty string).                                  |
| `userType`                                                                                               | string  | Yes      | One of: `user`, `vendor`, `admin`. Backend must persist this. |
| `isVerified`                                                                                             | boolean | No       | Default false.                                                |
| `createdAt`                                                                                              | string  | Yes      | ISO8601 date.                                                 |
| `businessName`                                                                                           | string  | No       | Vendor only.                                                  |
| `businessAddress`                                                                                        | string  | No       | Vendor only.                                                  |
| `description`, `defaultCapacity`, `operatingHours`, `coverPhotoUrl`, `profilePhotoUrl`, `placePhotoUrls` | —       | No       | Vendor only (see User object above).                          |

**Example request (regular user):**

```http
POST /api/users
Authorization: Bearer <Firebase_ID_token>
Content-Type: application/json

{
  "uid": "hgWvPJNcMRVFg8FoPqN7A5aqblm2",
  "email": "user@example.com",
  "name": "Jane Doe",
  "username": "jane",
  "phoneNumber": "+1234567890",
  "userType": "user",
  "isVerified": false,
  "createdAt": "2026-02-27T12:00:00.000Z"
}
```

**Example request (vendor):**

```http
POST /api/users
Authorization: Bearer <Firebase_ID_token>
Content-Type: application/json

{
  "uid": "abc123vendor",
  "email": "vendor@example.com",
  "name": "John",
  "username": "johnvendor",
  "phoneNumber": "",
  "userType": "vendor",
  "isVerified": false,
  "createdAt": "2026-02-27T12:00:00.000Z",
  "businessName": "The Cozy Cafe",
  "businessAddress": "123 Main St"
}
```

Backend: verify the token and ensure `body.uid` matches the token’s `uid`. Insert into `users` (and into `vendors` when `userType === 'vendor'` if your schema has a separate vendors table).

---

## 2. Vendors

| Method | Path                | Description                            | Request body                                                                                                                                                                                                                                                                     | Response |
| ------ | ------------------- | -------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| PATCH  | `/api/vendors/:uid` | Update vendor profile (uid = users.id) | Partial vendor (businessName, businessAddress, description, defaultCapacity, phoneNumber, coverPhotoUrl, profilePhotoUrl, placePhotoUrls, operatingHours, isReservable, reservationSlotMinutes, **activityCategories**, **venueLocation**, **priceRangeMin**, **priceRangeMax**) | 200      |

**Discovery/filtering (vendor app, post-signup onboarding):**

- `activityCategories` (array of strings): e.g. `["Restaurants", "Cafés", "Padel"]`. Allowed values: Restaurants, Cafés, Dessert, Padel, Football, Gym, Bowling, Billiards, Cinema, Gaming / VR, Escape Room, Parks / Outdoor, Boat Trip.
- `venueLocation` (string): one of `"5th Settlement"` or `"Zayd"`.
- `priceRangeMin` (integer): starting price (e.g. EGP).
- `priceRangeMax` (integer, optional): max price.

**Reservation fields (vendor app):**

- `isReservable` (boolean): whether the vendor accepts reservations.
- `reservationSlotMinutes` (integer, optional): duration of each reservation slot in minutes (e.g. 30, 45, 60, 90, 120). Sent only when `isReservable` is true; backend can store `null` when reservable is false.

The app uploads images to **Firebase Storage** (paths like `vendors/{uid}/cover.jpg`, `profile.jpg`, `place_0.jpg`), then sends the returned URLs in this PATCH so you store them in Postgres (e.g. `vendors.logo_url`, `cover_photo_url`, `place_photo_urls`).

---

## 3. Admin

| Method | Path                              | Description                                 | Request body | Response                     |
| ------ | --------------------------------- | ------------------------------------------- | ------------ | ---------------------------- |
| GET    | `/api/admin/validate-key?key=...` | Validate admin key (e.g. for admin sign-up) | —            | `{ "valid": true \| false }` |

---

## 4. Plans

| Method | Path                                       | Description                                                         | Request body          | Response                                               |
| ------ | ------------------------------------------ | ------------------------------------------------------------------- | --------------------- | ------------------------------------------------------ |
| POST   | `/api/plans`                               | Create hosted plan                                                  | Plan body (see below) | `{ "id": "plan_id" }` or plan object                   |
| GET    | `/api/plans/:id`                           | Get plan by id                                                      | —                     | Plan object                                            |
| PATCH  | `/api/plans/:id`                           | Update plan (maxParticipants, scheduledDate, activityTimes, status) | Partial fields        | 200                                                    |
| GET    | `/api/plans?hostUserId=:uid`               | List hosted plans for user                                          | —                     | `{ "items": [ plan, ... ] }` or `{ "plans": [ ... ] }` |
| GET    | `/api/plans/public?excludeHostUserId=...`  | List public (published) plans; optional exclude host                | —                     | `{ "items": [ plan, ... ] }` or `{ "plans": [ ... ] }` |
| GET    | `/api/plans/count-by-host?hostUserId=:uid` | Count hosted plans for profile stats                                | —                     | `{ "count": number }`                                  |

**Plan body (POST):**  
`hostUid` (or `host_user_id`), `template` (object: `title`, `description`, `tags` (array), `imageUrl`, `activities` (array of `{ name, time, endTime, location, description?, imageUrl?, needsReservation? }`)), `isPublic`, `maxParticipants`?, `scheduledDate`?, `activityTimes`? (map), `status` (e.g. `published`).

**Plan object in responses:**  
Include `id`; same shape as body (camelCase or snake_case). `createdAt` as ISO8601 or timestamp. App filters out `status === 'cancelled'` for “my plans” lists.

---

## 5. Plan invites (private)

| Method | Path                           | Description           | Request body                             | Response                                                   |
| ------ | ------------------------------ | --------------------- | ---------------------------------------- | ---------------------------------------------------------- |
| POST   | `/api/plans/:planId/invites`   | Create invites        | `{ "inviteeUids": [ "uid1", "uid2" ] }`  | 200                                                        |
| GET    | `/api/plans/:planId/invites`   | List invites for plan | —                                        | `{ "items": [ invite, ... ] }` or `{ "invites": [ ... ] }` |
| PATCH  | `/api/plans/invites/:inviteId` | Respond to invite     | `{ "status": "accepted" \| "declined" }` | 200                                                        |

**Invite object:** `id`, `hostedPlanId`/`hosted_plan_id`, `inviterUid`/`inviter_uid`, `inviteeUid`/`invitee_uid`, `status`, `respondedAt`/`responded_at`? (ISO8601).

---

## 6. Plan join requests (public)

| Method | Path                                  | Description                                               | Request body                             | Response                                                     |
| ------ | ------------------------------------- | --------------------------------------------------------- | ---------------------------------------- | ------------------------------------------------------------ |
| POST   | `/api/plans/:planId/join-requests`    | Create join request (requester = current user from token) | —                                        | 200                                                          |
| GET    | `/api/plans/:planId/join-requests`    | List join requests for plan                               | —                                        | `{ "items": [ request, ... ] }` or `{ "requests": [ ... ] }` |
| GET    | `/api/plans/:planId/join-requests/me` | Current user’s join request for this plan (if any)        | —                                        | Request object or 404                                        |
| PATCH  | `/api/plans/join-requests/:requestId` | Approve or reject                                         | `{ "status": "approved" \| "rejected" }` | 200                                                          |

**Join request object:** `id`, `hostedPlanId`/`hosted_plan_id`, `requesterUid`/`requester_uid`, `status`, `createdAt`/`created_at` (ISO8601).

---

## 7. Friends

| Method | Path                                      | Description                                        | Request body            | Response                                                                                                   |
| ------ | ----------------------------------------- | -------------------------------------------------- | ----------------------- | ---------------------------------------------------------------------------------------------------------- |
| GET    | `/api/friends/search?q=...`               | Search users by username prefix (for “add friend”) | —                       | `{ "items": [ user, ... ] }` or `{ "users": [ ... ] }` – exclude current user; only `user_type === 'user'` |
| POST   | `/api/friends/requests`                   | Send friend request                                | `{ "toUserId": "uid" }` | 200                                                                                                        |
| POST   | `/api/friends/requests/:requestId/accept` | Accept friend request                              | —                       | 200                                                                                                        |
| DELETE | `/api/friends/requests/:requestId`        | Cancel or decline request                          | —                       | 200                                                                                                        |
| DELETE | `/api/friends/:otherUserId`               | Remove friendship (current user from token)        | —                       | 200                                                                                                        |
| GET    | `/api/friends/check?userId=:otherUserId`  | Are current user and otherUserId friends?          | —                       | `{ "friends": true \| false }`                                                                             |
| GET    | `/api/friends`                            | List current user’s friends                        | —                       | `{ "items": [ uid or user summary, ... ] }` or `{ "friends": [ ... ] }`                                    |
| GET    | `/api/friends/requests/received`          | Received friend requests                           | —                       | `{ "items": [ request, ... ] }` or `{ "requests": [ ... ] }`                                               |
| GET    | `/api/friends/requests/sent`              | Sent friend requests                               | —                       | Same shape                                                                                                 |

Friend request object: `id`, `fromUid`/`from_user_id`, `toUid`/`to_user_id`, `status`?, `createdAt`/`created_at`?.

---

## 8. How the Flutter app uses these

- **Auth:** Sign up / sign in with Firebase (email or Google). After sign-up or first Google sign-in, the app calls **POST /api/users** with the user payload (uid = Firebase uid). On each auth state change, it loads the user via **GET /api/users/:uid**.
- **Profile / vendor:** Updates go to **PATCH /api/users/:uid** or **PATCH /api/vendors/:uid**. After uploading a photo to Firebase Storage, the app sends the URL in the PATCH.
- **Plans:** Create → **POST /api/plans**. List “my plans” → **GET /api/plans?hostUserId=:uid**. Public discover → **GET /api/plans/public**. Invites and join requests use the endpoints above. The app polls these (no WebSockets) so returning JSON is enough.
- **Friends:** Search → **GET /api/friends/search**. Send/accept/cancel request and remove friend use the endpoints above. Friends list and request lists are polled.

---

## 9. Summary checklist for backend

- [ ] Verify Firebase ID token on every protected request; use `uid` as `users.id`.
- [ ] Implement **Users** (GET me, GET :uid, POST create, PATCH update) and optional username/email availability.
- [ ] Implement **Vendors** PATCH (and create vendor row when POST /api/users with userType vendor, if your design uses a separate `vendors` table).
- [ ] Implement **Admin** validate-key.
- [ ] Implement **Plans** CRUD, list by host, list public, count-by-host.
- [ ] Implement **Plan invites** and **plan join requests** (create, list, respond/approve/reject, “my” join request).
- [ ] Implement **Friends**: search, send/accept/cancel request, remove friend, check friends, list friends, list received/sent requests.
- [ ] Use your existing **PostgreSQL** schema (users, vendors, plans, plan_participants, plan_activities, friend_requests, friendships, etc.) and map the API paths to it. Prefer returning **camelCase** for compatibility with the app’s current parsing, or document snake_case and the app can stay as-is (it already supports both in models).

If you need the same design in one place (Firebase + Postgres), see **DATABASE_DESIGN.md** in this repo for tables and enums.

---

## 10. Flutter app configuration

- Base URL is set in `app/lib/config/api_config.dart` (default `http://localhost:3000`).
- To point to your backend:  
  `flutter run --dart-define=INN_API_URL=https://your-api.com`  
  or change `kInnApiBaseUrl` in `api_config.dart`.
- All requests that need auth send **Authorization: Bearer &lt;Firebase_ID_token&gt;**; the app obtains the token via `FirebaseAuth.instance.currentUser?.getIdToken()`.

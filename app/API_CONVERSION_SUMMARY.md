# INN Flutter app – API conversion summary

This app is **frontend-only**. All database reads/writes go through your backend API (PostgreSQL). Firebase is used only for **Auth** and **Storage** (file uploads); the app sends the Firebase ID token on each API request.

---

## Where we did the conversion (data now via API)

| Area              | What was changed                                                                                                                                                             | Files                                                               |
| ----------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| **Auth / users**  | User profile and vendor profile are read/created/updated via API. Firebase Auth is still used for sign-in, sign-up, Google sign-in, password reset.                          | `lib/services/auth_service.dart`                                    |
| **Plans**         | Create, update, get, list (my plans, public plans), cancel, invites, join requests – all go through API. Real-time streams were replaced with **polling** (every 8 seconds). | `lib/services/plan_service.dart`                                    |
| **Friends**       | Search users, send/accept/cancel friend request, remove friend, list friends, list received/sent requests – all via API. Streams replaced with polling.                      | `lib/services/friend_service.dart`                                  |
| **Profile stats** | User profile screen no longer queries Firestore; plans count comes from `PlanService.getHostedPlansCountForUser()`, friends from `FriendService.getFriendsStream()`.         | `lib/user/pages/user_profile_screen.dart`                           |
| **API client**    | New HTTP client that attaches the Firebase ID token to every request.                                                                                                        | `lib/services/api_client.dart`, `lib/services/inn_api_service.dart` |
| **Config**        | Base URL for the backend is configurable.                                                                                                                                    | `lib/config/api_config.dart`                                        |
| **Models**        | Plan and user models parse both camelCase and snake_case and ISO dates (for API responses). Firestore `Timestamp` dependency removed from plan models.                       | `lib/models/plan_models.dart`, `lib/models/user_model.dart`         |

**Storage:** The app still uploads images to **Firebase Storage** (e.g. `vendors/{uid}/cover.jpg`). After upload it gets the download URL and sends it to the backend via **PATCH /api/vendors/:uid** (or user profile) so you store the URL in Postgres. No change to `lib/services/storage_service.dart` except that callers now persist URLs via the API.

---

## Where we did not change (by design)

- **Firebase Auth** – Still used for identity (email/password, Google). The backend must verify the ID token and use `uid` as `users.id` in Postgres.
- **Firebase Storage** – Still used for all image uploads; only the **URL** is sent to the backend to store.
- **Firestore** – Removed from the app. No app data is stored in Firestore. If you need real-time later, you can use your backend (e.g. WebSockets) or optional Firestore only for ephemeral presence (see DATABASE_DESIGN.md).
- **Screens / UI** – No changes to flows or screens; only the data layer (services) was switched from Firestore to API. One small fix: admin sign-up now uses `AuthService.signUpAdmin()` (validates admin key then creates user via API).

---

## What the backend must implement

See **INN_BACKEND_API.md** (in the repo root) for the full list of endpoints, request/response shapes, and how the Flutter app uses them. Summary:

- **Auth:** Verify Firebase ID token; use `uid` as user id.
- **Users:** GET/POST/PATCH; optional username/email availability.
- **Vendors:** PATCH (and create vendor when creating user with `userType: vendor` if your schema has a separate vendors table).
- **Admin:** GET validate-key.
- **Plans:** CRUD, list by host, list public, count-by-host, invites, join requests.
- **Friends:** Search, send/accept/cancel request, remove friend, check friends, list friends and requests.

---

## How to run the app against your backend

1. Set the API base URL, e.g.:  
   `flutter run --dart-define=INN_API_URL=https://your-backend.com`  
   or edit `lib/config/api_config.dart` (default is `http://localhost:3000`).
2. Ensure the backend is running and implements the endpoints in **INN_BACKEND_API.md**.
3. The app sends `Authorization: Bearer <Firebase_ID_token>` on every request; your backend must verify this token and use the decoded `uid` for authorization and Postgres lookups.

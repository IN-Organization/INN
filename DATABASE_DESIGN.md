# INN – Database design (Firebase + PostgreSQL)

## 1. Firebase

### 1.1 Firebase Authentication

- **Use:** Identity only. No custom schema; Firebase stores accounts and tokens.
- **Backend rule:** After validating the Firebase ID token, use the **uid** as the primary key for `users` (and `vendors`) in Postgres. Do not duplicate passwords or auth state in Postgres.

### 1.2 Firebase Storage

- **Use:** All file uploads (images). Structure is path-based.
- **Paths:** `users/{uid}/avatar`, `users/{uid}/cover`, `vendors/{uid}/logo`, `vendors/{uid}/cover`, `vendors/{uid}/place/{index}`, `plans/{plan_id}/cover`, `plans/{plan_id}/activities/{activity_id}`.
- Store only the resulting **URL** in Postgres (e.g. `users.profile_photo_url`, `vendors.logo_url`, `plan_activities.image_url`).

### 1.3 Firestore (optional – real-time only)

- Use only for live subscriptions (e.g. presence, typing). App data lives in Postgres.
- Do **not** store users, plans, activities, bookings, payments, or friendships in Firestore.

---

## 2. PostgreSQL (app data – source of truth)

### 2.1 Enums

- `user_type_enum` → admin | user | vendor
- `plan_status_enum` → draft | published | cancelled | completed
- `participant_role_enum` → host | participant
- `participant_status_enum` → pending | accepted | declined
- `booking_status_enum` → pending | confirmed | cancelled
- `payment_status_enum` → unpaid | paid
- `friend_request_status_enum` → pending | accepted | rejected
- `vendor_status_enum` → pending | approved | rejected | suspended | active
- `category_status_enum` → active | inactive

### 2.2 Tables (summary)

- **users** (id = Firebase Auth UID): id (pk), full_name, username, email, phone_number, user_type, is_verified, created_at, updated_at
- **vendors** (id → users.id): id (pk), vendor_type, business_name, location, contact_phone, contact_email, description, logo_url, cover_photo_url, profile_photo_url, place_photo_urls (jsonb), capacity, price_range_min, price_range_max, status, operating_hours (jsonb), joined_date, created_at, updated_at
- **vendor_offerings**, **plans**, **categories**, **plan_categories**, **plan_participants**, **plan_activities**, **participant_payments**, **bookings**, **friend_requests**, **friendships** (user_id_1, user_id_2 with user_id_1 < user_id_2)

---

## 3. How Firebase and PostgreSQL connect

- **Auth:** User signs in with Firebase → backend verifies ID token → gets uid → reads/writes users/vendors in Postgres keyed by uid.
- **Storage:** App uploads to Firebase Storage → gets URL → saves URL in Postgres via API.
- **App data:** All CRUD for users, vendors, plans, activities, bookings, payments, friends goes to your API → PostgreSQL.

See **INN_BACKEND_API.md** for the exact API the Flutter app calls.

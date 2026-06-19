# IN — Social Hangout Planning Platform

IN is a mobile social planning platform that unifies group outing coordination into a single workflow: plan discovery, friend invitations, real-time RSVP, atomic venue booking, and payment splitting. It eliminates the fragmentation of coordinating a group outing across messaging apps, separate booking services, and ad-hoc payment tools, starting with the Cairo area.

## Team Members

| Name | ID | Program |
|---|---|---|
| Zeyad Waleed | 202201767 | B.Sc. CS – Software Development |
| Karim Ashraf | 202202209 | B.Sc. CS – Software Development |
| Ahmed Taha | 202200981 | B.Sc. CS – Software Development |
| Faris Sharara | 202201185 | B.Sc. CS – Software Development |

## Supervisor

Dr. Doaa Shawky

## Problem Statement

Organizing a group social outing currently requires juggling multiple disconnected tools: messaging apps for coordination, separate booking services for each venue, and informal payment tools for splitting costs. This fragmentation increases planning overhead, causes miscommunication and double-booking, and frequently causes plans to collapse before they happen — especially for outings that span more than one venue in an evening (for example, padel followed by dinner). No existing platform in the Egyptian market combines plan discovery, group coordination, venue booking, and payment splitting into a single end-to-end workflow.

## Features

- **Multi-activity plans** — bundle one or more venue activities (restaurants, padel courts, escape rooms, entertainment centres) into a single coordinated outing
- **Plan discovery feed** — browse curated and public plans by category and location
- **Friend network** — search, send, and accept friend requests within the app
- **Invitations & real-time RSVP** — invite friends to a plan and track in/out responses live
- **Atomic venue booking** — reserve plan activities or book a vendor directly, with database-level protection against double-booking
- **Payments** — pay via Visa card (Paymob hosted checkout) or cash, with support for splitting costs across participants
- **QR ticket & check-in** — confirmed bookings generate a QR code for venue check-in
- **Real-time chat** — plan-scoped and public-activity-scoped chat via Socket.IO
- **Vendor ecosystem** — vendors manage their profile, availability, and bookings from a dedicated interface
- **Community ratings** — verified-attendance reviews tied to a completed booking
- **Push & in-app notifications** — invites, RSVPs, bookings, and payment events delivered via Firebase Cloud Messaging and an in-app feed
- **Admin dashboard** — platform operators manage users, vendors, plans, categories, banners, and the dynamic plan questionnaire

## System Architecture

IN is built as a **modular monolith**: a single Node.js/Express backend organized into independent domain modules (auth, plans, bookings, payments, vendors, friends, notifications, admin), each following a route → controller → service → repository pattern. Two client applications consume the same REST API:

- **Flutter mobile app** (Android) — serves both end users and vendors from a single codebase, routed by role
- **React admin dashboard** — platform governance for operators

```
┌─────────────────────┐   ┌─────────────────────┐
│   Flutter Mobile App │   │  React Admin Dashboard │
│   (User + Vendor)    │   │      (IN-Owner)        │
└──────────┬───────────┘   └───────────┬───────────┘
           │         HTTPS / REST       │
           └─────────────┬──────────────┘
                          ▼
         ┌─────────────────────────────────┐
         │   Express API — Modular Monolith  │
         │  Auth · Plans · Bookings · Payments │
         │  Vendors · Friends · Notifications  │
         └───┬───────────┬───────────┬───────┘
             ▼           ▼           ▼
       ┌──────────┐ ┌──────────┐ ┌──────────┐
       │PostgreSQL│ │ Firebase │ │  Paymob  │
       │(Supabase)│ │Auth · FCM│ │ Payments │
       └──────────┘ └──────────┘ └──────────┘
                          │
                          ▼
                   ┌──────────────┐
                   │ Redis/BullMQ │
                   │ (push queue) │
                   └──────────────┘
```

Booking integrity is enforced with PostgreSQL partial unique indexes rather than application-layer checks, preventing double-booking under concurrent requests. Payment confirmation is handled via HMAC-verified Paymob webhooks with an idempotency table to guard against duplicate processing.

## Technologies Used

**Frontend (Mobile)**
- Flutter (Dart) — cross-platform mobile app, Android target
- Provider — state management
- Socket.IO client — real-time chat
- `mobile_scanner` — QR check-in
- `webview_flutter` — embedded Paymob checkout

**Frontend (Admin Dashboard)**
- React + Vite
- React Router, Axios

**Backend**
- Node.js + Express (TypeScript)
- Socket.IO — real-time chat server
- BullMQ + Redis — asynchronous push notification queue
- Sharp — server-side image compression (WebP)
- Jest + Supertest — automated testing

**Database**
- PostgreSQL 15 (hosted on Supabase) — primary relational store with Row-Level Security
- Versioned SQL migrations for schema management

**Cloud Services**
- Firebase Authentication — identity provider
- Firebase Cloud Messaging — push notifications
- Firebase Storage / Supabase Storage — media assets
- Paymob — payment gateway (Visa card, PCI-DSS scope minimized via hosted checkout)

**DevOps**
- Vercel — backend API and admin dashboard hosting
- Git / GitHub — version control across three repositories
- Prometheus-format metrics (`/metrics`), health/readiness endpoints (`/health`, `/health/ready`)

## Setup Instructions

The project spans three repositories: **IN-Backend**, **INN** (Flutter app), and **IN-Owner** (admin dashboard).

### Backend (IN-Backend)

```bash
git clone https://github.com/IN-Organization/IN-Backend.git
cd IN-Backend
npm install
cp .env.example .env
# Fill in: DATABASE_URL, FIREBASE_SERVICE_ACCOUNT, PAYMOB_API_KEY,
# PAYMOB_HMAC_SECRET, ADMIN_JWT_SECRET, REDIS_URL
npm run db:migrate
npm run dev
```

The API starts on `http://localhost:3000` by default, with hot reload via `ts-node-dev`.

### Flutter Mobile App (INN)

```bash
git clone https://github.com/IN-Organization/INN.git
cd INN
flutter pub get
flutter run --dart-define=API_BASE_URL=http://localhost:3000
```

Requires the Flutter SDK and an Android emulator or physical device. Firebase configuration files (`google-services.json`) must be placed under `android/app/`.

### Admin Dashboard (IN-Owner)

```bash
git clone https://github.com/IN-Organization/IN-Owner.git
cd IN-Owner
npm install
cp .env.example .env
# Fill in: VITE_API_BASE_URL
npm run dev
```

The dashboard starts on `http://localhost:5173` by default.

## Deployment Instructions

- **Backend** — deployed to Vercel as a serverless Express function. Push to `main` triggers a build; TypeScript compiles to `dist/`. Production: `https://api.inhangouts.com`.
- **Admin Dashboard** — deployed to Vercel as a static Vite build. Production: `https://admin.inhangouts.com`.
- **Database** — Supabase-managed PostgreSQL. Schema changes are applied via `npm run db:migrate` against the production connection string.
- **Mobile App** — built locally to an APK/AAB with the production API URL injected via `--dart-define`, then installed directly on Android devices (not distributed via Play Store at this stage).

Environment variables for all three deployments are managed through each platform's environment variable settings and are never committed to the repository.

## Usage Guide

1. **Register** as a user or vendor from the account type selection screen.
2. **Users** — browse the home feed, open a plan to see its activities, invite friends, and reserve a venue with Visa card or cash.
3. **Hosts** — create a custom plan, add activities, and invite friends from the in-app friends list.
4. **Vendors** — set availability, view incoming bookings on a weekly schedule, and check in guests by scanning their plan ticket QR code.
5. **Admins** — log in to the dashboard to approve vendor applications, manage plans/categories/banners, and review platform metrics.



## Repository Structure

```
IN-Backend/
├── src/
│   ├── routes/        # Express route modules (12 domains)
│   ├── controllers/
│   ├── services/
│   ├── middleware/    # auth, admin key, error handling
│   └── db/            # migrations, pool config
├── tests/              # Jest + Supertest
└── package.json

INN/ (Flutter)
├── lib/
│   ├── screens/        # user + vendor UI
│   ├── services/       # InnApiService, push, chat
│   └── widgets/
└── pubspec.yaml

IN-Owner/ (React Admin)
├── src/
│   ├── pages/
│   ├── components/
│   └── api/
└── package.json
```

## API Documentation

Full endpoint documentation is available in `IN-Backend/docs/openapi.yaml`. Representative endpoints:

| Method | Endpoint | Description |
|---|---|---|
| GET | `/api/plans/public` | Public plan discovery feed |
| POST | `/api/bookings` | Create a reservation |
| POST | `/api/payments/paymob/session` | Start Paymob card checkout |
| GET | `/api/vendors/me/bookings` | Vendor's booking schedule |
| GET | `/health` | Liveness probe |
| GET | `/metrics` | Prometheus metrics |

## License

This project was developed as a graduation project at Zewail City of Science and Technology, School of Computer Science and Artificial Intelligence, under the supervision of Dr. Doaa Shawky. All rights reserved by the project team unless otherwise stated.
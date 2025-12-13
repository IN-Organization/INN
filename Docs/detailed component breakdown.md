## FRONTEND COMPONENTS

### Mobile App

#### 1. User Auth Module

**Function:**  
Manages user authentication and authorization for the mobile application, ensuring secure access to platform features.

**Inputs:**
- User credentials (email, password)
- Social login tokens (Google, Facebook, Apple)
- Password reset requests
- Biometric authentication data

**Expected Outputs:**
- Authentication tokens (JWT)
- User session data
- Authentication status (success/failure)
- Error messages for invalid credentials

**Main Functionality:**
- User registration with email verification
- Email/password authentication
- Social media OAuth integration (Google, Facebook, Apple)
- Biometric authentication for quick login
- Session management and token refresh
- Password recovery and reset functionality
- Logout and session termination

**Technology Stack:**
- **Framework:** Flutter - for cross-platform mobile development with single codebase
- **Authentication:** supabase_flutter package - provides built-in support for multiple auth methods and secure token management
- **Social Auth:** Built-in Supabase OAuth providers for Google, Facebook, Apple
- **Biometric:** local_auth package - for fingerprint and face recognition
- **Secure Storage:** flutter_secure_storage - for secure credential storage on device
- **State Management:** provider package - simple and efficient state management

**Justification:** Supabase Authentication eliminates the need to build custom authentication infrastructure, provides enterprise-grade security, and handles token management automatically. Flutter's Supabase package ensures compatibility and ease of integration.

---

#### 2. User Management Module

**Function:**  
Handles user profile management, preferences, and account settings within the mobile application.

**Inputs:**
- User profile data (name, bio, interests)
- Profile photo uploads (image files)
- Preference settings (notifications, privacy)
- Friend connection requests
- Group shortcuts creation data

**Expected Outputs:**
- Updated user profile data
- Profile completion status percentage
- Friend lists and group shortcuts
- User preferences configuration
- Success/error notifications

**Main Functionality:**
- Create and edit user profiles (bio, interests, availability)
- Upload and manage profile photos
- Add, remove, and block users (friend management)
- Create group shortcuts for frequent hangout groups
- Configure notification and privacy preferences
- View personal activity history
- Manage account settings

**Technology Stack:**
- **Framework:** Flutter
- **Image Handling:** image_picker package - for photo selection from gallery/camera
- **Image Compression:** flutter_image_compress package - reduces image size before upload
- **Backend Database:** supabase_flutter package - real-time profile data synchronization
- **Storage:** Supabase Storage via supabase_flutter - for uploading and retrieving profile photos
- **Forms:** flutter_form_builder package - simplified form handling and validation
- **State Management:** provider package

**Justification:** Supabase Storage provides CDN-backed file storage with automatic scaling. Supabase Realtime enables real-time synchronization so profile updates appear instantly. Image compression reduces bandwidth usage and upload times.

---

#### 3. Plans Module

**Function:**  
Enables users to discover, create, view, and manage hangout plans with multi-activity booking capabilities.

**Inputs:**
- Search queries and filters (location, date, activity type, price range)
- Plan creation data (activities, venues, dates, times, participants)
- Plan invitation data (friend IDs, group shortcut IDs)
- RSVP responses (yes, no, maybe)
- Plan modification requests

**Expected Outputs:**
- List of available plans (curated and public)
- Detailed plan information (itinerary, venues, costs, participants)
- Created plan confirmation
- Invitation status updates
- Real-time RSVP tracking
- Plan recommendations based on user preferences

**Main Functionality:**
- Browse and search curated multi-activity plans with filtering
- Create custom plans with multiple venues and activities
- Invite friends individually or via group shortcuts
- Join public plans to meet new people
- Real-time RSVP tracking and participant list management
- View detailed plan information (itinerary, costs breakdown, participant list)
- Edit or cancel plans with automatic participant notifications
- Automatic booking coordination for all activities in a plan
- Receive plan recommendations based on interests and history

**Technology Stack:**
- **Framework:** Flutter
- **Database:** supabase_flutter package - for real-time plan data and RSVP synchronization
- **Maps Integration:** google_maps_flutter package - for venue location display and navigation
- **Calendar UI:** table_calendar package - for date selection interface
- **Push Notifications:** firebase_messaging package - for plan updates and invitations
- **HTTP Requests:** http package - for calling backend APIs
- **State Management:** provider package

**Justification:** Supabase Realtime enables instant RSVP updates visible to all participants. Google Maps integration is essential for location-based features. Firebase Cloud Messaging provides reliable cross-platform push notifications.

---

#### 4. User Payment Module

**Function:**  
Manages payment processing and cost splitting for plan participants without storing funds.

**Inputs:**
- Payment method details (card information, digital wallet tokens)
- Split payment configurations (participant list, amounts per person)
- Payment amount and breakdown
- Participant payment confirmations

**Expected Outputs:**
- Payment status (pending, processing, completed, failed)
- Split cost breakdown per participant
- Payment receipts
- Transaction history
- Payment reminders for pending amounts

**Main Functionality:**
- Automatic cost calculation and equal/custom splitting among participants
- Support multiple payment methods (credit/debit cards, Apple Pay, Google Pay)
- Secure payment processing through gateway integration
- Track individual payment status per participant
- Send payment reminders and notifications
- Generate and display transaction history
- Process refunds for cancelled plans
- Display itemized receipts

**Technology Stack:**
- **Framework:** Flutter
- **Payment UI:** paymob_payment package - Paymob integration with pre-built UI components
- **Backend Communication:** http package - for secure API calls to Supabase Edge Functions
- **Local Storage:** shared_preferences package - for caching payment history
- **Push Notifications:** firebase_messaging package - for payment status updates
- **State Management:** provider package

**Justification:** Paymob is Egypt's leading payment gateway, supporting local payment methods (cards, mobile wallets, cash collection). The Flutter package provides pre-built, customizable payment UI components that simplify implementation while maintaining compliance with local regulations.

---

### Venue Dashboard (Web Application)

#### 1. Venue Auth Module

**Function:**  
Provides secure authentication and access control for venue owners and staff to manage their business profiles.

**Inputs:**
- Venue account credentials (email, password)
- Password reset requests
- Session tokens

**Expected Outputs:**
- Authentication tokens with role-based permissions (owner, manager, staff)
- Session data
- Authentication status
- Access control permissions

**Main Functionality:**
- Venue account registration and email verification
- Role-based access control for different staff levels
- Session management with automatic timeout
- Password recovery and reset
- Audit logging of authentication events

**Technology Stack:**
- **Framework:** Flutter Web - same codebase as mobile with web compilation
- **Authentication:** supabase_flutter package - consistent auth across platforms
- **State Management:** provider package
- **Routing:** go_router package - declarative routing for web

**Justification:** Using Flutter Web allows code reuse from mobile app (80-90% shared code). Supabase Authentication with Row Level Security (RLS) enables role-based access without additional infrastructure.

---

#### 2. Venue Management Module

**Function:**  
Enables venue owners to manage their business profile, availability, pricing, and service offerings on the platform.

**Inputs:**
- Venue details (name, description, amenities, capacity)
- Venue photos and media files
- Operating hours and availability calendar
- Pricing structures and packages
- Special offers and promotions

**Expected Outputs:**
- Updated venue profile
- Availability status and calendar view
- Booking statistics (daily/weekly/monthly)
- Revenue reports
- Customer reviews and ratings display

**Main Functionality:**
- Create and update venue profile (details, photos, amenities)
- Manage availability calendar with real-time updates
- Configure pricing and package options
- Set capacity limits and prevent overbooking
- View analytics dashboard (bookings, revenue, popular time slots)
- Monitor and respond to customer reviews
- Create promotional campaigns and special offers

**Technology Stack:**
- **Framework:** Flutter Web
- **Database:** supabase_flutter package - venue data storage and real-time updates
- **Storage:** Supabase Storage via supabase_flutter - venue photos and media
- **Calendar UI:** table_calendar package - availability management interface
- **Charts:** fl_chart package - analytics visualization
- **Forms:** flutter_form_builder package - venue profile forms
- **Image Upload:** file_picker package - multi-file selection for web

**Justification:** Supabase enables real-time booking updates visible immediately. fl_chart is a native Flutter charting library with good performance on web. File picker handles web-specific file upload requirements.

---

#### 3. Plans Module (Registration)

**Function:**  
Allows venues to register their venue for specific plans and manage their participation in multi-activity hangouts.

**Inputs:**
- Plan registration requests
- Availability confirmations for specific dates/times
- Capacity allocation for plans
- Pricing for plan-specific activities
- Special requirements or notes

**Expected Outputs:**
- Plan registration confirmations
- Booking details for registered plans
- Participant information
- Revenue allocation from plans
- Plan-specific notifications

**Main Functionality:**
- Browse available plans seeking venue participation
- Register venue as an activity location for plans
- Confirm availability and allocate capacity for specific dates
- Set pricing for plan-specific bookings
- Receive automatic booking confirmations
- Manage plan-specific reservations
- Track revenue from plan participations

**Technology Stack:**
- **Framework:** Flutter Web
- **Database:** supabase_flutter package - plan data and registration status
- **Push Notifications:** firebase_messaging package (web) - browser push notifications
- **State Management:** provider package

**Justification:** Supabase Realtime enables instant booking notifications. Browser push notifications keep venues informed of new booking requests without keeping the dashboard open.

---

#### 4. Venue Payment Module

**Function:**  
Manages payment reception and financial transactions for venue bookings through the platform.

**Inputs:**
- Booking payment confirmations
- Payout preferences (bank account details)
- Payment dispute information
- Refund requests

**Expected Outputs:**
- Payment received notifications
- Payout schedules and status
- Transaction history with details
- Financial reports (daily, weekly, monthly)
- Tax documentation

**Main Functionality:**
- Track payment receipts in real-time
- Configure automated payout scheduling to bank accounts
- View detailed transaction history
- Generate revenue analytics and reports
- Process refund requests
- Generate invoices for bookings
- Export financial data for tax reporting

**Technology Stack:**
- **Framework:** Flutter Web
- **Database:** supabase_flutter package - transaction records
- **Charts:** fl_chart package - financial visualization
- **Export:** csv package - export financial reports to CSV

**Justification:** Paymob Connect handles marketplace payments securely, automatically splitting payments between platform and venues. CSV export enables venues to use data in accounting software.

---

### Admin Dashboard (Web Application)

#### 1. Admin Auth Module

**Function:**  
Provides highly secure authentication for platform administrators with advanced access controls.

**Inputs:**
- Admin credentials with elevated privileges
- Session tokens

**Expected Outputs:**
- Admin authentication tokens with full permissions
- Role-based access levels (super admin, moderator, support)
- Security audit trails
- Session management data

**Main Functionality:**
- Secure admin login with mandatory authentication
- Role-based admin permissions (super admin, moderator, support)
- Session timeout with re-authentication requirements
- Comprehensive audit logging of all admin actions
- Emergency access protocols

**Technology Stack:**
- **Framework:** Flutter Web
- **Authentication:** supabase_flutter package with Row Level Security (RLS)
- **Audit Logging:** supabase_flutter package - store all admin actions
- **State Management:** provider package

**Justification:** Supabase RLS policies enable granular permission control without additional infrastructure. PostgreSQL provides tamper-proof audit logs with timestamps.

---

#### 2. Admin Management Module

**Function:**  
Enables super admins to manage other administrator accounts and their permissions across the platform.

**Inputs:**
- New admin account creation requests
- Permission modification requests
- Admin role assignments
- Admin activity monitoring queries

**Expected Outputs:**
- Admin account status (active, suspended)
- Permission matrices
- Activity reports per admin
- Security alerts for suspicious behavior

**Main Functionality:**
- Create and delete admin accounts
- Assign and modify admin roles and permissions
- Monitor admin activities across the platform
- Suspend or revoke admin access
- Generate admin activity reports
- Configure security policies

**Technology Stack:**
- **Framework:** Flutter Web
- **Backend:** Supabase Admin API (via Edge Functions) - elevated user management
- **Database:** supabase_flutter package - admin data and activity logs
- **Tables:** data_table_2 package - advanced data tables with sorting/filtering

**Justification:** Supabase Admin API provides server-side user management capabilities. data_table_2 offers desktop-optimized tables with built-in features.

---

#### 3. Plans Module (Management)

**Function:**  
Provides administrators with tools to oversee, moderate, and manage all plans on the platform.

**Inputs:**
- Plan search and filter criteria
- Plan moderation requests
- Content flagging reports
- Plan approval/rejection decisions
- Featured plan selections

**Expected Outputs:**
- Complete plan listings with moderation status
- Moderation decisions and actions
- Platform-wide plan analytics
- Content moderation reports
- Featured plan configurations

**Main Functionality:**
- View and search all plans (public and private)
- Moderate flagged or reported plans
- Approve/reject venue registrations for plans
- Feature and promote high-quality plans
- Monitor plan completion rates and satisfaction
- Remove inappropriate or policy-violating plans
- Generate platform-wide plan analytics
- Manage plan categories and tags

**Technology Stack:**
- **Framework:** Flutter Web
- **Database:** supabase_flutter package - full plan data access
- **Tables:** data_table_2 package - plan listings with advanced filtering
- **Charts:** fl_chart package - analytics visualization
- **State Management:** provider package

**Justification:** Supabase Row Level Security (RLS) can grant admins read access to all documents. data_table_2 provides necessary features for managing large datasets efficiently.

---

#### 4. Dashboard Analytics Module

**Function:**  
Provides comprehensive analytics and insights for platform administrators to monitor overall system performance, user engagement, and business metrics.

**Inputs:**
- Date range filters for analytics queries
- Metric selection (users, plans, venues, revenue)
- Comparison period selections
- Export requests for analytics data
- Custom report parameters

**Expected Outputs:**
- Platform-wide KPIs (total users, active users, plans created, revenue)
- User growth and retention metrics
- Plan creation and completion trends
- Venue performance analytics
- Revenue and transaction analytics
- Geographic distribution of users and activities
- User engagement metrics (DAU, MAU, session duration)
- Real-time system health metrics

**Main Functionality:**
- Display real-time platform KPIs on dashboard
- Track user registration and growth trends
- Monitor plan creation, completion, and cancellation rates
- Analyze venue booking patterns and revenue
- Track payment transaction volumes and success rates
- Generate revenue reports (total, by venue, by time period)
- Visualize geographic distribution of users and activities
- Monitor user engagement metrics (active users, retention)
- Compare metrics across different time periods
- Export analytics data for external analysis
- Create custom reports based on specific metrics

**Technology Stack:**
- **Framework:** Flutter Web
- **Database:** cloud_firestore package - query analytics data from Firestore
- **Charts:** fl_chart package - comprehensive analytics visualization (line charts, bar charts, pie charts)
- **Data Aggregation:** Cloud Functions - server-side aggregation for complex queries
- **Real-time Updates:** Firestore real-time listeners - live metric updates
- **Export:** csv package - export analytics data
- **State Management:** provider package

**Justification:** Firestore's real-time listeners keep dashboard metrics updated without manual refresh. Cloud Functions handle complex aggregation queries efficiently. fl_chart provides rich visualization options for multiple chart types. CSV export allows admins to perform deeper analysis in external tools. Separating analytics database from operational database ensures dashboard queries don't impact main application performance.

---

## BACKEND SERVICES

All backend services are implemented as Supabase Edge Functions (Deno runtime), providing serverless, auto-scaling API endpoints.

### Authentication Service

**Function:**  
Centralized authentication service handling all user, venue, and admin authentication across the platform.

**Inputs:**
- Login credentials from all client types (users, venues, admins)
- Registration data with verification requirements
- OAuth tokens from social providers (Google, Facebook, Apple)
- Token refresh requests
- Password reset tokens
- Email verification requests

**Expected Outputs:**
- JWT access and refresh tokens
- User/venue/admin profile data
- Authentication status codes (200, 401, 403, etc.)
- Session management data
- Verification emails

**Main Functionality:**
- Multi-tenant authentication handling (users, venues, admins)
- Email/password authentication with secure password hashing
- Social OAuth integration (Google, Facebook, Apple)
- JWT token generation and validation
- Token refresh mechanism for session continuity
- Email verification workflows
- Password reset with secure token generation
- Session management and concurrent login control
- Rate limiting for brute force protection
- Comprehensive audit logging of authentication events

**Technology Stack:**
- **Runtime:** Supabase Edge Functions (Deno runtime)
- **Authentication:** Supabase Auth API - server-side auth operations
- **Email Service:** Supabase Auth Email Templates or SendGrid API - for verification emails
- **Database:** Supabase PostgreSQL via Supabase JS - for extended user profiles
- **Security:** Row Level Security (RLS) policies - enforce database access control

**Justification:** Supabase Authentication handles password hashing, token management, and session security automatically. Edge Functions enable custom authentication logic (e.g., custom metadata for roles) while maintaining Supabase's security. Built-in email templates or SendGrid provides reliable email delivery.

**Connections:** Supabase Auth database for authentication records; Supabase PostgreSQL for extended user profiles

---

### User Management Service

**Function:**  
Handles all user profile operations, friend connections, and user-specific data management.

**Inputs:**
- User profile updates (name, bio, interests, preferences)
- Friend connection requests (add, accept, reject, remove, block)
- Group shortcut creation data
- Profile photo uploads
- Account deletion requests
- Privacy settings updates

**Expected Outputs:**
- Updated user profile data
- Friend lists and connection status
- Group shortcut configurations
- User activity history
- Profile completion metrics
- Success/error responses

**Main Functionality:**
- CRUD operations for user profiles
- Friend connection management (send requests, accept, reject, remove, block)
- Group shortcuts creation and management
- User preferences storage and retrieval
- Profile photo upload processing and optimization
- User activity tracking and history
- User search and discovery features
- Privacy settings enforcement
- Account deactivation and deletion
- Data export for GDPR compliance

**Technology Stack:**
- **Runtime:** Supabase Edge Functions (Deno runtime)
- **Database:** Supabase PostgreSQL via Supabase JS - user profile storage
- **Storage:** Supabase Storage API - profile photo management
- **Image Processing:** Sharp library (compatible with Deno) - server-side image optimization and thumbnail generation
- **Validation:** Zod library - input data validation for Deno

**Justification:** Sharp provides efficient server-side image processing (resize, compress, format conversion). Zod ensures data integrity with TypeScript-first schema validation. Supabase PostgreSQL with JSONB columns naturally represents user profiles with nested data.

**Connections:** Supabase PostgreSQL for user profiles; Supabase Storage for profile photos

---

### Venue Management Service

**Function:**  
Manages all venue-related operations including profiles, availability, and booking coordination.

**Inputs:**
- Venue profile data and updates
- Venue photos and media uploads
- Availability calendar updates
- Pricing and package configurations
- Booking requests and confirmations
- Capacity updates
- Review submissions

**Expected Outputs:**
- Updated venue profiles
- Availability status and calendar data
- Booking confirmations
- Venue search results with filters applied
- Analytics data (bookings, revenue, ratings)
- Conflict notifications for double bookings

**Main Functionality:**
- CRUD operations for venue profiles
- Venue verification and approval workflows
- Real-time availability management
- Booking coordination and conflict prevention (prevent double-booking)
- Capacity management across multiple simultaneous plans
- Pricing structure management
- Venue search with filters (location, type, amenities, price, availability)
- Review aggregation and rating calculations
- Analytics generation for venue performance
- Automated booking confirmations to venues

**Technology Stack:**
- **Runtime:** Supabase Edge Functions (Deno runtime)
- **Database:** Supabase PostgreSQL via Supabase JS - venue data with PostGIS for geolocation
- **Storage:** Supabase Storage API - venue photos
- **Geolocation:** PostGIS extension in PostgreSQL - efficient location-based queries
- **Image Processing:** Sharp library - photo optimization
- **Notifications:** Firebase Cloud Messaging - booking notifications
- **Transactions:** PostgreSQL Transactions - atomic booking operations

**Justification:** PostGIS extension enables efficient "venues near me" queries using native PostgreSQL spatial indexing. PostgreSQL Transactions ensure atomic booking operations, preventing race conditions when multiple plans try to book the same venue simultaneously.

**Connections:** Supabase PostgreSQL for venue data; Supabase Storage for venue photos; Firebase Cloud Messaging for notifications

---

### Plans Management Service

**Function:**  
Manages the entire lifecycle of plans including creation, discovery, RSVPs, recommendations, and venue coordination.

**Inputs:**
- Plan creation data (activities, venues, dates, times, invitations)
- Plan search queries with filters
- RSVP responses from participants (yes, no, maybe)
- Plan modification requests
- Content moderation flags
- Venue registration requests for plans
- User interaction data for recommendations

**Expected Outputs:**
- Created/updated plan data
- Plan search results
- RSVP status and participant lists
- Real-time plan updates to all participants
- Personalized plan recommendations
- Plan analytics and metrics
- Venue booking confirmations

**Main Functionality:**
- Plan creation with multi-activity coordination
- Plan discovery with advanced filtering (location, date, activity type, price)
- RSVP management with real-time synchronization
- Participant invitation system (individual and group shortcuts)
- Public plan management for community participation
- Plan modification with automatic participant notifications
- Plan cancellation with refund coordination
- Content moderation and flagging system
- Venue registration for multi-activity plans
- Coordinate simultaneous bookings across multiple venues
- Prevent double-booking conflicts
- Automated booking confirmation to all venues
- Plan analytics (popularity, completion rate, user ratings)
- Generate plan recommendations based on user preferences and history

**Technology Stack:**
- **Runtime:** Supabase Edge Functions (Deno runtime)
- **Database:** Supabase PostgreSQL via Supabase JS - plan data storage
- **Real-time:** Supabase Realtime - real-time RSVP synchronization
- **Notifications:** Firebase Cloud Messaging - plan updates and invitations
- **Scheduling:** Supabase pg_cron extension - automated booking coordination and reminders
- **Transactions:** PostgreSQL Transactions - atomic multi-venue booking operations
- **Validation:** Zod library - input validation

**Justification:** Supabase Realtime enables instant RSVP synchronization to all participants using PostgreSQL's native replication. pg_cron handles time-based triggers (e.g., send reminders 24 hours before plan). PostgreSQL Transactions ensure that multi-venue bookings either all succeed or all fail, maintaining data consistency.

**Connections:** Supabase PostgreSQL for plan data; Firebase Cloud Messaging for notifications

---

### Payment Management Service

**Function:**  
Orchestrates all payment operations including cost splitting, payment processing, and payout distribution to venues.

**Inputs:**
- Payment initiation requests from users
- Split payment configurations (participant IDs, amounts)
- Payment method tokens from frontend
- Refund requests
- Payout schedule configurations from venues
- Payment status webhooks from paymob

**Expected Outputs:**
- Payment confirmations and receipts
- Split cost breakdowns per participant
- Payment status updates (pending, processing, completed, failed)
- Transaction records
- Payout confirmations to venues
- Refund confirmations
- Financial reports and analytics

**Main Functionality:**
- Automatic cost calculation and splitting among participants (equal or custom)
- Create paymob Payment Intents for secure payment processing
- Track individual payment status per plan participant
- Handle webhook events for payment status updates
- Marketplace payment splitting (platform fee + venue payout) via paymob Connect
- Automated payout distribution to venues on schedule
- Refund processing for cancelled plans or activities
- Payment reconciliation and reporting
- Failed payment retry logic
- Send payment reminders for pending payments
- Generate transaction history and receipts
- Dispute and chargeback management

**Technology Stack:**
- **Runtime:** Firebase Cloud Functions (Node.js)
- **Payment Gateway:** Paymob Node.js SDK - payment processing API
- **Marketplace:** Paymob Split Payments - split payments between platform and venues
- **Database:** Cloud Firestore Admin SDK - transaction records
- **Webhooks:** Express.js middleware - handle Paymob webhook events
- **Notifications:** Firebase Cloud Messaging Admin SDK - payment status updates
- **Email:** SendGrid API - payment receipts
- **Scheduling:** Cloud Scheduler - automated payout processing

**Justification:** Paymob handles PCI compliance and secure card processing for the Egyptian market. Paymob Split Payments automatically splits payments between platform and venues with configurable fees. Webhooks provide reliable, asynchronous payment status updates. Express.js middleware securely verifies webhook signatures.

---

## DATABASE LAYER

### Supabase Authentication

**Function:**  
Stores authentication credentials and core authentication data for all user types.

**Data Stored:**
- User DB: End-user authentication records (email, hashed password, UUID, OAuth providers, email verification status)
- Venue DB: Venue account authentication (email, hashed password, UUID, business verification status)
- Admin DB: Administrator authentication (email, hashed password, UUID, role metadata)

**Technology Stack:**
- **Database:** Supabase Auth (built-in auth system on PostgreSQL)
- **Role-Based Access:** User metadata and Row Level Security (RLS) policies - for role-based access (user roles, venue staff roles, admin permissions)
- **Security:** Automatic password hashing with bcrypt, secure token generation with JWT
- **Indexing:** Automatic indexing by UUID and email

**Justification:** Supabase Authentication provides enterprise-grade security with automatic password hashing, secure JWT token management, and protection against common attacks. User metadata combined with RLS policies enable role-based access control without additional infrastructure.

---

### Supabase PostgreSQL Database

**Function:**  
Relational database storing all application data with real-time synchronization capabilities.

**Tables Structure:**
- **users:** User profiles, preferences, friend lists (with JSONB columns for flexible data)
- **venues:** Venue profiles, availability calendars, pricing, reviews, ratings
- **plans:** Plan details, activities, participant lists, RSVPs, payment splits
- **admins:** Admin profiles, permissions, activity logs
- **transactions:** Payment records, refunds, payout history
- **reviews:** User reviews for completed plans and venues
- **notifications:** In-app notification history

**Technology Stack:**
- **Database:** Supabase PostgreSQL (version 15+)
- **Data Model:** Relational tables with JSONB columns for nested/flexible data
- **Indexing:** B-tree indexes for queries, GIN indexes for JSONB columns, spatial indexes for location
- **Real-time:** Supabase Realtime (PostgreSQL replication) for live updates
- **Geolocation:** PostGIS extension for efficient spatial queries
- **Transactions:** PostgreSQL ACID transactions for atomic operations (bookings, RSVPs)
- **Security:** Row Level Security (RLS) policies - fine-grained access control
- **Backup:** Automated daily backups with point-in-time recovery

**Justification:** PostgreSQL's relational model with JSONB columns provides both structure and flexibility. Supabase Realtime uses PostgreSQL's native replication for instant updates across all connected clients. PostGIS extension enables efficient "near me" queries with spatial indexing. ACID transactions prevent race conditions in concurrent booking operations.

---

### Cloud Firestore (Analytics Database)

**Function:**  
Dedicated NoSQL database for storing analytics and metrics data, separate from operational data.

**Collections Structure:**
- **analytics_events:** Raw event data (user actions, plan events, venue events, payment events)
- **daily_metrics:** Pre-aggregated daily metrics (users, plans, venues, revenue)
- **weekly_metrics:** Pre-aggregated weekly summaries
- **monthly_metrics:** Pre-aggregated monthly summaries
- **user_metrics:** User-specific analytics (engagement, retention, lifetime value)
- **plan_metrics:** Plan-specific analytics (completion rates, popularity)
- **venue_metrics:** Venue-specific analytics (bookings, revenue, ratings)
- **system_metrics:** System performance and health metrics

**Technology Stack:**
- **Database:** Cloud Firestore
- **Event Collection:** Firebase Analytics SDK - automatic event tracking
- **Data Model:** Document-based with time-series structure
- **Indexing:** Composite indexes for time-range and metric queries
- **Real-time:** Firestore real-time listeners for live dashboard updates
- **Aggregation:** Cloud Functions - scheduled aggregation jobs
- **Data Warehouse:** BigQuery integration - export for advanced analytics
- **Backup:** Automated daily backups

**Justification:** Using a separate Firestore database for analytics isolates analytics queries from operational database, preventing performance impact. Firestore's flexible schema is ideal for evolving analytics requirements. Firebase Analytics SDK provides automatic event collection with minimal code. BigQuery integration enables complex queries and long-term data warehousing. Document-based time-series structure efficiently stores metrics by time period.

---

### Supabase Storage

**Function:**  
Object storage for all media files (photos, images) with global CDN delivery.

**Storage Structure:**
- `/users/{userId}/profile.jpg` - User profile photos
- `/venues/{venueId}/images/{imageId}.jpg` - Venue photos
- `/admins/{adminId}/profile.jpg` - Admin profile photos

**Technology Stack:**
- **Storage:** Supabase Storage (S3-compatible object storage)
- **CDN:** Automatic global CDN delivery via Supabase
- **Processing:** Supabase Storage Image Transformations - automatic image optimization on-the-fly
- **Image Processing:** Built-in image transformations (resize, compress, format conversion)
- **Security:** Row Level Security (RLS) policies on storage buckets - role-based access control
- **Formats:** Support for JPEG, PNG, WebP

**Justification:** Supabase Storage provides scalable, CDN-backed file storage with S3 compatibility. Automatic CDN delivery ensures fast image loading globally. Built-in image transformations enable automatic optimization (compression, thumbnail generation, format conversion) without server-side processing, reducing backend complexity.

---

## EXTERNAL SERVICES

### Payment Gateway (Paymob)

**Function:**  
External payment processing service handling all financial transactions securely for the Egyptian market.

**Inputs:**
- Payment Intent creation requests (amount, currency EGP, payment method)
- Payment method tokens from clients
- Payment confirmations (3D Secure authentication)
- Refund requests
- Payout instructions for venues
- Webhook signatures for verification

**Expected Outputs:**
- Payment Intent client secrets
- Payment status updates (pending, processing, success, failed, voided)
- Transaction receipts
- Payout confirmations
- Payment method verification results
- Dispute and chargeback notifications

**Main Functionality:**
- Secure payment processing (PCI DSS compliant)
- Payment method tokenization (cards, mobile wallets, cash collection)
- 3D Secure authentication for fraud prevention
- Support for local Egyptian payment methods (Vodafone Cash, Orange Cash, Etisalat Cash, Aman, Masary, bank cards)
- Marketplace payment splitting for platform and venues
- Automated venue payouts on configurable schedules
- Refund processing and management
- Real-time webhook events for payment status
- Built-in fraud detection
- Multi-currency support (EGP primary)
- Payment method verification
- Dispute and chargeback handling
- Comprehensive transaction reporting and analytics

**Technology Stack:**
- **Provider:** Paymob Payment Gateway
- **Client SDK:** paymob_payment package (Flutter apps)
- **Server SDK:** Paymob Node.js SDK (Cloud Functions)
- **APIs Used:**
  - Payment API - accept payments via multiple methods
  - Paymob Split Payments - marketplace payments with automatic splits
  - Webhooks API - real-time payment events
  - Refund API - process refunds for cancelled bookings
- **Security:** PCI DSS compliance, TLS encryption, 3D Secure authentication

**Justification:** Paymob is Egypt's leading payment gateway with the best local market coverage. PCI compliance eliminates security burden - card data never touches our servers. Paymob Split Payments is purpose-built for marketplace platforms, automatically splitting payments between platform and venues. Support for popular Egyptian mobile wallets (Vodafone Cash, Orange Cash, etc.) and cash collection methods increases payment success rates. Flutter package provides pre-built, customizable UI components. Webhooks ensure reliable payment status updates even if user closes app.

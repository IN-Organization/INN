# \*\*INN – Social Hangout Planning App

Full Concept, Business Logic, Technical Architecture & UX Flows\*\*

---

## **1. Overview**

INN is a social planning platform designed to reduce the friction of organizing outings. The app lets users discover curated multi-activity plans, automatically handles booking for each activity inside the plan, manages payment splitting, and allows joining both private and public plans. It targets young adults who frequently hang out but struggle with coordination, timing, and cost management.

---

## **2. Problem Statement**

People face friction when trying to plan group outings:

- Hard to agree on a place or activity
- Frustration collecting RSVPs
- Manual booking of multiple places
- Payment confusion and late payments
- No unified place to coordinate
- Hard to discover new plans

**IN solves this by creating an automated, structured planning & booking experience.**

---

## **3. Business Goals**

### **Primary Goals**

- Increase social activity participation
- Streamline group booking and payment collection
- Reduce no-shows through automated registration
- Create a curated content ecosystem of outings and plans
- Build community through public plans

### **Revenue Streams**

- Commission on each booked activity
- Featured plan placement for venues
- Premium access to exclusive plans
- In-app promotions & sponsored activities

---

## **4. Core Features**

### **4.1 Explore & Discover Plans**

- Category-based browsing (Outdoor, Food, Mega Plans, Games, Travel…)
- Dynamic “For You” recommendations (location, preferences, history)
- Multi-activity plans (2–5 activities packaged together)

### **4.2 Plan Details**

- Full itinerary (activity order, timings, transportation if applicable)
- Cost breakdown per person
- Provider name & ratings
- Booking policy & cancellation details

### **4.3 Create Custom Plan**

- Add or remove activities manually
- Choose time & sequence
- Auto-calculate time and travel gaps
- Split payment with group
- Option: Prepay individually or pay on arrival

### **4.4 Invite Friends**

- Import from contacts / in-app friends
- Create shortcuts (like Snapchat shortcuts):

  - Example shortcut name: **Football** → contains selected group of friends

- Users can also add people they meet in **public plans** to shortcuts

### **4.5 Public Plans**

- Each plan can be:

  - **Private** (friends only)
  - **Public** (anyone can join)

- Public plans have:

  - Participant list
  - Join request
  - Add new friends from participants manually

### **4.6 Auto Registration**

- The system automatically registers the user for each activity in the plan
- Bookings are sent to vendors
- Users receive confirmations instantly

### **4.7 Payment Splitting**

- No wallet balance stored
- Split equally or custom
- Everyone gets individual payment links
- Payment is completed before attending
- “Pending” and “Completed” indicators

### **4.8 Notifications**

- Payment reminders
- Plan updates
- Venue updates
- Schedule change alerts

---

## **5. User Flow (End-to-End)**

### **5.1 Discover → Join → Attend Flow**

1. User opens app → Explore
2. Selects either:

   - Suggested Plan
   - Category
   - Public Plan

3. Opens plan details
4. Clicks **Join Plan**
5. Invites friends or joins public plan alone
6. System:

   - Books activities
   - Generates cost
   - Splits payments

7. User pays
8. Receives confirmation
9. Attends activities

---

## **6. Detailed Screens List**

### **6.1 Authentication & Onboarding**

- Welcome Screen
- Login (Phone / Email / OTP)
- Verify OTP
- Basic Profile Setup
- Interests Selection (optional)
- Home Tutorial / Tips

---

### **6.2 Home / Explore**

- Search Bar
- Featured Plans
- Categories
- For You
- Trending Public Plans
- Filter Bottom Sheet

---

### **6.3 Plan Details**

- Plan cover image
- Itinerary timeline
- Activity cards:

  - Name
  - Duration
  - Location
  - Price
  - Provider

- Participants preview
- Total cost per person
- Join button
- Add to Favorites

---

### **6.4 Create Plan**

- Activity picker modal
- Order management (drag & reorder)
- Calendar & timing selection
- Travel time auto-suggestion
- Cost estimation
- Confirm plan details

---

### **6.5 Invite Friends**

- Contact import
- In-app friends list
- “Shortcuts” list (Football / College / Work…)
- Create Shortcut:

  - Shortcut name
  - Add users

- Shortcut pages show only friends included
- Invite button
- Pending invites status

---

### **6.6 Public Plan**

- Plan information
- Host profile
- Members list
- Join request
- Chat or comments (optional)
- Add participants as friends

---

### **6.7 Payment**

- Payment method
- Split options
- Payment links
- Status tracking
- Confirmation screen
- Resend payment link
- Reminder notification

---

### **6.8 My Plans (Dashboard)**

- Upcoming plans
- Past plans
- Host plans
- Payment pending
- Plan management:

  - Edit
  - Add participants
  - Cancel
  - Change timings

---

### **6.9 Profile**

- Personal info
- Friends list
- Shortcuts
- Public plan history
- Ratings & reviews
- Interests
- Settings

---

## **7. Technical Architecture**

### **7.1 Frontend**

- React Native / Flutter
- Real-time updates using WebSockets
- Deep linking for payment links
- Local caching for offline browsing

### **7.2 Backend**

- Node.js (Express / Nest.js)
- Microservices-based:

  - Plan Service
  - Booking Service
  - Payment Service
  - User & Friends Service
  - Notification Service
  - Public Plan Service

- MongoDB or PostgreSQL
- Redis for caching user sessions

### **7.3 Third-Party Integrations**

- Payment gateway (Stripe / Paymob)
- SMS/Email OTP service
- Map/Location APIs
- Notification platform (Firebase / OneSignal)

---

## **8. Data Models (High Level)**

### **User**

- userId
- name
- phone
- email
- profileImage
- friends[]
- shortcuts[]

### **Shortcut**

- shortcutId
- name
- users[]

### **Plan**

- planId
- type (private/public)
- activities[]
- participants[]
- hostId
- costPerPerson
- status

### **Activity**

- activityId
- type
- duration
- providerId
- price

### **Payment**

- paymentId
- amount
- status
- userId
- planId

---

## **9. Non-Functional Requirements**

- High performance even on slow networks
- Secure payment handling
- Fast API responses
- Easy scalability
- Consistent UI/UX design
- Error handling & retry logic
- Data privacy compliance

---

## **10. Future Enhancements**

- AI-based plan generation
- Real-time group chat
- Group polls
- Loyalty points
- Venue insights dashboard

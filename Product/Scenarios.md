# IN App – Scenarios

---

## Scenario 1: User Creates a Hangout With Friends

**Given** the user opens a plan  
**When** the user selects friends and pays  
**Then** the system auto-registers all activities  
**And** issues tickets instantly.

---

## Scenario 2: User Uses Shortcut (Football Group)

**Given** user has created “Football” shortcut  
**When** creating a plan  
**And** taps the shortcut  
**Then** all members are invited automatically.

---

## Scenario 3: User Joins a Public Plan

**Given** a public plan is available  
**When** the user joins  
**Then** the user sees participants  
**And** can add them as friends.

---

## Scenario 4: Payment Fails

**Given** the user attempts payment  
**When** the gateway returns failure  
**Then** the system shows “Payment Failed”  
**And** does NOT auto-register activities.

---

## Scenario 5: User Posts Review

**Given** the user completed a plan  
**When** they open the review screen  
**Then** they must add rating, text, and optional photos.

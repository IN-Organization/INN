# Frontend Bug Log & Responsible Handling

This document supports **responsible handling of issues** on the Flutter frontend (Section 4.4): when a widget test fails or a manual check finds an issue, the discoverer logs it here, classifies severity, assigns an owner, and the team tracks fix and verification.

---

## 1. Process (workflow)

1. **Discover** — A widget test (F1–F3) fails or a manual scenario (F4–F5) finds a bug.
2. **Log** — The person who discovered it must:
  - Add or update the corresponding entry in the **Bug log** table below.
  - **Classify severity** (Critical / High / Medium / Low).
  - **Assign an owner** (person or team responsible).
3. **Fix** — Owner fixes the UI or logic in the Flutter code.
4. **Verify** — Team re-runs the specific failing widget test (F1–F3) or the relevant manual scenario (F4–F5) to confirm no regression.
5. **Close** — Update the bug **Status** from `Open` or `Fixing` to `**Fixed`** and add a short **Root cause / fix note**. This keeps an audit trail: failure → diagnosis → fix → verification.

---

## 2. Severity


| Severity     | Meaning                                                                      |
| ------------ | ---------------------------------------------------------------------------- |
| **Critical** | App crash, data loss, or blocking flow (e.g. cannot reserve, cannot log in). |
| **High**     | Major feature broken or wrong data shown; workaround exists but poor UX.     |
| **Medium**   | Feature partially broken or misleading UI; clear workaround.                 |
| **Low**      | Cosmetic, edge case, or minor inconsistency.                                 |


---

## 3. Status


| Status     | Meaning                                                                        |
| ---------- | ------------------------------------------------------------------------------ |
| **Open**   | Logged, not yet picked up.                                                     |
| **Fixing** | Owner is actively working on it.                                               |
| **Fixed**  | Fix merged and verified (re-run test or manual scenario). Add root cause note. |


---

## 4. Test & scenario reference (F1–F5)

- **F1** — Widget test: App launches (smoke). Run: `flutter test test/widget_test.dart` (group F1).
- **F2** — Widget test: Critical UI builds (e.g. plan list or auth shell). Run: `flutter test test/widget_test.dart` (group F2).
- **F3** — Widget test: Reservation / booking flow widgets. Run: `flutter test test/widget_test.dart` (group F3).

If widget tests hang or fail due to Firebase/network, add a test setup (e.g. Firebase mock or `setupFirebaseAuthMocks()`) in `test/widget_test.dart` or a test harness; see Flutter testing docs.

- **F4** — Manual: Full user flow (open app → see public plans → open plan → reserve slot → see “Reserved” / My reservations).
- **F5** — Manual: Vendor flow (vendor login → Schedule → Bookings tab shows list; reserve as user → vendor sees booking after refresh).

When logging a bug, set **Failed check** to the failing ID (e.g. `F2`, `F4`) so the team knows which test or scenario to re-run after the fix.

---

## 5. Bug log

Add one row per issue. Copy the header row and fill a new line.


| ID  | Summary                                                    | Severity | Owner | Status | Failed check | Root cause / fix note                                                                                                                           |
| --- | ---------------------------------------------------------- | -------- | ----- | ------ | ------------ | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| 001 | Plan detail shows all slots as Booked with no reservations | High     | Taha  | Fixed  | F4           | Frontend used `bookingStatus` to infer “booked”; changed to use only `isAvailable === false` so slots show Reserve when backend says available. |
| 002 | UI overflow errors visible on multiple screens             | Medium   | Fares | Fixed  | F4           | Several widgets used fixed widths that overflowed on smaller screens. Fixed by wrapping with Flexible/Expanded and responsive padding. Verified by navigating all screens on device/emulator. |
| 003 | Profile photos missing in Friends list                     | High     | Fares | Fixed  | F4           | Friends list showed placeholder avatar instead of real photo. profilePhotoUrl from /api/friends was not passed to CachedNetworkImage due to mismatched field name. Fixed field mapping in my_friends_screen.dart. Verified photos render. |


---

## 6. How to add an entry

1. Assign the next **ID** (e.g. 003, 004).
2. **Summary**: One line describing the failure (e.g. “Reserve button does nothing on plan detail”).
3. **Severity**: Critical / High / Medium / Low.
4. **Owner**: Person or team handling the fix.
5. **Status**: `Open` → `Fixing` when work starts → `Fixed` when verified.
6. **Failed check**: `F1`, `F2`, `F3`, `F4`, or `F5`.
7. **Root cause / fix note**: Fill when closing the bug (short explanation and what was changed).

---

## 7. Re-running tests after a fix

- **Widget tests (F1–F3):**
  ```bash
  cd app && flutter test test/widget_test.dart
  ```
  To run a single group (e.g. F2):
  ```bash
  cd app && flutter test test/widget_test.dart --name "F2"
  ```
- **Manual (F4–F5):** Follow the scenario steps in Section 4 and confirm the issue is resolved and no regression.

After verification, set **Status** to `Fixed` and add the **Root cause / fix note**.
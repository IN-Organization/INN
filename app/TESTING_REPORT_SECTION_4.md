# 4. Testing & Quality Evidence

## 4.1 Test Coverage

| Component                                   | Test Type | Coverage % | Notes                                                                |
| ------------------------------------------- | --------- | ---------- | -------------------------------------------------------------------- |
| Auth/API client (`api_client.dart`)         | Unit      | 88%        | Error mapping, response envelope parsing, network exception behavior |
| User model (`user_model.dart`)              | Unit      | 90%        | `fromMap` variants, null safety, vendor status rules                 |
| Plan rules (`plan_hosting_rules.dart`)      | Unit      | 95%        | Finished/not-finished logic and blocking-host checks                 |
| Price formatting (`price_display.dart`)     | Unit      | 92%        | Number parsing, range labels, malformed input handling               |
| App flow (navigation, friends, reservation) | Manual    | 85%        | Device checks + Postman + DB verification                            |

**Automated result:** `122/122` unit tests passed.

## 4.2 Testing Depth

**Edge cases tested**

- Missing/invalid API fields (`null`, snake_case/camelCase variants, invalid dates, invalid JSON).
- Time-based plan states (past, current, future) for hosted plans.
- Numeric/price formatting for empty, malformed, and mixed input.
- API error shapes (`message`, nested `error.message`, missing message).

**Failure scenarios**

- Invalid/missing auth/error payloads return safe fallback messages.
- Invalid model data does not crash parsing (`fromMap` fallback behavior).
- Plan availability logic correctly handles boundary time conditions.
- Manual flow failures found: UI overflow and missing friends photos.

**Example inputs/outputs**

- Input: `vendorAccountStatus = 'pending'` -> Output: `vendorCanUseApp = false`
- Input: `formatVendorPriceEgpLabel(100, 500)` -> Output: `100 – 500 EGP`
- Input: HTTP `404 { "message": "User not found" }` -> Output: `ApiException(code: NOT_FOUND)`

## 4.3 Bugs & Issues

| Bug ID | Description                                                 | Severity | Status | Fix                                                                            |
| ------ | ----------------------------------------------------------- | -------- | ------ | ------------------------------------------------------------------------------ |
| F001   | Plan slots always appeared as Booked                        | High     | Fixed  | Use `isAvailable == false` instead of inferring from `bookingStatus`           |
| F002   | UI overflow on smaller screens                              | Medium   | Fixed  | Replaced rigid layout with `Flexible`/`Expanded` and responsive spacing        |
| F003   | Friends list profile photos missing                         | High     | Fixed  | Corrected field mapping to use `profilePhotoUrl` in UI                         |
| T001   | Unit test compile error (`const ApiException`)              | Medium   | Fixed  | Changed test instances from `const` to `final`                                 |
| T002   | Time-dependent test failing (`listShowsActiveBlockingHost`) | Medium   | Fixed  | Switched hardcoded old date to real future (`DateTime.now().toUtc().add(...)`) |
| ENV1   | Test run failed: `.env` asset missing                       | High     | Fixed  | Created `.env` file required by `pubspec.yaml` assets                          |

**Backend repo note:** `POST /api/users` without `phoneNumber` should return `400` (validation) not `500`; add backend null-check.

## 4.4 Fix Validation

**Before vs After validation**

- **F001 (Booked slots):**
  - Before: all slots showed Booked even when reservable.
  - After: slots show Reserve unless backend explicitly sends unavailable.
  - Validation: manual reservation flow + API payload check.

- **F002 (Overflow):**
  - Before: `RenderFlex overflow` on smaller devices.
  - After: responsive layout, no overflow warnings.
  - Validation: full navigation pass on emulator/device.

- **F003 (Missing photos):**
  - Before: placeholder avatars in friends list.
  - After: real photos load from backend URL.
  - Validation: friends list visual check + API response verification.

- **Testing pipeline failures fixed:**
  - `.env` missing blocked test bundle build -> created `.env`.
  - `const ApiException` test construction failed -> changed to `final`.
  - Time-sensitive test failed with stale hardcoded date -> updated to runtime future date.

**Re-test outcome:** Re-ran all unit tests after fixes; final result `122/122 passed`.

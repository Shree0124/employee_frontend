# Employee Management — Specification

Status: v1.3 (v1.1 Create employee, v1.2 Change status, v1.3 visual refresh) · Author: candidate (built with Claude Code, spec-first)

> This spec covers both codebases: **frontend** (https://github.com/Shree0124/employee_frontend) and **backend** (https://github.com/Shree0124/employee_backend). Paths starting with `frontend/` or `backend/` refer to the root of those repos.

This spec is the source of truth. The code in `backend/` and `frontend/` implements it, and the
acceptance criteria in §7 map onto automated tests.

---

## 1. Goal

Display every employee in the organization. **Employees who are active and have completed more than
5 years with the organization are highlighted in green.**

## 2. Scope

| In scope | Out of scope (v1) |
|---|---|
| List all employees | Editing fields other than status; delete |
| Highlight long-serving active employees | Authentication of end users |
| Employee detail view | Pagination (dataset is small) |
| Search by name, filter by highlighted / active | Offline cache |
| **Add an employee** (v1.1) | |
| **Change active / inactive status** (v1.2) | |
| Seed command for sample data | |

## 3. Architecture

```
┌──────────────────┐   HTTP/JSON    ┌─────────────────────┐  Admin SDK   ┌──────────────────────────┐
│ Flutter frontend │ ─────────────▶ │ Laravel 13 REST API │ ───────────▶ │ Firebase Realtime DB     │
│ (frontend/)      │   GET /api/... │ (backend/)          │ (service acc)│ /employees/{id}          │
└──────────────────┘                └─────────────────────┘              └──────────────────────────┘
```

* There are **two independent codebases**: `backend/` (PHP / Laravel) and `frontend/` (Flutter). They share
  only the HTTP contract in §5.
* The backend is the **single source of truth for business rules**. It computes `years_of_service` and
  `is_highlighted`, so the client never re-implements the rule.
* The Firebase database has security rules that deny public access. Only the backend talks to it, through a
  service account. The client never holds database credentials.
* Storage sits behind an `EmployeeRepository` interface with two drivers:
  * `firebase` (default): Firebase Realtime Database.
  * `json`: a local file, so reviewers can run the app without Firebase credentials. Tests use it too.

## 4. Data model

Firebase path: `/employees/{id}`

| Field | Type | Rules |
|---|---|---|
| `id` | string | The Firebase key, e.g. `emp_001`. Assigned by the backend on create (§5) |
| `name` | string | required |
| `email` | string | required, email, unique (case-insensitive) |
| `designation` | string | required |
| `department` | string | required |
| `joining_date` | string `YYYY-MM-DD` | required, not in the future |
| `is_active` | bool | required |

### 4.1 Derived fields (computed by the backend at request time)

* `years_of_service` (int): full years completed between `joining_date` and today. It is the calendar
  difference, so it already accounts for leap years.
* `is_highlighted` (bool) = `is_active && joining_date + 5 years < today`

  **"More than 5 years" means strictly more.** Examples, taking today = 2026-12-17:

  | joining_date | is_active | is_highlighted | why |
  |---|---|---|---|
  | 2021-12-17 | true | **false** | exactly 5 years: not *more than* 5 |
  | 2021-12-16 | true | **true** | 5 years + 1 day |
  | 2015-03-01 | false | **false** | inactive |
  | 2024-06-01 | true | **false** | under 5 years |

Records with malformed data are skipped and logged, not returned. One bad row must not break the list.

## 5. API contract

Base URL: `http://localhost:8000/api`

### `GET /employees`

Query params (all optional). The Flutter app doesn't send them: it filters on the device (§6.2). They stay
available for other clients:

| param | values | effect |
|---|---|---|
| `search` | string | case-insensitive match on name, email, designation, department |
| `status` | `active` \| `inactive` | filter by `is_active` |
| `highlighted` | `true` \| `false` | filter by `is_highlighted` |

The list is sorted with highlighted employees first, then by name A→Z.

`200 OK`
```json
{
  "data": [
    {
      "id": "emp_001",
      "name": "Aarav Sharma",
      "email": "aarav.sharma@zylu.test",
      "designation": "Engineering Manager",
      "department": "Engineering",
      "joining_date": "2016-04-11",
      "is_active": true,
      "years_of_service": 10,
      "is_highlighted": true
    }
  ],
  "meta": { "total": 12, "highlighted": 5, "active": 9, "as_of": "2026-12-17" }
}
```
`meta` always describes the **whole** dataset, whatever filters are applied, so the summary cards stay stable.

### `GET /employees/{id}`
`200` with `{ "data": Employee }`, or `404` with `{ "message": "Employee not found." }`.

### `POST /employees` (v1.1)

Creates an employee. Request body (JSON):

```json
{
  "name": "Neha Kapoor",
  "email": "neha.kapoor@zylu.test",
  "designation": "Data Analyst",
  "department": "Finance",
  "joining_date": "2019-04-01",
  "is_active": true
}
```

| Field | Validation |
|---|---|
| `name`, `designation`, `department` | required, string, 2–100 chars (trimmed) |
| `email` | required, valid email, max 150, **unique** across employees (case-insensitive) |
| `joining_date` | required, `YYYY-MM-DD`, not after today (in `EMPLOYEE_TIMEZONE`) |
| `is_active` | required, boolean |

* **ID:** the backend assigns the next sequential id: `emp_NNN`, one above the highest existing number, zero-padded
  to 3 digits. Writes to Firebase use a transaction that refuses to overwrite an existing key. If two creates race for
  the same id, the loser retries with the next number (up to 5 tries). A record is never overwritten.
* `201 Created` with `{ "data": Employee }`, including the derived `years_of_service` and `is_highlighted`. The client
  doesn't compute these.
* `422` with Laravel's validation shape: `{ "message": "...", "errors": { "email": ["..."] } }`.
* `503` if the store fails (as below).

### `PATCH /employees/{id}` (v1.2)

Changes an employee's activity status. Only `is_active` can be changed.

```json
{ "is_active": false }
```

* `is_active`: required, boolean. Other fields in the body are ignored.
* `200` with `{ "data": Employee }`, where `is_highlighted` is **recomputed**. Deactivating a long-serving employee
  removes the highlight, and reactivating restores it.
* `404` `{ "message": "Employee not found." }` if the id doesn't exist or its record is malformed. It **never**
  creates a record.
* `422` with field errors. `503` if the store fails.
* In Firebase the write is a transaction: it only updates a record that exists at write time.

### Errors
If the storage layer fails, the API returns `503` with `{ "message": "Employee data source is unavailable." }`.
Stack traces are never exposed.

## 6. Frontend (Flutter)

### 6.1 Palette (mandatory)

| Token | Hex | Use |
|---|---|---|
| `cream` | `#FFF3E7` | app background |
| `blush` | `#EECAC1` | card borders, summary tile, input outlines |
| `sage` | `#527553` | **highlight green**: the "5+ yrs" badge, primary actions |
| `forest` | `#3C4D3E` | text, app bar, avatars, "Active" badge |

### 6.2 Screens

1. **Employee list**
   * Hero header (`forest` → `sage` gradient, rounded bottom): "Employees", "Team directory · as of DD Mon YYYY",
     a refresh button, and three stat tiles: Total · Active · 5+ yrs. The 5+ yrs tile is solid cream so it stands out.
   * Search field (with a clear button), plus filter chips: All / 5+ yrs / Active / Inactive. Each chip shows a live
     count for the current search.
   * A "Showing N of M" line under the filters; on tablet and desktop the highlight rule is spelled out beside it.
   * **Filtering is client-side.** The app fetches `GET /employees` once, with no params, and applies search and
     chips in memory (`lib/utils/employee_filter.dart`). Results update instantly as you type, with no extra API calls.
     Search is case-insensitive over name, email, designation and department. The API order (highlighted first) is kept,
     and the summary counts always describe the whole list. Pull-to-refresh or the refresh button re-fetches.
   * Each employee card shows initials avatar, name, designation · department, years of service, and an
     Active/Inactive badge.
   * Every card is **white** with a `blush` border and a **black drop shadow**.
   * **Highlight**: a green (`sage`) "★ 5+ yrs" badge on the card. The card background stays white. The badge
     carries both text and an icon, so the cue isn't colour alone.
   * Cards also show "Joined DD Mon YYYY". On desktop they lift and get a `sage` outline on hover. Inactive employees
     have a muted avatar and name.
   * Pull-to-refresh; **skeleton cards** while the first load is in flight; an error state with **Retry**; an empty
     state with a "Clear filters" button when a search or filter is active.
   * **Floating action button "Add employee"** (`sage`, person-add icon) opens the Add screen. After a successful save
     the list re-fetches and shows a "Added <name>" snackbar.
2. **Employee detail**: tapped from the list. A modern profile layout:
   * A collapsing header with a `forest` → `sage` gradient, a large initials avatar, name, designation · department,
     and badges. Phones get a centred, stacked header. At ≥ 900px the header is shorter and horizontal: avatar on
     the left, text beside it, aligned with the body columns. The green "5+ yrs" badge keeps a cream outline so it reads on the dark header.
   * If highlighted, a recognition banner: "Long-serving team member".
   * Three stat tiles: years of service, joined date, and status.
   * Grouped info cards (Contact and Employment) with icon chips. Tapping the email copies it to the clipboard.
   * Cards use the white + black drop shadow style from the list.
   * **Status card (v1.2)**: an "Active employee" switch.
     * Switching **off** asks for confirmation. If the employee is highlighted, the dialog warns that they lose the
       "5+ yrs" highlight. Switching **on** applies immediately.
     * While saving, the switch is replaced by a spinner. On success the header badges, recognition banner and
       stat tiles update from the API response, and a snackbar confirms it. On failure the switch stays as it was
       and the error is shown.
     * When you go back, the list re-fetches so its order, counts and badges are current.
3. **Add employee** (v1.1): a form, grouped under "Personal details" (name, email) and "Role & status" headings, with name, email, designation, department (autocomplete from existing
   departments), joining date (date picker, shown as `DD Mon YYYY`, no future dates), and an Active switch.
   * Client-side checks for required fields and email format. Server `422` errors are shown under the matching field.
   * The Save button shows progress and can't be pressed twice. On success it returns to the list.

### 6.3 Config
The API base URL comes from `--dart-define=API_BASE_URL=...` when given. Otherwise **release builds** (including
the Vercel site) and **all Android builds** use the deployed backend `https://employee-backend-2w01.onrender.com/api`
(an APK on a phone can't reach a backend on a PC). Web and desktop debug runs use `http://localhost:8000/api`. The
Android manifest declares `INTERNET` for all build types; without it, release APKs can't make network calls. Requests time out after
60s, which is long enough for a sleeping free Render instance to wake up. If the first load takes more than 4s, the list shows a
"Waking up the server…" notice above the skeleton cards.

### 6.4 Date format
* **On screen:** every date uses `DD Mon YYYY`, e.g. `17 Dec 2026` or `09 Mar 2020` (the "as of" date and the joining date).
  It is unambiguous whatever the reader's locale, so it can't be misread as MM/DD.
* **In the API and Firebase:** ISO `YYYY-MM-DD`. Only the frontend converts, in `lib/utils/date_format.dart`.

### 6.5 Responsive layout
One codebase serves phones, tablets and desktop browsers. Layout follows the **available width**
(`lib/theme/breakpoints.dart`):

| Width | List screen | Detail screen |
|---|---|---|
| < 600 (phone) | 1 card per row, 16px page padding | single column |
| 600 – 899 (tablet) | as many cards as fit at ≥ 340px each (max 3), 24px padding | single column, centred (max 760) |
| ≥ 900 | ″ | **two columns**: overview (banner, stats, status) \| contact + employment |
| ≥ 1024 (desktop) | up to 3 cards per row; search and filter chips on **one row**; content capped at 1280px | ″ |

* Cards in the same row of the list grid share the tallest card's height.
* **Back navigation:** phones and tablets (< 1024px) show the app-bar back arrow. On desktop (≥ 1024px) there is no
  arrow. The Detail and Add screens show a breadcrumb, **Employees › <name | Add employee>**, in its place;
  clicking "Employees" goes back. On Detail, **Esc** also goes back. The Add form has no Esc shortcut, so typed data
  isn't lost by accident.
* **Add screen, every width:** a **single card** holds the intro and all fields in **one column** (name, email,
  designation, department, joining date, Active switch). The card is centred and at most 640px wide.
* **Add screen Save button:** pinned to the bottom on phones and narrow windows, where it's easy to reach with a thumb. On wide
  screens it sits directly under the card, at the card's width. The Detail screen's two columns both start
  with a section label (Overview | Contact), so their first cards line up.
* Badges and text shrink with an ellipsis rather than overflow. No screen may overflow at any width from 320 to 1920px.

### 6.6 Visual style (v1.3)
* Typeface: **Plus Jakarta Sans** (SIL OFL), bundled in `frontend/assets/fonts`, so web and mobile look the same offline.
* Radii: 20px for cards, 24px for dialogs, 18px for stat tiles. Cards are white with a `blush` border and a black shadow.
* Motion: a fade-forward page transition (Cupertino on iOS), card hover lift on desktop, pulsing skeletons.
* Snackbars float, use `forest`, and are at most 420px wide on desktop.
* Only the four palette colours (§6.1) and white are used; translucency is used for tints.
* **Logo:** a team of three with a sage "★" badge (the "5+ yrs" highlight), on a `forest` → `sage` rounded tile. The
  header uses the cream variant. Sources are in `assets/brand/*.svg`. The web favicon, PWA (including maskable), Android,
  iOS and Windows icons are rendered from them. The app name is "Employee Management" ("Employees" on launchers), and
  the web `theme-color` is `forest`.

## 7. Acceptance criteria → tests

| # | Criterion | Test |
|---|---|---|
| AC1 | `GET /api/employees` returns every valid employee with derived fields | `EmployeeApiTest::test_lists_all_employees_with_derived_fields` |
| AC2 | Active and > 5 years → `is_highlighted=true` | `EmployeeTest` (unit, boundary cases §4.1) |
| AC3 | Exactly 5 years, inactive, or < 5 years → `false` | `EmployeeTest` |
| AC4 | Highlighted first, then by name | `EmployeeApiTest::test_sorts_highlighted_first_then_by_name` |
| AC5 | search / status / highlighted filters work; `meta` covers the whole dataset | `EmployeeApiTest` filter tests |
| AC6 | Unknown id → 404 | `EmployeeApiTest::test_show_returns_404_for_unknown_id` |
| AC7 | Malformed records are skipped | `EmployeeApiTest::test_skips_malformed_records` |
| AC8 | Storage failure → 503 without leaking internals | `EmployeeApiTest::test_returns_503_when_store_fails` |
| AC9 | Flutter parses the API JSON and shows dates as `DD Mon YYYY` | `frontend/test/employee_test.dart` |
| AC10 | Flutter shows the green `sage` "5+ yrs" badge only on highlighted employees; all cards are white | `frontend/test/widget_test.dart` |
| AC11 | Flutter search and chips filter on the device, without calling the API again | `frontend/test/employee_filter_test.dart`, `widget_test.dart` |
| AC12 | `POST /api/employees` creates with the next `emp_NNN` id and returns 201 with derived fields | `EmployeeApiTest::test_store_*` |
| AC13 | Invalid input (missing fields, bad email, future date) or duplicate email → 422 with field errors | `EmployeeApiTest::test_store_rejects_*` |
| AC14 | An id collision retries with the next id and never overwrites | `EmployeeApiTest::test_store_retries_on_id_collision` |
| AC15 | List FAB opens Add screen; saving posts the form and refreshes the list; server errors appear on fields | `frontend/test/add_employee_test.dart` |
| AC16 | `PATCH /api/employees/{id}` changes `is_active`, recomputes `is_highlighted`, 404 for unknown id without creating, 422 for bad input | `EmployeeApiTest::test_update_status_*` |
| AC18 | Layout adapts: 1/2/3 cards per row by width; two-column Detail from 900px (Add stays one card); no overflow from 320–1920px | `frontend/test/responsive_test.dart` |
| AC17 | Detail screen status switch: confirm before deactivating, PATCH, UI updates, list refreshes on return, failure keeps the old state | `frontend/test/status_change_test.dart` |

## 8. Deployment
| Part | Host | How |
|---|---|---|
| Backend API | **Render** web service, Docker runtime | `backend/Dockerfile` (PHP 8.3 + Apache, `public/` as docroot, no dev packages). The blueprint is `render.yaml` at the repo root. Health check: `GET /up`. Listens on `$PORT`. |
| Frontend | **Vercel**, static site | `frontend/vercel.json`. The install step clones Flutter 3.47.5 (the development version); the build runs `flutter build web --release --dart-define=API_BASE_URL=$API_BASE_URL`. Output: `build/web`. |

* **Secrets never go into git or the image.** The Firebase service account is a Render *Secret File* at
  `/etc/secrets/firebase-credentials.json`. `APP_KEY` is a Render environment variable. `.dockerignore` excludes `.env`
  and `storage/app/*`.
* **CORS:** `config/cors.php` allows `CORS_ALLOWED_ORIGINS` (comma-separated; default `*` for local development). In
  production, set it to the Vercel URL. Only `GET`, `POST`, `PATCH` and `OPTIONS` are allowed.
* **Runtime settings:** `APP_ENV=production`, `APP_DEBUG=false`, `CACHE_STORE=file` (it also caches the Firebase OAuth
  token), `SESSION_DRIVER=array` (the API is stateless), `LOG_CHANNEL=stderr`.
* Free Render instances sleep when idle. The first request after a sleep can take about 50s. The app waits up to 60s
  and shows a "Waking up the server…" notice; **Retry** covers anything longer.

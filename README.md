<img src="web/icons/Icon-192.png" width="96" alt="Employee Management logo">

# Employee Management: Frontend (Flutter)

A Flutter client (web, Android, iOS, Windows) for the Employee Management API. It shows every employee. **Active
employees with more than 5 years in the organization get a green "★ 5+ yrs" badge.**

* Backend (Laravel API): https://github.com/Shree0124/employee_backend
* Specification: [SPEC.md](SPEC.md), the source of truth for the rules, API contract, UI and acceptance tests

| List | Detail | Add employee |
|---|---|---|
| ![Employee list](docs/screenshot-list.png) | ![Employee detail](docs/screenshot-detail.png) | ![Add employee](docs/screenshot-add.png) |

On desktop the list widens to 3 cards per row (tablet: 2), and the detail screen switches to a compact header with two columns:

![Desktop list](docs/screenshot-desktop.png)

![Desktop detail](docs/screenshot-desktop-detail.png)

## How it works (in short)

* The **backend owns the business rule**. For each employee it computes `years_of_service` and
  `is_highlighted = is_active && joining_date + 5 years < today`. "More than 5" is strict, so exactly 5
  years is **not** highlighted.
* The Firebase database has locked security rules. Only the backend reads it, through a **service account**,
  so the app never holds database credentials.
* Storage sits behind `EmployeeRepository`, with two drivers: `firebase` (default) and `json` (a local file, so you
  can run everything without Firebase credentials).
* Flutter simply renders `is_highlighted` as a green `#527553` "★ 5+ yrs" badge on a white card. Everything
  else uses the palette `#FFF3E7` / `#EECAC1` / `#3C4D3E`.

---

## Run locally

Requires the Flutter SDK (3.x) and the backend running (see the backend repo).

```bash
flutter pub get
flutter run -d chrome                     # web, uses http://localhost:8000/api (debug)
flutter run -d chrome --release           # web, uses the live Render API
flutter run -d emulator-5554              # Android: uses the live Render API
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000/api   # Android emulator → local backend
flutter build apk --release               # installable APK → build/app/outputs/flutter-apk/app-release.apk
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000/api   # physical device on your LAN
```

For a physical device, start the backend with `php artisan serve --host=0.0.0.0`.

### Tests

```bash
flutter analyze
flutter test          # 50 tests: parsing, date format, filters, green badge, skeleton loading, responsive layout, add form, status change, error/empty states
```

## Deploy to Vercel

[`vercel.json`](vercel.json) installs Flutter 3.47.5 ([`scripts/vercel-install.sh`](scripts/vercel-install.sh)) and builds
with your API URL ([`scripts/vercel-build.sh`](scripts/vercel-build.sh)). See SPEC.md §8.

1. In Vercel, choose **Add New → Project** and import this repo. Leave the framework preset as *Other*.
2. Click **Deploy**. You don't need any environment variable, because release builds already call the live API
   `https://employee-backend-2w01.onrender.com/api` ([`lib/config.dart`](lib/config.dart)). Set `API_BASE_URL` only to
   use a different backend. The first build takes a few minutes because it downloads Flutter.
3. Put the Vercel URL into the backend's `CORS_ALLOWED_ORIGINS` on Render.

> **Quick alternative:** build locally and upload only the static files:
> `flutter build web --release`, then
> `cd build/web && npx vercel --prod`.

The backend's free Render plan sleeps when idle. The first load after that takes up to about a minute; the app shows a
"Waking up the server…" notice while it waits.

## AI-native, spec-driven workflow

This project was built with **Claude Code** as the coding agent:

1. **Spec first.** `SPEC.md` was written before any code. It pins down the ambiguous parts of the brief: what
   "more than 5 years" means at the boundary, the leap-day case, where the rule lives, the error behaviour,
   and the palette usage.
2. **Acceptance criteria → tests.** Every criterion in SPEC.md §7 maps to a named PHPUnit or Flutter test.
3. **Implement and verify.** The agent wrote the code, ran both test suites and the analyzer, smoke-tested the live
   API with `curl`, and took a headless-browser screenshot of the Flutter web build against the running API.
4. **Human review.** One test expectation the agent wrote was wrong: it expected a 2020-02-29 joiner to have 5
   full years on 2025-02-28. Review caught it, and the corrected boundary is now covered in the backend's `tests/Unit/EmployeeTest.php`.

### Code map

```
lib/
  theme/app_colors.dart                          the 4-colour palette
  models/employee.dart                           API contract
  services/employee_api.dart                     HTTP client (fetches the list once)
  utils/employee_filter.dart                     client-side search + filter chips
  utils/date_format.dart                         DD Mon YYYY display dates
  theme/breakpoints.dart                         phone / tablet / desktop layout rules
  screens/employee_list_screen.dart              list, search, filters, states
  screens/employee_detail_screen.dart            gradient profile header, stats, status switch, info cards
  screens/add_employee_screen.dart               add form (FAB on the list opens it)
  widgets/employee_widgets.dart                  white card, green 5+ yrs badge
assets/fonts/                                    Plus Jakarta Sans (SIL OFL)
assets/brand/                                    logo sources (SVG) + header logo; app icons are generated from logo-dark-rounded.svg
scripts/, vercel.json                            Vercel build (SPEC §8)
```

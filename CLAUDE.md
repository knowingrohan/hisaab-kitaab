# CLAUDE.md

This file provides guidance to Claude Code when working in this repository.

## gstack
- Use `/browse` skill from gstack for all web browsing. Never use `mcp__claude-in-chrome__*` tools.
- Available gstack skills: `/office-hours`, `/plan-ceo-review`, `/plan-eng-review`, `/plan-design-review`, `/design-consultation`, `/design-shotgun`, `/design-html`, `/review`, `/ship`, `/land-and-deploy`, `/canary`, `/benchmark`, `/browse`, `/connect-chrome`, `/qa`, `/qa-only`, `/design-review`, `/setup-browser-cookies`, `/setup-deploy`, `/setup-gbrain`, `/retro`, `/investigate`, `/document-release`, `/document-generate`, `/codex`, `/cso`, `/autoplan`, `/plan-devex-review`, `/devex-review`, `/careful`, `/freeze`, `/guard`, `/unfreeze`, `/gstack-upgrade`, `/learn`

## Project Overview

Hisaab Kitaab is a Flutter (Android-first) + Next.js web app for a single iron/laundry business.
- **Mobile app**: vendor owner and staff log pickups/payments; customers view their own balance
- **Web panel**: owner and developer (super-admin) access via browser; same Supabase backend
- All monetary values are integers (whole rupees, no decimals)

## Relevant Skills — load before writing code

| Task | Skill |
|---|---|
| New screen or feature design | `flutter-apply-architecture-best-practices` |
| Riverpod providers / repositories | `dart-flutter-patterns` |
| After writing any Dart file | `flutter-dart-code-review` |
| SQL / Supabase migrations | `postgres-patterns` |
| RLS policies / auth changes | `security-review` |
| Next.js web panel work | `nextjs-turbopack` |

## Commands

```bash
# Flutter
flutter run                          # run on device/emulator
flutter emulators --launch Medium_Phone && flutter run
flutter analyze                      # must be 0 issues before commit
flutter test
flutter test test/path/to/test.dart  # single test file

# Supabase (local dev)
supabase start                       # start local Supabase stack (Docker required)
supabase status                      # get local URLs + anon key
supabase db reset                    # wipe DB + re-apply migrations + seed.sql
supabase db push                     # push local migrations to remote project
supabase migration new <name>        # create a new migration file

# Build (Sentry crash monitoring)
flutter run --dart-define=SENTRY_DSN=https://your-dsn@sentry.io/project
```

## Architecture

**Feature-first clean architecture** under `lib/`:

```
lib/
├── core/
│   ├── supabase/          # supabase_client.dart (singleton), supabase_tables.dart
│   ├── auth/              # UserRole sealed class, AuthNotifier, auth_provider.dart
│   ├── repositories/      # one file per table: customer, entry, payment, staff, society, config
│   ├── router/            # app_router.dart — go_router with auth redirect guard
│   └── theme/             # app_colors.dart, app_theme.dart
├── features/
│   ├── auth/              # login_screen.dart, registration_screen.dart
│   ├── onboarding/        # 6-step first-run wizard
│   ├── home/              # owner/staff home — customer list + search + society tabs
│   ├── customer_home/     # customer role — read-only own transaction view
│   ├── customer_detail/   # transaction history, PDF report
│   ├── add_entry/         # "You Gave" — amount + description + date picker
│   ├── payment/           # "You Got" — amount + mode (cash/online)
│   ├── reminders/         # overdue screen grouped by society
│   ├── staff/             # staff management (owner-only)
│   ├── settings/          # vendor config, societies, app lock
│   └── app_lock/          # PIN + biometric lock
└── shared/
    └── widgets/           # HKGradientHeader, HKAvatar, HKChip, HKBottomSheet, HKFab, BalanceCard
```

**State management**: Flutter Riverpod — `StreamProvider` for real-time DB streams, `AsyncNotifierProvider` for auth state. No build_runner for providers.

**Database**: Supabase (PostgreSQL). Schema in `supabase/migrations/`. No local Drift DB.

**Auth**: Supabase Auth with Google OAuth. Role resolved by calling `get_my_role()` RPC after sign-in.
- `owner` → `HomeScreen` (full access)
- `staff` → `HomeScreen` (permission-filtered)
- `customer` → `CustomerHomeScreen` (read-only own data)
- `unknown` → error screen ("Ask vendor to register you")

**Navigation**: go_router. Auth redirect in `GoRouter.redirect`. No bottom nav shell — navigation is hierarchical (back stack). Routes: `/login`, `/register`, `/` (home), `/customer/:id`, `/customer/:id/entry`, `/customer/:id/payment`, `/customer/:id/report`, `/overdue`, `/staff`, `/settings`, `/onboarding`.

## Design System

- Primary: `#003886`, Primary Dark: `#002560`, Primary Light: `#1A4FAA`
- "You Gave" red: `#C0392B`, light: `#FDECEA`
- "You Got" green: `#16A34A`, light: `#ECFDF5`
- Warn amber: `#F59E0B`
- Background: `#F0F2F5`, Card: `#FFFFFF`, Border: `#E2E4E9`
- Text: `#1A1C1C`, Sub: `#5D5F5F`, Muted: `#9CA3AF`
- Typography: Be Vietnam Pro via `google_fonts`
- Gradient header: `linear-gradient(135deg, #002560, #1A4FAA)` — used on every screen

## Supabase Schema (summary)

| Table | Purpose |
|---|---|
| `app_config` | Single-row vendor profile + settings. `owner_uid` set on first sign-in. |
| `societies` | Residential societies served by the vendor |
| `staff` | Staff members. `user_id` null until first sign-in (linked via `get_my_role()`). |
| `customers` | Customers. Same `user_id` link pattern as staff. |
| `entries` | Pickup records ("You Gave"). `entry_date` is DATE for backdated support. |
| `payments` | Payment records ("You Got"). `mode` ∈ {cash, online}. |

Full schema: `supabase/migrations/20260425000000_initial_schema.sql`
RLS policies: `supabase/migrations/20260425000001_rls_policies.sql`
Dev seed data: `supabase/seed.sql`

## Environment Variables

Never commit these. Use `.env` locally (gitignored), Vercel env vars for web.

```
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key
```

## Development Status

Read `STATUS.md` first: it says where the project is and what comes next. When asked
"where are we" or "what's next", start from its **Handoff** note, then the rest of the
file, checking anything marked not verified.
Approved design (pending): `docs/superpowers/specs/2026-12-11-mvp-ledger-design.md`.

## Session End (required)

Before ending a session, or when the user says "end session" or that they are wrapping
up, update both files and include them in the session's last commit:

1. `DEVLOG.md` — add a row to the Session Log: date and time (`YYYY-MM-DD HH:MM`), what
   changed in code, schema, config or docs, and the commit or branch. Facts only.
2. `STATUS.md` — rewrite it to the current state, keeping these sections:
   - **Handoff** (first section): a note to the next session. It covers what this
     session did, where it stopped mid-task, the exact next step, and any state that
     lives outside git (running emulator, local `.env` target, open browser tabs,
     waiting on the client). Replace it entirely each session; never append.
   - **Now**: what is in progress, on which branch, and what is blocked on whom
   - **Next**: the ordered next steps toward go-live
   - **Bugs and requests**: open bugs and client requests not yet done
   - **Not verified**: anything claimed done but not tested on a device or live service

Keep `STATUS.md` short enough to read in a minute. History belongs in `DEVLOG.md`.

## Important Conventions

- Update `DEVLOG.md` and `STATUS.md` at the end of every session (see Session End)
- `flutter analyze` must report 0 issues before any commit
- All Supabase writes use `created_by = supabase.auth.currentUser!.id`
- `entry_date` and `payment_date` are `date` (not `DateTime`) — vendor records the day of pickup, not the exact time
- Monetary amounts are always integers (whole rupees)
- `showModalBottomSheet` calls must use `useRootNavigator: true`
- Never expose the Supabase service-role key in Flutter or web client code — anon key only

## Skill routing

When the user's request matches an available skill, invoke it via the Skill tool. When in doubt, invoke the skill.

Key routing rules:
- Product ideas/brainstorming → invoke /office-hours
- Strategy/scope → invoke /plan-ceo-review
- Architecture → invoke /plan-eng-review
- Design system/plan review → invoke /design-consultation or /plan-design-review
- Full review pipeline → invoke /autoplan
- Bugs/errors → invoke /investigate
- QA/testing site behavior → invoke /qa or /qa-only
- Code review/diff check → invoke /review
- Visual polish → invoke /design-review
- Ship/deploy/PR → invoke /ship or /land-and-deploy
- Save progress → invoke /context-save
- Resume context → invoke /context-restore

# Flutter / Dart Projects
When working in any Flutter or Dart project, proactively load these skills **before writing code**:

| Trigger | Skill to invoke |
|---|---|
| Designing new feature or screen | `flutter-apply-architecture-best-practices` |
| Writing Riverpod providers or repositories | `dart-flutter-patterns` |
| After writing or modifying any Flutter/Dart file | `flutter-dart-code-review` |
| Before committing Flutter changes | `flutter-review` |
| Writing Supabase SQL or migrations | `postgres-patterns` |
| Adding or changing DB schema | `database-migrations` |
| Building Next.js web panel | `nextjs-turbopack` |
| Any auth, RLS, or user-input code | `security-review` |

## Auto-invoke rules (no user prompt needed)
- **Writing a new screen or widget** → invoke `flutter-apply-architecture-best-practices` first
- **Writing a Riverpod provider** → invoke `dart-flutter-patterns` first
- **After any Dart file edit** → invoke `flutter-dart-code-review`
- **Writing SQL migrations** → invoke `postgres-patterns` first

## Flutter project commands (hisaab-kitaab)
```bash
flutter run                          # run on connected device/emulator
flutter analyze                      # must be 0 issues before commit
flutter test                         # run all tests
supabase start                       # start local Supabase stack
supabase db reset                    # wipe + re-apply migrations + seed
supabase db push                     # push migrations to remote project
```

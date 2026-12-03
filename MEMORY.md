# TentBook working memory

- Source brief: `TENTBOOK.md`. Respect its phase order and stop after Phase 1 for approval.
- Latest user direction overrides the original stack where it conflicts: Supabase Postgres, Flutter business app on Android and responsive web now (iOS later), separate responsive Flutter Web admin console. Keep Node/Express/JWT/Zod backend.
- Root layout: `app`, `backend`, `admin`, `docs`. PostgreSQL SQL migrations are in `backend/migrations`; Drift remains the app's offline database.
- All monetary values are integer INR rupees. Tenant data is scoped by `shopId`; sync uses timestamps and soft-delete tombstones.
- This workspace initially contained only `TENTBOOK.md` and empty `MEMORY.md`; it was not a Git repository.
- Windows PowerShell blocks `npm.ps1`; use `npm.cmd`. Flutter SDK is at `D:\FlutterSDK\flutter`.
- Initial sandboxed package lookup failed, but approved toolchain/network runs worked. Flutter SDK is 3.44.5 / Dart 3.12.2. Use `flutter.bat`, `dart.bat`, and `npm.cmd` on PowerShell.
- Phase 1 implemented: 23-table Supabase Postgres migration, 16-table local Drift schema with outbox, Flutter Android/web app shell, separate responsive Flutter Web admin shell, docs and package setup. Git repository initialized after scaffolding.
- Verified: SQL migration applied on temporary PostgreSQL 18 (23/23 tables with RLS); app Drift code generation, analysis, 2 tests and web release build passed; admin analysis, 1 test and web release build passed; npm install and backend syntax check passed. Temporary PostgreSQL cluster removed.
- Drift web assets from official Drift 2.35.4 release are in `app/web`; the generated `app_database.g.dart` is ignored and must be regenerated after checkout.
- Phase 1 is awaiting the approval checkpoint in `TENTBOOK.md`. Do not start Phase 2 without user approval. No Supabase project has been configured or changed.
- GitHub origin is `https://github.com/nayansuthar-1/tentbook.git`; Phase 1 commit `312d378` was pushed to `main`.
- Important correction from user: the repo link was **only** for connecting/pushing GitHub, not approval to start Phase 2. I mistakenly started Phase 2; all uncommitted Phase 2 code and temporary database were removed. Pause before implementing the next phase.
- User provided `Tent House Manager - App UI.pdf` in the repo root. It is a one-page montage of 12 business-app screens (activation, home, booking calendar, new booking, add items, dispatch, return, payment, invoice, dues, reports, staff). Visual cues: warm neutral background, orange actions, white cards, clear red/green statuses, five-item bottom navigation. This is changeable reference material, not an immutable specification. Adapt it for responsive web.
- Latest requirement: the business app is bilingual English + Hindi on Android and web. This overrides the original brief's English-only rule. The seller admin console is assumed English unless the user requests Hindi.
- Revised sequence of small phases is in `docs/development-plan.md`. Phase 2 is visual system + localization; subsequent work should be implemented, tested, pushed and reviewed one phase at a time. Do not assume a repo URL is approval to implement further phases.

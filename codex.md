# Codex working rules for TentBook

- Read `MEMORY.md` and `docs/development-plan.md` before starting a phase. Use `TENTBOOK.md` for the original brief; later user decisions and the development plan take precedence where they differ.
- Work one phase at a time. Finish implementation, relevant checks, documentation and a reviewable commit before moving to the next phase. Pause for user review between phases.
- Keep the Flutter business app bilingual in English and Hindi on Android and responsive web. Keep the separate seller admin console responsive. Use the supplied UI PDF as a visual reference that can change with user feedback.
- Preserve offline-first behavior: write to Drift and the outbox, maintain tenant `shopId` isolation, use soft-delete tombstones, and keep sync replay and conflict handling consistent across app and backend.
- Store money as integer INR rupees. Treat event date ranges as inclusive calendar dates. Preserve booking-item rate, unit, loss charge and pricing-mode snapshots after catalog edits.
- Add a numbered PostgreSQL migration for server schema changes and a Drift migration for local schema changes. Keep backup compatibility explicit. Test migrations against disposable local data, never a shared or production database.
- Run relevant Flutter analysis, tests and builds plus backend syntax and integration tests before calling a phase complete. Record any manual checks that were not performed and any remaining limits accurately.
- Update `MEMORY.md`, the development plan and setup notes when phase decisions or implementation details change. Do not record secrets or personal credentials.
- Use `npm.cmd` and Flutter's `.bat` tools in PowerShell. When Git reports unsafe ownership, use per-command `git -c safe.directory=D:/Nayan/TentBook`; do not change global Git configuration.
- Keep unrelated workspace files untouched. Push verified commits to the configured GitHub `main` branch when the user has authorized that push in the current work context.

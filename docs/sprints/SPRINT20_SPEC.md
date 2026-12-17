# Sprint 20 · Quality gates

Build prompt §11 sets "at least 80%" coverage for view models and repositories.
`tool/check.sh` already measures coverage, but nothing fails when it drops.
Build prompt §9 asks for `enableSuggestions: false` on sensitive fields; every
text field has it except Markets search.

Files: `tool/check.sh`, a new `tool/coverage_floor.dart`, the engagement
repository tests, `modules/markets/markets_view.dart`, tests and
project_status.md. Stack the app on sprint-19-pause-hidden. No new packages,
backend changes, analytics, storage, external services or GitHub Actions.

- V0. Scope and checks. The floor applies to the two groups §11 names: files
  ending `_view_model.dart`, and files under `lib/data/repositories/`. Each
  group is measured as a whole and also file by file.
- V1. `tool/coverage_floor.dart` reads `coverage/lcov.info` and fails, naming
  the files, when a group or a single file in it is below 80% of lines.
  `tool/check.sh` runs it after the tests, in both quick and full mode, so the
  pre-push hook enforces it too.
- V2. Cover the referral repository's code replacement and sharing calls,
  which no test reached.
- V3. Markets search turns off keyboard suggestions and autocorrect, like the
  other search fields.
- V4. Test the floor script with sample reports, run the full app checks and
  open a stacked draft review.

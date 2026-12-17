#!/usr/bin/env bash
# Local quality gate. Runs on this Mac instead of paid GitHub Actions.
#
#   tool/check.sh           everything: format, analyze, tests, coverage
#                           floor, iOS flavour check, Android + iOS dev
#                           builds, dependency report
#   tool/check.sh --quick   format, analyze, tests and coverage floor only
#                           (used by pre-push)
#
# Exits non-zero on the first failing step.
set -euo pipefail

cd "$(dirname "$0")/.."

quick=false
for arg in "$@"; do
  case "$arg" in
    --quick) quick=true ;;
    *) echo "usage: tool/check.sh [--quick]" >&2; exit 2 ;;
  esac
done

step() { printf '\n==> %s\n' "$*"; }

step "flutter pub get --enforce-lockfile"
flutter pub get --enforce-lockfile

step "dart format (check only)"
dart format --output=none --set-exit-if-changed lib test tool

step "flutter analyze"
flutter analyze

step "flutter test"
flutter test --coverage

step "Coverage floor (view models and repositories)"
dart run tool/coverage_floor.dart coverage/lcov.info

step "Screen tests in the dark theme"
flutter test --dart-define=FORESIGHT_DARK=true test/modules

if [[ "$quick" == true ]]; then
  printf '\nQuick checks passed.\n'
  exit 0
fi

step "iOS flavours are up to date"
/usr/bin/ruby tool/ios_flavors.rb --check

step "Android dev build"
flutter build apk --debug --flavor dev -t lib/main_dev.dart

step "iOS dev build (simulator)"
flutter build ios --simulator --debug --flavor dev -t lib/main_dev.dart

step "Runner privacy manifest"
manifest=ios/Runner/PrivacyInfo.xcprivacy
bundled=build/ios/iphonesimulator/Runner.app/PrivacyInfo.xcprivacy
plutil -lint "$manifest" "$bundled"
/usr/bin/ruby -rxcodeproj -e '
  source, bundled = ARGV.map { |file| Xcodeproj::Plist.read_from_path(file) }
  abort "Runner privacy manifest differs from the source" unless source == bundled
' "$manifest" "$bundled"

step "Vulnerability scan of pubspec.lock"
if command -v osv-scanner >/dev/null 2>&1; then
  osv-scanner scan --lockfile=pubspec.lock
else
  echo "skipped: osv-scanner is not installed (brew install osv-scanner)"
fi

step "Outdated dependencies (report only)"
dart pub outdated --no-transitive || true

printf '\nAll checks passed.\n'

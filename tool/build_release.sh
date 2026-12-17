#!/usr/bin/env bash
# Release app bundle for a store flavour (build prompt section 9): Dart code
# obfuscated, its debug symbols split into build/symbols/<flavour>, which git
# ignores; keep them to read crash stack traces (Sprint 7 spec S7-1). R8
# shrinks the Android code and resources. It signs nothing of the owner's:
# Play App Signing and the owner's upload key come later (S7-2).
#
#   tool/build_release.sh            prod
#   tool/build_release.sh staging    staging
#
# REVENUECAT_ANDROID_KEY and PRIVACY_POLICY_URL are passed on (see the
# README). FORESIGHT_REAL_MONEY is never passed: real money stays locked.
set -euo pipefail

flavor="${1:-prod}"
case "$flavor" in
  staging | prod) ;;
  *)
    echo "usage: tool/build_release.sh [staging|prod]" >&2
    exit 2
    ;;
esac

cd "$(dirname "$0")/.."
flutter build appbundle --release \
  --flavor "$flavor" -t "lib/main_$flavor.dart" \
  --obfuscate --split-debug-info="build/symbols/$flavor" \
  --dart-define=PRIVACY_POLICY_URL="${PRIVACY_POLICY_URL:-}" \
  --dart-define=REVENUECAT_ANDROID_KEY="${REVENUECAT_ANDROID_KEY:-}"
echo "Symbols: build/symbols/$flavor (not in git; keep them with the bundle)."

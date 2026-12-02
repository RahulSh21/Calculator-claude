#!/usr/bin/env bash
# Runs the same checks as .github/workflows/ci.yml on this machine, so work can
# be verified without spending GitHub Actions minutes.
#
#   tool/local_ci.sh          # format, analyze, tests, coverage gates
#   tool/local_ci.sh --ios    # ... plus an unsigned iOS prod build
#   tool/local_ci.sh --all    # ... plus iOS and Android (needs Android SDK)
#
# Uses Xcode via DEVELOPER_DIR, so `xcode-select` doesn't need changing.
set -euo pipefail
cd "$(dirname "$0")/.."

export PATH="$HOME/development/flutter/bin:/opt/homebrew/bin:$PATH"
export LANG="${LANG:-en_US.UTF-8}"
if [[ -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

ios=false
android=false
case "${1:-}" in
  --ios) ios=true ;;
  --all) ios=true; android=true ;;
  "") ;;
  *) echo "Usage: $0 [--ios|--all]"; exit 2 ;;
esac

step() { printf '\n\033[1m== %s\033[0m\n' "$1"; }

step "Format"
dart format --output=none --set-exit-if-changed lib test integration_test

step "Analyze"
flutter analyze --fatal-infos

step "Test"
flutter test --coverage

step "Coverage gates"
tool/check_coverage.sh coverage/lcov.info lib/features/calculator/domain/ 95
tool/check_coverage.sh coverage/lcov.info lib/features/converter/domain/ 95
tool/check_coverage.sh coverage/lcov.info lib/features/tools/domain/ 95

if $ios; then
  step "Build iOS (prod, unsigned)"
  flutter build ios --release --no-codesign --flavor prod -t lib/main_prod.dart
  name=$(/usr/libexec/PlistBuddy -c "Print :CFBundleDisplayName" \
    build/ios/iphoneos/Runner.app/Info.plist)
  echo "Home-screen name: $name"
  [[ "$name" == "Calculator" ]]
fi

if $android; then
  step "Build Android (prod)"
  flutter build apk --release --flavor prod -t lib/main_prod.dart
fi

step "All checks passed"

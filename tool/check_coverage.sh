#!/usr/bin/env bash
# Fails when line coverage of a source folder is below a threshold.
# Usage: tool/check_coverage.sh <lcov.info> <path-prefix> <min-percent>
set -euo pipefail

lcov="$1"
prefix="$2"
min="$3"

awk -F: -v prefix="$prefix" -v min="$min" '
  /^SF:/ { keep = index($2, prefix) > 0 }
  keep && /^LH:/ { hit += $2 }
  keep && /^LF:/ { total += $2 }
  END {
    if (total == 0) { print "No lines found under " prefix; exit 1 }
    pct = 100 * hit / total
    printf "Coverage of %s: %.1f%% (%d/%d lines), minimum %s%%\n", prefix, pct, hit, total, min
    exit (pct < min)
  }
' "$lcov"

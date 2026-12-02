#!/usr/bin/env bash
# Keeps PR titles in Conventional Commits form.
#
# If the title isn't conventional (e.g. GitHub's default "Feat/m2 converter"),
# it is rebuilt from the branch name and the PR is renamed:
#   feat/m2-converter   -> feat(m2): converter
#   fix/history-undo    -> fix: history undo
#   develop (into main) -> chore(release): v<pubspec version>
# Also rejects work branches opened against main instead of develop.
#
# Inputs (env): TITLE, HEAD, BASE, PR, REPO. DRY_RUN=1 skips the rename.
set -euo pipefail

types='feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert'
pattern="^(${types})(\([a-z0-9._-]+\))?!?: .+"

if [[ "$BASE" == "main" && "$HEAD" != "develop" ]]; then
  echo "::error::Milestone and fix branches merge into develop, not main." \
    "Change the PR base to develop (Edit next to the title). Only develop" \
    "is merged into main, as a release."
  exit 1
fi

if [[ "$TITLE" =~ $pattern ]]; then
  echo "Title OK: $TITLE"
  exit 0
fi

suggest() {
  if [[ "$HEAD" == "develop" ]]; then
    local version
    version=$(sed -n 's/^version: *\([^+]*\).*/\1/p' pubspec.yaml)
    echo "chore(release): v${version}"
    return
  fi
  if [[ "$HEAD" =~ ^(${types})/(.+)$ ]]; then
    local type="${BASH_REMATCH[1]}" rest="${BASH_REMATCH[2]}" scope=""
    if [[ "$rest" =~ ^(m[0-9]+)-(.+)$ ]]; then
      scope="(${BASH_REMATCH[1]})"
      rest="${BASH_REMATCH[2]}"
    fi
    echo "${type}${scope}: ${rest//-/ }"
  fi
}

new_title=$(suggest)
if [[ -z "$new_title" ]]; then
  echo "::error::PR title \"$TITLE\" is not Conventional Commits and branch" \
    "\"$HEAD\" doesn't say which type it is. Rename the PR, e.g." \
    "\"feat(m2): unit converter\" (types: ${types//|/, })."
  exit 1
fi

echo "Renaming PR #$PR: \"$TITLE\" -> \"$new_title\""
if [[ "${DRY_RUN:-}" != "1" ]]; then
  gh pr edit "$PR" --repo "$REPO" --title "$new_title"
fi

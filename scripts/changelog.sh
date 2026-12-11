#!/usr/bin/env bash
# Prints the CHANGELOG.md section of a version, without its "## <version>"
# heading: the notes of the GitHub release, and the changelog to paste into
# CurseForge (Markdown). Fails if the section is missing or empty.
# Usage: scripts/changelog.sh [version]   (default: ## Version of DailyXPBar.toc)
set -euo pipefail
cd "$(dirname "$0")/.."

version=${1:-$(sed -n 's/^## Version:[[:space:]]*//p' DailyXPBar/DailyXPBar.toc | tr -d '\r')}
if [ -z "$version" ]; then
    echo "error: no version given, and no '## Version:' in DailyXPBar/DailyXPBar.toc" >&2
    exit 1
fi

# From the line "## <version>" to the next "## " heading; blank lines at the
# start removed ($(...) removes the ones at the end).
notes=$(tr -d '\r' < CHANGELOG.md | awk -v heading="## $version" '
    $0 == heading { found = 1; next }
    found && /^## / { exit }
    found { print }
' | sed '/./,$!d')
if [ -z "$notes" ]; then
    echo "error: CHANGELOG.md has no '## $version' section, or it is empty" >&2
    exit 1
fi
printf '%s\n' "$notes"

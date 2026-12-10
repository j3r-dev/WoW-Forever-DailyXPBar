#!/usr/bin/env bash
# Builds dist/DailyXPBar-<version>[-<branch>].zip, ready to extract into
# Interface\AddOns or to upload to CurseForge. The zip holds the DailyXPBar
# folder with the license. Only committed files are packaged (HEAD), whatever
# the working tree contains.
#
# Usage: scripts/package.sh [branch]
#   The suffix is the branch name, normalized: lowercase, a-z and 0-9 kept,
#   anything else turned into "-", cut to its first BRANCH_CHARS characters
#   ("feature/Max-Level" gives "feature"). Without an argument, the current
#   branch is used; an empty argument gives no suffix (release zip).
# Prints the path of the zip.
set -euo pipefail
cd "$(dirname "$0")/.."

BRANCH_CHARS=8

version=$(git show HEAD:DailyXPBar/DailyXPBar.toc | sed -n 's/^## Version:[[:space:]]*//p' | tr -d '\r')
if [ -z "$version" ]; then
    echo "error: no '## Version' line in DailyXPBar/DailyXPBar.toc" >&2
    exit 1
fi

if [ $# -gt 0 ]; then branch=$1; else branch=$(git branch --show-current); fi
suffix=$(printf '%s' "$branch" | LC_ALL=C tr '[:upper:]' '[:lower:]' \
    | LC_ALL=C sed -E 's/[^a-z0-9]+/-/g; s/^-+//' | cut -c "1-$BRANCH_CHARS" | sed -E 's/-+$//')

zip="dist/DailyXPBar-$version${suffix:+-$suffix}.zip"
mkdir -p dist
rm -f "$zip"
git archive --format=zip --output="$zip" --prefix=DailyXPBar/ --add-file=LICENSE HEAD:DailyXPBar
echo "$zip"

#!/usr/bin/env bash
# Uploads a release zip to CurseForge, with the version's section of
# CHANGELOG.md as changelog (Markdown). The game version is the WoW Forever
# one matching ## Interface of DailyXPBar.toc: 16001 gives 1.60.1.
# Needs CF_API_TOKEN, a CurseForge API token:
# https://authors.curseforge.com/#/settings/api-tokens
#
# Usage: scripts/curseforge.sh [zip]
#   Without a zip, only checks the token and the game version: nothing is uploaded.
set -euo pipefail
cd "$(dirname "$0")/.."

PROJECT_ID=1865502    # DailyXPBar on CurseForge
FOREVER_TYPE=88568    # gameVersionTypeID of WoW Forever on CurseForge
API=https://wow.curseforge.com/api

if [ -z "${CF_API_TOKEN:-}" ]; then
    echo "error: CF_API_TOKEN is not set" >&2
    exit 1
fi

toc() { sed -n "s/^## $1:[[:space:]]*//p" DailyXPBar/DailyXPBar.toc | tr -d '\r'; }
interface=$(toc Interface)
version=$(toc Version)
game_version=$((10#${interface:0:-4})).$((10#${interface: -4:2})).$((10#${interface: -2}))

# On an HTTP error, curl fails and the body holds CurseForge's message.
versions=$(curl -sS --fail-with-body -H "X-Api-Token: $CF_API_TOKEN" "$API/game/wow/versions") \
    || { echo "$versions" >&2; exit 1; }
game_version_id=$(jq --argjson type "$FOREVER_TYPE" --arg name "$game_version" \
    'first(.[] | select(.gameVersionTypeID == $type and .name == $name) | .id) // empty' <<< "$versions")
if [ -z "$game_version_id" ]; then
    echo "error: CurseForge has no WoW Forever $game_version game version" >&2
    exit 1
fi
echo "WoW Forever $game_version: CurseForge game version $game_version_id"
[ $# -gt 0 ] || exit 0

changelog=$(scripts/changelog.sh "$version")
metadata=$(jq -nc --arg name "DailyXPBar $version" --argjson id "$game_version_id" --arg changelog "$changelog" \
    '{displayName: $name, gameVersions: [$id], releaseType: "release", changelog: $changelog, changelogType: "markdown"}')
curl -sS --fail-with-body -H "X-Api-Token: $CF_API_TOKEN" \
    --form-string "metadata=$metadata" -F "file=@$1" "$API/projects/$PROJECT_ID/upload-file"
echo

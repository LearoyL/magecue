#!/usr/bin/env bash
# Usage: curseforge.sh build | check | upload
#   build   makes dist/MageCue-<version>.zip and dist/changelog.md
#   check   tests the token and the game version, and uploads nothing
#   upload  does the same check, then uploads the zip that build made
# check and upload read the token from CF_API_TOKEN.
set -euo pipefail
cd "$(dirname "$0")/.."

project=1921703
forever=88568 # CurseForge's id for the WoW Forever group of game versions
site=${CF_SITE:-https://wow.curseforge.com}

die() { echo "::error::$*"; exit 1; }
toc() { tr -d '\r' < MageCue/MageCue.toc | sed -n "s/^## $1: *//p" | head -1; }

version=$(toc Version)
[[ $version =~ ^[0-9]+(\.[0-9]+)+$ ]] || die "MageCue.toc has no usable Version line."
zip=dist/MageCue-$version.zip

build() {
  rm -rf dist && mkdir dist
  zip -qr "$zip" MageCue
  # The notes are this version's section of CHANGELOG.md, or else the commit's first line.
  awk -v v="$version" '/^## /{on = ($2 == v); next} on' CHANGELOG.md | sed '/./,$!d' > dist/changelog.md
  [ -s dist/changelog.md ] || git log -1 --format=%s > dist/changelog.md
  echo "Built $zip with these notes:"
  cat dist/changelog.md
  if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "version=$version" >> "$GITHUB_OUTPUT"; fi
}

# Sets game_ids to the CurseForge ids of the versions on the toc's Interface line.
check() {
  [ -n "${CF_API_TOKEN:-}" ] || die "The repository secret CF_API_TOKEN is missing."
  local list code n name id
  list=$(mktemp)
  code=$(curl -sS -m 60 --retry 3 -o "$list" -w '%{http_code}' -H "X-Api-Token: $CF_API_TOKEN" "$site/api/game/wow/versions") ||
    die "Could not reach CurseForge."
  [ "$code" = 200 ] && jq -e 'type == "array"' "$list" > /dev/null 2>&1 ||
    die "CurseForge did not accept the token (HTTP $code). Make a new one and save it as CF_API_TOKEN."
  game_ids=()
  for n in $(toc Interface | tr ',' ' '); do
    name=$((n / 10000)).$((n / 100 % 100)).$((n % 100))
    id=$(jq --arg name "$name" --argjson type "$forever" \
      'map(select(.gameVersionTypeID == $type and .name == $name))[0].id // empty' "$list")
    [ -n "$id" ] || die "CurseForge does not list WoW Forever $name."
    echo "WoW Forever $name is CurseForge game version $id."
    game_ids+=("$id")
  done
  [ ${#game_ids[@]} -gt 0 ] || die "MageCue.toc has no Interface line."
  echo "The CurseForge token works."
}

upload() {
  check
  [ -f "$zip" ] || die "$zip is missing. Run build first."
  local reply code
  reply=$(mktemp)
  jq -n --arg name "MageCue $version" --rawfile notes dist/changelog.md \
    '{displayName: $name, releaseType: "release", changelog: $notes, changelogType: "markdown", gameVersions: $ARGS.positional}' \
    --jsonargs "${game_ids[@]}" > dist/metadata.json
  # No retry: a lost reply could mean that the file did arrive.
  code=$(curl -sS -m 300 -o "$reply" -w '%{http_code}' -H "X-Api-Token: $CF_API_TOKEN" \
    -F "metadata=<dist/metadata.json" -F "file=@$zip" "$site/api/projects/$project/upload-file") ||
    die "The upload broke off. Look at the project's file list on CurseForge before trying again."
  [ "$code" = 200 ] && jq -e .id "$reply" > /dev/null 2>&1 ||
    die "CurseForge refused the upload (HTTP $code): $(head -c 500 "$reply" | tr '\n' ' ')"
  echo "Uploaded MageCue $version to CurseForge as file $(jq .id "$reply")."
}

case ${1:-} in
  build | check | upload) "$1" ;;
  *) die "Usage: curseforge.sh build | check | upload" ;;
esac

#!/usr/bin/env bash
# The newest commit on anthropics/rattle's main, as <commit date>-<short commit> (as antt's).
# Uses GITHUB_TOKEN / GH_TOKEN when set, as lib/common.sh's GitHub lookups do.
set -euo pipefail
source "$ROOT/lib/common.sh"
token="${GITHUB_TOKEN:-${GH_TOKEN:-}}" auth=()
[[ -n "$token" ]] && auth=(-H "Authorization: Bearer $token")
commit=$(curl -fsSL --retry 3 "${auth[@]}" https://api.github.com/repos/anthropics/rattle/commits/main)
sha=$(jq -r .sha <<< "$commit")
date=$(jq -r .commit.committer.date <<< "$commit")
[[ "$sha" =~ ^[0-9a-f]{40}$ && "$date" =~ ^([0-9]{4})-([0-9]{2})-([0-9]{2})T ]] \
    || { echo "error: unexpected commit '$sha' at '$date'" >&2; exit 1; }
echo "${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.${BASH_REMATCH[3]}-${sha:0:7}"

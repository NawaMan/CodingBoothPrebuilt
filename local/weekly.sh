#!/usr/bin/env bash
#
# Build and publish the tools that are too big for GitHub's standard runners — those whose
# tool.conf says BUILD_ON=local — on this machine, as the workflow does for the others.
#
# Usage: local/weekly.sh [--dry-run] [--no-publish] [--keep-dist]
#
#   (no flags)    For each BUILD_ON=local tool: look up its latest version; if that is not
#                 published yet, build it (../build.sh in an ubuntu:<CodingBooth's> container),
#                 verify it (its verify.sh in a new container), then publish it. Nothing is
#                 published unless every tool to build built and verified: antt and rattle are
#                 of one commit, and CodingBooth's "latest" of the two must agree.
#   --dry-run     Only say what would be built. Needs no token.
#   --no-publish  Build and verify, then stop; the assets stay in the dist folder.
#   --keep-dist   Keep the dist folder after publishing (it is removed by default).
#
# Publishing needs GH_TOKEN: a token that may write this repository's releases. The systemd
# unit that local/install.sh writes gets it from a Folio export, with no one there to type.
#
# Settings (environment): CB_PREBUILT_REPO (NawaMan/CodingBoothPrebuilt), CB_PREBUILT_MEMORY
# (48g, the build container's memory cap), CB_PREBUILT_CPUS (7/8 of this machine's),
# CB_PREBUILT_CACHE (~/.cache/cb-prebuilt: dist/ and keep/, the builds' work that outlives a
# failed run), CB_PREBUILT_STATE (~/.local/state/cb-prebuilt: the lock). The log is stdout:
# under the systemd unit, journalctl --user -u cb-prebuilt-weekly.
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../lib/common.sh
source "$ROOT/lib/common.sh"

DRY_RUN=0 PUBLISH=1 KEEP_DIST=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)    DRY_RUN=1 ;;
        --no-publish) PUBLISH=0 ;;
        --keep-dist)  KEEP_DIST=1 ;;
        -h|--help)    sed -n '3,25p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "error: unknown argument '$1'" >&2; exit 2 ;;
    esac
    shift
done

REPO="${CB_PREBUILT_REPO:-NawaMan/CodingBoothPrebuilt}"
MEMORY="${CB_PREBUILT_MEMORY:-48g}"
CPUS="${CB_PREBUILT_CPUS:-$(( $(nproc) * 7 / 8 ))}"
CACHE="${CB_PREBUILT_CACHE:-$HOME/.cache/cb-prebuilt}"
STATE="${CB_PREBUILT_STATE:-$HOME/.local/state/cb-prebuilt}"
CODINGBOOTH_DOCKERFILE=https://raw.githubusercontent.com/NawaMan/CodingBooth/main/variants/base/Dockerfile

say() { echo "[$(date '+%F %T')] $*"; }

mkdir -p "$STATE" "$CACHE"
exec 9> "$STATE/weekly.lock"
flock -n 9 || { echo "error: another local/weekly.sh is running" >&2; exit 1; }

if (( DRY_RUN == 0 && PUBLISH == 1 )) && [[ -z "${GH_TOKEN:-}" ]]; then
    echo "error: publishing needs GH_TOKEN (or use --dry-run / --no-publish)" >&2
    exit 1
fi
command -v docker > /dev/null || { echo "error: needs docker" >&2; exit 1; }
command -v gh > /dev/null     || { echo "error: needs gh" >&2; exit 1; }

UBUNTU=$(curl -fsSL --retry 3 "$CODINGBOOTH_DOCKERFILE" \
           | sed -n 's/^ARG UBUNTU_VERSION=\([0-9][0-9]\.[0-9][0-9]\).*/\1/p' | head -1)
[[ -n "$UBUNTU" ]] || { echo "error: could not read UBUNTU_VERSION from $CODINGBOOTH_DOCKERFILE" >&2; exit 1; }
[[ "$(cb_arch)" == x86_64 ]] || { echo "error: the local tools are x86_64 only; this is $(uname -m)" >&2; exit 1; }
say "CodingBooth uses Ubuntu $UBUNTU; $REPO; this checkout is $(git -C "$ROOT" rev-parse --short HEAD)"

# ---- Plan ----
todo=()   # "tool version tag asset"
for conf in "$ROOT"/tools/*/tool.conf; do
    tool=$(basename "$(dirname "$conf")")
    [[ "$(source "$conf" && echo "${BUILD_ON:-}")" == local ]] || continue
    mode=$(source "$conf" && echo "$ARCH_MODE")
    version=$(ROOT="$ROOT" "$ROOT/latest.sh" "$tool") \
        || { echo "error: could not look up the latest $tool" >&2; exit 1; }
    tag=$(cb_tag "$tool" "$version")
    asset=$(cb_asset_name "$tool" "$version" "$mode" "ubuntu$UBUNTU" x86_64)
    if gh release view "$tag" --repo "$REPO" --json assets -q '.assets[].name' 2>/dev/null \
         | grep -qxF "$asset.tar.gz"; then
        say "$tool $version: already published ($asset)"
    else
        say "$tool $version: to build ($asset)"
        todo+=("$tool $version $tag $asset")
    fi
done
if (( ${#todo[@]} == 0 )); then
    say "Nothing to build."
    exit 0
fi
(( DRY_RUN )) && exit 0

# ---- Build and verify ----
dist="$CACHE/dist"
mkdir -p "$dist"
# Folders that root (in the containers) fills are removed by root too.
as_root_rm() { docker run --rm -v "$1:/gone" "ubuntu:$UBUNTU" bash -c 'rm -rf /gone/* /gone/.[!.]* 2>/dev/null; true'; }

for entry in "${todo[@]}"; do
    read -r tool version tag asset <<< "$entry"
    keep="$CACHE/keep/$tool"
    mkdir -p "$keep"
    say "Building $tool $version (memory $MEMORY, $CPUS CPUs)"
    docker run --rm --name "cb-prebuilt-$tool" --memory "$MEMORY" --cpus "$CPUS" \
        -e CB_KEEP=/keep -v "$keep:/keep" -v "$ROOT:/src:ro" -v "$dist:/dist" -w /src \
        "ubuntu:$UBUNTU" ./build.sh "$tool" "$version" /dist \
        || { say "error: $tool $version did not build; nothing is published"; exit 1; }
    if [[ -f "$ROOT/tools/$tool/verify.sh" ]]; then
        say "Verifying $asset in a new container"
        docker run --rm --name "cb-prebuilt-$tool-verify" --memory "$MEMORY" --cpus "$CPUS" \
            -v "$ROOT:/src:ro" -v "$dist:/dist:ro" -w /src \
            "ubuntu:$UBUNTU" bash "tools/$tool/verify.sh" "/dist/$asset.tar.gz" \
            || { say "error: $asset did not verify; nothing is published"; exit 1; }
    fi
done

if (( PUBLISH == 0 )); then
    say "Built and verified; not published (--no-publish). Assets: $dist"
    exit 0
fi

# ---- Publish: all of them, as the workflow does ----
target=$(git -C "$ROOT" rev-parse HEAD)
for entry in "${todo[@]}"; do
    read -r tool version tag asset <<< "$entry"
    if ! gh release view "$tag" --repo "$REPO" > /dev/null 2>&1; then
        upstream=$(source "$ROOT/tools/$tool/tool.conf" && echo "$UPSTREAM")
        gh release create "$tag" --repo "$REPO" --target "$target" --title "$tool $version" \
            --notes "Prebuilt $tool $version for CodingBooth, from $upstream. Built by local/weekly.sh on the maintainer's machine (too big for GitHub's standard runners), verified in a new container, then published. Each tarball has a matching .sha256 file and a BUILD-INFO.txt inside."
    fi
    gh release upload "$tag" "$dist/$asset.tar.gz" "$dist/$asset.tar.gz.sha256" --repo "$REPO" --clobber
    say "Published $tag: $asset"
    as_root_rm "$CACHE/keep/$tool"
done
(( KEEP_DIST )) || as_root_rm "$dist"
say "Done."

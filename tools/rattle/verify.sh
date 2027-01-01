#!/usr/bin/env bash
# Runs in a NEW Ubuntu container, without the build environment: unpacks the asset where
# CodingBooth's rattle setup puts it, owned by root, and has an ordinary user build and run
# upstream's tests/outside — a Bazel module of its own that uses @rattle — against it. That
# proves the package holds everything a project needs (the compiler, the library, the
# logic, x86-model beside rattle/), and that nothing needs to write into it.
# Needs network access: Bazelisk, Bazel and the Rust toolchain of antt's Bazel build.
set -euo pipefail
archive="${1:?usage: verify.sh <archive>}"
name=$(basename "$archive" .tar.gz)
[[ "$name" =~ ^rattle-([0-9]{4}\.[0-9]{2}\.[0-9]{2}-[0-9a-f]{7})-ubuntu[0-9.]+-x86_64$ ]] || {
    echo "error: expected rattle-<date>-<commit>-ubuntu<ver>-x86_64.tar.gz, got '$(basename "$archive")'" >&2; exit 1;
}
version="${BASH_REMATCH[1]}"
prefix="/opt/rattle/rattle-$version"
BAZELISK_VERSION=1.31.0

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
# What CodingBooth's rattle setup installs beside the package: gcc (Bazel's C toolchain), git.
apt-get install -y -qq --no-install-recommends build-essential git curl ca-certificates > /dev/null
(cd "$(dirname "$archive")" && sha256sum -c "$(basename "$archive").sha256")
mkdir -p "$prefix"
tar -xzf "$archive" -C "$prefix" --strip-components=1 --no-same-owner
(cd "$prefix/rattle" && sha256sum -c build/rattle.sha256)

curl -fsSL --retry 3 -o /usr/local/bin/bazel \
    "https://github.com/bazelbuild/bazelisk/releases/download/v$BAZELISK_VERSION/bazelisk-linux-amd64"
chmod 755 /usr/local/bin/bazel

useradd --create-home --shell /bin/bash rattle-test
work=/home/rattle-test/outside
cp -r "$prefix/rattle/tests/outside" "$work"
sed -i "s|path = \"../..\",.*|path = \"$prefix/rattle\",|" "$work/MODULE.bazel"
grep -q "path = \"$prefix/rattle\"" "$work/MODULE.bazel" \
    || { echo "error: could not point tests/outside at $prefix/rattle" >&2; exit 1; }
chown -R rattle-test: "$work"

echo "==> bazel run //:program (proves its contracts, builds it, runs it)"
runuser -u rattle-test -- bash -c "cd '$work' && bazel run //:program"
echo "   tests/outside proved, built and ran against $prefix"
runuser -u rattle-test -- bash -c "cd '$work' && bazel shutdown" || true
echo "verification passed"

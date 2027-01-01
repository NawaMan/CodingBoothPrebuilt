#!/usr/bin/env bash
# The Rattle compiler at one commit of anthropics/rattle, built as its README says
# (`./bootstrap.sh`: AnTT with Cargo, a first compiler run by AnTT, then the compiler
# rebuilding itself until two O3 builds are equal byte for byte), packaged with the source
# tree a project builds against. Called by ../../build.sh, from local/weekly.sh: it needs
# 32 GiB of memory and hours, which GitHub's standard runners do not have.
set -euo pipefail
source "$ROOT/lib/common.sh"

# gcc links, git fetches the source, file and binutils check the result.
cb_apt build-essential git file

[[ "$(cb_arch)" == x86_64 ]] || { echo "error: Rattle builds only on x86-64" >&2; exit 1; }
grep -qw avx2 /proc/cpuinfo || { echo "error: this CPU has no AVX2, which Rattle requires" >&2; exit 1; }
mem_gib=$(( $(awk '/^MemTotal:/ {print $2}' /proc/meminfo) / 1024 / 1024 ))
limit=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo max)
[[ "$limit" != max ]] && mem_gib=$(( limit / 1024 / 1024 / 1024 ))
(( mem_gib >= 30 )) || { echo "error: the bootstrap needs 32 GiB of memory; this container has ${mem_gib} GiB" >&2; exit 1; }

COMMIT="${VERSION##*-}"
[[ "$COMMIT" =~ ^[0-9a-f]{7,40}$ ]] || { echo "error: '$VERSION' names no commit" >&2; exit 1; }

# CB_KEEP: a folder that outlives the container (local/weekly.sh mounts one), so a run
# that fails after the bootstrap does not bootstrap again. Without it, all goes in $WORK.
KEEP="${CB_KEEP:-$WORK}/$VERSION"
SRC="$KEEP/src"
log="$KEEP/bootstrap.log"
mkdir -p "$KEEP"
if [[ ! -f "$KEEP/.checked-out" ]]; then
    echo "==> Fetching anthropics/rattle at $COMMIT"
    rm -rf "$SRC"
    git clone -q --filter=blob:none --no-checkout https://github.com/anthropics/rattle "$SRC"
    git -C "$SRC" -c advice.detachedHead=false checkout -q "$COMMIT"
    touch "$KEEP/.checked-out"
else
    echo "==> Reusing the source in $SRC"
fi
FULL=$(git -C "$SRC" rev-parse HEAD)
DATE=$(git -C "$SRC" show -s --format=%cd --date=format:%Y.%m.%d HEAD)
[[ "$VERSION" == "$DATE-${FULL:0:7}" ]] \
    || { echo "error: $COMMIT is $DATE-${FULL:0:7}, not $VERSION" >&2; exit 1; }

echo "==> Installing rustup (antt's rust-toolchain.toml picks the toolchain)"
export RUSTUP_HOME="$KEEP/rustup" CARGO_HOME="$KEEP/cargo"
cb_fetch https://sh.rustup.rs "$WORK/rustup-init.sh"
sh "$WORK/rustup-init.sh" -y -q --profile minimal --default-toolchain none --no-modify-path >/dev/null
export PATH="$CARGO_HOME/bin:$PATH"
(cd "$SRC/antt" && rustup target add x86_64-unknown-linux-musl)
RUSTC=$(cd "$SRC/antt" && rustc --version)

if [[ -f "$KEEP/.bootstrapped" ]]; then
    echo "==> Reusing the compiler that an earlier run bootstrapped"
    minutes=$(cat "$KEEP/.bootstrapped")
else
    echo "==> ./bootstrap.sh (hours; a healthy run can be silent for an hour). Log: $log"
    start=$(date +%s)
    (cd "$SRC/rattle" && ./bootstrap.sh) > "$log" 2>&1 || { tail -80 "$log"; exit 1; }
    minutes=$(( ($(date +%s) - start) / 60 ))
fi
grep -q '^Stages 4 and 5 are equal' "$log" || { tail -40 "$log"; echo "error: the bootstrap did not reach a fixed point" >&2; exit 1; }
compiler="$SRC/rattle/build/rattle"
HASH=$(sha256sum "$compiler" | awk '{print $1}')
# The bootstrap prints the compiler's hash last; it must be this file's.
grep -qx "$HASH  build/rattle" "$log" || { echo "error: build/rattle is not the file the bootstrap hashed" >&2; exit 1; }
echo "$minutes" > "$KEEP/.bootstrapped"
echo "   built in $minutes minutes; sha256 $HASH"

echo "==> Testing"
file "$compiler" | grep -qE 'statically linked|static-pie linked' \
    || { file "$compiler"; echo "error: the compiler is not statically linked" >&2; exit 1; }
# With no step, the compiler prints its usage and exits 2.
status=0; "$compiler" > "$WORK/usage.txt" 2>&1 || status=$?
grep -q '^usage: rattle STEP' "$WORK/usage.txt" \
    || { cat "$WORK/usage.txt"; echo "error: the compiler did not print its usage (exit $status)" >&2; exit 1; }
echo "   the compiler runs"

echo "==> Packaging the source tree with the compiler"
# Everything but .git, AnTT's Mathlib port (393 MB, which nothing here builds) and the
# bootstrap's stages (7 GB) — of build/, only the compiler.
tar -C "$SRC" -cf - --exclude=./.git --exclude=./antt/mathlib --exclude=./rattle/build . \
    | tar -C "$PKG_DIR" -xf -
install -D -m 755 "$compiler" "$PKG_DIR/rattle/build/rattle"
echo "$HASH  build/rattle" > "$PKG_DIR/rattle/build/rattle.sha256"
# The links under rattle/antt/ point at ../../antt/; they must resolve in the package too.
for link in "$PKG_DIR"/rattle/antt/*; do
    [[ ! -L "$link" || -e "$link" ]] || { echo "error: $link points nowhere" >&2; exit 1; }
done

{
    echo "source:       https://github.com/anthropics/rattle at $FULL"
    echo "compiler:     rattle/build/rattle, sha256 $HASH (printed by ./bootstrap.sh)"
    echo "bootstrap:    $minutes minutes on $(nproc) CPUs, ${mem_gib} GiB; stages 4 and 5 equal"
    echo "rust:         $RUSTC"
} >> "$BUILD_NOTES"

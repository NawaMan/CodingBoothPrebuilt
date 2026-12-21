#!/usr/bin/env bash
# AnTT at one commit of anthropics/rattle, built as its README says
# (`cargo build --release -p antt -p antt-core`, with the Rust nightly that antt's
# rust-toolchain.toml pins), then made to check a proof and to refuse a wrong one.
# Called by ../../build.sh.
set -euo pipefail
source "$ROOT/lib/common.sh"

# A C compiler builds mimalloc; git fetches the source.
cb_apt build-essential git

COMMIT="${VERSION##*-}"
[[ "$COMMIT" =~ ^[0-9a-f]{7,40}$ ]] || { echo "error: '$VERSION' names no commit" >&2; exit 1; }

SRC="$WORK/rattle"
echo "==> Fetching anthropics/rattle at $COMMIT (antt/ and skills/ only; no Mathlib)"
git clone -q --filter=blob:none --no-checkout https://github.com/anthropics/rattle "$SRC"
git -C "$SRC" sparse-checkout set --no-cone '/antt/' '!/antt/mathlib/' '/skills/antt/'
git -C "$SRC" -c advice.detachedHead=false checkout -q "$COMMIT"
FULL=$(git -C "$SRC" rev-parse HEAD)
DATE=$(git -C "$SRC" show -s --format=%cd --date=format:%Y.%m.%d HEAD)
[[ "$VERSION" == "$DATE-${FULL:0:7}" ]] \
    || { echo "error: $COMMIT is $DATE-${FULL:0:7}, not $VERSION" >&2; exit 1; }
ANTT="$SRC/antt"

echo "==> Installing rustup (antt's rust-toolchain.toml picks the toolchain)"
export RUSTUP_HOME="$WORK/rustup" CARGO_HOME="$WORK/cargo"
cb_fetch https://sh.rustup.rs "$WORK/rustup-init.sh"
sh "$WORK/rustup-init.sh" -y -q --profile minimal --default-toolchain none --no-modify-path >/dev/null
export PATH="$CARGO_HOME/bin:$PATH"

log="$WORK/build.log"
echo "==> cargo build --release -p antt -p antt-core (about 15 minutes, 9 GiB)"
(cd "$ANTT" && cargo build --locked --release -p antt -p antt-core) > "$log" 2>&1 \
    || { tail -80 "$log"; exit 1; }
RUSTC=$(cd "$ANTT" && rustc --version)

mkdir -p "$PKG_DIR/bin"
for bin in antt antt-core; do
    cp "$ANTT/target/release/$bin" "$PKG_DIR/bin/"
    strip "$PKG_DIR/bin/$bin"
    missing="$(ldd "$PKG_DIR/bin/$bin" | grep 'not found' || true)"
    [[ -z "$missing" ]] || { echo "error: $bin is missing shared libraries: $missing" >&2; exit 1; }
done
# lib/ links into third_party/: copy what the links point at, as antt's README says.
cp -rL "$ANTT/lib" "$PKG_DIR/lib"
cp -rL "$ANTT/docs" "$PKG_DIR/docs"
cp -rL "$ANTT/editors" "$PKG_DIR/editors"
mkdir -p "$PKG_DIR/skills"
cp -rL "$SRC/skills/antt" "$PKG_DIR/skills/antt"
cp "$ANTT/LICENSE" "$ANTT/NOTICE.md" "$ANTT/README.md" "$PKG_DIR/"

echo "==> Testing"
# The packaged checker, with the packaged library, away from the source tree.
mv "$ANTT" "$SRC/antt-moved"
smoke="$WORK/smoke"
mkdir -p "$smoke/src"
printf '{"name": "smoke", "mounts": {"std": "%s"}}\n' "$PKG_DIR/lib" > "$smoke/antt-project.json"
cat > "$smoke/src/Lib.antt" <<'ANTT'
from std.Nat use add_left_comm, zero, ℕ, ◌+◌
from std.Path use refl, ◌≡◌

infixr 5 ◌∷◌
data Bag : Type 0 where
  [] : Bag
  ◌∷◌ : ℕ → Bag → Bag
  swap : (x y : ℕ) (xs : Bag) → x ∷ y ∷ xs ≡ y ∷ x ∷ xs

sum : Bag → ℕ
sum [] = zero
sum (x ∷ xs) = x + sum xs
sum (swap x y xs i) = add_left_comm x y (sum xs) i

total : sum (7 ∷ 8 ∷ 9 ∷ []) ≡ 24
unfolding sum
total = refl
ANTT
export ANTT_CACHE_DIR="$WORK/antt-cache"
(cd "$smoke" && "$PKG_DIR/bin/antt" check src) \
    || { echo "error: antt refused a correct proof" >&2; exit 1; }
echo "   antt checked a proof over the packaged std"
"$PKG_DIR/bin/antt-core" --show smoke.total "$ANTT_CACHE_DIR" > "$WORK/core.txt" 2>&1 \
    || { cat "$WORK/core.txt"; echo "error: antt-core did not recheck smoke.total" >&2; exit 1; }
echo "   antt-core rechecked it with the slow kernel"
sed -i 's/≡ 24/≡ 25/' "$smoke/src/Lib.antt"
status=0; (cd "$smoke" && "$PKG_DIR/bin/antt" check --no-cache src) > "$WORK/wrong.txt" 2>&1 || status=$?
[[ $status == 1 ]] || { cat "$WORK/wrong.txt"; echo "error: a wrong proof gave exit $status, not 1" >&2; exit 1; }
echo "   antt refused a wrong proof (exit 1)"
echo "smoke tests passed"

{
    echo "source:       https://github.com/anthropics/rattle at $FULL (antt/)"
    echo "compiler:     $RUSTC"
} >> "$BUILD_NOTES"

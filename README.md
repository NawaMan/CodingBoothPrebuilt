# CodingBoothPrebuilt

Prebuilt binaries and web bundles for [CodingBooth](https://github.com/NawaMan/CodingBooth) setups
that would otherwise compile from source while a booth image builds. Each one is built in
GitHub Actions, natively on x86_64 and arm64 runners, inside the Ubuntu version CodingBooth's
base image uses, then smoke-tested and published as a GitHub Release asset — except `rattle` and
`antt`, which are built the same way on the maintainer's machine, because Rattle's bootstrap needs
32 GiB of memory for hours: see [Built locally](#built-locally).

Bash 3.2 lives in its own repo, [Bash32Ubuntu](https://github.com/NawaMan/Bash32Ubuntu), because
it is useful outside CodingBooth too.

## Tools

| Tool | What it is | Builds | Asset layout |
|---|---|---|---|
| `antt` | AnTT, the proof assistant of Anthropic's Rattle (anthropics/rattle, `antt/`); upstream publishes no releases or tags, so the version is `<commit date>-<short commit>`; x86_64 only (`ARCHES`), as upstream tests it; built locally with `rattle` of the same commit (`BUILD_ON=local`) | per Ubuntu + arch | `bin/antt`, `bin/antt-core`, `lib/` (the standard library, links resolved), `docs/`, `editors/`, `skills/antt/`; a project mounts `<folder>/lib` in its `antt-project.json` |
| `bash` | GNU Bash 5.x releases beside the image's own shell (3.2 is in Bash32Ubuntu); version is the tarball's, `5.2.37` or `5.3`; upstream ships source only | per Ubuntu + arch | the installed prefix (`bin/bash`, `lib/`, `include/`, `share/`), built at `/opt/bash/bash-<version>` |
| `bat` | bat, from crates.io with `cargo install --locked` and its default features | per Ubuntu + arch | `bin/bat` plus the crate's licence files |
| `dlv` | Delve, the Go debugger, installed in every Go booth, built with cgo off; upstream publishes no Linux binaries | per Ubuntu + arch | `bin/dlv` |
| `elm` | Elm compiler 0.19.1, built with GHC 9.2.8 (`ghc-9.2.patch`); upstream ships 0.19.1 for linux x86_64 only (0.19.2 on ships both CPUs) | per Ubuntu + arch | `elm` |
| `evcxr_jupyter` | Rust Jupyter kernel (upstream ships no linux arm64) | per Ubuntu + arch | `bin/evcxr_jupyter` |
| `excalidraw` | Excalidraw self-hosted app, static web files | once, any arch | contents of `excalidraw-app/build/` |
| `fd-find` | fd (crate `fd-find`), from crates.io with `cargo install --locked` | per Ubuntu + arch | `bin/fd` plus the crate's licence files |
| `ghc` | GHC as ghcup installs it (whose own install step takes 6-7 minutes in a Docker build) | per Ubuntu + arch | ghcup's `.ghcup/ghc/<version>/` (`bin/`, `lib/`, `share/`), built at `/opt/ghc/ghc-<version>` |
| `gnupg` | GnuPG 2.5 (gpg, gpg-agent, gpgsm, dirmngr, keyboxd, ...), from the release tarball checked against the GnuPG release keys; upstream ships source only | per Ubuntu + arch | an installed `/usr/local` tree (`bin/`, `sbin/`, `libexec/`, `share/`) plus `RUNTIME-DEPS.txt` and `COPYING` |
| `goimports` | goimports from `golang.org/x/tools`, which GoNB runs on every cell, built with cgo off; version is the x/tools tag (`0.53.0`); upstream publishes source only | per Ubuntu + arch | `bin/goimports` |
| `golangci-lint` | Go linter runner, 2.x only (1.x cannot load packages built by current Go), built with cgo off from the `/v2` module | per Ubuntu + arch | `bin/golangci-lint` |
| `gonb` | GoNB, the Go Jupyter kernel, built with cgo off; upstream publishes source only | per Ubuntu + arch | `bin/gonb` |
| `goose-lang` | Goose language compiler (aardappel/goose) with its packages, stdlib and TinyCC runtime; upstream ships linux x64 only | per Ubuntu + arch | upstream's `goose-v<version>-linux-x64.tar.gz` tree (`goose`, `stdlib/`, `tcclib/`, `docs/`, `samples/`, ...) |
| `gopls` | Go language server, which CodingBooth's go template installs in every Go booth, built with cgo off; version is the `golang.org/x/tools/gopls` module tag; upstream publishes source only | per Ubuntu + arch | `bin/gopls` |
| `heidisql` | HeidiSQL SQL client, its Qt6 Linux build, with the `libQt6Pas` it needs; upstream ships a .deb for amd64 only | per Ubuntu + arch | upstream's `build-qt6-v<version>.tgz` tree (`heidisql`, `locale/`, `*.ini`, `heidisql.png`) plus `lib/libQt6Pas.so.6` |
| `hey` | HTTP load generator, built with cgo off; upstream ships an amd64 binary only | per Ubuntu + arch | `bin/hey` |
| `hlint` | Haskell linter; upstream ships x86_64 only | per Ubuntu + arch | `hlint` plus `data/`, like upstream's release |
| `hls` | Haskell Language Server, for one exact GHC; version is `<hls>-ghc<ghc>` (ghcup's arm64 builds don't match ghcup's GHC) | per Ubuntu + arch | upstream's installed bindist, as in ghcup's `.ghcup/hls/<hls>/`: `bin/haskell-language-server-<ghc>`, `bin/haskell-language-server-wrapper`, `lib/haskell-language-server-<hls>/` |
| `ihaskell` | Haskell Jupyter kernel, for one exact GHC; version is `<ihaskell>-ghc<ghc>` | per Ubuntu + arch | `bin/ihaskell` plus its data files under `store/`; extract to `/opt/ihaskell/ihaskell-<version>` |
| `make` | GNU Make at a pinned release, for a booth that names one instead of Ubuntu's package; upstream ships source only | per Ubuntu + arch | the installed prefix (`bin/make`, `include/`, `share/`), built at `/opt/make/make-<version>` |
| `nim` | Nim compiler with nimble, atlas, nimsuggest, nimgrep, nimpretty; nim-lang.org ships x86_64 only | per Ubuntu + arch | upstream's `nim-<version>-linux_x64.tar.xz` tree (`bin/`, `lib/`, `config/`, `pkgs/`, `doc/`) |
| `ocaml` | OCaml compiler, Dune, UTop and OCamlFormat; version is `<compiler>-tools<revision>` | per Ubuntu + arch | complete opam environment; extract to `/opt/ocaml/ocaml-<version>` |
| `ormolu` | Haskell formatter; upstream ships x86_64 only | per Ubuntu + arch | `ormolu` |
| `protoc-gen-go` | protoc plugin generating Go message code, built with cgo off; version is the `google.golang.org/protobuf` tag | per Ubuntu + arch | `bin/protoc-gen-go` |
| `protoc-gen-go-grpc` | protoc plugin generating Go gRPC service code, built with cgo off; version is its own module's tag (`cmd/protoc-gen-go-grpc/v<version>`) | per Ubuntu + arch | `bin/protoc-gen-go-grpc` |
| `protoc-gen-prost` | protoc plugin generating Prost! message code; upstream publishes the crate only | per Ubuntu + arch | `bin/protoc-gen-prost` |
| `protoc-gen-tonic` | protoc plugin generating Tonic gRPC service code; upstream publishes the crate only | per Ubuntu + arch | `bin/protoc-gen-tonic` |
| `rattle` | Rattle's compiler (anthropics/rattle), from its self-hosting `./bootstrap.sh` (4-6 hours on 12 cores, 32 GiB), with the source tree a project builds against; upstream publishes no compiler, releases or tags, so the version is `<commit date>-<short commit>`; x86_64 only; built locally (`BUILD_ON=local`) | per Ubuntu + arch | the upstream tree without `.git` and `antt/mathlib`: `rattle/` (the compiler at `rattle/build/rattle`, its bootstrap-printed sha256 in `rattle/build/rattle.sha256`), `antt/`, `x86-model/`, `skills/`; a Bazel project uses `local_path_override(module_name = "rattle", path = "<folder>/rattle")` |
| `ripgrep` | ripgrep (`rg`), from crates.io with `cargo install --locked` | per Ubuntu + arch | `bin/rg` plus the crate's licence files |
| `scratch-gui` | Scratch 3 editor, static web files (upstream archived at 5.3.0; AGPL-3.0) | once, any arch | contents of `build/`, plus `LICENSE` and `SOURCE.txt` |
| `sqls` | SQL language server; upstream ships linux amd64 only | per Ubuntu + arch | `sqls`, like upstream's release |
| `wails3` | Wails v3 CLI, built with cgo off; upstream publishes no Linux binaries | per Ubuntu + arch | `bin/wails3` |

Every tarball unpacks to a single folder named after the asset, holding the files above plus
`BUILD-INFO.txt` (source, compiler or Node version, build time). Each `.tar.gz` has a matching
`.sha256`.

## Releases and asset names

One release per tool version, tagged `<tool>-<version>`, e.g. `evcxr_jupyter-0.22.0`.

| Kind | Asset |
|---|---|
| per Ubuntu + arch | `<tool>-<version>-ubuntu<ver>-<x86_64\|arm64>.tar.gz` |
| any arch | `<tool>-<version>.tar.gz` |

## Using

```sh
base=https://github.com/NawaMan/CodingBoothPrebuilt/releases/download/evcxr_jupyter-0.22.0
asset=evcxr_jupyter-0.22.0-ubuntu26.04-x86_64.tar.gz
curl -fsSLO "$base/$asset" -O "$base/$asset.sha256"
sha256sum -c "$asset.sha256"
mkdir -p /opt/evcxr
tar -xzf "$asset" -C /opt/evcxr --strip-components=1
```

`ihaskell` is the exception to "extract anywhere": its data files are found through paths
fixed at build time, so it must land in `/opt/ihaskell/ihaskell-<version>`. It needs the GHC
named in its version (installed by ghcup) and is registered with
`ihaskell install --ghclib "$(ghc --print-libdir)"`.

`ghc` unpacks anywhere, with one fix-up: the wrapper scripts in `bin/` name the build prefix,
so rewrite `/opt/ghc/ghc-<version>` in them to the new folder. Unpacked into a ghcup tree's
`.ghcup/ghc/<version>`, ghcup lists it as installed and `ghcup set ghc <version>` works.

`heidisql` brings its own `libQt6Pas` but uses Ubuntu's Qt6: install `libqt6widgets6`,
`libqt6printsupport6` and `qt6-qpa-plugins`. It finds database client libraries through
`ldconfig`, so install the ones its sessions use (`libmariadb3`, `libpq5`, `libsqlite3-0`,
`libsybdb5`, `libfbclient2`). It builds with the Lazarus release in `tools/heidisql/tool.conf`, which
must match the patches upstream keeps in `extra/lazarus-patches/<version>`. When upstream
moves to a new Lazarus, the build fails until that setting is bumped.

`gnupg` runs only from `/usr/local`: it is built with `--prefix=/usr/local --sysconfdir=/etc
--localstatedir=/var`. Copy `bin/`, `sbin/`, `libexec/` and `share/` there and install the Ubuntu
packages listed in `RUNTIME-DEPS.txt` (Ubuntu's own `gnupg` already pulls in most of them).
`BUILD-INFO.txt` names the release key whose signature the tarball carried. Upstream fixes a
release lacks are patched in, as Homebrew does (2.5.24: [T8469](https://dev.gnupg.org/T8469), a
secret key imported without a passphrase could not decrypt); `BUILD-INFO.txt` lists the commits.

`make` and `bash` are built with `--prefix=/opt/make/make-<version>` and
`--prefix=/opt/bash/bash-<version>`; unpack them there, where CodingBooth's setups put a source
build too. Both run from another folder, but look for their message catalogs (and bash for its
loadable builtins) under that prefix. `make` links only libc, `bash` libc and `libtinfo6`, which
every Ubuntu image has. The weekly run builds `make` 4.3 and the newest release, and the newest tarball of each
`bash` series from 5.2 on.

The Go and Rust command-line tools above (`gopls` through `bat`) are what CodingBooth's
`go--install.sh` and `cargo--install.sh` would otherwise compile for the catalog's own
`install go ...` / `install cargo ...` lines. Those helpers resolve the version the package
manager would pick (`@latest` through the Go module proxy, crates.io's newest stable), take
this asset when it is published, and compile only when it is not. `gopls`, `dlv` and
`golangci-lint` drive the booth's own `go` at run time; none is bundled.

`gonb` needs, at run time, the booth's own `go` and `goimports` on PATH; neither is bundled
(`goimports` is its own asset). `wails3` scaffolds and builds apps with the booth's `go` and
WebKitGTK headers, which it does not bring.
`protoc-gen-tonic` inserts its code into the files `protoc-gen-prost` writes, so the two run
together (`--prost_out=... --tonic_out=...`).

`hls` goes into a ghcup tree too: unpack each GHC's asset of one HLS into the same
`.ghcup/hls/<hls>/`, then `ghcup set hls <hls>`. Each server is built against ghcup's
binary distribution of its GHC (what the `ghc` tool ships), and runs only on that GHC.

`ocaml` bundles a compiler and a pinned tool set, e.g. `5.5.1-tools1` (`tools1`: Dune 3.24.0,
UTop 2.17.0, OCamlFormat 0.29.0). `tools/ocaml/tool.conf` owns the tool pins; changing
these pins requires a new `toolsN` revision, so published bundles keep their identity.
The weekly run pairs each tracked OCaml release with the current pins. If a new compiler is
outside a pinned tool's bounds, that build fails until the pins and `toolsN` are bumped.
The full opam root, compiler libraries, package state, licenses and `SWITCH-STATE.export`
are included. Source `env.sh` at its fixed prefix; the export file records the build
and is not a substitute for the binary archive.

The build uses one compile job from compiler creation onward. CI then extracts the
archive in a fresh Ubuntu container and, as a non-root user, compiles bytecode and native
programs, builds with Dune, runs UTop, formats with OCamlFormat, and installs a local opam
package. A failed verification prevents that archive from being published. CodingBooth's
OCaml setup requires a published archive: it never starts a source build automatically.
To build a version on CI, dispatch `tools=ocaml`, `versions=5.5.1-tools1`,
`architectures=both`, `ubuntu=26.04`. Additional project packages may still compile locally.

For the other tools, a setup should fall back to building from source when the asset for its version, Ubuntu or
architecture is not published (a 404).

## Building

Everything is built by GitHub Actions: **Actions → Build prebuilt tools → Run workflow**.

| Input | Default | Meaning |
|---|---|---|
| `tools` | `all` | Folder names under `tools/`, space or comma separated |
| `versions` | `latest` | Versions to build, `latest`, or `tracked` (every version a tool tracks, below); explicit versions need a single tool |
| `architectures` | `both` | `both`, `x86_64` or `arm64` (arch-independent tools always build once) |
| `ubuntu` | `codingbooth` | `codingbooth` reads `UBUNTU_VERSION` from CodingBooth's base Dockerfile; or `26.04` / `24.04` / `22.04` |
| `publish` | `true` | Upload to the release `<tool>-<version>` |
| `force` | `false` | Rebuild and overwrite assets that are already published |

The workflow is idempotent: a combination whose asset is already in the release is skipped,
and the run summary lists what was built and what was skipped. When one build fails, the ones
that succeeded are still published and the run is marked failed.

**New upstream versions.** A scheduled run every Monday builds every tracked version of every
tool (`versions=tracked`), so a new release in any tracked line is prebuilt within a week and
everything already published is skipped. If a version lookup fails, the run is marked failed.
What each tool tracks comes from upstream, not from a list kept here:

| Tool | Tracked versions |
|---|---|
| `ghc` | newest patch of each series from `TRACK_FROM` (9.2) on, from ghcup's metadata |
| `ihaskell` | newest IHaskell, paired with each tracked GHC from `TRACK_FROM_GHC` (9.4) on that its cabal file's `ghc` bound allows |
| `ocaml` | newest patch of each series from `TRACK_FROM` (5.2) on, plus `TRACK_ALSO` (4.14), with the current `toolsN` |
| `nim` | newest patch of each series from `TRACK_FROM` (2.0) on, plus `TRACK_ALSO` (1.6), from the `nim-lang/Nim` tags that have a nim-lang.org source tarball |
| `goose-lang` | the newest `TRACK_LATEST` (3) releases |
| `elm` | 0.19.1 only (`tracked.sh`): later releases have official binaries for both CPUs |
| `evcxr_jupyter` | the newest release, plus `TRACK_ALSO` (0.22.0, the default of CodingBooth's `rust-nb-kernel`) |
| `make` | the newest release, plus `TRACK_ALSO` (4.3, the other release CodingBooth's make template suggests) |
| `hls` | ghcup's recommended and latest HLS, each paired with every tracked GHC of a series its cabal file's `tested-with` names |
| `hlint`, `ormolu` | the versions in each Stackage LTS from `STACKAGE_FROM_LTS` (21) on and in nightly, plus upstream's latest; each builds with its snapshot's GHC |
| others | the newest upstream release (`latest.sh`) |

The settings named are in each tool's `tool.conf`. Versions that drop out of tracking stay
published. Dependabot keeps the
workflow's GitHub Actions current. Bumping the version CodingBooth pins is still a separate,
deliberate change in CodingBooth.

**Every CodingBooth default is tracked.** A setup's default version — its pinned default, its
template's default, or the "latest" it resolves — must be built here for x86_64 and arm64 (or
as an `any` asset) and must stay in its tool's tracked versions, so the Monday run keeps it
built. A default that upstream tracking would drop goes in `TRACK_ALSO` (`tool.conf`, with a
`tracked.sh` that prints it). The fallback compile in CodingBooth is for versions a user names,
never for a default. CodingBooth's `AGENTS.md` (*Default versions are prebuilt*) is the other
half of this rule.

### Locally

`build.sh` expects to run as root in a throwaway Ubuntu container:

```sh
docker run --rm -v "$PWD:/src" -w /src ubuntu:26.04 ./build.sh evcxr_jupyter 0.22.0 dist   # root-owned output in ./dist
./latest.sh evcxr_jupyter             # on the host; needs curl and jq
./latest.sh --tracked ghc             # every version the weekly run keeps published
```

### Built locally

A tool whose `tool.conf` says `BUILD_ON=local` is too big for GitHub's standard runners (4 CPUs,
16 GB, 6 hours): today `rattle`, whose bootstrap needs 32 GiB for hours, and `antt`, which is built
with it so that CodingBooth's `latest` of the two are of one commit (the compiler contains the AnTT
it was built with). The workflow lists such a tool in its summary and leaves it to
`local/weekly.sh`, which runs on the maintainer's machine every Monday:

1. Looks up each local tool's `latest.sh` and skips versions already published.
2. Builds the rest with this repo's `build.sh` in an `ubuntu:<CodingBooth's>` container (memory
   capped at 48g), as the workflow would.
3. Runs each tool's `verify.sh` in a new container: for `rattle`, an ordinary user proves, builds
   and runs upstream's `tests/outside` against the unpacked asset.
4. Publishes only when every tool built and verified, so `antt` and `rattle` go out together.

It runs what is on `origin/main`, from a clone of its own, never a working checkout. The token it
publishes with never needs typing: `local/install.sh key` makes a GPG key with no passphrase in a
GnuPG home of its own, the token is exported from [Folio](https://github.com/NawaMan/EnvFolio)
locked to that key (`folio export --secrets --to <key>`), and the systemd user unit that
`local/install.sh timer` writes opens it with `folio exec --from <export>`. Use a fine-grained
token for this repository only (Contents: read and write), since whoever can read the job's
folder can publish with it.

```sh
local/weekly.sh --dry-run             # what it would build; no token needed
local/install.sh key                  # once: the job's key, then the Folio steps it prints
local/install.sh timer                # once: the clone, the units, the weekly timer
local/install.sh status               # the timer, the last run, the key and the export
journalctl --user -u cb-prebuilt-weekly -f
```

## Adding a tool

Create `tools/<tool>/` with three files:

- **`tool.conf`**: sets `ARCH_MODE` (`native` for one build per Ubuntu + arch, `any` for one
  build that runs anywhere) and `UPSTREAM` (a URL), plus any settings of the tool's own.
- **`build.sh`**: runs as root in the container with `ROOT`, `TOOL`, `VERSION`, `ARCH`, `DISTRO`,
  `WORK`, `PKG_DIR` and `BUILD_NOTES` set. It installs what it needs (`cb_apt`, `cb_install_node`
  from `lib/common.sh`), builds, **smoke-tests**, and copies the files to ship into `$PKG_DIR`.
  Lines appended to `$BUILD_NOTES` end up in `BUILD-INFO.txt`. Ship the upstream license.
- **`latest.sh`**: prints the newest upstream version. It runs on the host.

An optional **`tracked.sh`** prints every version worth keeping published, one per line,
for `versions=tracked` and the weekly run; without it a tool tracks `latest.sh`.

A native tool builds both CPUs even where upstream ships one, so a setup downloads every
native tool from here on either. `ARCHES="arm64"` in `tool.conf` narrows it to the listed
ones; no tool does.

## Notes

- arm64 builds use GitHub's `ubuntu-*-arm` hosted runners, which are free for public repositories only.
- `scratch-gui` is AGPL-3.0-only. Its bundle ships the license and `SOURCE.txt`, which names the
  exact upstream tag and commit it was built from.

An optional **`verify.sh <archive>`** runs in a fresh Ubuntu container after packaging.
It installs runtime prerequisites, verifies the checksum and extracted environment, and
exits nonzero on failure. Only archives with a successful verification marker are published
for tools that provide this hook.

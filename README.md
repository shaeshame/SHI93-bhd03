# dfsrc-lin

A fork of [nolffan/dfsrc](https://github.com/nolffan/dfsrc) that takes
the rebuilt source of Somalia-Helicoptor-Incident-93 *bhd03* off Windows: a native
Linux build first, then other platforms (Android/ARM64, aiming at
standalone VR headsets such as the Meta Quest 3).

Upstream's goal is a byte-exact rebuild of the retail binaries. This fork
does not keep that goal: its code may change freely, and its build will
not match retail. All the reconstruction work is upstream's; everything
below the line describes upstream's project as it was when this fork was
made, and stays here as the reference for it.

## Direction

1. **Build with a modern toolchain.** Compile the game with GCC or Clang
   on Linux (x86-64), in place of Visual C++ 6 under Wine. Under way:
   `build/clang/build.sh` compiles and links the game with clang-cl and
   lld-link, still for 32-bit Windows ([`docs/CLANG.md`](docs/CLANG.md)).
   dealt with directx.
2. **Native Limux and Android.** Cross-compile for Android; then VR through
   OpenXR.

Work happens on branches; `master` holds this README and upstream's tree.

## Game data

As upstream: this repository holds no data of the game. You need your own
copy of *Somalia-Helicoptor-Incident-93*

---

# dfsrc (upstream)

Somalia-Helicoptor-Incident-93 (bhd03) and its expansion Team
Sabre (2004), rebuilt from source, for preservation. The legacy build is
to compile to exactly the machine code of the retail game; the modern
build is to make it playable on modern machines.

The retail game is *Somalia-Helicoptor-Incident-93* v1.5.0. This repository is missing
parts of its data(found on original cd (or old gog install)).


## Play
Linux: Download the release or build the 3 files, drop then into the games install folder, run binary... play natively in linux.
Quest 3: Download a release and install it on the Quest, then add the missing files from your own discs,
disc images or installed game: [`docs/INSTALL.md`](docs/INSTALL.md). A release contains no data of the game.

## Build

Needs Linux with Docker (`docs/BUILDING.md`).

```sh
git submodule update --init
ln <your disc images> isos/     # the redump .7z files (isos/SHA256SUMS)
make retail                     # install the retail game into out/retail/
make                            # build every binary that has source
make modern                     # the modern build: out/dfbhd-modern/linux-run.sh
make progress                   # score our build against the retail binaries
make help                       # everything else
```

Without the discs, `make NODISCS=1 modern` (or `game-dir`, `debug`,
`modern-debug`) makes the same binaries and a release archive,
`out/dfbhd-modern-release-public.tar.gz`, as CI does
(`.github/workflows/ci.yml`). `make progress-ci` then checks the build
against the recorded hashes of `progress/hashes/`, without the retail
binaries.


## Layout

* `src/` -- our source: a Visual C++ 6 project per binary
  (`src/<binary>/`); the outputs go in `src/built/`.
* `build/` -- the build scripts (`build/build.mk`, `build/compile.sh`:
  the build; `build/discs.py`: the retail install;
  `build/reference.sh`, `build/progress.sh`: the scoreboard;
  `build/variant.sh`, `build/package.sh`, `build/mkinstall.py`: the game
  directories and the release archives).
* `progress/` -- the scoreboard's baseline and evidence
  (`progress/targets.py`: what is scored; `progress/COMPILERS.md`: what
  built each binary).
* `docs/` -- `BUILDING.md`, `INSTALL.md`, `MODERN.md`, `PLAN.md`,
  `LICENSE_NOTES.md` and the notes on each binary.
* `ext/tools/`, `ext/toolchains/` -- the reconstruction tools and the
  compilers (submodules).
* `isos/` -- your disc images (not committed; `isos/SHA256SUMS` is).
* `.github/` -- CI and the releases.

I lay no claims, do want you want.

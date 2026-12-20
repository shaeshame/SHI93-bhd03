# Building

This file tells what the build needs and what `make retail` does.

## What you need

* **Linux with Docker.** Each step runs in a container (`docker/Dockerfile`).
  The host needs nothing else.
* **The submodules**: `git submodule update --init`.
  * `ext/toolchains/`, the compilers (`progress/COMPILERS.md` tells which).
  * `ext/tools/`, the reconstruction tools.
* **Your own images of the two discs.** This repository does not supply
  them. Put them in `isos/` at the root of the checkout, or set
  `DFSRC_ISOS=<directory>` (make mounts that directory read-only in the
  container). The directory must hold the files, not symbolic links to
  files outside it: the container cannot follow those. A hard link is
  good and uses no more disk: `ln <image> isos/`.

  The images must be the redump dumps:

  * `Delta Force - Black Hawk Down (USA) (v1.5.0.5)`
  * `Delta Force - Black Hawk Down - Team Sabre (USA) (v1.5.0.5)`

  Each one can be:

  * the redump `.7z` (it is read in place; nothing is unpacked to the disk);
  * its `.bin` (2352-byte MODE1 sectors), with or without its `.cue`;
  * a `.iso` made from the `.bin` (2048-byte sectors).

  `isos/SHA256SUMS` gives the SHA-256 of each of these files. `make retail`
  hashes each image that it uses and stops if the image is not in that
  list. `DFSRC_IMAGE_CHECK=0` accepts a different image; then the install
  is correct only if each installed file is correct, which is always
  checked. To check your files yourself:

  ```sh
  cd isos && sha256sum -c --ignore-missing SHA256SUMS
  ```

* **About 6 GB of disk**: 2.6 GB for the docker image, 1.3 GB for the two
  `.7z` files in `isos/` (none if they are hard links), 1.3 GB for the
  installed game in `out/retail/`, and 0.6 GB for the Wine prefix.

## `make retail`

`make retail` installs the retail game into `out/retail/dfbhd-ts-usa/`.
It does this one time; later runs only check the files.

* `game/` is the game directory: *Black Hawk Down* as its setup installs
  it ("Large Install"), with *Team Sabre* installed over it.
* `modtools/` is the `MODTools` folder of the *Team Sabre* disc, as it
  is: the mod tools, their manuals and sample files. No setup installs it.
* `cd/DFBHD/` holds the three movies (`DFBHDi.bik`, `DFBHDm.bik`,
  `DFBHDo.bik`). The game plays them from the disc; no setup installs
  them.

`build/discs.py` does the install. It does not run the setups. It reads
the bytes of each file from the disc images, as `build/retail-files.txt`
gives them, and checks the size and SHA-256 of each file.
`build/retail-files.txt` holds no game data. `make retail-list` (`build/discs.py
scan`) writes it again from the discs: it reads the ISO 9660 file system
and the InstallShield headers (`data1.hdr`) of the two setups.

### What the setups install

| Disc | Setup type | Files |
|---|---|---|
| *Black Hawk Down* | "Large Install" | the "Program Executable Files" group (25 files, compressed in `data2.cab`) and the "Data" group (`dfbhdlc.exe`, on the disc) |
| *Team Sabre* | "Small Install" (its only one) | its "Program Executable Files" group (6 files, in `data2.cab`). Its `menumus.sbf`, `Startup.htm` and `UPDATE.WIZ` replace those of *Black Hawk Down* |

"Small Install" of *Black Hawk Down* is the same as "Large Install",
without `dfbhdlc.exe`.

### The movies on the disc

The disc directory gives a false size for each movie, approximately ten
times the real size. Thus the files overlap each other and the files after
them on the disc. The real size is in the Bink header. Each movie ends
where the next file on the disc starts. Both discs have the same three
movies.

## `make`: the build

`make` compiles and links each binary that has source into
`src/built/Release/<binary>/` (`build/compile.sh`, `build/build.mk`). Each
binary is a Visual C++ 6 project in a workspace of its own
(`src/<binary>/<binary>.dsw`, `.dsp`), written for this project with the
settings that the retail binary shows. `ext/tools/dsp2mk.py` reads the
projects and writes the make rules (`.build/`). Each project has its own
toolchain (`progress/COMPILERS.md`; `build/build.mk` sets it). The
compilers run under Wine in the build container, in the prefix `.wine/`.
They see `src/` as drive `S:` and `ext/toolchains/` as drive `T:`.

A rebuild does again only what changed: a source, a header that it
includes, or a command line (each output keeps its command in
`<output>.cmd`). `JOBS=<n>` sets the number of parallel jobs.

For one function at a time, `make shell` and `source build/env.sh` give
`run_cl`, `run_link`, `run_lib` and `run_rc` (`CL_REV=<rev>` selects
another toolchain), in the same environment as the build
(`ext/tools/guides/02_the_loop.md`).

## `build/try.sh`: one file at a time

To work on the functions of one source file of `dfbhd`, compile only
that file and compare it with the retail game:

```sh
build/try.sh polytrnmp.cpp mytag
```

The script compiles `src/dfbhd/polytrnmp.cpp` with the flags that the
build uses for that file. It writes the object to `out/try/mytag/` and
uses the Wine prefix `out/tools-wine-mytag`. It does not take the build
lock and does not change `src/built/`. Thus several people (or agents)
can use it at the same time. Use one tag for each person: each prefix is
about 580 MB.

The script prints the number of functions that are identical to the
retail game (relocations aside). For each other function that has a
`// 0xADDR` comment, it prints one line of `ext/tools/fndiff.py`. A run
takes a few seconds. To record a function, build and score the project
(`make`, then `make progress-update`).

For `dfbhdlc.exe`, write the file as `dfbhdlc/<file>`:

```sh
build/try.sh dfbhdlc/mnumain.cpp mytag
```

The script compiles `src/dfbhd/mnumain.cpp` with the flags of `dfbhd`
and `/D DFSRC_LC`, and compares it with `dfbhdlc.exe`. It writes the
object to `out/try/mytag-lc/`. It prints only the list of the functions
that are not identical.

`make link` links `dfbhd.exe` and then `dfbhdlc.exe`
(`build/link.sh dfbhd`, `build/link.sh dfbhdlc`).

The full build compiles the 186 objects of `dfbhd` in parallel (about
15 seconds on 16 processors), because `dfbhd.dsp` does not use `/YX`.

## `build/permfarm.py`: the permuter on all near functions

`ext/tools/permuter.py` changes the source of one function in many small
ways and compiles each form. It keeps the form whose code is nearest to
the retail game. The farm runs it on every near function of `dfbhd.exe`,
with no person or agent at the machine:

```sh
build/permfarm.py list           # out/permfarm/queue.tsv, smallest first
build/permfarm.py run --jobs 5 --workers 3 --time 480
build/permfarm.py report         # identical first
```

Each run uses about 580 MB in `/var/tmp/dfsrc-permfarm/<addr>/` while it
runs (set `DFSRC_PERMFARM` for another directory). The farm does not
change the source. For a function that it makes identical, apply
`best.diff`, check the file with `build/try.sh`, and record it. Do not
change the sources of `dfbhd` while the farm runs: it compiles them.

## The scoreboard

`make progress` scores our build against the retail binaries
(`progress/README.md`). It copies the binaries into `out/reference/` the
first time (`build/reference.sh`).

## The game directories and the release archives

`make modern` (also `debug`, `modern-debug`, and `game-dir` for the
release build) builds a variant and its game directory
`out/dfbhd-<variant>/` (`build/variant.sh`). The game directory has hard
links of the installed retail game, our `dfbhd.exe`, and `linux-run.sh`.
A modern variant also has the open-source Bink player and the FFmpeg
DLLs (`build/bink.sh`) and `SDL2.dll`.

`make NODISCS=1 <variant>` builds without the retail game, as CI does.
It does not need `isos/` or `out/retail/`. The compile and the link are
the same, thus the binaries are the same (but the time stamp in the PE
header). The game directory is
`out/dfbhd-<variant>-nodiscs/`: it has no data of the game, and it does
not play.

Each `NODISCS=1` build (and each build with `PACKAGE=1`) also writes the
public archive of the variant, `out/dfbhd-<legacy|modern>-<release|debug>-public.tar.gz`
(`build/package.sh`). The archive has only our files and the open-source
libraries, and the install scripts `linux-install.sh`,
`mac-install.command` and `windows-install.bat` (`build/mkinstall.py`,
`build/game-scripts/`). These copy the data of the game from the discs,
the disc images or an installed game of the player
(`docs/INSTALL.md`). They find the bytes of each file with
`build/retail-files.txt` (the `W` and `S` lines), and check the size and
the SHA-256 of each file. `build/package.sh` stops if a file of the
archive has the SHA-256 of a retail file.

When the build puts a new file of ours into the game directory, add it to
`OURS` in `build/package.sh`. Else the archive does not include it.

## CI

`.github/workflows/ci.yml` builds the four variants with `NODISCS=1`, runs
`make progress-ci` after the legacy release build, and keeps the four
public archives as artifacts. A push to `master` updates the pre-release
`nightly`; a tag `v*` makes a release. Both have the archives of the
modern build. The header of the workflow tells all of it.
`build/ci-submodules.sh` gets the submodules without their history, and
of `ext/toolchains` only the compilers that the build uses.

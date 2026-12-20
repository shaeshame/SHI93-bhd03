# What is whose

This repository and its release archives hold code and data of different
origins, under different terms. This file tells which is which. It is not
legal advice, and it grants nothing.

## In this repository

| Path | Origin | Terms |
|---|---|---|
| `src/` (but the paths below) | written for this project: a reconstruction of the retail binaries of *Delta Force: Black Hawk Down* (NovaLogic, 2003) and its tools, from their machine code, so that the source compiles back to them. `src/modern/` and the `DFSRC_MODERN` blocks are the fixes and features of the modern build | no licence is declared |
| `src/*/res/` (`dfbhd.ico`, `dfbhdmed.ico`, `df4oed.ico`, `TrnGen.ico`, `texttool.ico`, `wizard.bmp`, `anim107.avi` to `anim109.avi`) and the resource scripts (`*.rc`) | **NovaLogic**: the icons, bitmap, animations, dialogs and strings of the retail binaries, as their resources hold them. They are committed so that each build, also a build without the discs, compiles complete binaries. Our binaries, and thus the release archives, contain them | NovaLogic's: the game's end-user licence |
| `src/IBrowse/zlib/`, `src/IBrowse/libpng/` | **zlib** and **libpng**, which the retail `IBrowse.dll` links | the zlib licence; the libpng licence (`src/IBrowse/libpng/LICENSE`) |
| `build/`, `docker/`, `progress/`, `tools/`, `Makefile`, `.github/`, the documentation | written for this project | no licence is declared |
| `ext/tools` (submodule) | the reconstruction tools, written for this project and its sister projects | no licence is declared |
| `ext/toolchains` (submodule) | the compilers and SDKs of the retail build: Microsoft Visual C++ 5.0, 6.0, .NET 2002 and .NET 2003, the DirectX 8.1 SDK, the 3ds Max 5.1 SDK | their own licences (`ext/toolchains/README.md`) |

`build/retail-files.txt` and `isos/SHA256SUMS` hold no game data: only
the names, sizes, SHA-256 and places on the discs of the retail files.

## Not in this repository: the retail game

The build takes the game data from your own images of the two discs
(`make retail`, `docs/BUILDING.md`). None of it is in this repository, and
none of it is in a release archive:

| What | Origin |
|---|---|
| the game data: `resource.pff`, `localres.pff`, `EXP1.PFF`, `med.pff`, the music (`.sbf`), the movies (`.bik`), the text and other files | NovaLogic |
| the retail binaries: `dfbhd.exe` (ours replaces it), `dfbhdlc.exe`, `dfbhdmed.exe`, `IBrowse.dll`, `IBGL.dll`, `UPDATE.EXE`, `REVUPDAT.EXE`, `CMPRSSH1.DLL`, `pack.exe` | NovaLogic |
| `binkw32.dll` | Bink Video, RAD Game Tools (the legacy builds use it; the modern build has its own) |
| `APIClient.dll` | Ideazon (the client of the Zboard keyboard) |
| `MSVCRT.DLL` | Microsoft |

The install scripts of a release copy these files from your own copy of
the game into the game directory (`docs/INSTALL.md`).

## The release archives

A release archive (`build/package.sh`) holds only:

| File | Origin | Terms |
|---|---|---|
| `dfbhd.exe`, `dfbhd.map`, `dfbhd.pdb` (debug builds) | built from this repository (it contains the retail resources, above) | as `src/` |
| `linux-run.sh`, `linux-install.sh`, `mac-install.command`, `windows-install.bat`, `INSTALL.md`, `LICENSE_NOTES.md`, `SHA256SUMS` | written for this project | no licence is declared |
| `binkw32.dll` (modern builds) | our Bink player (`src/modern/binkw32/`), built with mingw-w64 by `build/bink.sh`. It links the FFmpeg DLLs dynamically. It is not the Bink library of RAD Game Tools | as `src/` |
| `avcodec-*.dll`, `avformat-*.dll`, `avutil-*.dll`, `swscale-*.dll`, `COPYING.LGPLv2.1`, `README-FFmpeg.txt` (modern builds) | **FFmpeg** 8.1.3, built by `build/bink.sh` from the official source release, with only the Bink demuxer and decoders, without the GPL and non-free parts | LGPL-2.1-or-later (`COPYING.LGPLv2.1`). `README-FFmpeg.txt` tells where the source is and how it was configured. You can replace the DLLs with your own build of the same FFmpeg version |
| `SDL2.dll`, `README-SDL.txt` (modern builds) | **SDL** 2.32.10, the official Windows x86 release (`build/variant.sh` checks its SHA-256) | the zlib licence (`README-SDL.txt`) |

No retail file is in a release archive. `build/package.sh` stops if a file
of the archive has the SHA-256 of a retail file (`build/retail-files.txt`).

## Not in this repository, used by the build

The docker image is made from Ubuntu 24.04 packages (Wine, Python,
binutils, mingw-w64, Xvfb, ImageMagick and others), each under its own
licence. `build/bink.sh` downloads the FFmpeg source and `build/variant.sh`
downloads SDL2, and both check the SHA-256 of the download.

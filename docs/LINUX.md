# Building and running on Linux

The native Linux build of Somalia-Helicoptor-Incident-93 (32-bit x86, like the
original). It runs and is playable with the game's data; it is new, so
please report what is wrong (the terminal's output, and SYSDUMP.TXT after a
crash).

## You need

* The game's data: an installed copy of Black Hawk Down (the retail or a
  digital edition, patched to 1.5 / Team Sabre). This project has none of it.
* A Vulkan driver and its 32-bit loader (Direct3D 8 runs on DXVK, on Vulkan).
* On Debian or Ubuntu, to build:

  ```sh
  sudo dpkg --add-architecture i386 && sudo apt update
  sudo apt install clang lld g++-multilib meson ninja-build glslang-tools \
      libsdl2-dev libsdl2-2.0-0:i386 libvulkan1:i386 libfontconfig1:i386 \
      mesa-vulkan-drivers:i386 \
      libavformat-dev libavcodec-dev libswscale-dev libavutil-dev \
      libavformat60:i386 libavcodec60:i386 libswscale7:i386
  ```

  `mesa-vulkan-drivers:i386` is Mesa's 32-bit Vulkan (AMD, Intel); with
  NVIDIA, its 32-bit driver instead. The FFmpeg packages are for the movies;
  their numbers change between releases (Ubuntu 24.04's are above).

## Build

`build/linux/check.sh --dxvk` tells what is missing, with the packages of
Debian/Ubuntu, Fedora and Arch (the build runs it first).

```sh
git clone --recursive -b linux-native https://github.com/shaeshame/dfsrc-lin
cd dfsrc-lin
build/linux/build.sh --dxvk
```

A clone with `--recursive` is best. A clone without it, or GitHub's "Download
ZIP", works too: the build fetches DXVK into `ext/dxvk` itself the first time
(it needs git and the network for that).

This gives `out/linux/`: `dfbhd`, `libdxvk_d3d8.so`, `libdxvk_d3d9.so.0` and
(with 32-bit FFmpeg) `libbinkw32.so`, the movie player.

## Run

Copy these files into the game's directory (beside `dfbhd.exe`), then:

```sh
cd "/path/to/Black Hawk Down"
./dfbhd
```

Or leave them where they are and point at the data:
`DFBHD_DIR="/path/to/Black Hawk Down" out/linux/dfbhd`. The game's file names
are matched without regard to case, so a copy from a Windows disk works as
it is.

Settings that can help:

| Variable | What it does |
|---|---|
| `DFBHD_DIR` | the game's directory (default: the program's own) |
| `DFSRC_D3D8` | another `libdxvk_d3d8.so` (or any Direct3D 8 library) to load |
| `DFSRC_FONT` | one `.ttf` for all of the game's fonts (default: fontconfig's match for the font named, Arial being Liberation Sans) |
| `DFSRC_NO_MESSAGEBOX=1` | message boxes go to the terminal only |
| `DXVK_HUD=fps` and DXVK's other variables | as for any DXVK game |

If it crashes, it prints a report and a backtrace in the terminal, and the
game writes its own crash file as on Windows: please send both.

Not there yet: the in-game browser and Zboard,
DirectPlay (multiplayer uses the game's own sockets), the video-test and
cinematic-editor dialogs.

## The 64-bit build (in progress)

The road to the Quest (docs/PORTING.md). It builds and starts, but has not
been played; expect crashes, and please send their output:

```sh
DFSRC_ARCH=x86_64 build/linux/build.sh --dxvk
```

This gives `out/linux-x86_64/` (the same files as above, 64-bit: they need
the 64-bit SDL2, Vulkan driver and FFmpeg, which most systems have).

## Tests

```sh
tests/win32/run.sh    # the Win32 layer and DirectInput (SDL, no display needed)
tests/d3dx8/run.sh    # D3DX: math, textures, the shader assembler
tests/d3d8/run.sh     # Direct3D 8 on DXVK, drawn by lavapipe in Xvfb (no GPU needed)
tests/bink/run.sh     # the movie player (needs the ffmpeg program to make a clip)
```

How the port is made: [PORTING.md](PORTING.md).

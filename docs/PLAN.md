# Plan

This file tells what there is to decompile, what we know about it, and
the order of the work.

## The release

*Delta Force: Black Hawk Down* (NovaLogic, 2003), USA, V1.5.0.11
(`VERSION.TXT`), with its expansion *Team Sabre* (2004), USA, V1.2.0.0
(`tsver.dat`: "US GOLD EDITION"). The two discs are the redump dumps named
"(v1.5.0.5)". The build uses the USA release, because these are the
discs that we have. Find out if a later patch or a European (or GOTY)
release exists that we must prefer.

*Team Sabre* adds data only (`EXP1.PFF`, `EXP1.sbf`, a new `menumus.sbf`).
Its game code is in the same `dfbhd.exe`, which loads `exp1.pff` when it
is there. Thus one decompilation gives both games.

## The binaries

`progress/targets.py` gives the scored binaries; `progress/COMPILERS.md`
gives the toolchain of each.

| Binary | Size of its code | What it is |
|---|--:|---|
| `dfbhd.exe` | 1.6 MB, 5,696 functions | the game (VC6 SP5) |
| `dfbhdlc.exe` | 1.6 MB, 5,593 functions | the same source, the LAN client (`/D DFSRC_LC`) |
| `dfbhdmed.exe` | 386 KB, 743 functions | the mission editor (VC6 SP5) |
| `IBrowse.dll` | 157 KB, 666 functions | the in-game web browser (VC .NET 2003) |
| `IBGL.dll` | 66 KB, 256 functions | its network library (VC .NET 2003) |
| `UPDATE.EXE` | 28 KB, 117 functions | the online updater (VC .NET 2002) |
| `pack.exe` | 12 KB, 79 functions | the PFF packer, a mod tool (VC .NET 2002) |
| `REVUPDAT.EXE` | 1 KB, 6 functions | an update helper (VC6 RTM) |
| `CMPRSSH1.DLL` | 1 KB, 7 functions | a compression library (VC6 RTM) |
| `df4oed.exe` | 351 KB, 814 functions | the object editor, a mod tool (VC .NET 2002) |
| `nlascexp.dle` | 53 KB, 173 functions | the 3ds Max 5.1 exporter, a mod tool (VC6 RTM) |
| `TrnGen.exe` | 38 KB, 223 functions | the terrain generator, a mod tool (VC6 SP5, MFC) |
| `TextTool.exe` | 22 KB, 96 functions | the text tool, a mod tool (VC6 SP5) |

`binkw32.dll` (RAD), `APIClient.dll` (Ideazon's Zboard keyboard client)
and `MSVCRT.DLL` (Microsoft) are third-party, and not scored. The game
imports Direct3D 8, DirectInput 8, DirectSound, DirectPlay and Winsock,
and links D3DX 8.1 statically.

The images have no PDB path, no source-file names and no copy protection
wrapper. The game checks for the disc: it looks for a CDFS volume with a
`DFBHD` folder, and plays the movies from it.

## What helps

* **The mod tools** on the *Team Sabre* disc (`modtools/` of the
  install): their definition files `ITEMS.DEF`, `ammo.def`, `weapon.def`,
  and the manuals for the file formats. The tools are scored too.
* **The mission editor** (`dfbhdmed.exe`) shares code with the game.
* **The Joint Operations demo** on the *Team Sabre* disc
  (`JODemo/JO_DEMO_031804_US.exe`): a later game on the same engine.
  Its binaries can have names or debug data that the retail game does not
  have. This must be examined.
* `dfbhdlc.exe` is a second build of the same source: the LAN client.
  The switch is `DFSRC_LC` (docs/DFBHD.md, "dfbhdlc.exe: the LAN client").
  `build/link.sh dfbhdlc` links it.

## Open questions

* The 5 objects without `@comp.id` in the game (not D3DX's). The `_text`
  and `_TEXT` sections show hand-written assembly. Identify the assembler.
* The cl 12.00.8799 objects (C++ ×17, C ×4 in the game; C ×13 in
  `IBGL.dll`). No held toolchain emits build 8799.
* The 3ds Max 5.1 SDK for `nlascexp.dle`. Add it to `ext/toolchains/`.
* The code of the game after D3DX (0x5a89a0 to 0x5c1c1f in `dfbhd.exe`).
  It is compiled like the game's code before D3DX. Find which library it
  is.

## The order of the work

1. `make retail` and the scoreboard (done).
2. The build system (done): a Visual C++ 6 workspace and project per
   binary (`src/<binary>/`), `ext/tools/dsp2mk.py` and `build/build.mk`,
   each project with its own toolchain under Wine. The small binaries
   proved it: `CMPRSSH1.DLL` (7 / 7 functions) and `REVUPDAT.EXE`
   (4 / 5), both VC6 RTM. `TextTool.exe` (69 / 90) and `TrnGen.exe`
   (68 / 210 so far: its stripifier, mesh class and GLib log library are
   not written yet; `src/TrnGen/README.md` has its state) proved
   `msvc-6.00-8966`, the game's toolchain, and the static MFC 6.
3. `dfbhd.exe`: the entry point and WinMain, then the systems one by one
   (file system and PFF archives, rendering, input, sound, network, game
   logic). Pin each `app` boundary from our `.map` when the link is ours.
4. `dfbhdmed.exe` (`docs/DFBHDMED.md` has its plan), then `IBrowse.dll`
   and `IBGL.dll`. `IBrowse.dll`: every function is written and the DLL
   links without unresolved symbols; 499 of 632 functions are identical
   (`docs/IBROWSE.md` lists the near functions).
5. The modern build (the features in the project's requirements:
   widescreen, borderless window, unlocked frame rate, raw mouse input,
   XInput, an open-source Bink player, settings beside the executable,
   ...).

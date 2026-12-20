# dfbhdmed.exe: the mission editor

This file tells what the mission editor holds and the order of the work.
`docs/PLAN.md` gives the place of the editor in the project.

## The image

`dfbhdmed.exe` (USA, link time 22 December 2003) is a Win32 application
without MFC: dialog boxes (`CreateDialogParamA`, `DialogBoxParamA`), menus,
the common file dialogs, GDI for the 2D map, and Direct3D 8 for the 3D
view. The compiler is VC6 SP5 (`msvc-6.00-8966`), as for the game
(`progress/COMPILERS.md`). The image has no PDB path, but some strings
name source files: `maptile.c`, `MED:prefs.c`, `textbin.c` and
`c:\work\jpg\jpeglib\jpeglib.c`.

`out/progress/functions.csv` gives each function a status. On 10 December
2026: 564 to do, 118 identical, 20 near, 33 too small to score, 529 of
the C library and 856 of the middleware (D3DX).

| Range | Functions | Bytes | What it is (from its strings) |
|---|--:|--:|---|
| 0x401000..0x41fe16 | 127 | 126,486 | the main window and the dialogs: mission information, status, coordinates |
| 0x41fe30..0x421c74 | 22 | 7,748 | the command line (`/mod`, `/SHOWALL`), the LOD, the directory list, the message log |
| 0x421ce0..0x422643 | 8 | 2,387 | not known |
| 0x422660..0x424f74 | 24 | 10,516 | the parsers of the vehicle and character definitions |
| 0x424ff0..0x425788 | 19 | 1,914 | the tile manager (`maptile.c`) |
| 0x4257a0..0x4400c5 | 167 | 108,837 | the 3D view, the map buttons, the layers, the pages |
| 0x440140..0x443996 | 29 | 14,342 | the models (`GPM CModel`), with the guards of their globals |
| 0x4439b0..0x444345 | 9 | 2,453 | the preferences (`prefs.c`), the effect and particle definitions |
| 0x444360..0x444c47 | 37 | 2,279 | a string list (`_STRINGLIST`) |
| 0x444c60..0x4519e6 | 51 | 52,614 | the texts (`textbin.c`), the dialog texts, the error log |
| 0x451a00..0x4523dc | 4 | 2,524 | the wind and the messages |
| 0x4523dc..0x482750 | 856 | | D3DX (middleware) |
| 0x482750..0x48b531 | 140 | | GLib2: 132 identical, 8 to do |
| 0x48b540..0x48f200 | 13 | 15,552 | a JPEG library (`jpeglib.c`) |
| 0x48f220..0x490a30 | 60 | | the C library of the game (memmgr, file, pff): about half identical |
| 0x490a30..0x49fef2 | 529 | | the C runtime |

The editor's own code is 0x401000..0x4523dc: about 500 functions, 340 KB.

## The code that the game also has

A comparison of the instruction shapes (registers and values removed)
with `dfbhd.exe` gives 19 functions with the same shape and 34 similar
ones. The same shape but other bytes shows a second copy of a game file,
compiled from another version or with other options:

* GLib2: `Ghw_Snapshot`, `Ghw_SetFog` (gsnap), `MakeAlphaPermutation`
  (gpermute), `GTexture::Reduce`, `GTexture::InitFromMemory` (gtexture),
  `GHW::SetWorkarounds` (gdevice).
* The models (gpm.cpp): `LoadGpmModel`, `ResetGpmModels`,
  `CModel::ReadMesh`, the destructor, and the guards of the globals.
* The definitions: `FindAmmoDef` (ammodef), `FindLoadout`, `ParseLoadout`
  (loadout), `FindObjDef` (itemdefs), `ParseFile`, `SetExtension`
  (tokfile), `SetImageInfo`, `SetPictureInfo` (dxt), `FindCtrlReg` (lod),
  `FindBlendMode` (grm).
* The C library: `pff_Load`, `text_Find`, `mnu_Bind`, `prim_Find`.

The first comparison was wrong. It compared the editor with OUR objects
of the game, and those functions were near in the game too: the
differences were errors of our source, not of the editor. Write wave 2
(w12) found that the retail code of GLib2 has the same shape in the game
and in the editor, and its fixes of `Ghw_Snapshot`, `GTexture::Reduce`
and `GHW::SetWorkarounds` made these functions identical in the game too
(4166). Thus the editor links the same GLib2 as the game, and the copies
in `src/dfbhdmed/` (gsnap, gpermute, gtexture, gdevice, gimage) can go
back to the game's files when the two are the same. The C library is
different: `memmgr.c` (the editor's older heap manager), `textmgr.c`,
`file.c` and `pff.c` (no NULL tests) are really older versions.

## The order of the work

1. **The project** (done, d611aff). Make `src/dfbhdmed/` with a VC6
   project. It compiles the shared files of the game (GLib2, the C
   library, the fixed-point math) and the files of the editor, into a
   static library while the editor is incomplete, as `dfbhd.dsp` did
   (`docs/DFBHD.md`, "The build while the game is incomplete").
   Score the editor from that library in `progress/targets.py` in place
   of the game's objects. Extract the resources (`rsrc2rc.py`, done:
   `src/dfbhdmed/dfbhdmed.rc`, 32 dialogs and 3 menus): the dialogs give
   the names of the controls that the dialog procedures use.
2. **The second copies** (done, write wave 1, e13). `memmgr.c`,
   `textmgr.c`, `file.c`, `pff.c` and five GLib2 files are copies in
   `src/dfbhdmed/`, changed to the editor's code.
3. **The file boundaries.** Find the boundaries of the editor's files
   from the strings, the guards (`$E` functions), the `.bss` order and
   the changes of subject, as `docs/DFBHD.md` "The map of the whole
   image" does for the game. Write the map in this file.
4. **The write waves.** Agents on Opus (not Fable), each with a range of
   whole files of about 40 KB, in worktrees, as the near waves of the
   game. Each writes the functions of its files from the retail code,
   with the facts of `docs/DFBHD.md` and the game's source of the same
   subject as a guide. About 8 agents for the 340 KB of the editor's own
   code. The JPEG library is a separate package: it can be a version of
   the Independent JPEG Group library.
5. **The near work.** As for the game, after the write waves.

## Write wave 1 (14 agents, Opus)

The result: 478 identical functions (from 118), 153721 identical bytes
of 385685 (39.9%). The game did not change. Each range wrote its files
into `src/dfbhdmed/` (one group of `dfbhdmed.dsp` for each range); the
JPEG library is NovaLogic's own decoder (`jpeglib.c`, a debug compile
`/Od /ZI /GZ`, with parts of IJG release 6).

The facts of the build that the wave found:

* The editor's own files have no frame pointer: each file subtracts
  `/Oy-`. Some files also need `/Ob2` subtracted (retail does not inline
  a function of the same file), others need `/Ob2` (retail inlines a
  function that other files also call). This is a fact of each file:
  the agents tested it on the functions of the file. The static
  initializers also show it: with `/Ob2`, the compiler puts the
  constructor call and the `atexit` call into one `$E` function, as in
  retail (`wind.cpp`, 0x4519d0; `vshader.cpp`, 0x422620 to 0x422650).
* `pathpart.c` also subtracts `/G6`.
* Some files of the editor are one original file that two ranges wrote
  in two parts: `view3d.c` and `view3dwnd.c` (the 3D view, joined
  later), `meddlg.c` and `meditems.c` (the dialogs of 0x401000..),
  `misedit.c` and `mission.c`. `fileio.c` is already one file (e04 and
  e05).
* The names: each range gave names to its functions and globals, and
  called the functions of other ranges as `med_<address>` and used their
  globals as `g_<address>`. A later step replaces these with the names
  that the owner gave (the `// 0xADDR` comments give the pairs).
* Each range declared the structures that it uses (the mission, 0x1951ec8
  bytes, at 0x38a25a0; the item, 0x17c bytes; the application data at
  0x8498380) with other names. A later step makes one header.

Not written or not paired (the largest; `out/progress/functions.csv`
has the list):

| Address | Bytes | What |
|---|---|---|
| 0x409280 | 20104 | `ItemAttribDlgProc` (written, near: not paired) |
| 0x4266e0 | 15280 | the main window procedure (a Ghidra draft: `out/work/med-drafts/e06-wndproc.c`) |
| 0x402000 | 12472 | the mission information dialog |
| 0x44d970 | 5432 | `View3DDrawGround` |
| 0x44fe60 | 5343 | `View3DKeys` |
| 0x436aa0 | 5194 | the mission load |
| 0x4050c0 | 5057 | `ItemDlgProc` (written, near: not paired) |
| 0x44aaa0 | 5054 | a drawing function of the 3D view |
| 0x41d100, 0x41e510 | 4949, 4584 | the info windows (`infownd.c`) |
| 0x442670 | 4760 | the vertex shaders (`gpm.cpp`) |
| 0x422790 | 4452 | the editor's copy of the game's `ParseItemDef` |

There are 69 such rows (163 KB), and 67 near functions (68 KB).


## The link

`build/medlink.sh` (`make link`) links `dfbhdmed.exe` from the objects of
`dfbhdmed.dsp` into `src/built/Release/dfbhdmed-link/`, and
`progress/targets.py` scores that image and its map. The facts of the
link:

* The link is `/OPT:REF`, as the retail link. The editor calls only some
  functions of GLib2 and of the C library; the link removes the others.
  The project does not compile the other files of the game (sound,
  menus, input, ...): the editor calls none of them.
* `build/mkincludes.py` (with an address range) keeps each function of
  `src/dfbhdmed/` that has an address of the editor, also when nothing
  calls it yet. It keeps a function only from the object of its own
  source file, and only one that is not overloaded.
* `build/mkstubs.py --layout` makes the globals that no file defines yet
  (`g_<address>`). They are in one block of `.bss`, at the distances of
  the retail image. Thus two names of one retail object (an object and a
  field of it) are one place in our image too.
* `src/dfbhdmed/aliases.txt` gives the names that the files call for
  functions with other names: the `fmem_*` names of the game's `nlib.h`
  for the editor's `memmgr.c` (`mem_*`), and `Ghw_Startup` (C++) for
  `medmain.c` (C).
* `src/dfbhdmed/folded.cpp` defines the empty bodies of GLib2 that the
  game defines in `src/dfbhd/folded.cpp`.
* The editor links the single-thread C library (`/ML`, `libc.lib`): the
  retail image imports no `Tls*` and no critical sections.
* The calls between the ranges of write wave 1 use the names that the
  owners gave (the `med_<address>` and `g_<address>` names of other
  ranges are replaced). Some globals that two files named in two ways are
  now one global (`g_File`, `g_Ofn`, `g_ViewPos`, `g_MedTerrain`,
  `g_Colors`).
* D3DX ends at 0x481ce3 (the end of `inflate_fast`, 0x481a2e). GLib2
  starts at 0x481cf0. The two import thunks at 0x4523d0 and 0x4523d6
  (`GetOpenFileNameA`, `GetSaveFileNameA` of `fileio.c`) are not in `app`.

The link found errors that the scoring of the objects did not see: an
operand of another global, a float constant that is one unit in the last
place different, a different string. The scoring of the objects masks all
operands; the scoring of the image compares what they point to.

* `GetMapCursor` (0x421300) was recorded as identical, but the operands of
  its two products are in a different order. It is near now.
* `mem_InitTemp` (0x48f400) and `mem_InitSys` (0x48f440) have the same
  code but for their operands. The scoreboard gives the first address to
  the first name in alphabetical order (`mem_InitSys`), and then finds
  that its operands are those of the other function. The source is
  correct; the scoreboard records the two functions as near.

## The editor under Wine

`build/medrun.sh` runs the editor in the build container (Wine, Xvfb) and
does the steps of a file (`build/medrun/open-save-export.txt`). Our link
and the retail image give the same result:

* The editor starts. The screen is the same as the screen of retail, pixel
  for pixel.
* File > Open of `sample.mis` (the mission of the game folder) loads the
  terrain and the items. The 2D map is the same as retail.
* A click selects a waypoint; the Info panel shows its values. The 3D
  wireframe opens.
* File > Save As writes a `.mis` that is the same as retail's, but for the
  time in its first line. Export Binary Mission writes a `.bms` that is
  the same as retail's, byte for byte.

## The near functions: compiler options

A sweep compiled each file of the near functions with other options:
compiler 12.00.8168 in place of 8966, `/Ob2` on and off, `/G6` on and
off. No file got more identical functions. The options of the project are
thus correct. The near functions need changes to the source.

A run of the permuter farm (15 minutes, 75 near functions) found one
identical form: `CreateVertexShaderMed` (vshader.cpp). It improved
`SetMapPoint`, `pff_RawLoader` and `GMaterial_ResetStates`, but did not
make them identical.

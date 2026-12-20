# df4oed.exe: the object editor

This file tells what the object editor is, what it holds, its files, and
how to run it. `docs/PLAN.md` gives the place of the editor in the
project.

## What the editor does

`df4oed.exe` is the "Graphic Object Editor" (`Df4OED v1.05`) of the
game. NovaLogic released it as a mod tool. The editor:

* Imports a model from 3D Studio as an ASCII file (`.ASE`, menu
  "Import 3DS ASCII").
* Opens and saves the source of a model as a text file (`.3da`).
* Exports the model as the binary file of the game (`.3DI`, menu
  "Export 3DI").
* Shows the model in three plane views (XY, XZ, YZ) and in a 3D view
  that GLib2 (Direct3D 8) draws, with the LOD levels H, M, L and T.
* Edits the materials, the render values, the light sources, the part
  animation, the general information, and the layers of the model
  (21 dialog boxes).
* Lets the user select a compatibility mode for the 3D view: no T&L
  (TNT2), DX7 T&L (GeForce256) or DX8 T&L (GeForce3).

## The image

`df4oed.exe` (USA, link time 22 July 2003, 351 KB) is a Win32
application without MFC: dialog boxes, menus, the common file dialogs,
GDI for the plane views and the print, and Direct3D 8 for the 3D view.
The compiler is Visual C++ .NET 2002 (cl 13.00.9466, link 7.00,
`msvc-7.00-9466`), not VC6 as for the game. The Rich header gives 166 C
objects and 70 C++ objects of cl 13.00.9466, and the 76 C++ objects of
D3DX (cl 13.00.9178, `dxsdk-8.1`).

| Range | What it is |
|---|---|
| 0x401000..0x414b80 | the editor: the main window, the CAD views, the dialogs, the files |
| 0x414b80..0x41fa00 | the code of the game: pictures (dxt.cpp), matrices (fixmath.cpp), the texture cache, the model meshes (mdtcache.cpp), the lights |
| 0x41fa00..0x44bfc0 | the editor: the 3DA and ASE parsers, the converter, the 3DI export, the presets; the C++ library templates (`std::string`) at 0x42fc00..0x430300 |
| 0x44bfc0..0x47b990 | D3DX and zlib (middleware) |
| 0x47b990..0x486b30 | GLib2, an older version than that of the game |
| 0x486b30..0x4881a0 | NovaLogic's C library: fastmem.c, file.c, memmap.c, pff.c |
| 0x4881a0..0x49a85a | libcpmt.lib and libcmt.lib (the C++ and C run-time libraries) |

The order of the objects is not the order of the game. For example,
GLib2's gversion.cpp functions are in glib.cpp, and the functions of
fixmath.cpp are in two places.

## The source

`src/df4oed/` holds the project (`df4oed.dsp`, `df4oed.dsw`, a static
library, as `src/pack`). `build/oedlink.sh` links the image as
`build/medlink.sh` links the mission editor: `/OPT:REF`, the functions
with an address comment are kept with `/INCLUDE`, and `stubs.obj` gives
what is not written yet. `make link` runs it.

The files of the game are copies with the addresses of `df4oed.exe`.
The old address stays as `dfbhd.exe 0x...`. Each copy keeps only the
functions that the editor links. `gpm.cpp` (the models) has its own
`CModel`: the model of the editor is older (0x188 bytes). `tristrip.cpp`
is a copy of `src/TrnGen/TriStrip.cpp` (the triangle stripper of the
3DI export). Where the version of the editor is
different, the copy is changed and its header tells how.

The code of the editor itself is in the `oed*.cpp` files. The names of
these files are ours. `oed.h` holds the shared types (`MATERIAL`,
`MODEL`, `OEDOBJECT`, ...) and the globals.

| File | What it holds |
|---|---|
| `oedskin.cpp` | the skin groups and the bones of the vertices |
| `oeddestroy.cpp` | the destroy dialog and the results dialog |
| `oedreg.cpp` | the registers of a dialog (copy and paste of values) |
| `oeddlg.cpp` | the small dialogs (center point, status) |
| `oedmatdlg.cpp` | the material dialog and the layer dialog |
| `oedmodeless.cpp` | the modeless dialogs, New Material(s), the model information |
| `oedfile.cpp` | the file dialogs; open and save of `.3da`, `.ase` and `.3di` |
| `oedinfo.cpp` | the information windows and the page window (the plane views) |
| `oedrender.cpp` | the rendered view (`temprend.3di`) |
| `oedctrl.cpp` | the helpers of the combo boxes and the name tables |
| `oedfuncs.cpp` | the presets of the functions (`funcs.pre`) and their dialogs |
| `oedpmesh.cpp` | the reduction of a mesh by edge collapse (the lower levels of detail) |
| `oedgame.cpp` | the link to the 3D code of the game: the start and the end of the renderer, the load of a `.3di` model, the draw of the primitives of the lights |
| `oedprev.cpp` | the material of the preview in the material dialog: the textures and the blend mode for the renderer of the game |
| `oedcad.cpp` | the CAD views: the projection of the front, top, side and perspective views, the clip and the draw of the lines, the grid, the objects, the points and the parts |
| `oedmodel.cpp` | the functions of a model: the progress window of the readers, the texture frames of the triangles, the clear and the free, the bone boxes, the convex hull test, the add of a material of a .ase file |
| `oed3da.cpp` | the .3da file (the text form of a model): the writer and the reader |
| `oedase.cpp` | the mesh files of 3D Studio: the scene, the index and the objects of an .asc file, the braces of an .ase file, the reload of the mesh of a model |
| `oed3di.cpp` | the log of the export of the models to the 3DI file of the game (`3di_log.txt`) |
| `oedconv.cpp` | the materials of a model (the list of the materials that the triangles use, the sequences of textures, the removal of a material) and the conversion of a .ase scene to a model |
| `oededit.cpp` | the dialogs EditPartAnimation, EditLighting and EditMaterials, and the page of the effects of a material |
| `exp3di.cpp` | the export to the 3DI file (`Export3di`): the list of the points, the box of the model, the parts, the pools of the vertices, the segments of the objects, the names of the textures |
| `oedstart.cpp` | the start of the editor: the folders and the files of the settings, the memory, the main window and its child windows, the renderer, the DIB of the rendering, the choice of the device |
| `oedmain.cpp` | `WinMain`, the message loop, the recent files, the menus, the settings, the print command |

Rules for these files (cl 13.00, `/O2`):

* Put `#pragma auto_inline(off)` at the top. The retail code calls the
  small functions; it does not inline them.
* Do not make functions or globals `static`. cl gives a static function a
  register calling convention, and it moves loads and stores of a static
  global.
* cl removes a call to an empty function of the same file. Thus the empty
  functions at 0x411c20 (the retail link folds them into one) are in
  `oeddlg.cpp`. `GRMMESH::~GRMMESH` (`eyes.cpp`) is folded there too.

Rules and findings for the copies of the files of the game:

* `/Op` (`#pragma optimize("p", on)`) is necessary in some regions:
  the matrices of `fixmath.cpp` (0x416720..0x416f80), all of
  `chardefs.cpp`, the colours at 0x4177b0 and 0x417840 (`texcache.cpp`)
  and `CreateEnvCubes` (`gsys.cpp`).
* `chardefs.cpp` (0x414500..0x414b80) holds `SetCamera` and `ClipSphere`.
  It uses `#pragma function(tan, cos, sin, atan)`: the retail code calls
  these functions. The view of the editor is not the view of the game:
  the 2.22 matrix is at +0x10c and the matrix of floats at +0x14c.
* `gsys.cpp` is compiled without `/EHsc` (`# SUBTRACT CPP /EHsc` in the
  project). The `new` of `CreateEnvCubes` has no frame of exceptions.
  The code of the game in 0x414500..0x42f000 has no frames of exceptions.
* The editor calls some small functions that the game has inline.
  `#pragma auto_inline(off)` keeps them out of line (each one has a
  comment "Workaround"): `FAxisMatrix`, `SetGSysFlags`, `ResetStageMatrix`,
  `MatHidden`, `TransformPivot`, `SetModelShaderMatrices`, `HwSkinPart`,
  `SetTextureSum`, `SetImageSum`, `EditorSunDir`, `SunDirF`,
  `GTEXTLINE::Next`.
* Functions that are only in the editor: `SavePcx8` (0x414c40),
  `LoadPcx8` (0x415600) and `LoadPictureStdio` (0x415820) read and write
  .pcx files with stdio; `SetSoftwareVertexProcessing` (0x416f80);
  `ColorOfDword` (0x4177b0) and `ColorOfDwordU` (0x417840);
  `EditorSunDir` (0x41b480), a fixed direction of the sun;
  `GHWLOG::LogCaps` (0x484880); `DrawHalos` (0x41ee00).
* `SetTextureSum` (0x4198a0) adds the first n / 2 bytes of the data of a
  texture. The game adds every second byte of all the bytes.
* `ParseFile` (0x440270) reads the file with `file_OpenEx`, `file_ReadEx`
  and `file_CloseEx`, and calls `DecodeData` (0x440210), which is not
  inline here.
* `SkinVertices` (0x440500) is the only function of the game's
  `shadow.cpp` in the editor. It is in `rstream1.cpp`, in front of the
  first function of that file.
* The colour `(((a + 0xff00) << 8) + b) << 8) + c` gives `sub 0x100`; the
  retail `add 0xff00` comes from `* 256` in the place of `<< 8`
  (`LoadPicture`, `LoadPictureStdio`).
* `HaloDist` (`lights.cpp`) has `__asm`. cl does not put such a function
  inline without `__forceinline`. Retail has it inline in
  `DrawLightHalos`.
* The scorer reads an address in a comment as the address of the
  function on the next line. A comment at the end of a declaration
  (`void A(void); // 0x...`) thus gives that address to the declaration
  on the next line. Write a game address as `// dfbhd.exe 0x...`. A wrong
  address stops the placement by reference: `Unknown4fedc0`,
  `Unknown500750` and `SetViewMatrix` were not placed because of it.
  38 symbols of the editor still have such a wrong address (most of them
  are identical, thus it has no effect).

`DFSRC_OED` is the switch of the project. `src/dfbhd/nlib.h` renames
its `JOYCAPS2` under cl 13.00, because the SDK of Visual C++ .NET has one.

## The files of the editor

| File | What it is |
|---|---|
| `*.ASE` | a model from 3D Studio Max (ASCII export), the input |
| `*.3da` | the source of a model as text: objects, materials, render values (`render_function`, `username`, `rgbgen_ctrlreg`, `yaw_func` and more), lights, user points |
| `*.3DI` | the model for the game (binary); `temprend.3di` is the temporary model of the 3D view |
| `funcs.pre` | the presets of the scalar and RGB functions (dialog EDITPRESETS) |
| `Df4Oed.cfg` | the settings: `PREVFILE` (the last four files), the colours of the background, the ambient light, the sky and the ground, two directional lights (`D1_*`, `D2_*`), `FOG_ENABLE`, `HARDWARE_DEVICE` |
| `ghw.txt` | the log of GLib2 (the adapters, the device, the formats) |
| `_filelog.txt` | the log of the files that the editor opens |

The registry key `HKEY_CURRENT_USER\Software\Novalogic\OED\Settings` holds `TexturePath`,
`ExportPath` and `RenderCubeMap`. The modern build must keep these
values in a file next to the executable.

## How to run the editor

1. Install the game (`build/retail.sh`).
2. Put `df4oed.exe` in the directory of the game, because the editor
   reads the textures from the PFF archives of the game.
3. Run `wine df4oed.exe`. The editor needs Direct3D 8 for the 3D view.
4. Use "File, Import 3DS ASCII" to read an `.ASE` file, or "File, Open"
   to read a `.3da` file.
5. Use "File, Export 3DI" to write the model for the game.

## Status

`progress/README.md` gives the counts. The C library is identical
except `file_CloseEx` (the order of two blocks). Most of GLib2 is
identical. The functions that are near are older versions of the
functions of the game (for example `GFont::Create`, `GFont::Draw`,
`MakeAlphaPermutation`, `GHW::Init`); their comments tell the
difference.

`ReadAse` (0x42a910, `oedase.cpp`) had no `return` at its end (warning
C4715). Thus our build returned the value in `eax`, not 0, and the
callers test the result. Retail returns 0 (`xor %eax,%eax` before the
`ret`). Our source now returns 0. The function is still near.

## The link without stubs

The link of the editor (`build/oedlink.sh`) has no function stubs. The
last unresolved names had these causes:

* The linkage. The C files of the game (`fmem.c`, `pff.c`, `img.c` and
  more) give C names. The declarations in the C++ files of the editor
  must have `extern "C"` (for example `AllocPicture`, `FreeImage`,
  `InitLights`, `FindCtrlReg`, `CtrlValueNow`, `DrawWakePrims`).
* Other names for the same function: `SetExtension` (0x43fd50),
  `LoadPcx8` (0x415600), `GFont_Delete` (0x47ed10), `TexWaveMatrix`
  (0x42c850), `SetLightView` (0x41d770).
* Functions that were not written: `FlickerRgb` (0x417700), `CtrlValue`
  (0x417900), `SetUnknown4e6e2c` (0x418fe0), `SetWorldShaderMatrices`
  (0x418ff0), `SinCos2` (0x41d480), `GetSysInfo` (0x43fef0),
  `GImage_Report` (0x4867f0), `RenderPaint` (0x47b990) and the empty
  functions that the link folds (0x411c20, 0x485bf0).
* Calls that the editor does not have: `CountRecords` in
  `CModel::Load` and `ShadowTexMatrices`.

The data stubs of `build/mkstubs.py` have 0x1000 bytes. This is too
small for the large globals of the editor (`g_Models` has
4 x 0x1eb2ac bytes). Thus the source must define all the globals.

## The state of the views (0x14d57b0)

The globals at 0x14d57b0..0x14d5cd4 are one block. `InitView`
(0x433930) sets them through a pointer: the flags of "Show:", the
angles, the zoom, the center, the light, the view mode, the layers,
the grid and the visible layers. Our source has the block as
`OEDSTATE g_Oed` (`oed.h`, `oedcad.cpp`). Macros give the old names
(`g_ViewMode`, `g_GridSize` and more) to the fields. With separate
globals, `InitView` wrote over other data, and the grid was not visible.

## The run test (`build/oedrun.sh`)

`build/oedrun.sh` runs our editor or the retail editor in Wine on Xvfb
(in the container `dfsrc-build`). It does the steps of a file:

    docker run --rm --init -u $(id -u):$(id -g) -e HOME=/tmp/home \
        -v $PWD:/repo -w /repo dfsrc-build \
        bash build/oedrun.sh ours|retail build/oedrun/open.txt

`build/oedrun/open.txt` starts the editor, opens `ShedH.3da` (the
editor also reads `ShedH.ASE`), shows the 3D view, renders the model
(`temprend.3di`) and exports it to `Z:\tmp\ShedX.3di`. Compare the
screenshots with `compare -metric AE` and the files with `cmp`.

These differences are expected:

* `ghw.txt`, `3di_log.txt` and `ShedS.3da` have the time of the run.
* The rendered view shows the frames per second.

The last run gave these results:

* The screenshots `start`, `filemenu`, `opendlg`, `opened` and `saved`
  are the same as retail (AE 0).
* `temprend.3di` and the exported `ShedX.3di` are the same as retail,
  byte for byte. `3di_log.txt`, `ShedS.3da` and `ghw.txt` are the same
  as retail, but for the time.
* `render` differs only in the text of the frames per second.
* `view3d`, `exportdlg` and `exported` differ in 122 pixels: one line of
  the arrows of the axes at the center of the model has a different
  direction. The code that draws these arrows (near 0x40fc00) is not
  examined yet.

### The faults that the run test found

The run test found these faults in our source. They are corrected.

* The data stubs of `build/mkstubs.py` are 0x1000 bytes. The editor wrote
  over them and stopped. All the globals of the editor are now defined.
* `AseReadLine` (0x428a90) turns the points and the matrices of 3ds max:
  x = -y, y = x. Our source only changed the sign of x, and the model
  was turned by 90 degrees.
* `DrawObjectEdges` draws the selected edges in magenta
  (RGB(255, 100, 255)), not in white.
* The main window has the style `WS_MAXIMIZE`.
* The collision data of the export (`exp3di.cpp`): the normal of a
  polygon is a short at +0x06, the distance an int at +0x08; the size of
  the header is at +0x04; the number of planes of a part is at +0x48.
* `Tokenize` (0x43fde0) is the version of the editor: it does not skip
  spaces or comments, and a separator at the end gives an empty token.
  With the version of the game, the saved `.3da` had extra tokens.
* `UNITAXIS` (oedcad.cpp) gives axes of half length, as retail.
* `SmoothExpCorners` (0x443480) copies the x values of the first
  polygon, and adds the y and z values to 0. Thus a -0 in x stays, and a
  -0 in y or z becomes 0. This changes which vertices are the same.
* `TexFrame` (0x41fb40) keeps its floats in memory (`/Op`), and
  `VEC3::Normalize` adds the squares in the order z, y, x. The low bits
  of the normals and the axes are now the same as retail.
* `CModel::Load` (0x42ed40), `ReportModels` (0x42b230),
  `MakeModelIds` (0x42b320) and the vertex buffer functions write their
  text to `3di_log.txt` with `ExpLog` (0x42ada0).


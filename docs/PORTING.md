# Porting off Windows (step 2)

How the game is to run as a native Linux program, and later on Android
(the Meta Quest), and where that work stands. `docs/CLANG.md` is step 1.

## The design

The game's code stays as it is. What it calls is given to it on Linux:

| The game calls | On Linux | Where |
|---|---|---|
| Direct3D 8 | **DXVK Native** (`libdxvk_d3d8.so`, Vulkan): the same COM interfaces, natively | `ext/dxvk` (headers now; the library later) |
| D3DX 8 (math, shader assembler, textures) | our own implementation | `src/platform/d3dx8/` |
| Win32 (kernel32, user32, gdi32, advapi32, shlwapi, winmm) | a compatibility layer on SDL2 and POSIX: the functions that the game imports, with Win32's types and values | `src/platform/linux/` |
| Winsock 1.1 | POSIX sockets | `src/platform/linux/include/winsock.h` |
| DirectInput 8 | SDL2 (keyboard, mouse, game controllers) | to do |
| DirectPlay (`DPLAYX`) | none: the modem, serial and IPX sessions and the lobby are left out; the game's own TCP/UDP code (`netsock.cpp`, `socket.cpp`) does the network | to do |
| Bink (`binkw32.dll`) | the modern build's open-source player (`src/modern/binkw32`, FFmpeg), built for Linux | to do |
| the C library of MSVC | glibc, with `dfsrc_crt.h` for the names it lacks | `src/platform/linux/include/` |

Why this way:

* **Few changes to the game's source.** It is upstream's decompilation, and
  upstream still works on it. Each change to it is a change to merge again.
  A layer under the game keeps the source close to upstream.
* **No renderer to write first.** The game draws through Direct3D 8 in 51
  files (72,000 lines). DXVK runs Direct3D 8 on Vulkan, also as a native
  Linux library (DXVK Native: Portal 2 and others use it), so the drawing
  code can stay.
* **The Quest later.** Whether DXVK runs on the Quest's Vulkan driver is
  not known; Team Beef's ports all use OpenGL ES 3 (below). If DXVK does
  not, a smaller Direct3D 8 on GLES 3 for the subset the game uses
  (`gdevice.cpp`, `glib.cpp` and their callers) replaces it under the same
  interfaces. The Win32, input and D3DX layers serve Android as well.

The first Linux build is **32-bit x86** (i686): the game's 58 or so files with
MSVC inline assembly still compile there (clang's `-fasm-blocks`), and the
code's assumptions of 32-bit pointers still hold. 64-bit and ARM are
step 3.

## What the game uses

From the imports of `out/clang/dfbhd.exe` (step 1's build) and the source:

* **kernel32**: 123 functions; about half are the C library's (heap,
  locale, TLS), which glibc replaces. The game's own: files (`CreateFile`,
  the `_lopen` family, `FindFirstFile`, file mappings), time
  (`GetTickCount`, `QueryPerformanceCounter`), threads, mutexes and
  critical sections, `GetPrivateProfileString`, `VirtualAlloc`.
* **user32**: 51 (the window, the message loop, the cursor, the dialogs of
  the video test and of the cinematic editor). **gdi32**: 14 (text drawn
  into a DIB section for fonts).
* **winmm**: the timers (`timeSetEvent`) and the joystick (`joyGetPosEx`).
* **D3DX 8**: the math (31 functions), `D3DXAssembleShader` (vs.1.x and
  ps.1.x text assembled at run time: `vshaders.cpp` builds shader text),
  texture creation and loading from memory (image decoding, mip filters).
* **Direct3D 8** through `Direct3DCreate8`; **DirectInput 8** through
  `DirectInput8Create` (keyboard, mouse, joystick, force feedback).
* **Winsock** (`wsock32`, by ordinal): UDP and TCP, `select`,
  `gethostbyname`.

## The probe

`build/linux/probe.sh` compiles each file of the game for 32-bit Linux with
these headers and links nothing. It prints how many files compile, the
headers that are missing and the names that nothing declares yet: the list
of the work.

```sh
git submodule update --init ext/dxvk
build/linux/probe.sh
```

Needs clang and the 32-bit C/C++ headers (`apt install clang g++-multilib`).

## Status

* **All 194 files compile for 32-bit Linux** (`build/linux/probe.sh`), at
  `-O2` as the real build will (at `-O0` clang has too few free registers
  for some of the inline assembly).
* **The game runs and is playable on Linux** (December 2026, a user's PC
  with the retail data: Ubuntu, clang 21, DXVK on the GPU). The fixes on
  the way: the stack realigned in each function, Tokenize called as it
  is (a function that returns a structure pops its hidden pointer on
  i386 Linux), dpnhpast.dll (the test for DirectX 8.1).
* **The game links and starts on Linux** (`build/linux/build.sh`:
  `out/linux/dfbhd`, a 32-bit ELF of 3.2 MB; nothing is left undefined). The
  79 globals that upstream defines nowhere yet get space, as in the Windows
  builds. Without the game's data it writes its `.ini` files and stops at
  "Unable to open EARLYERR.TXT", as the Windows program does there. It has
  not yet run with the data: that is the next test (docs/LINUX.md says how).
* **Direct3D 8: DXVK Native, built and tested** (`build/linux/dxvk.sh 32`:
  `libdxvk_d3d8.so` and `libdxvk_d3d9.so.0`, which lie beside the game; its
  RPATH of `$ORIGIN` finds them). `tests/d3d8/run.sh` (`test_d3d8`, 35
  checks) takes the game's road to the screen: a window of our user32, a
  device of DXVK on it, a clear, pretransformed triangles (the HUD's way), a
  vertex shader of our assembler, a texture of our D3DX from a DDS, a
  `Reset`; the frame is read back and its pixels checked. It runs on Mesa's
  lavapipe (Vulkan on the CPU) in Xvfb, so it needs no GPU.
* **D3DX: done and tested** (`src/platform/d3dx8/`, `tests/d3dx8/run.sh`):
  the math (43 checks); the textures (`texture.cpp`: DDS with DXT1-5, and
  TGA, BMP, PNG and JPEG by stb_image; conversions between formats, the
  box and point filters, mipmaps, colour keys, the device's caps for sizes);
  the shader assembler (`shader.cpp`: vs.1.0-1.1, ps.1.0-1.4 with their
  modifiers, relative addressing, `def` and co-issue; 30 checks of the
  tokens, and all 313 lines of the game's own shaders assemble).
* **DirectInput 8: done and tested** (`dinput.cpp`, `test_dinput`, 28
  checks on SDL's virtual game pad): joysticks and game pads on SDL2, a pad
  laid out as the Xbox pad was under DirectInput (axes 0-65535, the d-pad
  as a POV, the triggers on Z), force feedback as the pad's rumble.
* **The other DLLs** (`dlls.c`): `CMPRSSH1.DLL` (multiplayer compression) is
  built in from `src/CMPRSSH1` and found by `GetProcAddress`; Bink is
  forwarded to `./libbinkw32.so` when it is there, else the videos are
  skipped (`BinkOpen` fails, as without the file); IBrowse (the in-game
  browser) does nothing and APIClient (Zboard) does not start.
* **The movies: done and tested** (`build/linux/bink.sh`:
  `libbinkw32.so`, the modern build's player, `src/modern/binkw32`, on
  FFmpeg's Bink decoders, with SDL2 audio on Linux; `tests/bink/run.sh`,
  10 checks: timing, colours, sound, the game's Windows path). The game
  loads it when it lies beside the program, else skips the movies.
* **Structured exceptions and the crash report: done and tested**
  (`seh.c`, `test_seh`, 15 checks, 32- and 64-bit): `__try`/`__except`
  on signals and `sigsetjmp` (in C as the game writes them; `DFSRC_TRY` in
  C++, `aitask.cpp`, which now survives its access violation as on
  Windows). A fault with no `__try` calls the game's own filter at once,
  on its own stack (`sys_Filter`: its crash file, from `WinMain`'s Linux
  branch), then prints a backtrace to the terminal and dies by the signal.
* **The inline assembly: all of it has a C version** (`DFSRC_NOASM`, set
  on every machine but 32-bit x86; `-DDFSRC_NOASM` there too, to compare).
  301 blocks in 65 files, the sound scripts' machine among them (53
  opcodes, a C interpreter now). `build/linux/noasm.sh` lists what has no
  C version (0); the game links and starts with the C versions alone
  (`PROBE_FLAGS=-DDFSRC_NOASM PROBE_OUT=out/linux-probe-noasm
  build/linux/probe.sh --link`). The recurring pieces are
  `src/dfsrc/dfsrc_noasm.h`. Each C version is checked against its own
  assembly on 32-bit x86 (`tests/noasm/run.sh`, about 56 million checks
  and 60,000 random scripts, all the same): the game's file is compiled
  twice, the C copy's names renamed and its other definitions weak, so
  both share the game's data; or, for a block inside a larger function,
  the block is copied into the test with its C version (by a script, from
  the file's text). The C versions give what 32-bit Linux gives (the x87 at
  its full precision). Retail on Windows runs the x87 at 24 bits once
  Direct3D starts (the game does not ask Direct3D to keep the FPU), so its
  rounding differs in rare cases, as the 32-bit Linux build's already does.
* Mappings of the page file (`CreateFileMapping` of
  `INVALID_HANDLE_VALUE`, which the maps use) are `memfd`s.
* **The window: done and tested on SDL2** (`user32.c`, `keymap.c`,
  `tests/win32/run.sh`: `test_user32`, on SDL's dummy video driver). The
  HWND is the `SDL_Window`, as DXVK Native wants it for Direct3D. SDL's
  events become the messages of the game's window procedure: keys with
  Windows' virtual keys and the scan codes of a PC keyboard in `lParam`
  (by the key's position, as the game's bindings), `WM_SYSKEY*` with Alt,
  `WM_CHAR` in the 1252 code page from SDL's text, the mouse and its
  wheel, `WM_INPUT` for `rawmouse.c` (its `RegisterRawInputDevices` and
  `GetRawInputData`, found by `GetProcAddress`), focus and activation
  (sent from within `PeekMessage`, as Windows sends them), and closing
  (`SC_CLOSE`, `WM_CLOSE`, `WM_DESTROY`, `WM_QUIT`). The window's size is
  its client area; the frame that Windows would add is added around it
  for `GetWindowRect`, so the game's arithmetic of frames holds. The
  dialogs (the video test, the cinematic editor) do not open.
* **GDI's text: done and tested** (`gdi32.c`): the game draws its fonts'
  glyphs with GDI into a DIB section (`gfont.cpp`). Here a face name is
  found by fontconfig (Arial: Liberation Sans, metrically the same; or
  `$DFSRC_FONT`, one file for all), and drawn by stb_truetype
  (`src/platform/third_party/stb_truetype.h`, public domain or MIT), with
  GDI's metrics (the OS/2 table's win ascent and descent, the em's size for
  a negative height, white on black, the 1252 code page).
* **The rest of the Win32 layer: done and tested**
  (`src/platform/linux/`, `tests/win32/run.sh`: `test_win32`, 154 checks;
  both tests 32- and 64-bit). kernel32's files (CreateFile, the `_lopen` family, OpenFile,
  FindFirstFile, mappings), time, threads, mutexes, critical sections,
  memory, modules (`LoadLibrary` on `dlopen`: `SDL2.dll` is
  `libSDL2-2.0.so.0`), the profile (.ini) files and the system; winmm's
  timers (the game's clock); Winsock's start, errors and `ioctlsocket`;
  shlwapi's three path functions; MSVC's `_splitpath`, `_findfirst`,
  `_itoa`, `_pctype` and the others; `main`, which goes to the game's
  directory and calls `WinMain`.
* **Paths:** the game's paths have backslashes and any case. `w32_path`
  (`path.c`) gives the Linux file: `\` becomes `/`, a drive letter is
  dropped, and each part is found in the case it has on the disk. The C
  library's own file functions (`fopen`, `open`, `remove`, ...) take the
  same way through the linker's `--wrap`. The game's module is
  `.\dfbhd.exe` in its working directory (its directory: `$DFBHD_DIR`, or
  the program's), so its own paths stay short and Windows-like.
* **D3DX 8 math: done and tested** (`tests/d3dx8/run.sh`, 43 checks).
* `-Werror=implicit-function-declaration`: a C call of an undeclared
  function is an error on Linux (cl took it, and so did the probe until
  now).

How the last files were done:

* **DirectPlay**: `dplay.cpp` is replaced on Linux by
  `src/platform/linux/dplay_none.cpp` (`build/linux/replaced.txt` lists
  the replacements): its driver's `Init` fails, as when DirectPlay does
  not start, so NetAPI uses the game's own socket driver.
* **Structured exceptions** (`__try`/`__except`/`__finally`, Windows only):
  in C (`sysmgr.c`, the crash report) `dfsrc_crt.h` makes the protected
  block run unprotected and the handler never run; Linux needs its own
  crash report (signals) later. In C++ libstdc++ has its own `__try`, so
  `aitask.cpp`, which catches an access violation, has a `DFSRC_LINUX`
  branch without protection: where Windows went on, Linux crashes.
* **Two globals of one name.** cl decorates the name of a C++ global with
  its type, so retail has, for example, an `int g_TargetSize[3]` in
  `grm.cpp` and an `int g_TargetSize` in `polytrn2.cpp`: two objects.
  Linux does not decorate them: they would be one. Nine such names; on
  Linux the second one has its retail address in its name (a `#define` at
  the top of `action.cpp`, `aiteam.cpp`, `shaders.cpp`, `polytrn2.cpp`,
  `dlgitems.cpp`, `glib.cpp` and `gsnap.cpp`). Two declarations with
  `unsigned long` where the definition has `DWORD` (one type with cl, two
  on Linux) are `DWORD` (`hud.h`) or chosen by `DFSRC_LINUX` (`weapon.cpp`).
* **Small differences of the libraries**, in the game's source, each one
  giving the same code with cl: function pointers passed as `void *` cast
  (`airweapons.cpp`, `ptlfiles.cpp`, `credits.cpp`); `abs` of an unsigned
  value cast to `int` (`bms.cpp`); `fpos_t`, a structure in glibc, with
  `fseek`/`ftell` under `DFSRC_LINUX` (`mnumain.cpp`, `tiles.cpp`); VC6's
  `vector::_Ucopy` (byte-exact build only) and a second `GetTickCount`
  declaration left out on Linux (`particle.cpp`, `neticon.cpp`).
* **In the headers**: `struct _iobuf` (MSVC's `FILE`) is glibc's
  `_IO_FILE`; Winsock's `int *` lengths get overloads for `socklen_t`;
  `_pctype` and `__mb_cur_max` are variables (the game declares them).

## Next, in order

1. Play it on Linux and fix what is wrong (reports: the terminal's output
   and SYSDUMP.TXT).
2. A Quest build. Two routes:
   * **32-bit ARM (`DFSRC_ARCH=armv7`).** Meta's compatibility page (Sep
     2026) says a binary with only 32-bit native libraries still runs on
     Quest (it does not on Meta VR Glasses), and its Quick Preview builds
     are 32-bit. The game keeps its 32-bit layouts there: about 4,000
     reads by fixed offsets (`FIELD`, `OBJ_FIELD`, `OBJPTR`, `PTR` in
     `gpm.cpp`...), 148 of them reading pointers, and the retail files'
     4-byte pointer slots, all stay right as they are. **All 194 files
     compile for armv7 with no change** (`DFSRC_ARCH=armv7
     build/linux/probe.sh`). The Store wants 64-bit; sideloading does not.
   * 64-bit, below, for the Store and Meta VR Glasses.
3. 64-bit. The
   assembly is done (above), and **the game compiles and links for x86-64**
   (`DFSRC_ARCH=x86_64 build/linux/probe.sh --link`; the layout checks of
   `gblocks.h` hold for 4-byte pointers only). What is left, the casts
   between pointers and 32-bit ints, measured by
   `build/linux/ptrcasts.py` (clang's AST: for each cast, the declaration
   that must hold a pointer):
   * 1,217 casts; 298 declarations behind most of them: 83 fields, 155
     parameters, 47 variables, 13 results of functions (`decls.tsv`). Each
     becomes a pointer-sized int (int for VC6, the same code; intptr_t on
     Linux), and its casts with it.
   * 221 casts only compute with the value (differences, comparisons): most
     need nothing (a difference of two truncated pointers is right).
   * About 130 have no one declaration and are read one by one.
   * Where such a field goes into a file or the network (a message that
     carries a pointer as an id, for one), the 64-bit build needs another
     form (an index); those are found by the fields' uses.
   * The fixed-offset reads above assume 32-bit layouts; with pointers of
     8 bytes, each that reads past a pointer in a real struct moves. The
     plan for that: keep the game's heap below 4 GB and read pointers from
     4-byte slots, then audit the offset reads struct by struct.
   Then x86-64 runs, then ARM64.
4. Drawing on the Quest. The game uses vertex and pixel shaders (vs.1.1,
   ps.1.x: `vshaders.cpp`, `shaders.cpp`, `ocean.cpp`, `lights.cpp`),
   fixed-function lighting, cube maps, bump mapping and DXT1-5 textures, so
   the plan is DXVK on the Quest's Vulkan, not a new renderer. What the
   Quest 3's driver has (Adreno 740, driver 0.837.7, Vulkan 1.3.295;
   extension list in tcoppex's gist "Meta Quest 3 Vulkan & OpenXR
   extensions"), against what DXVK (167f9de) requires:
   * present: Vulkan 1.3, `VK_EXT_robustness2`, `VK_KHR_maintenance5`,
     `VK_EXT_depth_clip_enable`, `VK_EXT_transform_feedback`,
     `VK_EXT_load_store_op_none`;
   * missing: `VK_KHR_maintenance6` and `VK_KHR_load_store_op_none` (DXVK
     requires both; the EXT one is the same feature), so DXVK needs a
     small patch or an older version;
   * unknown until read on the headset: the core features, above all
     `textureCompressionBC` (Qualcomm's Android drivers often lack it; the
     DXT textures would then be decoded to RGBA on load) and
     `geometryShader`.
   First Quest step, then: a small probe APK that logs the Vulkan features
   and the OpenXR runtime's extensions.
5. Android and the Quest's OpenXR layer (from `hello_xr`).

## What Team Beef's Quest ports show

Team Beef's ports (QuestZDoom, JKXR, Doom3Quest, RTCWQuest, Lambda1VR,
BeefRaiderXR: `github.com/Team-Beef-Studios`) are the model for step 4.
Read in December 2026 (QuestZDoom `e7c9489`, JKXR `9c0967a`):

* **Graphics: OpenGL ES 3 and OpenXR, every one.** None uses Vulkan; the
  engines with an OpenGL 1.x renderer (JKXR's OpenJK) run it through gl4es
  (OpenGL 1.x on GLES). None of them starts from Direct3D. For this game
  that makes DXVK on the Quest a risk to test early (Meta's OpenXR runtime
  takes Vulkan apps too, but DXVK needs Vulkan features that the Quest's
  own Adreno driver may not have). The other way, a Direct3D 8 for the
  subset the game uses, on GLES 3, follows their path.
* **A small, reusable VR layer** (`TBXR_Common.cpp`, about 2,300 lines,
  shared by their ports): it owns OpenXR (instance, session, swapchains,
  the frame loop, controllers, haptics), and the engine calls a handful
  of hooks: `TBXR_FrameSetup`, then for each eye
  `VR_GetVRProjection(eye, ...)`, `TBXR_prepareEyeBuffer(eye)` (binds the
  eye's framebuffer), the engine's draw of the scene, and
  `TBXR_finishEyeBuffer(eye)`; then `TBXR_submitFrame`. The head's pose
  goes into the engine's camera (`VR_SetHMDOrientation`,
  `VR_SetHMDPosition`); the controllers become key presses (each button
  has a second meaning with the grip held) and a weapon pose for aiming.
  Menus and cinematics are drawn on a flat "screen layer" in front of the
  player. For this game: the scene drawn twice into two render targets,
  each with its eye's projection; the game's camera from the head; the
  gun from the right controller.
* **PC VR first.** JKXR has the same layer twice, `android/` (GLES) and
  `windows/` (desktop GL), and ships PC VR builds too. Here: the Linux
  build with OpenXR (SteamVR or Monado, the Quest through Link) lets the
  VR work be done and tested on a PC before the Quest.
* **Packaging:** a `NativeActivity` with the game as a `.so`, the Android
  NDK, the OpenXR loader as a prebuilt library; the manifest has the
  category `com.oculus.intent.category.VR`, `com.oculus.supportedDevices`
  and needs GLES 3.1. No game data is shipped: the player copies their own
  files to a folder of the headset, as this project's install already
  asks.
* **Licence: their code is read, not copied.** Team Beef's code is GPL
  (QuestZDoom GPL-3, JKXR GPL-2). GPL code linked into one program with
  this game's code could not be distributed: the GPL would ask for the
  whole program under the GPL, and this fork cannot license upstream's
  code, nor NovaLogic's resources, under it. Their engines are GPL
  themselves (id Tech, OpenJK); this one is not. The VR layer is therefore
  our own, on Khronos' `hello_xr` sample (OpenXR-SDK-Source,
  Apache-2.0: Android, OpenGL ES, Vulkan and Linux desktop paths, and an
  `AndroidManifest.xml`), which can be used here with its licence notice
  kept. Team Beef's design (above) guides it.

## Notes

* DXVK Native defines `__stdcall` and `WINAPI` as nothing, so on Linux
  every function, COM methods too, is cdecl. Inline assembly of the game
  that calls a `__stdcall` function by hand would need a look.
* DXVK's `MEMORYSTATUS` has 2 of the 8 fields; `src/platform/linux/include/windows.h`
  renames it out of the way.
* `u_long` is glibc's (64 bits on 64-bit Linux); Winsock's has 32 bits.
  It matters for `ioctlsocket` only, in step 3.

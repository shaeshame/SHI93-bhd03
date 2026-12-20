# dfbhd.exe: how the game is reconstructed

This file gives what we know about the retail `dfbhd.exe` that decides how
its source is written and built. Read it before you work on the game. The
method is that of `ext/tools/guides/` (start with `02_the_loop.md` and
`16_tu_mapping.md`); this file gives the facts of this binary.

## The image

* Linked on 14 January 2004 with link 6.00.8447. No base relocations, no
  PDB path. Only a few error messages give the name of their source file
  (`ammodef.cpp`, `animmap.c`, `bonefile.cpp`, `bone.cpp`, `powerup.cpp`):
  use these names. RTTI names are the C++ library's only.
* `.text` 0x401000..0x5e485a. The game's own code is 0x401000..0x5c1c1f
  (`progress/targets.py`): D3DX is inside it at 0x578440..0x5a89a0, and
  the static C runtime and C++ library follow it. `_text`
  (0x5e5000..0x60f1a0) and `_TEXT` are the sections of hand-written
  assembly objects (not scored yet).
* `.data` 0x61f000: initialised to 0x664000, then `.bss` to 0xf67905.
* The entry point is libcmt's `WinMainCRTStartup` (0x5c4f8b). `WinMain` is
  at 0x569e60: it fills a `WNDCLASS` ("NLGAMECLASS"), starts a multimedia
  timer (0x568f60) and runs the game inside `__try`.
* The C++ constructor table (`.CRT$XCU`) is 0x61f000..0x61f338: 205
  entries in about 80 groups. Each group starts the globals of one object.

## The compile flags

`/nologo /MT /W3 /GX /O2 /Oy- /Ob2 /G6`, with Visual C++ 6.0 SP5 (cl
12.00.8966). The evidence:

| Flag | Evidence |
|---|---|
| `/MT` | the image links libcmt.lib (`libscan.py` finds 406 of its functions) and imports `CreateThread` |
| `/GX` | `__CxxFrameHandler` and 315 exception funclets |
| no `/GR` | no type name of the game's own classes |
| `/O2` | 16-byte aligned functions padded with 0x90 |
| `/Oy-` | frame pointers (`push ebp; mov ebp,esp`) in leaf functions with arguments |
| `/Ob2` | `InitAction` (0x4010b0) is inlined into `FindAction` and also called from other objects: it is not an `inline` function of a header, thus the compiler inlined it by itself |
| `/G6` | the instruction order: `action.cpp`'s functions are identical only with `/G6` |

The Rich header also has 21 objects of cl 12.00.8799 and 13 objects
without a `@comp.id` (8 of them are D3DX's Intel-compiled SSE objects).
Build 8799 is **Visual C++ 6.0 SP4**: `ext/toolchains/msvc-6.00-8799`
(a test object's `@comp.id` is 0x0a225f). To compile an object with it,
name its base name in `SP4_FILES` in `build/build.mk`; for a one-file
test, `CL_REV=8799` with `build/env.sh`'s `run_cl`. Which objects are the
21 is not known yet. A test compiled every source file of dfbhd with SP4:
no function that is near with SP5 became identical, and 5 identical
functions changed. Thus the 21 objects are not among the sources written
so far, and SP4 does not cause the near functions. `IBGL.dll` also has 13 C objects of 8799: probably
a static library of NovaLogic's that both link. In `dfbhd.exe` the game
code that the link put after `d3dx8.lib` (0x5a89a0..0x5c1c1f) is library
code too, and is the first place to test. "The libraries after D3DX"
(below) gives the evidence: the network library 0x5baaf0..0x5c1c1f is the
best candidate.

## The build while the game is incomplete

`src/dfbhd/dfbhd.dsp` builds a static library (`dfbhd.lib`) of the
objects that exist, because an incomplete game does not link.
`progress/targets.py` scores those objects as `partial_objs`: each
function is searched for in the retail image. When all objects exist, the
project becomes the "Win32 Application" that links `dfbhd.exe`.

## Run the game and compare it with retail

`make link` links our `dfbhd.exe` (`build/link.sh`). Stubs replace the
functions and globals that are not written. `make run` runs it under
Wine on a virtual display, and `make run EXE=retail` runs the retail
executable in the same environment (`build/run.sh`). Each run keeps a
screenshot every 10 seconds in `out/run/`.

`make modern` compiles the modern build (`/D DFSRC_MODERN`, the
decisions of `docs/MODERN.md`) in a copy of the sources,
`out/build-modern/`, and makes a game directory, `out/dfbhd-modern/`:
hard links of the installed game, the movies of the disc in `dfbhd/`,
our `dfbhd.exe` and `linux-run.sh`, which plays it with Wine.
`make debug`, `make modern-debug` and `make game-dir` (the release build)
do the same (`build/variant.sh`). `make run EXE=out/dfbhd-modern` runs a
game directory on the virtual display.

Identical functions do not prove that the game runs. The score masks
the relocations, and thus does not see an error in the size or the
layout of a global. To find such errors:

1. `build/memdiff.py --static` compares the initial values of the
   globals in the two files. Each global of our map gets its retail
   address from the data references (`out/progress/datarefs.csv`) or
   from the `// 0xADDR` comment of its definition. A retail value that
   our file does not have is a missing initialiser.
2. `RUN_DUMP=1` (`build/run.sh`) writes the loaded image of the running
   game to `out/run/mem.bin`. `build/memdiff.py <retail mem.bin> <our
   mem.bin>` then compares the values of the globals while the game
   runs. A value that is different in ours can show a write past the
   end of a global that is too small.

The first fix found this way: `g_MnuGhwState` (`menures.c`) had 0x20
ints, but the copy of the GHWCAPS writes 0x21 ints. The last int went
into `g_MnuScaleY`, the next common in our link, and each image of the
menus had a height of 0: the screen stayed black. With 0x21 ints the
main menu is the same as retail's, pixel for pixel.

A second fix: the table of the material colours (`matcolor.h`). The
stages of the models name the colours 0..10 by index (`SetStageLight`,
`mdtcache.cpp`), but our `g_MatColorTab` had only the colours 0..4. In
retail the entries 5..10 are the next globals: 0xb80810, the ambient
colour 0xb80820 and `g_Material` 0xb80830. `MakeStageDesc` (`gpm.cpp`)
gives the colour 10 (the emissive colour of `g_Material`) to
`D3DRS_AMBIENT`, and the colour 6 to the emissive colour. Our link read
other globals there, thus the ambient light of the models was black: the
houses, the vehicles and the weapon of the player were too dark. Now
`g_MatColorBlock` holds the 11 colours in retail's order. To find this,
a trace of the Direct3D calls (`WINEDEBUG=trace+d3d8`) of retail and of
our build was compared: retail set `D3DRS_AMBIENT` to 0xffffff, ours to 0.

### Globals that are smaller than the retail object

The cause of the two fixes above is one class of error. Retail has one
object (a structure or an array), but our source declares separate
globals, or an array that is shorter than the object. The code stays
identical, because the score masks the relocations. But when the game
runs, an index after the end of our array, or a clear or a copy of the
retail object, reads or writes other globals of our link.

Use these methods to find the errors:

1. `build/dataextent.py` (`make progress` runs it). For each identical
   function, it reads each DIR32 operand two times: in our link and in
   retail, at the same offset. Our operand gives our symbol (from the
   relocation of our object) and the offset into it. The retail operand
   gives the retail address. Then it writes these lines:
   * `PAST`: a read or a write at a constant offset at or after the end
     of our symbol. The size of a symbol is the distance to the next
     symbol of our map.
   * `BEFORE`: the same, before the start of our symbol.
   * `MERGED`: one retail address that two of our symbols reach. In
     retail it is one object, or our source gives a global the wrong
     address.
   * `SPLIT`: one symbol of ours that reaches two retail objects (the
     retail address minus our offset is not the same at each access). In
     retail they are two globals; our source gives them one name.
   * `SPAN` (a sign only): a symbol with an index register (or whose
     address the code takes) that is smaller than the space to the next
     known global in retail. The `// 0xADDR` comments of the source give
     more retail addresses.
   * `END` (a sign only): an address after the end that the code does not
     read, usually the end of a loop over a field of an array.

   `make progress` fails on a `PAST`, `BEFORE`, `MERGED` or `SPLIT` line that
   `progress/dataextent-known.txt` does not list. The signs go to
   `out/progress/dataextent.txt`. Examine a `SPAN` line in this sequence:
   find the retail instructions that refer to the space after our end
   (no reference: the space is part of the object, or it is padding);
   then find the limit of the index (a `cmp` before the access, a
   `rep stos` count, a loop end).
2. Two definitions with the same `// 0xADDR` comment: one of them is
   not the retail object (`g_HitMat`). A near function does not go
   through `build/dataextent.py`, thus only the source shows this.
3. `ext/tools/structscan.py`: the clears, copies and loops of retail
   that hold the starts of more than one of our globals.
4. `build/memdiff.py --static`: an initialiser that our table does not
   have, for example the end entry of a table.
5. `build/memdiff.py` with two dumps (`RUN_DUMP=1`, `build/run.sh`, at the
   main menu): a pointer or a value that is in a different global of
   ours. This finds a count that the static methods cannot see.

The objects that were fixed with these methods:

| Object | Retail | The error | Found with |
|---|---|---|---|
| `g_MnuGhwState` | 0x21 ints | 0x20 ints | dumps |
| `g_MatColorBlock` (`matcolor.h`) | 11 colours, 0xb807c0 | 5 colours | Direct3D trace |
| `VIEWPORT` (`g_Viewport`) | 0x18 bytes: the size and the clip; 0x9f72d8 is a separate flag | 8 bytes: the clip went into `g_GameStats` | `PAST` |
| `g_SeedB`, `g_SeedC`, `g_SeedD` | 0xe934f4, 0xe934f0, 0xe934fc | wrong addresses: the generators got other seeds | `MERGED` |
| `g_ShadowTarget2W`, `g_ShadowTarget2H` | 0xe142a4, 0xe142a8 | the names crossed in `CreateShadowTarget2` | `MERGED` |
| `g_ScorchHeap` | a `HEAP`, 0x7c bytes | 0x18 bytes | `SPAN` |
| `g_GStates` | 256 entries (0x5c00 bytes) | 16 entries | `SPAN` |
| `g_PilotName` | 0x80 bytes (`initloadgame` writes more than 0x10) | 0x10 bytes | `SPAN` |
| `g_ScoreVars` | 30 entries, the last has a NULL name | 29 entries, no end | `memdiff.py --static` |
| `g_NwGate` (`nwgate.h`) | one object of 0x194 bytes | a stub and 4 separate globals (`g_StatusLobby` ...) | `structscan.py` |
| `g_Pffs` | 7 entries; `g_95b804` is entry 4 (exp1.pff) | 4 entries, and `g_95b804` separate: the menus did not see Team Sabre | dumps |
| `g_HitMat` (`hud.cpp`) | 0xbf6b84 is `g_DamageTex.mat` | a separate global that nothing set: no marks of the hits on the radar | the tour (docs/TOUR.md) |
| `g_9f1f62` in `ScriptInit` | the file of the mission (0x9f1f62) | `g_MissionName`, the title (0xd0c650): the `.wac` script of the mission did not load | `SPLIT` |
| `g_PlayerLines` in `CmapPlayers` | 24 lines | 32 lines | `SPLIT` |
| `g_FadeLines1`, `g_FadeLines2` (`hudmisc.cpp`) | the logs 2 and 3 of `g_TextLogs`, one line before them (0x875f88, 0x87738c) | two arrays of their own that nothing wrote: no message of the game on the screen | the tour |

`build/dataextent.py` uses the pairs of the scorer (`pairs.csv`). The
scorer can pair two functions that have the same bytes the wrong way
(`SeedRandomB` and `SeedRandomD`): then a `MERGED` line is false. Such a
line is in `progress/dataextent-known.txt`, with the reason.

## Facts of VC6 that decide the layout

These were proven on this project's binaries. Use them when you write a
file.

* Functions that are not `static` are emitted in source order. A `static`
  function is emitted after its first caller.
* The order of a file's `static` variables comes from their names, not
  from their declarations (`src/CMPRSSH1/cmprssh1.c`).
* C: uninitialised globals are communal and go after the runtime's
  `.bss`. C++: they are normal `.bss` definitions of their object.
* A function's string literals are put in `.data` in the reverse order of
  their use. The case bodies of a `switch` are emitted in source order.
* The constructor of a global object is emitted where the object is
  defined.
* A global of a class with an empty inline constructor (`D3DXVECTOR3`,
  `D3DXMATRIX`) has an initialiser that is only `ret` (`particle.cpp`:
  `g_PtlViewDir`, 0x54b480, after those of `g_PtlLightDir` and
  `g_PtlAxis`). An array of such a class has an initialiser that calls
  the vector constructor (`??_H`). Thus an object whose initialisers are
  all `ret` has no array of such a class.
* C: a global with the initialiser 0 is in the `.bss` of its object, not
  communal (`memmgr.c` `g_MemDebug`). `joystick.c` thus gives `g_JoyCaps`
  and `g_JoyState` the initialiser 0 (their place is not proven yet).
* Locals: scalars first in declaration order, then aggregates. Locals of
  disjoint blocks share stack slots.
* The NAMES of the locals can set the order of their stack slots; the
  order of their declarations does not (`rounds.cpp`: `FireRound` and
  `FireCone` are identical with the names `sn`, `cs`, `sn2`, `cs2` and
  near with `a`, `b`, `c`, `d`). When two stack slots are exchanged and
  no other thing is different, try other names.
* VC6 makes `a * c + c` (one constant twice) into `(a + 1) * c`. A cast
  of the product (`(double)(a * c) + c`) keeps the multiplication and
  the addition (`cinema.cpp`: `CCameraMove::Update`).
* A dead use of a value in a branch that only the back end removes
  (`{ int t = 0; if (t) Trace(v); }`, as the dead pointer increments of
  guide 10) stops VC6 from folding `p - (a - k)` into `p - a + k`
  (`render.cpp`: `FindRenderItemAxis`).
* A `volatile` store keeps its place before the loads that come after it
  in the source (`powerup.cpp`: `PowerupObject`, the store of -1 before
  the load of the model).
* At `/Ob2` VC6 also inlines a function that is defined later in the
  file (`action.cpp`: `StartFade` 0x401230 and `SoundSetAction` 0x401290
  are inlined into `DefaultAction` 0x401100, which comes before them).
* The link folds identical functions (`/OPT:ICF`): a function that has
  the same bytes as another one has no copy of its own, and all calls go
  to the one copy. The game and the network library share some: the
  network library's `netsock_ClientPlayerInfo` (`return 0`) is the game's
  0x44dbe0, and its `NetMutex::Unlock` is the game's 0x446eb0 (the game
  and the network library have the same mutex class). Thus a function
  that has no address can be a folded copy: search the image for its
  bytes.
* A list walk `for (b = first; b; b = b->next)` with a `break` in its
  body ends with `jne top; jmp exit`. When retail ends it with
  `je exit; jmp top`, the source tests the pointer again after the
  step: `while (b) { ...; b = b->next; if (!b) break; }` (`memmap.c`
  `mm_Dump`).
* The order of the assignments (not of the declarations) decides which
  dead parameter slots the address-taken locals get. `hud.cpp`
  `DrawHudQuad`: `x0 = x; y0 = y; x1 = ...; y1 = ...;` gives retail's
  slots, `x0, x1, y0, y1` does not.
* A value that is stored last in the source can also be stored last in
  the code: `hud.cpp` `DrawHudQuadAt` sets `v[0].diffuse` just before
  the call, after the other vertex fields (retail stores it after the
  pushes of the arguments).
* A countdown loop on a new variable (`for (j = n - 1; j >= 0; j--)`)
  keeps an explicit `test` of the start value; the same loop on `n`
  (`for (n--; n >= 0; n--)`) uses the flags of the `dec`
  (`tokfile.cpp` `HexValue`).
* A loop that leaves through `goto` to a label after the code that
  follows the loop can give other registers than a loop that does the
  work and returns in its body (`particle.cpp`
  `_ParticleManager::AddTexture`).

* The zero stores of `memset(a, 0, 8)` on global arrays use eax, ecx and
  edx in turn, by statement order. The order of the stores (and thus of
  the arrays at the relocations) follows the source order of the
  memsets, also when exematch masks the relocations: check
  out/progress/datarefs.csv (`InitVertexShaders`, 0x52e830).
* In a loop, `if (out) { ... } else break;` and `if (!out) break; ...`
  give the same code, but the order of the epilogue blocks after the
  loop changes (`ScanTargets`, 0x4c2790).
* VC6 keeps a load through a pointer parameter (`*sel`) in a register or
  a stack slot for the whole loop when the loop does not write memory.
  When retail loads it again in each iteration, read it through a
  `volatile` pointer (`NextLoadout`, 0x45f440).
* Two `int n = field; n += param;` blocks with the same tail are merged
  by VC6 (a jump into the other block), but `param += field;` blocks are
  not (`CDataBuf::Seek`, 0x446960).
* `if (x1 - x0 || y1 - y0)` gives `sub` and `jne` (the register of the
  value is lost, thus it is read again from its slot); `if (x1 != x0 ||
  y1 != y0)` gives `cmp` (`DrawViewLine`, 0x52d600).
* A local is computed where it is declared. An expression that is written
  two times (`/ (s->max - s->min)`) is computed one time, at its first
  use (`PlaceThumb`, 0x4296e0). Use this to move a computation.
* In `DrawUserPointLabels` (0x50b050) the order of the declarations does
  not change the stack slots of the spilled locals.
* An inline search that returns a pointer (`return pl;` ... `return 0;`)
  keeps a test of its result in the caller. When retail does not test the
  result, the inline function returns 1 or 0 (`srvgame.cpp`
  `PlayerKilledPlayer`, 0x4a60a0).
* The test of the result of an inline function that returns a pointer
  can give a redundant `je; jne` pair (`dlgitems.cpp` `AttachPoint`,
  0x441800, with `PlaceModel`).
* A `switch` with two cases that have code gives a chain of tests. When
  retail has a jump table, the other cases are not empty: a dead use
  (`MSGTRACE`) in them keeps the table (`clientmsg.cpp` `MsgDoor`,
  0x421360).
* A loop on a string with an index (`for (i = 0; text[i]; i++)`) gives
  `cmpb $0,(%esi)` before the loop and a load of the character again in
  the body; a pointer loop keeps the character in a register
  (`clientmsg.cpp` `BuildKeyMsg`, 0x423370).
* A dead store of a call result (`r = f();` and r is not used) is kept
  in a dead parameter slot when the local is `volatile` and in its own
  block (`powerup.cpp` `LoadPowerups`, 0x48b430).
* `i = 0;` as a statement before the other set-up of a loop (and
  `for (; ...)`) can change the registers of the set-up
  (`ainode.cpp` `FindNodeLink`, 0x407470).
* `(GetTickCount() + rand())` calls `rand` first. When retail calls
  `GetTickCount` first and keeps its result in a register, the source
  puts it in a local first: `t = GetTickCount(); x = (t + rand()) % n;`
  (`srvgame.cpp` `ServerInit`, 0x4a49b0).
* VC6 merges the same statements at the end of the two branches of an
  if/else (an inline call too). When retail has the code two times, put
  the statements in each branch, with the statement that follows them
  (`ServerInit`: `SetSendRate(host); host->unknownaee38 = 0;`).
* A copy of a function at the end of its file (a test of source forms)
  can get another order of its stores than the function in its place
  (`credits.cpp` `PlayBink`, 0x4d6750: the stores of desc). Test the
  last candidates in the place of the function.
* `while (1)` and `for (;;)` can give different code: with `for (;;)`
  VC6 put a copy of the loop head (two calls and a test) at the end of
  the loop; with `while (1)` the loop jumps back to its head, as retail
  (`PlayBink`).
* Before you work a near function, compare it with the identical
  functions of the same file that do almost the same thing: their source
  form is often the answer (`farp.cpp` `FarpBays`, 0x447f20, has the form
  of `FarpBays1` and `FarpBays5`).
  The twin can be in another file. To find it, compare the mnemonics of
  the retail near function with those of all identical retail functions
  of about the same size (a ratio of 0.8 or more). This found the forms
  of `str_Hex` 0x567c70 (`sysinfo.cpp` `HexNumber`: `return v` in the
  loop, then VC6 pushes ebx at the entry), `net_StrCopy` 0x5bfb40
  (`mutex.cpp` `StrCopy`: `if (!src) { *dst = 0; return; }`) and
  `SpawnPointEffectsN` 0x55d020 (`SpawnPointEffects`).
* A pointer that retail makes after the test of a loop and keeps in a
  dead parameter slot (`mov 0x18(%ebp),%ecx; mov %ecx,0x14(%ebp)` after
  the `jle` of the loop) is the strength-reduced form of an index: the
  source writes `out[count] = e`, not a pointer local `o = out; *o = e;
  o++` (`ptlfiles.cpp` `SpawnPointEffectsN` 0x55d020).
* `for (more = A && B; more; more = A && B) { }` with a flag also made
  `cfg_CountKeys` 0x565320 and `cfg_ReadKeys` 0x565470 identical: `if (A
  && B) do { } while (A && B);` gives the same code, but pushes esi and
  edi after the first tests.

* The order of the cases in the source sets the order of the code of a
  `switch`, not the order of the jump table: retail's order (cases 2, 3,
  4, 1) is the source order (`dfbhdmed` `med_Undo`, 0x42e640).
* `if (a == b)` and `if (b == a)` give a different operand order of the
  `cmp` (`dfbhdmed` `med_FixUndoIndices`, 0x42f1f0).
* `if (&g && g.f)`, with g a global struct, keeps the test of the
  address (`mov $g,%eax; test %eax,%eax`): VC6 does not fold it
  (`dfbhdmed` `med_42fe80`).
* One local for two calls of `CheckMenuItem` (`f = x ? MF_CHECKED : 0;`)
  gives retail's register use; an expression in each call does not
  (`dfbhdmed` `med_CheckMenus`, 0x42a9c0).

* `x -= k` gives `sub $k`; a new local `n = x - k` gives `add $-k`
  (`connect_HandleJoinReply`, 0x5c0a70).
* A function with a result type and no `return` at its end is a bug of
  our source. VC6 warns C4715 ("not all control paths return a value")
  or C4716 ("must return a value"); in C also C4033 (`return;` in an
  `int` function). The result is the value that `eax` holds, and VC6 can
  drop the epilogue, so that the end falls into the code after it
  (`keyremap.cpp` `pumpctrlremap` 0x4e2a40 hung the game). A check of
  all the builds (a full build of all the projects, `dfbhdlc.exe` with
  `/D DFSRC_LC`, and `dfbhd.exe` with `/D DFSRC_MODERN`; each file is
  compiled with `/W3`) found two more functions. `df4oed` `ReadAse`
  0x42a910 had no `return` at its end; retail returns 0 there (`xor
  %eax,%eax`), and the callers test the result: fixed. `aiteam.cpp`
  `LoadTeams` 0x40ee50 hid C4716 with a `#pragma warning`; retail sets no
  result and the caller does not use it, thus it is now `void` (still
  identical). After these fixes, no build gives C4715, C4716 or C4033.
  C4035 ("no return value") is for the functions of inline assembly that
  return their result in `eax`: those are correct.
* The swap of two pointers sets its own stack slots: `t = other; other =
  cur; cur = t;` is not the same code as `t = cur; cur = other; other =
  t;`. With the locals in the order of retail (the matrix, s, c, t, cur,
  other) and `cur = &r; other = m;` before the memset, `PlaceMatrix`
  0x55eee0, `PlaceMatrixEx` 0x55f260 and `RotateMatrix` 0x55fe00 are
  identical.
* In a switch, a case that ends with `return` after `g = v;` stores the
  constant of the case; a case that ends with `break` before `g = v;`
  after the switch gets a copy of that tail and of the epilogue, with v
  stored from its register (`SetVertexBlend` 0x4ffbe0).
* A dead use of the ADDRESS of a local (`{ int t = 0; if (t) f(&ret); }`,
  f not defined) keeps the local in its stack slot, as an address-taken
  local (`CAIBrain::Think`, 0x409900: a bool that retail loads with
  `mov -4(%ebp),%eax; and $0xff`).
* A store through a pointer to a field (`int *z = &obj->pos.z; *z += a;
  ... *z -= b;`) keeps the store of the add and a `sub` in memory after a
  char store through obj; with `obj->pos.z` VC6 joins the add and the sub
  (`AnimMove`, 0x481090).
* A `volatile` read of a field gives retail's second load of a value that
  VC6 otherwise keeps in a register (`DrawWeaponView`, 0x488a10).
* A field that is set two times keeps only the second store, at its place
  in the source: use this to move a store that an inline function makes
  (`CmapWeapons`, 0x42d530).

* `x -= 0x400` on a local gives `sub $0x400`. `obj->f -= 0x400` on a
  field gives `add $0xfffffc00` (load, add, store), also when VC6 keeps
  the value in a register after it (`Ele1Update`, 0x467470;
  `SinkObject`, 0x46d520).
* VC6 can change the order of the operands of a float product. Through
  a pointer local (`float *a = m->m; a[5] * a[10]`) it loads `a[10]`
  first; through the parameter (`m->m[5] * m->m[10]`) it keeps the source
  order (`FMatrixInvert`, 0x55d920).
* A loop that fills `array[n]` (n counts the entries written) is not
  the same as a pointer `l = array; ...; l++`: VC6 gives the pointer that
  it makes from `array[n].field` another bias (the first field, not +8)
  and tests it against the end in place of `n >= max`. When retail's
  pointer has another bias, write `array[n].field` (`Unknown4e34e0`,
  0x4e34e0, identical; `LoadKeyDefs`, 0x4e45c0).
* Retail can store a value in a stack slot and load it again at once
  (`mov %eax,-0xc(%ebp); mov -0xc(%ebp),%eax`) before an inline call:
  the source copies the value into a local that VC6 keeps in memory, and
  gives that local to the inline function (`k = v.y; v.y = FixedDiv(k,
  dist);`, `RenderItemForce`, 0x526d20).
* A field in the wrong place gives a function that is identical in
  try.sh and near in the linked score. `SetGameOptions` (0x4dcbd0)
  copies `AltLockType` to `g_9f210c`; `out/progress/datarefs.csv` showed
  the swapped operands.

* A loop whose test block is reached by the entry and by an
  unconditional back edge (not rotated) comes from `while (1)` with the
  test as a `break` on a named value: `int left = max; if (left <= 1)
  break;` (`str_ReadLine`, 0x567b50), or the test after an assignment
  that the loop needs (`e = p; if (p >= end) break;`, `LoadText`,
  0x4f81a0). `while (max > 1)`, `for (;;)` with the test as a `break` and
  a backward `goto` give the rotated loop.
* A `char` parameter in the prototype drops the `and $0xff` of an
  argument `v & 0xff`. When retail keeps it, call the function through a
  cast to a type with `int` parameters (`ScriptSpeech`, 0x494400; the
  same as `missiondlg.cpp`).
* A store of an element of a global array written `g_VBs[g_NumVB].f = v`
  gives `mov v,base+f(%eax)` (the base in the displacement); a pointer
  `e = &g_VBs[g_NumVB]` gives `lea` and short displacements
  (`CreateModelVB`, `gpm.cpp`).

* `f(g(a, b), k)` pushes `k` before the arguments of `g`. When retail
  pushes `k` after the call of `g`, put the result of `g` in a local
  first (`LoadHudTex` 0x502d10).
* A second read of the same field that retail does from memory (after a
  store of a byte of the same object, or in the second compare of
  `a == 1 || a == 2`) is a `volatile` read in our source (`FireAction`
  0x4c98f0, `NewVehAI` 0x44b6a0).
* A loop on an index into a global array of structures
  (`for (n = 0; g_TsdNames[n].name; n++)`) gives retail's register for
  the strength-reduced pointer and its test before the loop; the same loop
  on a pointer (`t = g_TsdNames; t->name; t++`) does not (`TsdIndex`
  0x53d1d0).
* The order of simple assignments from parameters (`x = x1; y = y1;
  start = text;`) sets the registers of the loads; try all orders
  (`DrawWrapped` 0x428be0). There, one local for the result of the two
  branches (`if (nowrap) len = n - 1; else if (...) len = n - 1;`) also
  gave retail's stack slots.
* The zero registers of the stores of `joy_Select` (0x56a940) come in the
  order of the statements: the byte stores first (eax), then the two
  `memset`s of 16 bytes (ecx, then edx).
* A branch with its own `return` that retail places first:
  `if (fail) { ...; return 1; } ...; return 1;` (`Unknown4e1b90`
  0x4e1b90). A `goto` to a label at the end, or the `if` with an empty
  arm, gives the other block order.

* A product of globals is loaded in the reverse order of the source:
  `g_ImgWidth * g_ImgHeight * g_ImgBits` gives `mov g_ImgBits; imul
  g_ImgHeight; imul g_ImgWidth`. The try.sh compare masks the
  relocations, thus only the linked score (out/progress/datarefs.csv)
  shows the wrong order (`pcx.c`: `bmp_Read32` 0x56db10, `bmp_Flip`).
  The same is true for a chain of assignments: `a = b = 0x200;` stores
  b first; write `b = a = 0x200;` to store a first (`shaders.cpp`
  `InitShaderCaps` 0x52a910, `sndbank.c` `StreamMusic` 0x560eb0).
* A char read through a wider type in a loop test
  (`while (*(short *)text & 0xff)`) is not joined with the reads of the
  same char in the body: it gives `cmpb $0,(%esi)` at the test and a new
  load at the top of the body (`grm.cpp` `CountLines` 0x4f6fa0).
* `memset(p, 0, sizeof(*p))` on a scalar keeps the pointer in a
  register (a `lea`, then a store through it); `*p = 0` puts the
  address into the store (`keyremap.cpp` `remap_SetKey4` 0x4e3270,
  `remap_SetButton` 0x4e32f0).
* `s = string_Find(...); f(name, s->text, k1, k2);` with a local makes
  VC6 call string_Find first, push the other arguments after it, and
  remove all of them with one `add esp` (`keyremap.cpp`
  `select_control` 0x4e28d0).
* An expression that is written again at each use, in place of a local,
  can change which value VC6 tests and keeps (`actor.cpp` `FindActor`
  0x41a7b0).
* `if (c) x = A; else x = B;` in place of `x = c ? A : B;` can change
  the order of the stack slots (`hud.cpp` `DrawTargetMarks` 0x503880).
  A local copy of a global (`t = g_x`) can change the registers of the
  whole function: use the global directly when retail loads it again.
* A `nop` after a `jne` in retail comes from `if (!x) __asm nop;`
  (`clientmsg.cpp` `Unknown4240c0` 0x4240c0).
* A test `> 0` of an unsigned short field gives `jbe`.
* The place of one chain assignment changes the stack slots of the
  float locals: `v[0].diffuse = v[1].diffuse = ... = color;` as the last
  statement gives retail's slots, two statements (one early, one late)
  do not (`hud.cpp` `DrawHudQuad` 0x502a60).
* Locals that the `__asm` blocks use get their stack slots by their
  scope: one `work` and `count` in each block of a function, not one for
  the whole function, gives retail's slots (`pcx.c` `pcx_Load` 0x56d4c0).
* `strcpy(d, s)` and `memcpy(d, s, strlen(s) + 1)` give other inline
  code: memcpy keeps s in esi for the copy, strcpy makes it again from
  the end of the scan (`image.c` `image_Parse` 0x576a00).
* `#pragma function(memcpy)` around one function gives a call of
  memcpy where retail calls it (`memmap.c` `mm_Realloc` 0x56ef80).
* The step of a pointer as the last statement of the loop body, not in
  the `for` (`v++`), changes which induction gets the dead slot of a
  parameter (`mdtcache.cpp` `Unknown4fcbf0` 0x4fcbf0).
* A pointer passed again as `HELIOF(obj)` to an inline function, not the
  local `h` with the same value, keeps the tests of the inline body that
  VC6 removes when it knows the value (`helicopter.cpp` `RearmHeli`
  0x43b080, `ToggleWings`).
* A test written as a separate first local (`first = o; while
  (o->x) { ...; o = next; if (o == first) break; }`) moves the copy of
  the head after the tests (`triggers.cpp` `TriggerWaypoints` 0x444d90).
* A memset of an array that is really a field of a global structure
  (`g_PlayerState` + 0x48c) makes VC6 read the other fields of that
  structure again after it; a memset of a separate global does not
  (`helicopter.cpp` `ClearKills` 0x43ac90).
* A short field read zero-extended into an `unsigned int` local and
  used as `(unsigned short)` gives `xor eax,eax; mov ax,...; cmp ax`
  and an `and $0xffff` before the compare with the count
  (`aitask.cpp` `_AITaskGuard::Update` 0x409f50).
* Retail branches for the last test of a chain of returns and jumps
  back to an earlier identical return, where the usual source gives a
  setcc. The source form: one more test that has the same result as the
  last return (`if (hr == X) return -2; if (hr == Y) return -1; return
  -1;`). This made `dplay.cpp` `dplay_Enum` and `dplay_Host` identical.
  `helicopter.cpp` `Approach` is the same class (not done).
* The stack slots of locals whose address is used are in the sequence
  of their use counts. Cleanup that is written again in each early
  return (each failure with its own `Release` calls and its `return`,
  which VC6 then merges) changes the counts and the scratch registers
  (`dplay_GetModemName`, `dplay_Init`).
* One early `return` for each test, not nested `if`s, makes VC6 push the
  saved registers in the prologue (`dplay_EnumCallback`).
* The tree of a `switch` depends on all its cases. Cases with a dead
  body (`id = ...; break;`) for every DPSYS_ message give the root test
  of retail (`dplay_SysMessage`). A case that is only `break;` has no
  effect.
* A dead use of the address of a local (`{ int trace = 0; if (trace)
  PlaceTrace(&flags); }`) keeps the local in a stack slot where VC6
  otherwise reads the field again (`units.cpp` `ServerAddPlace`).
* `if (a) { X } if (b) { X }` and `if (!a) { if (b) { X } } else { X }`
  give different merges of the equal blocks X with a subsequent equal
  block (`ServerAddPlace`).
* `a + (int)(E * c)` with a floating-point constant c compiles to a
  `sub` with the constant -c. This is true for all forms of the sum in
  one expression. A `float` local for the product (`f = E * c; a +
  (int)f`) gives the `add` with +c (`cinema.cpp` `CCameraMove::Place`).
* Locals that are declared in the block where they are used let VC6 put
  its integer temporaries (the operand of a `fild`) on the slot of a
  local of an earlier block. With all locals at the top of the function
  the temporaries get their own slot (`CCameraMove::Place`).
* A function that is defined `extern "C"` gets no EH frame for a `new`
  of a class with a constructor (/GX assumes that such a function does
  not throw). If retail has the EH frame, the function has C++ linkage
  (`cinema.cpp` `StartMissionEnd` 0x4ef500: the headers declare it
  `extern "C"`, which is wrong).
* `#pragma inline_depth(n)` with n from 1 to 3 gives the same inline
  decisions as no pragma; 0 stops all inlines, also that of the scalar
  deleting destructor (`delete p` is then `push 1; call ??_G`).
* Two locals that retail has in one area of the stack are a union
  (`joystick.c` `joy_Add`: DIDEVICEOBJECTINSTANCE and JOYCAPS). VC6 does
  not put two separate locals on the same area.
* A size that retail adds in two steps (`add $0x89` then `lea 1(...)`)
  comes from a local for the first sum; in one expression VC6 folds the
  constants (`joy_Add`).

* A loop that retail does not rotate (one test at the top and a `jmp`
  back) can be `while (1)` with the test as the first `break`, and the
  increments at the end of the body: `ReadLine` 0x4c20a0 (`while (1) {
  if (size <= 1) break; ... n++; size--; }`). `while (size > 1)` and
  `for (n = 0; ; n++, size--)` with the same `break` rotate the loop. A
  copy loop that enters at the test of the character is `while (1) {
  char c = *s; if (!c) break; ... }`, with `c` local to the loop
  (`CopyText` in `MsgObjText` 0x41c590).
* `-y` written in each expression and a local `ny = -y` give different
  registers (`GroundZ` 0x540900, `BlockTileFlags` 0x5407f0: `-y` in each
  expression). If you remove the local, the function is smaller for the
  inline budget: `GroundZ` then is inlined into `TerrainSight` and
  `TerrainRayMarch`. Thus `GroundZ` keeps the dead `ny = -y;`.
* `MSGREAD` on a local copy of the message pointer (`char *p = msg;`)
  and `MSGREAD` on the parameter give different schedules
  (`ServerAmmoCrcCheck` 0x49ba00: only the local is identical).
* A field that retail loads before the tests that come first in the
  source is read into a local at the start of the block
  (`CAITeam::RemoveBrain` 0x40d9f0: `int n = b->unknown14;` before the
  test of `b->obj`).
* Retail copies overlapping memory with `memcpy` (inline `rep movs`,
  forward) where `memmove` (a call) is correct (`CompactTeams`
  0x40ef30).
* A one-operand `imul` with memory operands, then `idiv`, is an inline
  assembly multiply and divide (`a * b / c` with a 64-bit product); VC6
  does not make it from C (`WaterCross` 0x4f6080, as `helicopter.cpp`'s
  `HeliMulDiv`).
* For a product of two globals, VC6 loads the right operand and
  multiplies by the left one in memory: `g_DsRate * g_DsBlockAlign`
  gives retail's `mov g_DsBlockAlign; imul g_DsRate` (`dsound_Fill`
  0x56e310).

* A float field that each operand reads through `obj->def` again gives
  `fld a; fld b; fcompp` (and `fld x; fdivr 1.0`). Read through a local
  pointer (`DEFSIZES *d = obj->def;`), VC6 compares with `fcomp mem` and
  divides with `fld 1.0; fdiv mem`, as retail does (`AddShadow` 0x534c20,
  `SHADOW::Draw` 0x533f40).
* The order of the expressions in the increment of a `for` changes the
  registers: `k++, j--` keeps the count in a frame slot, `j--, k++` puts
  it in a register (`cfg_CountValues` 0x5657f0, `cfg_ReadValues`
  0x565960). Also try the order of the increments of the outer loop.
* `a = b = x` stores `b` first. When retail stores the other field first,
  write the chain the other way round (`cfg_ParseText` 0x565b20,
  `DrawViewTarget2` 0x5361b0).
* Two buffers of two disjoint blocks share one slot; the slots of a
  following inline function's buffers then move. Retail's slots came
  from both buffers in one block (`cfg_ParseText` 0x565b20).
* `TOKENS t = Tokenize(s);` and `t = Tokenize(s);` copy the returned
  structure two times (a temporary, then `t`). Retail copies it once:
  call the function through a pointer type that returns the hidden
  pointer, `t = *((TOKENIZEFN)Tokenize)(&tmp, s);` (`ParseFile`
  0x4c6230, `ParseTextFile` 0x4c63f0).
* A loop with an exit in its middle (`if (...) return;` or `goto found`
  before the end of the body): VC6 copies the part of the body before
  the exit (or the head test) to the end of the loop. In four retail
  functions there is no copy (a jump back to the head): `Tick` 0x555170,
  `NextLitShadow` 0x535c20, `ParseFile` 0x4c6230, `GTexture::Reduce`
  0x5b7d30. No source form gives it here: `for (;;)` with a break, a
  `goto` loop, `do`-`while`, `while`, `goto` into the loop, and
  `#pragma optimize("s")` or `/Os` (much worse).
* When retail calls a text function (`MenuTextDefault`) before it pushes
  the constant arguments of the outer call, the text was read into a
  local first (`char *title = MenuText...; DrawTextBox3(..., title,
  0xff);`). When a block's buffer shares a slot that retail does not
  share, try other sizes for the buffer: the emote text of
  `DrawGameOverlays` (0x51cc20) is 0x80 bytes, not 0x100.
* The names of the locals set the order of ALL the stack slots in a
  function with `__try` (scalars and arrays together, not scalars
  first): `sys_DumpException` (0x5694c0) is identical with the names
  `v1`..`v9` (or `va`..`vi`) in the order of the declarations, and near
  with `code`, `stack`, `n`, ... (the code is the same, the slots are
  not). The order is not alphabetical and no simple hash of the name
  was found (`xa`..`xi` moves the last one to the top). When only the
  slots differ, try such a series of names.
* The names also set the order of two stack slots of the same size in
  a function without `__try`: `ArtyUpdate` (0x4d30d0) is identical with
  the locals `s` and `c` of SinCos, and near with `sin` and `cos` (the
  slots of the two change places).
* A buffer of a block that retail does not share with the buffer of an
  inlined function can be of a larger size in a block of its own: then
  both start at the top of the frame. `PlayCinema` (0x4ed780): `char
  pic[0x100]` in the else block, with LoadCinema's `path[0x80]`.
* A float constant must have retail's exact bits: `0.99997f` is
  0x3f7ffe09, retail's clear depth is 0x3f7ffe00 (1 - 2^-15,
  `0.99996948f`; `DrawViewTarget2` 0x5361b0).
* A loop over a global array from a start index in a global: copy the
  start into a local (`n = g_a34840;`) and index `g_Saves[n + i].field`.
  VC6 then folds the base and the field offset into one `add $imm` and
  keeps a pointer to the field, as retail does. A `char *` that steps by
  `sizeof` keeps the pointer minus the offset; a pointer to the record
  gives a `lea` (`pumpmpgamesearch`, `mpgame_scroll`, `searchgames`,
  `inithostgame` in `mnumain.cpp`).
* A `switch` where each case does `task = new X; task->Load(); break;`
  and one `return task;` at the end keeps 0 in esi for the constructors
  and the null tests (`CreateTeamTask` 0x40c2e0). For one shared call
  after the switch, write `default: goto done;` and `done: return task;`
  (`CreateTask`): a `return task;` in the default case is folded to 0.
* Write the tests that each end in the same macro as separate `if`s, not
  as one `||`: this gives retail's place of the merged copies
  (`BounceObject` in `bms.cpp`).
* `memcpy(d, s, strlen(s) + 1)` is a different inline copy from
  `strcpy(d, s)` (`init_3di` in `menuctrl.cpp`).
* A local initialised in its declaration before an array initialised
  to `{0}` gives the order of the zero stores (`searchgames`).
* `x = c ? K : v;` gives another schedule than `x = v; if (c) x = K;`
  (`ff_SetShake` in `reverb.c`).
* For a nested call `f(a, g(x, y) + 4, &e)`, put the result of g into a
  local first: this gives retail's deferred stack pops and order of the
  pushes (`RoundHitWater` in `glass.cpp`).
* Locals whose address is used (SinCos outputs) get their slots from the
  block of their declaration, not from their names (`HeightAt`).
* A field that the default constructor sets two times moves its store
  after the store of the vtable (`_AITaskGuard` in `ai.h`).
* A dead use of the address of a parameter (`{ int trace = 0; if (trace)
  Trace(&out); }`) makes VC6 read the parameter from its stack slot at
  each use, as retail does (`FormatTime` 0x4e7210).

* VC6 joins two identical `return f(...)` calls (a jump into the other
  copy). A dead `FILETRACE(0)` after the last `return` keeps the two
  copies apart, as retail has them (`file_SeekEx` 0x564670, as
  `file_ReadEx`). `FILETRACE(&offset)` there does not.
* The inline budget: when retail calls the LAST of many uses of an inline
  function (`MenuText`: 13 inlined, the 14th called in `SetObjectNames`
  0x4bc7b0), dead locals in the CALLEE stop it (three `int dd = (int)key *
  2;` in `MenuText`; four stop two calls). 24 dead locals in the caller
  did not change the decision. Check the other callers in the file: they
  must stay identical.
* A function that retail declares with a return type but that returns
  what is in eax has no `return` statement: `#pragma warning(disable:
  4716)` before it (C4716 is an error by default) (`LoadTeams` 0x40ee50).
* Retail's pointer with a bias (`lea 0xc(%ecx),%esi`, then `-0xc(%esi)`
  for the first field) in a loop over an array of structures comes from
  an index `s[i].field`, not from `s++` (`LoadTeams` 0x40ee50; `SaveTeams`
  with an index `k` that only goes up for some entries).
* A value that each branch of an if chain computes (`digit = v / 100 %
  10;` in each branch), not a common `n` and one `digit = n % 10;` after
  the chain, gives retail's registers (`DrawLoadScreen` 0x4b8ba0).
* The unrotated loop of `while (1) { if (n <= 0) break; ... }` also
  closes loops with a second exit at the end (`if (cover >= 1.0f)
  break;`): `FindCoverPath` 0x408a30.

* Inlining is all-or-nothing for one callee in one file: with 8 dead
  locals in `ExpandAB` (`clientmsg.cpp`) VC6 expands all its 47 uses in
  `MsgCanned`, with 9 it expands none. 400 more calls in the caller or a
  cast of the function do not change this. When retail expands some uses
  and calls others, the source has two functions: an inline copy
  (`ExpandNames`) and the function that retail calls, with `#pragma
  auto_inline(off)` around it.
* VC6 joins the tails of two blocks only when their code names the same
  symbols. A buffer declared in each block (`char name1[0x200];` after
  the `char *text = ...` of each case), not one buffer for the function,
  keeps apart the tails that retail does not join, and the buffers share
  their stack slots (`MsgCanned` 0x41d6d0).
* `if (a != P && !g) break; if (a == P) c = -1; else c = K;` (two `if`s)
  gives retail's threaded tests with the `c = -1; jmp` block after the
  next jump; `c = a == P ? -1 : K;` gives `setne; dec; and; add`. Retail
  has the two forms in one function (`MsgCanned`).
* `snd = DEFAULT;` before a `switch` whose cases set snd (with `default:
  vx = 0; break;`) moves the load of the default before the jump table
  (`MsgCanned`, case 19).
* VC6 makes one constant of `x * c1 * c2` (doubles also). When retail has
  two products (`fmull 1/360; fmull 4294967295.0`), the source has a
  local between them: `double turns = atof(s) * (1.0 / 360.0); v =
  (int)(turns * 4294967295.0);` (`ParseItemDef` 0x464350, "max_angle").
* In a float product VC6 loads a global operand first: `l->r *
  l->intensity * g_LightColor[0]` starts with `flds g_LightColor`. For
  retail's `flds l->r; fmuls l->intensity; fmuls g_LightColor` write
  `g_LightColor[0] * (l->r * l->intensity)` (`DrawLightHalos` 0x50de30).
* `v *= f` (D3DXVECTOR3, an inline with a float parameter) with a
  variable f multiplies from memory (`fmuls f` three times). When retail
  keeps the factor on the FPU stack (`fmul %st(1),%st` three times, then
  `fstp %st(0)`), the argument is an expression: `right *= (hr = rad *
  0.5f); up *= rad * 0.5f;` (the second is retail's `flds hr` from the
  common subexpression) (`DrawLightHalos`).
* `(f() ? 2 : 3) + (g() ? 0 : 1)` gives `neg; sbb; add $3` and `neg; sbb;
  inc`; `4 - (f() != 0) - (g() != 0)` gives `setne` and two `sub`
  (`UpdateDialogSounds` 0x4bdbf0).
* Two global arrays that retail reads from one pointer in a loop
  (`mov (%ebx)` and `mov -0x18(%ebx)`) are one structure; two globals
  give two indexed operands (`g_DlgVoices`, `UpdateDialogSounds`).
* A local of an `__asm` block that retail loads, shifts in a register and
  stores (`mov len,%ecx; shl $8,%ecx; mov %ecx,n`) is a second local (`n
  = len << 8;`); `len <<= 8` shifts in memory, and the registers of the
  code that follows change (`DrawRainSplashes` 0x50f5a0).
* A pointer loop over a global array that retail ends with a signed
  compare (`cmp $end,%ebx; jl`) is an index loop (`for (i = 0; i < 256;
  i++)` with `g_Splashes[i]`); `s < &g_Splashes[256]` gives `jb`
  (`DrawRainSplashes`).
* `(float)(a + b) + (float)g` gives `fiadd g`. When retail loads g with
  `fild` and adds with `faddp`, the source converts g first into the
  float local: `t = (float)g; t = (float)(a + b) + t;` (`MissionRating`
  0x416eb0).
* The tests of a loop on a global array written with the index
  (`g_TokenLine[i] == '/'`) and the stores through a pointer
  (`p = &g_TokenLine[i]; *p = 0;`) give retail's registers (the character
  in dl, the pointer in eax); the tests through p give the reverse
  (`Tokenize` 0x4c64e0).
* A `volatile` store in an inline function keeps it after a structure
  copy that comes before it in the source; VC6 otherwise can put it
  before the copy in one of the inlined copies (`AddShaderMaterial` in
  `RestoreModelShaders` 0x517d20).
* Two globals stored to fields (`d.v08 = g1; d.shader = g2;`): when
  retail loads them in the other order, read one into a local first
  (`RestoreModelShaders` 0x517d20).
* A structure copied by `std::_Construct` (a vector element) with a
  `std::string` member: the copy constructor that VC6 generates copies
  the allocator from the source. When retail takes the allocator byte
  from a dead stack slot and sets the EH state to 1 before the copy of
  the text, the structure has a written copy constructor that assigns
  the members (`text = v.text; ...`): `PDEFVALUE` (0x549120).

* A field that is read again in each expression, in place of a local
  copy, changes the bias of a loop pointer and the register allocation
  (`InvalidateTargets` 0x53efb0, `AddCrater` 0x53f040, `RoundRicochet`
  0x48eed0).
* Two loops `for (i = 0; i < n; i++)` on the same n: each loop tests n
  at its head (`FireArty` 0x43cb00).
* `(unsigned short)(t * rate)` gives a 16-bit `imul`; an int local and
  `& 0xffff` keep a 32-bit `imul` (`CtrlValueNow`).
* A countdown `for (k = 15; k > -1; k--)` gives `jg` against the last
  value minus one (`DrawChatBox`).
* A local in the block that uses it makes the frame smaller (`AddScar`
  0x2c: the temporary vectors in blocks).
* A chain `a = b = c = d = x` stores in the reverse order (`DrawMapQuad`).
* When VC6 puts a local into the slot of a dead parameter and retail has
  a new slot, a dead use of the address of the local
  (`{ int t = 0; if (t) f(&len); }`) gives the new slot (`LineOfFire`).
* try.sh masks the relocations: a wrong global or function name that
  agrees by position in try.sh can make wrong votes in the linked score
  (a function then seems identical only through these votes).

* The order of the initialised locals in one declaration
  (`unsigned char bs = ..., gs = ..., rs = ...;`), together with the order
  of the terms that use them, sets which values VC6 keeps in registers
  (`pcx_Make16` 0x56dc90: only `bs, gs, rs` with `B | G | R` is
  identical).
* In a loop over a global array of structures, the bias of the pointer
  that VC6 makes follows the first field that the body reads: in
  `DrawScrollBars` (0x4297a0) `x1 = tx1` must come first. Retail also
  changed the coordinates in place (`x1++; x2--;` after the first draw).
* `memset(r, -1, 16)` stores the four -1s through a copy of the pointer
  (`mov %ebx,%ecx; mov %eax,(%ecx)`); four member stores use the base
  register with the offsets (`PtlDefaults` 0x551aa0).
* Locals whose addresses go to a function (`GetIdList(&list, &count)`) are
  kept in registers in the loop after the call; retail reads them again
  in each pass: `volatile` reads (`MsgIdList` 0x428610).
* VC6 reorders the terms of a float sum and the operands of its products:
  retail's literal order (`fld x; fmul y` as `x * y`) does not stay
  (`MulMatrix3` 0x5607e0). A float local for one product
  (`float t = v0 * c; m = t + u0 * s;`) gives retail's order of the two
  products (`AnglesToMatrix3` 0x5608d0).
* The inline budget refuses the LAST inline calls first: dead blocks of
  D3DX operators (`{ int t = 0; if (t) { ... } }`) in a loop never make
  VC6 refuse only the first constructor while it inlines a later one
  (`SetPos` 0x5535a0).

* Retail keeps the address of an element of a global array in a register
  (`lea reg,[array+idx*4]`, then `[reg]`) when the source writes the
  element through the array first, then takes a pointer to it, and then
  puts another value into the index variable:
  `g_PlayerState.ammo[cls] = n; a = &g_PlayerState.ammo[cls]; cls =
  g_MaxAmmo[cls]; if (n > cls) *a = cls; return *a;` (`weapon.cpp`
  `SetAmmo` 0x4cd7e0; `AddAmmo` 0x4cd6e0 with `+= n` and `if (*a > cls)`).
  The pointer alone (`a = &...; *a = n;`) is folded into each operand.
  The new value in the index variable alone gives `lea reg,[idx*4]` (VC6
  keeps `idx * 4`, not the address). The same idea for a field of a
  structure: `n = &p->slots[i]; slot = *n; if (slot) *n = slot - 1;` with
  `slot` a variable that had another value before (`UseRound` 0x4cd590).
* Retail saves a register (`push esi`) after the first tests and their
  early returns (the returns before it have `pop ebp; ret` only) when the
  code after the tests is an inline function: `if (!obj) return 0;
  return ObjAmmoCount(cls, obj);` (`weapon.cpp` `AmmoCount` 0x4cd480).
  The register of a parameter of the outer function is saved at the
  entry; the copy of the parameter that the inline function makes is a
  new variable, and VC6 saves its register where that variable starts.
  This is the "shrink-wrapping" of `ParseItemHealth` (0x466a50) and
  `GRMMESH::ParseLine`. The reverse case (ours saves the registers after
  the test, retail at the entry: `dbf.cpp` `SetGameMenu` 0x4bf120) is
  open: an inline function for the body does not change it.
* A `volatile` read of a global in a test (`if (!*(volatile int
  *)&g_9f2194)`) compares the global in memory with the zero register
  (`cmp %edx,g`). Without it VC6 loads the global into a register first
  (`dbf.cpp` `PlayDialog` 0x4bda00). This is one of the "zero register"
  differences of wave 1; it does not explain a compare of a call result
  with the zero register (`sndbank.c` `PlayMusic` 0x560d70).
* The zero register, the form that works: a local that gets its zero in
  an `else` branch, not at its declaration. `OBJECT *t; ... if (!(flags
  & 2)) t = FindPlaneTarget(obj); else t = 0;` gives `xor %ebx,%ebx` at
  the top of the function, and then VC6 uses ebx for each zero of the
  function: `cmp %ebx,%esi` for `if (!ai)`, `push %ebx` for an argument
  0, `mov %bx,mem` for a store of 0 (`attach.cpp` `Unknown450630`
  0x450630: all the zero differences went). With `OBJECT *t = 0;` at the declaration
  the zero is a constant of the variable: VC6 uses ebx only for
  `cmp %bx,mem` and has immediates in the other places. To write the
  zero local into the expressions (`f(obj, (int)t)`) changes nothing.
  Try this form in the functions where retail has the zero register and
  a variable that is 0 or a result (`VehHunt`, `PlaceAtPathObject`,
  `ServerArtyRequest`, `inet_Receive`, `UpdateRipples`,
  `DefaultVideo`).
* The operands of a difference read through a pointer that is also
  stored in a field: `p->nodeobj = &g_PathObjects[i]; d.x =
  p->nodeobj->pos.x - obj->pos.x;` keeps the pointer in a scratch
  register and loads it again from the field after a call. A local (`o
  = &...; p->nodeobj = o; d.x = o->pos.x - ...`) keeps it in ebx for
  the whole function (`attach.cpp` `Unknown44d450` 0x44d450). In the
  same function `d.z` of a `VECTOR` local, which only a register holds,
  gives retail's registers; an `int dz` local does not.
* A pointer into a table for a loop (`prio = (int *)(def + 0x28);`
  directly after `def = ai->def;`, then `prio[k]` in the loop) gives
  `lea 0x28(%esi),%edx` before the first tests and the stepped pointer
  in a stack slot (`attach.cpp` `FindPlaneTarget` 0x44de30).
* An inline `strcpy` from one of two sources: `if (c) strcpy(d, a);
  else strcpy(d, b);` computes the address of d (`lea`) before the
  choice of the source, and VC6 merges the two copies into one.
  `strcpy(d, c ? a : b)` computes the address of d after the choice
  (`dbf.cpp` `LoadMissionSounds` 0x4bd620).
* A `volatile` read of a parameter (`w = n ? &slots[n] : *(WEAPON
  *volatile *)&from;`) keeps the parameter out of a callee-saved
  register: each use loads it from its stack slot, and the `push esi`
  of the function moves down to after the first test (`weapon.cpp`
  `GiveWeapon` 0x4c90e0). Use it when retail loads a parameter a second
  time from `0xNN(%ebp)` and ours keeps it in esi or edi.
* Two updates of fields of one object, one after the other
  (`obj->motion[4] -= 0x100000; h->flags &= ~0x10;`), give two loads, the
  two operations, then two stores. When retail has `addl $k,mem` and
  `andl $k,mem`, the first update is done through a pointer local to the
  field: `int *m = &obj->motion[4]; *m -= 0x100000;`
  (`helicopter.cpp` `MoveHeliParts` 0x437d30).
* A pointer local to a field that is set before the first test
  (`int *t = &obj->unknown18c; if (g_IsHost && obj->rank) { if (*t > 0)
  ...`) makes VC6 load the object into its register before the jump of
  that test; the operands stay `0x18c(%esi)` (`powerup.cpp`
  `PowerupUpdate` 0x48b580).
* The inline `memset` puts the zero in eax and the address in ecx. When
  retail has the address in eax and the zero in ecx, the function
  returns the result of `memset`: `char *b = h->bays; return (char
  *)memset(b, 0, 14);` (`helicopter.cpp` `ClearBays` 0x43ad70).
* VC6 changes a loop that fills bytes (`for (k = n; k; k--) *d++ = t;`,
  t a `char` local) into the code of the inline `memset` (`mov %al,%bl;
  mov %bl,%bh; ... rep stos`). The value is then loaded with `mov
  mem,%al`; `memset(d, v, n)` with a `char` v loads it with `movsbl`
  (`dxt.cpp` `LoadPicture` 0x4ed1c0). `while (k--)` gives `lea
  (%esi),%ecx` for the count, `for (k = n; k; k--)` gives `mov
  %esi,%ecx`. The value must be a local whose address is not taken (copy
  it: `char t = v;`), or the loop stays a loop.
* Three branches that end at one statement (`if (a) { n = ...; } else
  if (b) { n = ...; } else if (c) { n = ...; } else return -1; pos = n;
  return n;`) give a copy of that statement and of the return in the
  first branches, and no merged tails. A `return pos = n;` in each
  branch lets VC6 merge the tails of two branches (`databuf.cpp`
  `CDataBuf::Seek` 0x446960).
* The arguments of a call read into locals, in the order of retail's
  loads (`y = obj->pos.y; x = obj->pos.x + 0x200000; t = f(x, y);`),
  give retail's registers and the pushes after the arithmetic
  (`attach.cpp` `GroundAround` 0x44d2b0). `a > b ? a : b` and `b < a ?
  a : b` give the compare with the operands in the other order.
* `if (!clamped) { if (reached) return 1; return 0; } return -1;` gives
  a branch back to an earlier `return -1` (`jne` to its `or
  $-1,%eax`), as retail's `Approach` (0x4380c0) has; `if (clamped)
  return -1;` first gives a second copy of the return. The `setne` of
  the last test stays (open; not from the flags /G5, /GB, /O1, /Ox).
* Open, with what was tried (wave 2): retail's `movsbl` of the low byte
  of an int field before `and $0x40` (`helicopter.cpp` `FreeBay`
  0x43ad90, `FindBayWeapon`): VC6 makes a zero-extended byte load from
  each form of the cast. A dead use of the value (`int f = (char)flags;
  { int t = 0; if (t) Trace(f); }`) gives the `movsbl`, but in eax with
  a copy. The lea of `&list->name` next to the test of `list->name`
  (`gameloop.cpp` `FindNameId` 0x4bd0d0): the comma form, a `for` with
  the pointer as its variable and the test `*(int *)p` all give a
  second load from `4(%esi)` and no lea.
* A constant other than 0 in a callee-saved register (`mov $2,%esi`,
  then `push %esi` and `mov %esi,mem`), where our code stores the zero
  register, shows that the constants of the source are wrong. In
  `shaders.cpp` `InitShaderMaterials` (0x52a9d0) the values are 2, not
  0.
* `f(&array[n--])` gives `mov %edi,%eax; push %eax` and the decrement
  before the call (`button.c` `button_UpdateAll`).
* A local for a field that a later call uses (`hx = b->hotX;` before
  the other arguments are calculated) puts the value in a callee-saved
  register and removes a shared `lea` from ebx (`button.c`
  `button_DrawAll` 0x5730f0). `if (!p) strcpy(d, a); else strcpy(d,
  b);` gives the `lea` of d in each branch; `strcpy(d, p ? b : a)`
  gives one.
* A pointer that steps on a condition (`if (!g_ScreenChanged) q++;` at
  the end of the loop body, with `if (g_ScreenChanged) break;` at its
  start) gives two induction pointers and threaded jumps (`button.c`
  `button_Keys`).
* The order of many stores of constants into one struct can be found
  with a search: change the order of the statements, one at a time, and
  keep each change that makes the diff smaller (`airweapons.cpp`
  `HeliEvent` 0x4338c0, the scan structure).
* An inline function with pointer parameters, called with 0 for them
  (`HeliAimTarget(obj, 0, 0, &t)`), gives the load of the object
  argument into a callee-saved register that a test of `&obj` in the
  caller does not give (`HeliEvent`).
* Open, with what was tried (wave 3): tails that retail does not merge
  when each `case` ends with the same `sprintf(out, fmt, v); return;`
  (`scores.cpp` `EndCondText`: locals for the format, `break`, a dead
  trace; all merge). `mov 0x18(%ecx),%eax; imul 0x24(%ecx),%eax`
  (`rstream2.cpp` `RSTREAM::Reset`): each order of the operands gives
  the reverse. A register pushed in the prologue before the first test
  (`socket.cpp` `net_Address`). The byte of a CRC loop kept in cl
  (`socket.cpp` `socket_Send`, `socket_SendPacket`): ours keeps it in a
  stack slot; a `char` local with `& 0xff` keeps it in al but removes
  one `and`.

* The arguments of a call read into locals (or into dead parameters) in
  the order of retail's loads restart the scratch registers at eax:
  `y = q->y; x = q->x; GroundZ(x, y)` gives `mov 4(%esi),%eax; mov
  (%esi),%ecx`, where `GroundZ(q->x, q->y)` after another call gives edx
  and eax (`scan.cpp` TERRAIN_TEST: `Visible` 0x4c3e30, `VisibleParts`,
  `VisibleParts2`; `glass.cpp` `RoundHitWater` 0x490d60).
* The parameters of an inline function with `__asm` are stored in the
  order of the arguments. When retail loads the three values in the other
  order into the same slots, the inline function has its parameters in
  the other order: `FixedLength(int z, int y, int x)` called with
  `(vel.z, vel.y, vel.x)` (`RoundHitWater`).
* Fields of an object read through a macro `((SOLDIER *)((char *)obj +
  0x18c))->f` and through a local `s` with the same value do not give the
  same code: with `s`, VC6 does not know that a store through `s` leaves
  `obj->yaw`, thus it reads the yaw again after a structure copy to
  `s->home`, needs no third scratch register, and keeps `def` in ebx
  (`bms.cpp` `SoldierStart` 0x4809f0). A copy through a pointer local
  (`VECTOR *t = &...; *t = obj->aim;`) stores each int before the next
  load.
* A loop `while (!found && *names)` after `found = 0` tests only the
  name at its entry, and at its end tests found and then jumps to the
  test of the name at the top. `while (*names && !found)` tests the name
  two times (`loadout.cpp` `SetLoadout` 0x45eb10).
* A loop that ends with `jne top; jmp out` on a value of the body:
  `while (cur != goal) { if (count <= 0) break; ... }` (the first test is
  removed when the compiler knows it; `aipath.cpp` `FindNodePath`
  0x408620). `while (1)` with `if (cur == goal) break;` at the end gives
  `je out; jmp top`.
* A branch that leaves with `goto done;` to the last statements of the
  function (`done: fclose(f); return 0;`) gets its own copy of those
  statements, and VC6 does not merge the stack adjustment of the call
  before the goto with that of the copy (`gdevice.cpp` `GHW::Log`
  0x5b0780). There too, the late `push ebx` of the parameter msg comes
  from an inline function for the code after `if (f)`; `if (f) return
  LogLine(f, msg, m_Guid); return 0;` gives one shared early return at
  the end of the function.
* `g_CharAttrs[i]` written in each use (no pointer local) loads the first
  field into a saved register and keeps the address in ecx
  (`chardefs.cpp` `CharAttrCheck` 0x419130).
* Open (wave 3): the late save of a register (`push esi` after the first
  return) in a function whose tail cannot be an inline function:
  `scan.cpp` `RayHit` (an inline tail with `found` by reference gives the
  push, but copies the `ray.dir` operands of FixedMul), `gdevice.cpp`
  `GHW::SetWorkarounds` (the tail is too large to be inlined).

* The shrink-wrapping of `ParseItemHealth` (0x466a50) is the inline
  form of `AmmoCount`: `if (!t) return 0; return SetItemHealth(t);` with
  the body in a `static inline` function (wave 3). The same form does not
  work for `GRMMESH::ParseLine` (0x4f7be0): its body is too large, VC6
  does not inline it (`inline` and `__forceinline`).
* The same form makes `sysinfo.cpp` `MapSymbolLine` (0x4c6fa0)
  identical: `if (!t) return 0; return MapSymbolBody(t);`. Retail saves
  edi (t) at the entry and esi after the test of t. In the body, each
  access to the current symbol is `g_MapSymbols[g_NumMapSymbols]`. A
  `MAPSYMBOL *sym` pointer gives `mov 0x100(%eax,%edx,1)` and an `add`;
  retail has `lea (%ecx,%edx,1),%eax` and then `mov 0x100(%eax)`.
  This form does not change the late `push esi` of `dcb.cpp` `MsgSound`
  (0x41b580). The cause there is the schedule. Also, the form it does not change the late `push edi` of
  `ammodef.cpp` `SetAmmoEffects` (0x411350): retail keeps n in eax and
  in a stack slot, and ours keeps n in edi.
* An angle that is given to `SinCos(a, &y, &x)` has a local of its own.
  When the source puts it in `x` (whose address the call takes), VC6
  keeps it in the stack slot; retail has it in a register
  (`UpdateRipples` 0x536f90).
* A `volatile` read of a global in the last of three stores
  (`RIP[i].z = *(volatile int *)&g_RippleZ + 0x100000;`) keeps its load
  after the store that comes before it in the source (`UpdateRipples`).
* A float local for the first product or the first addition of a sum
  (`float a = s * k[0].x; out->x = a + t * k[1].x;`) gives retail's
  order of the terms (`AnimMotion` 0x414560, the sums of `BoneAnim`
  0x413a40). A `volatile` read of an array element (`*(volatile float
  *)&v[1]`) makes it the first operand that is loaded.
* The order of the globals of a C++ file in its `.bss` does not follow
  the order of their definitions (`rstream1.cpp`: a new order of the
  definitions gives the same offsets in the object). Thus an address
  after the end of an array (`g_Ripples + 0x5004`, the end of a loop)
  names another global in retail (`g_Sun + 4`) and a contradiction in
  the linked score; only one structure for both removes it.

* A pointer to a line that the source makes again from the line number
  (`y--; p = (DWORD *)pixels + y * w;` in a loop) becomes a pointer that
  VC6 steps with a step it computes before the loop (`neg; shl $2`, then
  `add`). A `row` pointer of its own (`row -= w; p = row;`) gives a
  `lea` in the loop and other registers (`gameloop.cpp` `SaveTGA`
  0x4b8910). In the same function, a value that is written to a file
  through its address is the variable itself (`c = c << 8 | count |
  0x80; fwrite(&c, 4, 1, f);`), not a new local: this gives retail's
  stores of `c` to its slot.
* `unsigned short w, h;` for values that the source casts to `unsigned
  short` (and then multiplies) gives other registers than `int` locals
  with the same cast (`gameloop.cpp` `SnapTGA` in `Screenshot`
  0x4b8360).
* An element of a member array that is written in full at each use
  (`m_Glyphs[ch - 0x20].u0`, `m_Glyphs[ch - 0x20].u1`), with no pointer
  local, gives a dead `lea` of the common part of the two addresses
  WITHOUT the offset (`lea (%esi,%eax,4)`); a pointer local `g =
  &m_Glyphs[ch - 0x20]` gives the `lea` with the offset. A float local
  for the first operand (`u0 = ...u0; ... (...u1 - u0)`) gives `fld u0;
  fld u1; fsub %st(1)` and a `fstp %st(0)` later (`gfont.cpp`
  `GFont::GetCharSize` 0x5ada90).
* `memset(&s[k].flags, 0, sizeof(s[k].flags));` gives the same `movl
  $0` as `s[k].flags = 0;`, but VC6 does not join it with a `|= 1` that
  follows: the `orl $1` stays, where the assignment gives `movl $1`
  (`aiteam.cpp` `SaveTeams` 0x40ed70).
* `if (!team) return 0; return team->task ? f(team->task->GetName())
  : 0;` loads the task into ecx (the `this` of the call) for its test.
  `if (team && team->task) return ...;` loads it into eax and copies it
  (`aiteam.cpp` `PlayerTeamFollows` 0x40ec60).
* Retail loads arguments and stores them back to their own slots (`mov
  0x10(%ebp),%ecx; mov %ecx,0x10(%ebp)`) when the source copies the
  arguments into locals whose addresses go to a function (`py = y; qx =
  x2; qy = y2; ViewPoint(view, &qx, &qy);`): VC6 gives each copy the
  slot of its dead argument. The addresses of the arguments themselves
  give no copies (`gameloop.cpp` `DrawTextBox` 0x4b5930, `DrawTextBox2`
  0x4b5a50).
* `if (!text || !*text) { f(); return; }` puts the block after the rest
  of the function. Two ifs with the same body (`if (!text) { f();
  return; } if (!*text) { f(); return; }`) are merged into one block
  that stays in its place, as retail has it (`DrawTextBox`).
* A function can be identical in try.sh and call the wrong function:
  `Screenshot` called `file_ExistsEx`, retail calls `file_Exists`. The
  calls check of `make progress` (callcheck) shows it.
* A different operand in one address (`lea 0xc(%esp,%ecx)` against
  `0xb`) can be a real source error: `cfg_CountKeys` and `cfg_ReadKeys`
  start the trim at the end 0 of the name (`name + strlen(name)`), not
  at its last character.
* Open, with what was tried (wave 3): two-constant choices that retail
  keeps as jumps and VC6 makes a `setne` (`hudmisc.cpp` `DrawMapObject`
  0x507480: only a second statement in each branch stops the `setne`);
  two equal return blocks that retail keeps apart (`FlagColor`
  0x506c20); an epilogue of its own after a loop (`waypoint.cpp`
  `CycleWeapon` 0x4880b0); `push ebx` at the entry where ours saves it
  at the inline copy (`ammodef.cpp` `NewAmmoDef` 0x40f750), and the
  reverse (`ptlfiles.cpp` `FreeParticles` 0x55c1a0).

* A local whose address is used (the `char *&p` of the inline `PutInt`,
  `PutChar`, `PutText`) stays in a register only while the function does
  not assign an address to a pointer local. With `t = &g_Teams[side];`
  (also as an int, a reference or the result of an inline function) VC6
  keeps p in memory: a store after each step and a load after each write.
  When retail has such a pointer and p in a register, write the puts as
  macros in that function (`server.cpp` `BuildPlayerInfo2` 0x49f630; the
  team there comes from the inline `PlayerTeam`, which returns 0 or the
  address: retail tests the address).
* An inline put with an `int` argument (`PutShortInt(p, end, int v)`)
  that stores `(short)v` in its bound test loads the field as a dword and
  stores the low word (`mov mem,%eax; mov %ax,-2(%esi)`); with a `short`
  argument VC6 loads a word (`BuildGameStats` 0x49e980). When the store has
  no test (the bound is a constant), VC6 loads a word again: there, read
  the field into an int local that has a dead use, `int st = d->state;
  MSGTRACE((void *)st); ((short *)p)[1] = st;` (`ServerDoorRequest`
  0x49be50, `ServerCheckKeys` 0x4a1f90).
* A frame that is 0x10 bytes larger than the locals in use, where the end
  of a message buffer is at +8 of that block and retail loads it again in
  each pass of a loop (also with a free register): the end is a field of a
  local structure of 0x10 bytes (`struct { int a; int b; char *end; int c;
  } w;`; the other fields are not known). `BuildObjectRange` 0x49f560 is
  identical with it. A dead use of the address of the structure
  (`MSGTRACE(&w)`) makes VC6 compute `w.end - p` again in each pass in
  place of a counter (`ServerPacket` 0x49d500). `BuildObjectStates`
  (0x49df60) has the same frame.
* A copy of a parameter in a local with an initialiser (`int cur = i;`),
  used for the loop while the parameter is used for the first tests, gives
  `mov 0x18(%ebp),%edx; test %edx,%edx; mov %edx,%edi` and leaves the home
  slot of the parameter free for another local (`BuildObjectRange`).
* A short argument: `f(..., g_Port)` with an `int` global loads 16 bits
  (`xor %eax,%eax; mov g,%ax`). When retail pushes a 32-bit load, the
  prototype that retail's caller saw has an `int`. For a member function
  whose name must stay, call it through a member pointer type with the
  `int`: `(g_NetAPI.*(SENDRAWINT)&NetAPI::SendRaw)(buf, n, addr, port)`;
  VC6 makes a direct call (`serverlog.cpp` `PlayerStatusReport` 0x4985a0).
* A local for a call result (`t = GetTickCount();` before the `sprintf`
  that uses it) changed the inline budget: with it VC6 inlines the second
  use of `GameTypeText` (`ServerStatusReport` 0x498a80).
* Two locals with the value of one global (`int replay = g_IsHost; int
  client = g_IsHost;`), one for each of two tests in an if / else-if
  chain, keep the second test that VC6 removes with one local
  (`farp.cpp` `FarpLand` 0x447e00, `FarpRefuel`: retail's size; the target
  of the first jump is still different).
* In a loop with a switch where each case sets `color = opt ? g_A : g_B`,
  VC6 keeps g_B (the value of the merged tail) in a register. A volatile
  read of g_B makes it keep g_A, as retail (`FarpDrawMenu` 0x446fc0).
* A char loop test that reads through a short (`*(short *)src &
  0xff`) also gives the second load of `StrCat` (0x446f10, with one exit:
  `if (dst) { ... }`) and of `HexNumber` (0x4c6e20).
* A search loop with `found = 0` in the else branches (`if (obj &&
  g_Server) { for (...) if (...) { pl = o; goto done; } pl = 0; } else pl
  = 0; done:`) gives the zero register up to the store of the result
  only; retail's `BuildObjectInfo` (0x49d8c0) keeps the zero for the whole
  function (open).

* The stack slots of spilled locals that do not have their address
  taken can come from the number of uses of each local (most uses first),
  then from the order of the declarations. One sum expression in place of
  three statements, and new locals for later values, changed the order
  (`srvgame.cpp` `EventPriority`, 0x4a33d0). The names of these locals
  did not change it; the names of the address-taken locals did (their
  slots, and which of them get the dead parameter slots).
* A local of an inline function does not get a dead parameter slot of
  the caller. When retail keeps an out value in its own slot and another
  local in the parameter slot, the first one is a local of an inline
  function (`dlgitems.cpp` `LoadItem`, 0x43d6a0, `ModelFns`).
* VC6 keeps a byte value that has three or more stores in a register
  (al, then cl, dl). The stores of one value that are not together in the
  source are moved to the front. When retail keeps a value in dl that
  ours puts in al, the stores of the first value come after the first
  store of the second value in the source (`script.cpp` `ScriptInit`,
  0x496b20).
* The order of loads and stores of globals is hidden by the masked
  relocations: a function can be identical in try.sh and near in the
  linked score (`ScriptInit`: three copies of globals in the reverse
  order). out/progress/datarefs.csv shows the row as a contradiction.
* A local that has no first value on one path, and that a loop keeps in
  a register, is loaded from its home slot before the loop. The home slot
  can be the slot of a dead parameter: retail then looks as if the
  parameter is used again (`script.cpp` `ScriptRun`, 0x497f90).
* Float parameters of an inline function that are not on the FPU stack
  are stored to stack slots and copied with integer moves (`cinema.cpp`
  `SetLetterbox`, 0x4f07f0, `SetFRect`). Direct assignments of a float
  local to two globals give two `fst` instructions.
* Three byte loads `p[x * 4 + 2]`, `p[x * 4 + 1]`, `p[x * 4]` with a row
  pointer `p += step` give an induction pointer with the base `p + 1`.
  The row pointer computed in each row (`q = data + y * w * 4; ...; q +=
  4` in the `for` increment) gives the base `p` and the stride in a slot
  (`dxt.cpp` `SaveImage`, 0x4ec4a0).
* An expression that is written again in each place (`bpl * 3`) is kept
  in one slot and loaded into a register for a compare; a local with the
  value gives `cmp` with the slot (`SaveImage`).
* Dead calls of an inline function (`{ int t = 0; if (t) { F(a); F(b); }
  }`) later in the caller use up the inline budget: an earlier, deeper
  function (a destructor in an inline function) is then called
  (`cinema.cpp` `ShowCinemaImage`, 0x4f0d70). Dead plain statements do
  not change the budget, and a larger callee changes all its callers.

* When retail tests a constant address (`mov $name,%ecx; test
  %ecx,%ecx`) after a search that found nothing, the source has the test
  and its body two times: for the found value and for the constant. An
  inline function with two returns, or a `?:` expression, lets VC6 remove
  the test of the constant (`mnupost.cpp` `initPreGame`, 0x4e9040).
* `o = &array[i];` as the first statement of the loop body gives an
  induction pointer whose base is the lowest offset that the loop reads
  (`lea -0x8(%eax)` for the object). The form `for (i = 0, o = array; ...;
  i++, o++)` gives a pointer to the start of the element (`dlgitems.cpp`
  `FindMarks`, 0x441c60).
* When the slots of two locals are in the opposite order in two blocks
  of the same code, the locals are declared in each block (`srvgame.cpp`
  `UpdateBots`, 0x4a7e00).
* When retail pushes a constant argument after the call that gives
  another argument, and has one `add $n,%esp` for the calls, the result
  of the inner call is a local of an earlier statement (`dcb.cpp`
  `MsgStart`, 0x41a9e0).

* (wave 3, q1) `abs(abs(x))` in retail is the inner `abs` in a local
  and the outer one in the argument: `dx = abs(px - bx); d =
  Distance(abs(dx), abs(dy), 0);`. The locals also set the order of the
  subtractions (`NearestFlagBase`, `NearestBase` in `player.cpp`).
* (wave 3, q1) A loop on a global array through the index (`b =
  g_S.objects[i]`), with the element read again through the index for a
  later store (`g_S.found = (int)g_S.objects[i]`), keeps the counter and
  the reduced pointer in stack slots, and sets the pointer after the
  guard of the loop. `best = d;` before the store of the global gives
  retail's order of the two stores (`NearestFlagBase`).
* (wave 3, q1) In a message reader, the index forms `g_GameStats.cols[i]`,
  `.players[i]`, `.values[j]`, `.teams[i][j]` give retail's loops; a
  pointer that steps gives a different bias and a different place of
  the preheader (`MsgGameOverStats`).
* (wave 3, q1) A value that selects between two constants, computed
  before the writes of a message (`code = g_Multiplayer ? 0x2b98 :
  0x9150;` ... `PutInt(p, end, code);`), gives `neg; sbb; and; add` at
  that place and the value in a callee-saved register. The flag in a
  local with the ternary at the write gives `setne` and a stack slot
  (`BuildShot` 0x423190). A shift of an `int` parameter for a byte of a
  message is signed there (`sar $0x18`).
* (wave 3, q1) A function whose first part is another function, inlined
  on a member (`BlendAnim` = `SetAnimChannel(s, &s->b, ...)`), explains
  fields that are loaded again and a register that holds zero.
* (wave 3, q1) An inline search that returns 1 or 0 and fills a pointer
  (`static int ObjDefFind(int id, OBJDEF **out)`) leaves a stack slot
  that no code uses. Use the frame size to find it: `char text[256]`
  and two slots, not `char text[260]` and one (`MakeWeaponPowerup`).
* (wave 3, q1) A dead use of a float local (`{ int t = 0; if (t)
  Trace(f); }`) keeps the store of the local before a test that follows
  (`AnimBones`). In a search of keys, `sum += *times; j++;` in the body
  gives other registers than a local `next` with the increment in the
  `for` (`AnimBones`, the inline `FindBoneKey`).
* (wave 3, q1) The parameter itself as the loop pointer (`for (i = n;
  i; i--, objs++)`) removes the bias that a local copy of it gets
  (`AddObjects` in `render.cpp`).
* (wave 3, q1) A pointer local that the first argument of the first call
  reads (`VECTOR *pl = &obj->pos; GroundHeight(obj->pos.x, pl->y)`)
  stays in a callee-saved register for the whole function
  (`DeathShipFire`).
* (wave 3, q1) `goto` to a label after the last `return` puts a block at
  the end of the function, as retail has for the call of `Clear` in
  `BuildNearList` (0x4235b0); VC6 then also keeps a copy of the block in
  line (open). A label for `return 0` puts that exit last.
* (wave 3, q1) A loop written with the index, where each field of the
  element gets its own pointer and the index comes from a division of
  the pointer of the first field, has an inline function that takes
  `&all[i]` and computes `s - all` (`UpdateSplashes` 0x4eb670, with the
  inline `SplashRemove`). The field read at each use (`all[i].time++;
  if (all[i].time < 12)`), not a local `t`, gives retail's order of the
  stores and of the reloads.
* (wave 3, q1) An assignment of the result of a call in each arm (`if (k
  == 4) p->target = Pick(.., 3, ..); else if (k == 6) p->target = t;
  else p->target = Pick(.., 8, ..);`), with the same statement after it
  in each arm, keeps the two calls apart, loads the first argument
  before the pushes, and puts the last arm after the common tail. One
  variable `t` for the results merges the calls (`HeliNextTarget`
  0x43aa70).
* (wave 3, q1) A local that retail keeps in the stack slot of a
  parameter: the source uses the parameter as that local (`OBJECT *self
  = obj; obj = player->info->target;`), and the first copy stays in a
  register from the start of the function (`HeliNextTarget`).
* (wave 3, q1) Open, more forms that do not stop the down counter of
  `while (end - p > 0)`: a dead branch that sets `p` or `end` from a
  call, and reads through inline functions with a `char *&` parameter.

* A Cohen-Sutherland line clipper (`vshaders.cpp` `DrawViewLine`
  0x52d600 and its variants A to D): write `(c0 ^ c1) & 8` in each test
  (no local for `c0 ^ c1`; VC6 makes the common value) and `c0 = 0; c1
  = 0;` together before the tests of the second pass. Then `c1` is in
  the scratch register, `c0` in its slot, and the temporaries of the
  clip rectangle are in retail's slots. With a constant clip rectangle
  (`DrawViewLineB`) the order `c1 = 0; c0 = 0;` gives retail's `test
  %esi,%esi`.
* A float matrix read through the parameter (`#define M ((float *)v)`,
  `x * M[0] + z * M[8] + y * M[4] + M[12]`) keeps the source order of
  the terms of a sum. Through a local pointer (`float *m = (float
  *)v;`) VC6 puts the terms in its own order (`polytrn2.cpp`
  `QUADNODE::Draw` 0x53a530). In the same function: a value that
  retail keeps on the FPU stack across some tests is the expression in
  each test (`-radius`), not a local; a point that retail stores in
  adjacent slots is an array (`float tv[3]`); `split = 0;` before `ez =
  (float)by; z = ez + cz;` gives `fsts` and no reload; a loop with an
  index (`for (j = 0; j < cnt; j++) if (g_LodIds[lvl][j] == key)`)
  gives the `test; jle` guard before the address.
* `(float)x0` written in each place where it is used, also after
  stores through a pointer parameter, makes VC6 copy the int global to
  a stack slot before the first conversion (`ocean.cpp` `ClipToMap`
  0x51ebb0). A float local `fx0 = (float)x0;` gives `fildl` from the
  global.
* An array of structures filled with one index and a multiply
  (`pal[i].rgbRed = g_Pal[i * 3];` for `i < 0x100`) gives two pointers
  with a bias and a signed compare of the source pointer with its end
  (`jl`). Two counters (`i += 3, q++`) give an index and `cmp $0x300`
  (`ocean.cpp` `InitOceanMaterials` 0x51e650). In the same function,
  the order of the declarations with initialisers in a block
  (`IDirect3DDevice8 *dev = Ghw_GetDevice(); GSTAGEDESC desc;
  memset(&desc, 0, sizeof(desc)); char ps[] = "...";`) is the order of
  the code. `GSTAGEDESC desc = { 0 };` gives a store of the first
  member and a `rep stos` of the rest.
* An inline function for a map index from two 16.16 coordinates
  (`int ix = (x >> 16) & 0x3ff; int iy = (y >> 16) & 0x3ff; return (ix
  << 10) + iy;`) called with `x << 16` keeps `shl 16; sar 16; and; shl
  10`. Written in the function, VC6 folds the shifts. `for (x = 0, v =
  y << 16; ...)` in the loop of y, with `p = v - 0xb33300;` in the
  body, stops the strength reduction of y (`polytrn2.cpp`
  `LoadShadowMap` 0x53e9f0).
* A range that the two arms of an `if` use is made of locals that are
  read before the test, in retail's load order (`y2 = s->ty2; dy =
  g_CmapMouseY - g_PressY; y1 = s->ty1 + 3;` then `/ (y2 - y1)` in
  each arm; `neticon.cpp` `ScrollClick` 0x429890). The compare is
  written with the operands in retail's order (`s->pos > s->min`, `count
  > 0 && count < 10`).
* Globals that a function uses directly over a copy loop stay in
  registers (`g_PolyLeft = pt->left; ... g_BlockXMask = g_PolyLeft ? 0
  : -0x10;`); a counter in a local is stored one time to its global
  (`x = 0; for (...) x++; g_TileTypeShift = x;`) (`polytrn2.cpp`
  `InitPolytrn` 0x53f1b0).
* A multi-character constant has its first character in the high byte:
  retail's `cmp $0x74696c30` is `'til0'`.
* VC6 can do two stores to members in the other order than the source:
  `b->state = g != 0; b->flags |= 0x220;` gives "load g; load flags;
  or; store flags; store state". `b->flags |= 0x220;` first gives `orl
  $0x220,mem` (`cmap.cpp` `CmapMapPage` 0x42a220). In the same
  function, eight dead locals with initialisers in the caller (`int d1
  = (int)v * 2, ...`) change the inline budget: VC6 then also expands
  the last call of an inline function, as retail does.
* A store through a pointer local to the member (`int *c =
  &pl->count; f(i); *c = 0x1f;`) stays directly after the call, before
  the next load (`units.cpp` `ServerUpdatePlayers` 0x4b09c0). A node
  that is removed through a local (`(node = (UNITNODE *)pl->node) != 0
  && node->unit == unit`) stays in a register (`UnitDisband`
  0x4b29d0).
* When a function becomes identical, `make progress` can show wrong
  calls that the relocation mask hid before (`InitOceanMaterials`
  called `Ghw_NewMaterial` where retail calls `Ghw_CreateMaterial`,
  two functions with the same parameters).
* Open, with what was tried (wave 3): three float sums that retail
  stores with `fsts` to scratch slots, keeps on the FPU stack in a
  loop, and copies to a D3DXCOLOR after the loop (`polytrn2.cpp`
  `SetTerrainFog` 0x53d3d0): a D3DXCOLOR from the sums before the
  loop, with the sums written again in the loop, gives the FPU stack
  but stores to the D3DXCOLOR directly. A zero register that retail
  does not have (`neticon.cpp` `BuildStateMsg` 0x428330, `units.cpp`
  `ServerUpdatePlayers`): `sizeof` for one of the lengths removes it
  but makes the length an immediate.
* (wave 4) The base of the pointer that VC6 makes for a loop over an
  array of structures is the offset that the source of the loop body
  reads most (when two offsets are equal, the lowest). To read a field
  from the array again, not from a local copy, moves the base
  (`overlay.cpp` `KeyCommands` 0x463570: `!(g_KeyCmdDefs[j].flags &
  4)`; `polytrn2.cpp` `DrawTerrainTiles` 0x53b6b0: `g_FarTiles[i].node`
  gives the base +0x18, a local pointer `t = &g_FarTiles[i]` gives +4).
* (wave 4) A loop over the output coordinates with `x * 2`, `x * 2 +
  1`, `x * 2 + 2` gives one variable that is equal to the largest
  offset (it starts at 2, the test is `< 0x402`) with `lea -2` and
  `lea -1`. A loop written `for (x = 2; x < 0x402; x += 2)` with `x -
  2` gets a new base (`polytrn2.cpp` `MakeDepthMips` 0x53e6f0).
* (wave 4) An inline function for the index of a map
  (`MapHeight(x, y)` with `(y & 0x3ff) << 10`) stops the fold of the
  mask and the shift into the loop variable (`MakeDepthMips`).
* (wave 4) A structure of two bytes that is copied to locals is loaded
  as one 16-bit word (`mov (%edi),%ax`), and the fields are then `al`
  and `ah`. Locals that get no register are read again from the source
  memory (`MakeDepthMips`, the inline `MipAt` that returns a
  `MIPENTRY`).
* (wave 4) The order in which VC6 loads the variables again after a
  loop is the order of their first use in the function. A dead `n = 0;`
  as the first statement changes this order (`MakeDepthMips`).
* (wave 4) `n--; if (n >= 0) { q = base; do { ... } while (--n >= 0);
  }` puts the load of the constant pointer after the guard (`dec; js;
  mov $base`). `q = base; for (n--; n >= 0; n--)` puts it before the
  guard (`MakeDepthMips`).
* (wave 4) Stores through a local pointer to a part of a structure
  (`EWEP *w = EWEPOF(obj); w->pitch = ...`) make VC6 load the other
  fields of the object again after each store. Stores through a cast
  macro of the object do not (`arty.cpp` `EwepUpdate` 0x4d41f0).
* (wave 4) A copy of a structure through two pointer locals (`s =
  &gun->place.pos; d = &place->pos; *d = *s;`) gives `lea` of the
  source, `mov` of the destination, and no zero register for the
  stores of 0 that follow (`arty.cpp` `EwepAttach` 0x4d4a60).
* (wave 4) Float locals that get a second value give `flds m; fmul
  %st(n)`. Float locals with one value give `fld %st(n); fmuls m`. A
  local structure of floats whose address is not taken keeps x and y in
  memory and forwards z. The locals of an inline function share their
  slots with the block locals of the caller (`main.cpp` `DrawSway`
  0x467d70).
* (wave 4) Records that are block locals of different blocks share one
  slot (`DrawTerrainTiles`: the record of the swap and the two tile
  records are all at -0x20). Function locals do not.
* (wave 4) A comparison `a - r > b` gives `cmp; jg`. Retail's `cmp; jl`
  with the operands in the other order is `b < a - r` (`scan.cpp`
  `RayParts` 0x4c4c00). A loop that moves the pointer parameter (`for
  (i = 0; i < count; i++, objs++)`) keeps the parameter in its
  register with no second pointer.
* (wave 4) VC6 emits the bodies of the cases of a `switch` in the
  order of the source. When the bodies of retail are not in the order
  of the case numbers, the source had this order (`player.cpp`
  `TroopCommand` 0x489cc0).
* (wave 4) A result local that is 1 (`taken = 1; switch (cmd) { ...
  break; default: return 0; } return taken;`) stays in a register
  (`mov $1,%ebx` at the start, `mov %ebx,%eax` at each exit), and VC6
  uses this register for each constant 1 of the function (`xor
  %ebx,%eax`, `push %ebx`). With `return taken` in each case, VC6 puts
  the constant in each return and there is no register. With `break`,
  VC6 merges the equal ends of the cases (`TroopCommand`, open).
* (wave 4) A line of a near note must not start with `// 0x` and an
  address: `build/try.sh` then finds no address comment for the
  function.

* (wave 4, r7) The order of statements that do not depend on each other
  sets the order of the first loads and their registers, and the order
  of the stores. `RayFaces` (0x48ff40): retail's five loads at the start
  come only from `minx; maxx; miny; maxy; ray->hit = 0; ray->t =
  ray->len;` (24 orders of the first four give six different load
  orders). The stores of the hit come only from the order flags,
  material, t, index, hit, part, face: VC6 moves the store of a byte
  that it extends (`xor; mov 0x28(%eax),%dl`) to three or four stores
  later, thus the source has it earlier than retail's store.
* (wave 4, r7) `call *%eax` with the first argument loaded before the
  function pointer (`mov 0x84(%ebx),%ecx; mov 0x80(%ebx),%eax`) is the
  pointer in a local: `fn = model->matrix; m = fn(model->mesh, objs,
  0);`. `model->matrix(model->mesh, ...)` gives `call *0x80(%ebx)`
  (`RayFaces`, `RayModels`).
* (wave 4, r7) `c ? A : B` without branches is `set(not c); dec; and
  $(A - B); add $B`. Retail's `setle; dec; and $0x80000000; add
  $0x80000400` is thus `x > 5 ? 0x400 : 0x80000400`; `x <= 5 ?
  0x80000400 : 0x400` gives `setg` and `add $0x400` (`NadeMove`,
  `RockMove`, `ClymMove`, `SchlMove`). nearcheck shows this as an IMM
  finding.
* (wave 4, r7) `x * k1 * k2` with two float constants is one
  multiplication (VC6 folds k1 * k2). Retail's two multiplications are
  `k2 * (x * k1)`, or a float local for `x * k1` (`FindLitShadows`
  0x535990: `-5.0f * (radius * (1.0f / 65536.0f))`). nearcheck shows
  this as a CONST finding.
* (wave 4, r7) In `1.0f / (...) * (a * k1 + b * k2 + c * k3)` VC6 loads
  the terms of the sum in the reverse order of the source (c first).
  nearcheck shows the wrong order as two CONST findings with exchanged
  values (`UpdateShadow` 0x535110, `CWaveTables` 0x536b20: a product of
  two sines).
* (wave 4, r7) A loop `for (i = 0; i < 256; i += 2)` that uses `(i - 1)
  & 0xff` and `(i + 1) & 0xff` counts i + 1 in the register and tests
  `lea -0x1(%eax),%edx; cmp $0x100,%edx`. The same loop from 1 with
  `i - 2` and `i` tests the register itself (`CWaveTables`).
* (wave 4, r7) VC6 inlines a function that the file defines AFTER its
  caller too (`ReadSaveGame` 0x46e4a0 and the three section readers
  behind it): `#pragma auto_inline(off)` around the callees.
* (wave 4, r7) The names of two address-taken vectors exchange their
  stack slots (`RayFaces`: v and w), but a test function with only
  address-taken locals has them in the order of the declarations with
  any names: the effect needs the other locals of the real function.
  The order of the declarations changes nothing in `RayFaces`.

* Stores of constants to fields (wave 4). VC6 puts the stores of one
  constant that is used two or more times together, and keeps the
  constant in a register. The place of the FIRST store of each constant
  in the source sets where the constant is loaded and which register it
  gets; the stores themselves can come later, with the other stores of
  that constant. Thus when retail loads a constant early (`mov $1.0,%eax`
  before the stores of another constant, or `mov $1,%ecx` some
  statements before its first store) and holds two constants in two
  registers, the first store of that constant is earlier in the source
  than its place in the code. `PtlDefaults` (0x551aa0): the first store
  of 1.0 comes before the two stores of 10.0, and the other four stores
  of 1.0 come last. `ServerSpawnReset` (0x49aa60): `pl->spawnnext = 1;`
  comes before the three copies of the place; the copies then use esi,
  not ecx, as retail. A dead first store (the same field set again
  later) does not do this: VC6 removes it before.
* The inline budget is used in the order of the source, one depth at a
  time: in `~_ParticleManager` (0x54b6c0) retail has `First` inline in
  the first four loops and `NextNode` in the first three, and calls them
  in the other loops; `Head` in them is never inline. Dead locals in the
  two callees (`ptrlist.h`) move the place where the budget ends by one
  call for each few locals; too many of them also stop the inlining of a
  destructor in the first loop, and of `First` in a small caller
  (`FreeEffects`). Dead locals in the caller, and dead blocks of inline
  calls in it, do not give retail's set. With a third depth (`GetFirst`
  that calls `First` that calls `Head`) the set of the inlined calls is
  not a prefix: retail's loops call `First` and `NextNode` directly.
* `n = list.First(1); if (n && (p = n->data) != 0) do { ...; n =
  list.NextNode(); } while (n && (p = n->data) != 0);` gives a copy of
  the two tests at the end of the loop. The `for` loop with the same
  two tests jumps back to the second test at the head
  (`~_ParticleManager`).

* Wave 4 (r2). The type of the destination sets the constant of a
  mask or an addition. `g = ((r - 0x100) << 8 ...)` into an `int`
  global keeps `add $0xffffff00`; into an `unsigned` global VC6 makes
  it 0xff00 (`farp.cpp` `ParseFarp`, the colours of the file are
  `int`). `cw += (size >> 2) & ~3` keeps the mask 0xfffffffc when `cw`
  is an `int` and makes it 0x3ffffffc when `cw` is `unsigned`
  (`gfont.cpp` `GFont::Create`).
* A loop that fills a global array from a count: index the array
  (`g_Saves[n].field`, `entries[j].name`) and do not keep a pointer
  local (`s = &g_Saves[n]; s++`). VC6 then makes one pointer to a
  field of the record and adds the size of the record at the end of
  the loop, as retail does; a pointer local gives a second counter and
  a larger frame (`mnusingle.cpp` `ListMissions` 0x4df180, identical
  with this change only; `ListCampaignMissions` 0x4e08d0). An `if
  (!array[0].name[0]) continue;` before a `do ... while
  (c->name[0])` loop in a draft is the guard of a `for (idx = 0;
  array[idx].name[0]; idx++)` loop.
* The stack slots of spilled scalar locals can follow the order of
  the statements that use them first. In `clientutil.cpp` `MsgSoldier`
  the order of the statements `obj->field = local;` set the slots of
  the locals; retail's slots gave the order of the statements.
* Locals that are declared in the block that uses them (`for (int j =
  0; ...)`, `int i = 0; int reg = 0x16;` at the start of a case,
  `IDirect3DDevice8 *dev2 = Ghw_GetDevice();` in each block) give
  retail's slots, the shared slots and the locals that get the dead
  parameter slots (`mdtcache.cpp` `Unknown4fe810` 0x4fe810,
  `Unknown500050` 0x500050: all the slots were correct at once). A
  structure that only one block uses is declared in that block
  (`glass.cpp` `BlastObject`: `IMPACT e` is the lowest slot of the
  frame).
* `&array[pass]` with the test `pass > 0` gives a signed compare of
  the address (`cmpl $array,-8(%ebp); jle`); a pointer local `mp >
  array` gives `jbe` (`Unknown4fe810`).
* When retail reads a pointer member again at each use
  (`d->pmat->...`), the source has a macro or the full expression,
  not a local (`#define QPRIM(d) ((MDTPRIM *)(d)->pmat)`).
* An exchange through two pointer locals (`a = &l[0]; n = &l[1]; t =
  *a; *a = *n; *n = t;`) keeps the stores in the order of the source;
  `t = l[0]; l[0] = l[1]; l[1] = t;` moves one store up.
* `v >= 1.0f ? 0xff : v <= 0.0f ? 0 : calc` puts the zero arm before
  the calculation; `v > 0.0f ? calc : 0` puts it after (`mdtcache.cpp`
  `SetStageLight` 0x4fcec0).
* A copy of three members (`c.x = o->pos.x; ...`) loads through the
  base register; a copy of the structure (`c = o->pos;`) first makes
  a pointer (`lea 0x8(%esi),%ecx; mov (%ecx),%edx; ...`). Retail has
  the second form in `BlastObject` (0x492f70).
* An `__asm` inline function whose result is not used stays in the
  code. A function that is much shorter than retail's can lack such
  calls: `BlastObject` lacked three `RowDot22` calls (270 bytes).
* VC6 keeps the constant of a compare as the source has it: `x >=
  0x100` is `cmp $0x100; jae`, `x > 0xff` is `cmp $0xff; ja`; `z <
  -0x10000` is `cmpl $0xffff0000; jge`. nearcheck shows these as IMM
  findings.
* The stride of a loop pointer (`add $0x34,%esi`) gives the size of
  the record: `glass.cpp` had `BLAST` with 0x2c bytes, the records are
  the 0x34 bytes of `HOLE`.
* A frame that is larger than ours by a multiple of the size of a
  local, with code that fills the same structure at some places: the
  code is an inline function. Each expansion has its own slots for the
  locals of the function; locals of the caller share one slot
  (`glass.cpp` `UpdateBlasts` 0x493670: four tests, eight vectors, 72
  bytes).
* A case that ends with an `if (...) { ...; break; }` and falls into
  the next case shares the code of that case: retail's block order
  (2/5/6/7, 3, 0, 1, 4) gave the order of the cases in the source
  (`UpdateBlasts`).
* A function that is identical in `build/try.sh` and near in the
  linked image: read out/progress/datarefs.csv. `Unknown4fe810` named
  a global of its own at 0xb8078c; the address is the member `m_6c`
  of `g_GSysCaps` (0xb80720).
* Tools: two compiles at the same time in one Wine prefix fail (C1083
  on a temporary file): do not run `build/try.sh` while another
  compile runs in the same prefix. `build/try.sh` finds the address of
  a function only when the `// 0xADDR` line is not more than 15 lines
  above it: put a long `// near:` note above the address line.

* Wave 4 (ocean, srvgame, sysinfo, rstream, menus, aiplane):
  * VC6 folds the constants of `x * c1 * c2` into one constant.
    Parentheses stop this: `(x * c1) * c2` keeps the two multiplies
    (`aiplane.cpp` `ParsePlane` 0x449900: `((atof(t) * 1000.0) * KMH)
    * 65536.0`; `ocean.cpp` `DrawSeaPlane`: `(f * 1.2f) * 255.0f`). An
    assignment between the multiplies does the same (`DrawSea`
    0x520c50). Inline functions and `#pragma optimize("p", on)` do
    not stop it. A constant that nearcheck shows as the product of two
    retail constants is this.
  * A constant that goes to a call through a register (`mov
    $0x8060607f,eax; push eax`) is a 4-byte structure or union that is
    passed by value (`DrawSeaPlane`'s colour, `SEACOLOR`). A scalar
    local gives `push $imm`.
  * After `test reg,reg; jne`, VC6 uses the register as the zero in the
    path that follows: `mov %esi,mem` and `push %esi` there are stores
    and arguments of a literal 0, not of the variable (`DrawSea`: the
    parameter `under`).
  * Stores of 0 with `movl $0x0,mem` where a zero register is free
    are stores of `0.0f` to floats: float zeros do not share the
    register of the integer zero (`DrawSea`: the four wave globals).
  * Retail has a function's code inline in a function that is BEFORE
    it in the image: the original had that code in an inline function
    (or a macro), and the function with the address only calls it
    (`srvgame.cpp` `ServerRespawnAll` 0x4a4e30 and `ServerReloadPlayer`
    0x4a9540). The later caller that calls the function needs
    `#pragma auto_inline(off)`: dead locals did not change the
    decision there.
  * An inline function that changes its pointer parameter (`names +=
    0x28`) made VC6 keep a second pointer (`names + 1`) in the loop of
    the caller. A local copy of the parameter (`p = names;`) gives one
    pointer (`ListWeaponNames`, in `ServerRespawnAll`).
  * The operand order of a product of two fields (`mov a; imul b`)
    does not follow the order of the factors in the source. It changes
    with other expressions of the function (`rstream2.cpp`
    `RSTREAM::Reset` 0x5376b0: `g_StreamModels[index]` with the member
    in one place and `[i]` in the others).
  * Named locals for the arguments of a call (`start = ...; size =
    ...; vb->Lock(start, size, ...)`), assigned in that order, change
    the registers of the whole function (`rstream3.cpp`
    `LODSTREAM::Find` 0x538490). A pointer local (`t = &tiles[n]`)
    where retail addresses the fields from `this + n * size` shows in
    nearcheck as a BIAS with the offset of the array.
  * A parameter that is used again as a loop counter stays in its
    register and pushes another local to the stack
    (`LODSTREAM::Reset` 0x538380). `size = 0; count = 0;` together
    after an if/else choose the zero register.
  * In an inline function, arguments read into locals (`int x =
    obj->pos.x, y = obj->pos.y;`) set the bias of the caller's loop
    pointer. Each expansion in a switch takes edx and ecx in turn, in
    the source order of the cases: the turns show the original order
    of the cases (`srvgame.cpp` `CountVehicles` 0x4a5520).
  * An unsigned accumulator gives `add $0x0ffffffd; shl 4` for `v * 16
    + c - '0'`; a signed one gives `add $-3` (`sysinfo.cpp`
    `HexNumber` 0x4c6e20). `return v` in place of `break` in a loop
    after an early `return 0` stops VC6 from the late push of ebx.
  * The stack slots of locals that `__asm` blocks use follow the
    lifetimes, not the names: one variable that is used for three
    things has one slot, three locals have three (`GetSysInfo`
    0x4c6620).
  * `if (a < 3) return;` before the last statements, a `return` after
    them and the two parts as if/else all give the same code: VC6
    makes one form of them (`DrawSea`). The exit that the conditional
    returns jump to is then the last exit of the function; retail's
    `DrawSea` and `ParsePlane` use an earlier one (open).
  * fndiff and try.sh give the size of a function with a jump table
    without the table in ours and with it in retail: trust the
    identical count, not the sizes (`CountVehicles`, `GetSysInfo`).
  * A product index that VC6 strength-reduces (`pt.z - i * n`) gives
    `mov n,%reg; add %reg,%acc` with the zero of the accumulator after
    the other set-up of the loop; an explicit `len += n` adds from
    memory (`attach.cpp` `DrawRope` 0x44c380).
  * A double copy of a float local in a block (`double td = t;`) that
    is used four times gives `flds t; fld %st(0)` copies and keeps t
    out of the dead parameter slot (`DrawRope`).
  * `float l = (float)sqrt(..); if (l != 0.0f) { double inv = 1.0f /
    l; v->x *= inv; ... }` keeps the reciprocal on the FPU stack
    (`fdivrs; fmul %st(1),%st`). `l = 1.0f / l` (float) stores it; a
    double l gives double constants (`DrawRope`).
  * An inline function made of an `__asm` block is a barrier for the
    scheduler: `m = FixedMul22(..); fi = (float)i;` gives `fildl;
    fsts` at the use, not earlier (`DrawRope`).
  * `v++` after each of two vertices gives two `add $0x24`; `v += 2`
    gives one `add $0x48`. In `a.x + c2v.x` VC6 loads the right
    operand first.
  * The names of locals whose addresses go to calls decide their stack
    slots; the order of the declarations does not (`DrawRope`: `cs,
    sn, cy, sy`).
  * A local for a field that is read before the pushes of a call
    (`heap = b->heap; q = mm_Alloc(heap, size, name, id);`) gives the
    load before the pushes and moves the scratch registers
    (`memmap.c` `mm_Realloc` 0x56ef80).
  * VC6 puts a block that is reached only by `goto` after the LAST
    jumper in the layout. Conditional jumps to a `return 1` go to the
    first copy of that return in layout order, whatever the form of
    the source (`break`, `goto`, an inline function, a dead trace)
    (`attach.cpp` `VehLinkCommand` 0x44d9f0, open).
  * VC6 folds `(d << 11) + eye - eye` for int locals; with the sum in
    a member of a VECTOR local it does not (`models.cpp` `SunOnWater`
    0x50edd0).

* Facts of wave 5 (`sight.cpp`, `mapfile.cpp`, `texcache.cpp`):
  * A value that `__asm` inline functions use and that the function also
    keeps across a call: two locals give retail's frame (`len` in a
    register, `inv = FixedDiv(0x10000, len)` in the stack slot), with a
    local `VECTOR dir` that the function copies into the ray (`ray.dir =
    dir; ray.len = len;`) (`LineOfFire` 0x41a490, `LineOfSight`
    0x41a270).
  * `if (!(m = f())) return 0; n = m - 1; if (!(m = g())) return 0; n = n
    + m - 1;` gives `lea -0x1(%eax),%esi` before the second call. `n = n
    - 1 + m - 1` in one expression becomes one `lea -0x2` (`LineOfSight`).
  * A chain `i = ray->hit = 0;` as the first statement gives the zero
    register first (`%ecx`) and a compare of the count in memory; it
    also changes the scratch registers of the later code. `i = 0` and a
    separate `ray->hit = 0` store `i` first (`RayObjects` 0x419ba0).
  * Retail calls a small static function that VC6 puts in line at /Ob2:
    `#pragma auto_inline(off)` before the function (above its address
    comment) and `#pragma auto_inline(on)` after it give the call
    (`WriteSaveGame` 0x470200 and its two section writers).
  * Locals of a block get their stack slots in the order of their
    declarations in the block. The first gets the slot of a parameter
    that is dead at that point, the next get -4 and -8. A local of the
    function level comes after them (`WriteSaveGame`).
  * `if (p) { ... } if (!p || w != m) FAIL;` gives retail's jump of the
    failed allocation to the shared failure block. `if (!p) FAIL;` first
    makes a second copy of the block (`WriteSaveGame`).
  * A `push %edi` after the first test, with the tested byte in `%cl` and
    the value in `%eax`: the body of the `if` is an inline function
    (`CtrlValue` 0x4fc350: `r = CtrlInt(c, time) * (1.0f / 255.0f)`).
  * An inline function that returns `float` (each `return` has its own
    cast of an int) gives the store of the int before the conditional
    jump (`mov %edi,0x8(%ebp); jne`); an inline function that returns
    `int` with the cast in the caller gives the store after the jump
    (`CtrlValueNow` 0x4fc3f0).
  * `#pragma optimize("s", on)` or `("t", off)` keeps the difference `end
    - p` of a loop `while (end - p > 0)` out of a down counter, but it
    also changes the other code of the function (8 bytes less in
    `MsgRemoveObjects` 0x4227c0). Eight more source forms of the loop
    (a `for (;;)` with a local for the difference, inline functions for
    the test and the read, a structure for the cursor, a `short *`
    cursor, `memcpy` for the read, `msg + len - p`, the step in a
    local) all give the down counter.
  * A local for a difference that goes into a field of a vector in the
    frame (`dx = abs(...); v.x = dx >> 8;`) takes a callee-saved register
    before the pointer of the loop. `v.x = abs(...); ... v.x >>= 8;`
    (the field is the variable) gives retail's registers: the pointer in
    `%ecx` and the value in `%esi`, which retail saves late (`push %esi`
    before the loop) (`FarpDistance` 0x448bc0).
  * The pointer of a loop that is set between the first statements (`z =
    pos->z; o = g_Objects2; *found = 0;`) and not in the `for` statement
    changes the order of the first loads and stores (`FarpCheck`
    0x448cf0).
  * `for (i = 0; i < 48 && i < g_Count; i++)` compares the global count at
    the top of each pass and the constant bound at the bottom. The other
    order of the two conditions tests the count once before the loop
    (`PrepareShadows` 0x534d30).
  * A normalise or a dot product written as an inline function with
    pointers (`VecNormalize(&r)`, `VecDot(&r, &v)`) gives copies of the
    operands of the `__asm` inline functions into temporary slots and one
    field of the vector in a register. The same code written in the
    function reads the fields directly (`PrepareShadows`).
  * An inner loop bound that is written again as its expression
    (`g_NumShadows - 1`, not the local `n` of the outer loop) is tested
    in each pass of the outer loop (`PrepareShadows`).
  * The order of the declarations gives the stack slots; the order of the
    first assignments gives the registers. Locals declared without
    initialisers in the order of their slots and then set in another
    order (`c = g_DialogChannels; found = 0; data = ...; channel = ...;`)
    give retail's two loads through `%ecx` and the compare of a global
    with the zero register of `found`, without a volatile read
    (`PlayDialog` 0x4bda00). The 24 orders of declarations with
    initialisers do not give this.
  * The order of two stores of locals to globals at the end of a function
    decides the scratch registers of the loads before them: `g_Kind =
    kind; g_State = state;` loads the kind into `%ecx` while the state is
    in `%edx`; VC6 can emit the store of the state first (`MsgCounter`
    0x421d90).
  * A second load of a local from its stack slot after calls, where VC6
    would copy the register of the first load: a volatile read of the
    local (`*(volatile int *)&time`) for the first use gives the two
    loads; the local stays in its register before the calls
    (`MsgCounter`).

  * A `x = 0;` statement before a structure copy (`rep movs`) is a
    `movl $0` to the slot, and the zero register starts later. After
    the copy, VC6 starts the zero register there and uses it for the
    pointer tests that follow (`explode.cpp` `ShipSinkObject`
    0x459b40).
  * `obj->pos.x += obj->motion[0];` three times with the motion read
    directly loads x, y and z into three registers first. Locals for
    the motion change this schedule (`ShipBurnObject` 0x45a870).
  * `if (r < 0 ? a < t : r > 0 && a > t) { X }` gives setcc code. Two
    branches come from `if (r < 0) { if (a < t) { X } } else if (r > 0
    && a > t) { X }`: X is written two times and VC6 merges the copies
    with a backward jump (`ShipBurnObject`).
  * A loop over parts of 0x80 bytes that is written with the index
    (`base + i * 0x80`, `i > 8`, `i < 4`, `array[i]`) is
    strength-reduced to an offset register with the tests `cmp $0x400`
    and `cmp $0x200`. A hand-written offset and pointer give other
    registers (`ShipBurnObject`). `ShipBurnSink` 0x459f90 has the
    separate offset and pointer in retail.
  * A vector local that is declared in each block that uses it shares
    one stack slot (the lowest) between the blocks. The order of the
    declarations of the function-level vectors does not change their
    slots (`ShipBurnObject`).
  * `else { EFFECT *fx = *e; if (fx) { ... } }` keeps the pointer in
    eax and does not load it again.
  * `model = a ? a : b;` gives one of two forms: a store in each arm
    and a load after, or the value in a register with one store after
    the join. `model = a; if (!model) model = b;` gives a store after
    each load and a threaded jump. Which ternary form VC6 makes was not
    found (`ShipBurnObject` got retail's form; `ShipSinkObject`,
    `ShipBurnSink` and `VehSinkObject` are open).
  * `s = a; if (s) F(s); else if (d && (s = d->f) != 0) F(s); else
    G();` gives the merged call of F first (`ShipBurnSink`).
  * A flag that gets `= 1` in an if and `= 0` in the else (no
    initialiser) lets VC6 start the zero register at the function top
    and keep it. `int none = 0;` at the declaration gives the zero in
    the register of the flag itself, and other registers for the
    locals after it (`hud.cpp` `DrawAmmoText` 0x503c80).
  * A fill of a pixel buffer with two loops is `pixels[y * 0x20 + x]`
    in source: VC6 makes the running pointer. A hand-written `*p++`
    with a count-down x exchanges the registers of x and `y & 1`
    (`LoadHudTextures` 0x501020).
  * An assignment in an argument (`sprintf(text, fmt, def->name, id,
    (old = &g_ObjDefs[i])->name)`) keeps the register of the pointer
    in use during the pushes: the arguments before it get ecx and edx
    (`weapon.cpp` `MakeWeaponPowerup` 0x4ca7c0).
  * `a += (int)(256.0f / x * n * y * 0.015625);` moves a negation to
    the first constant: `-256.0`, `fmul 0.015625`, `sub`. `a +=
    (int)((256.0f / x * n * y) / 64.0);` gives retail's `256.0`, `fmul
    -0.015625`, `sub` (`ptlfiles.cpp` the two `Vf28`).
  * `WORD w = (BYTE)vk;` as a local before the stores that use it
    gives `xor %ax,%ax; mov %dl,%al` and vk in edx. `(BYTE)vk` in each
    store gives `movzbw %al,%ax` (`keyboard.c` `key_SetToggle`
    0x56a490).
  * An if/else of two calls with the same arguments pushes the
    arguments before the test when the test is on memory (`explode.cpp`
    `DrawVehicle`). When the test is on a local that got constants,
    VC6 threads the jumps and does not do this (`weapon.cpp`
    `WeaponActionEnd` 0x4ca4e0, open).
  * A `goto done;` from a loop to the last call of the function makes
    VC6 copy that call (and the exit) at the place of the goto. The
    argument is then read from the stack each time and the callee-saved
    registers are saved after the first tests. The call written two
    times in source (`F(obj, arg); return;`) keeps the argument in a
    callee-saved register and saves the registers at the entry
    (`explode.cpp` `KillObjectBy` 0x45bfb0).
  * An inline function with two exits that each do the last store
    (`if (!dst) return; if (!src) { *dst = 0; return; } ... *dst =
    0;`) makes VC6 save ebx together with esi and edi. The same
    function with one store in an `if (dst) { }` block saves ebx at
    the place of the inline code (`ammodef.cpp` `NewAmmoDef`
    0x40f750).
  * `for (more = A && B; more; more = A && B) { }` with a flag gives
    the saves of the registers in the prologue and a full copy of the
    two tests at the bottom of the loop. `while (A && B) { }` shares
    the code of B between the top and the bottom; `if (A && B) do { }
    while (A && B);` saves the registers after the first tests
    (`text.c` `txt_Keys` 0x574e20).
  * A member of a local structure whose address is not taken can stay
    in a register: its stack slot is allocated and not used. Three
    slots in ascending order under the other aggregates, one of them
    not used, show a `VECTOR` and not three `int` locals (`tiles.cpp`
    `PointHidden` 0x543370). Three `int` locals take home slots of
    dead parameters first.
  * Two stores that are the arms of an if/else with one call after
    them (`if (c) { obj->pitch = want; } else { ...; obj->pitch =
    pitch - d; } F(obj);`) and the same code with the call written two
    times (`F(obj); return;` in the first arm) give the same
    instructions with different registers and a different order of the
    first loads. VC6 copies the call in the two forms (`explode.cpp`
    `TurnPitch` 0x457e10).

  * A shared exit (`goto stop`) for code that occurs two times makes
    VC6 keep the address of a field in a register for the two paths.
    The code written two times, each with its `return`, gives retail's
    direct stores (`guns.cpp` `VehFollowPath` 0x451a40, as
    `PlaneFollowPath`).
  * The order of the first use in the source sets the registers of
    the fields of a local structure: `g_ImgWidth = h.biWidth;
    g_ImgHeight = h.biHeight;` before the product of the two puts the
    width in ecx and the height in edx. A field that is used directly
    (no local for it) stays in esi through a later `if` (`pcx.c`
    `bmp_Header` 0x56da80).
  * Block layout with a result local: `if (!hit) { S } else { P;
    return; }` puts P after all the code that follows in the enclosing
    block. A label with one `goto` is moved inline. A condition with a
    comma expression puts P inline. A `switch` on a local with a
    constant value is not threaded (`guns.cpp` `VehCombat` 0x4523c0,
    open).
  * Stores of constants: when a store of constant B is before the last
    store of constant A in the source, VC6 loads first (into eax) the
    constant with more stores (`gpermute.cpp` `GMaterial_ResetStates`
    0x5b3090, open).
  * The inline budget of a function is used up in source order, and
    dead inline calls (`int t = 0; if (t) { ... }`) use it too. An
    inline function inside an inline function (the delete loop of
    `ClearCinema` as `DeleteActors`) changes which destructor VC6
    calls: the scalar deleting destructor in place of the destructor
    and `operator delete`. A change of an inline function changes the
    budget of each caller: do a check of all of them
    (`cinema.cpp` `StartMissionEnd` 0x4ef500, `ShowCinemaImage`
    0x4f0d70).
  * A local for a value between a load and a store (`col = c->color;
    g_CinemaColor = col;`) takes eax; the direct assignment after a
    call takes ecx (`StartMissionEnd`).
  * `v.z -= C` on a field of a local structure gives `sub $C`; `z - C`
    on a local `int` gives `add $-C`, and each form with a local z is
    made into the same code (`dlgitems.cpp` `ReturnFlag` 0x43e3d0,
    open).
  * VC6 merges the equal tails of two calls. A call that is written
    one time in each branch, each with its own ternary (`f(i, a,
    g_ForceB[i] ? ... : 0)` and `f(i, a, m_StageB[i] ? ... : 0)`),
    gives a byte load in each branch and one shared test, widening and
    call. A pointer or a byte local for the value that the branches
    choose gives one load after the branches or a spill
    (`gpermute.cpp` `GMaterial::SetStageStates` 0x5b2b30). VC6 does
    not merge two calls of an import with thirteen arguments
    (`GTexture::InitFromFile`).

  * Wave 5. A binary search as `while (!found && hi >= lo)` with `else
    found = 1` makes VC6 join `hi = mid - 1` with the first `hi = n -
    1` (`socket_IsBanned` 0x5c01a0).
  * A counting loop that skips with `continue` keeps the counter in a
    callee-saved register. `for (pl = base, n = count; ...)` in this
    order gives `mov` then `lea` for the biased pointer
    (`ServerStatusStart` 0x498f10). In an inline copy function, copies
    of the parameters that are set before the test (`d = dst; k = n;
    if (!d) return;`) give retail's order.
  * Two `else if` branches with the same body are joined at the place
    of the second branch. `a || b` puts the block at the end
    (`screen_Open` 0x5704b0). The same is true for three loops that
    each have their own store and `return 0`: VC6 joins them, and the
    registers are not those of a `goto found` (`ScSSNHP` 0x496210).
  * Direct jump tables with `nop` instructions: the empty cases have a
    dead trace (`{ int t = 0; if (t) Trace(); }`), the switch ends
    with `default: __asm nop;` and one more `__asm nop;` follows
    (`SetPlayerState` 0x4b1690). A size that is one byte short where
    retail has a `nop` is a missing `__asm nop` (`SendQueued`
    0x4253c0).
  * A length read that is followed by a conditional copy of text is
    the inline `ReadText` of `client.h` (`MsgNewDcb` 0x41b2c0).
  * `cmp %eax,%eax` in a loop that does nothing: an inline function
    got the same expression (`f->labels`) for two parameters. VC6
    joins the two loads late, after the loop phase, thus the dead
    comparison stays. `_strlwr(strcpy(buf, name))` keeps the address
    of buf in one register (`CfgFindSection` 0x5663e0).
  * nearcheck CONST and CALL findings in a function with instructions
    in another order can be alignment noise: the source has the right
    constants (`DrawShaderPass`, `DrawTeamScores`).
  * A nearcheck STRING finding on the immediate 0x640000 is not a
    string: it is the integer 100.0 in 16.16 (the range of a target or
    of a speech). The value is the same in both images; only the
    strings at the address 0x640000 are different (`FindTarget`,
    `FindPlaneTarget`, `FindVehicleTarget`, `RankTarget`,
    `ScSSNRadio`).
  * (wave nw) The nearcheck TWIN findings of `RandomB`/`RandomC`/
    `RandomD`, `StopEffect`/`StopEffect2` and `DrawViewLine`/
    `DrawViewLineC` are not wrong calls. The scorer pairs these
    functions by their shape, not by their place (pairs.csv). Our
    functions are in retail's order. Each caller calls the function at
    the correct place, and the permutation is the same in all callers.
  * (wave nw) The nearcheck FIELD finding of `PlyrFn4` (0x4836d0) is
    the order of the products of `CARRIER_WORLD`. Each product and
    each sum is the same as in retail. `y1` before `z1` in the macro
    makes the function worse (116 blocks, not 114).
  * A word that VC6 extends with `xor %eax,%eax; mov 0x282(%edi),%ax`
    and then tests as a short (`test %ax,%ax`, `cmp $0x10,%ax; jge`) is
    an `unsigned int` local that gets the word, with the test
    `if ((unsigned short)h)`. An `unsigned short` local gives no `xor`
    (`FindVehicleTarget`, `FindPlaneTarget`).

* (wave 5) A copy of a parameter in a local with an initializer
  (`_AITeamTask *t = task;`) is loaded at the entry, before the first
  call, and a float local then gets the dead slot of the parameter
  (`ChooseTeamTask` 0x40b680).
* (wave 5) A `switch` whose cases assign the result and `break` gives
  the cases in source order and the shared return last; cases that
  `return` put the return copy before the cases (`ChooseTeamTask`).
* (wave 5) The same block written two times (`if (!t) {A} else if (c)
  {A} else if (d) goto done;`) is merged and comes first, with a `je` to
  it from the first test (`ChooseTeamTask`).
* (wave 5) A message reader: a local record with the end pointer, a
  `while (1) { if (p >= w.end) break; ... }` loop, and an inline search
  of the handler table that loads the type before the test of the table
  (`NetDispatch`). A message that is skipped is an `if` block that falls
  to the shared `p += size`, not a `continue`.
* (wave 5) The failures of an inline `Put` jump to the first `return
  -1` when the rest is in an `else { }` and the result of the inline
  function is tested (`if (Put()) return -1; return 0;`, `SendToHost`).
* (wave 5) A local copy of a pointer parameter (`p = ids; *p++ = ...`)
  changes the choice between a scratch and a saved register
  (`ListMissing`).
* (wave 5) An index loop `for (i = 0; i < rest; i++) data[i] = next[i];`
  gives one pointer and the hoisted difference `next - data`
  (`NETQUEUE::Get`).
* (wave 5) A store through a pointer local to a part of a structure
  (`net = &pl->net; ++net->seq;`) makes VC6 load the other fields of
  the structure again after it. Use this, not `volatile`
  (`ServerSendQueued` 0x4a4030).
* (wave 5) `if (x != old) dirty = 1; break;` in two cases gives each
  case its own copy of the store and return. The form `{ dirty = 1;
  return 0; }` is merged between the cases (`PLAYERSTATS::Event`).
* (wave 5) A dead loop in retail that only loads a byte is an inline
  function whose result is not used. The parameter of the inline
  function gives the `lea` of the biased pointer (`CSCORE::Make`: the
  count of the used players).
* (wave 5) `if (name) strcpy(d, name); else strcpy(d, "Unknown");` gives
  the `lea` of d before the choice. A result pointer set to 0 before a
  search loop that ends with `break` gives `xor eax,eax` before the loop
  (`AddWaypoint` 0x487e00).
* (wave 5) Each branch of an if/else that stores its own count in a
  global (`g_NumKeys = p.numKeys;` / `g_NumKeys = n;`) keeps n in memory
  in the loop of the else branch; one store after the join keeps it in a
  register (`LoadKeyDefs` 0x4e45c0).
* (wave 5) A value in a local before the stores of zeros
  (`r = FixedDiv(...) >> 16; c.a = 0; c.b = 0; c.radius = r;`) moves
  the load of a parameter after the zeros; the direct store does not
  (`DrawMapArea` 0x46bf60).
* (wave 5) `m = o->model; abs(m->mesh->parts->a) - abs(m->mesh->parts
  ->b)` (the common part written two times) gives other registers than
  a local for the last pointer: the local m gets eax again (`CraneFall`
  0x46c5b0).
* (wave 5) A loop that counts up and does not use its index (`for (i =
  0, obj = list; i < g_Count; i++, obj++)`) becomes a down counter in a
  second register (`mov %edx,%esi ... dec %esi`), and the count stays in
  the first for a later loop. A down loop in the source (`n = g_Count;
  n > 0; n--`) counts in the register of the count (`StartStats`
  0x4a51f0).

* (wave 5, s4) Facts from the near functions of the menus, the map and
  the scars:
  * A local that a loop uses and that later gets `&x` for a call cannot
    stay in a register. Retail has it in a register: the loop locals
    are block locals, and an inline function with value parameters
    takes the addresses (`VonButton` in `cmap.cpp`: `CmapVonPage`
    0x42bb10, `CmapPlayersPage` 0x42c000).
  * In an index loop on a global array (`array[i].field`) the base of
    the loop pointer is the field that the body reads most. A block
    local `char *name = array[i].text` (the address of an array field)
    makes its offset the base. This is also true for a pointer loop
    (`for (i = n, b = array; i; i--, b++)`): in `DrawButtons`
    (0x429000) `b->image` read in each expression, with no local copy,
    gives retail's bias +0x24.
  * Stores through pointer locals to fields of an object (`p = &b->x1;
    q = &b->x2; q[0] = p[0] + 16;`) are alias barriers: VC6 then does
    the statements before and after in source order and reads the
    other fields again (`b->flags |= 4` and `b->flags &= ~1` are not
    merged). Without such a store the order of direct stores to one
    object does not show in the code (`CmapPlayersPage`).
  * A function that retail's caller ignores can return a value: `lea
    ...,%eax` for the last global store, where ours used ecx, and the
    store of the pointer before the store of the count show `return
    g_CurScroll;` (`AddScrollBar` 0x429470).
  * A compare loop on two strings where retail keeps `*a` in al, tests
    `*b` in memory and calls toupper on `*a` first is an inline
    function `(char *a, char *b)`; the same loop on locals of the
    caller reads the other string first (`NameSame` in
    `novaworld.cpp`, `NameValueFind` 0x486340).
  * A constant that retail keeps in edi or ebx across a call (`mov
    $0xff7f7f7f,%edi ... call ... push %edi`) is a local object: `GCOLOR
    c(color);` in an inline function with an `unsigned long` parameter.
    An inline function with a `GCOLOR` parameter is not expanded (the
    class has a constructor). Two expansions of one inline function
    have two sets of local arrays (`DrawButtonImage` in `neticon.cpp`).
  * `mov %ecx,%edx` where retail has a second register for a value that
    ours changes in place shows a second variable (`left = width + 2 +
    x;` then `x = left;` in the last else) (`DrawButtons`).
  * `x >>= 1` on a field through an unsigned cast (`*(unsigned int
    *)&h->spin[0] >>= 1;`) and `x = (unsigned int)x >> 1` give the same
    instructions with other registers (`HullUpdate` 0x4f3fb0).
  * A read through a pointer local after a store to the same object
    (`h->place.pos.z = ...; MapCrater(pos->x, ...)`) comes after the
    store; the read through the object itself (`h->place.pos.x`) comes
    before it (`HullUpdate`).
  * An inline allocator with `return p` in its retry loop and an early
    `return 0`, and nested ifs with the failure code at the end, give
    retail's exits; `goto fail` puts the failure block at the first
    goto. A macro argument is computed after the test that the macro
    has before its use; an inline parameter is computed before it
    (`ScarAlloc`, `SCAR_REALLOC` in `scorch.cpp`).
  * `cmp $0xffff` on a full register after `xor; mov %cx` is a compare
    of an `unsigned short` (the indices of `AddScarTriangle`).
  * The linked score gives a global of ours to a retail address that
    is one after the end of an array, when a loop compares its pointer
    with that end and our next global is another one. One more element
    in the array keeps the end address in the array (`g_VonLines`).

  * A recursive inline function is expanded one time, and the second
    level is a call to its out-of-line copy (`PtlArray::Get` 0x5531c0
    calls itself after `Reserve`; `particle.cpp`). The out-of-line
    copy of a callee (`PtlArray::Reserve` 0x553230) comes from the
    first caller that does not expand it: no pragma is necessary.
  * The inline budget refuses the deepest level first. One more level
    (`PtlNewItem` around `Get` in `_PtlEmitter::Draw` 0x555360) moves
    the refusal to `Reserve` in that expansion only. Dead inline calls
    (`{ int t = 0; if (t) { ... } }`) use the budget and give no code.
  * A function that retail calls in one place and expands in another
    (`PTLBOX::Sphere` 0x554450) needs `#pragma auto_inline(off)` on it
    and a second inline copy (`BoundSphere`) for the expansion.
  * Locals of sibling blocks share stack slots. Retail's frame size
    shows which locals were declared in blocks (`DrawGroup` 0x550e00,
    `_PtlEmitter::Draw`, `_PtlEmitter::Update` 0x554010).
  * A float compare of two memory operands is `fld a; fcomp b` when
    the operands are members (`v->y`) or indexes (`((float *)v)[1]`).
    It is `fld a; fld b; fcompp` when an operand has the form
    `*(float *)((char *)p + off)` with `off` not 0 (`PTLBOX::Add`).
    With the same form, `1.0f / x` is `fld x; fdivr 1.0` and `acc += x`
    loads `x` first; a typed structure pointer gives `fld 1.0; fdiv x`
    and `fld acc; fadd x` (`PTLCHILDREC` in `_PtlEmitter::Update`).
  * Two structure copies from one source (`e0 = pos; d4 = pos;`) store
    the words of the first copy in the order y, z only with the
    destination of the first copy in a pointer local (`PTLVEC3 *v =
    &unknowne0; *v = pos;`).
  * `if (c) { A; tail; continue; } B; tail;` in a loop keeps the two
    tails apart, in that order. `if (!c) { ...; continue; }` at the
    start of the loop body puts its tail between them. A `goto` to a
    shared tail gives other code (`_PtlEmitter::Update`).
  * A second pointer local for a second loop (`char *s`) in place of a
    used one (`p`) changes the stack slot of the spilled pointer.
  * The operand of a float sum or of an int product that is read
    through a cast of a byte offset (`*(float *)((char *)p + off)`) is
    loaded first, for each order in the source. A member of a typed
    structure is loaded in the source order: `dur + d->delay` gives
    `fld dur; fadd delay`, and `size * count` gives `mov size; imul
    count` (`_PtlEmitter::Start` 0x553ae0, with the local structures
    `PTLDATAF` and `PTLEMITF`). An index (`((float *)p)[n]`) does not
    change the order of a sum.
  * A structure copy after a copy through a pointer local (`PTLVEC3 *v
    = &e0; *v = pos; d4 = pos;`) loads each word from the source
    directly and stores it through `lea d4` (`_PtlEmitter::Start`).
  * The pointer of an inner loop that VC6 makes for `b = &array[j]`
    points to the field that the loop reads second (not to the start
    of the element). The start values of the pointers of the outer
    loop are written in the order in which the expressions are first
    read, and `a = &array[i]` in the inner loop counts at its place
    (`render.cpp` `LinkVehicleParts` 0x523450).
  * A `goto found` out of an inner loop to code after it, a `break`
    with a test after the loop, and a `while` loop with the body at
    its end all give the body after the `ret`. The body in the inner
    `for` loop after `if (...) continue;`, with pointers to the two
    elements, gives retail's layout (`LinkVehicleParts`).
  * `n = a + b` of two vectors gives one counter (`x + 1`) for the
    loop; `n = a; n += b;` gives the counter `x - 1` and the test `lea
    1(x); cmp` (`particle.cpp` `PtlNormalMap` 0x557060).
  * A float literal that is 1.0 after rounding (`0.99999999f`) is
    folded as 1.0. A 1.0 that retail multiplies with from its own
    .rdata is a constant object, not a literal (`PtlNormalMap`).
  * Retail calls the copy of the constructor `D3DXVECTOR3(x, y, z)`
    (0x5536a0) for one sum or product of a function and expands it
    for a later one (`_ParticleEffect::SetPos` 0x5535a0,
    `_PtlEmitter::Move` 0x5544c0). The budget refuses the deepest
    level first: the operator that retail calls the constructor for
    is one inline level deeper (`PtlVecAdd`, `PtlVecScale`), and dead
    sums or products at the end of the function use the budget (4 in
    `SetPos`, 14 in `Move`). The original functions that made this
    level are not known.
  * A pointer `d = base + 8` that is read one time after stores to
    `this` is folded (`mov 0x90(%eax)`). With the stores in an inline
    member function of a part of `this` (`PTLBOX::Clear`), VC6 keeps
    `add $8; mov 0x88(%eax)` and the load before the stores (`Move`).
  * A `static` local with a guard is initialised at the place of its
    declaration: the guard of `t` in `Move` is after the three
    statements before it.
  * A `switch` of three cases gives `dec; je` chains; retail's `cmp
    $1; jne` is an `if`/`else if` chain (`_PtlEmitter::Emit`).
  * A loop `do { if (a) { tail; return; } ... } while (b);` in an
    `if (b)` gives a copy of the test of `a` at the end of the loop.
    When retail jumps back to one test of `a`, and has one copy of
    the tail for each exit, the source is `while (b && !a) { ... }
    tail;` (`_PtlEmitter::Tick` 0x555170).
  * The result of an inline function with a conditional result
    (`PtrList::First`) in the first clause of a `for` is used by
    jumps. As a statement before another statement (`m = First(1);
    alive = 0; for (; m && ...`), VC6 computes the value (`setne;
    dec; and`) (`_ParticleManager::Update` 0x54ff80).
  * An inline function has its parameter in a register for the full
    loop (`push %edi`); the same loop written in the caller reads the
    member again. A local copy (`ps = pass`) gives the same code as
    the inline function without its cost in the inline budget
    (`_ParticleManager::DrawEffects` 0x54fe30).
* A global that retail loads again in each pass of a loop that stores
  through a pointer is in the same object as the array the pointer goes
  into: VC6 knows that a store into one global cannot change another, but
  not that a store into one member cannot change another member. Make
  the globals members of one structure; do not use `volatile`. pcx.c's
  bmp_Palette 0x56dc20 (IMGINFO: the palette, the size and the count of
  colours).
* `(i + 1) & 0xff` in `int` arithmetic gives `inc; and $0xff` in the
  register of the index. `(unsigned char)(i + 1)` uses one more register
  (rstream1.cpp's `CWaveTables::Value` 0x536dc0).
* Three written copies of one block (an inline function that is called
  three times): VC6 merges the copies when the tests before them are one
  condition (`!w || !def`). It keeps the third copy when the first test
  is a `goto` into the block of the second test (`if (!w) goto plain;
  def = w->def; if (!def) { plain: ... }`) (arty.cpp's VehicleEye
  0x4d3f30).
* A use of the address of a parameter that only the optimizer removes
  (`{ int t = 0; if (t) Trace(&n); }`) keeps the parameter in its stack
  slot and changes the value that gets the callee-saved register
  (player.cpp's SelectSlotWeapon 0x489680).
* `% 25` is always an `idiv`, also when the quotient is there; `/ 25` is
  the multiplication by the reciprocal.
* VC6 strength-reduces `(0xff - i) * 2` in each source form (inline
  functions, loop forms, a second counter). Only a form that is not
  linear (`i ^ 0xff`) stops it (the `CWaveTables` constructor 0x536b20).
* `if (n) { do { ... } while (--n); }` with a `goto` out of the body makes
  VC6 copy the body; `for (n = count; n; n--)` gives one copy with the
  count in a stack slot (mapfile.cpp's ReadSaveGame 0x46e4a0).
* A `switch` on `count - 2` gives `dec %eax; cmp $3,%eax` when the
  difference is in a local that an earlier comparison uses; a `switch` on
  `count` gives `lea -3(%ecx),%eax` (action.cpp's ParseAction 0x401690).
* After `test %eax,%eax; jne`, VC6 knows that eax is 0 and removes the
  `xor %eax,%eax` of a `return 0`. But a store of 0 in the same block
  uses a zero register of the full function if another 0 (a loop index)
  can share it (ParseAction; no source form found that stops this).

* Two `if` statements with the same test, one after the other (`if
  (full) { A } else { B }  if (full) { C }`): VC6 joins them. It puts the
  start of C (to its first jump) directly after A, and the remainder of
  C after B; the calls at the ends of the arms of an if/else in B are
  then not merged. A layout in which the end of an arm is after the else
  arm shows this source form (`gameloop.cpp` `StartMission` 0x4b95af).
* A function that ends with a store (`done: g = 0; }`) and whose early
  exits are `goto done`: VC6 copies the store and the epilogue to each
  exit (each copy uses the zero register that is free there). If one
  exit is written as `g = 0; return;`, VC6 copies the full block of a
  label into each unconditional `goto` to it. Two exit blocks that are
  equal instruction for instruction are merged; retail's copies differ
  in the register of the store (`StartMission`).
* The depth of an inline call counts. A call in an inline function that
  an inline function calls (depth 3) is not expanded when the same
  callee is expanded at depth 1 in the same caller. A wrapper (`inline
  void F(void) { F2(); }`) adds one level: `LoadTerrainFiles` in
  `StartMission` (retail calls MenuText and LoadMessage only there).
* VC6 expands a function that is defined AFTER its caller in the file
  (`Unknown4bd120` in `StartMission`); `#pragma auto_inline(off)` around
  the callee stops it.
* A local for the result of a call that is an argument (`text = F();
  G(text, a, b);`) makes the call of F come before the pushes of a and
  b. With `G(F(), a, b)` the pushes of a and b come first.
* Two expansions of one piece of code that use the SAME stack slots for
  their buffers are a macro on the locals of the caller (or the code
  written twice), not an inline function: an inline function gets new
  slots for each expansion (`LoadMissionTexts` in `StartMission`).
* An inline function that returns 1 or 0 after stores (`g_Abort = 1;
  return 1;`), used as `if (F()) goto x;`, gives `mov $1,%eax` and the
  stores from eax, then a jump to x (`LoadAborted` in `StartMission`).
* VC6 makes `((f >> 3) & 8) | 5` into `(f & 0x40 | 0x28) >> 3`, and reads
  a char field for it as one zero-extended byte.

* A constant that retail keeps in a register and TESTS (`mov
  $0x400,%ebx; test %ebx,%ebx; jle`) is a difference of two pointers
  (`end = buf + sizeof(buf); ... F(buf, src, end - buf)`): VC6 folds the
  difference after it removes constant tests. The same for a length
  that retail computes late with `lea buf; sub` (`p - buf`, with p the
  address that an inline function returns): `gameloop.cpp`
  `WriteServerInfo` (0x4b9000).

* (wave 6, rotor.cpp) C++ globals with an initialiser of zero (`int g =
  0;`, `VECTOR v = { 0 };`) go into the `.bss` of the object in the order
  of their definitions, each structure of more than 8 bytes at a multiple
  of 8. Globals with no initialiser go before them, in the order that
  their names give. Retail's order of the camera globals
  (0x7f2d98..0x7f2e14) is the order of definitions with these gaps.
* (wave 6) A scalar global that VC6 keeps in a callee-saved register and
  loads again after each call (`mov g,%ebx` directly after `call`), where
  retail loads it into a scratch register at each use, is a member of a
  structure in retail. VC6 gives a register to a global scalar for the
  full function; it does not do this for a member of a global structure.
  `UpdateCamera` (0x43b5e0): with the camera state as one structure, x
  gets ebx, the mode gets edi and 250 instructions agree that did not.
  A structure of one member at the address of each global does not do
  this: the members must be in one structure with one base.
* (wave 6) Stack slots in a function with block locals (`UpdateCamera`):
  first the locals that are never in a register, in the order of their
  declarations (a `volatile float`, a pointer that the loop keeps in
  memory, a structure), then the spilled register locals. A spilled local
  takes the slot of a local that is dead (x took the slot of the float
  that the last block uses). Temporaries of the compiler (the pointer of
  a strength-reduced `list[k]`, the step of `i * 0x10000`) take the slots
  of the address-taken locals of other blocks. Two address-taken `int`
  locals of a block get their slots in the order of the declaration
  (`int c, s;` gives c the higher address).
* (wave 6) `(i * 0x10000) >> 2` in a loop gives a step variable in a
  stack slot (`movl $0x10000,slot` after the test before the loop, `add
  $0x10000` at the end). `(i << 16) >> 2` gives `shl $0x10` in the loop,
  and a step in the `for` statement is set before the test.
* (wave 6) A local structure whose members are summed in a loop
  (`sum.x += out.x;`) keeps the members in registers and stores each one
  again after each add. Three `int` locals do not store again.
* (wave 6) Open: a `float` local that retail keeps in memory (`fstps`
  one time, `flds m; fmuls k` at each use, scheduled freely) where VC6
  keeps ours on the FPU stack (`fld %st(1); fmuls k`). `volatile` gives
  the store and the loads, but pins them in the order of the statements
  (`UpdateCamera`; its note lists what was tried).

* (wave 6) After a call, the registers that hold spilled locals are loaded again in
  the order of the first assignments of those locals in the function. In
  `MsgRound` the statement `type = m->type;` must come after the two
  object pointers; then `m` is loaded before `type`. Change the order of
  the first assignments when two reloads are exchanged.
* (wave 6) When a function computes a size, copies it and then adds to it, the
  first variable gets the register and becomes the total; the copy stays
  in memory (`ReadOccluders`: `total = n * size; hdr = total; total += ...`).
* (wave 6) `a = 0; b = 0; c = 0;` and `a = b = c = 0.0f;` push the floats on the
  FPU stack in different orders. The variable that stays on the FPU stack
  across a loop is the one that was loaded first.
* (wave 6) `x = rand() % 10 - 5; y = rand() % 10 - 5; p += x * k; q += y * k;`
  multiplies after the second call. `p += x * k;` before the second call
  loads and stores `p` before that call.

* (wave 6) `(c >> 16) & 0xff` of a register local gives a store of the
  local to its home slot and a byte load from the slot at +2 (`mov
  %eax,0x8(%ebp); mov 0xa(%ebp),%dl`); `(c >> 8) & 0xff` gives `mov
  %ah,%cl`. `((unsigned char *)&c)[2]` (and a union) takes the address:
  the local then has a slot of its own and VC6 loads a dword and masks
  it (`_PtlParticleDef::Save` 0x5521b0). A byte load from a home slot
  is thus a shift, not a cast of the address.
* (wave 6) The base of the pointer that VC6 makes for a loop with a
  pointer local in its body (`g = (char *)this + 0x98 + i * 0x314`) is
  the second offset that is not zero in the source order of the uses of
  g and of the pointers made from g: with the uses +0x144, +0x2cc the
  base is +0x2cc. A second local `q = g + 0x2b8` with the uses `q[6]`,
  `q[1]` moves the base to `q[1]` (`Save`). A pointer that steps in the
  `for` statement and has a use at offset 0 stays the base, but an
  address made from it (`p - 0x2bc` as an argument) became a second
  loop pointer.
* (wave 6) Three floats of a vector as arguments of a variadic call:
  with the members of a structure (`PDF(this, D3DXVECTOR3, off).x`)
  VC6 gives `flds; fstpl 4(%esp); add $4,%esp` and `sub $8,%esp; flds;
  fstpl (%esp)`; with three `float` casts of the offsets it gives
  `flds; add; fstpl` (`Save`).
* (wave 6) `n = g_Count; if (n >= 32) n = 32; if (i >= n) break;` in a
  `while (1)` loads the global again at the head of each pass (one test
  at the top, a `jmp` back). `i < (g_Count < 32 ? g_Count : 32)`, in a
  `for` or in `while (1)`, keeps the global in a register and loads it
  again at the end of the body (`Save`).
* (wave 6) Two webs of one local (`fl` for two different words in two
  if blocks) and two locals (`fl`, `mv`) give different stack slots to
  the other locals; the names and the order of the declarations did not
  move them. A local of an inner block against a local of the function
  changed the order of two reloads (`mov 0x8(%ebp),%edi; mov
  -0x4(%ebp),%esi`) after a block that uses esi and edi (`Save`).
* (wave 6) A first update of a field through a pointer local to the
  field (`int *z = &obj->pos.z; ... *z += k;`), declared after the copy
  `p.z = obj->pos.z`, stops the reuse of the copied value: VC6 reads the
  field again with the addressing of the object (`0x10(%esi)`). Three
  adjacent updates (`p.z += A; p.x -= B; *z += C;`) give three loads,
  the operations, then the stores in the source order
  (`SetObjectLightAt` 0x524200).
* (wave 6) The size of the frame is a check of the sizes of the local
  structures: `ParseDefs` (0x54ee50) showed that PTLPARTICLEDATA has
  0x123c bytes. Two structures that are local to sibling blocks share
  the stack, and their constructors run in the blocks.
* (wave 6) A constructor made larger with dead locals does not change
  the inline decision of the other callees of a function (`Reset`
  0x54be50). `#pragma inline_depth(0)` also removes the null test of
  `delete p`.

* (wave 6, t3) An inline `__asm` function whose arguments retail copies
  to the stack from the last to the first (`mov 0x24(%edi),%eax; mov
  0x20(%edi),%ecx; mov 0x1c(%edi),%edx`, then three stores) has scalar
  parameters (`int x, int y, int z`). A structure by value gives a `lea`
  of the source and a copy from the first member to the last
  (`explode.cpp` `UpdateDebris` 0x4594e0).
* (wave 6, t3) All the forms of `x * -12` (`-(x * 12)`, `-x * 12`, a
  local for the product) give `lea 0(,%eax,4); sub; neg; shl $2`.
  Retail's `lea 0(,%eax,4),%ecx; lea (%ecx,%eax,8),%eax; neg %eax` is
  `-((x << 2) + (x << 3))` (`GroundVehicleUpdate` 0x455050).
* (wave 6, t3) Two locals that compete for the last register: one more
  real read of the loser changes the choice; the order and the names of
  the declarations, a dead use, initialisers and inline helpers do not
  (`UpdateDebris`: h and def). The loser stays in a dead parameter slot
  and is loaded again before each use.
* (wave 6, t3) `next = e; ...; next++;` with e not used after the
  increment is one variable for VC6. With e used after the increment
  (`next++; memcpy(e->buffer, ...)`) VC6 makes `lea 0x10(%esi),%edx` at
  the increment. When the loaded variable is the one that is incremented
  and a copy of it is used for the fields (`next = q->tail; ...; e =
  next; ...; next++;`), VC6 copies the register at once (`mov`), adds
  later, and the zero register that had the register of the copy ends
  there (`que.cpp` `que_Add` 0x5c19e0, not identical yet: the registers
  are rotated).
* (wave 6, t3) A `volatile` read stops VC6 from moving a later compare
  above it (`neticon.cpp` `NewPlayerList` 0x4288d0: the compare of the
  loop entry stays after the volatile load of the loop pointer).
* (wave 6, t3) A local for a value that is used two times takes a
  register before the parameter does. With `v = (unsigned)obj->f >> 16;
  g = 0x10000; if (v <= 0x10000) g = v;` the local has eax and obj has
  ecx. Retail has obj in eax and the values in ecx and edx: the source
  is one conditional expression with the value written two times, `g =
  (x >> 16) > 0x10000 ? 0x10000 : (x >> 16);`. VC6 joins the two reads,
  and the code of the limit is the same (`cmp; movl $0x10000,g; ja; mov
  %ecx,g`). `TurretLight` 0x459090 is identical only with this form
  (and `DrawTurretVehicle`, which inlines it, stays identical). An `if`
  and `else` with the value written two times puts the store of the
  constant before the load.
* (wave 6, t3) The operand order of the float products in a sum does not
  come from the source order: 16 orders of `from[i] * to[i]` give the
  same code. The split of the sum into statements (`c = a + b + d; c +=
  e;`) changes it (`QuatSlerp` 0x5606d0).

* A long parser of keywords (`ParseItemDef` 0x464350, 10 KB) is one
  chain of `if`/`else if` with one `return 0` after the chain, not a
  list of `if (...) { ...; return 0; }`. The evidence in retail: the
  conditional jumps that leave an arm go to the LAST `return 0` of the
  function, the last test is `jne` to a `return 1` block (no
  `neg; sbb; neg`), and the first tests (`if (!t) return 0;`) keep their
  own copy of the epilogue. VC6 puts a copy of the epilogue at the end of
  each arm of the chain. All `return 0` statements that are different
  statements share one copy for their conditional jumps, and VC6 chooses
  that copy in a way that changes with the source. VC6 accepts a chain of
  100 `else if`.
* In such a chain VC6 shares the tails of the arms (the code of an
  inline `strcpy`, a store of a constant): the first arm keeps the code
  and the other arms jump to it. An arm with an explicit `return 0` has
  another tail (it ends in another statement) and does not share. Thus a
  loop in an arm leaves with `break`, not with `return 0`.
* Two arms with the same body (`"decoration"` and `"foliage"` set 2,
  `"powerup"` and `"object"` set 6) give `je` to the body of the later
  arm. An `a || b` test gives `je body; jne next; body` in a list of
  `if` statements, but VC6 moves the body to the end of an `else if`
  chain: write two arms.
* `if (strlen(s) >= 30) s[30] = 0; strcpy(d, s);` loads `s` and `d`
  again after the store. When retail has a path with no second load (the
  short string) and a path with the store and the loads, the source has
  two `strcpy` calls: `if (strlen(s) < 30) strcpy(d, s); else { s[30] =
  0; strcpy(d, s); }` (the begin block of `ParseItemDef`).
* A local that is live across an inline `memset` (`rep stos` uses edi)
  can be in edi and in a stack slot: VC6 stores it when it gets its value
  and loads it after the `memset`.
* A pointer that walks an array of the parameter (`add $8,%esi` on the
  register of the parameter, the pointer kept in the parameter's stack
  slot) is VC6's induction variable for an index loop (`for (i = 1;
  t->token[i] && k < 16; i++)`). A `char **p` local gets its own slot.
* `(atoi(s) * 65536) >> 16` gives `shl $16,%eax` directly after the
  call; `(atoi(s) << 16) >> 16` does the shift later, in another
  register.
* An inline search function that takes the array and uses the global
  index itself (`(char *)&defs[g_Index] + 0x3a4 + i * 0x38`) gives
  `index * size` in one register and the base added last; the same
  function with a pointer to the element as its parameter adds the base
  first (`NewDeathFx` in `ParseItemDef`).
* The order of two calls in one expression (`GetTickCount() + rand()`)
  does not follow the source. VC6 calls first the function that has the
  LATER declaration in the translation unit, for `a() + b()` and
  `b() + a()` and also for `-`. Thus the order of two calls in retail
  shows the order of the `#include` lines: `ServerFrame` (0x4aabd0,
  `srvgame.cpp`) calls `GetTickCount` first, thus `<stdlib.h>` is before
  `<windows.h>` there.
* A value that is kept across a call gets a callee-saved register
  BEFORE a constant that VC6 keeps in a register when the value has a
  name (a local, a local of an inline function or a parameter of an
  inline function). A value with no name (an expression temporary) gets
  its register AFTER the constant. In `ServerFrame` the named key
  (`key = GetTickCount(); key += rand();`, or the parameter of
  `SVRKEYS::Add`) got esi and moved the constant 3 to ebx; that changed
  the registers of the full function (26 different blocks). The sum as
  one expression put the constant in esi and the key in ebx, as retail.
  When a constant is in the "wrong" callee-saved register, look for a
  named local that must be an expression.
* A second (biased) pointer in a loop on an array of structures
  (`lea 0xaee54(%ebx),%esi`, then all the fields through esi) shows
  inline functions with a pointer to a member as their parameter
  (`StartStats(&q->stats)`). The accesses through the parameters set
  the bias; an access through the loop pointer itself does not count.
  With one inline function the bias is its second access with an offset
  that is not zero (the order of the statements in the function moves
  the bias; an access with offset 0 does not count). With a nested
  inline function the parameter of the inner function sets the bias.
  With two inline functions one after the other the rule is not known:
  in `ServerFrame` the function that clears the statistics gave a bias
  on `stats.countc` (+0x0c), and the same function with
  `Sent(&q->stats, 0x200)` (`s->count8 += n; s->count10++;`) after the
  send gave retail's bias on `stats.count` (+0x14). When the bias is
  wrong, make inline functions of the other accesses to the same member
  in the loop body.
* `for (q = g_Server->players, i = g_Server->count; ...)` (the pointer
  first) gives a new load of `g_Server` for the count; the count first
  gives one load for the two fields.
* Three equal sequences `mov f,%eax; cmp %edi,%eax; jle; dec; store; jmp;
  store 0` where our code loads the next field before it stores the
  previous one are calls of one inline function with a pointer parameter
  (`CountDown(&q->unknown78)`), not three `if/else` statements.
* A local that is declared in an inner block (`QUEUED *m, *next;`) can
  share a stack slot with a local of the function; the frame is smaller
  by 4 bytes (`ServerFrame`).
* A cast to `float` of a float expression emits no instruction, but it
  changes the order in which VC6 does the parts of the expression.
  `(float)((float)a->frames / g_Rate) / a->unknown0c` loads the two
  integer fields before the first `fild`; without the outer cast the
  second load is after the `fild` (`SetAnimChannel` 0x417ef0,
  `bone.cpp`). `(float)((1.0f - t) * p->x) + t * p2->x` calculates the
  first product first; without the cast VC6 calculated `t * p2->x` first
  in the first of three such statements (`AnimBones` 0x4171a0). When
  only the order of two loads or two products is different, try a cast
  on the part that retail does first. The original source possibly had
  inline functions that return `float` there.
* All the steps of a loop in the `for` line (`for (i = 0; i < n; i++,
  ch++, mats += 0x30, pts += 3)`) give other stack slots and another
  order of the adds than the same statements at the end of the loop
  body: the slot of a strength-reduced index comes before the slot of a
  pointer that the `for` line increments, and the adds follow the order
  in the `for` line (`AnimBones`). When two stack slots are swapped and
  the adds at the end of a loop are in another order, move the steps to
  the `for` line.
* A field that is read through a pointer local to a member (`c =
  &s->b; ... c->anim`) is loaded again after a store through the
  structure (`s->step = ...`); the same field read as `s->b.anim` is
  loaded early, before the store (`BlendAnim` 0x417f90). This replaces a
  `volatile` read.
* VC6 copies a small end of a function (one store and the epilogue) to
  each jump that goes to it. Three equal copies of `mov g,%reg; mov
  %reg,field(pl); pop...; ret` are ONE statement after the loop, with a
  `break` in the loop and no `else`, not three statements with `return`
  (`CheckCrcs` 0x4b3fc0, `cheats.cpp`). The registers of the copies show
  it: with three source statements VC6 gives eax to the first statement
  in the source; with one statement the copy after the loop has eax and
  the copy of the `break` has ecx.
* A frame with dwords that no instruction uses, and a pointer that stays
  in memory (`mov -0xc(%ebp),%eax; add $4,%eax; mov %eax,-0xc(%ebp)`)
  where our pointer goes into the dead slot of a parameter, is a local
  structure with the pointer as one member (`struct { int unknown0[3];
  char *p; } r;` in `CheckCrcs`): VC6 keeps the full structure and does
  not move a member to the slot of a parameter.
* `v = MSGREADU(r.p, int); crc = crcs[i];` (the read first) gives the
  message value in eax and the table value in ecx; the two statements in
  the other order exchange the registers (the instructions keep their
  order) (`CheckCrcs`).
* A local `BITMAPINFOHEADER` that `CreateDIBSection` gets is a
  `BITMAPINFO` (4 more bytes in the frame: `GFont::Create` 0x5ad4a0).
* An element of an array of structures in a loop on its index
  (`m_Glyphs[c - 0x20].u0 = ...`, no pointer local) gives a
  strength-reduced pointer with a bias on the SECOND field that the loop
  uses (`lea 0x170(%ebp)`, the first store through `-4(%eax)`); a local
  `g = &m_Glyphs[c - 0x20]` gives the bias on the third, and a pointer
  with `g++` gives no bias. Stores through the strength-reduced pointer
  stop VC6 from an early load of a local whose address is taken (the
  sums for u1 and v1 come after the stores of u0 and v0)
  (`GFont::Create`).

* Facts from the wave 6 work on the near functions:
  * VC6 merges two equal blocks (`*color = C; return 1;`) of one
    function: the jump to the second goes to the first. A different type
    of the store (`*(int *)color = C;` and `*color = C;` with a DWORD
    pointer) keeps the two blocks apart, with the same bytes
    (`hudmisc.cpp` `FlagColor` 0x506c20).
  * A sum in a NEW local (`turn = t - a + b;`) is calculated at its
    statement, in the written order. The same sum assigned to one of its
    operands (`t = t - a + b;`, `t -= a; t += b;`) becomes `t += (b -
    a)`, and a sum written in an argument is calculated at the call
    (`rounds.cpp` `FireSpread` 0x48e9c0).
  * When retail calculates differences in the scratch registers and
    keeps the values of one of the two points only in stack slots, the
    differences are written from the fields (`dx = b->x - a->x;`) BEFORE
    the copies of the points (`ax = a->x; bx = b->x;`). VC6 joins the
    loads; the copies that have only one more use stay in memory
    (`sky.cpp` `WaterCross` 0x4f6080).
  * Two tests that read the same global again, each with the full
    condition (`if (g_Multiplayer && !g_IsHost && ...) {...} else if
    (g_Multiplayer && g_IsHost && ...)` after a `return` on
    `!g_Multiplayer`), give retail's second `test` of the register and
    its jump targets. Locals that hold the global do not (`farp.cpp`
    `FarpRefuel`, `FarpLand`).
  * `memset(pos, 0, sizeof(pos))` of three ints gives `xor %ecx,%ecx`
    and three stores from the scratch register. Three statements `pos[i]
    = 0;` with other zero stores near them can put the zero in a
    callee-saved register for the loop that follows (`cmp %edi,%esi`,
    `push %edi`). The place of the memset between the other stores sets
    the order of the stores (`menuctrl.cpp` `init_3di` 0x4d5ea0).
  * A pointer that steps with the index (`for (c = arr; i < 14; i++,
    c++)`) gives a loop that ends with `cmp $0xe` on the index. `c =
    &arr[i]` in the body gives a compare of the pointer with its end
    (`chardefs.cpp` `LoadCharAttrs` 0x418a20).
  * A pointer that is set before a test (`a = g_Names; if (name) for
    (; a->name[0]; a++)`) has its `mov` before the `je` of the test. Set
    in the `for`, the `mov` is after the second test (`AttrBit`, inline
    in `LoadCharAttrs`).
  * An inline function with three double parameters (`ScarLen(x, y,
    z)`) that gets int fields loads them z, y, x. When the caller uses
    the conversion of the first field again after the call, VC6 keeps
    it in a stack slot (`fstl`, then `fldl`); a local double for it
    stays on the FPU stack (`scorch.cpp` `AddScar` 0x527e10).
  * Field copies to a vector whose address was used before (`Cross(&u,
    ...)` and then `u.x = p->u.x; u.y = ...`) are not moved after the
    next loads: each store is directly after its load. Copies to a
    vector whose address is not used have their stores one load later.
    Retail's pattern thus shows that the copy and the earlier output
    are one variable (`AddScar`).
  * A short that retail stores with 16 bits at +2 of a 4-byte slot
    (`mov %dx,0xe(%ebp)`) is the second element of an array of two
    shorts. A single short in that slot gets a 32-bit store at +0
    (`dcb.cpp` `MsgStart` 0x41a9e0).
  * `if (x & 0x60)` in a loop with a free register puts the mask in a
    byte register before the loop (`mov $0x60,%dl; test %dl,...`). `if
    (x & 0x20 || x & 0x40)` gives one `testb $0x60` with the immediate
    (`MsgStart`).
  * A store before the add of a message pointer (`*(short *)q = 0; q +=
    2;`) can give `lea 0x2(%esi),%eax` for the length when a register
    holds zero. The MSGWRITE form (add first, store at `q - 2`) gives
    `mov $0x2,%eax` (`MsgStart`).
  * Inline functions that return `D3DXVECTOR3` by value give a
    temporary vector and a copy at each call. A product with 1.0f of a
    vector field gives integer copies of the matrix fields to scalar
    slots. A `D3DXVECTOR3` local in the inline function gives the store
    and the load of its y while its x stays on the FPU stack
    (`ocean.cpp` `ViewRay`, `SeaRay`).
  * A chain assignment stores its last (innermost) target first: `a =
    b = c = v;` stores c, then b, then a (`ocean.cpp` `DrawSeaPlane`).
  * VC6 folds `x * 0.5f * 0.0078125f` into one multiply. A statement
    between them (`q = q * 0.5f; sc = 1.0f - q * 0.0078125f;`) keeps
    two. `0.9f * 0.75f` in the source gives the float 0x3f2ccccc,
    which is retail's value; the literal 0.675f does not (`ocean.cpp`
    `DrawSeaWaves`).
  * A difference of two pointers to rows (`(float (*)[48])row - s.v`)
    gives one division by the size of a row in bytes (`DrawSeaWaves`,
    `DrawSeaPlane`).
  * A `volatile float` local stays in memory with one load for each
    read in the source (`DrawSeaWaves`, the reciprocal of the depth).
  * `D3DXVec3Length(&v)` gives the same code as the written square
    root of the sum of the squares in the order z, x, y.
  * The number of inline functions that are declared before a function
    can change its code: `scores.cpp` `DrawEndGame` is identical only
    with the unused inline `ScoreText` before it.
  * The order of the stack slots of spilled locals can change with the
    use counts, and not with the names, the declarations or the block
    of the declaration (`hudmisc.cpp` `DrawUserPointLabels` 0x50b050,
    open: the code is retail's, the slots are not).

* (wave 6) The members of a local structure with two or more members are
  not register variables. VC6 keeps them in their stack slots and reads
  them into a register for one block only; an array index that is a member
  is not made into a stepped pointer (`lea (%esi,%esi,8); shl $4; add
  $array` in each pass of the outer loop, and the index read again from
  its slot in the inner loop); a store to a member is done at its place
  in the source. When the address of one member goes to a function, VC6
  reads the other members of that structure again after each call. Use
  this when retail keeps a loop variable or a pointer in a stack slot,
  reads it again at the top of the loop (`mov -0x4(%ebp),%esi` with a
  `jmp` over it at the entry) and has free registers. The local
  structures are put in the frame in the sequence of their sizes (the
  smallest at the highest address), below the spilled scalars
  (`hud.cpp` `InitMfdVerts` 0x5015a0: `struct { float v1, v0; int i; } s;
  struct { D3DVECTOR p; MODEL *model; int n; } t;` is identical). A
  structure or a union with one member of 4 bytes, and an array of one
  element, are the same as a scalar. The dead use of an address
  (`{ int t = 0; if (t) f(&i); }`) is not the same: VC6 then reads the
  variable again after each call, and expressions with it are not moved
  out of a loop with calls.
* (wave 6) Four `fildl` in sequence, then a store of the last value only
  (`fstps`), the other three kept on the x87 stack until `fstp %st(0)`:
  a local structure of four floats whose address goes to an inline
  function (`f.x1 = (float)x1; ... BoxCenter(&f, &cx, &cy);`). A result
  that retail stores in a slot between the members is stored into a
  member that is dead (`f->y1 = *cx - f->x1`). Float locals, a structure
  that the function uses directly and inline functions with float or
  float reference parameters do not give this (`hud.cpp`
  `DrawCompassRose` 0x503400, `DrawHitSectors`: near, the stack slots).
* (wave 6) `sn = (float)sin(a); c = (float)cos(a) * k; ... s = sn * k;`
  with float locals computes the cosine first, stores it, and computes
  the sine when it is used. With `sn` and `s` as the members of a local
  structure of two floats VC6 computes the sine first and stores it, and
  keeps the cosine on the x87 stack, as retail does (`DrawCompassRose`).
  A structure of two floats is at the top of the frame, above the scalar
  slots.

* A `do` loop with `if (stop) break; step;` in its body: VC6 copies the
  first statements and the stop test to the end of the loop. With `if
  (!stop) step; else break;` the loop has one test and jumps back to its
  start, as retail (`pdef.h` `SkipToValue`; this made
  `PDEFSECTION::PDEFSECTION` 0x544090 identical).
* Two pointers that one loop index reads (`a[x] ^= b[x];`): VC6 steps the
  address of `a[x]` and reads `b[x]` at that address plus `b - a` (`sub
  %eax,%ecx` before the loop, `mov (%ecx,%eax,1)` in it). Two stepped
  pointers (`a++, b++`) give two `add`. `tiles.cpp` `FileFind::Find`.
* An RLE reader that keeps the packet count in a byte (`c = (c & 0x7f) +
  1; for (j = 0; j < c; j++)`) stores the byte in a dead parameter slot
  and reads it back as an int (`mov %cl,0x8(%ebp); mov 0x8(%ebp),%ecx;
  and $0xff,%ecx`). An int count does not do this.
* `if (!a) return 0; if (!f()) { ...; return 1; } return 0;` gives one
  `return 0` block at the first test, with the `xor eax,eax`, and the
  second test jumps back to it. `if (!a) return 0; if (f()) return 0;`
  gives two blocks (the first without the `xor`), and `if (a) { ... }
  return 0;` puts the block after the second test (`FileFind::Find`).
* A wrong `getline` for a `get` of the C++ library shows as a call to
  another function only: the arguments are the same. Do a check of the
  next statement (a `read` of one character after it shows `get`).

* A pointer local with a constant offset from another pointer (`HELI *h
  = (HELI *)((char *)obj + 0x18c);`) is a second base for VC6: the code
  uses one register for the two, but a load through one base is done
  again after a store through the other, and a store through one base
  does not move after a load through the other. A load is moved before
  a store only when the two have the same base. When retail reads a
  field again (`mov 0x6c(%esi),%edx` two times) between stores to the
  same object, write the stores through the other pointer
  (`airweapons.cpp` `UpdateHeli` 0x433300). An inline function with
  pointer parameters (`f(&obj->a, &obj->b)`) makes each parameter such a
  base too.
* VC6 reads a `short` or `unsigned short` global with `xor reg,reg; mov
  mem,reg16`, also for `(g & 0xffff)`, a cast, an int local or an inline
  parameter. A 32-bit read with `and $0xffff` shows an int lvalue (or a
  cast to one) in the source; a 16-bit bit-field gives shifts.

* A pair loop that retail reads with a pointer one element after the
  start of the pair (`add $4,%eax` before the loop, `mov (%eax)` for the
  value, `mov 0x4(%eax)` then `add $8,%eax` for the next key): VC6 does
  not make this from `p[1]` and `p += 2`, and `switch (*p++)` keeps an
  `add` at the top of the loop. The source form is `if (p && (key = *p)
  != 0) { val = p + 1; do { switch (key) { ... = *val; } key = val[1];
  val += 2; } while (key); }` (`gateapi.c` `gate_SockOpen` 0x5ba2f0).
* In a function without a frame pointer (the network library), the order
  of the last stores and of the `pop`s of the epilogue comes from the
  order of the statements: exchange two statements when two stores are
  exchanged (`gate_SockOpen`).

* The frame sequence of the local buffers and structures (from the top
  of the frame down): VC6 sorts them by size divided by the number of
  their uses in the code, smallest first. The locals of an inline
  function that is called at the top level are in the same sequence.
  Proof in `main.cpp` `GameInit` (0x468f10): `help` 0xc0/2, `fd` 0x140/2,
  `line` 0x200/2, `fd2` 0x140/1, `text` 0x400/3 is our sequence; with
  `help[0x180]` it is `fd`, `help`, `line`; with a second use of `fd2`
  it is `help`, `fd`, `fd2`, `line`. A use that the optimiser removes
  does not count. Thus when two buffers are exchanged, look for one more
  (or one fewer) use of one of them, or for another size. (Retail's
  sequence in `GameInit` does not follow from its code with this rule:
  not solved.)

- A test that stays in the line of the code while its block is at the end
  of the function shows a block that follows an `if`: `if (n > 3) n = 3;
  if (n) { loop; return 1; } message; return 0;` gives `jle L; n = 3; jmp
  test; L: cmp; je message; test:` (the jump from `n = 3` goes past the
  test of 0, because 3 is not 0). `else if (n == 0) goto none;` moves the
  test to the end of the function (`ListDevices` 0x469f70).
- A local `short` that is the upper half of a 4-byte union (`union { int
  all; struct { short lo, hi; } w; }`) gives 16-bit stores at offset 2 of
  the slot, and the slot can be that of a dead parameter (`MsgObjLinks`
  0x431310: `mov %dx,0xe(%ebp)`).

- A frame that is 4 bytes larger than its one structure (`gate_Startup`
  0x5ba290: 0x194 bytes for a WSADATA of 0x190 bytes) is a larger local:
  a structure with the known one and 4 more bytes gives retail's frame.
  Unused separate locals do not add the bytes.
- When each failure of a function has its own `close; return 0;` block
  (not one nested `if` with a shared end), VC6 merges the blocks but the
  registers of the locals change (`netfile_Load` 0x5bd680: f in esi, n
  in edi as in retail).
- VC6 gives the same code for all forms of `a * 25 + b` (operand order,
  casts, locals, inline functions, pointer sums): the direction of the
  `add` cannot be changed from the expression (`ReloadAction` 0x4c9d70,
  not solved).

- `WeaponActionEnd` (0x4ca4e0, not solved): VC6 threads the jump of a
  local that got a constant for all forms of `if (particle)`. A test
  that it cannot fold (`particle & 1`) gives the pushes of the two calls
  one time before the branch, as retail has them, but not retail's `test
  %ecx,%ecx`. The tests in an inline function give retail's registers.
- `tolower(*s) == tolower(*pat)` puts the calls in the wrong order. A
  temporary for the first call gives the retail order (`StrMatch`
  0x421d30 in dfbhdmed.exe).
- Explicit `case` labels for each message of a range (0x200..0x209)
  change the root of the compare tree of a `switch` (`ToolbarProc`
  0x421ff0 in dfbhdmed.exe). The place of `default` in the source does
  not change the order of the case bodies.
- A test written as `msg > 0x1ff && msg <= 0x209` gives `jbe`, as retail
  has it. `msg >= WM_MOUSEFIRST` does not (`PageProc` 0x41fc10 in
  dfbhdmed.exe).
- VC6 converts an `unsigned int` to `float` with `fild` of a 64-bit
  value that has a high half of 0 (`GetTerrainHeight` 0x421130 in
  dfbhdmed.exe).
- Fields of an array of large structures (`g_missions[cur].field`) give
  retail's `imul` of the index. A `char *` to the structure that is
  computed one time does not (`GetMapCursor` 0x421300 in dfbhdmed.exe).

- The mission editor (`dfbhdmed.exe`): its own files compile without
  `/Oy-` and with `/Ob1` (`# SUBTRACT CPP /Oy- /Ob2` in the `.dsp`):
  no frame pointers, and a function that is not marked `__inline` is not
  inlined (`meditems.c`: `ScreenToWorld` 0x401d00 is not inlined into
  `PlaceItems` 0x401430). A `static` helper that retail inlines must be
  `static __inline`. An external `__inline` function of a C file is not
  emitted at all.
- `if (v > 0) return (v + g / 2) / g; r = g / 2; return (v - r) / g;`
  gives retail's else branch (the half in edx, the result in a new
  register, v kept); the forms with `?:` or `v - g / 2` change v in its
  register (`meditems.c` `SnapToGrid` 0x401c70).
- `__int64 dx = (int)(...) - x;` gives the `cltd` into a register pair
  directly after the subtraction; `(__int64)dx * dx` of an `int` local
  does not (`meditems.c` `FindItemAt` 0x4012b0).
- A test of one value against two constants that retail compiles to
  `sub $X; je; sub $Y; je` is a `switch` (`case X: case Y:`); `if (v ==
  X || v == Y)` gives `cmp`. Retail emits the `default:` body first,
  directly after the tests: write `default:` as the first case
  (`meditems.c` `ShowItemControls` 0x406490).
- VC6 itself merges the identical tails of the case bodies of a `switch`
  (a `jmp` into the middle of another case). Write each case with its
  full list of statements: `ShowItemControls` (0x406490, 11758 bytes,
  848 `GetDlgItem` calls) is identical so.

* The mission editor (`dfbhdmed.exe`): the dialog procedures of
  `src/dfbhdmed/meddlg.c` have no frame pointer. The editor's own files
  use `# SUBTRACT CPP /Oy- /Ob2` (no frame pointer, /Ob1). With these
  flags, `NumericMCDlgProc` (0x40e110) and `EditWaypointsDlgProc`
  (0x40e3e0) are identical; their code is the same with /Ob2. Under /Ob1,
  a helper that retail inlines must be `static __inline`
  (`SaveWaypoint`).
* A call whose last argument is `c ? A : B` gives a `setcc` or a
  computed value. When retail pushes A or B in two blocks and jumps to
  one copy of the call, the source has two calls: `if (c) f(.., A);
  else f(.., B);` (`NumericMCDlgProc`, `CheckRadioButton`).
* Two case bodies of a `switch` that end with the same code: VC6 keeps
  the complete body in one case and makes the other jump into its tail.
  When retail has the complete body at the lower address, the case that
  jumps comes first in the source (`EditWaypointsDlgProc`: `IDOK` before
  `IDCANCEL`, the colour combo box before the "no loop" check box).
* An unsigned field (`flags >> 1`) gives `shr`; an `int` gives `sar`.

Facts from the mission editor (dfbhdmed.exe, wave e10):

- The files of the editor have no frame pointers (`# SUBTRACT CPP /Oy-`),
  also the editor's copy of gpm.cpp (the game's gpm.cpp has /Oy-).
- `new CModel(file)` with an inline constructor that takes parameters
  gives retail's `t ? init : 0` form (`LoadGpmModel` 0x4439b0).
- Each inlined copy of an inline function gets its own stack slot for
  its locals (`pcx_Put` in `pcx_WriteLine` 0x443d90).
- `memset(p, color, n)` with an `int` color gives `mov al,[esp+8]`; a
  `char` gives `movsbl` and an `unsigned char` gives `movzbl`
  (`surf_Clear` 0x444900).
- An `unsigned` count gives `jae` in place of `jge` (`effect_Parse`).
- A `static __inline` helper with its own `if (e)` keeps a redundant
  `je` after the loop test (`strlist_Free` 0x444a80).
- For an array of large structures at a large offset (the items of a
  mission, 0x17c bytes each), `m->a[i].f = ...` in each statement gives
  retail's `imul` once and disp32 addressing. A local pointer to the
  element gives different code (`InsertRec1` 0x43de90,
  `SetMissionDefaults` 0x444be0).
- `strcpy(dst, "")` gives `mov dl,[""]; mov [dst],dl` (a byte load from
  the literal); `char buf[256] = ""` gives the same byte load and a `rep
  stos` of the rest (`LoadEnvName` 0x43eeb0, `ReportBlinkGroups`
  0x43ec80).
- `y = it->y; y += f(...);` loads `it->y` before the call (`y = it->y +
  f(...)` loads it after) (`SelectionAboveZero` 0x43ef50).
- VC6 keeps the order of the `fild` of two common terms of two float
  compares (an int local and a structure field) for all orders of the
  source terms (`SelectionAboveZero` 0x43ef50, not solved).

* A loop `while (!r) { if (!more) { r = f(0, line); break; } ...;
  line++; }` followed by one `free(data); return r;` gives retail's two
  copies of the free and the return (VC6 duplicates the tail) and the
  loop test `je top; jmp exit`. `while (1)` with `if (r) { free; return
  r; }` in the body is near (dfbhdmed `ParseFile` 0x444ff0 and
  `ParseTextFile` 0x4451b0; the game's near `ParseFile` and
  `ParseTextFile` of `tokfile.cpp` probably have the same form).
* A copy of a float struct (`p0 = p1;` with `VEC3`) is three integer
  moves and hides the values from the constant propagation; three float
  assignments (`p0[2] = p1[2]`) let VC6 fold a later division by the
  constant (dfbhdmed `DrawItemCylinder` 0x446bf0: retail divides by
  `p0.z` from memory and multiplies `p1` by -1/2048).
* Two float locals for two values (`h0`, `h1`) and one local used two
  times give other dead parameter slots; the names do not change them
  (dfbhdmed `DrawLine3D` 0x4467a0).
* `a->z * (s6 * s5)` keeps the product of the two globals first; VC6
  reorders `s6 * s5 * a->z` and `s6 * a->z * s5` to the same code
  (dfbhdmed `DrawLine3D`).
* An extern function that VC6 inlines into a later caller of the same
  file and that other files also call needs /Ob2 (dfbhdmed
  `textbin_NewNames` 0x444cb0 in `textbin_LoadNames`): `textbin.c` is
  the one file of e11 that keeps /Ob2.

* (dfbhdmed, e12) A `double` local (not a temporary) in a function
  without a frame pointer makes VC6 align the stack (`push ebp; mov
  ebp,esp; and $-8,esp`). Retail's copy of the `CWaveTables`
  constructor in the editor (0x451a00) has no alignment: write `sin(a)`
  two times, VC6 then keeps the value in an 8-byte temporary slot.
* (dfbhdmed, w07) The 3D view functions of `view3d.c` compute `sin(yaw)`
  and `cos(yaw)` two times: first into locals `s` and `c` for the
  origin of the camera (`ax`, `az`), then again as `sinyaw = sin(yaw)`
  just before `sin(pitch)`. VC6 joins the two (a common subexpression):
  retail then has `fsin; fld %st(0)` (one copy stays on the x87 stack)
  and a copy of the cosine through an integer register (`mov m,%eax;
  mov %eax,m2`) at the late assignment (`DrawSelAxes` 0x447ff0,
  `DrawItemCylinder` 0x446bf0).
* (dfbhdmed, w07) The centre of the view as `int cx = v->width >> 1`
  and the scale as the expression `zoom * (1.0f / 65536.0f)` in each use
  give retail's `fildl` of the int and of the zoom at the first use
  (`fiaddl` when the value is used one time). Float locals `cx`, `scale`
  computed at the start do not.
* (dfbhdmed, w07) A vertex transform written as `p.z = f(vb[idx[k]].x,
  ...)` in three statements computes the address of the vertex three
  times (the float stores can alias `idx`); retail has one computation:
  use a local pointer `q = &vb[idx[k]]` (`DrawGpmModel` 0x448f50).
* (dfbhdmed, w07) VC6 changes the operand order of `a * b * c` (two
  globals and one memory operand) by the context. In one function
  retail has other orders for the same expression of each point; no
  source order gives all of them (`DrawGpmModel` 0x448f50).
* (dfbhdmed, w07) For a long function of x87 code with many common
  subexpressions, a small symbolic x87 tracer (follow `fld`/`fst`/
  `fmul`... on names of the stack slots) gives the expressions of the
  arguments of each call; it gave the 12 edges of `DrawModelMarks`
  (0x44aaa0) in their order.
* (dfbhdmed, e12) In inline assembler, `pusha` and `popa` give the
  16-bit forms (`66 60`); retail's `60`/`61` are `pushad`/`popad`.
* (dfbhdmed, e12) `x * sin(a) * 1.5e-05f` multiplies by a double constant
  (`fmull`), as `sin` returns a double; `(float)sin(a)` gives `fmuls`.
* (dfbhdmed, e12) A struct field of an indexed array element
  (`doc->areas[i].x`, each use written in full) gives retail's
  `lea (doc,i*k)` and the field offset as a displacement; a pointer to the
  element (`a = &doc->areas[i]`) puts the offset of the array into the
  `lea`.

* The editor (`dfbhdmed.exe`): a byte field that retail loads as a
  dword and masks (`mov 0x20(%esp),%ebx; and $0xff,%ebx`) is an
  `unsigned char` that goes to an `int` parameter of an inline function;
  a field that retail stores without a mask (`mov %di,...`) goes to a
  `short` parameter. The types of the parameters of the inline function
  decide the masks (`maptile.c` `LoadTileFile`, 0x425990, with
  `AddMapTile`).
* The editor: `movsbl` of the bytes of a name copy shows a `char`
  array; `movzbl` an `unsigned char` array (`medexport.c` `ExportMarks`,
  0x424810).
* The editor: a pointer that retail biases to the second field of an
  array element (`mov -0x4(%edx),%eax` for the first field) comes from
  an index loop (`refs[i].used`, `refs[i].obj`), not from a pointer loop
  (`ExportMarks`, 0x424810).
* The editor: a function that retail calls, not inlines, although the
  callee is a small function of the same subject, is in another file:
  at /Ob2 VC6 inlines a function of the same file also when it is
  defined later (`SavePageTiles`, 0x424f50, calls `SaveTileFile`,
  0x4258a0; `SaveMapTiles`, 0x425480, inlines `GetMapTile`, 0x425730).
* The editor: when retail returns 0 from a test of a pointer that it
  allocated with a separate epilogue, the source has the work inside
  `if (p) { ... return 1; }` and the error after it (`LoadItemDefs`,
  0x423900; `SaveMapTiles`, 0x425480).

- A debug compile (`/Od /ZI /GZ`, `dfbhdmed.exe`'s `jpeglib.c`) shows
  itself by `push %ebp; mov %esp,%ebp; sub $n,%esp; push %ebx; push
  %esi; push %edi`, then `rep stos` of 0xcccccccc over the frame (`/GZ`),
  and `cmp %esp,%ebp; call __chkesp` before the return when the function
  calls something (also `cmp %esp,%esi` after each `__stdcall` import).
  A frame above 4 KB calls `__chkstk` first.
- `/ZI` (edit and continue) makes `__LINE__` a load: `movswl
  __LINE__Var,%reg; add $n,%reg`. `__LINE__Var` is a static short of the
  function in `.data` that holds the line of the function's `{`; `n` is
  the distance from it. Thus the lines in such a function must keep their
  distances (an `assert` in a macro has the line of the macro's use).
  `/ZI` also puts each function and each string literal in a COMDAT of
  its own (`/Gy`, `/GF`): the strings go to `.rdata`, not `.data`.
- `/Od`: locals get frame slots in the order of their declaration, the
  first at the highest address; a `char` local takes a 4-byte slot (in a
  struct it takes 1 byte). The locals of nested blocks (also of each
  expansion of a macro with a block) get slots of their own after all the
  locals of the function, in the order of the source; compiler temporaries
  (the value of a `switch`, of `?:`) come after them. A `switch` on an
  `unsigned char` with three cases compares bytes (`cmpb`); with a jump
  table it copies the value to an int temporary.

### Facts from the mission editor (`dfbhdmed.exe`)

* The editor's own files compile with `# SUBTRACT CPP /Oy- /Ob2`: there is
  no frame pointer, and `/Ob1` is used. A `static` helper that retail
  inlines must then be `static __inline`.
* Two `case` labels with the same tail: VC6 joins the tails. The order of
  the labels in the source changes which tail stays. Put `IDOK` before
  `IDCANCEL` to get the `IDCANCEL` code first.
* `CheckRadioButton(..., c ? A : B)` and `EnableWindow(h, g ? TRUE : FALSE)`
  give arithmetic (`setne`). Retail has an `if`/`else` with two full calls.
  The same applies to a `?:` argument that contains a call: retail pushes
  the value in each branch, which comes from an `if`/`else` with two calls.
* `idx = SendMessage(..., CB_GETCURSEL ...)` as a separate statement gives
  the value in `eax` after the call. A nested call as the argument pushes
  the constant arguments first.
* A `for` loop that prints `i + 1` is changed by VC6 to a counter that
  starts at 1. Compare with `i < n`, not with the counter.
* `x--` and `x++` give `dec` and `inc`; `x = y - 1` does not.
* Use `unsigned` for flag words: the shifts are then `shr`, not `sar`.
* A pointer to a field of the current document (`&DOC.items[i].event`)
  makes VC6 read `g_849833c` again in each pass of the loop.
* The string literals are `/Gf` COMDATs that the linker pools across
  objects. Their order does not show the file boundaries.

* The mission editor (`dfbhdmed.exe`): its own C files have no frame
  pointers and no automatic inlining (`# SUBTRACT CPP /Oy- /Ob2`:
  `map2d.c`, `dlgloadout.c`), but `fileio.c` needs `/Ob2`: `InitOfn`
  (0x41bda0) and `OpenFileDlg` (0x41be60) are inlined into
  `OpenMission` (0x41bee0) and also have their own copies.
* `#define _COMDLG32_` before `<windows.h>` makes `GetOpenFileNameA`
  a plain call to the import thunk (`call 0x4523d0`), not `call *[IAT]`
  (`fileio.c`).
* A float local that gets `(float)sin(r)` stays on the FPU stack, a
  double local does not change the order of the operands: retail's
  `fld %st(3); fmuls mem` (the register operand first) came only with
  `float s` (`map2d.c` `DrawIconCross`, 0x417da0).
* `y + (s * px + c * py)` and `s * px + c * py + y` give other orders
  of the two products (`DrawIconCross`).
* Four corner vectors as `MedVec q[4]` give the stack slots in index
  order; four `float a[3], b[3], c[3], d[3]` do not, in any order or
  with any names (`map2d.c` `DrawZones`, 0x419e40).
* `doc->items[i].field` written each time gives the address
  computation again at each access (`lea (%edi,%ecx,4)` and then
  `field(%eax)`); a local pointer to the item folds the field offset
  into the `lea` (`map2d.c` `IsItemVisible`, 0x419820).
* A `float` result of `atan` that gets `+= 3.14159f` uses `fadds`; a
  `double` result uses `faddl` (`DrawPathArrow`, 0x419a90).
* `if (color == 0) pen = CreatePen(..a..); else pen = CreatePen(..b..);`
  gives one call with the two pushes of the colour in the branches
  (the tail merge), as retail (`DrawXorRect`, 0x417ba0).
* (w05) `a = b = c = d = 100;` stores `d` first and `a` last. Retail's
  stores in the field order come from four statements; VC6 then keeps
  the constant in a register (`InitItem`, 0x43e510).
* (w05) `m->items[n].extra_val[0]` (an `int` array element of an item)
  as the argument of an `unsigned char` parameter gives retail's index
  form `(n + 0xea7f) * 0x5f` with a zero displacement: VC6 folds the
  offset of the field into the index. A `char` field at the same offset
  gives the address of the item and a displacement (`AddItem`,
  0x43e260).
* (w05) Two cases with the same tail: `case 19: A; B; break; case 1: B;
  break;` gives retail's label of case 1 inside the code of case 19
  (after the reload of the switch value). A fall-through (`case 19: A;
  case 1: B;`) puts the label before the reload (`RelinkItem`,
  0x43f760).
* (w05) VC6 joins two cases with the same body into one entry of the
  jump table. Retail's two entries with the same code at the end come
  from a fall-through: `case 44: A; /* no break */ case 46: B;`
  (`RelinkItem`).
* (w05) `switch (LOWORD(wp)) { case IDOK: ... }` gives `and $0xffff;
  dec; jne`; `if (LOWORD(wp) != IDOK)` gives `cmpw $1` (dfbhdmed
  0x43fae0).
* (w05) Retail inlines `MedSelectItem` and `MedDeselectItem` (mission.c)
  into misedit.c: the two files are one original file. A `static
  __inline` copy in misedit.c gives the same code (0x43fae0).

* A `break` out of an inner `switch` of a dialog procedure goes to one
  block after the `switch`. VC6 puts that block directly after the
  first case body (in code order) that ends with `break`, and the other
  `break` cases and the default jump to it (`dialogs.c`
  `FindItemsDlgProc`, 0x415350: the `return FALSE` after the case 0x442).
  A conditional jump over the end of a case to `return TRUE` can thus go
  to the return block of another case. Retail's form of such jumps came
  from `break` and one `return TRUE` after the `switch`, with
  `default: return FALSE;` in it, but then the default of the outer
  `switch (msg)` got a return block of its own (`GroupRotateDlgProc`,
  0x4142e0; `AreaTriggersDlgProc`, 0x40f170; not solved).
* `rc.right - rcList.right - rc.left + rcList.left` gives retail's
  register order of the four loads; `rc.right - rc.left - rcList.right +
  rcList.left` and `rc.right - rc.left - (rcList.right - rcList.left)` do
  not (`TerrainTileDlgProc`, 0x414830).

* (dfbhdmed, w06) `f(text(c ? "A" : "B"), x, y, z)` and `if (c)
  f(text("A"), x, y, z); else f(text("B"), x, y, z);` give other code. In
  the second form VC6 merges the two calls and loads the arguments that
  are the same before the test (`med_4331e0`: three values, then `test`,
  then `push` of one of the two keys). The first form gives two `mov $s`.
* (dfbhdmed, w06) The order of the declarations of the locals does not
  change the stack slots (9 locals in all orders, `med_436aa0`). VC6 shares
  one slot between locals whose lives do not overlap: reuse of the same
  variable (`j` as the counter of four later loops) gave retail's slots.
* (dfbhdmed, w06) `n = 0; for (i = 0; ...)` zeroes n first; `for (i = 0,
  n = 0; ...)` zeroes i first.
* (dfbhdmed, w06) A loop that tests a field many times (`it->cls == 2 ||
  it->cls == 9 || ...`) points its induction register at that field and
  reaches the item with a negative offset; one local `cls = it->cls`
  points it at the item.
* (dfbhdmed, w06) `b = a = 0;` with two globals gave retail's load order
  of the two globals on the other path (`med_StartMove`); two statements
  in either order did not. Two `&=` statements on two fields: the source
  order is the reverse of the order of the loads (`med_SetSelected`).

* The globals of the editor in the range 0x8498380..0x8c0546c are the
  fields of one struct (`MED`, `medview.c`). As separate `extern`s they
  give other code in the large window procedure (0x4266e0): VC6 does
  not know that two globals are near, and it does not join tails that
  load other globals. As fields of `g_8498380`, the code came nearer to
  retail (about 50 fewer different lines).
* VC6 gives the scratch registers in turn (`eax`, `ecx`, `edx`) across
  the whole function, not only in one statement. One temp more or less
  in an early `case` changes the registers of all the later cases, and
  thus which tails VC6 joins (`push; call; return 0`). Find the first
  place where the register is different and fix that first.
* `if (p) { if (*p) ... }` with a local `char *t = expr;` gives
  retail's `add; je` on the pointer; the same test on the expression
  (without the local) gives other code (`MainWndProc`, the title).
* A field of type `unsigned char` gives `orb $n, mem`; a field of type
  `int` gives `orl` (the key state array of `MainWndProc`).

* VC6 puts the block locals of sibling blocks (`{ BOOL ok; ... }` in
  each branch of an `if`/`else if` chain) and the spilled values into the
  same stack slots. When the address of one variable (the `lpTranslated`
  of `GetDlgItemInt`) is at a different stack offset in each branch,
  each branch has its own block local. A function-scope variable gets a
  slot of its own and makes the frame larger (`meddlg.c`
  `ItemAttribDlgProc`, 0x409280: the frame went from 0x298 to retail's
  0x29c).
* The stack slot of a spilled value does not change with the name, the
  declaration order or the scope of a non-address-taken variable, nor
  when two variables become one: VC6 allocates the slots by live range
  (`ItemAttribDlgProc`).
* A pointer that retail keeps as `m + index * 0x17c` (the offset of the
  items array, 0x15c1380, is in the displacement of each field access)
  comes from `(MEDITEM *)((char *)m + index * sizeof(MEDITEM))` with the
  fields read as `((MISSION *)item)->items[0].field`.
  `&m->items[index]` puts the offset into the `lea` of the prologue; an
  `int index` with `m->items[index].field` gives the multiply at the
  first use in each `case`, not in the prologue (`ItemAttribDlgProc`).
* `n = SendMessage(...); if (!_stricmp(table[n], s))` calls the function
  before it pushes `s`; with the call in the argument list
  (`_stricmp(table[SendMessage(...)], s)`) VC6 pushes `s` first
  (`ItemAttribDlgProc`).
* The scorer pairs a function that is not identical only when its first
  16 bytes are equal or when half of its bytes are equal at the same
  offsets. For a large function the frame size (`sub $N,%esp`, the
  first instruction) must thus be correct before the scorer pairs it.

* `(float)x` that many expressions use is a common term: VC6 keeps it in
  a stack slot. A named local gives another schedule (`DrawIconCircle`
  0x418810).
* Calls that go to the end of the function through an `if`/`else if`
  chain get retail's tail merges (cross jumps). A call with `return;`
  after it does not get them (`DrawItem` 0x418ef0).
* `if (lod) { call; return; } other;` gives the branch direction of
  retail (`DrawItem`).
* VC6 uses the slots of dead parameters for locals and temporaries.
  `pitch = 90 - pitch;` puts the result in the slot of `pitch`
  (`Map2DDrawModel` 0x41b060, `DrawModelParts` 0x41b9e0).
* Three float values of a vertex as a struct (`MedVec q1`) in place of
  three scalars give the larger frame of retail and its slots
  (`DrawModelGpm` 0x41a110, `DrawModelParts`). The order of the members
  sets the order of the slots.
* For an array of 0x30-byte vertices, a pointer `w = &v[idx]` gives
  retail's `add %edi,%eax`.
* `scale / 256.0f` becomes a multiply by 1/256 that VC6 keeps in a
  temporary outside the loop.
* In `DrawMapPicture` (0x420d00), a byte pointer to the row with the
  offset `* 0x1000` and `*(unsigned int *)(row + k * 4)` reads give code
  near to retail. An `unsigned int *` row gives other registers and
  more differences.
* The order of the `case` labels sets which duplicate case body stays:
  `DrawItem` needs `case 1` first and `case 3` in the middle.

* (dfbhdmed, w12) Late save of a register (shrink-wrapping) after an
  early return in a large function: put the code after the return in a
  `static __forceinline` function that takes the object as a parameter.
  `inline` only does not inline it (too large); `__forceinline` does,
  and VC6 then saves the register where the first variable of the
  inline function starts (`gdevice.cpp` `GHW::SetWorkarounds`,
  0x489b20; the game's copy 0x5b09b0 has the same problem).
* (dfbhdmed, w12) `if (!n) return p; do { ... } while (--n);` makes
  VC6 copy the head of the loop; `for (; n; n--) { ... }` after the same
  test gives retail's loop (`GTexture::Reduce`, 0x487900; game
  0x5b7d30). The order of `m_0c >>= 1; m_10 >>= 1;` decides which
  member is loaded first.
* (dfbhdmed, w12) `((int)(x) << 8)` followed by `(DWORD)(v) >> 16 & 0xff`
  keeps the two shifts (`shl 8; shr 16; and 0xff`); without the casts
  VC6 joins them into one shift. A mask of a 16-bit table value that
  retail writes as `and $0xffff00` before `shl 8` is `(t[i] << 8) &
  0xffff0000`; `and $0x0,%cl` is `t[i] & 0xffffff00` (`Ghw_Snapshot`,
  0x483a80; game 0x5aa7e0).
* (dfbhdmed, w12) Loop counters that are locals of the function (not
  of each loop block) let VC6 put them in the stack slots of dead
  parameters, as retail does; locals of the loop blocks give those slots
  to other locals (`Ghw_Snapshot`).
* (dfbhdmed, w12) `DWORD p = *src; *out++ = f(p); src++;` increments
  out before src; `DWORD p = *src++;` increments src first.

* (dfbhdmed, w09) The order of the cases in the source does not change
  the layout of the switch of a window procedure. The case that is last
  in the source keeps the shared tail (`xor eax,eax; add esp; ret`), and
  the equal returns of the other cases jump to it (`ItemInfoProc`
  0x41fb10, `CenterInfoProc` 0x41f980: `WM_DESTROY` last).
* (dfbhdmed, w09) Ten cases 0x200..0x209 with one body give the range
  compare, and the messages up to 0xf then go directly to
  `DefWindowProc`. `if (msg > 0x1ff && msg <= 0x209)` in the default path
  does not (`PageProc` 0x41fc10).
* (dfbhdmed, w09) Two calculations of a width inline
  (`rc.right - rc.left + 1`) give other registers than two locals
  (`CreatePageWindow` 0x41f890).
* (dfbhdmed, w09) A `for (;;)`, a `goto` or a `do`-`while` loop around a
  call of `GetSaveFileName` gets a copy of its head. `done = 0; while
  (!done) { if (!dlg) return 0; ...; if (len >= 32) MessageBox(...);
  else done = 1; }` gives the `jmp` to the head of retail
  (`SaveMissionAs`, `ExportMission`, `fileio.c`).
* (dfbhdmed, w09) VC6 shares a stack slot between the locals of two
  blocks. Retail `ToolbarProc` (0x421ff0) has the `POINT` of
  `WM_COMMAND` and the row counter of `WM_DRAWITEM` in one slot: declare
  them in the blocks of the cases.
* (dfbhdmed, w09) The multiplication by 0x358 (the definitions) has three
  forms: `lea (,x,8); sub; shl 2; sub; shl 2; sub` (retail, and
  `FillItemList` of `dialogs.c`), four `lea` (`DrawItemInfo` 0x41d100)
  and `lea (x,x,2); lea (y,y,8); shl 2; sub` (small test files). /G3 to
  /G6 do not change it. The cause is not known.
* (dfbhdmed, w09) A `typedef` of the mission must have the exact size
  (0x1951ec8). An array of `(end - start) / size` elements rounds down,
  and a wrong size changes the `imul` and the registers. Give each array
  an exact count and add padding.
* (dfbhdmed, w09) Retail calculates two screen values and then stores
  the two globals. `sy = (int)(a); h = (int)(b) - pt.x; g = sy - pt.y;`
  gives this order. Two direct assignments store each value after its
  calculation, and two locals make VC6 calculate `b` first (`PageMouse`
  0x41e510).

* A long `if`/`else if` chain of keywords after `if (!t) return 0;`:
  write the first arms ("end", "begin") without a `return`, and let all
  the arms go to one `return 0` at the end. VC6 still makes an epilogue
  for each arm, and pushes the next register after the `if (!t)` test,
  as retail. With a `return 0` in the first arms, VC6 pushes it after
  these arms (`objdefs.c` `ParseObjDef`, 0x422790).
* `if (p && i) return 0; return 0;` keeps the test and a load of `i`
  that has no use, as retail (`maptile.c` 0x425790).
* `hdr = 0; ok = 0;` gives `movl $0` for `hdr`; `ok = 0; hdr = 0;`
  stores the zero register of `ok` to `hdr` (`SaveTileFile`, 0x4258a0).
* With one `return ok;` at the end, VC6 pushes `esi` at its first use
  (after the first tests). A `return 0` on a failure path after that
  point makes VC6 push `esi` at the start (`SaveTileFile`, not solved).
* `n = a[i].count; if (n) { l = &a[i]; for (; n; n--) ... }` gives the
  disp32 load of the count and the `lea` of the pointer after the test,
  as retail (`MakeLoadout`, 0x424130).
* A local copy of a pointer argument (`p = bits;`) before a call puts it
  in a register for the full function. This stops VC6 from keeping an
  import (`WriteFile`) in a register across a loop (`SavePcx`,
  0x443c50).
* VC6 shares the stack slot of a loop counter with a variable of a
  block that comes after the loop. Two `DWORD written` variables (one in
  the function, one in a block after the loop) give the slots of retail
  (`SavePcx`).
* VC6 keeps the source order for the stores of register values to the
  fields of a structure. Put them last when retail stores them last
  (`SavePcx`, the PCX header).
* The stack slots of locals in blocks are shared: a `GPMCOLOR c` in the
  block of each loop makes the frame of `CModel::Load` (0x440dc0) 4
  bytes smaller, as retail.
* `if (k != 3) { ... } else { ... }` and `if (k == 3)` with the arms
  exchanged give different block orders (`CModel::Load`).
* `&o->descs[j * 0x98]` (a `char *`) adds the base first and then the
  offset (`CModel::Load`).
* Local `char` arrays with initial strings, declared in a nested block
  after the code of the flags, put `Ghw_GetDevice` and the flags code
  before the string copies (`InitVertexShaders`, 0x442670).
* For the byte operations on a `D3DCOLOR`, a local union `{ unsigned
  int c; struct { unsigned char b, g, r, a; } s; }` gives the dword load
  and `and $0xff` of retail (`CModel::Load`).

* (dfbhdmed, w03) Two `case` bodies with the same call at the end, each
  with its own block-local `RECT`: VC6 merges the tails after the last
  reference to the `RECT` (retail's `mov 0x2c(%esp),%ecx` in both, then
  `sub %ecx,%edx` in the common part). One `RECT` for the two cases
  gives `sub 0x2c(%esp),%edx` and a longer merge. With `break` to a
  common `return FALSE` the other case got the tail; with `return FALSE`
  in each case the tail stayed in the case at the lower address, as
  retail. The order of the cases in the source did not change the
  layout (`ItemDlgProc` 0x4050c0, `WM_DRAWITEM`).
* (dfbhdmed, w03) An address-taken local (`BOOL ok` for
  `GetDlgItemInt`) at function scope gets a stack slot of its own; in a
  block it shares a slot with other locals, as retail (the frame of
  `ItemDlgProc` became 0x2bc).
* (dfbhdmed, w03) Cases that call different code and then the same
  `InvalidateRect(...); return TRUE;` were merged by retail into one
  copy; ours kept a copy in each case until the cases used `break` to
  one `InvalidateRect` after the switch (with `default: return FALSE;`)
  (`ItemDlgProc`, the item classes 0xaf0..0xaf3).
* (dfbhdmed, w03) A value that retail keeps in a stack slot although a
  register is free can be one local that the source uses for two
  values: `MissionInfoDlgProc` (0x402000) puts the handle of a status
  window and later a slider position (`fildl` from the same slot) into
  one local. A second local for the slider gave the status window a
  register. In the same function one local holds the entries of three
  file lists and the handles of three controls: with two locals VC6
  puts the file entries into the slot of another local (no change came
  from the order of the declarations or from block scopes).
* (dfbhdmed, w03) `if (p) i = f(.., *p); else i = f(.., s);` gives the
  two pushes in the branches but an extra `mov %eax,%edx` for `i`.
  Retail's form came from the complete statements in each branch
  (`i = f(..); g(.., i);` two times); VC6 merges the common tail.

* `v->doc = table[i]; doc = v->doc;` (store, then copy) gives retail's
  `imul` and `lea table(%eax),%ebx`; `doc = table[i]; v->doc = doc;`
  gives `add $table,%edi` and other registers (`View3DDrawScene`,
  0x44f610).
* Locals `int x = a.x; int y = a.y;` before a call give retail's `lea`
  of the element and its order of loads (`View3DDrawZones`, 0x44eeb0).
* The order of the statements in an `else` branch sets the registers:
  `r = 0x400; px = 0; py = 0;` (`View3DDrawTerrain`, 0x44f460).
* In an `else if` chain, the bodies of `if (k['A'] || k['a'])` come
  after the remaining tests, in the reverse order. VC6 removes a test of
  a key that an earlier branch of the chain tests, but keeps the `||`
  layout (`View3DKeys`, 0x44fe60).
* A small `__inline` function with a pointer to the element
  (`AREA *p = &areas[v->sel]; return h(v->doc, p->x, p->y) + p->z;`)
  gives retail's `lea` of the element and the loads through it
  (`View3DKeys`).
* A statement written at the end of each branch (not once after the
  `if`/`else`) gives retail's cross jump: one copy in the last branch,
  and the other branches jump into it.
* A `case` with only `break` is the same as the default, and VC6 removes
  it from the tree of compares. A `case` with a dead store
  (`mods = mods; break;`) stays, and moves the middle of the binary split
  (`View3DProc`, 0x451340: the split at 0x200, as retail).
* When the tails of cases merge, VC6 keeps the copy of the case that is
  last in the source; the others jump to it. The order of the code does
  not change. Thus the order of the cases in the source is not the order
  of the code (`View3DProc`: `WM_KEYDOWN` after `WM_LBUTTONUP`,
  `WM_PAINT` after `WM_MOUSEMOVE`).
* `(int)(sin(p) * (dy * k / zoom))` (the sine first) makes VC6 keep
  `dy * k / zoom` as a common term, keep zoom in a stack slot
  (`fstps`/`fdivs`), and not fold a `-=` into the constant, as retail.
  `(int)(dy * k / zoom * sin(p))` folds the sign and keeps zoom on the
  FPU stack (`View3DProc`, `View3DDrag` 0x44fd50).
* `a = b = LOWORD(lParam);` stores `b` first.
* `s = (float)sin(yaw); c = (float)cos(yaw);` in locals, before the
  expressions that use them, gives `fsin`, `fcos` and then the loads of
  the integer operands. With the calls inside the expressions, VC6 puts
  each load next to its first use (`View3DDrawModel2`, 0x44d590).
* VC6 does not keep a local that is used once: it moves the expression
  to the use, also into a branch (`View3DDrawGround`, 0x44d970).

## The translation units

The game has about 230 objects (Rich header: 167 C++ and 40 C objects of
8966, 21 of 8799). The link order is the order of `.text`. To find the
boundaries, use the signals of `ext/tools/guides/16_tu_mapping.md`:

* the groups of the constructor table (above);
* the `.bss` blocks and the string literals that each function references
  (they increase through the link order). The image has no relocations,
  thus take them from the disassembly;
* dead code (with `/O2`'s `/Gy`, a function that nothing references was
  removed; one that stays proves an object without `/Gy`).

Some files include `<string>` (or a header that includes it). Each of
them ends with the 32-byte guarded initialiser of
`std::ctype<unsigned short>::id` (guard bit 0xee0ea4, it registers the
empty destructor 0x55bf30 with `atexit`), and its `.CRT$XCU` entry is the
last of the group of that file. These guards are at 0x408510, 0x409620,
0x409de0, 0x40d720, 0x40f260, 0x416f90, 0x442110, 0x442440, 0x472250,
0x485100, 0x48b330, 0x4bd1e0, 0x4cf120, 0x52ceb0, 0x54b3e0 and 0x559210.
`/O2` implies `/Gf`: a string literal is one COMDAT for all the objects
(`"AI NODE ARRAY"`, 0x61f84c, is used by two files), in the `.data` of
its first user.

The functions of the game have C linkage, also those that the C++ files
define (`ainode.h`, `ai.h`): under `/GX` a call to an `extern "C"`
function cannot throw, thus it needs no unwind state. The constructor
of `_AITaskGuardTeammate` (0x40a070) has no EH frame only when
`FindNearestNode` and `TeamEvent` are `extern "C"`. A function with C
linkage has no unwind state for its own `new` expressions either
(`NewFollowLeader`, 0x40b280, has one, thus it has C++ linkage).
* A 16.16 product `(int)(((__int64)a * b) >> 16)` calls `__allshr` in
  VC6. The game has `imul` then `shrd eax,edx,16` (or 22): these are
  inline functions with `__asm` (`FixedMul`, `FixedMul22` in
  `object.h`). At `/O2` VC6 inlines them, and the operands are in stack
  slots. The optimiser does not remove them when their result is not
  used (0x40ae38).
* A global of a class with an empty inline constructor has an
  initialiser that is only `ret` (0x408530, `PATHSEARCH`).
* The objects of cl 8799 (not proven). Some objects have a decision
  that no compiler revision that we hold (8168, 8447, 8966, 9044) makes:
  - At the end of a `while` loop the code jumps back to the test of the
    loop (`FindNodePath` 0x408927, `FindCoverPath` 0x408e17). Our
    compilers copy the test to the end of the loop (also with `goto`).
  A function that retail does not inline (`AttackRoomPriority` 0x40b830,
  `NodeCost` 0x408fd0) is not a sign of cl 8799: it is the inline budget
  (below).
* The inline budget of VC6 (`/Ob2`). This is the cause of most of the
  calls that retail makes and that our compiler inlines. The proofs are
  in scratch files and in the game:
  - VC6 measures the size of the source of the callee and of the caller
    before it optimises them. Code that the optimiser removes counts
    too. Example: four or more dead locals (`int dd = size * 2;`) in
    `TestSaveFile` (0x472030) stop the inlining into `CountSaves`, and
    both functions stay identical. The same is true for
    `IsThirdPerson` (0x52ce00, two repeated `if (!g_Player) return 0;`)
    and `AttackRoomPriority` (0x40b830, four dead locals).
  - The margins are small: one more call of a small inline function
    changes the decision (`PDEFGROUP::GetText` 0x558710: one
    `key.size()` more stops the inlining of `lower_bound`).
  - Thus retail's source was a little larger than ours before
    optimisation. `#pragma auto_inline(off)` around the callee gives the
    same code as that larger source; use it when the larger form is not
    known.
  - The budget increases with the size of the caller. A small caller
    has a fixed minimum budget. The budget is for the whole caller: a
    call later in the source can change the decision on an earlier,
    deeper call. A first call can be refused while a later call to the
    same function is inlined (`PdefLoadTable` 0x54e830: `_Eos`).
  - `__forceinline` has the same budget. The DirectX 8.1 SDK makes
    `D3DXINLINE` `__forceinline`; `D3DXINLINE=inline` changes no
    function of the game.
  - These do not change the budget: the compiler revision (8168 to
    9782), the headers of another VC6 (RTM `xtree` has more `_Lockit`;
    `xstring`, `map`, `vector`, `deque`, `utility` and `xmemory` are the
    same in all VC6 versions), `/YX`, `/FD`, `/Zi`, `/Z7`, `/Gm`, `/GF`,
    `/Gf`, `/Gy`, `/Op`, `/Oa`, `/Ow`, `/Ox`, `/Og`, `/GR`, `/Gi`,
    `/Gs`. `/Os` and `/O1` change it, but they change the other code
    too.
  - The C++ library: a `const_iterator` costs more than an `iterator`
    (the conversion is an inline call). `PDEFGROUP::GetText`,
    `GetVector` and `GetColor` (`pdef.h`) use a `const_iterator`: then
    retail's calls (`lower_bound` 0x5587a0, `_Tree::find` 0x558360)
    are not inlined, as in retail.
  These are not the 8799 objects: `aipath.cpp`, `aitask.cpp` and
  `aiteam.cpp` compile to the same objects with SP4 (8799) as with SP5
  (8966), with `/Ob2` and with `/Ob1` (and `/Ob1` loses functions). The
  cause of the two decisions is not known yet; the pragma stays.
* The libraries after D3DX (GLib2 from 0x5a89b0, the network library)
  have no frame pointers in functions with arguments (`/Oy`, the default
  of `/O2`). The network library is also not scheduled for `/G6`: it is
  compiled `/O2` with the default `/Oy`, `/Ob1` and `/GB` (the flags of
  a "Static Library" wizard project). `que.cpp` is identical only so
  (`# SUBTRACT CPP /Oy- /Ob2 /G6` in `dfbhd.dsp`); with `/G6`,
  `que_Init` has a different order.
* A constant argument that VC6 loads into `eax` and pushes (`mov
  $0xc0c0c0,%eax; push %eax`, or `xor eax,eax; push eax`) is a 4-byte
  structure that is given by value through a constructor (`GCOLOR` in
  `game.h`, the colors of GLib2: `DrawBar` 0x4b8180). A plain `int`
  gives `push imm32`.
* A copy of a `VECTOR` as one structure (`v = p->pos`) and as three
  fields (`v.x = p->pos.x; ...`) give different code: the structure copy
  addresses the source through a separate register, and it changes the
  base of an induction pointer (`StartPointEffects` 0x4b4f60 is identical
  only with the three fields).
* VC6 can inline a function that has a `static` local (`GameText`
  0x4b4dc0 into 0x4b5ba0): all the inlined copies use the one static of
  the file. This proves that the users are in the same object.
* A `memset` of a small constant size (16 bytes) in a loop is four
  stores of a zero register that is set again in each iteration
  (`SORTLIST::Clear` 0x4bd2c0). A copy of a structure field by field
  and as one structure give different code (`MoveListener` 0x4bd8f0).
* The order of the factors of a float product: `w * 0.0015625f * 10.0f`
  folds the two constants into one `fmul`; `10.0f * (w * 0.0015625f)`
  keeps two (`CNetIcon::Draw`, 0x427c40).
* A message length that is a constant in a register (`mov $4,%eax;
  push %eax; ...; mov %eax,len`) is a pointer difference: the code writes
  the message through a pointer and sets the length to the distance from
  the start (`int *p = (int *)g_Msg.data; *p++ = v; g_Msg.len = (char *)p -
  g_Msg.data;`, `SendMsgEnd` in `client.h`). VC6 folds the difference to
  a constant late and keeps it in a register. A constant length gives
  `push $4` (package P1). A zero length in a register (`xor %eax,%eax;
  push %eax`, `ClientLeave` 0x425d80) comes when the code also compares
  the write pointer with the end of the buffer, as the builders do, also
  when it writes nothing (`SendEmptyMsg` in `client.h`). Without the
  compare, `p - data` folds early and gives `push $0`.
* A message builder (`buf`, `size`) writes each value with `p +=
  sizeof(T); if (p < end) ((T *)p)[-1] = v;` and a text with `n = end -
  p; if (n > 0) { ...; p += strlen(p) + 1; }` (`PutInt`, `PutText` in
  `client.h`; `BuildJoin` 0x422cd0 is identical). When the first write
  is the text, retail computes `end - p` (`lea (%esi,%eax),%ecx; sub
  %esi,%ecx`) and our compilers (all revisions 8168..9782) fold it to
  `size` (`BuildText` 0x4234a0). The cause is the same as that of the
  message reads: a trace of `end` (`MSGTRACE(end)`, below) before the
  first write keeps `end - p`. `BuildText` is identical with `char *end
  = buf + size; char *p = buf; MSGTRACE(end); PutText(p, end, s);`.
* `if (c) f(a); else f(b);` gives two pushes and one call (`push a; jmp;
  push b; call`), `f(c ? a : b)` a register (`ExpandAB` 0x423a30). The
  first branch of an `if` is the one after the conditional jump: write
  the branches in the order of the image (`BuildHit` 0x422f00).
* The C library 0x5637f0..0x578440 (P12) is compiled with `/O2` only:
  no `/Oy-` (`mem_DumpStats` 0x563ba0 uses `ebp` as a register) and no
  `/Ob2` (`fmem_InitTemp` 0x563820 calls `fmem_Init`). `fastmem.c`,
  `memmgr.c`, `file.c` and `textmgr.c` are `/G6`; the menu primitives
  (`cursor.c`, `elements.c`, `sprite.c`, `rgb.c`) are identical only
  without `/G6`. Their `.dsp` entries have `# SUBTRACT CPP /Oy- /Ob2`
  (and `/G6`). A frame pointer in a function of `fastmem.c` comes from
  an `__asm nop` (the breakpoint of a debug build) where an allocation
  fails (0x5638c6).
* GLib2 (from 0x5a89b0) is compiled `/O2 /Ob2` without `/Oy-` and without
  `/G6` (`# SUBTRACT CPP /Oy- /G6`): `glib.cpp` gives 25 identical
  functions with `/G6` and 37 without it; `Ghw_TestDevice` (0x5a9410)
  inlines a `static` function that `Ghw_Reset` (0x5a8fc0) also inlines.
* Globals that are next to each other and that one function uses
  together can be one structure in the source: a store to an element of
  an array of the structure makes VC6 load the other fields again
  (`RADIOQUEUE`, `QueueRadio` 0x4be3f0). Separate globals do not alias.
* The same holds for globals that a function clears and then a `memset`
  of another global follows: separate globals let VC6 move their stores
  after the `memset`; as the fields of one structure they stay in source
  order (`WEAPONPARSE`, `InitWeaponDefs` 0x4caa40).
* A loop over a global array written with an index (`a[i].f`) gives a
  compare of the address with the end (`cmp $end,%esi; jl`); the same
  loop with a pointer and a counter gives a counter (`UpdateDelayedSounds`
  0x4be2b0, `AddDelayedSound` 0x4be5f0).
* VC6 can put a local into the home slot of a parameter that is dead at
  that point, also when the address of the local is given to a call
  (`ScanTarget` 0x4c3480: `angle` is at `8(%ebp)`, the slot of `scan`;
  `TestTarget` 0x4c3500 keeps a flag in the slot of `angle`). Write a
  separate local; do not take the address of the parameter.
* `if (c) p = 0; else { ... } return p;` gives a separate epilogue for
  each branch and lets VC6 push the saved registers after an early
  `return` (shrink-wrapping); `if (c) return 0;` in the same place does
  not (`RayHitObject` 0x4c3d80).
* VC6 turns a tail call of a function to itself into a jump: it stores
  the new arguments in the slots of the parameters (`SortRange` 0x4c7760).
* A list operation that is a macro reads its pointer argument again at
  each use (`(*pq)->prev`, `(*pq)->next`, ...); the same operation as an
  inline function reads it once (`ReleaseQueued` 0x432440, `LIST_REMOVE`
  and `LIST_ADDTAIL` in `netmsg.h`).
* `memset(this, 0, sizeof(*this))` of a small object is stores through a
  copy of `this` that VC6 keeps when the fields are written again after
  it; the same stores written field by field are removed (`CPtrArray`
  0x431640, `control.cpp`).
* A loop `for (i = 6; i < 14; i++) a[i] &= m;` becomes a pointer loop
  whose test is `p - a < 14` with `-a` kept in a register (`SetWings`
  0x43b030); a loop on a pointer with `p - a < 14` as its test gives a
  different code.
* A tail of the form `if (c) f(a); else f(b);` also holds when an
  argument comes before the branch: `push 0` is then before the `jcc`
  (`HeliCrash` 0x43b310).
* A global array of a class with a destructor gets an atexit function
  without a guard; the same array as a `static` member of a class gets a
  guard bit (`SPLASH::all`, 0x4eb4c0; `GRMINST::all` and `GRMMODEL::all`,
  0x4f6180 and 0x4f61e0, P9).
* A `switch` that VC6 tests with a chain of `dec` puts the case bodies in
  the reverse order of the source (`CINEFADE::Update` 0x4f1250, P9). Two
  cases with the same body written twice share one body at the place of
  the last one (`CINEFADE::Start` 0x4f1210); `case 2: case 3:` gives a
  range test instead.
* `def = w ? w->def : 0; if (!def) return 0;` puts the `return 0` block
  after the tests and before the rest; `if (!w || !w->def) return 0;`
  puts it at the end (P5: `WeaponMode1` 0x488d90, `PlayerCanFire`).
* `_stricmp` (0x5c3570) is a call; `strcmp` is the intrinsic. The task
  classes compare their names with `_stricmp`, `SetPlayerTeamSpacing`
  (0x40e400) with `strcmp`.

* (P10) The order of the `extern` declarations of a file can change the
  registers of a function (`DrawTeamLine` 0x51a010 is identical only when
  the externs that a later function uses come after it).
* (P10) Three `int` locals that are given to `FixedMul22` can share the
  slot of a dead parameter; a `VECTOR` local (an aggregate) gets its own
  slots after the scalars (`FindRenderItem` 0x526b00).
* (P10) Field stores of zero to a global structure let VC6 keep 0 in `ebx`
  for the whole function; a `memset` of the 16 bytes uses a zero of its own
  (`UpdateShadows` 0x535810). In its loop, `g_Shadows[i].obj` read in each
  condition (not a local copy) puts the induction pointer at `&obj`.
* (P10) A copy of an 8-byte element to a local (`f = g_ScoreFields[i]`)
  loads both dwords and tests the byte in `al` (`SetStatFields` 0x519a70).
* (P10) A value that does not change in an inner loop is computed in the
  preheader of the loop with its loads (`FillLightTexture` 0x50c0a0: `fy`
  written in the inner loop gives the retail `fild size` per row).
* (P10) A global whose `atexit` destructor tests a bit of a guard (and
  whose initialiser does not) is an explicit specialization of a static
  data member of a class template: `std::deque<CSkinned *>
  CModelList<CSkinned>::s_Sys;` (`gpm.cpp` 0x50fb90..0x510c70), the pools
  of `shadow.cpp`, `rstream2.cpp` and `rstream3.cpp`. Each definition
  takes the next bit of the guard in definition order, eight to a guard
  byte; the bit 4 gives a longer form (`mov $4,%ebx`, 0x50feb0). A plain
  global has no guard; a template's own member definition guards the
  initialiser too.
* (P10) A loop over a global array of structures with a pointer that is
  incremented beside the counter (`l = g_Lights; for (i = 0; i < n; i++,
  l++)`) and the same loop with `l = &g_Lights[i]` in its body give
  different inductions: the base of the pointer and the order of the
  set-up of the pointers (`UpdateLights` 0x50cdb0, `FindLights` 0x50ce70
  are identical only with the explicit pointer).
* (P10) A byte of an `int` that is read as `((unsigned char *)&c)[2]`
  copies `c` to a stack slot and loads a dword at the byte offset, then
  `and $0xff` (`UpdateLights` 0x50cdb0, `AddLight` 0x50ca40, also for a
  parameter); `(c >> 16) & 0xff` of a register value gives shifts.
* (P10) A function that returns a `float` leaves it on the x87 stack
  after its last stores (`NormalizeVec` 0x5271f0 returns the length).
* (P10) A function that starts with `nop` (0x51a2b0) has an `__asm nop`
  as its first statement.
* (P10) Two calls in the branches of an `if` with the same last
  arguments (`if (a) f(x, g(k1), c, 1); else f(x, g(k2), c, 1);`) push
  those arguments once before the branch and share the call (`DrawQuitBox`
  0x51b120); `f(x, g(a ? k1 : k2), c, 1)` gives a register.
* (P10) A local that is declared in an inner block can take the home
  slot of a parameter that is in a register (`DrawTimeBar` 0x519940,
  `DrawStatHeader` 0x519ca0, `DrawTextLog` 0x51c580); at function scope
  it gets a slot of its own.
* (P10) `c ? 0 : K` gives `neg; sbb; and; add`; `!c ? K : 0` gives `xor;
  test; setne; dec; and` (`DrawSightView` 0x52b160).
* (P10) A constant argument of a structure type with an inline
  constructor and an inline copy constructor is made in the place of the
  argument (`push ecx; mov eax,esp; movl $c,(eax)`, `DrawShaderTargets`
  0x52bdb0); `GCOLOR` (no copy constructor) gives `mov $c,eax; push eax`.
* (P10, U2) A sum of three products and a constant (`a * x + b * y + c * z + d`) is computed by VC6 in the order a, c, b: write the terms in the order X, Z, Y to get retail's X, Y, Z (`FindVehicleParts` 0x523690).
* (P10, U2) `((unsigned char *)&g)[1]` of a global `int` (with `[2]` and `g & 0xff`) gives retail's `mov 0x..+2,%al`, `mov %ah,%cl` and `and $0xff` (`SetWorldLight` 0x524670); `(g >> 8) & 0xff` gives shifts.
* (P10, U2) A move of a member pointer written `o->a = o->b; o->b = 0; l = o->a;` keeps the copy in its own register in each branch (retail's two blocks, `DrawObject` 0x521d80); `l = o->a = o->b` lets VC6 merge the branches.
* (P10, U2) Locals that hold the members of `this` (`msh = mesh; if (msh) ...`) keep them in registers over the calls; the members themselves are loaded again (`CModel::~CModel` 0x510c90).
* (P10, Z7) A local `std::deque` in a function with `/GX` makes VC6 emit the destructor of the deque out of line for the unwind funclet (`jmp ~deque`), with `_Freefront` and `iterator()`; the inline budget of each instantiation decides which of these a function inlines (`CreateModelVB` 0x512c00 inlines `_Freefront`, the other five call it).
* (P10, W7) Code that retail repeats in full in one function (the allocation loops of the heap of the scars in `BreakGlass` 0x529a00 and `AddScarTriangle` 0x529250, six and three copies) goes over the inline budget as an inline function: the later copies become calls. A macro gives retail's copies.
* (P10, W7) Character arrays that are initialised where they are declared in one block take slots of their own and are copied just before their use (`InitShaderMaterials` 0x52a9d0); the same arrays in nested blocks share slots, and at the top of the block they are all copied first.
* (P10, Z7) A variable that is declared in an inner block can share its stack slot with a compiler temporary of the function (the int of a `fild`); declared at the start of the function it takes a slot of its own (`InitLightShaders` 0x50c2b0: `code` in the block of the shader). Local `char ps[] = "..."` arrays with `code = 0;` before each `D3DXAssembleShader` give retail's shader functions (`InitPixelShaders` 0x5334c0 identical).
* (P10, V7) A float constant must have the bits of retail: `0.4f` is 0x3ecccccd; retail's 0x3ecccccc is `0.39999998f` (`DrawRoundsAndSoldiers` 0x523c30 was identical in try.sh but scored todo until this was fixed: the linked score checks the constants).
* (P10, V7) Arrays of two handles that are cleared with `memset(a, 0, sizeof(a))` take a zero register each (`eax`, `ecx`, `edx` in turn); single handles set to 0 share one register (`InitVertexShaders` 0x52e830, 18291 bytes, near by three stores).
* (P10, V7) Character arrays with initialisers that a block declares after some statements are copied after those statements (`InitVertexShaders`: the copies come after `GetDeviceCaps` and the flags of the software processing).
* (P10, V7) A small inline helper that takes the addresses of its parameters (`ScoreText(x, y, ...)` with `ViewPoint(&g_Viewport, &x, &y)`) shares two stack slots between all its inlined copies; `int px, py` in each branch of an `if` get slots of their own (`DrawTeamScores` 0x51a530: the frame size is that of retail only with the helper).
* (P13) One 4-byte structure with an inline constructor and no copy
  constructor gives both forms: an explicit `GColor(c)` argument is `mov
  $c,eax; push eax` (`DrawBar` 0x4b8180), an integer that converts to the
  parameter type is made in the place of the argument (`push ecx; mov
  eax,esp; movl $c,(eax)`; also from a global: `DrawLod` 0x4f3740). With an
  inline copy constructor every argument is made in place; a copy of a
  structure variable without one is `mov; push`.
* (P13) A copy of a `short` global into a local (`old = g_SendPort`) is a
  32-bit `mov` to the register when the file defines the global (VC6 knows
  that it is aligned); for an `extern` global it is a 16-bit `mov`. This
  shows the object that defines a global (`socket_SendPort` 0x5c0160:
  `socket.cpp` and `compress.cpp` are one object).
* (P12) `f = (float)a / b * max;` in each branch of an `if` gives retail's
  `fimul`; `f = cond ? a / b : c / d; ... f * max` keeps the quotient on the
  x87 stack and gives `fild; fmul %st(1)` (`scroll_Drag` 0x575c30).
* (P13) A helper that VC6 inlines and that writes its result through a
  pointer (`CheckAAModes(&aa)`) keeps the result in a stack slot and loads
  it again after the call; the same helper that returns the value keeps it
  in a register (`GHW::GetCaps` 0x5b13e0).
* (P11) Independent float results that a function keeps in locals and
  stores at the end are computed in the order of the stores, not in the
  order of the statements; `int` values that are converted to float locals
  are loaded (`fild`) in the order of the declarations of the locals
  (`FTransformPoint` 0x55e1a0: `z, y, x`, then the stores `x, y, z`).
* (P11) A call through a function pointer of a structure whose data
  argument retail loads before the test of the pointer
  (`if (!m->fn || m->fn(m, 3, e, m->data))`) takes the data into a local
  first (`RemoveEmitter` 0x5539d0).
* (P12) Two assignments `a = b = v` store `b` first: `t->sel = t->cursor =
  v` stores the cursor first (`txt_DeleteSel` 0x5742c0). A pointer
  temporary (`p = t->text + t->cursor; f(p + 1, p)`) changes the registers;
  the expression written twice does not (`txt_Insert` 0x574c40).
* (P11) Float conversions that are written into float locals before a
  structure copy (`x = (float)-pos.y * k; ...; v.matrix = m; v.eye.x = x;`)
  are scheduled before the `rep movsl` of the copy; written directly into
  the structure fields, they come after it (`DrawTerrainView` 0x542680 and
  three more in `tiles.cpp`).
* (P11) A loop over an array whose base pointer retail loads after the
  test of the count: write the elements with the index (`g_Sectors[i].x`)
  into locals, not with a pointer that the `for` sets (`InSector`
  0x540650).
* (P11) An initialiser in a declaration (`int n = 0;`) is an assignment at
  the start of the function: it changes the schedule of the first stores.
  Put `n = 0;` at its place in retail order (`InitLods` 0x538ab0).
* (P11) `PtrList::GetNext` (`ptrlist.h`) that reads `cur` into a local
  first (`PtrNode *n = cur; n = n->next ? ...`) gives retail's register for
  the load of `cur->next` in the loops of `FreeTextures` 0x54c2d0 and
  `_PtlEffectDef::Create` 0x5513a0.
* (P11) `(a + b) << 16` with `a = (k >> 16) & 0x1ff` is folded by VC6 into
  `(k & 0x1ff0000) + (b << 16)`; `(a + b) * 0x10000` keeps the shift of the
  sum, as retail (`InvalidateTargets` 0x53efb0, `AddCrater` 0x53f040).
* (P11) Slot +0x1c of the particle definitions (`_ParticleDef`) is
  `Clone`, not a destructor (the vtables 0x6120c0, 0x61204c, 0x612028 have
  0x5568e0, 0x551690, 0x552030 there). A virtual destructor in the base
  gives one more EH state in the inline constructors.
* (P11, U1) `(float)fabs(x) != 1.0f` compares with the float constant
  (`fcomps`); without the cast VC6 compares with a double (`fcompl`)
  (`SetVel` 0x5536c0). A `D3DXVECTOR3` local that the constructor sets and
  the code changes field by field keeps its constant fields known to VC6
  (`up.x` is 0 in the cross product); an assignment of a temporary
  (`up = D3DXVECTOR3(...)`) copies it through other slots.
* (P11, U1) Globals that one function reads after a store through an
  index (`g_Polytrn.cells[j][i] = ...; ... g_Polytrn.shiftx`) are loaded
  again in each iteration only when they are fields of one structure
  (`ShiftMapCells` 0x541880, `POLYTRN`).
* (P11, Y8) `(r - 0.5f) * 2 * f` is computed as `(r - 0.5f) * f`, then
  doubled; `2.0f * (r - 0.5f) * f` keeps the doubling (`fadd %st,%st(0)`)
  before the product, as retail (`_PtlEmitterA::Emit` 0x5594d0).
* (P11, Y8) `if (!f()) return 0; ...; return 1;` puts the early return in
  the middle; `if (f()) { ...; return 1; } return 0;` puts it at the end,
  as retail (`_PtlEmitterA::Emit`). A frame larger than the locals can be
  a structure of which only one field is used (a `PLACE` for its `pos`).
* (P11, Y8) A function that retail inlines in one place and calls in other
  places (`SinCos2` 0x55e6e0, inlined into `MatrixToPlace` 0x55e450): write
  its body as an `inline` helper, and the out-of-line function as a call of
  the helper inside `#pragma auto_inline(off)`. Dead locals in the callee
  did not change the decision there, nor in `RemoveEmitter` (the
  thresholds of `Update` 0x54ff80 and of `Free` 0x553520 are the same).
* (N6) Tests of one value against a list (`!_stricmp(GetName(), "A") ||
  ...`) in one condition make VC6 load the vtable into `eax` and `edx` in
  turn. One `if` for each test, each with its own call and `return`, keeps
  `eax` for all the tests, and VC6 merges the calls into one block
  (`_AITask::Save` 0x409e80, `_AITeamTask::Save` 0x40b200).
* (N6) A `switch` in which each case has its own `return`: of two cases
  with the same code, VC6 keeps the FIRST and the case jumps to it. With
  one result variable, `break` and one `return` after the `switch`, VC6
  keeps the LAST, as retail (`StatValue` 0x4a37d0: the cases 18 and 28).
* (N6) `if (!dst || n < 1) return; if (!src) { *dst = 0; return; } while
  ...` (two early returns): VC6 pushes the saved register in the prologue,
  as retail. With `if (src) { while ... } *dst = 0;` it pushes it after
  the first tests (`StrCopy` 0x446ed0).
* (N6) A local array is not put in the home slot of a dead parameter; a
  scalar can be. Two out-parameters of `SinCos` as an array `c[2]` let
  VC6 give the home slots to the other two (`ScFx2Tgt` 0x4968a0).
* (E13) `if (c) r = f(g(x), y); else r = f(x, y);` gives one call of
  `f`: VC6 pushes `y` and `x`, then calls `g` with the pushed `x` and
  pushes its result. The form `f(c ? g(x) : x, y)` gives two copies of
  the pushes (`file_ExistsEx` 0x48fd40 of dfbhdmed.exe).
* (E13) In a list loop `while (b) { next = b->next; ...; b = b->next; }`
  VC6 tests `b` again at the end; with `for (; b; b = next)` it knows
  that `b` is not 0 and jumps to the top (`mem_FindBefore` 0x48f7f0 of
  dfbhdmed.exe).
* (E13) A loop whose two exits each end with `break` after their own
  stores (`if (next) { ...; if (found) { ...; break; } } else { ...;
  break; }`) keeps the blocks in the order of the source; a `goto` to a
  shared tail moves the first exit to the end (`mem_GetMemEx` 0x48f480
  of dfbhdmed.exe).
* (N6) `head = a[i]; p = a[i];` (the slot read two times) keeps the copy
  in another register than `head = a[i]; p = head;` (`AddAnimSeq`
  0x413920).

* (P1, W1) A float zero that retail adds from the stack (`movl $0` to a
  slot, then `fadds` of the slot) is a `volatile float` local set to 0;
  a plain `float` zero is folded (`SetCamera` 0x4181a0).
* (P8, W1) A literal that Ghidra shows as `DAT_` can have another case
  than the name of its use: read it with `exedump.py` (`"Menu"`, not
  `"MENU"`, `hostgame_options` 0x4dd1b0). A shift of an option field that
  retail does with `shr` wants an `unsigned` cast of the `int` field.
* (P0, W1) An inline function of the source can make a `memcmp` of two
  vectors a `repz cmpsl` loop that Ghidra shows as a `do`-`while` (the
  task `_AITaskGoTo` that is changed in place, 0x40b8f0).
* (P4) A `bool` function that returns the test of a `char` result as
  `if (f()) return true; return false;` gives `test al,al; setne al`;
  `return f() != 0;` gives `neg; sbb; neg` (`ApiRegister` 0x46a120).
* (P8) A local structure with an initialiser that names all its fields
  (`{0x10000, 0, v, 0, 0, 0, 0}`) is stored with one zero register after the
  load of `v`; `{0x10000, 0, v}` (the rest zero) or field stores give another
  order (`menus_Sound` 0x4e92f0). A `GColor` local given by value shares a
  zero register with the other zero arguments (`push %esi`, 0x4ea490);
  `GColor(0)` in the call gives `xor eax; push eax`.
* (P8) A function that retail calls but that is defined later in the same
  file and that our compiler inlines needs `#pragma auto_inline(off)` here
  too (`menus_StopSound` 0x4e92e0, called by 0x4e7f80).
* (P8, W2) A local that one path of a function does not set can live in the home slot of a dead parameter: retail reads that slot (`mov 8(%ebp),%esi`) where the local has no value (`hostgame_weapavail` 0x4dedb0: `mode` is not set for an unknown PARAM2). The same variable as the one that holds the line number gives other registers; a local of its own gives retail's code.
* (P8, W2) A tab number that retail keeps in the register of `state` when the button is 0 is `if (b) state = atoi(b->param1) + g; g = state;`, not `if (b) g += atoi(...)` (`hostgame_OptionTab` 0x4dd830, near).
* (P10, W2) VC6 inlines `std::deque::push_back` until the inline budget of the function runs out; the later calls call the COMDAT (`ReportModelCount` 0x5120c0: the COMDATs `push_back` 0x518c10, `_Buyback` 0x518ee0, `_Growmap` 0x5190b0, `const_iterator(_P, _M)` 0x519130 and `std::_Construct` 0x519160 are identical when that function is written).
* (P4) Three differences that are kept in a `VECTOR` local are at
  increasing addresses (x lowest); three `int` locals take the slots in
  the other order (`MakeRay` 0x468cb0).
* (dfbhdmed, e09) In a chain of `if (!_stricmp(a, "x")) { ...; return 0; }`
  tests, a test with an EMPTY result (`return 0` only) that retail jumps
  to the shared end (`je` to the `return 0` after the `switch`) and that
  is the last test before `return 1` must be `break`: `if (!F()) return 0;
  return 1;` becomes `return F() != 0` (`neg; sbb; neg`) (`MedParseLine`
  0x437ef0, the keyword "speed").
* (dfbhdmed, e09) Two keywords with the same body: retail's `je body;
  test; jne next; body:` (the body falls in) is two `if` statements with
  the same body (cross-jumped), not `a || b`. With `a || b` VC6 puts the
  body at the end of the function. Retail uses both forms in one function
  (`MedParseLine`: "perception"/"perception2" are two `if`s,
  "alignment"/"team" are `||`).
* (dfbhdmed, e09) `if (!a) return 1; if (b) {...} if (c) {...} return 1;`
  gives a second copy of the `return 1` epilogue. Retail's `jne` to the
  shared `return 1` is `if (a) { if (b) {...} if (c) {...} } return 1;`.
* (dfbhdmed, e09) When a struct field offset (array base plus field) is a
  multiple of the element size, VC6 folds the base into the index:
  `m->items[i].extra_val[0]` (0x15c1484 = 0xea7f * 0x17c) compiles to
  `lea 0xea7f(%ebp),%eax; ... mov (%ebx,%edx,4)`. The natural source
  gives it.
* (dfbhdmed, e09) The files of the mission (mission.c) compile with /Ob2
  and without /Oy-: retail expands external functions of the same file
  (`MedClearSelection`, `MedSelectItem` into `MedLoadMissionText`,
  `MedCountGroups` into `MedSaveMissionText`), and a function that retail
  calls needs `#pragma auto_inline(off)` (`MedLoadMapJpg` 0x43b580).

* (P5-P7) A CRC loop keeps the mask of its index (`xor %edx,%ecx; and
  $0xff,%ecx`) only when the index is a local that is set in two
  statements: `i = crc >> 24; i ^= (unsigned char)*p++; crc = crc << 8 ^
  table[i & 0xff];` (`Crc32` 0x4c6010, `Crc32More` 0x4c6050, `NwCrc`
  0x485f60). The same in one expression loses the mask or puts it on the
  byte.
* (P5-P7) The order of the operands of a compare is the order of the
  source: `cmp %eax,%ecx` (AT&T) with `ecx` = `*msg` is `*msg >= t`, not
  `t <= *msg` (`ServerPlayerTime2` 0x49c640).
* (P5-P7) A `switch` with a jump table whose range has cases that go to
  the default: retail lists these cases with a body of their own that
  is the same as the default body (`CountKill` 0x4a5940,
  `PlayAmbientSounds` 0x46c3d0). Without them VC6 makes compares or a
  byte table.
* (P5-P7) A load of a global before a loop is a local (`id =
  g_NetFromId;`, `PlayerRemovedCB` 0x4a7c70). A load of a parameter
  before the first statement that uses it can be a store order: retail
  `ReaderInit` 0x4a1900 stores `len` first, but the source sets `data`
  first.
* (P5-P7) A global object whose constructor is a `memset` of `this` and a
  store keeps both stores (`WINGSTATE`, 0x4cd9a0); member initialisers
  lose the first store.
* (P5-P7) A local of 4 bytes that is given to `sprintf` can be put in the
  home slot of a parameter that is in a register (`MapGridName` 0x46c050:
  `char col[4]` at `8(%ebp)`).
* (P5-P7) A builder that calls a function for a value and that has the
  call in both branches of the bound test (`cmp; jb; call; jmp; call;
  mov`) is `if ((p += 4) >= end) f(); else ((int *)p)[-1] = f();`
  (`BuildRandom` 0x49fc50, `BuildBlock` 0x49f990). `PutInt(p, end, f())`
  calls once, before the test.
* (P5-P7) A single `nop` inside a function that a conditional jump
  reaches and that the other path jumps over is an `__asm nop` in an
  `else` branch (`if (c) { ... } else __asm nop;`, `ServerSendEvents`
  0x4af590).
* (P5-P7) A test `x == 1` that is `dec %eax; jne` (the constant is not
  kept in a register) is a `switch` with one case (`MenuModelFrame`
  0x4d5670).
* (P5-P7) A function that keeps global state in locals (`off =
  g_BobOffset; ...; g_BobOffset = off += 0x20;`) gives other registers
  and duplicated stores; the same code that reads and writes the globals
  themselves lets VC6 cache them and share the tails of the branches
  (`BobView` 0x472910).
* (P5-P7) Retail loads a field of an object again after each store to
  another field: the stores go through a pointer to a structure inside
  the object (`SOLDIER` at OBJECT+0x18c, `ResetSoldier` 0x4771a0). The
  same stores through `FIELD(obj, ...)` or the fields of `OBJECT` do not
  load it again.
* (P5-P7) An argument that is pushed between the stores of a local
  structure is a local that is set after those stores (`f = obj->flags &
  0x10;` after the stores of `p`, `FallObject` 0x473490).
* (P5, Y3) A byte that retail reads into a stack slot before a test and
  then loads again as a dword with `and $0xff` (`obj->flags = obj->flags &
  ~0xff | f`, `SlgtFn4` 0x482820) is a `char` local whose address a trace
  takes after the read (`IOTRACE(&f)`, as `MSGTRACE`); without it VC6
  moves the read into the branch, `volatile` loads the byte with `mov %al`.
* (P5, Y3) A pointer to a field structure that retail computes before a
  call and keeps in a register (`add $0x64,%esi`) is a pointer to a
  structure of more fields (`PLACE *p = &def->x64;` used for its angles and
  its position, `ResetWeaponSway` 0x4892f0); a `VECTOR *` to the first
  fields is folded into the offsets.
* (P5, Y3) Three FixedMul of a value by itself whose operands are in the
  home slots of the parameters, then `fild; fsqrt; fistp` in the first
  slot, are one inline function `FixedLength(x, y, z)` (`RoundHitWater`
  0x490d60).
* (P5, Z3) New field names in a gap of `PLAYERSTATE` (`player.h`) change
  `DrawTeamLine` 0x51a010 of `scores.cpp`, which reacts to the declarations
  of its translation unit. Name such fields with `FIELD` macros in the file
  that uses them (`waypoint.cpp`).
  The same is true for `DrawEndGame` 0x51acd0: one more member of
  `PLAYERSTATE` changes its registers, a longer last array does not. So
  the end of `g_PlayerState` (0x96c6dc..0x96d0d8) is a part of the
  `objects` array, and `playertail.h` (`PLAYERTAIL`, included only by the
  files that use it) names its fields.
* (P5, Z3) The inline `FixedDiv` of a vector local: retail copies the y
  and the z into one temporary home slot (`mov -0x18,%ecx; mov %ecx,-4`)
  and reads the x from its own slot. The form is `v.x = FixedDiv(v.x,
  len); t = v.y; v.y = FixedDiv(t, len); t = v.z; v.z = FixedDiv(t, len);`
  (`RoundRicochet` 0x48eed0). A value that a function uses in three inline
  `FixedMul` calls and that retail stores again into the home slot before
  each call is the expression written three times (`FixedMul(v.x, 0x10000
  - abs(d))`), not a local.
* (P5, W3) A search loop whose hit goes to the rest of the function: as an
  inline function that returns 1 or 0 (`if (!SpheresNear(...)) return 0;`)
  each early `return 0` after it gets an epilogue of its own, as in retail;
  a `goto` out of the loop or the rest inside the loop makes VC6 share one
  epilogue (`StaticPartsHit` 0x474f00, `SpheresHitObject` 0x47f2e0).
* (P5, W3) An inline function that retail inlines in four branches
  (`RandomSpread` in `FireShot` 0x48e2c0) is a call in each branch of the
  source; one call after the branches that select its argument gives a
  call that is not inlined and 300 bytes less.
* (P5, W3) Text lines written with `strcpy(buf, s); _hwrite(f, buf,
  strlen(buf));` (a macro) give retail's code (`NAMELIST::Save` 0x4868e0).
* (P9) Two loaders whose result is tested in each branch (`if
  (tga) { if (LoadTGA()) return 0; } else if ...`) give two tests. The
  retail code has one test that both calls jump to: it is `if (tga) err
  = LoadTGA(); else if (pcx) err = LoadPicture(); else err = 1; if (err)
  return 0;` (`LoadHudTexture` 0x502be0, `LoadAlphaTexture` 0x4fa500).
* (P9) `x += (0.0f - x) * k` keeps the `fchs` and the add of retail;
  `x += -x * k` is folded to `x * (1 - k)` (`GRMINST::Unknown4f6260`
  0x4f6260).

* (P9, X2) Two calls in the branches of an `if` that differ only in their last arguments share one call (VC6 pushes the common arguments after the branch) when the value of a common argument is set after the other locals (`f = font->font; fl = 0; color = ...;`); set first, it gives two calls (`DrawFontTextA` 0x4f6d50, `DrawFontText2A`, `DrawFontText3A`).
* (P9, X2) Of `float w = (float)(a - b); float h = (float)(c - d);` VC6 loads both with `fild` before the first use; retail's `fild` of h after the first product of w comes from `w = ...; fx = ... * w ...; h = ...;` in that order (`CTextFade::Draw` 0x4f2620).
* (P9, X2) A sum of three products of fields and a matrix (`l->x * m[0] + l->y * m[4] + l->z * m[8] + m[12]`) is computed in the order z, y, x (`Unknown4ec190` 0x4ec190); a sum of a parameter and many fields with a separate local for the sum (`sum = a; ... sum += ...; return sum;`) lets the down counter of the loop take the home slot of a (`Unknown467290` 0x467290).
* (P9) A `new` of a class whose constructor is not inlined gets an
  unwind state (an EH frame in a function of C++ linkage) only when the
  constructor is defined after the function in the file; defined before
  it, VC6 sees that it cannot throw (`AddLocaleText` 0x4f1010, the
  constructor `CTeletype` 0x4f2010).
* (P9) Of a local `DWORD c = p->color`, `(c >> 16) & 0xff` is a byte load
  of the stack copy of `c` (`xor %edx,%edx; mov -2(%ebp),%dl`) and
  `(c >> 8) & 0xff` is `mov %ah,%cl` (`CImageFade::Save` 0x4f1360).
* (P9, W3) The source form of a function changes how many of its calls VC6 inlines into one caller: `Unknown4f50c0` 0x4f50c0 inlines seven of its ten `InitColorFade` calls (and calls the last three) only when `InitColorFade` reads the bytes of the colour with casts (`((unsigned char *)&c)[2]`); with a union of a `DWORD` and four bytes, VC6 inlines six. Both forms of `InitColorFade` compile to the same code.
* (P9) Which dead parameter slot a temporary takes depends on the types
  of the parameters: `AddHull` (0x4f3e60) puts its `fild` temporary into
  the slot of the first parameter only when the second one (stored to a
  `char` field) is an `int`, not a `char`.
* (P9, Y6) A float that goes into a matrix through the `float` parameter of
  an inline function is copied with `flds`/`fstps`; the same field copied
  directly is an integer `mov` (`CLod::Draw` 0x4f34f0).
* (P9, Y6) An aggregate in a block can share the stack slot of an
  aggregate of the function scope that is not used after it; two
  aggregates of the function scope keep their own slots
  (`SetTopShadowView` 0x4fba40, `Unknown4fb880`: the projection matrix at
  function scope).
* (P9, Y6) An inline `if` chain whose last `else` takes a parameter: when
  the caller gives the value of an earlier branch, VC6 merges the two
  blocks and keeps the compare of the last test without its jump
  (`CreateEnvCubes` 0x4f94d0: `NewEnvCube(256)`).
* (P9, Y6) `x * c + c` with one `double` constant becomes `(x + 1) * c`
  in our compile; retail keeps `fmul`, `fadd` (`CCameraMove::Update`
  0x4f19a0, near).
* (P3) A float field that is set to `0.0f` is a `movl $0` store; an
  integer zero can make VC6 take a zero register for all the zero stores
  of the function (`VEHMSG`'s time +0x08: `VehicleDead` 0x450d50,
  `VehicleFloat` 0x454150).
* (P3) A loop over an array with an index (`a[i]`) puts the start address
  of the induction pointer after the test of the count; the same loop with
  a pointer that the `for` sets puts it before the test (`LoadPlaneDef`
  0x44b500, `VehicleSink` 0x453e20). A `do`-`while` behind an `if` of the
  count also puts it after the test (`UpdateVehMsgs` 0x44b9c0).
* (P3) A search written `m = 0; for (...) if (...) { m = o; break; } if
  (!m) return;` gives retail's loop that returns at its end and tests the
  pointer after a hit; the same search as an inline function that returns
  the pointer keeps it in another register (`MoveGroupToMarker` 0x43f040).
* (P3) A pointer set in both branches of an `if` (`if (buf) rec = buf; else
  rec = local;`) takes the home slot of the parameter; `buf = buf ? buf :
  local` does not store it. Locals declared in the two branches of an `if`
  take the home slots of two different dead parameters (`SaveObjectRecord`
  0x46e310).
* (P1, P6) A message read in a loop, or a read before a loop, with the
  address as an unsigned number (`MSGREADU` in `client.h`: `*(T *)((unsigned)
  (p += sizeof(T)) - sizeof(T))`) keeps each increment of `p` as one
  instruction after its read (`mov (%esi),%edx; add $4,%esi`). `MSGREAD`
  (the same with a pointer), `*(T *)p; p += n` and `memcpy` fold some of the
  increments into the offsets of the reads. With an `int` cast in place of
  `unsigned` the increments fold again. `MsgStats` 0x421780, `MsgScores`
  0x41cb60, `MsgObjects2` 0x41bc30 and `MsgSlots` 0x427f80 are identical
  only with `MSGREADU` for all their reads.
* (P1, P6) Retail keeps each increment of a message pointer as one
  instruction, also the last one when nothing uses the pointer after it
  (`inc %eax` before `mov 0xc(%ebp),%eax`, `MsgUnknown41b1c0` 0x41b1c0).
  The cause: a use of the pointer in a branch that only the optimizer
  removes. `MSGTRACE(p)` (`client.h`, `server.h`) is `{ int msgtrace = 0;
  if (msgtrace) MsgReadTrace(p); }`. VC6 removes this branch only after
  its copy propagation and its dead store pass. Thus the increment before
  the trace stays one instruction: VC6 does not fold it into the address
  of the next read and does not remove it at the end. Put a trace after
  the last read, or after each read and after each `p += strlen(p) + 1`
  (`MsgWaypoint` 0x41c5f0, `ServerJoinRequest` 0x499cd0, `MsgSoundName`
  0x421290). The trace also changes the code when the pointer is used
  after it (`MsgFilePart` 0x422830). The functions made identical:
  `MsgEmote` 0x420c80, `MsgUnknown421070` 0x421070, `MsgCarried`
  0x420db0, `MsgJoinSide` 0x4210c0, `MsgSoundName` 0x421290,
  `MsgGameInfo` 0x421a70, `MsgFilePart` 0x422830, `MsgSessionPart`
  0x422900, `MsgUnknown41b230` 0x41b230, `MsgWaypoint` 0x41c5f0,
  `MsgRespawnObj` 0x41c680, `MsgGameOver` 0x41d320, `MsgTeleport`
  0x427ff0, `ServerJoinRequest` 0x499cd0; later `MsgDeath` 0x41b4a0,
  `MsgHit` 0x41b520, `MsgSay` 0x41b5f0, `MsgGive` 0x41d690,
  `ServerSetTarget` 0x49b6b0, `ServerPingAnswer` 0x49bf30. These forms do
  NOT do it: `if (0)`, a `const` or `static const` flag, an inline
  function that returns 0, `0 && f(p)`, `if (x & 0)` (the front end removes them), a dead use
  without a call (`(void)p`, `q = p`, `*p`), a store to a global (it
  stays). `if (0) f(p)` does it only in the first function of a file.
* (P1, P6) How to use `MSGTRACE`: read all the fields of the message into
  locals of the correct type with `MSGREAD`, put `MSGTRACE(p)` after the
  last read, and only then use the values (`MsgDeath` 0x41b4a0, `MsgHit`
  0x41b520: `id = MSGREAD(p, short); n = MSGREAD(p, short); MSGTRACE(p);
  obj = &g_Objects[id];`). Write the last read as `MSGREAD` also when
  nothing reads after it: `*(T *)p` as the last read folds the address
  (`ServerSetTarget` 0x49b6b0, `ServerPingAnswer` 0x49bf30, `MsgGive`
  0x41d690). A short that retail extends with `xor; mov` into an `int`
  argument wants an `unsigned int` local (`MsgUnknown421070`). After a
  text, `p += strlen(p) + 1; MSGTRACE(p);` gives retail's `lea
  1(%ecx,%edx),%eax` before the read (`MsgSay` 0x41b5f0). This also works
  in a function without a call.
* (P1, P6) The place of `MSGTRACE`: when a trace after the last read does
  not keep the last increment, put the trace at the end of the function
  (after the last use of the values, after the branches). `MsgPingTime`
  0x422270, `ServerSetWeapons` 0x49bd90 and `MsgPlayerInfo` 0x421440 (the
  trace at the end of the block that reads) are identical only so.
* (P1, P6) Retail increments the pointer before a branch and reads the
  field in the branch (`inc %ecx` before the test, `mov -0x1(%ecx),%cl`
  after it). The form: `p++; MSGTRACE(p); if (...) obj->side = p[-1];`
  (`MsgObjSide` 0x421d20, `MsgObjSide2` 0x421c90). The same with
  `p += 2; ... switch (((short *)p)[-1])` (`MsgOrder` 0x41b110).
* (P1, P6) Retail reads a field, stores it, and only then reads the next
  field (`mov (%eax),%ecx; add $4,%eax; add $4,%eax; mov %ecx,-0x4(%ebp);
  mov -0x4(%eax),%edx`). Our compiler moves the reads before the stores.
  A `volatile` read for each field after the first keeps the order of
  retail: `pt.n = MSGREAD(p, int); pt.x = MSGREAD(p, volatile int); ...`
  (`ServerPlaceMsg` 0x4b33f0; `MsgSound` 0x41b580 is near with it).
  MSGTRACE, MSGREADU, a pointer to the struct and a `volatile` struct do
  not do this.
* (P1, P6) A builder that calls a function that VC6 inlines and retail
  does not: `MSGTRACE(end)` in the callee makes it too large for the
  inline budget (`BuildTimeMsg` 0x423760 into `MsgTimeRequest` 0x422a10:
  both identical).
* (P1, P6) Not solved: the loops `while (end - p > 0) { ... }`. Retail
  computes `end - p` at each test (`mov %ebx,%ecx; sub %edi,%ecx; test
  %ecx,%ecx`). Our compiler makes a down counter of it (`dec %edi`).
  These forms do not change it: MSGTRACE of `p` or `end` (before or in
  the loop), MSGREADU, casts to `int` or `unsigned`, an inline function for
  the test or the read, a struct for the cursor, a step in a variable,
  `if (flag) p++`. Two forms keep `end - p`, but they also change other
  code: `(short)(end - p) > 0` (`test %dx,%dx`), and `&p` taken (`p` in
  memory). (`MsgPlayerValues` 0x4222d0, `MsgRemoveObjects` 0x4227c0,
  `ServerPlayerTextMsg` 0x49c5f0, `ClientRecv` 0x422a80, `ServerPacket`
  0x49d500.)
* (P1, P6) The copy of an inline `PutData` (or `memcpy(p, tmp, len); p +=
  len`) after a test of `end - p >= len`: retail loads `len` into `%ecx` and
  copies it to `%eax`; ours loads `%eax` and copies it to `%ecx`
  (`BuildObjState` 0x422e70, `BuildCoded` 0x49e130). `(unsigned)len`, a
  trace after the copy and `p += len` first do not change it.
* (P6) An `__asm nop` at the end of a function gives retail's `nop` before
  the epilogue (`ServerReset` 0x499010: the breakpoint of a debug build).
* (P6) `if (n > 0) { ... } return p;` puts the early exit at the end of the
  function; `if (n <= 0) return p; ...` puts it after the test
  (`TextBufAdd` 0x49aa00).
* (P1, P6) In a message builder, `char *end = buf + size;` declared
  before `char *p = buf;` gives retail's registers (the size in `%eax`,
  the start of the loop or of `PutText` after it); `p` first gives other
  registers (`BuildText3` 0x422e00, `BuildTextPlace` 0x49e260,
  `BuildScores` 0x49fa60).
* (P1) A search of a free or equal entry in a global array written with an
  index (`for (i = 0; i < 16; i++) if (!a[i].used || a[i].id == id) {
  a[i] = v; return; }`) gives retail's signed compare of the address with
  the end (`jl`); with a pointer the compare is unsigned (`jb`) (`MsgNote`
  0x41b630).
* (P6, Y4) An inline search of a player written `if (!obj || !g_Server)
  return 0; for (...) if (...) return pl; return 0;` gives retail's zero
  register for the whole caller (`BuildObject` 0x49e460); `if (obj &&
  g_Server) for (...)` gives `test` and immediates.
* (P6, Y4) A null test that retail makes twice on the same register is a
  test of the field (`!pl->obj`) and a later local (`obj = pl->obj; if
  (obj && ...)`) (`ServerCheckPlayers` 0x4a1a50).
* (P6) After an inline search that returns a pointer, `if (!pl) return 0;
  return pl->f;` gives retail's copy of the `return 0` epilogue at the
  test; `if (pl) return pl->f; return 0;` jumps to one epilogue
  (`PlayerWeapons` 0x4b1380).
* (P0-P5) VC6 sets a zero register at the first store of zero in the
  source, also when it moves the stores. `ResetSoldierPath` 0x4759c0 is
  identical only when the store of 0 comes before the stores of 0xffff
  (retail sets `xor eax,eax` before `mov $0xffff,ecx`). A store of zero
  before a `memset` gets a zero register of its own after the `memset`
  (`ClearRounds` 0x48f190: `g_NumHoles = 0;` before the last `memset`
  gives retail's `xor edx,edx`).
* (P0-P5) The P3 fact of `0.0f` also holds for a float of a matrix:
  `m[15] = 0.0f` is a `movl $0` and keeps the zero register out of the
  function (`DrawWeapon` 0x48cd90).
* (P0-P5) The operands of the test of a loop change the registers of its
  body: `for (i = 0; 30 > i; i++)` gives retail's `mov 8(%eax),%ecx; add
  %edx,%ecx`, `i < 30` the other order (`UpdateFades` 0x4015d0).
* (P0-P5) A local aggregate that is declared in the inner block where it
  is used gives other registers than the same local at function scope
  (`PrnhAttack` 0x405de0: `VECTOR mid` in the block of the fire).
* (P0-P5) The stores of fields in their address order can give the retail
  order where the source order of the fields does not (`AddHole2` 0x492ce0).
* (P0-P5) Two tests that jump to one `return 1` block after the `return
  0` block are `if (!a) goto yes; if (!b) goto yes; return 0; yes: return
  1;` (`IsComanche` 0x467640); `||` and the other forms put `return 1`
  first or test with `setne`.
* (P0-P5) A copy of a global before its test (`mov g,%ecx; cmp; mov
  %ecx,%eax; jge`) is a local that is set before the test: `n = g; if (g <
  k) { g++; return n; } return -1;` (`NewDoor` 0x466df0).
* (P3, P6 U5) `m = a ? a : b; if (!m) return;` gives retail's `test; mov; jne; mov b` (`MoveDeathEffects` 0x45b420, `StartDeathEffects` 0x45bdb0); `m = a; if (!m) m = b;` stores m twice (but `DeathFireball` 0x45acf0 and `DeathBridge` 0x45b600 have the `if` form).
* (P3, P6 U5) A constant that a function uses as a mask and also stores can be a local: `c = ai->bc; if (ai->c0 != c) { c = 2; if (!(def[0x60] & c) ...) ...; } ai->c0 = c;` gives retail's one store of `eax` (`RocketVehicleEvent` 0x454870). A test of two states at the end that is `sub $13; je; sub $2; jne` is a `switch` in an inline function (`Falling`, 0x454870).
* (P3, P6 U5) A `float` local that is used once is computed at its use (after the calls between); used twice (`if (d > (int)(limit * k)) ... else if (dz > (int)(limit * k))`) it is computed where it is set (`ServerCheckSpeed` 0x4b34d0).
* (P3, P6 U5) A search in an inline function that gives its result through a pointer argument (`if (!FindKey(buf, len, key, &value)) return 0;`) gives retail's own epilogue for each early `return 0` and no test of the value (`FindKeyValue` 0x4a6d50).
* (P3, P6 U5) An `__asm nop` at the end of an inline member function is in each inlined copy and keeps the stores before it in source order (`SVRSTATUS::Reset`: 0x498320, 0x498390, 0x499010).
* (P3, P6 W5) A local aggregate declared in an inner block gets its slot below the aggregates of the function scope; at function scope the order of the declarations does not change the slots (`VehFallObject` 0x459760: the probe `VECTOR` in two blocks, the new place at function scope).
* (P3, P6 W5) A macro `if (c) x;` before an `else` takes the `else` itself: write braces around it (`DrawTurretVehicle` 0x459110).
* (P0-P5) A difference that has its own local (`d = low - z + band`) and
  the same value stored back into the parameter `low` give different
  registers (`KeepHeight` 0x405d30). A shift of a parameter in place
  (`speed >>= 6`) keeps the value in a register and in the home slot of
  the parameter (`FireRound` 0x48ed90).
* (P7-P10) A store of 0 that is written after a `memset` uses the zero
  register of the `rep stos`. Retail stores an immediate 0 after the
  `memset` when the source writes the store before the `memset`
  (`ResetHulls` 0x4f39b0, `ResetLights` 0x50c840).
* (P7-P10) Parentheses around a float product (`(x1 / 1024.0f) * w`)
  stop VC6 from sharing the product of the constant and `w` between some
  expressions (`CCineEdit::Draw` 0x4f2960). Without them, `x * k * w`
  can be computed as `w * x * k`.
* (P7-P10) The place of a conversion to float in the statements sets the
  x87 order: `fw = (float)w; ...; v[1].x = fw; fh = (float)h;` gives
  retail's `fild; fsts; fild` (`DarkenScreen` 0x4f9980).
* (P7-P10) A function that seems `void` but leaves its result in `eax`
  returns it: `UseAmmo` 0x4cd0b0 returns the rest of the rounds, and
  `TakeAmmo` 0x4cd620 returns that and the result of `VehicleUseAmmo`.
  The register of the result decides the other registers.
* (P7-P10) A pointer local that the declaration initialises at the start
  of the function (`MINEFIELD *m = MINES(obj);`) loads its base before
  the first test of a parameter (`LndmFn2` 0x4d54d0).
* (P7-P10) A `short` local for a value read as `short` gives `mov
  -2(%eax),%ax; movswl %ax,%eax`; an `int` local gives one `movswl`
  (`LndmFn4` 0x4d5420). A `switch` whose cases `break` to a shared
  `return 0` and whose `default` returns -1 gives retail's order of the
  return blocks.
* (P7-P10) `d->b = c ? 2 : 1` (a `char` flag) gives `setne; inc %ecx`;
  `(c != 0) + 1` gives `inc %cl` (`MakeStageDesc` 0x517c60).
* (P7-P10) A step of a second variable in the `for` header (`for (i = 0;
  i < 4; i++, ty += 0x18)`) puts its add after the step of the induction
  pointer; in the body it comes before (`DrawTextLog` 0x51c580). A count
  down that ends at `i > -1` gives `jg`; `i >= 0` gives `jge`.
* (P7-P10) The order of independent stores of fields follows the source
  order. To find it, permute the statements and compile each order
  (`InitColorFade` 0x4f4f80, `StartColorFade` 0x4f54c0: red, green, blue,
  then alpha). The order of the declarations of locals did not change
  the registers in 6 tests.
* (P0-P5) A `case` of a `switch` that sets the result and breaks (`anim =
  side + 0xee; break;`) and the same `case` with its own `return` give
  other registers for the whole function (`ChooseAnim` 0x43dc00).
* (P0-P5) An argument that is first put into a local (`color =
  a->unknown90; AddLight(&pos, r, color, 2, t)`) is loaded before the
  arguments that are pushed before it; the field in the call is loaded
  after them (`AmmoEffect` 0x40f5f0, found by `ext/tools/permuter.py`).
* (P0-P5) `if (c) return f(); else { ... }` and the same without the
  `else` merge the tails in other ways: with the `else`, the failures of
  the inlined `f` jump to the first `return -1` of the rest (`HostSendTo`
  0x431fb0, found by the permuter).
* (P0-P5) Locals that are declared in the body of a loop take the home
  slots of dead parameters (`DrawMapLegend` 0x45e250: `i` and `j` in the
  slots of `x` and `y`), as the P10 fact says for other inner blocks.
* (P0-P5) A store that retail puts after a call whose result is tested
  later is after the call in the source: `h = f(); a->x = k; if (h > z)`
  (`VehicleHit` 0x450a00). A pointer to an element (`a =
  &g_AmmoDefs[i]; a->name`) adds the offset of the field after the
  address of the element, as retail does.

* (P1, X1) A store to a local array with an index in a loop (`items[n] = v; n++;`) is strength-reduced to a pointer in a stack slot that VC6 sets after the first test of the loop; an explicit pointer (`*p++ = v`) is set before it (`SendLoadout` 0x4262d0).
* (P10, X1) A loop `for (n = 1; n <= 20; n++)` with the arrays at `[n - 1]` and inner loops `y < n` gives retail's first tests on the offset (`cmp $-4,%edx`); a loop on `i` from 0 with `n = i + 1` does not (`InitShadowStates` 0x534610).
* (P10, X1) A pointer to the element (`st = &a[i]; st->vb = 0; g.vb -= st->vbsize;`) loads the field before the store of 0 and gives `mov; sub; mov` of the global; the same through `a[i]` gives `sub %edx,mem` or a load after the store (`FreeStreams` 0x5381c0).
* (P10, X1) Parameters changed in place before common stores (`if (bits > 8) { byte += bits >> 3; bits &= 7; } pos = byte; bit = bits;`) give retail's registers (`CBitStream::Seek` 0x537350). A value computed in one expression with its shift (`a = (90 - e) * 65536 / 360 << 16;`) is computed first; `a <<= 16` later moves it after the other stores (`SetSun` 0x5370e0).
* (P1, X1) After `last = g;`, a difference written with the global (`n = g - level`) uses retail's copy in `eax`; with `last` it reloads `esi` (`ClientNetFrame` 0x4255d0).
* (N3) Parentheses around two float products of a sum (`out->rhw = (t * b->rhw) + (s * a->rhw);`) give retail's order of the products; without them VC6 computes `s * a->rhw` first in all orders of the source (`ClipLeft` 0x5b6e60, `ClipRight`, `ClipTop`, `ClipBottom`).
* (N3) An unused part of a local array changes the frame: `float d[6]` (of which the code uses three) gives retail's frame of 0x20 bytes and its slots (`VIEWSTATE::Move` 0x48b280).
* (N3) The base of the induction pointer of a loop over records depends on the source form of the accesses: `PLAYERMISSIONS(g)[i].f` in each statement gives retail's base (the first field that is added) where a pointer local `r = &...[i]` gives another field (`Unknown4e7400` 0x4e7400); in `SeatRiders` 0x4542c0 it is the other way: a pointer `p = &pos[i]` gives retail's base (`.z`). Try both.
* (N3) `if (a == 2) { if (!b) x(); } else if (a == 4 && c) x();` gives retail's branch order where `a == 2 && !b || a == 4 && c` does not (`hostgame_OptionTab` 0x4dd830). A sum stored to a global (`g += atoi(...)` / `else g = state;`) in place of a parameter that is set and then stored gives retail's register for the value.
* (N3) The stack slots of the locals that `__asm` blocks use do not follow the order of the declarations; an extra real store to a local moves it (`GetSysInfo` 0x4c6620: the slots follow the uses).
* (N3) Bytes of a global char array that are next to each other are one load (`mov` of a dword, then `%ah`/`%al`) when they are not volatile; `volatile` keeps each load, but in source order (`GameStart` 0x46a160).
* (wave 4, R3) A switch: VC6 counts the case BODIES, not the labels, when it selects the middle case of the binary search. Two labels on one body (`case 0x15: case 300:`) count as one; the same body written two times counts as two, and VC6 then merges the equal blocks. `WingmanMenuKey` (0x4cebf0) has 12 bodies: the middle is 0x131, as retail. With the labels together the middle was 0x130.
* (wave 4, R3) A result flag that each case sets (`r = 1; break;` or `r = 0; break;`) and a test after the switch (`if (r) { ... } return r;`) gives a register for the flag, `mov $0x1,%esi` at the start of the common end, and direct jumps to the return for the cases that set 0 (`WingmanMenuKey`). A `return 0` in each case gives `xor %eax,%eax` and no register.
* (wave 4, R3) VC6 merges equal blocks of code only when they use the same variables. Three inline expansions of a function with a message local have three locals: the blocks are not merged, although they get the same stack slot. One local of the caller for the three cases gives retail's merged blocks (`UseControl` 0x430950: one `ServerSend(0x47)` block for three cases).
* (wave 4, R3) An inline function can be expanded in a function that is before its definition in the file (`entry_SetName` in `map_Load`, `sysmgr.c`). To get retail's calls, put `#pragma auto_inline(off)` around the callee. When retail expands a function at some call sites and calls it at others in one caller, a `static __inline` copy of the body for the expanded sites and `auto_inline(off)` on the function give retail's sites (`str_Set` 0x567a80).
* (wave 4, R3) VC6 folds `x * 0.8f * scale * 65536.0f` into one constant multiply. A float local for the first product (`t = x * 0.8f; r = (int)(t * scale * 65536.0f);`) keeps retail's multiplies in sequence (`PolytrnDrawMap` 0x540f30, `BreakVehicle` 0x45b790).
* (wave 4, R3) `sub $0x40000000,%reg` (not `add $0xc0000000`) comes from a compound subtraction through a reference: `unsigned int &ua = (unsigned int &)angle; ua -= 0x40000000;`. The plain forms and `*(unsigned int *)&angle -= k` give `add` (`PolytrnDrawMap`).
* (wave 4, R3) Nested loops on offsets (`for (i = 0; i <= x1 - x0; i += S) { x = x0 + i; for (j = 0; j <= y1 - y0; j += S) { y = y0 + j;`) give a hoisted height, a trip count `(h + S) >> 25` without a zero test, and `x` before the inner guard (`PolytrnDrawMap`).
* (wave 4, R3) A chain assignment `q[0].f = q[1].f = q[2].f = q[3].f = v` stores from the last element to the first. The order `q[1].x = px2; q[1].y = py;` (x before y) decides which float stays on the x87 stack (`PolytrnDrawMap`).
* (wave 4, R3) Stack slots of spilled locals whose address is not taken: VC6 sorts them by reference count (the most used nearest to ebp). The declaration order and the names have no effect. Locals with separate lifetimes share a slot. A dead parameter slot is taken by a local (also by a local whose address is taken): VC6 takes the slot of the parameter that is read first in the source (`UseControl`: with `m.seat = seat` first, the pointer goes to the slot of `seat`).
* (wave 4, R3) A structure with one member passed by value (`struct LIGHTCOLOR { DWORD c; }`) gives `mov $imm,%reg; push %reg` for a constant argument, not `push $imm` (`BreakVehicle`).
* (wave 4, R3) A structure of four floats as a local gets four slots, also when VC6 keeps a member only on the x87 stack; four `fildl` then come in sequence. This is the nearest form to the unused slots of `DrawCompassRose` (0x503400), but it is not retail's code.

* (N8) The parameters of an inline function are temporaries that VC6 sets at the call. Thus the same stores written in the caller can get another schedule. `SPLASH::Draw` 0x4eb960 is identical only when the texture matrix is written in the function, not by an inline `TextureMatrix(&m, u, v)` (retail pushes `&m` before the store of `_31`).
* (N8) A pointer local with an initialiser for the destination of a structure copy (`PLACE *old = (PLACE *)((char *)obj + 0x1f4);`) lets VC6 put the zero stores before the `rep movs` of the copy, as retail does (`StopHeli` 0x43b3c0). The copy written through a cast in the statement puts the `rep movs` first.
* (N8) `if (a && b) x = f(); else x = 0; if (x) g(x);` gives retail's jumps: the zero path jumps over the test of `x` to the end, and the test of `x` jumps to the return after `g` (`LoadWakeTextures` 0x4ebb60). The test inside the `if` jumps to the shared return at the end.
* (N8) The order of stores of the axes to a static matrix decides the order of the loads into registers: `FMatrixFromDir` 0x55dfe0 stores the axes a column after the other (`m[0], m[4], m[8], m[1], ...`).
* (N8) A loop `for (i = 0; i < n; i += 2) sum += p[i];` keeps the index. Retail's form (`lea 1(n); shr 1` and a `dec`/`jne` count, the pointer `add 2`) comes from an explicit count down: `if (n > 0) { k = (unsigned)(n + 1) >> 1; do { sum += *p; p += 2; } while (--k); }` (`LoadTexture` 0x4f9f30).
* (N8) A change in a later function of a file can change an earlier function: in `texcache.cpp`, `sx * width` in place of `width * sx` in `SetViewMatrixAt` 0x4fbed0 makes `SetViewMatrix` 0x4fbcc0 not identical. Run `try.sh` on the whole file after each change.

* (N1) In `buf[n]` (a byte store, scale 1), the local that the source sets first is the index register of the address and the other one is the base. `map_LoadText` 0x5679c0 is identical when `n` takes the result of the `_llseek` before `buf = malloc(...)`: then `n` is the older local and `buf` is the base (`(%ebx,%eax,1)`).
* (N1) An initialiser in the declaration (`int i = 0;`, then `for (; ...)`) gives other registers than `for (i = 0; ...)`; the order of the steps of the loop (`s++, i++`) changes the order of the increments (`SaveBrains` 0x409cb0).
* (N1) Two locals that read the same global (`old = g; res = g;`) give one load into the second local and a copy into the first. `res = old` (or `old = res`) gives other registers or a spill (`CB_Resolution` 0x4e6c20).
* (N1) Values that only depend on the outer loops can be written in the inner loop: VC6 moves them out, but in another order than when the source computes them in the outer loop (the x87 order of `fy * fy + fx * fx`, the place of `xor esi,esi` of the loop counter). Locals that are declared in the body of a loop free their stack slot for a later block (`InitLightShaders` 0x50c2b0: `code` shares the slot of `fx`).
* (N1) An unused local array in an inline function still takes space in the frame of the caller (`sys_Filter` in `WinMain` 0x569e60: 4 bytes more).
* (N1) Not changed by the order or the names of the declarations: the stack slots of the scalars that `__asm` blocks use (`LogSysInfo` 0x5af3b0) and the order of the aggregates (`GetCpuSpeed` 0x5af1a0). Not changed by the order of the terms: the x87 order of `l->r * g_LightColor[0]` (`SetLightTexture` 0x50d790).

* (N5) The stack slots of locals that VC6 keeps in memory follow the
  order of the source statements that USE them, not the order of the
  declarations: the local whose store comes first in the source gets the
  higher slot (`MsgObjectB` 0x41b6b0: `obj->hitmask = mask;` before
  `obj->pitch = pitch;`; `MsgObject` 0x41b950: the short fields in the
  order 0xf4, 0xe8, 0xea, ..., 0xf2, then the int fields). The scheduler
  can move the stores after that, thus the order in the image does not
  give the order of the source.
* (N5) A loop that clears an array of `int` (`for (i = 0; i < 9; i++)
  l->unknown[i] = 0;`) gives a `rep stos` with `lea` before `mov $9,%ecx`;
  `memset` of the same size gives `mov $9,%ecx` first (`LoadObjectInfo`
  0x441ec0).
* (N5) `(r - 0x100) << 8 ... << 8` (the alpha 0xff of a colour): our VC6
  adds 0xff00 to r (it keeps only the bits that the shifts do not
  remove), retail adds 0xffffff00 (`ParseFarp` 0x448e70, near). No
  source form found. fndiff hides immediates and calls this identical;
  exematch and the score do not.
* (N5) A counted loop `for (j = 0; j < 40; j++) f(j * 25 * 0x10000)` and
  a loop on the value (`range += 25 * 0x10000`) give a different order of
  the induction stores (`MakeDropTables` 0x4cce30: retail is the counted
  loop).

Known so far:

| Range | File | State |
|---|---|---|
| 0x401000..0x401fd0 | `action.cpp`: the action table (particles, sound sets, control-register fades, delays, animations, functions) and its script parser. `.bss` 0x6632a0..0x67ac8c, strings 0x61f380..0x61f4aa | 12 functions: 11 identical, 1 near (`ParseAction`) |
| 0x401fd0..0x406690 | `objtype.cpp`: the table of the 32 object types (by the 4-letter tag of the map, `.data` 0x61f4b0..0x61f7b4) and the update functions of the types that it defines (`bldg`, `ibom`, `flag`, `gnrc`/`gnrl`/`gnl2`, `loco`, `org0`/`org1`, `plyr`, `brrl`, `schg`, `smok`, `envs`, `tree`, `bld2`, `cran`, `towr`, `target`, `door`, `sgul`, `peng`, `slgt`, `prnh`), `SetObjectType`, `SetTeamOrder`. Strings 0x61f7b4..0x61f834; no `.bss` of its own was found. Shared structures: `object.h`, `objtype.h` | 39 functions: 34 identical, 4 near (`PlayerUpdate`, `DoorUpdate`, `FindTarget`, `GenericInit`), `PengUpdate` near but unplaced (todo) |
| 0x406690..0x408530 | `ainode.cpp`: the AI nodes of the map (the `.ain` file: "NAI2", "NAI1", "NAI0" and the first format with no magic), the k-d tree that finds the nearest node, the node lists of the 256 teams, the node variables. Two `POS3` globals with constructors (0x406690, 0x4066b0), `<string>` guard 0x408510. `.bss` 0x67ac90..0x680d6c, `.data` 0x61f838..0x61f86c. Shared structures: `ainode.h` | 21 functions: 16 identical (4 of them below the size that the scorer counts), 5 near (`SplitNodeTree`, `NodeCover`, `FindNearestNode`, `CompareNodes`, `FindNodeLink`; register allocation; the scorer does not place them) |
| 0x408530..0x409640 | `aipath.cpp`: the A* path search over the AI nodes: the state of the search (`g_Search`, 0x680d88: the records and the open heap; its empty constructor is the initialiser 0x408530), the visited flags (0x6839b0), the extra costs of the links that decay with time (0x680da8), the path of each object (`OBJPATH`, 0x6819a8, `aipath.h`) to a node or to the node of best cover from a threat. `.bss` 0x680d88..0x6839b8. Guard 0x409620 | 12 rows: 7 identical (and the small initialiser), 4 near (`FindNodePath`, `FindCoverPath`: the end of the search loop; `CoverCost`: one exit; `PopRecord`, not placed: registers). A candidate for cl 8799 (see the facts) |
| 0x409640..0x409e00 | `aibrain.cpp`: `CAIBrain`, the brain of a soldier (OBJINFO+0x180): its task, the hurt events to its team, the save and load of all brains. The inline `_AITaskThrowGrenade` is emitted here. Guard 0x409de0. Shared structures: `ai.h` | 17 rows: 12 identical (and 1 small), 3 near (`Think`, `ThrowGrenade`, `SaveBrains`), `LoadBrains` near but not placed |
| 0x409e00..0x40d740 | `aitask.cpp`: `_AITask` and its classes (guard, guard a teammate, go to, follow, overwatch, throw a grenade) and the team tasks (`_AITeamTask`: follow the leader, attack a room, attack the rooms by themselves), their save records and the factories, the pending room (`.data` 0x61f884). Strings 0x61f870..0x61f940. Guard 0x40d720 | 76 rows: 47 identical (and 15 small), 6 near (`_AITask::Save`, `_AITaskGuard::Update`, `_AITaskFollow::Update`, `_AITeamTask::Save`; `_AITaskThrowGrenade::Update` 0x40a980 and `_AITeamTaskFollowLeader::Update` 0x40b320: the loops end with a jump back to their test, and in `Leader()` retail calls the out-of-line `vector::size`), 4 near but not placed (`ChooseTeamTask`, `CreateTask`, `CreateTeamTask`; the out-of-line `vector::size` 0x40d700 has no user of ours: our compiler inlines it), `AttackRoomPriority` under `#pragma auto_inline(off)` (identical with `_AITeamTaskAttackRoom::Priority`), the `Update` of attack a room (0x40b8f0, 2392 bytes) and attack the rooms by themselves (0x40c580, 2896 bytes) todo round 4: 0x40c9bd is the catch block (`catch (...)`) of a `try` around the state 2 of `_AITeamTaskAutoAttackRoom::Update` 0x40c580 (written, near). 0x40d700 is the out-of-line `std::vector<CAIBrain *>::size` that `CAITeam::Leader` calls in `_AITeamTaskFollowLeader::Update` 0x40b320 and `CAITeam::Arrange` 0x40dbf0; our compiler inlines it. Fifth round (u2): a pointer to the member function (`g_TeamMembersSize`) emits it and keeps it in the link: identical. |
| 0x40d740..0x40f280 | `aiteam.cpp`: `CAITeam` and the table of the 64 teams (`.bss` 0x6839b8..0x683bbc), the members and their order, the team task, the orders of the player to his team, the voice messages of a team (`TeamEvent`), the save and load of the teams; the COMDATs `std::vector<CAIBrain *>::~vector` and `insert` (0x40f020, 0x40f050). Guard 0x40f260 | 45 rows: 34 identical (and 5 small; `PlayerTeam` is a do-while behind a test of the count, with the count in a local), near or not placed: `RemoveBrain`, `PlayerTeamFollows` (register of `this`), `SaveTeams`, `LoadTeams`, `CompactTeams`, `Arrange` 0x40dbf0 (retail calls the out-of-line `vector::size` in `Leader()`), `ThrowTeamGrenade` 0x40e510 (the dividend of two `FixedDiv` in a stack slot) |
| 0x40f280..0x4114b0 | `ammodef.cpp` (its name is in its error messages): the ammunition definitions (`AMMODEF`, 0xcc bytes, `.bss` 0x683ee8; `ammodef.h`), the ammo file read in two passes by the token parser 0x4c6230 (count, then parse), the defaults from the first definition, the effects of an impact (24 kinds; `g_DefaultEffects` 0x683d68, the parsed ones 0x683be4). `.bss` 0x683bc0..0x683ef0, strings 0x61fd8c..0x6201f8. No `<string>` guard | 12 rows: 8 identical, 3 near (`LoadAmmoDefs`, `NewAmmoDef`: shrink-wrapping; `SetAmmoEffects`, not placed), the parser `ParseAmmoDef` (0x40f860, 6703 bytes) todo round 4: `ParseAmmoDef` 0x40f860 written (near, 6676 of 6703 bytes): an if chain of `_stricmp`, the inline `AmmoError` (as `PowerupError`), the tables `g_KillZoneTypes` 0x61f940, `g_ImpactKinds` 0x61f980 and `g_AmmoFlags` 0x61fa40 defined here. Pass F4: `ParseAmmoDef` converts the values of `atof` to the units of the game, and our code did not (the game then had other values for the ammunition): 16.16 fixed point (`* 65536.0`: `bullet_radius`, `bullet_mass`, `drag`, `error`, `kz_minradius`, `kz_maxradius`, `light_move`, `light_impact`), ticks of 1/62 s (`* 62.0`: `max_age`, `arm_age`, the fifth value of `light_impact`; `* 62.0f`: `climb_time`), angles of 0x10000 * 0x10000 / 360 units (`* 11930464.0f`: `boresight_maxang`, `climb_angle`), the same angles for each tick (`* 192426.84375f`: `turnrate_maxpit`, `turnrate_maxyaw`), and the integer part of a 16.16 value (`heat_det_range`, `radar_det_range`: `(int)(v * 65536.0) >> 16`). The float factors are `fmul` of a float: `(float)atof(...) * k`. |
| 0x4114b0..0x414c20 | `animmap.c` (its name is in its error messages: "animmap.c ln:78"): a C object. The table of the animation names (`g_AnimNames`, `.data` 0x6201f8, 158 entries of 0x28 bytes, then the count 0x621aa8), the name to id map `AnimId` (0x4114f0; 0x41217f is inside it), the `.adm`/`.bad` animation map files (`.bss` 0x683f04..0x683f0c). `animmap.h` | 11 of 19 rows written: 8 identical (`AnimName`, `InitAnimMaps` 0x412fc0, `AnimMapLine` 0x413560, `SetModelFns` 0x414840, `FreeAnimObj` 0x4148e0, `SetAnim` 0x414b80, `NextAnim` 0x414bd0, the bone callback), near: `AnimId` (6857 bytes; retail reloads `id` from its stack slot), `AddAnimSeq` 0x413920 and `AnimMotion` 0x414560 (registers); `LoadAnimMap` 0x413260, `LoadAnimSeq` 0x413630, 0x413090, 0x41434d, `StopAnim` 0x414640 todo; pass X3: `FreeAnimMaps` 0x413090, `LoadAnimMap` 0x413260, `StepAnim` 0x414640 (the frame of an animation state; it calls bone.cpp's end function `g_Bones.fn`, thus `g_Bones` has C linkage), `NewAnimObj` 0x414960 identical; near: `LoadAnimSeq` 0x413630 (retail jumps from the end of the search to the load; it returns `seq` without a value for an empty name: RETAIL_BUGS); the static inline helpers `NewSeq` ("ln:558"), `AllocAnimObj` ("ln:577"), `AllocAnimMap` ("ln:916"), `FindMapName`, `AnimMapOf` (with a `goto`: the search of `NewAnimObj`), `MapOfObj`; todo: 0x413a40, 0x413ca0, 0x413f30 Pass Z1: `BoneAnim` 0x413a40, `BoneAnim2` 0x413ca0 (the part matrices from the bones; the order of the sums of the position), `AnimStep` 0x413f30 (one frame of the animation of a soldier; retail inlines `AnimMotion` for the first channel, ours calls it) near; `g_AnimEvents` 0x683f04 and `g_AnimMaps` have the initialiser 0. |
| 0x414c20..0x416fb0 | `items.cpp` (the name is not known): the items of the map (people, vehicles, static things: "OITEMS", "MITEMS", "DITEMS", the `.nfo` file, the "PeopleNames"/"WPNames" strings), the one block of the object arrays (`AllocObjects`, at a random offset), the data blocks of the objects (`g_ObjInfos` 0x683f18, 1456 of 0x184 bytes), the counts of the groups (`g_Groups` 0x714430, `GROUPSTATE` in `objtype.h`), the "BMS" map headers. A C++ object: its empty initialiser is 0x414c20, guard 0x416f90. `.bss` from 0x683f10 (`g_NumObjects`) | 14 of about 30 rows written, all 14 identical (0x416880..0x416e80); 0x414c30..0x416870 and 0x416eb0 todo; pass X3: `ClearItems` 0x414c30 (the globals `g_Paths` 0x70fff0, 0x7143f0, 0x714410 (cleared with 0x1000 bytes), `g_MapHeader` 0x715698 are defined here: dcb.cpp declares it as `MAPHDR`, items.cpp as `MAPHEADER`), `StartObjects` 0x415590, `DumpItems` 0x415bc0 (the .nfo file) identical; near: `LoadMapHeader` 0x415d50 (registers; the counts of `MAPHEADER` +0xa4..+0xb0), `MissionRating` 0x416eb0 (the FPU order of two terms); todo: 0x414d20, 0x415740, 0x415f70 round 4: `InitMapItem` 0x414d20 (an item of the map file, `MAPITEM` 0xb0 bytes, packed) and `LoadMapItems` 0x415f70 (the loader of the map, with the attached items) written, both near. |
| 0x416fb0..0x4170f0 | `bonefile.cpp` ("bonefile.cpp line: 81"): `LoadBonesFile`, the bones file in one block whose offsets become pointers | 1 row: identical |
| 0x4170f0..0x418190 | `bone.cpp` ("bone.cpp ln: 178"): the matrices and points of the bones (`.bss` 0x715918..0x71592c), the animation state of a model (`ANIMSTATE`, 0x38 bytes: one animation or a blend of two) | 6 of 8 functions written: 2 identical (`FreeBones`, `InitAnimState`), 4 near (`InitBones`: one store after `pop esi`, the globals are one structure `BONES`; `SetAnimChannel`, `BlendAnim`: scheduling; `ComputeBones` 0x418060: registers); `AnimBones` 0x4171a0 and `BlendBones` 0x417450 todo Pass Z1: `AnimBones` 0x4171a0 near (the quaternion keys; retail computes the factor before the test of the key). round 4: `BlendBones` 0x417450 written (near): four loops by the flag 2 of the two animations, the inline `FindBoneKey`. |
| 0x418190..0x4194b0 | `chardefs.cpp` (ours): the character classes of `charattr.def` (`CHARATTR`, 0x7c bytes, `g_CharAttrs` 0x715b80, 14 classes; `client.h`), the attribute names (`.data` 0x622fb0), the switches that turn an attribute off (`g_AttrOff` 0x715b48), the player record of the save file, the sphere clip test of the view (`VIEW`, `client.h`), the point in a triangle test. Its initialiser 0x418190 is the empty constructor of a global | 15 rows written: 9 identical (and the initialiser), 6 near (`ClipSphere`: stack slots; `LoadCharAttrs`, `SetAttrMask`: retail repeats `and 0xff`; `CharAttrCheck`, `ReadPlayerRec`, `PointInTriangle`: registers); the view setup 0x4181a0 (1585 bytes of float code) todo |
| 0x4194b0..0x41a710 | `sight.cpp` (ours): the lines of sight and of fire (`RAY`, 0x70 bytes), the water crossing | 3 of 5 written: `RayWater` identical, `LineOfSight` and `LineOfFire` near (stack slots of the locals); the object tests 0x4194b0 and 0x419ba0 (1.7 KiB each) todo |
| 0x41a710..0x41a850 | `actor.cpp` (ours): the six initialisers (five empty constructors, the default settings of the cut scenes at 0x718178), the colour argument class (0x41a7a0), the search and the deletion of the cut scene actors | 9 rows: 8 identical, `FindActor` near (registers) |
| 0x41a850..0x41cb60 | `dcb.cpp` (ours): the six initialisers of the client globals, the handlers of the messages that make and change the objects (the DCB, 0x41b2c0), the notes of the server, the waypoints, the ping. Messages are read with `MSGREAD` (`client.h`) | all written: the six initialisers and 14 of the 31 handlers identical (with `MsgPathObjects` 0x41be50 and `MsgText` 0x41c030), 17 near: most read a message with `lea 2(p); movsx -2(p)` (MSGREAD, see the facts); `MsgObjectB` 0x41b6b0, `MsgObject` 0x41b950, `MsgObjects2` 0x41bc30 also differ in the order of some stores; `MsgStart` 0x41a9e0: retail reloads `g_Player` after each store to the array 0x96c358, thus the globals 0x96c290..0x96c4d4 are one structure (not made yet: its owner names it); near round: `MsgObjects2` 0x41bc30 identical (`MSGREADU`), `MsgNote` 0x41b630 identical pass MT: the calls of 0x4c9160 use the owner's name `LoadWeaponSlots`; near: `MsgOrder` 0x41b110 (retail loads the flag byte with movsx), `MsgSound` 0x41b580 (volatile reads; the place of one store), `MsgUnknown41b1c0` 0x41b1c0 (retail reads some fields before their increment), `MsgObjText` 0x41c590 (the inline `CopyText`). |
| 0x41cb60..0x41d6d0 | `clientutil.cpp` (ours): handlers of the messages about the player: the score list (`SCOREPLAYER`, `SCORETEAMS` 0x7c7174: the count and the teams are one structure, as retail reloads the count after each store), a soldier, the state of the player, the end of the game (`GAMEOVER` 0x71f1a8), the locks, the objects that it picks up or gives | all 8 written: 2 identical, 6 near (the message reads, MSGREAD; `MsgScores` 0x41cb60: retail adds to p after each read, our compiler folds the additions); near round: `MsgScores` 0x41cb60 identical (`MSGREADU`) pass MT: `MsgPlayerState` 0x41d140 (an `__asm nop` at the start, MSGTRACE, `if (!holder || !def) obj = 0; if (obj && ...)`) and `MsgUnlock` 0x41d600 identical; the calls of 0x43d310 and 0x43d420 use the owner's names `TakeObject` and `DropObject`; near: `MsgSoldier` 0x41ccd0 (the stack slots of the locals). |
| 0x41d6d0..0x424490 | `clientmsg.cpp` (ours): the handlers of the server messages (join answer, replay time, artillery and smoke rounds, fire missions, end of the mission and of the game, sides, names, emotes, CRC requests, the attribute mask, the server settings `SERVERINFO` 0x71e4c8) and the builders of the client messages | 76 of 80 rows written: 24 identical, the others near (most: the message read, see the facts; the `end - p` that our compiler folds; registers); the loadout 0x422380 (1088 bytes) near. 0x424352 is inside 0x4240c0 (976 bytes, the work of the client in each frame). The builders write through `PutInt`, `PutShort`, `PutChar`, `PutText` (`client.h`); `BuildText` is also inlined in `clientcmd.cpp`; near round: `MsgStats` 0x421780 identical (`MSGREADU`), `BuildText3` 0x422e00 identical pass MT: 45 -> 59 identical: `Msg4229e0` (an `__asm nop` at the end), `MsgSide`, `MsgObjSide`, `MsgObjSide2`, `MsgPingTime`, `MsgCrcRequest`, `ReadBytes`, `MsgTimeRequest` with `BuildTimeMsg`, `MsgArty` (`ARTYPOS.z2` at +0x18), `MsgEnd` (an if/else chain with the case 1), `MsgPlayers`, `AddNote` (an index loop), `Msg421ef0` (the first argument of `SetPlayer13` is an `int`), `MsgPlayerInfo`; near: `MsgDoor` (retail has a jump table for the cases 0..3), `MsgKilled` and `MsgCounter` (registers), `MsgPlayerValues` and `MsgRemoveObjects` (the `end - p` loops, see the facts), `BuildObjState` (the register of len); pass U3: `MsgCanned` 0x41d6d0 near (the canned messages STRCND01..48 and the PSP and sniper texts, 48 kinds: the names of two objects, the sounds of the flags; each case has its own text local, else VC6 merges the cases; retail inlines `ExpandAB` only up to the case 20, our compiler inlines all); 0x420231 is not a function: it is inside 0x41d6d0 (the case 37), and the same number is a flag value in `shadow.cpp`. |
| 0x424490..0x4258d0 | `clientovr.cpp` (ours): the overlay switch, the accessors of the game state that the server sends, the packets of the client (`PACKET`, 0x2000 bytes: the waiting messages `QUEUED` 0x71f4e0, their send `SendQueued` 0x4253c0, the send again `ResendPacket`, the acknowledgements `SendAcks`, the work of each frame `ClientNetFrame` 0x4255d0) | 16 of 22 rows written (0x425450 is inside `SendQueued`): 13 identical (with `ResendPacket` 0x4254f0, `SendAcks` 0x425690), `SendQueued` and `ClientNetFrame` near (registers, the order of two loads); the score list `DrawScores` 0x424490..0x424f70 and the kill list `DrawKillList` 0x424f70..0x425345 (with their interior rows) todo Pass X1: `DrawKillList` 0x424f70 written, near (the host of the shared call of the class names); `ClientNetFrame` identical. round 4: `DrawScores` 0x424490 written (near). |
| 0x4258d0..0x427100 | `client.cpp` (ours): the start (`InitClient`, it clears the client block 0x71f4b8..0x7c724c) and the end of the client, the join request (`JOININFO` 0x71f418), the waits for the server, the marks of the players, the use of a door, the server options that turn class attributes off | 21 of 25 written: 17 identical (with `DrawClientText` 0x427010, the text lines of the server) (`ClientLeave` with `SendEmptyMsg`), 5 near (`ClientConnect`: the order of two stores; `IsMarked1`/`IsMarked2`: the load of the byte; `SendUseDoor`; `PlayBells` 0x426020: registers); 0x4262d0, 0x426670 (2454 bytes, the statistics) todo Pass X1: `ClientOpenDriver` 0x425ae0 and `SendLoadout` 0x4262d0 identical. |
| 0x427100..0x427a30 | `clientcmd.cpp` (ours): the console commands of the client (`ClientCommand`: WHOIS, the unit commands and SERVER go to the server as text; CLIENTDEBUGMESSAGELIST, DIRTYUPSTREAM, BAN and UNBAN of the NovaWorld ban list `banlist.txt`; GETPLAYERLIST), two small senders. Strings 0x62471c..0x624a5c | 3 rows written: 2 identical, `ClientCommand` near (retail does not merge the tails of the `sprintf` calls of a literal text) |
| 0x427a30..0x429a40 | `neticon.cpp` (ours): the connection timer (`CNetTimer`, its initialiser and atexit destructor), the network icon (`CNetIcon`), the position CRC check, poof and teleport, the slots of the game, the position messages of the player, the state message (0x428330), the player list of the server (`PLAYERLIST`, `g_PlayerList` 0x7c72b4), the clock of the client (0x7c72b8), and from 0x428b30 the buttons and scroll bars of the command map (`BUTTON` 0x7e76c8, `SCROLLBAR` 0x7d3ae0; their globals are in later objects, thus this part can be an object of its own, not proven). `#pragma auto_inline(off)` around `BuildMsg4`, `BuildPosMsg`, `SendDeltaPos` and `LinkPlayers`: retail does not inline them, but it inlines `SendFullPos` into `SendPos` and the initialiser of the timer (thus not `/Ob1`) | 52 rows written: 38 identical (with the 2 initialisers), 14 near (`MsgCheckPos`, `MsgSlots`, `MsgTeleport`: the message reads; `SendPos`: the order of two blocks; `BuildStateMsg`, `MsgIdList`, `NewPlayerList`, `HoverButtons`, `PlaceThumb`, `AddScrollBar`: registers and scheduling; `DrawWrapped`, `DrawButtons`, `DrawScrollBars`, `ScrollClick`); near round: `MsgSlots` 0x427f80 identical (`MSGREADU`) pass MT: `MsgCheckPos` 0x427d90 identical (MSGREAD, MSGTRACE); `SetPlayer13` 0x428890 takes an `int` as its first argument (its callers `and $0x7f` the full register). Wave nw: `DrawButtons` draws the text of the buttons with `g_GameFonts[1]` (the small font, 0x95b9bc), not `[3]` (a behaviour fix; nearcheck DATA). |
| 0x429a40..0x42fa10 | `cmap.cpp` (ours): the pages of the command map (`cmap.h`: the whole `BUTTON`, `SCROLLBAR`, `CMAPPAGE`, `CMAPLINE`, the inline `NewBar`, `TextButton`, `RemoveButtons`, `FreeButton`): the list of the players, the page change (closes the old page, frees all buttons), the information on an object (player, waypoint, building, vehicle; the two last are not inlined: `#pragma auto_inline(off)`), the weapons page, the names in a text ({PLAYER}, {TEAMMATE}: compared, not replaced), the server settings of the nine game types (CMAP_SS_*: `g_YesNo[!(f & 1)]` gives `not; and`, `g_YesNo[(f & 2) == 2]` gives `and; sub; neg; sbb; inc`) | 22 functions written: 20 identical, 2 near (`ListPlayers` 0x429a40: registers; `CmapWeapons` 0x42d530: the order of two stores); todo: 0x429d90, 0x42a220, 0x42aca0, 0x42bb10, 0x42c000, 0x42c620 (the waypoint pages and the chat, 1..3.6 KB each) |
| 0x42fa10..0x42fef0 | `briefing.cpp` (ours; the boundaries of the map, not proven): the briefing page of the command map (MBBRIEF, 0x42fa10) and the switches of the map (buildings, vehicles, waypoints, people, names, grid, send to all, make permanent: the state of `g_CurButton` 0x7c72d8) and its zoom (0x96c3fc) | 11 rows written: 11 identical (the briefing page 0x42fa10 uses the inline `NewBar` of `cmap.h`: VC6 gives the parameters of each inlined copy their own slots) |
| 0x42fef0..0x4318c0 | `control.cpp` (ours): the callbacks of the buttons of the command map from 0x42fef0 (the plan of the team: its text to the server, the orders and the marks of the players, the waypoints: delete, owner, rename, send; the scroll bar positions; `cmap.h`: `BUTTON`, `RemoveButtons`), the control of the vehicles and of the fixed guns (the messages `CTRLMSG`, 6 bytes: the soldier, the vehicle, the seat and the kind; the requests of the client, 0x27, and the answers of the server, 0x47 and 0x48; the switches have the cases in the order 2, 1, 0), an array of pointers that grows (`CPtrArray`: `Clear` is a `memset` of the object, thus VC6 keeps its stores) | 28 of 34 rows written: 20 identical, 8 small, `MsgAskControl` 0x4310e0 near (registers; it is not placed); also written (P2, second pass): `UseVehicle` 0x430540 and `SendObjLinks` 0x431580 identical; `MsgObjLinks` 0x431310 near (retail keeps a short local in the upper half of a parameter slot, 16-bit stores), `UseControl` 0x430950 near (retail inlines `MsgAskControl` into each case); todo: 0x430630 (the search for the nearest control: "UseGun", "control", "sit") Pass Y2: `FindControl` 0x430630 identical (the nearest user point "sit", "control" or "UseGun" in 5 m that the soldier can see; the seat is a `char`). |
| 0x4318c0..0x433010 | `netmsg.cpp` (ours; `fileutil.cpp` in the first map): the messages of the game through the network library (`netmsg.h`): the loopback queue of the host and the queue of the replay (`NETQUEUE`, 0x2008 bytes, 0x7f0c20 and 0x7ecbf0: the two initialisers and atexit destructors; `Reset` 0x432f40, `Get` 0x432f50), the receive and send of the host and of the client with a simulated loss (a percentage: `(rand() >> 2) % 101`), the send rates of the game types and the connection types (`NETRATE` 0x625540, "MODEM".."44_736MB_T3"), the split of a command line (`SplitArgs`), the header of a queued message (`PutQueued`), the network log (`_netlog.txt`, the `_lopen`/`_lcreat`/`_hwrite` helpers), the reliable messages of a connection (`CNetClient`, 0xa7050 bytes: two lists of 0x400 `QUEUED` of 0x29c bytes; the list operations are macros, as retail reads the pointer again at each use), the dispatch of a packet to the handlers, the received files (`CFileList`, `FILEENTRY`), `PackInt`/`UnpackInt` (inline `__asm`) | 48 rows: 39 identical (with the 2 initialisers), 3 small (the 2 atexit destructors, `NetNop` 0x431940), 6 near (`HostSendTo`, `SendToHost`: retail shares one `return -1` block; `ListMissing`, `AddFile`: registers; `NETQUEUE::Get`: scheduling; `NetDispatch`: retail tests the loop at its top and jumps back) |
| 0x46acb0..0x46e1a0 | `terrain.cpp` (ours, P5): the place of the map in the world (`MapToWorld`), the points of the map (`MAPPOINT`, 0x10 bytes, 0x95d630), some update functions of the objects of the map (float, sink, doors: `DOORANIM`) | 7 written: 7 identical; todo: the other 20 rows; pass 3: `DrawGridLineX` 0x46b5c0, `DrawGridLineZ` 0x46b6d0, `DrawMapLine` 0x46b7e0, `MapGridName` 0x46c050, `FreeMapTexture` 0x46c1f0, `PlayAmbientSounds` 0x46c3d0, `TurnToTarget` 0x46c4b0, `DeathEffectUpdate` 0x46c650 identical; near: `DrawMapArea` 0x46bf60, `CraneFall` 0x46c5b0 (C++ linkage, as `objtype.cpp` calls it), `LiftUpdate` 0x46d440; pass W4: `ObjectEffects` 0x46c230 identical (the damage effects of OBJDEF+0x3a4, `DAMAGEFX`); pass Y3: near: `GullFly` 0x46d6f0 (the "sgul" move), `PrnhMove` 0x46df40 (the "prnh" boat; scheduling); pass Z3: near: `RideCarrier` 0x46cc40, `RideCarrier2` 0x46d010 (an object on its carrier; registers); pass W3: `DrawMap` 0x46acb0 (cmap.cpp's `Unknown46acb0`; the marks `MAPMARK` of 0xd06924 are not defined yet), `DrawMapMark` 0x46b9c0, `PartUpdate` 0x46c780 (a falling part of a tree), `PengMove` 0x46d950 ("peng") near |
| 0x46e1a0..0x471ef0 | `mapfile.cpp` (ours, P5): the numbers of the objects (`ObjectNumber`, `ObjectByNumber`), the sections of the saved map (the teams, the brains, the scales of the lights, the AI blocks, the weapons of the player, the doors), the definition of an object from a record (`SetObjectDef`) | 10 written: 10 identical; todo: the other 18 rows; pass 3: `SetObjectFns` 0x46e1a0 (the tables 0x63b328 and 0x63bdf8 are declared, not defined yet), `ReadAmmoSection` 0x46f0d0, `WriteAmmoSection` 0x4710c0 (a retail bug) identical; pass 4: `SaveObjectRecord` 0x46e310 (the save functions `g_SaveFns` 0x63bf78), `ReadObjectSections` 0x46fcd0 and the empty constructor 0x46fee0 (called on +0x1cc of the record; `auto_inline(off)`) identical, near: `ReadRoundsSection` 0x46ec20; pass 5: `ReadWeaponsSection` 0x46f1b0, `WriteRoundsSection` 0x470ab0 identical; pass Y3: `ReadTriggerSections` 0x46ed90, `ReadPlayerSection` 0x46fef0, `WriteTriggerSections` 0x470c70 (a retail bug), `WritePlayerSection` 0x471320 identical (the player block of 0xe48 bytes, `PLAYERSAVE`); near: `WriteObjectSections` 0x471cc0 (zero registers); pass W3: `RecordToObject` 0x46f460, `ObjectToRecord` 0x471540 identical (the old names `LoadMapFileB`, `LoadMapFileA` were wrong: they make an object from its record and the record from its object); near: `ReadSaveGame` 0x46e4a0, `WriteSaveGame` 0x470200 |
| 0x471ef0..0x472270 | `mission.cpp` (ours, P5): the saved games of a mission (`<slot><mission>N.bmx`, N 0..9: `SaveFileName`, inlined into its callers), their deletion with their pictures, the test of a file (`TestSaveFile`: the magic "701B"; retail does not inline it, `#pragma auto_inline(off)`), their count. `<string>` guard 0x472250 | 4 written: 4 identical |
| 0x472270..0x485120 | `bms.cpp` (ours, P5): the soldiers of the map: the reset of the objects, the hits, the turn to a point, the attach to a static thing ("attach"), the carried objects, the aim point of the eye (`AimTarget`), the place of a user point (`PointPlace`), the matrices of the bones in a place | 16 written: 14 identical, 2 near (`TargetPlace`, `AttachTo`: registers); todo: the two empty initialisers and about 60 rows; pass 3: `FindStaticHit` 0x4753a0 near, `UpdateObjectsLate` 0x480340, `AimPoint` 0x480820 identical (under `#pragma auto_inline(off)`: retail calls it from 0x480990), `AnimMove` 0x481090 near; pass 5: `PointInParts` 0x484fc0 (retail gives the addresses of the dead parameters x and y as outputs), `GroundTilt` 0x480090 identical; near: `PlayerTurnKeys` 0x474190 (a dead `keys & 0x20` in esi), `SoldierTarget` 0x47ff30 (store schedule), `HeightAt` 0x47fd80 (registers); pass W4: `BobView` 0x472910 (the globals themselves, no locals), `FallObject` 0x473490, `ResetSoldier` 0x4771a0 (the stores through `SOLDIER` at OBJECT+0x18c make VC6 load the yaw again), `TakeSeat` 0x47c8c0 identical; near: `DropHeight` 0x472290, `FindObjectPlane` 0x475460, `UserPointPlace` 0x4801f0 (registers); pass X3: `FindNearObjects` 0x472440 identical (the list of the objects near a soldier, `g_NearObjects` 0x962278: a `switch` on the category; the distance is an inline function of three floats); pass Y3: the save and load functions of the object types (`OBJIO`, the macros `IOREAD`, `IOWRITE`, `IOPACK`; the flag byte is kept as read with `IOTRACE`): `SgulFn4` 0x481fd0, `PrnhFn4` 0x482470, `SlgtFn4` 0x482820, `PengFn4` 0x482a90 (a retail bug) identical, `PlayerInit` 0x480eb0 identical; near: `FlagTouch` 0x472650, `BounceObject` 0x472ea0 (the macro `TURNBACK`, the inline `FixedDot`), `HitImpulse` 0x4755b0 (C++ linkage), `ObjectMatrix` 0x481100; pass Z3: `Unknown472ab0` 0x472ab0 (the update of the objects; gameloop.cpp's name), `Unknown480460` 0x480460 (the state of the player for the view; main.cpp's and waypoint.cpp's name) identical; near: `ThrownMove` 0x4730e0; pass W3: near: `StaticPartsHit` 0x474f00, `PathSpeed` 0x475a70, `FindPath` 0x476d00, `SpheresHitObject` 0x47f2e0, `PartsHit` 0x47f770, `SoldierStart` 0x4809f0 (objtype.cpp's `Org1Hit`; `AnimMove` is under `auto_inline(off)`); the hulls of the parts of a mesh: `PARTHULL`, `HULLPLANE`, the inline `RowDot22`; pass V3: near: `MoveSoldier` 0x473600, `Unknown474330` 0x474330 (the segment against the hulls of the parts: the push and the flags of the special hulls), `MoveState` 0x475f60 (aitask.cpp's name), `OrgFn4` 0x481330 and `PlyrFn4` 0x482e10 (the save and load of the soldiers; objtype.cpp's `ObjectHit`, `PlayerKill`), `BoneMatrices` 0x484150; todo: 0x47ca90 (10316 bytes); pass U1: `SoldierUpdate2` 0x477350 (the update of a soldier of the AI, "org1", 21856 bytes) written, near (the order of the blocks and the stack slots; the locals are in the blocks that use them; `Distance` gives an unsigned value: some tests of its result are unsigned; a retail bug); fifth round (u2): `PlayerSoldierUpdate` 0x47ca90 ("org2", items.cpp's and mapfile.cpp's name, C linkage) written, near (10116 of 10196 bytes); `AimTarget` 0x4808d0 is under `#pragma auto_inline(off)` (retail calls it) |
| 0x485120..0x4865a0 | `novaworld.cpp` (ours, P5): the generator of 16-bit numbers (`NWRANDOM`), the coded blocks (the bytes reversed, a key subtracted, letters 'A'..'P' for the bytes), a CRC without the final complement (table 0x63c618), the lists of names with values (`NAMELIST`, `NAMEVALUE`: the unlink is a macro), the lines and the words of a text | 13 written: 7 identical, 6 near (`NwCrc`, `HexLetters`, `NameValueFind`, `ReadTextLine`, `NameListFree`, `MsgRoundData`: registers); todo: 0x4851d0..0x485eb0, 0x485fa0 (`rdtsc`); pass 3: `NwCrc` 0x485f60 identical (the index is a local, see the facts); `ServerRoundData` 0x485b30 near; pass 5: `LoadNwConfig` 0x485520 (gt.ssc) identical; near: `NwDecode` 0x485fa0 (registers); todo: `DecodeBlock` 0x4851d0; pass W4: `BuildRoundData` 0x485a40, `BuildCarriedData` 0x485be0, `WriteObjState` 0x485cc0, `MsgObjState` 0x485db0 identical; pass Y3: `NameListFree` 0x486530 and `NwDecode` 0x485fa0 are written but not linked (their callers are not written); pass Z3: near: `DecodeBlock` 0x4851d0 (the inline budget: retail calls `NWRANDOM::Next`, `ReverseBytes` and `SubtractKey` there; its CRC table 0x63c0fc is a second copy of 0x63c618), `NwGateLogin` 0x485640 (the NovaWorld gate; `g_NwGate` 0x9ddb10 is not defined yet) |
| 0x487190..0x4884f0 | `waypoint.cpp` (ours, P5): the views of the scopes (`VIEWSTATE`, two: 0x96b618, 0x96c230; their float places start at 0 in an inline constructor), the range and the drop angle of the sight, the change of the weapon of the player, the zoom, the place of the eye | 7 written: 5 identical (the two initialisers, `PlayerAmmoPowerup`, `ClampZoom`, `EyePlace`), 2 near (`ChangeRange`: one load less; `CycleWeapon`: retail has an epilogue more); todo: the two empty initialisers 0x487190, 0x4871a0, `SelectWeapon` 0x487270 and 5 more; pass W4: `SelectWeapon` 0x487270 identical; near: `CycleCamera` 0x487f30, `CameraView` 0x4882a0 (registers, stack slots); pass X3: `AddWaypoint` 0x4873a0 near (registers: the index of the loops); pass Z3: `Unknown487650` 0x487650 near (the view of the player in each frame; clientmsg.cpp's name); pass W3: `CycleBase` 0x487a30 identical (the next base of the player: the branches `dir >= 0` first) |
| 0x4884f0..0x48b350 | `player.cpp` (ours, P5): `g_PlayerState` (`PLAYERSTATE`, `world.h`: the globals 0x96c290..0x96c4d4 as one structure), the tests of the weapon of the player (`def = w ? w->def : 0; if (!def) return 0;` gives the block order of retail), the sway, the copy of the weapons, the overlay menu, `VIEWSTATE::Move` | 18 written: 15 identical, 3 near (`PlayerCanFire`: a merged tail; `NearestBase`: stack slots; `VIEWSTATE::Move`: the frame has 12 bytes more); todo: 0x4884f0, 0x488a10, 0x4890f0 and 10 more; pass 3: `PlayerCanFire` 0x488920, `SelectWeaponId` 0x489570 identical; near: `NearestFlagBase` 0x4890f0, `DropWeapon` 0x489940; 0x488a10 is a function of 687 bytes with `_chkstk`; pass 5: `PlayerKeyEvent` 0x489b00 (a `switch` with a byte table) written; pass Y3: `DrawSightLines` 0x488e20 (the function table has a false start at 0x488e2b), `ResetWeaponSway` 0x4892f0 (a `PLACE` at WEAPONDEF+0x64; a retail bug) identical; near: `DrawWeaponView` 0x488a10, `SelectSlotWeapon` 0x489680, `TroopKeys` 0x48ad00 (block order); pass W3: `StartPlayer` 0x4884f0 near ("player_initplayer"; `g_WeaponSaves` 0x96b678); pass V3: `TroopCommand` 0x489cc0 near (the commands of the input mode "troop"; pilot.cpp's `Unknown489cc0`) Round N3: `VIEWSTATE::Move` 0x48b280 identical. |
| 0x48b350..0x48ca40 | `powerup.cpp` (P5): the definitions (`POWERUPDEF`, 0xb8 bytes), the class and the objects of the powerups, the pickup and the respawn actions, the particle of a powerup (`ShowObject`). 0x48c6b0..0x48ca40 use the powerups: they are this file's | 14 written: 9 identical, 5 near (`LoadPowerups`: a dead store that retail keeps; `PowerupUpdate`: scheduling; `PickupAction`, `RespawnAction`: retail computes the user point of the object and does not use it; `PowerupObject`: block order); todo: the parser 0x48b920 (3141 bytes); pass W3: `ParsePowerup` 0x48b920 near (the second pass; `g_PowerupDef` 0x96d0e0) |
| 0x48ca40..0x48e1c0 | `effects.cpp` (ours, P5): the table of the model functions of the object types (`MODELFNS` 0x63cf88: tag, draw, before, matrices; the table of `itemdefs.cpp` 0x63b190 is searched first), the matrices of the parts (`g_PartMatrices` 0x96dec8, the float `g_DrawMatrices` 0x96d208) of buildings, guns, doors, bones | 20 written: 18 identical, 2 near (`DrawDoor`, `DoorMatrices`: registers); todo: `DrawTree` 0x48d2b0, `DrawOrg` 0x48deb0; pass Y3: near: `DrawOrg` 0x48deb0 (it takes the level of detail; a retail bug); pass W3: `DrawTree` 0x48d2b0 near (the sway of a tree in the wind) |
| 0x48e1c0..0x490bb0 | `rounds.cpp` (ours, P5): the 512 rounds (`g_Rounds` 0x983970, OBJECTs) and their flags of use, the tracks and the marks, a random spread, the fire of a round | 5 written: 4 identical, 1 near (`FireRound`: two stack slots); todo: the five empty initialisers and 11 rows; pass 5: `RoundLoseEnergy` 0x4905f0 (an inline `EndRound`, `FixedSquare3`) identical; near: `FireSpread` 0x48e9c0 (registers), `FireCone` 0x48eb90 (the slots of a sine and a cosine, as `FireRound`); pass Y3: `RoundDamage` 0x4907e0 identical (a goto to the last `return 0`); pass Z3: near: `RoundRicochet` 0x48eed0 (registers); `g_MatLoss` 0x63d060; pass W3: near: `FireShot` 0x48e2c0 (clientmsg.cpp's and dcb.cpp's `Unknown48e2c0`), `RayWorld` 0x48f1f0, `RayModels` 0x48f6c0, `RayFaces` 0x48ff40 |
| 0x490bb0..0x494400 | `glass.cpp` (ours, P5): the move and the drag of the rounds, a new round of the ring (`NewRound`), the marks of the hits (`HOLE`, 30 at 0x9d71c8; `AddHole` is inlined into `AddPointHoles`), the tracks (`TRACK`, 128 at 0x96ed70), the hits on the own side, the event of a hit (0x50 bytes) | 12 written: 12 identical (with `TracerSound` 0x494290: script.h's `Length3` as `VecLength` in `world.h`); todo: 0x490bc0..0x491930, 0x491b00, 0x492d80, 0x492f70, 0x493670; pass 5: near: `RoundPassBy` 0x490bc0, `RoundHitGround` 0x491720, `SoldierRoundHit` 0x492d80 (registers); pass Y3: `RoundHitObject` 0x491490 identical; near: `RoundHitWater` 0x490d60 (deferred pops; a retail bug); pass Z3: near: `RoundHitThing` 0x491060 (the two inlined copies of `EndRound` are merged in ours); pass W3: near: `BlastObject` 0x492f70, `UpdateBlasts` 0x493670 (bms.cpp's `Unknown493670`; a blast is `BLAST`, 0x34 bytes, the entries of `g_Holes`); pass V3: `MoveRound` 0x491b00 near (our compiler merges two of the seven inlined copies of `EndRound`) |
| 0x494400..0x498260 | `script.cpp` (ours): the mission scripts (`script.h`). The table of the 38 conditions (`g_ScriptConds`, .data 0x63d0c8: a name of 12 characters, the function and the count of its arguments, `SCRIPTCMD`) and of the commands (`g_ScriptCmds` 0x63d3c0); each takes pointers to its arguments. The state that a save game keeps (`SCRIPTSTATE` 0x9d84c0, 0x189c bytes: the variables of the mission and of the campaign, the time at which each line became true, the random seed, the fired weapons, the blocked fire, four squad events, the time of the script), the speech of a script (a wave or a sound of the bank, with the distance and the pan of its object, `Length3`: an inline `fild`/`fsqrt`/`fistp`), the load of game.wac and of the .wac file of the mission (`ScriptInit`), the run of the compiled code (`ScriptRun`: the words 'E', 'I', 'T', the conditions and commands combined with 'A', 'O', 'X', "xxxx" ends it) at each 64th frame | 130 functions written: 121 identical, 9 near (`ScriptSpeech`, `ScriptSpeechUpdate`: the char parameters of `snd_Unknown56bba0`/`56bad0` in `nlib.h`, retail passes ints; `ScSSNRadio`, `ScSSNHP`, `ScAmmoArea`, `ScFx2Tgt`, `ScriptRun`: registers and stack slots; `ScriptInit`: the order of the stores of the token classes). Five rows of the function table are not functions (0x49485a, 0x494e45, 0x495041, 0x495243, 0x495345: inside their neighbours). Todo: the compiler `ScriptCompile` 0x496f00 (2231 bytes, with 0x4977b7), the script variables `ScriptVars` 0x497a90 (1203 bytes); Z4 pass: `ScriptVars` 0x497a90 written, near (registers); the variables that it fills (the table of their names at 0x63da48: "GameOver", "NearDist", ...) are `g_Var*`; pass U6: `ScriptCompile` 0x496f00 written, near (VC6 keeps the name in `ebx` and does not join the tails of the error texts; a retail bug after "Unknown '%s'"); `.data` after the commands: the counts 0x63da3c, 0x63da40, the names of the variables `g_ScriptVarNames` 0x63da48 (46) and their count 0x63dd28; `.bss`: `g_ScriptError` 0x9d7a98, `g_ScriptNums` 0x9d7c94 (0x200), `g_ScriptStrings` 0x9d9dac (0x1010) |
| 0x498260..0x4991e0 | `serverlog.cpp` (ours): the globals of the server with constructors (`CLINKS` 0x9e4728, the class of 0x431640 at 0x9eab08, two `CLock` 0x9eaad0 and 0x9ea7b8, the state of the server `SVRSTATUS` 0x9e4748 with an inline `Reset`, three counts 0x9e06a8; `server.h`), the time in each state of the server (`SVRSTATUS::SetState`), the punt log (`ServerLog`, `_PUNT.TXT` when 0x9ed5f4 is set: the time of `ctime` without the characters after the year, the player and two texts), the server log (`ServerLogLine`: 20 lines of 512 characters, then `_svrlog.txt` with the date and the time of each) | 8 rows written and 9 initialisers: 3 identical (`SetState`, `ServerLogLine`, `ServerClearPlayers`), 3 near (`ServerLog`: the end pointer of the time text; `ServerReset` and the initialiser 0x498320: retail stores the tick count of `Reset` before the other fields), the initialisers small; todo: the status block 0x4985a0 (1244 bytes: METPROTOCOL, BLOCK "PLAYER", LABEL, LOBBY) and the report 0x498a80 (1418 bytes), the destructor stub 0x498390; near round: `ServerReset` 0x499010 identical (`__asm nop`); pass U5: `SVRSTATUS::Reset` ends with `__asm nop` (`server.h`): the initialiser 0x498320 and the atexit destructor 0x498390 identical Pass X4: `ServerLog` 0x498410 identical: the time text (`TimeText`, `server.h`) is `if (n > 0) for (p = &buf[n - 1]; n > 0; )`: the guard keeps the `lea` of `p` after the test of the length. `server.cpp` inlines the same line of the punt log (`PuntLog`, `server.h`) into `ServerCrcCheck` 0x49b850 and `ServerAmmoCrcCheck` 0x49ba00: `serverlog.cpp` and `server.cpp` are probably one object.; Z4 pass: `PlayerStatusReport` 0x4985a0, `ServerStatusReport` 0x498a80 and `ServerStatusStart` 0x498f10 (inside the row 0x498a80 of the function table) written, near; the texts end with "\r\n"; `g_ServerNotes` 0x63dfd0 |
| 0x4991e0..0x4a3320 | `server.cpp` (ours): the keys of the session (`SVRKEYS` 0x9eaa10), a list of names with values (`NAMELIST` 0x9ed5f8), the requests of the clients on the player record (`SVRPLAYER`, 0xaf33c bytes, `server.h`: a list of the offsets of its fields is above it), the builders of the server messages (`PutInt`/`PutShort`/`PutChar`/`PutText` in `server.h`, as `client.h`'s), the send to the players through the filters `g_SendFlags` 0x9e4798 (`SEND_*`, `ServerSend` 0x49fcd0: the player, the team, the states 8 and 9, the bots, a key) and the message `g_ServerMsg` 0x9e47b0, the artillery strikes (`STRIKE`, 16 at 0x9ddcc8); W4 pass: `ServerFireObject` 0x49af80 written, near (`g_9f21c8` is not defined yet); `ServerCheckMoves` 0x4a20a0 identical (FALL, FAST, JUMP: the inline `PuntLog` three times; an unsigned test of `g_9dae08`) | 55 written: 29 identical; near: the readers of a message (`ServerJoinRequest`, `ServerSetTarget`, `ServerDataRequest`, `ServerSessionRequest`, `ServerPlayerInfoRequest`, `ServerMuteRequest`: retail keeps the dead increments of the read pointer, `add $4; add $4; mov -4(%eax)`, and our compilers (8799 and 8966) fold them), registers and scheduling (`ServerArtyRequest`, `ServerPlayerAnim`, `ServerSetChar`, `ServerPlayerEmote`, `TextBufAdd`, `ServerSpawnReset`, `ServerObjectRequest`, `ServerLinkRequest`, `BuildCoded`, `BuildTextPlace`, `BuildScores`, `BuildData`, `BuildSession`, `BuildRandom` (retail calls `GetTickCount` in both branches of the bound test), `BuildObjectRange`); todo: the large functions (0x4993f0, 0x499db0, 0x49a370, 0x49ad20, 0x49af80, 0x49ccb0, 0x49e460, 0x49e980, 0x49f1a0, 0x49f630, 0x49fcd0, 0x49ff90, 0x4a0670 and others); pass 3: `ServerObjectRequest`, `ServerLinkRequest`, `ServerPlayerTime2`, `ReaderInit` 0x4a1900, `ExplodeAt` 0x4a1f30, `UpdateTeamPoints` 0x4a2ae0, `WriteBanned` 0x4a30d0 (a retail bug) identical; near: `ServerPing` 0x4a1920, `ServerTextTo` 0x4a19c0, `ServerCheckKeys` 0x4a1f90; pass 4: `NETSTATS::Update` 0x49feb0, `NETSTATS::Add` 0x49ff50 (the network statistics of a player, SVRPLAYER+0xaee40), `BuildBlock` 0x49f990, `BuildData`, `BuildSession`, `BuildRandom` (a value that is a call is computed in both branches of the bound test: `if ((p += 4) >= end) f(); else ((int *)p)[-1] = f();`; the copy is the inline `PutData`), `BuildUpdate` 0x49e380, `BuildObjectState` 0x49de00, `BuildPlayerState` 0x49d6f0, `BuildObjectFull` 0x49dbe0, `BuildPlayerStatus` 0x49e7a0, `ServerTextTo` 0x4a19c0 (the order of the stores) identical; near: `ServerSetWeapons` 0x49bd90 (MSGREAD), `BuildObjectInfo` 0x49d8c0 (retail keeps 0 in `edx`), `BuildState` 0x49f400 (stack slots), `BuildPlayerInfo2` 0x49f630 (retail keeps a pointer to the team). The row 0x4a0000 of the function table is inside `ServerJoin` 0x49ff90; near round: `TextBufAdd` 0x49aa00, `BuildTextPlace` 0x49e260, `BuildScores` 0x49fa60 identical; pass U5: written near: `ServerPlayerTextPlace` 0x49bca0 (the message reads; `BuildTextPlace` is under `#pragma auto_inline(off)`), `ServerPacket` 0x49d500 (registers), `ServerRestart` 0x4a3180 (retail has a direct jump table for the state, ours a byte-indexed one). The row 0x49ff90 of the function table is the start of 0x49ff90..0x4a0670 (one function with the row 0x4a0000) pass W5: `ServerPingAnswer` 0x49bf30 near (the dead-increment read; `now - pingsent` in another register). pass MT: `ServerSetChar` 0x49b4f0, `ServerDataRequest` 0x49c560, `ServerSetWeapons` 0x49bd90 (MSGTRACE at the end), `ServerSessionRequest` 0x49c680 (MSGTRACE(end) in `BuildSession` stops its inline) and `ServerMuteRequest` 0x49b750 (`switch (b)`, `(m & 2) ? 0x1d : 0x1e`, the send in each branch; `BuildFlagsPlace` under `#pragma auto_inline(off)`) identical; the call of 0x43cb00 in `ExplodeAt` uses the owner's name `FireArty`; near: `ServerPlayerTextPlace` 0x49bca0 (registers of text and y), `ServerPlayerInfoRequest` 0x49c020 (MSGTRACE does not keep the increment), `ServerPlayerTextMsg` 0x49c5f0 and `ServerPacket` 0x49d500 (the `end - p` loops), `BuildCoded` 0x49e130 (the register of len). Pass X4: `ServerPickupRequest` 0x49b530 (an inline `ServerTakeObject` three times), `ServerPingTime` 0x49c2e0 (MSGTRACE after the branch that returns), `ServerBan` 0x4a1d90 and `ServerMedicRequest` 0x49c8a0 (the count in an `int` local; `BuildTextVector` under `#pragma auto_inline(off)`) identical; near: `ServerDoorRequest` 0x49be50 (retail loads the state of the door as a dword and stores `%ax`), `ServerPlayerStats` 0x49c6e0 (the increments of the reads; `NETSTATS::Add` under `#pragma auto_inline(off)`), `ServerCrcCheck` 0x49b850 (it inlines `ServerLog` 0x498410 of `serverlog.cpp`: both use the inline `PuntLog` of `server.h`; thus `serverlog.cpp` and `server.cpp` are probably one object), `BuildObjectStates` 0x49df60 (registers and stack slots), `ServerAmmoCrcCheck` 0x49ba00 (retail reads the CRC before the increment of the message pointer). Pass Y4: identical: `ServerSend` 0x49fcd0, `BuildPlayerInfo` 0x49f1a0, `BuildObject` 0x49e460 (an inline player search with an early `return 0` gives the zero register of retail), `ServerCheckPlayers` 0x4a1a50 (the null test on `pl->obj`, then a local); near: `ServerJoin` 0x49ff90 (stack slots), `ServerThrowRequest` 0x49ad20 (the order of the reads), `ServerSendLoadout` 0x49ca60, `BuildGameStats` 0x49e980 (retail loads the statistics as dwords).; Z4 pass: `ServerCheckZones` 0x4a26b0 identical; `ServerCheckGameOver` 0x4a2ba0 near (registers); pass U6: `ServerLoadoutRequest` 0x49ccb0 (message 0x30) and `ServerCommand` 0x4a0670 (WHOIS, the unit commands, BAN, UNBAN, PUNT) written, near; `ReaderInit` and `TextBufAdd` are under `#pragma auto_inline(off)` (retail calls them in `ServerCommand`); the ban list calls `NAMELIST::Save` 0x4868e0 |
| 0x4a3320..0x4ab870 | `srvgame.cpp` (ours): the effects and sounds that the server sends (`ServerEffect`), the accessors of the player of the host, the end of the lists of the server, the ban list (`banlist.txt`), the team names (`SVRTEAM`, 70 at 0x9e06b8), the kills and the statistics (0x9eaa30..), the weapons that a soldier takes, the objects that are destroyed and finished (`Destroyed` 0x4a58e0, `FinishObject` 0x4a8230: C linkage), the hits, the smoke, the player of the host; W4 pass: `MakeGameStats` 0x4a3960 (the statistics of the end of the game, also as a message in `g_ServerLock`, a `CDataBuf`) and `ServerRespawn` 0x4a95f0 (our compiler inlines `ServerReloadPlayer`; the dead locals that stop it stop it in `ServerRespawnAll` too) written, near | 33 written: 27 identical; near: `HostHealth`, `HostUnknownE4` (retail uses `ecx` for `g_Server`), `CountKill` (retail has a jump table for the cases 1..10), `PlayerKilledPlayer`, `TakeWeapon` (retail computes both indices before the stores); todo: the large functions. The inline `FindPlayerIn` is the same code as `units.cpp`'s `FindPlayer` 0x4b1650: `srvgame.cpp`, `psp.cpp` and `units.cpp` can be one object (`ServerDoor` 0x4ace00 is inlined into `units.cpp`'s 0x4afc90 too); pass 3: `HostHealth`, `HostUnknownE4`, `CountKill` (all cases of the jump table), `InitStats` 0x4a59d0, `PlayerRemovedCB` 0x4a7c70, `ReportNoStrikes` 0x4ab660, `FlagTaken` 0x4a6b20 identical; `ADDRS` is in `server.h`; pass 4: `ServerSendAcks` 0x4a4380 (its table row also holds `ReplayState2` 0x4a4440: the function table has no row for 0x4a4440, which a jump reaches), `ServerJoinCB` 0x4a7b90 (the join callback: `JOINUSER`, `JOINREQ`), `ServerSetDelay` 0x4ab750, `ServerShutdown` 0x4a4530 (a retail bug), `ServerResendPacket` 0x4a4200 (the length of the message 0x3a is a pointer difference), `ClassText` 0x4a82a0 (an `if` chain; the two "?" branches share one body) identical; near: `StatValue` 0x4a37d0 (retail puts the shared body of the cases 18 and 28 at the place of 28), `ServerSendQueued` 0x4a4030 (registers); pass U5: identical: `FindKeyValue` 0x4a6d50 (an inline `FindKey` that gives the value through a pointer argument), `CheckPcid` 0x4a6e50 (the PUBPCID of a join), `ServerSendAll` 0x4a8060, `ServerReceive` 0x4aa9e0; near: `EventPriority` 0x4a33d0, `StartStats` 0x4a51f0 (the statistics 0x9eaa30..0x9eaab4 are one structure `GAMESTATS`: retail clears them with one `memset`), `CountVehicles` 0x4a5520 (our compiler merges the equal tails of the cases), `NearestEnemy` 0x4a7d20 pass W5: `NetOpenDriver` 0x4a5350 identical (each case returns, the failed opens `return 0`, `return 1` after the switch; a local `NetAPI` declaration, because `netlib.h` and `game.h` both define `NETSTATS`). pass MT: `ServerText` 0x4a6cb0 identical (`p` and `end` set after the test of `g_IsHost`); near: `TakeWeapon` 0x4a6c00 (retail keeps `g_Objects` in `ebx` for the two indexes). Pass Y4: identical: `ObjectKilled` 0x4a5e60, `RecordShot` 0x4aa570, `ServerGameOver` 0x4a3540, `ServerInitTeam` 0x4a4670, `ServerRemovePlayer` 0x4a7900 (an inline `NETSTATS::Free`); near: `UpdateBots` 0x4a7e00 (a zero register), `ServerRespawnAll` 0x4a4e30 (it inlines psp.cpp's `GivePlayerWeapons`: one object).; Z4 pass: `PlayerKilled` 0x4a5b10 (its third argument is a float, as those of `Killed` and `ObjectKilled`) and `NetSessionLost` 0x4ab650 identical; `ServerInit` 0x4a49b0 near; pass U6: `DrawServerScreen` 0x4a8410 (the screen of the dedicated server) and `ServerFrame` 0x4aabd0 (the frame of the server) written, near; `g_9eaab4`, `g_9e0654`, `g_9e0658`, `g_9e065c` defined |
| 0x4aba70..0x4ad230 | `psp.cpp` (ours): the weapons of a player from its list of names, the texts of the web reports (`WebText`: the spaces and `?@=` become `+`, an empty text is `---`), the switches of the reports, the place of a door (`ServerDoor`, `SendDoor` in `server.h`) | 7 written: 7 identical; W4 pass: `PlacePlayer` 0x4abc50 (C linkage; the start of a soldier) and `SetPlayerTeam` 0x4ac230 (the team of a player that joins; SVRPLAYER+0x9c is `group`) written, near; pass 4: `ServerNextDoor` 0x4acd10 identical pass W5: `ServerDrown` 0x4ac980 near (retail tests 0x900 after the warning and jumps back). Pass Y4: `UpdateStrikes` 0x4acb30 identical (`FixedDiv`); `PlaceAtPathObject` 0x4aba80 near.; Z4 pass: `ServerSendUpdate` 0x4ace70 near (registers) |
| 0x4ad230..0x4afa70 | `serverstat.cpp` (ours): the players of each team in the game (`CountTeams`), the punt log (`PUNT`, 256 at 0x9e4bb8, after `g_ServerMsg`; `punt.log`) | 2 written: 1 identical; near: `WritePuntLog` (the base of the induction pointer); todo: 0x4ad230 (3636 bytes) and 8 others; pass 4: `ServerSendEvents` 0x4af590 (the events of the server at 0x9dae20, `EVENTREC`, through a `SORTLIST`; a `nop` that a jump reaches is an `__asm nop` in an `else`) identical; pass U5: `ServerCheat` 0x4af790 identical (the record `CHEATREC` of 0x5c bytes holds the CID and the CHID of the player) pass W5: `ServerTeamKill` 0x4aee40 and `ServerTeamHurt` 0x4af0d0 identical (the medics; `OBJINDEX`); `ServerSendObjects` 0x4aec00 near (registers of the copy of the length).; Z4 pass: `SetPriorities` 0x4ae850 and `ServerSendNearObjects` 0x4af220 written, near |
| 0x4afa70..0x4b3700 | `units.cpp` (ours): the flags and the doors that the server sends, the sequence numbers of a player, the search of a player (by its soldier `FindPlayer`, its number, its network id), the lists of the used and free players (`SERVER`), the units of the players (`UNIT`, `UNITNODE`, `g_Units` 0x9ed6b4; the list operations are `netmsg.h`'s macros), the texts to a player, a key or a team, the state of a player (`SetPlayerState` 0x4b1690, `SVRSTATUS` at +0xaf2bc), the time synchronization, the places of a player (`SPAWNPT`, 64 at +0xaee88) | 29 written: 25 identical; `UnitFree` is not inlined into `UnitsInit` only with `#pragma auto_inline(off)`; near: `PlayerWeapons`, `SetPlayerState` (retail has a direct jump table, ours a byte-indexed one), `ServerPlaceMsg`, `ServerMoveMsg` (the reads of a message); todo: 0x4afa70, 0x4aff40, 0x4b02b0, 0x4b0820, 0x4b09c0, 0x4b1f70, 0x4b2180, 0x4b2440, 0x4b2720, 0x4b29d0, 0x4b2c60, 0x4b34d0; pass 4: `ServerResetPlayer` 0x4b0820, `UnitNew` 0x4b1ba0 identical. The row 0x4b0000 of the function table is inside 0x4aff40; near round: `PlayerWeapons` 0x4b1380 identical; pass U5: `ServerNew` 0x4b13d0 (the function table cuts it at 0x4b141a) and `ServerCheckSpeed` 0x4b34d0 identical pass W5: `UnitDisband` 0x4b29d0 near (retail keeps the kind 8 of the texts in `bl`). pass MT: `ServerPlaceMsg` 0x4b33f0 identical (volatile reads keep the order of the reads and the stores); `ServerMoveMsg` 0x4b3430 near (registers). Pass Y4: `DrawPlayerList` 0x4afa70 identical; near: `ObjectIcon` 0x4aff40, `ListUnits` 0x4b1f70, `UnitCreate` 0x4b2180, `UnitJoin` 0x4b2440 (retail loads `b.start` before `b.cur` in the length of a TEXTBUF text).; Z4 pass: `UnitInvite` 0x4b2720 and `ServerSendIcons` 0x4b02b0 written, near; the rows 0x4aff40 and 0x4b0000 are both `ObjectIcon` (0x4aff40..0x4b02ac) |
| 0x4b3700..0x4b4380 | `cheats.cpp` (ours): the checks of the players against cheats (the CRCs of the definitions that a client sends) | `CheckCheats` 0x4b3700 identical, `CheckCrcs` near (block order); fifth round (u4): `UpdateServerMI` 0x4b40b0 identical (the values MI1..MI3 of the quality of the server; 0x9e0664..0x9e06a3 is one structure `MIVALUES g_MI`: a store to an entry makes VC6 read the index again) |
| 0x433010..0x435e60 | `airweapons.cpp` (ours): the loadout of the player's helicopter that the settings permit (the server's 0x9f22b0.. or the player's bytes 0x71e4f0: retail loads them as an aligned array, thus `unsigned char g_AirCfg[8]`), the default loadouts, the view of the player's helicopter (a `HELI *` local is needed: through it VC6 keeps the stores in source order), the matrix and the eye of a helicopter, the cockpit gauges (0xb5bb8c..), the weapon selection (WPN_*; an uninitialised weapon for the slots 2 and 4, which cannot occur) | 11 functions written, all identical; todo: 0x433300 and 0x4338c0 (the update of a helicopter), 0x434170, 0x434830, the key handler 0x435120 (2.4 KB), 0x435a70. The .bss that it uses lies between that of `helicopter.cpp` (0x7f2c90, 0x7f2d20..0x7f2d28): the two files can be one object Pass Y2: `HeliInit` 0x435a70 near (retail sets its zero register before the first store); the .data 0x625870..0x62590c is this file's: the values of c4ctrl.cfg (`g_Coma*`, `g_RotorSpin*`, `g_RotorLoops`), 16 entries of `g_BayWeapons` (14 and 15: the air strike and the flare), `g_BayWeaponGun` 0x625904 (the entry 16, read as one `int`), `g_NumBayWeapons` 0x625908 (17). round 4: `HeliKey` 0x435120 written (near): one `switch` of the commands (C linkage; itemdefs.cpp calls it as `Unknown435120`). |
| 0x435e60..0x43b560 | `helicopter.cpp` (ours): the helicopters of the player (`vehicle.h`: `HELI` is the part of OBJECT from +0x18c: the flags, the rounds of the gun, the 14 bays), the kills of an object, the weapon bays and the loadout lines (BAY_L1..BAY_R3, the weapon names), the wings, the ranges of the sensors, the crash, the scramble of a block with a key (0x43b400, the multiplier 0x625d30) | 0x43ac90..0x43b560 written (16 rows): 8 identical, 8 near (with `Scramble`) (`ClearKills`, `ClearBays`, `StopHeli`: registers; `FreeBay`, `FindBayWeapon`: retail sign-extends the flags byte, ours zero-extends; `SetWings`: one load order; `RearmHeli`: retail does not fold the test of the inlined `ToggleWings`); `Scramble` 0x43b400: the loops); todo: 0x435e60..0x43ac90 (the flight model) ; written in the flight model range (P2, second pass): `LoadHeliControls` 0x4364d0 and `HeliAimPoint` 0x43a960 identical, `HeliAim` 0x436d80, `Approach` 0x4380c0, `HeliNextTarget` 0x43aa70 near; pass X3: `HeliFireBay` 0x4368a0 (the place and the target of the shot are one local block), `HeliFireFlare` 0x436c20, `ModelPointPos` 0x437020 identical; near: `HeliFire` 0x436aa0 (registers), `HeliWeaponOf` 0x436dd0 (the stack slots of its 13 counts) Pass Y2: `ControlLine` 0x435e60 identical (c4ctrl.cfg: the two constants of a unit are two `fmul` only as `1.0 / k * (x * u)`; `x * u / k` folds them), `HeliGunPlace` 0x4364f0 near (registers), `MoveHeliParts` 0x437d30 near (the gear, the bay doors and the rotor; one read-modify-write); the values of c4ctrl.cfg are .data of `airweapons.cpp` (0x625870..0x6258e4); todo: 0x437100, 0x438150. Fifth round (u4): `FlyHeli` 0x438150 written (near; C linkage; airweapons.cpp calls it as `Unknown438150`): the flight of the player's helicopter. `HELI` gets the fields +0x0c..+0x24 (the throttle, the clearance over the ground, the aim target, the tail rotor). Retail calls `Approach` 0x4380c0: `#pragma auto_inline(off)` (the inline budget). The view yaw and the temporary value of `Approach` are one local (it stays in the slot of the parameter). Round N8: `StopHeli` identical (a pointer local for the copy of the place). Wave nw: in `FlyHeli` the cases 15, 14, 13 of the throttle switch are in this order (retail emits case 15 first; the jump table is the same). |
| 0x43b560..0x43c000 | `rotor.cpp` (ours; it is the camera that follows a vehicle): four empty initialisers and a zeroed vector (0x7f2e18), the state of the camera (0x7f2d98..0x7f2e14: mode, object, place, smoothed position and speed, angle, distance) | 4 functions and 5 initialisers written: `ClearCamera` and `SetVehicleCamera` 0x43bec0 identical, `FollowCamera` 0x43bd80 near (v in memory), `UpdateCamera` 0x43b5e0 near (one byte long: a float in memory and three scratch registers). Wave 6: the camera state 0x7f2dd0 is one structure (`CAMERA`, read through `g_CamMode` until the other files can change); the globals have zero initialisers for retail's order in the .bss |
| 0x43c000..0x43d6a0 | `savegame.cpp` (ours): two empty initialisers (0x43c000, 0x43c010), the water test, the objects by their identifier (`FindObjectById`, `IsObject`), the save and the load of a single player game (`SaveGame`, `LoadGame`, `RequestLoad`: the texts STROVER_* and STROVR_* of "Overlays", the overlay colour 0x625d34 that changes with each text, the counts of the saves at 0x9eaaac as two 8-bit fields), the soldier of a player (`CreateSoldier`), the copy of a template into a free object (`CopyToObjects`, `CopyToObjectsB`, `SpawnObject`), the artillery strike (`FireArty`), the sound of a hit on a part, the groups (`ChangeGroup`, `SetGroupSide`, `KillGroup`, `GroupInArea`, `GroupCarries`), the areas that the player must stay in (`AREA` 0x70dde8, `PlayerOutOfArea` is not inlined: `#pragma auto_inline(off)`), the marks of the replay (`REPLAYMARK`, 0x28 bytes: 0x7f2e50, 0x7f5a50 and the marks with a time 0x7f8330), the take and the drop of a carried object | 36 rows: 33 identical (4 of them small), 3 near (`CreateSoldier` 0x43c560: retail pops the arguments of the three `CharItem` calls once, after `FindObjDef`; `FireArty` 0x43cb00, `DropObject` 0x43d420: registers) |
| 0x4b4380..0x4bd200 | `gameloop.cpp` (ours): one object from the XCU entry 0x4b4380 to the `<string>` guard 0x4bd1e0. The session description (`SESSION`, 0xb0 bytes, `g_Session` 0x9fb150: random keys, an id, the names), the frame of the game (`GameLoop`, the menu "Game Loop" at `.data` 0x63fc40: a name, five handlers, "no menu"), the end of a game, the texts of the string tables (`GameText`, `MenuText`: "&" in a debug mode; their static texts prove the extent of the file), the fonts, the text boxes, the triggered texts, the loading and reload screens, the render of a face of the environment map, the respawn menu, the bars, the screenshots (TGA and PCX), the load of a mission. Shared structures: `game.h` | 43 functions written: 34 identical (and the guard), 9 near (`EndGame`: block order; `GameLoop`, `DrawRespawnMenu`, `Screenshot`: registers; `DrawTextBox`, `DrawTextBox2`: the copies of the arguments; `WriteServerInfo`: the inline string copy; `FindNameId`), 1 small (0x4b4960); todo: the loading screen 0x4b5cf0, 0x4b7110, 0x4b7a90, 0x4b8550 (PCX), 0x4b8910 (TGA), 0x4b8ba0 (the load screen), the mission load 0x4b9460 (12988 bytes), 0x4bc7b0, 0x4bced0; pass 5: `InitGlassStates` 0x4bced0 near (registers) Pass W5: `DrawRespawnOverlay` 0x4b7a90 and `SetObjectNames` 0x4bc7b0 near (VC6 stops the inlining of `MenuText` in the last case of `SetObjectNames`, as retail); todo: 0x4b5cf0, 0x4b7110 (the frame of the render), 0x4b9460. |
| 0x4bd200..0x4bd560 | `sortlist.cpp` (ours): a list of entries of four ints (`SORTLIST`, `game.h`) and its two Shell sorts (the gaps 1, 4, 13, ...) | 6 functions: 6 identical |
| 0x4bd560..0x4bf500 | `dbf.cpp` (ours): the sounds of a mission: the sound banks, the dialog file (`.dbf`), the table of the sound names (`.data` 0x6403d8, 0x24 bytes each), the listener and its velocity, the 511 dialog channels (0x9fbb10, 0x2c bytes), the dialogs by number (`dlg%03i`), the 32 sounds with a timeout (0xa01ee4), the 128 delayed sounds (0xa012e4: the time that the sound takes to come to the listener), the radio queue of the player (`RADIOQUEUE` 0x96c73c: its fields must be one structure, as they alias), the sounds at a position with their pan and the test of a blocked line. `FreeMissionSounds` is not inlined into its callers (`#pragma auto_inline(off)`, as in `aitask.cpp`) | 34 written: 30 identical (and the empty initialiser), 2 near (`LoadMissionSounds`: scheduling; `PlaySoundAt`: registers); todo: `PlayDialog` 0x4bda00, 0x4bdbf0, 0x4be950, 0x4bea30 (floating point), 0x4beca0..0x4bf4a0; pass 3: the menu stack (`MENUSTACK` 0xa02320: the records and the top are one structure), `TakeA03390` 0x4bf3c0, `ScreenGoto` 0x4bf3d0, `ScreenBack` 0x4bf4a0 identical, `SetGameMenu` 0x4bf120 near (the push of the saved registers); pass 4: `FixInterp` 0x4be950 (a 16.16 line between two points, `game.h`) identical; pass 5: `Doppler` 0x4bea30 identical (`(x / 62.0) * (1.0 / 65535.0)` keeps the two `fmul`); pass W4: `MenuBack` 0x4bf260 near (the loops); `MENUSTACK` starts at 0xa02258 with the pointers of the records; pass G2: the .bss 0x9fb900..0xa033c0 is defined here; `MENUSTACK` is 0x1138 bytes (an int at 0xa03388, then the top at 0xa0338c) in `menustack.h` Pass W5: `UpdateDialogSounds` 0x4bdbf0 near (the six loudest dialog channels play; its .bss: `g_AmbCands` 0x9fb440, `g_AmbPlay` 0x9fb840, `g_SoundIds` 0x9fbae0). |
| 0x4bf500..0x4c2780 | `score.cpp` (ours): the score of the game from the server (`CSCORE`, 0x12c bytes, `g_Score` 0xa033c8: its constructor and destructor clear it), the statistics of a player (`PLAYERSTATS`, 0x98 bytes: 27 events), the score file (`SCORETEAM`, 0x14c bytes for each of the nine game types: the fields of a line and 29 values), a reader of text lines | 20 written: 17 identical (and the initialiser and the destructor stub), 3 near (`PLAYERSTATS::Event`: merged tails; `ReadLine`: registers; `CSCORE::Read`: the order of the increments); todo: 0x4bf8d0, 0x4bfe20, the score file parser 0x4c00d0/0x4c14a0, 0x4c2250, 0x4c2550; pass W4: `CSCORE::Build` 0x4c2550 identical (retail bug: count + 1 pairs) Pass W5: `SCORETEAM::Load` 0x4bf8d0, `LoadScoreFile` 0x4c00d0 (the defaults of the nine game types; VC6 stops the inlining of `AddScoreField` and `ScoreTeam` in CTF, as retail) and `ScoreEvent` 0x4c14a0 near. |
| 0x4c2780..0x4c54c0 | `scan.cpp` (ours; `errlog.cpp` in the first map, but its strings are `tokfile.cpp`'s): the empty initialiser 0x4c2780, the search for targets around an object (`SCAN`, 0x30 bytes, `game.h`: the eye, the object, the flags of the object lists and of the three ranges and angles, the kind of rank; at most 128 hits, sorted), the rank of a target by kind (`RankTarget`), the bearing and angle test (`TestTarget`), the lines through the objects (`HITRAY` 0x70 and `HITRAY2` 0x84 bytes, `game.h`), the lines of sight with the terrain test (`Visible`, `VisibleParts`, `VisibleParts2`) | 14 functions written: 6 identical (`ScanTarget`, `TestTarget`, `RayHit0`, `RayHit2`, `RayHitObject`, the initialiser), 8 near (`ScanTargets`, `RankTarget`, `PickUnused`, `RayHit`, `Visible`, `VisibleParts`, `VisibleParts2`: registers and block order; `RayEnd`: retail computes `(int)sqrt(d)` two times); todo: the ray tests of the objects 0x4c42d0 (2350 bytes) and 0x4c4c00 (2240 bytes) |
| 0x4c54c0..0x4c5e90 | `links.cpp` (ours): `CLINKS` (`game.h`, 0x20 bytes): two lists that grow, of `LINK` (0x0c bytes: two keys and a value) and `LINK2` (0x14 bytes); the constructor and the destructor (both through the inline `Reset`), `Free`, the two resizes, `Add` (with the inline `Find`) | 6 written: 6 identical; todo: 0x4c5890 (1536 bytes: for each `LINK2`, it sends messages 4 through 0x49f920/0x49fcd0); pass G2: the .bss 0x9ed624..0x9f22a4 (the state and the settings of the game) is defined here Pass W5: `CLINKS::Update` 0x4c5890 (the captures of the flag zones) near; it uses inline members of `CLINKS` (`game.h`). |
| 0x4c5e90..0x4c6620 | `tokfile.cpp` (ours): the test of a file name extension (`HasExtension`), the error log (`Error`, `_errlog.txt`), `SetExtension`, the CRC-32 of a block (table 0x641e90), `HexValue`, the tokenizer (`Tokenize`: 30 tokens, `TOKENS` in `tokfile.h` is now 0x7c bytes), the parsers of the token files (`ParseFile`: a coded file starts with "SCR\1": the bytes in the other order, then XOR a key that changes with each byte, in inline `__asm`; `ParseTextFile`) | 10 written: 4 identical, 6 near (`Crc32`, `Crc32More`: a second mask; `HexValue`; `ParseFile`: the loop enters by a jump to its test; `ParseTextFile`: one structure copy more; `Tokenize`: registers); pass 3: `Crc32` 0x4c6010, `Crc32More` 0x4c6050 identical |
| 0x4c6620..0x4c7bf0 | `sysinfo.cpp` (ours): the decoder of the coded files (`Decode`, the inline `__asm` of `tokfile.cpp`'s `ParseFile` as a function), the hexadecimal numbers of the map file, the free memory and page file (`GlobalMemoryStatus`), the two passes of the parser of the map file of the program (`MAPSYMBOL`, 0x110 bytes, `game.h`: the name, the address, the size to the last `ret`), a quicksort of keys with a second array (`SortRange`, its tail call is a jump), the `$A`..`$Z` substitution, `IsDebuggerPresent`, the text of a GUID, the test of the video card of the last video test (`VIDEOCARD`, 0x128 bytes, `game.h`). The character tests are the inline single-thread forms of `<ctype.h>` (`__mb_cur_max`, `_pctype`) | 13 written: 10 identical, 3 near (`HexNumber`, `MapSymbolLine`, `SortRange`: registers and stack slots); round g1: `MapSymbolLine` 0x4c6fa0 identical (its body is an inline function); todo: the processor report 0x4c6620 (1948 bytes, `cpuid`), the crash dump 0x4c7190; pass 3: `SysTicks` 0x4c7b20 (`jmp GetTickCount`) Pass W5: `GetSysInfo` 0x4c6620 (cpuid) and `MakeMapDump` 0x4c7190 near; `Tokenize` is declared with its hidden result pointer (`TOKENS *Tokenize(TOKENS *out, char *line)`): retail has one copy of the result less than a call by value gives. |
| 0x4c7bf0..0x4c8b70 | `vidtest.cpp` (ours): the video test: the report of the chosen card (`VideoReport`: the texts of the "Vidtest" section; the results of a card are `VIDEOCAPS` at `VIDEOCARD`+0xa4, `game.h`: the code keeps a pointer to them) | 2 written: 2 identical (with the dialog procedure `VideoTestDlgProc` 0x4c7e50: the recommended card has DirectX 8 and two texture stages; the chosen card is `VIDEOSEL` 0xa341d0, `game.h`: its name and driver must be one structure, else VC6 moves a store; the buttons 0x44d..0x456 are a `case` range); todo: the resolution test 0x4c8210 (2388 bytes: 640x480 to 1280x1024 in 32 and 16 bits, the flags at 0xa34214, `_VIDTEST.TXT`) Pass W5: `VideoResTest` 0x4c8210 near. |
| 0x4c8b70..0x4cd9a0 | `weapon.cpp` (ours; `wpnslots.cpp` and `weapon.cpp` of the first map are one object: `SetWeapon` 0x4c8b80 inlines `DropAngle` 0x4cd8f0, 0x4c90e0 inlines `WeaponDef` 0x4cab90, and the .data 0x642558..0x642750 that both halves use is one block before the literals of both): the empty initialiser 0x4c8b70; the weapons that an object carries (`WEAPON`, 0x60 bytes, 250 for each object: ten slots of 25; `WEAPONSAVE`), their start (`SetWeapon`) and their frame (`UpdateWeapon`: the delay, the change to the next action), the actions that the code asks for through `WEAPON.next` (2 fire, 4 reload, 5, 7 holster, 8 unholster), the readiness test, the clear, the save and the load of the 250 weapons; the tables of .data (the modes and their default handlers `g_WeaponModes`, the flag names of weapon.def, the soldier classes as masks 0x642620 and as indexes, the ammunition classes `CLASS_*`); the weapon definitions (`WEAPONDEF`, 0x338 bytes, `weapon.h`; `g_WeaponDefs` 0xa05360: 60 of them, a free entry has an empty `name` at +0x1e3), the load of `weapon.def` through the token parser (the parser state `WEAPONPARSE` 0xa11518: its fields must be one structure, as they alias), the errors ("weapon.def: %s in item ... with param ..."), the end of a definition (its anim object, the default actions `<name>_<mode>` of the nine modes and their handlers from the table 0x64255c, the frames of the animations), the powerup item `<name>-pwrup` (item ids from 9900, `wpnslots.cpp`'s .data 0x642558), the user points and sound sets, the textures and their blend, the ammunition of the satchels, claymores and kill zones, the aim angles for the ranges (`DropAngle`: the drop of a round in its flight), the ammunition of an object by class (`g_Ammo` 0x96c2b0, the class 1, `CLASS_MANA`, is the short at OBJECT+0xe4; `g_MaxAmmo` 0xa11494; in a network game the server's record of the player, +0x6800) and by slot (`g_SlotAmmo` 0x96c328), the clips. `#pragma auto_inline(off)` around the functions that retail calls and does not inline | 71 written: 56 identical, 15 near (`AddWeapon` and `LoadWeaponSlots` 0x4c9160: the address of the weapon of a slot is not folded into the load; `GiveWeapon` 0x4c90e0: a reload of a parameter; `MakeWeaponPowerup`, `AmmoCount`, `UseRound`, `UseAmmo`, `TakeAmmo`, `AddAmmo`, `SetAmmo`: registers; `MakeDropTables`: one store order; `ShotEffects` 0x4c95c0: stack slots; `FireAction` 0x4c98f0: retail loads `weapondef` again; `ReloadAction` 0x4c9d70: the order of an addition; `WeaponActionEnd` 0x4ca4e0: retail pushes the arguments once for two calls). The action handlers of the nine modes (0x4c96e0..0x4ca230) and their steps (0x4ca330..0x4ca570: the animation by `SetAnim` 0x414b80 of `animmap.c`, the sound set, the fade, the particle with its end function 0x4c98d0); the list of the weapons of an object (`WPNSLOT`, 0x28 bytes: a flag, the name, the definition); the keywords of weapon.def name the fields of `WEAPONDEF` (`statid` +0x08, `clipsize` +0x0c, `startrounds` +0x10, `classrounds` +0x14 for the four soldier classes, `round_type` +0x24, `special_hold`, `attack_anim`, `run_anim`, `error_up`, `error_hip` +0x40..+0x50); the 0x1c8 field of `WEAPONDEF` is `actions[3]`, the recoil action: `DefaultAction`'s heat adds its `delaystart` and `delay` (as bytes). Todo: the parser `ParseWeapon` 0x4cb040 (5682 bytes) Near round (P7-P10): `UseAmmo` and `TakeAmmo` identical (they return the rest of the rounds).; pass 5: `AddWeapon` 0x4c8ff0 identical (it tests `slots[i].def`, then takes `&slots[i]`) |
| 0x4cd9a0..0x4cf140 | `wingman.cpp` (ours): the wingman menu of the player: the state 0xa11628 (an object with an empty destructor), the 22 texts of the section "hud" (`wm_title`..`wm_f2fire_at_will`, 0xa11648), the place of the menu (wingpos.def: `WINGMANMENU x y`), the open and the close of the menu, the test for wingmen (`TeamSize` of the player's team); its `<string>` guard 0x4cf120 ends it | 7 written: 6 identical (and the guard), 1 near (the initialiser 0x4cd9a0: retail keeps a dead store); todo: 0x4cdbc0 (3995 bytes, the draw of the menu?), 0x4cebf0 (the keys of the menu: the orders through aiteam.cpp's formation and fire functions); pass 3: the initialiser 0x4cd9a0 identical (a `memset` constructor) Pass W5: `DrawWingmanMenu` 0x4cdbc0 (`__forceinline` line helpers) and `WingmanMenuKey` 0x4cebf0 near. |
| 0x4cf140..0x4d2200 | `projectile.cpp` (ours; the `wingmenu.cpp` row of the first map, which is not a menu): the functions of the object types of the projectiles (the tables 0x61f4b0 of `objtype.cpp` and 0x63b2xx, 0x63bf18): the flares of the aircraft and of the ground ("aflr", "gflr"; `g_FlareSide` 0x6431f8 is its only `.data`), the grenades ("nade"), the rockets ("rock"), the satchel charges ("schl") and the claymores ("clym"); `RoundUpdate` 0x4d2020 (the flight of a flare and of the rounds in flight: `rounds.cpp` calls it `Unknown4d2020`); the satchels and claymores of an owner go off (`FireCharges` 0x4d1eb0). No `.bss` and no literal: it can be one object with `arty.cpp` | 11 written: 9 identical, 2 near (`AflrInit`: registers; `RoundUpdate`: retail adds and shifts in registers); todo: 0x4cf2c0, 0x4cfa80, 0x4d0290, 0x4d0440, 0x4d0710, 0x4d0f70, 0x4d1320, 0x4d1580; pass W4: `SchlUpdate` 0x4d0290 identical (an inline `SatchelBlast`) Pass W5: the functions of mapfile.cpp's `g_MapObjFns`: `NadeMove` 0x4cf2c0, `RockMove` 0x4cfa80, `ClymMove` 0x4d0710, `SchlMove` 0x4d1580 near; `HITRAY2` has the ammunition at +0x28, min at +0x2c, max at +0x38. |
| 0x4d2200..0x4d4e00 | `arty.cpp` (ours; the boundaries of the map, not proven): the artillery ("ARTYRND"; `ARTYSTATE` at OBJECT+0x18c), the missiles ("rokt", "stng", "hlfr", "arty"), the flight of a round (`FlightVelocity`, `TurnRound`; `LocalBearing` 0x4d3330, which `scan.cpp` calls), its search for a target (`SCAN g_RoundScan` 0xa116a8), the emplaced weapons ("ewep": `EWEP` at OBJECT+0x18c, 0x88 bytes, its `WEAPON` at +0x18 = OBJECT+0x1a4; "CAMERA", "USEGUN"; the enter and the leave of a gunner, the nearest free gun, the draw, the update), the place of the eye of a vehicle weapon (`VehicleEye` 0x4d3f30), the ammunition of a vehicle (OBJECT+0x190). `EwepAttach` 0x4d4a60 inlines `BeforeEwep` 0x4d4550: one object | 21 written: 17 identical, 4 near (`EwepEnter`, `EwepLeave`: registers, shrink-wrapping; `VehicleEye`: ours merges two copies of a block; `EwepUpdate`: scheduling); todo: 0x4d22f0, 0x4d2a70, 0x4d30d0, 0x4d35c0, 0x4d3ac0, 0x4d4590, 0x4d4a60, 0x4d4cd0 (`DrawLndm`); pass 4: `ArtyUpdate` 0x4d30d0 near (the stack slots of two locals); pass W4: its end is 0x4d4cd0 (`DrawLndm` is `landmine.cpp`'s, not proven) Pass W5: `StngUpdate` 0x4d22f0 identical (the matrix in a block shares the stack with the send buffer), `HlfrUpdate` 0x4d2a70 (the stages at 0x643200) and `EwepPlace` 0x4d3ac0 near; `FindRoundTarget` is not inlined (`#pragma auto_inline(off)`). |
| 0x4d4e00..0x4d5ea0 | `landmine.cpp` (ours; the `marker.cpp` row of the first map): the land mines ("lndm": the user points "smlmarked", "small", "lrgmarked", "large" of the model, 14 mines at most; `MINEFIELD` at OBJECT+0x18c), the save and load of the armed mines (`OBJIO`), the clearing of a field, a satchel charge in an area (`SatchelInArea`, `g_Areas`) | 4 written: 2 identical (`ClearMineField`, `SatchelInArea`), 2 near (`LndmFn4`: the place of the default of the switch; `LndmFn2`: scheduling); `LndmInit` 0x4d4e00 identical; todo: 0x4d5030, 0x4d5670, 0x4d57f0, 0x4d5ce0 Near round (P7-P10): `LndmFn2` and `LndmFn4` identical.; pass W4: `DrawLndm` 0x4d4cd0 identical; it is put here for its subject (the mines, `MINEFIELD`), thus the file starts at 0x4d4cd0 (not proven) Pass W5: `LndmUpdate` 0x4d5030 near; 0x4d57f0 is put in menuctrl.cpp (it draws a menu model). |
| 0x4d5ea0..0x4d6700 | `menuctrl.cpp` (ours): the models of the menus (`MENUMODEL`, 0x504 bytes, the list 0xa116dc that 0x4d57f0.. also uses: the object can start there), their release, the mouse handler that starts their animations again | 4 written: 4 identical; todo: 0x4d5ea0 (the parser of a description: "LIGHT=", "INITIAL=", "LOOP="); pass 4: the object starts at 0x4d5670 or before (the frame of a menu model uses `MENUMODEL`): `MenuModelFrame` 0x4d5670 (the control registers of the model, `MENUCTRL`; its tests of the kind are a `switch`), `LoadMenuModel` 0x4d5ce0 (a `memset` of the position in the loop) identical Pass W5: `DrawMenuModel` 0x4d57f0 (D3DX vectors for the camera) and `ParseMenuModel` 0x4d5ea0 near; all functions written. |
| 0x4d6700..0x4d7590 | `credits.cpp` (ours): the empty initializer 0x4d6700, the video of the menus (an interface at 0xa116f0), the game that the menus start ("initbms" 0x4d6da0, `g_a11728`), the credits (nlist.kda, `CREDITLINE`, `CREDITS g_Credits` 0xa11730, "credits_init", "credits_render", "credits_back") | all 14 written: 11 identical (`credits_Draw` 0x4d71c0 among them), 3 near (`PlayBink` 0x4d6750: the loop head; `VideoUpdate` 0x4d69e0, `credits_Load` 0x4d6ee0: registers); the video state `VIDEOSTATE` (0xa116e8, 0x3c bytes) and the Bink video (`bink.h`) |
| 0x4d7590..0x4dbc10 | `menus.cpp` (ours, P8): the start and the end of the menus (`menus_Init`, `menus_Load`: dfvmenus.mnu, the sound function, the table of the callbacks `g_MenuCallbacks` 0x644510 (`BUTTONCB`, 228 entries: their names are the names of our functions), the texts of game.bin (`GetText`: "??name??" if there is none); the options (`OPTIONS`, 0x538 bytes, `g_Options` 0xa341b8, `menu.h`: the names are those of the keys of dfv.cfg; `SaveOptions`, `ResetOptions`, `LoadOptions`, `CheckOptions`, `ParseOptions`/`ParseOptions2`: an if chain of `_stricmp` on the key; "avail_" weapons by `_strnicmp`); the players (`PLAYER`, 0x655c bytes, five in dfvplr.sav after a header "FPBC" "0133" (`PLAYERHDR`); their key maps are merged with the key map of the game when they are loaded, `MergeKeys`) | 16 written: 15 identical; near: `InitPlayer` 0x4da1d0 (the inlined `CopyString` loops address the destination differently); todo: 0x4da7a0 (the statistics of the player after a game), 0x4daf30 |
| 0x4dbc10..0x4df180 | `mnumain.cpp` (ours, P8): the menu "MainMenu" of the game loop (`menus_Start` 0x4dbce0: the text buffers of the screens; `menus_Pump`, `menus_End`), the resolutions of the options, the main screens (change_screen, menus_Back, menus_accept, the license), the saved games (`SAVEGAME`, 0x730 bytes, `g_Saves` 0xa3f688, *.bmx newest first), `RunProcess` (update.exe), the multiplayer host and join buttons. `#pragma auto_inline(off)` around `SetGameOptions` 0x4dcbd0 and `change_screen` 0x4dc2c0: retail calls them where our compiler inlines them (but `initEULA` inlines `menus_Back`) | 54 written: 52 identical (5 of them are too small for exematch; `joingame_slct` 0x4de930); near: `SortSaves` 0x4dca20 (registers), `mpgame_scroll` 0x4decb0 (the pointer of the list: retail keeps the address of the field, ours the entry); `g_ResAvail` has 11 entries (`SetResolutions` clears 44 bytes); todo: the host game options 0x4dd1b0, 0x4dd830, 0x4ddd60..0x4de530 (0x4de010 reads a saved multiplayer state), 0x4dea80, 0x4dedb0; U2 pass: `Unknown4de010` (reads autores.bin: the saved games, the options, the pilot; `fpos_t pos = 15`), `mp_joingame` 0x4de140 identical; near: `searchgames` 0x4de340 (retail keeps the result of the connection in ebx, also as its zero register), `inithostgame` 0x4dea80 (as `mpgame_scroll`: the pointer of the list) Pass W2: `hostgame_weapavail` 0x4dedb0 (the mode is a separate local, not set for another PARAM2: a retail bug), `starthosting` 0x4ddd60 identical; near: `hostgame_OptionTab` 0x4dd830 (the tab in ecx), `pumpmpgamesearch` 0x4de530 (the start of the loop of the buttons). Round N3: `hostgame_OptionTab` 0x4dd830 identical. |
| 0x4df180..0x4e1a90 | `mnusingle.cpp` (ours, P8): the last options of the multiplayer host (difficulty, NovaWorld login, skins, internet speed), the lists of the missions, the instant actions and the campaigns (the entries of `g_Saves` with the flags 1, 2; `Unknown4e1020` fills the ten buttons of a list), the briefing, the loadout of a mission, the slots of the saved games (`SlotLabel`: the time of the game in frames of 1/62 s), `CampaignsOpen` (the pilot CS_SUPERFUZZY opens all of them). `#pragma auto_inline(off)` around `SlotLabel`, `Unknown4e1020` and `Unknown4e1180`, as in `mnumain.cpp` | 36 written: 35 identical (`SetCampaign_chooser` 0x4dff00, `newgame_Start` 0x4e0370); near: `Unknown4e1180` 0x4e1180 (registers); todo: 0x4df180, 0x4df630, `SetMission` 0x4dfca0, `MissionHover` 0x4e0010, 0x4e05f0, 0x4e08d0, `initSP` 0x4e1220, `initLoadGameSP` 0x4e1570; U2 pass: `initLoadGameSP` 0x4e1570 identical; near: `Unknown4df630` (the names of the weapons of the host in the list; registers) Pass W2: `SetMission` 0x4dfca0 identical (`SAVECAMPAIGN`: the campaign at SAVEGAME+0x104); near: `MissionHover` 0x4e0010 (esi/edi in the search loop), `ParseMisList` 0x4e05f0 (MisList.txt; the pushes of ebx and esi). round 4: `ListCampaignMissions` 0x4e08d0 written (near; was `Unknown4e08d0`). |
| 0x4e1a60..0x4e28d0 | `mnucursor.cpp` (ours, P8): the in-game browser of the menus (IBrowse through the stubs 0x56f19c..0x56f1e4): its callbacks (the cursors HAND, IBAR, HOURGLASS), the picture of the browser in its button (`browse_UpdateImage`: `GImage_CreateFrames` under the mutex of the menus), its keys (`browse_Key`: the high byte of the key is the character) and its mouse handler (the position scaled to the picture), its end; the sensitivity of the mouse (`MSense_*`, `SMSense_*`: PLAYER+0x23f8, +0x2430) | 13 written: 13 identical (2 are too small for exematch; `browse_ReadPage` 0x4e20a0 reads startup.htm, else a "Fatal Error" page); todo: 0x4e1b90, 0x4e1e50, `initibrowse` 0x4e21f0 Pass W2: `browse_ParseLogin` 0x4e1e50 identical (the NovaWorld login of the address: NK=, CK= coded with a key text; NI=, NP=, BK=). Pass Z1: `initibrowse` 0x4e21f0 identical (a screen item; `size` in an inner block takes the slot of the parameter). |
| 0x4e28d0..0x4e7210 | `keyremap.cpp` (ours, P8): the controls of the menus: the remap of the keys (todo), the volumes (`*Vol_slider`, `*Volup`; `RotorVol_slider` shows 0xff - the position), the options of the mouse, the joystick and the flight (`mouseonoff`, `joystickonoff`, `flipmouse`, `flipjoystick`, `wdmsound`: six or two channels, it restarts DirectSound), the altitude lock, the slip control, the cyclic limit and the rotor damage, the intro and the credits, the gamma (`Gamma_slider`: 0.5..2.0) and the details of the video (`CB_*`: the limits are `g_Options` +0x13c) | 69 written: 63 identical (also `flight_control`, the joystick buttons, `difficulty`, `PlayMovie` 0x4e6890 (inlined into `play_bink_now`), `menus_SetVideo` 0x4e6b10, the video buttons, `SetGameKeys` 0x4e29c0, `remap_Mouse`, `initkeyremap`, `CompareKeys`, `ParseKeyLine` (a line of the key files), `JoyButtonFree`, `MouseFree`, `KeyFree`); `Gamma_slider` 0x4e6e40, `flightctrl_set` 0x4e5710 and `JoyButtonFree` 0x4e4940 are identical but not scored: the function table cuts them (0x4e6e6f; 0x4e5741, 0x4e574f; 0x4e4957, 0x4e495f); near: `select_control` 0x4e28d0 (the pop of the argument of `string_Find`), `remap_SetKey4` 0x4e3270 and `remap_SetButton` 0x4e32f0 (a pointer to the binding), `mix_fantail` 0x4e6220 (the order of two stores), `CB_Resolution` 0x4e6c20 (registers; a retail bug); todo: `pumpctrlremap` 0x4e2a40, 0x4e34e0, 0x4e37e0, 0x4e39e0, 0x4e3e40, 0x4e43d0, `Key_default` 0x4e45c0..0x4e47b0, `Input_remap` 0x4e4a70, `init_controls` 0x4e52b0; U2 pass: `Unknown4e37e0` (the texts of the lines of the remap, `REMAPLINE` 0x12c bytes at 0xa790f0), `WriteKeyList` 0x4e43d0 (keylist.key: 0x5c27ee is `fprintf`, not `fputs`), `Key_default` 0x4e47b0 identical; near: `Unknown4e34e0` (the lines of the remap: the bias of the pointer), `LoadKeyDefs` 0x4e45c0 (def_keys.bin; registers) Pass Z1: `Unknown4e39e0` 0x4e39e0, `Unknown4e3e40` 0x4e3e40 (the buttons of the list; `REMAPLINE.sel`, the selection of the columns), `init_controls` 0x4e52b0 identical; `Input_remap` 0x4e4a70 near (retail tests the button before it pushes the registers). round 4: `pumpctrlremap` 0x4e2a40 written (near), the inline `RemapJoy`; `pumpctrlremap` is `void`: retail sets no result, and as `int` with no `return` at the end VC6 drops the epilogue, so the end falls into the loop of `sel[2]` and the game hangs when a remap starts (fixed: our error, not a retail bug); `#pragma auto_inline(off)` around `remap_SetKey4`, `remap_SetButton`, `JoyButtonFree` and `MouseFree`. |
| 0x4e7210..0x4e7e00 | `mnustats.cpp` (ours, P8): the screen of the players: the copy of the players while it is open (`g_SavedPlayers` 0xa877e0), the character and the face, autoreload, autocry, the texts of the statistics of the pilots (`STATTEXT`, tPilotsStat%d), a time as text (TIME_DAYS..TIME_SECONDS), autores.bin | 12 written: 10 identical; near: `FormatTime` 0x4e7210 (registers); todo: 0x4e7400, `change_player` 0x4e7920 Pass W2: `change_player` 0x4e7920 identical; near: `Unknown4e7400` 0x4e7400 (the base of the induction pointer; `MISSIONREC`, 128 at PLAYER+0xd4). Round N3: `Unknown4e7400` 0x4e7400 identical. |
| 0x4e7e00..0x4ea570 | `mnupost.cpp` (ours, P8): the connection of a multiplayer game (0x4e8e90: TCP/IP, broadcast, modem, serial), the screen before the game (PreMenu: `initPreGame`, `pumpPreGame`, the passwords), the music of the menus (MENUMUS.SBF; `menus_StopSound` is not inlined: `#pragma auto_inline(off)`), the sound of the menus, the weapons dialog (grenades, character), the draw and pump of the menus | 17 written: 16 identical (3 are small); near: `initPreGame` 0x4e9040 (retail tests the constant name of the title again); todo: 0x4e7e00, 0x4e7fb0, 0x4e8720, 0x4e8a60, 0x4e9340, `wd_accept` 0x4e99f0, 0x4ea2a0; U2 pass: `wd_primary_wep_change` 0x4ea2a0 (also the callbacks wd_secondary_wep_change and wd_accessory_wep_change; `WDLIST`, three at 0xaa7f8c) identical Pass W2: `menus_PostStart` 0x4e7e00 identical (the second handler of the menu at .data 0x648a98; `menus_Unknown4e92a0` is not inlined: `#pragma auto_inline(off)`). Pass Z1: `StartHost` 0x4e8720 identical; `menus_PostPump` 0x4e7fb0 (the handler at .data 0x648b54) and `JoinGame` 0x4e8a60 near (the tail merges of the status blocks). |
| 0x4ea570..0x4eb490 | `boxes.cpp` (ours, P9): the box images of the menus and of the HUD (`BOXIMAGE`, 0x178 bytes, eight at 0xaa82e0, `render1.h`): a new image, the search by name, the release of their textures and materials; an empty initialiser (0x4ea570) | 4 written: 4 identical; todo: 0x4ea6e0, `DrawBox` 0x4ead00, 0x4eb310 (floating point) Pass U3: `DrawBoxQuad` 0x4eb310 near (the copies of the values through a second register). Pass V6: `LoadBoxImage` 0x4ea6e0 (the three TGA files of a box image; `BOXCELL`, 12 parts of a 4 by 4 grid; a retail bug) and `DrawBox` 0x4ead00 near; `DrawBoxQuad` is not inlined (`#pragma auto_inline(off)`). `gameloop.cpp` declares `DrawBox` with an `int` image. |
| 0x4eb490..0x4ebea0 | `wake.cpp` (ours, P9): the splashes on the water (`SPLASH`, 0x18 bytes, 128 at 0xb19868: a static member of its class, thus its destructor at exit has a guard bit), the wakes (`WAKE`, 100 at 0xaa8eb0), their vertex and index buffers (`GVertexBuffer` 0xaa9828, `GIndexBuffer` 0xaa9810, two Direct3D buffers), their textures (wake5.tga, wakegrad.tga); the release and the restore of the device objects of the whole renderer (0x4eb560, 0x4eb5e0) | 19 written: 17 identical (the seven initialisers, `SPLASH`'s constructor), `LoadWakeTextures` near (the target of a jump), `UpdateSplashes` near (induction pointers); todo: `CreateWakeBuffers` 0x4eb790, `SPLASH::Draw` 0x4eb960 Pass U3: `CreateWakeBuffers` 0x4eb790 near (the stack slot of the conversion of the ring). Round N8: `LoadWakeTextures` and `SPLASH::Draw` identical. |
| 0x4ebea0..0x4ed580 | `dxt.cpp` (ours, P9): two empty initialisers, the pictures in memory (`PICTURE`, 0x30 bytes, and `IMAGEFILE`, 0x2c bytes: init, free, allocate, load a whole file), the light of a shot (`MuzzleLight` 0x4ec330: `action.cpp` and `weapon.cpp` call it `ShakeCamera`) | 14 written: 13 identical (with `SetPictureInfo` 0x4ec7c0, `SetImageInfo` 0x4ec8d0, `LoadDxtPicture` 0x4ecc90), near: `PartPointPlace` 0x4ebec0 (registers of the loop); todo: 0x4ebfe0, 0x4ec190, the PCX loader 0x4ec9e0 and `LoadTGA` 0x4ecd70, `LoadPicture` 0x4ed1c0 Pass W3: `PartPointMatrix` 0x4ebfe0 identical (the matrix of a user point: its z axis is the direction of the point; 0x4fd850 is `ModelPartMatrices`, as `PartMatrices` is 0x48ca40). `LoadPcxPicture` 0x4ec9e0 near (retail keeps pic in edi and the zero in esi; the palette of a PCX picture is `PICTURE::pal` +0x2c). Pass Y6: `SaveImage` 0x4ec4a0 near (a retail bug: the planes of an odd width; `polytrn2.cpp` declares it `void`, thus it is declared in `dxt.cpp` only), `LoadPicture` 0x4ed1c0 near (the byte of the `memset`); todo: `LoadTGA` 0x4ecd70. Pass Z6: `LoadTGA` 0x4ecd70 near (the address of the colour indices: retail adds (n + p) + 2 * n). |
| 0x4ed580..0x4f3140 | `cinema.cpp` (ours, P9; one object with the `epilog.cpp` row of the first map: `LoadCinema` 0x4f06a0 and `CEditFade::Update` 0x4f1da0 both inline `SetCinemaColors` 0x4f0ba0, and the .bss and the literals are one block; 0x4ef9e1, 0x4efd52 and 0x4f010a are inside the script player 0x4ef9b0): the cut scenes: the actors (`CActor`, `render1.h`: 11 virtual functions, the list `g_Actors` 0xb5a478 sorted by time, `g_NumActors` 0xb5ba74), their classes (vtables 0x611978..0x611acc: `CChapterMarker`, `CEditFade`, `CLetterbox`, `CImageFade`, `CCineEdit`, `CTeletype`, `CTextFade`; Load, Start, Update, Draw, End, Free, Save as text), the fonts of the scripts (`CINEFONT`, 16 at 0x648fe8), the update and the time of a scene, the cameras (`CINECAMERA` 0xb5b910), the letterbox, the render target, the loading screen and the "LOCALE" text | 53 written: 45 identical (pass 4: `CEditFade::Draw` 0x4f1ea0, the constructor of `CCameraMove` 0x4f15f0: the camera moves, vtable 0x611a70, type 10, its `Update` 0x4f19a0 is todo; 0x4ef930 is a scalar deleting destructor of `CActor` that `ShowCinemaImage` and 0x4ef500 call); near: `UpdateActors` (two zero registers), `SetLetterbox` (stack copies), `ShowCinemaImage` (retail calls ~CActor), the constructors of `CTextFade` and `CTeletype` (push order), `CTextFade::Load`, `CTeletype::Draw`, `CCineEdit::Draw` (float products); todo: the seven empty initialisers, the script parser 0x4ed9d0 (5416 bytes) and player 0x4ef9b0, 0x4ef1e0, 0x4ef390, 0x4ef500, `RenderCinema` 0x4f0970, 0x4f0bf0, 0x4f15f0, 0x4f19a0, `CTextFade::Draw` 0x4f2620, the epilogue 0x4f2b20, 0x4f2cd0 Near round (P7-P10): `CCineEdit::Draw` 0x4f2960 identical (parentheses around the float products). Pass U3: `Unknown4f0bf0` 0x4f0bf0 identical (the extra cameras, the target of the second camera, the ocean; `g_Camera` is `extern "C"`); near: `RenderCinema` 0x4f0970 (the pop of the arguments of the clear), `DrawCinemaOver` 0x4ef1e0 (the block of the fade is after the return in retail; `DrawActors` is not inlined: `#pragma auto_inline(off)`); 0x4ef930 is `CActor`'s scalar deleting destructor (its caller 0x4ef500 is todo). Pass W3: `StartEpilogue` 0x4f2b20 near (as `ShowCinemaImage`: retail calls ~CActor; `CEditFade` has an inline constructor and `Type` 0x4eef10). Pass Y6: `PlayCinema` 0x4ed780 near (it is inlined into `StartMissionEnd` 0x4ef500, near: the deletes of the actors; 0x4ef930 is not emitted), `CCameraMove::Place` 0x4f16f0 (the camera specs `CAMSPEC` at +0x24, +0x60) and `CCameraMove::Update` 0x4f19a0 near; `SetLetterbox` and `ShowCinemaImage` are not inlined (`#pragma auto_inline(off)`); `g_CinemaName` is 0x100 bytes. 0x4ef9e1, 0x4efd52 and 0x4f010a are not functions (inside 0x4ef9b0). Pass Z6: `UpdateEpilogue` 0x4f2cd0 near (esi and edi swapped): the stages of the end of a mission; it constructs `CTextFade` through 0x4f2440, thus the constructor is in the link; `CImageFade` takes a source and a colour, `CTextFade` has a second (inline) constructor with a text and float coordinates; `g_EpilogFade` 0xb5b878, `g_EpilogSlots` 0xb5abc8. Pass W6: `Unknown4ef9b0` 0x4ef9b0 near (the stages of the end of a mission; C++ linkage; retail has unwind states for its `new` expressions because there the constructor of `CActor` comes after it); the `Type` functions of the actors (0x4eef00, 0x4eef10, 0x4eef20, 0x4ef9a0, 0x4f2100) are inline in their classes; `CCineEdit` has an inline constructor. 0x4ef930 (the scalar deleting destructor of `CActor`) is not emitted: our `StartMissionEnd` inlines it. Pass U7: the script parser `CinemaToken` 0x4ed9d0 near (C++ linkage; the tail merges keep other copies; its four static locals have an empty destructor: the atexit functions 0x4eef30..0x4eef60; END of MOVEOBJECT returns 1, a retail bug); the constructor of `CActor` comes after `CinemaToken` and `Unknown4ef9b0` (unwind states, as in retail); the inline function `ClearCinema` (the delete loop) makes `StartEpilogue` identical; `SetCinemaColors` stores `g_CinemaColor` (0xb5b050) first, which removes the contradiction of the linked score. Open: `ShowCinemaImage` still inlines ~CActor (73 bytes more, the score places it at 0x43b400), `StartMissionEnd` inlines the scalar deleting destructors that retail calls (0x4ef930 of `CActor`, 0x4f07c0 of `GFont`), thus 0x4ef930 is not emitted; retail's `StartMissionEnd` has an EH frame (C++ linkage). |
| 0x4f3140..0x4f37f0 | `lod.cpp` (ours, P9): the far terrain (`CLod`, 0x6c bytes, `g_Lod` 0xb5ba88: its constructor, its buffers and textures), the names of the 70 control registers of the models (`g_CtrlRegs`, .data 0x64a598, 0x20 bytes each; `FindCtrlReg`) | 12 written: 12 identical (with `ClearCtrlRegs` 0x4f37c0: a retail bug); the names of the registers are now `g_CtrlRegNames`, their values `g_CtrlRegs` 0xb5baf4 (the name of `action.cpp`); todo: `CLod::Fill` 0x4f3300, `CLod::Draw` 0x4f34f0 Pass Y6: `CLod::Draw` 0x4f34f0 identical (the world matrix through an inline function with float parameters; `SKYINFO::cloudtime` +0x260). |
| 0x4f37f0..0x4f43e0 | `hull.cpp` (ours, P9): the hull types (`HULLTYPE`, .data 0x64ae78, 0x50 bytes each: not defined yet, it holds addresses), the sounds that objects play again and again (`HULLSOUND`, 128 at 0xb5bf00: `Clear` is a `memset` of `this`), the hulls (0xb4 bytes, 128 at 0xb5c908) ; the update of the hulls (`UpdateHullSounds` is not inlined: `#pragma auto_inline(off)`), a random value in a range | 15 written: 14 identical (pass 4: `ModelPoint` 0x4f42f0), `ResetHulls` near (the zero of `g_NextHull`); todo: `HullUpdate` 0x4f3fb0 Near round (P7-P10): `ResetHulls` identical (the zero store before the `memset`). Pass Y6: `HullUpdate` 0x4f3fb0 near (the order of the first stores; a retail bug: the ground at (x, x)). |
| 0x4f43e0..0x4f6150 | `sky.cpp` (ours, P9): the settings of the sky (`SKYINFO`, 0xacc bytes, `g_Sky` 0xb63320: copied in and out as one structure), the colour fades (`COLORFADE`) | 8 written: 6 identical (pass 4: `LoadSky` 0x4f4580, `ResetSkyColors` 0x4f4ff0, `ApplySkyFog` 0x4f5450; `SKYINFO` has the ten `COLORFADE`s at +0x60), near: `InitColorFade`, `StartColorFade` 0x4f54c0 (registers), `WaterCross`; todo: 0x4f43e0, the parser `ParseSky` 0x4f4690, 0x4f50c0, 0x4f5570 (MMX `__asm`), 0x4f56e0 Near round (P7-P10): `InitColorFade` and `StartColorFade` identical (red, green, blue, then alpha). Pass U3: `UpdateColorFade` 0x4f5570 near (registers; its end is `__asm` MMX). Pass W3: `Unknown4f50c0` 0x4f50c0 identical (the fades start, the values of the sky go to their targets, 255 frames of `Unknown4f56e0`; the name is that of `tiles.cpp`'s call): VC6 inlines seven of its ten `InitColorFade` calls only when `InitColorFade` reads the bytes of the colour with casts (`((unsigned char *)&c)[2]`); with the union VC6 inlines six. `InitColorFade` is identical in both forms. Pass V6: `ParseSky` 0x4f4690 identical (the two early returns before the `else if` chain give retail's separate epilogues; a retail bug: "timeofday") and `Unknown4f56e0` 0x4f56e0 identical (the frame of the sky: the random tables, the quake, the lightning flashes and the fog blend in `__asm` MMX; `UpdateSky` is a better name: `tiles.cpp` and this file call it). New globals 0xb62f0c, 0xb62f18, 0xb63df0, 0xb63df4; `g_SkyLoadArg` is the `PARSEFN` of the caller. |
| 0x4f6150..0x4f75e0 | `grm.cpp` (ours, P9): the models (`GRMMODEL`, 64 at 0xb6a230) and the models of the objects (`GRMINST`, 256 at 0xb63e10): both static members of their classes (guarded destructors at exit), the render targets of the shadows, the fonts of the game (`GAMEFONT`, `game.h`'s `FONT`: load, free, draw, text sizes; `DrawFontText` is not inlined into `DrawTextAt`: `#pragma auto_inline(off)`) | 42 written: 35 identical (pass 4: `GRMINST::Unknown4f6260` 0x4f6260 (the eyes), `LoadModel` 0x4f66d0, `NewModelInst` 0x4f67e0), near: `GRMINST`'s constructor, `DrawFontTextA`, `DrawFontText2A`, `DrawFontText3A`, `CountLines`, `Unknown4f6860` 0x4f6860 (the sort of the models: ecx/edx); todo: 0x4f63a0, 0x4f7120, 0x4f7360 Near round (P7-P10): `GRMINST`'s constructor 0x4f6230 identical (the order of the stores). Pass Z6: `DrawWrappedText` 0x4f7360 near (registers): the text of `Unknown4f7120` with a `GFont` and indents; it calls the `GFont` method 0x5aea60 (`glib.h`: `Unknown5aea60`, P13). |
| 0x4f75e0..0x4f8500 | `eyes.cpp` (ours, P9): the meshes of the GRM models (`GRMMESH`, 0x380 bytes): the constructor, the arrays that grow by 16 (faces, points, parts), the release of the textures and of the arrays | 8 written: 8 identical (with `GRMMESH::LoadTextures` 0x4f79e0) Pass Z6: `GRMMESH::ParseLine` 0x4f7be0 near (retail returns at a null token list before it pushes edi); `g_Gesture` 0xb79e20; a retail bug. |
| 0x4f8500..0x4f8ec0 | `rendutil.cpp` (ours, P9) | 11 written: 9 identical (with `GRMMESH::Tokens` 0x4f80a0: `Tokenize` as a method, `ret 8`; `Load` 0x4f82f0; `FindParts` 0x4f8610; pass 4: `FaceUV` 0x4f86c0); near: `LoadText` 0x4f81a0 (the loop jumps to its test), `CollectNames` 0x4f8500 (registers); todo: 0x4f8820 Pass V6: `GRMMESH::DrawEyes` 0x4f8820 near (the eyes into their render target; `GRMPOINT` is a triangle of three faces). |
| 0x4f8ec0..0x4f9f30 | `gsys.cpp` (ours, P9): the six empty initialisers and a float with a dynamic initialiser (0x4f8f10), the stack of the states of the model renderer (`GSTATE`, 0x5c bytes; `g_GState` 0x64b4f4), the render targets, the device caps with features off, the clip rectangle, the environment cubes, the direction of the sun (`SunDir` 0x4f9ed0 is inlined into `SunDirF` 0x4f9e50, which comes before it) | 25 written: 24 identical, `SaveGClip` near (scheduling) Near round (P7-P10): `DarkenScreen` 0x4f9980 identical. Pass W3: `InitGSys` 0x4f90c0 near (retail keeps 1 in ebx, 0 in esi; the default state `g_GStateDefault` 0xbea7a8; 0xb7fe60..0xb80718 is cleared as one block: it holds mdtcache.cpp's 0xb7fefc and `g_ShaderBones`, thus they are one structure); todo: 0x4f9790, 0x4f9b00 (they call the `GEnvCube` method 0x5b6230, P13: not declared yet). Pass Y6: `CreateEnvCubes` 0x4f94d0, `Unknown4f9790`, `RenderCubeMap` 0x4f9b00 identical (`GCUBELIGHT`, 8 lights on the stack; the size of a cube by an `if` chain whose last `else` is the size of its caller; `SunDirF` stores `-d.y / 65536`); `g_Unknown64b4f8` = 3 and `g_Unknown64b4fc` = 2 (.data). |
| 0x4f9f30..0x4fcbd0 | `texcache.cpp` (ours, P9): the render states, the viewport of the 3D view, the fog (`SetGameFog`), the flicker colour, a colour from three floats, the matrices of the vertex shader | 18 written: 15 identical (pass 4: `LoadBrightTexture` 0x4fa1b0, `LoadAlphaTexture` 0x4fa500), near: `CtrlValue`, `CtrlValueNow`, `LoadColorTexture` 0x4fa360 (the sum loop); todo: `LoadTexture` 0x4f9f30, `LoadTexture2` 0x4fa6a0, 0x4faa50, 0x4fadf0, 0x4fb510, 0x4fb880, 0x4fba40, 0x4fbcc0, 0x4fbed0, 0x4fc4a0 Pass U3: `FlickerColorAt` 0x4fc170 identical (`FLICKER`, `render1.h`; the row 0x4fc17f is inside it; a retail bug: the alpha is not set). Pass W3: `LoadTexture` 0x4f9f30 near (the sum loops: retail counts down from (n + 1) / 2; its +0x24 is `GTexture::m_24`, the sum of every second byte). Pass Y6: `ShadowTexMatrices` 0x4fb510 (the permuter), `SetTopShadowView` 0x4fba40 and `Unknown4fb880` identical: the projection matrix at function scope keeps a slot of its own. Pass Z6: `LoadTexture2` 0x4fa6a0 (the alpha from a PCX picture, `g_GrayTable` 0xb79ef8) and `LoadBumpTexture` 0x4faa50 near. A sum loop of the form `for (j = 0; j < n; j += 2) { sum += *p; p += 2; }` gives retail's count down from (n + 1) / 2. Pass W6: `LoadBumpAlphaTexture` 0x4fadf0 and `SetSceneLights` 0x4fc4a0 near; `SCENELIGHTS g_SceneLights` 0xb80a10 (0x60 bytes, copied in as one block: 0xb80a10, 0xb80a14 and 0xb80a6c are its fields). |
| 0x4fcbd0..0x5009c0 | `mdtcache.cpp` (ours, P9): an empty initialiser, setters, the two switches of the model draw (0x64b504, 0x64b508) and the two draws (the wire frame with 0xbea810) Round G2: `Unknown4fedc0` 0x4fedc0 closer (the far value of the fog in a local `zf`; only the x87 schedule of the last difference is left). | 12 written: 12 identical (pass 4: `Unknown4ffd60` 0x4ffd60, `ShaderSkinPart` 0x4ffdf0 (it inlines a copy of `SunDir`/`SunDirF`), `SkinPart` 0x4fff70; the row 0x500000 is inside 0x4fff70); todo: 0x4fcbf0 and on Pass U3: `SetEmissive` 0x4fcd10, `SetMaterialColors` 0x4fcdd0 (`D3DXCOLOR` temporaries), `Unknown4fd330` 0x4fd330 (the row 0x4fd3da is inside it), `QueueDraw` 0x4fe6e0 (the queue `g_Draws` 0xb80a70) identical; near: `Unknown4fcbf0` 0x4fcbf0 (the stack slots of two inductions), `SetVertexBlend` 0x4ffbe0 (registers). Pass Y6: `Unknown500750` 0x500750 identical (the rigid meshes: `MDTRIGID` at `MDTMESH`+0x54). Pass Z6: `Unknown4fedc0` 0x4fedc0 near (the schedule of some pushes): the vertex and pixel shader constants (sun, eye, fog). Pass W6: `SetStageLight` 0x4fcec0, `SetMaterialStage` 0x4fd460 (`rstream2.cpp` calls it `Unknown4fd460`) and the draw of the queued meshes 0x4fe810 near. The stages of a material index two tables of separate globals: the colours at 0xb807c0 (`g_GSysColor0`, ...) and the alphas at 0xb79ffc. Pass V6: `Unknown500050` 0x500050 near (the skinned meshes: vertex shader with lights, software, hardware blend; `MDTSTREAM` has the buffers, the shader +0x30 and the vertices +0x34). Todo: `AnimateParts` 0x4fd850, 0x4ff0c0. Pass U7: `AnimateParts` 0x4fd850 near (154 bytes less: x87 temporaries; the animations `MDTANIM` at `MDTMESH`+0x58, the bone matrices +0x5c, the pivots at `MDTPART`+0x1c; flags 1, 2, 4 (8), 0x10, 0x20, 0x100, 0x200) and the part draw `Unknown4ff0c0` 0x4ff0c0 near (21 bytes less: registers; `MDTGPRIM` 0x28 bytes, the queue through `QueueDraw`). |
| 0x5009c0..0x506730 | `hud.cpp` (ours, P9): four empty initialisers, the HUD on and off, its reset (the items of the HUD by game type: a bit of their masks), its images and font, its mode, a texture of the HUD | 21 written: 16 identical (pass 4: `ParseHudPicture` 0x500a00, `ResetHud` 0x500f90 (the hit sides are `unsigned short[4]`), `LoadHudTexture` 0x502be0, `WaypointName` 0x503de0, `DrawMsText` 0x5040d0), near: `LoadHudTex`, `InitMfdVerts`, `DrawAmmoText` 0x503c80 (registers), `DrawWaypointDist` 0x503f10 (one lea); todo: 0x500bd0, 0x501020, `DrawHudLine` 0x501840, 0x501a60, 0x501d60, 0x501fc0, 0x502840, `DrawHudQuad` 0x502a60, 0x502d60, 0x503230, 0x503400, 0x5035f0, 0x503880, 0x504230 Pass W3: `DrawScopeText` 0x501d60 identical (the texts of the scope: distance, zero, magnification); `DrawHudQuad` 0x502a60 near (the stack slots of the four points; `HUDVERT` is in `hud.h`). Pass Y6: `DrawHudArrow` 0x501a60 identical (`aitask.cpp` calls it `DrawLine`); near: `DrawHudLine` 0x501840 (the slots of two floats), `DrawHudQuadAt` 0x502840, `DrawCompassRose` 0x503400, `DrawHitSectors` 0x5035f0 (x87 order). 0x500bd0 clears 0xbf0058..0xbf0284 with one `memset`: the globals of `hud.cpp` and `hudmisc.cpp` in that range are one structure. Pass Z6: `HudProject` 0x502d60 near: retail loads the four side planes of the view as immediates. An argument of an inline `__asm` function is an immediate only when it is the address of a whole global; `g_Camera + 0x7c` goes through a stack slot. Thus the planes (0x7159ac..0x7159ec) are a global of their own in retail, not a part of `g_Camera` (render.cpp, P10). Pass W6: `InitHud` 0x500bd0, `LoadHudTextures` 0x501020, `DrawTargetMarks` 0x503880 near; the HUD textures 0xbf6b54..0xbf6c5c are `HUDTEX` (12 bytes each), their names 0xbf6d0c..0xbf6dcd. Pass V6: `Unknown501fc0` 0x501fc0 near (the HUD of a frame; its caller 0x4b7110 is not written, so the link leaves it out; then `ShowCinemaImage` 0x4f0d70 is scored as todo). Pass U8: the parser `ParseHudPos` 0x504230 (hudpos.def) identical. It is two `else if` chains of `_stricmp`: the four HUDSPINMAP* keys, then all the other keys; the return value is always 0. `basealphavalue` and `highalphavalue` are `atof() * 0.01 * 255` (the constant 2.5500000000000003), `alphafadetime` is `atof() * 62`. The places of the items that no function reads yet are new globals of hud.cpp (0xbf6988..0xbf6c88: `g_TargetCamBox`, `g_Ldo[6]`, `g_StatePlateX/Y`, ...). |
| 0x506730..0x50b970 | `hudmisc.cpp` (ours, P9): two empty initialisers, the lines and triangles of the HUD, the values and items of the HUD, the targets of the HUD (`HUDTARGET`, 64 at 0xbeab48: a retail bug, `docs/RETAIL_BUGS.md`) | 28 written: 23 identical (pass 4: `DrawCircle` 0x506d50, `DrawObjectCircle` 0x506e30, `DrawViewBox` 0x5091e0 and its point copy 0x5092b0, `DrawGridRef` 0x5092d0, `DrawChargeBar` 0x50a190, `DrawAmmoIcons` 0x50a350, `UpdateHudHits` 0x50a9d0 (a retail bug), `DrawTeamText` 0x50ab20, `DrawFadeLines` 0x50ace0, `DrawTakeOver` 0x50b5c0), near: `FlagColor` 0x506c20 (two equal tails), `DrawMapObject` 0x507480 (setne), `DrawHealthBar` 0x50a010 (stack slots), `DrawHelpKey` 0x50a510 (a register), `DrawWeaponIcon` 0x50a8e0 (reassociation); todo: 0x5067d0, `DrawObjMark` 0x506f00, `DrawHudBox` 0x507650, 0x5079c0, 0x507d00, 0x508ae0, 0x5093e0, 0x50a600, 0x50b050, `DrawProgressBar` 0x50b390, 0x50b780 Pass W3: `DrawFrameBox` 0x50b780 identical (`alpha` is an `unsigned char`; the select of the material is in both branches of an `if`). Pass Y6: `DrawProgressBar` 0x50b390 identical; `DrawStanceIcon` 0x50a600 near (two colour blocks out of line). Pass Z6: `DrawHudRectBox` 0x507650 (the ring of 12 sectors; a static local of a class with an empty destructor: the atexit function 0x5079b0 is only `ret`; a retail bug) and `DrawUserPointLabels` 0x50b050 near (only the stack slots); `g_NumHudBlips` 0xbf00a0, `g_HudBlips` 0xbf00b0. Pass W6: `DrawObjOutline` 0x5067d0, `DrawObjMark` 0x506f00, `DrawMapPlayers` 0x5079c0 near; `g_HudTris` and `g_HudLines` have room for 0x200 vertices (flushed above 0x1e7 and 0x1ef). Pass V6: `Unknown508ae0` 0x508ae0 identical (the map of an area with the marks and their letters; `FlushHudPrims` is inlined three times). Pass U8: `DrawMapScreen` 0x507d00 (the small or full screen map with the grid of 50 m; `gameloop.cpp` calls it `Unknown507d00`) and `DrawSpinMap` 0x5093e0 (the spin map of the HUD; `hud.cpp` calls it) near: the x87 order (retail loads a memory operand first and adds the register: `flds m; fadd %st(1)`, ours `fld %st(0); fadds m`) and some registers. Each has a static local of a class with an empty destructor (`HUDLINE`, `HUDFAN`): the atexit functions 0x508ad0 and 0x50a000 are only `ret`. `(c | 0xff800000) << 1` gives retail's `lea (%ecx,%ecx,1)` and `add %eax,%eax`; `* 2` and `c + c` give `shl`. |
| 0x50b970..0x50c000 | `logfile.cpp` (ours, P9; the boundaries are not proven): the health state of an object for the HUD, the save and load of the state of the HUD (`SAVEDIR`, `hud.h`) | 4 written: 4 identical; todo: 0x50b970 Pass W6: `DrawPlayerNames` 0x50b970 near (the names or the marks of the other players over their heads). |

## The map of the whole image

This section divides all of 0x401000..0x5c1c1f into translation units, so
that several agents can work on different files at the same time. The
table "Known so far" above gives the state of the files that are written.
The table below gives the range of each file. Most names are ours (marked
"(ours)"): only five files have a name in a string.

### How the boundaries were found

The scripts that made the map are not in the repository. These are the
rules that they use:

* **String literals.** Each literal of `.data` belongs to the first
  function that uses it. The literals of the objects increase through the
  link order. A cut between two functions is possible only if all the
  literals before the cut have lower addresses than all the literals after
  it. The longest increasing chain of literals removes the 395 literals
  (of 3,879) that are out of order (shared literals of `/Gf`). Each
  boundary in the table is a possible cut by this rule. "literal cut" in
  the table means that the cut is possible and that the subject of the
  strings changes there.
* **The `<string>` guards** (16, at the addresses in "The translation
  units" above) end a file. The guard blocks 0x54b3e0 and 0x559210 have
  three and two guards: these files also include `<iostream>` (more locale
  facets).
* **The constructor table.** The initialisers of a file (and the atexit
  destructor stubs that they push) make a block of rows. A block opens a
  file ("XCU block 0x... opens it"): in the known files the initialisers
  come first (`ainode.cpp`, `aipath.cpp`, `items.cpp`). All the blocks in
  the game code are possible literal cuts. Where a block is in the
  literal-free end of a file, the next file starts at the block. Exception:
  the initialisers of `<iostream>` (they call 0x5d4460 and 0x5d7048) are
  emitted near the end of their file (0x546df0, 0x558300), and the `.CRT$XCU`
  order (0x558300 before 0x54b440) joins 0x54b440..0x559250 into one
  object.
* **The `.bss` blocks.** Each `.bss` variable is given to one of the
  functions that use it, so that the variables increase through the
  functions (the longest chain: 2,784 of 5,855 variables). The `.bss`
  column gives the range of the variables of the chain in each file. The
  other variables are externs, or the communal variables of the C objects
  (0xee22a0..0xf6655f, after the runtime's `.bss`).
* **The other images.** `dfbhdlc.exe` (the same source without the in-game
  browser) and `dfbhdmed.exe` (the mission editor) share code with
  `dfbhd.exe`. Functions with the same instruction sequence were compared
  (the operands of absolute addresses removed).

Confidence: "known" (a written file), "proven" (a name string, or two hard
signals such as a guard and the `.CRT$XCU` order), "probable" (a hard
signal at one end, or a clear change of subject), "uncertain" (only a
possible literal cut and a change of subject). "several files" marks a
range that is probably more than one object. The Rich header counts 167
C++ and 40 C objects of cl 8966 and 21 of cl 8799; the map has 196 rows,
thus about 30 boundaries are still missing, most of them in the rows marked
"several files". Each work package must confirm the boundaries of its
files when it builds them (a boundary is proven when the functions on the
two sides are identical at the retail addresses).

| Range | File | Subsystem | `.bss` / strings | Boundaries | Rows |
|---|---|---|---|---|---|
| 0x401000..0x401fd0 | `action.cpp` | actions | .bss 0x67ac80..0x67ac8c, strings 0x61f380..0x61f4a4 | package 1; known | 15 |
| 0x401fd0..0x406690 | `objtype.cpp` | objects | strings 0x61f7b4..0x61f82c | package 2; known | 44 |
| 0x406690..0x408530 | `ainode.cpp` | AI | .bss 0x680090..0x680d68, strings 0x61f84c..0x61f860 | XCU 0x406690; guard 0x408510; known | 25 |
| 0x408530..0x409640 | `aipath.cpp` | AI | .bss 0x680d88..0x6819ac | XCU 0x408530; guard 0x409620; known | 13 |
| 0x409640..0x409e00 | `aibrain.cpp` | AI | strings 0x61f870..0x61f870 | guards 0x409620/0x409de0; known | 17 |
| 0x409e00..0x40d740 | `aitask.cpp` | AI | .bss 0x6819b0..0x6819b4, strings 0x61f888..0x61f928 | guard 0x40d720; known | 76 |
| 0x40d740..0x40f280 | `aiteam.cpp` | AI | .bss 0x6839b8..0x683bbc | guard 0x40f260; known | 45 |
| 0x40f280..0x4114b0 | `ammodef.cpp` | weapons | .bss 0x683bc0..0x683ee8, strings 0x61fd8c..0x6201ec | name string; known | 12 |
| 0x4114b0..0x414c20 | `animmap.c` | animation | .bss 0x683f04..0x683f08, strings 0x6201f8..0x622d44 | name string; C; known | 19 |
| 0x414c20..0x416fb0 | `items.cpp` | objects | .bss 0x683f10..0x715914, strings 0x622d58..0x622f34 | XCU 0x414c20; guard 0x416f90; known | 27 |
| 0x416fb0..0x4170f0 | `bonefile.cpp` | animation | strings 0x622f44..0x622f5c | name string; known | 1 |
| 0x4170f0..0x418190 | `bone.cpp` | animation | .bss 0x715918..0x715928, strings 0x622f88..0x622f9c | name string; known | 11 |
| 0x418190..0x4194b0 | `chardefs.cpp` (ours) | objects | .bss 0x715ac8..0x715ba8, strings 0x622fb0..0x623124 | XCU 0x418190 (empty ctor) after bone.cpp; strings ATTRIBUTES, RUN_MODIFIER, *_CAMMO, AutoScope; probable; P1, written | 16 |
| 0x4194b0..0x41a710 | `sight.cpp` (ours) | objects | strings 0x623134..0x623134 | literal cut; "Check Divide Error"; the lines of sight (the `RAY` of `client.h`); uncertain; P1, written | 5 |
| 0x41a710..0x41a850 | `actor.cpp` (ours) | cinematics | .bss 0x718174..0x71819c | XCU block 0x41a710 (6 entries) opens it; the actors of the cut scenes (the list 0xb5a478 of `cinema.cpp`); probable; P1, written | 9 |
| 0x41a850..0x41cb60 | `dcb.cpp` (ours) | network client | .bss 0x71e018..0x71f4c8, strings 0x624048..0x624048 | XCU block 0x41a850 (6 entries: 3 objects with atexit destructors); "Tried to erase a DCB" (0x41b2c0); the handlers of the messages that make and change the objects; probable; P1, in progress | 40 |
| 0x41cb60..0x41d6d0 | `clientutil.cpp` (ours) | network client | .bss 0x71f1a8..0x71f280, strings 0x624068..0x624068 | literal cut; "%s %s"; .bss 0x71f1a8; uncertain; P1, in progress | 8 |
| 0x41d6d0..0x424490 | `clientmsg.cpp` (ours) | network client | .bss 0x71f290..0x7c6500, strings 0x62410c..0x6243bc | literal cut; STRCND*, "Canned Msg", "Fire Missions", EMO%i, STRCLI*, GOTO: the handlers of the messages from the server; probable; P1, in progress | 80 |
| 0x424490..0x4258d0 | `clientovr.cpp` (ours) | UI/HUD | .bss 0x7c6570..0x7c71fc, strings 0x6243fc..0x624524 | literal cut; STRCLI08, !FlagCarrier, "!Kill List", STROVR_*: the client overlays; probable; P1, in progress | 22 |
| 0x4258d0..0x427100 | `client.cpp` (ours) | network client | .bss 0x7c7220..0x7c72a8, strings 0x624530..0x624710 | literal cut; "ClientGameOverStats"; the session of the client (start, join, leave, connect), the end of game statistics; uncertain; P1, in progress | 25 |
| 0x427100..0x427a30 | `clientcmd.cpp` (ours) | network client | strings 0x62471c..0x624a5c | literal cut; GETPLAYERLIST, BAN/UNBAN, DIRTYUPSTREAM (the console commands); uncertain; P1, written | 3 |
| 0x427a30..0x429a40 | `neticon.cpp` (ours) | UI/HUD | .bss 0x7c72b0..0x7cfde0, strings 0x624a64..0x624aa4 | XCU block 0x427a30 opens it (the connection timer 0x71f288 and its atexit destructor 0x427ad0); literal cut; "ClientNetIcon", neticon1.tga, "!Poof!", "!Fizzle!"; probable; P1, in progress | 52 |
| 0x429a40..0x42fa10 | `cmap.cpp` (ours) | UI/menus | .bss 0x7cfe7c..0x7d09b8, strings 0x624f74..0x6254f4 | literal cut; Cmap, CMAP_* (the command map: waypoints, chat, the server settings of each game type); probable | 28 |
| 0x42fa10..0x42fef0 | `briefing.cpp` (ours) | UI/menus | .bss 0x7d3ae0..0x7e3fa0, strings 0x625504..0x625504 | literal cut; MBBRIEF; own .bss 0x7d3ae0; uncertain; P2, in progress | 11 |
| 0x42fef0..0x4318c0 | `control.cpp` (ours) | vehicles | .bss 0x7e74a8..0x7e74bc, strings 0x62550c..0x625528 | literal cut; "%s, %s", "UseGun", control, sit; uncertain (0x42fef0..0x430540 are callbacks of the command map); P2, in progress | 34 |
| 0x4318c0..0x433010 | `netmsg.cpp` (ours; was `fileutil.cpp`) | network client | .bss 0x7ecbf0..0x7f2c44, strings 0x625538..0x62585c | XCU block 0x4318c0 opens it; literal cut; the network messages, the loopback and replay queues, the reliable messages (`CNetClient`), the received files; P2, written | 48 |
| 0x433010..0x435e60 | `airweapons.cpp` (ours) | weapons | strings 0x625a18..0x625af8 | XCU block 0x433010 opens it; literal cut; AI_STINGER, WPN_HYDRA70, WPN_Hellfire, c4ctrl.cfg, WPN_FLARE, .ldo; probable | 27 |
| 0x435e60..0x43b560 | `helicopter.cpp` (ours) | vehicles | .bss 0x7f2c5c..0x7f2d90, strings 0x625b00..0x625d0c | literal cut; COMA_MAX_*_ACCEL (Comanche flight), the rotor sound loops, ROTOR_BLADE; probable; P2, in progress | 31 |
| 0x43b560..0x43c000 | `rotor.cpp` (ours) | vehicles | .bss 0x7f2d98..0x7f2e10 | XCU block 0x43b560 (4 empty ctors and one object) opens it; no literals; own .bss 0x7f2d98..0x7f2e10; uncertain | 9 |
| 0x43c000..0x43d6a0 | `savegame.cpp` (ours) | game loop | .data 0x625d34, strings 0x625d38..0x625ddc | XCU block 0x43c000 (2 empty ctors) opens it; STROVER_SAVEGAME*, STROVER_LOADGAME*; the objects by identifier, the groups, the replay marks; P2, written | 36 |
| 0x43d6a0..0x442130 | `dlgitems.cpp` (ours) | UI/menus | .bss 0x7f2e30..0x7f8228, strings 0x625df0..0x625e0c | literal cut; "Missing 3di(s)", "Illegal Item Type, dcb_EnableI..."; guard 0x442110 ends it; probable; written in part (P3): 58 functions, 50 identical (`FireSmoke` 0x43dd70, `EnemyInView` 0x43de50, `SetGroupPath` 0x43e0c0, `MoveGroupToMarker` 0x43f040, `SetObjectPath` 0x440900, `MoveObjectToMarker` 0x440cf0, `GetPlace` 0x441500, `FreeObject` 0x4418b0 (an `__asm nop` in an empty `if`)), near: `ChooseAnim` 0x43dc00 (ecx and edx swap), `ReturnFlag` 0x43e3d0 (registers), `GetEyePlace` 0x4416a0, `SaveGunner` 0x441f00 (registers), `AttachPoint` 0x441800, `FindMarks` 0x441c60, `SaveObjectLinks` 0x441da0, `LoadObjectInfo` 0x441ec0, `ObjectAIState` 0x440b40; todo: `LoadItem` 0x43d6a0, 0x43e680 (the actions of the triggers on an object), `SquibUpdate` 0x43fb40, 0x43ff30 (0x4408e0 is a jump table) | 64 Pass third round (w2): `ObjectAction` 0x43e680 written (near: the actions of a trigger on an object; `RECTCOND` +0x08 is the action). Fourth round (v2): `SquibMove` 0x43ff30 written (near); 0x4408e0 is its jump table. |
| 0x442130..0x442460 | `dlgmgr.cpp` (ours) | UI/menus | .bss 0x7fab24..0x7fab44 | after guard 0x442110; "DlgMgr IDDEFS"; guard 0x442440 ends it; proven; written (P3): a debug editor of 18 values, all 10 functions identical | 11 |
| 0x442460..0x443500 | `missiondlg.cpp` (ours) | sound | .bss 0x7fab58..0x7fb578, strings 0x625e5c..0x625ec8 | after guard 0x442440; "MEMORY DIALOG", %s.pwf/%s.lwf, "Mission Dialog", dlg%.3d, the radio speech (.wav); probable; written (P3): 16 functions, 14 identical (the queue of 16 dialogs `MISSIONDLG` 0x7fb380, `dialog.h`; `UpdateSpeech` 0x442460, `LoadDialogs` 0x4425a0 (it inlines `FreeDialogs`), `UpdateDialogs` 0x443140 (`StopNamedDialog` under `auto_inline(off)`)), near: `PlayDialogPart` 0x442d00 and `SayDialog` 0x442f00 (the base and index of one `lea`) | 19 |
| 0x443500..0x444960 | `radiomsg.cpp` (ours) | sound | .bss 0x7fbb20..0x7fbcc0, strings 0x625fec..0x625ff8 | XCU 0x443500 opens it; H_BHawkN, DltB086C.wav (the radio messages); probable; it ends at 0x444960, not 0x445b40: the eight radio slots are 0x7fbb20..0x7fbcc0 (`UpdateRadio` 0x444890 is the last user) and the functions from 0x444960 set the bit arrays of the triggers (.bss 0x7fbcc4..0x8172e0); written in part (P3): 11 functions, 10 identical (`NewRadioObject` 0x443850, `NewRadioHeli` 0x443a80 (its name is a field of the local `OBJINFO` at +0x144), `RadioConvoy` 0x443c20), near: `RadioHeli` 0x443df0 (a zero register); todo: `UpdateRadioMsg` 0x4440e0 (a `switch` to 0x444858; the rows 0x444141..0x44455a are inside it) | 69 Pass third round (w2): `UpdateRadioMsg` 0x4440e0 written (near; the states 0..9 of a radio slot). |
| 0x444960..0x4467e0 | `triggers.cpp` (ours) | game loop | .bss 0x7fbcc4..0x8172f4, .data 0x626008, strings 0x62600c..0x626058 | literal cut; Triggers, Actions, Events, Win/LoseConditions, STRWINMSG/STRLOSEMSG; probable (it starts at 0x444960: see `radiomsg.cpp`; it ends at 0x4467e0: the buffer class from there is `databuf.cpp`); written in part (P3): 30 functions, 26 identical (`TestTrigger` 0x444c30, `RunTrigger` 0x444e60, `LoadTriggers` 0x445b40, `ClearTriggers` 0x445cf0, the effect objects 0x446700, 0x446730), near: `TriggerWaypoints` 0x444d90 (1 byte), `UpdateTriggers` 0x444f80, `ResolveAreas` 0x445930, `ResolveActionAreas` 0x445a40 (the loop shape); todo: 0x4450d0 (with its switch to 0x4458f0), 0x445e20 (the win and lose conditions) | 18 Pass third round (w2): `TestCond` 0x4450d0 written (near: 8 bytes; the keys of the control are an inline `CtrlKey`). |
| 0x4467e0..0x446c00 | `databuf.cpp` (ours) | game loop | - | the buffer of data that grows (`CDataBuf`, `databuf.h`: the messages and the statistics of the network game; `client.cpp`, `dcb.cpp`, `server.h` call it `CLock`, `game.h` `DATABLOCK`); it inlines `StrCopy`'s loop; proven (the functions on the two sides are identical); written (P3): all 13 functions, 12 identical, near: `Seek` 0x446960 (the operands of 2 adds); the destructor is `Free` 0x446850 | 13 |
| 0x446c00..0x446de0 | `memlist.cpp` (ours) | game loop | .bss 0x8172f8, .data 0x6260dc, strings 0x6260e0..0x6260e8 | XCU 0x446c00 (the list of memory blocks "Global" with a destructor); it is not one object with the `Mutex` class: the `Mutex` methods are not inlined here, but `Create` and `Close` are inlined into the `Mutex` constructor; proven; written (P3): 5 functions, 4 identical, near: `MemFree` 0x446d50 (2 instructions in another order) | 5 |
| 0x446de0..0x446f60 | `mutex.cpp` (ours) | game loop | - | the `Mutex` class (`mutex.h`; the network library has the same one: 0x446eb0 is also its `NetMutex::Unlock`), `StrCopy`, `StrCat`; probable; written (P3): 7 functions, 5 identical, near: `StrCopy` 0x446ed0 (registers), `StrCat` 0x446f10 (1 byte) | 7 |
| 0x446f60..0x449870 | `farp.cpp` (ours) | vehicles | .bss 0x817340..0x817688, strings 0x6261d8..0x6262c8 | literal cut; farppos.def, Farp, fp_accept, Hellfirecount, Stingercount (the helicopter rearm points); file mapping; probable; written in part (P3): 16 functions, 11 identical (`FarpArrive` 0x447c70: the FARP options 0x71e4f0 are read as fields of 8 bits, but 0x71e4f2 and 0x71e4f3 as bytes), near: `FarpDistance` 0x448bc0 (registers), `FarpBays1` 0x447fd0, `FarpBays5` 0x448080, `FarpRefuel` 0x447af0, `FarpLand` 0x447e00 (as 0x447af0), `FarpCheck` 0x448cf0 (the order of the first loads), `FarpBays` 0x447f20 (tail merge; 0x447fd0 and 0x448080 are its copies for other weapons); todo: the parser of farppos.def 0x446fc0, 0x448130, `ParseFarp` 0x448e70, 0x449470 | 23 Pass Y2: `ParseFarp` 0x448e70 identical with its tail (the function table cuts it at 0x4491b9: a false row), the values of farppos.def 0x817410..0x81755c; `UpdateForceFeedback` 0x449470 identical (`FFSTATE` 0x817658 in `vehicle.h`, was `g_817658[11]`: a structure copy to the mapping, a byte at a 4-byte offset is loaded as a dword and masked); todo: 0x446fc0, 0x448130. Pass third round (w2): farp.cpp defines the text pointers 0x626c84..0x626c94 (`g_SwapWarning`, `g_SwapCaption`: main.cpp). Fourth round (v2): `FarpDrawMenu` 0x446fc0 and `FarpMenuKey` 0x448130 written (near). Wave nw: `FARPFONT(n)` is `&g_GameFonts[n]` (0xc bytes for each font). The old stride 0x18 gave `g_ScreenW` as the font of the menu texts; retail uses the fonts 1 and 3 (a behaviour fix; nearcheck DATA). |
| 0x449870..0x44b6a0 | `aiplane.cpp` (ours) | AI | .bss 0x817690..0x824d04, strings 0x6266ac..0x626abc | XCU block 0x449870 opens it; literal cut; PLANE, min_speed, combat_altitude, patrol_altitude (the aircraft AI parameters); probable; written in part (P3): the initialiser 0x449880, `ClearPlanes`, `LoadPlaneDef` 0x44b500 and `ComparePlaneWeapons` identical; the 0x40c08 bytes that `ClearPlanes` 0x4498b0 clears are `VEHDATA` `g_VehData` (0x818100, `dialog.h`: the queue of the vehicle commands, the `VEHAI` of 256 vehicles, 256 blocks of 0x20 bytes); `g_FlareAmmo` and `g_GroundFlareAmmo` follow it; todo: the plane parser `ParsePlane` 0x449900 (7167 bytes) | 7 Fourth round (v2): `ParsePlane` 0x449900 written (near); `g_PlaneStates` 0x6262e0. |
| 0x44b6a0..0x44c380 | `flares.cpp` (ours) | weapons | .bss 0x824d08..0x858d10, strings 0x626ac4..0x626ae0 | literal cut; flare, prim, sec, GROUND_FLARE; uncertain; written (P3): all 6 functions: `UpdateVehMsgs` 0x44b9c0, `FireFlares` 0x44c0f0, `AlertVehicles` 0x44c2a0, `QueueVehMsg` 0x44b980 identical, `AboveGround` 0x44b900 (fndiff reports only the jump table: to confirm), near: `NewVehAI` 0x44b6a0 (retail reads a field again, 1 byte); the data of the vehicles 0x818100..0x858d08 is one structure `VEHDATA` (`dialog.h`: the command queue, 256 `VEHAI`, 256 blocks of 0x20 bytes) | 7 Pass third round (w2): `VehicleIO` 0x44bab0 written (near: the save and load of the state of a vehicle, `OBJIO` as bms.cpp). |
| 0x44c380..0x450a00 | `attach.cpp` (ours) | weapons | .bss 0x858d14..0x858d14, strings 0x626af0..0x626af0 | literal cut; "attach"; .bss 0x858d14; uncertain; written in part (P3): 23 functions, 17 identical (`ForgetVehObject` 0x44d1a0, `VehicleTakeOff` 0x44e2c0, `PlaneHit` 0x44e9f0, 0x450050, 0x450610), near: `AttachScan` 0x44ca30 (1 byte), `GroundAround` 0x44d2b0, 0x44d360, `SetVehMode` 0x44d5e0, `Unknown44d450` 0x44d450, `PlaneUpdate` 0x44e810, `Unknown450630` 0x450630 (registers); todo: 0x44c380, 0x44c910, 0x44cb30, 0x44d6d0, 0x44dbf0, 0x44de30, 0x44e4a0, 0x44ea90, 0x450070; the AI of a vehicle is `VEHAI` (800 bytes, `g_VehAIs` 0x824d08, `dialog.h`); the state table `VEHSTATE` 0x626388 (enter, update, leave, message) and the mode tables `VEHMODE` from 0x626518; pass U5: `VehicleBob` 0x44c910 identical (the AI is read again after the loop); `VehLinkCommand` 0x44d9f0 near (retail puts the change of the state after the case 14); `VEHLINK` (the link +0x0c) and the seats of the riders (+0x234..+0x2bc) are in `dialog.h`; pass X5: `VehicleHitTurn` 0x44e4a0, `PlaneFollowPath` 0x44dbf0 written, near (registers; one load of def+0xe8 that VC6 folds into the add, as in `PlaneUpdate`) | 34 Pass Y2: `VehOrderCommand` 0x44d6d0 identical (was `Unknown44d6d0`: the orders 6..0x16 of a vehicle; two speeds are `65536.0f * (1.0f / 225000.0f * (v * 1000.0f))`), `FindPlaneTarget` 0x44de30 near (the table cuts it at 0x44de41: a false row; retail computes the address of the priorities before the first tests). Pass third round (w2): `DrawRope` 0x44c380, `VehWeaponAim` 0x44cb30 (defines `g_858d14`), `VehicleFollowLink` 0x450070 written (near); todo 0x44ea90. Fourth round (v2): `PlaneCombat` 0x44ea90 written (near). The near check (f1): in the burst of ATEAM_LOCK (combat & 0x80), `PlaneCombat` sets `WANTAMMO` to the ammunition of the weapon and does not change it for a soldier target or set `g_858d14` (fixed). 0x543320 is a stub that returns 1; our name for it is `TerrainRay` (tiles.cpp). |
| 0x450a00..0x4545a0 | `guns.cpp` (ours) | weapons | strings 0x626af8..0x626af8 | literal cut; 20mm, agun; uncertain; written in part (P3): 30 functions, 28 identical, near: `VehicleHit` 0x450a00 (an address add), `VehFollowPath` 0x451a40 (registers), `VehHunt` 0x4539d0 (a zero register); todo: 0x450e20, 0x451290, 0x451b70, 0x4523c0, 0x4542c0; the time of a `VEHMSG` (+0x08) is a float: the zero is `0.0f` (with an integer zero VC6 takes a zero register); pass X5: the attack modes `VehAttack2` 0x450e20, `VehAttack` 0x451290 written, near (registers, one schedule) | 40 Pass Y2: `FindVehicleTarget` 0x451b70 near (as `FindPlaneTarget`; the table cuts it at 0x451b81). Fourth round (v2): `VehCombat` 0x4523c0 written (near). |
| 0x4545a0..0x455050 | `rockets.cpp` (ours) | weapons | strings 0x626b00..0x626b40 | literal cut; SIDEWINDER, STINGER, AI_ROCKET, AI_LAW, %s.aip; uncertain; it ends at 0x455050 (a function starts there; 0x455059 is inside it); written in part (P3): 4 functions identical (`PointEffects` 0x454eb0); todo: 0x4545a0, 0x454870, 0x454a70, 0x454cd0; pass U5: `GunVehicleInit` 0x4545a0, `RocketVehicleEvent` 0x454870, `RocketVehicleInit` 0x454a70, `RocketVehicleEvent2` 0x454cd0 identical (the function table cuts 0x4545a0, 0x454a70 and 0x454cd0 short); `SeatRiders` 0x4542c0 (in `guns.cpp`, the end of its range) near (the induction pointers of the loops) | 16 Round N3: `SeatRiders` 0x4542c0 identical. |
| 0x455050..0x45c2b0 | `explode.cpp` (ours) | effects | strings 0x626b48..0x626c78 | literal cut; FX00/FX01, DEAD, Effect_BoatExp_OilFire, Effect_FireballOnly, Effect_ShockWaterBrdg; uncertain; written in part (P3): 19 functions, 13 identical (0x455c30, `Unknown458090` 0x458090, `DeathFireball` 0x45acf0, `DeathFall` 0x45ae00), near: `VehicleTarget` 0x457390, `TurretLight` 0x459090, `TurnPitch` 0x457e10, `StopObjectMove` 0x45b370 (registers), `KillObjectBy` 0x45bfb0 (shrink-wrapping); the death effects are a table of `DEATHFX` at 0x626b58; pass U5: `MoveDeathEffects` 0x45b420, `StartDeathEffects` 0x45bdb0 identical; near: `MoveRiders` 0x455c50, `FallMove` 0x457ea0 (a retail bug), `DrawVehicleFlash` 0x458ca0, `DeathShipFire` 0x45aed0, `DeathBridge` 0x45b600; pass W5: `PlaceOnCarrier` 0x45c100, `VehFallObject` 0x459760, `SpinRotor` 0x458240, `DeathSink` 0x45b0c0, `DrawVehicle` 0x458e30, `DrawHelicopter` 0x457a70, `DrawTurretVehicle` 0x459110, `SaveVehicleAI` 0x4574b0, `LoadVehicleAI` 0x457740 identical; near: `VehSinkObject` 0x459920 (registers); pass X5: the vehicle versions of `FallObject`/`SinkObject` are `VehFallObject`/`VehSinkObject` (bms.cpp and terrain.cpp define the others); `UpdateDebris` 0x4594e0 (`DEBRIS`, 0xb4 bytes, its `DEBRISDEF`; `MoveDebris` is not inlined) written, near (registers) | 60 Pass third round (w2): `FlyUpdate` 0x456d60 ("cpln"), `HeliUpdate` 0x458470 ("CHel"), `ShipBurnSink` 0x459f90, `BreakVehicle` 0x45b790 written (near); todo 0x455050. Fourth round (v2): `GroundVehicleUpdate` 0x455050 written (near). |
| 0x45c2b0..0x45dcc0 | `keynames.cpp` (ours) | input | strings 0x627168..0x62759c | literal cut; the key name table (XXMouse Whl Up, NUMPAD*, OEM_CLEAR); probable; two functions: `KeyCmdName` 0x45c2b0 and the key name switch `KeyName` 0x45c5f0 (0x45c5f0..0x45dcc0 with its two jump tables; the rows inside it are interior); both written (P4), both identical (`KeyName`: each case has its own `strcpy` of the text; `KeyCmdName`: the four name buffers are one array) | 10 |
| 0x45dcc0..0x45e5e0 | `helpmenu.cpp` (ours) | UI/HUD | .bss 0x858d18..0x86e7a0, strings 0x6278f8..0x627aac | literal cut; the help pages of the key commands (`KEYCMD`, 100 bytes, `pilot.h`), the map legend; all 8 written (P4): 5 identical, 3 near (`BuildHelpPage`, `BuildHelpPages`: registers; `DrawMapLegend`: locals in the home slots of the parameters) | 8 |
| 0x45e5e0..0x45f7e0 | `loadout.cpp` (ours) | weapons | .bss 0x8700a0..0x872150, strings 0x627acc..0x627be8 | literal cut; weapon.def, loadout_menu_*, weapon_class, WPN_GRENADE*; the buttons of the loadout menu (0x45f230..0x45f7e0 use its globals: they are this file's, not pilot.cpp's); all 17 written (P4): 14 identical, 3 near (`SetLoadout`, `LoadoutNames`, `NextLoadout`: registers) | 17 |
| 0x45f7e0..0x460550 | `pilot.cpp` (ours) | game loop | .bss 0x8723b8..0x87a7c0, .data 0x627bf0 (the 768 key commands, `g_KeyCmdDefs`) .. 0x63a840 | the command queue of a frame (`CMDQUEUE` 0x8733f8), the record and replay files of the commands, the keys, mouse buttons and joystick axes of the commands, the functions of the menu elements by name; 11 of 13 written (P4): 10 identical, 1 near (`JoyCommands`: registers); todo 0x45fdf0, 0x460260 | 13; Y1 pass: `MouseCommands` 0x45fdf0 and `TypedCommand` 0x460260 written (near) |
| 0x460550..0x464080 | `overlay.cpp` (ours) | UI/HUD | .bss 0x872360..0x879b4c, strings 0x63a84c..0x63aa40 | literal cut; "Save Scores", dfvovrly.mnu, STROVER_SLOT, STRMISC_LOCKGAME_*, KeyPress (STRKEYPRESS_*), "%s: %s"; uncertain; 16 of 23 written (P4): 15 identical, `CmdActive` near; todo 0x460550 (6.7 KiB), 0x461f90, 0x462360, 0x462cb0 (`ShowText`), 0x462eb0 (`Report`), 0x4630e0, 0x4638e0 | 24 Pass W3: `Unknown461f90` 0x461f90 near (the commands of a frame; retail clears bits of `g_ControlKeys` 0x87236c with a load, an and and a store, and has other registers; overlay.cpp now defines 0x872360, 0x872364, 0x872368, 0x87236c, the shorts 0x872384 and the replay record 0x8723a4).; X2 pass: `ShowText` 0x462cb0 written (near: registers); Y1 pass: `OverlayKey` 0x4630e0 identical (the keys of the overlays 0x872370..0x872380); near: `Report` 0x462eb0 (as `ShowText`), `KeyCommands` 0x463570 (registers; `g_KeyFrame` 0x87a7bc); todo 0x460550, 0x462360 (the start of the commands), 0x4638e0 (the keys of a question) Pass third round (w2): `InitCommands` 0x462360, `AskKey` 0x4638e0 written (near; the history of the answers `g_AskHist` 0x879818; `g_ActiveCmds` has 768 entries); todo 0x460550. Round 5 (u5): `DoCommand` 0x460550 written (near): the switch of the commands (95 cases; the overlays are hidden through an inline copy of `HideOverlays`; `g_7fab20`, `g_95d478`, `g_9f2f0f`, `g_9f246c`, `g_9f2130`, `g_9f21c4` are not defined yet). All rows written. |
| 0x464080..0x464350 | `rcfile.cpp` (ours) | file system | strings 0x63aa4c..0x63aa4c | literal cut; dfvrc%0.3i.rcf; uncertain; 2 of 3 written (P4): 2 identical; todo 0x4640f0 (its rows 0x46415a, 0x464253 are interior) | 3 Pass U3: `CommandEvent` 0x4640f0 identical (the case bodies of the second `switch` in the order 0x200, 0x100, 0x10). |
| 0x464350..0x467640 | `itemdefs.cpp` (ours) | objects | .bss 0x87a7c8..0x95b7e0, strings 0x63aa68..0x63b180 | literal cut; "Items: item memory expanded", items.def, husk_sub_part_types, launchups_*, *.nsi, "Item Names", STR_ITM%04i; probable; the list functions of the AI (0x467540..0x467640, `ainode.h` LIST) are here (C linkage); 17 of 19 written (P4): 14 identical, 3 near (`ParseItemHealth`: shrink-wrapping; `NewDoor`, `Ele1Update`: scheduling); todo the item parser 0x464350 (9.9 KiB with its jump-table rows) and 0x467290; X2 pass: the checksum of the definitions `Unknown467290` 0x467290 identical; round 5 (u5): the item parser `ParseItemDef` 0x464350 written (near; one chain of 146 keywords; the rows 0x464549..0x465653 of the function table are false starts inside it). All rows written. Wave 6: `ParseItemDef` identical (an `else if` chain with one `return 0`; "addeweap" writes nothing when the four slots are full). | 29 |
| 0x467640..0x46acb0 | `main.cpp` (ours) | game loop | .bss 0x95b7e8..0x95d480, strings 0x63b5e4..0x63bdc8 | literal cut; the command line (/vt, /d, /r), autores.bin, MainMenu, "Program Error", dfbhdi.BIK, the CD check (GetVolumeInformation), "Total Memory Used", SYSDUMP.TXT, CC.BIN, the 3D hardware init (GHWINIT_ERR*, Vidtest), "Unable to load game strings/items.def", the CPU report; probable; 49 written (P4): 43 identical, 6 near (`IsComanche`: block order; `UpdateHealthBars`, `DefaultVideo2`, `LoadPointModels`, `SetVideoMode`: registers and slots; `ListDevices`: a copied loop test); todo 0x467b40, 0x467d70, 0x4684a0, 0x468f10, 0x46a160; 0x46aca0 sets a global of terrain.cpp's .bss (0x961634): it can be terrain.cpp's first function | 54 Pass U3: `DefaultVideo` 0x467b40 near (ours keeps a zero register). Pass third round (w2): `DrawSway` 0x467d70 ("tgrp"), `RayObjects` 0x4684a0 (inline asm dot products), `GameInit` 0x468f10, `GameStart` 0x46a160 written (near); its callees that VC6 inlined are under `auto_inline(off)`; `g_GameGuid` 0x63b608, `g_GameVersion` 0x63b618 and the CPU globals 0x95b818..0x95b838 defined. |
| 0x46acb0..0x46e1a0 | `terrain.cpp` (ours) | world | .bss 0x95d5f8..0x961638, strings 0x63bde4..0x63bde4 | literal cut; pfx0, "%c%c"; .bss 0x95d5f8..0x961638; uncertain; P5, in progress | 27 |
| 0x46e1a0..0x471ef0 | `mapfile.cpp` (ours) | world | strings 0x63bdf8..0x63c054 | literal cut; cmch, GENERIC, "temp rounds", .pcx/.bmx, claymore/satchel (the map file sections); uncertain; P5, in progress: see the table of the known objects | 28 |
| 0x471ef0..0x472270 | `mission.cpp` (ours) | world | strings 0x63c05c..0x63c05c | literal cut; "%s%d"; XCU block 0x472270 after guard 0x472250 (thus 0x471ef0..0x472270 is one file with <string>; the next file starts at 0x472270); probable; P5, in progress | 5 |
| 0x472270..0x485120 | `bms.cpp` (ours) | world | .bss 0x961640..0x9651a0, strings 0x63c088..0x63c088 | XCU 0x472270 after guard 0x472250; text_default, .bms, item; guard 0x485100 ends it; proven; P5, in progress | 77 |
| 0x485120..0x4865a0 | `novaworld.cpp` (ours) | network | .bss 0x9651d8..0x96521c, strings 0x63c090..0x63c5d8 | after guard 0x485100; novaworld.net, gt.ssc, "bad param, not received packet", POSTIPADDRESS/METIPADDRESS; probable; P5, in progress | 26 |
| 0x4865a0..0x487190 | `serverini.cpp` (ours) | network server | strings 0x63ca54..0x63cd54 | literal cut; VERSION, "// You must run your server as"; uncertain; P5, in progress (pass Y3: `NameListLoad` 0x4865a0 near; the save 0x4868e0 is a member function, `ret 4`; pass W3: `NAMELIST::Save` 0x4868e0 identical) | 2 |
| 0x487190..0x4884f0 | `waypoint.cpp` (ours) | network | .bss 0x96b618..0x96b670, strings 0x63cd74..0x63cd94 | XCU block 0x487190 opens it; literal cut; 'Waypoint "%s" received from %s', camera; probable; P5, in progress | 15 |
| 0x4884f0..0x48b350 | `player.cpp` (ours) | objects | .bss 0x96b674..0x96c764, strings 0x63cd9c..0x63ce24 | literal cut; player_initplayer, LPLOCKONME, STRMISC_INFAMMO, STRMISC_SCOPESCALE; guard 0x48b330 ends it; probable; P5, in progress | 31 |
| 0x48b350..0x48ca40 | `powerup.cpp` | objects | .bss 0x96d0e0..0x96d1b8, strings 0x63ce38..0x63cf6c | name string (D:\NC\df4\code\powerup.cpp); "PowerUp Defs", powerup_respawn; proven; it ends at 0x48ca40 (0x48c6b0..0x48ca40 use the powerups); P5, in progress | 14 |
| 0x48ca40..0x48e1c0 | `effects.cpp` (ours) | effects | .bss 0x96d1c0..0x96dec8, strings 0x63cf7c..0x63cf7c | literal cut; EFFECT; uncertain; it starts at 0x48ca40 (the model functions; their table at .data 0x63cf88 is after the literal "EFFECT" of `powerup.cpp`); P5, in progress | 21 |
| 0x48e1c0..0x490bb0 | `rounds.cpp` (ours) | weapons | .bss 0x96eb50..0x9d71c0, strings 0x63d088..0x63d088 | XCU block 0x48e1c0 opens it; literal cut; "Rounds Divide Error"; probable; P5, in progress | 19 |
| 0x490bb0..0x494400 | `glass.cpp` (ours) | world | .bss 0x9d77e0..0x9d7b38, strings 0x63d0a8..0x63d0c0 | XCU block 0x490bb0 opens it; literal cut; GLASS1..4; the end 0x494400, not 0x495b30 (P6: the script conditions from 0x494570 are `script.cpp`'s); probable; P5, in progress | 70 |
| 0x494400..0x498260 | `script.cpp` (ours) | scripts | .bss 0x9d7b1c..0x9dadd0, strings 0x63dd2c..0x63df20 | the table of the conditions and the commands (.data 0x63d0c8, after the literals of `glass.cpp`) names the functions 0x494570..0x496a70; 0x494400 is the speech of a script (.bss 0x9dadcc, as 0x4944f0); "Script Report", force anim, WacScript, game.wac, the parser errors ("Unexpected ENDIF"); known (P6) | 85 |
| 0x498260..0x4991e0 | `serverlog.cpp` (ours) | network server | .bss 0x9ddc10..0x9ddca0, strings 0x63e6d8..0x63e8d8 | XCU block 0x498260 opens it; literal cut; the server status block (NUMMISSIONCOMPLETES, METPROTOCOL, BLOCK "SERVER"), _svrlog.txt; known (P6): its globals are in .bss 0x9e06a8, 0x9e4728..0x9e4790 and 0x9ea7b8..0x9ed608, among those of the later files | 18 |
| 0x4991e0..0x4a3320 | `server.cpp` (ours) | network server | .bss 0x9ddcc8..0x9e05d0, strings 0x63e8e4..0x63f178 | XCU block 0x4991e0 opens it; literal cut; "was denied entry", Speedhack, server_ProcessClientRequest, GCRC/ACRC (the CRC checks), STRSRV_*, UNITHELP, banned.txt, ServerGameOverStats, Team Names, server_PlayerAdd, PlayerRemovedCB, ServerCTA, server_ClientFiredRound; uncertain (several files); V4 pass: `ServerJoinMsg` 0x4993f0, `ServerFireMsg` 0x499db0, `ServerChatMsg` 0x49a370 near; U6 pass: 0x49ccb0, 0x4a0670 (`ServerCommand`) near | 106 |
| 0x4a3320..0x4ab870 | `srvgame.cpp` (ours) | network server | .bss 0x9e05e0..0x9e065c, strings 0x63f188..0x63f588 | XCU 0x4a3320 opens it; ServerGameOverStats, Team Names, STRMISC_BERZERK, server_PlayerAdd, PlayerRemovedCB, ServerCTA, server_ClientFiredRound; probable; V4 pass: `ServerRemoveObject` 0x4a6120, `ServerJoinPlayer` 0x4a7040, `ServerFiredRound` 0x4a9bc0 near; U6 pass: 0x4a8410, 0x4aabd0 near | 78 |
| 0x4ab870..0x4aba70 | `snapshot.cpp` (ours) | network server | strings 0x63f59c..0x63f5e8 | literal cut; "%s%s%s%s%s%s", __%i, _FM/_FB, psp, "---"; uncertain; pass U5: `MakeGameTag` 0x4ab870 identical | 1 |
| 0x4aba70..0x4ad230 | `psp.cpp` (ours) | network server | .bss 0x9e0708..0x9e0b3c, strings 0x63f5ec..0x63f5f0 | XCU 0x4aba70 opens it; psp, "---"; probable | 15 |
| 0x4ad230..0x4afa70 | `serverstat.cpp` (ours) | network server | .bss 0x9e476c..0x9ed600, strings 0x63f5f4..0x63f9c4 | literal cut; GameServerBaffleKey, MaxPlayers, MissionName, punt.log; uncertain; V4 pass: `ServerReport` 0x4ad230, `ServerPlayerStep` 0x4ae070 near | 11 |
| 0x4afa70..0x4b3700 | `units.cpp` (ours) | network server | .bss 0x9ed60c..0x9ed6b4, strings 0x63f9d0..0x63fb60 | literal cut; STRSRV23, SPOS/ATT, the units of the players ("Unit #%ld ... disbanded"); uncertain; V4 pass: `ServerUpdatePlayers` 0x4b09c0, `ServerAddPlace` 0x4b2c60 near; the rows 0x4aff40 and 0x4b0000 are one function (`ObjectIcon`): 0x4b0000 is not a start | 44 |
| 0x4b3700..0x4b4380 | `cheats.cpp` (ours) | network server | strings 0x63fb84..0x63fc20 | literal cut; "ItemDef Mod: Player:%s", "Imposter!!!"; uncertain; V4 pass: `CheckCheats` 0x4b3700 identical (the report of the world of a client: a macro for each kick, two literals with a space at the end); the MI arrays 0x9e0664, 0x9e0678, 0x9e068c and their index 0x9e06a0 are one structure `g_MI` here (`serverstat.cpp` still names the three arrays as separate globals) | 3 |
| 0x4b4380..0x4bd200 | `gameloop.cpp` (ours) | game loop | .bss 0x9ed6b8..0x9fb430 (`g_Session` 0x9fb150), strings 0x63fc40..0x6403cc | XCU 0x4b4380 opens it; guard 0x4bd1e0 ends it; the static texts "&" (0x63fc94, 0x63fc9c) of `GameText`/`MenuText` are used through all of it (inlined): the rows `textmsg.cpp`, `respawn.cpp`, `screenshot.cpp` and `missionload.cpp` of the first map are this one object; package P7; proven | 50 |
| 0x4bd200..0x4bd560 | `sortlist.cpp` (ours; `loadutil.cpp` in the first map) | game loop | - | after guard 0x4bd1e0; the sorted list (`SORTLIST`); package P7; known | 6 |
| 0x4bd560..0x4bf500 | `dbf.cpp` (ours) | sound | .bss 0x9fb440..0xa033c0, strings 0x6416fc..0x641708 | XCU 0x4bd560 (empty ctor) opens it; `ObjectAmbient` 0x4beba0 inlines `ClearDialogSound` 0x4bdbc0: the `dlgsound.cpp` row of the first map is this object; no literal after 0x4beca0, its end at the XCU block 0x4bf500 is not proven; package P7; probable | 43 |
| 0x4bf500..0x4c2780 | `score.cpp` (ours) | game loop | .bss 0xa033c8..0xa034f4, strings 0x641de0..0x641e60 | XCU block 0x4bf500 opens it; literal cut; score.ini, "// NovaLogic Score INI file", FIELD/VAR/GAMETYPE; package P7; probable | 23 |
| 0x4c2780..0x4c54c0 | `scan.cpp` (ours; `errlog.cpp` in the first map) | AI | - | XCU block 0x4c2780 opens it; no literals (the `_errlog.txt`, CPU and dump strings of the first map are `tokfile.cpp`'s and `sysinfo.cpp`'s); the search for targets and the lines of sight; package P7; probable | 22 |
| 0x4c54c0..0x4c5e90 | `links.cpp` (ours) | game loop | .bss 0x9e4798..0x9f22a8 | the class `CLINKS` (`game.h`) of two lists that grow (entries of 0x0c and 0x14 bytes, `malloc`/`free`); its boundary with `scan.cpp` is not proven (no literals); package P7; uncertain | 9 |
| 0x4c5e90..0x4c6620 | `tokfile.cpp` (ours) | game loop | .bss 0xa03510..0xa0458c, strings 0x642290..0x642290 | `HasExtension` 0x4c5e90 is put here for its subject (no literals before 0x4c5ee0); literal cut; _errlog.txt (the error log, 25 callers), the token file loader 0x4c6230 (file_OpenEx, then the tokenizer 0x4c64e0; ammodef.cpp calls it); package P7; known | 10 |
| 0x4c6620..0x4c7bf0 | `sysinfo.cpp` (ours) | game loop | .bss 0xa0498c..0xa04a18, strings 0x6422a0..0x642318 | literal cut; the CPU vendor (AuthenticAMD), GlobalMemoryStatus, the dump files (%X.dmp, %s.cht, %s.map), IsDebuggerPresent, the GUID text; uncertain | 15 |
| 0x4c7bf0..0x4c8b70 | `vidtest.cpp` (ours) | renderer | .bss 0xa04a3c..0xa05344, strings 0x642348..0x642550 | literal cut; MEETS_REQUIREMENTS, NO_DIRECTX8, RESOLUTION_TEST*, VIDEO_CARD_LIST (the video test dialog); probable | 3 |
| 0x4c8b70..0x4cd9a0 | `weapon.cpp` (ours; with the `wpnslots.cpp` row of the first map) | weapons | .bss 0xa05360..0xa11528, .data 0x642558..0x642750, strings 0x642750..0x64307c | XCU block 0x4c8b70 opens it; one object (inlines across 0x4ca7c0, one .data block); "wpnslots_loadall:", WPN_CAR15M203HE, "weapon2:", weapon.def, the weapon parser, claymorekillzone, kz_*; package P7; probable | 73 |
| 0x4cd9a0..0x4cf140 | `wingman.cpp` (ours) | AI | .bss 0xa11628..0xa116a0, strings 0x643084..0x6431e8 | XCU block 0x4cd9a0 opens it; literal cut; wm_fire_at_will, wm_echelon_*, WINGMANMENU; guard 0x4cf120 inside; probable | 10 |
| 0x4cf140..0x4d2200 | `projectile.cpp` (ours; `wingmenu.cpp` in the first map) | weapons | .data 0x6431f8 | after guard 0x4cf120; no literals; the projectiles (flares, grenades, rockets, satchels, claymores); uncertain | 19 |
| 0x4d2200..0x4d4e00 | `arty.cpp` (ours) | weapons | .bss 0xa116a8..0xa116d0, strings 0x643228..0x643230 | literal cut; ARTYRND, USEGUN; uncertain | 33 |
| 0x4d4e00..0x4d5ea0 | `landmine.cpp` (ours; `marker.cpp` in the first map) | weapons | .bss 0xa116dc..0xa116e0, strings 0x643240..0x643254 | literal cut; lrgmarked, smlmarked; uncertain | 14 |
| 0x4d5ea0..0x4d6700 | `menuctrl.cpp` (ours) | UI/menus | strings 0x643260..0x643328 | literal cut; MOUSE_IN_CTRLREG, LBUTTON_CTRLREG, the Bink video calls; uncertain | 5 |
| 0x4d6700..0x4d7590 | `credits.cpp` (ours) | UI/menus | .bss 0xa116e8..0xa11750, strings 0x643330..0x643388 | XCU block 0x4d6700 opens it; literal cut; nlist.kda, SCROLL_RATE, bB_BackCred; probable | 16 |
| 0x4d7590..0x4dbc10 | `menus.cpp` (ours) | UI/menus | .bss 0xa11758..0xa346f8 (the key map 0xa11760, `g_Players` 0xa146e8, `g_Options` 0xa341b8), .data 0x644510..0x64688c (the table of the callbacks of the menus, 0x228 names), strings 0x646898..0x647ce4 | one object (package P8): `SavePlayers` 0x4da140 is inlined into `menus_Init` 0x4d7620, `GetText` 0x4d75d0 and `CopyString` 0x4d7590 into `InitPlayer` 0x4da1d0 and 0x4daf30; "??%s??" 0x646898 (used first by 0x4d75d0) starts its literals; it starts at 0x4d7590, not 0x4d7620 (the two rows 0x4d7590, 0x4d75d0 of the `credits.cpp` row are its first functions); the rows `options.cpp` and `mnuplayer.cpp` of the first map are part of it; it ends before 0x4dbc10 (`LoadOptions` calls `SetResolutions` 0x4dbc10, and the next file calls `menus_Init`); proven | 19 |
| 0x4dbc10..0x4df180 | `mnumain.cpp` (ours) | UI/menus | .bss 0xa35378..0xa357f8, .data 0x647cf0 (the menu "MainMenu"), strings 0x647d44..0x648304 | starts at 0x4dbc10 (see `menus.cpp`); `initEULA` 0x4dce80 inlines `menus_Back` 0x4dc3e0: the `mnumulti.cpp` row of the first map is part of it; its end is not proven | 63 |
| 0x4df180..0x4e1a90 | `mnusingle.cpp` (ours) | UI/menus | .bss 0xa35800..0xa78f10, strings 0x64830c..0x6484b0 | literal cut; BRIEFING, *.bms, CS_SUPERFUZZY, CAMPAIGN_NAME%02d, Hyena.MMX, Loadout_SP, MisList.txt, LOCALFILE_PREFIX, Credits, LoadGame_SP; start not proven (`menus_Backmp` 0x4df8d0 calls `menus_Back`, which `mnumain.cpp` inlines); X2 pass: `initnewgame` 0x4e1220 identical (`CampaignsOpen` is not inlined: `#pragma auto_inline(off)`) | 46 |
| 0x4e1a60..0x4e28d0 | `mnucursor.cpp` (ours) | UI/menus | .bss 0xa78f18..0xa78f58, strings 0x6484c0..0x6485f8 | literal cut; HOURGLASS_CURSOR, df3.cmd, GOODCRC/BADCRC, the fatal error HTML, startup.htm, NWBrowser, ibrowse; it starts at 0x4e1a60: `initibrowse` 0x4e21f0 gives 0x4e1a60 and 0x4e1a70 to the browser with the cursor functions 0x4e1a90, 0x4e1ae0 (the two rows were at the end of the `mnusingle.cpp` row); X2 pass: the title of the browser page `Unknown4e1b90` 0x4e1b90 written (near: block order of the CRC test) | 16 |
| 0x4e28d0..0x4e7210 | `keyremap.cpp` (ours) | input | .bss 0xa78fb4..0xa8703c, strings 0x648604..0x64886c | literal cut; REMAP_Keyboard/Joystick/Mouse, JOYBUTTON, keylist.k, def_keys.bin, default.key, userdef.key, the key actions; probable | 91 |
| 0x4e7210..0x4e7e00 | `mnustats.cpp` (ours) | UI/menus | .bss 0xa870f0..0xaa7a40, strings 0x648a04..0x648a64 | literal cut; TIME_SECONDS, tPilotsStat%d, bBACPMP_Accept; uncertain | 13 |
| 0x4e7e00..0x4ea570 | `mnupost.cpp` (ours) | UI/menus | .bss 0xaa7a4c..0xaa82d8, strings 0x648acc..0x648f84 | literal cut; MNU_POST, "Generic Error Strings", CV* (the session errors), JOINING_GAME_TITLE, MENUMUS.SBF, TXTWD_*, CHARACTERTYPE; uncertain | 24 |
| 0x4ea570..0x4eb490 | `boxes.cpp` (ours) | renderer | .bss 0xaa82e0..0xaa8ea0, strings 0x648f94..0x648fb4 | XCU block 0x4ea570 opens it; literal cut; BoxTexA%p, BoxCtr%p; probable; P9, written | 7 |
| 0x4eb490..0x4ebea0 | `wake.cpp` (ours) | renderer | .bss 0xaa8eac..0xb1a474, strings 0x648fc0..0x648fd0 | XCU block 0x4eb490 opens it; literal cut; wakegrad.tga, wake5.tga; probable; P9, written; X2 pass: `SPLASH::Draw` 0x4eb960 written (near: the push of the texture matrix) | 21 |
| 0x4ebea0..0x4ed580 | `dxt.cpp` (ours) | renderer | strings 0x648fdc..0x648fdc | XCU block 0x4ebea0 opens it; literal cut; DXTTEMP; probable; P9, written; X2 pass: the lights of a model `Unknown4ec190` 0x4ec190 identical | 19 |
| 0x4ed580..0x4f3140 | `cinema.cpp` (ours) | cinematics | .bss 0xb5a478..0xb5ba78, strings 0x64a0c8..0x64a584 | XCU block 0x4ed580 opens it; literal cut; PRIMARYCAMERA_INDEX, CHAPTERMARKER, LETTERBOX, TELETYPE, TEXTFADE, EDITFADE (the cut scene scripts), couri20b.fnt, bhd_Epil.tga, Epilog, STREPILOG_*, FLAGS, LOCALE; one object with the `epilog.cpp` row of the first map (two inlines of `SetCinemaColors`); probable; P9, written; X2 pass: `CTextFade::Draw` 0x4f2620 identical | 90 |
| 0x4f3140..0x4f37f0 | `lod.cpp` (ours) | renderer | .bss 0xb5ba88..0xb5baf4, strings 0x64a598..0x64a598 | XCU block 0x4f3140 opens it; literal cut; LOD_FRAC, HULL; probable; P9, written; X2 pass: `CLod::Fill` 0x4f3300 identical | 14 |
| 0x4f37f0..0x4f43e0 | `hull.cpp` (ours) | renderer | .bss 0xb5bf00..0xb62318, strings 0x64ae78..0x64ae78 | XCU 0x4f37f0 opens it; HULL; probable; P9, written | 19 |
| 0x4f43e0..0x4f6150 | `sky.cpp` (ours) | renderer | .bss 0xb63320..0xb63df4, strings 0x64b288..0x64b428 | literal cut; cld_day1.pcx, fsun.3di, env/trn, water_opacity, lightning_rgb, terrain_rgb; probable; P9, written | 17 |
| 0x4f6150..0x4f75e0 | `grm.cpp` (ours) | renderer | .bss 0xb63df8..0xb78a34, strings 0x64b430..0x64b430 | XCU block 0x4f6150 opens it; literal cut; .GRM, .MDT, .TGA (PathAddExtension), basetexture, eyetexture; probable; P9, written; X2 pass: the text box `Unknown4f7120` 0x4f7120, `DrawFontTextA` 0x4f6d50, `DrawFontText2A` 0x4f6e40, `DrawFontText3A` 0x4f6f30 identical; todo 0x4f7360 (it calls the GFont method 0x5aea60, which glib.h does not declare) | 44 |
| 0x4f75e0..0x4f8500 | `eyes.cpp` (ours) | renderer | .bss 0xb79230..0xb79a30, strings 0x64b43c..0x64b4dc | XCU 0x4f75e0 opens it; .MDT/.TGA, eyelimits, eyetexture, basetexture; probable; P9, written | 12 |
| 0x4f8500..0x4f8ec0 | `rendutil.cpp` (ours) | renderer | .bss 0xb79e28..0xb79e34, strings 0x64b4e8..0x64b4e8 | literal cut; "xxx"; no other literals; uncertain; P9, written | 6 |
| 0x4f8ec0..0x4f9f30 | `gsys.cpp` (ours) | renderer | .bss 0xb79ff8..0xb7fe54, strings 0x64b50c..0x64b530 | XCU block 0x4f8ec0 (7 entries) opens it; ReflectRamp, gsys_phong, GSysGray, GSysClip; probable; P9, written; X2 pass: the textures of GSys `Unknown4f92c0` 0x4f92c0 written (near: `a * 0xffff00` leaves the inner loop); todo 0x4f9790 (it calls the GEnvCube methods 0x5b5ce0 and 0x5b6230, which glib.h does not declare) | 32 |
| 0x4f9f30..0x4fcbd0 | `texcache.cpp` (ours) | renderer | .bss 0xb7fe60..0xb80a68, strings 0x64b53c..0x64b57c | literal cut; the texture names (%s:%c, %s:CA:%c, %s:B:%c, %s:BA:%c), .PCX/.dds, .mdt; uncertain; P9, written; X2 pass: `Unknown4fb880`, `SetViewMatrix` 0x4fbcc0, `SetViewMatrixAt` 0x4fbed0 written (near: the schedule of one load or push) | 28 |
| 0x4fcbd0..0x5009c0 | `mdtcache.cpp` (ours) | renderer | .bss 0xb80a6c..0xbea808 | XCU 0x4fcbd0 (empty ctor) opens it; no literals; probable; P9, written `SetVertexBlend` 0x4ffbe0 identical: each case ends with break (not return); VC6 copies the tail `g_BlendMode = mode` with the epilogue into the cases 1 and 3 and stores mode from a register. A case that returns stores the constant of the case. | 28 |
| 0x5009c0..0x506730 | `hud.cpp` (ours) | UI/HUD | .bss 0xbeaab8..0xbf6e4e, strings 0x64b600..0x64bd8c | XCU block 0x5009c0 (4 empty ctors) opens it; 3DIPower*, hudpos.def, hudfx.def, the HUD textures (compring.tga), MFD_*, hud_scope_*, hud_mission, STROVER_GAMETYPE, HUDTARGETCAM*, HUDDECLUT_*; probable (several files); P9, written | 54 |
| 0x506730..0x50b970 | `hudmisc.cpp` (ours) | UI/HUD | .bss 0xbf6e78..0xbf6ef0, strings 0x64bf24..0x64c094 | XCU block 0x506730 opens it; literal cut; "(%s,%d)", Hud_Malfunction, strcli*, MFD1.PCX, "!Taking over ..."; probable; P9, written | 43 |
| 0x50b970..0x50c000 | `logfile.cpp` (ours) | file system | strings 0x64c0b0..0x64c0b0 | literal cut; "%s: %ld", ReadFile/WriteFile; uncertain; P9, written | 5 |
| 0x50c000..0x50e6f0 | `lights.cpp` (ours) | renderer | .bss 0xbf6f0c..0xc4ef74, strings 0x64c0d0..0x64c198 | XCU block 0x50c000 opens it; literal cut; the pixel shaders (ps.1.1), texlightspot1d, texlight2d; probable; written (P10): 33 functions, 28 identical (with `GetD3DLight` 0x50d030 and `GetLightConsts` 0x50d2a0 with their interior blocks); near: `InitLights`, `ResetLights` (the zero of the `memset` is not used again for the stores), `AddLight` (registers), `SetBoxLights`, `EnableFoundLights` (block order); todo: 0x50c0a0, `InitLightShaders` 0x50c2b0, 0x50d790, 0x50da40, 0x50de30; third pass: `FillLightTexture` 0x50c0a0 identical. Near round (P7-P10): `ResetLights` identical. Pass X1: `InitLights` 0x50c7f0 identical (the zero stores before the `memset`). Pass Y7: `SetLightTexture` 0x50d790, `SetLightTexturePS` 0x50da40 near (float schedule). Pass Z7: `InitLightShaders` 0x50c2b0 near (the x87 registers of two squares; a retail bug: an unused cube of texels on the stack). | 39 |
| 0x50e6f0..0x50fb80 | `models.cpp` (ours) | renderer | .bss 0xc4ef78..0xc517b4, strings 0x64c1a8..0x64c1a8 | literal cut; upl.3di; probable (several files); written (P10): `LoadWeatherModels`, `ClearWeatherModels`, both identical; second pass (P10): `DrawRain` 0x50ea20, `DrawSnow` 0x50f190 identical; near: `SunOnWater` 0x50edd0 (our compilers fold `(d << 11) + eye - eye`), `DrawSunGlare` 0x50f490 (`0x404040 - t * 0x10101` becomes `(0x40 - t) * 0x10101`); todo: `InitWeather` 0x50e7f0 (an inline `__asm` random function and a vector length), 0x50eb00, 0x50ee90, 0x50f280, 0x50f5a0, 0x50f760 Pass X1: `DrawRainSplashes` 0x50f5a0 written, near (the schedule of the loop; inline `__asm` for the length, the random value and the dot product). Pass Y7: `InitWeather` 0x50e7f0, `DrawSun` 0x50eb00, `DrawSunReflection` 0x50ee90, `SunFlare` 0x50f280 near (the slots of the inline `__asm` helpers). Round G2 (hints of the permuter farm): `DrawSun` 0x50eb00 size-exact (the MakeRay test with the hit first: `if (MakeRay(...)) bits |= 8; else {...}`; eye.x before eye.z; two stores in another order are left), `DrawSunReflection` 0x50ee90 one byte over (the same branch polarity). | 12 |
| 0x50fb80..0x519180 | `gpm.cpp` (ours) | renderer | .bss 0xc517f0..0xd0628c, strings 0x64c1b8..0x64c5e8 | XCU block 0x50fb80 (15 entries: 12 objects with destructors) opens it; GPM VStream/RPSVerts/Lightinfo, ladder volumes, "Model Count", "Created VB - *", "GPM CModel/OccData/RModel", .3DI; probable; written (P10): the 12 lists of the models (`std::deque`, explicit specializations of the static members of a template: unguarded constructors, guarded destructors) and the two buffers, 28 functions, all identical; 21 other functions identical; near: `ReportModels` 0x511f70; todo: the members of `std::deque` 0x518b70..0x519160 (they come with the function that uses them), 0x510c90..0x5187a0 (most of the file), 0x518c10..; second pass: `PrintVBStats` 0x512b00, `CModel::SurfFlags` 0x5163f0 identical; near: `MakeStageDesc` 0x517c60 (retail adds 1 to the whole register of a `setne`); third pass: near `LoadGpmModel` 0x5187a0 (registers; `CModel` has an inline constructor with `memset`, and `CModel::Load` is 0x510e10). Near round (P7-P10): `MakeStageDesc` 0x517c60 identical. U2 pass: `CModel::~CModel` 0x510c90 identical (the mesh and the objects in locals); near: `CModel::CountRecords` 0x511b10, `CModel::Restore` 0x511c50, `RebuildModels` 0x518090 (registers) Pass Y7: `CModel::ReadOccluders` 0x514fb0, `LoadModelTexture` 0x516050 (`__stdcall`), `RestoreModelShaders` 0x517d20 near. Pass V7: `CModel::Load` 0x510e10, `MakeSurfBuffers` 0x5164b0 and `MakeSurfBuffers2` 0x516e70 near (the last two return the last material in `eax`: `GMaterial *` in render.h). | 86 Pass W2: `ReportModelCount` 0x5120c0 written (near: the registers of the inline push_back); with it the deque COMDATs 0x518c10, 0x518ee0, 0x5190b0, 0x519130, 0x519160 identical; todo: the six `ReportList` 0x512c00.. (they emit 0x518b70, 0x519030, 0x519120). Pass X1: `CModel::ReadMesh` 0x514d70 and `CModel::GetIndices` 0x515e30 identical (render.h: the lists of `GPMMESH`, `GPMPART`, `GPMVOLUME`). Pass Z7: `CreateModelVB` for the six lists (0x512c00, 0x513240, 0x513780, 0x513ca0, 0x5141d0, 0x514710; not `ReportList`) near; with them the `std::deque` members `~deque` 0x518b70, `_Freefront` 0x519030 and `iterator()` 0x519120 identical (the local deque of the batch); `TexWaveMatrix` 0x518230 (the texture matrix of the waves, `g_TexWaveMatrix` 0xc51f38) near. |
| 0x519180..0x51dc70 | `scores.cpp` (ours) | UI/menus | .bss 0xd06300..0xd0c698, strings 0x64c974..0x64d234 | literal cut; "Mission Names", STR_VC%02iM%02i, STROVER_SLOT*, SCORE_*, STROVER_STATFIELD*, "!Mission Over", "!Top Players", STROVER_ENDGAMECOND_*, the objectives (STRWINCOND), Emotes, "MP Game Stats", Stats%03ld.txt; uncertain (several files); written (P10): 11 functions, all identical (with two of 0x51dc70..0x51de90); second pass: `CountSavedGames` 0x5192f0, `SlotInfo` 0x519360 (not inlined into `ScoreSlot`: `#pragma auto_inline(off)`), `DrawSlots` 0x519480, `DrawStatHeader` 0x519ca0, `DrawTimeBar` 0x519940, `StartScores` 0x519a40, `GameTypeName` 0x51b020, `DrawAskBox` 0x51b1b0, `BriefingPage` 0x51b240, `DrawBriefing` 0x51b2f0, `ShowObjective` 0x51c6d0, `DrawDirectives` 0x51c7b0 identical; near: `DrawTextLog` 0x51c580 (registers); todo: 0x519600, 0x519e00, 0x51a010, 0x51a330..0x51b020, 0x51b3f0..0x51c3b0, 0x51c3b0, 0x51c8a0..0x51d360, 0x51d380; third pass: `DrawStatLine` 0x519e00, `DrawTeamLine` 0x51a010 identical (the columns are one structure `STATCOLUMNS` 0xd06700); near: `SetStatFields` 0x519a70 (registers), `DrawGameOver` 0x51a330 and `EndCondText` 0x51b3f0 (retail keeps a whole call in each branch, VC6 shares one), `DrawChatBox` 0x51c3b0 (scheduling). Near round (P7-P10): `DrawTextLog` 0x51c580 identical. Pass Y7: `DrawMissionScore` 0x519600, `DrawEndGame` 0x51acd0 near (registers). New declarations in `render.h` change `DrawTeamLine` 0x51a010: put them in the files that use them. Pass Z7: `DrawObjectives` 0x51c8a0 near (registers ebx/edi). Pass V7: `DrawTeamScores` 0x51a530, `DrawMPBriefing` 0x51b5b0 and `SaveStatsFile` 0x51d380 near; no function of the file is unwritten now. | 35 |
| 0x51dc70..0x51de90 | `scorescr.cpp` (ours) | UI/menus | .bss 0xd0c6a0..0xd0c6a0, strings 0x64d244..0x64d244 | literal cut; STROVER53; uncertain; probably part of `scores.cpp`: 0x51de40 frees the table of the icons (0x64c5f0) that 0x519180 loads; written in `scores.cpp`: 0x51de20, 0x51de40 (identical); second pass: `DrawZoneMeter` 0x51dc70 identical (retail bug: it shows the percent of the last zone) | 3 |
| 0x51de90..0x521600 | `ocean.cpp` (ours) | renderer | .bss 0xd4c6e8..0xd96860, strings 0x64d4a8..0x64d574 | XCU 0x51de90 opens it; ps.1.1 texm, sky1/sky2, w2a/w2b; probable; 0x51de90..0x51e1e0 use the marks at 0xd068f8 (in the `.bss` of `scores.cpp`): perhaps a file of their own; written (P10): the 3 initialisers and 7 functions, all identical; second pass: `FreeOceanMaterials` 0x51ea70 identical; near: `DrawMarks` 0x51dea0 (retail keeps the parameters d and e in registers, we keep e and f); todo: the rest; third pass: `AddMark` 0x51e0a0 (the function table gives it 37 bytes; it is 310), `InitOceanNoise` 0x51e210 identical; near `ClipToMap` 0x51ebb0 (a line cut by the viewport of the camera; the bounds in stack slots) Pass Y7: `UpdateOceanWaves` 0x51e340, `DrawSea` 0x520c50 near. Pass V7: `DrawSeaPlane` 0x51f300 and `DrawSeaWaves` 0x520290 near; `g_64d350`, `g_64d354`, `g_SeaTris` 0xd4c6e0 and `g_SeaVerts` 0xd4c6e4 defined. | 30 |
| 0x521600..0x526f80 | `render.cpp` (ours) | renderer | .bss 0xd96870..0xdf3724, strings 0x64d57c..0x64d6a4 | XCU block 0x521600 opens it; literal cut; "render_TOC() : too many planes", "render_VPT() : too many global"; probable; written (P10): the 2 initialisers and 4 functions, all identical; near: `DrawViewQuad` 0x5240b0 (the order of the stores of the corners; its static vertices have the guarded initialiser and the empty destructor 0x5241f0); second pass: `PrepareRender` 0x523370 and `MarkVehicleParts` 0x523380 are two functions (the function table has one row, 0x523370, of 223 bytes; ours are identical with `--end`); near: `SetObjectLights` 0x523b50, `DrawReflection` 0x524b50, `MoveRenderItem` 0x5260f0 (registers, the place of stores); todo: the rest; third pass: `FindRenderItem` 0x526b00, `FindRenderItemNear` 0x526c30 identical U2 pass: `DrawObjectNames` 0x521760, `DrawObjectLod` 0x5218a0, `SetFadeRegs` 0x521ad0, `DrawObject` 0x521d80, `FindVehicleParts` 0x523690, `SetObjectLight` 0x5244a0, `SetWorldLight` 0x524670, `RenderViews` 0x5249f0, `RenderFrame` 0x5253f0 identical; near: `DrawAlphaQuad` 0x521620 (the stores of the corners, as `DrawViewQuad`), `LinkVehicleParts` 0x523450 (the inner loop jumps to the increment of the outer loop), `SetObjectLightAt` 0x524200, `DrawWorld` 0x5247f0 (as `DrawReflection`), `SetObjectBounds` 0x525640 (registers), `FindRenderItemAxis` 0x526550 (VC6 folds the last subtraction) Pass Y7: `RenderItemForce` 0x526d20 near; the static vertices are `RVERTS` (`render.h`: one object with an empty destructor, its atexit function is `ret`). Pass Z7: the list of the objects to draw `g_RenderList` 0xdac750 (`RENTRY`, 0x18 bytes, as `RROUND`); `DrawRenderList` 0x523810, `AddViewObjects` 0x525800, `RenderItemWash` 0x5261a0, `RenderItemAxisForce` 0x526780 near. Pass V7: `DrawRoundsAndSoldiers` 0x523c30 identical in the link (its constant 0.4 is `0.39999998f`). | 43 |
| 0x526f80..0x52a8d0 | `scorch.cpp` (ours) | effects | .bss 0xdf4730..0xe04820, strings 0x64d6d8..0x64f704 | XCU block 0x526f80 opens it; literal cut; scorch1.tga, Effect_BldGlassExp, "SCAR RVERTS/RFACES/RDATA"; probable; written (P10): the 9 initialisers (`g_ScorchMatrix`, two vertex and two index buffers) and 10 functions, all identical; todo: 0x527240..0x528660, 0x528c20, 0x528f10..; third pass: near `FindVisibleScars` 0x5284c0 (one stack slot more) Pass Y7: `ScarTriangle` 0x528c20 identical (the upper bounds are one `VECTOR`: two slots under the scalars); `ScarTexCoords` 0x528f10 near. | 29 |
| 0x52a8d0..0x52ced0 | `shaders.cpp` (ours) | renderer | .bss 0xe04828..0xe07298, strings 0x64f718..0x64faa4 | XCU block 0x52a8d0 opens it; literal cut; the pixel and vertex shaders (ps.1.1, dp4); guard 0x52ceb0 inside; probable; written (P10): the initialiser of the vertex buffer, the guard of `<string>` and 6 functions, all identical; second pass: `FreeShaderMaterials` 0x52aef0, `DrawCameraView` 0x52b0d0 (`IsThirdPerson` is not inlined: `#pragma auto_inline(off)`), `DrawSightView`, `DrawZoomView`, `DrawWideView`, `DrawShaderTargets` 0x52bdb0 (the colours are a structure with inline constructors: `GCOLORARG`), `DrawShaderPass0`/`1` identical; todo: 0x52a9d0, 0x52b3e0, 0x52b5b0, `DrawWorldView` 0x52b7e0, 0x52bf50..0x52ce00 Pass Y7: `DrawShaderGlow` 0x52b3e0, `DrawShaderBlur` 0x52b5b0, `DrawScopeRing` 0x52c470 identical. | 29 |
| 0x52ced0..0x533d20 | `vshaders.cpp` (ours) | renderer | .bss 0xe08738..0xe0ca58, strings 0x64fb14..0x6529fc | after guard 0x52ceb0; the vertex shaders (dp4, add r5.xyz) and pixel shaders; uncertain; written (P10): the text and the frames of the view (`ViewPoint`, `DrawViewText`, `DrawFrame`, `FillFrame`...), `InitShaders`; 17 functions, all identical (`SetViewClip` 0x52e290 is cut by the false start 0x52e2bb, `DrawPlus` 0x52e730 by the interior block 0x52e739); second pass: `DrawOctagon` 0x52e580 identical; todo: 0x52cf50..0x52dd90, 0x52e0a0, `InitVertexShaders` 0x52e830..; third pass: near `DrawViewLine` 0x52d600 (the clip of Cohen-Sutherland; 0x52cf50, 0x52d2a0, 0x52d850 have the same shape: registers and the slots of the clip rectangle) U2 pass: `FreePixelShaders` 0x533350 identical Pass Y7: `DrawViewLineB` 0x52cf50, `DrawViewLineA` 0x52d2a0, `DrawViewLineC` 0x52d850, `DrawViewLineD` 0x52daa0, `DrawViewCircle` 0x52e0a0 near. Pass Z7: `FreeVertexShaders` 0x532fb0 and `InitPixelShaders` 0x5334c0 identical, `RestoreShaderMaterials` 0x533940 near (the names of render.h corrected); the handles of the vertex shaders (18 single, 17 arrays of two) and the shader materials. Pass V7: `InitVertexShaders` 0x52e830 near (same size; three stores in another order); `g_ShaderText` 0xe08934. | 37 |
| 0x533d20..0x536af0 | `shadow.cpp` (ours) | renderer | .bss 0xe0ca78..0xe142a8, strings 0x652a8c..0x652a8c | XCU block 0x533d20 opens it; literal cut; shadowztex; uncertain (several files); written (P10): the pool of 256 shadows (a static member of a template: guarded destructor), its constructor, 7 functions, all identical; second pass: `InitShadowLight` 0x534810, `DrawShadows` 0x5354a0, `ShadowLightsOff`, `ShadowLightsOn`, `SetShadowTime`, `CreateShadowTarget2`, `FreeShadowTarget2` (0x536070..0x536190) identical; near: `AddShadow` 0x534c20 (fcompp for fcomp); todo: the rest; third pass: `UpdateShadows` 0x535810 identical; near: `SHADOW::MakeGrid` 0x533db0, `SkinVertices` 0x536950 (registers, the base of the pointers) Pass X1: `InitShadowStates` 0x534610 (the index buffer of the 20 grid sizes) identical; `InitShadowZTex` 0x5348e0 near (registers of the texture loop; the permuter found no form). Pass Y7: `SHADOW::Draw` 0x533f40, `FindLitShadows` 0x535990 near. Pass Z7: `SHADOW::DrawTarget` 0x534210, `PrepareShadows` 0x534d30 (`g_ShadowSort` 0xe0cba0, 256 entries), `UpdateShadow` 0x535110, `DrawShadowTarget` 0x535570, `NextLitShadow` 0x535c20, `DrawViewTarget2` 0x5361b0, `SaveViewPcx` 0x536550 near. | 54 |
| 0x536af0..0x537450 | `rstream1.cpp` (ours) | renderer | .bss 0xe142b0..0xe19dec | XCU 0x536af0 (object with destructor) opens it; no literals; uncertain; written (P10): the initialiser of the wave tables, the stream of bits `CBitStream` (7 methods) and 2 functions; near: `CBitStream::Seek` (registers); second pass: `RandomSun` 0x5371d0 identical; near: `SetSun` 0x5370e0 (the order of the first computations); todo: the constructor of the wave tables 0x536b20, 0x536dc0, 0x536f90; third pass: near `CWaveTables::Value` 0x536dc0 (retail keeps `this` in ecx), `UpdateRipples` 0x536f90 (registers) Pass X1: `CBitStream::Seek` and `SetSun` identical. Pass Y7: `CWaveTables::CWaveTables` 0x536b20 near. | 16 |
| 0x537450..0x538260 | `rstream2.cpp` (ours) | renderer | .bss 0xe19df0..0xe3b944 | XCU block 0x537450 opens it; no literals; uncertain; written (P10): the pool of 4 streams (a static member of a template), its constructor, the empty initialiser, 2 functions, all identical; second pass: `InitStreams` 0x537580, `SetStreamColors` 0x5379f0, `FindStreamTiles` 0x5380b0, `ResetStreams` 0x538230 identical; near: `RSTREAM::Reset` 0x5376b0, `RSTREAM::Find` 0x5377e0, `GetStreamTile` 0x538100, `FreeStreams` 0x5381c0 (registers, the order of loads); todo: `RSTREAM::Fill` 0x537b20 Pass X1: `FreeStreams` identical; `Reset` uses `D3DUSAGE_DYNAMIC` (still near: the zero register). | 15 |
| 0x538260..0x538900 | `rstream3.cpp` (ours) | renderer | .bss 0xe3bf98..0xe5d734 | XCU 0x538260 opens it; no literals; uncertain; written (P10): the pool of 8 streams of the levels of detail (a static member of a template), its constructor and its empty destructor (0x5382e0: the link folds the empty functions of the game into it), 4 functions, all identical; second pass: `GetLodTile` 0x538770 identical (retail bug: the level is clamped to n, not n - 1); near: `LODSTREAM::Reset` 0x538380, `LODSTREAM::Find` 0x538490 (registers) | 11 |
| 0x538900..0x5397f0 | `polytrn.cpp` (ours) | terrain | .bss 0xe5d738..0xe6d91c, strings 0x652b9c..0x652bb4 | XCU block 0x538900 opens it; LodStorageStream, DPTH/POLY/CPT0 (the streams of the terrain LODs); probable `LodStorageStream` (0x201c bytes, eight in `g_LodStreams` 0xe5d780: its constructor 0x538990 clears it, its destructor 0x5389b0 frees +0x2008); the global 0xe5d750 is of a class of `rstream2.cpp` (constructor 0x5372d0, destructor the empty 0x5382e0: 0x538960, 0x538980 todo); written: 12 functions, 11 identical (with the initialiser 0x538900; `FreeLodData` 0x538b00, the fields 0x5390c0, 0x5390e0); near: 0x538930 (the atexit destructor of `g_LodStreams` tests and sets a guard bit 0xe5d740 in retail; this gives none); todo: 0x538b60, 0x539460, 0x5395b0; second pass: the global `g_TerrainBits` (a `CBitStream`, 0xe5d750: its initialiser 0x538960 and atexit thunk 0x538980, identical), `InitLods` 0x538ab0 near (schedule); near round: `InitLods` identical (the place of `n = 0`); U1 pass: `LodStorageStream::Select` 0x539460 identical (the inline bit reads of `CTerrainBits`: `Skip`, `Get`, `SetBits`, `Read`); near: `ReadHeights` 0x5395b0 (the place of a reload of the byte position); W1 pass: the streams are the static member `LodStorageStream::all` (a static member array gets the guard bit): the atexit destructor 0x538930 identical; Y8 pass: `LodStorageStream::FillVerts` 0x539100 (the vertices of a tile) and `LoadLods` 0x538b60 (the file of the LODs; `InitLods` takes the file name) written, near | 19 |
| 0x5397f0..0x53fa40 | `polytrn2.cpp` (ours) | terrain | .bss 0xe6d924..0xe8ef30, strings 0x652bf0..0x653298 | XCU block 0x5397f0 (7 entries) opens it; TSD_NULL, qburn01.tga, PolyTrn colormap/mips/Shd/Foliagemap/Charmap/Depth; probable; the render targets of the tiles (`TERRAINTARGET`, 72 at 0xe75340), the craters (`CRATER`, 0x1000 at 0xe75eb0: `AddCrater` 0x53f040 has the loop of `InvalidateTargets` 0x53efb0 written again, and is not inlined into its callers), the colour map 0xe6d920 (`TerrainColorAt`, `TerrainLightAt`), the quad tree nodes (`~QUADNODE` 0x539ec0); `GTarget_Select` takes a `GColor` (glib.h has a `DWORD`: a cast here); written: 20 functions, 17 identical; near: `InvalidateTargets`, `AddCrater` (VC6 folds `((k >> 16 & 0x1ff) + ox) << 16` into a mask), `ReleaseTerrainBuffers` is too small to verify; todo: the large functions (0x539860..0x53d0a0, 0x53d1d0, 0x53d3d0..0x53ed20, 0x53f1b0, 0x53f5e0); second pass: `TsdIndex` 0x53d1d0 near (retail tests the address of the table); third pass: `SetDetailAngle` 0x539f30, `SelectTerrainTarget` 0x53c260, `LoadFoliageMap` 0x53ec40, `ResetTerrainMaps` 0x53f5e0 identical (`~QUADNODE` is not inline: `#pragma auto_inline(off)`); near round: `AddCrater` and `InvalidateTargets` add oy to x and ox to y as retail, with `* 0x10000` (left: the pointer of the loop); U1 pass: `QUADNODE::Collect` 0x53a330 (`(a & 0x7fff) * 0x10000`, the height copied to a local), `DrawTerrain` 0x53ac30, `DrawTerrainMain` 0x53ae80 (the loops of the 11x11 blocks are written with indexes -5..5; each has a `static` with an empty destructor: the atexit functions 0x53ae70, 0x53b060), `LoadColorMap` 0x53d0a0 identical; near: `LoadShadowMap` 0x53e9f0 (registers of the loops); W1 pass: the initialiser 0x539810 of an unread `GColor` 0xe6d9e8 (too small to verify); pass X5: the `QUADNODE` constructors (root 0x539860, node 0x539a70: the bounds, the sphere, the four children of each node down to half a tile; `g_QuadHeights` 0xe6f278 has the lowest and highest height of each node of each level) written, near (the FPU schedule); Y8 pass: `SetTerrainFog` 0x53d3d0, `MakeDepthMips` 0x53e6f0 (`g_DepthMips` 0xe70f38), `LoadDepthMap` 0x53ed20, `InitPolytrn` 0x53f1b0 (`tiles.cpp` called it `LoadTerrainSets`; the copy of the start of a `POLYTRN` is `g_PolyFiles` 0xe71030, `POLYFILES` in `terrain.h`: it holds the old `g_FoliageMapName` and `g_Quarters`) written, near Z8 pass: `QUADNODE::Behind` 0x53a020 (the eight corners of the bounds against a plane), `DrawMapQuad` 0x53ce80 (a quad of the colour map; its vertices are a struct without a destructor, else VC6 makes an EH frame), near; 0x53f6e0 frees the streams (named `Unknown53f6e0` as `render1.h` calls it). Pass W8: `QUADNODE::Draw` 0x53a530, `UpdateTerrain` 0x53b070, `DrawTerrainTiles` 0x53b6b0, `DrawTileShadows` 0x53c300, `DrawTile` 0x53c730, `LoadTerrainTextures` 0x53d580 written (near); no todo left. | 55 |
| 0x53fa40..0x542300 | `polytrnmp.cpp` (ours) | terrain | .bss 0xe8ef3c..0xe91910, strings 0x6532a8..0x6535a4 | XCU 0x53fa40 opens it; "PolyTrn MP TileData", c4mapicn.pcx, the sector checks, polytrn_* settings; probable; the height map 0xe722d0 (`GroundZ` 0x540900: 16 blocks of 512x512), the sectors (`SECTOR`, 0xe6f300), the tile flags 0xe71010; written: 3 functions, 1 identical (`TileFlagsAt` 0x5408b0); near: `InSector` 0x540650, `GroundZ` (registers, the order of loads); todo: the others; second pass: `MapPointRotated` 0x540de0, `MapDistance` 0x540f10 identical, `MapPoint` 0x540e70 near (stack slots); third pass: `BlockTileFlags` 0x5407f0 near (as `GroundZ`); near round: `InSector` identical (index form); U1 pass: `GroundSlope` 0x5404c0, `GroundHeight` 0x5409a0 (the weights are `FixedMul(0x10000 - fy, 0x10000 - fx)`: the differences written in the arguments, not in locals), `TerrainRayHit` 0x53fa50 (the step is a `VECTOR`), `TerrainTypeAt` 0x5406c0 (`s = &g_Sectors[i]` in the loop), `GroundZSmooth` 0x540bb0 (all `__asm`), `ReadSectorMsg` 0x541690, `LoadTerrainMaps` 0x5417a0 (C++: its `new GImage` has an unwind state), `ShiftMapCells` 0x541880 and `LoadPolytrn` 0x5419b0 (`POLYTRN`, 0x18a4 bytes at 0xe8ef48, `terrain.h`: one structure, else VC6 does not load the shift again after a store to a cell) identical; near: `Unknown53fb90` 0x53fb90 (VC6 folds `-(y + 0x100000)`), `DepthAt` 0x540c80 (registers, as `GroundZ`; the interpolation is an inline `__asm` function whose result is in eax), `BuildSectorMsg` 0x5415a0 (the place of the failure block); Y8 pass: `TerrainSight` 0x53fcd0 (a retail bug: the y of the hit point) and `TerrainRayMarch` 0x5400a0 (was `Unknown5400a0`) written, near; `SECTOR`/`SECTORDATA` are in `terrain.h` Z8 pass: `BlockTileFlags`, `BuildSectorMsg`, `DepthAt` were not in the link: `build/mkincludes.py` does not see a definition that starts with `extern "C"`; they are declared `extern "C"` first now. Pass W8: `DrawMap` 0x540f30 and `PolytrnLine` 0x541b70 (the settings of LoadSky, the foliages) written (near). | 24 |
| 0x542300..0x54b440 | `tiles.cpp` (ours) | terrain | .bss 0xe9191c..0xe91a88, strings 0x6535b4..0x653620 | literal cut; TIL; iostream initialisers 0x546df0; "missing locale facet" (the STL locale COMDATs of its first user); guard block 0x54b3e0 ends it; probable; the game part 0x542300..0x543b70: the device objects of the renderer (terrain, shadows, LOD, lights) in groups (`RestoreTerrain`, `ReleaseTerrain`, ...), the view of the terrain (`TERRAINVIEW`, `terrain.h`); `PtrList` 0x543bf0..0x543da0 (`ptrlist.h`, a doubly linked list of pointers that the particle system uses; its inline iteration functions are in `particle.cpp`); 0x543de0..0x54b3e0 is the code of the library templates (`std::map<std::string, PDEFSECTION>`, `std::string`, the stream classes, the locale facets `ctype`, `numpunct`, `num_put`): a function that is not in the game (`UsePdefTemplates`) uses them as the todo functions 0x543de0..0x5449ff do, until those are written; written: 20 game functions (18 identical, `TerrainRay` too small; near: `DrawTerrainView` 0x542680, the schedule of the float conversions), `FileFind` (3, identical) and the 8 of `PtrList` (7 identical, `Count` too small); todo: 0x542300, 0x542720..0x5432c0, 0x543370, 0x5435f0, 0x543de0..0x5449ff; second pass: the parser of the particle definition files is written (`pdef.h`: `TrimString` 0x543de0, `PDEFVALUE` 0x543fc0, `PDEFSECTION` 0x544090, `PDEFGROUP` 0x5445b0, `PDEFFILE` 0x544be0, with `std::strstream`; the rows 0x544142..0x54494e are inside 0x544090 and 0x5445b0); `UsePdefTemplates` is gone; a dead writer of a value (`PdefWriteValue`, not in the game: the link removed it) keeps the copies of `num_put`/`numpunct` 0x549c70..0x54b200 here, which the C++ library's locale uses; `<iostream>` gives the initialisers 0x546df0..0x546e40; 3 identical, `PDEFSECTION`/`PDEFGROUP` near (the loops of `SkipToValue`: our compilers copy the first test of the loop to its end); third pass: the views of the terrain 0x542720..0x543110 (`DrawTerrainLit` .. `DrawWorldTerrain`, `UpdateEnvMap` 0x542fb0) and `FileFind::Lock`/`Unlock` 0x543b70/0x543b80: 13 identical; near: 0x542720, 0x542800, 0x542d20 (as `DrawTerrainView`); `FileFind` is in `filefind.h`; the ambient colour of `SetTerrainFog` and `SetStreamColors` is a `GColor` (a copy of a local is `mov; push`: `DrawWorldTerrain`), `render.h` has a `CColor` for `SetStreamColors` (P10: change it; `tiles.cpp` declares it again); near round: `DrawTerrainView`, `DrawTerrainScene`, `DrawTerrainZoom`, `DrawTerrainNear` identical (float locals before the copy of the matrix); U1 pass: near: `PointHidden` 0x543370 (stack slots), `InitTerrain` 0x542300 (the zero of a `memset`); `Unknown53fa50` is `TerrainRayHit` (polytrnmp.cpp), 0x53fcd0 is `TerrainSight`; W1 pass: `PDEFFILE` reads the name with `istream::get` (0x5451d0), not `getline` (`PDEFSECTION` and `PDEFGROUP` too: their calls to `getline` are wrong calls, a change of a near function); the copy constructors of `PDEFSECTION` and `PDEFGROUP` assign (`name = s.name; ...`; `PDEFGROUP` does not copy its groups): `_Construct` 0x5492a0 and 0x549520, the `pair` constructor 0x546c50, `vector::capacity` 0x549710, `std::copy` 0x549740, `ostream::flush` 0x544fd0 (a member pointer in `PdefWriteValue`) identical Pass W8: `FileFind::Find` 0x5435f0 (the TGA reader) written (near); 0x549bb0 and 0x549be0 are the deleting destructors of `PDEFGROUP` and of `pair<const string, PDEFSECTION>` (VC6 calls them with 0 for `_Destroy`): they come with the source. Pass F4: retail 0x547400 is the scalar deleting destructor of `strstreambuf` (it calls the C++ library's `~strstreambuf` 0x5d3c11). Retail 0x40c260 is a different function: the link folded the scalar deleting destructors of four classes (vtables 0x611474, 0x61148c, 0x6114e0, 0x611538) into it, and it calls 0x40b6f0. The scorer can pair our `??_Gstrstreambuf` with 0x40c260, because all these destructors have the same bytes but for the call. nearcheck then shows a CALL finding that is not a real difference. | 242 |
| 0x54b440..0x559250 | `particle.cpp` (ours) | particles | .bss 0xe91b18..0xe91c50, strings 0x653970..0x65444c | XCU 0x54b440 after the guard block 0x54b3e0; the XCU order 0x558300 (iostream), 0x54b440..0x54b480 joins 0x54b440..0x559250 into one object; particle pool, pdefs, particledef/effectdef/tabledef, _ParticleManager; guard block 0x559210; proven; `_ParticleManager` (`particle.h`: its lists of factories, definitions and effects are `PtrList`s), `_ParticleEffect` (its emitters, vtable 0x612070), the definition classes (vtables 0x612028 particledef, 0x61204c effectdef, 0x6120c0 tabledef: name, class name); the copies of `PtrList`'s inline iteration functions (0x551c00..0x552030) and of `D3DXVECTOR3::operator-` (0x5561f0) are emitted by references to them; written: 19 functions, 18 identical; `RemoveEmitter` 0x5539d0 identical (the log callback and its data in locals); todo: the others; second pass: `LoadDefs` (file 0x54ea40, memory 0x54ed60), the definition classes (`_PtlTableDef`, `_PtlEffectDef`, `_PtlParticleDef`: their inline name/class methods 0x553280..0x553510, `NewPtlDef` not in the game emits them), `_PtlEmitter` (constructor, destructors, 0x554000, 0x556530, 0x556850, 0x556890, factory 0x54bbd0), `PtlTexture` 0x556c50/0x556e00, `ResolveTable` 0x54fa30 (a retail bug), `FindDef2` 0x54f840, `PTLBOX::Sphere` 0x554450, `EndDraw`, `ParseFlags`, `SplitTableRef`, `Count`, 0x551c60, 0x5515a0: identical (also `Free` 0x553520); near: `FreeTextures` 0x54c2d0, `Spawn` 0x54c3b0, `FindTable` 0x54f8a0 (retail has an EH frame); the scaffolds `g_PdefFind`/`g_StrCompare` emit `map::find` and `string::compare` until `ParseDefs` 0x54ee50 is written; third pass: `Ready`, `TextureSize` 0x54bd20, `FreeEffects` 0x54c4a0, the constructors `PTLPARTICLEDATA` 0x54f620 and `PTLPARTDEF` 0x54f6b0 (not inline: ParseDefs calls them), `Restart` 0x54f700, `InitGfx`/`FreeGfx` 0x54fa90/0x54fb70, `BeginDraw` 0x54fc10, `SetTexture` 0x54fd40, `DrawBox` 0x5502d0, `DrawMarker` 0x551330, `PtlArray::Get` 0x5531c0, `~_ParticleEffect` 0x5532d0 (`~PtrList` calls `RemoveAll`), `SetDir` 0x553940, `_PtlTableDef::Save` 0x556a00, `ParseBlend` 0x556b90: identical; near: `AddTexture` 0x54bc30, `DrawEffects` 0x54fe30 and `SetPos` 0x5535a0 (retail calls the copies of `PtrList::Head` and of `D3DXVECTOR3(x, y, z)` 0x5536a0 where we inline them), `Clone` 0x5568e0 and `FindTable` (one more EH state in the inline constructor of the copy); the row 0x54bf37 is inside 0x54be50 (`Reset`, to 0x54c27d); near round: `FreeTextures`, `_PtlEffectDef::Create` (`PtrList::GetNext` reads `cur` into a local), `_PtlTableDef::Clone` and `FindTable` (slot +0x1c of `_ParticleDef` is `Clone`, not a destructor) identical; U1 pass: the constructor `_ParticleManager` 0x54b490 (its four pools are `PtlArray` members with an inline constructor and destructor), `FindHandler` 0x54ba90, the flush of the particle buffers `Fn550710` 0x550710 identical; near: `SetVel` 0x5536c0 (the factors of two products), `Depths` 0x555500 (a store order in the inline `Reserve`; `PtlArray::Get` is not inlined there: `#pragma auto_inline(off)`), `PtlDefaults` 0x551aa0 (the defaults of `PTLPARTICLEDATA`, which is 0x123c bytes: `_PtlParticleDef::Clone` 0x552030 copies 0x48f dwords from +0x08); W1 pass: the accessors of `PDEFGROUP` (`pdef.h`, inline: 0x558530 `Find`, 0x558590 `GetFloat` (the value through a float local), 0x5586a0 `GetInt`) identical; near: `GetVector` 0x558600, `GetColor` 0x558650, `GetText` 0x558710 and `PdefLoadTable` 0x54e830 (retail inlines less: it calls `map::find`, `lower_bound`, `string::_Eos` where our compiler inlines them); the scaffolds emit the const `map::find` 0x558360, the two `operator+` of `std::string` 0x558c20/0x558d50 and the copy constructor of `std::string` 0x557310 (`#pragma inline_depth(0)`), identical; `PtlTexture::Place` 0x556c80 (the atlas packer; `PtlTexture` is 0x18 bytes: the free heights of the columns at +0x0c, width, height) near (registers; a retail bug); pass X5: `Reset` 0x54be50 (the atlases of 512x512 texels of the textures) written, near: retail calls the `PtrList` iteration, `TextureSize` and the deleting destructor 0x54c280 and inlines only the `PtlTexture` constructor; dead locals, a larger caller, non-inline iteration functions and `/Ob1` do not give it; Y8 pass: `Alloc` 0x550110, `DrawBounds` 0x5503f0, `SortGroup` 0x550c40 identical; near: `Update` 0x54ff80 (retail calls `RemoveEmitter` in the inline `Free`), `DrawSorted` 0x550850 (was `Fn550850`), `LoadTextures` 0x551910, `_PtlEmitter::Draw` 0x555360 (retail calls `PtlArray::Reserve` in the inline `At`); slot +0x18 of `_PtlEmitter` is `Emit` (0x555680), slot +0x0c `Update`; 0x551c00 (`PtrList::Head`) is also called with a node as `this` (the `cur` of the iteration: `~_ParticleManager` 0x54b6c0) Z8 pass: `~_ParticleManager` 0x54b6c0 (retail calls `PtrList::First`/`NextNode` in its last loops: the inline budget; `NextNode` reads the next node with `((PtrList *)cur)->Head()`), `_PtlParticleDef::Vf08` 0x551c90 (resolves the base definition, the tables and the sounds; size exact, registers), `_PtlParticleDef::Clone` 0x552030, `_PtlEmitter::Tick` 0x555170 (slot +0x14: the emission timer), `PtlTexture::Create` 0x556e20 written, near; `LoadTextures` is `LoadPartTextures` (a unique name for the link); `PTLPARTICLEDATA` is 0x123c bytes (the copy of `Clone`); `_ParticleManager::Update` and `_PtlEmitter::Update` take a float (0.016f). Pass W8: `LoadEffectData` 0x54c650, `LoadParticleData` 0x54c840, `ParseDefs` 0x54ee50, `_PtlParticleDef::Save` 0x5521b0, `_PtlEmitter::Start` 0x553ae0, `Update` 0x554010, `Move` 0x5544c0, `RandomDir` 0x556220, `RandomDir2` 0x556540 written (near); the flag names 0x653628 and the movement names 0x653770 are tables of (index, mask, name). Todo: `DrawGroup` 0x550e00, slot +0x28 0x554960, `Emit` 0x555680; 0x54c280 (the deleting destructor of `PtlTexture`, retail calls it from `Reset`), 0x553470 and 0x553510 (`TypeName`, 6 bytes: the scorer cannot place them) and 0x558410 (`vector<PDEFGROUP>::_Ucopy`, inlined in `ParseDefs` here) come with the source. | 185 |
| 0x559250..0x55d400 | `ptlfiles.cpp` (ours) | particles | .bss 0xe91c58..0xe91f14 (0xe920e8.. is `fixmath.cpp`'s), strings 0x654c68..0x654ce8 | after guard block 0x559210; ParticlePage, "particle wrap", ptl\*.ptu/.ptg/.ptl, "Particle Effect Not Found!", stockeffect; uncertain; it ends at 0x55d400: it calls `VecToD3D` and `D3DToVec` and does not inline them (`fixmath.cpp`); the interface of the game (C linkage, `particle.h`): `SpawnParticle` 0x55bf40 (`EFFECT *SpawnParticle(PARTICLE *, EFFECTPARAMS *)`: the second argument gives the direction at +0x18), `SpawnEffect` 0x55c0e0 (owner, params, position, number of the effect), `SpawnNamedEffect` 0x55c130, the effects at the points of a model, the sounds of the effects; the copies of the inline operators of `D3DXVECTOR3` 0x55bd70..0x55bf2e; written: 34 functions, 26 identical (and 5 too small; `EffectVisible` 0x55d330: the index is (n * 668) / 668, from a pointer difference); near: `SpawnParticle` (retail keeps the address of the capacity of the array in a local), `FreeParticles` 0x55c1a0, `SpawnPointEffects` 0x55ced0 (registers); todo: 0x559250..0x55bdc0, 0x55c1d0, 0x55c790 (the table of the stock effects 0x654468), 0x55c830, 0x55cac0, `FindParticle` 0x55cb30, 0x55d020; second pass: the two emitters of the file (`RegisterEmitterA/B` 0x559250/0x55b340, `CreateEmitterA/B` 0x55b2e0/0x55bdc0), `LoadStockEffects` 0x55c790 (the table 0x654468 is declared, not defined), `DrawParticles` 0x55cac0: identical; `EmitterBFlag` 0x55b360 near (a byte argument); U1 pass: `_PtlEmitterA::Start` 0x5592a0 identical; near: `SpawnPointEffectsN` 0x55d020 (stack slots, as `SpawnPointEffects`); `_PtlEmitterA::Vf08` 0x5594c0 (small); the vtable of the second emitter (0x61219c) has the functions of the first one in all slots but 0 and 10 (0x55b3c0 is slot 10, not `Start`): the link folded identical copies, or B derives from A; Y8 pass: `_PtlEmitterA::Emit` 0x5594d0 identical (the frame of the locals is a `PLACE`); `FindParticle` 0x55cb30 near (`g_ParticleDefCount` 0xe91f1c, `g_StockCloned` 0xe91f20) Z8 pass: `SetParticleLight` 0x55c830 (the sun and ambient colours from `g_Sky`, near), `InitParticles` 0x55c1d0 (near, its address comment is left out: see the source); `LoadStockEffects`: the message ends with a line feed. Pass W8 (not written): the vtables of `_PtlEmitterA` (0x612148) and `_PtlEmitterB` (0x61219c) show that B derives from A (the same `Start` 0x5592a0, slot +0x10 0x559740 and `Emit`); the todo 0x559740 is A's slot +0x10 (`Move`), 0x55aad0 and 0x55b3c0 are the slot +0x28 of A and of B. Pass F4: the angles in degrees (`Move` 0x559740, 0x55b3c0) use the float 0x42652ee0 (57.295776f, 0x612198, after the vtable of A): this is `D3DXToDegree` (180.0f / `D3DX_PI`). The value 57.29578f (0x42652ee1) is not in retail. | 79 |
| 0x55d400..0x560c40 | `fixmath.cpp` (ours) | particles | .bss 0xe920e8..0xe934fc, .data 0x654cf4 | the conversions to Direct3D (`FMatrixFrom`, `MatrixFromF`, `VecToD3D`, `D3DToVec`: (x, y, z) of the game is (z, -x, y) of Direct3D; `FIdentity`, `FTranslation`, `FRotationX/Y/Z`), the fixed-point math: the rows of a matrix, the sine table (`g_SinTable` 0xe920e8, 1281 entries, 2.22; `g_CosTable` 0x654cf4 points 256 entries into it), `Normalize`, `Distance`, `SinCos`/`SinCos2`, the four random generators (0xe934f0..0xe934fc), the matrices (2.22: `IdentityMatrix`, `AxisMatrix`, `TranslationMatrix`, `InvertMatrix`, `PlaceMatrix`, `PlaceMatrixEx`), `TransformPoint`/`TransformDir` (an inline `Dot22` with a 64-bit sum), the float 3x3 matrices; it starts at 0x55d400 (probable, see `ptlfiles.cpp`); C++, the game flags; much is `__asm` (macros of the generators, `SinCos2`, the square root of `Normalize`); 0x560470 is a `thiscall` (another class), 0x560c30 and 0x560c36 are the import thunks of WSOCK32; `PointAhead` 0x560340 inlines `IdentityMatrix` and `TransformDir` (/Ob2); written: 38 functions, all identical; todo: 0x55d780..0x55e230 (the float matrices), 0x55ea70, `PlaceMatrix` 0x55eee0 (to 0x55f252: the rows 0x55f021 and 0x55f1e7 are inside it), `PlaceMatrixEx` 0x55f260, 0x55f600, 0x55fb10, `RotateMatrix` 0x55fe00 (and 0x560005), 0x560550..0x560a80; second pass: the float matrices `FMulMatrix` 0x55d780, `FAxisMatrix` 0x55dad0, `FPlaceMatrix`/`FPlaceMatrixEx`/`FPlaceMatrix2` 0x55db60..0x55de40 (`SinCos2` is not inlined: `#pragma auto_inline(off)`), `FTransform4` 0x55e230, the quaternions (`QUAT::QUAT` 0x560470, `MatrixToQuat3` 0x560550), `FTransformPoint` 0x55e1a0: identical; near: `FMatrixInvert` 0x55d920, `FMatrixFromDir` 0x55dfe0, `QuatSlerp` 0x5606d0, `MulMatrix3` 0x5607e0 (FPU order, slots); U1 pass: near: `AnglesToMatrix3` 0x5608d0 and `Matrix3ToAngles` 0x560a80 (`fsincos` is an `__asm` macro; the schedule, the order of the factors); W1 pass: `OrthoMatrix` 0x55fb10 (the cross products with `FixedMul22`, then each column to the length 1 in `double`) near (the order of the squares of the third column); `MulMatrix` 0x55ea70 identical (an inline `__asm` `DotColumn22`, a `MATRIX` local of which 12 dwords are copied); `RotateMatrix` 0x55fe00 near (two `MATRIX` locals used through swapped pointers; retail keeps a zero register); Y8 pass: `MatrixToPlace` 0x55e450 (`SinCosLerp` is the inline body of `SinCos2`: retail inlines it there), `PlaceMatrix` 0x55eee0, `PlaceMatrixEx` 0x55f260, `PlaceMatrix2` 0x55f600 (as `RotateMatrix`: two matrices through swapped pointers) written, near; round N8: `FMatrixFromDir` identical (the stores a column after the other) Round G2: `PlaceMatrix` 0x55eee0 and `PlaceMatrixEx` 0x55f260 identical (the swap sets other first: `t = other; other = cur; cur = t;`; the locals in the order r, s, c, t, cur, other; `PlaceMatrixEx` has a `MATRIX` of which it clears and copies 12 values). `PlaceMatrix2` 0x55f600 size-exact: retail sets the position again at the end (ours rotated it: a behaviour fix). `RotateMatrix` 0x55fe00 identical in the same way as `PlaceMatrix`. | 47 |
| 0x560c40..0x561eb0 | `sndbank.c` (ours) | sound | strings 0x655700..0x655968, .data 0x655700..0x655960 | literal cut; the music banks (SBF0, `BANKHDR`, `BANKSONG`, `sound.h`) streamed to the mixer of `_text` (0x605320..0x605606) and their scripts (SCR0, `SCRIPT`, `PROGRAM`): a stack machine whose 65 opcodes (the table `g_Ops` 0x65585c) are naked `__asm` functions (esi the program counter, ebp the stack, edi the call stack, the carry flag ends a step) and the natives GEcho, GGRnd, GSV, GSDV, GFB, FSet, FClear, FIsSet, FIsClear (0x655700); one object, not two (`sndbank`, `sndscript`): the opcode table is in .data between "SBF0" (0x560c40) and "SCR0" (0x561380); a C object, /O2 only (`# SUBTRACT CPP /Oy- /Ob2 /G6`); the row 0x56116c is inside `GetMusicVar` (excluded); written: all 93 functions, 91 identical or small (`op_Nop`, `op_End`, `op_Clear`, `GFB`, `StopScript`, `StepScript` are too small to verify); near: `PlayMusic` (a zero register), `FixProgram` (the order of three loads) | 94 |
| 0x561eb0..0x562500 | `snddebug.c` (ours) | sound | .bss 0xe93600, strings 0x655968..0x6559fc | the debugger of the music scripts: the line of each opcode in a list box or on a monochrome screen (the text memory 0xb0000, `MonoPrint` 0x562490), the listing, the breakpoints, the variables; /O2 only (`DbgFormatVar` and `DbgShowVars` are identical only without /G6); written: 7 functions, 4 identical; near: `ScriptTrace` (one saved register fewer), `DbgNoSource` (`lea` against `inc`), `DbgPrintSource` (the schedule) | 7 |
| 0x562500..0x5625a0 | `snddone.c` (ours) | sound | .bss 0xe93700, .data 0x655a00 | the end of a played sound: the mixer calls back through the thunk 0x610000 of `_TEXT`, the callback posts `WM_USER` with `SoundDone` to the window; /O2 /G6 (`SoundDone` is identical only with /G6), and another object than `sndtrig.c` (/Ob2 there does not inline `InitSoundDone`); written: all 3, identical | 3 |
| 0x5625a0..0x5637f0 | `sndtrig.c` (ours) | sound | strings 0x655a0c..0x655a6c, .data 0x655a04..0x655a08 | SNDTRIG TRIGGERS/DATA/SOUND/SETS, LAYER MEMBERS, ENTRY_FNAMES; the sound banks (`SNDBANK`, `SNDENTRY`, `sound.h`; the '1FWL' banks load their sounds from wave files), the sound sets, their layers and members (`SNDSET`, `SNDLAYER`, `SNDMEMBER`); /O2 /Ob2 /G6 (`FindSound` and `FindSoundSet` are inlined into the functions after them, `# SUBTRACT CPP /Oy-`); `SoundVolume` 0x563790 is `__asm`; written: 18 of 20 functions, 17 identical; near: `PickSetSound` 0x562a90 (one stack slot fewer); todo: `PlayBankSound` 0x562cf0, `LoadSoundSets` 0x563280; U1 pass: `LoadSoundSets` 0x563280 identical; W1 pass: `PlayBankSound` 0x562cf0 written, near (the stack slots of three locals, as `PickSetSound`): the attenuation by distance is an inline `__asm` function whose result is in eax (`Attenuate`), the sounds go to `g_SetPlay` (`SETPLAY`, 8 of 0x18 bytes); `snd_Unknown56ba70` takes `int`s here (`nlib.h` has `char`: P12) | 20 |
| 0x5637f0..0x563ba0 | `fastmem.c` (ours) | C library: memory | strings 0x655a80..0x655a90 | literal cut; _fastmem.txt; communal globals (a C object); known (P12): 15 rows, all identical | 15 |
| 0x563ba0..0x563e90 | `memmgr.c` (ours) | C library: memory | .bss 0xe93708..0xe93708, strings 0x655a98..0x655bd4 | literal cut; "Max Pointers used", mem_DumpStatsToFile, [TEMPMEM]/[SYSMEM]/[MEMMGR]; known (P12): 9 rows, 8 identical, `mem_DumpStats` near (block order) | 9 |
| 0x563e90..0x565020 | `file.c` (ours) | C library: file system | strings 0x655c00..0x655c98 | literal cut; "LOADED FILE: %s", file_Create, file_OpenEx, file_FileSizeEx, file_LoadFileEx, file_RawLoaderEx, file_RawLoadBlockEx; also in dfbhdmed.exe (0x48f8f0); known (P12): 21 functions, 18 identical, 3 near (`file_ReadEx`, `file_SeekEx`: retail keeps the two pff calls apart; `file_LoadFileEx`: registers); the rows 0x564e45 and 0x564f46 are inside `file_RawLoadBlockEx` | 23 |
| 0x565020..0x565200 | `textmgr.c` (ours) | C library: text | strings 0x655cac..0x655cac | literal cut; "TEXTMGR Resource"; known (P12): 5 functions, all identical (`text_Load`: the loops with a pointer and a counter; `text_Find`: the count of its inner loop is a local of the inner block) | 5 |
| 0x565200..0x567550 | `config.c` (ours) | C library: text | .bss 0xf65600..0xf6566c (communal), strings 0x655cc0..0x655d6c | the configuration files (`CFGFILE`, 0x6c bytes, `nlib.h`; the default file `g_Config` 0xf65600, the sort flag 0xf6566c): a text file of labels "[NAME" and keys "KEY=a, b, c", or the same tables compiled into a coded "CBIN" file (each byte XOR the low byte of a key that turns left 7 bits, in inline `__asm`); the parser makes tables of the labels (0x1c bytes), the keys and the values (0x14 bytes each); the readers by label, key and index, as text, integer or float (the names of `chardefs.cpp`: `CfgOpen`, `CfgFindSection`, `CfgGetValue`, `CfgGetFirst`, `CfgGetNext`, `CfgClose`); starts at 0x565200 (the number test); the rows 0x565345, 0x565347, 0x56534f are inside `cfg_CountKeys` 0x565320; flags `/O2 /G6` (`# SUBTRACT CPP /Oy- /Ob2`); known (P12): 27 functions, 17 identical, 10 near (registers, scheduling, stack slots; `cfg_ParseBinary` 0x565e80 the furthest) | 29 |
| 0x567550..0x5679c0 | `input.c` (ours) | C library: input | - | the mouse (`g_Mouse`, 0xf655e0, 0x20 bytes: `mouse_Init` 0x567550 sets it to zero) and the cursor of Windows; known (P12): 12 functions, all identical (`/G6`) | 12 |
| 0x5679c0..0x56a200 | `sysmgr.c` (ours) | C library: game loop | `.data` 0x655d7c..0x655f84, .bss 0xe9370c..0xe93720, strings 0x655f88..0x65644c | "SysMgr sys_DumpException" names it; one object: its initialised `.data` (0x655d7c..0x655f84, before its first literal "Address") and its statics 0xe9370c..0xe93720 (in the order of their names) are used from 0x567d60 to WinMain; the map file reader (0x5679c0..0x568750), the window and its procedure, the timer, WinMain 0x569e60, the exception report; the state of the system is one structure `g_Sys` (0xf654e0, 0xbc bytes, `nlib.h`) and the timer `g_Timer` (0xf655a0); flags `/O2 /Ob2 /G6` (`# SUBTRACT CPP /Oy-`: the wrappers of `str_Set` are identical only with `/Ob2`); known (P12): 31 functions, 22 identical (5 of them below the size that the scorer counts), 9 near (`map_LoadText`, `str_ReadLine`, `str_Hex`, `map_Load`, `map_Add`: the inline decisions and registers; `sys_WndProc`: registers; `sys_DumpStack`; `sys_DumpException`: the order of the locals; `WinMain`: 4 bytes of frame); the SEH filters and handlers 0x5693ce..0x56a16b are rows of the function table (excluded) | 35 |
| 0x56a200..0x56a540 | `keyboard.c` (ours) | C library: input | strings 0x656468..0x656468 | literal cut; "Software Error"; the keys and the queue of key events (`g_Keys`, 0xf64ec0, 0x610 bytes), the lock keys (SendInput through its import thunk: its own prototype); it ends at 0x56a540 (P12: the DirectInput enumeration callback 0x56a540 and the statics 0xe93730.. begin the next object); known (P12): 15 functions, 14 identical, `key_SetToggle` near (registers) | 15 |
| 0x56a540..0x56b940 | `joystick.c` (ours) | C library: input | .bss 0xe93730..0xe9383c, strings 0x656480..0x656480 | one object (P12): the statics 0xe93730..0xe9383c are used from the DirectInput enumeration callback 0x56a540 to 0x56b5b0 (the earlier row `dinput.c` 0x56a540..0x56afe0 is part of it); DirectInput 8 (`DirectInput8Create`, version 0x800) or `joyGetNumDevs`/`joyGetPosEx`; the list of the joysticks (`JOYDEV`, 0x88 bytes and the names), the selected one (0xe9382c), the axes and the bits of the 128 buttons and of the POV hats (0xe937d8); the row 0x56b5b0 (`joy_Update`) goes to 0x56b937 (the row "gap" 0x56b5d9 is its rest); 0x56b940..0x56b980 use only communal globals and the sound code (0x56df40): not joystick functions; flags `/O2 /G6` (`# SUBTRACT CPP /Oy- /Ob2`); known (P12): 15 functions, 12 identical, 3 near (`joy_Add` 0x56aab0: the sum of the size, a register; `joy_SetPov` 0x56a570: retail inlines the bit functions only in some branches; `joy_Select`: registers); `joy_Read` 0x56b180 (the axes `JOYDEV.axis` +0x3c: X, Y, slider 0, Rx, Ry, Rz, Z, slider 1; the flags +0x38 are a DWORD) and `joy_Update` 0x56b5b0 (an inline scale of the axes to -1023..1023 with a dead zone of 0x800) identical | 18 |
| 0x56b940..0x56bbd0 | `audiowav.c` (ours) | C library: sound | .bss 0xf644d0, 0xf64eac..0xf64ebc (communal), strings 0x656488..0x656488 | literal cut; AudioWav; one object (P12): it starts at `snd_Init` 0x56b940 (0x56b960 is `snd_Shutdown`, not joystick code); the calls of the mixer of `_text` (assembly: the arguments in registers, `__asm` blocks between `pushad` and `popad`) and the wave files that it plays (`wav_Load`: the mixer keeps the name at -8 of its sound); known (P12): 15 functions, all identical (`/G6`, `# SUBTRACT CPP /Oy- /Ob2`) | 12 |
| 0x56bbd0..0x56c8e0 | `reverb.c` (ours) | C library: sound, input | `.data` 0x6564a0, .bss 0xe93840..0xe9399c, strings 0x656494..0x656494 | literal cut; Reverb; one object (P12): `reverb_Load` 0x56bbd0 (the reverb file of the sound), then the force feedback of the selected joystick: the DirectInput effects (a constant force by a direction, a periodic force, a shake with an envelope, conditions), a list of the devices that have them (`FFDEV`, 0x40 bytes), pause and start again (`ff_Pause` 0x56c860, which `sysmgr.c` calls; the earlier name `snd_Pause`); it uses `joystick.c`'s selected joystick 0xe9382c and DirectInput 0xe93830 (thus not statics: `g_JoySel`, `g_DirectInput`, and `JOYDEV` is in `nlib.h`); known (P12): 15 functions, 15 identical (`/G6`, `# SUBTRACT CPP /Oy- /Ob2`; `ff_SetSpring` 0x56c440: a spring and a shake that fades, its rest is the row "gap" 0x56c44d), `ff_Open` and `ff_SetShake` near; `ff_Create` 0x56bc50 (the five effects of a device) identical | 19 |
| 0x56c8e0..0x56d4c0 | `pff.c` (ours) | C library: file system | strings 0x6564a4..0x6564e8 | "PFF ENTRIES", pffmgr, "PFF LOADED FILE"; it starts at 0x56c8e0 (P12: the two compare functions of the sorted entries, the callbacks of its `qsort` and `bsearch`); the archive (`PFF`, 0xbc bytes, `nlib.h`): the header (`PFFHEADER`), the entries (`PFFENTRY`, 0x24 bytes, sorted by name in capitals), the files with the flag 1 coded (XOR the low byte of the key 0x312a4ce that turns left 7 bits, inline `__asm`); flags `/O2 /Ob2 /G6` (`# SUBTRACT CPP /Oy-`: `pff_LoadFile` inlines `pff_Open`, `pff_Seek` and `pff_Read`); the rows "gap" 0x56cceb, 0x56d0eb, 0x56d294, 0x56d442 are the rest of the function before them; also in dfbhdmed.exe (0x4903c0); known (P12): 12 functions, 11 identical, `pff_Exists` near (retail keeps two stores of the error flag) | 10 |
| 0x56d4c0..0x56de50 | `pcx.c` (ours) | C library: images | .bss 0xf64540..0xf64ea0 (communal), strings 0x6564f8..0x65652c | literal cut; "Pcx loadimage", "PCX Image"; one object (P12): the .pcx files (8 bits, run length coded in `__asm` blocks, the palette at the end) and the .bmp files (8 or 24 bits, upside down), made into pixels of 8, 16 or 32 bits by shifts of the screen's format (0xf64e60..0xf64e8c); it ends at 0x56de50 (`dsound.c` starts with DirectSoundCreate there: the .bss 0xe9399c..0xe939b0 is its); known (P12): 12 functions, 4 identical (`/G6`, `# SUBTRACT CPP /Oy- /Ob2`; `pcx_Header`: `<<=` for the size), 8 near | 14 |
| 0x56de50..0x56e4b0 | `dsound.c` (ours) | C library: sound | .bss 0xe9399c..0xe939b4, `.data` 0x656538, .bss 0xf64480..0xf64524 (communal), strings 0x65653c..0x656568 | literal cut; "DirectSound unable to create Primary/Secondary buffer"; one object (P12): it starts at `dsound_Open` 0x56de50 (DirectSoundCreate; a split in `progress/extent-splits.csv`: the row 0x56ddd0 had it) and ends at 0x56e4b0; the device, the primary buffer (mode 1, in the format of the mixer: `WAVEFORMATEXTENSIBLE` when not 2 channels) or a looping secondary buffer of 0x20000 bytes (mode 2), and the fill of the free part of the buffer by the mixer's `mix_Fill` (0x60c380) at each timer tick (`dsound_Update` 0x56dfb0, which `sysmgr.c` calls); the mixer's format (rate, block size, mode, channels) is data of `_text` (0x60d9e8..0x60d9f8); known (P12): 7 functions, all identical (`/G6`, `# SUBTRACT CPP /Oy- /Ob2`) | 6 |
| 0x56e4b0..0x56f190 | `memmap.c` (ours) | C library: memory | `.data` 0x656598..0x6565a0, strings 0x6565a4..0x6567d8 | literal cut; the memory map dump ("# USED $%8.8lx", "# FREE"); one object (P12): `mm_Init` 0x56e4b0 (an `__asm nop` makes its frame) to `mm_SetName` 0x56f160; the heap (`HEAP`, 0x7c bytes) and the header of a block (`MEMBLOCK`, 32 bytes) in `nlib.h`: each block is in the list by address and in the list of the used or of the free blocks; the default name and prefix (0x656598, 0x6565a0) point to a "" at 0x71e014 (`g_NoText`, a C++ object's); flags `/O2 /Ob2 /G6` (`# SUBTRACT CPP /Oy-`; `#pragma auto_inline(off)` around `mm_Alloc`: `mm_Realloc` inlines `mm_Free` only); 0x56f190..0x56f1ea are the import thunks of IBrowse.dll and 0x56f1f0 (statics 0xe939b8, a function pointer 0xe939c0) is another object; known (P12): 12 functions, 10 identical, 2 near (`mm_Dump`: the ends of its three loops; `mm_Realloc`: registers) | 29 |
| 0x56f1f0..0x56f250 | `extcall.c` (ours) | C library | .bss 0xe939b8..0xe939c4 | one object (P12): `ext_Call` 0x56f1f0 (its statics 0xe939b8 and 0xe939c0: a flag and a function that nothing in the image sets, thus the call gives -1); the game calls it 31 times (0x49a2d5..0x4b4056) with (a handle, a number, 0); the file name is ours; known (P12): 1 function, identical (no `/G6`) | 1 |
| 0x56f250..0x56f560 | `string.c` (ours) | C library: menus | .bss 0xf663bc..0xf663c8 (communal), strings 0x6567dc..0x6568a4 | [STRING_RESOURCE], [STRING]; one object (P12): init 0x56f250, destroy, add 0x56f290 (the call from the parse 0x56f2e0, the pattern of the primitive files; the earlier row `strres.c` 0x56f2e0..0x56f4c0 is part of it), parse, destroy all, find; the strings of a text resource of textmgr.c (`STRINGPRIM`, 0x2c bytes: the position of "{hot}"); flags `/O2` (`# SUBTRACT CPP /Oy- /Ob2 /G6`); known (P12): 6 functions, 5 identical, `string_Parse` near (retail does not rotate a loop) | 6 |
| 0x56f560..0x56fe00 | `menures.c` (ours) | C library: menus | strings 0x6568d4..0x6569ac | literal cut; the primitive type names (SPRITE, CURSOR, SOUND, LIST, FONT), "Menu resource file", SSTART..SNEWSCREEN, NO_SOUND; one object (P12): the init and the end of all the primitives (`mnu_Init` 0x56f580: 800 x 600 is the scale of the resource files), the parse of a block by its type (`mnu_ParseBlock` 0x56f6a0; `MNUBLOCK` +0 is the type), the load of a file (`mnu_Load`, through the token parser), the update and the draw of each frame, `mnu_Alloc`, the sounds of [SOUND] (the bank of `LoadSoundBank`, the play function of the game); communal globals (a C object); the row 0x56f75c is inside `mnu_ParseBlock` (it ends at 0x56f8de); flags `/O2` (`# SUBTRACT CPP /Oy- /Ob2 /G6`); known (P12): 21 functions, all identical | 21 |
| 0x56fe00..0x570ac0 | `screen.c` (ours) | C library: menus | strings 0x6569b8..0x656be4 | [SCREEN]; its init at 0x56fe00 and its parse 0x56fe70 open it (the pattern of the primitive files); one object (P12): an item of a screen for each pair of the block (`SCREENITEM`, 0xd8 bytes, `nlib.h`: windows, cursor, scroll lists, music, button groups and the callbacks INIT, UNINIT, PUMP, RENDER, BMS, CINE); `screen_Bind` 0x570800 gives the callbacks of the game by their names, `screen_Open` 0x5704b0 and `screen_Close` 0x570720 start and stop the items; the destroy function of the items is an empty function (0x5382e0); flags `/O2` (`# SUBTRACT CPP /Oy- /Ob2 /G6`); the rows 0x56fe66 and 0x5705f4 are inside the functions before them; known (P12): 11 functions, 10 identical, `screen_Open` near (retail keeps `g_ScreenChanged` in a register through its first loops) | 14 |
| 0x570ac0..0x570fb0 | `wnd.c` (ours) | C library: menus | strings 0x656c1c..0x656c64 | ZORDER, [WND]; its init 0x570ac0 opens it; known (P12): 13 functions, all identical (no `/G6`) | 13 |
| 0x570fb0..0x573880 | `button.c` (ours) | C library: menus | .bss 0xe939c8..0xe93a84, strings 0x656c98..0x656ed0 | literal cut; *_CALLBACK, [BUTTON]; its init 0x570fb0 opens it (P12); one object to 0x573880 (P12: the earlier row `hotstr.c` is part of it: its literal "char* Hot string" 0x656ed0 follows the last literal of `button.c` without a gap, and `button_DrawAll` 0x5730f0 calls `button_DrawRect`, `button_TextPos` and `button_DrawText`); `g_ButtonFocus` 0xe93a68 is its first global; the buttons (`BUTTONPRIM`, 0x33c bytes, `nlib.h`: the names of the callbacks, the sounds, PARAM1/2, the flags LEFT..CHECKBOX, the state +0x310, the hot key +0x32c (VK_ESCAPE/VK_RETURN for [ESCAPECB]/[ENTERCB]), the group +0x338, its bit 31 a linked group); `hot_Layout` 0x572ea0 gives the rectangle and the place of the hot key ("{hot}" of the string); the four vertices of the filled rectangle (`button_DrawRect` 0x571000) are a local static (0xe939c8, 4 x 0x28 bytes); `g_ButtonKeyFunc` 0xe93a80 (the game sets it to 0 at 0x4e2598) takes the keys first; `button_Reset` 0x5737e0 (called by `screen_Open`); known (P12): 20 of 22 rows written, 17 identical (no `/G6`), `button_TextPos` 0x571120, `button_DrawText` 0x5713b0 and `button_Keys` 0x572ca0 near (registers, the order of the loads; the loops of `button_Keys`); W4 pass: `button_UpdateAll` 0x572670 (the mouse on the buttons; two statics after `s_Buttons` and the communal widths `g_TextWidths`) and `button_DrawAll` 0x5730f0 (a buffer of 255 bytes; two statics of 32 in `.data` 0x656c90) written, near | 22 |
| 0x572ea0..0x573880 | (part of `button.c`) | C library: menus | strings 0x656ed0..0x656ed0 | P12: `hot_Layout` 0x572ea0, `button_DrawAll` 0x5730f0, `button_Reset` 0x5737e0 (see `button.c`) | 3 |
| 0x573880..0x574240 | `font.c` (ours) | C library: menus | .bss 0xf65cec (communal), strings 0x656ee4..0x656f3c | NORM_BG/DIS_FG, [FONT]; its init 0x573880 opens it; it ends at 0x574240 (P12: `font_PrintEx` 0x574150 has a jump table to 0x574240; the row 0x574159 is inside it); the text functions over GLib2's fonts: draw (`font_DrawEx`: the position of the 800 x 600 screen, scaled), size, lines in a box, draw in a box (MULTI_*), print by state and alignment; known (P12): 15 functions, 13 identical (no `/G6`), `font_Lines` and `font_DrawWrap` near (registers) | 21 |
| 0x574240..0x575210 | `text.c` (ours) | C library: menus | `.data` 0x656f6c..0x656f74, .bss 0xe93a84, strings 0x656f74..0x657048 | literal cut; MULTI_*, [TEXT]; one object (P12): its init `txt_Init` 0x574240 (the pattern of the primitive files); the prefix is `txt_` (`text_` is `textmgr.c`'s); the texts (`TEXTPRIM`, 0xd8 bytes, `nlib.h`) and the line of text entry (`g_TextEntry` 0xe93a84: cursor, selection, the clipboard, undo with ctrl+Z, escape and enter callbacks, a blinking cursor of `.data` 0x656f6c/0x656f70); known (P12): 23 functions, 22 identical (no `/G6`), `txt_Keys` near (VC6 saves esi and edi after the first tests) | 18 |
| 0x575210..0x576400 | `scrollbar.c` (ours) | C library: menus | .bss 0xe93a88..0xe93a8c, strings 0x657088..0x657140 | literal cut; [SCROLLBAR]; its init 0x575210 opens it (P12); the styles of [SCROLLBAR] (`SCROLLSTYLE`, 0xb4 bytes, a list of their own from the static 0xe93a88) and the scroll bars that a screen opens between two buttons (`SCROLLPRIM`, 0xb0 bytes, `nlib.h`); `scroll_Split` 0x575530 ends at 0x5755c9 (the row 0x57555d is inside it); known (P12): 16 functions, 12 identical (no `/G6`), `scroll_Open` and `scroll_DrawAll` 0x576090 near (registers); `scroll_UpdateAll` 0x575d70 (the mouse: a drag of the thumb) identical; it reads `button.c`'s lock `g_ButtonLock` 0xe93a6c | 17 |
| 0x576400..0x577120 | `image.c` (ours) | C library: menus | `.data` 0x6571c0..0x657ce8, strings 0x657d2c..0x657e1c | literal cut; STANDARD, [IMAGE]; its init 0x576400 opens it; one object (P12): the table of GLib2's material flags by name (`.data` 0x6571c0, 0x44 bytes each), the images (`IMAGEPRIM`, 0xcc bytes, `nlib.h`: a .tga or .pcx file in GLib2 frames, kept between screens, or an image that the game draws through its callbacks INITCB, UNINITCB, RENDERCB), `image_Parse` 0x576a00 and the two draw functions (the earlier row `list.c` 0x576a00..0x577120 is part of it: CELL_HEIGHT, RENDERCB and CELLS are keys of [IMAGE]); known (P12): 15 functions, 12 identical (no `/G6`), `image_Parse`, `image_Draw`, `image_DrawImage` near | 11 |
| 0x576a00..0x577120 | (part of `image.c`) | C library: menus | strings 0x657df0..0x657e1c | P12: `image_Parse` 0x576a00, `image_Draw` 0x576ce0, `image_DrawImage` 0x576f00 (see `image.c`) | 3 |
| 0x577120..0x577570 | `cursor.c` (ours) | C library: menus | .bss 0xe93a8c..0xe93a90, strings 0x657e24..0x657e50 | [CURSOR]; init, add and parse at 0x577120 (the pattern of the primitive files); known (P12): 13 functions, 13 identical (`cursor_MakeImage` 0x5774e0: an image of the menus for a picture of the game, called from 0x4e225b); 0x577430 (`cursor_Hide`) was inside the row 0x5773b0: a split in `progress/extent-splits.csv` (P12), and `cursor_Draw` 0x5773b0 is now identical | 14 |
| 0x577570..0x5779e0 | `elements.c` (ours) | C library: menus | strings 0x657e80..0x657e88 | TYPE, [ELEMENTS]; also the lists of named primitives (`prim_Find`, `prim_Add`, `prim_Destroy`); known (P12): 10 functions, all identical | 10 |
| 0x5779e0..0x577e20 | `sprite.c` (ours) | C library: menus | strings 0x657eb4..0x657ee8 | RATE, [SPRITE]; known (P12): 10 functions, all identical | 10 |
| 0x577e20..0x577fe0 | `rgb.c` (ours) | C library: menus | strings 0x657f18..0x657f48 | BLUE, [RGB]; known (P12): 5 functions, all identical | 5 |
| 0x577fe0..0x578440 | `token.c` (ours) | C library: text | strings 0x657f74..0x65808c | literal cut; the token parser ("Starting MN2 Parse", "Unexpected new line in quoted string", "Expected '{' got '%c'"); one function, `token_Parse` 0x577fe0 (P12): blocks "TYPE NAME { KEY = VALUE; ... }" with quoted strings and // comments, each block (`MNUBLOCK`, at most 256 pairs) to the function of `mnu_Load`; a state machine of five states (a `switch` with a jump table to 0x578440); known (P12): near (registers: retail keeps the token and the quote flag on the stack); flags `/O2` (`# SUBTRACT CPP /Oy- /Ob2 /G6`: closer than with `/G6`) | 1 |
| 0x578440..0x5a89a0 | (d3dx8.lib) | middleware | - | D3DX 8: d3dxmath.obj's WithinEpsilon to inflate_fast; known | 866 |
| 0x5a89a0..0x5aa7e0 | `glib.cpp` (ours) | GLib2 | .bss 0xe94898..0xe96840 | XCU block 0x5a89b0 (6 empty ctors, 2 with destructors: `g_IB` 0xe966f8, `g_VB` 0xe96710); `.bss` from 0xe947f0 (the static vertices of `Ghw_DrawRect` and their guard 0xe94890); the interface `Ghw_*` of GLib2 for the game: the window and the device, the scene, the creation of the textures and the materials, the 2D drawing (`glib.h`); probable; flags: /O2 /Ob2, no /Oy- and no /G6 (`# SUBTRACT CPP /Oy- /G6`); the API has C++ linkage (its `new` expressions have unwind state); 0x5a9458 is not a function (inside `Ghw_TestDevice` 0x5a9410, which inlines the device restore of `Ghw_Reset`); `Ghw_SetAlphaRef` 0x5a9d60 negates the reference before the first call and has one call of D3DRS_ALPHAREF after the if/else (the compiler copies it into both branches); written: 43 functions, 39 identical; near: `Ghw_Init`, `Ghw_DrawPrimitive`, `Ghw_DrawIndexed` (registers, stack slots, block order); the row 0x5a89a0 (6 bytes) is the import thunk of `DirectInput8Create` (`jmp *0x611020`, dinput8.lib), not code of ours; V8 pass: the row 0x5a89a0 is not a function of the game: it is the import thunk of `DirectInput8Create` (dinput8.lib, the end of the libraries before GLib2) | 55 |
| 0x5aa7e0..0x5aafe0 | `gsnap.cpp` (ours) | GLib2 | .bss 0xe96848..0xe96848, strings 0x65bc6c..0x65bc6c | literal cut; "Taking Snapshot"; uncertain; the snapshot of the back buffer (`Ghw_Snapshot` 0x5aa7e0: rect, out, count, mode; the pixels go through `g_GammaRamp`; W4 pass: near), the blend modes and their fog states (`GFOG` in `glib.h`), the fog, the device pointer; the rows 0x5aae50 and 0x5aaf09 are not functions (inside `Ghw_SetFog` 0x5aadf0); flags as `glib.cpp`; written: 7 of 8 functions, 5 identical; near: `Ghw_SetBlendMode` (the padding before its jump table), `Ghw_SetFog` (registers) | 7 |
| 0x5aafe0..0x5abd10 | `gversion.cpp` (ours) | GLib2 | strings 0x65bc80..0x65bcbc | XCU block 0x5aafe0 opens it; "Mismatched GLib version!", GLib2, "Setting Gamma"; probable: it ends at 0x5abd10, not at 0x5ab270: `dfbhdmed.exe` has `Ghw_SetGammaRamp` (0x5ab270), `Ghw_StatSub` and `Ghw_StatAdd` (0x5abcb0, 0x5abce0) directly after its copy of `Ghw_Startup` (0x4843f0..0x484540, the functions between them that it does not call are not linked), and "Setting Gamma" directly after "GLib2"; its GImage functions are in another place (0x48ade0..); `Ghw_GetInterface` (0x5ab000) fills the game's table of 49 function pointers (version 3; `GHWAPI` in `glib.h`; slot 1 is a `return 0` that the link folded into 0x44dbe0) and has C linkage (menures.c calls it); the other functions: the wrappers of the hardware object `g_Ghw`, the gamma ramp, the materials with texture stages (`GSTAGEDESC`/`GPERM` in `glib.h`: their copy is member by member), the size and pixels of a texture, the memory counts (`g_Stat`, glib.cpp's .bss 0xe94eb0); the row 0x5ab21c is not a function (inside 0x5ab210); flags as `glib.cpp`; written: all 26 functions, 26 identical (the XCU initialiser 0x5aafe0 is not written) | 26 |
| 0x5abd10..0x5acf70 | `gimage.cpp` (ours) | GLib2 | .bss 0xe96850..0xe96c60, strings 0x65bcbc..0x65bdcc | GImage, "QA - Please include the following", "GImage semaphore error!!"; probable (see `gversion.cpp`); `GImage` (type 3 of `GObject`) cuts its 32-bit pixels into tiles (`GIMAGETILE`) of the largest power-of-two textures that the device allows; `GImage::IsValid` (0x5abd60) shows a message box for a NULL handle and for an unknown handle (the first two times only); the functions that the game's C files call (C linkage, `glib.h`): `GImage_CreateTexture` 0x5ace40, `GImage_Draw` 0x5ace80, `GImage_DrawScaled` 0x5aceb0, `GImage_DrawFrame` 0x5acef0, `GImage_CreateFrames` 0x5acf30: each keeps its caller's return address and the image (0xe96c58, 0xe96c54) with `__asm`, thus they have frame pointers; `GColor` (0x41a7a0, folded with the game's `CColor`) has an inline copy constructor; `GetTileSize` (0x5ac2f0) is not `static` (a static one is inlined into `Create`); `m_Width`/`m_Height` are unsigned (the `fidiv` of `Draw`); the row 0x5ac419 is not a function (inside `Draw` 0x5ac3c0); 0x5ace10 is `GImage_DestroyAll` (it deletes the images; it is not GFont's); the C functions `GImage_New` 0x5acd30, `GImage_SetName` 0x5acda0 (it does nothing) and `GImage_Delete` 0x5acdc0 keep the caller as the others do; `DrawFrame` and `DrawScaled` have a retail bug in the search of the row of tiles (docs/RETAIL_BUGS.md); written: 18 of 19 functions, 17 identical; near: `GImage_DestroyAll` (retail keeps the NULL test of the delete); W4 pass: `DrawScaled` 0x5ac820 near (it draws a frame on a quad of four points, clipped by gtexture.cpp's `ClipTriangle` 0x5b75a0, with `Ghw_DrawIndexed`; it returns int) | 19 |
| 0x5acf70..0x5af170 | `gfont.cpp` (ours) | GLib2 | .bss 0xe96c68..0xe9bc6c, strings 0x65bde8..0x65bdf0 | starts with the constructor and destructor of GFont (0x5acf70, 0x5acfb0); literal cut; GFONT%8X, FNT0, CreateDIBSection, CreateFont; probable; `GFont` (type 6 of `GObject`, 0x1314 bytes, `glib.h`): the characters 0x20..0xff of a Windows font drawn with GDI into a 1024x1024 bitmap (`Create` 0x5ad4a0), made thicker (`GrowPixels`), given a shadow and made smaller (`ShrinkPixels`) into pages of 256x256 textures (`Filter` 0x5ad320), or read from a font file ("FNT0", `GFONTFILE`, `Load` 0x5acff0); the tags of a text (`<b>`, `<u>`, `<i>`, `<cRRGGBB>`, `<co>`, `<tN>`, `<-x>`: `ParseTag` 0x5add50, `GTEXTSTATE`); the functions of the game's C files have C linkage and P12's names (`nlib.h`): `GFont_New` 0x5af020, `GFont_Delete` 0x5af080, `GFont_Load` 0x5af0a0, `GFont_Draw` 0x5af0b0, `GFont_Measure` 0x5af0f0, `GFont_CharSize` 0x5af110, `GFont_SetTab` 0x5af130, `GFont_Free` 0x5af160; the row 0x5af145 is not a function (inside 0x5af130); flags as `glib.cpp`; `BlendGlyph` 0x5aee60 (the software draw of one glyph into `m_Buf`: the products of the blend are kept as in retail, also its mask 0xff0000ff of the red part; the order of the two pointer steps of the row decides their stack slots); written: 21 of 27 rows, 15 identical (and 1 small); near: `GrowPixels`, `ShrinkPixels`, `GetCharSize`, `GetTextSize`, `ParseTag` (registers, the address of a glyph); W4 pass: `Create` 0x5ad4a0 near; V8 pass: `Draw` 0x5adfc0 written, near (the frame of its vertex temporaries); it is one function to 0x5aea34: the row 0x5ae0e0 is inside it; its static vertices are two objects of a class with an empty destructor (`GVERTEXARRAY`: the atexit functions 0x5aea40, 0x5aea50 are only `ret`), and its line of text is a structure (`GTEXTLINE`: retail loads the text and the place again after each store of a character), the software draw of a text 0x5aea60 (it calls `BlendGlyph`) | 27 |
| 0x5af170..0x5afcd0 | `gsysinfo.cpp` (ours) | GLib2 | .bss 0xe9e560..0xe9eec4, strings 0x65c764..0x65c888 | XCU block 0x5af170 opens it; literal cut; the CPU and memory report (GetSystemInfo); probable; the XCU initialiser 0x5af170 is that of `g_Ghw` (0xe9e560, 0x960 bytes: the inline constructor of `GHW` clears it, its inline destructor 0x5af190 is empty), thus `g_Ghw` is defined here; the speed of the CPU (0x5af1a0: `rdtsc` against `QueryPerformanceCounter`, kept in 0xe9eec0) and `GHW::LogSysInfo` (0x5af3b0); flags as `glib.cpp`; `GetCpuSpeed` 0x5af1a0 (Intel's method: cpuid + rdtsc in `__asm` against 1/10 s of `QueryPerformanceCounter`; the cost of cpuid + rdtsc `g_RdtscOverhead` .data 0x65c760; the result is rounded up to MHz); written: the initialiser (identical) and `GetCpuSpeed` (near: the layout of its stack frame); todo: `LogSysInfo` 0x5af3b0 (cpuid in `__asm` with switches on the cache descriptors); V8 pass: `GHW::LogSysInfo` 0x5af3b0 written, near (the stack slots of the copies of the registers of `cpuid`; `pushad`/`popad` in the `__asm` blocks, `pusha` gives the 16-bit form) | 4 |
| 0x5afcd0..0x5b23c0 | `gdevice.cpp` (ours) | GLib2 | .bss 0xe9e098..0xe9e564, strings 0x65c890..0x65ceb4 | literal cut; "Error: Could not create Direct3D", CreateDevice, "Resetting device", GHW.TXT, the workarounds; ValidateDisplayMode; probable (several files); `GHW` (`g_Ghw` 0xe9e560, 0x960 bytes, `glib.h`; `m_pp` ends at +0x3c, the GUID of the adapter is +0x44, the OS +0x54, the adapters +0x58): `Create` 0x5afcd0 (the OS version, "dpnhpast.dll" as the test of DirectX 8.1, the adapters to the log), the adapters, the reset of the device (`Restore` 0x5b06b0 calls the game's callback +0x958, the fonts, the cube textures and the targets; `Reset` 0x5b06d0 then calls +0x95c), the log file `ghw.txt` (`Log` 0x5b0780: "<GUID>", "<BREAK>"); the identifiers of the adapters and the OS version are globals of this file (0xe9cc08, 0xe9dc68, 0xe9e098, 0xe9e4c8); the vertex and index buffers that are filled again from the start (`GVertexBuffer`, `GIndexBuffer` 0x5b1e00..0x5b23c0: `Lock`, `LockAll`, two `Unlock`); the rows 0x5aff99 and 0x5b004e are not functions; flags as `glib.cpp`; `GHW::GetTexOption` 0x5b09a0 (it returns +0x9c; not inline, `GTexture::InitFromMemory` calls it); `ValidateDisplayMode` 0x5b1180 (the tables of formats `GDISPFMT` .data 0x65be10, 0x65bf08, 0x65c0a0 and of the cards with known problems `GCARDFIX` 0x65c6c0, `GMODEFIX` 0x65c330..0x65c6c0; 0x65c16c..0x65c330 is not written yet) and `GetCaps` 0x5b13e0 (the D3DCAPS8 to `GHWCAPS`; it inlines `CheckAAModes`, which writes through a pointer); written: 27 of 31 rows, 25 identical; near: `Log` (the stack adjustments of its last calls), `ValidateDisplayMode` (the target of one jump to a shared `return -1`); todo: `Init` 0x5b0050, 0x5b09b0 (the workarounds of the devices: a switch on the device ids with a byte table); W4 pass: `Flush` 0x5b1750 near (registers; it returns int; the first state is D3DRS_ZWRITEENABLE); V8 pass: `GHW::Init` 0x5b0050 and `GHW::SetWorkarounds` 0x5b09b0 (the vendors and drivers with known problems; its GUIDs and forced permutations are .data 0x65c16c..0x65c330) written, near (registers); the GUID tests are four dword compares (objbase.h's `==` is a `memcmp`); the line buffers .bss 0xe9ca04 and 0xe9cb08 and the adapter identifier 0xe9c5d8 are defined here | 31 |
| 0x5b23c0..0x5b5060 | `gpermute.cpp` (ours) | GLib2 | .bss 0xe9e634..0xecd078, strings 0x65cee4..0x65cf70 | XCU block 0x5b23c0 opens it; literal cut; "Override 0..3", "Forced Permutation Match"; probable; `GMaterial` (type 2 of `GObject`, `glib.h`; list 0xecc868): its four textures (or four of the 32 textures `g_StageTex` 0xe9f728), its lighting (`m_44`), the texture coordinates of its stages (`GMaterial_Draw2D` 0x5b2bd0: C++ linkage), `Select` 0x5b2d80 (it sets the render state fields of `g_Ghw` +0xc0..+0x100 for `GHW::Flush`); the table of the different stage descriptors (`GPERMENTRY`, 1024 of 0xb4 bytes at 0xe9f868, their count 0xe9f864; `SetBlend` and `SetPermutation` inline the search, `SetAlpha` calls `FindAlphaPermutation` 0x5b2ed0, which is after it and not inlined: `#pragma auto_inline(off)`, as in the objects of cl 8799, but SP4 gives the same code); the overrides of `Ghw_SetStageOverride` are `g_Ghw` +0x158/+0x558 (2..5 the textures, 1 the alpha reference, 6 the blend); the rows 0x5b25eb and 0x5b2b6c are not functions; flags as `glib.cpp`; `GetOverridePermutation` 0x5b4850 (the blend states of the override modes 0..13); `SelectPermutation` 0x5b3110 puts the stages on the device (only stage 1 has the ARG0 states) and keeps them in 0xe9f7c8; `MakePermutation` 0x5b3500 (a forced permutation of `GHW::m_pForced` +0x7c, `GFORCEDPERM`, else the first combination of the override, colour (`GetColorPermutation` 0x5b4410) and alpha (`GetAlphaPermutation` 0x5b49e0) modes that `ValidateDevice` accepts; its static descriptor has an empty destructor 0x5b3760; the code of the combination is a variable set before `SelectPermutation`, else the compiler does not keep its parts in induction variables); `GetColorPermutation` 0x5b4410 (an if chain on the mode, bits 4..7 of the blend, and on the alternative n; the stores are `(&p->stage0)[stage].state[k]`: a pointer to the stage gives other addresses; compiled alone, the merge of its equal blocks differs from retail, in the whole file it is the same); `GetAlphaPermutation` 0x5b49e0 (the same for the alpha states 4, 6, 7 and the mode in bits 8..13; the source masks the blend in place, `blend &= 0x3f00`); written: 30 of 42 rows, 27 identical; near: `Set44` 0x5b27a0 (not checked: the overload), `SetStageStates` 0x5b2b30 (the widening of a byte), `GMaterial_ResetStates` 0x5b3090 (the order of stores); todo: `MakeAlphaPermutation` 0x5b3770 (seven nested loops of the modes of two stages), 0x5b5060; it ends at 0x5b5060 or before: 0x5b5060..0x5b5330 are `GTarget`'s (gtarget.cpp); V8 pass: `MakeAlphaPermutation` 0x5b3770 written, near (stack slots) | 42 |
| 0x5b5060..0x5b6e00 | `gtarget.cpp` (ours) | GLib2 | .bss 0xecc870..0xecd09c, .data 0x65cf90..0x65d0ac, strings 0x65cfb0..0x65d050 | literal cut; GTarget::Select, GTarget::GetSnapshot; probable; it starts at 0x5b5060 (the destructor of `GTarget`) or before (not proven); `GTarget` (type 5 of `GObject`, list 0xecd090; its inline constructor is in `GTarget_New` 0x5b5850 and `GTarget_NewDepth` 0x5b58e0) and `GEnvCube` (type 4, list 0xecd098): the textures and the cube textures that the device draws into and their depth surfaces (the formats to try are in .data 0x65cf90, 0x65d08c), the save and restore of the target of the device (`Ghw_SaveTarget` 0x5b5280, `Ghw_RestoreTarget` 0x5b52c0), their loss and remaking at a reset; the functions of the game have C linkage (`glib.h`); `Ghw_StatAdd` and `Ghw_StatSub` (gversion.cpp) have C linkage: the constructor of `GEnvCube` calls one and has no unwind state; flags as `glib.cpp`; `GetSnapshot` 0x5b5500 (the pixels of 16 bits to 32 bits, `PIXEL565`/`PIXEL555`); written: 19 of 23 rows, 18 identical; near: `GetSnapshot` (the stack frame only); todo: 0x5b5a70 (a destructor that only calls `~GObject`); W4 pass: `GEnvCube::Fill` 0x5b5ce0 (a normalisation cube map; `fstcw`/`fldcw` in `__asm`), `FillLights` 0x5b6230 (lights of 0x18 bytes) and `Render` 0x5b6880 (one face for each call) written, near | 23 |
| 0x5b6e00..0x5b8900 | `gtexture.cpp` (ours) | GLib2 | .bss 0xecd0e8..0xecd834, strings 0x65d0ac..0x65d0ac | XCU block 0x5b6e00 opens it; literal cut; GTexture::InitFromMemory; probable; it ends at 0x5b8900, not at 0x5b8960: `GObject`'s constructor and destructor (0x5b8900, 0x5b8940) use the counts of `GObject_Report` (0xecd934..0xecd97c, gobject.cpp's); `GTexture` (type 1 of `GObject`, list 0xecd824): the memory counts (0xecd828..0xecd830), the list and its search by name, the copy of the pixels of a level through a system-memory texture of D3DX (`GetPixels` 0x5b8770); flags as `glib.cpp`; `Ghw_SetClipRect` 0x5b6e30 and the clip of a line of 2D vertices at an edge (`GCLIPVERTEX`, 0x5b6e60..0x5b74b0, eight functions); the destructor 0x5b78e0 of a second kind of texture (list 0xecd618, memory count 10; `GUserTexture`, its name is not known); `BoxFilter` 0x5b7bc0 and `Reduce` 0x5b7d30 (the halves of the pixels for the flags and the largest size); `SetLod` 0x5b7b30 copies 32-bit pixels (its argument) into the first level and filters the others; `InitFromFile` 0x5b81b0 loads with D3DX; `Create` 0x5b7e30 (16-bit formats when `g_Ghw` +0x98 is set); the clips of a polygon at the four edges (`ClipPolyLeft` 0x5b71e0 .. `ClipPolyBottom` 0x5b74b0: `count = 0` comes before the first vertex, else the count gets a parameter's stack slot) and of a triangle at the clip rectangle (`ClipTriangle` 0x5b75a0: the static vertices 0xecd0e8 and indices 0xecd5e8/0xecd5f8; the clip rectangle is four floats); the u and v of the clips of a line are `t * (b->u * b->rhw) + s * a->u * a->rhw` (other associations change the code; the order of the terms does not); `CreatePaletted` 0x5b7fe0 (8-bit pixels and a palette of RGBQUAD, or a grey ramp, loaded with D3DX into a 32-bit texture; `Ghw_CreatePalettedTexture` 0x5a99d0 calls it; `surf` and the loop counters have block scopes, else the counter of the palette loop gets its own stack slot); written: 28 of 31 rows, 19 identical; near: `ClipLeft`, `ClipRight`, `ClipTop`, `ClipBottom` (retail computes t * b->rhw before s * a->rhw, in every source order tried), `ClipTriangle` (registers), `Reduce` (registers, the loop), `InitFromFile` and `Create` (retail keeps a test of flag 0x100000 whose two formats are the same; no revision 8168..9044 keeps it); todo: `InitFromMemory` 0x5b8280 | 31 Round N3: `ClipLeft`, `ClipRight`, `ClipTop` and `ClipBottom` identical (parentheses). |
| 0x5b8900..0x5b8cd0 | `gobject.cpp` (ours) | GLib2 | .bss 0xecd834..0xecd97c, strings 0x65d0f0..0x65d3cc | literal cut; "All objects have been deallocated", the class names (GMaterial, GEnvCube, GTexture, GTarget), the D3DFMT names, c32_d32; probable; it starts with `GObject`'s constructor and destructor (0x5b8900, 0x5b8940: the counts of each type 0xecd934, the serial number 0xecd974, the total 0xecd978); `GObject_Report` 0x5b8960 calls `GObject_TypeName` 0x5b89d0, which is after it and not inlined (`#pragma auto_inline(off)`); the names of the D3D formats (0x5b8a30, the cases in the order of `d3d8types.h`) and of the depth modes (0x5b8c60); flags as `glib.cpp`; written: all 6 functions, 6 identical | 6 |
| 0x5b8cd0..0x5baaf0 | `gateapi.c` (ours) | in-game browser interface | `.data` 0x65d3f0..0x65dcb0, .bss 0xecd97c..0xecdb98 (static), communal 0xf664e0 | the code that dfbhdlc.exe does not have (0x5b8cd0..0x5baaf0): one C object of cl 8966 (dfbhdlc.exe has 39, not 40); GATEAPI; the tokenizer 0x5b8d60 is also in IBGL.dll; proven; flags: plain /O2 (no frame pointers; /G6 changes the order of `gate_StrEqual`; no automatic inlining: `gate_IsRunning` is called), as the network library; contents: the text functions (lines, tokens, the constants `'c'`, `$1f`/`0x1f`/`1fh`, `017`/`17o`, `%101`/`101b`, `17`/`17d`, the IP address), the requests `GATEREQ` (a thread sends the text to host:port over UDP after each interval until the reply comes or the time-out passes; `gate_GetVar` reads the reply's lines `VAR name value`), the UDP sockets `GATESOCK` (a list of options), the Winsock error names (0x65d7f8, through dplay.cpp's `dplay_FindError`), the CRC-32 datagrams (as socket.cpp: the same table again at 0x65d3f8) and the code of the texts (key "GATEAPI": a hash of the key seeds a 16-bit generator, multiplier 0x4b05731 at 0x65dcac); the rows 0x5b979e, 0x5b9fcf and 0x5ba2e8 are not functions (inside 0x5b96f0, 0x5b9fa0, 0x5ba2d0); written: all 48 functions, 41 identical; near: `gate_ReadLine`, `gate_Tokenize`, `gate_Open`, `gate_Pack`, `gate_SockOpen` (registers), `gate_Unpack` (as socket_Receive), `gate_Startup` (retail has 4 bytes more of locals than WSADATA); the names of the 8 statics give their retail order (found by compiling 198 candidate names in one file: the order of a set of names does not change when other names are added); the tables of `.data` are in the retail order, the string literals are COMDATs | 50 |
| 0x5baaf0..0x5bb2a0 | `netapi.cpp` (ours) | network library | `.data` 0x65dcb0..0x65dcf4, .bss 0xecdb98..0xecdc28, strings 0x65dcf4..0x65dcf4 | XCU 0x5baaf0 (object with destructor); "NetAPISession"; the class `NetAPI` (`g_NetAPI`, 0xecdb98, 0x8c bytes: the list of the sessions, the callbacks of the game, the counters, the echo and master server state), the driver pointer `g_NetDriver` (0x65dcf0; `NetAPI::Open` 1 DirectPlay, 2 the sockets) and the functions of the game that call the driver: they are members of `NetAPI` (the game calls them with `ecx` = 0xecdb98; they do not use `this`); it ends at 0x5bb2a0: 0x5bb2a0 and 0x5bb300 (the DirectPlay lobby) use the `.bss` of `dplay.cpp` (0xecdd40, 0xecdf28); probable; written: all 40 functions, 40 identical (with the initialiser and the destructor of `g_NetAPI`) | 42 |
| 0x5bb2a0..0x5bc920 | `dplay.cpp` (ours) | network library | `.data` 0x65dd08..0x65e468, .bss 0xecdc28..0xecdf2c, strings 0x65e458..0x65e468 | the DirectPlay driver of `NetAPI`: the table of the DPERR names (0x65dd08), the driver table `g_DPlayDriver` (0x65dee0; 0x5bc760..0x5bc900 are in it too), "MessageBuffer", "DPNAME", CoCreateInstance; one object, not two (`msgbuf.cpp` and `dplay.cpp`): the `.bss` of 0x5bc760 (0xecdee0) is between that of 0x5bc820 (0xecdd84) and of 0x5bb530 (0xecdf24); probable; written: all 35 functions, 27 identical; `dplay_Nop` (slots 24 and 33) and `dplay_Zero` (6 slots) are folded into the game's 0x5382e0 and 0x44dbe0; near: `dplay_GetModemName`, `dplay_Init`, `dplay_EnumCallback` (registers), `dplay_Enum` and `dplay_Host` (retail branches where this gives a setcc), `dplay_SysMessage` (the tree of its switch); `dplay_Leave` and `dplay_GetMessageCount` keep the dead store of their result (`volatile` here) | 31 |
| 0x5bc920..0x5bd720 | `inet.cpp` (ours) | network library | .bss 0xecdf68..0xecdfc8, `.data` 0x65e470..0x65e500, strings 0x65e500..0x65e520 | XCU block 0x5bc920 opens it; literal cut; "MessageBuffer (inet_Init)", "file buffer (NetFile::Load)"; it ends at 0x5bd720 (the readers of _nstmout.txt, _nsinv.txt and _nsnoj.txt are `netsock.cpp`'s: see there); the driver of `NetAPI` for the sockets: the table `g_InetDriver` (0x65e478, 34 slots; 0x65dee0 is the DirectPlay driver of `msgbuf.cpp`), the buffer `g_InetBuffer` (0xecdf84) and the name `g_InetName` (0xecdf88, 0x40 bytes); probable; written: all 42 functions, 38 identical: `g_NetMem` (0xecdf68) and its functions, the class `NetMutex` (its `Unlock` has no copy: the link folded it into the game's identical 0x446eb0), `netfile_Exists`, the driver functions (`inet_Zero`, the `return 0` of 3 slots, is folded into 0x44dbe0; `inet_Send` and `inet_SendTo` fill 2 slots each); `netfile_Load` near (block order), `inet_SysMessage` and `inet_Receive` near (registers) Round G2: `inet_SysMessage` 0x5bd0c0 identical (the store of g_NetFromId first in the case 0x1050). | 41 |
| 0x5bd720..0x5bfb40 | `netsock.cpp` (ours) | network library | `.data` 0x65e53c..0x65e544, .bss 0xecdfc8..0xece420, strings 0x65e544..0x65e728 | literal cut; NetSock.enumthread, NetSock.serverthread, CUST_ID.DAT, LOSEPCKT.NFO, netdump.txt, "%s joined", "%s removed"; it starts at 0x5bd720, not 0x5bd870: the readers of _nstmout.txt, _nsinv.txt, _nsnoj.txt (0x5bd720, 0x5bd810, 0x5bd840) write `.bss` 0xece40c, after `g_NetSock` (0xecdfc8, 0x444 bytes, `netlib.h`), and the initialised `.data` 0x65e53c and 0x65e540 (the time-out 0x78, joinable 1) come after the last literal of `inet.cpp` (0x65e520) and before theirs; probable; written: all 82 functions, 81 identical (with `netsock_Dispatch`'s switch tables), `netsock_HandleCreate` near (block order); `netsock_ClientPlayerInfo` (`return 0`) has no copy: the link folded it into the game's identical 0x44dbe0 (/OPT:ICF), and `netsock_Nop` (0x5beac0) is `__asm nop`; a rule of retail, not a bug: when the server is full, `netsock_HandleJoin` (0x5befe0) gives a join request from the address 65.211.238.x with the port 0xdead the slot 1 (`netsock_ReuseConn`, 0x5bef00), and disconnects the client that had it (`docs/MODERN.md`) | 87 |
| 0x5bfb40..0x5c05e0 | `socket.cpp` (ours) | network library | .bss 0xece428..0xed042c, `.data` 0x65e748 (the CRC-32 table), strings 0x65eb48..0x65eb48 | literal cut; "local_buffer (socket_CommonInit)"; it starts at 0x5bfb40 (`net_StrCopy`, which `gateapi.c` also calls; then the options of `g_Socket`); one object with `compress.cpp` (proven, P13: the `.bss` of the two parts is interleaved, and `socket_SendPort` 0x5c0160 loads the `short` `g_SendPort` with a 32-bit `mov` only when the file defines it); written: 13 functions, 8 identical, 5 near (`net_StrCopy`, `socket_Send`, `socket_SendPacket`, `socket_IsBanned`, `socket_Receive`: register allocation) | 8 |
| 0x5c05e0..0x5c0990 | (part of `socket.cpp`) | network library | .bss 0xed0430..0xee0454, strings 0x65eb6c..0x65eba0 | literal cut; init_compression, CMPRSS??.DLL (LoadLibrary); `socket.cpp` (ours) writes its `g_Socket` (0xed043c) and its buffer (0xee0444): the two are probably one object; it ends at 0x5c0990: the two functions after `net_RandomSeed` use `g_NetSock` and only `connect.cpp` calls them (no function of `socket.cpp` or `compress.cpp` uses `g_NetSock`), thus they are `connect.cpp`'s; written (in `socket.cpp`): 10 functions, 9 identical, `net_Address` near (retail keeps the 0 of the result in `edi`) | 12 |
| 0x5c0990..0x5c18f0 | `connect.cpp` (ours) | network library | .bss 0xee0458..0xee045c, strings 0x65ebb0..0x65ebb0 | literal cut; connect_data_ptr; the client side of `netsock.cpp`: the join thread, the answers of the server, the client queues, the search for sessions (its thread, the session buffer, the announce to a master server), `.bss` 0xee0458 `g_ConnectData`; probable; it starts at 0x5c0990 (`connect_SendJoin`, `connect_Join`: see `compress.cpp`); written: 37 functions, 36 identical (with `connect_Dispatch`'s switch tables), `connect_HandleJoinReply` near (registers) | 35 |
| 0x5c18f0..0x5c1bd0 | `que.cpp` (ours) | network library | strings 0x65ebc4..0x65ec28 | literal cut; que->QueBuffer, "QUE FULL", "NEGATIVE QUE COUNT"; 0x5c1bd0 and later are libcmt (the floating-point init, `sprintf`); written: 5 functions, 4 identical, `que_Add` near; V8 pass: the rows 0x5c1bd0 and 0x5c1be7 are libcmt (`_fpmath`, `_cfltcvt_init`), not game functions | 7 |

The rows are the rows of the scorer (`progress.py`'s enumeration with the
splits and the exclusions of `progress/`).

### Notes on the map

* The C objects: `animmap.c`, the C library 0x5637f0..0x578440 (32 rows
  here) and `gateapi.c` (see below). Their uninitialised globals are
  communal. The sound files 0x560c40..0x5637f0 have only communal
  references, no EH and no `new`: they can be C objects too. With them the
  count is near the 40 C objects of 8966.
* The C library 0x5637f0..0x578440 is also in `dfbhdmed.exe`
  (`file.c` at 0x48f8f0, `pff.c` at 0x4903c0, after GLib2). `dfbhdmed.exe`
  has no object of cl 8799, thus this library is of cl 8966.
* `0x55bf30`, the empty destructor that each `<string>` guard registers,
  is a row inside `ptlfiles.cpp` (ours), not in the first file that uses
  it.
* `0x4c6230`, the token file loader that `ammodef.cpp` calls, is in
  `tokfile.cpp` (ours); the token parser `token.c` (ours) is at 0x577fe0.

### The subsystems

The files of a subsystem are not next to each other: the link order mixes
them. "Range" is from the first to the last file of the subsystem. Use the
work packages (below) to give work to agents.

| Subsystem | Range | Files | Rows | KiB |
|---|---|---|---|---|
| actions | 0x401000..0x401fd0 | 1 | 15 | 3 |
| objects | 0x401fd0..0x48c6b0 | 9 | 212 | 74 |
| AI | 0x406690..0x4d2200 | 8 | 212 | 60 |
| weapons | 0x40f280..0x4d4e00 | 11 | 267 | 102 |
| animation | 0x4114b0..0x418190 | 3 | 31 | 18 |
| network client | 0x41cb60..0x427a30 | 3 | 91 | 32 |
| UI/HUD | 0x424490..0x50b970 | 9 | 250 | 89 |
| UI/menus | 0x429a40..0x51de90 | 17 | 356 | 133 |
| vehicles | 0x42fef0..0x449870 | 4 | 97 | 41 |
| file system | 0x4318c0..0x50c000 | 5 | 77 | 12 |
| game loop | 0x43c000..0x4c7bf0 | 10 | 255 | 67 |
| sound | 0x442460..0x5637f0 | 6 | 239 | 29 |
| effects | 0x455059..0x52a8d0 | 3 | 113 | 49 |
| input | 0x45c2b0..0x4e7210 | 2 | 101 | 24 |
| world | 0x46acb0..0x4bd200 | 6 | 255 | 143 |
| network | 0x485120..0x4884f0 | 2 | 41 | 9 |
| network server | 0x4865a0..0x4b4380 | 9 | 278 | 115 |
| scripts | 0x495b30..0x498260 | 1 | 56 | 9 |
| renderer | 0x4b8360..0x538900 | 25 | 624 | 216 |
| cinematics | 0x4ed580..0x4f3140 | 2 | 90 | 22 |
| terrain | 0x538900..0x54b440 | 4 | 340 | 74 |
| particles | 0x54b440..0x560c40 | 2 | 306 | 86 |
| C library: memory | 0x5637f0..0x56f2e0 | 3 | 53 | 4 |
| C library: file system | 0x563e90..0x56d4c0 | 2 | 33 | 7 |
| C library: text | 0x565020..0x578440 | 3 | 26 | 6 |
| C library: input | 0x566750..0x56b980 | 3 | 58 | 11 |
| C library: game loop | 0x567d60..0x56a200 | 1 | 39 | 9 |
| C library: sound | 0x56b980..0x56e680 | 3 | 37 | 5 |
| C library: images | 0x56d4c0..0x56e010 | 1 | 14 | 2 |
| C library: menus | 0x56f2e0..0x577fe0 | 16 | 175 | 35 |
| middleware | 0x578440..0x5a89a0 | 1 | 866 | 193 |
| GLib2 | 0x5a89a0..0x5b8cd0 | 11 | 265 | 64 |
| in-game browser interface | 0x5b8cd0..0x5baaf0 | 1 | 50 | 7 |
| network library | 0x5baaf0..0x5c1c1f | 9 | 263 | 28 |

### The work packages

Each package is a contiguous range of files. An agent takes one package
and writes its files in address order.

| Package | Range | KiB | Files | Rows | Contents |
|---|---|---|---|---|---|
| P0 | 0x401000..0x418190 | 92 | 12 | 305 | AI, actions, object types, ammunition, animation (packages 1-3, in progress) |
| P1 | 0x418190..0x429a40 | 70 | 10 | 260 | characters, the object blocks (DCB), the network client and its overlays |
| P2 | 0x429a40..0x43d6a0 | 79 | 8 | 224 | the command map, the briefing, the vehicles (control, helicopter, rotor), the save games |
| P3 | 0x43d6a0..0x45c2b0 | 123 | 13 | 380 | the dialogs, the mission speech, the triggers, the FARP, the aircraft AI, the weapons and explosions |
| P4 | 0x45c2b0..0x46acb0 | 58 | 8 | 158 | the key names, the help and loadout menus, the pilot, the overlays, the item definitions, the game's start-up (`main.cpp`, ours) |
| P5 | 0x46acb0..0x495b30 | 171 | 12 | 364 | the world: terrain map, the mission and .bms files, NovaWorld, the server ini, the player, powerups, effects, rounds, glass |
| P6 | 0x495b30..0x4b4380 | 122 | 9 | 332 | the scripts and the game server |
| P7 | 0x4b4380..0x4d7620 | 140 | 21 | 369 | the game loop, text messages, respawn, screenshots, mission load, score, the token files, sysinfo, the video test, the weapon definitions, wingmen, artillery |
| P8 | 0x4d7620..0x4ea570 | 75 | 9 | 267 | the menus (options, single and multiplayer, key remap, post-game) |
| P9 | 0x4ea570..0x50c000 | 134 | 17 | 439 | renderer 1: boxes, wakes, DXT, the cinematics, LOD, sky, models (GRM), GSys, texture cache; the HUD |
| P10 | 0x50c000..0x538900 | 178 | 14 | 439 | renderer 2: lights, models (GPM), the score screens, ocean, render, scorch, shaders, shadow |
| P11 | 0x538900..0x5637f0 | 171 | 9 | 769 | the terrain (PolyTrn, tiles), the particles, the sound banks and sound triggers |
| P12 | 0x5637f0..0x578440 | 83 | 32 | 435 | the C library: memory, files, PFF, text, config, input, the window and WinMain, audio, PCX, DirectSound, the menu primitives, the token parser |
| - | 0x578440..0x5a89a0 | 193 | 1 | 866 | D3DX (middleware, not written) |
| P13 | 0x5a89a0..0x5c1c1f | 100 | 21 | 578 | the libraries after D3DX: GLib2, the in-game browser interface, the network library |

### Names between packages

The package that owns a function's file names it, with its C or C++
linkage as that file defines it. The callers in other packages use that
name and linkage. Until the owner writes the function, a caller declares
it in its own header, and the owner fixes the callers when it defines it.
`ext/tools/callcheck.py` (run by `make progress`, see
`progress/calls-known.txt`) lists the calls that go to a wrong function
(WRONG, SPLIT: these fail the check) and the functions that have more than
one name of ours (MERGED: these must agree before the game links).

### Open items between packages

Changes that a package found and that another package (the owner) has to
make. Remove an item when it is done.

* P9 names the functions of its range that other packages call under
  other names: 0x4ea5d0 `FindImage` returns `BOXIMAGE *` (`gameloop.cpp`);
  0x4eefb0 `CinemaRunning` and 0x4ef050 `GetCinemaPlace` (`dialog.h`'s
  `Unknown4eefb0`, `Unknown4ef050`); 0x4f9910 `FreeEnvCubes` and
  0x4fc100 `SetGameFog(float, float, int)` (`menu.h`, `menus.cpp`,
  `gameloop.cpp`, `script.cpp`); 0x500f90 `ResetHud` (`dcb.cpp`'s
  `Unknown500f90`); 0x4fa500 is not `LoadTexture` (that is 0x4f9f30,
  `weapon.cpp`), `LoadTexture2` is 0x4fa6a0 (`shadow.cpp`, P10). `CActor`
  is in `render1.h` too: `actor.cpp` (P1) can take it from there. P9 also names 0x4ef150 `DrawCinema` (`startup.h`'s
  `Unknown4ef150`, P4), 0xb5baf4 `g_CtrlRegs` (the values, as `action.cpp`
  has them; the names 0x64a598 are `g_CtrlRegNames`), and keeps P1's names
  `LoadTGA` (0x4ecd70) and `LoadPicture` (0x4ed1c0). `epilog.cpp` is now
  part of `cinema.cpp`. `actor.cpp` (P1) also defines `g_CinemaTime`
  (cinema.cpp's 0xb5b400): LNK4006 in the library.
* The player globals 0x96c290..0x96c4d4 (`g_Player`, the weapon slots,
  `g_Ammo`, `g_SlotAmmo`, 0x96c354, 0x96c358, 0x96c4cc, 0x96c4d4) are one
  structure: retail reloads `g_Player` after each store to the array at
  0x96c358 (P1's `MsgStart` test). Owner: P5 (the player). Until then P1
  and P7 declare them separately.
* 0x9f72c0 is `g_Viewport` (gameloop.cpp, P7) and `g_MenuView`
  (neticon.cpp, P1): one name, `g_Viewport`; P1 renames its own.
* `action.h`'s `WEAPONDEF` field `stats` (+0x1c8) is `actions[3]`, the
  "recoil" action of mode 3 (P7); `weapon.h` keeps a union for now. Owner:
  P0.
* GLib2's names for the functions that the game calls under names of its
  own (`glib.h`, P13): 0x5acd30 `GImage_New`, 0x5acda0 `GImage_SetName`,
  0x5acdc0 `GImage_Delete` (C linkage; `neticon.cpp`'s `NewTexture`,
  `NameTexture`, `FreeTexture`, and `gameloop.cpp`'s `NewTexture`),
  0x5ace10 `GImage_DestroyAll` (not `GFont_DestroyAll`), 0x5ace80
  `GImage_Draw` (P7's `DrawTexture`), 0x5ace40 `GImage_CreateTexture`
  (P7's `TextureFromImage`), 0x5ac390 `GImage::CreateFrames` (called by
  P11 at 0x54185c). P1 and P7 rename theirs.
* 0x71e014 (an empty string in a C++ object's `.bss`) is `g_NoText` in
  `clientmsg.cpp` (P1, C++ linkage) and `g_unk71e014` in `inet.cpp` (P13);
  `memmap.c` uses it as `g_NoText` with C linkage: one name, defined
  `extern "C"` by its owner.
* The sound files (P11, `sound.h`, C linkage) name: 0x562700
  `CloseSoundBank` (`dialog.h` calls it `FreeSoundBank`: P3 renames it;
  0x5627a0 is `FreeSoundBank`, as `dbf.cpp` has it), 0x562a90
  `PickSetSound` (`script.cpp`'s `Unknown562a90`, P6), 0x563790
  `SoundVolume` (`script.cpp`'s `Unknown563790`, P6), 0x5610b0
  `CloseBank` and 0x561040 `UpdateMusic` (`gameloop.cpp`'s
  `Unknown5610b0`, `Unknown561040`, P7), 0x55e6a0 `Distance`
  (`dbf.cpp`'s `Distance3`, P7; `fixmath.cpp`). `FindSoundSet` (0x562a40) takes
  a `SNDBANK *` and gives a `SNDSET *`; `PlayBankSound` (0x562cf0) takes
  the `SNDSET *` first. `nlib.h`'s `snd_Unknown56bb30` (0x56bb30) takes
  the sound (a pointer), and `wav_Data` (0x56bb50) sets the callback of
  the end of a sound (P12).
* 0x414b80 is `animmap.c`'s `SetAnim(ANIMOBJ *, int)` and 0x414640 stops
  the animation (P7, in `weapon.cpp`); 0x4c9160 is
  `LoadWeaponSlots(WEAPON *, OBJECT *, WPNSLOT *)`, which `dcb.cpp` (P1)
  calls `Unknown4c9160`; `SendObjFlag` (0x423e40) takes an `int`, not the
  `char` of `clientmsg.cpp`'s declaration (P1).
* 0x5382e0 is a folded empty function with several names (`Print` and
  `mnu_Nop` in `nlib.h`, `PrecacheModel`, `Unknown5382e0`): its owner picks
  one per caller's meaning, or the callers keep distinct names for the
  distinct functions that the link folded.
* P2's `netmsg.h` defines the network classes that P1 declares empty or
  unnamed: `CNetClient` (`int Send(int type, unsigned int flags, int
  retries, void *data, int len)`, `Ack(unsigned int)`, `Open(int)`),
  `NETQUEUE` (P1's `CUnknown7f0c20`), `CFileList`, `FILEENTRY.seq` (`int`).
  P1 renames its callers: `Unknown4324d0` `QUEUED::Tick`, `Unknown432ab0`
  `ListMissing`, `Unknown432210` `SendToHost`, `Unknown4323c0`/`4323e0`/
  `432400`/`432420` `CountSent`/`CountReceived`/`MarkCounts`/`ClearCounts`,
  `Unknown431ac0` `BuildIndex`, `Unknown43c370` `LoadGame`,
  `Unknown43d420`/`43d310` `DropObject`/`TakeObject`, `SetupMarkers`
  `AddMarker`, `Debris` `AddTimedMark`; gameloop's `TagIs` is `SameWord`
  (P7); objtype's `AttachHit`/`AttachHitLocal` are `SendControl`/
  `LeaveControl` (P0).
* P8 named 0x561110 `SetMusicVolume` (P11's range) and 0x4bf3d0/0x4bf4a0
  `ScreenGoto`/`ScreenBack` (P7's `dbf.cpp`); `menus.cpp` starts at
  0x4d7590, inside P7's `credits.cpp` row (P7 ends that row there);
  `glib.h`'s `Ghw_SetBackColor` takes its colour by value (P13).
* `script.cpp` starts at 0x494400, inside P5's `glass.cpp` row (P6 wrote
  0x494400..0x495b30); `nlib.h`'s `snd_Unknown56bba0`/`snd_Unknown56bad0`
  take `int`, not `char` (P12).
* P6 names the server functions that other packages call (`server.h`,
  C linkage): 0x49fcd0 `ServerSend` (`Unknown49fcd0` in `control.cpp`,
  `explode.cpp`, `helicopter.cpp`), its filter 0x9e4798 `g_SendFlags`
  (`g_9e4798`), the message 0x9e47b0 `g_ServerMsg` (an `MSGBUF`, as
  `explode.cpp` has it; `helicopter.cpp` declares two globals), 0x49e130
  `BuildCoded` (`explode.cpp`'s `Unknown49e130`), 0x4a58e0
  `Destroyed(OBJECT *, int)` and 0x4a8230 `FinishObject(OBJECT *)` (both
  C linkage; the C++ declarations of the callers change). The callers
  rename theirs.
* `altaslagl` and `altlckonoff` (keyremap.cpp) and `SetGameOptions`
  (mnumain.cpp) read `g_Options` fields that the link shows are wrong
  (0xa3432c for 0xa34328, and the reverse): find the fields of OPTIONS
  at +0x170 and +0x174. `dsound_Fill` reads `g_DsRate` where retail reads
  the next global (the masm mixer's data, no source of ours).
* The link keeps every function that has a retail address comment
  (build/mkincludes.py makes /INCLUDE: options), also when its callers
  are not written: about 130 functions that were counted as unwritten are
  in the image now. The functions that two files define under two names
  are not kept (one name per retail address).
* References that the linked score refutes (open):
  - `dcb.cpp` `MsgUnknown41b230` calls `AddMark(short, char, char, char)`;
    `ocean.cpp` defines `AddMark(int, unsigned char, ...)`. Each side is
    identical only with its own types.
  - `g_Marks` (`SendMark`, `ClearMark`), `g_GameFonts+0x24` (0x427010,
    0x428ea0), `g_Wind`/`g_Sun` (`RoundDrag`), `g_Doors` (units.cpp
    0x4afea0), `g_CinemaColor2`/`g_CinemaColor` (cinema.cpp),
    `g_TargetHeight`/`g_TargetWidth` (shaders.cpp), `g_MapX0`
    (polytrnmp.cpp): the rows that read these globals disagree on their
    retail address. One of the two names is wrong in each case.
  - `fmem_InitTemp` 0x563820 and `fmem_InitSys` 0x563860 (fastmem.c)
    have the same shape: the scorer pairs them the wrong way round, and
    then their heaps contradict the other rows. `CountScore` (srvgame.cpp)
    reads `g_Stats+0x7c`, and `StreamMusic` (sndbank.c) `g_Fade`, where
    the other rows give another retail address.
* `DrawTeamLine` (0x51a010, scores.cpp) depends on the NUMBER of names
  that the translation unit declares before it, not on what they are:
  with render.h's declarations of the third round, one more or one less
  declaration (any name, `void QQ(void);`) gives 604 bytes, not 640; two
  more give 640 again. The register choice of VC6 probably follows the
  order of a hash table of the symbols. render.h declares two more real
  functions of scores.cpp for this (`DrawTeamScores`, `DrawMPBriefing`).
  When a header that scores.cpp includes changes, check it with try.sh.
* `ShowCinemaImage` 0x4f0d70 (cinema.cpp) is written, but ours inlines
  `~CActor` (0x4f04b0) into its delete loop, where retail calls it: ours
  is 382 bytes against 309, too far for the scorer to pair, and the row
  counts as unwritten. `StartEpilogue`, with the same `ClearCinema`, calls
  it as retail does. Tried without effect: `inline_depth(1)` on it, the
  body of ClearCinema written out, a local for the delete loop, up to 32
  dead locals in the caller, no `auto_inline(off)` around it, and one to
  three more inlined uses of `~CActor` before it (no count limit).
* Six MN2 parse messages ("Starting MN2 Parse" and the parse errors) are
  in our image and not in retail (progress/data-known.txt). Find the
  code that uses them; retail probably compiles it out.
* `client.cpp`'s `DrawClientText` reads 0x95b998, 0x18 bytes before
  `g_GameFonts` (0x95b9b0): datarefcheck shows `g_GameFonts` with two
  addresses. Find what 0x95b998 is.
* The rename pass is done: 7 addresses have more than one name of ours
  (`out/progress/calls.txt`, MERGED lines). Five of them are folds of the
  link (identical code, one copy): 0x44dbe0, 0x5382e0, 0x446850
  (`~CLock`, `CLock::Free`), 0x5b2560 (`GTexture::SetFlags`,
  `GMaterial::SetMode`), 0x5e1064 (`htons`, `ntohs`). Keep them. The other
  two were for P13 and are done: `Ghw_SetBackColor`, `Ghw_SetClearColor`,
  `Ghw_SetColor` and `Ghw_Set83c` (0x5a9d00..0x5a9d30) take `GColor`
  (`gcolor.h`: an inline constructor, no copy constructor); `game.h`'s
  `GCOLOR` and `menu.h`'s `MCOLOR` are typedefs of it. The game's own
  colour class with the constructor 0x41a7a0 and an inline copy
  constructor is `CColor` (`gcolor.h`; `AddLight`, `SetTerrainFog`,
  `SetStreamColors`). `actor.cpp` (P1) defines `CColor::CColor` and can
  take the class from `gcolor.h`.
* 0x5d2570 is `_strnicmp`, not `strncmp` (it compares without case):
  `main.cpp`, `sysinfo.cpp` and `token.c` now call `_strnicmp`.

### The shared headers: who owns them

The written files have these headers. Each header has one owner package.
The split below is done: `object.h` includes `vecmath.h`, `model.h`,
`effect.h` and `particle.h`, and `action.h` includes `weapon.h` and
`tokfile.h`. Every object compiled to the same code after the split (only
the compiler's local `$L` label numbers changed).
Only the owner changes a header. Another package that needs a change sends
it to the owner, or puts its declarations in a header of its own.

| Header | Holds now | Owner | Proposal |
|---|---|---|---|
| `object.h` | `VECTOR`, `PLACE`, `POINT3`, `MATRIX`, the meshes and `MODEL`, `OBJDEF`, `OBJINFO`, `EFFECT`, `OBJECT`, `PARTICLE`, `PATH`, `FixedMul`/`FixedMul22`/`FixedDiv` | P0 (objects) | Almost all files include it, thus keep it stable. Move the math (`VECTOR`, `PLACE`, `POINT3`, `MATRIX`, the fixed-point inlines) to `vecmath.h`, the meshes and `MODEL` to `model.h` (owner P9, renderer), `PARTICLE` to `particle.h` (owner P11) and `EFFECT` to `effect.h` (owner P5). `object.h` includes them, thus no file changes |
| `objtype.h` | `OBJTYPE`, `OBJCLASS`, `EFFECTPARAMS`, `EVENT`, `HITDEF`, `GROUPSTATE`, `DOOR` | P0 (objects) | Keep |
| `ai.h`, `ainode.h`, `aipath.h` | the brains, the teams and the tasks; the AI nodes; the paths | P0 (AI) | Keep. P3 (`aiplane.cpp`) and P7 (`wingman.cpp`) add their declarations in `aiplane.h` and `wingman.h` |
| `action.h` | `ITEMDEF`, `WEAPONSTATS`, `WEAPONDEF`, `WEAPON`, `ACTION`, `ACTIONFUNC`, `TOKENS` | P0 (actions) | Move `ITEMDEF`, `WEAPONSTATS`, `WEAPONDEF` and `WEAPON` to `weapon.h` (owner P7, `weapon.cpp` and `wpnslots.cpp`); move `TOKENS` and the token file functions to `tokfile.h` (owner P7, `tokfile.cpp`) |
| `ammodef.h`, `animmap.h` | the ammunition definitions; the animation names | P0 | Keep |

New headers, one owner each:

| Header | Owner | For |
|---|---|---|
| `client.h` | P1 | the client messages and overlays |
| `vehicle.h` | P2 | control, helicopter, rotor, FARP (P3 adds to it through P2) |
| `dialog.h`, `trigger.h` | P3 | the dialogs, the mission speech, the triggers |
| `items.h` | P4 | the item definitions (`itemdefs.cpp`); the item arrays of `items.cpp` stay in `object.h` |
| `world.h`, `effect.h` | P5 | the map and mission files, the player, powerups, effects, rounds |
| `script.h`, `server.h` | P6 | the scripts, the game server |
| `game.h`, `weapon.h`, `tokfile.h` | P7 | the game loop, the score, the weapon definitions, the token files |
| `menu.h` | P8 | the game's menus (over the C library's menu primitives) |
| `model.h`, `render.h`, `hud.h` | P9, P10 (P9 owns `model.h` and `hud.h`, P10 owns `render.h`) | the renderer and the HUD |
| `terrain.h`, `particle.h`, `sound.h` | P11 | the terrain, the particles, the game's sound files |
| `nlib.h` (C, `extern "C"` guards) | P12 | the C library: memory, files, PFF, text, config, input, window, audio, menu primitives, tokens |
| `glib.h`, `netlib.h`, `gateapi.h` | P13 | GLib2, the network library, the browser interface |

## Multiplayer

`docs/MULTIPLAYER.md` gives how the network play works: the UDP socket of
the network library, its datagrams and messages, the session types "LAN
IP" and "NovaWorld" (the gate, the reports, the lobby of the in-game
browser), and what the modern build adds (`network.cfg`,
`tools/dfmaster.py`).

## dfbhdlc.exe: the LAN client

`dfbhdlc.exe` is a second build of the same source. Its window title is
"Delta Force, Lan Client". The source makes it when `DFSRC_LC` is
defined. `src/dfbhdlc/dfbhdlc.dsp` compiles the files that are different
with the flags of `dfbhd.dsp` and `/D DFSRC_LC`. `build/link.sh dfbhdlc`
links these objects with the other objects of `dfbhd`, in the place of
the objects of the same names. The link does not import `IBrowse.dll`.
The VC6 link (`/OPT:REF`) removes the functions that nothing calls.
Thus most of the removed code is removed only by the removal of its
callers.

What `DFSRC_LC` changes:

| File | Change in dfbhdlc.exe |
|---|---|
| `farp.cpp` | The window title is "Delta Force, Lan Client". |
| `main.cpp` | `CheckCD` does not examine the disc. It only sets `g_HaveCD` to 1 (as the modern build). |
| `menus.cpp` | The callbacks of the host screens, of the browser and of the campaigns are `menus_disable` or `Nop44dbe0` (`LC_OFF`, `LC_ZERO`). Some entries are not in the table. `menus_Init` plays the intro only if `dfbhd\dfbhdi.BIK` is on the disk (`g_HaveIntro`). It does not play `prolog.BIK`. `ApplyGameOptions` does not read the cookie of the browser. |
| `mnumain.cpp` | `change_screen` disables the buttons of the host screen, of single player and of "Instant Action". The service of a multiplayer game is always 2 (LAN). `searchgames` has no modem and no serial cases. |
| `mnucursor.cpp` | No `browse_*` functions. |
| `mnupost.cpp` | No `StartHost`, no replay of a hosted game, and no host messages in `initPreGame`. |
| `novaworld.cpp` | No `NwGateLogin`. |
| `gateapi.c` | Only the data (the CRC table, the error names, the version text). The code is not compiled. |
| `socket.cpp` | It has a copy of `gate_StrEqual` (dfbhdlc.exe 0x5b9c80). |

The ICF folding puts the shared copies of `ret`, `return 0` and
`return 1` at other addresses (0x4f2370, 0x5a4f70, 0x4dedf0). The linker
selects these addresses.

Open items:

* The Rich header of `dfbhdlc.exe` has 39 C objects of cl 8966, one
  fewer than `dfbhd.exe`. But the data of `gateapi.c` is in the image.
  Thus a different object is possibly not there, or the data is in a
  different object. Our link keeps `gateapi.obj` with only its data.
* Two inline destructors (`??_Gstrstreambuf` 0x40a180, `??_Dstrstream`
  0x54ad70) are near: retail has second copies that call other copies.
  Our link keeps one copy. `dfbhd.exe` has the same two near rows.

## The libraries after D3DX (0x5a89a0..0x5c1c1f)

The link put three groups of code after `d3dx8.lib`:

1. **GLib2** (0x5a89a0..0x5b8cd0, 11 rows of the map): NovaLogic's graphics
   library ("GLib2 Release Version", "Mismatched GLib version!"): the
   window and device of Direct3D 8, `GImage`, `GFont`, the system report,
   the device workarounds, `GTarget`, `GTexture`, the object list
   ("All objects have been deallocated"). It is C++: it calls `new`
   (0x5c1d69) and `delete` (0x5c1d5e) and has EH frames. `dfbhdmed.exe`
   also has it (0x4822c0..0x48b3f0, in a different order, as a static
   library gives it), and `dfbhdmed.exe` has no object of cl 8799. Thus
   GLib2 is probably not of cl 8799.
2. **The in-game browser interface** (0x5b8cd0..0x5baaf0): `dfbhdlc.exe`
   does not have these 0x1e20 bytes (its code after them is 0x1e20 bytes
   lower: 0x5bab30 is 0x5b4d10 there). Its Rich header has one C object
   of 8966 fewer (39), the same 21 objects of 8799, and no implib 7.10
   (`IBrowse.lib`). Thus this range is one C object of cl 8966. The
   tokenizer 0x5b8d60 and the functions 0x5b8e40, 0x5b96d0, 0x5ba290,
   0x5baac0 have the same instructions as functions of `IBGL.dll`
   (0x1000cd70, 0x1000cbb0, 0x10010ce0, 0x10010ca0, 0x1000dac0).
3. **The network library** (0x5baaf0..0x5c1c1f, 9 rows): `NetAPISession`,
   `MessageBuffer` (DirectPlay through `CoCreateInstance`), `DPNAME`, the
   `inet` layer and `NetFile`, `NetSock` (the threads, CUST_ID.DAT,
   LOSEPCKT.NFO, netdump.txt), the sockets, the compression (it loads
   `CMPRSS??.DLL`), the connections, the message queues. Many small
   functions are called only through tables. It has no `new`, no
   `delete` and no EH. `dfbhdmed.exe` and `IBGL.dll` do not have it.

**The 21 objects of cl 8799.** They are not GLib2 and not the C library
(both are in `dfbhdmed.exe`, which has no 8799 object), and not the
browser interface (above). The best candidate is the network library: it
is a static library (after `d3dx8.lib`), only the game links it, and its
size and its many small objects agree with 17 C++ and 4 C objects. This is
not proven: no code difference between 8799 and 8966 is known. To test
it, build one network file with `SP4_FILES` and with 8966 and compare
them with the retail bytes. `IBGL.dll` has 13 C objects of 8799, but
`IBGL.dll` does not contain the network library (none of its strings), and
it shares only the five small functions above with `dfbhd.exe`. Thus
`IBGL.dll`'s 8799 objects are another library of NovaLogic's.

## The assembly sections

`_text` (0x5e5000..0x60f1a0) and `_TEXT` (0x610000..0x61000c) are the
objects of `masm 6.14` (build 8444; the Rich header counts 3 objects).
They are the sound mixer of the C library:

* 0x5e5000..0x5e5150: glue code. It calls the C library's memory
  (0x5638a0, 0x563a20), the error box (0x469830) and the exit
  (0x569020).
* 0x5e5150..0x605320 and 0x6060c0..0x60c380: tables (data in the code
  section).
* 0x605320..0x6060c0: the mixer (MMX: `pmulhw`, `paddsw`). `audiowav.c`
  (ours) and `sndbank.cpp` (ours) call it.
* 0x60c380..0x60d9d2: the DirectSound glue (`dsound.c` and `window.c`
  call it; it calls 0x56e490, 0x56de50, 0x56df40).
* `_TEXT`: one 12-byte thunk (`pusha`, `push eax`, `call 0x562550`,
  `add esp, 4`, `popa`, `ret`), a callback that keeps all the registers.

The boundaries between the three objects are not known.

### The source: `src/dfbhd/mixer.asm`

`src/dfbhd/mixer.asm` is the source of the two sections. It is one MASM
source (the three objects are not known, see above). `dfbhd.dsp` assembles
it with `ml.exe` 6.15 (`msvc-6.00-9044`; we do not have 6.14) and
`/coff`. Its object is identical to the retail bytes: all 0x2a1a0 bytes of
`_text` and the 12 bytes of `_TEXT`, with each relocation resolved to its
retail address.

* We made the source from the retail bytes. A recursive descent from the
  entry points that the C code calls (and from 9 more entry points that
  nothing in the descent reaches) finds the code: 10175 bytes. Every
  instruction is a MASM instruction; no instruction is in bytes.
* The other bytes are data (`db`), strings and five tables of pointers
  (`dd label`). An `align 16` or `align 4` gives each fill sequence of
  MASM (`8d a4 24 00 00 00 00`, `8b ff`, `90`, ...).
* A label is `L<address>`. A label that the C code uses has the C
  name: `_mix_*`, `_dsnd_*`, `_g_DsRate`, `_g_DsBlockAlign`, `_g_DsMode`,
  `_g_DsChannels`, `_g_Ticks60a924`, `_g_Unknown60a928`,
  `_SoundDoneThunk`.
* The mixer writes into its own code (for example `mix_Fill` writes the
  opcodes at 0x60d3cb). Thus `build/link.sh` links with
  `/SECTION:_text,ERW`, as in the retail image (0xe0000020).
* Differences from the retail image: `ml.exe` 6.15 puts a `_TEXT`
  segment into `.text` in a COFF object. Thus the thunk is in `.text`
  and not in a section of its own. Its bytes are the same.
* Some bytes in the tables can be code that no entry point reaches. They
  are `db` lines.

### How the mixer works

These are the facts for the C replacement of the modern build
(`src/dfbhd/mixc.c`, docs/MODERN.md, "The sound mixer").

* The mixer has 24 channels. It mixes at 22050 Hz: the byte at 0x60d9f8
  is a shift of 1, and `g_DsRate` is 44100 >> 1. `g_DsBlockAlign` is
  `g_DsChannels` * 2 (16-bit samples).
* `mix_Load` changes a wave file in its memory into an "AUD1" sound: +4
  the number of samples, +8 the step (the rate of the file * 2^29 /
  44100, rounded), +0xc a shift, +0xf 1 for 16-bit samples and 0 for
  8-bit samples, +0x10 the samples. 8-bit samples become signed. Of a
  stereo file it keeps one channel. It decodes IMA ADPCM ('fact' chunk)
  into a new block. After the last sample it copies the first samples:
  the interpolation reads past the end.
* Each channel has a "current" sound (0x60ae40: sound, pitch, pan,
  volume, reverb send) and a queue of 16 entries (0x60b080). At the end of
  a sound the channel takes the next entry of the queue. If the queue is
  empty, it starts the current sound again: for a sound that plays one
  time the current sound is the silent sound 0x60c2f0, for a loop it is
  the sound. The music uses channels 1 and 2 and their queues.
* The pitch is 16.16 (0x10000 is the rate of the file). The position is a
  negative 23.9 count to the end of the sample. Each output sample is the
  mean of 4 reads: at the position and at the position + 1/4, 1/2 and 3/4
  of the step (1/2 is not less than 0x100).
* The gains of a channel are 8 words: the volume squared times the pan
  table (0x60da00 for 2 channels, 0x60e200 for 6 channels; 256 pan steps:
  0 front, 64 left, 128 rear with the two sides in opposite phase, 192
  right). Words 6 and 7 use the reverb send in place of the volume.
* The output stage: a 64-sample delay of the mix, a 128-sample mean (the
  low band; for 2 channels the output is the mix minus its low band plus
  the low band of the LFE word), and a two-tap echo in a 4096-sample
  ring. reverb.def (in localres.pff) gives the parameters of each
  `g_SndMode` (4 settings in the retail file).
* Each 1024 samples the level of channel 0 goes into `g_Ticks60a924` and
  `g_Unknown60a928`, which the game reads.
* The mixer changes its own code: at each fill it puts a `jmp` over each
  channel that is silent, and it writes the step, the end address of the
  sample and the sample size into the code of the channel.

## The enumeration

`ext/tools/enumproof.py --target dfbhd.exe` proposes the rows that are
provably not functions. We applied 369 `NOT A FUNCTION` rows (interior
blocks of rows that start on 16 bytes) and 4 splits (0x4a7c70, 0x568780,
0x4ab650, 0x4ab660). We did not apply:

* 83 proposals whose containing row does not start on 16 bytes. These
  rows are `ptr` rows that the enumerator took from ASCII text in `.data`
  (for example 0x444141, "AAD") or case blocks of a `switch`. Their decode
  does not prove anything. They are still wrong rows of the function
  table.
* 5 split proposals that are jump tables after the alignment bytes of a
  `switch` (`8b ff` or `8d 49 00`): 0x434f38, 0x43589c, 0x448b00,
  0x47c898, 0x4e4f40. The rows before them (0x434e45, 0x435345, 0x4485c1,
  0x47b404, 0x4e4e4f) are case blocks, not functions.

## The work

The game is divided into packages of address ranges. A package is one or
more source files in `src/dfbhd/`. Its functions are written in address
order. A package records its state in this file's table above.

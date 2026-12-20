# Quest port: status (handoff)

Last updated 2026-12-20. Branch `linux-native`. Read with `docs/PORTING.md`
(plan) and `docs/ANDROID.md` (tools, scripts, run steps).

## 2026-12-20: built since the last commit (nothing committed yet)

Every item has its line in `<files>/vrsettings.txt` (read again while
playing; names and defaults in brackets). "Headset" = seen working in a
scripted run on the Quest. "Built only" = it compiles and its maths was
checked on the PC; **no one has seen it run**.

| What | State |
|---|---|
| Comfort: [lefthanded 0], [wallfade 1], [shake 0], recentre (menu held) | headset (scripted) |
| Placing a gun: both sticks clicked [gunadjust 1]; the last file kept as vrweapons.bak | used by the user: 12 guns placed |
| True scope [truescope 1] | user, M21; scripted, all four (M24, M21, MCRT .300, Barrett): lit at 10 cm, the tube 0.2 degrees from the aim, a shot fired through each. About 0.9 ms of the processor a frame |
| Scope: far picture, dark edge, fade; [scopedist 14, scopeangle 18, scopeeye 0, scopesteady 100]; vrscopes.txt | headset |
| Barrel turned to the aim [aligngun 1] | all 17 guns with a barrel measured (the M24 and M21 were 3 degrees off, the pistols 4.6) |
| Shots from the model's muzzle, not through walls [autozero 1] | headset: M16, M21, M24, M9. The AT4's fix (its point is at the back): built only |
| Both hands or the scope: aimed accuracy | user: M21; scripted: M16 |
| [handspread 0] | built only |
| No aim dot down the sights [sightdot 0] or in the scope | user |
| VR buttons [vrbuttons 1; 0 is the old layout] | user and scripted |
| Rings: weapons, team orders | scripted. An order never carried out: no team in the test. Wider labels: headset, they no longer overlap |
| Night vision in 3D [nvg3d 1, nvgbright 100, nvgborder 1], brow [brownvg 1] | user and scripted: 50.7 fps off, 46.8 on |
| A gun at your own head [shootself 1] | user, twice |
| Guns not placed sit by the game's own hand [autogrip 1] (`player.cpp`, `s_AutoGrip`; never written to vrweapons.txt) | pictures of all 14 looked at: held by the grip; needs hands |
| Comfort vignette only for the player's own stick (it went nearly black on the moving boat) | headset: clear on the moving boat, dark when walking by the stick |

### Crashes and saved files (in work)

* **Leaving a mission for the menu crashes sometimes** (the user). Not
  reproduced: one scripted exit was clean. Every crash now goes to
  `<files>/crash.log` (`seh.c`). Suspect, not proven: the game's heaps have
  no lock. `memmap.c` now has one, and logs "HEAP:" when another thread uses
  them or a wrong pointer is released. Ran in the menus only.
* **"Exit Game" crashed each time** (signal 11, the user's sessions of 06:05
  and 06:26), after the profile and the options were saved. GameMain now ends
  the process there (`dfxr_game_over`). Works in the headset (exit status 0).
* **The eyes' size**: `<files>/vrsize`. The same still scene (Bandit's
  Crossing): 1600: 58 fps, 1800: 49, 2048: 42, 2400: 32; the GPU is at 97%.
  The user's headset has 1800. The menus' size (modern.ini) does not change it.
* **The mounted .50 cal had holes**: its first-person model has only what the
  flat game shows. Now the whole model [fullmount 1], and every gun's faces
  from both sides [gunsides 1]. Seen in pictures (`vr-mounted.txt`, Gasoline
  Alley); firing with it was not confirmed.
* **Closing the game from the headset crashed** (the user's session of
  03:47, signal 11). The code shows why: SDL's quit made the game destroy its
  device in the middle of a mission's frame. Now the process just ends
  (`DfbhdActivity.onDestroy`, `hook_Present`). Built only.
* **The game could not write its profile and options**: files put there by
  adb belong to the shell user. `own_files` (android.cpp) replaces each small
  one by an equal copy of the game's own at the start. Works in the headset.
* **A start that fails wrote zeros into the display settings**: GameShutdown
  saves the options though none were loaded. It happened to modern.ini with
  a test build (put back from the backup). `SaveOptions` now does nothing
  before `LoadOptions`. Built only.
* Weapon grip held + walking stick left: Save Game; right (0.6 s): load the
  last save [gripsave 1]. Works in the headset by script, not by hand. As F5
  in the original, the first save of a new try deletes the mission's saves of
  the try before.
* Test: `tools/quest/steps/vr-missions.txt` (three missions, in and out). The
  clicks are for modern.ini's 1280x800.
* The build with the address sanitizer needs `DFSRC_CHECKED_HEAP` (each block
  from malloc, the game on a thread of its own). `wav_Load` writes the name
  at -8 on purpose: that is the block's header, not an overwrite.

### The VR buttons

| Control | Does |
|---|---|
| right trigger | fire; throw a grenade |
| right grip, tapped | next weapon |
| right grip, held | the weapons' ring: move the hand to one, let go |
| right grip + X | the way of firing |
| left trigger, held | the team's orders' ring, round the left hand |
| left grip, hand on the gun | hold it in both hands |
| either grip, hand at the brow | night vision |
| A / B | use / reload |
| Y | up: prone, crouched, standing, jump |
| X | down: standing, crouched, prone |
| left stick; click | move; map |
| right stick; click | turn, the scope's zoom; binoculars |
| menu; held | Escape; recentre |
| both sticks clicked | place the gun |

No button: the game's lean, scope range, radar zoom, crosshair and HUD
on/off, friendly tags, chat, medic request, outside camera, loadout menu,
previous weapon (the ring has it). These commands go by name
(`xinput.c`, `pad_Command`), so modern.ini's `[Controller]` lines are only
the old layout's. With truescope 0 the left trigger is the game's scope
again and the orders have no button.

### Decided for the user, to confirm

* The orders' ring works by moving the left hand, not by pointing at it.
* The scope comes on at 14 cm and 18 degrees, not the template's 12 and
  15 (the M24's test pose was at 11 cm and 7 degrees).
* The orders' ring has the three spacings as entries of their own.

### Open

* **In single player a mission may have no bullet spread at all**
  (`rounds.cpp`: only with `g_GameFlags & 0x4000`; where that is set was not
  found). Then one hand is as accurate as two unless handspread is 1.
* Frame rate: 45-60 in the first mission, below the 72 wanted; the user
  put performance off.
* An overwritten entry in the device's vtable crashed about 1 run in 5; the
  table is now read-only, its cause is not found.

### Tests ready to run

`tools/quest/steps/`: `vr-all-weapons.txt` (muzzle, barrel, hands; 285 s),
`vr-buttons.txt` (the buttons, rings and night vision), `vr-scope.txt` (the
scope, the sights and shoot-self). New steps in `android.cpp`: `touch <buttons>
<lgrip> <rgrip> <ltrigger> <rtrigger> <lx> <ly> <rx> <ry>`, `weapon
<name>`, `set <setting> <n>`, `zoom`, `bones`.

* The Quest refuses to start the game while its controllers sleep and puts
  up "controllers required". That message then blocks every later start
  until someone closes it in the headset. Check that both controllers are
  Active (`dumpsys OVRRemoteService`) before a run.

## Where it stands

* **Linux, 32-bit x86:** playable (DXVK native on desktop). Known, deferred:
  occasional instability. (The missing menu pictures and cursor were most
  likely the `min`/`max` bug fixed 2026-12-15, below: check on Linux.)
* **64-bit:** compiles, but the game reads ~4,000 struct fields by fixed
  32-bit offsets; parked. The Quest route is **32-bit ARM (armv7)**: Meta's
  runtime runs 32-bit apps (sideloaded; the Store needs 64-bit).
* **armv7 (Android):** the game and its platform (212 files) compile with
  the NDK and link into `libmain.so` (`build/android/game.sh`); the APK is
  `build/android/dfbhd.sh` (package `com.dfsrc.dfbhd`).
* **The game on the Quest 3 (2026-12-15):** it starts, reads the player's
  data from the app's files folder, runs the video test, and shows its main
  menu on dfxr's floating screen at 72 fps, at the resolution of
  `modern.ini` (1280x800 here), with its pictures and cursor. The Touch
  controllers work as the game's Xbox pad: in the menus the left stick moves
  the cursor, A clicks, B goes back (tested in the headset).
* **A mission on the Quest 3 (2026-12-15):** Single Player, the campaign's
  first mission (Bandit's Crossing) loads (about 20 s) and plays: the boat
  ride, the village, the HUD and map, at 60-72 fps on the floating screen
  (`tools/quest/steps/sp-mission1.txt` scripts it from the menu).
* **VR in a mission (2026-12-16):** the world is drawn once per eye
  (`gameloop.cpp`, DFSRC_ANDROID: DrawGameFrame's 3D part twice) with the
  head's pose folded into the game's camera (`android.cpp`,
  `dfsrc_vr_begin`: body yaw/pitch/roll times the head's rotation,
  decomposed back into the game's angles; eyes offset by half the IPD,
  1 game unit taken as 1 m, `DFSRC_VR_SCALE` changes it). dfxr submits a
  projection layer (800x800 per eye, one square symmetric frustum covering
  both eyes, about 110 degrees) and the HUD on the floating screen above it
  (alpha-blended; cleared to transparent). Menus, the briefing, cinematics
  and the scope stay flat. Tested in the headset: the stereo looks right,
  head turn and roll go the right way. 52-63 fps in Bandit's Crossing (the
  runtime fills in to 72; 35-49 before the eye copies stopped waiting for
  the GPU: a ring of command buffers, and DXVK's queue lock held around
  the OpenXR calls that may submit, which the spec asks for; without it a
  run hung). The eyes are drawn 5 degrees wider than the view on each side
  (`DFXR_MARGIN`): no black edges when a late frame is turned with the
  head. A comfort vignette narrows the view while the stick moves or turns
  the body (`android.cpp`, by the body's speed and turn rate, not the
  head's; `<files>/novignette` turns it off). `<files>/novr` turns VR off.
  Steps `head <yaw> <pitch> <roll>` / `head off` fake the head for
  scripted runs (eye shots `shot-<name>-eye0/1`).
* **The right hand holds the weapon (2026-12-16, VR, on foot):** the
  player's yaw and pitch are the right controller's aim ray (so the game
  shoots along it) turned by the stick's turn; the view is that turn and
  the head (`android.cpp`, `s_Turn`). The first-person weapon is placed at
  the controller's grip pose, along the aim (`player.cpp`,
  `ResetWeaponSway`: `g_VrHand`, and `g_VrGrip`, where the game's view has
  the grip from the eye, tuned with the M16 from eye shots: steps `hand
  <yaw> <pitch> [x y z]` and `gun <ahead> <left> <up>`), and drawn with the
  eyes' fov (its own fov made it too big). `<files>/noaim`: the stick aims
  as before. The player's shots start at the muzzle (`weapon.cpp`,
  `FireAction`: 0.40 m ahead of the grip along the aim, 0.07 m up), with
  the game's spread. Grenades (weapon_class grenade) are thrown by the
  hand: the trigger is then attack_2 (`xinput.c`, `g_PadThrow`: its press
  winds up, its release is the command 150), whose power and direction
  are the hand's fastest motion of the last 0.15 s (OpenXR's grip
  velocity; full power at 7 m/s; `android.cpp`, `dfsrc_vr_throw`), from
  the hand; a release without a swing drops it along the aim (as Team
  Beef's ports: the motion, not the time held). Two-handed aim (as Team
  Beef's ports; `android.cpp`, `two_hand`): the left grip pressed with the
  left hand 10..70 cm in front of the right, within ~45 degrees of its aim,
  takes the weapon in both hands until it is let go: the aim runs from the
  right hand to the left (the roll stays the right wrist's), and the left
  grip is not the layout's shift meanwhile; pressed elsewhere it is the
  shift as before (step `lhand x y z grip` fakes the left hand). Tested in
  the hands: natural. The crosshair, in VR with the weapon in the hand,
  is an aim dot in the eyes, not the HUD's (the floating screen has no
  line of the hand's sight): `weapon.cpp`, `VrAimPoint`, traces each frame
  from the muzzle along the aim to the first ground (TerrainSight, halved
  12 times) or object (LineOfSight), up to 150 m or the fog; `android.cpp`,
  `aim_dot_draw`, draws it in each eye where that eye sees the point, so it
  sits on the surface in stereo (a red dot, a dark rim, ~0.5 degrees). Not
  for grenades; the game's crosshairs option turns it off. Mounted guns
  (emplaced weapons, also on a vehicle: Gasoline Alley's Humvee .50 cal)
  are aimed by the hand too (`gameloop.cpp`, `mounted`: the player's yaw
  and pitch, which the gun's parts follow, `arty.cpp` EwepUpdate; the
  game keeps them in the gun's limits); the view turns with the stick and
  the gun's carrier, not with the gun, and the aim dot is traced from
  where the gun fires (`EyePlace`). The view on each mounted gun can be
  moved: `mount <weapon name> <ahead> <left> <up>` (metres along the gun's
  base) in vrweapons.txt, read while playing (the game writes the mounted
  guns' lines commented out; a file pushed by adb is read but the game
  cannot add to it). On a vehicle the vignette ignores its speed (its
  turns only). Haptics (dfxr's vibration outputs, `dfxr_haptic`): both
  controllers when the player is hurt (stronger and longer by the share
  of health lost, a long one at death; `gameloop.cpp`), a very light tap
  in the weapon's hand (both, held two-handed) for each round fired, not
  for grenades; `<files>/nohaptics` turns them off; step `hurt n` tests.
  In the menus the right controller is a pointer: where its ray meets the
  floating screen (`dfxr.cpp`, `locate_pointer`) the cursor goes
  (`xinput.c`, a little smoothed; the left stick, pushed, has the cursor),
  and its trigger clicks as A does, there; while A or the trigger is held
  the cursor stays, so the press and the release are on the same button
  (step `point u v` fakes it). B goes back (Escape). The briefing's
  Continue and the loading screen take A or the trigger too.
  The scope (as Team Beef's JKXR): a scoped weapon (WEAPONDEF+0x28 bit 0:
  the M21, M24, MCRT, Barrett) held in both hands (two-handed aim) and
  raised so that its hand is within 0.25 m of the head turns the game's
  scope on (`player.cpp`, `VrScopeUpdate`), and lowering it past 0.30 m or
  letting go with the left hand turns it off (the left trigger still toggles it
  by hand); `scope <engage> <release> <degrees>` in vrweapons.txt. While
  scoped the eyes are not drawn: the game's scope view is on the screen,
  head-locked, 70 degrees across (`dfxr_screen_headlocked`), aimed by the
  two hands, steadied against the tremor (0.21 of the way each frame) (`android.cpp`),
  the shots from the eye; the right stick's up and down step the zoom (a
  scope starts at its most).
  The grenade's charge bar (`hudmisc.cpp`, `DrawChargeBar`) shows, when
  thrown by the hand, the power a release would throw with now: the
  hand's fastest speed of the last 0.15 s against 7 m/s, its peaks held
  and fading (`player.cpp`, `VrThrowPower`), rather than the time the
  trigger is held. See also VR_PORTING_GUIDE.md. No beam
  is drawn: the game's cursor shows the point. The eyes have their own render target, 1600
  pixels square by default (`<files>/vrsize`: another size; 0, the back
  buffer's square as before), so the HUD and menus keep 1280x800; 37-58
  fps in missions at 1600 against 60-72 at 800. Not yet: its
  grenade charge bar is the time held, the grips of the other weapons are
  to be tuned (vrweapons.txt). The
  first-person arms are not drawn in VR: they are one model for all the
  weapons (WEAPONDEF+0xc4, drawn with the weapon's bones; `player.cpp`,
  `g_VrHideArms`; `<files>/vrarms` or the step `arms 1` draws them).
  The grip: 0.15 -0.09 -0.36 (the M16's, depth checked in the headset);
  each weapon's in `<files>/vrweapons.txt` ("<name> <ahead> <left> <up>",
  "default ..." for the others; written the first time with every
  first-person weapon listed, commented out; read again while playing).
  The aim dot (the crosshair in VR): the game's own option (crosshairs)
  turns it off.
* **On the Quest 3 (proven with dxtest):** SDL2 window, DXVK d3d8 device,
  OpenXR session on DXVK's own Vulkan device, a floating screen (quad
  layer) showing the d3d8 back buffer at 72 fps. **Both shader-model
  (vs.1.1/ps.1.1) and fixed-function draws reach the screen**; DXVK logs no
  errors.

## Solved 2026-12-15: DXVK pipelines on the Adreno 740

Device: Adreno 740, driver 0.837.9 (shader compiler E031.50.14.00), Vulkan
1.3.295; DXVK 3.2.1 (ext/dxvk 167f9de) with
`build/android/patches/dxvk-android.patch`. Two bugs, both now patched:

1. **A crash at the first draw.** The Quest 3 lacks `VK_KHR_maintenance6`;
   the patch had made it optional, but DXVK still called
   `vkCmdBindDescriptorSets2KHR` and `vkCmdPushConstants2KHR`: a null call
   (`pc 0`) on the `dxvk-cs` thread. Fix: fall back to the Vulkan 1.0 calls
   (`dxvk_cmdlist.h`).
2. **Every fixed-function pipeline failed** (`Failed to compile pipeline:
   -13`; driver: `Shader compilation failed for shaderType: 0`, sometimes a
   SIGSEGV inside `/vendor/lib/libllvm-qgl.so`). Cause: DXVK lowers the
   spec data UBO (`SpecConsts`) to spec constants and replaces each load
   with `OpCopyObject %specConstant`; Adreno's compiler cannot take a copy
   of a spec constant. The shader-model path has no spec constants, so it
   never hit this. Fix: `OpBitwiseAnd %x %x` (same value, an ordinary
   instruction) for integer members (`lowerSpecDataBufferToConstants`,
   `dxvk_shader_spirv.cpp`). Not the cause, though suspected: scalar block
   layout, the stride-4 `DataPrimitives` array, NMin, push constants, the
   vertex-stage SSBO, shader size.

How it was found (to reuse for the next driver problem):

* `$DXVK_FINAL_SPIRV_DUMP_PATH` (dxtest sets it to `<files>/final`) dumps
  each shader as the driver gets it, after DXVK's patching.
* `$DXVK_FFVS_OVERRIDE` (dxtest: `<files>/ffvs.spv`, used if present)
  replaces the fixed-function VS without a rebuild.
  `tools/quest/ffvs-variant.sh <name> <sed>` builds a variant (compiled as
  DXVK's build does; the unmodified one is word-for-word DXVK's),
  `tools/quest/ffvs-run.sh <name>` runs it on the Quest (~20 s) and prints
  whether the FF triangle drew and the driver's message.
* The headset must be awake: on the head, or `adb shell am broadcast -a
  com.oculus.vrpowermanager.prox_close` (undo: `...automation_disable`). It
  may then show a Guardian dialog that needs dismissing in the headset.
* Logs of every run: `out/quest-runs/` (local, not committed).

## Fixed 2026-12-15: `min` and `max` (all platforms but Windows)

`dfsrc_crt.h`'s C++ `min`/`max` (for windows.h's macros) were declared
`decltype(a < b ? a : b)`: with two arguments of one type that is a
reference to a parameter, dangling once the function returns.
`GetTileSize`'s `min(1024u, 16384u)` read garbage (gcc on x86: 0; clang on
ARM: 3915382912), so `GImage::Create` cut every menu picture into tiles
0xffffffff wide and none was drawn: no background, no cursor. They now
return a value (`decltype(true ? A() : B())`, the type the macros give).

## The game on the Quest: how it is put together

* `build/linux/flags.sh` has `DFSRC_ARCH=android-armv7` (the NDK's target,
  softfp, PIC, `DFSRC_ANDROID`); the game is otherwise the Linux build.
* `src/android/dfbhd/android.cpp` is all that is Android's own:
  * at the start (`main.c` calls it; SDL's activity calls `SDL_main`):
    stdout and stderr to logcat (tag `dfbhd`), `$DFBHD_DIR` = the app's files
    folder, message boxes to logcat only and answered OK
    (`DFSRC_NO_MESSAGEBOX`: SDL's would be an Android dialog no one sees);
  * before `Direct3DCreate8` (`dlls.c`): `dfxr_init`;
  * hooks on the vtables of DXVK's `IDirect3D8` and device: `CreateDevice`
    (always windowed; `dfxr_attach`), `Present` (the back buffer to
    `dfxr_frame`, not to the Android window), `Reset`, and the display
    modes: a virtual monitor of the usual PC modes with a 1280x960 desktop
    (DXVK alone offers only the panel's 4128x2208);
  * every 30 s the back buffer goes to `<files>/frame.ppm`: what the floating
    screen shows, seen from the PC (`adb shell screencap` has only the
    Android surface, black).
* Input: dfxr reads the Touch controllers with OpenXR actions
  (`/interaction_profiles/oculus/touch_controller`; synced each
  `dfxr_frame`, `dfxr_pad_read`). The game's modern build reads an Xbox pad
  through XInput (`xinput.c`); on Android `LoadLibrary("xinput1_4.dll")` is
  the main module and its `XInputGetState` (`dlls.c`) is
  `dfsrc_android_XInputGetState` in `android.cpp`: A, B, X, Y as they are,
  the sticks, the triggers, the grips as the bumpers, the stick clicks, the
  left menu button as Start. `[Controller] Enabled=1` in `modern.ini` (a
  Windows install may have 0).
* In a mission (`xinput.c` tells `g_PadInGame`) the Touch controllers,
  with 4 inputs fewer than the pad, are laid out as Team Beef's ports
  (RTCWQuest: A ducks, B jumps, Y the notebook, the right stick pressed
  uses), with the left grip as a shift, onto the pad's standard layout
  (so `[Controller]` still names the commands):

  | Touch | a mission | left grip held |
  |---|---|---|
  | left stick | move | move |
  | right stick | look | left/right: lean |
  | right trigger | fire | fire |
  | left trigger | scope | scope |
  | A | crouch | stand |
  | B | jump | binoculars |
  | X | reload | reload |
  | Y | map | night vision |
  | right grip | next weapon | previous weapon |
  | right stick click | use | use |
  | left stick click | prone | prone |
  | left menu button | Escape | Escape |

  A button keeps the command it gave when it went down until it goes up.
  Checked by a scripted pad (move, turn, crouch, fire: the ammunition
  30/270 to 27/270), and every row in the headset (2026-12-15).
* Unaligned memory: the game reads its files' structures in place at any
  address. ARMv7 does plain loads and stores anywhere, but clang merges
  neighbouring fields into LDM/STM, LDRD/STRD and VLDR/VLDM, which need a
  word address, and the Quest's arm64 kernel answers with SIGBUS (no
  `/proc/cpu/alignment` fixups). `src/platform/linux/armfixup.c` (32-bit ARM
  only), called from `seh.c`'s handler, does such an access a byte at a time
  and goes on; each place logs one line ("unaligned access fixed up at
  libmain.so+0x...") the first time and at 1,000 and 100,000. A hot one is
  worth fixing in the source: `FlickerColorAt` was (a copy through a type of
  alignment 1: a `memcpy` from the struct's own pointer type is an LDM too).
  Left: three in `CModel::MakeSurfBuffers`/`MakeSurfBuffers2`, once per
  mission load.
* Scripted runs: `<files>/steps.txt` (android.cpp) runs `build/run.sh`'s
  kind of steps from the game's thread: `wait`, `click x y` (the window's
  pixels: those of frame.ppm), `move`, `key`, `kdown`/`kup`, `pad` (in place
  of the controllers), `shot <name>` (`shot-<name>.ppm`), `mark`.
  `dfxr.log` has each step, and the frame rate every 10 s.
* The CPU: `dfsrc_cpuid` reports an Intel family-6 processor with MMX and
  SSE on machines without cpuid (the game stops without MMX).
* Platform fixes for bionic: `FILE` is `struct __sFILE`; no `backtrace()`
  before API 33 (`seh.c` walks the stack with the unwinder).
* The APK is debuggable (a development build): `adb shell simpleperf record
  --app com.dfsrc.dfbhd` profiles it without root.

### Running it

1. `build/android/dfbhd.sh`, `adb install -r out/android/dfbhd-armeabi-v7a.apk`.
2. Start it once (it makes its files folder), then copy the game's data
   into `/sdcard/Android/data/com.dfsrc.dfbhd/files/`: all of an installed
   game but its x86 binaries (`dfbhd`, `libdxvk_*.so*`). `EARLYERR.TXT` is
   data, not a log: without it the game cannot say what its early errors
   are.
3. `tools/quest/game-run.sh <name> [seconds] [--install] [--steps <file>]`:
   runs it, streams logcat, pulls `dfxr.log` and DXVK's log into
   `out/quest-runs/<name>/`; with `--steps`, a scripted run whose shots come
   back as `shot-*.png`: `tools/quest/game-run.sh sp1 150 --steps
   tools/quest/steps/sp-mission1.txt` goes into the first mission. The
   headset must be awake (on the head, or the proximity sensor overridden).

## Next steps

1. Input: text entry (player names) needs a keyboard: Android's
   on-screen one, or a virtual one on the floating screen. Once the head
   and hands are in the game (VR proper, below), aim with the right hand
   and turn by snap/smooth turn as Team Beef's ports
   (github.com/Team-Beef-Studios, RTCWQuest's `VrInputDefault.c`): the
   right stick's up/down then cycles the weapons.
2. The other missions: run each (the `tour-*` steps of build/run-steps
   show the maps), watch for new unaligned places and anything the driver
   refuses (`final/` dumps); the frame rate where the scene is heavy (the
   profile shows `UpdateOceanWaves` and `PrepareShadows` on the game
   thread, the driver on `dxvk-cs`).
3. VR, next: the grips of the other weapons (vrweapons.txt); a laser or
   the grenade charge bar; the weapon models
   aligned for the left hand (with their arms' rework); a
   crosshair or laser for the hand (not the HUD's); hands for the
   controllers (the arms model is hidden); the off hand (two-handed aim,
   as Team Beef's ports: aim from the weapon hand toward the off hand);
   eye resolution and frame rate (800x800 from the 1280x800 back buffer);
   recenter.
4. Other modal loops like the post-load "Continue" page (fixed: it now
   calls `pad_Poll`) may not read the pad: the mission's end, dialogs.
5. Movies (Bink: `libbinkw32.so` is not built for Android; the game skips
   them).

## Build environment (a fresh machine)

Needs the Android NDK r30, SDK build-tools 35.0.0 and platform 32
(dl.google.com), cmake, ninja, meson, glslang, a JDK. Paths:
`$ANDROID_NDK`, `$ANDROID_SDK` (`build/android/env.sh`). Then
`build/android/dxtest.sh` builds everything (OpenXR loader, SDL2, patched
DXVK, the APK).

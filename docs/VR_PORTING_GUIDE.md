# Converting a flat game to VR: a working guide

A playbook for an agent (Claude) porting a flat-screen PC game to a
standalone headset, distilled from the Delta Force: Black Hawk Down Quest
port in this repository. Its examples come from that port, but nothing
here assumes this engine: each step says what to find in *any* game and
what to do with it. Read QUEST_STATUS.md for what the DFBHD port did in
detail.

## 0. Ground rules (carry these into every project)

- Ask the user before committing; push only when asked. Keep the game's
  original data out of git (.gitignore it before the first commit).
- The headset stays offline: no Wi-Fi changes, no system updates, nothing
  that would make it reach the network. Use adb only.
- Proximity override for unattended runs, if the user approves it:
  `adb shell am broadcast -a com.oculus.vrpowermanager.prox_close`, and
  always `...automation_disable` afterwards, even when the run fails.
- Never dismiss system dialogs (Guardian, "controller required") with
  adb input: ask the user to wake the controllers.
- Other VR ports (Team Beef's JKXR, RTCWQuest, ...) are GPL: read them
  for design, never copy their code into a differently licensed project.
- Stop only the processes you started. If a run ends in the headset's
  Home with an empty crash log, the user probably took the headset: don't
  retry in a loop, report it.

## 1. Triage: what kind of port is this?

Answer these before writing code; they decide the whole plan.

1. **Source access.** Full source, a decompilation (as here), or only a
   binary? Without source the only seams are the graphics API and input
   APIs (a wrapper/injection port, like VorpX or a d3d proxy): stereo and
   head tracking are possible, hand aiming usually is not.
2. **Renderer.** Which API (D3D8/9/11, OpenGL, Vulkan, software)? On a
   Quest everything must end up on Vulkan or GLES: plan a translation layer
   (DXVK + a Vulkan driver, gl4es, Zink, ...) or a renderer rewrite.
3. **Architecture.** A 32-bit x86 game needs either a recompile for ARM
   (source) or emulation (box86/FEX: usually too slow for 72 Hz stereo).
   Check pointer-size and alignment assumptions early.
4. **Camera model.** Find the single place the game builds its view
   (here `SetCamera`/`DrawGameFrame`): yaw/pitch/roll angles, a matrix, or
   a quaternion? Units (here 16.16 fixed point, 1 unit = 1 m; angles 2^32
   a turn)? Axis convention (here x forward, y left, z up)? Write these
   down at the top of the VR code; every bug later is a convention bug.
5. **Frame structure.** Can the scene be drawn twice per frame (once per
   eye) without side effects? Look for per-frame state that a second draw
   would advance: particles, animation clocks, "already drawn" flags,
   occlusion queries, HUD draw-once logic.
6. **Weapon/aim model.** Where does a shot start and which direction does
   it take? Usually "from the eye along the view": you will need to split
   aim from view.

## 2. Bring-up order (each step shippable and testable)

Do them in this order; each one is useful on its own and makes the next
one debuggable.

1. **Flat on the headset.** The game running as an app, its picture on a
   floating quad layer (OpenXR quad, ~2.4 m wide, 2 m ahead, in LOCAL
   space). Input from the controllers mapped to the game's gamepad or
   keyboard API. This proves the toolchain, the renderer translation and
   performance headroom.
2. **A scripted test harness** (before any VR feature; see section 4).
3. **Stereo + head tracking.** Per eye, the game's camera times the
   head's pose; render each eye into its own swapchain image (own render
   target and depth, not the back buffer). Keep the HUD and menus on the
   quad. Turn with the stick, in snap or smooth steps, on the body yaw, never
   the head's.
4. **Comfort.** A vignette for artificial motion, no forced camera moves
   (cutscenes and death cams go to the flat quad), no head bob or weapon
   sway applied to the view.
5. **Hand aiming.** Decouple the aim from the view: the body's yaw/pitch
   come from the controller, the eyes from the head. Shots leave the
   muzzle (hand pose + weapon offset), not the eye. Hide first-person arms
   that no longer match the hands.
6. **Per-weapon config.** A text file next to the game's data with
   per-weapon grip offsets, written with defaults on first run, re-read
   while playing (by mtime). Write it from the game, not with adb push: a
   pushed file is owned by `shell` and the app cannot rewrite it.
7. **Two-handed aim.** The off hand's grip, within reach in front of the
   main hand, makes the aim the line from main hand to off hand.
8. **Aim feedback.** Trace the weapon's ray (the game's own line-of-sight
   and terrain tests) and draw a dot at the hit, projected per eye, since
   a 2D crosshair is wrong in stereo.
9. **Physical actions.** Throws from hand velocity: record the hand's
   velocity in a ring buffer and take the peak of the last ~0.15 s at the
   release. Map any "hold to charge" UI to the swing's power.
10. **Vehicles and mounted guns.** The view rides the vehicle; mounted
    guns are aimed by the hand; give each a configurable eye offset.
11. **Haptics.** Damage (scaled by its share of health, longer on death),
    a very light tap per shot; an off switch (a file).
12. **Menus.** A controller ray intersected with the quad drives the
    cursor; trigger/A click, B back.
13. **Scopes and sights.** As JKXR does it: raise the weapon to the eye with
    both hands to engage; show the game's own scope view head-locked;
    aim from the hands, smoothed; stick zoom.

## 3. Architecture that kept working

- **A thin XR layer** of our own (here `dfxr`) over OpenXR: session, eye
  swapchains, quad layer, actions (aim/grip poses, buttons, haptics),
  reference spaces. The game never calls OpenXR directly.
- **A platform glue file** (here `android.cpp`) with all VR math: head
  and hand poses to game angles, two-hand logic, throw recording,
  smoothing, the pointer. The game code only calls a few C functions:
  `vr_begin(ang, pos, ..., aim)`, `vr_eye_pos(eye)`, `vr_hud()`,
  `vr_fire()`, `vr_hurt(...)`.
- **Small, guarded hooks in the game** (`#ifdef` the platform) at:
  the frame's camera set-up, the eye loop, the shot origin and direction,
  the throw, the HUD's crosshair, the weapon-model placement. Each hook
  is a few lines and falls back to the flat behaviour when VR is off.
- **One global "hand mode"** (here `g_VrHand[0]`: 0 off, 1 on foot,
  2 mounted, 3 scoped) checked by every hook, set each frame by the
  frame code. Reset it every frame so a stale mode cannot leak.
- **Everything optional and live-tunable:** files in the app's files
  folder (`vrsize`, `nohaptics`, the weapon file) rather than rebuilds.

## 4. Testing without a person in the headset

The single biggest accelerator. Build it in step 2.

- A **runner script** that installs, launches, waits N seconds, pulls
  the logs and screenshots into `out/<run>/`, and leaves the device clean
  (here `tools/quest/game-run.sh`).
- A **steps file** the game reads at start, with commands that feed fake
  input on a timeline: `wait`, `key`, `click x y`, `pad ...`,
  `head yaw pitch roll`, `hand yaw pitch x y z`, `lhand x y z grip`,
  `swing vx vy vz`, `point u v`, `hurt n`, `shot name`, `mark name`.
  The fake poses replace OpenXR's in the glue layer, so the whole path
  past the headset is exercised.
- **Screenshots** of the flat back buffer and of each eye. Crop and
  montage the region you are checking before looking at it.
- **Logs with numbers**, not just events: "throw at 6.71 m/s, yaw -61.1,
  pitch 26.6"; "scope on (the hand 0.18 m from the head, both hands)";
  "left grip at 0.30 m, 100% along the aim". Assert on them with grep.
- Find **menu click coordinates** from screenshots; record each menu path
  once as a reusable prefix.
- Expect the first launch after an install to be slower; give it time.
- Scripted tests prove the logic; feel (smoothing, distances, offsets)
  only the user can judge. Ship tunables and ask.

## 5. Pitfalls met (and how they showed up)

- **Conventions:** game axes vs OpenXR's (x right, y up, -z ahead) vs the
  renderer's. Write the conversion once, test with yaw-only, then pitch-only
  poses, and log the angles.
- **Turn accumulation:** add only the change the game made to the body
  yaw since the last frame, or the head's yaw feeds back into itself.
- **Input routed through the game's command system** may not reach the
  code you hooked (the grenade release used a second attack command).
  Trace the input to the hooked code before assuming it arrives.
- **Mouse emulation:** warping the OS cursor (SetCursorPos and friends)
  produced stray moves; post move messages at the pointer and freeze the
  cursor while a button is held, so the press and release land together.
- **State left over from a previous session** (a sight toggled on) looks
  like a bug in new code. Check the starting state of every test.
- **Render resolution:** the game's back buffer is rarely enough per eye;
  give the eyes their own targets (here 1600x1600) and measure fps.
- **Unknown values:** a sensor value can be stale or missing (no hand
  for a frame). Represent "unknown" (e.g. -1) and make every toggle ignore
  it rather than treat it as "far away".
- **Linkage and types** in decompiled code: incomplete types and missing
  macros; use raw offsets in the hooks rather than dragging in headers.

## 6. Per-game checklist

Copy this into the new project's status doc and fill it in.

```
[ ] source / decompile / binary only
[ ] renderer API -> translation path on the headset
[ ] arch: native ARM build possible?
[ ] camera function: name, angle/matrix format, units, axes
[ ] second draw per frame safe? (list per-frame side effects)
[ ] shot origin/direction function
[ ] HUD/crosshair drawing function
[ ] first-person weapon model placement
[ ] input API (gamepad/keyboard/mouse) to feed from controllers
[ ] menu/UI coordinate space
[ ] scripted runner + steps file working
[ ] flat on quad / stereo / hand aim / two hands / feedback /
    throws / vehicles / haptics / menus / scopes
```

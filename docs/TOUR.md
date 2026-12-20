# The tour: retail, legacy and modern in many missions

This file tells how to start any mission of the single player game, and
gives the results of a comparison of the three executables in nine
missions:

* **retail**: the retail `dfbhd.exe` (`build/retail-run.sh retail`).
* **legacy**: our link of the scored build
  (`src/built/Release/dfbhd-link/dfbhd.exe`, `build/retail-run.sh ours`).
* **modern**: `make modern` (`out/dfbhd-modern/`,
  `build/run.sh out/dfbhd-modern`).

## How to open all missions

In retail, the missions of a campaign open one by one. The game has a
cheat pilot: `ListCampaignMissions` (0x4e08d0) opens each mission of
`MisList.txt` for the pilot whose name is the text `Menu/CS_SUPERFUZZY`
of `game.bin`. In the US release this name is **Vendela**. This works
for retail, legacy and modern, and for the missions of *Team Sabre*.

`build/cmp/unlock.py <dfvplr.sav>` writes the name "Vendela" into the
first pilot of `dfvplr.sav`. It also sets the flag `PLAYER+0x3544` to 1.
Without this flag, `initnewgame` (0x4e1220) sees that all campaigns are
open for the first time, and shows the credits and the movie of the end
(this is why the earlier tries showed the credits).

Then all 27 missions are in the list INSTANT ACTION of the screen Single
Player, in this sequence: the 11 missions of *Team Sabre*, then the 16
missions of *Black Hawk Down* (line 0 is "Drug Smuggling Harbor", line 11
is "Marka Breakdown"). The arrow under the list moves the list by one
line. A player can also type the name "Vendela" in Player Info.

Procedure:

1. Run the game one time. The game writes `dfvplr.sav` (for retail and
   legacy: `out/run/game/`; for modern: `out/dfbhd-modern/`).
2. Run `build/cmp/unlock.py` on that file.
3. Run a steps file of the tour: `RUN_STEPS=build/run-steps/tour-<mission>.txt`.

## The steps files

`build/run-steps/tour-<mission>.txt` starts one mission from the list
INSTANT ACTION and takes these pictures:

| Picture | When |
|---|---|
| `mission`, `loadout`, `load1`, `brief` | the menus, the load and the briefing |
| `game1` | 15 s after the start of the mission |
| `game2` | 30 s |
| `game3` | 60 s |
| `game4` | 70 s, after one turn to the right (`move 300 0`) |

The player does not move. In some missions the player is in a vehicle
that moves (Marka Breakdown, Gasoline Alley, River Raid): then the
pictures show the same place, but not at the same time to the frame.
The time of the load is not the same in each run. Thus compare the
pictures of the game by eye and with `build/cmp/grid.py`, not pixel by
pixel. The pictures of the menus must be identical.

## The missions

| Mission | Steps file | Place, time |
|---|---|---|
| Marka Breakdown | `tour-marka.txt` | desert, day; on a Humvee (.50 cal) |
| Bandit's Crossing | `tour-bandit.txt` | river, dusk; on a boat |
| River Raid | `tour-river.txt` | desert, morning; in a helicopter |
| Gasoline Alley | `tour-gasoline.txt` | town, evening; on a Humvee |
| Radio Aidid | `tour-radio.txt` | city, night |
| Irene | `tour-irene.txt` | city, day; Black Hawks |
| Jungle Airfield Takedown | `tour-jungle.txt` | *Team Sabre*: jungle, dawn, fog |
| Doroud Oil Drilling Platform | `tour-doroud.txt` | *Team Sabre*: sea, night |
| Rebel Mountain Stronghold | `tour-rebel.txt` | *Team Sabre*: mountains, day |

## The results

All runs end with "still running": no build crashes or hangs in these
missions. The Wine logs of the three builds have the same errors (only
the known `resource_unload` lines of Direct3D).

The numbers are the largest difference of mean brightness of a cell of
`build/cmp/grid.py` (8 x 6 cells, 0..255), against retail, for the
pictures `game1`, `game2`, `game3` and `game4`. The pictures of the menus
(`mission`, `loadout`) are identical in all runs. In the briefing the
button "Continue" blinks, thus `brief` can be 2.

| Mission | Legacy | Modern | Notes |
|---|---|---|---|
| Marka Breakdown | 14 34 17 97 | 8 10 12 60 | The Humvee drives: the same views, other times. Houses (470,90,800,300 of `game2`): retail 119/114/103, legacy 121/116/105, modern 120/114/103. |
| Bandit's Crossing | 2 2 13 1 | 2 2 0 0 | The same pictures. `game3`: a yellow mark of the radar blinks. |
| River Raid | 1 26 32 18 | 1 13 18 19 | In a flying helicopter: the view turns with it. |
| Gasoline Alley | 2 21 3 10 | 2 19 4 10 | The truck in front moves. |
| Radio Aidid | 2 2 2 1 | 2 2 2 1 | Night vision: the same pictures (the noise of the goggles). |
| Irene | 4 6 5 1 | 5 5 5 1 | The same pictures. |
| Jungle Airfield Takedown | 2 3 1 9 | 17 16 32 14 | In a flying helicopter. Modern is some frames before the others (a shorter load). |
| Doroud Oil Drilling Platform | 0 0 0 1 | 1 1 1 1 | The same pictures. |
| Rebel Mountain Stronghold | 4 2 9 30 | 6 1 9 70 | In a helicopter, in a fight: the flashes of the guns and the marks of the radar come at other times. |

The text of the messages ("An objective has been added." and the
directive) at `game1` has the same count of white pixels in the three
builds, in all nine missions.

Before the fixes below, the tour showed two differences in all missions,
in legacy and in modern: no message of the game on the screen, and no
mark of the hits on the radar.

## The fixes

The tour found these errors of the decompilation. All are in the shared
source; `make link` and `make progress` pass.

* **The marks of the hits on the radar** (`hud.cpp`). Retail draws a
  red or yellow sector on the radar when a round hits the player or
  passes near the player (`DrawHitSectors`, 0x5035f0). Our source had
  `g_HitMat` as a global of its own that no function set, thus
  `DrawHitSectors` stopped at its first test. Retail reads 0xbf6b84, the
  material of `g_DamageTex` (dmgslice.tga). Evidence: the yellow sectors
  of Gasoline Alley, Bandit's Crossing and Marka Breakdown were in retail
  only. A debug build with logs showed that `RoundPassBy` calls
  `AddHudHit` correctly. Now `g_HitMat` is a macro to `g_DamageTex.mat`.
* **The messages of the game** (`hudmisc.cpp`). The two lists of
  `DrawFadeLines` (0x50ace0), "An objective has been added." and the
  directives, are the logs 2 and 3 of `g_TextLogs` (pilot.cpp), one line
  before each log: 0x875f88 and 0x87738c. Our source had two arrays of
  their own that no function wrote. Evidence: at 15 s in each mission,
  retail showed the messages and legacy and modern did not. After the
  fix, the message of Bandit's Crossing has the same pixels as retail.
* **The script of the mission** (`script.cpp`). `ScriptInit` (0x496b20)
  loads `game.wac`, then the `.wac` file of the mission. It must use
  the name of the mission file (0x9f1f62, `g_9f1f62`). Our source used
  `g_MissionName` of `scores.cpp` (0xd0c650, the title of the mission),
  thus `SPBHD_xx.wac` was not found. `build/dataextent.py` now reports
  this class of error (`SPLIT`).
* **The player list of the command map** (`cmap.cpp`): 24 lines, not 32
  (`SPLIT`: retail's loop ends at `g_PlayerLines[24]`).
* **`g_EditorFlags`** (`cinema.cpp`): the table of retail (Show_Ticks,
  Use_System_Events). The link had a stub of zeros.

Two new checks are in `make progress`:

* `build/dataextent.py`, `SPLIT`: one symbol of ours that the identical
  functions use for two retail objects.
* `build/addrdups.py`: two definitions in the source with the same
  retail address (as `g_HitMat`).

## Open differences

No difference of the rendering stays open in the nine missions. These
differences stay, and they are not errors of the decompilation:

* **Timing.** In vehicles (Marka Breakdown, River Raid, Jungle Airfield
  Takedown, Rebel Mountain Stronghold) the view moves. A small change of
  the load time moves the picture: the grid numbers are large, but the
  pictures show the same objects, light, fog and sky. In Jungle Airfield
  Takedown, modern is some frames before retail; the sky of modern
  `game1` agrees with the sky of retail `game3`.
* **Flashes and marks of hits.** In Rebel Mountain Stronghold, `game4` of
  retail and legacy shows the flash of a gun, and modern does not. A test
  with one picture each second (40 pictures) gave the same count of
  bright pixels in retail and modern at each second. Thus the flash is
  present in modern, at another time.
* **The button "Continue"** of the briefing blinks. The `brief` picture
  can be different by 2.
* **The worklist of `out/progress/nearcheck.csv`.** It gives the
  operands of the near functions that are different from retail. Most
  are differences of the order of the registers or loads. Another agent
  examines the near functions; the tour did not find an effect of them
  on the screen.

The first tour did not examine these items: the multiplayer, the
cinematics in the missions, the end of the missions, and the sound. The
second tour (below) examines them.

# The second tour: the end of the missions, the sound, the multiplayer

The second tour compares retail, legacy and modern in the areas that the
first tour did not examine. The tools are in `build/cmp` (README.md):
`tour-run.sh` runs one build with a steps file, `memhack.py` changes the
memory of the running game, `audio.py` measures the captured sound, and
`build/run-mp.sh` runs two games on one Docker network (`MP_GAME_A/B`,
`MP_EXE_A/B`, `MP_CD_A/B`, `MP_PLR_A/B` select the build and the pilot
of each side).

## The end of the missions and the cinematics

Steps files: `end-win.txt`, `end-lose.txt` (Bandit's Crossing, the pilot
of `unlock.py`) and `end-campaign.txt` (the first mission of the
campaign, a new pilot).

To end a mission at a known time, the step `patch` changes the test of
the end of the game in `ServerCheckGameOver` (0x4a2ba0) in the memory of
the game. The win replaces the jump with NOPs and pushes 1; the loss
pushes 2. The pattern is unique in the three exes.

Results:

* The sequence is the same in the three builds: a camera move or the
  cinematic of the end (with the black bars), then the screen of the
  statistics ("Press ENTER to continue, or R to restart mission"; for a
  loss, "Game Over. Mission Incomplete."), then the screen Single Player.
* The pictures are the same, except the first frames of the camera move
  (timing).
* The pilot file after the mission (`dfvplr.sav`) has the same MD5 in
  the three builds, for the win, the loss and the campaign.
* In the campaign, the win opens the next mission (Kharq Island Oil
  Terminal) in the three builds.
* The movies of Options > Credits (`movies.txt`: "Irene", the movie of
  the end, and the credits). Legacy has the same pixels as retail in
  each picture, except one picture of the credits that scroll (the text
  is 1 line lower: timing). Modern plays our open-source Bink player
  (docs/MODERN.md): the pictures show the same frames of the movies, but
  some frames later than retail (for example the tank of the movie of
  the end is a few pixels to the left). The pages of the options before
  and after each movie have the same pixels.

## The sound

Steps file: `sound.txt`. It marks the times in `steps.log` (the step
`mark`): the music of the menu, the briefing, the start of Bandit's
Crossing, and gunfire (3 bursts of 3 s).

The capture: `RUN_AUDIO=pulse` (the image `dfsrc-audio`, docker/audio)
plays the sound of Wine into a PulseAudio null sink, and `parec` records
it in real time. Do not use the ALSA null device (`RUN_AUDIO=1`) for a
comparison: it has no clock, and Wine plays about 3.5 times too fast.

Results after the fix below (`audio.py --seg`, RMS of the 16-bit
samples):

| Part | Retail | Legacy | Modern |
|------|--------|--------|--------|
| Music of the menu (40 s) | 1213 | 1214 | 1213 |
| Start of the mission (15 s) | 4053 | 4079 | 3985 |
| Gunfire (18 s) | 4647 | 4673 | 4700 |

The energy in the octave bands agrees in the three builds (the music:
70 % below 125 Hz in each build). The peaks are the same (5918, and
32767 for the gunfire). The RMS of each second changes with the timing
of the speech and the shots. Modern starts its sound 3 s later (its
start-up is slower); this is not a difference of the game.

### The fix: the speech of the missions

Before the fix, the start of the mission in legacy and modern had less
energy between 500 Hz and 4000 Hz than retail: the radio speech did not
play. The samples of the mixer channels (`memhack.py --chan`) were the
same; the dump of the globals (`build/memdiff.py`) showed `g_RadioCount`
= 0x9d and `g_RadioB` = 0x10000 in retail, and 0 in our link.

Cause (`missiondlg.cpp`): retail has one structure, `g_DlgSay`
(0x7fab58), of 0x24 bytes. The callback of the dialog volume writes its
fields +0x18, +0x1c and +0x20. Our source had a structure of 0x18 bytes
and three other globals (`g_RadioA`, `g_RadioCount`, `g_RadioB`) at
0x7fab70..0x7fab78. Thus the callback wrote into the structure, and
the radio code read the other globals. Now the three names are macros
to the fields of `g_DlgSay`. After the fix the bands of legacy and
modern agree with retail.

## The multiplayer

Steps files: `mp-host.txt`, `mp-join.txt` (find, join, play) and
`mp-face-host.txt`, `mp-face-join.txt` (combat). In the combat test the
client writes its place to a shared file (`getpos`) each 2 s. The host
goes 5 m in front of it and turns to it (`setpos`). The client fires
first; then the host fires. F10 shows the scores. The game is a "LAN
IP" Deathmatch (`dfv.cfg`: `mp_eula_accepted 1`, `mp_service 2`).

The tests (host + client):

| Test | Map, game type | Result |
|------|----------------|--------|
| retail + retail | Crude City Conflict, DM | the reference |
| legacy + retail | Crude City Conflict, DM | as the reference |
| retail + legacy | Crude City Conflict, DM | as the reference |
| modern + retail | Crude City Conflict, DM | as the reference |
| retail + modern | Crude City Conflict, DM | as the reference |
| legacy + retail | Tequila Sunset, DM | the client kills the host |
| modern + legacy | Tequila Sunset A, TDM | both see each other; teams Blue and Red |

In each test:

* The client finds the game ("Games Found: Untitled") and joins.
* Both sides show "Number of players: 2" and the names.
* Each side sees the soldier of the other side, and its moves.
* The shots of the client kill the host ("Mongoose killed Vendela with a
  shot to the head."). The scores agree on both sides.
* An earlier test (retail host, legacy client) showed that the shots of
  the host kill the client.
* The screens Multiplayer, Host Game and the search of Join Game have
  the same pixels in the three builds (0 different pixels).

The host menu has these game types: Deathmatch, Team Deathmatch, Team
King Of The Hill, Search and Destroy, Attack and Defend, Capture The
Flag and Flag Ball. It has no co-operative game type; the tour did not
test co-op.

### The fix: the state of the server and three other globals

`build/memdiff.py` and the data stubs of the link
(`src/built/Release/dfbhd-link/stubs.txt`) showed names that no file
defines, for objects that another name holds. The link gave each one a
stub of zeros: two objects in our link, one in retail.

* `gameloop.cpp` `g_SvrStatus` is `g_ServerStatus` (0x9e4748,
  serverlog.cpp). With the stub, the state of the server did not go to
  3 (playing). `ServerFireMsg` (0x499db0) returns when the state is not
  3: thus (by the code) a legacy or modern server did not accept the
  shots of its clients. After the fix, a retail client kills the legacy
  and the modern host.
* `links.cpp` `g_Unknown9f22a8` is `g_9f22a8` of menus.cpp (0x9f22a8,
  the capture time of the flags; retail 0xf in the dump, our link 0).
* `overlay.cpp` `g_ChatMacros` is `g_9f22d8` of menus.cpp (0x9f22d8, the
  chat macros F1..F10 of the pilot). With the stub the macros were
  empty.
* `script.cpp` `g_b63e34` is `GRMINST::all` + 0x24 (the faces of the
  soldiers). With the stub the script variables "face" and "nearface"
  were 0 (retail 8).

`build/addrdups.py` (in `make progress`) now also examines an `extern`
with a retail address that no file defines: it finds this class of
error.

### A fault of the test tool

The first combat tests showed "Connection Interrupted" and then "WE LOST
THE SERVER!" on the client, also with two retail games. The cause was
`memhack.py`: it read all the image of the game through
`/proc/<pid>/mem`, and this stopped the game for some seconds. Now it
reads the addresses from the exe file, and the fault does not occur.

## Other screens

* Options (General, Audio, Remap, Credits), Player Info, the EULA of the
  multiplayer and the screen Multiplayer: 0 different pixels in legacy
  and modern (`screens.txt`).
* The views (`views.txt`, Marka Breakdown, on the .50 cal of a Humvee):
  the night vision, the small map and the full map (cmap), the chase
  view, the view from the vehicle and the first person view. The
  pictures show the same objects, colours and texts in the three builds.
  The Humvee moves, thus the pictures are different by the time (as in
  the first tour).
* On foot (`scope.txt`, Bandit's Crossing, on the boat): the keys of the
  scope, the zoom of the scope, the night vision and the two maps. The
  three builds show the same pictures (the boat moves: the pixels are
  different by the time). The M16 of this mission has no optical sight.

## Open differences of the second tour

* None that the tests found in the game. The differences of the pictures
  and of the RMS of each second come from the timing.
* The movies in modern show some frames later than retail
  (docs/MODERN.md, "To review").
* The tour did not test: co-op (the game has no co-op type in the host
  menu), the vehicle views in multiplayer, and the optical sight of a
  sniper rifle.

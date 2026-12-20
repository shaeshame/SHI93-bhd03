# dfbhd.exe: notes for the modern build

This file records retail behaviour that is not a bug, but that the modern
build of the game must examine. Each item gives what the retail code does
and the address of the function. The modern build can keep, change or
remove the behaviour; record the decision here.

## To review for the modern build

* The movies of Options > Credits (docs/TOUR.md, the second tour,
  `build/run-steps/movies.txt`): our Bink player shows the same frames
  as retail, but some frames later (the pictures at 3 s, 10 s and 30 s of
  the movie of the end and of "Irene"). Examine the start time of the
  player and its frame clock.

## Decisions

* No CD check (`main.cpp`, `CheckCD` 0x4699d0 and `GameStart`). Retail
  reads the drive letter of the disc from `assets.cd` into `g_GameDir`.
  `CheckCD` then sets `g_HaveCD` only when `dfbhd\dfbhdi.BIK` on that
  drive has 300000000 bytes or more and the volume is a CDFS volume with
  the name DFBHD. On the disc the file has 30888360 bytes. Thus the
  directory of the disc must give a false size, as a protection from
  copies. Without `g_HaveCD` the main menu makes Single Player and
  Multiplayer grey. The modern build sets `g_HaveCD` to 1, and
  `g_GameDir` to `.`: the game reads the files of the disc (the movies)
  from `dfbhd\` in its own directory. `build/variant.sh` puts them there.
* The blocks of globals (`src/dfbhd/gblocks.h`). In retail some groups
  of globals are one object: a function clears the group, or copies into
  it, from its first address. Before, our source declared each member as
  a separate global. Thus the clear or the copy wrote over the globals of
  other modules in our link: for example, the memset of `InitClient`
  cleared 0xa7d94 bytes after our `g_ClientDone`. Now each group is one
  object in the source, in all builds, and the old names are macros to
  its fields (the scored code does not change):

  | Block | Bytes | The function | Header |
  |---|--:|---|---|
  | 0x71f4b8 `g_ClientBlock` | 0xa7d94 | `InitClient` 0x4258d0 | `blk_client.h` |
  | 0x714410 `g_ItemBlock` | 0x1000 | `ClearItems` 0x414c30 | `blk_items.h` |
  | 0x9f52a0 `g_Sums` | 0x18 | `StartMission` 0x4b9460 | `blk_sums.h` |
  | 0x9f20b4 `g_Details` | 0x28 | `ApplyGameOptions` 0x4daf30 (a copy) | `blk_detail.h` |
  | 0xb7fe60 `g_Unknownb7fe60` | 0x8b8 | `InitGSys` 0x4f90c0 | `blk_gsys.h` |
  | 0x9f3660 `g_TextColors` | 0x28 | a table: `StartMission`, `overlay.cpp` | `blk_colors.h` |
  | 0x9ddb10 `g_NwGate` | 0x194 | `NwGateLogin` 0x485640 | `nwgate.h` |
  | 0xbf0058 `g_bf0058` | 0x22c | `InitHud` 0x500bd0, `Hook467970` | `hudblock.h` |

  These were one structure before: 0x96c290 `g_PlayerState` (0xe48),
  0x9f72e0 `g_GameStats` (0x2bb8, `MakeGameStats`), 0xa11730 `g_Credits`
  (0x24), 0xf64ec0 `g_Keys` (0x610), 0xf654e0 `g_Sys` (0xbc, `WinMain`)
  and 0xf655a0 `g_Timer` (0x28, `WinMain`). `structscan.py` also gives
  0xe5d750 (0x201c bytes, `LodStorageStream::LodStorageStream` 0x538990):
  this is not a block. The constructor clears its own object
  (`memset(this, 0, sizeof(*this))`), and the scan takes the address in
  `ecx` from the function before it.
* The block of the HUD globals, 0xbf0058..0xbf0284 (`hudblock.h`).
  `InitHud` and `Unknown501fc0` clear 0x22c bytes from `g_bf0058`, and
  `Hook467970` fills fields of the block by their offsets. In our link
  `g_bf0058` has 0x14 bytes: the clear set `g_MapObj` to 0 and wrote
  over the table of the HUD hits, and `UpdateHudHits` failed in the first
  frame of a mission. The modern build gives `g_bf0058` the 0x22c bytes,
  and each name of the block is a field at its retail offset.
* The other blocks of globals: `InitClient`, `ClearItems`,
  `StartMission`, `InitGSys` and `ApplyGameOptions` clear (or copy into)
  their blocks of the table above. An earlier modern build cleared each
  member at our address (`dfsrc_blocks.h`, `src/dfbhd/blocks.c`,
  `build/blocks.py`). Those files are removed: each block is now one
  object in all builds (the table above), thus the one memset (or copy)
  of retail is correct.

## The sound mixer

The scored build links NovaLogic's assembly mixer (`src/dfbhd/mixer.asm`,
docs/DFBHD.md, "How the mixer works"). The assembly uses MMX and changes
its own code. The modern build uses a C version of it,
`src/dfbhd/mixc.c` (with `mixc.h`), and does not link `mixer.obj`.

* `mixc.c` has the state and the algorithm of the assembly: 24 channels,
  each with a current sound, a loop sound and a queue of 16 sounds; the
  mix at 22050 Hz; each output sample is the mean of 4 reads of the
  sound; the gains come from the two pan tables of the assembly (copied
  into `mixc.c`) and from the volume squared; the output stage has a
  64-sample delay, a 128-sample low band and the two-tap echo of the
  reverb settings. It calculates with 16-bit words and saturates them as
  the MMX instructions do.
* It sets `g_Ticks60a924` and `g_Unknown60a928` (the level of channel 0)
  each 1024 samples, as the assembly does. The game reads them.
* It also defines the other names that `mixer.asm` exports: `g_DsRate`,
  `g_DsBlockAlign`, `g_DsMode`, `g_DsChannels`, `mix_Reset`,
  `mix_Queued`, `SoundDoneThunk`, `dsnd_Restore` and `dsnd_Suspend`.
* The functions have C arguments. `audiowav.c` and `sndbank.c` call
  them under `#ifdef DFSRC_MODERN`. The retail `__asm` calls with
  registers stay in the `#else` branch, thus the scored objects do not
  change.
* The game calls the mixer from its main thread. The audio thread of
  SDL calls `mixc_Fill`. A critical section keeps the state of the mixer.
  (The assembly used two flags, and a fill wrote nothing while a flag
  was set.)
* The modern build fixes the retail bugs of the mixer
  (docs/RETAIL_BUGS.md, "The sound mixer"): `reverb.def` is read from
  `localres.pff`, the gains of its echoes are on the correct taps, the
  ADPCM music is not swapped, the guard of a 16-bit sound is correct,
  `mixc_Count` counts the channels of a sound, and an ADPCM file is not
  freed two times. `/D DFSRC_MIX_RETAIL` gives `mixc.c` without these
  fixes, with the output of the assembly.
* The retail form of `mixc.c` gives the same output as the assembly.
  `make mixtest` (`build/mixtest.sh`) builds one scenario
  (`build/mixtest.c`) two times, with `mixer.obj` and with `mixc.c`
  (`/D DFSRC_MIX_RETAIL`):
  sounds of each format, loops, stops, changes of the parameters, music
  blocks, the 4 reverb settings of the retail `reverb.def`, 2 and 6
  output channels. The output samples and the levels must be identical,
  bit for bit. The differences are only in cases
  that the retail game does not have:
  * A sound of 0 samples: the assembly loops without end. `mixc.c` plays
    nothing on that channel.
  * A read after the 4 guard samples (only at a very high pitch): the
    assembly reads the memory after the sound. `mixc.c` reads from the
    start of the sound.
  * A `g_SndMode` that is not 0..19: the assembly reads after its table
    of settings. `mixc.c` uses the setting 0.
  * A fault in `reverb.def`: the assembly shows a fatal error. `mixc.c`
    stops the parse and keeps the settings that it has. (The retail game
    does not read `reverb.def`: docs/RETAIL_BUGS.md.)
* `make mixtest` then builds `build/mixtest.c` with `/D FIXTEST` and
  `mixc.c` as the modern build has it. This program checks each fix of
  the mixer, and prints one line for each check.
* `build/link.sh` removes `mixer.obj` from the objects of the link when
  `DFSRC_CFLAGS` has `/D DFSRC_MODERN`, and does not give
  `/SECTION:_text,ERW`. In the scored build `mixc.c` has no code: its
  whole text is in `#ifdef DFSRC_MODERN`. (In the modern build, `lib.exe`
  shows LNK4006 for the names that `mixc.obj` and `mixer.obj` both
  define. The library is not linked; ignore these warnings.)

## The sound output: SDL2

The scored build plays the mix through DirectSound (`dsound.c`): the
timer thread fills a DirectSound buffer. The modern build uses SDL2 (an
open-source library, zlib licence) in place of DirectSound.

* `dsound.c` loads `SDL2.dll` at run time (`LoadLibrary` and
  `GetProcAddress`). It has its own declarations of the 7 functions and of
  `SDL_AudioSpec`. VC6 does not compile the headers of SDL.
* `dsound_Open` opens the audio device of SDL: 16-bit samples,
  `g_DsRate` (22050 Hz), `g_DsChannels` (2 or 6), buffers of 512
  samples. SDL converts the output to the format of the device. The
  callback of SDL calls `mixc_Fill`. `dsound_Update` (the timer) does
  nothing.
* When the game is not active (`WM_ACTIVATEAPP`), `dsnd_Suspend` pauses
  the device, and `dsnd_Restore` starts it again. Retail has the same
  result: a DirectSound buffer without the global focus is silent, and
  the timer does not fill it. If the mixer started while the game was
  not active, `dsnd_Restore` opens the device.
* If `SDL2.dll` is not there, or SDL cannot open a device, the game runs
  without sound. The modern debug build writes the cause in `dfsrc.log`.
* `build/variant.sh` puts `SDL2.dll` and its licence, `README-SDL.txt`,
  into the game directory of a modern variant. It takes them from the
  official release `SDL2-2.32.10-win32-x86.zip` (sha256
  `d72b0728a315ab25ad43123b89baa2ab6fd7c335a43f737213685d29fd2aa4fe`).
  It keeps the zip in `out/`, and downloads it when it is not there. It
  stops if the sha256 is not correct. The repository does not contain the
  DLL.
* To test without an audio device (for example in the build container),
  set `SDL_AUDIODRIVER=disk`: SDL then writes the output (16-bit
  little-endian samples) into the file that `SDL_DISKAUDIOFILE` gives.
  Wine gives the environment to the game.

## The Bink player (no proprietary Bink library)

Retail plays its movies with `binkw32.dll`, the Bink library of RAD Game
Tools. This library is proprietary. The modern build replaces it with
our `binkw32.dll` (`src/modern/binkw32/`), which uses the Bink decoders
of FFmpeg. The game code does not change: `dfbhd.exe` of the modern
build imports the same eight functions from `binkw32.dll`.

### What the game uses

* `PlayBink` (`credits.cpp`, 0x4d6750) is the only caller. It plays a
  movie on the full screen. `PlayMovie` (`keyremap.cpp`, 0x4e6890)
  finds the file: in the current directory, else in `dfbhd\` of
  `g_GameDir`.
* The movies: `dfbhdi.BIK` (the intro, `menus_Init`), `dfbhdo.BIK` (the
  end of the campaigns, `mnusingle.cpp`), and the `PARAM1` movie of a
  campaign with the flag `PLAY_BINK` (`newgame_Start`), or of a button
  `play_bink_now`. The data names `dfbhdi.bik`, `dfbhdm.bik` and
  `dfbhdo.bik` (`localres.pff`), and `GP.BIK` (`resource.pff`).
  `menus_Init` also tries `prolog.BIK`. The discs have only the three
  `DFBHD*.bik` files (Bink version `i`, 640 x 480, 30 frames each
  second, one stereo audio track at 22050 Hz). A movie that is not
  there does not play.
* The eight imports: `BinkOpenDirectSound`, `BinkSetSoundSystem`,
  `BinkOpen`, `BinkWait`, `BinkDoFrame`, `BinkCopyToBufferRect`,
  `BinkNextFrame` and `BinkClose`, all `__stdcall`, with the decorated
  names (`_BinkOpen@8`, ...). The game reads only `Width`, `Height`,
  `Frames` and `FrameNum` (+0x00..+0x0c) of the `BINK` structure.
  `PlayBink` stops when `FrameNum` is `Frames`, or on the key Escape or
  Space.
* The surface types of `BinkCopyToBufferRect`: 3 (X8R8G8B8), 10
  (R5G6B5), 9 (X1R5G5B5), 5 (A8R8G8B8), 7 (A4R4G4B4) and 8 (A1R5G5B5).
  The game uses the first one that the device can use as a texture.

### The design

We selected a replacement DLL (a "drop-in" `binkw32.dll`), not new
game code under `DFSRC_MODERN`. These are the reasons:

* The game code and the import table do not change. Thus the modern
  build and the release build use the same `PlayBink`, and the release
  build does not change.
* VC6 cannot compile the headers of FFmpeg (C99). A DLL that is
  compiled with mingw-w64 can use them directly.
* The user can put the retail DLL back. The retail `dfbhd.exe` imports
  the same eight functions.
* `nolfsrc` uses the same design for its Bink movies.

`build/bink.sh` does these steps (`build/variant.sh` runs it for the
variants `modern` and `modern-debug`):

1. It gets the FFmpeg 8.1.3 source release from `ffmpeg.org` into
   `out/bink/`, one time. It stops if the SHA-256 is not the one in the
   script. The repository holds no binary.
2. It compiles FFmpeg as DLLs with the mingw-w64 compiler of the build
   image (`gcc-mingw-w64-i686-win32`, `docker/Dockerfile`):
   `avcodec-62.dll`, `avformat-62.dll`, `avutil-60.dll` and
   `swscale-9.dll`. It enables only the `bink` demuxer, the `bink`,
   `binkaudio_rdft` and `binkaudio_dct` decoders and the `file`
   protocol. It does not use `--enable-gpl` or `--enable-nonfree`, and
   it stops if `configure` does not say "LGPL version 2.1 or later". The
   build takes less than one minute. It is done again only when the
   source, the compiler or the options change.
3. It compiles `binkw32.dll`, which links the FFmpeg DLLs dynamically,
   and `binktest.exe` (`build/binktest.c`, the test below). The PE
   headers have no time stamp.
4. It puts `binkw32.dll`, the four FFmpeg DLLs, `COPYING.LGPLv2.1` (the
   licence of FFmpeg) and `README-FFmpeg.txt` (the version, the URL and
   the SHA-256 of the source, and the `configure` options) in the game
   directory. It removes each file before it copies, because the game
   directory has hard links of the retail install.

### The player

* `BinkOpen` opens the file with `avformat` and the video decoder. It
  gives the size, the number of frames and the frame rate from the
  stream. It decodes the first frame.
* The frames use a clock that starts at the first `BinkWait`.
  `BinkWait` returns 1 while the time of the frame `FrameNum` has not
  come. `BinkDoFrame` decodes the frame `FrameNum`.
  `BinkCopyToBufferRect` converts the frame (YUV 4:2:0) with `swscale`
  into the texture of the game, in its surface type. For the 16-bit
  types with alpha, it sets the alpha bits to 1.
* `BinkNextFrame` goes to the next frame. When the game is late, it goes
  to the frame for the time now (not after `Frames`). The frames
  between are decoded but not shown. Thus the picture stays with the
  sound, as with the player of RAD.

### The sound of the movies

Retail gives `BinkOpenDirectSound` to `BinkSetSoundSystem`, and the Bink
library plays the sound through its own DirectSound object. Our player
does not use DirectSound. `BinkOpen` decodes all of the first audio
track to 16-bit PCM (approximately 15 MB for the intro) and opens
`waveOut` (`winmm`). The first `BinkWait` starts the sound and the clock
of the frames at the same time. If `waveOut` cannot open (no audio
device), the movie plays without sound. This is the simplest output
that works on Windows and in Wine. It is independent of the sound of
the game (DirectSound now, SDL2 later). Thus a change of the sound
output of the game does not change the movies.

`DFSRC_BINK_LOG=<file>` (environment): the player writes one line for
each movie that it opens and closes: the size, the frames, the sound
format, the `waveOut` result and the number of frames that it did not
show.

### Tests

* `binktest.exe` plays a movie through the eight functions and writes
  the frames that you select as PPM files. We ran it on `DFBHDi.bik`
  under Wine with our DLL and with the retail DLL (frames 1, 2, 30,
  300, 600, 1000, 1500, 2000, 2516, 2517). The black frames are equal.
  The other frames have a PSNR of 49 dB to 50 dB, with a maximum
  difference of 7 of 255 in a channel: the YUV to RGB conversion of
  `swscale` rounds differently. Our DLL decodes all 2517 frames in
  1.2 s, RAD's DLL in 1.5 s.
* The game: `build/run-steps/intro-movie.txt` starts the game in a new
  game directory and takes pictures while the intro plays.
  We ran it with `out/dfbhd-modern/` and with a copy that has the retail
  `binkw32.dll`. The pictures at each time show the same frames. The
  log shows all 2517 frames in 83.9 s, with 1 frame not shown.
* The sound: with an ALSA `file` device (in `$HOME/.asoundrc`), Wine
  writes the sound of `binktest.exe -play` into a file. With our DLL
  `waveOut` opens, and the file has the sound of the movie (a peak RMS
  level of 10824, RAD: 10228). The `null` device of ALSA has no clock.
  Thus this test does not compare the sound sample by sample, and it
  does not test the sync of the sound with the picture.

### Open items

* Listen to the movies on a machine with an audio device (Windows, and
  Wine with PulseAudio or PipeWire), and check the sync.
* `dfbhdm.bik` and `dfbhdo.bik` were not played in the game; they use
  the same path, and they are of the same format as `dfbhdi.bik`.
* The FFmpeg DLLs import `msvcrt.dll`. On Windows, the system
  `msvcrt.dll` is always used (a known DLL). The tests above ran under
  Wine with the retail `MSVCRT.DLL` in the same directory. Test the
  DLLs on Windows.

* `g_NwGate` (0x9ddb10, `novaworld.cpp`) is one structure of 0x194
  bytes, as in retail. `g_StatusLobby`, `g_StatusPort`, `g_StatusLabel`
  and `g_StatusAddr` (0x9ddc10..0x9ddca0) are its fields at
  +0x100..+0x190 (`src/dfbhd/nwgate.h`, in all builds). Before, our
  source declared them as separate globals, and a NovaWorld server sent
  its reports to the address 0.
* No reserved slot (`netsock_HandleJoin` 0x5befe0, `netsock_ReuseConn`
  0x5bef00). Retail gives the slot 1 of a full server to a join request
  from 65.211.238.x with the port 0xdead (NovaLogic's network), and
  disconnects the client that had it. That network is not NovaLogic's
  now. The modern build refuses that request as "full".
* The network settings are in `network.cfg` in the game directory
  (`netcfg.cpp`; `docs/MULTIPLAYER.md`): a master server, servers for a
  direct IP search, the NovaWorld gate. The search for "LAN IP" games also
  asks these servers. A "LAN IP" server reports to the master server
  (`ServerReport` 0x4ad230) and answers its echo request (the NAT help).
  `tools/dfmaster.py` is the master server. `network.cfg` replaces the
  gate of `_devnova.txt`.

## Timing and input

This section tells how the game sets its time, and what the modern build
changes for the frame rate, the mouse and the controller. The code of
the modern build is in new files (`timing.c`, `rawmouse.c`, `xinput.c`,
`modcfg.c`, `modern.h` in `src/dfbhd/`) and in small hooks under
`#ifdef DFSRC_MODERN` in the game files. The scored build does not
change: `make link` and `make progress` pass.

### How retail sets its time

* `WinMain` (`sysmgr.c`, 0x569e60) starts a multimedia timer of 33 ms
  (`sys_TimerProc`, 0x568f60). The timer adds 1 to `g_Timer.ticks`
  (30 Hz) and fills the DirectSound buffer. Only the menus (cursor
  animation, `screen.c`) and some statistics read `g_Timer.ticks`.
* `RunMenus` (`dbf.cpp`, 0x4beca0) is the main loop of the game, for
  the menus and for the missions. Each record of a menu has a start, a
  frame function, a step function, a draw function and an end. For a
  mission the record is `g_GameLoopRec`: `GameLoop` (0x4b4970) is the
  frame function, `UpdateObjectsLate` (0x480340, through 0x4b4960) the
  step function, `GameLoopRestart` (0x4b5c30) the draw.
* `RunMenus` measures the time with `GetTickCount`, in units of 1/16 ms.
  It adds the time of each loop to an accumulator, and smooths the
  accumulator with a mean of 1/8 (`t = (7 * t_old + 4 + t) >> 3`). Then
  it removes steps of 4 ms (0x40 units) from the accumulator. At each
  step it calls the step function. At each fourth step it calls the
  frame function. Thus the game runs at a fixed rate: one frame of the
  game each 16 ms (62.5 Hz), one step each 4 ms (250 Hz). Then it draws
  one time, and it starts again. The accumulator keeps at most 500 ms.
* The simulation of a mission (the AI, the physics, the weapons, the
  animations, the network messages, the script) is in `GameLoop` and in
  the step function. It counts in frames of the game (`g_Frame`), not in
  drawn frames. The mouse is read one time for each draw, and its
  movement is divided between the frames of the game of that draw.
* Retail does not set a limit of the frame rate in a mission. In full
  screen the present does not wait for the vertical blank
  (`D3DPRESENT_INTERVAL_IMMEDIATE`, `gdevice.cpp`). In the menus, and on
  a host of a multiplayer game, each loop waits until 16 ms have gone
  (`Sleep(1)`): at most 62.5 frames each second.

Thus the simulation of the game is not frame-based. A frame rate above
62.5 draws the same state of the game again until the next frame of the
game. The modern build keeps this design. It does not interpolate the
draw between two frames of the game (an open item, below).

### The faults of the retail clock

* `GetTickCount` has a resolution of 10 ms to 16 ms on Windows. At a
  frame rate above approximately 60, most loops see no time, and some
  loops see 15 ms or 16 ms. The mean of 1/8 makes this smoother, but the
  count of frames of the game in each draw is not regular.
* The mean of 1/8 rounds at each loop. A model of the loop (a Python copy
  of the retail arithmetic, with a clock of 1 ms and of 15.625 ms, at 30
  to 4000 frames each second) gives a speed of the game of 0.9987 to
  0.9999 of the real time. Thus the speed error of retail is small.
* `CEditFade` of the cinematics (`cinema.cpp`) multiplies the smoothed
  time by 1.66 at its start and divides it at its end. This adds time to
  the game at the start of a fade and removes it at the end.
* The draw changes some states at each draw, not at each frame of the
  game: the shake of the camera and the move of the chase camera
  (`UpdateCamera`, `rotor.cpp`, 0x43b5e0, means of 1/8). Thus they
  change with the frame rate.

### The modern clock and the frame limit

* `RunMenus` of the modern build (`dbf.cpp`, under `#ifdef`) is the same
  loop, with these changes:
  * The time comes from `QueryPerformanceCounter` (`timing_Elapsed16`),
    in the same units (1/16 ms). The rest of each division goes into the
    next loop: no time is lost or added. There is no mean. Thus the
    steps of 4 ms are the real time at each frame rate.
    `ScaleUnknowna033a0` (the fades) has no effect.
  * Before each loop, `timing_Limit` waits for the start of the next
    frame of the frame limit: `Sleep(1)` while more than 2 ms stay, then
    `Sleep(0)`. The timer of the game sets a period of 1 ms
    (`timeBeginPeriod`). After a late frame the cadence starts again
    from that time.
  * The limit replaces the wait of 16 ms of retail in the menus and on a
    host that plays. A dedicated server (no local player) keeps the wait
    of 16 ms of retail.
  * In the menus, when the limit is 0 (no limit), the limit is
    `MenuLimit` (240): the menus need no more.
  * The step function, the frame function, the count of frames of the
    game for the mouse, and the statistics of the frame rate are the
    same as in retail.
* `UpdateCamera` does the means of the shake and of the chase camera one
  time for each frame of the game since the last draw (`g_DrawTicks`),
  not one time for each draw. Thus the camera moves as retail at 62.5
  frames each second, at each frame rate.
* VSync (`gdevice.cpp`, before `CreateDevice`): in full screen
  `D3DPRESENT_INTERVAL_ONE`; in a window the swap effect
  `D3DSWAPEFFECT_COPY_VSYNC`. A window with antialiasing has the swap
  effect `DISCARD`; Direct3D 8 cannot wait for the vertical blank with
  it. The display code of the gfx work (resolutions, borderless window)
  must keep these lines.

### The raw mouse

* Retail (`mouse_Read`, `input.c`, 0x5678f0) reads the position of the
  cursor of Windows and puts the cursor back at (320, 240) of the window
  for each draw. Thus the movement has the acceleration of Windows
  ("Enhance pointer precision") and the speed of the pointer, and it
  stops at the edge of the screen in a window. The game does not use
  DirectInput for the mouse (only for the joystick, `joystick.c`).
* The modern build registers the mouse for raw input
  (`RegisterRawInputDevices`, `rawmouse.c`, after the window is made in
  `WinMain`). `sys_WndProc` gives each `WM_INPUT` to `rawmouse_Message`,
  which adds the counts of the mouse (a device with absolute positions,
  as a remote desktop, gives the change of its position). Then the
  message goes to `DefWindowProc`.
* `mouse_Read` still reads the cursor and puts it back at the centre (the
  cursor stays in the window, and the buttons stay correct), but it uses
  the raw counts for the movement. The buttons and the wheel still come
  from the messages of the window.
* The speed does not change by default: with the default speed of the
  pointer of Windows (6 of 11) and without acceleration, one count is one
  pixel of the cursor. The speed of the mouse of Options (`g_MouseSpeed`)
  and the zoom of the scope apply as before.
* A movement older than 500 ms (in the menus, or during a load) is not
  given to the game: the view does not jump at the start of a mission.
* If Windows gives no `WM_INPUT` (raw input not available), the game uses
  the cursor, as retail. `RawInput=0` in `modern.ini` also gives the
  cursor of retail.

### The controller (XInput)

* Retail reads one DirectInput joystick (`joystick.c`). Options > Remap
  binds its axes and its buttons to the commands. Some commands have a
  default button (`g_KeyCmdDefs`: fire on button 1). An Xbox pad through
  DirectInput has its two triggers on one axis, and no dead zone that is
  correct for a pad. The modern build keeps this path without change.
* `xinput.c` reads an XInput pad. It loads `xinput1_4.dll`,
  `xinput1_3.dll` or `xinput9_1_0.dll` at run time (the first that
  loads). Without XInput or without a pad, nothing changes. The pad is
  the first of the 4 slots that answers; the empty slots are examined
  again one time each second.
* The game sees the pad as its keyboard and its mouse. Thus the game
  code, the commands, the help screens and the network do not change:
  * Each button and each trigger has the name of a command of the game
    (the field `name` of `g_KeyCmdDefs`, for example `attack_1`). A
    press of the button is a press of the key that the pilot has for
    that command: `xinput.c` posts `WM_KEYDOWN` and `WM_KEYUP` to the
    window, thus the game sees a real key (the hook of the menus,
    `key_Down`, `key_Up`). A call of `key_Down` only is not sufficient:
    the pages of the menus did not see it. Thus a change of the keys in
    Remap also changes the pad. A command that has no key, but has a
    mouse button, gets that mouse button (a posted message too).
  * The left stick is the four keys of the movement (forward, back,
    strafe left, strafe right), when it is pushed more than 40 % past
    its dead zone. The game has no analog movement for a soldier.
  * The right stick is a movement of the mouse (`pad_Look`, in
    `GameLoop` after `mouse_Read`). It is added for each frame of the
    game of the draw (16 ms each), thus the speed of the turn is the same
    at each frame rate. A full push is 1200 counts each second at
    `LookSpeed=100`. The response is the square of the push past the
    dead zone (small aims are easier). The speed of the mouse of
    Options, the inversion of the mouse and the zoom of the scope apply.
  * In the menus (and when a menu is open in a mission) the left stick
    moves the cursor, A is the left button of the mouse, B is Escape and
    the D-pad is the arrow keys.
* When the game goes from a mission to the menus (or back), the pad
  releases all the keys that it holds.
* The pad is read one time for each draw (`pad_Poll`, in `RunMenus`
  before the frames of the game), and only when the window is active.
* A test pad: `DFSRC_PADTEST=<file>` (environment) replaces XInput with
  the line of the file: `<buttons> <lx> <ly> <rx> <ry> <lt> <rt>`
  (`wButtons` of XInput, the sticks -32768..32767, the triggers 0..255).
  The step `pad` of `build/run.sh` writes the file.

The default layout:

| Input | Command (name) | What it does |
|---|---|---|
| Right trigger | `attack_1` | fire |
| Left trigger | `scope` | the scope (zoom) |
| A | `move_jump` | jump |
| B | `Crouch` | crouch |
| X | `magazine` | reload |
| Y | `useitem` | use (vehicles, doors) |
| Left bumper | `cycleweaponP` | the previous weapon |
| Right bumper | `cycleweaponN` | the next weapon |
| Back | `map_toggle` | the map |
| Start | `escape` | the menu |
| Left stick click | `Prone` | prone |
| Right stick click | `NVG` | the night vision |
| D-pad up | `Stand` | stand |
| D-pad down | `binoculars` | the binoculars |
| D-pad left, right | `LeanRoll_left`, `LeanRoll_right` | lean |
| Left stick | `move_forward`, `move_back`, `strafe_left`, `strafe_right` | move |
| Right stick | (the mouse) | look |

### The settings (modern.ini)

The modern build keeps its settings in `modern.ini`, in the directory of
`dfbhd.exe` (`modcfg.c`, `GetPrivateProfileString` with the full path).
It does not use the registry or APPDATA. When a key is not in the file,
the game uses the default and writes the key with the default into the
file. Thus the file shows all the settings after the first run. Each
area has its section; other modern work can add sections.

| Section | Key | Default | Values |
|---|---|---|---|
| `[Timing]` | `FrameLimit` | 0 | the frames each second: 60, 120, 144, 240, or 0 (no limit). Other values from 20 are accepted |
| `[Timing]` | `VSync` | 0 | 1: the present waits for the vertical blank |
| `[Timing]` | `MenuLimit` | 240 | the limit in the menus is the lower of `FrameLimit` and `MenuLimit` (0: no limit) |
| `[Mouse]` | `RawInput` | 1 | 1: raw input (no acceleration); 0: the cursor, as retail |
| `[Controller]` | `Enabled` | 1 | 0: the XInput pad is not read |
| `[Controller]` | `LookSpeed` | 100 | percent: 100 is 180 degrees each second across, 120 up and down, at a full push |
| `[Controller]` | `InvertLook` | 0 | 1: the right stick up looks down (the inversion of the mouse of Options also applies) |
| `[Controller]` | `LookDeadZone` | 20 | percent of the travel of the right stick |
| `[Controller]` | `MoveDeadZone` | 25 | percent of the travel of the left stick |
| `[Controller]` | `MenuCursorSpeed` | 800 | pixels each second of the cursor in the menus at a full push |
| `[Controller]` | `A`, `B`, `X`, `Y`, `LeftBumper`, `RightBumper`, `Back`, `Start`, `LeftStickClick`, `RightStickClick`, `DPadUp`, `DPadDown`, `DPadLeft`, `DPadRight`, `LeftTrigger`, `RightTrigger`, `MoveForward`, `MoveBack`, `MoveLeft`, `MoveRight` | the layout above | the name of a command of the game (`g_KeyCmdDefs`), or empty for nothing |
| `[Game]` | `MissionMemoryMB` | 512 | the memory of a mission, in MB (96..1024). Retail has 96 (128 with the start-up flag 1), and a large mission stops with "Mission is too large". "The community patches" below |
| `[Game]` | `ClientNpcFix` | 1 | 1: a client of a coop game does not move the NPCs along their paths; the host does. 0: retail (the NPCs jump between two places on a client) |
| `[Network]` | `ServerSendTicks` | 2 | the ticks between two updates of the server to each player (1..12). 0: retail (12 on the Internet, 1..12 on a LAN by `lanmode`) |
| `[Network]` | `HoleSkip` | 1 | 1: when a lost ordered packet does not come again, the receiver continues after it. 0: retail (the player stays frozen) |
| `[Display]` | `windowed` | 2 | 0 full screen (exclusive), 1 a window with a frame, 2 a borderless window on all of the screen. The command line `/w` gives 1 |
| `[Display]` | `screen_width`, `screen_height` | 0, 0 | the size of the back buffer; 0 0 is the size of the desktop. A size that is not a mode of the adapter becomes the desktop. Options > General > Resolution sets them |
| `[Display]` | `antialias_mode` | 1 | the samples of the multisampling: 1 (off), 2, 4 or 8. Options > General > Full Screen Antialias sets it |
| `[Display]` | `anisotropy` | 16 | the anisotropic filter: 1 (off), 2, 4, 8 or 16; the device can make it smaller (`D3DCAPS8.MaxAnisotropy`) |
| `[Display]` | `fov` | 0 | the horizontal field of view of the normal view of the player, in degrees across a 4:3 screen (50..130); 0 is the field of view of the mission |
| `[Display]` | `movies_4x3` | 1 | 1: the movies keep their aspect (black bars at the sides); 0: the movies fill the screen (retail) |
| `[Display]` | `menus_4x3` | 1 | 1: the menus, the loading screen and the briefing are 4:3 in the centre (black bars at the sides); 0: they fill the screen (retail) |
| `[Display]` | `hud_4x3` | 0 | 0: the HUD keeps its aspect, at the edges of the screen; 1: the HUD keeps its aspect, in a 4:3 part in the centre |
| `[Display]` | `model_detail` | 400 | percent: how far away the models keep their high details (25..1600). 100 is retail. "The level of detail of the models" below |

The game has no menu item for these settings yet (an open item). Its
options menus come from the data of the game; a new item needs a change
of the data and of the code of the menus.

The environment variables for the tests: `DFSRC_TIMING_LOG`,
`DFSRC_STATE_LOG`, `DFSRC_TEST_DRAWS` and `DFSRC_PADTEST` (above).
`build/run.sh` sets the first two (`timing.log` and `state.log` in the
run directory).

### The tests

All tests ran under Wine on Xvfb in the build container (software
rendering, on a machine with other work: 8 to 40 frames each second in
a mission, approximately 180 in the menus). `timing.log` gives each
second the drawn frames, the steps of 4 ms and the frames of the game.
`state.log` gives the state of the world at each 625th frame of the
game (10 s of the game). The mission is Bandit's Crossing from the list
INSTANT ACTION (the pilot of `build/cmp/unlock.py`); the player rides the
boat and does not move. The AI fights on its own.

* **The speed of the game.** In each run the frames of the game are
  62.5 each second of the counter, at each frame rate (for example
  `total` at the end of a run: 15793 frames of the game in 252.7 s of
  the mission). The menus run the steps at the same rate.
* **The same game at each frame rate.** The lines of `state.log` (the
  count of soldiers alive and dead of each side, a sum of the places of
  all objects, the place and the direction of the player) are identical,
  frame for frame, in these runs:

  | Run | Setting | Frames each second in the mission | Lines identical to run c |
  |---|---|--:|---|
  | a | `FrameLimit=0` | 8 to 41 | frames 625 to 12500 (200 s) |
  | b | `FrameLimit=0` | 11 to 42 | frames 625 to 13750 (220 s, all) |
  | c | `FrameLimit=10` | 10 | (the reference) |
  | d | `FrameLimit=0`, `DFSRC_TEST_DRAWS=6` | 12 draws, 5 of 6 with no frame of the game between them | frames 625 to 10000 (all) |
  | e | `FrameLimit=30` | 11 | frames 625 to 13125 (all) |

  At frame 12500 (200 s) each run has 25, 12 and 61 soldiers alive and
  5, 0 and 6 dead on the three sides, and the same sum of the places.
  After 200 s, run a is different from b and c (the sum of the places
  only). b and c have different frame rates and are identical: thus the
  cause is not the frame rate. The game reads the real time in some
  places (`GetTickCount` in `grm.cpp` for a face of a soldier, the
  sounds that end in the audio thread); a slow machine can change these.
  Run d makes draws between the frames of the game, as at a frame rate
  above 62.5: they do not change the game.
* **Multiplayer.** A modern host with `FrameLimit=0` (retail: 62.5 at
  most on a host) and a modern client with `FrameLimit=30`, Crude City
  Conflict, Deathmatch (`build/run-mp.sh`, `mp-face-host.txt`,
  `mp-face-join.txt`): the client finds and joins the game, the two
  players see each other, the shots of the client kill the host
  ("Mongoose killed Vendela with a shot to the head."), and the scores
  agree (1 and 0). Each side runs 62.5 frames of the game each second.
* **The frame limit.** In the main menu (approximately 180 frames each
  second without a limit) `FrameLimit=60` (with `VSync=1`) gives 60 or
  61 drawn frames each second, and `FrameLimit=120` gives 119 to 121.
  VSync has no effect on Xvfb (no vertical blank); it was not tested on
  a display.
* **The raw mouse.** `xdotool mousemove_relative` of 200, then -150 (and
  100 down) gives raw counts of 50 and 100: the counts of the move, one
  count for one pixel. A move of 300 counts at the default speed of the
  mouse (128) turns the player 52.7 degrees (629145600 units of 2^32),
  as the cursor of retail does with a move of 300 pixels.
* **The controller** (the test pad, `DFSRC_PADTEST`): the right stick
  turns the view (54 frames of the game at a full push turn 155.4
  degrees; 180 degrees each second gives 155.5); the right trigger fires
  (30 rounds to 27, a burst); X reloads; Start opens "End Mission?
  (Y/N/R)", as Escape does. In Radio Aidid (on foot) the left stick
  pushed forward for 3 s moves the player 14.3 m.
* **The pad in the menus** (`MenuCursorSpeed=200`, `FrameLimit=144`: 143
  to 145 drawn frames each second): the left stick takes the cursor to
  OPTIONS of the main menu (the text becomes orange), and A opens the
  page Options; in a second run the stick stopped on PLAYER INFO, A
  opened Player Info, and B (Escape) went back to the main menu.
* **The pad in a mission, after the change to posted keys:** the right
  trigger fires (30/270 to 27/270), X reloads (30/267), Start shows "End
  Mission? (Y/N/R)", B crouches (the figure of the stance changes).

### Open items

* No interpolation of the draw. Above 62.5 frames each second the
  picture shows a new state of the game 62.5 times each second (the
  camera and the objects); the other draws show the same state again.
  An interpolation of the camera and of the places of the objects
  between the last two frames of the game would make the motion
  smoother, with a delay of one frame of the game (16 ms). It needs a
  test on a display with a real frame rate above 62.5.
* No menu item for the settings of `modern.ini`.
* VSync was not tested on a display. In a window with antialiasing it
  has no effect (Direct3D 8).
* The raw mouse and the XInput pad were tested only under Wine (the
  test pad, and `xdotool` for the mouse), not on Windows or with a real
  pad.
* The DirectInput joystick of retail stays. Under Wine an XInput pad can
  also be a DirectInput joystick: if the pilot sets the joystick on
  (Options), the pad gives the commands two times.
* The pad has no rumble (the game has force feedback only for a
  DirectInput joystick, `reverb.c`), no analog movement, and the texts
  of the game name keys, not the buttons of the pad.
* After 200 s run a differs from runs b and c (above). The cause is not
  the frame rate; it was not found.
## The display

The modern build changes the display of the game: the screen modes, the
window modes, the wide screen, the antialiasing and the anisotropic
filter. The code is in `src/dfbhd/display.cpp` (with `display.h`). The
game files call it only in `#ifdef DFSRC_MODERN`. The scored build does not
change.

### The settings

The settings of the display are in the section `[Display]` of
`modern.ini` (the table in "The settings (modern.ini)", above).
`display_LoadOptions` reads them after `LoadOptions` reads `dfv.cfg`, and
`display_SaveOptions` writes them when `SaveOptions` writes `dfv.cfg`.

`windowed` and `antialias_mode` are also keys of retail's `dfv.cfg`
(`g_Options`). The game uses those fields, thus they stay in `dfv.cfg`
as copies of the values of `modern.ini`; `modern.ini` sets them at each
start. `dfv.cfg` has only the keys that retail writes. In the modern
build `bit_depth` is always 3 (32-bit colour).

The other files of the game are in its directory too: `dfv.cfg`,
`dfvplr.sav` (the players and their saves), `network.cfg`, `ghw.txt`
(the log of GLib2). The game does not use the registry or APPDATA.

### The screen modes

Retail gives the menu a fixed list of resolutions: 512 x 384 to
2048 x 1536 (`game_res` 3..10, `SetVideoMode` 0x46aa10). The video test
(`VideoResTest` 0x4c8210) starts a full-screen device of 640 x 480,
800 x 600, 1024 x 768 and 1280 x 1024 (and 1600 x 1200 for some cards),
and only the sizes that pass are in the menu. Thus the menu had at most
1280 x 1024 (or 1600 x 1200), only 4:3 and 5:4 sizes. Also 1280 x 1024 and
larger set the antialiasing to off (`menus_SetVideo` 0x4e6b10), and the
button of the antialiasing was grey for them (`CB_FSAntiAlias` 0x4e6ca0).

The modern build:

* `game_res` is an index of the list of the screen modes of the adapter:
  each size of the 32-bit modes (`IDirect3D8::EnumAdapterModes`,
  `D3DFMT_X8R8G8B8`) one time, 640 x 480 or larger, smallest first, and
  the desktop. `SetResolutions` makes the list from `screen_width` and
  `screen_height`. The button of the resolution shows the size (for
  example "1920x1080"): `display_ResString` gives `button_DrawAll` the
  text in place of the strings `RES_*` of the menu file.
* The video test does not test the sizes with a full-screen device. (A
  system that cannot change the mode, as Wine on a virtual display, made
  each test fail, and then the game stopped.) It makes its device in a
  window. It sets the bit depth to 32 bits; the button of the bit depth is
  grey (`hw3d_matchz` 1).
* If a mode fails, `menus_SetVideo` tries the next smaller mode of the
  list.
* The antialiasing can be on at each size; the menu gives up to 8 samples
  (`DefaultVideo2`: retail gives up to 4). `GHW::CheckAAModes` gives the
  sample counts that the device can use.

### The window modes

`SetVideoMode` (modern) sets the style of the window for the mode, then
makes the device:

* Full screen: a window without a frame and an exclusive Direct3D device.
* A window: a frame and a title, and a client area of the size of the
  mode, in the centre of the work area. If the window is larger than
  the work area, the client area becomes smaller, with the same aspect:
  Present scales the back buffer to it. (Retail kept a client area of
  640 x 480, and its clamp of the place was wrong: docs/RETAIL_BUGS.md.)
  `Ghw_Init` sets the size of the window to the back buffer, thus
  `SetVideoMode` places the window again after `Ghw_Init`.
* A borderless window: a window without a frame on all of the primary
  screen, and a Direct3D device in a window. Present scales the back
  buffer to the window. Thus a mode that is smaller than the desktop is
  scaled up. The positions of the mouse are given in pixels of the back
  buffer (`display_MapMouse` in the window procedure).

The multisampling works in each mode: in a window with multisampling
`GHW::Init` uses `D3DSWAPEFFECT_DISCARD` (retail does this already), not
`D3DSWAPEFFECT_COPY`.

### The anisotropic filter

Retail sets `D3DTSS_MAXANISOTROPY` 2, but it uses only the filters
`D3DTEXF_POINT` and `D3DTEXF_LINEAR` (`GHW::Flush`), with mipmaps
`D3DTEXF_POINT`. In the modern build `GHW::Flush` calls
`display_SetFilter`: a stage with the linear filter gets
`D3DTEXF_ANISOTROPIC` for the minification, `D3DTSS_MAXANISOTROPY` from
`anisotropy` (not more than the caps of the device), and linear mipmaps.

### The wide screen

* The 3D view is Hor+: the vertical field of view is the one of a 4:3
  view, and the horizontal field of view is wider. The field of view of
  the game is horizontal. `SetViewMatrix` and `SetViewMatrixAt`
  (`texcache.cpp`) calculate the vertical field of view with the factor
  `display_Aspect` ((w / h) / (4 / 3), 1 for a view that is not wider than
  4:3). `SetCamera` (`chardefs.cpp`) makes the planes of the view, which
  remove the objects that are not in the view, with the same factor.
  The scopes and the other views in render targets are square: they do
  not change.
* The menus (800 x 600 units) are 4:3 in the centre of the screen
  (`menus_4x3`). `mnu_Init` gives them the scale of the height for x and
  y. `mnu_Draw` moves the 2D vertices of GLib2 by the left bar
  (`display_Begin2D`: `GVertexBuffer::Lock` and `Unlock` add it to the x
  of each vertex of `g_VB`). The mouse of the menus (`button.c`,
  `scrollbar.c`, `cursor.c`, `mnucursor.cpp`) subtracts it. The 3D models
  of the menus (`menuctrl.cpp`) get the same offset.
* The HUD (1024 x 768 units, `ViewPoint` and `DrawViewText` in
  `vshaders.cpp`) uses the scale of the height for x and y. A point in the
  left third of the units stays at the same distance from the left edge,
  a point in the right third from the right edge, and the centre stays in
  the centre (`display_HudPoint`). The x 0 and 1024 are the edges of the
  screen: a picture of all of the screen (a fade, a flash) stays on all
  of the screen. The fonts of the game (`LoadGameFonts`), the boxes of the
  texts and the scope ring use the width of a 4:3 screen of the same
  height (`display_Width43`).
* `LoadGameFonts` had fonts only for a width of 640, 800 or 1024 and
  more. A 4:3 width of 641..1023 (for example 960 for 1280 x 720) gets
  the fonts of 800.
* The movies (`VideoUpdate`, `credits.cpp`) keep their aspect in the
  centre of the screen (`movies_4x3`).
* The loading screen and the briefing (the picture of the mission with
  the bar of the load, the errors and "Continue": `DrawLoadScreen`
  0x4b8ba0 and `StartMission`) are 4:3 in the centre with `menus_4x3`, as
  the menus. `display_LoadRect` gives the rectangle of the picture, and
  `display_Load43` puts the HUD units of the bar and of the texts in the
  4:3 part. The sides are cleared to black (retail clears with the last
  clear colour, which the picture hides).
* The scope: `DrawScopeRing` draws the lens as a circle (retail: an
  ellipse on a screen that is not 4:3, docs/RETAIL_BUGS.md), and the
  dark ring around it goes to the corners of the screen
  (`display_ScopeOuter`, also in `DrawShaderPass`).

### Tests

`build/run.sh` takes `RUN_SCREEN=<w>x<h>`, the size of the virtual
display (default 1024x768). In the modern build it is the desktop.
`build/run-steps/widescreen.txt` (the menus) and
`build/run-steps/widescreen-scope.txt` (the steps of `scope.txt` for
1920 x 1080: the view, the HUD, the scope, the night vision and the map)
`build/run-steps/widescreen-sniper.txt` (the same with the M24 and its
scope) and `build/run-steps/widescreen-night.txt` ("Radio Aidid", the
night vision) take the pictures at 1920 x 1080.

The results at 1920 x 1080 (Wine, llvmpipe):

* The menus, the loading screen and the briefing are 4:3 in the centre,
  with black sides. The mouse is correct.
* The HUD keeps its aspect at the edges. The small map is round.
* The scope of the M24 is a circle. The dark ring covers the corners.
* The night vision covers all of the screen.
* `anisotropy` 16 against 1: the planks of the dock at a low angle stay
  sharp; with 1 they become blurred, with a visible step between the
  mipmaps.
* `antialias_mode` 4: the device has 4 samples (`ghw.txt`: `aa4`).
* `windowed` 0, 1 and 2 start. With 0 the device is full screen at the
  size of the desktop (`ghw.txt`: `Fullscreen`).
* Wine on a virtual display (Xvfb) cannot change the display mode, and
  the adapter gives only the size of the display. Thus the tests do not
  show a full-screen mode of another size, or the step to the next
  smaller mode when a mode fails.

## The level of detail of the models

Each model has up to four levels of detail. `AddViewObjects` and
`DrawWorld` (`render.cpp`) select one by the size of the model on the
screen: the size times `g_RenderScale`. Retail sets `g_RenderScale` to
(object detail x 0.33 + 0.34) x 640 / the width of the view. Thus the
level does not change with the resolution: at 1920 x 1080 a model changes
to a lower level at the same part of the screen as at 640 x 480, and the
low levels are easy to see.

The modern build (`display_LodScale`, `display.cpp`) makes two changes:

* The width is at most the 4:3 width of the height. With the Hor+ field
  of view a wide screen does not make the models larger, but retail's
  640 / width made the scale 25% smaller at 16:9.
* `model_detail` of `[Display]` (percent, default 400) multiplies the
  scale. At 400 and the high object detail the scale is 4.0. Retail
  itself uses 4.0 for its high-quality screenshots (`g_ShotFlags`).

The models of 2003 are small for current hardware: the cost of the
higher levels is low. The hulls (`DrawHulls`, `hull.cpp`) and the terrain
have their own distances; the modern build does not change them.

## The updater

Retail has a button "Update" (the fifth tab of Options, `bOPT_Update`,
callback `update_game`). It starts `UPDATE.EXE`, which gets patches from
the servers of NovaLogic. These servers are gone. The modern build:

* does not make a button with the callback `update_game`
  (`mnu_ParseBlock`, `menures.c`);
* does not put `UPDATE.EXE`, `REVUPDAT.EXE` and `UPDATE.WIZ` into its
  game directory (`build/variant.sh`) or install them
  (`build/mkinstall.py`, `MODERN_SKIP`).

The legacy build keeps them. The decompilation of `UPDATE.EXE` continues
for the preservation (docs/UPDATE.md).

## The community patches

The community of the game makes binary patches for the retail exe
(version 1.5.0.5). The repository "bhd-patches" of BadgerLove / FMJ Squad
(MIT licence, https://github.com/BadgerLove/bhd-patches) records them with
the addresses, the bytes and the reasons. The addresses of version
1.5.0.5 are the addresses of our exe (V1.5.0.11) in these functions. The
modern build has the same changes in the source code. The legacy build
does not change. Each change has a key in `modern.ini` (the table in
"The settings (modern.ini)"); 0 gives the retail behaviour.

| Patch | Our change | Key |
|---|---|---|
| 1. The mission memory, 96 MB to 512 MB | `main.cpp`: `g_Sys.memSize` (0xf654f0) is `MissionMemoryMB` MB (and 32 MB more with the start-up flag 1, as in the patch) | `[Game] MissionMemoryMB` |
| 2. Large Address Aware | `build/link.sh`: the modern link has `/LARGEADDRESSAWARE`. The process can use 4 GB on 64-bit Windows | (always) |
| 3. The "64 Hz server patch" (the community of the game, January 2025) | `netmsg.cpp`: `NetRateOfGame` (0x431950) gives `ServerSendTicks` and the kind 1 for each type of game, as the patched function does | `[Network] ServerSendTicks` |
| 4. The hole skip of the ordered channel (the mechanism is by Spaghetti, for Joint Operations; the thresholds 6 / 32 are by FMJ Squad) | `netmsg.cpp`: `NextOrderedFile` takes the place of `FindFile` (0x432e50) in the two loops of the ordered packets: `ClientReceive` (`clientmsg.cpp`, 0x423f90) and `ServerReceive` (`srvgame.cpp`, 0x4aa9e0) | `[Network] HoleSkip` |
| 6. The NPCs of a coop game on a client (found by JakeHunter, NovaHQ forum, September 2026) | `bms.cpp`: `SoldierUpdate2` (0x477350) does not call `MoveState` (0x475f60) on a client (`g_Multiplayer && !g_IsHost`) | `[Game] ClientNpcFix` |

Notes:

* `g_IsHost` (0x9f2190) is the `Net_Host` of the patches: 1 for the host
  and in single player, 0 for a client. Its old name in our source was
  `g_Replay`. `g_LanMode` (`netmsg.cpp`) is `g_Options.lanmode`.
* Patch 3 also changes the rates of a client (`mnupost.cpp` calls
  `NetRateOfGame` when it joins), as the patched exe does. The host then
  sends its own rates to the client (message of `clientmsg.cpp`, 0x9f21a0
  and 0x7c7244..0x7c7246). A retail client and a modern host play
  together, and a modern client and a retail host play together: the
  wire format does not change.
* Patch 4 changes only what the receiver does with the queue. It skips a
  hole only when 6 or more packets wait and the hole is more than 32
  packets old. Thus the resend of the lost packet has its chance first.
* Patch 6 changes only the client. Patched and retail clients can be in
  one game.
* The repository also tells about other changes that are not in the
  modern build: the number of new NPC snapshots in each tick of the host
  (`cmp eax,8` at 0x4af562) and 16-bit orientations (this changes the
  wire format, thus all players must have it). Its file
  `docs/systems/entity-pools.md` tells about the limits of the objects of
  a map.

Tests (December 2026):

* Single player, the first mission of the campaign (`sp-mission1-long-ok.txt`)
  with 512 MB: the mission loads and plays. `modern.ini` gets the keys of
  `[Game]` and `[Network]`.
* A LAN game ("LAN IP", `lanmode = 4`: retail sends after 3 ticks): the
  modern host (2 ticks) and a retail client (`build/run-mp.sh`, `MP_GAME_B`,
  `MP_CD_B=1`). The client finds the game and joins, and both sides show
  "Number of players: 2".
* The legacy build does not change (`make progress`: 4168 identical).
* Not tested: a large mission of the community, a lost packet that does
  not come again (patch 4) and a coop game with NPCs on a client (patch 6;
  the host menu has no coop type, a coop map of the community is
  necessary).

For the retail side of a mixed test, use a `dfv.cfg` that retail wrote:
retail stops at the start with the `dfv.cfg` of the modern build
(`windowed = 2` and the resolution keys).


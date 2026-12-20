# IBrowse.dll: the in-game browser

This document tells what IBrowse.dll does. Use it when you restore the
NovaWorld lobby (for example, with a replacement NovaWorld server). The
source is in `src/IBrowse/`. The addresses are in the retail IBrowse.dll
(image base 0x10000000).

## 1. Summary

IBrowse.dll is a small web browser. It shows HTML pages in a bitmap that
the game puts on the screen. The game uses it for the NovaWorld lobby:
the login pages, the news, the game list and the player statistics.

1. The game starts the browser (`ibrowse_InitEx2`), sets the callbacks
   and wakes it (`ibrowse_Wake`).
2. The game opens a page (`ibrowse_OpenURL`). The browser loads the page
   in its own thread (HTTP/1.0 or a local file) and draws it.
3. Each frame, the game asks for the picture (`ibrowse_Render`) and sends
   the mouse and the keys to the browser.
4. The pages tell the game what to do with their title (see section 5).
5. When the lobby closes, the game stops the browser (`ibrowse_Sleep`).

## 2. How the binary was built

The Rich header shows two compilers:

| Part | Compiler | Address range |
|------|----------|---------------|
| IBrowse code (C++) | cl 13.10.3077 (Visual C++ .NET 2003) | 0x10001000 - 0x1001cd90 |
| WSOCK32 import stubs | link 7.10 | 0x1001cd90 - 0x1001cdde |
| libpng 1.2.1 (10 objects) and zlib 1.1.3 (9 objects) | cl 12.00.8966 (Visual C++ 6.0 SP5), /O1 | 0x1001cdde - 0x100280b0 |
| C run-time (libcmt.lib 7.10) | - | 0x100280b0 - end |

The projects are:

* `src/IBrowse/IBrowse.dsp`: the DLL (/O2 /GX /MT).
* `src/IBrowse/libpng/libpng.dsp`: libpng 1.2.1, a static library. The
  source files are the released files, with no change.
* `src/IBrowse/zlib/zlib.dsp`: zlib 1.1.3, a static library. The source
  files are the released files, with no change.

The link uses /OPT:ICF. Thus all the empty functions are one function
(0x10012710), and all the functions that only return 0 are one function
(0x100160a0).

IBrowse.dll does not import IBGL.dll. It loads the plug-ins at run time
(see section 6).

## 3. The exports

All the exports are cdecl. The ordinals are 1 to 43, in the order of the
names. The global browser object is `g_Browser` (0x10048614), a
`CBrowser` of 0x1398 bytes. Its page object (`CHtmlView`) is at +0x10.

| Export | Arguments | What it does |
|--------|-----------|--------------|
| `ibrowse_Init` | `hwnd, width, height` | Calls `ibrowse_InitEx(hwnd, width, height, 1)`. |
| `ibrowse_InitEx` | `hwnd, width, height, flags` | Makes the browser, its thread and a 32-bit picture. |
| `ibrowse_InitEx2` | `width, height, flags` | As `ibrowse_InitEx`, with no window. The game uses this one. |
| `ibrowse_ShutDown` | - | Stops the browser and releases all. |
| `ibrowse_Sleep` | - | Stops the browser until `ibrowse_Wake`. |
| `ibrowse_Wake` | - | Reads `.\ibrowse.cfg` again and starts the browser. The callbacks stay. |
| `ibrowse_EnableRender` | `on` | 0 stops the drawing and the callbacks. |
| `ibrowse_SetSize` | `width, height` | Changes the size of the picture. |
| `ibrowse_SetCallback` | `index, fn` | Sets a callback (see section 4). |
| `ibrowse_OpenURL` | `url` | Opens a page. |
| `ibrowse_Stop`, `ibrowse_Prev` | - | Stops the load. Goes back one page. |
| `ibrowse_Next` | - | Does nothing. |
| `ibrowse_Render` | `pixels` | Copies the picture (32 bits) and sets the wake event. |
| `ibrowse_RenderEx` | `pixels, palette, size` | Copies the picture with 8 bits and a palette. |
| `ibrowse_RenderEx2` | `pixels, rect` | Copies the changed part of the picture. |
| `ibrowse_GetInvalidRect`, `ibrowse_Invalidate`, `ibrowse_Invalidate2` | - | The changed part of the picture. |
| `ibrowse_OnMouse` | `x, y, type` | A mouse event. |
| `ibrowse_OnKey` | `key, type` | A key event. |
| `ibrowse_OnLMouseDown` ... `ibrowse_OnChar` | `x, y` or `key` | One event each; they call `OnMouse` or `OnKey`. |
| `ibrowse_GetTitle`, `ibrowse_GetTitleEx` | `buf` | The title of the page. |
| `ibrowse_GetMetaValue` | `name, buf, size` | The value of a `<META>` tag of the page. |
| `ibrowse_GetCookieValue` | `name, buf, size` | The value of a cookie. |
| `ibrowse_GetCookieBufferSize`, `ibrowse_GetCookieBufferData` | `name` ... | All the cookies whose names agree with `name` (with `*`). |
| `ibrowse_GetColor` | - | Returns 0. |
| `ibrowse_OnCancel`, `ibrowse_SetColor`, `ibrowse_SetPrefValue` | - | Do nothing. |

## 4. The callbacks

The browser calls the game through 8 callbacks (`g_Callbacks`,
0x1004864c). Each callback gets one `int`. The browser does not call them
when the drawing is off, when the browser sleeps, or when it stops.

| Index | The game's function | When |
|-------|---------------------|------|
| 1 | `browse_Unknown4e1a70` | An event of the page load (not yet known). |
| 2 | `browse_SetCursor` | The page asks for a cursor (the argument is the cursor type). |
| 3 | `browse_ResetCursor` | The page gives back the default cursor. |
| 5 | `browse_Unknown4e1a60` | An event of the page load (not yet known). |

For the callbacks 1 and 5, the browser thread can wait: it calls the
callback, then waits for the wake event (`g_hWakeEvent`) until the game
wakes it.

## 5. The NovaWorld lobby pages

The game opens `file://lstartup.htm` first. It makes this file from
`startup.htm` (a page that is encrypted with the key in `CC.BIN`, or
"usqq"). The pages then come from the NovaWorld web server.

The game reads the title of the page (`ibrowse_GetTitle`) in each frame:

| Text in the title | What the game does |
|-------------------|--------------------|
| `UC=` | Starts the update (`update.exe <hwnd> /force /log`). |
| `UK=<crc>` | Compares the CRC-32 of `df3.cmd` with `<crc>`. Opens the URL of the `<META>` value `GOODCRC` or `BADCRC`. |
| `NK=...` | Joins a game: the text gives the addresses, the ports and the key of the master server. |

Before a game starts, the game reads the cookies `CHAR` (the player
name), `NW*` and `PUB*` (the player state).

### 5.1 Special parts of a page

* `<!--IBDLL:<dll> ...-->`: the page is made by a plug-in DLL (for
  example IBGL.dll, the game list; see docs/IBGL.md). The browser loads
  the DLL and calls its export `ibdll_MsgHandler`.
* `ibcmd://curibdll?...`: a link to the plug-in of the page. The browser
  sends the URL to the plug-in.
* `IBCMD`: commands of the browser itself.
* `EPASK`: a form field that the browser encrypts before it sends the
  form (see section 7).

## 6. The NovaX plug-ins

At the first start, the browser looks at each `novax\*.dll`. For each DLL
that has the export `NovaXVersion`, the browser keeps:

* the two versions (`NovaXVersion(1)` and `NovaXVersion(2)`),
* the names that the DLL answers (`NovaXAvailable`).

A query (`ibnovax_Query`, 0x10016e80) goes to the first DLL whose names
contain the name of the query. The browser then loads the DLL again and
calls `NovaXQuery(name, &result)`.

## 7. The EPASK encryption

A form field with `EPASK` is encrypted with a key of the form
`e:n:key` (`CIbRsa::ParseKey`, 0x10016a30):

1. The text is scrambled with the key text (`ibc_Scramble`, a linear
   congruential generator `x * 0x5731 + 1`).
2. Each byte + 2 is raised to the power `e`, modulo `n` (64-bit numbers;
   `n` must be more than 0x102 and less than 2^32).
3. Each result is written as hexadecimal digits with the letters 'A' to
   'P'.

## 8. The configuration file

The browser reads `.\ibrowse.cfg` when it starts and writes it when it
stops (`ibcfg_Load`, 0x1001b300; `ibcfg_Save`, 0x1001cc30):

```
[GENERAL]
UTF8=0
[FONTMAP]
<block> Proportional=<font>
<block> Fixed=<font>
```

`<block>` is the name of a block of Unicode (for example "Latin-1
Supplement"). The file is in the folder of the game, not in the
registry.

## 9. The cache and the files

* `cache\`: the pages and the pictures that the browser loaded. The file
  `cache\mru.txt` keeps the order of use.
* `_iberr.txt`: the error log. The browser makes it when the DLL loads.

## 10. Status

Every function of IBrowse.dll is written, and the DLL links without
unresolved symbols, with the retail options (`/OPT:REF /OPT:ICF`). 508
of the 632 functions are byte-identical. The functions are in these
files:

| File | Contents |
|------|----------|
| `browser.cpp` | `CBrowser`: the thread, the event queue, the picture. |
| `ibrowse.cpp` | `DllMain` and the exports. |
| `errlog.cpp` | `_iberr.txt`. |
| `ibcrypt.cpp` | The EPASK encryption. |
| `novax.cpp` | The NovaX plug-ins. |
| `ibwake.cpp` | The sleep state and the callbacks. |
| `ibutil.cpp` | Small helpers: UTF-8, the HTTP date, the string compares. |
| `ibcfg.cpp` | `.\ibrowse.cfg`. |
| `url.cpp` | The URL parser, the Unicode blocks of `[FONTMAP]` (`g_Blocks`). |
| `ibdll.cpp` | The list of the page plug-ins (`ibdll_MsgHandler`). |
| `control.cpp` | The form controls and the scroll bars. |
| `fonts.cpp` | The font manager. |
| `view.cpp` | `CHtmlView`: the keys, the mouse, the drawing, the frames, the forms and the loads of a page. |
| `layout.cpp`, `parse.cpp` | The document, the HTML parser and the layout of the lines. |
| `image.cpp`, `pcx.cpp`, `quant.cpp` | The pictures, the PCX decoder and the colour quantizer. |
| `object.cpp` | The objects that a NovaX plug-in draws. |
| `http.cpp`, `socket.cpp` | The HTTP client and its sockets. |
| `table.cpp` | The tables. |
| `textrun.cpp`, `timer.cpp`, `draw.cpp` | The runs of text, the timer and the drawing primitives. |
| `cookie.cpp`, `cache.cpp` | The requests, the cookies and the cache. |
| `sysdump.cpp` | The crash report. |

These functions are written but they are not byte-identical:

* `CHtmlView::OnMouse` (0x10006940): the compiler of this build makes a
  copy of the `return 1` exit for each path. The retail code has one
  exit. A catch block of a function that is not identical has no place
  in the retail image, thus the source has no `try` block until the
  function agrees (retail: `try { } catch (...) { return 0; }`).
* `CHtmlView::Command` (0x10006f90): the registers and the stack slots
  are different.
* `CHtmlView::OnKey`, `Reset`, `GetMetaValue`, `OnLoad`, `Open`, `Post`:
  small differences of the registers or of the order of the instructions.
* `CIbLayout::WrapText` (0x1000a350): the stack slots are different. The
  unwind block of `new CIbText` is at -0x30(%ebp) in retail and at -0x40
  in our build, thus it has no place in the retail image. Until the
  slots agree, the source calls `operator new` and the constructor
  separately (no unwind block).

Source forms that made near functions identical (cl 13.10, `/O2`):

* cl 13.10 keeps the source order of most stores. When the stores of
  a struct are in another order in retail, change the order of the
  statements: `ibrowse_SetSize`, `ibrowse_InitEx` and `ibrowse_InitEx2`
  (the `IBSURFACE` fields), `ibc_Scramble` (`state[1]` before
  `state[0]`).
* Two separate guards (`if (!msg) return -1; if (!d->fn) return -1;`)
  put the second failure return before the body; one `||` guard puts
  it at the end (`ibdll_Send`).
* A value that is stored and then used is a local in the source: the
  compiler then does not load it again (`ibc_AddLcg`).
* `m_conns.Init()`, an inline member of `IBList` that clears the head
  and the tail, gives the order of the stores and the `push $0x102` of
  `CIbHttp::Init`; two stores in the source do not.

Tried with no result: other options for `draw.cpp` (`/G5`, `/G7`,
`/Ox`, `/O1`, `/Ob1`, `/Oy-`, without `/GX`); the guard forms of
`CIbRsa::EncryptWithKey` (retail keeps the first failure return inline
and jumps back to it); the order of the colour locals of `ibq_Palette`.

The retail bugs are in docs/RETAIL_BUGS.md.

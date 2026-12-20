# IBGL.dll: the NovaWorld game list

This document tells what IBGL.dll does. Use it when you restore the
multiplayer game list (for example, with a replacement NovaWorld server).
The source is in `src/IBGL/`. The addresses are in the retail IBGL.dll
(image base 0x10000000).

## 1. Summary

IBGL.dll is a plug-in for the in-game browser (IBrowse.dll). It shows the
list of game servers and the list of players as HTML pages.

1. IBrowse.dll loads a page. The page has a comment
   `<!--IBDLL:IBGL.DLL ... -->`.
2. IBrowse.dll loads IBGL.dll and calls its one export,
   `ibdll_MsgHandler`.
3. IBGL.dll reads its configuration from the comment.
4. IBGL.dll gets the game list file from the URL in `GAMELISTURL`
   (HTTP/1.0, with its own HTTP client).
5. IBGL.dll sends ICMP echo requests ("ping") to each server.
6. IBGL.dll makes the HTML page and gives it to IBrowse.dll.
7. Links in the page use the scheme `ibcmd://curibdll?...`. When the user
   clicks one, IBrowse.dll sends the URL back to IBGL.dll.

## 2. How the binary was built

The Rich header shows two compilers:

| Part | Compiler | Address range |
|------|----------|---------------|
| IBGL code (C and C++) | cl 13.10.3077 (Visual C++ .NET 2003) | 0x10001000 - 0x1000cb10 |
| NovaLogic "xn" network library (C) | cl 12.00.8799 (Visual C++ 6.0 SP4) | 0x1000cb10 - 0x100117b0 |
| WS2_32 import stubs | link 7.10 | 0x100117b0 - 0x100117ce |
| C run-time (libcmt.lib 7.10) | - | 0x100117ce - end |

The xn library is a static library. The project file is
`src/IBGL/xn/xn.dsp`. The DLL project is `src/IBGL/IBGL.dsp`.

### 2.1 Source forms that the near functions showed

- Retail has a lone `nop` in some functions: `xnet_Idle` is `nop; ret`,
  and `IBGlPing::Stop` (inline in `IBGlPing::Thread` and
  `IBGlPing::RemoveAll`) has `nop` before its first `return 0`. `__asm
  nop` gives this code with both compilers. A function with `__asm` is
  not put inline: thus `IBGlPing_Destroy` calls `IBGlPing::Thread`, as
  in retail. The original form is not known (possibly a macro).
- xn (cl 8799): `while (1) { if (a) break; ... }` keeps the loop test at
  the top, as retail; `for (;;)` and `while (a && b)` rotate the loop
  (`xnstr_GetLine`, `xnstr_FindLastNoCase`).
- xn: a block local `int n = strlen(s) + 1;` before a call lets VC6 push
  the zero of the `repnz scasb` (`push %eax`) for a constant 0 argument
  (`xnmem_SetString`).
- xn: `g_xnet = &s_xnet; memset(g_xnet, 0, ...)` (not `memset(&s_xnet,
  ...)`) gives retail's stores through `%eax` (`xnet_Init`).
- In `IBGl::FilterGames` and `IBGl::FilterPlayers` (ibgldll.cpp),
  retail has `ibgl_RemoveGames` and `ibgl_RemovePlayers` inline. These
  are in ibgl.cpp. When the two files are compiled as one translation
  unit, `FilterPlayers` has the retail size, but `DllMain` then puts
  `IBGlDll_Destroy` inline (retail does not). `ibgl_AddGame` multiplies
  by 0x204 with `shl`/`add`/`lea`; cl 13.10 gives `imul` for each
  source form and flag that we tried, except `/G7` (which changes other
  code: `sub $1` for `dec`). A link-time code generation (`/GL`) test
  also gives `imul`.

## 3. The export: ibdll_MsgHandler

```c
int ibdll_MsgHandler(IBDLLMSG *msg);   /* cdecl, RVA 0x2050 */
```

The function locks a mutex (`xnmutex`), does the message, and releases
the mutex. It returns 0 if the message is correct. It returns -1 if an
error occurs. The first field of the message is the type:

| Type | Fields after the type | What IBGL.dll does |
|------|-----------------------|--------------------|
| 1 | `int *version` | Writes 0x10000 (version 1.0) to `*version`. |
| 2 | `const char *html`, `unsigned len` | Copies the page that has the `<!--IBDLL:` comment. Reads the configuration from it. Starts to get the game list. |
| 3 | `const char *url`, `unsigned len`, `int a`, `int b` | Does one command (an `ibcmd://` URL, see section 6). |
| 4 | `char *html` (out), `int len` (out) | Updates the download and the ping, makes the page, and writes its address and its length (with the NUL) to the message. |

IBrowse.dll sends type 4 again and again. A page can refresh itself with
`<META http-equiv="refresh" CONTENT=1;URL="...">` while the list loads.

`DllMain` (0x100021d0):

- On `DLL_PROCESS_ATTACH`: calls `xnet_Init`, makes the mutex, and makes
  the IBGl object (0x1000c1a0). The object starts with a small default
  page.
- On `DLL_PROCESS_DETACH`: deletes the object, the mutex, and calls
  `xnet_Shutdown`.

## 4. Configuration

### 4.1 The page comment

IBGL.dll finds `<!--IBDLL:` in the page and reads the text up to `-->`.
The text has words and `KEY=VALUE` pairs (`IBGl::ParseTemplate`,
0x10008400). White space separates them. A value can have quotes
(`"a b"`); a backslash makes the next character part of the value. Only
511 characters of a key or a value are kept. Blocks start and stop with
these words:

| Block | Contents |
|-------|----------|
| `config` ... `endconfig` | `KEY=VALUE` settings (see below) |
| `gamelist` ... `endgamelist` | the template of the game list |
| `gameinfo` ... `endgameinfo` | the template of one game |
| `playerlist` ... `endplayerlist` | the template of the player list |
| `gamelistfield` ... `endgamelistfield` | one column of the game list (`label`, `width`, `align`, `data`, `url`, `s1`, `s2`). `field` ... `endfield` is the same. `url` is the link of the cell; `s1` and `s2` before it add a parameter to the link. |
| `playerlistfield` ... `endplayerlistfield` | one column of the player list |
| `subst` ... `endsubst` | a text substitution (`var`, `value1`, `value2`) |
| `MSGBLOCK` ... `endmsgblock` | a message page |

Some configuration keys:

- `NAME`: the name of the template. When the name is the same as the
  name of the last template, IBGL.dll keeps its state and stops the read.
  A new name resets the object.
- `GAMELISTURL`: the URL of the game list file (`http://host/path?query`
  or `file://name`).
- `PINGMODE`, `GAMELISTMAX`, `PLAYERLISTMAX`: these change `ibgl.ini`
  only when `PINGMODEVERSION`, `GAMELISTMAXVERSION` or
  `PLAYERLISTMAXVERSION` (which must come first) is larger than the
  version in the file.
- `SETCOL`, `SECONDSORTCOL`: the sort columns.
- `NUMBERING_ENABLED`, `GAMELIST_NUMBERING_ENABLED`.
- `NAVBAR_*_ENABLED`, `NAVBAR_PAGEWINDOW_SIZE`.
- `INFOBAR_ENABLED`, `NAVBAR_ENABLED`, `PAGEBAR_ENABLED`,
  `GAMELIST_ENABLED`, `PAGEBUILT_ENABLED` and the `*_ORDER` keys: which
  parts of the page show, and in which sequence.
- `SHOWPINGPERCENTDONE`, `CALCULATEPIXPING`, `PIXPINGVALUE1`,
  `PIXPINGVALUE2`, `PIXPINGMAKEGREY`: how the ping column shows.
- `LABEL_*`: the text of each label (for example `LABEL_RELOAD`,
  `LABEL_LOADINGSERVERLIST`, `LABEL_CANTLOAD`).

The template text can contain these markers. IBGL.dll replaces them:
`@GAMELIST@`, `@NAVBAR@`, `@PAGEBAR@`, `@INFOBAR@`, `@PAGEBUILT@`,
`@PLAYERLIST@`, `@PLAYERNAME@`. The messages "Found @NumPlayersFound@ out
of @TotalPlayers@ players ..." use the markers of the search.

IBGL.dll puts its head text at `<!-- INSERTHEADHERE -->` (or before
`</HEAD>`) and its body text at `<!-- INSERTBODYHERE -->`.

### 4.2 ibgl.ini

IBGL.dll reads and writes `ibgl.ini` in the current directory. The first
line is `// NovaLogic IBGL.DLL INI File`. The keys are:

| Key | Use |
|-----|-----|
| `VERSION` | The version of the file. |
| `PINGMODE`, `PINGMODEVERSION` | Ping on or off. |
| `GAMELISTMAX`, `GAMELISTMAXVERSION` | The number of games on one page. |
| `PLAYERLISTMAX`, `PLAYERLISTMAXVERSION` | The number of players on one page. |
| `PINGRESENDTIME` | The time (ms) before a ping is sent again. |
| `PINGNUMRESENDSMAX` | The maximum number of times a ping is sent again. |
| `PINGNUMMSBETWEENSENDS` | The time (ms) between two pings. |
| `PINGSLEEPQUANTUM` | The time (ms) that the ping thread sleeps. |

## 5. The game list file

IBGL.dll gets the file with `xnhttp_GetAsset` and keeps a copy in
`cache\%8.8lx.bin`. The file is encrypted. IBGL.dll decrypts it with the
key `NOVAWORLD` (`GL_Decrypt`, 0x10001820), reads it (`GL_Parse`,
0x10001960), and then encrypts its copy again (`GL_Encrypt`,
0x10001780).

### 5.1 The chunks

The file is a sequence of chunks. Each chunk is:

```
u32 tag      four characters, little-endian
u32 size     the size of the data (the next chunk starts at the start
             of this chunk's data + size)
u8  data[]
```

The parser reads the file two times. The first pass finds the size of
the memory block. The second pass fills the block. It knows these tags:

| Tag | Data |
|-----|------|
| `GLB ` | A name (NUL-terminated string), `u32 version` (must be 0x10000), then the date of the list (7 x u32: month, day, year, hour, minute, second, day of the week). |
| `FIEL` | `u32 count` (64 or less), then `count` x { string name, u32 type }: the fields (columns) of a game. A `FIEL` chunk must come before the first `DATA` chunk. |
| `DATA` | `u32 nfields` (64 or less), `u32 nrows`, `u32 flags`, `nfields` x u32 field index, then `nrows` x { `u32 id`, `u32 address`, `u32 ms`, `nfields` x string }. |
| `PLYR` | `u32 game` (the `id` of a row), `u32 count`, then `count` x string: the names of the players in that game. |
| `XXXX` | The end of the file. |

Notes:

- A `DATA` chunk can give fewer fields than the `FIEL` chunk. The other
  fields of the row are empty strings. The field index tells which
  column gets each string.
- The `flags` word applies to all rows of the `DATA` chunk. Thus the
  server puts the games with the same flags in one chunk. The flags are:
  1 `PasswordFlag`, 2 `NovaWorldFlag`, 4 `StatFlag`.
- `address` is the IPv4 address of the game server, in network byte
  order. IBGL.dll pings this address.
- The `ms` word shows as `@MS@` in a template. IBGL.dll does not use it
  for other things.
- IBGL.dll adds the values of the field `Players` to get the total number
  of players.

### 5.2 The fields

The field names that IBGL.dll uses are `ServerName` (the game name
search), `Players` (the total), `country` (`@FLAGSORCOUNTRY@`) and `PIX`
(`@PIXPING@`). The other fields are only text for the columns.

An error in the file shows "Error occurred while parsing game list file".

### 5.3 The data in memory

`GL_Parse` returns one memory block (xnmem name `_GLB`). The block has
the `GL` header (0x44 bytes), the fields, the rows (0x1c bytes each), the
players (8 bytes each), the value pointers, and then all the strings.
Each row also has the ping state:

| `GLROW.ping` | Meaning | `@PING@` shows |
|--------------|---------|----------------|
| -2 | no ping yet | `LABEL_PINGNA` |
| 1 | the ping is sent | `LABEL_PINGWORKING` |
| 0 | a reply came | the time and `LABEL_PINGMS` |
| -1 | no reply (time-out) | `LABEL_PINGTIMEOUT` |

### 5.4 Template markers

`IBGl::Expand` (0x10005520) replaces each `@NAME@` in the text of a
column, a link or a block. The names are not case-sensitive:

| Marker | Value |
|--------|-------|
| `@RID@` | the `id` of the row |
| `@MS@` | the `ms` word of the row |
| `@PING@` | the ping text (see 5.3) |
| `@PIXPING@` | the `PIX` field (0 to 4), changed by the ping when `CALCULATEPIXPING` is set |
| `@PINGMODE@`, `@GAMELISTMAX@`, `@PLAYERLISTMAX@` | the `ibgl.ini` values |
| `@NUMGAMESERVERSFOUND@`, `@TOTALGAMESERVERS@` | the found games, all games |
| `@NUMPLAYERSFOUND@`, `@TOTALPLAYERS@` | the found players, all players |
| `@GAMENAMEPATTERN@`, `@PLAYERNAMEPATTERN@` | the search text |
| `@FLAGS@` | the flags of the row |
| `@FLAGSORCOUNTRY@` | the flags, or the `country` field when the flags are 0 |
| `@ISNOVAWORLD@`, `@ISPASSWORD@`, `@ISSTAT@` | `1` or `0` |
| `@PASSWORDFLAG@`, `@NOVAWORLDFLAG@`, `@STATFLAG@` | `1` or `0` |
| `@FINDGAMEMODE@` | `All`, `NovaWorld`, `Public` or `Private` |
| `@PLAYERNAME@` | the name of the player |
| `@field@` | the value of that field of the row |

When a `subst` block has `var` = the marker name and `value1` = the
value, the text of `value2` replaces the value.

With `CALCULATEPIXPING`, `@PIXPING@` changes so: a reply slower than
`PIXPINGVALUE2` ms changes 1 or 2 to 3. A reply slower than
`PIXPINGVALUE1` ms changes 1 to 2. A time-out gives 4 when
`PIXPINGMAKEGREY` is set.

## 6. Commands

The links in the page are `ibcmd://curibdll?...`. IBGL.dll reads the
parameters (`NAME=VALUE`, separated by `&`) in `IBGlDll::Command`
(0x1000aa50). The names and the values are not case-sensitive.

| Parameter | What it does |
|-----------|--------------|
| `CMD=TOP`, `CMD=BOTTOM`, `CMD=LAST` | Goes to the first page, the last page, or the last item. |
| `CMD=PREV`, `CMD=NEXT` | Goes one page back or forward. |
| `CMD=UP`, `CMD=DOWN` | Moves the first item one line. |
| `CMD=RELOAD` | Gets the game list again. |
| `CMD=PING` | Pings the servers again (see 7.2). |
| `CMD=CANCELPING` | Stops the wait for the ping (PINGMODE 1). |
| `CMD=DONEWITHMESSAGE` | Closes a message page. |
| `MSG=name` | Shows the `MSGBLOCK` with that name. |
| `TOP=N`, `GAMELISTTOP=N`, `PLAYERLISTTOP=N` | The list starts at item N. |
| `SELCOL=N` | Sorts on column N. The same column again reverses the sort. |
| `MAX=N`, `GAMELISTMAX=N`, `PLAYERLISTMAX=N` | Items on one page (1 to 100). Written to `ibgl.ini`. |
| `PINGMODE=N` | 0, 1 or 2. Written to `ibgl.ini`. |
| `MODE=GAMELIST`, `GAMEINFO`, `PLAYERLIST`, `CONFIG`, `PREV` | Shows that page (`PREV`: the page before). |
| `RID=N` | Selects the game with `id` N (for `MODE=GAMEINFO`). |
| `FINDGAMEMODE=ALL`, `NOVAWORLD`, `PUBLIC`, `PRIVATE` | The filter of the game search. |
| `GAMENAMEPATTERN=text`, `PLAYERNAMEPATTERN=text` | Finds games or players. |
| `ACTION=findgamebyname`, `ACTION=findplayerbyname` | With a form: reads `gamenamepattern` or `playernamepattern` from the POST data. |

In `CMD=TOP` ... `CMD=DOWN`, the list is the list of the current page:
games (`MODE=GAMELIST`), the selected game (`MODE=GAMEINFO`), or players
(`MODE=PLAYERLIST`).

The search removes `@`, `<`, `>` and `&` from the text, and `*` from its
end. It then adds one `*`. The match is not case-sensitive. The filter:

| FINDGAMEMODE | Games |
|--------------|-------|
| `ALL` (0) | all |
| `NOVAWORLD` (1) | flag 2 set |
| `PUBLIC` (2) | flags 1, 2 and 4 clear |
| `PRIVATE` (3) | flag 1 set, flags 2 and 4 clear |

The filter applies only when the game name text is not empty (see
`docs/RETAIL_BUGS.md`).

### 6.1 The state machine

`IBGl::Update` (0x1000a7c0) runs before each command and each page:

| State | Page | What occurs |
|-------|------|-------------|
| 0 | "Loading" | Starts the get of `GAMELISTURL`. Goes to 1, or to -1 if the get cannot start. |
| 1 | "Loading" | Waits. The HTTP callback (0x1000bee0) reads the file and goes to 2 or 3 (see `PINGMODE`), or to -1. |
| 2 | "Getting ping times" | Waits for the ping. Goes to 3. |
| 3 | the list | Shows the list. With PINGMODE 2, the ping times update. |
| -1 | the error | Shows `LABEL_CANTLOAD` and the error code: -2 the get did not start, -3 the get failed, -4 the file is not correct. |

### 6.2 The page

`IBGl::BuildPage` (0x10008320) starts from the page of IBrowse.dll
without the comment (`MakeTemplate`). It replaces
`<!-- INSERTHEADHERE -->` and `<!-- INSERTBODYHERE -->`:

- A message (`MSG=`) shows first, with an "OK" link
  (`?cmd=donewithmessage`) when the message has no such link.
- In state 1 and 2, the head has a `<META http-equiv="refresh">` tag.
- In state 3, the body is the list page. For the game list, IBGL.dll uses
  the `gamelist` blocks. Each `data=` line is text, or a marker:
  `@INFOBAR@` (the totals), `@NAVBAR@` (Refresh, Reload, Ping, Top,
  Previous, Next, Bottom), `@PAGEBAR@` (the page numbers), `@GAMELIST@`
  (the table) and `@PAGEBUILT@` (the date of the list). With no
  `gamelist` block, the `*_ENABLED` and `*_ORDER` keys give the parts.
  The `playerlist` blocks work the same way (`@PLAYERLIST@`). The
  `gameinfo` blocks show one game; a block with `@PLAYERNAME@` shows one
  time for each player of the game. The `config` blocks make the
  configuration page.

### 6.3 The labels

The `LABEL_*` keys set these texts. The defaults are in
`IBGlLabels::Init` (0x100027b0).

| Index | Key | Index | Key |
|-------|-----|-------|-----|
| 0 | `LABEL_LOADINGSERVERLIST` | 24 | `LABEL_DISABLEPREFIX` |
| 1 | `LABEL_GETTINGPINGTIMES` | 25 | `LABEL_DISABLEPOSTFIX` |
| 2 | `LABEL_PINGPERCENTPOST` | 26 | `LABEL_NAVBARPREFIX` |
| 3 | `LABEL_CANCELPING` | 27 | `LABEL_NAVBARPOSTFIX` |
| 4 | `LABEL_GAMELISTHEADER` | 28 | `LABEL_RELOAD` |
| 5 | `LABEL_GAMELISTFOOTER` | 29 | `LABEL_PING` |
| 6 | `LABEL_TOTALSERVERSONLINE` | 30 | `LABEL_REFRESH` |
| 7 | `LABEL_TOTALPLAYERSONLINE` | 31 | `LABEL_TOP` |
| 8 | `LABEL_SPACER` | 32 | `LABEL_PREVIOUS` |
| 9 | `LABEL_HEADERPREFIX` | 33 | `LABEL_NEXT` |
| 10 | `LABEL_HEADERPOSTFIX` | 34 | `LABEL_BOTTOM` |
| 11 | `LABEL_SORTPREFIX` | 35 | `LABEL_PAGE` |
| 12 | `LABEL_SORTPOSTFIX` | 36 | `LABEL_PAGEWINDOWPRE` |
| 13 | `LABEL_SORTREVERSEPREFIX` | 37 | `LABEL_PAGEWINDOWPOST` |
| 14 | `LABEL_SORTREVERSEPOSTFIX` | 38 | `LABEL_GAMELISTLASTUPDATED` |
| 15 | `LABEL_DATAPREFIX` | 39 | `LABEL_PST` |
| 16 | `LABEL_DATAPOSTFIX` | 40 | `LABEL_PINGNA` |
| 17 | `LABEL_GAMESERVERFOUNDMESSAGE` | 41 | `LABEL_PINGWORKING` |
| 18 | `LABEL_PLAYERFOUNDMESSAGE` | 42 | `LABEL_PINGMS` |
| 19 | `LABEL_TABLEPREFIX` | 43 | `LABEL_PINGTIMEOUT` |
| 20 | `LABEL_TABLEATTRIBUTES` | 44 | `LABEL_PAGETOP` |
| 21 | `LABEL_TABLEPOSTFIX` | 45 | `LABEL_PAGEBOTTOM` |
| 22 | `LABEL_SELPREFIX` | 46 | `LABEL_CANTLOAD` |
| 23 | `LABEL_SELPOSTFIX` | 47 | `LABEL_ERRORCODE` |

## 7. Network

### 7.1 HTTP (xnhttp)

The xn library has a small HTTP/1.0 client. It uses non-blocking TCP
sockets (`xntcp`) and a worker thread (`xnthread`).

- URL forms: `http://host[/path][?query]`, `file://name`, or a name. A
  name with a dot that resolves to an address is a host. Other names are
  local files.
- The request is:

  ```
  GET /path?query HTTP/1.0\r\n
  Host: host\r\n
  Cookie: name=value;\r\n        (one line for each cookie)
  \r\n
  ```

  A POST sends `name=value&name=value` and `\r\n` after the headers.
- The response parser reads `HTTP/`, `Date:`, `Server:`,
  `MIME-Version:`, `Content-Location:`, `Location:`, `Last-Modified:`,
  `Expires:`, `ETag:`, `Link:`, `Accept-Ranges:`, `Cache-Control:`,
  `Transfer-Encoding:`, `Content-Length:`, `Connection:`, `Keep-Alive:`,
  `Content-Type:` and `Set-Cookie:`.
- The port is 80. The host can be a dotted address or a name
  (`gethostbyname`).

A replacement server must send the game list file (section 5) at the URL
that the page gives in `GAMELISTURL`. The page itself comes from the
NovaWorld site (the game reads `startup.htm` from `novaworld.net`, or
the local `lstartup.htm`).

### 7.2 Ping

IBGL.dll does not use UDP to find the ping time. It sends ICMP echo
requests on a raw socket (`src/IBGL/ping.cpp`, 0x1000c250 - 0x1000cb10):

- `WSASocketA(AF_INET, SOCK_RAW, IPPROTO_ICMP, NULL, 0, 0)`, then
  `ioctlsocket(FIONBIO)`.
- The packet is 32 bytes: type 8, code 0, checksum, id =
  `GetCurrentProcessId()` (16 bits), sequence number, `GetTickCount()` at
  offset 8, and the byte `A` in the rest.
- A reply is correct when it has ICMP type 0 and the same id. The ping
  time is `GetTickCount()` minus the time in the reply. The reply goes to
  each entry with the source address.

Each address has an entry with a state:

| State | Meaning | Next step |
|-------|---------|-----------|
| 1 | a name to resolve | `inet_addr`, then `gethostbyname`. The state becomes 2, or -1. |
| 2 | send | The packet is sent when `PINGNUMMSBETWEENSENDS` ms are gone since the last send. The state becomes 3, or -2 (no socket), or -3 (`sendto` error). |
| 3 | wait for the reply | After `PINGRESENDTIME` ms: state 2 again, or -4 after more than `PINGNUMRESENDSMAX` sends. |
| 0 | a reply came | - |

The thread (`_beginthread`) does the next step for each entry, reads all
replies with `recvfrom`, and sleeps `PINGSLEEPQUANTUM` ms. It stops when
no entry has a state above 0. The page update (`IBGlPing::Update`, each
100 ms or more) starts the thread again when necessary. To stop the
thread, IBGL.dll sets a flag and waits up to 0.6 s.

`PINGMODE` in `ibgl.ini` tells what occurs after the list loads:

| PINGMODE | What occurs |
|----------|-------------|
| 0 | No ping. The list shows. |
| 1 | The "Getting ping times" page shows until all servers have a result, or until the user clicks "Cancel". Then the list shows, sorted. |
| 2 | The list shows at once. The ping continues, and each page update shows the new times. |

`?cmd=ping` starts the ping again.

Raw sockets need administrator rights on Windows NT and later, and
CAP_NET_RAW on Linux (Wine, Proton). If `WSASocketA` fails, all servers
get state -2 ("N/A"). A modern build can use `IcmpSendEcho` (iphlpapi.dll)
or a UDP query to the game server.

## 8. Notes for a replacement server

1. Serve the page that has `<!--IBDLL:IBGL.DLL ... -->`, with a `config`
   block that sets `GAMELISTURL`.
2. Serve the game list file in the chunk format of section 5.
3. IBGL.dll sends HTTP/1.0 with a `Host:` header and no
   `User-Agent:` header. It accepts a response without
   `Content-Length:`; it reads until the server closes the connection.

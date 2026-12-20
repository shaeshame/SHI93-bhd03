# UPDATE.EXE: the NovaLogic Update Wizard

`UPDATE.EXE` is the online updater of Delta Force: Black Hawk Down. Its
title is "NovaLogic Update Wizard v1.0.11d". It gets the new files of the
game from a NovaLogic FTP server, puts them into the game directory and
updates the resource file of the game with `PACK.EXE`.

NovaLogic no longer operates the update servers. Thus the program cannot
do an update now. This document records what the program does, so that a
replacement can do the same work.

The source is in `src/UPDATE/` (see `src/UPDATE/README.md`).

## Summary of the procedure

1. The game (or the user) starts `UPDATE.EXE`. The game gives the handle of
   its main window as the first word of the command line.
2. `UPDATE.EXE` reads `UPDATE.WIZ`: the server, the directory on the
   server and the name of the file list.
3. `UPDATE.EXE` reads `update.inf`: the time of the next check. If the
   time has not come, the program stops (no window shows).
4. If `update.inf` does not exist, the program shows the license. If the
   user does not accept the license, the program deletes `update.inf` and
   stops.
5. The program connects to the FTP server, lists the directory, and gets
   the file list (the `CMD` file).
6. The program reads the file list. It compares the time of each local file
   with the time in the list. It keeps only the files that are not
   current.
7. The program gets the "precheck" files first (the new `PACK.EXE`, the
   new `UPDATE.EXE` and others).
8. If there are files to get, the program shows the wizard: a welcome
   page with the download size and the estimated download time, then a
   progress page.
9. The program gets each file into a temporary file, expands it (LZ, the
   format of the Windows `LZExpand` functions), and moves it to its
   location. It sets the time of the file to the time in the list.
10. The program gives the files for the resource file to `PACK.EXE`
    (eight files at a time). On request, it compacts the resource file.
11. The program writes `update.inf` with the time of the next check. It
    then closes the game window if necessary, and starts the game again
    (`/RUN`).

## The command line

The first word is the decimal handle of the game window, or nothing. When
the command line is empty, the program sets `/CHECK`.

| Switch | Function |
|---|---|
| `/FORCE` | Do the check now, also when the time of `update.inf` has not come. |
| `/CHECK` | Do the check now. |
| `/RUN` | At the end, start the program `EXE` of the file list. |
| `/LOG` | Write `novaftp.log` (the program always sets it). |
| `/LOCAL` | Copy the files from a local directory, not from the server. |
| `/PACK` | Only compact the resource file (`PACK.EXE /COMPACT`). |
| `/LINK` | Sets a flag that the program does not use. |
| `/NOP1` | Do not show the welcome page. |
| `/WIZ:<file>` | Use `<file>` in place of `UPDATE.WIZ`, and `<name>.inf` in place of `update.inf`. |
| `/NOEXEC` | Do not start the game at the end. |
| `/NOREV` | Do not start `revupdat.exe` after a new `UPDATE.EXE` came. |

The program finds each switch with `strstr` in the command line, in upper
case. Thus a switch also matches in a longer word, for example a path that
contains `/RUN`.

## The files

### `UPDATE.WIZ`

An INI-like text file (the reader is `src/UPDATE/ini.c`): `[SECTION]`
lines, `KEY=value` lines, and comments after `;`. The section `[HEADER]`
has these keys:

| Key | Value |
|---|---|
| `CMD` | The name of the file list on the server (and of the local copy). |
| `URL` | The name of the FTP server. |
| `DLG` | The name of the product in the dialogs ("Contacting server for %s update"). |
| `PRD` | The days between two checks (0 or no key: 7). |
| `DRIVE` | With `/LOCAL`: the letter of the drive with the files. |
| `DIR` | The directory on the server. |
| `LOCAL` | A second directory on the server, for the files that the list marks. |
| `TERRITORY` | A sub-directory of `DIR` for a second file list (a territory). |

In all of these values, the two letters of the territory mark (`QQ` or
`qq`) change to the territory code. The code comes from the first two
bytes of `cc.bin`, the mark from the next two bytes. Without `cc.bin`, the
code is `US` and the mark is `QQ`.

### `update.inf`

The program writes this file at the end:

    [UPDATE]
    DAT=<time>

`<time>` is the time of the next check, in seconds from 1 January 1970
(the `time_t` of the C library): the time of the update plus `PRD` days.
After a failure or a cancel, the program writes 0 (thus the next start
does the check). If the file does not exist, the program shows the
license first.

### The file list (`CMD`)

The same INI-like format. The program first gets this file from the
server into the game directory.

| Section | Key | Value |
|---|---|---|
| `[HEADER]` | `EXE` | The program to start at the end with `/RUN` (the game). |
| `[HEADER]` | `DST` | The resource file of the game (the `.pff` file). It must exist. |
| `[HEADER]` | `PRODUCT` | The name of the game in the messages (default "your NovaLogic product"). |
| `[PRECHECK]` | `REVEXE` | A file entry: the revision program. |
| `[PRECHECK]` | `UPD` | A file entry. |
| `[PRECHECK]` | `RESEXE` | A file entry: `PACK.EXE`. |
| `[PRECHECK]` | `SRC` | A file entry: the file that `PACK.EXE /WORK` reads. |
| `[PRECHECK]` | `CCBIN` | A file entry: `cc.bin`. |
| `[PRECHECK]` | `WIZ` | A file entry: a new `UPDATE.WIZ`. |
| `[EXECUTE]` | `EXE` (many) | File entries: programs to get and then start. |
| `[COPY]` | `COPY` (many) | File entries: files to get. |
| `[REMOVE]` | `REMOVE` (many) | File entries: files to delete. |

A file entry is `name,time,size`:

* `name` -- the name of the file on the server and in the game directory.
* `time` -- the modification time of the current file, in seconds from
  1 January 1970. If the local file has this time, the file is current.
* `size` -- the number of bytes to download (the size of the compressed
  file).

After it reads the list, the program starts
`<RESEXE> <DST> <SRC> /WORK` with its output to `!tmpexec.$$$`.
`PACK.EXE` then writes `update.lst`: the section `[ADD]` with one
`FILE=name,time,size` for each file of the resource file that is not
current. The program gets these files and gives them to `PACK.EXE`.

### Other files

* `cc.bin` -- 4 bytes: the territory code and the territory mark.
* `novaftp.log` -- the log of the FTP client. The program keeps the last
  64 KB when the log is larger than 96 KB.
* `update.new` -- a new `UPDATE.EXE`. The program cannot replace itself.
  `revupdat.exe /RUN <command line>` replaces `UPDATE.EXE` with
  `update.new` and starts it again.
* `no_access` -- when this name is in the listing of `DIR`, the program
  shows "The update files for this product are currently unavailable" and
  stops.
* `!tmpfile.$$$`, `!tmpexec.$$$`, `update.lst`, and the temporary files
  `tmp*.tmp`, `cpy*.tmp`, `fpk*.tmp`, `pff*.tmp`, `cpt*.tmp`, `wiz*.tmp` --
  the program deletes them.

## The server protocol

The program is a minimal FTP client (RFC 959) on Windows Sockets 1.1
(`WSOCK32.DLL`), in `src/UPDATE/novaftp.c`. All the sockets are
non-blocking (`WSAAsyncSelect`); a message loop runs while the program
waits.

1. The program looks up the name of the server (`gethostbyname`, in a
   thread) and connects to port 21.
2. The program sends `USER anonymous` and `PASS wizard@novalogic.com`.
3. For a list: `CWD <dir>`, `TYPE A`, `PORT a,b,c,d,p1,p2`, `NLST`. The
   program keeps the names of the listing.
4. For a file: `TYPE I`, `PORT a,b,c,d,p1,p2`, `RETR <name>`. The program
   makes the local file with the full size first, then writes each part
   of the data at its position.
5. The program uses active mode only (`PORT`): the server connects to the
   program. The program does not use `PASV`. It takes the next data port
   for each transfer, in the range 3875 to 18874 (the first port is
   random).
6. The program reads a reply as "nnn text"; a multi-line reply ends with
   the line "nnn text" (the same code and a space). It keeps the replies
   with other codes in a queue.

The directories on the server are relative to the login directory. The
program puts `//` between `DIR` and `TERRITORY`.

## What a replacement needs

A replacement server (or a replacement program) must give the same data
in the same formats. These are the requirements:

1. **An FTP server that accepts anonymous login.** The password is always
   `wizard@novalogic.com`. The server must support active mode (`PORT`).
   Most modern clients and networks use passive mode; a NAT router or a
   firewall in front of the user stops the data connection of active
   mode. This is the largest problem for the original program.
2. **A host name.** `UPDATE.WIZ` gives the name (`URL`). A replacement
   needs a host name that it controls, and a new `UPDATE.WIZ` (or a hosts
   entry for the old name).
3. **The directory `DIR`** with the file list (`CMD`), and the files of the
   update, each compressed with the LZ format of `COMPRESS.EXE` (the
   format that `LZExpand` reads). Without compression, `LZCopy` copies the
   file without change, thus plain files also work.
4. **The file list** with the correct times and sizes. The time must be
   the time of the current file, because the program compares it with the
   time of the local file.
5. **`PACK.EXE`** for the resource file, because the program runs it with
   `/WORK`, `/ENCODE` and `/COMPACT`.

A modern replacement program can be simpler:

* Use HTTPS in place of FTP. One HTTP request gets one file; there is no
  data port and no NAT problem.
* Compare a hash (for example SHA-256) in place of the file time. The file
  time changes when the user copies the game.
* Keep the format of `update.inf`, so that the game starts the updater at
  the same intervals.
* Write the files next to the program, not into the registry or
  `%APPDATA%` (the program does not use them).
* Do not close the game window with `WM_CLOSE`. Start the updater before
  the game, or let the launcher do the update.

## Known problems of the retail program

See `docs/RETAIL_BUGS.md` (the section `UPDATE.EXE`).

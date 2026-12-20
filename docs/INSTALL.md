# Installing and playing

This guide is for players. It tells how to install the game from a
release archive and how to start it. To build the game from source, read
[`BUILDING.md`](BUILDING.md).

## What to download

Each release has these archives, named for its version (for example
`v0.1.0-alpha`):

| Archive | What it is |
|---|---|
| `dfsrc-<version>.tar.gz` | **Use this one.** The game, built from source, with the fixes and features of the modern build (`MODERN.md`). |
| `dfsrc-debug-<version>.tar.gz` | The same build, with debug information. Use it to report a crash. |

The [nightly](../../../releases/tag/nightly) release is the latest
`master`, built again each time that a change is merged and the builds
pass. Its archives have the name of the commit:
`dfsrc-nightly-<commit>.tar.gz` and `dfsrc-debug-nightly-<commit>.tar.gz`
(the first seven digits of the hash). A nightly has no tests other than
the builds. When you report a bug, tell the commit of your nightly.

The legacy builds (the game as it was in 2003, with its bugs and its disc
check) are for archives only. They are not in the releases. Each CI run
keeps their archives as artifacts for some time. Or build them
(`BUILDING.md`).

**The archives do not contain the data of the game.** Each archive has
install scripts. These copy the data from your own copy of the game into
the directory of the archive, and check each file that they write. The
archive contains only the programs built from source and the open-source
libraries (`LICENSE_NOTES.md`). The programs are the game (`dfbhd.exe`),
the LAN client (`dfbhdlc.exe`), the mission editor (`dfbhdmed.exe`), the
in-game browser (`IBrowse.dll`, `IBGL.dll`, `CMPRSSH1.DLL`), `pack.exe`,
and the mod tools in `modtools/` (`TrnGen.exe`, `TextTool.exe`,
`nlascexp.dle`, `pack.exe`, the object editor `df4oed.exe`). The
install scripts do not copy the retail files of these names.

## What you need

* **Your copy of the game**: *Delta Force: Black Hawk Down* (USA) and its
  expansion *Team Sabre* (USA). The game of this project is the two of
  them together. The scripts take one or more of these sources:

  * **The two discs**, in a drive or mounted (for example a mounted disc
    image).
  * **Images of the two discs**: `.iso`, `.bin` (with or without its
    `.cue`), `.img` or `.mdf`. The redump dumps are:
    * `Delta Force - Black Hawk Down (USA) (v1.5.0.5)`
    * `Delta Force - Black Hawk Down - Team Sabre (USA) (v1.5.0.5)`

    The redump archives are `.7z` files: unpack them first.
  * **An installed game directory**: the directory of *Black Hawk Down*
    with *Team Sabre* installed in it, from the US discs and with the
    1.5.0.5 patches. The scripts copy its files by name. An installed game
    does not have the three movies (they stay on the disc). Give the disc
    of *Black Hawk Down* too, to get them. The modern build plays without
    them.

  The scripts identify a disc by its file system, and check each file
  that they write: its size and its SHA-256 must be those of the US
  release. Other releases are not supported. The digital release on Steam
  (app 32670, no longer sold) was not examined: try its directory as an
  installed game. If the scripts tell that some files are different, you
  can use `--accept-different`. Then the scripts copy the different files,
  but the game can fail.

* **On Windows**: nothing more. The game is a 32-bit Windows program.
* **On Linux**: Wine with 32-bit support, or Proton. The install script
  needs `perl` (most distributions install it).
* **On a Mac**: CrossOver, or another Wine for macOS (for example
  Whisky or Kegworks), to run the game. The install script uses the Perl
  of macOS.
* **About 1.4 GB of disk space.**

The game writes its settings and its saved games into its own directory,
not into the registry and not into your user profile. To move or back up
the game, move or copy the directory.

## Windows

1. Unpack the archive (for example with 7-Zip) into a new, empty folder.
2. Drop the two disc images onto `windows-install.bat`. Or put the images
   into the folder of the game and double-click `windows-install.bat`.
   Without images, the script looks in each CD or DVD drive (also each
   mounted disc image): put the discs in the drives, or double-click the
   `.iso` files to mount them, then double-click `windows-install.bat`.
   You can also drop the folder of an installed game onto it.
3. Start `dfbhd.exe`.

## Linux

1. Unpack the archive:

   ```sh
   tar xzf dfsrc-v0.1.0-alpha.tar.gz      # the version that you downloaded
   cd dfsrc-v0.1.0-alpha
   ```

2. Copy the data of the game from your discs or disc images:

   ```sh
   ./linux-install.sh /path/to/bhd.cue /path/to/teamsabre.cue
   ```

   A source can also be a directory: a mounted disc, a directory with the
   disc images, or an installed game. Without sources, the script looks in
   the game directory and in the mounted discs (`/media`, `/run/media`,
   `/mnt`). `./linux-install.sh --help` tells all of it. You can run the
   script again: it keeps the files that are correct.

3. Play:

   ```sh
   ./linux-run.sh
   ```

   The script uses the Wine prefix `~/.wine-dfbhd` (`WINEPREFIX` sets a
   different one) and makes it the first time. `./linux-run.sh --help`
   tells more.

### Steam Deck and Proton

Add `dfbhd.exe` to Steam as a non-Steam game. In its properties, select
"Force the use of a specific Steam Play compatibility tool" and a Proton
version. Do step 2 above first, in Desktop Mode.

## Mac (CrossOver, Whisky)

1. Unpack the archive (double-click it in Finder).
2. Mount the two disc images (double-click each `.iso`), or put the disc
   images into the folder of the game. Double-click
   `mac-install.command`. It looks in the folder of the game and in each
   mounted disc in `/Volumes`.

   If macOS does not open the script ("cannot be opened because it is from
   an unidentified developer"), open Terminal and type:

   ```sh
   cd /path/to/the/game
   xattr -d com.apple.quarantine mac-install.command
   ./mac-install.command
   ```

   You can also give the sources in Terminal, as on Linux:
   `./mac-install.command /path/to/bhd.iso /path/to/teamsabre.iso`.
3. In CrossOver, make a bottle (Windows 10, 32-bit if you can select it)
   and use "Run Command" to start `dfbhd.exe` in the folder of the game.
   In Whisky, make a bottle and use "Run..." on `dfbhd.exe`.

## To upgrade

**Each release is the full game, not a patch.** To upgrade, unpack the
new archive and copy the files of its directory into the directory of the
installed game. Replace the files that are there. On Linux:

```sh
tar xzf dfsrc-v0.2.0-alpha.tar.gz --strip-components=1 -C /path/to/the/game
```

Use the same build (modern, or modern debug). Do not run the install
script again: the data from your discs stays, and so do your settings and
saved games. Then check the directory (below).

## To check an installed game

`SHA256SUMS` in the game directory gives the SHA-256 of each file of the
archive and of each file that the install scripts write. On Linux or a
Mac:

```sh
sha256sum -c SHA256SUMS          # macOS: shasum -a 256 -c SHA256SUMS
```

The movies (`dfbhd/*.bik`) are missing if you did not give the disc.
`./linux-install.sh --check` (or `windows-install.bat --check`) checks
only the files from your copy of the game.

## The legacy builds

A legacy build is the retail game, with its disc check. It needs the disc
of *Black Hawk Down* in a drive, and the letter of that drive in the file
`assets.cd` in the game directory (for example `D:`), as the retail setup
writes it. Without the disc, Single Player and Multiplayer stay grey in the
main menu. The modern build has no disc check: it reads the movies from
`dfbhd/` in the game directory.

## Problems

Report problems in the issues of the repository. Tell the release (or the
commit of the nightly) and your system (Windows, or the version of Wine or
Proton). With the debug build, attach `dfsrc.log` from the game directory.

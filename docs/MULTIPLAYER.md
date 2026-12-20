# Multiplayer

This file tells how the multiplayer game of `dfbhd.exe` works, what the
community uses today, and what the modern build adds. The facts come from
our source; each item gives the file and the retail address.

## Summary

* All network play uses one UDP socket of the network library
  (`netsock.cpp`, `connect.cpp`, `socket.cpp`, 0x5baaf0..0x5c1c1f). The
  game does not use DirectPlay for TCP/IP play. TCP is not used.
* The menu gives two session types ("Play On", `mp_service` in
  `dfv.cfg`): 1 "NovaWorld" and 2 "LAN IP". `initmp` (0x4dd010) clamps
  `mp_service` to 1..2. The code for the types 3 (IPX, DirectPlay), 4
  (an Internet address), 5 (a modem) and 6 (a serial cable) is in the
  game, but the menu cannot select them.
* "LAN IP" finds the games with a broadcast. It needs no server.
* "NovaWorld" used three services of NovaLogic: the gate
  (`novaworld.net`, UDP port 7597), the lobby (web pages that the in-game
  browser `IBrowse.dll` shows) and the post address for the reports of
  the servers. These services stopped. Thus "NovaWorld" does not work
  with the retail game without a community replacement.

## The ports

| Port | Use |
|--:|---|
| 17479 (0x4447) | the game port of a server (`NetOpenDriver` 0x4a5350; `mp_gameport` or `mp_ServerGamePort` in `dfv.cfg` changes it). When the port is in use, the server tries the port + 0x1000, + 0x2000, ... (`socket_Open` 0x5bfd10) |
| 0x8000..0xffff | the port of a client: a random port (`socket_Open`), or `mp_ClientGamePort` |
| 7597 | the NovaWorld gate (`g_NwPort`, `novaworld.cpp`) |

## The datagrams of the network library

Each datagram has a header and then the message (`socket.cpp`):

* The header of 4 bytes (`socket_Send` 0x5bff30): the CRC-32 of the
  message (polynomial 0x04c11db7, the high bit first, start value
  0xffffffff, no final complement). When the message has 32 bytes or
  more, the CRC is in the low bit of each of the first 32 bytes of the
  message, and the header holds the 32 low bits that these bytes had.
* The header of 12 bytes (`socket_SendPacket` 0x5c0040): 0, the CRC as
  above, a byte "compressed", the size of the header (12), two bytes.
  The server compresses the messages of the game with `CMPRSSH1.DLL`
  (`compress_Init` 0x5c05e0).
* The receiver (`socket_Receive` 0x5c0200) reads a first word that is
  not 0 as the header of 4 bytes, else the byte 9 as the size of the
  header. It also refuses the addresses of `banned.txt`.

Each message starts with a type (16 bits) and a size (16 bits)
(`netlib.h`):

| Type | From | To | What |
|--:|---|---|---|
| 0x1010 | client | server | search request: the GUID of the game, the version 0x10004 |
| 0x1011 | server | client | search reply: the session description (0x100 bytes: the name, the players, the flags) |
| 0x1012 | either | either | ping |
| 0x1020 | client | server | join request: the GUID, a session id, the password |
| 0x1021 | server | client | join reply: accepted (1) or refused (2, with a reason: 1 the password, 2 the GUID, 3 full or closed) |
| 0x1030, 0x1031 | client, server | | create a player, and the reply |
| 0x1032, 0x1033 | client, server | | destroy a player, and the reply |
| 0x1040, 0x1041 | either | | disconnect |
| 0x1050..0x1053 | library | game | a player joined, a player left, the server stopped, the server is silent |
| 0x1071 | lobby | server | echo request: an address, a port and the echo key |
| 0x1072 | server | the address of 0x1071 | echo reply |
| 0x1080 | either | either | the messages of the game (`clientmsg.cpp`, `server.cpp`) |
| 0x40 | client | master | the address of the server that the client wants to join, and the key of the lobby (`connect_SendHeartbeat` 0x5c15a0) |

## LAN IP (session type 2)

1. The host opens the socket on the game port (`NetOpenDriver` with the
   address "255.255.255.255") and starts the session (`StartHost`
   0x4e8720). The flags of the session have 0x100 ("LAN IP").
2. The client opens a socket on a random port. "Search"
   (`searchgames` 0x4de340) starts the search thread
   (`connect_EnumThread` 0x5c17b0). The name "255.255.255.255" has no
   address, thus the library uses the "direct" mode: it broadcasts the
   search request to the game port and to the 15 ports after it, 0x1000
   apart. It sends the request again each 2 seconds.
3. Each server answers with its session description. The list
   "Games Found" shows the sessions with the flag 0x100
   (`pumpmpgamesearch` 0x4de530).
4. "Join Game" sends the join request to the address and the port of the
   reply (`connect_Thread` 0x5c0c20), then the request to create the
   player, then the join message of the game (`ClientJoin` 0x425c50).
   The server checks the version, the passwords, the code of the name,
   and `banned.txt` (`ServerJoinMsg` 0x4993f0).

The search thread can also send the search request to a list of more
addresses (`g_NetHosts`, 0xece410). No retail code fills this list.

## NovaWorld (session type 1)

### The host

1. `StartHost` calls `NwGateLogin` (0x485640). It sends the text
   `g_NwKey` ("bhd:cus6spike"; `gt.ssc` can give another key) to the gate
   `g_NwServer`:`g_NwPort` (novaworld.net:7597) on a socket of its own
   (`gateapi.c`). With *Team Sabre*, `gt.ssc` gives the key
   "tsab:cus6flower". The text is coded with the key "GATEAPI" (`gate_Encode`
   0x5ba750: a key, a reversal, a ramp, a 16-bit generator with the
   multiplier 0x4b05731) and has the header of 4 bytes. It sends the text
   each 2 seconds and waits 20 seconds for the reply.
2. The reply is a text of lines `VAR <name> <value>`: `POSTIPADDRESS`
   and `POSTIPPORT` (where to send the reports), `CUS` and `PVT` (the
   key of the lobby: PVT when the game has a password), and
   `METIPADDRESS`, `METIPPORT`, `METLABEL` (a second address for the
   statistics). `g_NwGate` (0x9ddb10, 0x194 bytes) keeps them.
3. The server sends its report (`ServerReport` 0x4ad230) from the game
   socket to the post address. The report is one line of text: the lobby
   key, then pairs `<Name> = <value>` (a space in a value becomes "+"):
   `ServerName`, `GameType`, `MissionName`, `Region`, `Players`,
   `MaxPlayers`, `MI1`..`MI3`, `Dedicated`, `Locked`, `Skins`,
   `TimeLeft`, `Password`, `Tracers`, `Mod`, `Country`, `Msg`,
   `Port = -1`, `AllowPing`, `Age`, `TimeOfDay`, `AppID`, `PCIDKey`,
   `GameServerBaffleKey`, `Stat`, `LevelRange`, `BBMode`, `GCC`, `GV`,
   `Version` and the names of the players (`p=`). The server sends it at
   the start and then each 0x744 frames. When the server stops, it sends
   `<key> Port = -1 DELETE` four times.
4. The server also sends scrambled status blocks ("METPROTOCOL 1",
   `PlayerStatusReport` 0x4985a0, `ServerStatusReport` 0x498a80) to the
   MET address.
5. The server answers the echo request (0x1071) of the lobby when the key
   is `GameServerBaffleKey` (`netsock_Echo` 0x5bea60). The echo reply
   goes to the address and the port in the request. Thus the lobby can
   make the server send a datagram to a client, which opens the NAT of
   the server for that client.

### The client

1. "Join Game" opens the in-game browser (`initibrowse` 0x4e21f0). It
   decodes `startup.htm` with the key of `CC.BIN` into `lstartup.htm` and
   opens it. That page goes to the lobby of novaworld.net.
2. The lobby is a web site. To join a game, the lobby opens a page whose
   title has `NK=`, `CK=`, `NI=`, `NP=` and `BK=` (`browse_ParseLogin`
   0x4e1e50). NK is the address and the port of the server and CK the
   join key (`AppID`), both coded with a fixed key text. NI, NP and BK are
   the address, the port and the key of a master.
3. The client opens its socket, sends the message 0x40 to NI:NP, and
   sends the search request to the address of NK only (`ClientOpenDriver`
   0x425ae0, `mnupost.cpp`). It joins the first session that answers.
   The server refuses a join key that is not its `AppID` (-4,
   "incorrect key").
4. The lobby also gives cookies to the game (`CHAR`, `NW*`, `PUB*`): the
   name of the player and the statistics data (`ApplyGameOptions`).

### Other facts

* `_devnova.txt` in the game directory sets the gate to
  65.211.238.229:7597 (a NovaLogic test server; `GameStart`).
* `_nstmout.txt` (the time-out of the connections), `_nsinv.txt` (the
  server does not answer the search), `_nsnoj.txt` (the server refuses
  each join) and `LOSEPCKT.NFO` (a packet loss for tests) change the
  library (`netsock.cpp`).
* The server always gives a slot to the address 65.211.238.x with the
  port 0xdead (`netsock_HandleJoin` 0x5befe0), when the server is full.
* A dedicated server is the option "Server Type" of the host screen
  (`dedicated` in `dfv.cfg`). It is not a command-line mode.

## What the community uses

These facts come from public forum posts (2023 to 2025). We did not
examine the tools.

* NovaLogic's NovaWorld services are not available. The GOG release
  shows the message that the official lobbies are not available.
* The NovaHQ community (novahq.net) runs a replacement lobby. The GOG
  releases include an "alternate startup" from NovaHQ that gives the
  choice of the lobby. Players say "DFBHD Alternate Startup" from NovaHQ
  also repairs the server browser.
* Players use "pingers" (for example the DF:BHD Pinger, and a version of
  TIO, tiocoop.com) to find servers and to join a server by its IP
  address. Some say that the old pinger does not work now.
* Some players host private servers and give their IP address. The
  server needs a port forward of its game port (UDP).
* OpenSpy replaces the GameSpy services. NovaLogic games did not use
  GameSpy. Thus OpenSpy does not help this game.

## The modern build

### The fixes

* `ServerJoinMsg` (0x4993f0, `server.cpp`): retail compares the code of
  the name only when `g_9e0644` (the names are coded) is set. Our source
  compared a code that was not set, and each join failed with -7
  ("incorrect team password"). This is a fix of our source, thus both
  builds have it.
* `g_NwGate` is one structure, as in retail. `g_StatusLobby`,
  `g_StatusPort`, `g_StatusLabel` and `g_StatusAddr` are its fields
  (`nwgate.h`, in all builds). Before, the reports of a NovaWorld server went to the
  address 0.
* The server does not keep a slot for 65.211.238.x:0xdead.

### network.cfg

The modern build reads `network.cfg` in the game directory
(`netcfg.cpp`). When the file is not there, the game writes one with
comments. The game does not change the file.

```
master = <host>[:<port>]      # the master server, port 7597 by default
host = <host>[:<port>]        # a server to search (direct IP), port 17479 by default
novaworld = <host>[:<port>]   # the NovaWorld gate (default: the master)
lobby = <name>                # the lobby key in the reports (default dfbhd)
```

### Direct IP

Each `host` line is a server. Each search for "LAN IP" games also sends
the search request to these servers. Their games are in the list "Games
Found", with the games of the LAN.

### The master server

`tools/dfmaster.py` is a master server (Python 3, no other packages). It
uses one UDP port (7597 by default):

* It is a NovaWorld gate. The reply gives the master as the post address.
  Thus a server of the session type "NovaWorld" (also the retail game,
  when the name novaworld.net goes to the master) reports to it.
* It keeps the reports of the servers (the address and the port of the
  game socket, the name, the game type, the mission, the players). It
  removes a server after 600 seconds without a report, and at once at
  `DELETE`.
* It answers the list request (0x10f0) of the modern client with the list
  (0x10f1: a count, then for each server the address, the port and 2
  bytes of 0). Both messages have the header of 4 bytes.
* For each server of the list, it sends the echo request (0x1071) of
  that server with the address and the port of the client. The server
  then sends the echo reply to the client. This helps a server behind a
  NAT that is not symmetric.
* `tools/dfmaster.py --query <host>[:<port>]` shows the servers of a
  master.

With `master` in `network.cfg`, the modern build does these steps:

* A server of the session type "LAN IP" sends its report to the master
  (`ServerReport`), with the lobby key of `lobby`. It also answers the
  echo request of the master.
* The search for "LAN IP" games asks the master for its list each 2
  seconds, and sends the search request to each server of the list.

### To play on the Internet

1. Run the master on a computer that has a public address:
   `python3 tools/dfmaster.py`. Open the UDP port 7597.
2. Each player and each server puts `master = <the address of the
   master>` in `network.cfg`.
3. The server hosts with the session type "LAN IP". Open (forward) its
   game port, UDP 17479, if it is behind a NAT.
4. The players select "LAN IP", then "Search". The games of the master
   are in the list.

### Tests

`build/run-mp.sh` runs two instances, each in its own container, on one
docker network. One hosts a game, the other searches and joins
(`out/mp/a` and `out/mp/b` keep the screenshots). With `MP_MASTER=1` it
also runs `tools/dfmaster.py` in a third container. See the header of
the script.

The results (modern build, December 2026):

| Test | Result |
|---|---|
| "LAN IP": the host on port 17479, the client searches with the broadcast | the client finds "Untitled", joins, and both show "Number of players: 2" |
| `master`: the host on port 17480 (the broadcast does not find it), the master in a third container | the master gets the report and gives the list; the client finds the game, joins and plays |
| `host = inst-a:17480`, no master | the client finds the game, joins and plays |
| "NovaWorld" host with `master` (the master is the gate) | the gate gets the key "tsab:cus6flower"; the server sends its report to the master and plays |

### What is not done

* The NovaWorld lobby (the web pages and the `NK=` login of the in-game
  browser). The menu "NovaWorld" still opens the in-game browser on
  novaworld.net. Use "LAN IP" with a master.
* A screen to type an address in the game. Use `host` in `network.cfg`.
* The statistics (the MET address, the cookies `NW*` and `PUB*`).
* A server behind a symmetric NAT, or two players behind one NAT on the
  Internet, need a port forward.

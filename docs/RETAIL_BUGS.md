# Retail bugs

This file records the bugs of the retail binaries that the decompilation
finds. The legacy build keeps each bug, because it must be the retail
code. The modern build of the game fixes the bugs of the game. The bugs of
the tools are fixed later, when the tools are implemented again.

Each entry gives the binary, the function (by our name, and its retail
address where it helps), and what is wrong.

## The game

### `dfbhd.exe`

Sources: `src/dfbhd/`.

* `FlyHeli` (0x438150), the flight of the player's helicopter: when the
  helicopter is on the ground and its roll or pitch is too large, the new
  speed x is calculated from the speed y (`vel.x = abs(vel.y * 120) >> 7`),
  then the speed y from that new speed x. The speed x of the helicopter is
  thus lost.
  Fixed in the modern build (`helicopter.cpp`): the new speed x is
  calculated from the speed x.
* `FlyHeli` (0x438150): for the gun sound of a helicopter that is not the
  player's (or in the external view), the code tests the sound +0x24c of
  the object definition but plays the sound +0x248. `UpdateHeli`
  (0x433300) tests and plays +0x24c.
  Fixed in the modern build (`helicopter.cpp`): the code plays the sound
  +0x24c, as `UpdateHeli` does.

* `ScriptCompile` (0x496f00): after the error "Unknown '%s'" (a word
  that is not a condition or a command), the code goes to the end of an
  argument (0x49722e) and sets the code pointer to `j + 4` (`ebx` holds
  the index of the command search there, not the code pointer). The
  next argument is then written to a bad address. This occurs only when
  no error was found before in the script. Our source goes to the next
  word.
  Fixed in all builds: our source goes to the next word (the function is
  not identical to retail).
* `FarpMenuKey` (0x448130): the key of the FARP option 1 (0x152) tests
  the setting of option 2 (`g_817450[2]`), not that of option 1. The
  select key (0x14e) plays the sound `FARP_INCDEC` two times when an
  option changes.
  Fixed in the modern build (`farp.cpp`): the key of option 1 tests the
  setting of option 1. Kept: the second play of the sound of the select
  key. The two plays start at the same time, thus the only effect is a
  louder sound, and the fix changes eight cases of the function.
* `ParsePlane` (0x449900) compares the key with "tether_dist" two times
  (one of the two names is probably a different word in the original).
  Kept: the second name of the original is not known.
* `DefaultAction` (0x401100) starts the control-register fade of the
  action with the weapon pointer as the start value (`StartFade(action,
  (int)weapon)`). With a weapon the fade thus starts at the clamp value
  0xffff, not at 0.
  Fixed in the modern build (`action.cpp`): the fade starts at 0.
* `BombUpdate` ("ibom", 0x4023b0) sets the delay of a destroyed bomb to
  0x1000000 and then to 0x20 (a missing `return`). The bomb is thus
  updated one time more.
  Fixed in the modern build (`objtype.cpp`): the function returns after it
  sets the delay 0x1000000.
* `CraneUpdate` ("cran", 0x404217): the "scrane2" search reads
  `o->model->name` without a check of `o->model`. The "scrane" search
  (0x4041b6) has the check.
  Fixed in the modern build (`objtype.cpp`): the search tests `o->model`.
* `TowerUpdate` ("towr"): it reads `def->sound` (0x404b96) before it
  checks `def`. When the world does not run (0x404a85), it writes
  `damage[part]` without the check of `part` against `numparts` that the
  other branch has.
  Fixed in the modern build (`objtype.cpp`): `def` is tested first, and
  the branch of the world that does not run tests `part` against
  `numparts` and the size of `damage`.
* `SlgtThink` (0x405b60) and `PrnhThink` (0x4060f1) calculate
  `FixedMul(range, info->chance)` and do not use the result: they compare
  the raw range with `Random()`, thus `chance` has no effect.
  Kept: this has no effect. `FindTarget` (0x405620) and `FindTargetLow`
  (0x405850) already multiply the score that they give in `range` by
  `info->chance`. A second multiplication would square the factor.
* `PrnhThink` (0x4060e4): when the random test fails after a target was
  found, the target stays set; `timer` and `firedelay` still change.
  Kept: the intended behaviour is not clear, and the change is in the
  behaviour of the AI objects.
* `SetTeamOrder` (0x40658e) stores the order before it checks the range
  0..3: an order out of range is stored, with no message.
  Fixed in the modern build (`objtype.cpp`): an order that is not 0..3 is
  not stored.
* `EnvSoundUpdate` ("envs", 0x403830) plays `def->sound` without a check
  for 0.
  Fixed in the modern build (`objtype.cpp`): a sound of 0 is not played.
* `GetTeamNodes` (0x407540) accepts the team 256 (`team > 256` is the
  test). The table has 256 entries, thus team 256 gives the address after
  the table (the node array `g_AINodes`).
  Fixed in the modern build (`ainode.cpp`): the test is `team >= 256`.
* `LoadAINodes` (0x407570), the old formats ("NAI0" and the format with no
  magic): when the temporary buffer is not available, the function does
  not read the nodes but continues. The size test for the node variables
  then uses the node count of the file, thus it reads the start of the
  node records as the count of the variables.
  Fixed in the modern build (`ainode.cpp`): the load stops when the buffer
  is not available. Also, the count of the node variables is limited to
  the 256 variables of `g_NodeVars` (retail reads the count of the file
  into the array without a limit), and the count of the links of a node of
  the first format is limited to the 10 links of `AINODE`.
* `FindNodePath` (0x408620), the A* search: the estimate f of a node
  adds the cost g two times (`NodeCost` adds g to an estimate that
  already has it), and the distance to the goal is from the current
  node, not from the next node. The search thus is not a correct A*: the
  path that it finds is not always the shortest.
  Kept: the search finds a path, and the missions were tuned with the
  paths that it finds. The fix changes where the AI soldiers go.
* `CoverCost` (0x4090a0) uses the index of the search record as the
  index of an AI node (`g_AINodes.data[rec]`). The node that the move
  comes from is `g_Search.records.data[rec].node`.
  Fixed in the modern build (`aipath.cpp`): the node is the node of the
  record. The index of a record can be after the end of the nodes, thus
  retail can read after the array.
* `AddLinkCost` (0x4094d0) sets the cost of a new entry to 0 only when
  the bucket grows. Else the new entry adds to the cost of the entry
  that `DecayLinkCosts` (0x4095b0) removed from that position before.
  Fixed in the modern build (`aipath.cpp`): each new entry starts at 0.
* `_AITaskFollow::Update` (0x40a671): before it goes to the second
  target, it tests the node of the first target against 0, not against
  "no node" (0xffff) as the first test (0x40a5b3) does.
  Fixed in the modern build (`aitask.cpp`): the test is the test of the
  first target.
* `NewAutoAttackRoom` (0x40c430) and `CreateTask` (0x40d530) do not test
  the result of `new`: with no memory they call a virtual function of a
  null pointer.
  Fixed in the modern build (`aitask.cpp`): a task of 0 is not used.
* `UpdateTeam` (0x40d2f0) uses the node of the leader with no test
  against "no node" (0xffff) and the node count.
  Fixed in the modern build (`aitask.cpp`): the function returns for "no
  node" and for a node after the count.
* `LoadAmmoDefs` (0x40f2e0): with more than 256 "ammo" records it
  allocates 256 definitions, but `g_NumAmmoDefs` keeps the count of the
  file. The `memset` and the parse then write after the end of the
  allocation.
  Fixed in the modern build (`ammodef.cpp`): `g_NumAmmoDefs` gets the
  count of the allocation.
* `que_Free` (0x5c1960), the message queues of the network library: it
  sets the lock of the queue and releases it only when the queue has
  entries. After a second `que_Free` (or one of a queue that was not
  initialised), the lock stays set, and the next `que_Add` or `que_Get`
  of that queue waits for ever.
  Fixed in the modern build (`que.cpp`): the lock is released also for a
  queue without entries.
* `netsock_GetPlayerAddrPort` (0x5be840), the socket layer of the
  network library: it checks `addr` for 0 but not `port`. With a player
  that has no connection, it writes 0 to `*port` also when `port` is 0.
  Fixed in the modern build (`netsock.cpp`): `port` can be 0.
* `connect_HandleCreateReply` (0x5c0d30): it sets the result of the
  creation of the player before it checks the key of the answer. An
  answer with a wrong key thus also ends the wait of
  `netsock_JoinPlayer`, with the result of that answer.
  Fixed in the modern build (`connect.cpp`): an answer of success with a
  wrong key is ignored. An answer of failure ends the wait, as in retail,
  because it can have no key.
* `inet_GetPlayerName` (0x5bd360), the socket driver of the network
  library: it copies the name of the player (up to 0x80 bytes) with
  `strcpy` into `g_InetName` (0xecdf88), which has 0x40 bytes. A name of
  64 characters or more writes into `g_NetSock` (0xecdfc8), the state of
  the socket layer.
  Fixed in the modern build (`inet.cpp`): the copy is limited to the 0x40
  bytes of `g_InetName`.
* `dplay_FindError` (0x5bbbb0), the DirectPlay driver of the network
  library: it reads the table of the DPERR names (`g_DPlayErrors`,
  0x65dd08, 59 entries) up to an entry without a name, but the table has
  no such end entry. For an error that is not in the table, it reads past
  the table (into the driver table and the strings after it) until it
  finds a zero dword at a name position.
  Fixed in the modern build (`dplay.cpp`): the table has an end entry with
  no name.
* `sprite_Add` (0x577a00), the sprites of the menus: it looks for the
  window of the sprite only when the name of the window is "NULL"
  (`!_stricmp(wnd, "NULL")`). A sprite with a real window is thus never
  added to the primitives of that window, and `sprite_DrawAll` and
  `sprite_AnimateAll` of the window do not see it.
  Kept: the fix makes sprites show in the menus that retail never showed
  (the menus were not made with them). Also the list of the window and the
  list of the sprites would both free the same sprite (`prim_Destroy`
  frees the data of each entry).
* `elem_Add` (0x577590), the elements of the menus: it gives `Print`
  (0x5382e0) as the destroy function of the element. `prim_Destroy` thus
  prints the name of each element as a format string before it frees it.
  Fixed in the modern build (`elements.c`): the element has no destroy
  function.
* `FreeAnimObj` (`animmap.c`, 0x4148e0) does not test the map file that it finds for the anim object of the object: when the object has no anim object, or one that is in no map file, it reads the list of the map file at the address 0x444 and the game stops.
  Fixed in the modern build (`animmap.c`): the function returns when there
  is no anim object or no map file.
* `LoadAnimSeq` (`animmap.c`, 0x413630) returns a variable that has no value when the name of the animation file is empty. In practice the variable is in the stack slot of the name, thus the caller gets the name as an animation and later reads its data at +0x40.
  Fixed in the modern build (`animmap.c`): the function returns 0. (Its
  only caller does not give an empty name.)
* `LoadAnimMap` (`animmap.c`, 0x413260) does not test the map file that it finds for the new anim object after the parse: if the parse made no map file, it copies the name to the address 0.
  Fixed in the modern build (`animmap.c`): the name is copied only when
  there is a map file.
* `MsgObject` (`dcb.cpp`, 0x41b950): the object is `g_Objects[id]`, and
  the handler counts it in `g_NumObjectsB` (0x70dddc) with its index in
  `g_ObjectsB` (`g_Objects + 256`). It divides the distance as an
  unsigned value: for an id below 256 the index is very large, and
  `g_NumObjectsB` gets that value.
  Fixed in the modern build (`dcb.cpp`): an object before `g_ObjectsB`
  does not change `g_NumObjectsB`. Also the id, the goal and the carrier
  come from the network: an id that is not in the three lists of objects
  makes the client ignore the message, and a goal or a carrier that is not
  in the lists becomes 0 (retail writes the object at any address). The
  name of the object is limited to its 0x18 bytes at OBJECT+0xc8.
* `MsgSoldier` (`clientutil.cpp`, 0x41ccd0): it counts an object with
  the id 255..1454 in `g_NumObjectsB` as the index `id - 255`, and one
  with the id 1455..2654 in `g_NumObjects2` as `id - 1455`. The lists
  start at 256 and 1456 (`AllocObjects` 0x416e10), thus both counts are
  one too large, and the id 255 counts as an object of `g_ObjectsB`.
  Fixed in the modern build (`clientutil.cpp`): the lists start at 256 and
  1456. Also, as in `MsgObject`, the ids of the message are checked, and
  the name is limited to 0x18 bytes.
* `MsgArty` (`clientmsg.cpp`, 0x420a00): the object id of the message
  is a signed `short`, and the handler compares it with 0xffff
  (`cmp ecx,0xffff` after `movsx`). The test is never true: an id of -1
  gives `&g_Objects[-1]`, not "no object", as the shooter of the round.
  Fixed in the modern build (`clientmsg.cpp`): an id that is not in the
  three lists of objects (also -1) gives no object.
* `BuildShot` (`clientmsg.cpp`, 0x423190): the key of the shot is set
  only when the object has a weapon key (`obj+0x10c` is not -1). Else
  the message gets the value that is on the stack.
  Fixed in the modern build (`clientmsg.cpp`): without a weapon key, the
  key is 0 (a key is never 0). The message has the same size and the same
  fields; a retail client does not use the key of a shot without a weapon
  key.
* `ReplaceText` (`clientmsg.cpp`, 0x4238d0): when it moves the end of the
  text for a longer or a shorter value, it copies one byte more than the
  rest of the text and its 0. It reads and writes one byte after the end
  of the text.
  Fixed in the modern build (`clientmsg.cpp`): `ReplaceText` makes the
  text again in a buffer, and cuts it at the 0x100 bytes of `g_ExpandBuf`.
  Retail also has no limit: the names of the players come from the
  network, and a long text wrote after `g_ExpandBuf`. `ExpandAB` and
  `ExpandNames` copy the text with the same limit.
* `PlayBells` (`client.cpp`, 0x426020): after it removes a bell code (7
  and two hexadecimal digits), it goes on at the old place of the next
  letter, three letters too far. It does not see a bell code in the
  three letters after a removed one, and when fewer than three letters
  follow, it reads the old tail after the new end of the text.
  Fixed in the modern build (`client.cpp`): the search goes on at the
  letter after the removed code.
* `AddPowerup` (0x48c5b0, `powerup.cpp`) tests `count <= g_NumPowerups`:
  the parse of one definition more than the first pass counted writes the
  record after the end of the table "PowerUp Defs".
  Fixed in the modern build (`powerup.cpp`): the test is `<`.
* `DrawWeapon` ("ewpn", 0x48cd90, `effects.cpp`) multiplies the matrix of
  the turret with a local matrix that it does not set (`0x55d780`).
  Fixed in the modern build (`effects.cpp`): the turn of the gun is
  multiplied with the matrix of the object (`g_DrawMatrices[0]`), as the
  parts of the soldiers are (`bms.cpp`).
* `HexValue` (0x4c6090) calls `strlen(s)` before it checks `s` for 0: a
  null string crashes.
  Fixed in the modern build (`tokfile.cpp`).
* `ParseTextFile` (0x4c63f0) writes 0 at `strchr(buffer, '\n')` without a
  check: a last line without an end of line, or a line longer than 1023
  characters, writes to address 0.
  Fixed in the modern build (`tokfile.cpp`): the end of line is removed
  only when there is one.
* `QueueRadio` (0x4be3f0) moves the queue with `i <= count`: it reads one
  entry past the last one (the array has 9 entries for at most 8
  messages, thus it stays in the array).
  Fixed in the modern build (`dbf.cpp`): the test is `i < count`.
* `PrecacheWeaponSounds` (`weapon.cpp`, 0x4cac40): when an action of a
  weapon has an end sound set, it loads `soundset` again, not
  `soundsetend`.
  Fixed in the modern build (`weapon.cpp`).
* `SetupWeaponDefs` (`weapon.cpp`, 0x4ccb40) clears the user point of an
  action (`point`, `fppoint`) before it checks the action pointer for 0.
  `FinishWeaponDef` fills all nine actions, thus the pointer is not 0.
  Fixed in the modern build (`weapon.cpp`): an action of 0 is skipped
  before the store.
* `SetAmmo` (`weapon.cpp`, 0x4cd7e0): for the class 1 (`CLASS_MANA`, the short at
  OBJECT+0xe4) it clamps the value to the maximum, but it stores the value that is not
  clamped.
  Fixed in the modern build (`weapon.cpp`): the clamped value is stored.

* `sys_CreateWindow` (`sysmgr.c`, 0x568df0) writes the title of the
  window ("%s %s", the title and the version) only when both are set.
  Without them, `CreateWindowEx` gets an uninitialised stack buffer as the
  title.
  Fixed in the modern build (`sysmgr.c`): the title is always made, with a
  limit of the buffer size.
* `sys_DumpStack` (`sysmgr.c`, 0x569060) makes the name of the map file
  from the command line: it cuts it at the first "." (`strstr`). A
  directory name with a "." gives a wrong name.
  Fixed in the modern build (`sysmgr.c`): the name comes from
  `GetModuleFileName`, and it is cut at the last "." after the last "\".
  The copy has a limit.
* `sys_DumpException` (`sysmgr.c`, 0x5694c0) writes "an invalid
  dispostion" (a spelling error) for `EXCEPTION_INVALID_DISPOSITION`.
  Fixed in the modern build (`sysmgr.c`).

* `mouse_AddHandler` (`input.c`, 0x567660): when `fmem_Realloc` fails,
  it keeps the old array and still writes the new handler after its end.
  Fixed in the modern build (`input.c`): the function returns when the
  allocation fails.
* `cfg_ParseText` (`config.c`, 0x565b20) allocates `valueStrSize` bytes
  for the value strings ("data strings"), but it clears `numValues` bytes
  of them. A file with more values than bytes of value strings (for
  example many numbers and few words) writes zeros after the end of the
  block.
  Fixed in the modern build (`config.c`): it clears `valueStrSize` bytes.
* `CfgGetFirst` (`config.c`, 0x5671f0) compares the first character of
  the key name with `==` before it calls `_stricmp`: the search for a key
  of a text file is case-insensitive only after the first character.
  Fixed in the modern build (`config.c`): the search uses only `_stricmp`.
* `pff_Load` (`pff.c`, 0x56c970) sets the error flag of the archive after
  it frees the archive (when the file does not open), and `pff_Free`
  (0x56caf0) clears it after the free. It also reads the header with the
  size that the file gives, into a header of 0x14 bytes.
  Fixed in the modern build (`pff.c`): there are no writes to the freed
  archive. The header is read with at most its 0x14 bytes, and each entry
  with at most its 0x24 bytes (the rest is skipped). An archive with a bad
  count or entry size, or one for which the memory is not available, is
  not loaded. Also `pff_Find` (0x56cb70) copies the name into a buffer of
  32 bytes without a limit; the modern build does not find a name that is
  too long.
* `fmem_Stats` (`fastmem.c`, 0x563b40) starts at the first block of the
  heap by address (`first`), but it goes to the next block with the link
  of the used or free list (`next`), not with the link by address
  (`anext`, `memmap.c`). Thus it counts the wrong blocks, and the "wasted"
  bytes between two blocks of a list are not the gaps of the heap.
  Kept: `HEAP::first` is the head of the used list (`memmap.c`), not the
  first block by address. The function thus counts the used blocks and
  their bytes correctly. Only the "wasted" value is not the gaps of the
  heap, and no code makes a decision with it. A walk with `anext` also
  counts the free blocks: `StartMission` (0x4b9460) then finds too little
  free memory and stops the load ("Mission is too large"). A run of the
  modern build showed this.
* `screen_Parse` (`screen.c`, 0x56fe70) reads the default button of a
  GROUP from the key "GROUP_DEFAULT_BUTTON", but it skips the key
  "GROUP_DEF_BUTTON" as a companion key. Thus each "GROUP_DEFAULT_BUTTON"
  pair also becomes an item of type 0 of the screen.
  Fixed in the modern build (`screen.c`): the function also skips
  "GROUP_DEFAULT_BUTTON".
* `screen_Close` (`screen.c`, 0x570720) calls `cursor_Clear` (0x5774c0)
  with the name of the cursor, but `cursor_Clear` has no parameter.
  Kept: the argument has no effect (the caller removes it from the stack).
* `button_SetGroup` (`button.c`, 0x5724e0) selects the default button
  of a group by its name and then calls the CALLBACK of that button
  without a test for 0. A default button without a callback thus makes
  a call to address 0.
  Fixed in the modern build (`button.c`): the callback is tested for 0.

* `gate_Open` (`gateapi.c`, 0x5b9870) stops its search for a free local
  port with `if (!++localport >= 0xffff)`. The left side is 0 or 1, thus
  the test is always false: when no port is free, the function does not
  stop (it tries the ports again and again).
  Fixed in the modern build (`gateapi.c`): the test is `++localport >=
  0xffff`.
* `gate_Open` (`gateapi.c`, 0x5b9870): `gate_Init` returns 0 also when
  `WSAStartup` fails, thus the test `gate_Init() < 0` never stops the
  request. Then `gate_SockOpen` returns 0 (Winsock not started), and the
  port search above does not stop.
  Fixed in the modern build (`gateapi.c`): `gate_Init` returns -1 when the
  start of Winsock fails.
* `Ghw_DrawPrimitive` (`glib.cpp`, 0x5aa0d0), GLib2: when the vertex
  buffer does not lock, the function draws from the memory of the caller.
  For a primitive type that it does not know (a point list), it returns a
  value that it did not set. When the buffer locks, the same type draws
  nothing and the function returns 0.
  Fixed in the modern build (`glib.cpp`): an unknown type returns 0. Kept:
  the draw from the memory of the caller when the lock fails. It is a
  correct fallback.
* `Ghw_DrawRect` (`glib.cpp`, 0x5aa550), GLib2: when the vertex buffer
  does not lock, the function writes the four vertices to a static array
  and draws nothing.
  Fixed in the modern build (`glib.cpp`): the function draws the rectangle
  from the static array.
* `GImage::DrawFrame` (`gimage.cpp`, 0x5ac5b0) and `GImage::DrawScaled`
  (0x5ac820), GLib2: to find the row of tiles that holds the frame, the
  loop adds the height of the next row of tiles, not the height of the
  row that it steps over. When the rows have different heights (the last
  row is smaller), a frame in the last row is drawn from the wrong part
  of the texture.
  Fixed in the modern build (`gimage.cpp`): the loop adds the height of
  the row that it steps over. A frame at the exact start of a row is also
  found in that row (retail: `<` in the test).
* `GMaterial::SetTextures` (`gpermute.cpp`, 0x5b27e0), GLib2: the
  messages of the texture overrides 1, 2 and 3 ("Override 1 - %8x") show
  the texture of stage 0, not the texture of the override. The messages
  go only to a buffer, thus the bug has no effect that a user sees.
  Fixed in the modern build (`gpermute.cpp`).
* `GTarget_New` and `GTarget_NewDepth` (`gtarget.cpp`, 0x5b5850,
  0x5b58e0), GLib2: when `new` fails, the functions call `Create` on a
  NULL target. The game then stops with an access violation instead of
  getting NULL.
  Fixed in the modern build (`gtarget.cpp`): the target is tested before
  the call.
* `GHW::GetCaps` (`gdevice.cpp`, 0x5b13e0), GLib2: the test of the
  adapter is `adapter > m_NumAdapters`, not `>=`. For the adapter number
  that is equal to the count, `GetDeviceCaps` fails and the function gives
  the default capabilities (256x256 textures) with the result 0.
  Fixed in the modern build (`gdevice.cpp`): the test is `>=`.
* `GHW::ValidateDisplayMode` (`gdevice.cpp`, 0x5b1180), GLib2: the
  function writes "ValidateDisplayMode: ..." into its line buffer, but it
  does not send the line to the log. The next line overwrites it.
  Fixed in the modern build (`gdevice.cpp`): the line goes to the log.
* `GHW::Init` (`gdevice.cpp`, 0x5b0050), GLib2: the test of the adapter
  is `adapter > m_NumAdapters`, not `>=` (as in `GHW::GetCaps`). For the
  adapter number that is equal to the count, `GetDeviceCaps` fails and the
  function tries to make a device on an adapter that does not exist.
  Fixed in the modern build (`gdevice.cpp`): the test is `>=`.
* `GHW::Init` (`gdevice.cpp`, 0x5b0050), GLib2: for a full screen, the
  swap effect is set to `D3DSWAPEFFECT_FLIP` and then immediately to
  `D3DSWAPEFFECT_DISCARD`. The first value has no effect.
  Kept: the first value has no effect.
* `MakeAlphaPermutation` (`gpermute.cpp`, 0x5b3770), GLib2: a forced
  "DS" permutation uses the blend with the flag 0x80000 only when the
  blend of the entry has that flag. But the entry matches only a blend
  without the flag, thus the flag is always removed.
  Kept: the permutation is forced only for the workarounds of some old
  video cards, and the intended blend is not clear.

* `ParseOptions` (0x4d8c30, `menus.cpp`) sets the bit of 1600x1200 for
  the keys `hw3d_res1920x1440` and `hw3d_res2048x1536` of dfv.cfg (the
  compiler merged the three equal blocks). The two highest resolutions
  thus cannot be turned on from the file.
  Fixed in the modern build (`menus.cpp`): each key sets its own bit.
* `LoadPlayers` (0x4da560, `menus.cpp`) accepts a `player_index` of 5
  from dfv.cfg (the test is `> 5`), but there are only five players
  (0..4). The current player is then the memory after the players.
  Fixed in the modern build (`menus.cpp`): the test is `>= 5` (and below
  0).
* `CB_Resolution` (0x4e6c20, `keyremap.cpp`) goes from resolution 0 to
  resolution 11 when the player steps down. The table of the available
  resolutions (`g_ResAvail`, 0x95b858) has 11 entries (0..10). The game
  thus reads the word after the table.
  Fixed in the modern build (`keyremap.cpp`): the step goes to resolution
  10.
* `MSense_slider` (0x4e2730, `mnucursor.cpp`) compares the stored
  sensitivity with the position of the scroll bar, but it stores the
  position + 4. The test is thus nearly always true, and the text of the
  slider is written again at each call.
  Fixed in the modern build (`mnucursor.cpp`): the test compares the
  stored value with the position + 4.

* `AddIdKey` (0x4327a0, `netmsg.cpp`) puts a new key at the head of the
  list of its identifier, but it does not link the old head to it (the
  `next` of the new key stays 0). Only the last key of an identifier is
  thus found again; the others are lost from the list.
  Fixed in the modern build (`netmsg.cpp`): the new key is linked to the
  old head.
* `ReleaseFileReq` (0x432c50, `netmsg.cpp`) moves a request to the list
  of the requests that are done, but it takes the `prev` of the request
  from the tail of the pending list, not from the tail of the done list.
  Fixed in the modern build (`netmsg.cpp`): the `prev` is the tail of the
  list of the requests that are done.
* `MsgAskControl` (0x4310e0, `control.cpp`): when the server refuses a
  control, it sends the address of the message pointer (6 bytes of its
  stack) to the clients, not the message.
  Fixed in the modern build (`control.cpp`): the server sends the message.
  The message has the same size and the same fields; retail clients read
  it as before. Also the ids of the soldier and of the vehicle of the
  control messages (`MsgAskControl`, `MsgTakeControl`, `MsgLeaveControl`,
  `MsgAskLeave`, `MsgObjLinks`, `SendObjLinks`) come from the network
  without a check; the modern build ignores a message with an id that is
  not in the lists of objects.
* `FreeBay` (0x43ad90, `helicopter.cpp`) searches the bays two times
  with the same loop; the second search can find nothing new.
  Kept: the second search has no effect.
* `Scramble` (0x43b400, `helicopter.cpp`) uses a fixed seed when the key
  is NULL, but it then calls `strlen` on the key: a NULL key stops the
  game with an access violation.
  Fixed in the modern build (`helicopter.cpp`): a NULL key has the length
  0.

* `OpenBank` (0x560c40, `sndbank.c`): after it closes an open music bank,
  it clears `g_MusicOn`, not `g_BankOpen`. `CloseBank` clears
  `g_BankOpen` itself, thus there is no effect.
  Kept: there is no effect.
* `FixProgram` (0x5614c0, `sndbank.c`) moves its pointer to the next entry
  point of a script program only when the entry point is not 0. After an
  entry point of 0, it examines the same entry again: the entry points
  after it stay offsets, not pointers.
  Fixed in the modern build (`sndbank.c`): the pointer moves after each
  entry.
* The `&&` and `||` opcodes of the music scripts (`op_LogAnd` 0x561af0,
  `op_LogOr` 0x561b10, `sndbank.c`) make the two truth values and then do
  not use them: the result is the bitwise `and` or `or` of the operands.
  Fixed in the modern build (`sndbank.c`): the result is the and or the or
  of the two truth values (-1 or 0, as the compare opcodes give).
* The call opcode of the music scripts (`op_Call` 0x561d20, `sndbank.c`)
  writes the return address at the top of the call stack, but it moves
  the value stack (`ebp`), not the call stack (`edi`). The return opcode
  then reads the entry before it.
  Kept: the call stack starts at its base at each step of the script
  (`RunScript`), and a step can end in a called function. A correct call
  thus needs more changes in the script machine. The music of retail plays
  correctly with this behaviour.
* `PrecacheSoundSet` (0x563140, `sndtrig.c`) loads the current member of
  each layer once for each member of the layer; it does not load the
  other members.
  Fixed in the modern build (`sndtrig.c`): the function loads each member.
* The sound mixer (`mixer.asm`, the modern build: `mixc.c`):
  * `mix_5e50a3` (`snd_Unknown56bb30`) always returns 2. Its loop tests
    the flags of the `dec` of the loop counter, not the sound of the
    channel (`mov` does not set the flags). Only `SoundDone` uses the
    result, and nothing calls `SoundDone` (`wav_Data` installs no
    callback). Fixed in the modern build: `mixc_Count` (`mixc.c`) gives
    the number of channels that play the sound (the current sound, the
    loop sound or the queue), and `snd_Unknown56bb30` (`audiowav.c`)
    takes the sound as its argument. `make mixtest` checks it.
  * `reverb_Load` (0x56bbd0, `reverb.c`) tests the file with
    `file_Exists`, which finds only a file in the directory of the game,
    not a file in a PFF. The retail `reverb.def` is in `localres.pff`,
    thus the mixer never reads it. It uses the settings in its code: they
    have no send (the echo gets no input), thus the game has no echo.
    Fixed in the modern build: `reverb_Load` (`reverb.c`) tests the file
    with `file_ExistsEx`, which also looks in the PFF archives. The game
    thus has the echo of the 4 settings of the file.
  * The parse of `reverb.def` (0x60ed3f) puts the two gains of the
    third line of a setting ("amplitude of echo 1") on the second tap
    (the delay of the fourth line), and the gains of the fifth line on
    the first tap. The comments of the file give the opposite. Because
    the file is not read (above), this has no effect. Fixed in the modern
    build: `ReverbLoad` (`mixc.c`) puts the gains of the third line on
    the first tap. `make mixtest` checks the echo of an impulse.
  * `mix_Mono` (0x605353) gives the first channel of the stereo IMA ADPCM
    blocks to the mixer channel 2 (pan 0xc0, right), and the second
    channel to the mixer channel 1 (pan 0x40, left). `mix_Stereo` gives
    the first channel (left) to the left. All the retail music banks are
    8-bit stereo (`mix_Stereo`), thus this has no effect. Fixed in the
    modern build: `mixc_Mono` (`mixc.c`) gives the first channel to the
    left. `make mixtest` checks it.
  * `mix_Load` (0x60561f), a 16-bit wave file: the 4 guard samples after
    the end are the samples 0, 1, 0, 1 (it copies the first dword two
    times), not 0, 1, 2, 3. A read of the guard occurs only in the mean
    of the last output sample of a sound. Fixed in the modern build:
    `mixc_Load` (`mixc.c`) copies the samples 0..3. `make mixtest`
    checks it.
  * `mix_Load`, an IMA ADPCM file: when there is no memory for the
    decoded sound, it frees the file and returns 0. `wav_Load` (0x56b980)
    then frees the file again. Fixed in the modern build: `mixc_Load`
    (`mixc.c`) does not free the file; `wav_Load` frees it. `make
    mixtest` checks it.
* `TrimString` (0x543de0, `tiles.cpp`, the particle definition files)
  starts its loop of the trailing blanks at `end() - 1`. For an empty
  text (a value of only blanks) this is the address before NULL, and the
  game reads it: an access violation.
  Fixed in the modern build (`tiles.cpp`): the trailing blanks and tabs
  are removed with a test for an empty text.
* `ResolveTable` (0x54fa30, `particle.cpp`) clears the table pointer of
  the reference before it tests the reference for NULL. A reference
  without a name is also resolved (the result is 1), with no table.
  Fixed in the modern build (`particle.cpp`): the reference is tested
  first.
* `_PtlParticleDef::Save` (0x5521b0, `particle.cpp`) writes the flags
  (` invert`, ` reverse`) of `emit_rate_func` from the flags of the
  `scale_func` table (`+0xee4`), not from those of the `emit_rate_func`
  table (`+0xe74`). A saved particle definition can thus have the wrong
  flags on `emit_rate_func`. For each part (`g<n>_`) it writes the
  five `_func` lines when the table of the definition itself has a name
  (`this+0xea4`, `+0xcf0`, `+0xd38`, `+0xd80`, `+0xdc8`), not when the
  table of the part has one. Thus it can write a line with an empty
  name, or not write a table that the part has.
  Fixed in the modern build (`particle.cpp`): the flags of
  `emit_rate_func` come from its table (`+0xe74`), and the five `_func`
  lines of a part are written when the table of the part has a name.
* `PtlTexture::Place` (0x556c80, `particle.cpp`), the packer of the
  particle texture atlas, keeps the lowest free height of all the columns
  that it examined, and does not reset it for each start column. After one
  column that is too high, no later start column fits. A texture can thus
  go to a new atlas when there is space in the current one.
  Kept: the textures still fit, and the atlas of retail is the reference
  for the look of the particles.
* `ParseWeapon` (0x4cb040, `weapon.cpp`), the keys `pos` and `tpos` of
  weapon.def: the three angles (yaw, pitch, roll) all come from the token
  5. The tokens 6 and 7 are not used, although the parser requires 7
  tokens. The three angles of the weapon are thus always the same.
  Fixed in the modern build (`weapon.cpp`): the angles are the tokens 4, 5
  and 6. weapon.def gives some angles as 352 or 359.75; an angle over 180
  becomes the negative angle (352 is -8), so that the value fits in the
  conversion.
* `_PtlEmitterA::Move` (0x559740, `ptlfiles.cpp`), the slide of a particle
  on the world (the flag 0x4000 of the definition): it calculates the
  velocity along the surface (`w + n * k`) and does not keep the result.
  It only multiplies the old velocity by the bounce factor. The particle
  thus keeps its direction into the surface.
  Fixed in the modern build (`ptlfiles.cpp`): the slide removes the part
  of the velocity into the surface (in the two functions that have this
  code).
* `BlastObject` (0x492f70, `glass.cpp`), an object that is not a
  soldier: after the loop over the parts it makes the inverse matrix of
  the object, adds its translation to the position of the blast and
  calculates the three dot products with the rows of the matrix (the
  position of the blast in the space of the object). It does not keep
  the results (harmless: lost work).
  Kept: lost work without an effect.
* `_PtlEmitter::Vf28` (0x554960, `particle.cpp`) and the two draw
  functions of `ptlfiles.cpp` interpolate the size table of a particle in
  the wrong direction: the fraction `t` of the age multiplies the current
  entry and `1 - t` the next entry.
  Fixed in the modern build (`ptldraw.h`, `particle.cpp`): t goes from the
  entry to the next entry.
* `TerrainSight` (0x53fcd0, `polytrnmp.cpp`), the line of sight over the
  terrain, gives the y of the point where the line stops as
  `-0x10000 - y` of the walk, not `0x10000 - y` (the inverse of the start
  `0x10000 - a->y`). The point is 2.0 units wrong in y, and the sign of the
  walk is not removed.
  Fixed in the modern build (`polytrnmp.cpp`): the y is `0x10000 - fy -
  by`.
* `FileFind::Find` (0x5435f0, `tiles.cpp`), the reader of the TGA files
  of the particles, turns the rows upside down with the height as the
  length of a row. Only a square texture is turned correctly; for other
  sizes the rows are mixed or the read goes past the pixels.
  Fixed in the modern build (`tiles.cpp`): the buffer has zeroed slack
  after the data, and the flip uses the width of the picture.
* `PolytrnLine` (0x541b70, `polytrnmp.cpp`), the line `match` of a
  foliage of the terrain settings, keeps up to 7 values in a field of 4
  bytes. The values 5 to 7 overwrite the first characters of the name of
  the `stampdown_file`.
  Fixed in the modern build (`polytrnmp.cpp`): the line keeps at most the
  4 values of `match`.
* `DrawMap` (0x540f30, `polytrnmp.cpp`) changes the texture coordinates
  of the clipped vertices to the quarter of the colour map after it draws
  them. The change has no effect.
  Kept: the change has no effect.
* `DrawTerrainTiles` (0x53b6b0, `polytrn2.cpp`) sorts the far tiles by the
  float at +0x14 of `DRAWTILE`, but `QUADNODE::Draw` (0x53a530) never
  writes that field. The sort does nothing.
  Kept: the sort has no effect, and an order by distance changes the order
  of the draw of the far tiles.
* `LoadTerrainTextures` (0x53d580, `polytrn2.cpp`), the shaded colour map
  of 256x256: each output texel reads the depth at the column offset
  0..3 of the first row of its 4x4 block, not the depth of each row.
  Fixed in the modern build (`polytrn2.cpp`): each texel of the 4x4 block
  reads its own depth.

* `UpdateMarks` (0x51e030, P10) counts down the time of only the first
  256 of the 512 marks of the map (`ClearMarks` clears all 512).
  Kept: `AddMark` puts the marks with the flag 0x10 in the second half.
  These marks probably stay until a message with the flag 0x20 removes
  them; a count down would remove them after 0xf8 frames.
* `ImpactMark` (0x5283d0, P10) reads `obj->def->flags` before it checks
  `obj->def` for 0.
  Fixed in the modern build (`scorch.cpp`): `obj->def` is tested first.
* `GetScoreTab` (0x51de20, P10) gives both of its results from the same
  entry of the table at 0xd0c6a0.
  Kept: the second table is not known.
* `DrawZoneMeter` (0x51dc70, P10) finds the largest percent of the zones
  that hold the player, but its text shows the percent of the last zone
  that it tested (`pct`, not `best`).
  Fixed in the modern build (`scores.cpp`): the text shows the largest
  percent.
* `GetLodTile` (0x538770, P10) clamps the level to `n` (`if (l > n - 1)
  l = n`), one after the last level of the tile.
  Fixed in the modern build (`rstream3.cpp`): the level is clamped to `n -
  1`.
* `EndCondText` (0x51b3f0, P10) gives a condition of the end of the game
  of an unknown kind (not 0..8) to `sprintf` as its format: the pointer to
  the condition, not a text.
  Fixed in the modern build (`scores.cpp`): an unknown kind gives "!??
  <value>".
* `AddHudTarget` (0x50af40, P9) puts a new target at the index
  count + 1, but it searches only the indices 0 .. count - 1. Thus it
  does not find a target that it added, and it adds the target again at
  each call. The entry 0 is never used, and the 64th target goes after
  the end of the array (to 0xbeaf48).
  Fixed in the modern build (`hudmisc.cpp`): the target goes at the index
  count, and only when the count is below 64.
* `CActor::CActor` (0x4f03f0, P9 `cinema.cpp`) puts the actor into the
  list of the scene, which is sorted by time, before the constructor of
  the derived class sets the time (`CTextFade` 0x4f2440, `CTeletype`
  0x4f2010, and the inline constructors of `CImageFade` and
  `CLetterbox`): it sorts by a time that has no value yet.
  Fixed in the modern build (`cinema.cpp`): `UpdateActors` sorts the list
  by time (a stable sort) before each frame. This also fixes
  `CCameraMove`.
* `CCineText::Load` (0x4f2110, P9) makes a font and, when
  `couri20b.fnt` is missing, makes a second one in its place: the first
  is lost.
  Fixed in the modern build (`cinema.cpp`): the first font is used. Also a
  font index of a script after the 16 fonts of `g_CinemaFonts` is ignored.
* `ClearCtrlRegs` (0x4f37c0, P9 `lod.cpp`) steps through the names of
  the control registers 0x21 bytes at a time (they are 0x20 bytes apart)
  and stops at the first name that is not empty. The first name is
  "LOD_FRAC", thus it clears no register.
  Kept: the function runs before each draw of the hulls (`DrawHulls`). The
  intended clear of all the registers would also clear the registers that
  other code keeps from frame to frame (for example the gauges of the
  helicopter, `g_CtrlRegs[38..45]`).
* `HullUpdate` (0x4f3fb0, P9 `hull.cpp`) gets the height of the ground
  at (x, x), not at (x, y): a part that a blast throws away bounces and
  stops at the wrong height.
  Fixed in the modern build (`hull.cpp`).
* `SaveImage` (0x4ec4a0, P9 `dxt.cpp`) puts the three planes of a line w
  bytes apart, but the coder reads 3 * bpl bytes (bpl is w + 1 when w is
  odd). For an odd width each plane gets one byte of the next plane.
  Fixed in the modern build (`dxt.cpp`): the planes are bpl bytes apart.
  Also the buffer of retail has 0x1000 bytes: a picture that is wider than
  1365 pixels wrote after its end. The buffer now has the size of the
  line, and the file is closed on each error.
* `UpdateHudHits` (0x50a9d0, P9 `hudmisc.cpp`): for a hit of the kind
  0xff it marks the sectors from the index of the hit to 11, and it uses
  the counter of the loop over the 128 hits for this. Thus it marks no
  sector when the index of the hit is 12 or more, and the loop then skips
  the hits up to index 12.
  Fixed in the modern build (`hudmisc.cpp`): the hit of the kind 0xff
  marks the twelve sectors with a counter of its own.
* `CCameraMove::CCameraMove` (0x4f15f0, P9 `cinema.cpp`) has the same
  bug as the constructors above: the camera move is sorted before its
  time is set.
  Fixed in the modern build (`cinema.cpp`): see `CActor::CActor`.
* `CinemaToken` (0x4ed9d0, P9 `cinema.cpp`), the parser of the cut scene
  scripts: `BEGIN MOVEOBJECT` sets the type 12, but `END` makes no actor
  for this type and returns 1. Thus the parse of the script stops at the
  first `MOVEOBJECT` block. Also `END` does not clear the `FLAGS` of the
  block (0xb5ba84): the flags of a text fade go to all the text fades
  after it.
  Fixed in the modern build (`cinema.cpp`): `END` of a `MOVEOBJECT` block
  makes no actor, and the parse continues. `END` clears the `FLAGS`.
* `LoadMfdTexture` (0x50ae90, P9 `hudmisc.cpp`): when the sides of
  MFD1.PCX are not powers of 2, it keeps the texture without a material,
  does not free the picture and does not set `g_FileSource` (0xf65694)
  back.
  Fixed in the modern build (`hudmisc.cpp`): the picture is freed and the
  file source is set back.
* `SelectLoadout` (0x45f350, P4 `loadout.cpp`) sets the text and the
  description buffers only for the weapon classes 0, 1 and 2. For a
  weapon of class 3 (`weapon_class grenade`) it copies the texts to
  pointers that have no value (the index of the weapon).
  Fixed in the modern build (`loadout.cpp`): another class copies no
  texts.
* `LoadoutButtonName` (0x45f570, P4) uses an index that has no value
  when the tag of the button is not 'P', 'S' or 'A'.
  Fixed in the modern build (`loadout.cpp`): another tag changes nothing.
* `KeyCommands` (0x463570, P4 `overlay.cpp`): for a released key, the
  command search uses the index of the key where it must use the index of
  the command. It reads the flag 0x200 (the shift modifier) of the command
  at the index of the key, and it sends the held time of the key at the
  index of the command.
  Fixed in the modern build (`overlay.cpp`): the flags come from the
  command, and the held time from the key.
* `ChatFilter` (0x463f50, P4 `overlay.cpp`) moves the history of the
  chat down with `h[j] = h[j + 1]` for j up to 15, thus it reads one
  entry (0x44 bytes) after the end of the history. The last entry is
  then written again, so nothing is lost.
  Fixed in the modern build (`overlay.cpp`): the loops stop at 15.
* `ErrorText` (0x469ce0, P4 `main.cpp`) uses a message pointer that
  has no value for an error code other than 1, 2 or 3.
  Fixed in the modern build (`main.cpp`): another code gives "Error".
* `CmdActive` (0x462830, P4) does not test for a command without a
  mouse button: it then tests bit 31 of the word before the mouse
  state (index -1).
  Fixed in the modern build (`overlay.cpp`): a command without a mouse
  button gives 0.
* `SetVideoMode` (0x46aa10, P4) centres the window and then clamps
  `left` and `right` to 0, not `left` and `top`: a window that is
  higher than the desktop can get a negative top.
* `DrawScopeRing` (0x52c470, `shaders.cpp`) makes the lens of the scope
  wider by (w / h) x 0.75: a circle only on a 4:3 screen. The 3D view
  keeps square pixels at each size, thus the lens is an ellipse on a
  5:4 or a wide screen. Its dark outer ring (1.5 times the radius) also
  does not reach the corners of a wide screen. The modern build draws a
  circle, and the ring goes to the corners (docs/MODERN.md, "The
  display").
  Not changed here: the modern build has its own `SetVideoMode` (the
  display work of the modern build).
* `AflrInit` ("aflr", 0x4cf140, P7 `projectile.cpp`) makes a random
  turn matrix for a flare of an aircraft (`AngleMatrix` 0x55fe00), but
  it does not use it: the flare leaves the aircraft always in the same
  direction (left or right in turn).
  Kept: the turn is small (at most 2 degrees), and the order of the two
  matrices that the developers intended is not known.
* `ForgetVehObject` (0x44d1a0, P3 `attach.cpp`): when an object is freed,
  a vehicle that aims at it calls `SetVehicleTarget(obj, 0)` with the
  freed object, not with itself. The vehicle thus keeps the freed object
  as its target.
  Fixed in the modern build (`attach.cpp`): the vehicle clears its own
  target. On the server this sends message 0x12, which the server also
  sends at each other change of a target.
* `ResolveActionAreas` (0x445a40, P3 `triggers.cpp`) writes the index of
  the area to the field +0x0c of the action and then writes `x1` of the
  area to the same field: the index is lost.
  Kept: `SideInRect` (0x43efa0) reads x1 at +0x0c. The index has no
  reader.
* `NewVehAI` (0x44b6a0, P3 `flares.cpp`) sets the field +0x318 of the AI
  of a plane (kinds 1 and 2) from the field +0xb4 of the definition and
  then at once from the field +0x94: the first value is never used.
  Kept: the field that the developers intended is not known.
* `WriteAmmoSection` (0x4710c0, P5 `mapfile.cpp`) saves the clips of the
  ammo slots for all 30 classes of ammunition, but a player has 10 ammo
  slots (`SVRPLAYER::slotammo`): the classes 10..29 get the 20 ints after
  the array (the class of the soldier, its CRC, ...). `ReadAmmoSection`
  (0x46f0d0) gives these values back to `SetSlotAmmo` for the 30 classes.
  Fixed in the modern build (`mapfile.cpp`): the classes 10..29 get the
  clips of the slot 0, and `ReadAmmoSection` and `ReadWeaponsSection` read
  no more than the size of their buffers. The format of the file does not
  change.
* `WriteBanned` (0x4a30d0, P6 `server.cpp`) opens `banned.txt` and writes
  the addresses, but it does not close the file.
  Fixed in the modern build (`server.cpp`).
* `ServerShutdown` (0x4a4530, P6 `srvgame.cpp`) writes each line of the
  server log to `_svrlog.txt` with `fprintf(f, line)`: the line is the
  format. A `%` in a line (for example in the name of a player) reads
  arguments that are not there. `ServerLogLine` (0x499080) writes the
  same lines with `fwrite`.
  Fixed in the modern build (`srvgame.cpp`): the line is written with
  `fputs`.
* `ServerPingTime` (0x49c2e0, P6 `server.cpp`) keeps the last pings of a player in an array of 10 entries, but its index goes from 0 to 10: the ping 10 is written over the index (`SVRPLAYER::pingindex`, the next field), thus the next index is the ping time plus 1.
  Fixed in the modern build (`server.cpp`): the index starts again at 0
  when it is 10 or more.

* `FallMove` (0x457ea0, P3 `explode.cpp`) starts the splash where a falling wreck enters the water at a local position that it never sets.
  Fixed in the modern build (`explode.cpp`): the splash is at the x and y
  of the wreck, at the level of the water.
* `GroundVehicleUpdate` (0x455050, `explode.cpp`), on a client: the
  engine sound has two volumes. When the second one (8 times the speed)
  is more than 0x10000, the code sets the FIRST volume to 0x10000 and
  does not limit the second one. Thus the first volume can be 0x10000
  (its own limit is 0xffff) and the second volume has no upper limit.
  Fixed in the modern build (`explode.cpp`): the limit goes to the second
  volume.
* `LoadDialogs` (0x4425a0, `missiondlg.cpp`) clears the new node of the
  list of dialogs and adds it to the list before it tests the allocation.
  When the allocation fails, the game writes to address 0.
  Fixed in the modern build (`missiondlg.cpp`).
* `RadioHeli` (0x443df0, `radiomsg.cpp`) sets the AI and the field +0x18c
  of the new helicopter before it tests that the helicopter was made.
  Fixed in the modern build (`radiomsg.cpp`).
* `ReadRoundsSection` (0x46ec20, `mapfile.cpp`) reads the definition of
  the owner of a saved round also when the record has no owner (number
  0), thus at address 0x24. It also does not free its buffer ("temp
  rounds") when the read of the section fails.
  Fixed in the modern build (`mapfile.cpp`): a round without an owner, or
  with an owner that is not in the lists of objects, does not read a
  definition. The buffer is freed when the read fails. The size of a
  record must be the size of `ROUNDSAVE`, and the count is limited to 512.
* `FlickerColorAt` (0x4fc170, `texcache.cpp`) does not set the alpha of
  the colour that it returns, and it sets nothing when the flicker has no
  kind (the high four bits of the kind are 0). The caller then uses the values that are
  on the stack.
  Fixed in the modern build (`texcache.cpp`): the alpha is 1. Without a
  kind the colour is white (1, 1, 1): the callers multiply the light by
  it, thus the light does not change.
* `WriteRoundsSection` (0x470ab0, `mapfile.cpp`) does not free its buffer
  ("temp rounds") when the write of the section fails.
  Fixed in the modern build (`mapfile.cpp`): the buffer is always freed.
  Also a round without an owner wrote the side of the object at address 0;
  it now writes 0.
* `TroopCommand` (0x489cc0, `player.cpp`), the command 220 (back from the
  grenades to the weapon that the player had): when the saved weapon has
  no definition, the code plays the "dry" sound and then reads the slot
  of that definition (`w->def->slot`) to select a weapon. It reads through
  a null pointer. A fix: select no weapon in that case.
  Fixed in the modern build (`player.cpp`): no weapon is selected in that
  case.
* `NwDecode` (0x485fa0, `novaworld.cpp`) uses the seed 0xcb4 when it has
  no key, but then calls `strlen` on the key (address 0).
  Fixed in the modern build (`novaworld.cpp`, `SubtractKey`): a NULL key
  has the length 0.
* `FireSpread` (0x48e9c0, `rounds.cpp`) turns each round by a random yaw
  in -spread..spread, but by a random pitch in 0..spread only: the rounds
  of a shotgun go up, never down.
  Kept: a change of the spread changes the game rules in multiplayer,
  against retail players.
* `FireCone` (0x48eb90, `rounds.cpp`) sets the flags of the ammunition in
  the shooter without a test of the shooter for 0 (its rounds test it).
  Fixed in the modern build (`rounds.cpp`).
* `hostgame_weapavail` (0x4dedb0, `mnumain.cpp`), the buttons of the weapons of the host: with "ALL" and a PARAM2 that is not "ALWAYS", "NEVER" or "ARMORY", the availability that it writes to all the weapons is not set (it is the stack slot of the button pointer). For one line, it tests the line number, not the found slot, for -1: a line that is not in the list writes to `g_Options.avail[-1]`.
  Fixed in the modern build (`mnumain.cpp`): an unknown PARAM2 changes
  nothing, and the test is on the found slot.
* `MissionHover` (0x4e0010, `mnusingle.cpp`): in state 0 it reads the name of the mission of the line without a test of the pointer, which is 0 when the line is after the last mission.
  Fixed in the modern build (`mnusingle.cpp`).
* `CSCORE::Build` (0x4c2550, `score.cpp`) writes the pairs of the score
  with `i <= count`: one pair more than the count that it writes before
  them. `CSCORE::Read` reads count pairs, thus the last pair is not read.
  Kept: the score is a network message. The extra pair has no effect,
  because the reader does not read it.
* `ObjectEffects` (0x46c230, `terrain.cpp`) tests `obj` for 0, but then
  reads `obj->flags` without the test.
  Kept: the game calls this object function always with an object. The
  first line of the function also reads the object before the test.
* `Unknown4e7400` (0x4e7400, `mnustats.cpp`), the texts of the statistics of the pilot: its loop clears the first text of the multiplayer statistics eleven times, not each of the eleven texts.
  Fixed in the modern build (`mnustats.cpp`). (The function then writes
  all eleven texts, thus there was no effect.)
* `CTextFade::Draw` (0x4f2620, P9 `cinema.cpp`): for a font index below 0 that is not -1, -2 or -3, the pointer to the font has no value (it is the stack slot of the width of the box).
  Fixed in the modern build (`cinema.cpp`): such a font draws nothing.
* `Unknown4f7120` (0x4f7120, P9 `grm.cpp`), the text in a box: it reads `font->sx` and `font->font` before it tests `font` for 0.
  Fixed in the modern build (`grm.cpp`): the font and its `GFont` are
  tested first.
* `Unknown4e1b90` (0x4e1b90, P8 `mnucursor.cpp`), the title of the page of the browser: for "UC=" it makes the command line of `update.exe` with `sprintf`, but nothing runs it.
  Kept: the update server of the game does not exist now, and a start of
  `update.exe` from the title of a web page is not safe.
* The radio queue of the player (`g_Radio`, 0x96c73c, `dbf.cpp`) holds
  8 sounds. The load of a mission (0x4bd620) clears 9 of them; the ninth
  is `g_FireReadyFrame` (0x96c764, `player.cpp`). The radio function
  (0x4be3f0) moves `sounds[i + 1]` to `sounds[i]` for `i <= count`, thus
  it also reads the ninth.
  Fixed in the modern build (`dbf.cpp`): the radio function moves the
  sounds with `i < count`. Kept: the clear of 9 entries at the load.
  `g_FireReadyFrame` is thus still set to 0 at the load, as in retail.
* `DrawMissionScore` (0x519600, `scores.cpp`) writes the last value of
  each line of the score of a mission (the points, the units, the save
  bonus) into its text buffer, but it does not draw the text. The next
  line overwrites it. Only the first value of each line shows.
  Kept: the place of the column for the value is not known, and a new
  column can overlap the design of the screen.
* `CModel::ReadOccluders` (0x514fb0, `gpm.cpp`) does not free its copy
  of the records of the occluders when the allocation of "GPM OccData"
  fails (a memory leak).
  Fixed in the modern build (`gpm.cpp`).
* `UpdateOceanWaves` (0x51e340, `ocean.cpp`) clamps the slope dy of the
  texture of the normals of the waves, but it writes the clamped value
  into dx. A dy outside 0..255 thus changes dx and is not clamped.
  Fixed in the modern build (`ocean.cpp`).

* `SoldierUpdate2` (0x477350, `bms.cpp`), the update of a soldier of the
  AI: five limits of the turn speed test the top limit with a value that
  has one zero more than the limit (for example `if (t > 0x1e000000) t =
  0x1e00000; else if (t < -0x1e00000) t = -0x1e00000;`; also 0xe00000
  and 0xc00000). A turn step between the limit and 16 times the limit is
  thus not limited: a soldier can turn to the right faster than to the
  left.
  Fixed in the modern build (`bms.cpp`, `LIMITBUG`): the same limit to the
  left and to the right. Only the server runs the AI.
* `PengFn4` (0x482a90, `bms.cpp`), the save and the load of a penguin:
  the save writes OBJECT+0x19c as one byte, but the load reads four
  bytes. The load thus reads three bytes after the record of the object.
  Fixed in the modern build (`bms.cpp`): the load reads one byte. The
  network messages do not change (they use the same save function).
* `ResetWeaponSway` (0x4892f0, `player.cpp`): with the object flag
  0x80000 it copies only 24 bytes (a `PLACE`) of the matrix at
  OBJECT+0x88 into the 64-byte matrix of the weapon. The other 40 bytes
  keep the values of the frame before.
  Fixed in the modern build (`player.cpp`): the function copies the full
  matrix.
* `RoundHitWater` (0x490d60, `glass.cpp`) reads the ammunition type of
  the round (OBJECT+0x16c) before it tests the round for 0.
  Fixed in the modern build (`glass.cpp`).
* `WriteTriggerSections` (0x470c70, `mapfile.cpp`) writes only the first
  half (0x400 bytes) of the three blocks of trigger bits of 0x800 bytes
  (0x7fbcc4, 0x80c8c8, 0x80e0d4). A loaded game loses the other half.
  Fixed in the modern build (`mapfile.cpp`): the three blocks are written
  in full. `ReadTriggerSections` reads the old half blocks and the new
  full blocks.
* `ReadSaveGame`, `ReadLightsSection`, `ReadTriggerSections`,
  `ReadAmmoSection`, `ReadWeaponsSection` and `ReadPlayerSection`
  (`mapfile.cpp`): each section of a saved game gives its size or its
  count, and the functions read that number of bytes into arrays of a
  fixed size without a check. A damaged or changed save file thus writes
  after the arrays.
  Fixed in the modern build (`mapfile.cpp`, `SAVEFITS`): a section that
  is larger than its array stops the load.
* `DrawOrg` (0x48deb0, `effects.cpp`): for a carried object whose
  definition has the flag 0x2000, the place of the carried model is not
  set: the position comes from the stack slot.
  Fixed in the modern build (`effects.cpp`): the place is the place of the
  object also with the flag 0x2000 (the intended place for this flag is
  not known; this gives a defined value).
* `Unknown4e39e0` (0x4e39e0, `keyremap.cpp`): for the mouse column of the
  remap list, the selection of a button comes from the line that the
  button showed before (it reads `unknown2ec` before it sets it), not
  from the new line.
  Fixed in the modern build (`keyremap.cpp`): the selection comes from the
  new line.

* `GRMMESH::ParseLine` (0x4f7be0, `eyes.cpp`): the lines "vertex", "tri"
  and "parm" compare the index with `>` against the count, not `>=`. Thus
  an index equal to the count writes one entry after the end of the array.
  The names of the vertices, the gestures and the parameters go to
  `sprintf` as the format: a `%` in a name reads arguments that are not
  there.
  Fixed in the modern build (`eyes.cpp`): the indices are tested against
  the count and the size of the arrays, and the names are copied with a
  limit (not as a format).
* `DrawHudRectBox` (0x507650, `hudmisc.cpp`): the ring of the twelve
  sectors has three bands, but the table of colours has values for two
  bands only. The third band reads two colours from the stack that are
  not set.
  Kept: in our source each band reads the entries 0..3 of its row of the
  table, and the code sets these entries for the three rows. We found no
  read of a value that is not set.

* `InitLightShaders` (0x50c2b0, `lights.cpp`) fills a cube of 32 x 32 x
  32 texels (128 KiB) on the stack that nothing uses. It also does not
  release the buffer of the code of its pixel shader (no
  `code->Release()`, which `InitPixelShaders` 0x5334c0 has).
  Fixed in the modern build (`lights.cpp`): the buffer of the code is
  tested and released. Kept: the fill of the cube (lost work without an
  effect).
* `DrawLightGlares` (0x50f760, `models.cpp`): the four cases of the
  jitter of the glares have no `break`. Each case falls into the next
  ones, thus only the frames of case 3 move the point (y - 0x200); the
  other cases give no move.
  Fixed in the modern build (`models.cpp`): each case has its `break`.
* `scorch.cpp`: the search of a kind of glass or scar in `g_GlassKinds`
  (0x64da08; `HitGlass` 0x527240, `AddScar` 0x527e10, `BreakGlass`
  0x529a00) stops at the kind -1, but the table ends with a kind 0. An
  unknown kind reads past the table into the data after it.
  Fixed in the modern build (`scorch.cpp`): the table has an entry -1
  after the entry 0. The kind 0 thus finds the same entry as in retail.
* `BreakGlass` (0x529a00, `scorch.cpp`) sets `g_ScarObject` to the object
  before it makes the scars, and sets it to 0 only on success. On each
  failure it calls `FreeObjectScars`, which returns at once for
  `g_ScarObject`: the scars that it made are not freed, and the next call
  of `FreeObjectScars` from the allocator does not free them either.
  Fixed in the modern build (`scorch.cpp`, `SCAR_FREE`): `g_ScarObject` is
  cleared before the scars are freed.
* `HitGlass` (0x527240) gets the size of the kind of the glass and does
  not use it.
  Kept: there is no effect, and the intended use of the size is not known.

* `SetPriorities` (0x4ae850, `serverstat.cpp`): the loop over the players
  in turn does not move to the next player after it marks one. It marks
  the same player again until its count is full. Thus only one player in
  turn gets the highest priority, not two to four.
  Fixed in the modern build (`serverstat.cpp`): the turn moves to the next
  player after a mark. This changes only which updates the server sends
  first.
* `ServerCheckGameOver` (0x4a2ba0, `server.cpp`): in the game type 3, at
  the end of the time, when the team 4 has the most time in the zone,
  the function gives the win to the team 1 (`ServerGameOver(1)`, 0x4a2e74).
  Fixed in the modern build (`server.cpp`): the team 4 wins.
* `button_UpdateAll` (0x572670, `button.c`): when the mouse button is down
  on the button of the text entry and the drag starts, the function sets
  the cursor and goes to the next index without the next primitive (the
  `continue` skips the step of the pointer). Thus it looks at the same
  button again, and the last primitive of the window is not looked at in
  that frame.
  Fixed in the modern build (`button.c`): the pointer steps before the
  `continue`.
* `ServerFireObject` (0x49af80, `server.cpp`): the message 0x1e gives the
  two values at +12 and +14 of the message two times, in the places of
  the values at +8 and +10 (`BuildObjectState`).
  Fixed in the modern build (`server.cpp`): the values at +8 and +10 go in
  their places. The message has the same format; retail clients get the
  values of the object that the server made.
* `ServerCheckMoves` (0x4a20a0, `server.cpp`): the jump check compares an
  `int` of the soldier (+0x74) with 0x7fffffff (`jle`): it is never
  greater, thus the check never kills or kicks a player (JUMP).
  Kept: a working check would kill or kick players that retail servers do
  not, and the limit is not known.

* `GameStart` (0x46a160, `main.cpp`): each of the three messages of
  `earlyerr.txt` (the errors before the texts of the game are loaded)
  opens the file and does not close it.
  Fixed in the modern build (`main.cpp`, `EarlyError`): the file is
  closed.

* `ParseMenuModel` (0x4d5ea0, `menuctrl.cpp`): the "CAMERA=" line of the
  description of a menu model adds one to the count of the
  "MOUSE_IN_CTRLREG=" registers (0x4d62fd). The next such register thus
  goes one slot further, and the count includes an empty register.
  Fixed in the modern build (`menuctrl.cpp`): the camera does not change
  the count. Also the three lists of registers (8 entries each) and the 16
  lights of a menu model now have limits.

* `DrawGameOverStats` (0x426670, `client.cpp`): the debug view of the
  statistics at the end of the game draws the line "# flags saved" two
  times (for the player and for the team). The value after it (+0x68 and
  +0xac of the record) is not drawn.
  Kept: a debug view only, and the names of the other values are not
  known.
* `hostgame_options` (0x4dd1b0, `mnumain.cpp`): when the host changes the
  count of the friendly kills, the text of that value shows the time
  limit (`time_limit`), not the count. The full update (the other states)
  shows the correct value.
  Fixed in the modern build (`mnumain.cpp`).
* `DrawAIHeli` (0x434830, `airweapons.cpp`): the local that selects two
  Stingers for each bay is set only when the weapon of the AI is
  `AI_STINGER`. For another weapon the value is not set (retail keeps the
  local in the stack slot of the first parameter, the model, which is not
  1). Thus the bays usually show no weapons, but the result depends on the
  stack.
  Fixed in the modern build (`airweapons.cpp`): for another weapon the
  bays are empty.

* `BlendBones` (0x417450, `bone.cpp`): when the time of a channel is
  after its last key, the key pointer is NULL and the game reads the
  rotation at address 0 and 0x10. For the points of the bones (flag 2), the
  second frame of a point is always `numbones` of the first animation
  after the first frame, also for the second animation. When both
  animations have points, the blend reads the second point `numbones`
  points after the local variable (stack data), not the local variable.
  Fixed in the modern build (`bone.cpp`, `SafeBoneKey`): after the last
  key the bone keeps the end of the last key. The second frame of a point
  of the second animation is `numbones` of that animation later, and the
  blend of two points uses the two points.

* `ParseItemDef` (0x464350, `itemdefs.cpp`): the function keeps the
  address of the definitions (`g_ObjDefs`) when it starts. When "begin"
  makes the array larger, `fmem_Realloc` can move it, but the name of
  the new definition is copied into the old array (freed memory). The
  new definition thus has no name.
  Fixed in the modern build (`itemdefs.cpp`): after "begin" the function
  uses the new address. When the allocation fails, it keeps the old array.
* `ParseItemDef` (0x464350), "addeweap": when the four names are used,
  the function writes the fifth name at `+0x27c` (over the first
  identifiers) and its identifier at `+0x28c`. It does not check the end
  of the table ("soundloop" and "deathfx" do).
  Fixed in the modern build (`itemdefs.cpp`): the copy of a name is
  limited to its 11 bytes. (In our source the loop of the names stops at
  four, `k < 4`; the copy of the name with `strcpy` had no limit.)

* `ParseAmmoDef` (0x40f860, `ammodef.cpp`): with the "debug" level of
  messages, the message "loaded" at the "end" of a definition gives the
  name of the definition after the pointer to the definition is set to 0
  (the address 0xa0). `sprintf` then reads that address.
  Fixed in the modern build (`ammodef.cpp`): the message comes before the
  clear.

* `CModel::Load` (0x510e10): it writes the kind of the model to `+0x70`
  of each object before it checks the pointer of the object. A model
  with an object that did not load writes through a null pointer.
  Fixed in the modern build (`gpm.cpp`). Also a model with more than the 4
  objects of `objs` is not loaded (retail writes after the array).
* `DrawMPBriefing` (0x51b5b0): the explanations of the penalties (pages
  2 and 3) give the key itself as the default text, without the `!` of
  the other defaults (`STROVER_STATVAR%02ld`, `STROVER_STATVAREXP%02ld`).
  A missing key thus shows its name.
  Kept: only a missing text shows this, and the files of the game have the
  texts.
* `SaveStatsFile` (0x51d380): it does not check the result of `fopen`;
  when the file cannot be opened, `fprintf` gets a null `FILE *`. It
  also stops at `Stats998.txt`: the loop tests `<= 999`, the check after
  it `>= 999`.
  Fixed in the modern build (`scores.cpp`): the result of `fopen` is
  tested, and `Stats999.txt` is used too.

* `LoadBoxImage` (0x4ea6e0, `boxes.cpp`): before it loads the textures
  of a box image again, the function releases the texture of the tile
  only when the frame texture is set (it tests `tex[0]` two times), and it
  does not clear the released pointers. The function does not release the
  centre and monogram textures and their materials. Each load of the same
  image thus loses device objects.
  Fixed in the modern build (`boxes.cpp`): the function releases all the
  textures and the materials of the old image, and clears their pointers.

* `ParseSky` (0x4f4690, `sky.cpp`): the tests of the values of
  "timeofday" are the wrong way (`if (_stricmp(v, "dawn")) t = 1; else if
  (_stricmp(v, "day")) t = 2; ...`). Each value other than "dawn" gives 1
  (dawn), and "dawn" gives 2 (day). The values 3 and 4 are never set.
  Fixed in the modern build (`sky.cpp`). Only the report of the server
  shows this value.

* `Unknown500050` (0x500050, `mdtcache.cpp`): a skinned part that is a
  list of triangles is drawn with its vertex count, a strip with the
  count plus one (the other draws of the file use the count plus one for
  both).
  Kept: the correct count is not clear.

* `MsgCanned` (0x41d6d0, `clientmsg.cpp`): the canned message 19 (a
  flag is captured) selects the sounds of the team of the player with
  the wrong names. In the game type 7 it plays `FLAG_WIN_T` (not
  `FLAG_DO_T`) with `FLAG_VXDO_T`. In the game types other than 7 and 8
  it plays `FLAG_DO_T`, but the other two sides play no sound there.
  Kept: the sounds that the developers intended are not certain.

* `GameInit` (0x468f10, `main.cpp`), the inlined `EarlyError`: the
  buffer of a line of `earlyerr.txt` is 0x200 bytes, but `fgets` reads at
  most 0x400 bytes into it (the frame of `GameInit` has room for 0x200
  bytes only). A line of more than 511 characters writes over the help
  text and the second `WIN32_FIND_DATA` of `GameInit`.
  Fixed in the modern build (`main.cpp`, `EarlyError`): `fgets` reads at
  most the size of the buffer, the text has a default value, and the copy
  has a limit.

* `LoadTeams` (0x40ee50, `aiteam.cpp`) is declared to return an
  `unsigned int`, but it has no return statement: it returns what is in
  eax (the quotient of the size, `g_NumObjects` or the last task). Its
  only caller (`mapfile.cpp`) does not use the value (harmless).
  Kept: no caller uses the value.
* `ScriptRun` (0x497f90, `script.cpp`) calls an operation with the
  number of arguments that its code word gives (0 to 6). For a larger
  number it calls nothing, and uses a result variable that has no value:
  the value of the last operation, or for the first operation the pointer
  to the code. The script compiler does not write such a word (harmless).
  Kept: the script compiler does not write such a word.
* `joy_Add` (0x56aab0) releases the DirectInput device when `malloc`
  fails, but does not set `g_JoyDevice` (0xf64ebc) to 0 as its other
  failure paths do. The pointer then refers to a released device.
  Fixed in the modern build (`joystick.c`): `g_JoyDevice` is set to 0
  after the release.
* `PlayerSoldierUpdate` (0x47ca90, `bms.cpp`), the sway of the view
  (0x47defc): the step of the pitch has the limits -0x2800000 and
  0x2800000, but the test of the upper limit compares with 0x28000000
  (one zero too many). A step between the two values is not limited.
  The lower limit is correct.
  Fixed in the modern build (`bms.cpp`).

* `VehCombat` (0x4523c0, the combat of a ground vehicle): in the branch
  for the combat flag 0x80, a vehicle that also has the flag 1 calls
  `PlaneFollowPath` (0x44dbf0), the function of the aircraft. The other
  branches of the function call `VehFollowPath` (0x451a40). Thus the path
  code of the aircraft runs for such a ground vehicle.
  Kept: the flag 1 can mark a vehicle that flies; the intent is not clear.
* `VehCombat`, the ATEAM_LOCK burst: the test that clears the fire flag
  of the secondary weapon uses the rate of the primary weapon (`rate -
  rate / 4` of weapon 0), as the branch of the primary weapon does.
  Fixed in the modern build (`guns.cpp`): the test uses the rate of the
  secondary weapon. Only the server runs the AI.
* `UpdateCamera` (0x43b5e0), the camera behind a vehicle: the test of the
  camera against the objects of the vehicle calls `SpheresHitObject`
  (0x47f2e0) with a count of 2, but it has one sphere. The second sphere
  that the function reads is the memory after the first one: the sum of
  the pushes of the earlier objects, with the x of that sum as its
  radius.
  Fixed in the modern build (`rotor.cpp`): the count is 1.
* `FlagColor` (0x506c20), the colour of a base on the map of the game
  types 7 and 8: the base 0x1006 has its own test, but it gets the same
  colour (0xff208020) as the last base 0x1007. Thus the bases of the third
  and the fourth team have one colour. Probably the block was copied and
  its colour was not changed.
  Kept: the colour that the developers intended for the third team is not
  known.

* `StartMission` (0x4b9460): the buffer for the mission header (at
  `ebp-0x3ec`) has 0x68 bytes, but `ReadMapHeader` (0x416b10) clears and
  reads a full `MAPHEADER` (0x268 bytes) into it. The 0x200 bytes after
  the buffer are the buffers `line` and `mus`, which do not hold data at
  that time, thus retail does not fail. When our source had three
  separate arrays, VC6 put them in a different order, and the write went
  over the other locals and the frame of the caller: `full` became 0, the
  weapon definitions were not loaded, and `EwepInit` (0x4d40c0) failed on
  the first emplaced weapon. Now the three arrays are one structure (`hm`)
  in all builds, with the retail order: the write stays in the structure
  and goes into `line` and `mus`, as in retail.
  Fixed in the modern build (`gameloop.cpp`): the buffer has the size of a
  full `MAPHEADER` (0x268 bytes).

* The ordered packets of the network (the client: `ClientReceive`,
  0x423f90, `clientmsg.cpp`; the server: `ServerReceive`, 0x4aa9e0,
  `srvgame.cpp`) are used in the order of their sequence numbers. A packet
  that comes too early waits in a list. When a packet is lost and it does
  not come again, the loop stops at the hole for all time: the player
  stays frozen until he leaves and joins again. A higher send rate makes
  this more frequent (the community patches, `docs/MODERN.md`).
  Fixed in the modern build (`netmsg.cpp`, `NextOrderedFile`): when 6 or
  more packets wait and the hole is more than 32 packets old, the loop
  continues from the lowest packet that waits.
* `SoldierUpdate2` (0x477350, `bms.cpp`) calls `MoveState` (0x475f60)
  also on a client of a multiplayer game. The client then moves an NPC
  along its path itself, and the snapshots of the host move it back. Thus
  in a coop game the NPCs jump between two places and two animations on
  the client (found by JakeHunter, NovaHQ forum).
  Fixed in the modern build: a client does not call `MoveState` there
  (`[Game] ClientNpcFix`).
* The memory of a mission is 96 MB (`main.cpp`, `g_Sys.memSize`; 128 MB
  with the start-up flag 1). `StartMission` (0x4b9460, `gameloop.cpp`)
  stops a mission with "Mission is too large" when less than 12 MB stay
  free. Large missions of the community do not load.
  Fixed in the modern build: 512 MB (`[Game] MissionMemoryMB`), and the
  exe is large address aware.
* `NetRateOfGame` (0x431950, `netmsg.cpp`): a server on the Internet sends
  an update to each player only after 12 ticks; on a LAN `lanmode` gives
  1 to 12. The movement of the other players is then not smooth.
  Fixed in the modern build: 2 ticks for each type of game (the community
  "64 Hz server patch", `[Network] ServerSendTicks`).

### Calls with other arguments than the function takes

The link of our build shows calls whose callers and callee disagree; each
caller is byte-identical to retail, so retail has the same calls:

* `dcb.cpp` (0x41b2c0 and others) calls `DefaultAction` (0x401100) with
  three arguments; it takes four. The fourth, `pos`, is whatever the stack
  holds there.
  Kept: the value of `pos` that the developers intended is not known.
* `gameloop.cpp` pushes an argument to `StartPlayer` (0x4884f0), which takes
  none (harmless: the caller removes it).
  Kept: harmless.
* `objtype.cpp` passes `HitImpulse` (0x4755b0) a whole int where it takes a
  char and an unsigned char, and an int for the source object.
  Kept: the callee uses only the low bytes.

### `IBGL.dll`

Sources: `src/IBGL/` (docs/IBGL.md).

* `xnfile_Read` (0x1000de20), a file in memory: the function limits the
  read to the size of the buffer (`alloc`), not to the size of the data
  (`size`). A read near the end of the data thus gives the bytes after
  the data (zeros or old data) and moves the position past the end.
* `xnhttp_SetOption` (0x100108e0), option 9: the function stores the
  value, but then returns -1 (an error) and not 0.
* `xnhttp_Receive` (0x1000e9e0): when the header of the reply is complete,
  the function adds `4 - headerLength` to the count of received bytes.
  The count of the body is thus wrong by the size of the header (less 4).
* `xnhttp_GetAsset` (0x1000ee20), the time in the log: the function
  calculates the days as `hours % 24` and uses this value for the days
  and for the hours. The days in the log are thus always wrong.
* `xnhttp_ParseHeader` (0x1000fcf0), the line `Content-Type`: when the
  type is not `text/html` or `image/gif`, the function sets
  `acceptRanges` to 0, not the type. The type of the last reply stays.
* `BUF_ReplaceNoCase` (0x100011a0): after a replacement, the function
  also moves past the next character. Two matches with no character
  between them are thus not both replaced.
* `BUF_Reset` (0x100013f0): the function frees the data but does not set
  the length to 0.
* `IBGlDll::Command` (0x1000aa50): a parameter without `=` that has a `&`
  after it (for example `?a&b=1`) stops the parser. The name loop stops
  at the `&` but does not move past it, so the next pass reads an empty
  name at the same position again. The loop does not end, and the DLL
  keeps its mutex. Only a page with such a link can cause this.
* `IBGl::FilterGames` (0x1000a3a0): the filter of `FINDGAMEMODE`
  (NovaWorld, public, private) applies only when the game name search
  text is not empty. With no search text, all games show, also when the
  user selected a filter.
* `IBGlDll::Command` (0x1000aa50), `CMD=BOTTOM` and `CMD=NEXT`: the last
  page starts at `count / perPage * perPage`. When the number of items is
  a multiple of the page size, this page is empty. (`IBGl::NavBar`
  calculates the number of pages correctly.)
* `IBGlPing::PercentDone` (0x1000c480): the function counts only the
  servers that replied. When a server does not reply, the percentage on
  the "Getting ping times" page does not get to 100.

### `IBrowse.dll`

Sources: `src/IBrowse/`.

* `IBQueue<T>::Grow` (0x100012a0), the event queue of the browser: when
  the queue wraps (the tail is before the head), the function copies the
  first part of the data from `this` (the queue object) and not from the
  old data. The events at the start of the old data are thus lost when the
  queue grows.
* `ibrowse_SetCallbackFn` (0x10018a00): the function accepts an index up
  to 8, but the table of callbacks has only 8 entries (0..7). Index 8 thus
  writes the "sleeping" flag after the table. The function also accepts
  an index less than 0.
* `ibcfg_Save` (0x1001cc30), the end of the browser: the function closes
  the wake event, then sets it (`SetEvent` with a closed handle).
* `ib_ResolveUrl` (0x1001b830): for a path that starts with `/`, the
  function keeps the path of the base and adds the new path. For a
  relative path, the function does not keep the folder of the base page.
  Links that are not full URLs thus go to the wrong place.
* `ib_StrIStr` (0x1001c5b0): the test of the first letter makes the
  difference of the two letters positive, then compares it with -32.
  Thus only a letter of the same case starts a match.
* `ib_ParseDate` (0x1001c750): for the `asctime` form
  (`Sun Nov  6 08:49:37 1994`) the function reads the month as the day
  and the day as the month. For the RFC 850 form the year has two digits
  (`06-Nov-94`), and the function counts the years from 1970 to 94: the
  date is thus in 1970.
* `CIbFonts::FindFace` (0x100042a0): the face is a list of names with
  commas between them. The next name starts at the comma, thus its length
  is 0, and `ib_StrNICmp` with a length of 0 agrees with the first font
  or face. When the first name is not found, the browser thus uses a
  font that the page did not ask for. When `CreateFontIndirectA` fails,
  the function does not delete the information context.
* The cookie table (0x10048058) has 255 entries, but the index is
  `hash & 0xff`. A host with the index 255 thus uses the word after the
  table. `ibcookie_Init` and `ibcache_Shutdown` clear and free only the
  first 255 entries.
* `ib_ReadFile` (0x100139d0): when the memory is full, the function
  closes the file two times.
* `ibcookie_GetAll` (0x10014330): with no buffer, the function clears
  `*size` bytes at address 0 (`memset(buf, 0, *size)`), after it sets
  `*size` to 1.
* `ibcache_Flush` (0x10014f40): the sort of the cache by age moves a node
  in front of its previous node, but it does not change the `next` link
  of the node before them, the `prev` link of the node after them, or
  the tail of the list. After the sort, the list can lose nodes.
* `ibcache_Get` (0x10015130): when the memory is full while the function
  reads a file that did not change (HTTP 304), the function closes the
  file two times.
* `CIbHttp::ParseCookie` (0x1000ee70): for the `expires` attribute, the
  function copies 29 characters from the start of the attribute name
  (`expires=...`), not from the value. Then it moves 29 characters past
  the end of the value, and can read past the end of the header.
* `CIbHttp::Fetch` (0x1000fe00): for a redirect (301 or 302), the function
  does not free the header of the answer.
* `CIbSocket::Recv` (0x10010500): on a socket error, and when the memory
  is full, the function does not free its receive buffer (16 KB).
* `CIbTable::Layout` (0x10011300): when the memory is full, the function
  does not set the width and the height that it uses for the table
  rectangle, and it can free a pointer that it did not set.
* `CIbTable::Layout` (0x10011300): when the table is too wide, the
  function gives each cell the width of the column that has the index of
  the cell in its row. With COLSPAN, this is not the column of the cell.
* `CIbTable::Layout` (0x10011300): for a cell with COLSPAN, the function
  adds `colspan - 1 + spacing` to the width, not
  `(colspan - 1) * spacing`.
* `CIbTable::Align` (0x10011b70): for a table in a cell, the function moves
  the rectangle of the table two times, but the cells of the table only
  one time.
* `CIbImage::SetBitmap` (0x1000e010): when the second
  `CreateCompatibleDC` fails, the function does not delete the first DC.
* `CIbImage::Load` (0x1000ea20): on a PNG error, and when the function
  cannot make a DC, it does not free the bitmap header.
* `CIbImage::Load` (0x1000ea20): for a JPEG or a GIF picture, the function
  does not set the width and the height of the picture.
* `CIbImage::PngReadRows` (0x1000e640): the function does not destroy the
  PNG read structures.
* `ibq_InvMap` (0x10018700), used by `ib_Quantize` (0x100188a0): the
  inverse colour map uses byte 2 of each palette colour as its first
  axis. `ib_Quantize` reads the map with byte 2 of each pixel, and byte 2
  of a pixel goes into byte 0 of the palette colour. Thus the red and the
  blue are interchanged when the function finds the nearest colour, and
  the 8-bit picture can have wrong colours.
* `ibtag_Sup` (0x10009110), the handler of `<sup>`: the opening tag does
  not increment the superscript count, but the closing tag decrements
  it. Thus the page never shows superscript text.
* `ib_ListMarker` (0x100082a0): for `<ol type=A>` and `<ol type=a>`
  above 26, the second letter is `'A' + n % 26`. Thus item 27 is "AB"
  and not "AA", and item 52 is "BA".
* `ib_ListMarker` (0x100082a0): for `<ol type=I>` and `<ol type=i>`, the
  function adds one "M" less than the thousands. Thus 1000 gives an empty
  number and 2000 gives "M".
* `ibtag_Frame` (0x1000b270), the handler of `<frame>`: without a
  SCROLLING attribute, the function does not set the scroll mode of the
  frame. The view gets the value that is on the stack.
* `ibtag_Frameset` (0x1000b390), the handler of `<frameset>`: the array
  of the sizes has one entry for each comma, but the function writes one
  entry for each value (one more). Thus it writes past the end of the
  array.
* `ibtag_Meta` (0x1000b620), the handler of `<meta>`: the function
  compares only the first 4 characters of `CHARSET=`, and the value
  starts 4 characters after the start of the match. Thus a charset
  "utf-8" is read as "SET=utf-8". Without `URL=` or `CHARSET=` in the
  content, the function gives a buffer that it did not initialize.
* `CIbLayout::Layout` (0x1000c9e0): for `<img>`, a HEIGHT in percent
  stops the read of WIDTH, and a WIDTH in percent clears the HEIGHT.
* `CHtmlView::SetCharset` (0x100050e0): the function compares the
  charset with the three UTF-8 names, but it does not use the results.
  The charset of the page thus has no effect.
* `CHtmlView::Render` (0x10005180): for an element of type 7, the
  function calls `CIbObject::Draw` with the pixels and the surface in
  the wrong order.
* `CHtmlView::SetBackground` (0x10005830): when `ibfetch_Get` fails, the
  function does not free its copy of the URL.
* `CHtmlView::GetMetaValue` (0x10005940): the function does not examine
  the size of the buffer before it copies the value. Thus a long value
  writes past the end of the buffer. Without a buffer, the function
  writes the length through `size`, but the export
  `ibrowse_GetMetaValue` (0x10016240) gives the address of its own
  argument. The caller thus cannot get the length.
* `CHtmlView::AddFrame` (0x10006e50): for a frameset of columns
  (`COLS`), the function does not set the rectangle of the new frame.
  The frame gets the values that are on the stack.
* `CHtmlView::Command` (0x10006f90), the submit of a form: when the page
  has no form with the name, the function gives a return value that it
  did not set.

### `UPDATE.EXE`

Sources: `src/UPDATE/`.

* `ProgressDlgProc` (0x403ef0): the title of the progress page is
  `sprintf("%s - %d [%s]", title, "Territory", name)`. The `%d` gets the
  address of the string "Territory", thus the title shows a large number.
* `Item_Install` (0x4054c0): when it cannot delete `update.new`, the
  message is `sprintf("%s (Update.new) (%lu)", text, it->name, err)`. The
  `%lu` gets the address of the name, and the error code is not shown.
* `UpdateProgress` (0x406f10): before it sets the bar of all the files
  (0x3f4), the function examines the bar of the current file (0x3f2).
* `ReadUpdateInfo` (0x406880) does not examine the result of the key
  `[PRECHECK] UPD`. When the key is not in the file list, the function
  adds the previous text of its buffer (the `REVEXE` entry, already cut
  by `strtok`) as a second file.
* `Wiz_GetFile` (0x404c10) returns the size of the file. The callers take
  0 as a failure, thus an empty file always fails.
* `RunRedirected` (0x4048e0) writes `GetLastError()` to the exit code also
  when `CreateProcess` succeeds. Without "wait", the caller then gets an
  old error code.
* All the failures of `Item_Add` show "Could not allocate memory for
  ADDLINK.", also for the other sections of the file list.
* Spelling mistakes in messages: "occured".

## The mod tools
* `PlayDialog` (0x4bda00) does not set the channel pointer and the flag
  `found` again for each part of a sound. The search for the channel of
  the next part thus starts after the channel of the last part, and can
  read past the end of `g_DialogChannels` (511 channels). When a part is
  found and a later part is not, the later part is written to the channel
  after the end of the search, past the end of the array.
* `credits_Load` (0x4d6ee0) reads `l->y` of a new line before it checks
  that the allocation did not fail.
* `credits_Draw` (0x4d71c0) gives the text of a line to `sprintf` as the
  format. A "%" in nlist.kda thus reads arguments that are not there.

### `TextTool.exe`

Source: `src/TextTool/texttool.c`.

* `WinMain` does not load an accelerator table. `TranslateAccelerator`
  always gets a NULL handle, thus the menu's shortcut keys do not work.
* `LoadRcFile` keeps the texts of the loaded document for reuse also when
  it loads into a different document (the document of a merge). The
  pointers of those texts then point into the other document.
* `MergeFile` and `MergeFiles` release only the first text of the merged
  file. They never release their match table (a memory leak).
* `ImportFile` processes the values of the last line two times at the end
  of the file: `fscanf` returns -1 there, and the function does not count
  that as an error.
* `GroupsDlgProc`: for keys other than its own, `WM_VKEYTOITEM` continues
  into the `WM_COMMAND` case (a missing `break`).
* The Export dialog has the title "Load Import Text File".
* `SaveRcFile` shows "Unable to create RC file" for all `.rc` failures.
* The Justify Type column always shows "LEFT".
* Spelling mistakes in messages: "umatched", "Arguemnt".

### `pack.exe`

Source: `src/pack/`.

* `WriteUpdateList` (0x403700), `WriteUpdateBatch` (0x403820) and
  `DumpTable` (0x4038f0) compare the handle from `CreateFileA` with 0, not
  with `INVALID_HANDLE_VALUE`. When the file cannot be made, they write to
  the handle -1.
* `Merge` (0x4033c0) gives the head of the list to `MergeDeadSpace`.
  `MergeDeadSpace` goes from its argument to the previous entries, thus it
  examines only the head entry. `OpenDestination` gives the tail.
* `RemoveFiles` (0x402860) writes "Removing file '%s'." to the log after
  it changes the name to "<DEAD SPACE>". The log thus never shows the name
  of the removed file.
* `Optimize` (0x403480): after a seek or write error, the code goes to the
  previous entry but stays in the copy loop of the entry that failed. It
  thus continues to copy the remaining size of the failed entry from its
  offsets.
* `LogRun` (0x401e60) writes `g_msg` to `pack.dk` also when `localtime`
  fails. `g_msg` then holds the last message, not the record.
* Spelling mistakes in messages: "corupt", "occured".

### `TrnGen.exe`

Source: `src/TrnGen/`.

* The mesh class (`TPM1`) has 16 index groups of 12 bytes. Its write,
  load, export and optimise loops step 0x18 bytes, 8 times: they use only
  every second group. The constructor and the destructor use all 16.
  This is confirmed: the bodies of these loops (for example
  `CTpm::Optimise`, 0x404480) use one group only. Thus the odd groups are
  not stripped, not written to the `.tml` and `.tms` files and not
  exported.
* `CTpm::Optimise` does not free the strip indices that `Stripify`
  returns. It copies them to a new buffer and keeps the copy (a memory
  leak for each group that it strips).
* The dialog adds "About..." to the system menu only if `IDS_ABOUTBOX`
  loads. The retail string table does not have that string, thus the
  item never shows.
* `CQuad::Build` formats "Loaded in Sector %ld %02x,%02x" but does not
  write it to the log. Only "Generating Data ..." gets to the log.
* `CMesh::Merge` (0x409fa0) welds a vertex to one of the mesh's when the
  positions, the two sets of texture coordinates and the normals are the
  same. It compares the normal with `m_pVerts[i]` (the index of the vertex
  that it adds), not with `m_pVerts[j]` (the vertex that it compares).
  Thus it welds vertices whose normals are different, and does not weld
  some that are the same.
* `ReduceByCost` (0x409110) reads the cost of the vertex that
  `MinimumCostEdge` returns before it checks that the vertex is not NULL
  (`MinimumCostEdge` returns NULL when no vertex costs less than or as
  much as the first one).
* `ConvertToStrips` does not convert level 0. It writes an empty `.tms`
  for that level, and does not load its `.tml`.

### `nlascexp.dle`

Source: `src/nlascexp/`. See also `docs/NLASCEXP.md`.

* `ParseBoneNumber` (0x10003d80) copies the node name into a buffer of
  128 bytes with `strcpy`. A node name of 128 characters or more writes
  past the end of the buffer, on the stack. 3ds Max does not limit the
  length of node names.
* `IsBipedObject` (0x100045e0) copies the node name into a buffer of 256
  bytes with `strcpy`. A longer name writes past the end of the buffer.
* The scale (`fScale`) changes the vertex positions and the translation
  of the node transform. It does not change the position keys and the
  sampled positions of the animation (`animout.cpp`, the code of the
  sample). With a scale that is not 1.0, the animation and the mesh thus
  do not agree.
* `ExportNodeHeader` (0x10006f10) calls `GetNodeLong` on the parent bone
  and does not use the result.

## The mission editor (`dfbhdmed.exe`)

Source: `src/dfbhdmed/`.

### The dialogs, the items and the mission files

* `PlaceItems` (0x401430, `meditems.c`): `sprintf(buf, "%s%02i", buf, n)`
  gives the destination also as the source of `%s`. The C library does
  not permit overlapping arguments (the result is undefined).
* `PlaceItems` (0x401430): for an AI item (class 0x65) the code writes
  `m->items[n].unknown108` and the facing without a test of `n` (the
  result of 0x42f2f0). The other item classes test `n >= 0`. This is a
  bug if 0x42f2f0 can fail (not examined).
* `MissionInfoDlgProc` (0x402000, `meditems.c`), `IDOK`: one local holds
  the handle of the "LOADING..." status window and later the position of
  the map zoom slider. `DestroyWindow` thus gets the slider position, and
  the status window stays open.
* `MissionInfoDlgProc`, `IDOK`: when "NVG available" is not checked, the
  code clears the flags with the mask 0xffafffff, not 0xffefffff. The
  mask also clears 0x400000 (NVG on at the start). The next statement
  sets 0x400000 again from its check box, thus there is no effect.
* `MissionInfoDlgProc`, `WM_INITDIALOG`: the three file lists of 0x444060
  (`*.trn`, `*.env`, `trntile*.tga`) are not released (a memory leak each
  time that the dialog opens). When a list is empty and the terrain
  colour is not 0..3, the colour combo box gets the index of an earlier
  list (the local is not set).

* `EditWaypointsDlgProc` (0x40e3e0), `WM_INITDIALOG`: after the loop
  that fills the colour combo box, the dialog uses the loop counter
  (23) as the index of the waypoint list. It thus shows the colour and
  the flags of list 23, not of list 1 (the list that it selects).
* `EditWaypointsDlgProc`: `IDCANCEL` also copies the controls into the
  current waypoint list. Only `IDOK` marks the mission as changed.
* `ItemAttribDlgProc` (0x409280), `IDOK`, the area triggers: for the
  "Mana Rate" check box (1256) the code ORs 0 into the flags when the box
  is checked and 0xfffffffc when it is not (0x40b54d, 0x40b6b0). The
  other boxes give their bit (2, 0x20, 0x10, 8, 0x40) or 0. Thus an
  unchecked box sets all the high bits of the flags of the area trigger.
* `FindItemsDlgProc` (0x415350, `dialogs.c`), the check box 0x445 ("show
  objects with events"): the code sends the command of the class button
  again, with a `switch` on the class filter. The button 0xaf8 ("all")
  sets the filter to 0, but the `switch` tests 0x65 for that button. Thus
  with "all" the dialog sends the command of 0xaf0 (Foliage), and the
  list changes to the foliage items.
* `FindItemsDlgProc`: the button "Print list" (0x42f) only calls
  `GetDlgItem` and does nothing.

* `MedLoadMissionText` (0x43b210) and `MedSaveMissionText` (0x43bb10)
  call `FindFirstFileA` to read the read-only flag of the file, but do
  not call `FindClose` (a handle leak). When the file does not exist,
  they read the attributes of an uninitialised `WIN32_FIND_DATA`.
* `MedSaveMissionText` writes an area trigger when its id is not 0 or
  when the DESCRIPTION OF THE WAYPOINT of the same number is not empty.
  It does not examine the description of the area trigger.
* `MedSaveMissionText` writes `commander` with the value of the color of
  the group, not with the commander value.
* `MedSaveMissionText`: in `weapon_availability`, a weapon with a value
  other than 0, 1 or 2 gets the text of the previous weapon (the local
  is not set).
* `MedBuildWaypointLists` (0x43d690) accepts waypoint numbers 1..128.
  The map has only 128 lists (0..127): number 128 writes past the end of
  the lists, into the description of group 4. The function does not
  clear or sort list 128.
* `MedParseLine` (0x437ef0), the action lines: when a line has exactly 7
  words, it reads the eighth word (a NULL pointer) with `atoi`.
* `MedLoadMissionText`: when a map tile cannot be placed, it deletes the
  item but does not decrement the loop index, thus it does not examine
  the next item.

* `ReadOccluders` (0x441b50, gpm.cpp) does not release its temporary
  copy of the points when the read fails (a memory leak).
* `CModel::Load` (0x440dc0, gpm.cpp) writes the kind of the model to
  each object before it checks the pointer of the object (the same bug
  as the game's copy, 0x510e10). An object that did not load gives a
  write through a null pointer.
* `list_Rotate` (0x444670, list.c) adds a node with the data 0 when the
  list is empty.
* `LoadEffectNames` (0x443ee0, effects.c) never releases its string list
  (a memory leak).
* `ReportBlinkGroups` (0x43ec80, misedit.c) writes each line into the
  same buffer, and then tests only the first byte of the buffer. The
  message "No Items assigned to Blink Groups" is written to the buffer
  but never shown.
* `ObjectSwitcherDlgProc` (0x43fae0, misedit.c, the dialog "Mis Object
  Switcher"): the loops over the items stop at `numitems - 1`. The last
  item is not in the list "Objects" and is never replaced.
* `ObjectSwitcherDlgProc`: to find the selected items, the code tests
  `sel[i] != 0`, with `i` the index of the item. `sel` is the list of the
  indices of the selected items, thus the test does not tell if item `i`
  is selected. The flag of the item (`flags & 2`) is the correct test.

* `View3DDrag` (0x44fd50, `view3dwnd.c`) and the drag with the CTRL key in
  `View3DProc` (0x451340) give the pitch of the camera in degrees to
  `sin` and `cos`, which take radians. The other functions of the 3D view
  first multiply the angles by pi/180.
* `WindDlgProc` (0x451ca0, `wind.cpp`): the error of a wrong wind shows
  the text DLG_MSG_14 as the message and also as the title.
* `WindDlgProc`: the list shows the direction of a new wind as it was
  typed (degrees), but the direction of a wind loaded from the mission
  as degrees calculated from 0..255 with a factor of 1/0.711111. The
  stored value is `dir * 0.711111 + 0.5`: thus the two values of the
  same wind can be different by one degree.

* `med_SaveSelection` (0x42e100) writes the selected item `i` to
  `saved[i]`, but counts only the items that are not tiles (type 0x65).
  When a tile is selected, `saved` has gaps, and `med_RestoreSelection`
  (0x42e1a0) selects old values from `saved[0..nsaved-1]`.
* `med_UndoDelete` (0x42f040) moves the items from `nitems` down to the
  index one place up. It thus also copies `items[nitems]` to
  `items[nitems + 1]`. With 8095 or 8096 items this writes past the end
  of the item array, into the count and the list of the selected items.

* `EventTriggerDlgProc` (0x410520) and `EventActionDlgProc` (0x410d30)
  look for the type of the trigger or action in a table. When the type is
  not in the table, the pointer to the subtypes is not set. The code then
  uses the stack slot of `hDlg` as that pointer.
* `TerrainTileDlgProc` (0x414830) puts only 31 of the 32 layers in the
  layer list. The terrain tiles cannot go to layer 32 from this dialog.
* `0x4331e0` (`trigtext.c`, the texts of the triggers): the single
  subtype 17 shows the texts GROUP_HAS_SHOT_SINGLE and
  GROUP_HAS_NOT_SHOT_SINGLE, and the single subtype 0 shows "GROUP-NULL"
  (labels copied from other entries).
* `0x435b10` (`trigtext.c`): it sends `CB_SETITEMDATA` to the index that
  `CB_RESETCONTENT` returned, before the combo box has an item.
* `0x434fd0` (`trigtext.c`, the parameters of a condition): the fourth
  block selects the value of the fourth parameter in the FIRST combo box,
  not in the fourth. The first combo box thus shows the wrong value and
  the fourth shows none.
* `med_436aa0` (`trigtext.c`, the save of the binary mission file, .bms):
  - It calls `FindFirstFileA` to read the read-only flag, but does not
    call `FindClose` (a handle leak).
  - The count of the multiplayer items, when only the selection is
    saved: the loop over the selection uses the index of the previous
    loop (100) in place of its own index. It thus examines the item of
    `sel[100]` for each selected item.
  - The waypoint lists: for each list `i` and each number `j`, it counts
    the items `0..ids[j]-1` of class 4 and tests the type of item `i`
    (the index of the list), not of the counted item.
  - The markers are written also when only the selection is saved (the
    other classes test the selection).

### The map, the definitions and the tiles

* `LoadoutDlgProc` (0x416170) always shows 9 rows of the weapon list.
  When the list has fewer than 9 weapons, `WM_INITDIALOG` reads past
  the end of the status buffer (`malloc` of 4 bytes for each weapon),
  and `WM_VSCROLL` sets the position to a negative value (it clamps to
  0 first and then to `count - 9`), and reads before the buffer.
* `DrawGrid` (0x417260) calculates the four points of a cross at the
  centre of the view, but does not draw it.
* `DrawIconSquare` (0x417ee0) and `DrawIconTriangle` (0x418350)
  transform 6 points, but do not set all of them (the stack values are
  used, but not drawn).
* `LoadItemDefs` (0x423900) tests only the first allocation ("Item
  Defs"). When the second allocation ("Item Defs 2") fails, the code
  clears memory at the address 0.
* `MakeLoadout` (0x424130) does not test the result of `FindLoadout`.
  When a name is not in `weapon.def`, it reads the sub classes of the
  loadout -1 (the memory before the array).
* `SaveMapTiles` (0x425480) reads the count of the tiles before it
  tests that the tile manager is not NULL.
* `AddMapTile` (0x4255f0) shows the warning when more than 0x1800 tiles
  are placed, but it then writes the tile after the end of the array.
* `SaveTileFile` (0x4258a0) does not free the buffer that `SaveMapTiles`
  returns (a memory leak for each save).
* `CreateMapButtons` (0x425b00) stores the handles of the buttons
  `WP_DIST` and `TEAM_GREEN` in the same global (0x8498468). The handle
  of `WP_DIST` is lost.
* `MainWndProc` (0x4266e0, `medview.c`): when the user closes the editor
  or opens another mission and agrees to save the changed page, the code
  always calls `SaveMissionAs` (0x41c0d0) with page 0 (`push 0x38a25a0`),
  not with the current page. The prompt shows the file name of the
  current page. When page 1 is current, the editor saves page 0 and then
  marks page 1 as saved; the changes of page 1 are lost.

* `ReadDirList` (0x421490) does not call `FindClose` when `AddDirEntry`
  fails. The find handle is not released (a handle leak).
* `DrawItem` (0x418ef0) does not set the radius for an item of the
  type 0x65 when the level of detail is less than 3. The visibility test
  then uses a stack value.
* `Map2DDrawModel` (0x41b060) does not set the kind of the model when the
  magic is not `GPM`, `GPS` or `GPP`. The switch then uses a stack value.
* `DrawModelLists` (0x41b420): the second loop reads the first primitive
  of the list (`prims0`) each time, in place of the current primitive.
* `DrawModelGpm` (0x41a110), `DrawModelGps` (0x41a630) and
  `DrawModelGpp` (0x41ab40): in a strip (mode 1), the x value of the
  second vertex has the wrong sign in one term
  (`(b*c2 - a*s2)*s1 - d*c1`). The first and third vertices use
  `-(a*s1*s2) - b*s1*c2 - d*c1`.
* `Map2DDrawModel` gives `90 - pitch` to `DrawModelLists`, which then
  calculates `90 - pitch` again. The model is drawn with the pitch of
  the item, not with the pitch that the function calculates.

* `DrawItemInfo` (0x41d100, `infownd.c`): the list of the selection (tab
  2) tests the class and the kind of the last selected item for each
  line, not of the item of that line. When the last item is a ruler or a
  tile, all lines show "RULER" or "CHAR_TILE". When it is not, a ruler or
  a tile in the list shows the name of definition 0.

### The texts and the 3D view (`textbin.c`, `view3d.c`)

Source: `src/dfbhdmed/textbin.c`, `src/dfbhdmed/view3d.c`.

* `textbin_LoadNames` (0x444d10) does not close the .DBF file. Each load
  of the dialog names thus loses one `FILE`.
* `textbin_LoadNames` limits the count of the 0x20-byte blocks of the
  header to 128, but not the count of the dialogs. A file with more than
  127 dialogs writes past the end of the name table (128 names of 32
  bytes; name 0 is "null").

* `DrawGpmModel` (0x448f50), `DrawGpmModel2` (0x449b50) and
  `View3DDrawModel` (0x44be60) do not read the indices of the second list
  of records from its first record: they go on from the end of the first
  list. The lines are correct only when the second list follows the first
  in memory. `DrawGpmModel3` (0x44ca50) reads the indices of each record
  from the record.
* `DrawGpmModel2` (0x449b50) replaces `obj` with the first object of the
  model and then uses it without a test for NULL.
* `DrawGpmModel` (0x448f50) calls the height of the ground (0x424f90) and
  does not use the result.
* `DrawSelAxes` (0x447ff0) puts the arrow heads at offsets that come from
  the position of the item (`(x + 0x10000) / 256`, `(y - 0x10000) / 256`),
  not at fixed offsets. Far from the origin of the view, the arrow heads
  are not at the ends of the axes (probably the intent was 0x10000 / 256).

### The window of the 3D view (`view3dwnd.c`)

Source: `src/dfbhdmed/view3dwnd.c`.

* `View3DKeys` (0x44fe60), Control and keypad 4: the code adds 90 to the
  yaw and then subtracts 360 when the yaw is less than 0. The yaw can then
  go above 359 and does not wrap. The test must be `yaw > 359`.
* `View3DDrawGround` (0x44d970), the perspective mode (`f480`) for lines
  that span more than one cell: the depth of a point is
  `(y * cos(pitch) * s - x * cos(pitch) * s) * scale + 1024`, with the
  same sine `s` in the two terms. Probably the second term must use the
  cosine of the yaw (as the screen x and y do). Then the depth, and thus
  the size of these lines, is incorrect for most angles. (In the other
  branch, the lines are only halved.)
* `View3DKeys` tests each letter key as `keys['A'] || keys['a']`. The
  table holds virtual-key codes, and the codes of the lower-case letters
  (0x60..0x6f) are the keys of the numeric keypad (`'a'` is
  `VK_NUMPAD1`, `'m'` is `VK_SUBTRACT`). Thus keypad keys also start the
  commands of the letters. (For `'d'`, `VK_NUMPAD4`, an earlier branch of
  the chain takes the key, and VC6 removed the test.)

### The second copies of the C library

Source: `src/dfbhdmed/pff.c`, `src/dfbhdmed/memmgr.c`.

* `pff_Load` (0x4904b0) and `pff_Free` (0x4905f0) write the error flag
  of the archive after they free the archive, as in the game.
* `pff_Load` does not examine the result of `mem_SysAlloc`: when the
  system heap is full, it writes to address 0.
* `mem_GetMemEx` (0x48f480) reads the variable of the next block before
  it sets it when the heap has no first block.

### The JPEG decoder (`jpeglib.c`)

* `jpg_IdctIslow` (0x48b6e0), the column pass, reads coefficient 54 in
  place of coefficient 48 (`DCTSIZE*6`) for `z3`. The even part of each
  column thus uses the wrong value (a small error in most images).
* `jpg_GetDimensions` (0x48c400) and `jpg_JPGToRGB` (0x48c7d0) skip a
  segment with `buf += seglen; seglen -= seglen; len -= seglen`. `seglen`
  is 0 when it is taken from `len`, thus `len` does not decrease. After a
  skipped segment the decoder can read past the end of the buffer.
* `jpg_JPGToRGB` reads the chroma with the sampling factors of component
  1 for both chroma components, and it crosses the block indices of the
  chroma (the horizontal block with the row, the vertical block with the
  column). The output is correct only when the chroma is 1x1.
* `jpg_JPGToRGB` does not skip the segment of an APP0 marker that is not
  "JFIF": it stops with an error. A second APP0 (for example a JFXX
  thumbnail) thus stops the decoder.

## The object editor (`df4oed.exe`)

### The file commands (`oedfile.cpp`)

* `Load3da` (0x4103f0) and `LoadAse` (0x410ba0) set the wait cursor, but
  they do not set the arrow cursor again when the file does not load.
* `LoadH3da` (0x410640) truncates the name at the first `.`. Then it
  writes the letter of the next level of detail into the name, 5
  characters before the old end. If the name had a `.` before that
  position, the letter goes after the end of the name and has no effect.
* `ImportPcxDlg` (0x411530) makes a mask from an 8-bit `.pcx` file. When
  the load or the save fails, it shows the error and returns, but it does
  not release the pixels of the picture. Each failed save thus loses the
  memory of one picture.


### The pictures (`dxt.cpp`)

* `LoadDxtPicture` (0x415e50) calls two functions of GLib2 through the
  table at 0x25559a0 (`g_OedGhw`). No code of the editor fills this
  table (there is no call of `Ghw_GetInterface`). Thus a `.dxt` picture
  makes the editor call address 0, and the editor stops.

### The material dialog (`oedmatdlg.cpp`)

* `MaterialPreview` (0x403750) makes the path of the texture with
  `"%s\\%s"`, but the path of the alpha texture with `"%s%s"`. The
  alpha path thus has no backslash between the texture folder and the
  name, and the alpha texture does not load if the folder does not end
  with a backslash.
* `RenderValuesDlgProc` (0x4051f0): after you select the ground colour,
  the dialog redraws the button of the sky colour, not the button of the
  ground colour. The ground button shows the old colour until the dialog
  draws it again.

### The settings (`oedmain.cpp`)

* `IniLine` (0x433b80) does not examine the index of a `PREVFILE` line of
  `oed.ini`. An index that is not 0..3 writes outside the list of the
  recent files.
* `CreateFrameControls` (0x432600) gives the group box "Show:" a height
  that is equal to its top (half a line plus 10 lines). The box is thus
  taller than the 9 check boxes in it.

### The presets of the functions (`oedfuncs.cpp`)

* `CFuncPreset::Write` (0x437030) writes the `firstused` time as the low
  part, then the high part. `CFuncPreset::Parse` (0x436d40) reads the
  first number into the high part and the second number into the low
  part. Thus each load and save of `funcs.pre` swaps the two parts.
* `DeletePreset` (0x4373f0) moves the presets after the removed one down
  by one, but it copies one entry too many. It reads the entry after the
  last preset. When the list is full (1024 presets), this entry is
  outside the list.
* `EditFuncPresetDlgProc` (0x437440), the OK button: `GetDlgItemText`
  reads up to 64 characters of the control register into a buffer of 32
  characters. A long name writes past the end of the preset.

### The functions of a model (`oedmodel.cpp`)

* `model_AddMaterial` (0x420a00) adds a material and then increments the
  count of the materials. After that, it sets the defaults (the rate of
  `rgbgen` and `alphagen` is 1, the reflect color is white) on the
  material at the new count. Thus the defaults go to the next empty
  material, not to the material that it added. The new material keeps
  the rate 0 and the reflect color black.
* `TexFrame` (0x41fb40) does not set the u and v gradients of an axis
  when the triangle has no area in that axis. These values are then not
  initialized.

### The .3da file (`oed3da.cpp`)

* `Read3da` (0x425730) closes the file, and then, if all the sections
  end, it closes the file a second time.
* `Read3da` (0x425730) writes 0 at the end of line of each line that it
  reads (`*strchr(line, '\n') = 0`). A line without an end of line (the
  last line of the file, or a line of more than 699 characters) makes
  `strchr` give 0, and the reader writes to address 0.
* `Read3da` (0x425730) reads the keys `default_texture` and
  `alpha_texture` into the same field (the alpha texture).
* `Write3da` (0x421120) writes the number of the part animations as the
  number of the `ambientlight` and `directlight` sections. The reader
  does not use the number.

### The mesh files (`oedase.cpp`)

* `ReadAsc` (0x428640) does not close the file when the file has no
  mesh object (it returns 3).
* `AscReadObject` (0x427dd0), the `Smoothing:` line of a face: for each
  smoothing group, the reader uses token 1. Thus a face gets only the
  first group of its list.
* `AscReadObject` (0x427dd0), `AscIndex` (0x427b60) and `AscNextLine`
  (0x427ad0) write 0 at `strchr(line, '\n')`. A line without an end of
  line writes to address 0.
* `AseObjFree` (0x4279e0) does not free the bone weights and the colour
  vertices of the object.
* `AseReadLine` (0x428a90), `*SUBMATERIAL`: the editor shows "Too many
  submaterials!" for the first submaterial 64 or more only. It keeps the
  number, and the submaterial then writes after the 64 submaterials of
  its material.

### The materials of a model (`oedconv.cpp`)

* `ModelMaterials` (0x421d40) sets only x and y of the boxes of the
  materials and of their tree lights before it adds the vertices. z
  keeps its last value.
* `AseToModel` (0x422600) clears the vertices, the texture coordinates,
  the triangles and the colours of an object with the counts of its last
  .ase object, not with the counts of all its .ase objects.
* `AseToModel` (0x422600) adds a plane for each face of a part that has
  a new plane. It does not test the limit of 32 planes of the part.
* `AseToModel` (0x422600) uses the name of an up point after the space
  as the format of `sprintf`. A `%` in the name reads the stack.
* `AseToModel` (0x422600) keeps the .ase object of a subobject before it
  tests the limit of 1000 .ase objects.

### The 3D view (`oedinfo.cpp`)

* `RenderFrame` (0x413e00) writes the texture memory into the text of
  the view, but it then writes the size of the model into the same
  buffer before it shows the text. The texture memory is not shown.

### The export to the 3DI file (`exp3di.cpp`)

* `ExpCollision` (0x443980) writes the plane distance into the field of
  the normal index, and it writes the height of the part as the 2D
  radius.
* `WriteExpObjects` (0x446d90) writes the alpha phase into the field of
  the index of the control register. It also mixes the components of the
  offset from the parent.
* `AsePhysiqueToModel` (0x449460) increments the count of the up points
  for each bone. The count is set to 0 again before the up points are
  added.
* `AsePhysiqueToModel` (0x449460) sets the diagonal of a 4x4 matrix at
  the axes of the first center point. The last value 1.0 is after the
  point. When the model has one center point, this value is past the
  end of the list.
* `AsePhysiqueToModel` (0x449460) adds a plane for each face of a part
  that has a new plane. It does not test the limit of 32 planes of the
  part.
* `AsePhysiqueToModel` (0x449460) uses the name of an up point after the
  space as the format of `sprintf`. A `%` in the name reads the stack.

### The edit dialogs (`oededit.cpp`)

* `PartAnimDlgProc` (0x4087f0) and `EditLightingDlgProc` (0x409e70) use
  the name of an object or of a light as the format of `sprintf`. A `%`
  in the name reads the stack.
* `EditMaterialsDlgProc` (0x40ae70) adds the control registers of the
  selected material only, once for each material. It does not add the
  registers of the other materials.
* `EditMaterialsDlgProc` (0x40ae70) gives the u function of the second
  pass to the register of the v function of the second pass (0x44e).
* `EditMaterialsDlgProc` (0x40ae70) gives a size of 0x64 bytes (the size
  of an RGBGEN) to the registers of the functions of time (0x54 bytes).
  A paste into such a register writes 0x10 bytes past the function.

### The start of the editor (`oedstart.cpp`)

* `InitEditor` (0x4365d0) gets the DC of the main window with `GetDC`,
  but it frees the DC with `DeleteDC`, not with `ReleaseDC`.
* `InitEditor` (0x4365d0) makes the folder of the settings in the
  application data of the user (`Novalogic\OED`). The modern build must
  keep the settings next to the program.

### The pictures (`dxt.cpp`)

* `LoadPcx8` (0x415600) and `LoadPictureStdio` (0x415820) open the file
  with `fopen`. When the file is not 8 bits (return 3) or when there is
  no memory (return 2), they return and do not close the file.
* `LoadPicture` (0x4163b0) opens the file with `file_OpenEx`. On the
  returns 3 and 2 it does not close the file. It also does not examine
  the result of `fmem_Alloc` for the data of an 8-bit file. The game's
  version (dfbhd.exe 0x4ed1c0) closes the file and examines the memory.

### The path bits of the triggers (`triggers.cpp`)

The conditions "a group / an object reached a node of a path" (TestCond,
kinds 1 and 2, test 7) and the actions that clear those bits (0x20, 0x21)
index `g_PathNodeBits` (0x40 groups) and `g_PathScriptBits` (0x80 objects)
by the number in the mission, without a test. An object's number is 10000
or more, and `PathNodeScript` keeps the bits of the numbers under 0x80
only: retail reads (and the actions clear) memory far past the tables,
which in dfbhd.exe happens to be mapped (a wrong condition, or other data
cleared). On Linux the read is past the program's memory: a crash in a
mission. The modern build gives no bit for a number past a table and
clears nothing there.

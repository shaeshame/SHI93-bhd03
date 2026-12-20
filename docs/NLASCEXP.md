# nlascexp.dle: the NovaLogic ASCII exporter for 3ds Max 5

`nlascexp.dle` is a plug-in for 3ds Max 5.1. It exports a scene to an
ASCII scene file (`.ASE`). NovaLogic used it to make the models of the
game. The mod tools of the game include it.

The plug-in is NovaLogic's version of the SDK sample `AsciiExp` (Autodesk,
by Christer Janson). Most of the code is the sample code. NovaLogic added:

* bone numbers and bone parents (`*NODE_BONENUMBER`),
* the vertex weights of the Physique modifier (`*MESH_WEIGHTS`),
* a scale for the positions,
* an option for the mapping channels 2 to 98,
* a new class ID, new names and a new configuration file.

The source is in `src/nlascexp/` (see `src/nlascexp/README.md`).

## The build

| Item | Value |
|---|---|
| Compiler | cl 12.00.8168 (Visual C++ 6.0 RTM), `/G6 /MD /W3 /GX /O2`, `_MBCS` |
| Linker | link 6.00.8447 |
| SDK | the 3ds Max 5 SDK, with `MAX_RELEASE` 5100 (`ext/toolchains/maxsdk-5.1`) |
| Libraries | `maxutil.lib geom.lib core.lib mesh.lib comctl32.lib` |
| C runtime | `MSVCRT.dll` |
| Date | 29 April 2003 |

`LibVersion` returns 0x13ec0800: `MAX_RELEASE` 5100 and `MAX_API_NUM` 8.

### The SDK

The 3ds Max 5 SDK is `max5sdk.zip` on archive.org (collection
`3d-studio-max-sdks`). Its SHA-256 is
`a91f5fbd3feab01f9693c662c242aa0cdc66d0486175cd59d0c730577a13dd03`.
`ext/toolchains/fetch.sh maxsdk-5.1` gets it, and makes these changes:

* `MAX_RELEASE` 5000 becomes 5100 (`plugapi.h`). The 5.1 SDK is not
  available. The 5.0 and 5.1 headers have the same API number (8).
* `INT_PTR` becomes `int`. The headers of the 5.0 SDK use `INT_PTR`, and
  the headers of Visual C++ 6.0 do not define it.

The tree has a pinned SHA-256 in `fetch.sh` (`TREE_SHA`).

## The options

The export dialog (dialog 103) has the options of the sample, and these
new options:

| Control | Text | Member | Effect |
|---|---|---|---|
| 1021 | Physique (weight) Data | `bIncludePhysique` | Writes `*MESH_WEIGHTS` for each mesh |
| 1022 | Extended Mapping Coordinates | `bIncludeExtMapping` | Writes the mapping channels 2 to 98 |
| 1023 | Legacy Compatible Bones | `bLegacyBones` | Uses the biped names for the bones |
| 1024 | Scale: 1.0 units = | `fScale` | Multiplies the positions |
| (none) | | `bOption30` | With legacy bones: only the forearms, the hands and the fingers are bones |

The title of the dialog is "NovaLogic ASCII Exporter - ver.110" (string
11 and `VERSION` 110).

When the export has no prompts, the plug-in uses fixed values. It does
not read the configuration file in that case.

### The configuration file

The file is `NLASCEXP.CFG` in the plug-in configuration directory of 3ds
Max. The version of the file is 4. Versions 1 to 3 are as in the sample.
Version 4 adds, at the end:

| Size | Value |
|---|---|
| 1 byte | `bLegacyBones` |
| 1 byte | `bOption30` |
| 4 bytes | `fScale` (a `float`) |

Versions 1 to 4 also have two more one-byte options in the list of the
sample: the extended mapping option and the Physique option, after the
texture coordinates option.

## Bone numbers

The plug-in gives a number to each bone node before the export
(`NumberBones`, in `bones.cpp`). It keeps two values in the node long
(`INode::SetNodeLong`):

* the high word: the depth of the bone in the bone hierarchy (1 is the
  top),
* the low word: the bone number (0xffff: no number).

The plug-in sets the depths first. Then it numbers the bones level by
level.

### The two naming schemes

Usual mode. A node is a bone when its name has `BN<n>` (no case). The bone
number is n minus 1. For example, `BN1` is bone 0. A node is also a
"biped node" when it is a bone, when its transform controller is a biped
controller (class ID 0x9154 or 0x9156) and its name does not start with
`DUM`, or when
its name is `Bip01`.

Legacy mode (`Legacy Compatible Bones`). The names of the Character
Studio biped `Bip01` give the bone numbers:

| Name (after "Bip01") | Bone number |
|---|---|
| `Bip01` | -1 |
| `PELVIS` | 0 |
| `SPINE`, `R CLAVICLE`, `L CLAVICLE`, `NECK` | 1 |
| `HEAD` | 2 |
| `R UPPERARM` | 3 |
| `L UPPERARM` | 4 |
| `R FOREARM` | 5 |
| `L FOREARM` | 6 |
| `R HAND`, `R FINGER...` | 7 |
| `L HAND`, `L FINGER...` | 8 |
| `R THIGH` | 9 |
| `L THIGH` | 10 |
| `R CALF` | 11 |
| `L CALF` | 12 |
| `R FOOT`, `R TOE...` | 13 |
| `L FOOT`, `L TOE...` | 14 |

In legacy mode, the plug-in does not export the mesh of a biped node that
is not a bone.

### In the file

For a bone, the node header has these lines:

```
*NODE_PARENT "<the nearest bone above this bone>"
*NODE_BONENUMBER	<n>
```

The plug-in writes `*NODE_PARENT` only for bones. The parent is the
nearest node above the bone that is also a bone. It writes
`*NODE_BONENUMBER` only when the number is not -1.

## Vertex weights

When the Physique option is on, the mesh block ends with:

```
*MESH_WEIGHTS {
	*MESH_WEIGHTSVERTEX	<v>	<b0>	<b1>	<b2>	<b3>	<w0>	<w1>	<w2>	<w3>
	...
}
```

* `<v>` is the vertex index.
* `<b0>` to `<b3>` are bone numbers. -1 is no bone.
* `<w0>` to `<w3>` are the weights, with four decimals.

The plug-in finds the Physique modifier (class ID 0x00100, 0x00000) on the
node. It gets the Physique export interface (0x100100) and a context for
the node. For each vertex:

* For a "rigid blended" vertex (type 4), each node with a weight more than
  0.0001 gives one bone and its weight.
* For a rigid vertex, the one node gives one bone with the weight 1.0.

If the node of Physique is not a bone, the plug-in uses the nearest node
above it that is a bone. The plug-in writes a maximum of four bones for
each vertex.

The plug-in keeps the vertices in a thread-safe list template (a
`std::list` with a critical section). This code is not in the SDK.

## Scale

The scale multiplies the vertex positions of `*MESH_VERTEX` and the
translation of the node transform (`*TM_ROW3` and `*TM_POS`). It does not
change the animation keys (see `docs/RETAIL_BUGS.md`).

## What a modern replacement needs

The game reads the `.ASE` files through other tools. A replacement
exporter (for a current 3ds Max or for Blender) must write:

1. The `.ASE` format of the SDK sample (version 200), with the options of
   the sample.
2. `*NODE_PARENT` only for bones, with the nearest bone as the parent.
3. `*NODE_BONENUMBER`, with the numbers of the two naming schemes above.
4. `*MESH_WEIGHTS`, with four bones and four weights for each vertex.
5. The scale on the positions.

A replacement must accept node names of any length. The retail plug-in
copies a node name into a buffer of 128 bytes (see `docs/RETAIL_BUGS.md`).

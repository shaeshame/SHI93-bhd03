# Android and the Quest

## Tools

* NDK r30 (`$ANDROID_NDK`, default `/opt/android/android-ndk-r30`)
* SDK with `build-tools/35.0.0` and `platforms/android-32` (`$ANDROID_SDK`,
  default `/opt/android/sdk`), and a JDK (for `keytool`, `apksigner`)
* cmake and ninja (for the OpenXR loader)

All come from dl.google.com: the NDK and `commandlinetools` zips from the
NDK and command-line tools pages, then

    sdkmanager --sdk_root=$ANDROID_SDK "build-tools;35.0.0" "platforms;android-32"

## The OpenXR loader

`build/android/openxr.sh` builds Khronos' loader (`ext/openxr`, the
OpenXR-SDK-Source submodule at release-1.1.65, Apache-2.0) for each ABI
into `out/android/openxr/<abi>/`. Meta's runtime works with the Khronos
loader from 1.0.34 on.

## The probe

`build/android/probe.sh` makes two APKs in `out/android/`:
`dfprobe-armeabi-v7a.apk` (package `com.dfsrc.probe32`) and
`dfprobe-arm64-v8a.apk` (`com.dfsrc.probe64`). Each reads, in its own
width, what the headset offers the port: the Vulkan features and
extensions DXVK requires, the texture formats the game uses (DXT above
all), and the OpenXR runtime with its extensions and views. It writes the
report to logcat (tag `dfprobe`) and to a file, then closes; there is
nothing to see in the headset.

On the Quest (developer mode on, USB to the PC):

    adb install -r dfprobe-armeabi-v7a.apk
    adb install -r dfprobe-arm64-v8a.apk
    adb shell am start -W -n com.dfsrc.probe32/android.app.NativeActivity; sleep 5
    adb shell am start -W -n com.dfsrc.probe64/android.app.NativeActivity; sleep 5
    adb pull /sdcard/Android/data/com.dfsrc.probe32/files/probe.txt probe32.txt
    adb pull /sdcard/Android/data/com.dfsrc.probe64/files/probe.txt probe64.txt

They can also be started from the library (Unknown Sources); then pull
the files as above, or `adb logcat -d -s dfprobe`. (`monkey -p` does not
find the activity on the Quest; `am start -n` names it directly.) If a
report is missing: `adb logcat -d -s dfprobe ActivityManager AndroidRuntime
DEBUG`.

The APKs are signed with a local debug key, `out/android/debug.keystore`,
made on the first build and never committed.

## dxtest: Direct3D 8 on the Quest

`build/android/dxtest.sh` makes `out/android/dxtest-armeabi-v7a.apk`
(package `com.dfsrc.dxtest`). It proves the whole chain before the game goes
in: SDL2 (`ext/sdl2`, release-2.32.10) gives the window, DXVK's d3d8 draws a
test scene, and `src/android/xr` (dfxr, the port's OpenXR layer) shows the
back buffer on a floating screen 2 m ahead. The scene: a background whose
colour slowly cycles, and a spinning triangle with red, green and blue
corners.

What it builds first, each once:

* `build/android/sdl2.sh`: SDL2 into `out/android/sdl2/<abi>/`.
* `build/android/dxvk.sh`: DXVK's d3d8 and d3d9 into
  `out/android/dxvk/<abi>/`, after applying
  `build/android/patches/dxvk-android.patch` to `ext/dxvk` (see the
  script for what it changes: the Quest 3's two missing extensions,
  library names, the OpenXR extension hook, d3d8's Vulkan interop, a
  calling convention of 32-bit ARM).

How dfxr meets DXVK: before `Direct3DCreate8`, it starts OpenXR and sets
`DXVK_OPENXR_LIBRARY=libmain.so`; DXVK's OpenXR provider then asks
`libmain.so` (its `__wineopenxr_GetVulkan*Extensions`) which Vulkan
extensions the runtime needs. After `CreateDevice`, dfxr takes DXVK's
Vulkan device through the interop interface and opens the OpenXR session
on it. Each frame it copies the back buffer to the screen on DXVK's queue.

On the Quest:

    adb install -r dxtest-armeabi-v7a.apk
    adb shell am start -n com.dfsrc.dxtest/com.dfsrc.dxtest.DxTestActivity
    adb logcat -d -s dfxr DXVK SDL AndroidRuntime DEBUG > dxtest-logcat.txt
    adb pull /sdcard/Android/data/com.dfsrc.dxtest/files/dfxr.log

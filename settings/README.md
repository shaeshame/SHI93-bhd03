# The player's headset settings

* `vrweapons.txt`: where each gun sits in the hand (placed in the headset:
  both sticks clicked).
* `vrsize`: the pixels of each eye, square: 1800 (without the file: 1600).

A new installation does not have them. With the game closed, from this
folder (this replaces the headset's own: copy those first if they are newer):

    F=/sdcard/Android/data/com.dfsrc.dfbhd/files
    adb pull $F/vrweapons.txt vrweapons-headset.txt
    adb push vrweapons.txt vrsize $F/

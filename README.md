# Super Sprint for the SAM Coupé

A conversion of Atari's *Super Sprint* for the SAM Coupé (512K), written in
Z80 assembly, with all-new Mode 4 graphics.

## Features

- 8 tracks, looping round with more hazards each time
- 1 to 3 players at once against the computer (4 cars), keyboard or joysticks, redefinable keys
- Spanners to collect and spend on top speed, acceleration, traction or score
- Tornadoes, oil, mud and water patches, cones, gates and shortcuts, the track 2 jump, the track 7 tornado
- Crashes, explosions and the recovery helicopter
- Computer drivers with their own racing lines; they take shortcuts, steer round other cars, keep up with your upgrades and catch up when behind
- Winner's Circle, upgrade shop, game over pit board, high score table
- Music for every track (switchable), sound effects with or without music
- Demo mode

## Building

You need:

- Python 3
- [sjasmplus](https://github.com/z00m128/sjasmplus) (on the `PATH`, or set `SJASMPLUS=/path/to/sjasmplus`)
- a disk image with SAMDOS on it: put it at `src/samdos.mgt`, or set `SAMDOS_DISK=/path/to/disk.mgt`. Its DOS is copied onto the new disk.

Then:

```
cd src
python3 make.py
```

This makes `SuperSprint6.mgt`: SAMDOS plus the game as a CODE file, `SPRINT`.
The overlays are assembled along with the main code, which needs their sizes,
so `make.py` runs the build until they settle (two or three passes).

## Loading

```
LOAD "SPRINT" CODE
CALL 49152
```

The file loads at page 2 (49152), is about 350K, and runs from its first
byte. It needs 512K, takes over the machine and doesn't return to BASIC.

## Layout

| File | What it is |
|---|---|
| `src/sprint6.asm` | Main program: start-up, main loop, car physics, the computer drivers, drawing, memory map; includes everything else |
| `src/inputcode.asm` | Keys, joysticks, menu flow |
| `src/hazcode.asm` | Oil, mud, water, cones, pickups, the tornado's effect |
| `src/crashcode.asm` | Crashes, explosions and the recovery helicopter |
| `src/objcode.asm` | Flags, dust puffs, start lights and beeps |
| `src/covcode.asm` | Bridges and overhead pieces drawn over the cars |
| `src/hudcode.asm` | The status bar |
| `src/musiccode.asm` | SAA 1099 music player, sound effects, engine note |
| `src/rescode.asm` | Lap timing, race end, game over, restart |
| `src/screens.asm` | Overlay: results (Winner's Circle) and the upgrade shop |
| `src/menucode.asm`, `joincode.asm`, `selcode.asm`, `hisccode.asm`, `gotimes.asm` | Overlays: menu, join screen, track select, high scores, game over pit board |
| `src/twcode.asm` | The tornado (drawn from the screen pages' spare top) |
| `src/initcode.asm` | One-off start-up copying |
| `src/*.inc`, `src/*.bin`, `src/*.lz` | Generated data: graphics, tracks, zones, routes, music |
| `src/build7.py` | Assembles everything and lays out the memory image and disk |
| `src/mkdisk.py`, `src/lz.py` | Disk image writer, LZ packer |
| `src/airswap.py` | Matches the computer cars' routes to their grid slots |
| `tools/` | The scripts that made the data in `src` from the original artwork, music and track masks. They need those source files, which aren't included, so they're here for reference |

Memory (512K, 16K pages; pairs mapped at 0x8000):

| Pages | Use |
|---|---|
| 0-1 | music bank B, the join screen (copied there at start-up) |
| 2-13 | the main code (at 0x0000) and data loaded with it |
| 14-15 | music bank A |
| 16-17 | the track background |
| 18-19 | the track's zone mask; physics tables and computer routes in its top |
| 20-21 | results picture; the computer's upgrade and rubber-banding code at 0xFA00 |
| 22-23 | the Winner's Circle picture; the packed title in its top |
| 24-27 | the two screens (code and save buffers in their spare tops) |
| 28-31 | the upgrade shop and high score pictures |

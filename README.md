# altorb

A Xerox Alto emulator in Ruby that runs Smalltalk-72, SHAZAM, Pygmalion, Smalltalk-74, Smalltalk-76 and Smalltalk-80.

altorb runs the Alto at the level of Nova instructions. It boots the disk images of the time as they are and runs the 1975 Alto OS, the Executive and the real SMALLTALK executables. A setup script fetches the ROMs and disks from [Contralto2](https://github.com/jdersch/Contralto2), builds Smalltalk-72 from the sources of the time, and makes ready-to-run disks for:

- **Smalltalk-72** (the May 1975 version) with the examples from the 1976 manual, including windows, a paragraph editor and Spacewar
- **SHAZAM**, the Smalltalk-72 animation system, on RAMLOADed microcode
- **Pygmalion**, David Canfield Smith's icon-based programming environment (1975), from the listing in his dissertation
- **Smalltalk-74**, as somebody left it on October 6, 1977, with its broken menu repaired as Dan Ingalls did
- **Smalltalk-76** on an emulated Alto II XM
- **Smalltalk-80** (the February 1981 release) on an Alto II XM with the 3K control RAM, running its own microcode; the disk comes from Humberto Naves's [alto_files](https://github.com/hsnaves/alto_files)

altospin, the same emulator compiled with [Spinel](https://github.com/matz/spinel), runs about 30 to 40 times faster than CRuby. The bonus st72rb/ runs Smalltalk-72 in Ruby without an Alto emulator.

![Smalltalk-72 on altorb](docs/img/st72/window_sched.png)

## Requirements

- Ruby 3.0 or later (no gems)
- the SDL2 library, for the window (Windows: the bundled SDL2.dll; macOS: `brew install sdl2`; Linux: `libsdl2-2.0-0` or your distribution's SDL2)
- optional but recommended: Spinel, to build altospin

## Getting started

```
ruby setup/setup.rb
```

This fetches the ROMs and disks, then makes st72.dsk, shazam.dsk, pygmalion.dsk, st74.dsk (and st74fix.state), xmsmall.dsk44 and st80.dsk44 (about 30 seconds with Spinel, about 20 minutes with CRuby alone). Then:

```
spinel/altospin st72.dsk --cmd "RESUME SMALL.SV"                       # Smalltalk-72
spinel/altospin shazam.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" \
                           --cmd "RESUME ASMALL.SV"                    # SHAZAM
spinel/altospin pygmalion.dsk --cmd "RESUME PYGMALION.SV"             # Pygmalion
spinel/altospin --state st74fix.state --clock-year 1977              # Smalltalk-74
spinel/altospin xmsmall.dsk44 --cmd "resume xmsmall.boot"              # Smalltalk-76
spinel/altospin st80.dsk44 --cmd @load.cm@                             # Smalltalk-80
```

Use `ruby altorb.rb` in place of `spinel/altospin` if you do not have Spinel (Smalltalk-80, which runs almost entirely in microcode, is too slow for CRuby). The PC's Down arrow is the Alto's LF key, which evaluates an expression.

## Documentation

- [readme.txt](readme.txt) — everything about altorb: setup, options, keys, tools, how it works ([日本語](readme_ja.txt))
- [Smalltalk-72 user's guide](docs/st72.md) ([日本語](docs/st72_ja.md))
- [Smalltalk-76 user's guide](docs/st76.md) ([日本語](docs/st76_ja.md))
- [Smalltalk-80 notes](docs/st80.md) ([日本語](docs/st80_ja.md))
- [SHAZAM user's guide](docs/shazam.md) ([日本語](docs/shazam_ja.md))
- [Pygmalion user's guide](docs/pygmalion.md) ([日本語](docs/pygmalion_ja.md))
- [Smalltalk-74 user's guide](docs/st74.md) ([日本語](docs/st74_ja.md)) — research notes: [Smalltalk-74 調査ノート](docs/st74_notes_ja.md) (Japanese)
- [spinel/readme.txt](spinel/readme.txt) — building Spinel and altospin
- [st72rb/readme.txt](st72rb/readme.txt) — the Ruby version of Smalltalk-72
- [android/readme.txt](android/readme.txt) — altorb for Android (test build); [docs/android.md](docs/android.md) — reading the manuals in it

## License

BSD 3-Clause (see [LICENSE](LICENSE)). ucode.rb, urom.rb and udis.rb contain code translated from Contralto2. The Alto ROM images, disk images and the software on them are Xerox's; they are not part of altorb and are not included here. setup fetches them from Contralto2, and the Smalltalk-80 disk from Humberto Naves's alto_files. Thanks to Diego Gomez Deck for pointing us to the Smalltalk-80 disks that run.

altospin - altorb compiled with Spinel (Matz's AOT Ruby compiler)
=================================================================

(Japanese: readme_ja.txt)

Spinel turns altorb's Ruby source (alto.rb, ucode.rb, hle_anim.rb, ...) into C and builds the
native program altospin. It works like altorb.rb. At full speed it is about 30 times faster than
CRuby, and even with the window open it runs at about 10,000 fields/s (the real machine runs at
60 fields/s). It targets Linux and macOS. On Windows, use WSL (WSL2 with WSLg, which shows Linux
windows on Windows 11 and recent Windows 10).

  altospin.rb   the program (arguments, keys and mouse, typing, pasting, speed control)
  sdl_spin.rb   a small C layer that calls SDL2 (it also draws the screen); no SDL headers needed
  build.sh      compiles altospin, bench and autotype (../autotype.rb)
  dumpcore.rb   converts a .snap to a .state, using CRuby (the Spinel version cannot read .snap)
  bench.rb      runs only the core, without a window, to measure speed (identical results under
                CRuby and Spinel)
  setupspin.rb  the setup in one Spinel program, without CRuby (the Android version runs it; see the top
                of the file). Not compiled by build.sh: spinel setupspin.rb -o setupspin

autotype is the tool that types steps without a window (../autotype.rb, which also runs on CRuby as it
is), compiled the same way. ../setup/setup.rb uses it when it is there, and the setup then takes about
30 seconds.

altorb's own .rb files carry type annotations for Spinel (lines starting with # @rbs ...). To
CRuby they are just comments, so altorb.rb behaves the same.

Spinel versions it was checked with (Spinel is still changing; if something fails, try one of these):
  9fb53c5d (the version altospin was made with)   altospin, bench, autotype
  0ffbd837f4 (2026-12-13)                         altospin, bench, autotype; results byte-for-byte the same
                                                  as with 9fb53c5d and with CRuby
  3739525c9f (2026-12-19)                         altospin, bench, autotype; setup makes byte-for-byte the
                                                  same disks; setupspin makes the same disks as setup.rb
  To get a given version: git clone https://github.com/matz/spinel.git && cd spinel && git checkout 3739525c9f
  Checked on Linux (x86-64).
The compiled programs are not included (they depend on the OS, the CPU and the library versions).


* 1. Preparation (Ubuntu on WSL, for example)

  sudo apt install build-essential git curl unzip ruby libsdl2-2.0-0

  Build Spinel (put it next to altorb and build.sh finds it without further settings):

  git clone https://github.com/matz/spinel.git
  cd spinel
  make deps        # downloads the C sources of prism and rbs from rubygems.org
  make
  cd ..

  If make fails while building the bundled sqlite3 package ("undefined reference to
  sqlite3_db_name" and similar; your system SQLite is older than 3.39, e.g. on Ubuntu 22.04),
  skip that package. altorb does not use it:

  make SQLITE3_AVAILABLE=no

  If make deps cannot download, get the same versions from GitHub and put them in vendor/.
  The versions are PRISM_VERSION / RBS_VERSION in the Makefile (1.9.0 / 4.0.1 when tested).

     git clone --depth 1 -b v1.9.0 https://github.com/ruby/prism.git prism-src
     (cd prism-src && ruby templates/template.rb)          # generates the headers
     git clone --depth 1 -b v4.0.1 https://github.com/ruby/rbs.git rbs-src
     mkdir -p spinel/vendor/prism spinel/vendor/rbs
     cp -r prism-src/include prism-src/src spinel/vendor/prism/
     cp -r rbs-src/include rbs-src/src spinel/vendor/rbs/
     (cd spinel && make)

  Example layout:
    ~/alto/spinel/          Spinel
    ~/alto/altorb/        the contents of this zip (put the disk images here too)
    ~/alto/altorb/spinel/ this folder


* 2. Compiling

  cd ~/alto/altorb
  sh spinel/build.sh                                    # about a minute; warnings about UDis can be ignored
  SPINEL=~/somewhere/spinel/spinel sh spinel/build.sh   # when Spinel is elsewhere

  The ROMs and disk images are not needed to compile (the ROMs are read when it runs), so you can compile
  before fetching or running setup. After compiling, ruby setup/setup.rb in the altorb folder uses
  spinel/autotype (see "Getting started" in ../readme.txt).


* 3. States (.state)

  F12 in altospin saves the moment as alto.state (a text file of numbers) and alto.state.dsk (the disk at
  that moment). CRuby's altorb.rb also reads .state with --state, and F12 there writes both alto.snap and
  alto.state. So a state saved by either version can be continued in the other.
  CRuby's .snap (Marshal format) cannot be read by the Spinel version; if you only have a .snap, convert it
  with CRuby:

  ruby dumpcore.rb ../alto.snap alto.state


* 4. Running (examples to copy and paste)

  In the altorb folder (st72.dsk and xmsmall.dsk44 are made by ruby setup/setup.rb):

  spinel/altospin st72.dsk --cmd "RESUME SMALL.SV"             Smalltalk-72 (types the date and RESUME)
  spinel/altospin st72.dsk --cmd "RESUME SMALL.SV" --scale 2   in a window twice the size
  spinel/altospin st72.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" --cmd "RESUME ASMALL.SV"
                                                               SHAZAM at the speed of the time (init Down
                                                               arrow; F11: full speed)
  spinel/altospin xmsmall.dsk44 --cmd "resume xmsmall.boot"    Smalltalk-76 (Alto II XM; from the disk's OS)
  spinel/altospin --state alto.state                           from a state saved with F12
  spinel/altospin st72.dsk --cmd "RESUME SMALL.SV" --stats     print fields per second when closing

  Arguments (the same as altorb.rb, with --state in place of --snap):
    DISK                  disk image (default st72.dsk)
    --state FILE          start from a state file (.state)
    --cmd "COMMAND"       a command typed into the Executive after booting; may be repeated (keys and
                          the mouse are ignored until it has been typed)
    --date "mm/dd hhmm"   the date typed at boot (default: now; only for the 1975 OS, which asks for it)
    --buttons alto        the Alto's button order (left = red, middle = yellow, right = blue)
    --scale N             window scale (default 1). The window can be resized, maximized or
                          made full screen; the screen is drawn at a whole-number scale
                          (1x, 2x, ...) in the middle, with black around it
    --no-save             do not write disk changes back on exit
    --full-speed          start at full speed instead of the real machine's speed (60 fields/s, the
                          default); F11 toggles either way
    --xm                  run as an Alto II XM (automatic for a newer OS; see "Alto II XM and
                          Smalltalk-76" in ../readme.txt)
    --alto1               run as an Alto I even when the disk would choose the Alto II XM
    --stats               print fields per second (and the renderer) on exit
    --gpu                 draw with the GPU renderer (default: CPU only)
    --frames N / --ppm FILE / --testkeys "..." / --testpaste "..."   for testing (see the top of altospin.rb)
    -h                    show usage

  Keys and mouse are the same as in altorb.rb ("Keys and mouse" in ../readme.txt).
    F12 saves alto.state and alto.state.dsk (continue with ./altospin --state alto.state).
  Exit: close the window. If the disk was written, the changes go back to DISK (the first time
        only, the original is kept as DISK.bak, and a small window says so). With --no-save, a
        small window asks whether to write them back after all.
        When started with only --state, the disk is written to "<state name>.dsk" (alto.dsk for
        alto.state).


* 5. Measuring speed (no window)

  Make a state file first: for example, press F12 while a SHAZAM movie is playing in its movie window,
  and rename alto.state and alto.state.dsk to anim.state and anim.state.dsk.

  ./bench anim.state 30000000              Spinel (in spinel/)
  ruby bench.rb anim.state 3000000         CRuby (slow, so fewer instructions)
  ./bench anim.state 20000000 nohle        without HLE: all microcode runs at the microinstruction level

  For the same number of instructions, the steps and sum lines from Spinel and CRuby are identical.

  Measured on Linux (Intel Xeon 2.1 GHz, a cloud machine, about 3,900 MIPS in the 7-Zip benchmark
  "7z b -mmt1"; no window):

                                           CRuby 3.3      Spinel      ratio
    SHAZAM movie (with HLE)                501 /s    14,900 /s    about 30x
    SMALLTALK (ready, Nova level only)     447 /s    19,100 /s    about 43x
    SHAZAM movie (nohle, microcode)         50 /s       740 /s    about 15x
       the microinstruction level itself runs about 23 million cycles/s (a real Alto runs about 5.88 million)
    (Measured when these parts were made. The machine is shared with others and the numbers vary by
    10-20% from run to run; measured again for the readme, SMALLTALK gave about 400 /s and 14,000 /s.
    A small notebook PC with an i7-1195G7, about 3,800 MIPS in the same 7-Zip benchmark, gave
    12,800 /s for SMALLTALK with Spinel.)

    Smalltalk-76 (Alto II XM): no window, CRuby about 30 fields/s, Spinel about 1,300 fields/s
                               Spinel with a window: about 700-950 fields/s (12-16 times the real machine)
    From booting the disk to "Welcome to Smalltalk": about 30 s at full speed with Spinel
    (packing each decoded microinstruction into one Integer, so that Spinel can type it, made
    Smalltalk-76 about 2.4 times faster)


* Notes

  - altospin links against the SDL2 shared library (libSDL2-2.0.so.0). Compiling and running both
    need libsdl2-2.0-0 (the libsdl2-dev development package is not needed).
  - The ROMs (../ROM, fetched with  ruby ../fetch.rb ; see "Requirements" in ../readme.txt)
    are looked for at the path of the folder at compile time. If you move the folder, run
    altospin from inside altorb, set the environment variable ALTORB_ROM to the ROM folder, or
    compile again.
  - On WSLg the host's mouse pointer stays visible over the window (WSLg ignores hiding it).
  - On WSL, disk images under the Windows side (/mnt/c/...) are slow to read and write. Keep them
    inside WSL (e.g. ~/alto).
  - ESC is passed through as the Alto ESC key. Text capture (Alt+C / Alt+X in Smalltalk-72 and SHAZAM,
    Alt+C in Smalltalk-76) works as in altorb.
  - A Spinel bug we found: when a local variable holds an Integer Array read from an ivar's Array
    and a value of unknown type is stored into it, Spinel converts the local with a copy, so the
    store never reaches the original array (seen in the disk code of alto.rb; avoided with .to_i;
    confirmed with Spinel 9fb53c5d). After changing the code, comparing the Spinel and CRuby
    results with bench finds such problems.

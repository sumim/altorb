altorb - a Xerox Alto emulator in Ruby (Smalltalk-72 / Smalltalk-76 / Smalltalk-80)
=====================================================================================

(Japanese: readme_ja.txt)

* What this is

  A Ruby emulator that runs the Xerox Alto at the level of Nova instructions. It does not translate
  the microcode; it reproduces what the instructions do in Ruby. It boots the disk images of the time
  as they are and runs the 1975 Alto OS, the Executive, and the real SMALLTALK executable. Only
  microcode that a program loads into the control RAM (SHAZAM, Smalltalk-80), and some Alto II ROM
  routines, are run microinstruction by microinstruction.

  What it can do:
    - run Smalltalk-72: build SMALLTALK from the sources of the time on animation.dsk, with the build
      steps altorb has in setup/BUILD.CM (the result is byte-for-byte the original executable), build
      it up from ALLDEFS, save it as small.sv, and RESUME it
    - run the animation SMALLTALK and SHAZAM (on RAMLOADed microcode)
    - run Smalltalk-76 as an Alto II XM
    - run Smalltalk-80 (February 1981) as an Alto II XM with the 3K control RAM, on its own microcode
    - use OS tools such as COPY and DELETE (fix COPY with patch_copy.rb first)
  setup/setup.rb prepares all of this in one run (see "Getting started").

  For a quick start-up, or to exchange files with a folder on your machine, the bonus Ruby version
  (st72rb/, which runs Smalltalk-72 without an Alto emulator) is a better fit.


* The Xerox Alto

  The Alto is the personal computer built at Xerox PARC (Palo Alto Research Center) in 1973,
  designed mostly by Chuck Thacker: a bitmap screen the size of a page, a mouse, a removable
  disk and the Ethernet, on every desk, a decade before such machines were common. Smalltalk,
  the windowed, mouse-driven programming environment, grew up on it.

  Alan Kay tells how it began (The Early History of Smalltalk, 1993). In September 1972 Butler
  Lampson and Chuck Thacker asked him whether he had any money; he did, budgeted for Data General
  Novas, and they offered to build his small machine instead. Each had his own wish for it:
  Lampson a cheap personal PDP-10, Thacker a Nova ten times faster, and Kay a "kiddicomp" for
  children. Thacker had also bet that he could build a whole machine in three months.

  That is why the Alto runs Nova programs. Its processor is microcoded, and its standard
  microcode (the "emulator") executes the instruction set of the Data General Nova minicomputer:
  the Nova's memory, arithmetic and jump instructions, with the range of Nova I/O instructions
  used instead for Alto instructions (BITBLT and others). Butler Lampson's memo "Why Alto"
  (December 1972) already describes a processor that executes Nova instructions. The Alto OS,
  BCPL programs and SMALLTALK-72 are all made of these instructions.

  altorb runs at that level: it executes each Nova (and Alto) instruction directly in Ruby,
  instead of running the microcode step by step as ContrAlto does. That is what makes it fast.
  The microcode itself runs (ucode.rb) only where it has to: microcode loaded with RAMLOAD (see
  "The animation SMALLTALK and SHAZAM") and the Alto II ROM on an Alto II XM (see "Alto II XM
  and Smalltalk-76").

  The devices (disk, display, keyboard and so on) follow the same idea. On the real machine,
  microcode tasks do their work; altorb does not run those tasks but produces their results
  directly (reading and writing sectors, building the screen from the display list). In
  emulator terms, ContrAlto is a low-level emulation down to the microinstructions (close to
  cycle-accurate), while altorb is an instruction-level, high-level emulation that drops to the
  microcode level only where it has to. It is therefore less exact than ContrAlto: the passing
  of time and the timing of interrupts are modelled approximately, and software that depends on
  exact timing may behave differently from the real machine. Besides Smalltalk-72, SHAZAM and
  Smalltalk-76, the subsystems tried so far work: the Executive, Bravo, Swat, ASM, CONCAT and
  BLDR (building Smalltalk-72), the patched Copy and others.


* Requirements

  - Ruby 3.0 or later (no gems)
  - the SDL2 library (only for the window)
      Windows : the bundled SDL2.dll (x64, SDL 2.32.10) is used as it is. Use a 64-bit Ruby
      macOS   : brew install sdl2
      Linux   : sudo apt install libsdl2-2.0-0 (Debian, Ubuntu, WSL), sudo dnf install SDL2 (Fedora), ...
    If it is not found, altorb.rb says how to install it and stops. The tools without a window
    (setup/setup.rb, autotype.rb, run_headless.rb) work without SDL2.
  - the Alto microcode ROMs and the disk images. They are not included. setup/setup.rb (fetch.rb, inside
    it) downloads them from a fixed commit of Contralto2 on GitHub and checks their SHA-256 sums (see
    "Getting started").
  - nice to have: Spinel (Matz's ahead-of-time compiler for Ruby) and a C compiler. They compile altospin
    (a native altorb, about 30 times faster than CRuby) and autotype (spinel/readme.txt).
  Python is not needed.


* Getting started

  1. (Recommended) Have Spinel ready first

     Build Spinel (Matz's ahead-of-time compiler for Ruby) and put it next to altorb (a folder spinel/
     beside altorb/) or somewhere on the PATH (about 10 minutes on the machine in "Good to know";
     spinel/readme.txt). When setup finds Spinel, it first compiles altospin and autotype by itself
     (about a minute), and the rest of the setup then takes about 30 seconds. You can then play with
     the fast altospin. altospin needs the SDL2 library to compile and run, so install it first
     ("Requirements"; setup does not install SDL2).
     If only altospin fails to compile for want of SDL2, setup goes on with the autotype it compiled and
     says how to install SDL2; after installing it, sh spinel/build.sh makes altospin.
     On Windows (without WSL), or if building Spinel does not work out, skip this step: CRuby alone does
     the same (setup then takes about 20 minutes, and the disks it makes are byte-for-byte the same). If
     compiling fails, setup goes on with CRuby.

  2. Run the setup (in the altorb folder)

       ruby setup/setup.rb

     It does all of the following. Files that are already here are never overwritten.
       - fetches the ROMs, animation.dsk and xmsmall.dsk from Contralto2, and asprstlk.dsk (Smalltalk-80)
         and st76boot.dsk (Smalltalk-74) from Humberto Naves's alto_files (fetch.rb)
       - makes st72.dsk and shazam.dsk (both copies of animation.dsk; animation.dsk is not changed):
           st72.dsk       Smalltalk-72: builds the plain (non-animation) SMALLTALK from the sources of
                          the time with setup/BUILD.CM, builds it up from ALLDEFS and saves small.sv; also puts
                          the Smalltalk-72 manual's examples (boxes and others) on the disk ("Examples
                          from the Smalltalk-72 manual")
           shazam.dsk     SHAZAM: builds the animation SMALLTALK from the sources of the time as well,
                          with setup/ABUILD.CM (after fixing the ADISP source; see below), builds up ALLDEFS
                          and SHAZAM and saves asmall.sv
     The builds assemble only what they need: the .BR files of animation.dsk that are byte for byte
     what ASM makes from the sources now (41 of them; SHIPPED_BR in setup/patches.rb) are kept, and when
     both disks are made, the second build uses the .BR files of the first. So what runs on the Alto
     is not BUILD.CM or ABUILD.CM as they are but SETUP.CM, which setup makes from them without the
     DELETE lines (setup removes what is to be made again itself) and without the ASM lines whose .BR
     is already there, and removes after the build. Each SMALLTALK made is checked by its SHA-256 (the
     plain one is the original executable, byte for byte), so it is the same as BUILD.CM or ABUILD.CM
     would make. BUILD.CM itself is left on st72.dsk and ABUILD.CM on shazam.dsk, for rebuilding.
       - makes pygmalion.dsk (Pygmalion, the programming environment of David Canfield Smith's dissertation,
         1975), from a copy of st72.dsk and the transcription of the dissertation's listing in
         pygmalion/source/: setup/pygmalion.rb turns it into Smalltalk-72 text and applies its changes, each
         with its reason; PALLDEFS (ALLDEFS without the pretty-printer and floats) is built up and the
         program read in, then saved twice: pygmalion.sv (the screen of the listing; no files once started)
         and pyg620.sv (the screen 64 lines shorter; files kept). PYGFONT.AL, the screen font, is made from
         FONT.0 and st8.al. To make room, small.sv, the examples and the .SR sources are removed from the
         copy. See docs/pygmalion.md
       - makes st74.dsk and st74fix.state (Smalltalk-74, as left on October 6, 1977): st74.dsk is a copy
         of st76boot.dsk; st74fix.state is the Alto (an Alto II XM) just after resume ooze.sv, with the
         broken menu repaired the way Dan Ingalls repaired it, and one OOZE bug that leads to Swat fixed in
         memory (ooze.sv is not changed). See docs/st74.md
       - makes xmsmall.dsk44 (Smalltalk-76: xmsmall.dsk as a Diablo 44, with twice the space, and its
         first screen arranged and saved in xmsmall.boot; see "How setup makes the disks, and why")
       - makes st80.dsk44 (Smalltalk-80: asprstlk.dsk as a Diablo 44, nothing else changed; asprstlk.dsk
         has too little room to save an image)
       - writes VMEM, ALLDEFS and st8.al into st72rb/ (from animation.dsk)
     The steps on the Alto are typed by autotype: spinel/autotype when it has been compiled, otherwise
     ruby autotype.rb (--ruby makes it use CRuby anyway).
     small.sv is saved so that RESUME shows "Welcome to SMALLTALK [May 5]"; asmall.sv so that RESUME
     runs init and shows "SHAZAM at your service".

     About SHAZAM: the SHAZAM on animation.dsk does not get as far as init on altorb as it is. setup adds
     the following; the aim is something that runs and can be used, not a faithful historical copy.
       - fixes made by imagining how things were at the time (shazamfix.sm, required; also a fix to the
         ADISP source of the animation SMALLTALK (setup/adisp-fix.diff: the window boundary comparisons
         and the restoring of a window's top and bottom bounds), and restoring vmem)
       - extensions that make some functions easier to use (shazamtweak.sm; the move and select
         operations, among others)
       - to make room in memory, building it up from AALLDEFS: ALLDEFS without the editor (edit, fix)
         and classprint to showev (show). In the narrow text window of SHAZAM they scroll out of sight
         and are of no use; this leaves about 2000 more words free than ALLDEFS. filout uses showev, so it
         does not work in SHAZAM either
     To leave out the extensions, use --no-tweak.

     To make only some: name them (st72, shazam, pygmalion, st74, st76, st80, st72rb). What is fetched shrinks accordingly
       ruby setup/setup.rb shazam          only SHAZAM
       ruby setup/setup.rb st72 st76       Smalltalk-72 and Smalltalk-76
     Without network access: copy the ROM folder of Contralto2 or ContrAlto here (same layout: AltoI/,
     AltoII/, ACSOURCE.NEW) and the disks from Contralto2's Contralto/Disks folder, then run setup (it
     does not download what is already here).

  3. Run (spinel/altospin works the same way as ruby altorb.rb)

     Smalltalk-72:
       ruby altorb.rb st72.dsk --cmd "RESUME SMALL.SV"
     In the "Welcome to SMALLTALK" window, type 3+4 and press Down arrow (doit): 7.

     SHAZAM:
       ruby altorb.rb shazam.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" --cmd "RESUME ASMALL.SV"
     init runs by itself: "SHAZAM at your service" appears in the text window at the bottom. With the
     mouse there, movie 5 Down arrow, then a name (e.g. ball) Down arrow opens a movie window at the left. It runs at the real machine's speed (F11: full speed).

     Pygmalion:
       ruby altorb.rb pygmalion.dsk --cmd "RESUME PYGMALION.SV"      (or PYG620.SV)
     Pygmalion initializes itself and draws its menu and windows (see docs/pygmalion.md).

     Smalltalk-74:
       ruby altorb.rb --state st74fix.state --clock-year 1977
     The screen of October 6, 1977 comes back, with the menu repaired (see docs/st74.md; the screen as
     it was saved, menu broken: ruby altorb.rb st74.dsk --xm --cmd "resume ooze.sv").

     Smalltalk-76:
       ruby altorb.rb xmsmall.dsk44 --cmd "resume xmsmall.boot"
     (About half the real machine's speed with CRuby; spinel/altospin is recommended. See "Alto II XM and
     Smalltalk-76".)

     Smalltalk-80:
       spinel/altospin st80.dsk44 --cmd @load.cm@
     (@load.cm@ runs fillram, which loads Smalltalk-80's microcode, then d80load alto.im. Smalltalk-80
     runs almost entirely in microcode, so CRuby reaches only about a twelfth of the real machine's speed;
     use spinel/altospin. See "The 3K control RAM and Smalltalk-80".)

     st72rb (bonus; Smalltalk-72 without an emulator):
       cd st72rb
       ruby run_st72.rb VMEM ALLDEFS st8.al

     The 1975 OS (st72.dsk, shazam.dsk) asks for the date, and the date (now) is typed for it
     automatically (the newer OS on xmsmall.dsk44 does not ask, so nothing is typed). Without --cmd it
     stops at the Executive, where you can type. Until the automatic typing is done, the window ignores
     keys and the mouse, and its title says "please wait".


* How setup makes the disks, and why

  - Two disks (st72.dsk and shazam.dsk)
      One Diablo 31 pack has hardly any room for two saved images (.sv, 257 pages each) and both
      SMALLTALKs. Apart, each has a few hundred pages free, for saving your own image under another
      name or keeping SHAZAM movies. The animation executable also keeps its original name, SMALLTALK,
      so the steps of the time (SMALLTALK after RAMLOAD, RESUME ASMALL.SV) work as they are.

  - Both SMALLTALKs are built from the sources of the time
      So that each executable agrees with its sources. Where a fix is needed (ADISP), the source is
      fixed, and only the differences are kept (setup/adisp-fix.diff). Built from the unfixed sources,
      the result is the SMALLTALK of animation.dsk byte for byte, so everything apart from the fix is as
      it was. The plain SMALLTALK is the original executable byte for byte too. setup checks each
      executable it makes by its SHA-256.

  - Only what is needed is assembled
      animation.dsk still has the .BR files made during its build. 41 of them are byte for byte what
      ASM makes from the sources now (SHIPPED_BR in setup/patches.rb; they are checked before use), so
      they are kept; the others differ a little and are made again. When both disks are made, the
      second build uses the .BR files of the first (the shared modules come out the same from both).
      The result is the same as assembling everything, and it takes about 10 minutes with CRuby.

  - SHAZAM is built up from AALLDEFS
      SHAZAM's text window is narrow, so the editor (edit, fix) and show scroll out of sight and are of
      no use there. Built up without them, from AALLDEFS, it has about 2000 more words of memory, which
      keeps menus and file handling from running short. filout does not work in SHAZAM as a result
      (keep your work with SHAZAM's movieout).

  - The Smalltalk-72 manual's examples go on st72.dsk
      So that the manual's filin lines (filin 'boxes' and so on) work as written.

  - The first screen of Smalltalk-76 is arranged and saved
      Resumed as it comes, xmsmall.boot draws only the frames of its windows, with nothing in them; the
      workspace (UserView workspace) overlaps the browser, and the dialog window still shows someone's
      earlier work. setup widens the workspace over the right half (its title tab off the screen) and
      scrolls it until the XEROX heading is near the top, shows the browser's lists with nothing chosen,
      switches the method sources from Phylum on the network to Smalltalk.Sources.5.5k on the disk (the
      recipe in the image's own workspace; otherwise the browser shows only decompiled methods), and
      saves with user quit in the dialog window. What follows quit in that expression runs at every
      resume, so it redraws the windows from the bottom up (a Smalltalk-76 window's show draws only its
      frame) and puts the dialog window back to "Welcome to Smalltalk" with user releaseMessage. The final user
      restart drops the dialog window's evaluation (starting over from user run, as at startup), so
      the value of the expression (nil) is not printed. The pack
      becomes a Diablo 44 because xmsmall.dsk (Diablo 31) has almost no room for new files (its
      free-page table claims 1 free page; a few hundred are really free; as a Diablo 44, about 6000).

  - The mouse buttons are left = red, right = yellow, middle = blue
      Yellow is the menu for what is selected (Smalltalk-76's doit, for one): today's right click. Blue
      acts on the window itself (move, frame, close), so it goes to the harder-to-press middle button.
      On a mouse without a middle button, Alt+right click (Cmd+right click on a Mac) is the middle
      button (blue). --buttons alto gives the Alto's order (left = red, middle = yellow, right = blue).

  - The original files are not changed
      animation.dsk and xmsmall.dsk are used through copies; AALLDEFS, the fixed adisp.sr and the like are made by setup
      on the spot (Xerox's files are not included). The same inputs give the same disks with CRuby and
      with Spinel.


* Contents

  altorb.rb         the program (SDL2 window)
  setup/            setup.rb ("Getting started") and what it uses
                      make.rb          the steps that make each disk (shared with spinel/setupspin.rb)
                      patches.rb       the changes to the copy of animation.dsk (VMEM, adisp.sr, AALLDEFS, .BR)
                      adisp-fix.diff   the fix to the ADISP source (adisp.sr); only the differences
                      shazammenus.rb   makes SHAZAM's menu pictures from shazammenus.txt
                      shazammenus.txt  the menu pictures (edit the pixels and run setup again)
                      shazamfix.sm     fixes SHAZAM needs (init does not get through without it)
                      shazamtweak.sm   extensions that make SHAZAM easier to use (loaded by default; --no-tweak)
                      pygmalion.rb     Pygmalion: the transcription -> Smalltalk-72 text, its changes (with
                                       reasons), PALLDEFS and PYGFONT.AL
                      pygenv.txt       Pygmalion's surroundings (turtle words, the start, nofiles)
                      pygfactorial.txt the factorial example (the code printed in the dissertation)
                      BUILD.CM         the build steps of the plain SMALLTALK (not on animation.dsk)
                      ABUILD.CM        the build steps of the animation SMALLTALK (not on animation.dsk)
  docs/             manuals, in English and Japanese (pictures in docs/img/; readable with the pictures
                    on GitHub or in an editor's preview):
                      st72.md / st72_ja.md      Smalltalk-72
                      st76.md / st76_ja.md      Smalltalk-76
                      st80.md / st80_ja.md      Smalltalk-80
                      shazam.md / shazam_ja.md  SHAZAM
                      pygmalion.md / pygmalion_ja.md  Pygmalion
                      st74.md / st74_ja.md  Smalltalk-74
  pygmalion/source/ the transcription of the listing of Pygmalion (kept as received; see its README.md)
  st72samples/      examples from the Smalltalk-72 manual ("Examples from the Smalltalk-72 manual")
  st72text.rb       converts Smalltalk-72 programs written on your machine to Alto characters (and back)
  fetch.rb          fetches the ROMs and the disks (animation.dsk, xmsmall.dsk from Contralto2;
                    asprstlk.dsk from Humberto Naves's alto_files); fetch_list.rb is the list it uses
  autotype.rb       types steps without a window and writes the disk; runs on CRuby and on Spinel
                    (the work itself is AutoType.run in alto_autotype.rb)
  run_headless.rb   runs without a window, for testing
  altofs.rb         puts files into and gets files from a disk image
  patch_copy.rb     fixes the bug in COPY. on a disk
  alto.rb           the Alto itself (Nova instructions, disk, display, interrupts, clock)
  alto_screen.rb    draws the screen in the window
  alto_kbd.rb       the Alto keyboard layout
  alto_typist.rb    automatic typing (shared by altorb, altospin and autotype)
  alto_view.rb      window, keys and mouse
  sdl_view.rb       SDL2 calls
  SDL2.dll          SDL2 for Windows (x64, 2.32.10; README-SDL2.txt)
  alto_display.rb   bitmap and PNG
  alto_text.rb      converts between Alto characters and readable UTF-8 symbols
  snap.rb           saving and restoring the state (.snap; CRuby-only Marshal format)
  core_state.rb     reading and writing state files (.state), shared by the CRuby and Spinel versions
  disasm.rb         disassembler (for investigation)
  ucode.rb          the microcode level (for RAMLOADed microcode and the Alto II ROM; a port of Contralto2's CPU)
  urom.rb           reads the microcode ROMs (Alto I and Alto II)
  udis.rb           microinstruction disassembler (for investigation; ruby udis.rb ram.bin 0 1777)
  hle_anim.rb       performs NLRGCODE's TRANS, GLUE, VORK and VSTORE directly in Ruby
  hle_check.rb      checks hle_anim.rb against running the microcode (for investigation)
  xm_check.rb       on an Alto II XM, checks the Nova level against the Alto II ROM microcode, instruction by instruction
  spinel/           the native version compiled with Spinel (ahead-of-time Ruby; spinel/readme.txt)
  st72rb/           bonus: runs Smalltalk-72 in Ruby without the emulator (st72rb/readme.txt)
  android/          altorb for Android (altospin built as an app, with the setup inside; android/readme.txt)


* Other ways to use it

  - Only the Executive

       ruby altorb.rb st72.dsk

     The date is typed automatically (for the 1975 OS). Type ? and Enter for a list of files (press a key at "More??").
     The Executive's own commands are only ?, TYPE, DELETE, DIAGNOSE and VERSION; anything else is the
     name of a program on the disk (SMALLTALK, ASM, BRAVO, COPY, ...).

  - Building it up from ALLDEFS yourself (what setup does to make small.sv)

       ruby altorb.rb st72.dsk --cmd SMALLTALK

     When SMALLTALK has started (the screen is still the OS's), type these lines, each with Enter:

       to filin x (:x. CODE 16)
       filin "ALLDEFS

     When ALLDEFS has finished scrolling past and stops:

       junta

     Before junta, lines are read by the OS line reader, so a line ends with Enter (RETURN).
     After junta the Smalltalk reader takes over, and doit is the Down arrow (LF).

     To save it as setup does (with Down arrow):

       disp clear. disp <- version. file 'small.sv' save.

     version holds "Welcome to SMALLTALK [May 5]". The period at the end keeps the value of save (false)
     from appearing after RESUME.

  - A window twice as large

       ruby altorb.rb st72.dsk --cmd "RESUME SMALL.SV" --scale 2


* Options

  ruby altorb.rb [DISK] [options]

    DISK                  disk image (default st72.dsk)
    --snap FILE           start from a saved state (.snap)
    --state FILE          start from a state file (.state; the same format as the Spinel version)
    --cmd "COMMAND"       a command typed into the Executive after booting; may be given more than once
                          (each later one about 30 million instructions after the previous, to wait for
                          the restart after RAMLOAD). Until the last one is typed, keys and the mouse are
                          ignored (the window title says "please wait")
    --clock-year YEAR     with --state (or --snap): set the OS clock to now, in the year YEAR. The OS
                          gets the time from the network, which altorb does not have; Smalltalk-74's
                          clock knows only 1977 (--clock-year 1977)
    --date "mm/dd hhmm"   the date typed at boot (default: now). Only the 1975 OS (st72.dsk, shazam.dsk)
                          asks for the date, so other OSes get none (unless --date is given)
    --buttons alto        the Alto's button order (left = red, middle = yellow, right = blue)
    --scale N             window scale (default 1). The window can be resized, maximized or
                          made full screen; the screen is drawn at a whole-number scale
                          (1x, 2x, ...) in the middle, with black around it
    --no-save             do not write disk changes back on exit
    --full-speed          start at full speed (as fast as this computer runs it) instead of the real
                          machine's speed (60 fields/s, the default); F11 toggles either way.
                          While the date and --cmd are being typed, it always runs at full speed
    --xm                  run as an Alto II XM (automatic for newer OSes; see "Alto II XM and Smalltalk-76")
    --alto1               run as an Alto I even when the disk says Alto II XM
    --3k                  give the Alto II XM the 3K control RAM (automatic when the disk has fillRam.run;
                          see "The 3K control RAM and Smalltalk-80")
    --gpu                 draw with the GPU renderer (default: CPU only; see "Drawing")
    -h                    show the usage


* Keys and mouse

  PC keys go to the same positions on the Alto keyboard. SMALLTALK (and the OS) decode the keys
  themselves.
    Left arrow      the Alto arrow key (types a left arrow); Shift+Left arrow gives an up arrow
    Down arrow      LF (doit in Smalltalk)
    Enter           RETURN
    F1 / F2 / F3    the blank keys at the right edge (top, middle, bottom)
    Caps Lock / F4  LOCK (toggles on each press)
    F5-F9           the five-finger keyset (F5 is the leftmost, F9 the rightmost, as in ContrAlto)
                    Smalltalk reads it at mem 0177030 (the bit of a pressed key becomes 0)
    ESC             passed through as the Alto ESC key
    Alt+V           types the clipboard text by pressing the keys in turn
                    (Cmd+V on a Mac; Shift+Insert also works; UTF-8 symbols become Alto characters;
                    a line break is Return, a full-width ！ is the doit, the LF key, and a line break
                    right after it is not typed)
    Alt+C / Alt+X   Smalltalk-72 and SHAZAM: starts / stops text capture. While it runs, the
                    characters and strings written to a dispframe (what you type, the results) are
                    copied to the clipboard as readable UTF-8 (Cmd on a Mac; the window title shows
                    "capturing text")
                    Smalltalk-76: Alt+C copies the text last copied or cut there (copy / cut in the
                    yellow-button menu) to the clipboard, once; Alt+X does nothing. Alt+V and Alt+C
                    use the symbols of docs/st76.md (↪ ◦ ⇑ ...)
    F11             toggles between the real machine's speed (60 fields/s, the default) and full
                    speed (while throttled, the window title shows "real speed (F11: full speed)";
                    this is ContrAlto's "Throttle Framerate at 60 fields/sec")
    F12             saves this moment to alto.snap and alto.state (+ alto.state.dsk)
                    (resume with --snap alto.snap or --state alto.state; the Spinel version reads .state)
  Mouse: left = red, right = yellow, middle = blue (also Alt+right click, Cmd+right click on a Mac)
         --buttons alto gives the Alto's order (left = red, middle = yellow, right = blue)

  The Alto cursor is drawn as on the real machine (and in ContrAlto): ORed into the display data,
  in the ink colour of its line (black on a normal band, white on an inverted band), not XORed.

  Notes:
    - The PC's _ (Shift+-) gives a high minus in SMALLTALK, not a left arrow (as on the original
      keyboard). Type the left arrow with the PC's Left arrow key.
    - Text capture follows the display routine of Smalltalk-72 (DODSP in DSPCH.SR), so it does not
      work in Smalltalk-76, Smalltalk-80 or other programs.


* Drawing (CPU or GPU)

  - By default the window is drawn with the CPU only (SDL's software renderer), because the GPU
    renderer fails on some systems. --gpu asks for the GPU renderer (falling back to software if
    it is not available).
  - A frame identical to the last one shown is not drawn again, so a still screen costs almost
    nothing. In our measurements at the real machine's speed (SHAZAM's movie running), drawing
    took about 6% of one core with either renderer. At full speed, or with a screen that changes
    every frame, the GPU renderer is faster: about 4-9% more fields per second at --scale 1 and
    11-13% at --scale 2 (compared with Mesa's CPU OpenGL; a real GPU should do a little better).
  - The host's mouse pointer is hidden over the window, since the Alto draws its own cursor.
    Under WSLg (Linux windows on Windows) hiding is known to be ignored, so the host's pointer
    stays visible there; this is a limitation of WSLg.


* Exiting and writing the disk back

  - Close the window to exit.
  - If the disk was written, the changes go back to the DISK file. The first time only, the
    original file is kept as DISK.bak, and a small window says so.
  - With --no-save, if the disk was written, a small window asks whether to write the changes
    back after all ("Write back" or "Discard"; Return and Esc choose Discard).
  - When started with only --snap (or --state), the original .dsk is not touched: the disk held in
    the state is written to "<snap name>.dsk" (e.g. alto.dsk for alto.snap or alto.state).




* Exchanging files (altofs.rb)

  Close the emulator first (do not change a disk image while it is running).

    ruby altofs.rb st72.dsk ls                     list the files
    ruby altofs.rb st72.dsk get ALLDEFS .          get ALLDEFS into this folder
    ruby altofs.rb st72.dsk get ALLDEFS out/       get it into the folder out
    ruby altofs.rb st72.dsk put MY.SM              put MY.SM on the disk (replacing one of the same name)
    ruby altofs.rb st72.dsk put local.txt MY.SM    put it under another name
    ruby altofs.rb st72.dsk rm MY.SM               delete
    ruby altofs.rb st72.dsk mv OLD.SM NEW.SM       rename (the pages stay where they are)
    ruby altofs.rb st72.dsk df                     free pages
    ruby altofs.rb st72.dsk same vmem ovmem        compare two files
    ruby altofs.rb st72.dsk inplace ov.bin vmem    rewrite a file's contents without moving it on the disk
                                                   (same size only)
    ruby altofs.rb xmsmall.dsk to44 xmsmall.dsk44  make a Diablo 44 copy of a Diablo 31 pack
                                                   (twice the space; the free-page table is rebuilt)

  Files written by put get the current time (or SOURCE_DATE_EPOCH, when it is set).
  Text put on the disk should use Alto characters and CR line ends. A program written in an editor with
  the symbols of the manual (☞ ← ⇒ ⇑ ∢ ☺ ⦂ ⒮ ≤ ≥ ≠ ¯ ? and so on) is converted with st72text.rb. The integer
  operators ○+ ○* ○- ○/ may also be written as one character, ⊕ ⊛ ⊖ ⊘ (topc writes them that way). A
  full-width ！ at the end of an expression becomes the Down arrow (doit). ASCII characters that the Alto
  shows as symbols (" _ ! % & @ ~) are refused, so that nothing is mistaken:
    ruby st72text.rb toalto MY.txt MY.SM
    ruby st72text.rb topc MY.SM MY.txt            (the other way, to read a file taken from the disk)
  To make a system file such as ALLDEFS readable so that it converts back byte for byte, use alto_text.rb:
    ruby alto_text.rb ALLDEFS                          -> ALLDEFS.disp.txt

  Example: put a source written on your machine on the disk and read it into Smalltalk
    ruby st72text.rb toalto MY.txt MY.SM
    ruby altofs.rb st72.dsk put MY.SM
    ruby altorb.rb st72.dsk --cmd "RESUME SMALL.SV"
      (in the window) filin 'MY.SM'   Down arrow

  st72.dsk has about 440 free pages and shazam.dsk about 330 (a SHAZAM movie takes 2-4 pages, a saved
  image (.sv) 257). For more, delete SMALLTALK.BS and SMALLTALK.BM (used only by Swat, the debugger):
  60-80 pages.


* Examples from the Smalltalk-72 manual (st72samples/)

  Programs from the Smalltalk-72 Instruction Manual of 1976 that were found to run on the 1975 version
  on st72.dsk. The manual itself is not included; it can be read at:
    https://bitsavers.org/pdf/xerox/smalltalk/Smalltalk-72_Instruction_Manual_Mar76.pdf
  The files are named as in the manual's filin lines (filin 'boxes' and so on). They are UTF-8 text
  written with the manual's symbols (st72text.rb converts them to Alto characters).

    boxes         box (the joe the box example, p.17-23), square, and place for turtle
    added         what the 1975 version lacks: point (and mp), max and min for numbers, button (with
                  no number: any button), goto taking a point, hide, corner, moveto and growto for
                  dispframes, length for obsets, sched. The manual's "Added" notes. Also a fix for
                  printing floats (the original fprint shows 0.1 as 0.0:, miscounting the digits at
                  exact powers of ten). Load it before
                  the others (except boxes)
    turtlefns     A Few Sketching Tricks (p.36-39): dragon, hil, squig90, squiggle, draw, rubberband,
                  brush, cobweb and others. After added
    xyfns         rectangle (p.40, p.92-). After added
    xydic         xydic (p.94-). After added and xyfns
    xfer          xfer and copym (p.87-88)
    window        windows with sched and window (p.102-). After added
    loopless      windows with Loopless Scheduling (p.107-), instead of window. After added
    paragraph     A Sample Text Editor (p.110-). After added and loopless
    polygons      Class of Polygons (p.26): poly and polygon. The parts the manual leaves out as "the
                  same as box" are taken from box. After boxes
    polygonmenu   Boxes as Menus (p.32-35): polygonmenu, and polygon taking a position. After boxes
    link          A Smalltalk Class Example (p.55): link and hp
    payment       Figuring the Amortization of Loans (p.84-86): report, demand, $ for floats,
                  payment, stringof (p.87). $ is Ctrl+4
    commander     Commander Turtle (p.96-97): colorframe and commander
    control       Control Classes (p.98-100): if, makelist, Boolean, while, event, until
    simpula       "Simpula" (p.117-120): EventNotice, SQS, blob, and Simpula itself. After
                  Simpula schedule blob, repeat (Simpula activate) runs it (stop with ESC)
    hospital      A Simple Hospital Simulation (p.121-): department, patient, dept, routine135 and
                  the rest, from the LivelyWeb version at the end of the manual. After simpula. It
                  replaces rand, so run blob before reading it
    spacewar      not from the manual: the Smalltalk-71 Spacewar (Alan Kay) moved to Smalltalk-72. Both
                  the drawings (ship, flame, torpedo, explosion) and the structure (the procedures
                  moveship, display, crash, explore and the rest, and the classes for the ships and
                  torpedoes) follow the original. Needs nothing else

  setup puts all of them on st72.dsk. To put one there again after changing it:
    ruby st72text.rb toalto st72samples/window.txt window
    ruby altofs.rb st72.dsk put window

  Example (after RESUME SMALL.SV; end each line with the Down arrow):
    filin 'boxes'
    ☞joe ← box
    joe grow 50
    joe turn 30
    joe is ?
    joe⒮size                ⒮ is Ctrl+S
    filin 'added'
    filin 'turtlefns'
    ☺ erase home up. dragon 8


* Restoring vmem

  When SMALLTALK starts, it reads vmem on the disk as its first world. To build up from ALLDEFS,
  vmem must be the same as the distributed ovmem. setup has restored it on st72.dsk and shazam.dsk.

  - With another vmem (such as the one on animation.dsk as distributed), the world left in it starts.
    Its own filin turns the screen off as if it read ALLDEFS, but the definitions do not get in:
    after junta, that old world runs (a version line changed in ALLDEFS does not show). With filin
    defined as below, the reading stops at the line "false<-falseclass." with "symbol has no value.".
  - The distributed ovmem has no filin. Define it as "to filin x (:x. CODE 16)" first, then type
    filin "ALLDEFS. Defining anything else before that (such as "foo<-3) breaks the building: it
    falls into Swat ("Break at 0"; the same in altorb, palo, Interim and ContrAlto).

  For other disks:

    Check:
      ruby altofs.rb DISK same vmem ovmem

    If they differ, restore it in one of these ways.

    (a) with altofs:
      ruby altofs.rb DISK get ovmem ovmem.bin
      ruby altofs.rb DISK inplace ovmem.bin vmem

    (b) with the OS of the time (fix COPY with patch_copy.rb first):
      DELETE VMEM
      COPY VMEM <- OVMEM
      Y

    (c) inside Smalltalk (after junta; one line at a time with Down arrow):
      "o<-file 'ovmem'. "v<-file 'vmem'.
      for i to 72 (for j to 512 (v<-o next)). v close. o close.


* Using COPY (patch_copy.rb)

  COPY. on the disk (1975-09-20) has a bug in its file reading and writing: depending on the order of the
  directory, it misreads the directory and falls into Swat. Fix it with (close the emulator first):

    ruby patch_copy.rb st72.dsk

  Use (in the Executive):
    COPY X.SM <- ALLDEFS
  At the end it asks "Ready To Boot? Type Y:"; type Y. The Alto restarts and returns to the Executive.
  Type <- with the PC's Left arrow key.


* Rebuilding SMALLTALK

  setup has built it once. To try changes to the .SR files and the like, use a copy of st72.dsk, on
  which setup has left BUILD.CM (it starts by deleting SMALLTALK and the .BR files).

    Windows:        copy st72.dsk build.dsk
    macOS / Linux:  cp st72.dsk build.dsk
    ruby altorb.rb build.dsk --cmd "@BUILD.CM"

  ASM assembles about 50 .SR files, and CONCAT and BLDR make SMALLTALK. It takes 5-6 minutes with CRuby
  (about 10 seconds with altospin). It is done when BLDR prints "43127 is the first unused word" (it also
  prints "1 UNDEFINED EXTERNALS", but the result is the original executable).
  Get and put the .SR files with altofs.rb. In the Executive a command file is run with @ and its name;
  the closing @ of the full form (@BUILD.CM@) may be left out at the end of the line.

  The animation version can be rebuilt in the same way on a copy of shazam.dsk (ABUILD.CM; about 60
  files to assemble, about 8 minutes with CRuby):
    ruby altorb.rb build.dsk --cmd "@ABUILD.CM"


* Running without a window (autotype.rb, run_headless.rb)

  autotype.rb types steps, waits for each to finish before the next, and writes the disk at the end.
  setup uses it. It runs on CRuby and, compiled with Spinel, as spinel/autotype; the same steps give the
  same disk.

    ruby autotype.rb DISK OUT STEP...

    STEP:
      TEXT@N     type TEXT (\r = RETURN, \n = LF, _ = <-), run at least N fields, then until the typing
                 is done and the display has stayed on for 300 fields
      ?NAME@N    run until the file NAME exists on the disk, then N more fields
                 (a file that is there from the start lets it go on at once: wait for a new one)
      @N         just wait
    OUT is never overwritten. Booting and the first 300 fields come before the first step.

    Example (type the date, RESUME, type 3+4, and save):
      ruby autotype.rb st72.dsk out.dsk '12/12 1200\r@300' 'RESUME SMALL.SV\r@1500' '3+4\n@300'

  run_headless.rb is a testing tool that handles its arguments in order:
    a number   run that many instructions
    xxx.png    save the screen at that moment as PNG
    otherwise  keystrokes (\r = RETURN, \n = LF, _ = <-)
  Nothing is written back to the disk.

  Example (RESUME and doit 3+4):
    ruby run_headless.rb st72.dsk 6000000 "12/08 1200\r" 6000000 "RESUME SMALL.SV\r" 15000000 "3+4\n" 5000000 st.png


* The animation SMALLTALK and SHAZAM (running on RAMLOADed microcode)

  The animation version loads NLRGCODE.MB (1022 words of microcode) into the control RAM with
  RAMLOAD, and runs after the Alto restarts. After the restart, the emulator microcode is the one
  in RAM, and instructions that are not in the ROM (TRANS, GLUE, VSTORE, VORK, MMUL, ...) become
  available.

  altorb runs at the "microcode level" only for those (ucode.rb, a port of Contralto2's
  CPU; the ROM images are in ROM/, see "Requirements").
    - ordinary Nova instructions still run at the fast Nova level
    - an instruction that is not in the ROM runs the RAM microcode, one microinstruction at a time
    - the frequent TRANS, GLUE, VORK and VSTORE are performed directly by Ruby code that was checked
      against running the microcode (hle_anim.rb, only for NLRGCODE). Device time still advances by
      the number of cycles the microcode would take, so the work done per field matches running
      the microcode
  It follows the behaviour of the Alto I ROM (Contralto2's SystemType = Alto I).


  On shazam.dsk:
    - the animation executable SMALLTALK (and .BS, .BM): setup builds it from the
      sources of the time with ABUILD.CM, with the ADISP source (adisp.sr) fixed by setup/adisp-fix.diff
      (the window boundary comparisons and the restoring of a window's top and bottom bounds). Built from
      the unfixed adisp.sr, ABUILD.CM gives the SMALLTALK of animation.dsk byte for byte
    - after RAMLOAD, type SMALLTALK to start the animation version
    - asmall.sv was made by setup and has SHAZAM loaded

  The steps setup types, if you type them by hand (in the Executive; after RAMLOAD the Alto restarts by
  itself):

      @a@                                the same as RAMLOAD/N NLRGCODE.MB/F 20/S 0/V (written in the
                                         file a. on the disk; after RAMLOAD the Alto restarts)
      SMALLTALK
    Until junta, each line ends with Enter:
      to filin x (:x. CODE 16)
      filin "AALLDEFS                    wait until it has finished and stopped
      junta
    From here, each line ends with Down arrow (LF). Type a line only after the previous one has
    finished (keys typed while it is busy are lost or mixed into the line):
      mem 0161 <- mem 0155 <- mem 074.   type these two lines by hand (they do not work through filin)
      expand 0
      filin 'shazam.sm'
      filin 'shazamfix.sm'
      filin 'shazamtweak.sm'             (the extensions; skip it if you do not want them)
      disp clear. file 'asmall.sv' save ? () init.
    ? is typed for the conditional (it shows as a double arrow). save answers the file while saving, so
    ? () ends the line there; resumed, it answers false, and init runs: RESUME ASMALL.SV shows "SHAZAM at
    your service". The world after init cannot be saved (resuming it fails), so init runs at each resume.
    <- is the PC's Left arrow key (the PC's _ key types a different character, a macron).

  Quick start (after setup):

    ruby altorb.rb shazam.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" --cmd "RESUME ASMALL.SV"

    init runs by itself ("SHAZAM at your service"). With the mouse in the text window at the bottom, movie 5 Down arrow, then a name (e.g. ball) Down arrow opens a
    movie window at the left. Use it as the SHAZAM manual (docs/shazam.md) describes. It runs at the
    real machine's speed (F11: full speed).

  Checked:
    - with the ROM microcode and with the RAM microcode (NLRGCODE), the Nova level was compared
      instruction by instruction: registers and memory agreed over millions of instructions of the OS and
      Smalltalk
    - RAMLOAD -> restart -> RESUME ASMALL.SV (init runs) -> movie 5 -> copy opens a cel window
  Speed: where the animation instructions are used a lot, it is slower than usual (still as fast as the
  real machine or faster).


* Good to know

  - It starts at the real machine's speed, so that animations and the feel of the system are those
    of the time. F11 (or --full-speed) gives full speed, as fast as your computer runs it. How much
    faster than the real machine (60 fields/s) depends on the CPU. As a guide, SMALLTALK-72 right
    after RESUME SMALL.SV, run without a window by spinel/bench (bench.rb with CRuby):
      on one core of an Intel Xeon at 2.1 GHz (a cloud machine shared with others, so the numbers
      vary by 10-20% from run to run; Ruby 3.3; about 3,900 MIPS in the total rating of the 7-Zip
      benchmark "7z b -mmt1"):
        altorb (CRuby)        about 400 fields/s, about 7 times the real machine
                              (fewer with SHAZAM's movie window open)
        altospin (Spinel)     about 14,000 fields/s, about 230 times the real machine
      on a small notebook PC with an 11th-generation Core i7 (i7-1195G7, about 3,800 MIPS in the
      same 7-Zip benchmark):
        altospin (Spinel)     about 12,800 fields/s; about 11,900 with its window, at full speed
    The ratio between the two (altospin about 35 times CRuby) changes less from computer to computer.
    The times given in this file were all measured on the cloud machine above. Running "7z b -mmt1"
    on your PC and comparing the total rating (the third number on the Tot line) gives a rough ratio
    of speeds; the emulator's speed can still differ by about 20% between CPUs of the same rating.
    altospin --stats prints the fields per second on your computer when you close it.
    Programs that time themselves with the Alto clock (mem 280) see the real time pass, so their
    speed does not depend on this.
  - Key presses and releases (typed, pasted, or from --cmd) go through a queue and reach the Alto
    one change at a time, at least 2 fields apart, and a key is held for at least 2 fields.
    SMALLTALK-72's keyboard routine (GCHAR) is called 60 times a second by an interrupt and takes
    only one change per call, the first one in scan order. If two changes are waiting,
    they are taken in scan order: "ball" would come out as "abll", and a pasted " (Shift+') as ' (the '
    key is scanned before Shift). So when GCHAR is in memory, the next change waits until GCHAR has
    taken the previous one (its saved state equals the keyboard). If it takes nothing for 2 s
    (SMALLTALK is busy, or no longer running), changes go on by timing alone until it catches up.
    The interrupt puts each character into a queue of 64 words, which SMALLTALK reads when it wants a
    character. While SMALLTALK is busy (evaluating, or reading a file with filin), the queue fills,
    and once 63 characters are waiting, further ones are thrown away: a long paste would lose
    characters here and there. So while 48 or more characters are waiting, no key press goes out
    (ESC still does: the interrupt looks at it before the queue). If the queue does not empty for
    10 minutes, SMALLTALK is taken as no longer reading, and keys go on.
  - At full speed it keeps using the CPU even when no key is pressed. Throttled to the real
    machine's speed, it sleeps in the spare time.
  - Normally no ROM or microcode runs: everything runs at the Nova instruction level. Only
    instructions that go to RAMLOADed microcode, and (on an Alto II XM) BITBLT and the
    instructions the Alto II ROM sends to RAM, run at the microcode level.


* Alto II XM and Smalltalk-76

  altorb reads the version of the OS that the disk boots (the same numbers the Executive shows
  as "OS Version 20/16") before booting, and runs as an Alto II XM (an Alto II with extended
  memory) when it is newer than OS 12, or when the disk is a Diablo 44 (.dsk44). The OS of 1975
  on the SMALLTALK-72 disks (animation.dsk and others) has no version number, and OS 12 and older
  run as an Alto I, which the SMALLTALK-72 microcode (RAMLOAD) needs. --xm and --alto1 override
  the choice. (Disks with OS 18/16 or 20/16 need the Alto II: their Executive uses BITBLT.)
    - memory is 4 banks of 64K words; 177740-177757 are the per-task bank registers
    - VERS answers 30003 (Alto II XM); XMLDA and XMSTA (reading and writing another bank)
    - BITBLT, and instructions that go to RAM microcode, run the Alto II ROM microcode (ROM/AltoII)
      as it is (with Alto II memory timing, XMAR, and the SWMODE of a 2K-ROM machine)
    - the display bitmap is read from the display task's bank (Smalltalk-76 puts it in bank 1)

  Example: run Smalltalk-76 (xmsmall.boot on xmsmall.dsk44, made by setup):

    ruby altorb.rb xmsmall.dsk44 --cmd "resume xmsmall.boot"

  When the Executive appears, resume xmsmall.boot is typed for you (typing it yourself works the
  same; bootfrom xmsmall.boot also works). It starts from the screen setup arranged (the workspace
  on the right, the browser in the middle, the dialog window at the top left). The original
  xmsmall.dsk (Diablo 31) runs too, but has little room for new files and its screen is not arranged.
  When Smalltalk's windows appear, select windows with the mouse and use it.
  CRuby only reaches about 20-30 fields/s (less than half the real machine), so the Spinel version
  (spinel/) is recommended (about 700-950 fields/s with a window at full speed; F11 or --full-speed).

  Tips (from "How To Use the Smalltalk-76 System", 1979; checked here):
    - the dialog window at the top left (Welcome to Smalltalk ...): move the mouse in and press a
      button, type an expression and the Down arrow key (LF = doit).
      e.g. 3 + 4 Down arrow -> 7, 30 factorial Down arrow -> 265252859812191058636308480000000
      Its text is not editable; the mouse only activates it.
    - code windows (UserView workspace on the right, the browser's code pane, ...): type an
      expression, press ESC (selects what you just typed), then doit from the right (yellow)
      button menu. The value is inserted right after the expression. You can also select by
      dragging with the red (left) button. An expression ending with a period is evaluated for
      effect only (no value is inserted).
    - to quit: user quit Down arrow in the dialog window. The current environment is written to
      xmsmall.boot and you return to the Executive. Next time, resume xmsmall.boot (or bootfrom
      xmsmall.boot) continues where you left off
    - mouse: left = red (select), right = yellow (edit menu), middle = blue (window menu; also
      Alt/Cmd+right click)

  Notes:
    - the Smalltalk-76 state can be saved with F12 (alto.snap and alto.state; the Spinel version
      reads .state)
    - Smalltalk-76 writes its image (xmsmall.boot) only when you quit it (user quit, or quit in
      the background menu). Closing the window without quitting leaves the image as it was at the
      last quit. To start again from setup's screen, delete xmsmall.dsk44 and run
      ruby setup/setup.rb st76 (or copy xmsmall.dsk44.bak back, if it is there)
    - there is no Ethernet, Trident disk or sound
    - banks: the emulator (task 0) runs in its own normal bank; the disk uses the banks of the
      sector task (4) and the word task (14); the display uses the word task (9). The DCB chain,
      the cursor and other fixed locations are in bank 0




* The 3K control RAM and Smalltalk-80

  The Smalltalk-80 for the Alto runs on its own microcode, about 3K words of it, which needs an Alto II
  with the 3K control RAM option (three banks of RAM microcode). When the disk has fillRam.run, the
  program that loads that microcode, altorb gives the Alto II XM this option (--3k does it for any disk):
    - the control RAM has three banks of 1K words; RDRAM and WRTRAM take the bank from the 010000 and
      020000 bits of the address
    - SWMODE switches between ROM0 and RAM0-2 as on that machine (the same choices as ContrAlto's 3K RAM
      system); the S registers have 8 banks, chosen with ESRB<-
    - JMPRAM goes through the ROM microcode, so the bank it lands in is decided as on the real machine
    - Smalltalk-80 hardly ever returns from the microcode to Nova instructions, so the microcode is run in
      slices of 200000 cycles, with the window and the input handled between them. A slice in progress is
      saved in .state too
  The disk is asprstlk.dsk, the February 1981 release, from Humberto Naves's alto_files on GitHub
  (disks/other/fixed: an archived disk whose damage he repaired). Diego Gomez Deck told us which disks
  run. setup makes st80.dsk44 from a copy of it (a Diablo 44, for room to save images).

    spinel/altospin st80.dsk44 --cmd @load.cm@

  load.cm on the disk holds fillram;d80Load alto.im. fillRam answers "Good Ram Load" when the three banks
  are written; d80Load loads the image alto.im and starts it. "'Hi Folks!'" and a browser appear.
  altospin runs it at about 270-360 fields/s at full speed (the real machine: 60); CRuby, at about a
  twelfth of the real machine, takes about ten minutes just to start. See docs/st80.md for using it.
  Save with snapshot (the background menu, or user snapshot with doit), and start from it again with
  --cmd @snap.cm@. End by closing the window: quit calls Swat, because d80Load lacks the primitive
  (InLd:) that quit ends with.
  Smalltalk-80 leaves the top 80 lines of the screen blank and puts the cursor 80 lines below the mouse
  position (the real mouse moves relatively, so this does not matter there). altorb places the mouse so
  that the Alto's cursor lands under the window's pointer: when the difference between the cursor and
  the mouse stays the same for three moves, it subtracts it.


* altospin, the Spinel build (native, fast)

  spinel/ holds a version compiled with Matz's ahead-of-time compiler Spinel (altospin). The same alto.rb
  and friends become C and then a native program for Linux (including Ubuntu on WSL). It works like
  altorb.rb and, at full speed, runs about 30 times faster than CRuby. autotype (without a window) is
  compiled with it, and setup uses it when it is there. How to build it, and the Spinel versions it was
  checked with, are in spinel/readme.txt. The compiled programs are not included (they depend on the OS,
  the CPU and the library versions).
  States are exchanged as .state (.snap is CRuby-only; spinel/dumpcore.rb converts it to .state).


* st72rb (bonus)

  st72rb/ is the Smalltalk-72 evaluator and display machine code translated into Ruby; it runs without the
  Alto emulator. It starts in about a second and reads and writes files in a folder on your machine
  directly. Its data (VMEM, ALLDEFS, st8.al) is written from animation.dsk by setup.
  See st72rb/readme.txt.


* Credits and licence notes

  altorb is released under the BSD 3-Clause License (LICENSE).

  The microcode level (ucode.rb, urom.rb, udis.rb) is a Ruby translation of parts of Contralto2 by
  Josh Dersch (https://github.com/jdersch/Contralto2; Copyright (c) 2016-2020 Living Computers:
  Museum+Labs, Copyright (c) 2016-2024 Josh Dersch), used under its BSD 3-Clause License. Contralto2
  is the successor of ContrAlto, which altorb was first written against; the behaviour of the
  translated parts is the same in both. For a full, accurate Alto emulator, please use Contralto2.

  The ROM images, the disk images and the software on them are Xerox's and are not included.
  fetch.rb (setup/setup.rb) downloads the ROM and disk images from Contralto2, which distributes them,
  and asprstlk.dsk (Smalltalk-80) from Humberto Naves's alto_files (https://github.com/hsnaves/alto_files),
  which holds files the Computer History Museum and Bitsavers make available, some of them repaired by him.
  Diego Gomez Deck pointed us to the Smalltalk-80 disks that run.
  setup/BUILD.CM and setup/ABUILD.CM are the lists of commands (ASM, CONCAT, BLDR) that build the plain
  and the animation SMALLTALK from the sources on animation.dsk; animation.dsk does not have them. setup/adisp-fix.diff holds only the
  differences of the fix to adisp.sr; setup applies it to the adisp.sr of animation.dsk. AALLDEFS is
  not included either: setup makes it from the ALLDEFS of animation.dsk (setup/patches.rb).

  The programs in st72samples/ are copied from the Smalltalk-72 Instruction Manual (Xerox PARC, March
  1976), with what the 1975 version needs added (gathered in added).

  SDL2.dll is taken unchanged from SDL's Windows release (Simple DirectMedia Layer, https://www.libsdl.org/;
  SDL2-2.32.10-win32-x64.zip from https://github.com/libsdl-org/SDL/releases) and included under the zlib
  license (README-SDL2.txt). SHA-256:
  b37740a72a7a9706216df9f0134894bb7a850b356fd149398c67d874cbcfacb4

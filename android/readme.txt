altorb for Android
==================

(Japanese: readme_ja.txt)

* What this is

  altorb as an Android app. What runs inside is altospin, altorb compiled with Spinel (spinel/),
  for phones with a 64-bit ARM CPU
  (arm64-v8a, Android 7 or later; the APK also has x86_64 for emulators and some Chromebooks).
  It is a test build, installed by hand (not from Google Play).

  The app has no Xerox files in it. On the first start it downloads the Alto ROMs and the original disks
  (from the same places as fetch.rb) and makes the disks altorb runs (st72.dsk, shazam.dsk,
  pygmalion.dsk, st74fix.state, xmsmall.dsk44, st80.dsk44) with the same steps as setup/setup.rb on a PC.


* Files

  Everything is in Documents/altorb on the phone's internal storage, where the Files app and a PC
  (USB) can reach it:
    ROM/, the disks       downloaded and made by the setup (or copied there by hand)
    args.txt              the arguments the app starts with, one per line (those of altospin)
                          (e.g. xmsmall.dsk44 / --cmd / resume xmsmall.boot). If the disk or state file
                          it names is not there, the app asks before starting: Start another (the first
                          of the systems made whose files are all there), Set up disks ..., or Quit
    args_history.txt      the arguments used before (the menu's Start with ...)
    alto-DATE-TIME.state  saved with SAVE (and its .state.dsk)
    altorb.log            what the app printed the last time
  The app asks for access to files ("All files access" on Android 11 and later).


* First start (the setup)

  The setup screen lists the six systems. "Download and make the disks" downloads what they need
  (about 8 MB), checks each file against its SHA-256, and runs the steps (a minute or two on a phone).
  Then "Start altorb" opens the Alto. The screen comes back from the menu (Set up disks ...) to make
  what was left out. Disks already there are kept.


* Using it

  Touch
    one finger              moves the cursor by as much as the finger moves (like a touchpad)
    tap / double / triple   a click of the red / yellow / blue button (single and double wait 0.25 s
                            to see whether another tap comes)
    keep the last touch     holds that button: a touch held still for 0.3 s holds red; the 2nd or 3rd
                            touch held or moved holds yellow or blue. Move the finger to drag.
    while dragging with a button held, a second finger takes over: either finger moves the cursor,
                            and the drag goes on with the second after the first is lifted
    two fingers             pinch to zoom, move to scroll; tap twice with two fingers to fit the screen
  The bar at the bottom
    red, yellow, blue       held while touched (with another finger moving: a drag or several buttons)
    PASTE                   types the clipboard (Alt+V)
    COPY                    starts and stops text capture in Smalltalk-72 and SHAZAM (Alt+C / Alt+X);
                            lit while on. In Smalltalk-76 it copies the text last copied or cut there
    FIT                     the screen fitted again
    SAVE                    saves alto-DATE-TIME.state
    SPEED                   real speed / full speed (F11); lit at full speed
    KEYS                    shows and hides the Alto keyboard (SHIFT and CTRL tapped alone stay down
                            until the next key; LOCK toggles)
  The button at the top right opens the menu: Start with ... (args.txt, the history, the systems
  made), Saved states, Manuals (altorb's manuals and this readme, with their pictures), Set up disks ...,
  日本語で表示 / Show in English (the language of the menu, the setup screen and the manuals; it is
  remembered, and starts as the phone's language), Quit, About.
  The Back button asks to quit. Quitting, and the app going to the background, write the disk back.
  A Bluetooth keyboard and mouse work as on a PC.

  altorb's manuals (in the app: Manuals) are written for a PC. docs/android.md (the first item of
  Manuals) says what to use in the app for each thing they do with the mouse, keys and command lines.


* Building

    sh android/build_apk.sh          -> android/build/altorb-debug.apk

  A release is signed with the release key, which the maintainer keeps (never in the repository;
  Android updates an app only from an APK signed with the same key):
    KEYSTORE=altospin-release.jks KEY_ALIAS=altospin KEYSTORE_PASS=... sh android/build_apk.sh
                                     -> android/build/altorb-VERSION.apk
  Raise android:versionCode and android:versionName in AndroidManifest.xml for each release.

  It needs the Android NDK and SDK, the SDL 2 sources, Spinel, a JDK and ruby: see the top of
  build_apk.sh for the versions used and how to give their paths.

  What is where:
    AndroidManifest.xml, res/        the app
    java/jp/sumim/altorb/            SetupActivity (the setup, the launcher), AltoActivity (SDL's activity
                                     with the folder and the menu), RestartActivity (to start again)
    native/android_main.c            SDL_main: the folder, args.txt, then altospin in a thread
    native/bt_shim.[ch]              empty backtrace() for Android before 13
    viewer.html, third_party/marked/ the page that shows the manuals, and marked
    ../spinel/sdl_spin.rb            the touch controls, the bar and the keyboard (#ifdef __ANDROID__)
    ../spinel/setupspin.rb           the setup as one Spinel program; the steps are ../setup/make.rb,
                                     which setup.rb uses too, so both give the same disks

  Spinel's runtime is compiled with SP_MAIN_STACK_IN_PLACE (and SP_NO_SIGNALS) for Android:
  see build_apk.sh. Spinel's runtime cannot start twice in one process, so the app ends its process
  when altospin ends, and starts a new one to start again (RestartActivity).


* Licences

  SDL 2 (zlib licence). The labels of the bar and the keyboard use the 6x13B font of X11 misc-fixed
  (public domain). The manuals are shown with marked 4.3.0 (MIT licence; third_party/marked).
  Spinel's runtime (MIT licence, with parts from mruby, MIT licence) is linked into the programs.
  NOTICES.txt has all their licences in full; the app shows it (Manuals > Licences, and About). altorb itself: see LICENSE in the folder above.

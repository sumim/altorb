Smalltalk-72, Ruby version (st72rb)
===================================

(Japanese: readme_ja.txt)

* What this is

  Runs the May 1975 Smalltalk-72 (the Xerox Alto's SMALLTALK) in Ruby alone. The machine code of
  the evaluator and the display (dispframe) has been ported to Ruby; no Alto emulator is used.
  On start, it reads ALLDEFS into the seed VMEM, does junta, and opens a window showing
  "Welcome to SMALLTALK [May 5]". Starting takes about a second.

  To run the real SMALLTALK and the OS of the time as they are (to build, to use the OS tools,
  or to use what is on a disk of the time), use altorb in the folder above (an Alto emulator at the Nova
  instruction level).

  What st72rb has and altorb does not:
    - text capture (Alt+C / Alt+X): copies the text appearing on the screen to the clipboard
    - reads and writes a folder on your computer directly (.sm files open in your own editor;
      a readable UTF-8 copy is written too)
    - starts immediately; testing without a window is easy


* Requirements

  - Ruby 3.0 or later (no gems needed; SDL2 is called through the standard Fiddle)
  - the SDL2 library (only for the window)
      Windows : the SDL2.dll that comes with altorb (in the folder above) is used as it is. Use a 64-bit Ruby
      macOS   : brew install sdl2
      Linux   : sudo apt install libsdl2-2.0-0


* Contents

  run_st72.rb     the main program
  st72_vm.rb      the evaluator (a port of EVAL and CODE)
  st72_io.rb      files, keyboard, save/load, pasting, text capture, ...
  st72_disp.rb    dispframe (a port of DSPCH.SR and others)
  st72_reader.rb  the reader (read)
  st72_hash.rb    the atom table
  vmem_decode2.rb decodes the seed VMEM
  alto_display.rb the Alto screen (bitmap)
  alto_text.rb    converts between Alto characters and readable UTF-8 symbols
  sdl_view.rb     SDL2 window, keys and mouse
  HELLO.SM        a small source file for testing (it contains: (open-quote)zz <- 6*7.)

  These three are from animation.dsk (Xerox's disk, distributed by Contralto2) and are not included.
  Running ruby setup/setup.rb in the altorb folder (the one above) writes them here
  (ruby setup/setup.rb st72rb does only that, without making any disk).
  VMEM            the seed VMEM (the same as OVMEM on animation.dsk)
  ALLDEFS         the definitions file of the time (from animation.dsk)
  st8.al          the font (ST8.AL on animation.dsk)


* Quick start

  In this folder:

    ruby run_st72.rb VMEM ALLDEFS st8.al

  To open the window at twice the size:

    Windows (Command Prompt):
      set SCALE=2
      ruby run_st72.rb VMEM ALLDEFS st8.al

    Windows (PowerShell):
      $env:SCALE=2; ruby run_st72.rb VMEM ALLDEFS st8.al

    macOS / Linux:
      SCALE=2 ruby run_st72.rb VMEM ALLDEFS st8.al

  The window can also be resized with the mouse later.

  The window is drawn with the CPU only by default (the GPU renderer fails on some systems).
  To draw with the GPU renderer, set GPU=1 (e.g. GPU=1 ruby run_st72.rb VMEM ALLDEFS st8.al).
  A frame identical to the last one shown is not drawn again.


* Things to try in the window

  Press the Down arrow key (the Alto's LF = doit) at the end of a line to evaluate it. Enter is a
  new line. Type the left arrow with the PC's Left arrow key, and the Smalltalk-72 quote
  character (shown as a pointing hand) with the " key (Shift+').

    3+4                         -> 7
    "x<-3+4.                    (keys: " x Left-arrow 3 + 4 .)
    x*2                         -> 14
    filin 'HELLO.SM'            reads HELLO.SM
    zz                          -> 42
    filout 'OUT.SM' "(zz)       writes the definition of zz to OUT.SM (" is the quote key)
    file 'WORLD.SV' save        saves the whole world to WORLD.SV
    file 'WORLD.SV' load        returns to the saved moment (save then answers false there)

  Examples of results (checked by running without a window):
    filin 'HELLO.SM' -> zz+1 gives 43
    after save, "zz<-1. then load, and zz is 42 again


* Keys and mouse

  PC keys map to the positions of the Alto keys.
    Left arrow      the Alto arrow key (left arrow); Shift+Left arrow gives an up arrow
    Down arrow      LF (doit)
    Enter           RETURN (new line)
    F1 / F2 / F3    the blank keys at the right edge (top, middle, bottom)
    F4              LOCK
    F5-F9           the five-finger keyset (F5 is the leftmost, F9 the rightmost, as in ContrAlto)
                    Smalltalk reads it at mem 0177030 (the bit of a pressed key becomes 0)
    ESC             interrupt: stops what is running and returns to the top level (Ctrl+Shift+ESC too)
    Alt+V           sends the clipboard text as keystrokes
                    (Cmd+V on a Mac; Shift+Insert also works; UTF-8 symbols become Alto characters)
    Alt+C           starts text capture: from then on, text appearing on the screen keeps being
                    copied to the clipboard (the window title shows "capturing text")
    Alt+X           stops text capture
  Mouse: left = red (top button), middle = yellow, right = blue (bottom button)

  Note: the PC's _ (Shift+-) gives a high minus, not a left arrow (as on the original keyboard).


* Files

  - The folder holding st8.al is the folder Smalltalk sees (dp0).
  - Smalltalk source files use the .sm extension (as at the time).
  - When Smalltalk writes a text file, a readable copy with the symbols converted to UTF-8 is
    also written into a folder named utf8. The environment variable ST72_UTF8 changes this:
      mirror   (default) write both the original Alto form and a readable copy in utf8/
      replace  write only the readable UTF-8 copy
      off      no conversion
  - A text file written in UTF-8 (with symbols, or with LF-only line ends) is converted to Alto
    characters when read (except with off). You can filin a .sm written in your own editor as it is.
  - To convert between Alto characters and UTF-8 only:
      ruby alto_text.rb ALLDEFS                        -> ALLDEFS.disp.txt (readable)
      ruby alto_text.rb --to-alto MY.txt MY.SM         -> MY.SM in Alto form
  - Files made by save are specific to the Ruby version and are not compatible with the real
    SMALLTALK.


* Running without a window (testing, automation)

  Form:
    ruby run_st72.rb VMEM ALLDEFS st8.al --headless "TEXT TO TYPE" SCREEN.png

  The text is in GCHAR codes (the same characters you type in the window).
    \n  LF (doit)
    _   left arrow
    "   the quote character
    \v  types the contents of the file named by the environment variable PASTE, as a paste
  When the typing is done and it waits for input, it stops and saves the screen as a PNG.

  Examples (macOS / Linux / Git Bash; PowerShell is nearly the same with ' quotes):

    # evaluate 3+4 and save the screen
    ruby run_st72.rb VMEM ALLDEFS st8.al --headless '3+4\n' out.png

    # assign and use
    ruby run_st72.rb VMEM ALLDEFS st8.al --headless '"x_3+4.\nx*2\n' out.png

    # paste HELLO.SM, and also print the text that appeared on the screen in the terminal
    PASTE=HELLO.SM CAPTURE=1 ruby run_st72.rb VMEM ALLDEFS st8.al --headless '\v\nzz+1\n' out.png

  Setting environment variables in PowerShell:
    $env:PASTE="HELLO.SM"; $env:CAPTURE=1; ruby run_st72.rb VMEM ALLDEFS st8.al --headless '\v\nzz+1\n' out.png

  Environment variables for testing:
    CAPTURE=1     at the end, print the captured screen text
    PASTE=FILE    paste the contents of FILE at the position of \v in the typed text
    LIMIT=N       stop after N steps
    ESCAT=N       press ESC at step N
    SHOWFILES=1   at the end, list the files that were opened
    KEYS="..."    (with a window) text typed right after start


* Not yet implemented

  - CODE 50 functions 20-23 (subdirectories), CODE 30, 32, 33, 34 and 43
  - looking at past values of objects with leech
  - writing characters with the turtle (not in the original SMALLTALK either)


# SHAZAM User's Guide (for altorb)

(日本語版: [shazam_ja.md](shazam_ja.md))

> This guide is written for altorb on a PC. In altorb for Android, the app, many things are done differently (touch for the mouse, buttons for the keys): see [Reading the manuals in altorb for Android](android.md).

SHAZAM is an animation tool built on Smalltalk-72 at Xerox PARC around 1975. You draw pictures (cels) and arrange them in a sequence of frames (a movie) to make them move. It appears in "Personal Dynamic Media" (Kay & Goldberg, 1977), but no manual for users of the time has been found. This guide was written by reading the sources (shazam.sm, ALLDEFS, ADISP and others) and running it in an emulator.

![The screen while drawing](img/shazam/screen_draw.png)

It covers **shazam.dsk**, made by altorb's `ruby setup/setup.rb`.

---

## 1. Starting

In the altorb folder, run the following (`spinel/altospin` works the same way).

```
ruby altorb.rb shazam.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" --cmd "RESUME ASMALL.SV"
```

altorb types everything automatically: the date, loading the animation microcode (RAMLOAD; after loading, the Alto restarts by itself) and resuming the saved world (RESUME ASMALL.SV).

init runs by itself as the world is resumed. When "SHAZAM at your service" appears in the text window at the bottom of the screen, you are ready.

![After init](img/shazam/screen_init.png)

- Each start runs init again from the saved world, so every start begins in the same state. Within one session, `reset` starts again from the beginning (Chapter 9).
- Speed: altorb runs at the real machine's speed. Press F11, or start with `--full-speed`, for full speed (several times the real machine).
- To start from the Executive yourself (the shell that runs on the OS, like COMMAND.COM on DOS), type `@a@` and Return, and after the restart type `RESUME ASMALL.SV` and Return. `@a@` runs the command file a. on the disk, which contains `RAMLOAD/N NLRGCODE.MB/F 20/S 0/V; RESUME ASMALL.SV`. RAMLOAD restarts the Alto, so it never gets to the RESUME in the second half, but it saves typing the long RAMLOAD line.

## 2. The screen and basic operation

![The movie window and its menu](img/shazam/screen_movie.png)

The screen has three windows.

- **The movie window** (left): shows the movie.
- **The cel window** (right): for drawing pictures. Opened with copy in the movie window.
- **The text window** (bottom): where you type commands and messages appear.

When the mouse enters a window, that window's menu (a 3×3 picture) appears in its middle. It disappears when the mouse leaves.

### The mouse

altorb assigns the PC mouse's left, right and middle buttons to the Alto mouse's red, yellow and blue. On a mouse without a middle button, right-click with Alt (Cmd on a Mac) held for the middle button. To use the Alto order (left, middle, right = red, yellow, blue), give altorb `--buttons alto`. The button names in this guide are those of the default assignment.

| Button | Main uses |
|---|---|
| left (red) | choosing from menus; drawing; the next picture in select; recording a path in move |
| right (yellow) | while drawing, choosing a brush or tone from the strip at the top; duplicating the current picture in select |
| middle (blue) | ending (draw, select, recording in move) |

### The keyboard

- You can type only **while the mouse is in the text window**.
- Expressions are run with the **↓ key** (LF), not Enter.
- The value of the last expression is shown automatically. End an expression with a period and it is not shown.
- Calculation associates from the right: `mem 6 + mem 68` is `mem (6 + (mem 68))`.
- Output in the text window may appear a little late.

### The three unlabeled keys at the right

At the right edge of the Alto keyboard are three unlabeled keys in a column. From the top they are called BLANK-TOP, BLANK-MIDDLE and BLANK-BOTTOM; altorb assigns them to F1, F2 and F3.

BLANK-BOTTOM is also called the Swat key, and the Alto OS has these conventions (Shift is the left Shift).

| Key | OS convention |
|---|---|
| Shift+BLANK-BOTTOM | Aborts the running program. When a program ends the OS runs the Executive, so you end up back in the Executive |
| Ctrl+Shift+BLANK-BOTTOM | Calls Swat, the debugger that comes with the OS, which can examine memory and registers where the program stopped, or let it continue |

SHAZAM (Smalltalk-72) reads the keyboard itself, however, so these conventions do not work inside SHAZAM. Tried on altorb, Shift+BLANK-BOTTOM was read as an ordinary character and a diagnostic window opened (leave it with `done` ↓; Chapter 9). The Executive is also a program running on the OS, so Shift+BLANK-BOTTOM in the Executive aborts it and it starts again. With the OS on shazam.dsk, Ctrl+Shift+BLANK-BOTTOM does not bring up Swat either; it also just restarts. BLANK-TOP and BLANK-MIDDLE are not used in this guide.

### Retyping in the Executive

At the Executive's >, characters deleted with BS do not disappear from the screen but are shown after a `\`. For example, typing `abc` and pressing BS twice shows `>abc\c\b`; only `a` is left. Terminals that printed on paper could not erase what was typed, so they showed the deleted characters by printing them. This seems to carry on that custom. DEL cancels the whole line, shows `XXX` and gives a new >.

### Typing the symbols

Code is written with the symbols as they appear on the Smalltalk-72 screen. On altorb they are typed with these keys (PC keys map to the Alto keys in the same positions, so think in terms of the US layout).

| Symbol | Key | Meaning |
|---|---|---|
| ← | ← (arrow key) | assignment |
| ☞ | Shift+' | passes the next word as it is: `☞x ← 3` |
| ⇒ | Shift+/ | condition: `condition ⇒ (…)` |
| ⇑ | Shift+1 | returns a value |
| ∢ | Shift+5 | matches against the next word |
| ? | Shift+6 | asks the type and the like |
| ☺ | Shift+2 | the turtle |
| ！ | ↓ (LF) | run. In this guide the end of an expression to type is written ↓ |

To get the characters ! @ $ % & themselves in a string, press Ctrl+1, Ctrl+2, Ctrl+4, Ctrl+5, Ctrl+7.

## 3. Your first movie

1. Put the mouse in the text window and type `movie 5` ↓. It asks "Type MOVIE name:".
2. Type a name (for example `ball`) ↓. A movie window appears on the left: a movie of 5 frames, with no pictures yet.
3. Left-click **copy** in the middle of the bottom row of the movie window's menu. "SHOW PAINT WINDOW" appears and a cel window opens on the right.
4. Left-click **draw** in the middle of the cel window's menu. "DRAW" appears and a strip of brushes and tones appears above the window.
5. Release the button once, then move with the left button held down to draw. Choose brushes and tones by pressing the **right button** on the strip.
6. When you have finished drawing, press the **middle button**.

   ![Finished drawing](img/shazam/screen_drawn.png)

7. Go to the next frame with **singstep** in the movie window, and draw the next frame's picture with copy → draw.
8. **play** plays it continuously.
9. **move** adds movement (Chapter 6).
10. `movieout 'ball.mov' ball` ↓ saves it to a file (Chapter 7).

Each frame of a newly made movie holds a "no picture" mark (freshcel). copy makes a new picture for that frame. To reuse the same picture in another frame, use select.

## 4. The movie window's menu

![The movie window's menu](img/shazam/menu_movie.png)

| | Name | What it does |
|---|---|---|
| ![](img/shazam/icon_movepic.png) | movepic | moves the window together with its picture (MOVE WINDOW) |
| ![](img/shazam/icon_move.png) | move | adds movement (MOVEMENT; Chapter 6) |
| ![](img/shazam/icon_sleep.png) | SLEEP | puts the window to sleep and removes it from the display. `ball wakeup` ↓ brings it back |
| ![](img/shazam/icon_singstep.png) | singstep | stops playing and advances one frame (STEP TO FRAME n) |
| ![](img/shazam/icon_select.png) | select | chooses the picture for the current frame (see below) |
| ![](img/shazam/icon_play.png) | play | plays continuously. A newly made movie is in the playing state |
| ![](img/shazam/icon_movewindow.png) | movewindow | moves only the window's border, leaving the picture (MOVE BORDER) |
| ![](img/shazam/icon_copy.png) | copy | opens the current frame's picture as a cel window, making a new one if there is none (SHOW PAINT WINDOW) |
| ![](img/shazam/icon_changewindow.png) | changewindow | changes the window's size (CHANGE SIZE OF WINDOW) |

**Using select**: when "SELECT A PICTURE" appears, each press of the left button puts the pictures (freshcel, nilpic, cel no 1…) into the current frame in turn. Pressing the right button duplicates the currently selected picture, and a new cel window opens exactly over the current one. The middle button ends.

- `CELS` ↓ shows the list of pictures.
- freshcel and nilpic (a picture that shows nothing) cannot be duplicated; "choose a cel first" appears.

## 5. The cel window's menu and drawing

![The cel window's menu](img/shazam/menu_cel.png)

| | Name | What it does |
|---|---|---|
| ![](img/shazam/icon_movepic.png) | movepic | as in the movie window |
| ![](img/shazam/icon_crossvis.png) | crossvis | turns the cross hair on/off (cross on. / cross off.). When on, a cross flashes at the window's center when draw starts (apparently a mark for lining up frames) |
| ![](img/shazam/icon_sleep.png) | SLEEP | as in the movie window |
| ![](img/shazam/icon_brushselect.png) | brushselect | shows the brush menu (2×2); choose one with the left button |
| ![](img/shazam/icon_draw.png) | draw | draws: draw with the left button, choose from the strip with the right, end with the middle |
| ![](img/shazam/icon_toneselect.png) | toneselect | shows the tone menu (3×3); choose one with the left button |
| ![](img/shazam/icon_movewindow.png) | movewindow | as in the movie window |
| ![](img/shazam/icon_erasecel.png) | erasecel | erases this whole picture. **No confirmation** |
| ![](img/shazam/icon_changewindow.png) | changewindow | as in the movie window |

### The draw strip

![The draw strip](img/shazam/strip.png)

The 5 on the left are brushes, the 7 on the right tones. Choose by pressing the right button on the strip.

| Brush | | Tone | |
|---|---|---|---|
| ![](img/shazam/icon_brush1.png) | brush 1 (finest) | ![](img/shazam/icon_tone15.png) | black |
| ![](img/shazam/icon_brush2.png) | brush 2 (at start) | ![](img/shazam/icon_tone16.png) | white (hides the picture below) |
| ![](img/shazam/icon_brush3.png) | brush 3 | ![](img/shazam/icon_tone17.png) | dark gray |
| ![](img/shazam/icon_brush4.png) | brush 4 | ![](img/shazam/icon_T.png) | T: eraser (back to transparent) |
| ![](img/shazam/icon_brush11.png) | brush 11 | ![](img/shazam/icon_tone19.png) | gray (at start) |
| | | ![](img/shazam/icon_tone21.png) | slightly lighter gray |
| | | ![](img/shazam/icon_tone20.png) | light gray |

Each dot of a picture is white, black or transparent. White hides the picture below; transparent lets it show through. Grays are patterns whose darkness is the proportion of black dots.

## 6. Adding movement (move)

For each frame, a movie holds "which picture" to show "where". move sets the position, and works differently depending on whether the movie is playing.

**While playing (after play, or right after making it)**

1. Left-click move. Something like "Currently 1 to 5 are active frames." appears.
2. **While the left button is held**, the mouse's path is recorded (up to 60 points).
3. End the recording with the **middle button**, and it asks "MOVEMENT has n new frames. How many do you want ?".
4. Move the mouse to the text window, type the number of frames to use and ↓. That many frames with the same picture are inserted after the current frame, placed along the recorded positions. ↓ alone uses all n frames; 0 cancels.

**While stepping (after singstep)**

1. Left-click move.
2. The picture follows the mouse. Press the **middle button** where you want it, and that becomes the current frame's position.

**Playing commands**

| Command | What it does |
|---|---|
| play (menu) | plays that movie continuously |
| singstep (menu) | stops and advances one frame |
| `playback` | plays all movies from the first frame |
| `singlestep` | advances all movies one frame |

**Leftover frames**: frames made by `movie 5` stay freshcel unless you put a picture in them, and a small "::" appears at the window's center when played. move inserts after the current frame, so the original frames remain at the end. Putting nilpic in those frames with select, or making the movie with `movie 1` from the start and adding frames with move, avoids this mark.

## 7. Saving and reading

Keep your work by writing it out to a file, not by saving the world (.sv).

```
movieout 'ball.mov' ball
reset
moviein 'ball.mov'
```

- **movieout**: writes out the movie (the sequence of frames and the window position) and the pictures it uses.
- **reset**: throws away all movies and pictures and goes back to the state right after init.
- **moviein**: makes the movie again from the file. It asks "Type MOVIE name:" along the way; type the name in the text window. For each picture something like "filed picture 13 stored as picture 13" appears (the number in the file and the number it was read into).
- A movie can use up to 20 pictures.

**Reading one picture (picin)**

| Command | What it does |
|---|---|
| `picin 'TEMP.'.` | reads a picture file as a new picture and opens a new cel window |
| `picin 'TEMP.' 2` | replaces the picture of cel no 2 with the picture in the file (cannot be undone) |
| `picin 'TEMP.' apic 30` | reads into the picture number given directly |

Duplicating with the right button in select also writes the picture to a file called TEMP., which you can use to try reading.

**Saving the whole world**: the world after init cannot be saved (resuming it fails, with an error like "Smalltalk is confused"). setup saves asmall.sv before init with `disp clear. file 'asmall.sv' save ⇒ () init.`: save answers the file while saving, so ⇒ () ends the line there, and false when the world is resumed, so init runs.

## 8. Memory

The animation version of Smalltalk has little memory to spare. When it runs short, menus fail to appear, files cannot be closed, and so on.

- `core` ↓ shows what is left (the Smalltalk area, in words) and `space` ↓ what is left of the picture store. Right after starting (after init), core is about 2500.
- setup builds the world with AALLDEFS, which leaves out the editor (edit, fix) and show, useless in SHAZAM, to make that much room. SHAZAM's text window is narrow, and their output scrolls away at once, making them unusable. filout uses them too, so it cannot be used in SHAZAM. Keep your work with movieout.

**The memory layout, and the two lines used when building**: at the top of memory are, in order, the Smalltalk area, the picture store and the screen bitmap. The animation version shows the top of the screen with a separate band for the movies, so the upper part of the bitmap is not shown on the screen. The two lines setup types when building the world,

```
mem 0161 ← mem 0155 ← mem 074.
expand 0
```

raise the start of the picture store into that part not shown on the screen (setting MMIN and AFREE to XYBITS), and give the 4352 words freed to the Smalltalk area. They are typed only once, before making pictures (before reading shazam.sm). The striped pattern that shows at the top of the screen while starting and at other times is the picture data stored there.

## 9. Troubleshooting

| Situation | What to do |
|---|---|
| Typing shows nothing | Put the mouse in the text window |
| An expression is not run | ↓ (LF), not Enter |
| A menu does not appear | Check what is left with `core` ↓. If little, save your work with movieout, then `reset` ↓ (throws away all movies and pictures) |
| The screen stopped updating | Happens after an error. In the text window, `display run` ↓ |
| A small window (diagnostic window) appeared in the text window | It shows the stopped expression and the position of ⇒. Leave with `done` ↓, then `display run` ↓ |
| You want to start over | `reset` ↓. If that does not help, close altorb and start again as in Chapter 1 |

select, moviein, movieout, the end of move, play, singstep, playback and singlestep stop screen updating partway and restore it before returning, so an error in the middle leaves updating stopped.

**Behavior to watch for**

- When a menu command's message and the blinking prompt overlap, the prompt may eat the last character of the message (for example MOVE WINDO). This is how the original code works.
- Two comparisons of mouse coordinates in AMISC are unsigned, so moving the mouse off the left or top of the screen may stick the cursor to the opposite edge. setup does not fix this.
- Using erasecel on a number with no picture may stop things. The menu's erasecel is used only on the current picture, so this does not normally happen.

## 10. Commands not in the menus

Type them with the mouse in the text window. ball is an example movie name.

| Command | What it does |
|---|---|
| `ball wakeup` | shows a window put to sleep (SLEEP) again |
| `ball wakeup noframe` | shows the window without a frame. Put the current window to sleep with SLEEP first. Putting the mouse in the window shows the frame along with the menu, and the frame stays after the mouse leaves, so do not put the mouse in it if you want to show it without a frame |
| `ball reset` | puts the window's position and size back to the initial values and shows it again |
| `ball advance` | advances one frame (does not change the playing state) |
| `ball erase` | erases all pictures of that movie (no confirmation, cannot be undone) |
| `ball evals (expr)` | evaluates an expression using the variables inside the movie. `ball evals (☞f2 ← 13. update)` sets the range for playing and saving to frames 1–13 |
| `display stop` / `display run` | stops / restarts screen updating |
| `paint brush ← 3` | chooses a brush by number |
| `paint tone ← (1025 1025)` | gives a tone as 16-bit pattern values (the strip's T is `((-1) 0)`) |
| `☞CROSSFLAG ← true` | turns the cross hair on (same as crossvis) |
| `☞SWITCH ← true` | stops the long display of a movie's structure shown when you type `ball` and the like (false to bring it back) |

## 11. What setup provides

shazam.dsk is a copy of animation.dsk distributed by Contralto2, with the following added by setup. It puts being usable first and is not an exact reproduction of the time.

| File | Contents |
|---|---|
| SMALLTALK | the animation version of Smalltalk, built by setup from the sources of the time. The ADISP source is fixed by setup/adisp-fix.diff (a window-bounds comparison that was not signed, making windows too wide, and the top and bottom of a window being restored from the wrong values). Built from the source before the fix, it is byte for byte the same as the distributed SMALLTALK |
| NLRGCODE.MB | the animation microcode, loaded with RAMLOAD |
| ALLDEFS / AALLDEFS | Smalltalk's basic definitions, and the same without the editor and show (Chapter 8) |
| shazam.sm | SHAZAM itself (the version of 16 September 1975) |
| shazamfix.sm | fixes needed to run it: missing definitions supplied, errors in the original code corrected, differences from ALLDEFS absorbed, the problem of picin stopping fixed, and so on. Written by guessing how things were at the time |
| shazamtweak.sm | extensions for usability: select advances one picture per press, choosing a picture that cannot be duplicated is reported, ↓ alone in move uses all frames, and so on. Can be left out with setup's `--no-tweak` |
| shazammenus | the menu pictures. The original file does not survive, so they were redrawn from a 1975 film (Chapter 12) |
| asmall.sv | the world saved after reading the above, before init; init runs each time it is resumed (Chapter 7) |

## 12. Changing the menu pictures

The menu pictures are written as rows of dots in altorb's setup/shazammenus.txt (# is black, a space white, . transparent). 12×12 pictures are the menu's, 10×10 the draw strip's. A menu command is decided by where you press, so changing the pictures does not change what they do.

1. Edit shazammenus.txt.
2. Delete or rename shazam.dsk, then run `ruby setup/setup.rb shazam` again.

You can also make just the picture file and replace it (after closing altorb).

```
ruby setup/shazammenus.rb setup/shazammenus.txt shazammenus
ruby altofs.rb shazam.dsk put shazammenus shazammenus
```

The pictures are read at init, which runs at each start, so after replacing them just start again as in Chapter 1.

## 13. What was checked

The operations in this guide were checked on ContrAlto as in the table below. On altorb, starting (with init) from Chapter 1, steps 1–6 of Chapter 3 (making a movie, drawing with copy and draw, and ending with the middle button), and `ball wakeup noframe` after SLEEP have been checked. The other operations should work the same since the same software runs, but they have not all been tried on altorb yet.

| Operation | Result |
|---|---|
| movie 5 → name | a movie window appears |
| copy → draw → draw → end with middle | you can draw in the cel window |
| right button on the strip while drawing | the brush or tone changes |
| the tones white and T | paints white / erases back to transparent |
| SLEEP → ball wakeup | the window disappears and appears again |
| movewindow, changewindow, movepic | the frame moves / the size changes / it moves with the picture |
| play | frames keep changing |
| move while playing → path → middle → number | frames are added and it moves along the path |
| singstep, then move → right | advances one frame / that frame's position changes |
| left repeatedly / right button in select | pictures go in one by one / are duplicated |
| brushselect, toneselect, erasecel | can choose / the whole picture is erased |
| movieout → reset → moviein | back as it was |
| picin 'name'. | a picture file becomes a new picture |
| playback, singlestep with two movies | work on all movies / they move independently |
| ball evals (☞f2 ← 13. update) | playing covers frames 1–13 |

The fine behavior of the buttons (how select advances, how ↓ alone is handled in move and so on) and some commands in Chapter 10 (advance, erase and so on) were written from reading the sources and have not been checked by running them.

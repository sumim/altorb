# Pygmalion User's Guide (for altorb)

(日本語版: [pygmalion_ja.md](pygmalion_ja.md))

Pygmalion is the programming environment that David Canfield Smith built on Smalltalk-72 at Xerox PARC for his Stanford PhD (1975). Its objects are pictures, called icons; a program is made by doing a computation once on example values with the mouse, while Pygmalion remembers the steps. This is where the word "icon" for a picture on a screen comes from.

This guide follows Smith's dissertation, "PYGMALION: A Creative Programming Environment" (STAN-CS-75-499 / AIM-260, June 1975), and running the program in altorb. The program is the listing printed in its appendix, typed in again from the scan.

It covers **pygmalion.dsk**, made by altorb's `ruby setup/setup.rb`.

---

## 1. Two versions

pygmalion.dsk holds the program in two saved worlds. They differ in how the Alto's memory is shared out.

| | PYGMALION.SV | PYG620.SV |
|---|---|---|
| screen | 684 lines, as in the listing (y up to 679) | 620 lines |
| layout | as in the listing and the dissertation's pictures | the four windows at the bottom (mouse, mouse value, remembered, smalltalk) 64 lines higher; the menu 64 lines shorter |
| files | none once started: disk, saving and leaving to the Executive do not work | there |
| free memory after start | about 3,900 words, mostly in small pieces | about 3,700 words |
| the factorial example (section 6) | cannot be read in | up to n = 3 |

Why: a screen line takes 32 words. The full screen takes 2,048 words more than 620 lines, and the listing's program uses nearly all of the rest. So both versions leave out decimals, which Pygmalion does not need (a number like 3.5 is not read in the smalltalk window). PYGMALION.SV also leaves out the file system once the program has been read in. PYG620.SV keeps the files and moves the windows instead.

Use PYGMALION.SV to see Pygmalion as Smith showed it, and PYG620.SV for the factorial example or when you want to keep icons in files (the disk operation; not yet tried in altorb).

## 2. Starting

```
ruby altorb.rb pygmalion.dsk --cmd "RESUME PYGMALION.SV"
```

or `--cmd "RESUME PYG620.SV"`. Each start runs Pygmalion's own initialisation (initall, then init) from the saved world, so every start begins in the same state. It takes a few seconds; the screen is ready when the menu and the five windows are drawn.

## 3. The screen

![The screen of PYGMALION.SV](img/pygmalion/screen_start.png)

Every window on the screen is an icon. The dissertation (Chapter 4-E) describes them as follows.

- **world**: the whole screen. Every icon is inside it. The empty middle is the "design space", where you build data and programs.
- **menu** (left): the operations, in four groups: icons (operations on icons themselves), opcodes (arithmetic and logic), control (if, repeat, done, eval, return) and others.
- **mouse** (lower right): what the three mouse buttons mean at the moment. It changes with each operation.
- **mouse value**: the value the mouse is carrying. Fetching an attribute of an icon attaches it to the mouse; storing puts it into another icon.
- **remembered**: the last one or two steps recorded in remember mode.
- **smalltalk**: for typing. With the mouse in this window you can type a Smalltalk expression and the Down arrow (LF); Pygmalion also asks for names and numbers here.

### The mouse buttons

The mouse window has three lines; they belong to the left, middle and right buttons, from the top. In the menu the left button is "doit": point at an operation and press the left button. A typical operation then asks for a position or an icon, and the right button often means "quit".

### Icons

An icon has a name, a value, a shape (how it is drawn) and a body (what it does when evaluated). It shows one of them: its name, its value or its shape.

## 4. The operations

From the dissertation, in short.

- **icons**: create (a new icon: the upper-left and lower-right corners with the left button), change (position, size or container), delete, copy, refresh, show (show the name, value or shape), and name, value, shape, body (fetch or store that attribute: with the left button to the mouse, with the middle button from the mouse).
- **opcodes**: + - * / = < > and or not. Each places an operation icon with boxes for its operands; you fill the boxes and evaluate it with eval.
- **control**: if (a test with a true and a false branch), repeat and done (a loop), eval (evaluate an icon), return.
- **others**: memory (keep an icon in memory under its name, or fetch it), disk (the same with a file), next, display, remember (stop or suspend remember mode), draw and text (drawing a shape), trace, constant (type a value: it goes to the mouse), plot, exit (back to Smalltalk).

Not working in altorb: plot (it needs a program xplot that is on none of the known disks), and disk in PYGMALION.SV (no files).

## 5. Example: doubling a number

This makes an icon that doubles the number in it. The coordinates are for PYGMALION.SV; in PYG620.SV the smalltalk window is 64 lines higher.

1. **create**: point at create in the menu and press the left button. Press the left button at an upper-left corner in the design space, then at the lower-right corner. Press the right button (quit).
2. **name**: constant, then type `'double'` and the Down arrow in the smalltalk window. Choose name, press the middle button on the new icon (store name), then the right button.
3. **a value**: constant, type `5` and the Down arrow, then press the middle button on the icon: it now holds 5. show and the middle button on the icon show it.
4. **body**: choose body and press the left button on the icon (define body). To the question whether to keep it in memory, type `n` and the Down arrow. "remembering..." appears at the top: from now on the steps are recorded.
5. **+**: choose + and press the left button at a free place: an operation icon with two boxes appears.
6. Press the left button on double (its value goes to the mouse) and the middle button on the left box of +; again, the left button on double and the middle button on the right box.
7. **eval**: choose eval and press the left button on the edge of +: it shows 10. Press the middle button on double: double holds 10.
8. **remember**: choose remember and press the left button (stop).

Now put 21 in double (constant, `21`, middle button on double), choose eval and press the left button on double: Pygmalion repeats the steps, and double shows 42.

## 6. Example: factorial

Chapter 6-B of the dissertation follows FACTORIAL of 6 frame by frame and prints the code that teaching it produced. That code can be typed in as it is: pygmalion.dsk has it as the file `factorial`, with the positions moved so that it fits both versions. In PYG620.SV, type in the smalltalk window

```
filin 'factorial'
```

An icon "factorial" appears at the upper right. Put a number in it (constant, the number, middle button on the icon), choose eval and press the left button on it.

In PYG620.SV, n = 3 gives 6 (a few minutes at the Alto's speed). Each step of the recursion makes a new iconic context, and the if and opcode icons are redrawn as it goes.

Afterwards little memory is left: to compute again, start from the saved world. n = 4 has not been tried to the end. Smith wrote about the original much later (in Allen Cypher's "Watch What I Do", 1993) that it ran on a 64K-byte machine without virtual memory: factorial of 3 worked, and with 4 the memory ran out.

PYGMALION.SV has no files once started, so `filin` does not work there and the example cannot be read in.

## 7. Differences from 1975

The listing ran on a Smalltalk-72 of 1975 that is not known to survive. altorb runs it on the Smalltalk-72 of May 1975 (the one on animation.dsk), plain build, with some changes. Each change is recorded with its reason in altorb's Pygmalion files.

- **The screen font**: the dissertation's pictures use FONT.0 of animation.dsk. altorb uses a copy of it in which the Smalltalk-72 marks (⇒ ⇑ ☞ ∢ ⒮ ☺ and ?) are taken from st8.al, so that code typed in the smalltalk window stays readable. setup makes it from the two fonts on your disk.
- **The May 1975 Smalltalk differs** in a few points, which the listing works around: a vector has a map of its own; `false is x` answers true; frames take their colour by name (black, white); a frame has no param; mfindt answers a vector; a frame's window reaches the bottom of the screen, and a frame narrower than a character never stops wrapping; a frame has a border unless told noframe; XOR ink is a turtle message, not a word of core.
- **Three faults of the program**, all changed:
  - Redrawing the screen drew every icon by its shape, even one that shows its value.
  - The prototype "if" stayed on the screen.
  - Erasing an icon shown by its shape never ended. Erasing redraws the shape in white; an opcode's shape first writes its name, and writing the name first erases what is shown, which led back to the same step. The state is now changed before the redraw. Without this, factorial of 2 ends with "I've run out of memory".
- **Readings of the scan**: a few places of the transcription were read again on the scan of the 1977 book edition, which prints the same pages.
- The listing's own changes to the Smalltalk of its time, made by position in the code (patches to obset, dispframe, pshow and file), do not fit the May 1975 code and are left out.

## 8. Sources and thanks

- David Canfield Smith, "PYGMALION: A Creative Programming Environment", Stanford STAN-CS-75-499 / AIM-260, June 1975 (DTIC AD-A016811). The program is the listing of its appendix. No copyright notice was found in the report; it is marked "Approved for public release; Distribution Unlimited". The transcription is kept in altorb only so that it is not lost, and will be taken out on request.
- The transcription was made by Muse from the scan of the report.
- Diego Gomez Deck recovered Pygmalion independently for his emulator Interim, and his notes (https://github.com/DiegoGomezDeck/Interim, recoveries/alto/pygmalion) describe the same differences of the May 1975 Smalltalk. altorb's version was made without his code; his notes were a check and a guide to the operations. The order of the steps when an icon shown by its shape is erased (section 7) was found in altorb from the contents of the stack; his version changes it the same way.

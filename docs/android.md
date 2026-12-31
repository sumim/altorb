# Reading the manuals in altorb for Android

(日本語版: [android_ja.md](android_ja.md))

The manuals ([Smalltalk-72](st72.md), [SHAZAM](shazam.md), [Pygmalion](pygmalion.md), [Smalltalk-74](st74.md), [Smalltalk-76](st76.md), [Smalltalk-80](st80.md))
are written for altorb on a PC: a mouse with three buttons, a keyboard, function keys and command lines.
In altorb for Android, the app, read them as below. How to install and use the app is in
[android/readme.txt](../android/readme.txt).

## Starting

The setup of the app makes the disks (st72.dsk, shazam.dsk, pygmalion.dsk, st74fix.state, xmsmall.dsk44, st80.dsk44) in Documents/altorb.
Where a manual gives a command line, such as `spinel/altospin xmsmall.dsk44 --cmd "resume xmsmall.boot"`,
choose that system in **Start with ...** in the menu (the button at the top right). Options such as `--cmd`,
`--state` or `--full-speed` are written with **Edit ...** there, one per line.

## What to use for what

| On a PC | In the app |
|---|---|
| moving the mouse | moving one finger anywhere on the screen (like a touchpad) |
| the left / right / middle button (red / yellow / blue) | a tap / two taps / three taps; or the red / yellow / blue buttons at the bottom, held while touched |
| holding a button and moving (dragging, choosing from a menu) | keeping the last touch on the screen and moving it: a touch held still for 0.3 s holds red; the second or third touch, held or moved, holds yellow or blue. Or hold a coloured button at the bottom and move another finger |
| the keyboard, with the three unlabeled keys | KEYS at the bottom shows the Alto keyboard; the unlabeled keys are at its right. A Bluetooth keyboard works too |
| the PC's Down arrow key (LF, doit in Smalltalk-72) | LF on the Alto keyboard |
| Alt+V (paste) | PASTE |
| Alt+C / Alt+X (text capture, Smalltalk-72 and SHAZAM) | COPY: once to start, again to stop; lit while capturing |
| Alt+C in Smalltalk-76 (the text last copied or cut) | COPY |
| F11 (speed) | SPEED; lit at full speed |
| F12 (alto.state) | SAVE: it saves alto-DATE-TIME.state; **Saved states** in the menu starts from it |
| closing the window | the Back button, or **Quit** in the menu (the disk is written back, as on a PC) |
| `--buttons alto` | not in the app: the buttons are named by colour |

Typing symbols by their PC keys (such as Ctrl+4 for $ in Smalltalk-72) works with the Alto keyboard as well:
SHIFT and CTRL tapped alone stay down until the next key.

## Files

altofs.rb (exchanging files with a PC) does not run on the phone. Copy the disk from Documents/altorb to a PC,
use altofs.rb there, and copy it back.

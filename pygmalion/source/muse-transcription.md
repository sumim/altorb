# PYGMALION — full listing transcription (PAGEs 1–17)

# PYGMALION — Smalltalk-72 source listing, transcription of listing PAGEs 1–4

Source: David Canfield Smith, *PYGMALION: A Computer Program to Model and Stimulate Creative Thought* (Stanford CS-TR-75-499, 1975), appendix "Listing of the Smalltalk Code for PYGMALION".
Transcribed from 200-dpi page renders: PDF pp. 174–177 = listing PAGEs 1–4.
Definitions run across page breaks (e.g. `icon` spans PAGEs 1–2); page headings below follow the listing's own pagination.

Glyph key (project ASCII conventions):

- `%` = section glyph ∢
- `"` = pointing-hand / binding glyph ☞
- `_` = left arrow ← (assignment)
- `?` = fat arrow ⇒ (conditional)
- `!` = up arrow ⇑ (return)

## PAGE 1

```
(GET obset "DO)[4][14][6] _ "
  ("vec _ vec[1 to "size _ size + 10].
  vec["end _ end + 1] _ input).

to icon x y z : name ix iwd iy iht frame CALLER value shape body runcode displayed fetcher sto
**rer container
  (%'s ?
    (."x is vector ?
      ("x _ x eval.
        %_ ? (!x _ :) !x eval)
      %_ ? (!x _ :) !x eval)
  %has ?
    (:x. :y.
    displayed is false ? (!false)
    x < ix ? (!false)
    y < iy ? (!false)
    x > ix + iwd ? (!false)
    y > iy + iht ? (!false)
    !true)
  %run ? (SELF has mx my ? (runcode eval))
  %display ?
    (%name ?
      ((%_ ? ("name _ stringify :)).
      displaymode ?
        (SELF display erase.
        write SELF name.
        "displayed _ "name))
    %value ?
      ((%_ ? (:value)).
      displaymode ?
        ("displayed _ "value.
        value is iconstructure ? (value map(xi display name))
      write SELF value))
    %shape ?
      ((%_ ? (:shape)).
      displaymode ?
        ((null shape ? (SELF display name)
        shape eval).
        "displayed _ "shape))
  %body ? (%_ ? (!:body) !body)
  %erase ?
    (displaymode ?
      (eq displayed "name ?
        (frame fclear.
        frame frame 0.
        "displayed _ false)
      eq displayed "value ?
        ((value is iconstructure ? (value map(xi display erase))).
        frame fclear.
        frame frame 0.
        "displayed _ false)
      eq displayed "shape ?
        ((null shape ? () white shape eval black).
        "displayed _ "value.
        SELF display erase)))
  %delete ?
    ((displayed ? (SELF display erase)).
    container's value delete CALLER.
    SELF map "('s ("name _ "frame _ "CALLER _ "value _
                  "shape _ "body _ "runcode _ "fetcher _
                  "storer _ "container _ nil)))
    %_ ? (!:displayed) !displayed)
  %fetch ? (:x. !fetcher eval)
  %store ? (:x. :y. !storer eval)
  %eval ? (!body eval World)
  %map ?
    (:x.
    (value is iconstructure ? (value map(xi map x))).
```

## PAGE 2

```
    apply SELF to x)
  %copy ?
    ("x _ icon name ix iwd iy iht nil quick.
    x's runcode _ runcode.
    x's displayed _ displayed.
    x's fetcher _ fetcher.
    x's storer _ storer.
    %quick ? (!x)
    x's value _ (value is iconstructure ? (value copy) value).
    x's shape _ (shape is iconcontext ? (shape copy) shape).
    x's body _ (body is iconcontext ? (body copy) body).
    %containerless ? (!x)
    x's container _ container.
    !x)
  %change ?
    ((%position ?
      ((%to ?
        ("x _ - ix - :ix.
        "y _ - iy - :iy)
      "ix _ ix + :x.
      "iy _ iy + :y).
    value is iconstructure ?
      (value map (xi change position x y)))
    %size ?
      ("iwd _ max 16 ((:x * iwd) / 100) \ 16.
      "iht _ max 16 ((:y * iht) / 100) \ 16.
        (value is iconstructure ?
          (value map (xi change size x y))).
      "ix _ (basex + (x * ix - basex) / 100) \ 16.
      "iy _ (basey + (y * iy - basey) / 100) \ 16)).
    frame param
      ("winx _ "frmx _ ix.
      "winy _ "frmy _ iy.
      "winwd _ "frmwd _ iwd.
      "winht _ "frmht _ iht))
  isnew ?
    ("name _ stringify :.
    "frame _ dispframe :ix :iwd :iy :iht :.
    "CALLER _ SELF.
    %quick ? ()
    (displaymode ?
      (frame frame - 1.
      frame fclear.
      write SELF name.
      "displayed _ "name)).
    "runcode _ iconrun.
    "fetcher _ iconfetch.
    "storer _ iconstore.
    change container absolute SELF ix iy.
    !SELF)
  %print ? (disp _ '<icon ' name print disp _ '>')))

to iconcontext j oldx oldy oldWorld : i x y quick code World
  (%eval ?
    ((World's value is vector ?
      ("oldx _ World's value.
      World's value _ iconstructure 10.
      for j _ 1 to oldx length - 1 do
        (World's value push Icontable[oldx[j]]]))).
    geticon i _ CALLER.
    quick ? (code eval)
    :oldWorld.
    "oldx _ CALLER's ix.
    "oldy _ CALLER's iy.
    showicon CALLER x y World.
    code eval.
    SELF delete.
    showicon CALLER oldx oldy oldWorld)
  isnew ?
```

## PAGE 3

```
    ("World _ Icontable['world'] copy quick.
    %initially ?
      (:i. :x. :y. :quick.
      "code _
        (:j is supervector ? (j) supervector initially j).
      World's value _
        (:j is vector ? (j) iconstructure initially j vector))
    "quick _ (%quick ? (true) false).
    :oldWorld. :i. :code.
    World's value _ iconstructure initially oldWorld's value vector.
    "x _ i's ix.
    "y _ i's iy.
    "i _ geticon x y index)
  %'s ?
    (:"j.
      %_ ? (!j _ :) !j eval)
  %copy ? (!iconcontext initially i x y quick code World's value)
  %is ? (ISIT eval)
  %print ?
    (disp _ 'iconcontext initially ".
    i print sp.
    x print sp.
    y print sp.
    quick print.
    disp _ ' "' code print.
    disp _ ' "('.
    World's value map(xi's name print sp).
    disp _ ')')
  %delete ?
    ("oldx _ World's value.
    for j _ oldx length to 6 by - 1 do
      (eq oldx[j] CALLER ? () oldx[j] display delete)))

to iconout i j x v c
  (:i.
  disp _ '"iiii _ icon '.
  i's name print.
  disp _ ' basex+'.
  (i's ix - basex) print.
  sp i's iwd print.
  disp _ ' basey+'.
  (i's iy - basey) print.
  sp i's iht print.
  (null i's frame param(buf) ? (disp _ ' nil.' cr cr)
  sp i's frame print disp _ '.' cr cr).
  ("c _ i's container.
  c has i's ix i's iy ? ()
  disp _ 'change container absolute iiii basex+'.
  (c's ix - basex) print.
  disp _ ' basey+'.
  (c's iy - basey) print.
  disp _ '.' cr cr).
  "v _ ["shape nil "body nil "runcode iconrun "fetcher iconfetch "storer iconstore "value ni
  **l].
  for j _ 1 to v length - 1 by 2 do
    ("x _ i's (v[j])).
    eq x v[j+1] ? ()
    x is iconstructure ? (x map (iconout xi))
    disp _ 'iiii's ' v[j] print disp _ ' _ '.
    x is atom or x is vector ?
      (disp _ '"' x print disp _ '.' cr cr)
    x print disp _ '.' cr cr).
  Icontable[i's name] ?
    (Icontable[i's name] delete))

to iconstructure ii xx : vv
  (%is ? (ISIT eval)
  %copy ?
    ("xx _ vv vector.
```

## PAGE 4

```
    for ii _ 1 to xx length - 1 do
      (xx[ii] _ xx[ii] copy).
    !iconstructure initially xx)
  isnew ?
    (%initially ? ("vv _ supervector initially :)
    "vv _ supervector :)
  %print ?
    (disp _ 'iconstructure initially ['.
    vv map(sp xi print).
    disp _ ' ]')
  eq vv "xx _ apply vv ? () !xx)

to abort (disp _ ' ...aborted')

to and (!:)

to announce x
  (:x.
  within dispframe 192 320 16 16 string 40
    (disp clear.
    disp _ x.
    disp _ '...'))

to blink
  (disp _ 20.
  do 10().
  disp _ 8.
  do 10())

to box x y wd ht
  (penup. goto :x :y. pendn. up. :wd. :ht.
  do 2
    (right 90. go wd.
    right 90. go ht))

to change i j x y basex basey
  (%position ?
    ("i _ geticon :".
    i display erase.
    i's container's value delete i.
    move i to :x :y)
  %size ?
    ("i _ geticon :".
    i's ("basex _ ix. "basey _ iy).
    i display erase.
    i change size :x :y.
    i display shape)
  %container ?
    ((%absolute ?
      ("i _ :.
      "j _ geticon :x+1 :y+1)
    "i _ geticon :".
    "j _ geticon :").
    "x _ i's container.
    i's container _ j.
    (null x ? ()
    x's value is iconstructure ? (x's value delete i)).
    (eq j's displayed "name ? (j's displayed _ "value)).
    eq i j ? ()
    j's value is iconstructure ? (j's value push i)
    eq j's value nil ?
      (j's value _ iconstructure 2.
      j's value push i)
    sorry 'container is not an iconic structure: ' + stringify j's value.
    SELF display erase))

to constant
  (Mouse store "value :)
```

## Uncertain readings

- **PAGE 1, top fragment, line 1** — `(GET obset "DO)[4][14][6] _ "`: the ☞ before `DO` is printed small and raised (like a superscript); read as `"DO`. The fragment is the tail of a definition begun before PAGE 1 (it patches element `[4][14][6]` of obset's DO vector); the lone ☞ at the end of line 1 points at the parenthesised body on lines 2–3. The line-final `).` on line 3 is as printed.
- **PAGE 1, icon header** — the word printed as `value` (4th field group): in this typeface `u` and `v` are nearly identical; `value` is confirmed by unambiguous later occurrences (`World's value`, `SELF value`, etc.). The header wraps mid-word: `... fetcher sto` / `**rer container` — see the wrap-marker note below.
- **PAGE 1, icon %'s section** — line `(."x is vector ?`: a dot-like mark is printed between `(` and `☞x` and is kept here. It may be a print/scan speck; the parallel line below (`("x _ x eval.`) has no such dot. Alternative reading: `("x is vector ?`.
- **Wrap marker `**`** — where a long line wraps mid-word, the continuation line begins with `**`: PAGE 1 icon header (`sto` / `**rer` → `storer`) and PAGE 3 iconout (`"value ni` / `**l].` → `nil]`). The `**` is the listing's wrap marker, not code; join the split word when typing.
- **PAGE 2, icon %change %position %to** — `("x _ - ix - :ix.` and `("y _ - iy - :iy)`: a spaced minus sign precedes `ix` / `iy` (verified at 2× zoom). Possibly the print's unary-negation idiom, or a period misprint for `:ix - ix`; transcribed literally as printed.
- **PAGE 2, icon %change** — the `frame param` clause heading is printed with no ∢ and no ⇒ before its parenthesised body (unlike `%position` / `%size`); transcribed as printed.
- **PAGE 2, icon isnew** — `"name _ stringify :.` and `"frame _ dispframe :ix :iwd :iy :iht :.` both end with a bare `:` (an empty final take-argument slot) before the period; verified at 2× zoom and transcribed literally.
- **`Icontable`** — spelled with a lowercase `t` in all four occurrences (PAGE 2 `push Icontable[oldx[j]]`; PAGE 3 isnew `Icontable['world']`; PAGE 3 iconout ×2), verified at 2.5–4× zoom; an early low-resolution reading suggested `IconTable`, but the zoomed glyph is x-height, i.e. lowercase.
- **`initially` vs `initially`** — the word occurs about 8 times (PAGEs 3–4). In this typeface the `tia`/`lla` sequence is hard to distinguish at 200 dpi; the clearest zoomed instance (PAGE 3, iconcontext isnew: `supervector initially j`) reads `initially`, which is used throughout.
- **PAGE 3, iconout — placeholder name `iiii`** — the name printed inside strings (`'"iiii _ icon '`, `'change container absolute iiii basex+'`, `'iiii's '`) appears to be four letter `i`s; a count of three cannot be fully excluded at this scan quality.
- **PAGE 3, iconout — glyph-only strings** — `disp _ ' _ '.` is a string containing only the ← glyph; whether spaces surround it inside the quotes is uncertain (printed tight). Similarly `(disp _ '"' x print ...)` is a string containing only the ☞ glyph, and PAGE 3 iconcontext %print has strings `'iconcontext initially "` (trailing ☞ inside the string), `' "'` and `' "('`.
- **PAGE 3, iconstructure %is** — printed `(ISIT eval)`; a faint mark after `ISIT` in this one instance could be an apostrophe (`ISIT'`) or a speck. The PAGE 3 iconcontext %is instance shows no apostrophe; transcribed without in both places.
- **PAGE 4, change** — `geticon :".` (×3) and `"j _ geticon :".`: the argument is printed as colon + ☞ glyph with nothing following (presumably "take the pointed-to token of the message"); transcribed literally as `:"`.
- **PAGE 2, icon %size** — the operator in `... / 100) \ 16.` (four occurrences on PAGE 2) is a printed backslash; transcribed as `\`.
- **Closing-paren counts** — verified at zoom for the most nested lines (PAGE 1 %erase and the end of PAGE 1; PAGE 2 `push Icontable[oldx[j]]]))).` — four closing parens; PAGE 2 icon %print ends `...'>')))` — three closing parens). Elsewhere counts are as printed at 200 dpi and could be off by one in the deepest nestings.
- **No DOIT terminator glyph** is printed at the end of any definition on PAGEs 1–4; definitions end with their closing parentheses. (Every `!` in the transcription is the return glyph ⇑ occurring inside code.) If the filin format needs a terminator after each `to`, it is not visible in this listing.
# PYGMALION — Smalltalk-72 source listing, transcription of listing PAGEs 5–8

Source: David Canfield Smith, *PYGMALION: A Computer Program to Model and Stimulate Creative Thought* (Stanford CS-TR-75-499, 1975), appendix "Listing of the Smalltalk Code for PYGMALION".
Transcribed from 200-dpi page renders: PDF pp. 178–181 = listing PAGEs 5–8.
Definitions run across page breaks (`geticon` spans PAGEs 5–6); page headings below follow the listing's own pagination.
Conventions match the PAGEs 1–4 transcription exactly.

Glyph key (project ASCII conventions):

- `%` = section glyph ∢
- `"` = pointing-hand / binding glyph ☞
- `_` = left arrow ← (assignment)
- `?` = fat arrow ⇒ (conditional)
- `!` = up arrow ⇑ (return)
- `☺` = an additional glyph not in the five-glyph key above: a circle containing a face. See Uncertain readings.

## PAGE 5

```
to copy i x y
  (move geticon :"i copy containerless to :x :y)

to create x wd y ht
  (icon 'icon' :x :wd :y :ht nil)

to delete i
  ("i _ (%icon ? (:) geticon :").
  i store "display "delete)

to disk fil basex basey baseicon iiii : : showev
  (%'s ? (!:"x eval)
  :fil.
  %fetch ?
    (:basex. :basey.
    filin fil.
    baseicon display shape.
    Icontable[baseicon's name] _ baseicon copy containerless)
  %store ?
    ("baseicon _ geticon :".
    "basex _ baseicon's ix.
    "basey _ baseicon's iy.
    filout fil "(baseicon)))

to drawline x y
  (goto :x + ix :y + iy)

to Eval
  ((geticon :") eval)

to extend x attrib
  (:"attrib.
  "x _ CALLER's (attrib).
  cr disp _ 'need more instructions for ' + CALLER's name.
  (x is iconcontext ? ("x _ x's code)).
  (eq Remember's value x ? (remember resume)
  remember start with x).
  repeat (eq Remember's value x ? (World run) done))

to fetch i
  ("i _ geticon :".
  Mouse store "value i fetch :")

to getbutton m n
  ("n _ 0.
  repeat
    (0 = "m _ mouse 7 ? (black ! n)
    "mousex _ mouse 8.
    "mousey _ mouse 9.
    n = m ? ()
    "n _ m.
    (m > 3 ?
      ("m _ m - 4.
      Mouse's (black box ix iy + 12 iwd - 1 17))
    Mouse's (white box ix iy + 12 iwd - 1 17)).
    (m > 1 ?
      ("m _ m - 2.
      Mouse's (black box ix iy + 68 iwd - 1 17))
    Mouse's (white box ix iy + 68 iwd - 1 17)).
    (m > 0 ?
      (Mouse's (black box ix iy + 40 iwd - 1 17))
    Mouse's (white box ix iy + 40 iwd - 1 17))))

to geticon x y v i
  (:x is vector ?
    ("i _ World.
    %_ ?
      (:v.
      for y _ 1 to x length - 2 do ("i _ i's value[x[y]])).
```

## PAGE 6

```
    "i's value[x[x length - 1]] _ v)
  for y _ 1 to x length - 1 do ("i _ i's value[x[y]]).
  !i)
:y.
%top ?
  (%index ? (![World's value map until (xi has x y) index])
  !World's value map until(xi has x y))
%index ?
  ("v _ supervector 5.
  getindex x y World's value.
  !v vector)
"i _ get1 x y World's value ? (!i) !World)

to getindex x y z i xi
  (:x. :y.
  for i _ 1 to :z length do
    ("xi _ z[i].
    xi's displayed is false ? (!false)
    v _ i.
    (xi's value is iconstructure ?
      (getindex x y xi's value ? (!true))).
    xi has x y ? (!true) v pop).
  !false)

to get1 x y z i j xi
  (:x. :y.
  for i _ 1 to :z length do
    ("xi _ z[i].
    xi's displayed is false ? (!false)
    (xi's value is iconstructure ?
      ("j _ get1 x y xi's value ? (!j))).
    xi has x y ? (!xi)).
  !false)

to IF i x y
  (Mouse store "value 'if'.
  "i _ memory fetch :x :y.
  :"x.
  :"y.
  i's value[2]'s body _ x.
  i's value[3]'s body _ y.
  !i)

to init
  (PUT USER "DO "(World run).
  "disp _ Smalltalk's frame.
  disp clear.
  World's frame fclear.
  World display shape.)

to makeline x y
  (penup. goto :x :y.
  pendn. goto :x :y)

to max x y
  (:x > :y ? (!x) !y)

to memory i x y
  (%fetch ?
    (:x. :y.
    "i _ Icontable[Mouse's value] ? (!move i copy to x y)
    sorry '<icon ' + stringify Mouse's value + '> is not in memory')
  %store ?
    ("i _ geticon :".
    Icontable[i's name] _ i copy containerless))

to memq x v
  (:x.
  !0 < :v[1 to v length] find x)
```

## PAGE 7

```
to min x y
  (:x < :y ? (!x) !y)

to move i x y
  (:i.
  %to.
  change container absolute i :x :y.
  i change position to x y.
  i display shape.
  !i)

to nameout i
  (:i's
    ("displayed _ "name.
    frame frame - 1.
    frame show.
    within dispframe ix iwd iy - 16 16 string 100(disp _ name)))

to neg x
  (:x < 0 ? (![x]) !x)

to opcode op i x y
  ("i _ icon :"op :x 176 :y 64 nil.
  icon " i's ix + 16 48 i's iy + 16 32 nil.
  icon " i's ix + 112 48 i's iy + 16 32 nil.
  i display _ "shape.
  i's shape _ "
    (SELF display name.
    value[1] display value.
    value[2] display value).
  "x _ "(SELF display value _
    Mouse store "value value[1]'s value ☺ value[2]'s value).
  x[15] _ op.
  i's body _ x[1 to x length].
  !i)

to opcode1 op i j x y
  (:"op.
  "i _ icon " :x 112 :y 64 nil.
  "j _ geticon x y index.
  ["text, op, j, 16, 24] eval.
  icon " i's ix + 48 48 i's iy + 16 32 nil.
  i display _ "shape.
  "x _ "
    (text name ☺ 16 24.
    value[1] display value).
  x[3] _ j.
  i's shape _ x[1 to x length].
  "x _ "(SELF display value _
    Mouse store "value ☺ value[1]'s value).
  x[9] _ op.
  i's body _ x[1 to x leugth].
  !i)

to or
  (:. !true)

to plot
  ((null GET xplot "DO ? (filin 'xplot')).
  disp fclear.
  xplot :.
  disp show)

to refresh i
  ("i _ geticon :".
  i display erase.
  i display shape)
```

## PAGE 8

```
to remember i x CALLER
  (%start ?
    (announce 'remembering'.
    "remembermode _ true.
    %with ?
      (Remember's value _ :x.
      Remember's frame clear.
      within Remember's frame
        (for i _ 1 to x length - 1 do (cr x[i] print)))
    :"x.
    Remember's value _ supervector initially[[ "extend x]].
    Remember's frame clear)
  %stop ?
    (remembermode is false ? ()
    Remember's value[end] _ nil.
    announce 'stopped remembering'.
    "remembermode _ false.
    Remember's frame clear)
  %suspend ? (remembermode ?
    (announce 'temporarily stopped remembering'.
    "remembermode _ false))
  %resume ?
    (Remember's value ?
      (announce 'remembering'.
      "remembermode _ true))
  :x.(remembermode ?
    ("i _ Remember's value pop.
    Remember's value push x.
    Remember's value push i.
    within Remember's frame(cr x print))).
  %doit ? (!x eval) !x)

to REPEAT i x y
  (Mouse store "value 'repeat'.
  "i _ memory fetch :x :y.
  :"x.
  i's value[1]'s body _ x.
  !i)

to setmouse x y z
  (:x. :y. :z.
  within Mouse's frame
    (disp clear.
    cr disp _ x cr.
    cr disp _ y cr.
    cr disp _ z))

to Show i
  ("i _ geticon :".
  i store "display :")

to showicon i x y
  (:i change position to :x :y.
  within dispframe 112 400 32 432 nil(disp fclear.
  :i's value map from 6(xi display shape))

to sorry
  (cr disp _ 'sorry, ' disp _ :.
  cr disp _ 'last operation aborted'.
  cr disp _ 'read-eval-print loop -- type done to proceed:'.
  ev)

to startline x y
  (penup. goto :x + ix :y + iy. pendn)

to store i x
  ("i _ geticon :".
  i store :"x Mouse's value)
```

## Uncertain readings

- **The face glyph `☺`** — PAGE 7, three occurrences (opcode: `value[1]'s value ☺ value[2]'s value`; opcode1: `(text name ☺ 16 24.` and `Mouse store "value ☺ value[1]'s value`). A glyph outside the five-glyph key: a circle containing a face (two eyes and a mouth; the opcode1 second instance is inked more like a circled spiral, but the opcode and opcode1-first instances are unmistakably a face). In all three places it stands as a dummy token inside a code template that the rest of the definition patches afterwards (`x[15] _ op`, `x[9] _ op`, `x[3] _ j` respectively — the glyph sits exactly at the patched position), so it functions as a placeholder in quoted code. Transcribed as `☺` (U+263A); which Smalltalk-72 keyboard character it corresponds to is not established here.
- **`initially` — supported spelling** — PAGE 8, remember %start: `Remember's value _ supervector initially[[ "extend x]].` At 3× zoom the word shows a clear `t` followed by `i` and `a` (`...initia...`), i.e. the `tia` reading, supporting `initially` against the `lla` alternative left open in PAGEs 1–4. `initially` is used there and is consistent with the PAGEs 3–4 choice.
- **PAGE 7, opcode1 — misprint `leugth`** — the last-but-one line is printed `i's body _ x[1 to x leugth].`, with a `u` where `length` is meant (verified at 3–6× zoom; the parallel `x[1 to x length]` in opcode, and opcode1's own `i's shape _ x[1 to x length].` two lines earlier, both show a clear `n`). Transcribed literally as printed.
- **PAGE 6, first line** — the mark before `i's value[x[x length - 1]] _ v)` is a small raised glyph, read as the pointing hand `"` (compare the small raised ☞ noted in the PAGE 1 fragment of PAGEs 1–4). Alternative: a print speck, in which case the line begins plainly `i's value...`. The hand reading fits the store-branch (`%_`) context: the whole line is the store into the last element.
- **PAGE 6, getindex — `v _ i.`** — verified at zoom: this assignment has NO pointing hand before `v`, unlike most assignments in the listing (it writes through to the caller's `v` — the supervector built in geticon's %index section). Transcribed literally.
- **PAGE 5, delete — `(%icon ? ...`** — the glyph before `icon` is the same eyeball/section glyph ∢ as the section heads (shape verified at zoom against `%top`, `%fetch`, `%store` on the same pages), so it is transcribed `%icon`; the same construction appears in geticon's %top section as `(%index ? ...`. These are in-body uses of the glyph, testing which message pattern was matched, not section headings.
- **PAGE 5, getbutton — closing parens** — the final line is printed `Mouse's (white box ix iy + 40 iwd - 1 17))))` (four closing parens, verified at zoom). Together with the unparenthesised statement sequence after `repeat`, the exact division between repeat-body and definition-body closings is not typographically distinguished; transcribed as printed.
- **PAGE 7, move — `%to.`** — the section heading is printed as the section glyph followed by `to.` with NO `?` (⇒) after it; the body follows on the next lines. Transcribed as printed. Likewise printed without a section glyph: geticon's `:y.` clause (PAGE 6), and remember's `:x.(remembermode ? ...)` default clause (PAGE 8), where the `(` follows `:x.` with no space.
- **PAGE 5, disk header — `iiii : : showev`** — `iiii` is again the four-i placeholder name (cf. PAGE 3, iconout). The two bare colons before `showev` are as printed: two empty take-slots in the header pattern (cf. the bare `:` endings noted on PAGE 2). Appears once only here.
- **PAGE 8, showicon — `:i's value`** — verified at zoom: a plain colon directly before `i's`, no pointing hand. Transcribed as printed (`:i's value map from 6(xi display shape))`).
- **PAGE 8, remember %with** — at full-page resolution an apparent lone line `Remember's frame` appears between `Remember's frame clear.` and the `for` line; at zoom it resolves to `within Remember's frame` (the word `within` is faint in the scan). Transcribed as the single `within` line.
- **PAGE 7, opcode1 — `value[1]` speck** — in one rendering the bracket in `Mouse store "value ☺ value[1]'s value` appears as `[.1]`; a dot-like speck inside the bracket. The parallel opcode instance is clean `value[1]`; transcribed `value[1]`.
- **Closing-paren counts** — verified at zoom for the most nested lines: PAGE 5 delete, disk (ends `"(baseicon)))`), extend, geticon's PAGE 6 continuation (%top ends `y))`, %index, final `!World)`), getindex/get1 tails (`(!j))).`, `(!xi)).`), PAGE 7 opcode/opcode1 templates and nameout (ends `name)))`), PAGE 8 remember (%with line ends `print)))`, default clause ends `))).`, final `!x)`). Elsewhere counts are as printed at 200 dpi and could be off by one in the deepest nestings.
- **No DOIT terminator glyph** is printed at the end of any definition on PAGEs 5–8 (same as PAGEs 1–4); definitions end with their closing parentheses.
# PYGMALION — Smalltalk-72 source listing, transcription of listing PAGEs 9–12

Source: David Canfield Smith, *PYGMALION: A Computer Program to Model and Stimulate Creative Thought* (Stanford CS-TR-75-499, 1975), appendix "Listing of the Smalltalk Code for PYGMALION".
Transcribed from 200-dpi page renders: PDF pp. 182–185 = listing PAGEs 9–12.
Definitions run across page breaks (`table` spans PAGEs 9–10; `opcreate` spans PAGEs 11–12); page headings below follow the listing's own pagination.
Conventions match the PAGEs 1–4 and PAGEs 5–8 transcriptions exactly.

Glyph key (project ASCII conventions):

- `%` = section glyph ∢
- `"` = pointing-hand / binding glyph ☞
- `_` = left arrow ← (assignment)
- `?` = fat arrow ⇒ (conditional)
- `!` = up arrow ⇑ (return)
- `☺` = face-in-circle glyph (noted on PAGEs 7–8; does not occur on PAGEs 9–12)

## PAGE 9

```
to striugify x disp
  (:x is string ? (!x)
  "disp _ superstring 10.
  x print.
  !disp string)

to superstring xx : vec end
  (%_ ?
    (:xx is string ?
      ("vec _ vec[1 to end + xx length].
      vec[end + 1 to "end _ end + xx length] _ xx.
      !xx)
    vec length < "end _ end + 1 ?
      ("vec _ vec[1 to 2 * end - 1].
      !vec[end] _ xx)
    !vec[end] _ xx)
  %string ? (!vec[1 to end])
  isnew ?
    ("vec _ string :.
    "end _ 0))

to supervector ii xx xi : vec end
  (%_ ?
    (vec length > "end _ end + 1 ? (!vec[end] _ :)
    "vec _ vec[1 to 2 * end].
    !vec[end] _ :)
  %map ?
    (%until ?
      (:"xx.
      for ii _ 1 to end do
        ("xi _ vec[ii].
        xx eval ? (%index ? (!ii) !xi)).
      %index ? (!0) !false)
      "xi _ (%from ? (:) 1).
      :"xx.
      for ii _ xi to end do
        ("xi _ vec[ii].
        xx eval))
  %push ? (!SELF _ :)
  %pop ?
    (end = 0 ? (!nil)
    "xx _ vec[end].
    vec[end] _ nil.
    "end _ end - 1.
    !xx)
  %length ? (!end)
  %vector ? (!vec[1 to end + 1])
  %eval ? (!vec eval)
  %delete ?
    ("ii _ vec[1 to end] find :.
    ii = 0 ? ()
    vec[ii to end - 1] _ vec[ii + 1 to end].
    vec[end] _ nil.
    "end _ end - 1)
  %is ? (ISIT eval)
  %print ? (vec[1 to end + 1] print)
  isnew ?
    (%initially ?
      ("end _ :vec length - 1.
      !SELF)
    "vec _ vector :.
    "end _ 0.
    !SELF)
  eq vec "xx _ apply vec ? () !xx)

to table i x : names values
  (%[ ?
    (:x. %].
    "i _ names map until (x = xi) index.
```

## PAGE 10

```
    %_ ?
      (i = 0 ?
        (names _ x.
        !values _ :)
      :x.
      !values[i] _ x)
    i = 0 ? (!false)
    %delete ?
      (names delete names[i].
      values delete values[i])
      !values[i])
    isnew ?
      ("names _ supervector :i.
      "values _ supervector i)
    %print ? (names print))

to text s i x y
  (:s.
  "i _ geticon :".
  "x _ i's ix + :.
  "y _ i's iy + :.
  within dispframe x 256 y 256 string 100(disp _ s))

to waitmouse n x y z
  (setmouse :x :y :z.
  "topbutton _ "midbutton _ "botbutton _ false.
  repeat
    ((0 = mouse 7 ? ()
    "n _ getbutton.
    n = 3 ? (Mouse's frame show. opplot) done).
  Mouse's frame clear.
  n = 4 ? ("topbutton _ true)
  n = 1 ? (eq y dashes ? (abort) "midbutton _ true)
  n = 2 ? (eq z dashes ? (abort) "botbutton _ true)
  abort)

to within disp
  (:disp.
  !(:") eval)

to write i v x wd y ht
  (:i.
  "v _ stringify :.
  "wd _ min i's iwd 8 * v length.
  "ht _ min i's iht 16 *
    (1 + (v length - 1) / i's iwd / 8).
  "x _ i's ix + 4 + (i's iwd - wd) / 2.
  "y _ i's iy + 2 + (i's iht - ht) / 2.
  i's frame frame - 1.
  i's frame fclear.
  within dispframe x wd y ht string 100(disp _ v))

to [ v i
  ("v _ vector 10.
  "i _ 0.
  repeat
    (%] ? (!v[1 to i + 1])
    v["i _ i + 1] _ :.
    %,.
    i : v length ? ("v _ v[1 to 2 * v length])))

to < i
  (%icon ? ("i _ Icontable[:i]. %>). !i))

to op1 op
  (:"op.
  waitmouse ' position' dashes dashes.
  topbutton ?
    (remember["opcode1, op, mousex \ 16, mousey \ 16] doit.))
```

## PAGE 11

```
to op2 op
  (:"op.
  waitmouse ' position' dashes dashes.
  topbutton ?
    (remember["opcode, op, mousex \ 16, mousey \ 16] doit.))

to opbody i
  (waitmouse ' define body' ' fetch body' ' store body'.
  topbutton ?
    ("i _ geticon mousex mousey.
    sp disp _ i's name.
    i's body is iconcontext ?
      (remember start with i's body's code)
    remember start body.
    i's body _ iconcontext World i Remember's value.
    Icontable[i's name] ?
      (Icontable[i's name]'s body _ i's body copy)
    cr disp _ 'do you want ' + i's name + ' saved in memory? (y or n)'.
    memq read[1] "(y Y) ?
      (Icontable[i's name] _ i copy containerless))
  midbutton ?
    (remember["fetch, geticon mousex mousey index, "body] doit)
  botbutton ?
    (remember["store, geticon mousex mousey index, "body] doit))

to opchange i j
  (waitmouse ' change pos' ' change size' ' change cont'.
  topbutton ?
    ("i _ geticon mousex mousey.
    eq i World ? (sorry 'cant change position of world')
    "j _ geticon mousex mousey index.
    waitmouse ' upper left' dashes dashes.
    topbutton ?
      (remember["change, "position, j, mousex\16, mousey\16] doit))
  midbutton ?
    ("i _ geticon mousex mousey.
    eq i World ? (sorry 'cant change size of world')
    "j _ geticon mousex mousey index.
    waitmouse ' lower right' dashes dashes.
    topbutton ?
      (remember["change, "size, j,
        (100 * mousex - i's ix) / i's iwd,
        (100 * mousey - i's iy) / i's iht] doit))
  botbutton ?
    ("i _ geticon mousex mousey index.
    waitmouse ' container' dashes dashes.
    topbutton ?
      (remember["change, "container, i, geticon mousex mousey index] doit)))

to opconstant
  (cr disp _ 'value? '.
  remember["constant, read eval] doit)

to opcopy i
  (waitmouse ' copy icon' dashes dashes.
  topbutton ?
    ("i _ geticon mousex mousey index.
    waitmouse ' position' dashes dashes.
    topbutton ?
      (remember["copy, i, mousex\16, mousey\16] doit)))

to opcreate n started x wd y ht
  ("started _ false.
  setmouse ' set point' ' del point' '   quit'.
  repeat
    ("n _ getbutton.
    n = 4 ?
      (Mouse's (white box ix iy + 12 iwd - 1 17 black).
```

## PAGE 12

```
      started is false ?
        ("x _ mousex \ 16.
        "y _ mousey \ 16.
        "wd _ "ht _ 0.
        "started _ true).
      mem 65 _ 1 'XOR ink'.
      box x y wd ht.
      mem 65 _ 0.
      "wd _ (mousex \ 16) - x.
      "ht _ (mousey \ 16) - y.
      (wd < 0 ?
        ("wd _ - wd.
        "x _ mousex \ 16)).
      (ht < 0 ?
        ("ht _ - ht.
        "y _ mousey \ 16)).
      remember["create x wd y ht] doit.
      "started _ false)
    n = 1 ?
      (Mouse's (white box ix iy + 40 iwd - 1 17 black).
      started ?
        (mem 65 _ 1.
        box x y wd ht.
        mem 65 _ 0.
        "wd _ "ht _ 0.
        "started _ false))
    n = 2 ?
      (done with Mouse's frame clear)
    started ?
      (mem 65 _ 1.
      box x y wd ht.
      box x y "wd _ (mx \ 16) - x "ht _ (my \ 16) - y.
      mem 65 _ 0)))

to opdelete
  (waitmouse ' delete icon' dashes dashes.
  topbutton ?
    (remember["delete, geticon mousex mousey index] doit))

to opdisk i j fil
  (waitmouse '  fetch' '  store' dashes.
  topbutton ?
    (cr disp _ 'please type a file name: '.
    "fil _ read eval.
    fil is string ?
      (remember["disk, fil, "fetch, mousex \ 16, mousey \ 16] doit)
    abort)
  midbutton ?
    ("i _ geticon mousex mousey.
    "j _ geticon mousex mousey index.
    (i's name = 'icon' ?
      (cr disp _ 'please type a name (a string) for the icon: '.
      i display name _ read eval)).
    cr disp _ 'please type a file name: '.
    "fil _ read eval.
    fil is string ?
      (sp disp _ i's name.
      remember ["disk, fil, "store, j] doit)
    abort))

to opdisplay
  (waitmouse '  on' '  off' dashes.
  topbutton ? (remember "("displaymode _ true) doit)
  midbutton ? (remember "("displaymode _ false) doit))

to opdraw i n started xstart ystart xstop ystop
  ("started _ false.
  waitmouse ' relative to' dashes dashes.
  topbutton is false ? ()
```

## Uncertain readings

- **PAGE 9, first definition header — misprint `striugify`** — the header is printed `to striugify x disp`, with a `u` where `stringify` is meant. Verified at 5× zoom side-by-side against the call site in `write` (PAGE 10: `"v _ stringify :.`), where the corresponding letter is a closed-top `n`; the header glyph is an open-top, bottom-joined `u` — a genuine print difference, not a scan artifact (same class of misprint as PAGE 7 opcode1's verified `leugth`). All call sites read `stringify` (also PAGEs 4 and 6). Transcribed literally as printed; flagging here because anyone typing the listing in will need to reconcile the name.
- **PAGE 9, supervector %initially** — printed in the isnew section; reads `initially` (the `tia` spelling), consistent with the clearer PAGE 8 instance that settled the PAGEs 1–4 open question. Used here without further flagging per instance.
- **PAGE 9, supervector %is** — `(ISIT eval)`: the faint tick after `ISIT` noted on PAGEs 3–4 is again visible in this instance; transcribed without an apostrophe, consistent with the earlier pages.
- **PAGE 9, supervector isnew — `"end _ 0.`** — a faint extra dot precedes the `0` in the scan (the line could conceivably read `"end _ .0.`); the parallel superstring isnew line (`"end _ 0))`) is clean, and the dot is read as scan noise. Transcribed `"end _ 0.`.
- **PAGE 10, table %_ section — handless assignments** — `(names _ x.`, `!values _ :)` and `!values[i] _ x)` are printed with NO pointing hand before `names` / `values` (verified at zoom), unlike most assignments in the listing; compare getindex's handless `v _ i.` (PAGE 6, written through to the caller's variable). Transcribed literally.
- **PAGE 10, class `[` — the growth test `i : v length ?`** — the mark between `i` and `v length` is a colon (two round vertically-stacked dots, verified at 3× zoom), not an `=`: anomalous, since the listing elsewhere uses `=` for the equality test (table's `(x = xi)`, supervector's `end = 0`). Possibly a misprint for `=` or `>`; transcribed literally as printed. The preceding lone section line `%,.` is the section glyph followed by a comma — the section that matches the comma token between elements of the bracket construction (the other section is `%]`, matching the closing bracket).
- **PAGE 10, waitmouse — `(abort)`** — in the two conditional lines (`eq y dashes ? (abort) ...`, `eq z dashes ? (abort) ...`) and the final `abort)`, the second letter of `abort` is b/h-ambiguous at this scan quality; the definition on PAGE 4 is unambiguously `abort`, and the word is transcribed `abort` throughout.
- **PAGE 11, opbody — `memq read[1] "(y Y) ?`** — the bracket contents are read as `1`; a vertical mark inside the brackets may be scan doubling of the bracket edge. No other candidate reading fits (`memq`'s first argument here is the first element of what `read` returns).
- **PAGE 11, opchange, topbutton sorry string** — in `'cant change position of world'` the `h` of the first `change` is damaged in the scan (the word reads `c'ange`); the midbutton instance `'cant change size of world'` is clean. Transcribed `change` in both.
- **PAGE 11, opcreate — setmouse third string `'   quit'`** — the leading spaces before `quit` are visibly wider than the single leading space of `' set point'` and `' del point'`; counted as three spaces, but two cannot be excluded at this scan quality.
- **PAGE 12, opcreate — spaced vs tight `\`** — inside the `n = 4` body the divisions are printed spaced (`mousex \ 16`, `(mx \ 16)`), while most `remember[...]` argument lists print them tight (`mousex\16`, PAGEs 10–11 op1/op2/opchange/opcopy) — except opdisk's topbutton list (PAGE 12), which is spaced again (`mousex \ 16, mousey \ 16`). All transcribed as printed, line by line. Also note `box x y "wd _ (mx \ 16) - x "ht _ (my \ 16) - y.` uses the globals `mx` / `my`, not `mousex` / `mousey`.
- **PAGE 12, opcreate — `mem 65 _ 1 'XOR ink'.`** — after the assignment, the string `'XOR ink'` stands as a separate expression on the same line (presumably a comment on the ink mode being set); transcribed as printed.
- **PAGE 12, opdelete — `index`** — the word's `n` is merged with the following letters at full-page resolution (reads `irdex`); resolved as `index` against the clean instances of the same word on PAGEs 11–12.
- **PAGE 12, opdisk / opdisplay waitmouse labels** — `'  fetch' '  store'` and `'  on' '  off'` appear to carry TWO leading spaces (the gap after the opening quote is visibly wider than in opbody's / opchange's one-space labels); transcribed with two spaces, but one space cannot be fully excluded.
- **PAGE 12, opdisk midbutton — `remember [` with a space** — the store branch prints `remember ["disk, fil, "store, j] doit)` with a space between `remember` and `[`, unlike every other `remember[...]` in these pages (including opdisk's own topbutton branch). Transcribed as printed.
- **Closing-paren counts** — verified at zoom for the most nested lines: PAGE 9 superstring (`"end _ 0))`) and supervector (final `!xx)`, isnew tail); PAGE 10 waitmouse (`done).`, final `abort)`), `[` (final `length])))`), `<` (`!i))`); PAGE 11 opbody (`containerless))`), opchange (final `doit)))`), opcopy (final `doit)))`); PAGE 12 opcreate (`mem 65 _ 0)))`), opdisk (`abort))`). Elsewhere counts are as printed at 200 dpi and could be off by one in the deepest nestings.
- **No DOIT terminator glyph** is printed at the end of any definition on PAGEs 9–12 (same as PAGEs 1–8); definitions end with their closing parentheses. `opdraw` continues past PAGE 12 (its body is cut off at `topbutton is false ? ()`).
# PYGMALION — Smalltalk-72 source listing, transcription of listing PAGEs 13–17 (end of listing)

Source: David Canfield Smith, *PYGMALION: A Computer Program to Model and Stimulate Creative Thought* (Stanford CS-TR-75-499, 1975), appendix "Listing of the Smalltalk Code for PYGMALION".
Transcribed from 200-dpi page renders: PDF pp. 186–190 = listing PAGEs 13–17.
Definitions run across page breaks (`opdraw` spans PAGEs 12–13; `opmemory` spans PAGEs 13–14; `optext` spans PAGEs 14–15; `initicons` spans PAGEs 15–16; `initmenu` spans PAGEs 16–17); page headings below follow the listing's own pagination.
Conventions match the PAGEs 1–4, PAGEs 5–8, and PAGEs 9–12 transcriptions exactly.

Glyph key (project ASCII conventions):

- `%` = section glyph ∢
- `"` = pointing-hand / binding glyph ☞
- `_` = left arrow ← (assignment)
- `?` = fat arrow ⇒ (conditional)
- `!` = up arrow ⇑ (return)
- `☺` = face-in-circle glyph (dummy token in a code template; occurs once, PAGE 15, in `initall`)

## PAGE 13

```
    "i _ geticon mousex mousey.
    setmouse ' start line' ' stop line' '   quit'.
    repeat
      ("n _ getbutton.
      n = 4 ?
        (Mouse's (white box ix iy + 12 iwd - 1 17 black).
        started ?
          (remember["drawline, xstop - i's ix, neg ystop - i's iy].
          "xstart _ xstop.
          "ystart _ ystop)
        "xstart _ "xstop _ mousex.
        "ystart _ "ystop _ mousey.
        remember["startline, xstart - i's ix, neg ystart - i's iy].
        "started _ true)
      n = 1 ?
        (Mouse's (white box ix iy + 40 iwd - 1 17 black).
        started ?
          (remember["drawline, xstop - i's ix, neg ystop - i's iy].
          "started _ false))
      n = 2 ?
        ((started ?
          (mem 65 _ 1 'XOR ink'.
          makeline xstart ystart xstop ystop.
          mem 65 _ 0)).
        done with Mouse's frame clear)
      started ?
        (mem 65 _ 1.
        makeline xstart ystart xstop ystop.
        makeline xstart ystart "xstop _ mx "ystop _ my.
        mem 65 _ 0)))

to opeval
  (waitmouse ' eval icon' dashes dashes.
  topbutton ?
    (remember["Eval, geticon mousex mousey index] doit))

to opexit
  (PUT USER "DO sysUSER.
  "disp _ sysDISP.
  remember suspend.
  World's frame fclear.
  disp frame - 1.)

to opif
  (waitmouse '  position' dashes dashes.
  topbutton ?
    (remember["IF, mousex \ 16, mousey \ 16,
      supervector initially "((extend body)),
      supervector initially "((extend body))] doit))

to opmemory i j
  (waitmouse '   fetch' '   store' ' fetch mouse'.
  topbutton ?
    (cr disp _ 'please type a name (a string) for the icon: '.
    remember["constant, read eval] doit.
    remember["memory, "fetch, mousex \ 16, mousey \ 16] doit)
  midbutton ?
    ("i _ geticon mousex mousey.
    "j _ geticon mousex mousey index.
    (i's name = 'icon' ?
      (cr disp _ 'please type a name (a string) for the icon: '.
      i store "name read eval)).
    (Icontable[i's name] ?
      (cr i print disp _ ' is already in memory'.
      cr disp _ 'type y to replace: '.
      memq read[1] "(y Y) ? () !abort)).
    sp disp _ i's name.
    remember ["memory, "store, j] doit)
  botbutton ?
```

## PAGE 14

```
    (remember["memory, "fetch, mousex \ 16, mousey \ 16] doit))

to opname (repeat
  (waitmouse ' fetch name' ' store name' '   quit'.
  topbutton ?
    (remember["fetch, geticon mousex mousey index, "name] doit)
  midbutton ?
    (remember["store, geticon mousex mousey index, "name] doit)
  botbutton ? (done)))

to opnext ()

to opplot fil
  (cr disp _ 'please type a file name: '.
  "fil _ read eval.
  fil is string ? (remember["plot, fil] doit) abort)

to oprefresh (repeat
  (waitmouse 'refresh icon' dashes '   quit'.
  topbutton ?
    (remember["refresh, geticon mousex mousey index] doit)
  botbutton ? (done)))

to opremember
  (waitmouse '   stop' '   suspend' '   resume'.
  topbutton ? (remember stop)
  midbutton ? (remember suspend)
  botbutton ? (remember resume))

to oprepeat
  (waitmouse '  position' dashes dashes.
  topbutton ?
    (remember["REPEAT, mousex \ 16, mousey \ 16,
      supervector initially "((extend body))] doit))

to opshape i
  (waitmouse 'define shape' ' fetch shape' ' store shape'.
  topbutton ?
    ("i _ geticon mousex mousey.
    sp disp _ i's name.
    i's shape is iconcontext ?
      (remember start with i's shape's code)
    remember start shape.
    i's shape _ iconcontext quick World i Remember's value.
    Icontable[i's name] ?
      (Icontable[i's name]'s shape _ i's shape copy))
  midbutton ?
    (remember["fetch, geticon mousex mousey index, "shape] doit)
  botbutton ?
    (remember["store, geticon mousex mousey index, "shape] doit))

to opshow i j
  (waitmouse ' show name' ' show value' ' show shape'.
  topbutton ?
    ("i _ geticon mousex mousey.
    "j _ geticon mousex mousey index.
    (eq i display "name ?
      (eq i's container World ? ()
      j[j length - 1] _ nil.
      "j _ j[1 to j length - 1])).
    remember["Show, j, "name] doit)
  midbutton ?
    (remember["Show, geticon mousex mousey index, "value] doit)
  botbutton ?
    ("j _ geticon mousex mousey index.
    remember["Show, j, "shape] doit))

to optext i j s
  (waitmouse ' relative to' dashes dashes.
```

## PAGE 15

```
    topbutton ?
      ("i _ geticon mousex mousey.
      "j _ geticon mousex mousey index.
      cr disp _ 'please type the text (a string) to be displayed: '.
      "s _ stringify read eval.
      waitmouse '  position' dashes dashes.
      topbutton ?
        (remember["text, s, j, mousex - i's ix, mousey - i's iy + 16] doit)))

to optrace
  (waitmouse ' trace icon' 'untrace icon' dashes.
  topbutton ?
    (remember["trace, geticon mousex mousey index, "on] doit)
  midbutton ?
    (remember["trace, geticon mousex mousey index, "off] doit))

to opvalue n
  (setmouse ' fetch value' ' store value' ' ------------'.
  repeat
    ("n _ getbutton.
    n = 4 ?
      (Mouse's frame clear.
      remember["fetch, geticon mousex mousey index, "value] doit.
      done)
    n = 1 ?
      (Mouse's frame clear.
      remember["store, geticon mousex mousey index, "value] doit.
      done)
    CALLER has mx my ? ()
    done with Mouse's frame clear))

to initall
  (disk's
    (to showev x
      (disp _ '"baseicon _ '.
      iconout :x eval)).
    (memq "\ GET number "DO ? ()
    addto number "(%\ ? (!:x * (SELF + x / 2) / x)).
    addto dispframe "(%print ? (buf print)).
    (GET dispframe "DO)[59][50] _ 0.
    (GET pshow "DO)[10][4] _ 6.
    (GET pshow "DO)[22][34] _ "(: "# ![ % ? ☺ ).
    (GET file "DO)[75][24][4] _ "
      (dp0 evals filesopen map "
        (vec[i] evals "("dirinst _ nil)))).
    "sysUSER _ GET USER "DO.
    "sysDISP _ disp).
  "dashes _ ' ------------'.
  "run _ "run.
  "Icontable _ table 10.
  Icontable['world'] _ nil.
  "iconrun _ "(opvalue).
  "iconfetch _ "([CALLER "'s x] eval).
  "iconstore _ "
    (eq x "display ? ([CALLER "display y] eval)
    [CALLER "display x "_ "" y] eval).
  "specialstore _ "(sorry 'cant change ' + stringify CALLER).
  "displaymode _ true.
  "remembermode _ false.
  initworld initmenu initmouse initremember initsmalltalk initicons.
  World's frame clear.
  disp frame -1.
  "initworld _ "initmenu _ "initmouse _ "initremember _ "initsmalltalk _ "initicons _ "inita
**ll _ nil)

to initicons i baseicon basex basey
  ("basex _ 192.
  "basey _ 192.
```

## PAGE 16

```
  "baseicon _ "i _ icon 'if' basex+0 basey+0 112 nil.
  i's shape _ "(value[1] display name. value[2] display value. value[3] display value. startline
**66 18. drawline 124 18. drawline 114 10. drawline 114 26. drawline 121 18. startline 66 34.
**drawline 104 77. drawline 92 75. drawline 101 65. drawline 104 77).
  i's body _ "( value [ 1 ] 's value ? ( value [ 2 ] eval ) value [ 3 ] eval ).

  "i _ icon '?' basex+0 64 basey+0 32 ' '.
  i's runcode _ "( opvalue ).

  "i _ icon 'true branch' basex+128 64 basey+0 32 ' '.
  i's shape _ "( SELF display value ).
  i's value _ true.

  "i _ icon 'false branch' basex+96 64 basey+80 32 ' '.
  i's shape _ "( SELF display value ).
  i's value _ false.

    Icontable['if'] _ baseicon copy containerless.
    baseicon display delete.

  "baseicon _ "i _ icon 'repeat' basex+0 48 basey+0 32 nil.
  i's shape _ "(CALLER display value. startline 23 33. drawline 23 59. drawline -31 60. drawline
**-31 (-38). drawline 23 (-38). drawline 23 (-2). drawline 13 (-13). drawline 33 (-13). drawli
**ne 23 (-2)).
  i's value _ ' loop'.

    Icontable['repeat'] _ baseicon copy containerless.
    baseicon display delete)

to initmenu i
  ("Menu _ Icontable['menu'] _ icon 'menu' 16 80 32 647 string 300.
  Menu's shape _ "(nameout SELF).
  Menu's runcode _ "
    (setmouse '   doit' dashes dashes.
    repeat
      (getbutton = 4 ?
        (Mouse's frame clear.
        "x _ (Menu's frame mfindt mousex mousey) / 2.
        0 < x < menunames length + 1 ?
          (sp menunames[x] print.
          "operation _ menuops[x].
          eq operation "undefined ?
            (done with disp _ ' undefined')
          World's (operation eval).
          disp _ ' ok'.
          done))
      SELF has mx my ? ()
      done with Mouse's frame clear)).
  Menu's fetcher _ iconfetch.
  Menu's storer _ specialstore.
  "menunames _ supervector 50.
  "menuops _ supervector 50.
  within Menu's frame
    (supervector initially "
      ((icons undefined create opcreate change opchange delete opdelete copy opcopy refresh
**oprefresh show opshow name opname value opvalue shape opshape body opbody)
        (opcodes undefined
          + (op2 +) - (op2 -) * (op2 *) / (op2 /)
          = (op2 =) < (op2 <) > (op2 >)
          and (op2 and) or (op2 or) not (op1 not))
        (control undefined if opif repeat oprepeat done opdone eval opeval return opreturn
**)
        (others undefined memory opmemory disk opdisk next opnext display opdisplay rememb
**er opremember draw opdraw text optext trace optrace constant opconstant plot opplot exit ope
**xit))
      map
        (menunames _ xi[1].
        menuops _ xi[2].
        cr xi[1] print cr.
```

## PAGE 17

```
        for i _ 3 to xi length - 1 by 2 do
          (menunames _ xi[i].
          menuops _ xi[i + 1].
          memq xi[i] "(+ * <) ? (sp xi[i] print sp)
          sp xi[i] print cr))))

to initmouse
  ("Mouse _ Icontable['mouse'] _ icon 'mouse' 400 96 480 96 string 50.
  Mouse's shape _ "(nameout SELF).
  Mouse's runcode _ nil.
  Mouse's fetcher _ iconfetch.
  Mouse's storer _ "
    (eq x "display ? (nil)
    within Mousevalue's frame
      (disp clear.
      Mouse's value _ y print)).
  "Mousevalue _ Icontable['mouse value'] _ icon 'mouse value' 112 272 480 32 string 100.
  Mousevalue's value _ supervector initially "(\" \" \").
  Mousevalue's shape _ Mouse's shape.
  Mousevalue's runcode _ nil.
  Mousevalue's fetcher _ iconfetch.
  Mousevalue's storer _ specialstore)

to initremember
  ("Remember _ Icontable['remembered'] _ icon 'remembered' 112 272 544 32 string 100.
  Remember's value _ false.
  Remember's shape _ "(nameout SELF).
  Remember's runcode _ "
    (setmouse '  insert' '  delete' '  scroll'.
    repeat
      ("x _ getbutton.
      x = 4 ? ('...')
      x = 1 ? ('...')
      x = 2 ? ('...')
      SELF has mx my ? ()
      done with Mouse's frame clear)).
  Remember's fetcher _ iconfetch.
  Remember's storer _ specialstore)

to initsmalltalk
  ("Smalltalk _ Icontable['smalltalk'] _ icon 'smalltalk' 112 384 608 71 string 300.
  Smalltalk's shape _ "(nameout SELF).
  Smalltalk's body _ "
    (cr disp _ 'input? '.
    Mouse store "value read eval).
  Smalltalk's runcode _ "(repeat
    (kbck ? (cr read eval print)
    SELF has mx my ? (blink)
    done)).
  Smalltalk's fetcher _ "
    (cr x print disp _ '? '.
    read eval).
  Smalltalk's storer _ "(Mouse's value print))

to initworld
  ("World _ Icontable['world'] _ icon 'world' 0 512 0 680 nil quick.
  World's value _ iconstructure 10.
  World's shape _ "(value map(xi display shape)).
  World's runcode _ "
    (Mouse's frame clear.
    value map(xi run)).
  World's fetcher _ iconfetch.
  World's storer _ specialstore.
  World's container _ World)

( initall )
```

## Uncertain readings

- **PAGE 13, opdraw continuation — statement closers `].`** — the two `remember["drawline, ...]` statements end with `].` (bracket, then period) and no closing parenthesis for `remember`, exactly as printed (verified at 3× zoom); the parallel `remember["startline, ...]` statement likewise ends `].` (with a following `"started _ true)` closing the `n = 4` branch). Transcribed literally.
- **PAGE 13, opmemory — `memq read[1] "(y Y) ? () !abort`** — the return glyph `!` before `abort` is printed (verified at zoom): the branch returns `abort` (the value) rather than invoking it, unlike PAGE 11 opbody's plain-text `memq read[1] "(y Y) ?` usage. Also in this branch `remember [` is printed with a space before the bracket (as in opdisk, PAGE 12).
- **PAGE 15, initall — the GET patch lines** — read at 3× zoom. `(memq "\ GET number "DO ? ()` : the token after the hand is a backslash (the `\` section of `number`, patched by the next line's `addto number "(%\ ? ...`). `(GET pshow "DO)[22][34] _ "(: "# ![ % ? ☺ ).` is a code template for pshow's DO: colon, hand-#, return-bracket `![`, section glyph, fat arrow, and the face-in-circle dummy token ☺. The face glyph is transcribed `☺` per the project convention; its exact identity among the listing's dummy-token glyphs cannot be pushed further at 200 dpi.
- **PAGE 15, initall — `(dp0 evals filesopen map "`** — `dp0` is d-p-zero as printed (presumably the disk-pack variable); a reading `dpo` cannot be entirely excluded, but the glyph after `dp` is round and closed, matching the listing's `0` (compare `10` in `table 10` on the same page).
- **PAGE 15, initall — `"run _ "run.`** — both `run` tokens carry the pointing hand, verified at zoom. A self-referential initialization as printed; possibly a misprint for `"run _ 'run` or for a class reference, but transcribed literally.
- **PAGE 15, initall — iconstore's second template line** — `[CALLER "display x "_ "" y] eval).`: an assignment arrow followed by two hands before `y`, as printed at zoom. Compare iconfetch's template `[CALLER "'s x]`, where the hand directly precedes `'s`.
- **PAGE 15, opvalue and initall — the dash string** — transcribed `' ------------'` (one leading space, twelve dashes) in both places (`opvalue`'s setmouse third label and the `dashes` variable in `initall`). The two printed runs are the same length; the dash count is 12 by best visual count at 3×, but 11 or 13 cannot be fully excluded at this scan quality, and the leading space is probable rather than certain.
- **PAGEs 13–17, leading spaces in waitmouse/setmouse label strings** — counts were settled per label at 3× zoom where possible (`'   quit'` three spaces in opdraw/opname/oprefresh, matching opcreate on PAGE 11; opmemory's `'   fetch'` / `'   store'` three spaces against `' fetch mouse'` one space; opremember's three labels three spaces each; opif's and oprepeat's `'  position'` two spaces; initmenu's `'   doit'` three spaces with the following `dashes` partly damaged in the scan). All such counts remain ±1: the menu labels were evidently padded by hand for centering, and the scan does not always separate adjacent spaces crisply.
- **PAGE 14, opshow — handless assignment** — `j[j length - 1] _ nil.` is printed with NO pointing hand before `j` (verified at 3× zoom), like table's handless assignments on PAGE 10. The following line `"j _ j[1 to j length - 1])).` does carry the hand.
- **PAGE 16, initmenu — `mfindt`** — `Menu's frame mfindt mousex mousey` reads m-f-i-n-d-t as printed; no cleaner candidate (`mfind`?) fits the glyph count. Also in initmenu, the bound check `0 < x < menunames length + 1` is read as `menunames` (the glyph cluster is degraded; `menuops` is semantically possible but the visible letterforms favor `menunames`, and `x` indexes the names shown by `sp menunames[x] print` two lines later).
- **PAGE 17, Mousevalue's value — quote glyphs** — `supervector initially "(\" \" \")`: inside the hand-quoted template, the two one-space strings are delimited by marks that print as DOUBLE ticks (`"`), verified at 5× zoom — not the single-tick apostrophes used for strings everywhere else in the listing. Transcribed with the ASCII double-quote character for those marks (inside a template where the hand reading makes no sense); they may be genuine `"` string delimiters in Smith's source or an artifact of the thesis's font for apostrophes in this one spot. The value is two strings, each containing a single space.
- **PAGE 17, initremember — `('...')` branches** — the three button branches (`x = 4`, `x = 1`, `x = 2`, in that printed order) each evaluate a string of dots, transcribed `'...'` (three dots); the dot count is 3 by best count at 3× but the marks are faint, and these are evidently placeholders for unimplemented actions in the original.
- **Closing-paren counts** — verified at zoom for the most nested lines: PAGE 13 opdraw (`mem 65 _ 0)))`, `"started _ false))`), PAGE 15 optext (`doit)))`), initall (`nil)))))` region read as `nil)))).` for the file patch and final `**ll _ nil)`), PAGE 16 initicons (`delete)` single closing paren at the very end) and initmenu (`clear)).`), PAGE 17 initmouse (`print)).`), initremember (`clear)).`), initworld (`_ World)`), and the final `( initall )`. Elsewhere counts are as printed at 200 dpi and could be off by one in the deepest nestings.
- **No DOIT terminator glyph** is printed at the end of any definition on PAGEs 13–17 (same as PAGEs 1–12); definitions end with their closing parentheses. The listing's final line, `( initall )`, is a top-level expression, not part of any definition.

## Closing note — completeness of the listing

The appendix listing runs to **17 pages** in total (listing PAGEs 1–17 = PDF pp. 174–190 of CS-TR-75-499). PAGE 17 is the last page: the renders end there (pg-190 is the final render supplied, and its `(PAGE 17)` marker matches the sequence begun at PAGE 13 on PDF p. 186). The listing appears **complete**: the alphabetical run of definitions that began on PAGE 1 (`icon`, then utilities and the `op…` operations) closes out with the initialization definitions `initall`, `initicons`, `initmenu`, `initmouse`, `initremember`, `initsmalltalk`, `initworld` — and the file ends cleanly with the top-level call `( initall )`, the natural final line of the program (the call that builds the world, menu, mouse, remembered, smalltalk, and icons at load time). No definition is cut off at the end: `initworld` closes with `World's container _ World)` before the final line.

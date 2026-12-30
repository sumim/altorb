# pygmalion.rb - the text setup makes from the transcription of Pygmalion (pygmalion/source/), and the
#   other files of pygmalion.dsk. Used by make.rb (so written in the subset of Ruby that Spinel compiles).
#
#   David Canfield Smith's Pygmalion (Ph.D. dissertation, Stanford, 1975) prints its Smalltalk-72 code as
#   an appendix. pygmalion/source/muse-transcription.md is a transcription of that listing, kept as it
#   was received. setup reads it, joins the printed lines that wrap, writes the Smalltalk-72 marks as
#   they look on the screen (listing), then applies FIXES (and LAYOUT for PYG620.SV), each with its reason.
#   Kinds: "scan" = a reading of the transcription corrected, checked on the scan of the 1977 book
#   (Birkhauser), which prints the same pages as the report; "wrap" = a space lost where a printed line
#   wraps; "fault" = an error in the listing itself (the book has it too); "fault?" = Smith's code, changed
#   so that it works; "env" / "env?" = an adaptation to the May 1975 Smalltalk-72 (ALLDEFS of
#   animation.dsk); "layout" = only for the screen 64 lines shorter.
#   A fifth element, when given, is how many times old occurs; all of them are changed.

module PygmalionSetup
  class Error < StandardError; end

  FIXES = [
    ["scan", "☞dashes ← ' ------------'.", "☞dashes ← ' ----------'.", "initall: 10 dashes, not 12 (1977 book)"],
    ["scan", "drawline 114 26. drawline 121 18.", "drawline 114 26. drawline 124 18.", "initicons 'if' shape: 124, not 121 (1977 book)"],
    ["scan", "drawline 92 75. drawline 101 65.", "drawline 92 75. drawline 104 65.", "initicons 'if' shape: 104, not 101 (1977 book)"],
    ["wrap", "startline 66 34.drawline", "startline 66 34. drawline", "initicons 'if' shape: the space lost where the printed line wraps"],
    ["scan", "0 < x < menunames length + 1 ⇒", "0 < x < menuops length + 1 ⇒", "initmenu: menuops, not menunames (1977 book)"],
    ["scan", "supervector initially ☞(\\☞ \\☞ \\☞).", "supervector initially ☞('' '' '').", "initmouse: three empty strings '' (printed like the '' of opcode), not hands (1977 book)"],
    ["scan", "(.☞x is vector ⇒", "(:☞x is vector ⇒", "icon 's: a dot or a colon before ☞x"],
    ["scan", "disp ← '<icon ' name print disp ← '>')))", "disp ← '<icon ' name print disp ← '>'))", "icon print: 3 or 2 closing parens"],
    ["scan", "push Icontable[oldx[j]]]))).", "push Icontable[oldx[j]]))).", "iconcontext eval: 3 or 2 closing brackets"],
    ["scan", "(disp ← 'iconcontext initially ☞.", "(disp ← 'iconcontext initially ☞'.", "iconcontext print: the closing quote"],
    ["scan", "(☞x ← i⒮ (v[j])).", "(☞x ← i⒮ (v[j]).", "iconout: 2 or 1 closing parens"],
    ["scan", "for y ← 1 to x length - 2 do (☞i ← i⒮ value[x[y]])).", "for y ← 1 to x length - 2 do (☞i ← i⒮ value[x[y]]).", "geticon: 2 or 1 closing parens"],
    ["scan", "☞i⒮ value[x[x length - 1]] ← v)", "⇑i⒮ value[x[x length - 1]] ← v)", "geticon: the small raised glyph, ☞ or ⇑"],
    ["scan", "icon ☞ i⒮ ix + 16 48", "icon '' i⒮ ix + 16 48", "opcode: ☞ or an empty string '' as the name"],
    ["scan", "icon ☞ i⒮ ix + 112 48", "icon '' i⒮ ix + 112 48", "opcode: ditto"],
    ["scan", "☞i ← icon ☞ :x 112 :y 64 nil.", "☞i ← icon '' :x 112 :y 64 nil.", "opcode1: ditto"],
    ["scan", "icon ☞ i⒮ ix + 48 48", "icon '' i⒮ ix + 48 48", "opcode1: ditto"],
    ["scan", "within dispframe 112 400 32 432 nil(disp fclear.", "within dispframe 112 400 32 432 nil(disp fclear).", "showicon: where the within block ends"],
    ["scan", "((0 = mouse 7 ⇒ ()", "(0 = mouse 7 ⇒ ()", "waitmouse: 2 or 1 opening parens"],
    ["scan", "i : v length ⇒", "i = v length ⇒", "[ : the colon may be ="],
    ["fault", "(∢icon ⇒ (☞i ← Icontable[:i]. ∢>). ⇑i))", "(∢icon ⇒ (☞i ← Icontable[:i]. ∢>. ⇑i))", "< : the listing has one closing paren too many after ∢> (so in the 1977 book too)"],
    ["scan", "(vec[i] evals ☞(☞dirinst ← nil)))).", "(vec[i] evals ☞(☞dirinst ← nil))).", "initall file patch: 4 or 3 closing parens"],
    ["scan", "icon 'if' basex+0 basey+0 112 nil.", "icon 'if' basex+0 192 basey+0 112 nil.", "initicons: the width of 'if' (192?) seems to be missing"],
    ["env", "(GET obset ☞DO)[4][14][6] ← ☞\n  (☞vec ← vec[1 to ☞size ← size + 10].\n  vec[☞end ← end + 1] ← input).\n\n", "",
     "a patch by position to obset; in May 1975 obset ← already grows its vector (add), and [4][14][6] is out of bounds"],
    ["env?", "    (GET dispframe ☞DO)[59][50] ← 0.\n    (GET pshow ☞DO)[10][4] ← 6.\n    (GET pshow ☞DO)[22][34] ← ☞(: ☞# ⇑[ ∢ ⇒ ☺ ).\n    (GET file ☞DO)[75][24][4] ← ☞\n      (dp0 evals filesopen map ☞\n        (vec[i] evals ☞(☞dirinst ← nil))).\n", "",
     "patches by position to dispframe, pshow and file, for an earlier ALLDEFS; left out until their targets are found in May 1975"],
    ["env", "  within Menu⒮ frame\n    (supervector initially ☞\n", "  within Menu⒮ frame\n    ((supervector initially ☞\n",
     "initmenu: in May 1975 vector has map of its own, so the quoted vector would take map; the parens send map to the supervector"],
    ["env", "exit opexit))\n      map\n", "exit opexit)))\n      map\n", "initmenu: the closing paren for the one above"],
    ["env", "        frame frame 0.\n        ☞displayed ← false)\n      eq displayed ☞value", "        frame frame white.\n        ☞displayed ← false)\n      eq displayed ☞value",
     "icon erase: in May 1975 frame takes the colour by name (white, black); a number is not read and the border stays black"],
    ["env", "        frame frame 0.\n        ☞displayed ← false)\n      eq displayed ☞shape", "        frame frame white.\n        ☞displayed ← false)\n      eq displayed ☞shape", "icon erase: ditto"],
    ["env", "      (frame frame - 1.\n", "      (frame frame black.\n", "icon isnew: ditto"],
    ["env", "    frame frame - 1.\n    frame show.", "    frame frame black.\n    frame show.", "nameout: ditto"],
    ["env", "  i⒮ frame frame - 1.\n", "  i⒮ frame frame black.\n", "write: ditto"],
    ["env", "  disp frame - 1.)", "  disp frame black.)", "ditto"],
    ["env", "  disp frame -1.\n", "  disp frame black.\n", "initall: ditto"],
    ["env", "    frame param\n      (☞winx", "    frame⒮\n      (☞winx", "icon change: May 1975 dispframe has no param; frame⒮ (…) evaluates in the frame, as yourframe (…) in ALLDEFS"],
    ["env", "(null i⒮ frame param(buf) ⇒", "(null i⒮ frame⒮(buf) ⇒", "iconout: ditto"],
    ["env", "☞x ← (Menu⒮ frame mfindt mousex mousey) / 2.", "☞x ← (Menu⒮ frame mfindt mousex mousey)[1].", "initmenu: in May 1975 mfindt answers a vector, and [1] already counts words only (Smith halved a count that took the spaces between words too)"],
    ["env", "    ☞frame ← dispframe :ix :iwd :iy :iht :.\n", "    ☞frame ← dispframe :ix :iwd :iy :iht :.\n    frame⒮ (☞winht ← frmht).\n",
     "icon isnew: a May 1975 dispframe takes its window down to the bottom of the screen (winht ← 682 - winy); text then runs over the icons below"],
    ["fault?", "        ((null shape ⇒ () white shape eval black).\n        ☞displayed ← ☞value.\n", "        (☞displayed ← ☞value.\n        (null shape ⇒ () white shape eval black).\n",
     "erase in shape mode: mark it before redrawing the shape in white, or a shape that shows its name (every opcode) erases itself again without end (factorial 2 ran out of memory)"],
    ["fault?", ":i⒮ value map from 6(xi display shape))", ":i⒮ value map from 6(xi⒮ displayed ⇒ ([xi, ☞display, xi⒮ displayed] eval)))",
     "showicon: drew each icon by its shape, also one that shows its value (an operation after eval holds a number, and its shape takes value[1]); now each as it was shown"],
    ["env", "within dispframe 112 400 32 432 nil(disp fclear).", "within dispframe 112 400 32 432 nil noframe(disp fclear).",
     "showicon: a May 1975 dispframe draws its border unless told noframe; this one only clears the working area"],
    ["env", "mem 65 ← 1 'XOR ink'.", "☺ xor.", "box, create: Smith set XOR ink in core word 65; in May 1975 that word is not the ink (65 = 0101 is the interpreter's VALUE), the turtle has its own xor", 2],
    ["env", "(mem 65 ← 1.", "(☺ xor.", "ditto", 3],
    ["env", "mem 65 ← 0", "☺ black", "ditto: back to black ink", 5],
    ["env", "☞wd ← min i⒮ iwd 8 * v length.", "☞wd ← min i⒮ iwd 8 + 8 * v length.",
     "write: Smith counted 8 dots a character, but FONT.0 is proportional (= is 9, * is 10); a May 1975 dispframe narrower than a character never stops wrapping, so the frame gets 8 dots more"],
    ["env", "within dispframe ix iwd iy - 16 16 string 100(disp ← name)", "within dispframe ix iwd iy - 16 16 string 100 noframe(disp ← name)",
     "nameout: May 1975 dispframe draws a border unless noframe; the thesis screens show the titles as bare text"],
    ["env", "within dispframe x wd y ht string 100(disp ← v))", "within dispframe x wd y ht string 100 noframe(disp ← v))",
     "write: ditto; the thesis shows a value (9999) with no box of its own"],
    ["env", "within dispframe 192 320 16 16 string 40\n", "within dispframe 192 320 16 16 string 40 noframe\n",
     "announce: ditto; the thesis shows 'remembering...' as bare text"],
    ["scan", "to striugify x disp", "to stringify x disp", "stringify (1977 book; every call is stringify)"],
    ["scan", "i⒮ body ← x[1 to x leugth].", "i⒮ body ← x[1 to x length].", "length (1977 book)"],
  ]
  LAYOUT = [
    ["layout", "icon 'menu' 16 80 32 647 string 300", "icon 'menu' 16 80 32 583 string 300", "menu: 64 lines shorter (its text ends near y 580)"],
    ["layout", "icon 'mouse' 400 96 480 96 string 50", "icon 'mouse' 400 96 416 96 string 50", "mouse: 64 lines up"],
    ["layout", "icon 'mouse value' 112 272 480 32 string 100", "icon 'mouse value' 112 272 416 32 string 100", "mouse value: 64 lines up"],
    ["layout", "icon 'remembered' 112 272 544 32 string 100", "icon 'remembered' 112 272 480 32 string 100", "remembered: 64 lines up"],
    ["layout", "within dispframe 112 400 32 432 nil noframe", "within dispframe 112 400 32 368 nil noframe", "showicon: the area it clears ends above the windows that moved up"],
    ["layout", "icon 'smalltalk' 112 384 608 71 string 300", "icon 'smalltalk' 112 384 544 71 string 300", "smalltalk: 64 lines up"],
  ]

  # ---- the transcription -> Smalltalk-72 text (UTF-8, the marks as on the screen; see st72text.rb) ----
  # The transcription writes the marks in ASCII: % ∢, " ☞, _ ←, ? ⇒, ! ⇑, and 's for ⒮. Only the code
  # blocks under "## PAGE n" are read. A line starting with ** continues the line before (the listing's wrap).
  GLYPH = { "!" => "⇑", "\"" => "☞", "%" => "∢", "?" => "⇒", "_" => "←" }

  #: (String) -> String
  def self.word_at_end(s)
    i = s.size
    i -= 1 while i > 0 && alnum?(s[i - 1])
    s[i..].to_s
  end

  #: (String) -> String
  def self.word_at_start(s)
    i = 0
    i += 1 while i < s.size && alnum?(s[i])
    s[0, i].to_s
  end

  #: (String) -> bool
  def self.alnum?(c)
    c.match?(/\A[A-Za-z0-9]\z/)
  end

  #: (String) -> String
  def self.listing(md)
    blocks = []                                   # the code lines of each page
    cur = nil
    in_code = false
    md.each_line(chomp: true) do |l|
      if l.start_with?("## PAGE ")
        cur = []
        blocks << cur
        in_code = false
      elsif l.start_with?("```")
        in_code = !in_code && !cur.nil?
      elsif in_code && cur
        cur << l
      end
    end
    # every whole word of the listing; a word cut by a wrap is not a whole word: forget the pieces at both
    # ends of each wrap (unless both are long words found elsewhere)
    words = {}
    blocks.each { |b| b.each { |l| l.scan(/[A-Za-z0-9]+/) { |w| words[w] = true } unless l.lstrip.start_with?("**") } }
    blocks.each do |b|
      b.each_with_index do |l, k|
        next unless l.lstrip.start_with?("**") && k > 0
        w1 = word_at_end(b[k - 1]); w2 = word_at_start(l.lstrip[2..].to_s)
        next if w1.empty? || w2.empty?
        words.delete(w1) unless words[w1] && words[w2] && w1.size > 4 && w2.size > 4
      end
    end
    lines = []
    blocks.each do |b|
      b.each do |l|
        if l.lstrip.start_with?("**") && !lines.empty?
          rest = l.lstrip[2..].to_s
          # mid-word wraps join directly; a wrap between two words (a number next, or two whole words) gets a space
          pw = word_at_end(lines[-1]); nw = word_at_start(rest)
          sp = rest.match?(/\A[0-9-]/) || (!pw.empty? && !nw.empty? && words[pw] && words[nw])
          lines[-1] = lines[-1] + (sp ? " " : "") + rest
        else
          lines << l
        end
      end
    end
    lines.map { |l| marks(l) }.join("\n").gsub(/\n{3,}/, "\n\n") + "\n"
  end

  #: (String) -> String
  def self.marks(line)
    o = +""
    i = 0
    instr = false
    while i < line.size
      c = line[i]
      nx = line[i + 1].to_s
      if c == "'" && nx == "s" && (i + 2 >= line.size || !alnum?(line[i + 2])) &&
         (instr ? (line[i + 2].to_s == " " && line[(i + 3)..].to_s.include?("'")) : i > 0)
        o << "⒮"                                    # 's (possessive): one character in Smalltalk-72
        i += 2
        next
      end
      if c == "'"
        instr = !instr
        o << c
      elsif instr && c == "?"
        o << c                                      # ? in a string: the question mark
      else
        g = GLYPH[c]
        o << (g ? g : c)
      end
      i += 1
    end
    o
  end

  # the listing with FIXES (and LAYOUT when short)
  #: (String, bool) -> String
  def self.fixed(text, short)
    all = short ? FIXES + LAYOUT : FIXES
    all.each do |f|
      old = f[1].to_s; new = f[2].to_s
      want = f.size > 4 ? f[4].to_i : 1
      n = text.scan(old).size
      raise Error, "#{f[0]} #{f[3]}: found #{n} times" unless n == want
      text = text.gsub(old) { new }
    end
    text
  end

  # the fixed text in parts of about size characters, split between definitions, without the final
  # "( initall )" of the listing (setup runs initall itself)
  #: (String, Integer) -> Array[String]
  def self.parts(text, size)
    s = text.rstrip.sub(/\(\s*initall\s*\)\z/, "").rstrip
    parts = []
    cur = ""
    s.split("\n\n").each do |c|
      if !cur.empty? && (cur + c).size > size && c.start_with?("to ")
        parts << cur + "\n"
        cur = c
      else
        cur = cur.empty? ? c : cur + "\n\n" + c
      end
    end
    parts << cur + "\n"
    parts
  end

  # ---- PALLDEFS: ALLDEFS for Pygmalion ----
  # AALLDEFS (patches.rb) without PRETTY-PRINT and FLOATING POINT, which Pygmalion does not use, and without
  # the comment strings ('^h..' / '^f..') inside class bodies. Without floats the reader builds numbers from
  # 0 instead of 0.0 (so a number like 3.5 is not read). The default font is the one named (PYGFONT.AL).
  #: (String, String) -> String
  def self.palldefs(aalldefs, font)
    d = aalldefs.b
    a = d.index("'^h90.^f2.\r\nPRETTY-PRINT")
    b = d.index("'^h90.^f2.\r\nTEXT DISPLAY")
    raise Error, "unexpected AALLDEFS" unless a && b && a < b
    d = d[0...a].to_s + d[b..].to_s
    raise Error, "unexpected AALLDEFS (mknum)" unless d.include?("\"n _ 0.0.")
    d = d.sub("\"n _ 0.0.", "\"n _ 0.")
    out = +""
    i = 0
    depth = 0
    while i < d.size
      c = d[i]
      if c == "'"
        j = d.index("'", i + 1)
        raise Error, "unexpected AALLDEFS (string)" unless j
        s = d[i..j].to_s
        out << (depth > 0 && s.match?(/\A'\^[hf]/) ? " " : s)
        i = j + 1
        next
      end
      depth += 1 if c == "("
      depth -= 1 if c == ")" && depth > 0
      out << c
      i += 1
    end
    old = "PUT t \"fontname fill string 6\rST8.AL\r"
    raise Error, "unexpected AALLDEFS (font)" unless out.include?(old)
    out.sub(old, "PUT t \"fontname fill string #{font.size}\r#{font}\r")
  end

  # ---- PYGFONT.AL ----
  # FONT.0 (the font of Smith's screens, on animation.dsk) with the glyphs of the Smalltalk-72 marks taken
  # from st8.al, so that code typed in the smalltalk window stays readable: 19 ⒮, 33 ⇑, 34 ☞, 37 ∢, 63 ⇒,
  # 64 ☺, 126 ? (FONT.0 has ASCII there: ! " % ? @ ~, and 19 is empty). Both are 14 high.
  FROM_ST8 = [19, 33, 34, 37, 63, 64, 126]

  # a glyph as a list of segments [skip, width, row, row, ...]; a segment of width 16 chains to another
  def self.glyph(w, c)
    segs = []
    p = 2 + c
    p += w[p]
    while true
      xw = w[p]; hd = w[p + 1]
      n = hd & 0xff
      seg = [hd >> 8, xw.odd? ? xw >> 1 : 16]
      k = 0
      while k < n
        seg << w[p - n + k]
        k += 1
      end
      segs << seg
      break if xw.odd?
      i = 2 + (xw >> 1)
      p = i + w[i]
    end
    segs
  end

  #: (String, String) -> String
  def self.font(font0, st8)
    f0 = font0.unpack("n*"); st = st8.unpack("n*")
    raise Error, "FONT.0 and st8.al differ in height" unless f0[0] == st[0]
    glyphs = []
    c = 0
    while c < 256
      glyphs << (FROM_ST8.include?(c) ? glyph(st, c) : glyph(f0, c))
      c += 1
    end
    out = [f0[0], (f0[1] & 0xff00) | [f0[1] & 0xff, st[1] & 0xff].max]
    k = 0
    nchain = 0
    firsts = {}                                     # a glyph seen before -> index of its first code
    glyphs.each_with_index { |g, ci| firsts[g] = ci unless firsts.key?(g) }
    glyphs.each_with_index { |g, ci| nchain += g.size - 1 if firsts[g] == ci }
    out.concat([0] * (256 + nchain))
    ext = 256
    at = {}                                         # first code -> where its first xw word is
    glyphs.each_with_index do |g, ci|
      slot = 2 + ci
      f = firsts[g]
      if f != ci                                    # the same glyph again (unused codes share one)
        out[slot] = (at[f] - slot) & 0xffff
        next
      end
      g.each_with_index do |seg, si|
        out.concat(seg[2..])
        xw_at = out.size
        last = si == g.size - 1
        out << (last ? seg[1] * 2 + 1 : ext * 2)
        out << ((seg[0] << 8) | (seg.size - 2))
        out[slot] = (xw_at - slot) & 0xffff
        at[ci] = xw_at unless at.key?(ci)
        unless last
          slot = 2 + ext
          ext += 1
        end
      end
    end
    out.pack("n*")
  end
end

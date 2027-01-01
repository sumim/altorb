# make.rb - the disks setup makes (st72.dsk, shazam.dsk, pygmalion.dsk, st74.dsk, xmsmall.dsk44, st80.dsk44), step by step.
#   Shared by setup/setup.rb (CRuby) and spinel/setupspin.rb (compiled with Spinel; the setup of the
#   Android version). Written in the subset of Ruby that Spinel compiles.
#
#   The steps on the Alto are typed by a runner: an object with run(TITLE, IN, OUT, STEPS) -> bool that does
#   what "autotype IN OUT STEP..." does. setup.rb starts spinel/autotype or ruby autotype.rb as another
#   program; setupspin.rb calls AutoType.run (alto_autotype.rb) in the same program.
require "digest"
require_relative "../altofs"
require_relative "patches"
require_relative "shazammenus"
require_relative "pygmalion"
require_relative "../st72text"

class SetupMaker
  PLAIN_SMALLTALK_SHA = "e28d27883c0a06891effe89efe8af0146e0ff94578bc337877bff3a2a4850b5b" # as on st72-small_sv
  # ABUILD.CM with adisp.sr after setup/adisp-fix.diff. (With the original adisp.sr, ABUILD.CM gives c1c34b63..., the
  # animation SMALLTALK. on animation.dsk, byte for byte.)
  ANIM_SMALLTALK_SHA = "2d8db3a1f40ff360eefd336983bb4d498ea256c28c1bb53c5a6fc63796d4e81e"
  XMSMALL_SHA = "1b7d31b72022427052401c55f76e01d0e1fe80e67292ac0c92cab16e7a0c5bbe"           # xmsmall.dsk (fetch.rb)
  ST76BOOT_SHA = "2de6e51c172020c1e5e6e8df1bc65870bd275a033b89015d5819f7b74005f549"         # st76boot.dsk (fetch.rb)
  # Smalltalk-74 fix ("ADDR OLD NEW", octal), written into memory after resume ooze.sv. OOZE's compaction
  # (Nova code in ooze.sv) walks the blocks in address order beside the sorted lock table (core addresses of
  # locked objects) and leaves a block in place only when the next entry is the block's address or that +1;
  # the pointer into the table moves only on such a match. ooze.sv is saved with an entry (105543) that is
  # no block's address, so from there on every locked block may be moved, and unlocking one later stops in
  # Swat ("Break at ULOK+11"). The new test leaves the block in place when the next entry is at most its
  # address +1, so an entry that matches nothing holds one block in place and is passed. At 013022..013031:
  #   was  LDA 2,013062 / LDA 3,013065 / LDA 0,0,3 / SUB# 2,0,SNR / JMP 013032 / INC 2,2 / SUB# 2,0,SZR / JMP 013073
  #   now  LDA 2,013062 / LDA 3,013065 / LDA 0,0,3 / INC 2,2 / SUBZ# 0,2,SNC / JMP 013073 / MOV 0,2 / JMP 013032
  ST74_PATCH = ["13025 142415 151400", "13026 000404 112433", "13027 151400 000444",
                "13030 142414 111000", "13031 000442 000401"]
  ASPRSTLK_SHA = "b6d4317c8e28b72451b609f97d0c67b151f3578cc2e20ac6cc45fb2a446f6320"          # asprstlk.dsk (fetch.rb)
  RAMLOAD = "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V"

  attr_reader :error #: String

  # root: where animation.dsk, xmsmall.dsk, asprstlk.dsk are and the disks are written; setup_dir: setup/
  # (BUILD.CM, ABUILD.CM, adisp-fix.diff, shazamfix.sm, shazamtweak.sm, shazammenus.txt, pygenv.txt,
  # pygfactorial.txt; the transcription of Pygmalion is ../pygmalion/source/ from there); samples: the
  # examples of the Smalltalk-72 manual as [name, path of the .txt]; work: an existing folder for the
  # intermediate disks; date: typed on the Alto (mm/dd hhmm)
  def initialize(runner, root, setup_dir, samples, work, date)
    @runner = runner; @root = root; @setup_dir = setup_dir; @samples = samples; @work = work; @date = date
    @error = ""
    @built72 = ""
  end

  def say(s) = (puts(s); $stdout.flush)            # flush: the Android app reads the lines as they come
  def path(name) = File.join(@root, name)
  def wpath(name) = File.join(@work, name)
  def spath(name) = File.join(@setup_dir, name)

  # stop with a message (the caller reads error)
  #: (String) -> bool
  def fail(msg)
    @error = msg
    false
  end

  # run the runner on IN, writing OUT, with the date typed first
  #: (String, String, String, Array[String]) -> bool
  def alto(title, inp, out, steps)
    say "#{title}:"
    ok = @runner.run(title, inp, out, [@date + "\\r@300"] + steps)
    return fail("autotype stopped during: #{title}") unless ok && File.exist?(out)
    true
  end

  #: (String, String, Integer) -> bool
  def check(file, name, size)
    d = AltoFS::Disk.new(file)
    e = d.find(name)
    got = e ? d.read(e[:leader]).bytesize : -1
    return fail("#{name} was not made as expected (#{got} bytes); the steps are in setup/make.rb") unless got == size
    true
  end

  #: (String) -> String
  def smalltalk_sha(file)
    d = AltoFS::Disk.new(file)
    e = d.find("SMALLTALK.")
    e ? Digest::SHA256.hexdigest(d.read(e[:leader])) : ""
  end

  def rm_smalltalk(d)
    ["SMALLTALK.", "SMALLTALK.BS", "SMALLTALK.BM"].each { |n| d.rm(n) if d.find(n) }
  end

  #: (AltoFS::Disk) -> Integer
  def free_pages(d)
    n = 0
    v = 0
    while v < d.nsectors
      n += 1 if d.labelfree(v)
      v += 1
    end
    n
  end

  # build SMALLTALK on disk d with the command file CM, assembling only the modules whose .BR is not there
  #: (String, AltoFS::Disk, String, String, String) -> bool
  def build(title, d, cm, inp, out)
    r = Patches.quick_cm(File.binread(spath(cm)), d)
    text = r[0].to_s; n = r[1].to_i; skipped = r[2].to_i
    d.put_bytes(text, "SETUP.CM")
    d.save(inp)
    return false unless alto("#{title} (#{cm}: #{n} modules to assemble, #{skipped} .BR already there)", inp, out,
                             ["@SETUP.CM\\r@300", "?SMALLTALK.BM@4000"])
    r2 = AltoFS::Disk.new(out)
    r2.rm("SETUP.CM")
    r2.save(out)
    true
  end

  # 1. a copy of animation.dsk with room to build and to save an image
  #: () -> bool
  def base
    d = AltoFS::Disk.new(path("animation.dsk"))
    Patches.vmem(d)                                 # VMEM <- OVMEM: building from ALLDEFS needs it
    d.rm("asmall.sv")                               # the old image (257 pages); made again below
    f = Patches.remove_build_intermediates(d, keep_shipped: true)[0]  # .BR files not as ASM makes them now
    rm_smalltalk(d)                                 # the animation SMALLTALK: built again below
    d.save(wpath("0.dsk"))
    say "Prepared a copy of animation.dsk (VMEM restored; asmall.sv, SMALLTALK and #{f} .BR files that differ " \
        "from what the sources give removed)"
    say ""
    true
  end

  # 2. and 3.: st72.dsk
  #: () -> bool
  def st72
    # 2. the plain SMALLTALK from its sources
    d = AltoFS::Disk.new(wpath("0.dsk"))
    d.put(spath("BUILD.CM"), "BUILD.CM")
    built = wpath("1.dsk")
    return false unless build("Building the plain SMALLTALK", d, "BUILD.CM", wpath("1in.dsk"), built)
    return fail("the built SMALLTALK. is not the expected one") unless smalltalk_sha(built) == PLAIN_SMALLTALK_SHA
    @built72 = built
    say "  built SMALLTALK. is identical to the one on st72-small_sv"
    say ""
    # 3. small.sv, then the examples in st72samples
    d = AltoFS::Disk.new(built)
    r = Patches.remove_build_intermediates(d)
    f = r[0]; p = r[1]
    inp = wpath("2in.dsk"); d.save(inp)
    nxt = wpath("2.dsk")
    return false unless alto("Smalltalk-72: ALLDEFS, junta, save small.sv", inp, nxt,
                             ["SMALLTALK\\r@1500", "to filin x (:x. CODE 16)\\r@300", "filin \"ALLDEFS\\r@12000", "junta\\r@3000",
                              "disp clear. disp _ version. file 'small.sv' save.\\n@1500"])   # banner; the period: no "false" after RESUME
    return false unless check(nxt, "small.sv", 130560)
    d = AltoFS::Disk.new(nxt)
    names = []
    @samples.each do |s|
      n = s[0].to_s
      d.put_bytes(ST72Text.to_alto(File.read(s[1].to_s, encoding: "UTF-8"), "st72samples/#{n}.txt"), n)
      names << n
    end
    d.save(path("st72.dsk"))
    say "Wrote st72.dsk (#{f} .BR files removed, #{p} pages; st72samples: #{names.join(', ')}; " \
        "#{free_pages(d)} pages free)"
    say ""
    true
  end

  # 4. and 5.: shazam.dsk
  #: (bool) -> bool
  def shazam(tweak)
    # 4. the animation SMALLTALK from its sources (adisp.sr fixed). After the plain build, its .BR files
    #    are used: the modules the two share come out the same bytes from both.
    built72 = !@built72.empty?
    d = AltoFS::Disk.new(built72 ? @built72 : wpath("0.dsk"))
    if built72
      rm_smalltalk(d)                               # the plain SMALLTALK (or the wait below would end at once)
      d.rm("BUILD.CM")
    end
    e = d.find("adisp.sr")
    fixed = Patches.apply_diff(d.read(e[:leader]), File.binread(spath("adisp-fix.diff")))
    d.rm("adisp.sr")
    d.put_bytes(fixed, "adisp.sr")
    d.put(spath("ABUILD.CM"), "ABUILD.CM")
    nxt = wpath("3.dsk")
    return false unless build("Building the animation SMALLTALK", d, "ABUILD.CM", wpath("3in.dsk"), nxt)
    return fail("the built animation SMALLTALK. is not the expected one") unless smalltalk_sha(nxt) == ANIM_SMALLTALK_SHA
    d = AltoFS::Disk.new(nxt)
    r = Patches.remove_build_intermediates(d)
    f = r[0]; p = r[1]
    d.put(spath("shazamfix.sm"), "shazamfix.sm")
    d.put_bytes(ShazamMenus.generate(ShazamMenus.read_icons(spath("shazammenus.txt"))), "shazammenus")
    d.put(spath("shazamtweak.sm"), "shazamtweak.sm") if tweak
    e = d.find("ALLDEFS")                           # ALLDEFS without the editor, show and fix (see patches.rb)
    d.put_bytes(Patches.aalldefs(d.read(e[:leader])), "AALLDEFS")
    inp = wpath("4in.dsk"); d.save(inp)
    say "  built SMALLTALK. is the expected one (#{f} .BR files removed, #{p} pages)"
    say ""
    # 5. asmall.sv with SHAZAM
    steps = [RAMLOAD + "\\r@900", "SMALLTALK\\r@1500", "to filin x (:x. CODE 16)\\r@300",
             "filin \"AALLDEFS\\r@12000", "junta\\r@3000",
             "mem 0161 _ mem 0155 _ mem 074.\\n@300", "expand 0\\n@300",    # typed, not by filin
             "filin 'shazam.sm'\\n@600", "filin 'shazamfix.sm'\\n@600"]
    steps << "filin 'shazamtweak.sm'\\n@600" if tweak
    # save answers the file when saving and false when the world is resumed, so init runs at each resume
    # (the world after init cannot be saved: resuming it fails). ? is typed for ⇒.
    steps << "disp clear. file 'asmall.sv' save ? () init.\\n@3000"
    nxt = wpath("4.dsk")
    return false unless alto("SHAZAM: AALLDEFS, junta, shazam.sm, save asmall.sv", inp, nxt, steps)
    return false unless check(nxt, "asmall.sv", 130560)
    File.binwrite(path("shazam.dsk"), File.binread(nxt))
    d = AltoFS::Disk.new(path("shazam.dsk"))
    say "Wrote shazam.dsk (#{free_pages(d)} pages free)"
    say ""
    true
  end

  # 6. pygmalion.dsk: David Canfield Smith's Pygmalion (1975) from the transcription of its listing, on the
  #    plain SMALLTALK of st72.dsk, saved twice: PYGMALION.SV with the screen of the listing (684 lines;
  #    no files once started) and PYG620.SV with a screen 64 lines shorter (files kept). See docs/pygmalion.md.
  #: () -> bool
  def pygmalion
    src = path("st72.dsk")
    return fail("pygmalion.dsk is made from st72.dsk, which is not here") unless File.exist?(src)
    md = File.read(File.join(@setup_dir, "..", "pygmalion", "source", "muse-transcription.md"), encoding: "UTF-8")
    text = PygmalionSetup.listing(md)
    full = PygmalionSetup.parts(PygmalionSetup.fixed(text, false), 3000)   # small parts: at full height
    short = PygmalionSetup.parts(PygmalionSetup.fixed(text, true), 6000)   # memory is short while reading
    d = AltoFS::Disk.new(src)
    # room for three images: small.sv, the examples and the assembler sources (.SR; they stay on st72.dsk
    # and animation.dsk) are removed
    samples = []
    @samples.each { |s| samples << s[0].to_s.downcase + "." }
    names = []
    d.entries.each { |e| names << e[:name].to_s }
    gone = 0
    names.each do |n|
      low = n.downcase
      next unless low == "small.sv." || low.end_with?(".sr.") || samples.include?(low)
      gone += d.chain(d.find(n)[:leader]).size
      d.rm(n)
    end
    f0 = d.find("FONT.0."); st8 = d.find("st8.al."); ad = d.find("ALLDEFS.")
    return fail("st72.dsk lacks FONT.0, st8.al or ALLDEFS") unless f0 && st8 && ad
    d.put_bytes(PygmalionSetup.font(d.read(f0[:leader]), d.read(st8[:leader])), "PYGFONT.AL")
    d.put_bytes(PygmalionSetup.palldefs(Patches.aalldefs(d.read(ad[:leader])), "PYGFONT.AL"), "PALLDEFS")
    inp = wpath("6in.dsk"); d.save(inp)
    say "Prepared a copy of st72.dsk (small.sv, the examples and the .SR sources removed: #{gone} pages; " \
        "PYGFONT.AL from FONT.0 and st8.al; PALLDEFS from ALLDEFS)"
    # psmall.sv: ALLDEFS for Pygmalion
    nxt = wpath("6.dsk")
    return false unless alto("Pygmalion: PALLDEFS, junta, save psmall.sv", inp, nxt,
                             ["SMALLTALK\\r@1500", "to filin x (:x. CODE 16)\\r@300", "filin \"PALLDEFS\\r@12000",
                              "junta\\r@3000", "disp clear. disp _ version. file 'psmall.sv' save.\\n@1500"])
    return false unless check(nxt, "psmall.sv", 130560)
    # pygmalion.sv (684 lines) and pyg620.sv (expand 64). What follows save runs at each resume
    # (save answers false then): Pygmalion's own initialization. In pygmalion.sv the file system is dropped
    # first (nofiles): at full height initall needs that room. ? is typed for ⇒.
    return false unless image(nxt, wpath("7in.dsk"), wpath("7.dsk"), full, 0, "pygmalion.sv", "nofiles. initall. pygmalion")
    return false unless image(wpath("7.dsk"), wpath("8in.dsk"), wpath("8.dsk"), short, 64, "pyg620.sv", "initall. pygmalion")
    d = AltoFS::Disk.new(wpath("8.dsk"))
    rm_parts(d)
    ["psmall.sv", "PALLDEFS"].each { |n| d.rm(n) }
    d.put_bytes(ST72Text.to_alto(File.read(spath("pygfactorial.txt"), encoding: "UTF-8"), "setup/pygfactorial.txt"), "factorial")
    d.save(path("pygmalion.dsk"))
    d = AltoFS::Disk.new(path("pygmalion.dsk"))
    say "Wrote pygmalion.dsk (pygmalion.sv, pyg620.sv, factorial; #{free_pages(d)} pages free)"
    say ""
    true
  end

  # the parts of the fixed listing and pygenv put on the disk IN, read in after resuming psmall.sv, and saved
  #: (String, String, String, Array[String], Integer, String, String) -> bool
  def image(from, inp, out, parts, lines, name, start)
    d = AltoFS::Disk.new(from)
    rm_parts(d)
    d.put_bytes(ST72Text.to_alto(File.read(spath("pygenv.txt"), encoding: "UTF-8"), "setup/pygenv.txt"), "pygenv")
    steps = ["resume psmall.sv\\r@1500"]
    steps << "expand #{lines}\\n@300" if lines > 0
    steps << "filin 'pygenv'\\n@1000"
    parts.each_with_index do |t, i|
      d.put_bytes(ST72Text.to_alto(t, "pyg#{i + 1}"), "pyg#{i + 1}")
      steps << "filin 'pyg#{i + 1}'\\n@#{3000 + i}"
    end
    d.save(inp)
    steps << "file '#{name}' save ? () (#{start})\\n@3000"
    return false unless alto("Pygmalion: #{parts.size} parts of the listing#{lines > 0 ? ", expand #{lines}" : ""}, save #{name}",
                             inp, out, steps)
    check(out, name, 130560)
  end

  #: (AltoFS::Disk) -> void
  def rm_parts(d)
    names = []
    d.entries.each { |e| names << e[:name].to_s }
    names.each { |n| d.rm(n) if n == "pygenv." || n.match?(/\Apyg[0-9]+\.\z/) }
  end

  # 7. Smalltalk-74: st76boot.dsk (Humberto Naves's alto_files) holds ooze.sv, the Smalltalk-74 of October 6,
  #    1977 (OOZE). st74.dsk is a copy of it as it is (resume ooze.sv there: the menu is broken, as it was
  #    left). st74fix.state is the Alto a moment after that resume, with the menu repaired the way Dan Ingalls
  #    repaired it: the repair is a line already in the command.central window (it remakes editmenu as
  #    userpeditor.ft does). Smalltalk-74 runs only on the Alto II XM (as a plain Alto II it falls into Swat).
  #    One fix goes into memory right after the resume (ooze.sv itself is not changed): see ST74_PATCH.
  #: () -> bool
  def st74
    src = path("st76boot.dsk")
    unless Digest::SHA256.hexdigest(File.binread(src)) == ST76BOOT_SHA
      return fail("st76boot.dsk is not the one fetch.rb downloads (running a disk changes it). Rename it and run " \
                  "setup again: it downloads st76boot.dsk again")
    end
    File.binwrite(path("st74.dsk"), File.binread(src))
    say "Wrote st74.dsk (a copy of st76boot.dsk)"
    inp = wpath("st74in.dsk")
    File.binwrite(inp, File.binread(src))
    say "Smalltalk-74: resume ooze.sv, repair the menu, save st74fix.state:"
    # The broken menu: where it takes the mouse to be inside it lies right of its words. There, with the
    # yellow button held, the marked word follows the mouse two lines above the one chosen: paste marked =
    # do it. The repair line is typed over the word clearscreen (selected by dragging with red) and selected
    # with ESC. Then clearscreen is typed back over it (the window is drawn again below that line, over most
    # of the picture of the broken menu) and selected, ready to be typed over. _ is typed for ←, " for ☞.
    steps = ["!xm@0", "resume ooze.sv\\r@1500"] + ST74_PATCH.map { |w| "!poke #{w}@0" } + [
             "!mouse 200 300@30", "!buttons 4@150", "!buttons 0@150",                  # command.central to the front
             "!mouse 31 104@30", "!buttons 4@150", "!mouse 60 104@30", "!mouse 96 104@60", "!buttons 0@150",
             "peditor evals (\"editmenu _ menu 'undo\\rcopy\\rpaste\\rcut\\rdo it\\r(...)\\ropen\\rinclude' 1.)@300",
             "\\e@600",
             "!mouse 200 250@30", "!buttons 1@200", "!mouse 290 250@60", "!mouse 290 220@100", "!buttons 0@900",
             "!mouse 200 300@30", "clearscreen@300", "\\e@600"]
    out = path("st74fix.state")
    ok = @runner.run("Smalltalk-74", inp, out, steps)
    return fail("autotype stopped during: Smalltalk-74") unless ok && File.exist?(out)
    say "Wrote st74fix.state (+ st74fix.state.dsk)"
    say ""
    true
  end

  # 8. Smalltalk-76: xmsmall.dsk as a Diablo 44, and its first screen arranged. On the Diablo 31 pack the
  #    free-page table claims 1 page free; to44 rebuilds it from the labels (AltoFS::Disk#to44).
  #: () -> bool
  def st76
    src = path("xmsmall.dsk")
    unless Digest::SHA256.hexdigest(File.binread(src)) == XMSMALL_SHA
      return fail("xmsmall.dsk is not the one fetch.rb downloads (running a disk changes it). Rename it and run " \
                  "setup again: it downloads xmsmall.dsk again")
    end
    d = AltoFS::Disk.new(src)
    d.to44
    inp = wpath("5in.dsk44"); d.save(inp)
    nxt = wpath("5.dsk44")
    say "Smalltalk-76: arranging the first screen, saving it in xmsmall.boot:"
    # OS 18/16 does not ask for the date, so none is typed. Screen positions are those of xmsmall.boot as
    # it comes: browser in the middle, workspace at the bottom right, dialog window at the top left.
    g = "\x07"                                        # Ctrl+G: the Smalltalk-76 index operator (◦)
    steps = ["resume xmsmall.boot\\r@1500",
             "!mouse 160 330@60", "!buttons 4@20", "!buttons 0@200",     # browser: its lists shown, none chosen
             "!mouse 450 600@60", "!buttons 2@100", "!mouse 450 588@60", "!buttons 0@100",   # workspace: frame
             # right half; tab off-screen. The top edge meets the screen's black line; the right margin (6 dots)
             # matches the dialog window's left one (Dispframe rect: 8⊙0 rect: 150⊙96, frame drawn 2 dots out)
             "!mouse 306 1@100", "!buttons 4@60", "!mouse 583 376@100", "!buttons 0@300",
             "!mouse 300 100@60", "!mouse 292 16@60", "!buttons 4@2", "!buttons 0@300",      # scroll: the comment's " above XEROX at the top
             "!mouse 60 40@60", "!buttons 4@20", "!buttons 0@100",       # dialog window
             # quit saves xmsmall.boot; what follows quit runs at each resume of that save. A window's show draws
             # only its frame, so enter each window, bottom first (sched 1 is the top: dialog, workspace, browser).
             # user restart drops the dialog window's evaluation, which would otherwise print the value (nil)
             # Sources on: ... reads the method sources from Smalltalk.Sources.5.5k on this disk instead of
             # Phylum on the network (the image's own recipe "to make Smalltalk Sources local")
             "Sources on: (dp0 file: 'Smalltalk.Sources.' + user versionName).\\n@600",
             "user quit. (user sched#{g}3) enter; leave. (user sched#{g}2) enter; leave. user releaseMessage. user restart\\n@1500"]
    ok = @runner.run("Smalltalk-76", inp, nxt, steps)
    return fail("autotype stopped during: Smalltalk-76") unless ok && File.exist?(nxt)
    # quit が通らなかった（式がエラーで止まった）ときは xmsmall.boot が変わらない
    return fail("Smalltalk-76 did not save xmsmall.boot (the expression typed before quit failed)") if boot_file(nxt) == boot_file(inp)
    File.binwrite(path("xmsmall.dsk44"), File.binread(nxt))
    d = AltoFS::Disk.new(path("xmsmall.dsk44"))
    say "Wrote xmsmall.dsk44 (#{free_pages(d)} pages free)"
    say ""
    true
  end

  #: (String) -> String
  def boot_file(file)
    b = AltoFS::Disk.new(file)
    b.read(b.find("xmsmall.boot.")[:leader])
  end

  # Smalltalk-80: asprstlk.dsk as a Diablo 44 (it has 248 pages free, too few to save an image; the Diablo 44
  # gives about 5000). Nothing else is changed; altorb sees fillRam.run on it and gives the 3K control RAM.
  #: () -> bool
  def st80
    src = path("asprstlk.dsk")
    unless Digest::SHA256.hexdigest(File.binread(src)) == ASPRSTLK_SHA
      return fail("asprstlk.dsk is not the one fetch.rb downloads (running a disk changes it). Rename it and run " \
                  "setup again: it downloads asprstlk.dsk again")
    end
    d = AltoFS::Disk.new(src)
    d.to44
    d.save(path("st80.dsk44"))
    d = AltoFS::Disk.new(path("st80.dsk44"))
    say "Wrote st80.dsk44 (#{free_pages(d)} pages free)"
    say ""
    true
  end
end

# setup.rb - prepares, in one run, what altorb can run from Contralto2's disks
#
#   ruby setup/setup.rb [st72] [shazam] [st76] [st80] [st72rb] [--no-tweak] [--ruby]
#
#   With no names it makes all four. Name the ones you want to make only those:
#     st72     st72.dsk, Smalltalk-72: the plain SMALLTALK built from its sources with BUILD.CM, its image
#              small.sv, and the examples of the Smalltalk-72 manual (st72samples/)
#     shazam   shazam.dsk, SHAZAM, the Smalltalk-72 Animation System: the animation SMALLTALK built from its
#              sources with ABUILD.CM (adisp.sr changed by setup/adisp-fix.diff), and its image asmall.sv
#              with SHAZAM loaded
#   Each build assembles only what it needs: .BR files of animation.dsk that are byte for byte what ASM
#   makes now are kept (Patches::SHIPPED_BR), and when both disks are made, the second build takes the
#   .BR files of the first. Each SMALLTALK made is checked against its sha256.
#     st76     xmsmall.dsk44, Smalltalk-76: xmsmall.dsk made into a Diablo 44 (twice the space), with its
#              first screen arranged and saved in xmsmall.boot (see "Smalltalk-76" below)
#     st80     st80.dsk44, Smalltalk-80 (February 1981, for the Alto II XM with the 3K control RAM):
#              asprstlk.dsk made into a Diablo 44, nothing else changed. asprstlk.dsk comes from Humberto
#              Naves's alto_files on GitHub (fetch.rb), not from Contralto2
#     st72rb   only the data for st72rb/ (VMEM, ALLDEFS, st8.al from animation.dsk); this is also done
#              whenever animation.dsk is used and st72rb/ lacks them
#   Both disks are made from copies of animation.dsk, and xmsmall.dsk44 from a copy of xmsmall.dsk;
#   animation.dsk and xmsmall.dsk are not changed. st80.dsk44 is made from a copy of asprstlk.dsk, which is not
#   changed either.
#
#   --no-tweak        leave out shazamtweak.sm (usability extensions to SHAZAM, loaded by default)
#   --ruby            type with CRuby even when spinel/autotype has been compiled
#
#   The steps on the Alto are typed by autotype: spinel/autotype (about 30 seconds in all), otherwise
#   ruby autotype.rb (about 20 minutes). When spinel/autotype is not there but Spinel is found (SPINEL,
#   ../spinel/spinel next to altorb as spinel/build.sh expects, or spinel on the PATH), setup first runs
#   spinel/build.sh, which compiles altospin as well (about a minute). If autotype does not compile,
#   it uses CRuby; if only altospin does not (it needs the SDL2 library), it says how to install SDL2.
#   Both give the same disk. Files that are already here are never overwritten.
#   SOURCE_DATE_EPOCH, when set, is used for the date typed on the Alto and for file times, so that the
#   same inputs give the same st72.dsk.
require "fileutils"
require "rbconfig"
require "digest"
require_relative "../altofs"
require_relative "patches"
require_relative "shazammenus"
require_relative "../st72text"

ROOT = File.expand_path("..", __dir__)
ST76_MIN = 5                                       # CRuby minutes for xmsmall.dsk44 (see ruby_min)
SETUP = __dir__
PLAIN_SMALLTALK_SHA = "e28d27883c0a06891effe89efe8af0146e0ff94578bc337877bff3a2a4850b5b" # as on st72-small_sv
# ABUILD.CM with adisp.sr after setup/adisp-fix.diff. (With the original adisp.sr, ABUILD.CM gives c1c34b63..., the
# animation SMALLTALK. on animation.dsk, byte for byte.)
ANIM_SMALLTALK_SHA = "2d8db3a1f40ff360eefd336983bb4d498ea256c28c1bb53c5a6fc63796d4e81e"
XMSMALL_SHA = "1b7d31b72022427052401c55f76e01d0e1fe80e67292ac0c92cab16e7a0c5bbe"           # xmsmall.dsk (fetch.rb)
ASPRSTLK_SHA = "b6d4317c8e28b72451b609f97d0c67b151f3578cc2e20ac6cc45fb2a446f6320"          # asprstlk.dsk (fetch.rb)
RAMLOAD = "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V"
# examples from the Smalltalk-72 Instruction Manual (st72samples/*.txt), put on st72.dsk under the names
# the manual's filin lines use (boxes.txt -> boxes)
SAMPLES = Dir[File.join(ROOT, "st72samples", "*.txt")].map { |f| File.basename(f, ".txt") }.sort

def say(s = "") = puts(s)
def fail!(s) = abort("setup: #{s}")

# ---- options ----
names = ARGV.reject { |a| a.start_with?("--") }
flags = ARGV.select { |a| a.start_with?("--") }
bad = names - %w[st72 shazam st76 st80 st72rb] + (flags - %w[--no-tweak --ruby])
fail!("unknown: #{bad.join(' ')}\nusage: ruby setup/setup.rb [st72] [shazam] [st76] [st80] [st72rb] [--no-tweak] [--ruby]") unless bad.empty?
want = names.empty? ? %w[st72 shazam st76 st80] : names.uniq
st72 = want.include?("st72"); shazam = want.include?("shazam"); st76 = want.include?("st76"); st80 = want.include?("st80")
tweak = shazam && !flags.include?("--no-tweak")
fail!("--no-tweak is for shazam") if flags.include?("--no-tweak") && !shazam

st72_out = File.join(ROOT, "st72.dsk")
shazam_out = File.join(ROOT, "shazam.dsk")
st72rb_dir = File.join(ROOT, "st72rb")
make72 = st72 && !File.exist?(st72_out)
make_sz = shazam && !File.exist?(shazam_out)
st76_out = File.join(ROOT, "xmsmall.dsk44")
make_st76 = st76 && !File.exist?(st76_out)
st80_out = File.join(ROOT, "st80.dsk44")
make_st80 = st80 && !File.exist?(st80_out)
make_disk = make72 || make_sz
type_any = make_disk || make_st76                  # autotype is needed
st72rb_files = { "OVMEM" => "VMEM", "ALLDEFS" => "ALLDEFS", "ST8.AL" => "st8.al" }
make_st72rb = File.directory?(st72rb_dir) && st72rb_files.values.any? { |f| !File.exist?(File.join(st72rb_dir, f)) }
fail!("there is no st72rb folder here") if want.include?("st72rb") && !File.directory?(st72rb_dir)

spin = File.join(ROOT, "spinel", "autotype")
use_spin = !flags.include?("--ruby") && File.file?(spin) && File.executable?(spin)
# Spinel itself: SPINEL, next to altorb (where spinel/build.sh looks by default), or on the PATH
spinel_compiler = lambda do
  cands = []
  cands << ENV["SPINEL"] if ENV["SPINEL"] && !ENV["SPINEL"].empty?
  cands << File.expand_path("../spinel/spinel", ROOT)
  ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).each { |d| cands << File.join(d, "spinel") }
  cands.find { |c| File.file?(c) && File.executable?(c) }
end
sh = ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).map { |d| File.join(d, "sh") }.find { |c| File.executable?(c) }
compile_with = !use_spin && !flags.include?("--ruby") && sh ? spinel_compiler.call : nil

rom_here = ENV["ALTORB_ROM"] ? File.exist?(File.join(ENV["ALTORB_ROM"], "ACSOURCE.NEW")) :
                                File.exist?(File.join(ROOT, "ROM", "ACSOURCE.NEW"))
fetch = []
fetch << "animation" if (make_disk || make_st72rb) && !File.exist?(File.join(ROOT, "animation.dsk"))
fetch << "rom" if (make_sz || st76 || st80) && !rom_here
fetch << "xmsmall" if make_st76 && !File.exist?(File.join(ROOT, "xmsmall.dsk"))
fetch << "asprstlk" if make_st80 && !File.exist?(File.join(ROOT, "asprstlk.dsk"))

# minutes autotype takes under CRuby (measured; Spinel: about 30 seconds in all)
ruby_min = (make72 ? 8 : 0) + (make_sz ? (make72 ? 7 : 11) : 0) + (make_st76 ? ST76_MIN : 0)

# ---- the plan ----
say "altorb setup"
say "  makes:"
if st72
  say make72 ? "    st72.dsk     Smalltalk-72 (SMALLTALK, small.sv, the examples in st72samples)" :
               "    st72.dsk is already here; kept as it is (delete or rename it to make it again)"
end
if shazam
  say make_sz ? "    shazam.dsk   SHAZAM (the animation SMALLTALK, asmall.sv)" :
                "    shazam.dsk is already here; kept as it is (delete or rename it to make it again)"
end
say "    st72rb/      VMEM, ALLDEFS, st8.al from animation.dsk" if make_st72rb
if st76
  say make_st76 ? "    xmsmall.dsk44  Smalltalk-76 (Diablo 44, the first screen arranged)" :
                  "    xmsmall.dsk44 is already here; kept as it is (delete or rename it to make it again)"
end
if st80
  say make_st80 ? "    st80.dsk44     Smalltalk-80 (February 1981; asprstlk.dsk as a Diablo 44)" :
                  "    st80.dsk44 is already here; kept as it is (delete or rename it to make it again)"
end
from = []
from << "Contralto2" if (fetch - ["asprstlk"]).any?
from << "Humberto Naves's alto_files" if fetch.include?("asprstlk")
say "  fetches:      " + (fetch.empty? ? "nothing (already here)" : fetch.join(", ") + " (from #{from.join(' and ')} on GitHub)")
if type_any
  if use_spin
    say "  types with:   spinel/autotype (Spinel), about 30 seconds"
  elsif compile_with
    say "  types with:   spinel/autotype, compiled first with #{compile_with}"
    say "                (spinel/build.sh compiles altospin too; about a minute, then about 30 seconds)"
  else
    say "  types with:   ruby autotype.rb (CRuby), about #{ruby_min} minutes"
    unless flags.include?("--ruby")
      say "                (Spinel was not found. With Spinel this takes about 30 seconds, and the fast altospin"
      say "                comes with it: see spinel/readme.txt. Press Ctrl+C now to set it up first.)"
    end
  end
end
skip = %w[st72 shazam st76 st80] - want
say "  skipped:      #{skip.join(', ')} (name what you want, e.g. ruby setup/setup.rb shazam)" unless skip.empty?
say

# ---- compile spinel/autotype (and altospin) when Spinel is here ----
if type_any && compile_with
  say "Compiling with Spinel (spinel/build.sh):"
  system({ "SPINEL" => compile_with }, sh, File.join(ROOT, "spinel", "build.sh"))
  # autotype needs no SDL2, so use it even if altospin did not compile
  use_spin = File.executable?(spin)
  altospin_ok = File.executable?(File.join(ROOT, "spinel", "altospin"))
  if use_spin && altospin_ok
    say "  spinel/autotype and spinel/altospin compiled"
  elsif use_spin
    say "  spinel/autotype compiled; spinel/altospin did not compile."
    say "  altospin opens a window with the SDL2 library, which it needs to compile and run. Install it"
    say "  (Debian, Ubuntu, WSL: sudo apt install libsdl2-2.0-0; Fedora: sudo dnf install SDL2;"
    say "  macOS: brew install sdl2), then run sh spinel/build.sh. The setup goes on with spinel/autotype."
  else
    say "  compiling failed; typing with ruby autotype.rb (CRuby) instead, about #{ruby_min} minutes"
  end
  say
end
runner = use_spin ? [spin] : [RbConfig.ruby, File.join(ROOT, "autotype.rb")]

# ---- fetch ----
unless fetch.empty?
  say "Fetching:"
  system(RbConfig.ruby, File.join(ROOT, "fetch.rb"), *fetch) or fail!("fetch.rb failed; see its message above")
  say
end

# ---- st72rb ----
if make_st72rb
  src = AltoFS::Disk.new(File.join(ROOT, "animation.dsk"))
  st72rb_files.each do |alto, local|
    path = File.join(st72rb_dir, local)
    next if File.exist?(path)
    e = src.find(alto) or fail!("#{alto} is not on animation.dsk")
    File.binwrite(path, src.read(e[:leader]))
  end
  say "st72rb/: VMEM (= OVMEM of animation.dsk), ALLDEFS, st8.al written"
  say
end

# ---- st72.dsk, shazam.dsk and xmsmall.dsk44 ----
if type_any
  date_t = ENV["SOURCE_DATE_EPOCH"] ? Time.at(ENV["SOURCE_DATE_EPOCH"].to_i).utc : Time.now
  date = date_t.strftime("%m/%d %H%M")
  work = File.join(ROOT, ".setup-work")
  FileUtils.rm_rf(work)
  FileUtils.mkdir_p(work)
  t_all = Time.now

  # run autotype on IN, writing OUT
  alto = lambda do |title, inp, out, steps|
    say "#{title}:"
    ok = system(*runner, inp, out, "#{date}\\r@300", *steps)
    fail!("autotype stopped during: #{title}") unless ok && File.exist?(out)
  end
  check = lambda do |path, name, size|
    e = AltoFS::Disk.new(path).find(name)
    got = e && AltoFS::Disk.new(path).read(e[:leader]).bytesize
    fail!("#{name} was not made as expected (#{got.inspect} bytes); the steps are in setup/setup.rb") unless got == size
  end
  smalltalk_sha = ->(path) { d = AltoFS::Disk.new(path); e = d.find("SMALLTALK."); e && Digest::SHA256.hexdigest(d.read(e[:leader])) }
  rm_smalltalk = ->(d) { %w[SMALLTALK. SMALLTALK.BS SMALLTALK.BM].each { |n| d.rm(n) if d.find(n) } }
  # build SMALLTALK on disk d with the command file CM, assembling only the modules whose .BR is not there
  build = lambda do |title, d, cm, inp, out|
    text, n, skipped = Patches.quick_cm(File.binread(File.join(SETUP, cm)), d)
    d.put_bytes(text, "SETUP.CM")
    d.save(inp)
    alto.("#{title} (#{cm}: #{n} modules to assemble, #{skipped} .BR already there)", inp, out,
          ["@SETUP.CM\\r@300", "?SMALLTALK.BM@4000"])
    r = AltoFS::Disk.new(out)
    r.rm("SETUP.CM")
    r.save(out)
  end

  # 1. on the host: a copy of animation.dsk with room to build and to save an image
  base = File.join(work, "0.dsk")
  if make_disk
    d = AltoFS::Disk.new(File.join(ROOT, "animation.dsk"))
    Patches.vmem(d)                                 # VMEM <- OVMEM: building from ALLDEFS needs it
    d.rm("asmall.sv")                               # the old image (257 pages); made again below
    f, = Patches.remove_build_intermediates(d, keep_shipped: true)  # .BR files not as ASM makes them now
    rm_smalltalk.(d)                                # the animation SMALLTALK: built again below
    d.save(base)
    say "Prepared a copy of animation.dsk (VMEM restored; asmall.sv, SMALLTALK and #{f} .BR files that differ " \
        "from what the sources give removed)"
    say
  end

  built72 = nil
  if make72
    # 2. the plain SMALLTALK from its sources
    d = AltoFS::Disk.new(base)
    d.put(File.join(SETUP, "BUILD.CM"), "BUILD.CM")
    built72 = File.join(work, "1.dsk")
    build.("Building the plain SMALLTALK", d, "BUILD.CM", File.join(work, "1in.dsk"), built72)
    fail!("the built SMALLTALK. is not the expected one") unless smalltalk_sha.(built72) == PLAIN_SMALLTALK_SHA
    say "  built SMALLTALK. is identical to the one on st72-small_sv"
    say
    # 3. small.sv, then the examples in st72samples
    d = AltoFS::Disk.new(built72)
    f, p = Patches.remove_build_intermediates(d)
    inp = File.join(work, "2in.dsk"); d.save(inp)
    nxt = File.join(work, "2.dsk")
    alto.("Smalltalk-72: ALLDEFS, junta, save small.sv", inp, nxt,
          ["SMALLTALK\\r@1500", "to filin x (:x. CODE 16)\\r@300", "filin \"ALLDEFS\\r@12000", "junta\\r@3000",
           "disp clear. disp _ version. file 'small.sv' save.\\n@1500"])   # banner; the period: no "false" after RESUME
    check.(nxt, "small.sv", 130560)
    d = AltoFS::Disk.new(nxt)
    SAMPLES.each do |n|
      text = File.read(File.join(ROOT, "st72samples", "#{n}.txt"), encoding: "UTF-8")
      d.put_bytes(ST72Text.to_alto(text, "st72samples/#{n}.txt"), n)
    end
    d.save(st72_out)
    say "Wrote st72.dsk (#{f} .BR files removed, #{p} pages; st72samples: #{SAMPLES.join(', ')}; " \
        "#{(0...d.nsectors).count { |v| d.labelfree(v) }} pages free)"
    say
  end

  if make_sz
    # 4. the animation SMALLTALK from its sources (adisp.sr fixed). After the plain build, its .BR files
    #    are used: the modules the two share come out the same bytes from both.
    d = AltoFS::Disk.new(built72 || base)
    if built72
      rm_smalltalk.(d)                              # the plain SMALLTALK (or the wait below would end at once)
      d.rm("BUILD.CM")
    end
    e = d.find("adisp.sr")
    fixed = Patches.apply_diff(d.read(e[:leader]), File.binread(File.join(SETUP, "adisp-fix.diff")))
    d.rm("adisp.sr")
    d.put_bytes(fixed, "adisp.sr")
    d.put(File.join(SETUP, "ABUILD.CM"), "ABUILD.CM")
    nxt = File.join(work, "3.dsk")
    build.("Building the animation SMALLTALK", d, "ABUILD.CM", File.join(work, "3in.dsk"), nxt)
    fail!("the built animation SMALLTALK. is not the expected one") unless smalltalk_sha.(nxt) == ANIM_SMALLTALK_SHA
    d = AltoFS::Disk.new(nxt)
    f, p = Patches.remove_build_intermediates(d)
    d.put(File.join(SETUP, "shazamfix.sm"), "shazamfix.sm")
    d.put_bytes(ShazamMenus.generate(ShazamMenus.read_icons(File.join(SETUP, "shazammenus.txt"))), "shazammenus")
    d.put(File.join(SETUP, "shazamtweak.sm"), "shazamtweak.sm") if tweak
    e = d.find("ALLDEFS")                           # ALLDEFS without the editor, show and fix (see patches.rb)
    d.put_bytes(Patches.aalldefs(d.read(e[:leader])), "AALLDEFS")
    inp = File.join(work, "4in.dsk"); d.save(inp)
    say "  built SMALLTALK. is the expected one (#{f} .BR files removed, #{p} pages)"
    say
    # 5. asmall.sv with SHAZAM
    steps = [RAMLOAD + "\\r@900", "SMALLTALK\\r@1500", "to filin x (:x. CODE 16)\\r@300",
             "filin \"AALLDEFS\\r@12000", "junta\\r@3000",
             "mem 0161 _ mem 0155 _ mem 074.\\n@300", "expand 0\\n@300",    # typed, not by filin
             "filin 'shazam.sm'\\n@600", "filin 'shazamfix.sm'\\n@600"]
    steps << "filin 'shazamtweak.sm'\\n@600" if tweak
    steps += ["disp clear. disp _ 'WELCOME TO SHAZAM'. file 'asmall.sv' save.\\n@3000", "init\\n@3000"]
    nxt = File.join(work, "4.dsk")
    alto.("SHAZAM: AALLDEFS, junta, shazam.sm, save asmall.sv, init", inp, nxt, steps)
    check.(nxt, "asmall.sv", 130560)
    FileUtils.cp(nxt, shazam_out)
    d = AltoFS::Disk.new(shazam_out)
    say "Wrote shazam.dsk (#{(0...d.nsectors).count { |v| d.labelfree(v) }} pages free)"
    say
  end

  if make_st76
    # 6. Smalltalk-76: xmsmall.dsk as a Diablo 44, and its first screen arranged. On the Diablo 31 pack the
    #    free-page table claims 1 page free; to44 rebuilds it from the labels (AltoFS::Disk#to44).
    src = File.join(ROOT, "xmsmall.dsk")
    unless Digest::SHA256.file(src).hexdigest == XMSMALL_SHA
      fail!("xmsmall.dsk is not the one fetch.rb downloads (running a disk changes it). Rename it and run " \
            "setup again: it downloads xmsmall.dsk again")
    end
    d = AltoFS::Disk.new(src)
    d.to44
    inp = File.join(work, "5in.dsk44"); d.save(inp)
    nxt = File.join(work, "5.dsk44")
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
    ok = system(*runner, inp, nxt, *steps)
    fail!("autotype stopped during: Smalltalk-76") unless ok && File.exist?(nxt)
    # quit が通らなかった（式がエラーで止まった）ときは xmsmall.boot が変わらない
    boot = ->(path) { b = AltoFS::Disk.new(path); b.read(b.find("xmsmall.boot.")[:leader]) }
    if boot.(nxt) == boot.(inp)
      fail!("Smalltalk-76 did not save xmsmall.boot (the expression typed before quit failed)")
    end
    FileUtils.cp(nxt, st76_out)
    d = AltoFS::Disk.new(st76_out)
    say "Wrote xmsmall.dsk44 (#{(0...d.nsectors).count { |v| d.labelfree(v) }} pages free)"
    say
  end

  FileUtils.rm_rf(work)
  say "Done (#{(Time.now - t_all).round} s)"
  say
end

# ---- st80.dsk44 ----
if make_st80
  # Smalltalk-80: asprstlk.dsk as a Diablo 44 (it has 248 pages free, too few to save an image; the Diablo 44
  # gives about 5000). Nothing else is changed; altorb sees fillRam.run on it and gives the 3K control RAM.
  src = File.join(ROOT, "asprstlk.dsk")
  unless Digest::SHA256.file(src).hexdigest == ASPRSTLK_SHA
    fail!("asprstlk.dsk is not the one fetch.rb downloads (running a disk changes it). Rename it and run " \
          "setup again: it downloads asprstlk.dsk again")
  end
  d = AltoFS::Disk.new(src)
  d.to44
  d.save(st80_out)
  d = AltoFS::Disk.new(st80_out)
  say "Wrote st80.dsk44 (#{(0...d.nsectors).count { |v| d.labelfree(v) }} pages free)"
  say
end

# ---- how to start ----
# altospin (Spinel) がコンパイルされていれば、そちらを先に出す（CRuby の約 30 倍速い）
altospin = File.join(ROOT, "spinel", "altospin")
run = if File.file?(altospin) && File.executable?(altospin)
        say "To start (spinel/altospin; ruby altorb.rb works the same way, but about 30 times slower):"
        "spinel/altospin"
      else
        say "To start (ruby altorb.rb; spinel/altospin, if compiled, works the same way, about 30 times faster):"
        "ruby altorb.rb"
      end
if File.exist?(st72_out)
  say "  Smalltalk-72   #{run} st72.dsk --cmd \"RESUME SMALL.SV\""
end
if File.exist?(shazam_out)
  say "  SHAZAM         #{run} shazam.dsk --cmd \"#{RAMLOAD}\" --cmd \"RESUME ASMALL.SV\""
  say "                 then init followed by the Down arrow (LF)"
end
if File.exist?(st76_out)
  say "  Smalltalk-76   #{run} xmsmall.dsk44 --cmd \"resume xmsmall.boot\""
end
if File.exist?(st80_out)
  say "  Smalltalk-80   #{run} st80.dsk44 --cmd @load.cm@"
  say "                 (runs almost all the time in microcode: use spinel/altospin; under CRuby it is very slow)"
end
if File.directory?(st72rb_dir) && File.exist?(File.join(st72rb_dir, "VMEM"))
  say "  st72rb         cd st72rb; ruby run_st72.rb VMEM ALLDEFS st8.al"
end

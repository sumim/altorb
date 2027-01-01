# setup.rb - prepares, in one run, what altorb can run from Contralto2's disks
#
#   ruby setup/setup.rb [st72] [shazam] [pygmalion] [st74] [st76] [st80] [st72rb] [--no-tweak] [--ruby]
#
#   With no names it makes all five. Name the ones you want to make only those:
#     st72     st72.dsk, Smalltalk-72: the plain SMALLTALK built from its sources with BUILD.CM, its image
#              small.sv, and the examples of the Smalltalk-72 manual (st72samples/)
#     shazam   shazam.dsk, SHAZAM, the Smalltalk-72 Animation System: the animation SMALLTALK built from its
#              sources with ABUILD.CM (adisp.sr changed by setup/adisp-fix.diff), and its image asmall.sv
#              with SHAZAM loaded
#   Each build assembles only what it needs: .BR files of animation.dsk that are byte for byte what ASM
#   makes now are kept (Patches::SHIPPED_BR), and when both disks are made, the second build takes the
#   .BR files of the first: what runs is SETUP.CM, made from setup/BUILD.CM or setup/ABUILD.CM (neither
#   is on animation.dsk) without the DELETE lines and the ASM lines whose .BR is there (Patches.quick_cm).
#   Each SMALLTALK made is checked against its sha256.
#     pygmalion  pygmalion.dsk, David Canfield Smith's Pygmalion (1975), made from st72.dsk (made first if it
#              is not here) and the transcription of its listing in pygmalion/source/, with the changes in
#              setup/pygmalion.rb: pygmalion.sv (the screen of the listing) and pyg620.sv (64 lines shorter,
#              files kept). See docs/pygmalion.md
#     st74     st74.dsk and st74fix.state, Smalltalk-74 (OOZE, as left on October 6, 1977; Alto II XM):
#              st74.dsk is a copy of st76boot.dsk, from Humberto Naves's alto_files (fetch.rb); st74fix.state
#              is the Alto just after resume ooze.sv with the broken menu repaired and one OOZE bug fixed in
#              memory (make.rb, ST74_PATCH). See docs/st74.md
#     st76     xmsmall.dsk44, Smalltalk-76: xmsmall.dsk made into a Diablo 44 (twice the space), with its
#              first screen arranged and saved in xmsmall.boot (see "Smalltalk-76" below)
#     st80     st80.dsk44, Smalltalk-80 (February 1981, for the Alto II XM with the 3K control RAM):
#              asprstlk.dsk made into a Diablo 44, nothing else changed. asprstlk.dsk comes from Humberto
#              Naves's alto_files on GitHub (fetch.rb), not from Contralto2
#     st72rb   only the data for st72rb/ (VMEM, ALLDEFS, st8.al from animation.dsk); this is also done
#              whenever animation.dsk is used and st72rb/ lacks them
#   Both disks are made from copies of animation.dsk, and xmsmall.dsk44 from a copy of xmsmall.dsk;
#   animation.dsk and xmsmall.dsk are not changed. st80.dsk44 is made from a copy of asprstlk.dsk, which is not
#   changed either. st74.dsk and st74fix.state are made from copies of st76boot.dsk, which is not changed.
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
require_relative "make"

ROOT = File.expand_path("..", __dir__)
ST76_MIN = 5                                       # CRuby minutes for xmsmall.dsk44 (see ruby_min)
ST74_MIN = 6                                       # CRuby minutes for st74fix.state
PYG_MIN = 8                                        # CRuby minutes for pygmalion.dsk
SETUP = __dir__
RAMLOAD = SetupMaker::RAMLOAD
# examples from the Smalltalk-72 Instruction Manual (st72samples/*.txt), put on st72.dsk under the names
# the manual's filin lines use (boxes.txt -> boxes)
SAMPLES = Dir[File.join(ROOT, "st72samples", "*.txt")].map { |f| File.basename(f, ".txt") }.sort

def say(s = "") = puts(s)
def fail!(s) = abort("setup: #{s}")

# ---- options ----
names = ARGV.reject { |a| a.start_with?("--") }
flags = ARGV.select { |a| a.start_with?("--") }
bad = names - %w[st72 shazam pygmalion st74 st76 st80 st72rb] + (flags - %w[--no-tweak --ruby])
fail!("unknown: #{bad.join(' ')}\nusage: ruby setup/setup.rb [st72] [shazam] [pygmalion] [st74] [st76] [st80] [st72rb] [--no-tweak] [--ruby]") unless bad.empty?
want = names.empty? ? %w[st72 shazam pygmalion st74 st76 st80] : names.uniq
st72 = want.include?("st72"); shazam = want.include?("shazam"); st74 = want.include?("st74"); st76 = want.include?("st76"); st80 = want.include?("st80")
pyg = want.include?("pygmalion")
tweak = shazam && !flags.include?("--no-tweak")
fail!("--no-tweak is for shazam") if flags.include?("--no-tweak") && !shazam

st72_out = File.join(ROOT, "st72.dsk")
shazam_out = File.join(ROOT, "shazam.dsk")
st72rb_dir = File.join(ROOT, "st72rb")
make72 = st72 && !File.exist?(st72_out)
make_sz = shazam && !File.exist?(shazam_out)
pyg_out = File.join(ROOT, "pygmalion.dsk")
make_pyg = pyg && !File.exist?(pyg_out)
need72 = make_pyg && !st72 && !File.exist?(st72_out)  # pygmalion.dsk is made from st72.dsk
make72 ||= need72
st76_out = File.join(ROOT, "xmsmall.dsk44")
make_st76 = st76 && !File.exist?(st76_out)
st74_out = File.join(ROOT, "st74fix.state")
make_st74 = st74 && !File.exist?(st74_out) && !File.exist?(File.join(ROOT, "st74.dsk"))
st80_out = File.join(ROOT, "st80.dsk44")
make_st80 = st80 && !File.exist?(st80_out)
make_disk = make72 || make_sz
type_any = make_disk || make_pyg || make_st74 || make_st76                  # autotype is needed
st72rb_files = { "OVMEM" => "VMEM", "ALLDEFS" => "ALLDEFS", "ST8.AL" => "st8.al" }
make_st72rb = File.directory?(st72rb_dir) && st72rb_files.values.any? { |f| !File.exist?(File.join(st72rb_dir, f)) }
fail!("there is no st72rb folder here") if want.include?("st72rb") && !File.directory?(st72rb_dir)

spin = File.join(ROOT, "spinel", "autotype")
# a spinel/autotype older than alto_autotype.rb lacks steps the disks now use: compile it again (or use CRuby)
use_spin = !flags.include?("--ruby") && File.file?(spin) && File.executable?(spin) &&
           File.mtime(spin) >= File.mtime(File.join(ROOT, "alto_autotype.rb"))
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
fetch << "rom" if (make_sz || st74 || st76 || st80) && !rom_here
fetch << "st76boot" if make_st74 && !File.exist?(File.join(ROOT, "st76boot.dsk"))
fetch << "xmsmall" if make_st76 && !File.exist?(File.join(ROOT, "xmsmall.dsk"))
fetch << "asprstlk" if make_st80 && !File.exist?(File.join(ROOT, "asprstlk.dsk"))

# minutes autotype takes under CRuby (measured; Spinel: about 30 seconds in all)
ruby_min = (make72 ? 8 : 0) + (make_sz ? (make72 ? 7 : 11) : 0) + (make_pyg ? PYG_MIN : 0) + (make_st74 ? ST74_MIN : 0) + (make_st76 ? ST76_MIN : 0)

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
say "    st72.dsk     Smalltalk-72, needed for pygmalion.dsk" if need72
if pyg
  say make_pyg ? "    pygmalion.dsk  Pygmalion (pygmalion.sv, pyg620.sv) from st72.dsk" :
                 "    pygmalion.dsk is already here; kept as it is (delete or rename it to make it again)"
end
say "    st72rb/      VMEM, ALLDEFS, st8.al from animation.dsk" if make_st72rb
if st74
  say make_st74 ? "    st74.dsk       Smalltalk-74 (st76boot.dsk as it is) and st74fix.state (the menu repaired)" :
                  "    st74.dsk or st74fix.state is already here; kept as it is (delete or rename both to make them again)"
end
if st76
  say make_st76 ? "    xmsmall.dsk44  Smalltalk-76 (Diablo 44, the first screen arranged)" :
                  "    xmsmall.dsk44 is already here; kept as it is (delete or rename it to make it again)"
end
if st80
  say make_st80 ? "    st80.dsk44     Smalltalk-80 (February 1981; asprstlk.dsk as a Diablo 44)" :
                  "    st80.dsk44 is already here; kept as it is (delete or rename it to make it again)"
end
from = []
from << "Contralto2" if (fetch - ["asprstlk", "st76boot"]).any?
from << "Humberto Naves's alto_files" if fetch.include?("asprstlk") || fetch.include?("st76boot")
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
skip = %w[st72 shazam pygmalion st74 st76 st80] - want
skip.delete("st72") if need72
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

# ---- st72.dsk, shazam.dsk, pygmalion.dsk, xmsmall.dsk44 and st80.dsk44 (the steps are in setup/make.rb) ----
# runs autotype (spinel/autotype or ruby autotype.rb) as another program: autotype IN OUT STEP...
class CommandRunner
  def initialize(cmd) = (@cmd = cmd)
  def run(_title, inp, out, steps) = system(*@cmd, inp, out, *steps)
end
samples = SAMPLES.map { |n| [n, File.join(ROOT, "st72samples", "#{n}.txt")] }
date_t = ENV["SOURCE_DATE_EPOCH"] ? Time.at(ENV["SOURCE_DATE_EPOCH"].to_i).utc : Time.now
work = File.join(ROOT, ".setup-work")
maker = SetupMaker.new(CommandRunner.new(runner), ROOT, SETUP, samples, work, date_t.strftime("%m/%d %H%M"))
if type_any
  FileUtils.rm_rf(work)
  FileUtils.mkdir_p(work)
  t_all = Time.now
  ok = true
  ok &&= maker.base if make_disk
  ok &&= maker.st72 if make72
  ok &&= maker.shazam(tweak) if make_sz
  ok &&= maker.pygmalion if make_pyg
  ok &&= maker.st74 if make_st74
  ok &&= maker.st76 if make_st76
  fail!(maker.error) unless ok
  FileUtils.rm_rf(work)
  say "Done (#{(Time.now - t_all).round} s)"
  say
end
fail!(maker.error) if make_st80 && !maker.st80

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
end
if File.exist?(pyg_out)
  say "  Pygmalion      #{run} pygmalion.dsk --cmd \"RESUME PYGMALION.SV\"   (or PYG620.SV)"
end
if File.exist?(st74_out)
  say "  Smalltalk-74   #{run} --state st74fix.state --clock-year 1977   (or: st74.dsk --xm --cmd \"resume ooze.sv\", the menu broken)"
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
